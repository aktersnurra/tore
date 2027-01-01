defmodule ToreWeb.KitchenLive do
  @moduledoc """
  The kitchen (Bordet): the week as seven plates on a table, what's at home on the shelf above it,
  the shopping bag on the counter below, and the stove where a dinner is cooked step by step.

  The scene is drawn by the `Kitchen` hook (`assets/js/kitchen/`), which this page hands two
  pieces of JSON: `data-scene`, the table as it stands (`Tore.Kitchen.scene/2`), and
  `data-dishes`, the dishes on it. It moves things at once when they're touched and says what was
  done with an event; the answer is the scene read again, so a change from another phone, from pi
  or from Plan arrives the same way.

  The shop and the shelves are rooms in it, each with an address, `/today?at=shop` and `?at=home`:
  the counter's things lead there, and the browser keeps the address as you walk about
  (`assets/js/kitchen_hook.js`). What they hold as a plain list is `/shop` and `/pantry`.

  `/recipes/:id/cook` is the same page with that dish laid for cooking (`data-lay`), whether it's on
  the plan or not.
  """

  use ToreWeb, :live_view

  on_mount {ToreWeb.Live.Auth, :hears_runs}

  alias Tore.{Kitchen, Pantry, Planning, Recipes, Shop}
  alias Tore.Mcp.TickUndo
  alias Tore.Recipes.Ingredient
  alias ToreWeb.{BeforeCooking, PiReply, ReceiptPhoto}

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
        cooked: nil,
        out: false,
        at: if(params["at"] in ~w(shop home), do: params["at"])
      )
      |> PiReply.init()
      |> ReceiptPhoto.allow(&handle_progress/3)
      |> lay(params)
      |> read()

    if connected?(socket), do: :ok = Kitchen.ask_pictures(scope, socket.assigns.dishes)

    {:ok, socket}
  end

  # Which room you're in is the browser's to know.
  @impl true
  def handle_params(_params, _uri, socket), do: {:noreply, socket}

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

  defp handle_progress(:receipt_photo, entry, socket) do
    {_asked, socket} = ReceiptPhoto.read(socket, entry)
    {:noreply, socket}
  end

  # The scene as it is now. The dishes are a piece of their own, sent again only when one changes.
  defp read(socket) do
    %{current_scope: scope, lay: lay, extra: extra} = socket.assigns
    stock = Kitchen.stock(scope)
    {scene, dishes} = Kitchen.scene(scope, stock)
    laid = if lay, do: [Kitchen.dish(stock, lay.recipe, lay.servings, lay.swaps)], else: []
    extra = for recipe <- extra ++ own_sides(scope), do: Kitchen.dish(stock, recipe, nil)

    assign(socket,
      scene: Map.put(scene, :note, note(socket.assigns.note, scene)),
      dishes: Enum.uniq_by(laid ++ dishes ++ extra, & &1.id)
    )
  end

  # The household's own sides and sauces, offered beside the simple ones when a dinner is laid.
  @own_sides 6
  defp own_sides(scope) do
    ids =
      scope
      |> Recipes.list(type: :component, max_minutes: 60)
      |> Enum.take(@own_sides)
      |> Enum.map(& &1.id)

    Recipes.get_many(scope, ids)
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
    a = Kitchen.place(a)
    b = Kitchen.place(b)
    change_plan(socket, fn scope -> Planning.swap(scope, a, b) end, [a, b])
  end

  def handle_event("serve", %{"day" => day, "dish" => dish}, socket) do
    place = Kitchen.place(day)
    {:ok, id, servings} = Kitchen.from_key(dish)

    change_plan(
      socket,
      fn scope ->
        {plan_id, key} = slot_of(scope, place)
        with {:ok, _events} <- Planning.assign_recipe(scope, plan_id, key, id, servings), do: :ok
      end,
      [place]
    )
  end

  # No dinner that day, or dinner somewhere else. A lunch or a bake is only taken away.
  def handle_event("clear", %{"day" => day, "out" => out}, socket) do
    {_date, meal} = place = Kitchen.place(day)

    change_plan(
      socket,
      fn scope ->
        {plan_id, key} = slot_of(scope, place)

        result =
          cond do
            meal != :dinner -> Planning.remove_recipe(scope, plan_id, key)
            out -> Planning.eat_out(scope, plan_id, key, %{})
            true -> Planning.skip_meal(scope, plan_id, key)
          end

        with {:ok, _events} <- result, do: :ok
      end,
      [place]
    )
  end

  # The days last changed, as they were.
  def handle_event("undo", _params, %{assigns: %{undo: {:plan, befores}}} = socket) do
    scope = socket.assigns.current_scope
    for {plan_id, before} <- befores, do: :ok = Planning.restore_slots(scope, plan_id, before)
    Planning.announce(scope)
    {:reply, %{ok: true}, socket |> assign(undo: nil) |> read()}
  end

  # Dinner wasn't cooked after all: what it used is back, the plate is full, and on its own day.
  def handle_event("undo", _params, %{assigns: %{undo: {:cooked, cooked}}} = socket) do
    scope = socket.assigns.current_scope
    :ok = Pantry.put_back(scope, cooked.used)
    :ok = Recipes.record_used(scope, cooked.recipe, cooked.was)

    for {plan_id, before} <- cooked.befores,
        do: :ok = Planning.restore_slots(scope, plan_id, before)

    if cooked.befores != %{}, do: Planning.announce(scope)
    {:reply, %{ok: true}, socket |> assign(undo: nil) |> read()}
  end

  def handle_event("undo", _params, %{assigns: %{undo: {:bought, bought}}} = socket) do
    :ok = Shop.take_back(socket.assigns.current_scope, bought, socket.assigns.current_user.id)
    {:reply, %{ok: true}, socket |> assign(undo: nil) |> read()}
  end

  # Something at home, put back where and as it was.
  def handle_event("undo", _params, %{assigns: %{undo: {:kept, id, was}}} = socket) do
    :ok = Pantry.restore(socket.assigns.current_scope, id, was)
    {:reply, %{ok: true}, socket |> assign(undo: nil) |> read()}
  end

  # Something taken off the list, back as it stood there.
  def handle_event("undo", _params, %{assigns: %{undo: {:unlisted, item}}} = socket) do
    %{current_scope: scope, current_user: user} = socket.assigns
    {:ok, _events} = Shop.put_back(scope, Kitchen.list_id(scope), item, user.id)
    {:reply, %{ok: true}, socket |> assign(undo: nil) |> read()}
  end

  def handle_event("undo", _params, socket), do: {:reply, %{ok: false}, socket}

  # A few dishes for a day, ranked from the household's recipes; no model is asked.
  def handle_event("choices", %{"day" => day}, socket) do
    on_table = for %{recipe: id} <- socket.assigns.dishes, do: id

    ids =
      socket.assigns.current_scope
      |> choices(Kitchen.place(day))
      |> Enum.reject(&(&1 in on_table))

    offer(socket, Enum.take(ids, 3))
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
    do: {:reply, Kitchen.rack(socket.assigns.current_scope), socket}

  # ── The bag and the shelf ─────────────────────────────────────────────────

  # In the basket: ticked on the list, which puts it away at home. Tapping again takes it back.
  # The browser holds what takes it back (`back`, signed), since this process is gone once its
  # connection is.
  def handle_event("tick", %{"id" => id} = params, socket) do
    %{current_scope: scope, current_user: user} = socket.assigns

    with back when is_binary(back) <- params["back"],
         {:ok, %{on_list: ^id} = bought} <- TickUndo.verify(scope, back) do
      :ok = Shop.take_back(scope, bought, user.id)
      {:reply, %{in: false}, read(socket)}
    else
      _ ->
        case Shop.tick(scope, Kitchen.list_id(scope), id, user.id) do
          {:ok, bought} ->
            {:reply, %{in: true, back: TickUndo.sign(scope, bought)}, read(socket)}

          {:error, :not_on_list} ->
            {:reply, %{in: true}, read(socket)}
        end
    end
  end

  def handle_event("add_items", %{"names" => names}, socket) do
    %{current_scope: scope, current_user: user} = socket.assigns
    list_id = Kitchen.list_id(scope)

    for name <- Shop.not_on_list(scope, list_id, names),
        do: Shop.add_item(scope, list_id, name, nil, nil, user.id)

    {:reply, %{ok: true}, read(socket)}
  end

  # Off it again, by name: what was just put there.
  def handle_event("off_list", %{"names" => names}, socket) do
    %{current_scope: scope, current_user: user, scene: scene} = socket.assigns
    keys = Enum.map(names, &Ingredient.to_key/1)

    for %{id: id, name: name} <- scene.bag,
        Ingredient.to_key(name) in keys,
        do: {:ok, _} = Shop.remove_item(scope, Kitchen.list_id(scope), id, user.id)

    {:reply, %{ok: true}, read(socket)}
  end

  # Written on the bag: "2 l mjölk", as on Shop. The answer says where it stands, whether it stood
  # there before (then with the amount now given), and what there is of it at home.
  def handle_event("add_line", %{"line" => line}, socket) do
    %{current_scope: scope, current_user: user} = socket.assigns
    list_id = Kitchen.list_id(scope)

    case Shop.parse_line(line) do
      {"", _quantity, _unit} ->
        {:reply, %{ok: false}, socket}

      {name, quantity, unit} ->
        {:ok, events} = Shop.add_item(scope, list_id, name, quantity, unit, user.id)
        socket = read(socket)
        item = Enum.find(socket.assigns.scene.bag, &(name_of(&1) == name_of(%{name: name})))

        if events == [] and item != nil and quantity != nil,
          do: {:ok, _} = Shop.set_quantity(scope, list_id, item.id, quantity, unit, user.id)

        {:reply,
         %{
           ok: true,
           id: item && item.id,
           name: name,
           new: events != [],
           home: Kitchen.home(scope, name)
         }, read(socket)}
    end
  end

  # What a name being written could be, from what the household has had. No model is asked.
  def handle_event("suggest", %{"text" => text}, socket) do
    {name, _quantity, _unit} = Shop.parse_line(text)

    foods =
      for food <- Kitchen.suggest(socket.assigns.current_scope, name),
          # The whole line, with the amount already written: "2 l mjö" is "2 l mjölk".
          do: Map.put(food, :line, String.replace_suffix(text, name, food.name))

    {:reply, %{foods: foods}, socket}
  end

  # A label on the shelf turned over: how much, what for, and whether there's some at home.
  def handle_event("label", %{"id" => id}, socket),
    do: {:reply, Kitchen.label(socket.assigns.current_scope, id) || %{}, socket}

  def handle_event("amount", %{"id" => id, "by" => by}, socket) when by in [-1, 1] do
    %{current_scope: scope, current_user: user} = socket.assigns
    _ = Shop.step_quantity(scope, Kitchen.list_id(scope), id, by, user.id)
    {:reply, Kitchen.label(scope, id) || %{}, read(socket)}
  end

  def handle_event("unlist", %{"id" => id}, socket) do
    %{current_scope: scope, current_user: user} = socket.assigns
    {:ok, %{items: items}} = Shop.load_list(scope, Kitchen.list_id(scope))

    case items[id] do
      nil ->
        {:reply, %{ok: false}, read(socket)}

      item ->
        {:ok, _} = Shop.remove_item(scope, Kitchen.list_id(scope), id, user.id)
        {:reply, %{ok: true}, socket |> assign(undo: {:unlisted, item}) |> read()}
    end
  end

  # The slip on the shop's counter, pulled out.
  def handle_event("till", _params, socket),
    do: {:reply, Kitchen.till(socket.assigns.current_scope), socket}

  def handle_event("validate_upload", _params, socket), do: {:noreply, socket}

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

  def handle_event("gone", %{"id" => id}, socket),
    do: change_kept(socket, id, &Pantry.mark_gone(&1, id))

  # Carried from one place to another: into the freezer it keeps, out of it it doesn't.
  def handle_event("move", %{"id" => id, "place" => place}, socket),
    do: change_kept(socket, id, &Pantry.move(&1, id, place))

  # Its own note: how much there is and its date, changed there.
  def handle_event("kept", %{"id" => id}, socket) do
    case Pantry.fetch_item(socket.assigns.current_scope, id) do
      {:ok, item} -> {:reply, Kitchen.kept(item), socket}
      {:error, :not_found} -> {:reply, %{}, read(socket)}
    end
  end

  def handle_event("left", %{"id" => id, "by" => by}, socket) when by in [-1, 1] do
    change_note(socket, id, fn scope, item ->
      Pantry.set_left(scope, id, Pantry.left_after(item, by), item.unit)
    end)
  end

  def handle_event("best_before", %{"id" => id, "date" => date}, socket) do
    date = if date != "", do: Date.from_iso8601!(date)
    change_note(socket, id, fn scope, _item -> Pantry.set_expiry(scope, id, date) end)
  end

  # ── The stove ─────────────────────────────────────────────────────────────

  # Dinner is served: the dish was cooked today, and what it took, sides and all, leaves the shelf.
  # What was only warmed took its share when it was cooked.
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

    taken = if params["warmed"], do: [], else: Kitchen.uses(recipe, servings, swaps)

    uses =
      taken ++
        Kitchen.side_uses(simple) ++
        Enum.flat_map(own, fn key ->
          {:ok, id, servings} = Kitchen.from_key(key)
          scope |> Recipes.get!(id) |> Recipes.uses(servings)
        end)

    befores = plate_up(socket, params["day"], id)
    :ok = Recipes.record_used(scope, id)
    used = Pantry.use_up(scope, uses)
    # Tomorrow is what's next now, so the note is worth picking again.
    Tore.Home.refresh(scope)

    {:reply, %{gone: for(%{gone: true, name: name} <- used, do: name)},
     socket
     |> assign(
       undo: {:cooked, %{used: used, recipe: id, was: recipe.last_used_at, befores: befores}}
     )
     |> read()}
  end

  # ── Tore ──────────────────────────────────────────────────────────────────

  # Said in the bar. pi changes the table through its own tools, and the change arrives like any
  # other; its words come in the bubble.
  def handle_event("tell", %{"text" => text}, socket) when text != "" do
    message =
      "From the kitchen screen, which shows the next seven dinners (#{week_line(socket.assigns.scene)}), " <>
        "any lunches and baking, what's at home and this week's shopping list. Do what is asked with your tools, then say " <>
        "in one or two short sentences what you did: #{text}"

    {:noreply,
     socket
     |> clear_flash()
     |> assign(:out, Tore.Pi.check(socket.assigns.current_scope) != :ok)
     |> PiReply.ask(message, gettext("Tore is on it"))}
  end

  def handle_event("tell", _params, socket), do: {:noreply, socket}

  def handle_event("dismiss_pi_reply", _params, socket),
    do: {:noreply, socket |> clear_flash() |> PiReply.dismiss()}

  defp week_line(%{days: days, bakes: bakes}) do
    dinners =
      for day <- days,
          lunch = if(day.lunch, do: ", lunch #{recipe_line(day.lunch.dish)}", else: ""),
          do: "#{day.key}: #{plate_line(day)}#{lunch}"

    baking = for bake <- bakes, do: "baking on #{bake.day}: #{recipe_line(bake.dish)}"
    Enum.join(dinners ++ baking, "; ")
  end

  defp recipe_line(key), do: "recipe #{key |> Kitchen.from_key() |> elem(1)}"

  defp plate_line(%{dish: "r" <> _ = key}), do: recipe_line(key)
  defp plate_line(%{out: true}), do: "eating out"
  defp plate_line(%{off: true}), do: "no dinner"
  defp plate_line(_day), do: "nothing planned"

  @impl true
  def handle_info({:pi, _session, event}, socket), do: {:noreply, PiReply.event(socket, event)}

  # The plan, the pantry or the list changed, here or elsewhere, or a receipt was logged or undone,
  # which is what the week has cost.
  def handle_info({:events, _events}, socket), do: {:noreply, read_changes(socket)}
  def handle_info(:pantry_changed, socket), do: {:noreply, read_changes(socket)}
  def handle_info({:run_changed, _run}, socket), do: {:noreply, read_changes(socket)}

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

  # One thing done is often several changes (a tick is one of the list and one of the pantry): the
  # scene is read once for all that have come in.
  defp read_changes(socket) do
    receive do
      {:events, _events} -> read_changes(socket)
      :pantry_changed -> read_changes(socket)
      {:run_changed, _run} -> read_changes(socket)
    after
      0 -> read(socket)
    end
  end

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

  # Something to bake: starred first, then what it's been longest since.
  defp choices(scope, {_date, :bake}) do
    scope
    |> Recipes.list(type: :baking)
    |> Enum.sort_by(&{!&1.favorite, &1.last_used_at && DateTime.to_unix(&1.last_used_at)})
    |> Enum.map(& &1.id)
  end

  defp choices(scope, place) do
    {plan_id, key} = slot_of(scope, place)
    {:ok, ranked} = Planning.suggest_recipes_for_slot(scope, plan_id, key, limit: 9)
    Enum.map(ranked, & &1.recipe.id)
  end

  # Changes something at home, keeping it as it was for Ångra.
  defp change_kept(socket, id, change) do
    scope = socket.assigns.current_scope

    with {:ok, item} <- Pantry.fetch_item(scope, id),
         was = Pantry.snapshot(scope, item),
         {:ok, _item} <- change.(scope) do
      {:reply, %{ok: true}, socket |> assign(undo: {:kept, id, was}) |> read()}
    else
      # It went away on another phone meanwhile.
      _ -> {:reply, %{ok: false}, read(socket)}
    end
  end

  # Changes something from its own note, and answers with what the note says then.
  defp change_note(socket, id, change) do
    scope = socket.assigns.current_scope

    with {:ok, item} <- Pantry.fetch_item(scope, id),
         {:ok, item} <- change.(scope, item) do
      {:reply, Kitchen.kept(item), read(socket)}
    else
      _ -> {:reply, %{}, read(socket)}
    end
  end

  defp name_of(%{name: name}), do: name |> String.trim() |> String.downcase()

  defp slot_of(scope, {date, meal}),
    do: {Tore.Streams.plan(scope, Tore.Streams.monday(date)), Tore.Streams.slot_key(date, meal)}

  # What was cooked is eaten today, so another day's dinner or buns come to today. A lunch is often
  # made the evening before, and so is a second dinner, when today's is eaten: those keep their day,
  # and are ready when it comes. Says what the plan was, for Ångra.
  defp plate_up(_socket, nil, _recipe_id), do: %{}

  defp plate_up(%{assigns: %{scene: scene, current_scope: scope}}, day, recipe_id) do
    {date, meal} = place = Kitchen.place(day)
    {plan_id, key} = slot_of(scope, place)
    {:ok, plan} = Planning.load_plan(scope, plan_id)
    today = Tore.Clock.today()
    first = hd(scene.days)
    eaten? = first.key != Date.to_iso8601(today) or first.done != nil

    cond do
      Date.compare(date, today) != :gt or get_in(plan.slots, [key, :recipe_id]) != recipe_id ->
        %{}

      meal == :lunch or eaten? ->
        befores = befores(scope, [place])
        {:ok, _events} = Planning.mark_made(scope, plan_id, key)
        befores

      true ->
        befores = befores(scope, [place, {today, meal}])
        :ok = Planning.bring_to(scope, place, today)
        befores
    end
  end

  # Changes places on the plan, keeping them as they were for Ångra.
  defp change_plan(socket, change, places) do
    scope = socket.assigns.current_scope
    befores = befores(scope, places)

    case change.(scope) do
      :ok -> {:reply, %{ok: true}, socket |> assign(undo: {:plan, befores}) |> read()}
      {:error, _reason} -> {:reply, %{ok: false}, read(socket)}
    end
  end

  defp befores(scope, places) do
    places
    |> Enum.map(&slot_of(scope, &1))
    |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
    |> Map.new(fn {plan_id, keys} ->
      {:ok, state} = Planning.load_plan(scope, plan_id)
      {plan_id, Planning.slots_before(state, keys)}
    end)
  end

  # What pi wrote as markdown, as it's said in a bubble: the words, with a list's lines on lines of
  # their own.
  defp spoken(markdown) do
    markdown
    |> String.replace(~r/\[([^\]]+)\]\([^)]*\)/, "\\1")
    |> String.replace(~r/\*\*|__|`|^\#+ /m, "")
    |> String.replace(~r/^\s*[-*] /m, "• ")
    |> String.replace(~r/\n\s*\n/, "\n")
  end

  @impl true
  def render(assigns) do
    ~H"""
    <main
      id="kitchen"
      phx-hook="Kitchen"
      phx-update="ignore"
      data-scene={Jason.encode!(@scene)}
      data-dishes={Jason.encode!(@dishes)}
      data-at={@at}
      data-lay={
        @lay && Jason.encode!(%{dish: Kitchen.key(@lay.recipe, @lay.servings), from: @lay.from})
      }
      data-said={
        Jason.encode!(%{
          text: @pi_reply && spoken(@pi_reply),
          working: @pi_working,
          out: @out,
          note: Phoenix.Flash.get(@flash, :error) || Phoenix.Flash.get(@flash, :info)
        })
      }
      aria-label={gettext("The kitchen")}
      class="tb"
    >
    </main>
    <%!-- Opened by the shop's counter, which can't hold it: the scene's own markup is the hook's. --%>
    <form id="receipt-photo-form" phx-change="validate_upload" hidden>
      <.live_file_input upload={@uploads.receipt_photo} />
    </form>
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
