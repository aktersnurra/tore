defmodule Tore.Kitchen do
  @moduledoc """
  What the kitchen on screen (Bordet, `ToreWeb.KitchenLive`) shows, read from the plan, the pantry,
  the week's list and the recipes: seven plates on a table, with a smaller one for a lunch, what's
  baked, the shelf, the bag and the dishes with how they are cooked. Plain maps for JSON; `assets/js/kitchen/table.js` lays them out.

  Nothing here is stored. The table is another view of the same plan as Plan, the shelf of the same
  pantry as Hemma, and the bag of the same list as Shop.
  """

  use Gettext, backend: ToreWeb.Gettext

  import Ecto.Query, only: [from: 2]

  alias Tore.{
    Budget,
    Costs,
    Deals,
    Money,
    Pantry,
    PictureBank,
    Planning,
    Recipes,
    Repo,
    Scope,
    Shop,
    Streams
  }

  alias Tore.Pantry.{Icons, Lasts, PantryItem}
  alias Tore.Planning.State
  alias Tore.Recipes.{Ingredient, Moves, Recipe}

  @days 7

  @typedoc "A swap settled before cooking: `use` stands in for `for` (`ToreWeb.BeforeCooking`)."
  @type swap :: %{for: String.t(), use: String.t(), note: String.t() | nil}

  # What goes with dinner that every kitchen can make. How they're cooked is in
  # `assets/js/kitchen/sides.js`; what they take is here, to say what isn't at home and to use it up.
  @sides %{
    "pressgurka" => ["gurka", "ättika", "socker", "persilja"],
    "gronsallad" => ["sallad", "gurka", "tomat"],
    "vitloksbrod" => ["baguette", "smör", "vitlök", "persilja"],
    "morotter" => ["morot", "honung"],
    "kokris" => ["ris"],
    "smulpaj" => ["äpple", "havregryn", "vetemjöl", "socker", "smör"]
  }

  @doc """
  The first plate's day: today, and tomorrow once the evening is over (`:evening_over`, 21:00),
  since that is what can still be sorted out.
  """
  @spec first_day() :: Date.t()
  def first_day do
    now = Tore.Clock.now()
    today = NaiveDateTime.to_date(now)

    if now.hour >= Application.get_env(:tore, :evening_over, 21),
      do: Date.add(today, 1),
      else: today
  end

  @typedoc "What's at home, as rows and as `Tore.Pantry.at_home/2` reads them, and what's left on the list."
  @type stock :: %{kept: [PantryItem.t()], held: Pantry.held(), bag: [map()]}

  @doc "What every dish on a table is held against, read once for them all (`scene/2`, `dish/4`)."
  @spec stock(Scope.t()) :: stock()
  def stock(%Scope{} = scope) do
    kept = Pantry.list_kept(scope)
    %{kept: kept, held: kept |> Pantry.usable() |> Pantry.held(), bag: bag(scope)}
  end

  @doc "The table, the shelf, the bag, the week's money and what the sides lack, with the dishes on the table."
  @spec scene(Scope.t(), stock()) :: {scene :: map(), dishes :: [map()]}
  def scene(%Scope{} = scope, stock) do
    dates = Enum.map(0..(@days - 1), &Date.add(first_day(), &1))
    slots = slots(scope, dates)

    recipes =
      for {_date, on} <- slots,
          %{recipe_id: id} when not is_nil(id) <- [on.dinner, on.lunch, on.bake],
          uniq: true,
          do: id

    recipes = scope |> Recipes.get_many(recipes) |> Map.new(&{&1.id, &1})
    days = Enum.map(dates, &day(&1, slots[&1], recipes))

    dishes =
      for date <- dates,
          slot <- [slots[date].dinner, slots[date].lunch, slots[date].bake],
          recipe = planned(slot, recipes),
          uniq: true,
          do: dish(stock, recipe, slot.servings)

    {%{
       days: days,
       bakes: for(date <- dates, bake = bake(date, slots[date].bake, recipes), do: bake),
       shelf: shelf(stock.kept),
       bag: stock.bag,
       money: money(scope),
       sides: sides_missing(stock.held)
     }, dishes}
  end

  @doc """
  Has Jev pick pictures for what `dishes` (from `scene/2`) take that has none, in the background:
  they arrive as a change of the pantry.
  """
  @spec ask_pictures(Scope.t(), [map()]) :: :ok
  def ask_pictures(%Scope{} = scope, dishes) do
    recipes = Recipes.get_many(scope, Enum.map(dishes, & &1.recipe))

    Lasts.icons_later(
      scope,
      for(recipe <- recipes, ri <- recipe.recipe_ingredients, uniq: true, do: ri.ingredient_id)
    )
  end

  # What's planned on each date, from the one or two weeks' plans they're in.
  defp slots(scope, dates) do
    plans = Planning.load_plans(scope, dates |> Enum.map(&Streams.monday/1) |> Enum.uniq())

    Map.new(dates, fn date ->
      plan = plans[Streams.monday(date)]

      {date,
       %{
         dinner: plan.slots[Streams.slot_key(date)],
         lunch: plan.slots[Streams.slot_key(date, :lunch)],
         bake: plan.slots[Streams.slot_key(date, :bake)],
         lunch_day: State.lunch_day?(plan, date)
       }}
    end)
  end

  # The recipe a slot holds, unless that meal is skipped or there is none.
  defp planned(nil, _recipes), do: nil
  defp planned(%{skipped: true}, _recipes), do: nil
  defp planned(%{recipe_id: id}, recipes), do: id && recipes[id]

  defp day(date, %{dinner: slot} = on, recipes) do
    recipe = planned(slot, recipes)
    today = Tore.Clock.today()

    %{
      key: place_key({date, :dinner}),
      flag: flag(date, today),
      name: name(date, today),
      long: ToreWeb.Dates.long(date),
      dish: if(recipe, do: key(recipe, slot.servings)),
      out: State.eating_out?(slot),
      off: !!(slot && slot.skipped && not State.eating_out?(slot)),
      done: cooked(recipe, date, today),
      made: made?(recipe, slot),
      lunch: plate(on.lunch, planned(on.lunch, recipes), date, today),
      # A plate for lunch is set out on these, empty; any day can have one.
      lunch_day: on.lunch_day
    }
  end

  defp plate(_slot, nil, _date, _today), do: nil

  defp plate(slot, recipe, date, today),
    do: %{
      dish: key(recipe, slot.servings),
      done: cooked(recipe, date, today),
      made: made?(recipe, slot)
    }

  # What's baked stands on its own, with the day it's for: buns are nobody's dinner.
  defp bake(date, slot, recipes) do
    today = Tore.Clock.today()

    with %{} = plate <- plate(slot, planned(slot, recipes), date, today),
         do:
           Map.merge(plate, %{
             key: place_key({date, :bake}),
             day: Date.to_iso8601(date),
             flag: flag(date, today),
             name: name(date, today)
           })
  end

  @doc "A place on the plan as the scene names it: a date, and its lunch or baking after it."
  @spec place_key(Planning.place()) :: String.t()
  def place_key({date, :dinner}), do: Date.to_iso8601(date)
  def place_key({date, meal}), do: "#{Date.to_iso8601(date)}-#{meal}"

  @doc "The place a scene's name stands for."
  @spec place(String.t()) :: Planning.place()
  def place(<<date::binary-size(10), "-lunch">>), do: {Date.from_iso8601!(date), :lunch}
  def place(<<date::binary-size(10), "-bake">>), do: {Date.from_iso8601!(date), :bake}
  def place(date), do: {Date.from_iso8601!(date), :dinner}

  # When today's dish was cooked, in milliseconds as JavaScript counts them: the table serves it, and
  # clears it once it has been eaten.
  defp cooked(%Recipe{last_used_at: %DateTime{} = at}, today, today),
    do: if(Tore.Clock.date_of(at) == today, do: DateTime.to_unix(at, :millisecond))

  defp cooked(_recipe, _date, _today), do: nil

  # Cooked on an earlier day, for this one: it only has to be warmed.
  defp made?(recipe, slot), do: recipe != nil and slot.leftover

  defp flag(date, today) do
    case Date.diff(date, today) do
      0 -> gettext("Tonight")
      1 -> gettext("Tomorrow")
      _ -> date |> ToreWeb.Dates.weekday() |> String.slice(0, 3)
    end
  end

  # The day in the middle of a sentence: "i kväll", "i morgon", "på lördag".
  defp name(date, today) do
    case Date.diff(date, today) do
      0 -> gettext("tonight")
      1 -> gettext("tomorrow")
      _ -> gettext("on %{day}", day: ToreWeb.Dates.weekday_in_sentence(date))
    end
  end

  # ── Dishes ────────────────────────────────────────────────────────────────

  @doc "A dish's name on the table: the recipe for so many, since the amounts differ."
  @spec key(Recipe.t(), pos_integer() | nil) :: String.t()
  def key(%Recipe{id: id} = recipe, servings), do: "r#{id}x#{servings || servings(recipe)}"

  @doc "The recipe and servings a dish's name stands for; `:error` for anything else."
  @spec from_key(term()) :: {:ok, integer(), pos_integer()} | :error
  def from_key("r" <> rest) do
    with [id, servings] <- String.split(rest, "x"),
         {id, ""} <- Integer.parse(id),
         {servings, ""} when servings in 1..24 <- Integer.parse(servings) do
      {:ok, id, servings}
    else
      _ -> :error
    end
  end

  def from_key(_key), do: :error

  @doc "How many a recipe is for when nobody has said."
  @spec servings(Recipe.t()) :: pos_integer()
  def servings(%Recipe{base_servings: servings}), do: servings || 4

  @doc """
  A recipe as the table and the stove read it: what it takes and whether it's at home, how it looks,
  and its moves. `swaps` puts other things in place of some.
  """
  @spec dish(stock(), Recipe.t(), pos_integer() | nil, [swap()]) :: map()
  def dish(stock, %Recipe{} = recipe, servings, swaps \\ []) do
    servings = servings || servings(recipe)
    listed = Enum.map(stock.bag, &Ingredient.to_key(&1.name))
    home = Pantry.at_home(stock.held, names(recipe))
    unsure = Map.new(home.unsure, &{&1.name, &1.id})

    moves = recipe |> Moves.for_recipe(servings) |> swapped(swaps)

    recipe
    |> face(servings)
    |> Map.merge(%{
      parts:
        for ri <- recipe.recipe_ingredients do
          name = ri.ingredient.name
          swap = Enum.find(swaps, &same?(&1.for, name))

          state =
            cond do
              swap -> "home"
              name in home.missing and Ingredient.to_key(name) in listed -> "listed"
              name in home.missing -> "missing"
              Map.has_key?(unsure, name) -> "unsure"
              true -> "home"
            end

          [
            (swap && Icons.guess(swap.use)) || icon(ri),
            amount(ri, recipe, servings),
            if(swap, do: swap.use, else: name),
            state,
            unsure[name],
            Icons.kind(icon(ri))
          ]
        end,
      moves: moves,
      # What it's cooked with that isn't among the pictures the stove came with.
      cuts: PictureBank.cuts(foods(moves) ++ Enum.map(recipe.recipe_ingredients, &icon/1))
    })
  end

  defp foods(moves),
    do:
      for(
        %{"steps" => steps} <- moves,
        step <- steps,
        food <- List.wrap(step["food"]),
        uniq: true,
        do: food
      )

  @doc "A recipe as a plate on the rack: what it's called and how it looks, and not how it's made."
  @spec face(Recipe.t(), pos_integer() | nil) :: map()
  def face(%Recipe{} = recipe, servings \\ nil) do
    %{
      id: key(recipe, servings),
      recipe: recipe.id,
      name: recipe.title,
      min: (recipe.prep_time_minutes || 0) + (recipe.cook_time_minutes || 0),
      servings: servings || servings(recipe),
      side: recipe.recipe_type == :component,
      type: recipe.recipe_type,
      star: recipe.favorite,
      art: art(recipe),
      draw: recipe.drawing,
      own: is_binary(recipe.moves)
    }
  end

  @doc "Every recipe as a plate, starred first, and the `cuts` their sketches need, as in `dish/4`."
  @spec rack(Scope.t()) :: %{dishes: [map()], cuts: map()}
  def rack(%Scope{} = scope) do
    ids = scope |> Recipes.list(sort: :alphabetical) |> Enum.map(& &1.id)

    dishes =
      scope
      |> Recipes.get_many(ids)
      |> Enum.sort_by(&{!&1.favorite, String.downcase(&1.title)})
      |> Enum.map(&face/1)

    %{dishes: dishes, cuts: cuts(for %{draw: nil, art: art} <- dishes, do: art)}
  end

  @doc """
  What to sketch a dish from until pi or your own Claude has drawn it, for every recipe without a
  drawing: its foods' pictures by the recipe's id, and their `cuts` as in `dish/4`. The pages ask
  for it once (`dish_sketch.js`).
  """
  @spec undrawn(Scope.t()) :: %{art: %{integer() => [String.t()]}, cuts: map()}
  def undrawn(%Scope{} = scope) do
    ids =
      Repo.all(from(r in Recipe, where: is_nil(r.drawing), select: r.id), Scope.repo_opts(scope))

    art = scope |> Recipes.get_many(ids) |> Map.new(&{&1.id, art(&1)})
    %{art: art, cuts: cuts(Map.values(art))}
  end

  defp cuts(foods), do: foods |> Enum.concat() |> Enum.uniq() |> PictureBank.cuts()

  # A dish's foods, as pictures: what the dish is, before what it's cooked with.
  @basics ~w(water salt spices olive_oil butter sugar flour jar vinegar soy garlic lemon lime wine)

  defp art(recipe) do
    icons = recipe.recipe_ingredients |> Enum.map(&Icons.kind(icon(&1))) |> Enum.uniq()
    {basics, food} = Enum.split_with(icons, &(&1 in @basics))
    food ++ basics
  end

  defp icon(%{ingredient: of}), do: Icons.shown(of.icon, of.category, of.name)

  defp amount(ri, recipe, servings) do
    quantity = Recipes.scale_quantity(ri.quantity, recipe.base_servings, servings)
    Shop.amount_label(%{quantity: quantity, unit: ri.unit}) || ""
  end

  defp swapped(parts, []), do: parts

  defp swapped(parts, swaps) do
    for part <- parts do
      Map.update!(part, "steps", fn steps ->
        for step <- steps,
            do: Map.update!(step, "text", &Enum.reduce(swaps, &1, fn s, t -> swap_text(s, t) end))
      end)
    end
  end

  @doc """
  A step's words with the swap in place: the whole word goes, so "vitlöken" becomes
  "vitlökspulver" and not "vitlökspulveren".
  """
  @spec swap_text(swap(), String.t() | nil) :: String.t() | nil
  def swap_text(swap, text) when is_binary(text),
    do: Regex.replace(~r/(?<!\p{L})#{Regex.escape(swap.for)}\p{L}*/iu, text, fn _ -> swap.use end)

  def swap_text(_swap, text), do: text

  @doc "What cooking `recipe` takes, with a swap's food in place of what it stands for."
  @spec uses(Recipe.t(), pos_integer(), [swap()]) :: [Pantry.use()]
  def uses(recipe, servings, swaps) do
    for use <- Recipes.uses(recipe, servings) do
      case Enum.find(swaps, &same?(&1.for, use.name)) do
        nil -> use
        # A swap's amount is words, so it counts as used up.
        swap -> %{name: swap.use, quantity: nil, unit: nil}
      end
    end
  end

  @doc "What the simple sides made beside a dinner take."
  @spec side_uses([String.t()]) :: [Pantry.use()]
  def side_uses(sides) do
    for side <- sides,
        name <- Map.get(@sides, side, []),
        do: %{name: name, quantity: nil, unit: nil}
  end

  defp same?(a, b), do: String.downcase(a) == String.downcase(b)

  # ── The shelf ─────────────────────────────────────────────────────────────

  # Everything at home. What goes off soonest lies first, then what Tore isn't sure is left, then
  # what was seen last; the scene has room for the first few and keeps the rest in the cupboard.
  defp shelf(kept) do
    now = DateTime.utc_now()
    today = Tore.Clock.today()

    kept
    |> Enum.map(&{&1, PantryItem.effective_belief(&1, now, today)})
    |> Enum.reject(fn {_item, belief} -> belief == :missing end)
    |> Enum.sort_by(fn {item, belief} -> rank(item, belief, today) end)
    |> Enum.map(fn {item, belief} ->
      %{
        id: item.id,
        name: item.name,
        icon:
          Icons.shown(
            item.ingredient && item.ingredient.icon,
            PantryItem.section(item),
            item.name
          ),
        amount: Shop.amount_label(item) || "",
        place: PantryItem.kept_in(item),
        soon: soon(item.expires_at, today),
        days: item.expires_at && Date.diff(item.expires_at, today),
        unsure: belief == :uncertain
      }
    end)
  end

  defp rank(item, belief, today) do
    days = if item.expires_at, do: Date.diff(item.expires_at, today), else: 1_000

    {
      if(days <= 3, do: days, else: 4),
      if(PantryItem.kept_in(item) in ~w(fridge produce), do: 0, else: 1),
      if(belief == :uncertain, do: 0, else: 1),
      -DateTime.to_unix(item.last_seen_at || ~U[2000-01-01 00:00:00Z]),
      item.id
    }
  end

  defp soon(nil, _today), do: nil

  defp soon(date, today) do
    case Date.diff(date, today) do
      days when days < 0 -> gettext("past its date")
      0 -> gettext("today")
      1 -> gettext("tomorrow")
      days when days <= 3 -> gettext("%{count} days left", count: days)
      _ -> nil
    end
  end

  # ── The bag ───────────────────────────────────────────────────────────────

  # This week's list, still to buy, in the order the household walks its store.
  defp bag(scope) do
    {:ok, %{items: items}} = Shop.load_list(scope, list_id(scope))
    left = for {id, item} <- items, !item.checked, do: Map.put(item, :id, id)
    names = Enum.map(left, & &1.name)
    icons = icons(scope, names)
    deals = Deals.on_offer(scope, names)
    # A price is only true in its own store, so the tag names it when the household has several.
    several? = length(Deals.list_stores(scope)) > 1

    for {section, items} <- Shop.by_section(left, Shop.Walk.order(scope)), item <- items do
      %{
        id: item.id,
        name: item.name,
        icon: icon(icons, item.name, item[:section]),
        amount: Shop.amount_label(item) || "",
        aisle: section,
        deal: offer(deals[Ingredient.to_key(item.name)], several?)
      }
    end
  end

  defp offer(nil, _several?), do: nil

  defp offer(deal, several?),
    do: %{price: Deals.Deal.tag(deal), store: if(several?, do: short(deal.store))}

  # "ICA Supermarket Danvikstull" is "ICA Danvikstull" on a small tag.
  defp short(store),
    do: String.replace(store, ~r/\s(Supermarket|Kvantum|Nära|Maxi|Stormarknad)(?=\s)/u, "")

  @typep picks :: %{String.t() => {pick :: String.t() | nil, category :: String.t() | nil}}

  @doc """
  What Tore knows of the pictures of what the household has bought or cooked with before, by key,
  for `icon/3`.
  """
  @spec icons(Scope.t(), [String.t()]) :: picks()
  def icons(%Scope{} = scope, names) do
    keys = Enum.map(names, &Ingredient.to_key/1)

    from(i in Ingredient, where: i.key in ^keys, select: {i.key, {i.icon, i.category}})
    |> Repo.all(Scope.repo_opts(scope))
    |> Map.new()
  end

  @doc "The picture of `name`, which is in `section` of the shop when nothing else is known of it."
  @spec icon(picks(), String.t(), atom() | String.t() | nil) :: String.t()
  def icon(icons, name, section \\ nil) do
    {pick, category} = Map.get(icons, Ingredient.to_key(name), {nil, nil})
    Icons.shown(pick, category || to_string(section), name)
  end

  @doc """
  What the label of something on the list says when it's turned over: its amount and whether that
  can go down, the meal it's for, and how much of it is at home already (`home/2`). `nil` when it's
  no longer on the list.
  """
  @spec label(Scope.t(), String.t()) :: map() | nil
  def label(%Scope{} = scope, item_id) do
    {:ok, %{items: items}} = Shop.load_list(scope, list_id(scope))

    with %{name: name} = item <- items[item_id] do
      meal =
        Shop.meals_for(scope, this_week(), Tore.Clock.today())[Ingredient.to_key(name)]

      %{
        amount: Shop.amount_label(item) || "",
        less: Shop.can_step_down?(item),
        meal: meal && for_meal(meal),
        basic: !!item[:basic],
        home: home(scope, name)
      }
    end
  end

  @doc "The meal something is bought for, as `Tore.Shop.meals_for/3` gives it: \"for Tuesday's tacos\"."
  @spec for_meal(%{date: Date.t(), title: String.t()}) :: String.t()
  def for_meal(%{date: date, title: <<first::utf8, rest::binary>>}) do
    dish = String.downcase(<<first::utf8>>) <> rest

    if date == Tore.Clock.today(),
      do: gettext("for tonight's %{dish}", dish: dish),
      else: gettext("for %{day} %{dish}", day: ToreWeb.Dates.weekday_possessive(date), dish: dish)
  end

  @doc "How much of `name` is at home: \"400 g\", \"\" when nobody has said, `nil` when there's none."
  @spec home(Scope.t(), String.t()) :: String.t() | nil
  def home(%Scope{} = scope, name) do
    key = Ingredient.to_key(name)
    rows = for row <- Pantry.list_usable(scope), Ingredient.to_key(row.name) == key, do: row

    if rows != [],
      do: rows |> Enum.map(&Shop.amount_label/1) |> Enum.reject(&is_nil/1) |> Enum.join(" + ")
  end

  @doc """
  What `text`, on its way onto the list, could be: foods the household has had before whose name or
  a word in it starts so. Each says whether it's on the list or at home already.
  """
  @spec suggest(Scope.t(), String.t()) :: [map()]
  def suggest(%Scope{} = scope, text) do
    key = Ingredient.to_key(text)

    if key == "" do
      []
    else
      found =
        Repo.all(
          from(i in Ingredient,
            where: like(i.key, ^"#{key}%") or like(i.key, ^"%\\_#{key}%"),
            order_by: [desc: like(i.key, ^"#{key}%"), asc: fragment("length(?)", i.name)],
            limit: 4,
            select: {i.name, i.icon, i.category}
          ),
          Scope.repo_opts(scope)
        )

      {:ok, %{items: items}} = Shop.load_list(scope, list_id(scope))
      listed = for {_id, item} <- items, !item.checked, do: Ingredient.to_key(item.name)
      %{have: have} = Pantry.at_home(scope, Enum.map(found, &elem(&1, 0)))

      for {name, icon, category} <- found,
          do: %{
            name: name,
            icon: Icons.shown(icon, category, name),
            listed: Ingredient.to_key(name) in listed,
            home: name in have
          }
    end
  end

  @doc "Something at home, for its own note: how much, whether that can go down, and its date."
  @spec kept(PantryItem.t()) :: map()
  def kept(%PantryItem{} = item) do
    %{
      amount: Shop.amount_label(item) || "",
      less: Decimal.gt?(Pantry.left_after(item, -1), 0),
      date: item.expires_at && Date.to_iso8601(item.expires_at)
    }
  end

  @doc "The list the bag is: this week's, as on Shop."
  @spec list_id(Scope.t()) :: String.t()
  def list_id(%Scope{} = scope), do: Streams.shop_list(scope, this_week())

  # ── The till ──────────────────────────────────────────────────────────────

  # What this week has cost so far against its budget, for the slip on the shop's counter.
  defp money(scope) do
    week = this_week()
    paid = Costs.spent_in_week(scope, week)
    budget = Budget.amount(scope, week)

    %{
      paid: paid && Money.format(paid),
      budget: budget && Money.format(budget),
      over: !!(paid && budget && Decimal.gt?(paid, budget))
    }
  end

  @doc """
  The slip pulled out: where the week lands by the plan, how much of the budget that and what's
  paid take (shares of it, from 0 to 1), what the month has cost, and how many things on offer the
  household would want and hasn't put on the list.
  """
  @spec till(Scope.t()) :: map()
  def till(%Scope{} = scope) do
    today = Tore.Clock.today()
    week = this_week()
    status = Budget.status(scope, week)
    paid = Costs.spent_in_week(scope, week) || Decimal.new(0)

    %{
      expected: Money.format(status.expected),
      over: status.over && Money.format(status.over),
      paid_share: share(paid, status.budget),
      expected_share: share(status.expected, status.budget),
      month: Money.format(Costs.monthly_total(scope, today.year, today.month)),
      month_name: ToreWeb.Dates.month(today),
      offers: length(Deals.to_add(scope, week, today))
    }
  end

  defp share(_amount, nil), do: nil

  defp share(amount, budget) do
    if Decimal.gt?(budget, 0),
      do: amount |> Decimal.div(budget) |> Decimal.to_float() |> min(1.0) |> Float.round(3),
      else: 1.0
  end

  defp this_week, do: Streams.monday(Tore.Clock.today())

  defp sides_missing(held) do
    %{missing: missing} =
      Pantry.at_home(held, @sides |> Map.values() |> List.flatten() |> Enum.uniq())

    Map.new(@sides, fn {side, takes} -> {side, Enum.filter(takes, &(&1 in missing))} end)
  end

  # ── The frying pan: what can be made of this ──────────────────────────────

  @doc """
  Dishes that use what was put in the pan (pantry rows by id), the ones using most of it first and
  among those the ones with least to buy. Ranked, with no model.
  """
  @spec made_of(Scope.t(), [integer()], pos_integer()) :: [Recipe.t()]
  def made_of(%Scope{} = scope, item_ids, limit \\ 3) do
    wanted =
      for %{id: id, name: name} <- Pantry.list_kept(scope),
          id in item_ids,
          uniq: true,
          do: Ingredient.to_key(name)

    ids = scope |> Recipes.list(sort: :alphabetical, type: :meal) |> Enum.map(& &1.id)
    recipes = for recipe <- Recipes.get_many(scope, ids), do: {recipe, names(recipe)}

    %{missing: missing} =
      Pantry.at_home(scope, recipes |> Enum.flat_map(&elem(&1, 1)) |> Enum.uniq())

    recipes
    |> Enum.map(fn {recipe, names} ->
      keys = Enum.map(names, &Ingredient.to_key/1)
      {recipe, Enum.count(wanted, &(&1 in keys)), Enum.count(names, &(&1 in missing))}
    end)
    |> Enum.filter(fn {_recipe, used, _missing} -> used > 0 end)
    |> Enum.sort_by(fn {recipe, used, missing} -> {-used, missing, recipe.title} end)
    |> Enum.take(limit)
    |> Enum.map(&elem(&1, 0))
  end

  defp names(recipe), do: Enum.map(recipe.recipe_ingredients, & &1.ingredient.name)
end
