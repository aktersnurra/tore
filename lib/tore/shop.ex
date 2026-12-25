defmodule Tore.Shop do
  alias Tore.{Basics, EventStore, Scope, Shop.Decider, Shop.Commands, Shop.Aggregator, Pantry}
  alias Tore.Pantry.{Learn, Match}
  alias Tore.Recipes.Ingredient
  alias Phoenix.PubSub

  @pubsub Tore.PubSub
  @valid_sections Ingredient.sections()

  @doc "The topic a household's shopping-list changes are broadcast on."
  @spec topic(Scope.t()) :: String.t()
  def topic(%Scope{household_id: id}), do: "shop_list:household:#{id}"

  def load_list(%Scope{} = scope, list_id) do
    EventStore.load(scope, list_id, Decider)
  end

  @doc "Several lists at once, by their id."
  @spec load_lists(Scope.t(), [String.t()]) :: %{String.t() => struct()}
  def load_lists(%Scope{} = scope, list_ids), do: EventStore.load_many(scope, list_ids, Decider)

  @units ~w(g hg kg ml cl dl l msk tsk krm st förp paket pkt burk)
  @line ~r/^(\d+(?:[.,]\d+)?)\s*(?:(#{Enum.join(@units, "|")})\.?\s+|\s+)(\S.*)$/iu

  @doc """
  A line typed into the list, read as people write it: "2 l mjölk" is two litres of milk, "6 ägg"
  six eggs, "bananer" just bananas. Returns `{name, quantity, unit}`; the unit is lower-cased.
  """
  @spec parse_line(String.t()) :: {String.t(), Decimal.t() | nil, String.t() | nil}
  def parse_line(line) do
    line = String.trim(line)

    with [_, amount, unit, name] <- Regex.run(@line, line),
         # "2 l" alone names no item; keep the line as typed rather than add an "l".
         false <- unit == "" and String.downcase(name) in @units do
      quantity = amount |> String.replace(",", ".") |> Decimal.new()
      {String.trim(name), quantity, if(unit == "", do: nil, else: String.downcase(unit))}
    else
      _ -> {line, nil, nil}
    end
  end

  @amount ~r/^(\d+(?:[.,]\d+)?)\s*(?:(#{Enum.join(@units, "|")})\.?)?$/iu

  @doc "An amount on its own, as \"400 g\" or \"2\": `{:ok, quantity, unit}` (unit lower-cased)."
  @spec parse_amount(String.t()) :: {:ok, Decimal.t(), String.t() | nil} | :error
  def parse_amount(text) do
    case Regex.run(@amount, String.trim(text)) do
      [_, amount] -> {:ok, decimal(amount), nil}
      [_, amount, unit] -> {:ok, decimal(amount), String.downcase(unit)}
      nil -> :error
    end
  end

  defp decimal(amount), do: amount |> String.replace(",", ".") |> Decimal.new()

  @doc """
  What − and + move an amount in `unit` by: a hundred grams or millilitres, ten centilitres,
  half a kilo or litre, else one.
  """
  @spec amount_step(String.t() | nil) :: Decimal.t()
  def amount_step(unit) when unit in ~w(g ml), do: Decimal.new(100)
  def amount_step("cl"), do: Decimal.new(10)
  def amount_step(unit) when unit in ~w(kg l), do: Decimal.new("0.5")
  def amount_step(_unit), do: Decimal.new(1)

  @doc """
  For each ingredient key (`Ingredient.to_key/1`), the first meal on the week's plan from `today`
  on that needs it, a lunch before that day's dinner and what's baked after it:
  `%{date:, title:}`. Derived from the plan,
  so a list made by hand gets the same line as one built from it.
  """
  @spec meals_for(Scope.t(), Date.t(), Date.t()) :: %{
          String.t() => %{date: Date.t(), title: String.t()}
        }
  def meals_for(%Scope{} = scope, %Date{} = week_start, %Date{} = today) do
    {:ok, plan} = Tore.Planning.load_plan(scope, Tore.Streams.plan(scope, week_start))

    days =
      for i <- 0..6,
          date = Date.add(week_start, i),
          Date.compare(date, today) != :lt,
          meal <- [:lunch, :dinner, :bake],
          slot = plan.slots[Tore.Streams.slot_key(date, meal)],
          slot && slot.recipe_id && !slot.skipped && !slot[:leftover],
          do: {date, slot.recipe_id}

    recipes =
      scope |> Tore.Recipes.get_many(Enum.map(days, &elem(&1, 1))) |> Map.new(&{&1.id, &1})

    days
    |> Enum.reverse()
    |> Enum.reduce(%{}, fn {date, id}, acc ->
      case recipes[id] do
        nil ->
          acc

        recipe ->
          recipe.recipe_ingredients
          |> Map.new(&{Ingredient.to_key(&1.ingredient.name), %{date: date, title: recipe.title}})
          |> then(&Map.merge(acc, &1))
      end
    end)
  end

  @doc """
  The week's list: `recipe_ids`' ingredients, then the basics due that week (`Tore.Basics`), each
  in its section, without what the pantry holds: an ingredient with a usable pantry row is left
  out. Exact, with no model, so a near miss stays on the list rather than dropping off it.
  """
  @spec items_for(Scope.t(), [integer()], Date.t()) :: [map()]
  def items_for(%Scope{} = scope, recipe_ids, %Date{} = week_start) do
    at_home = scope |> Pantry.list_usable() |> MapSet.new(&Ingredient.to_key(&1.name))
    dinners = Aggregator.aggregate_by_ids(scope, recipe_ids)
    on_list = MapSet.new(dinners, &Ingredient.to_key(&1.name))

    :ok = Basics.learn(scope, Tore.Clock.today())

    basics =
      for item <- Basics.items(scope, week_start),
          not MapSet.member?(on_list, Ingredient.to_key(item.name)),
          do: Map.merge(item, %{id: Ecto.UUID.generate(), checked: false})

    (dinners ++ basics)
    |> Enum.reject(&MapSet.member?(at_home, Ingredient.to_key(&1.name)))
    |> Enum.map(&Map.put(&1, :section, section_for(scope, &1.name)))
  end

  @doc """
  The shop section `name` goes in: its ingredient's, or `:other` for a name not learned yet, with
  no model. `resettle_sections/2` moves it once the name is learned.
  """
  @spec section_for(Scope.t(), String.t()) :: atom()
  def section_for(%Scope{} = scope, name) do
    case Match.ingredient(scope, {:name, name}) do
      {:ok, %{category: category}} when category in @valid_sections ->
        String.to_existing_atom(category)

      _ ->
        :other
    end
  end

  @doc "Moves unticked items still in `:other` to the section their name has learned since."
  @spec resettle_sections(Scope.t(), String.t()) :: :ok
  def resettle_sections(%Scope{} = scope, list_id) do
    {:ok, state} = load_list(scope, list_id)

    for %{section: :other, checked: false} = item <- Map.values(state.items),
        section = section_for(scope, item.name),
        section != :other do
      run(scope, list_id, %Commands.SetItemSection{item_id: item.id, section: section})
    end

    :ok
  end

  @doc "Learns the names on `list_id` in the background, then moves them to their sections."
  @spec learn(Scope.t(), String.t(), [String.t()]) :: :ok
  def learn(%Scope{} = scope, list_id, names),
    do: Learn.later(scope, names, fn -> resettle_sections(scope, list_id) end)

  @doc """
  Puts `name` on the list. A name already on it and not yet ticked off stays as it is, so
  "Put on the list" pressed twice, or from two screens, gives one line: `{:ok, []}`.
  `deal_id:` is the offer it's put on for, so the list can ask if the store withdraws it.
  """
  def add_item(%Scope{} = scope, list_id, name, quantity, unit, user_id, opts \\ []) do
    if not_on_list(scope, list_id, [name]) == [] do
      {:ok, []}
    else
      result =
        run(scope, list_id, %Commands.AddItem{
          item_id: Ecto.UUID.generate(),
          name: name,
          quantity: quantity,
          unit: unit,
          section: section_for(scope, name),
          added_by: user_id,
          deal_id: opts[:deal_id]
        })

      learn(scope, list_id, [name])
      result
    end
  end

  @doc """
  The names that aren't on the list, or only ticked off: what "Put on the list" would add.
  """
  @spec not_on_list(Scope.t(), String.t(), [String.t()]) :: [String.t()]
  def not_on_list(%Scope{} = scope, list_id, names) do
    {:ok, state} = load_list(scope, list_id)
    open = for item <- Map.values(state.items), !item.checked, do: item.name
    Enum.reject(names, fn name -> Enum.any?(open, &same_name?(&1, name)) end)
  end

  defp same_name?(a, b), do: String.downcase(String.trim(a)) == String.downcase(String.trim(b))

  @doc """
  Annotate shop list items with the pantry's belief about whether they're
  already at home. docs/specs/ui.md §16.5: items the user probably already has
  render with a `?` prefix and inline copy. `:missing` rows don't count
  as "have it" and are ignored.

  Adds two fields per item: `:pantry_belief` (`:confirmed | :probable |
  :uncertain | nil`) and `:pantry_last_seen_at` (`DateTime.t() | nil`).
  """
  def annotate_with_pantry_belief(%Scope{} = scope, items) do
    now = DateTime.utc_now()
    today = Tore.Clock.today()

    pantry =
      Pantry.list_inventory(scope)
      |> Enum.map(fn row ->
        {row, Tore.Pantry.PantryItem.effective_belief(row, now, today), name_tokens(row.name)}
      end)
      |> Enum.reject(fn {_row, eff, _tokens} -> eff == :missing end)
      # Of several packages, the surest speaks for them all.
      |> Enum.sort_by(fn {row, eff, _tokens} -> {row.name, eff == :uncertain} end)

    Enum.map(items, fn item ->
      case match_pantry_row(item.name, pantry) do
        {row, eff} ->
          item
          |> Map.put(:pantry_belief, eff)
          |> Map.put(:pantry_last_seen_at, row.last_seen_at)

        nil ->
          item
          |> Map.put(:pantry_belief, nil)
          |> Map.put(:pantry_last_seen_at, nil)
      end
    end)
  end

  defp match_pantry_row(name, pantry) when is_binary(name) do
    needle_tokens = name_tokens(name)

    case Enum.find(pantry, fn {_row, _eff, row_tokens} ->
           tokens_overlap?(needle_tokens, row_tokens)
         end) do
      {row, eff, _} -> {row, eff}
      nil -> nil
    end
  end

  defp match_pantry_row(_, _), do: nil

  # Tokenise on non-word characters; drop tokens shorter than 3 chars so
  # filler words ("of", "1l") and short ambiguous fragments ("ham" inside
  # "graham") can't trigger a false match. Whole-token equality only —
  # substring overlap is too greedy when the user reads the result as
  # "we're sure you have this at home".
  defp name_tokens(nil), do: MapSet.new()

  defp name_tokens(name) when is_binary(name) do
    name
    |> String.downcase()
    |> String.split(~r/[^\p{L}\p{N}]+/u, trim: true)
    |> Enum.filter(&(String.length(&1) >= 3))
    |> MapSet.new()
  end

  defp tokens_overlap?(a, b), do: not MapSet.disjoint?(a, b)

  @doc """
  `items` by section, in `order` (`Tore.Shop.Walk.order/1`), each section's by name. Sections with
  nothing in them are left out.
  """
  @spec by_section([map()], [atom()]) :: [{atom(), [map()]}]
  def by_section(items, order) do
    grouped = Enum.group_by(items, &(Map.get(&1, :section) || :other))

    for section <- order, items = grouped[section] do
      {section, Enum.sort_by(items, &String.downcase(&1.name))}
    end
  end

  @doc """
  An amount of anything as it's read, wherever one is: "2 l", "1,5 dl", "3"; nil when there's none.
  `parse_amount/1` takes it back.

      iex> Tore.Shop.amount_label(%{quantity: Decimal.new("1.50"), unit: "l"})
      "1,5 l"
      iex> Tore.Shop.amount_label(%{quantity: "3", unit: nil})
      "3"
      iex> Tore.Shop.amount_label(%{quantity: nil, unit: nil})
      nil
  """
  @spec amount_label(%{:quantity => term(), :unit => String.t() | nil, optional(any()) => any()}) ::
          String.t() | nil
  def amount_label(%{quantity: nil, unit: unit}), do: unit

  def amount_label(%{quantity: quantity, unit: unit}) when unit in [nil, ""],
    do: quantity_text(quantity)

  def amount_label(%{quantity: quantity, unit: unit}), do: "#{quantity_text(quantity)} #{unit}"

  # Stored events hold it as text, a list just built as a number.
  defp quantity_text(quantity) do
    case Decimal.cast(quantity) do
      {:ok, decimal} ->
        decimal |> Decimal.normalize() |> Decimal.to_string(:normal) |> String.replace(".", ",")

      :error ->
        to_string(quantity)
    end
  end

  @doc "Removes an item. A basic taken off the list is wanted less often (`Tore.Basics.removed/2`)."
  def remove_item(%Scope{} = scope, list_id, item_id, user_id) do
    {:ok, state} = load_list(scope, list_id)
    result = run(scope, list_id, %Commands.RemoveItem{item_id: item_id, removed_by: user_id})

    with {:ok, _} <- result,
         %{basic: true, name: name} <- state.items[item_id],
         do: Basics.removed(scope, name)

    result
  end

  @doc "Sets an item's amount by hand: `quantity` and `unit` as `parse_amount/1` reads them."
  @spec set_quantity(Scope.t(), String.t(), String.t(), Decimal.t(), String.t() | nil, integer()) ::
          {:ok, [Tore.Shop.Events.t()]} | {:error, term()}
  def set_quantity(%Scope{} = scope, list_id, item_id, quantity, unit, user_id) do
    run(scope, list_id, %Commands.SetItemQuantity{
      item_id: item_id,
      quantity: quantity,
      unit: unit,
      set_by: user_id
    })
  end

  @doc """
  Steps an item's amount by `by` steps of its unit (`amount_step/1`), never below one of them. No
  amount counts as one. Answers the item as it is then, or nil when it's no longer on the list.
  """
  @spec step_quantity(Scope.t(), String.t(), String.t(), integer(), integer()) :: map() | nil
  def step_quantity(%Scope{} = scope, list_id, item_id, by, user_id) do
    {:ok, %{items: items}} = load_list(scope, list_id)

    with %{unit: unit} = item <- items[item_id] do
      step = amount_step(unit)

      quantity =
        (item.quantity || Decimal.new(1))
        |> Decimal.add(Decimal.mult(step, by))
        |> Decimal.max(step)

      {:ok, _} = set_quantity(scope, list_id, item_id, quantity, unit, user_id)
      %{item | quantity: quantity}
    end
  end

  @doc "Whether an item's amount can be stepped down."
  @spec can_step_down?(map()) :: boolean()
  def can_step_down?(%{quantity: nil}), do: false

  def can_step_down?(%{quantity: quantity, unit: unit}),
    do: Decimal.gt?(quantity, amount_step(unit))

  @doc """
  Puts a removed item back as it was on the list (Ångra), under its own id: its amount, section
  and the offer it was for.
  """
  @spec put_back(Scope.t(), String.t(), map(), integer()) ::
          {:ok, [Tore.Shop.Events.t()]} | {:error, term()}
  def put_back(%Scope{} = scope, list_id, item, user_id) do
    run(scope, list_id, %Commands.AddItem{
      item_id: item.id,
      name: item.name,
      quantity: item.quantity,
      unit: item.unit,
      section: item.section,
      added_by: user_id,
      deal_id: item[:deal_id]
    })
  end

  @doc "Keeps an item whose offer the store withdrew: the list stops asking about it."
  @spec keep_item(Scope.t(), String.t(), String.t(), integer() | nil) ::
          {:ok, [Tore.Shop.Events.t()]} | {:error, term()}
  def keep_item(%Scope{} = scope, list_id, item_id, user_id),
    do: run(scope, list_id, %Commands.KeepItem{item_id: item_id, kept_by: user_id})

  @doc """
  Ticks an item, which puts it away at home. `pack` is what a scanned one holds, for an item the
  list gives no amount for.
  """
  def check_item(
        %Scope{} = scope,
        list_id,
        item_id,
        user_id,
        pack \\ %{quantity: nil, unit: nil}
      ) do
    with {:ok, state} <- EventStore.load(scope, list_id, Decider),
         {:ok, events} <-
           Decider.decide(%Commands.CheckItem{item_id: item_id, checked_by: user_id}, state),
         :ok <- EventStore.append(scope, list_id, events) do
      PubSub.broadcast(@pubsub, topic(scope), {:events, events})
      item = Map.get(state.items, item_id)

      if item do
        %{quantity: quantity, unit: unit} = if item.quantity, do: item, else: pack
        pantry_checkoff(scope, [%{name: item.name, quantity: quantity, unit: unit}])
        Basics.bought(scope, [item.name], Tore.Clock.today())
      end

      {:ok, events}
    end
  end

  @typedoc """
  What `buy/4` or `tick/4` changed, so `take_back/3` can put it back. `pantry` is nil when nothing
  got a pantry row (salt and the like are taken as always at home).
  """
  @type bought :: %{
          list_id: String.t(),
          on_list: String.t() | nil,
          pantry: {integer(), Tore.Harness.Undo.pantry_before() | :absent} | nil,
          basic: Basics.Basic.t() | nil
        }

  @doc """
  Bought, from Today: ticks `name` on the list when it's there unticked (which puts it away, as
  a tick here does), or else puts it away. Answers what `take_back/3` needs to undo it.
  """
  @spec buy(Scope.t(), String.t(), String.t(), integer()) :: {:ok, bought()}
  def buy(%Scope{} = scope, list_id, name, user_id) do
    {:ok, %{items: items}} = load_list(scope, list_id)
    key = Ingredient.to_key(name)

    on_list =
      Enum.find_value(items, fn {id, item} ->
        !item.checked and Ingredient.to_key(item.name) == key and id
      end)

    {:ok, put_away(scope, list_id, name, on_list, user_id)}
  end

  @doc """
  Ticks item `item_id` on the list, which puts it away at home. Answers what `take_back/3` needs
  to undo it; `:not_on_list` when it's gone or ticked already (on another phone, say).
  """
  @spec tick(Scope.t(), String.t(), String.t(), integer()) ::
          {:ok, bought()} | {:error, :not_on_list}
  def tick(%Scope{} = scope, list_id, item_id, user_id) do
    case load_list(scope, list_id) do
      {:ok, %{items: %{^item_id => %{checked: false, name: name}}}} ->
        {:ok, put_away(scope, list_id, name, item_id, user_id)}

      _ ->
        {:error, :not_on_list}
    end
  end

  # Ticks `on_list` (or, with none, puts `name` away), noting the pantry row it went to and the
  # regular buy as they were.
  defp put_away(scope, list_id, name, on_list, user_id) do
    before = pantry_images(scope, name)
    basic = Basics.get(scope, name)

    if on_list,
      do: {:ok, _} = check_item(scope, list_id, on_list, user_id),
      else: {:ok, _} = Pantry.put_away(scope, name, nil, nil)

    # Of all its packages, the one row that's new or changed is where this one went.
    pantry =
      Enum.find_value(pantry_images(scope, name), fn {id, image} ->
        if before[id] != image, do: {id, Map.get(before, id, :absent)}
      end)

    %{list_id: list_id, on_list: on_list, pantry: pantry, basic: basic}
  end

  defp pantry_images(scope, name),
    do: scope |> Pantry.list_by_name(name) |> Map.new(&{&1.id, Pantry.before_image(&1)})

  @doc "A buy taken back: the list, the pantry row and the regular buy as they were before it."
  @spec take_back(Scope.t(), bought(), integer()) :: :ok
  def take_back(%Scope{} = scope, bought, user_id) do
    if bought.on_list,
      do: {:ok, _} = uncheck_item(scope, bought.list_id, bought.on_list, user_id)

    with {item_id, before} <- bought.pantry, do: :ok = Pantry.restore_item(scope, item_id, before)
    if bought.basic, do: :ok = Basics.unbought(scope, bought.basic)
    :ok
  end

  @doc """
  Puts checked-off items (`name`, `quantity`, `unit`) into the pantry, as a pantry run, with no
  model. A name Tore hasn't seen is learned afterwards (`Tore.Pantry.Learn`).
  """
  def pantry_checkoff(%Scope{} = scope, items) do
    result =
      Tore.Harness.Runs.start(scope, Tore.Harness.Kinds.PantryUpdate, %{
        channel: :grocery_checkoff,
        items: items
      })

    Tore.Pantry.Learn.later(scope, Enum.map(items, & &1.name))
    result
  end

  @doc """
  Resolve a free-text item name to a single uncheckéd item on `list_id`
  by case-insensitive bidirectional substring match. An item named exactly so is the one meant,
  so "mjölk" ticks mjölk though kokosmjölk is on the list too.
  """
  @spec find_item_fuzzy(Scope.t(), String.t(), String.t()) ::
          {:ok, {String.t(), map()}}
          | {:ambiguous, [{String.t(), map()}]}
          | {:error, :not_found}
  def find_item_fuzzy(%Scope{} = scope, list_id, query) when is_binary(query) do
    needle = String.downcase(String.trim(query))

    case load_list(scope, list_id) do
      {:ok, %{items: items}} when map_size(items) > 0 ->
        matches =
          items
          |> Enum.reject(fn {_id, it} -> it.checked end)
          |> Enum.filter(fn {_id, it} ->
            name = String.downcase(it.name)
            String.contains?(name, needle) or String.contains?(needle, name)
          end)

        exact = Enum.filter(matches, fn {_id, it} -> String.downcase(it.name) == needle end)

        case {exact, matches} do
          {[one], _} -> {:ok, one}
          {_, []} -> {:error, :not_found}
          {_, [one]} -> {:ok, one}
          {_, many} -> {:ambiguous, many}
        end

      _ ->
        {:error, :not_found}
    end
  end

  def uncheck_item(%Scope{} = scope, list_id, item_id, user_id) do
    run(scope, list_id, %Commands.UncheckItem{item_id: item_id, unchecked_by: user_id})
  end

  def export_list(%Scope{} = scope, list_id) do
    with {:ok, state} <- EventStore.load(scope, list_id, Decider) do
      lines =
        state.items
        |> Map.values()
        |> Enum.reject(& &1.checked)
        |> Enum.sort_by(& &1.name)
        |> Enum.map(fn item ->
          qty = if item.quantity, do: "#{item.quantity} #{item.unit} ", else: ""
          "- #{qty}#{item.name}"
        end)

      {:ok, Enum.join(lines, "\n")}
    end
  end

  defp run(scope, list_id, command) do
    with {:ok, events} <- append(scope, list_id, command) do
      PubSub.broadcast(@pubsub, topic(scope), {:events, events})
      {:ok, events}
    end
  end

  @doc """
  Decides `command` against the list and appends its events, without telling anyone: a run calls
  this inside its transaction, then `announce/1` once it has committed. A `BuildList` replaces
  the list.
  """
  @spec append(Scope.t(), String.t(), Commands.t()) ::
          {:ok, [Tore.Shop.Events.t()]} | {:error, term()}
  def append(%Scope{} = scope, list_id, %Commands.BuildList{} = command) do
    EventStore.reset(scope, list_id)
    append_decided(scope, list_id, command)
  end

  def append(%Scope{} = scope, list_id, command), do: append_decided(scope, list_id, command)

  defp append_decided(scope, list_id, command) do
    with {:ok, state} <- EventStore.load(scope, list_id, Decider),
         {:ok, events} <- Decider.decide(command, state),
         :ok <- EventStore.append(scope, list_id, events) do
      {:ok, events}
    end
  end

  @doc "Tells shopping screens the list changed."
  @spec announce(Scope.t()) :: :ok
  def announce(%Scope{} = scope), do: PubSub.broadcast(@pubsub, topic(scope), {:events, []})
end
