defmodule ToreWeb.KitchenLive do
  @moduledoc """
  The kitchen (Bordet): the week as seven plates on a table, what's at home on the shelf above it,
  the shopping bag on the counter below, and the stove where a dinner is cooked step by step.

  The scene is drawn by the `Kitchen` hook (`assets/js/kitchen/`), which this page hands two
  pieces of JSON: `data-scene`, the table as it stands (`Tore.Kitchen.scene/1`), and
  `data-dishes`, the dishes on it. It moves things at once when they're touched and says what was
  done with an event; the answer is the scene read again, so a change from another phone, from pi
  or from Plan arrives the same way.

  `/recipes/:id/cook` is the same page with that dish laid for cooking (`data-lay`), whether it's on
  the plan or not.
  """

  use ToreWeb, :live_view

  alias Tore.{Kitchen, Pantry, Planning, Recipes, Shop}
  alias ToreWeb.{BeforeCooking, PiReply}

  @impl true
  def mount(params, _session, socket) do
    scope = socket.assigns.current_scope

    if connected?(socket) do
      Phoenix.PubSub.subscribe(Tore.PubSub, Planning.topic(scope))
      Phoenix.PubSub.subscribe(Tore.PubSub, Pantry.topic(scope))
      Phoenix.PubSub.subscribe(Tore.PubSub, Shop.topic(scope))
      Phoenix.PubSub.subscribe(Tore.PubSub, Recipes.topic(scope))
    end

    pick = Tore.Home.current(scope)
    if connected?(socket) and pick.stale?, do: Tore.Home.refresh(scope)

    socket =
      socket
      |> assign(
        page_title: gettext("The kitchen"),
        note: pick.note,
        extra: [],
        lay: nil,
        undo: nil,
        bought: %{},
        cooked: nil
      )
      |> PiReply.init()
      |> lay(params)
      |> read()

    if connected?(socket), do: :ok = Kitchen.ask_pictures(scope, socket.assigns.dishes)

    {:ok, socket}
  end

  # The dish to cook, from a recipe's Laga: laid at once, on the table for this visit only.
  defp lay(socket, %{"id" => id} = params) do
    scope = socket.assigns.current_scope
    recipe = Recipes.get!(scope, String.to_integer(id))
    swaps = BeforeCooking.from_param(params["swaps"])

    servings =
      case Integer.parse(params["servings"] || "") do
        {n, ""} when n in 1..24 -> n
        _ -> Kitchen.servings(recipe)
      end

    assign(socket,
      lay: %{
        recipe: recipe,
        servings: servings,
        swaps: swaps,
        from: ToreWeb.SafeReturn.path(params["from"], ~p"/today")
      }
    )
  end

  defp lay(socket, _params), do: socket

  # The scene as it is now. The dishes are a piece of their own, sent again only when one changes.
  defp read(socket) do
    %{current_scope: scope, lay: lay, extra: extra} = socket.assigns
    {scene, dishes} = Kitchen.scene(scope)

    laid =
      if lay,
        do: [Kitchen.dish(scope, lay.recipe, lay.servings, swaps: lay.swaps, bag: scene.bag)],
        else: []

    extra = for recipe <- extra, do: Kitchen.dish(scope, recipe, nil, bag: scene.bag)
    own_sides = own_sides(scope, scene.bag)

    assign(socket,
      scene: Map.put(scene, :note, note(socket.assigns.note, scene)),
      dishes: Enum.uniq_by(laid ++ dishes ++ extra ++ own_sides, & &1.id)
    )
  end

  # The household's own sides and sauces, offered beside the simple ones when a dinner is laid.
  @own_sides 6
  defp own_sides(scope, bag) do
    ids =
      scope
      |> Recipes.list(type: :component, max_minutes: 60)
      |> Enum.take(@own_sides)
      |> Enum.map(& &1.id)

    for recipe <- Recipes.get_many(scope, ids), do: Kitchen.dish(scope, recipe, nil, bag: bag)
  end

  # What the home pick thinks is worth saying now, in the bubble over the table.
  defp note(nil, _scene), do: nil

  defp note(%{key: :buy_for_tomorrow, things: things}, scene) do
    if Enum.any?(scene.bag, &(&1.name in things)),
      do: nil,
      else: %{
        text: gettext("Buy %{things} before tomorrow", things: and_list(things)),
        act: "add_items",
        names: things,
        label: gettext("Put on the list")
      }
  end

  defp note(%{key: :shop_now, count: count}, _scene),
    do: %{
      text: ngettext("One thing on the list", "%{count} things on the list", count),
      act: "bag",
      label: gettext("Open the bag")
    }

  # An empty plate says it itself.
  defp note(%{key: :tomorrow_open}, _scene), do: nil

  # "lax", "lax and dill", "lax, dill and lime".
  defp and_list([one]), do: one

  defp and_list(things) do
    {rest, [last]} = Enum.split(things, -1)
    gettext("%{rest} and %{last}", rest: Enum.join(rest, ", "), last: last)
  end

  # ── The table ─────────────────────────────────────────────────────────────

  @impl true
  def handle_event("swap", %{"a" => a, "b" => b}, socket) do
    a = Date.from_iso8601!(a)
    b = Date.from_iso8601!(b)
    change_plan(socket, fn scope -> Planning.swap_days(scope, a, b) end, [a, b])
  end

  def handle_event("serve", %{"day" => day, "dish" => dish}, socket) do
    date = Date.from_iso8601!(day)
    {:ok, id, servings} = Kitchen.from_key(dish)

    change_plan(
      socket,
      fn scope ->
        {plan_id, key} = place_of(scope, date)
        with {:ok, _events} <- Planning.assign_recipe(scope, plan_id, key, id, servings), do: :ok
      end,
      [date]
    )
  end

  # No dinner that day, or dinner somewhere else.
  def handle_event("clear", %{"day" => day, "out" => out}, socket) do
    date = Date.from_iso8601!(day)

    change_plan(
      socket,
      fn scope ->
        {plan_id, key} = place_of(scope, date)

        result =
          if out,
            do: Planning.eat_out(scope, plan_id, key, %{}),
            else: Planning.skip_meal(scope, plan_id, key)

        with {:ok, _events} <- result, do: :ok
      end,
      [date]
    )
  end

  # The days last changed, as they were.
  def handle_event("undo", _params, %{assigns: %{undo: {:plan, befores}}} = socket) do
    scope = socket.assigns.current_scope
    for {plan_id, before} <- befores, do: :ok = Planning.restore_slots(scope, plan_id, before)
    Planning.announce(scope)
    {:reply, %{ok: true}, socket |> assign(undo: nil) |> read()}
  end

  # Dinner wasn't cooked after all: what it used is back, and the plate is full.
  def handle_event("undo", _params, %{assigns: %{undo: {:cooked, cooked}}} = socket) do
    scope = socket.assigns.current_scope
    :ok = Pantry.put_back(scope, cooked.used)
    :ok = Recipes.record_used(scope, cooked.recipe, cooked.was)
    {:reply, %{ok: true}, socket |> assign(undo: nil) |> read()}
  end

  def handle_event("undo", _params, %{assigns: %{undo: {:bought, bought}}} = socket) do
    :ok = Shop.take_back(socket.assigns.current_scope, bought, socket.assigns.current_user.id)
    {:reply, %{ok: true}, socket |> assign(undo: nil) |> read()}
  end

  def handle_event("undo", _params, socket), do: {:reply, %{ok: false}, socket}

  # A few dishes for a day, ranked from the household's recipes; no model is asked.
  def handle_event("choices", %{"day" => day}, socket) do
    scope = socket.assigns.current_scope
    {plan_id, key} = place_of(scope, Date.from_iso8601!(day))
    {:ok, ranked} = Planning.suggest_recipes_for_slot(scope, plan_id, key, limit: 9)
    on_table = for %{recipe: id} <- socket.assigns.dishes, do: id

    recipes =
      ranked |> Enum.map(& &1.recipe) |> Enum.reject(&(&1.id in on_table)) |> Enum.take(3)

    offer(socket, Enum.map(recipes, & &1.id))
  end

  # What can be made of the things in the pan.
  def handle_event("pan", %{"items" => items}, socket) do
    recipes = Kitchen.made_of(socket.assigns.current_scope, items)
    offer(socket, Enum.map(recipes, & &1.id))
  end

  # One dish from the rack, with what it takes and how it's made.
  def handle_event("take", %{"dish" => dish}, socket) do
    {:ok, id, _servings} = Kitchen.from_key(dish)
    offer(socket, [id])
  end

  def handle_event("rack", _params, socket),
    do: {:reply, %{dishes: Kitchen.rack(socket.assigns.current_scope)}, socket}

  # ── The bag and the shelf ─────────────────────────────────────────────────

  # In the basket: ticked on the list, which puts it away at home. Tapping again takes it back.
  def handle_event("tick", %{"id" => id}, socket) do
    %{current_scope: scope, current_user: user, bought: bought} = socket.assigns

    case Map.pop(bought, id) do
      {nil, bought} ->
        case Shop.tick(scope, Kitchen.list_id(scope), id, user.id) do
          {:ok, buy} ->
            {:reply, %{in: true}, socket |> assign(bought: Map.put(bought, id, buy)) |> read()}

          {:error, :not_on_list} ->
            {:reply, %{in: true}, read(socket)}
        end

      {buy, bought} ->
        :ok = Shop.take_back(scope, buy, user.id)
        {:reply, %{in: false}, socket |> assign(bought: bought) |> read()}
    end
  end

  def handle_event("add_items", %{"names" => names}, socket) do
    %{current_scope: scope, current_user: user} = socket.assigns
    list_id = Kitchen.list_id(scope)

    for name <- Shop.not_on_list(scope, list_id, names),
        do: Shop.add_item(scope, list_id, name, nil, nil, user.id)

    {:reply, %{ok: true}, read(socket)}
  end

  # Written on the bag: "2 l mjölk", as on Shop.
  def handle_event("add_line", %{"line" => line}, socket) do
    %{current_scope: scope, current_user: user} = socket.assigns

    case Shop.parse_line(line) do
      {"", _quantity, _unit} ->
        {:reply, %{ok: false}, socket}

      {name, quantity, unit} ->
        Shop.add_item(scope, Kitchen.list_id(scope), name, quantity, unit, user.id)
        {:reply, %{ok: true}, read(socket)}
    end
  end

  # Something missing is at home after all, so it's put away there (and ticked on the list).
  def handle_event("have", %{"name" => name}, socket) do
    %{current_scope: scope, current_user: user} = socket.assigns
    {:ok, bought} = Shop.buy(scope, Kitchen.list_id(scope), name, user.id)
    {:reply, %{ok: true}, socket |> assign(undo: {:bought, bought}) |> read()}
  end

  def handle_event("still_there", %{"id" => id}, socket) do
    {:ok, _item} = Pantry.confirm_item(socket.assigns.current_scope, id)
    {:reply, %{ok: true}, read(socket)}
  end

  def handle_event("gone", %{"id" => id}, socket) do
    {:ok, _item} = Pantry.mark_gone(socket.assigns.current_scope, id)
    {:reply, %{ok: true}, read(socket)}
  end

  # ── The stove ─────────────────────────────────────────────────────────────

  # Dinner is served: the dish was cooked today, and what it took, sides and all, leaves the shelf.
  def handle_event("cooked", %{"dish" => dish} = params, socket) do
    scope = socket.assigns.current_scope
    {:ok, id, servings} = Kitchen.from_key(dish)
    recipe = Recipes.get!(scope, id)

    swaps =
      if socket.assigns.lay && socket.assigns.lay.recipe.id == id,
        do: socket.assigns.lay.swaps,
        else: []

    {own, simple} =
      params
      |> Map.get("sides", [])
      |> Enum.split_with(&match?({:ok, _, _}, Kitchen.from_key(&1)))

    uses =
      Kitchen.uses(recipe, servings, swaps, simple) ++
        Enum.flat_map(own, fn key ->
          {:ok, id, servings} = Kitchen.from_key(key)
          scope |> Recipes.get!(id) |> Recipes.uses(servings)
        end)

    :ok = Recipes.record_used(scope, id)
    used = Pantry.use_up(scope, uses)
    # Tomorrow is what's next now, so the note is worth picking again.
    Tore.Home.refresh(scope)

    {:reply, %{gone: for(%{gone: true, name: name} <- used, do: name)},
     socket
     |> assign(undo: {:cooked, %{used: used, recipe: id, was: recipe.last_used_at}})
     |> read()}
  end

  # ── Tore ──────────────────────────────────────────────────────────────────

  # Said in the bar. pi changes the table through its own tools, and the change arrives like any
  # other; its words come in the bubble.
  def handle_event("tell", %{"text" => text}, socket) when text != "" do
    message =
      "From the kitchen screen, which shows the next seven dinners (#{week_line(socket.assigns.scene)}), " <>
        "what's at home and this week's shopping list. Do what is asked with your tools, then say " <>
        "in one or two short sentences what you did: #{text}"

    {:noreply, socket |> clear_flash() |> PiReply.ask(message, gettext("Tore is on it"))}
  end

  def handle_event("tell", _params, socket), do: {:noreply, socket}

  def handle_event("dismiss_pi_reply", _params, socket),
    do: {:noreply, socket |> clear_flash() |> PiReply.dismiss()}

  defp week_line(%{days: days}), do: Enum.map_join(days, "; ", &"#{&1.key}: #{plate_line(&1)}")
  defp plate_line(%{dish: "r" <> _ = key}), do: "recipe #{key |> Kitchen.from_key() |> elem(1)}"
  defp plate_line(%{out: true}), do: "eating out"
  defp plate_line(%{off: true}), do: "no dinner"
  defp plate_line(_day), do: "nothing planned"

  @impl true
  def handle_info({:pi, _session, event}, socket), do: {:noreply, PiReply.event(socket, event)}

  # The plan, the pantry, the list or a recipe changed, here or elsewhere.
  def handle_info({:events, _events}, socket), do: {:noreply, read(socket)}
  def handle_info(:pantry_changed, socket), do: {:noreply, read(socket)}

  def handle_info({:recipe_changed, id}, socket) do
    socket =
      case socket.assigns.lay do
        %{recipe: %{id: ^id}} = lay ->
          assign(socket, lay: %{lay | recipe: Recipes.get!(socket.assigns.current_scope, id)})

        _ ->
          socket
      end

    {:noreply, read(socket)}
  end

  def handle_info(_message, socket), do: {:noreply, socket}

  # Dishes for the table to offer: they join the page's own, so their moves come along, and the
  # answer says which they are.
  defp offer(socket, ids) do
    recipes = Recipes.get_many(socket.assigns.current_scope, ids)
    # In the order asked for, which is best first.
    recipes = for id <- ids, recipe = Enum.find(recipes, &(&1.id == id)), do: recipe
    extra = Enum.uniq_by(recipes ++ socket.assigns.extra, & &1.id) |> Enum.take(12)

    {:reply, %{dishes: Enum.map(recipes, &Kitchen.key(&1, nil))},
     socket |> assign(extra: extra) |> read()}
  end

  defp place_of(scope, date),
    do: {Tore.Streams.plan(scope, Tore.Streams.monday(date)), Tore.Streams.slot_key(date)}

  # Changes days' dinners, keeping them as they were for Ångra.
  defp change_plan(socket, change, dates) do
    scope = socket.assigns.current_scope

    befores =
      dates
      |> Enum.map(&place_of(scope, &1))
      |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
      |> Map.new(fn {plan_id, keys} ->
        {:ok, state} = Planning.load_plan(scope, plan_id)
        {plan_id, Planning.slots_before(state, keys)}
      end)

    case change.(scope) do
      :ok -> {:reply, %{ok: true}, socket |> assign(undo: {:plan, befores}) |> read()}
      {:error, _reason} -> {:reply, %{ok: false}, read(socket)}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <main
      id="kitchen"
      phx-hook="Kitchen"
      phx-update="ignore"
      data-src={~p"/assets/js/kitchen/index.js"}
      data-scene={Jason.encode!(@scene)}
      data-dishes={Jason.encode!(@dishes)}
      data-lay={
        @lay && Jason.encode!(%{dish: Kitchen.key(@lay.recipe, @lay.servings), from: @lay.from})
      }
      data-said={
        Jason.encode!(%{
          text: @pi_reply,
          working: @pi_working,
          note: Phoenix.Flash.get(@flash, :error) || Phoenix.Flash.get(@flash, :info)
        })
      }
      aria-label={gettext("The kitchen")}
      class="tb"
      data-wall
    >
    </main>
    <Layouts.tab_bar socket={@socket} current_user={@current_user} />
    <%!-- What the flash has to say, Tore says in the bubble; this is for a lost connection. --%>
    <Layouts.flash_group flash={%{}} />
    <noscript>
      <ul>
        <li :for={day <- @scene.days}>{day.long}</li>
      </ul>
    </noscript>
    """
  end
end
