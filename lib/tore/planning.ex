defmodule Tore.Planning do
  use Gettext, backend: ToreWeb.Gettext

  alias Tore.{Deals, EventStore, Repo, Recipes, Scope, Streams}
  alias Tore.Planning.{Commands, Decider, Events, State}
  alias Phoenix.PubSub

  @pubsub Tore.PubSub

  @doc "The topic a household's plan changes are broadcast on."
  @spec topic(Scope.t()) :: String.t()
  def topic(%Scope{household_id: id}), do: "plan:household:#{id}"

  def load_plan(%Scope{} = scope, plan_id, as_of \\ nil) do
    EventStore.load(scope, plan_id, Decider, as_of)
  end

  def assign_recipe(%Scope{} = scope, plan_id, slot_key, recipe_id, servings) do
    with :ok <- own_recipe(scope, recipe_id) do
      run(scope, plan_id, %Commands.AssignRecipe{
        slot_key: slot_key,
        recipe_id: recipe_id,
        servings: servings
      })
    end
  end

  # A plan only ever points at the household's own recipes.
  defp own_recipe(scope, recipe_id) do
    if Recipes.get(scope, recipe_id), do: :ok, else: {:error, :recipe_not_found}
  end

  @doc """
  Assigns a recipe to `slot_key` and propagates the same recipe (marked as
  leftover) to each of `leftover_days` (e.g. ["wed_dinner", "thu_dinner"]).
  All events are appended in one EventStore append + one PubSub broadcast,
  so the UI sees a single state change.
  """
  def assign_with_leftovers(
        %Scope{} = scope,
        plan_id,
        slot_key,
        recipe_id,
        servings,
        leftover_days
      )
      when is_list(leftover_days) do
    with :ok <- own_recipe(scope, recipe_id),
         {:ok, state} <- EventStore.load(scope, plan_id, Decider) do
      {:ok, primary_events} =
        Decider.decide(
          %Commands.AssignRecipe{slot_key: slot_key, recipe_id: recipe_id, servings: servings},
          state
        )

      state_after_primary = Enum.reduce(primary_events, state, &Decider.evolve(&2, &1))
      leftover_servings = max(div(servings, 2), 1)

      {leftover_events, _final_state} =
        Enum.reduce(leftover_days, {[], state_after_primary}, fn day, {acc, st} ->
          with {:ok, assign_evts} <-
                 Decider.decide(
                   %Commands.AssignRecipe{
                     slot_key: day,
                     recipe_id: recipe_id,
                     servings: leftover_servings
                   },
                   st
                 ),
               st1 = Enum.reduce(assign_evts, st, &Decider.evolve(&2, &1)),
               {:ok, leftover_evts} <-
                 Decider.decide(%Commands.MarkLeftover{slot_key: day}, st1),
               st2 = Enum.reduce(leftover_evts, st1, &Decider.evolve(&2, &1)) do
            {acc ++ assign_evts ++ leftover_evts, st2}
          else
            _ -> {acc, st}
          end
        end)

      events = primary_events ++ leftover_events

      with :ok <- apply_events(scope, plan_id, events) do
        {:ok, events}
      end
    end
  end

  @doc "Pure: cross-assign events for swapping two slots in a given plan state."
  @spec swap_events(Tore.Planning.State.t(), String.t(), String.t()) ::
          {:ok, [Tore.Planning.Events.t()], Tore.Planning.State.t()} | {:error, :nothing_to_swap}
  def swap_events(state, slot_a, slot_b) do
    a = present(Map.get(state.slots, slot_a))
    b = present(Map.get(state.slots, slot_b))

    case swap_commands(slot_a, a, slot_b, b) do
      [] ->
        {:error, :nothing_to_swap}

      commands ->
        {events, final} =
          Enum.reduce(commands, {[], state}, fn cmd, {acc, st} ->
            {:ok, evts} = Decider.decide(cmd, st)
            st2 = Enum.reduce(evts, st, &Decider.evolve(&2, &1))
            {acc ++ evts, st2}
          end)

        {:ok, events, final}
    end
  end

  @typedoc "Where something is planned: a day, and which of its meals (or its baking)."
  @type place :: {Date.t(), Streams.meal()}

  @doc """
  Two places on the plan change what they hold (a dish, eating out, nothing), also across weeks: the
  kitchen's table shows the next seven days, which are often two weeks' plans. A pin goes with its
  dish. Only a dinner can be eaten out or skipped, so that doesn't follow to a lunch.
  """
  @spec swap(Scope.t(), place(), place()) :: :ok
  def swap(%Scope{}, place, place), do: :ok

  def swap(%Scope{} = scope, a, b) do
    [{plan_a, key_a, held_a}, {plan_b, key_b, held_b}] =
      for {date, meal} <- [a, b] do
        plan_id = Streams.plan(scope, Streams.monday(date))
        key = Streams.slot_key(date, meal)
        {:ok, state} = load_plan(scope, plan_id)
        {plan_id, key, slots_before(state, [key])[key]}
      end

    {:ok, :ok} =
      Repo.transaction(fn ->
        :ok = restore_slots(scope, plan_a, %{key_a => held_in(a, held_b)})
        :ok = restore_slots(scope, plan_b, %{key_b => held_in(b, held_a)})
      end)

    announce(scope)
  end

  @doc """
  The dish at `place` was cooked on `day` instead: it goes there, and that day's own dish takes the
  place it leaves. Eating out or a skipped dinner stays where it was, so the place is left empty.
  """
  @spec bring_to(Scope.t(), place(), Date.t()) :: :ok
  def bring_to(%Scope{} = scope, {date, meal} = place, day) do
    :ok = swap(scope, place, {day, meal})
    plan_id = Streams.plan(scope, Streams.monday(date))
    key = Streams.slot_key(date, meal)
    {:ok, state} = load_plan(scope, plan_id)

    if match?(%{skipped: true}, state.slots[key]) do
      :ok = restore_slots(scope, plan_id, %{key => %{slot: :empty, pin: :none}})
      announce(scope)
    else
      :ok
    end
  end

  defp held_in({_date, :dinner}, held), do: held
  defp held_in(_place, %{slot: %{skipped: true}}), do: %{slot: :empty, pin: :none}
  defp held_in(_place, held), do: held

  @doc "Persist already-decided plan events in one append. Empty list is a no-op."
  @spec apply_events(Scope.t(), String.t(), [Tore.Planning.Events.t()]) :: :ok | {:error, term()}
  def apply_events(%Scope{}, _plan_id, []), do: :ok

  def apply_events(%Scope{} = scope, plan_id, events) do
    with :ok <- append_events(scope, plan_id, events) do
      PubSub.broadcast(@pubsub, topic(scope), {:events, events})
      :ok
    end
  end

  @doc """
  `apply_events/3` without the broadcast, for a run's transaction, where announcing a change that
  can still roll back would be wrong. Call `announce/1` once it commits.
  """
  @spec append_events(Scope.t(), String.t(), [Tore.Planning.Events.t()]) ::
          :ok | {:error, term()}
  def append_events(%Scope{}, _plan_id, []), do: :ok

  def append_events(%Scope{} = scope, plan_id, events) do
    EventStore.append(scope, plan_id, events)
  end

  @doc "Tells plan screens to reload, after a run's transaction has committed."
  @spec announce(Scope.t()) :: :ok
  def announce(%Scope{} = scope), do: PubSub.broadcast(@pubsub, topic(scope), {:events, []})

  @doc """
  What `slot_keys` hold now, as `Tore.Harness.Undo` stores it, so a run can put them back.
  """
  @spec slots_before(State.t(), [String.t()]) :: %{String.t() => Tore.Harness.Undo.slot_before()}
  def slots_before(%State{} = state, slot_keys) do
    Map.new(slot_keys, fn key ->
      slot =
        case state.slots[key] do
          nil ->
            :empty

          slot ->
            %{
              recipe_id: slot.recipe_id,
              servings: slot.servings,
              skipped: slot.skipped,
              leftover: slot.leftover,
              reason: Map.get(slot, :reason),
              place: Map.get(slot, :place),
              amount: Map.get(slot, :amount)
            }
        end

      {key, %{slot: slot, pin: Map.get(state.pins, key, :none)}}
    end)
  end

  @doc """
  Puts slots back as `slots_before/2` found them, appending only the events that change a slot.
  A day eating out comes back with its place and amount, since they are part of the slot.
  """
  @spec restore_slots(Scope.t(), String.t(), %{String.t() => Tore.Harness.Undo.slot_before()}) ::
          :ok | {:error, term()}
  def restore_slots(%Scope{} = scope, plan_id, befores) do
    with {:ok, state} <- EventStore.load(scope, plan_id, Decider) do
      append_events(scope, plan_id, restore_events(state, befores))
    end
  end

  @doc false
  # Pure, so the property test can check apply-then-restore over generated plans.
  @spec restore_events(State.t(), map()) :: [Tore.Planning.Events.t()]
  def restore_events(%State{} = state, befores) do
    befores
    |> Enum.sort()
    |> Enum.flat_map(fn {key, %{slot: slot, pin: pin}} ->
      slot_events(key, state.slots[key], slot) ++
        pin_events(key, Map.get(state.pins, key, :none), pin)
    end)
  end

  defp slot_events(_key, nil, :empty), do: []
  defp slot_events(key, _now, :empty), do: [%Events.RecipeRemoved{slot_key: key}]

  # Rebuilds the slot from its base event, then sets back each field the base event doesn't.
  defp slot_events(key, now, before) do
    if same_slot?(now, before) do
      []
    else
      base =
        if before.reason == "eating_out",
          do: %Events.MealSkipped{
            slot_key: key,
            reason: "eating_out",
            place: before.place,
            amount: before.amount
          },
          else: %Events.RecipeAssigned{
            slot_key: key,
            recipe_id: before.recipe_id,
            servings: before.servings
          }

      built = Decider.evolve(%State{}, base).slots[key]

      [base] ++
        if(built.servings != before.servings,
          do: [%Events.ServingsChanged{slot_key: key, servings: before.servings}],
          else: []
        ) ++
        if(before.leftover and not built.leftover,
          do: [%Events.LeftoverMarked{slot_key: key}],
          else: []
        ) ++
        if before.skipped and not built.skipped,
          do: [%Events.MealSkipped{slot_key: key}],
          else: []
    end
  end

  defp same_slot?(nil, _before), do: false

  defp same_slot?(now, before),
    do: Map.merge(%{reason: nil, place: nil, amount: nil}, now) == before

  defp pin_events(_key, same, same), do: []
  defp pin_events(key, _now, :none), do: [%Events.SlotUnpinned{slot_key: key}]
  defp pin_events(key, _now, pin), do: [%Events.SlotPinned{slot_key: key, pin: pin}]

  # A slot counts as present only if it actually holds a recipe.
  defp present(%{recipe_id: rid} = slot) when not is_nil(rid), do: slot
  defp present(_), do: nil

  # Both slots' values are read into a/b BEFORE any command runs, so the
  # cross-assign cannot clobber. Servings travel with the recipe.
  defp swap_commands(_slot_a, nil, _slot_b, nil), do: []

  defp swap_commands(slot_a, a, slot_b, nil) do
    [
      %Commands.AssignRecipe{slot_key: slot_b, recipe_id: a.recipe_id, servings: a.servings},
      %Commands.RemoveRecipe{slot_key: slot_a}
    ]
  end

  defp swap_commands(slot_a, nil, slot_b, b) do
    [
      %Commands.AssignRecipe{slot_key: slot_a, recipe_id: b.recipe_id, servings: b.servings},
      %Commands.RemoveRecipe{slot_key: slot_b}
    ]
  end

  defp swap_commands(slot_a, a, slot_b, b) do
    [
      %Commands.AssignRecipe{slot_key: slot_a, recipe_id: b.recipe_id, servings: b.servings},
      %Commands.AssignRecipe{slot_key: slot_b, recipe_id: a.recipe_id, servings: a.servings}
    ]
  end

  def remove_recipe(%Scope{} = scope, plan_id, slot_key) do
    run(scope, plan_id, %Commands.RemoveRecipe{slot_key: slot_key})
  end

  def pin_slot(%Scope{} = scope, plan_id, slot_key, pin) do
    run(scope, plan_id, %Commands.PinSlot{slot_key: slot_key, pin: pin})
  end

  def unpin_slot(%Scope{} = scope, plan_id, slot_key) do
    run(scope, plan_id, %Commands.UnpinSlot{slot_key: slot_key})
  end

  @doc """
  What's planned there is cooked already and only has to be warmed, as leftovers do: nothing is
  bought for it, and nothing it takes is missing.
  """
  @spec mark_made(Scope.t(), String.t(), String.t()) :: {:ok, [Events.t()]} | {:error, term()}
  def mark_made(%Scope{} = scope, plan_id, slot_key) do
    run(scope, plan_id, %Commands.MarkLeftover{slot_key: slot_key})
  end

  def skip_meal(%Scope{} = scope, plan_id, slot_key) do
    run(scope, plan_id, %Commands.SkipMeal{slot_key: slot_key})
  end

  @doc """
  Marks a day as eating out, cancelling any recipe. `attrs` may hold `:place` and `:amount`;
  asking again updates them and keeps what isn't given, so an amount can follow later.
  """
  @spec eat_out(Scope.t(), String.t(), String.t(), map()) ::
          {:ok, [Events.t()]} | {:error, term()}
  def eat_out(%Scope{} = scope, plan_id, slot_key, attrs) do
    run(scope, plan_id, %Commands.EatOut{
      slot_key: slot_key,
      place: attrs[:place],
      amount: attrs[:amount]
    })
  end

  @doc """
  Each day from `first` to `last` the household ate out, oldest first, read from the plans:
  `%{date, place, amount}`, with `amount` a `Decimal` or nil.
  """
  @spec eating_out_between(Scope.t(), Date.t(), Date.t()) :: [map()]
  def eating_out_between(%Scope{} = scope, %Date{} = first, %Date{} = last) do
    Streams.monday(first)
    |> Stream.iterate(&Date.add(&1, 7))
    |> Enum.take_while(&(Date.compare(&1, last) != :gt))
    |> Enum.flat_map(fn monday ->
      plan_id = Streams.plan(scope, monday)
      {:ok, plan} = load_plan(scope, plan_id)

      for {key, slot} <- plan.slots,
          State.eating_out?(slot),
          date = slot_date(plan_id, key),
          Date.compare(date, first) != :lt and Date.compare(date, last) != :gt,
          do: %{
            date: date,
            place: slot[:place],
            amount: slot[:amount] && Decimal.new(slot.amount)
          }
    end)
    |> Enum.sort_by(& &1.date, Date)
  end

  @doc "The date of `slot_key` in the week `plan_id` covers."
  @spec slot_date(String.t(), String.t()) :: Date.t()
  def slot_date(plan_id, slot_key) do
    [day, _meal] = String.split(slot_key, "_", parts: 2)
    days = ~w[mon tue wed thu fri sat sun]
    plan_id |> Streams.week_start() |> Date.add(Enum.find_index(days, &(&1 == day)))
  end

  @doc """
  Marks `dates` as days the household is off, in whichever weeks they fall. Lunch is offered on
  them (`State.lunch_day?/2`); nothing else changes.
  """
  @spec mark_days_off(Scope.t(), [Date.t()]) :: :ok | {:error, term()}
  def mark_days_off(%Scope{} = scope, dates),
    do: each_week(scope, dates, &%Commands.MarkDaysOff{dates: &1})

  @doc "Takes `dates` off the days off."
  @spec clear_days_off(Scope.t(), [Date.t()]) :: :ok | {:error, term()}
  def clear_days_off(%Scope{} = scope, dates),
    do: each_week(scope, dates, &%Commands.ClearDaysOff{dates: &1})

  defp each_week(scope, dates, command) do
    dates
    |> Enum.uniq()
    |> Enum.sort(Date)
    |> Enum.group_by(&Streams.monday/1)
    |> Enum.reduce_while(:ok, fn {monday, days}, :ok ->
      case run(scope, Streams.plan(scope, monday), command.(Enum.map(days, &Date.to_iso8601/1))) do
        {:ok, _events} -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp run(scope, plan_id, command) do
    with {:ok, state} <- EventStore.load(scope, plan_id, Decider),
         {:ok, events} <- Decider.decide(command, state),
         :ok <- apply_events(scope, plan_id, events) do
      {:ok, events}
    end
  end

  # ── Per-slot suggestions ──────────────────────────────────────────────────

  alias Tore.{Pantry, Recipes.Recipe}

  @recency_window_days 14

  @doc """
  Rank recipes for a single slot using rule-based scoring. Anything smarter is a question for pi,
  from the day's sheet.

  Returns `{:ok, [%{recipe, reasons, score}, ...]}`.
  """
  def suggest_recipes_for_slot(%Scope{} = scope, plan_id, slot_key, opts \\ []) do
    limit = Keyword.get(opts, :limit, 5)

    with {:ok, state} <- EventStore.load(scope, plan_id, Decider) do
      # A dish for a dinner or a lunch, baking for a bake; sauces and the like aren't planned.
      recipes =
        Recipes.list(scope, sort: :alphabetical, type: Streams.recipe_type(slot_key))
        |> Enum.map(&Recipes.get!(scope, &1.id))

      pantry_names = pantry_ingredient_names(scope)
      deals_names = deal_product_names(scope)
      previous_slot_recipe = previous_day_recipe(state, slot_key, recipes)
      # What's on another day this week already is as recent as what was just eaten.
      recent_ids = MapSet.union(recent_recipe_ids(scope), planned_elsewhere(state, slot_key))
      now = get_in(state.slots, [slot_key, :recipe_id])

      ranked =
        recipes
        |> Enum.reject(&(&1.id == now))
        |> Enum.map(fn r ->
          {score, reasons} =
            score_recipe(r, %{
              pantry: pantry_names,
              deals: deals_names,
              previous_recipe: previous_slot_recipe,
              recent_ids: recent_ids
            })

          %{recipe: r, reasons: reasons, score: score}
        end)
        |> Enum.sort_by(& &1.score, :desc)
        |> Enum.take(limit)

      {:ok, tell_apart(ranked)}
    end
  end

  defp planned_elsewhere(state, slot_key) do
    for {key, %{recipe_id: id}} <- state.slots,
        key != slot_key,
        id != nil,
        into: MapSet.new(),
        do: id
  end

  # A reason they all have says nothing about which to choose.
  defp tell_apart([_, _ | _] = ranked) do
    shared = ranked |> Enum.map(&MapSet.new(&1.reasons)) |> Enum.reduce(&MapSet.intersection/2)
    Enum.map(ranked, &%{&1 | reasons: Enum.reject(&1.reasons, fn r -> r in shared end)})
  end

  defp tell_apart(ranked), do: ranked

  defp score_recipe(recipe, ctx) do
    ingredient_names =
      recipe.recipe_ingredients
      |> Enum.map(& &1.ingredient.name)
      |> Enum.map(&String.downcase/1)
      |> MapSet.new()

    pantry_overlap =
      MapSet.intersection(ingredient_names, ctx.pantry) |> MapSet.size()

    deal_overlap =
      MapSet.intersection(ingredient_names, ctx.deals) |> MapSet.size()

    leftover_overlap =
      case ctx.previous_recipe do
        nil ->
          0

        # The same dish again doesn't use anything up; it's the same dinner twice.
        %{id: id} when id == recipe.id ->
          0

        prev ->
          prev_ingredients =
            prev.recipe_ingredients
            |> Enum.map(&String.downcase(&1.ingredient.name))
            |> MapSet.new()

          MapSet.intersection(ingredient_names, prev_ingredients) |> MapSet.size()
      end

    pantry_only? =
      MapSet.size(ingredient_names) > 0 and
        MapSet.subset?(ingredient_names, ctx.pantry)

    recently_cooked? = recipe.id in ctx.recent_ids

    base_score =
      pantry_overlap * 3 +
        deal_overlap * 4 +
        leftover_overlap * 5 +
        if(pantry_only?, do: 6, else: 0)

    score = if recently_cooked?, do: base_score - 20, else: base_score

    reasons =
      []
      |> add_reason(pantry_only?, fn -> gettext("All of it is at home") end)
      |> add_reason(leftover_overlap > 0 and ctx.previous_recipe, fn ->
        gettext("Uses up %{dish}", dish: ctx.previous_recipe.title)
      end)
      |> add_reason(pantry_overlap > 0 and not pantry_only?, fn ->
        gettext("Uses %{things} from home", things: pantry_sample(ingredient_names, ctx.pantry))
      end)
      |> add_reason(deal_overlap > 0, fn ->
        gettext("On offer: %{things}", things: pantry_sample(ingredient_names, ctx.deals))
      end)
      |> add_reason(
        (recipe.base_servings || 0) >= 4 and recipe.recipe_type == :meal,
        fn -> gettext("Makes leftovers") end
      )
      |> add_reason(recently_cooked?, fn -> gettext("Made recently") end)
      |> Enum.reverse()

    {score, reasons}
  end

  defp add_reason(reasons, false, _), do: reasons
  defp add_reason(reasons, nil, _), do: reasons
  defp add_reason(reasons, _truthy, fun) when is_function(fun, 0), do: [fun.() | reasons]

  defp pantry_sample(ingredient_set, source_set) do
    ingredient_set
    |> MapSet.intersection(source_set)
    |> Enum.take(2)
    |> Enum.join(", ")
  end

  defp pantry_ingredient_names(scope) do
    Pantry.list_usable(scope)
    |> Enum.map(&String.downcase(&1.name))
    |> MapSet.new()
  end

  defp deal_product_names(scope) do
    Deals.list_current(scope)
    |> Enum.map(&String.downcase(&1.product_name))
    |> MapSet.new()
  end

  defp previous_day_recipe(state, slot_key, recipes) do
    days = ~w[mon tue wed thu fri sat sun]
    [day, _meal] = String.split(slot_key, "_", parts: 2)
    idx = Enum.find_index(days, &(&1 == day))

    case idx && idx > 0 && Enum.at(days, idx - 1) do
      nil ->
        nil

      false ->
        nil

      prev_day ->
        case Map.get(state.slots, "#{prev_day}_dinner") do
          nil -> nil
          %{recipe_id: nil} -> nil
          %{recipe_id: id} -> Enum.find(recipes, &(&1.id == id))
        end
    end
  end

  defp recent_recipe_ids(scope) do
    cutoff = DateTime.add(DateTime.utc_now(), -@recency_window_days * 86_400, :second)

    import Ecto.Query

    Repo.all(
      from(r in Recipe,
        where: not is_nil(r.last_used_at) and r.last_used_at >= ^cutoff,
        select: r.id
      ),
      Tore.Scope.repo_opts(scope)
    )
    |> MapSet.new()
  end
end
