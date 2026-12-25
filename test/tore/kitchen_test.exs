defmodule Tore.KitchenTest do
  use Tore.DataCase, async: false

  alias Tore.{Kitchen, Pantry, Planning, Recipes, Shop, Streams}

  setup do
    Gettext.put_locale(ToreWeb.Gettext, "sv")
    :ok
  end

  defp dish(title, things, attrs \\ %{}) do
    {:ok, recipe} =
      Recipes.create(
        home_scope(),
        Map.merge(
          %{
            title: title,
            recipe_type: :meal,
            base_servings: 4,
            cook_time_minutes: 30,
            ingredients:
              for(
                {name, quantity, unit} <- things,
                do: %{name: name, quantity: quantity, unit: unit}
              )
          },
          attrs
        )
      )

    Recipes.get!(home_scope(), recipe.id)
  end

  defp plan(recipe, date, servings \\ 4, meal \\ :dinner) do
    {:ok, _} =
      Planning.assign_recipe(
        home_scope(),
        Streams.plan(home_scope(), Streams.monday(date)),
        Streams.slot_key(date, meal),
        recipe.id,
        servings
      )
  end

  defp stock(name, attrs \\ %{}) do
    {:ok, item} =
      Pantry.add_item(home_scope(), Map.merge(%{name: name, provenance: "manual"}, attrs))

    item
  end

  describe "scene/1" do
    test "the next seven days, whichever week's plan they're in" do
      first = Kitchen.first_day()
      last = Date.add(first, 6)
      soup = dish("Soppa", [{"lök", 2, "st"}])
      plan(soup, first)
      plan(soup, last, 6)

      {scene, dishes} = Kitchen.scene(home_scope())

      assert Enum.map(scene.days, & &1.key) ==
               Enum.map(0..6, &(first |> Date.add(&1) |> Date.to_iso8601()))

      assert hd(scene.days).dish == "r#{soup.id}x4"
      assert List.last(scene.days).dish == "r#{soup.id}x6"
      assert Enum.map(dishes, & &1.id) == ["r#{soup.id}x4", "r#{soup.id}x6"]
    end

    test "a day eating out, a day off and an open day are told apart" do
      first = Kitchen.first_day()
      out = Date.add(first, 1)
      off = Date.add(first, 2)

      {:ok, _} =
        Planning.eat_out(
          home_scope(),
          Streams.plan(home_scope(), Streams.monday(out)),
          Streams.slot_key(out),
          %{}
        )

      plan(dish("Soppa", []), off)

      {:ok, _} =
        Planning.skip_meal(
          home_scope(),
          Streams.plan(home_scope(), Streams.monday(off)),
          Streams.slot_key(off)
        )

      {%{days: [open, out, off | _]}, _} = Kitchen.scene(home_scope())
      assert %{dish: nil, out: false, off: false} = open
      assert %{dish: nil, out: true, off: false} = out
      assert %{dish: nil, out: false, off: true} = off
    end

    test "a day can hold a lunch beside its dinner" do
      first = Kitchen.first_day()
      soup = dish("Soppa", [])
      stew = dish("Gryta", [])
      plan(stew, first)
      plan(soup, first, 2, :lunch)

      {%{days: [day, next | _]}, dishes} = Kitchen.scene(home_scope())
      assert %{dish: dinner, lunch: %{dish: lunch, done: nil}} = day
      assert {dinner, lunch} == {"r#{stew.id}x4", "r#{soup.id}x2"}
      assert next.lunch == nil
      assert Enum.map(dishes, & &1.id) == [dinner, lunch]
    end

    test "tonight's dinner says when it was cooked; another day's dish does not" do
      today = Kitchen.first_day()
      stew = dish("Gryta", [])
      plan(stew, today)
      plan(stew, Date.add(today, 1))
      at = DateTime.utc_now(:second)
      :ok = Tore.Recipes.record_used(home_scope(), stew.id, at)

      {%{days: [tonight, tomorrow | _]}, _} = Kitchen.scene(home_scope())
      assert tonight.done == DateTime.to_unix(at, :millisecond)
      assert tomorrow.done == nil
    end

    test "weekends set out an empty plate for lunch" do
      {%{days: days}, _} = Kitchen.scene(home_scope())

      for day <- days, date = Date.from_iso8601!(day.key), Date.day_of_week(date) >= 6 do
        assert day.lunch_day
      end
    end

    test "what's baked stands on its own, and nobody has it for dinner" do
      day = Date.add(Kitchen.first_day(), 2)
      buns = dish("Kanelbullar", [], %{recipe_type: :baking})
      plan(buns, day, 4, :bake)

      {%{days: days, bakes: [bake]}, [%{type: :baking}]} = Kitchen.scene(home_scope())
      assert Enum.all?(days, &(&1.dish == nil and &1.lunch == nil))
      assert %{dish: key, done: nil} = bake
      assert key == "r#{buns.id}x4"
      assert Kitchen.place(bake.key) == {day, :bake}
      assert bake.day == Date.to_iso8601(day)
    end

    test "what goes off soonest lies first on the shelf, and says so" do
      today = Tore.Clock.today()
      stock("ris")
      stock("mjölk", %{expires_at: Date.add(today, 1)})
      stock("lax", %{expires_at: today})

      {%{shelf: shelf}, _} = Kitchen.scene(home_scope())
      assert ["lax", "mjölk", "ris"] = Enum.map(shelf, & &1.name)
      assert ["idag", "i morgon", nil] = Enum.map(shelf, & &1.soon)
      assert [0, 1, nil] = Enum.map(shelf, & &1.days)
    end

    test "the bag is this week's list, without what's in the basket" do
      list = Kitchen.list_id(home_scope())
      {:ok, _} = Shop.add_item(home_scope(), list, "grädde", Decimal.new(3), "dl", 1)
      {:ok, _} = Shop.add_item(home_scope(), list, "lök", nil, nil, 1)
      {:ok, _} = Shop.buy(home_scope(), list, "lök", 1)

      {%{bag: bag}, _} = Kitchen.scene(home_scope())
      assert [%{name: "grädde", amount: "3 dl", deal: nil}] = bag
    end

    test "the bag is in the order the store is walked, each thing with its department" do
      list = Kitchen.list_id(home_scope())

      # Learned departments, as Match leaves them.
      for {name, category} <- [{"glass", "frozen"}, {"mjölk", "dairy"}, {"äpple", "produce"}] do
        Tore.Repo.insert!(%Tore.Recipes.Ingredient{
          name: name,
          key: Tore.Recipes.Ingredient.to_key(name),
          category: category,
          household_id: home_scope().household_id
        })

        {:ok, _} = Shop.add_item(home_scope(), list, name, nil, nil, 1)
      end

      {%{bag: bag}, _} = Kitchen.scene(home_scope())

      assert Enum.map(bag, &{&1.name, to_string(&1.aisle)}) ==
               [{"äpple", "produce"}, {"mjölk", "dairy"}, {"glass", "frozen"}]
    end

    test "what's on offer in the bag says its price, and whose it is with several stores" do
      cream = dish("Sås", [{"grädde", 3, "dl"}]).recipe_ingredients |> hd()
      {:ok, _} = Shop.add_item(home_scope(), Kitchen.list_id(home_scope()), "grädde", nil, nil, 1)

      store = fn name ->
        Repo.insert!(%Tore.Deals.Store{name: name, url: "https://x.test/#{name}"})
      end

      ours = fn store ->
        Repo.insert!(%Tore.Deals.HouseholdStore{
          household_id: home_scope().household_id,
          store_id: store.id
        })
      end

      ours.(store.("ICA Maxi"))

      {:ok, _} =
        Tore.Deals.upsert_deals([
          %{chain: "ica", store: "ICA Maxi", product_name: "Vispgrädde", price: Decimal.new(35)}
          |> Map.merge(%{quantity: 2, valid_until: Tore.Clock.today()})
        ])

      :ok = Tore.Prices.Products.put(home_scope(), "Vispgrädde", cream.ingredient_id)

      assert {%{bag: [%{deal: %{price: "2 för 35", store: nil}}]}, _} =
               Kitchen.scene(home_scope())

      ours.(store.("Willys"))
      assert {%{bag: [%{deal: %{store: "ICA Maxi"}}]}, _} = Kitchen.scene(home_scope())
    end
  end

  describe "the till" do
    setup do
      %{week: Streams.monday(Tore.Clock.today()), user: user_fixture()}
    end

    defp paid(user, total, week) do
      {:ok, _} =
        Tore.Costs.log_receipt(home_scope(), %{
          user_id: user.id,
          store_name: "ICA",
          date: Tore.Clock.today(),
          week_start: week,
          total_amount: Decimal.new(total)
        })
    end

    test "says what the week has cost of its budget, once there's a receipt", %{
      week: week,
      user: user
    } do
      assert {%{money: %{paid: nil, budget: nil, over: false}}, _} = Kitchen.scene(home_scope())

      :ok = Tore.Budget.set_week(home_scope(), week, Decimal.new(1400))
      paid(user, "612", week)

      assert {%{money: %{paid: "612", budget: "1 400", over: false}}, _} =
               Kitchen.scene(home_scope())

      paid(user, "900", week)
      assert {%{money: %{paid: "1 512", over: true}}, _} = Kitchen.scene(home_scope())
    end

    test "pulled out it says where the week lands, as shares of the budget", %{
      week: week,
      user: user
    } do
      paid(user, "700", week)
      assert %{expected: "700", paid_share: nil, over: nil} = Kitchen.till(home_scope())

      :ok = Tore.Budget.set_week(home_scope(), week, Decimal.new(1400))

      assert %{paid_share: 0.5, expected_share: 0.5, over: nil, offers: 0} =
               Kitchen.till(home_scope())

      paid(user, "800", week)
      assert %{paid_share: 1.0, over: "100"} = Kitchen.till(home_scope())
    end
  end

  describe "dish/4" do
    test "brings what it's cooked with that the stove didn't come with, cut and all" do
      slice = ~s|<g id="kohlrabi-slice"><circle r="13" fill="#e6efc0"/></g>|

      svg =
        ~s|<svg xmlns="http://www.w3.org/2000/svg" viewBox="-50 -50 100 100"><defs>#{slice}</defs>| <>
          ~s|<circle r="38" fill="#a3d050"/><circle r="8" fill="#e6f3c0"/></svg>|

      soup = dish("Soppa", [{"kålrabbi", 2, "st"}, {"smör", 1, "msk"}])
      assert Kitchen.dish(home_scope(), soup, 4).cuts == %{}

      food = %{name: "kohlrabi", stands_for: "kohlrabi; kålrabbi", svg: svg}
      {:ok, [_]} = Tore.PictureBank.add_food(home_scope(), Map.put(food, :shown_on, ["kålrabbi"]))

      soup = Recipes.get!(home_scope(), soup.id)
      assert %{cuts: cuts, parts: [["kohlrabi" | _] | _]} = Kitchen.dish(home_scope(), soup, 4)
      assert cuts == %{"kohlrabi" => slice}
    end

    test "says of each thing whether it's at home, on the list, or missing" do
      stew = dish("Gryta", [{"lök", 2, "st"}, {"grädde", 3, "dl"}, {"ris", 4, "dl"}])
      stock("lök")
      {:ok, _} = Shop.add_item(home_scope(), Kitchen.list_id(home_scope()), "grädde", nil, nil, 1)

      assert [
               [_, "2 st", "lök", "home", nil],
               [_, "3 dl", "grädde", "listed", nil],
               [_, "4 dl", "ris", "missing", nil]
             ] =
               Kitchen.dish(home_scope(), stew, 4).parts
    end

    test "amounts are for the servings, and so is the name" do
      stew = dish("Gryta", [{"grädde", 3, "dl"}])
      assert %{id: id, parts: [[_, "6 dl" | _]]} = Kitchen.dish(home_scope(), stew, 8)
      assert Kitchen.from_key(id) == {:ok, stew.id, 8}
    end

    test "a swap goes by its own name, in the list and in the words" do
      stew =
        dish("Gryta", [{"vitlök", 2, "klyftor"}], %{instructions: "Finhacka vitlöken."})

      swaps = [%{for: "vitlök", use: "vitlökspulver", note: nil}]

      assert %{parts: [[_, _, "vitlökspulver", "home", _]], moves: [%{"steps" => [step]}]} =
               Kitchen.dish(home_scope(), stew, 4, swaps: swaps)

      assert step["text"] == "Finhacka vitlökspulver."
    end
  end

  test "from_key/1 takes only a dish's name" do
    for wrong <- ["", "r", "r1", "r1x0", "r1x99", "rax2", "pressgurka", nil, 3],
        do: assert(Kitchen.from_key(wrong) == :error)
  end

  test "made_of/3: most used first, then least to buy" do
    salmon = stock("lax")
    spinach = stock("spenat")
    stock("pasta")
    both = dish("Lax med spenat", [{"lax", 600, "g"}, {"spenat", 200, "g"}, {"citron", 1, "st"}])
    one = dish("Laxpasta", [{"lax", 400, "g"}, {"pasta", 400, "g"}])
    more = dish("Laxsoppa", [{"lax", 400, "g"}, {"fänkål", 1, "st"}])
    dish("Tacos", [{"nötfärs", 500, "g"}])

    assert Kitchen.made_of(home_scope(), [salmon.id, spinach.id]) |> Enum.map(& &1.id) ==
             [both.id, one.id, more.id]
  end

  test "uses/3 takes a swap's food instead of what it stood for; side_uses/1 a side's things" do
    stew = dish("Gryta", [{"grädde", 3, "dl"}])
    swaps = [%{for: "grädde", use: "crème fraiche", note: nil}]

    assert [%{name: "crème fraiche"}] = Kitchen.uses(stew, 4, swaps)
    assert ["morotter"] |> Kitchen.side_uses() |> Enum.map(& &1.name) == ["morot", "honung"]
  end

  describe "Planning.swap/3" do
    test "swaps across weeks, eating out and all" do
      # Sunday and Monday, so always two weeks' plans.
      sunday = Date.add(Streams.monday(Tore.Clock.today()), 6)
      monday = Date.add(sunday, 1)
      soup = dish("Soppa", [])
      plan(soup, sunday, 3)

      {:ok, _} =
        Planning.eat_out(
          home_scope(),
          Streams.plan(home_scope(), monday),
          Streams.slot_key(monday),
          %{
            place: "Pizzerian"
          }
        )

      :ok = Planning.swap(home_scope(), {sunday, :dinner}, {monday, :dinner})

      {:ok, this} =
        Planning.load_plan(home_scope(), Streams.plan(home_scope(), Streams.monday(sunday)))

      {:ok, next} = Planning.load_plan(home_scope(), Streams.plan(home_scope(), monday))
      assert %{reason: "eating_out", place: "Pizzerian"} = this.slots[Streams.slot_key(sunday)]
      assert %{recipe_id: id, servings: 3, skipped: false} = next.slots[Streams.slot_key(monday)]
      assert id == soup.id
    end

    test "a dish moved to an empty day leaves its own day empty, and back again is as before" do
      monday = Streams.monday(Tore.Clock.today())
      tuesday = Date.add(monday, 1)
      plan(dish("Soppa", []), monday)
      {:ok, before} = Planning.load_plan(home_scope(), Streams.plan(home_scope(), monday))

      :ok = Planning.swap(home_scope(), {monday, :dinner}, {tuesday, :dinner})
      {:ok, moved} = Planning.load_plan(home_scope(), Streams.plan(home_scope(), monday))
      assert Map.keys(moved.slots) == [Streams.slot_key(tuesday)]

      :ok = Planning.swap(home_scope(), {tuesday, :dinner}, {monday, :dinner})
      {:ok, back} = Planning.load_plan(home_scope(), Streams.plan(home_scope(), monday))
      assert back.slots == before.slots
    end

    test "a dinner and a lunch change places, but nobody skips or eats out a lunch" do
      day = Tore.Clock.today()
      plan_id = Streams.plan(home_scope(), Streams.monday(day))
      soup = dish("Soppa", [])
      plan(soup, day, 2, :lunch)
      {:ok, _} = Planning.eat_out(home_scope(), plan_id, Streams.slot_key(day), %{})

      :ok = Planning.swap(home_scope(), {day, :lunch}, {day, :dinner})
      {:ok, plan} = Planning.load_plan(home_scope(), plan_id)
      assert Map.keys(plan.slots) == [Streams.slot_key(day)]
      assert %{recipe_id: id, skipped: false} = plan.slots[Streams.slot_key(day)]
      assert id == soup.id
    end
  end
end
