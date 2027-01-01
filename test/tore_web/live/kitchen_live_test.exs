defmodule ToreWeb.KitchenLiveTest do
  use ToreWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Mox
  import Tore.FakePi

  alias Tore.{Kitchen, Pantry, Planning, Recipes, Shop, Streams}

  setup :verify_on_exit!
  setup :set_mox_from_context

  setup do
    user = user_fixture(name: "Gustaf")
    conn = build_conn() |> Plug.Test.init_test_session(%{user_id: user.id})
    %{conn: conn, user: user}
  end

  defp dish(title, things \\ [], attrs \\ %{}) do
    {:ok, recipe} =
      Recipes.create(
        home_scope(),
        Map.merge(
          %{
            title: title,
            recipe_type: :meal,
            base_servings: 4,
            cook_time_minutes: 30,
            ingredients: for(name <- things, do: %{name: name, quantity: nil, unit: nil})
          },
          attrs
        )
      )

    recipe
  end

  defp plan(recipe, date, meal \\ :dinner) do
    key = Streams.slot_key(date, meal)
    {:ok, _} = Planning.assign_recipe(home_scope(), plan_id(date), key, recipe.id, 4)

    recipe
  end

  defp plan_id(date), do: Streams.plan(home_scope(), Streams.monday(date))
  defp day(n), do: Date.add(Kitchen.first_day(), n)
  defp iso(n), do: n |> day() |> Date.to_iso8601()

  # What the page hands the scene.
  defp data(view, name) do
    [json] =
      view
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("#kitchen")
      |> LazyHTML.attribute("data-#{name}")

    Jason.decode!(json)
  end

  # What's on the list, by name, as the bag has it.
  defp bag(view),
    do: view |> data("scene") |> Map.fetch!("bag") |> Map.new(&{&1["name"], &1["id"]})

  defp add(name, quantity, unit) do
    quantity = quantity && Decimal.new(quantity)
    Shop.add_item(home_scope(), Kitchen.list_id(home_scope()), name, quantity, unit, 1)
  end

  defp plates(view), do: view |> data("scene") |> Map.fetch!("days") |> Enum.map(& &1["dish"])

  defp send_event(view, event, params),
    do: view |> element("#kitchen") |> render_hook(event, params)

  test "sets the week on the table", %{conn: conn} do
    soup = plan(dish("Soppa"), day(0))
    {:ok, view, _html} = live(conn, ~p"/today")

    assert [key, nil, nil, nil, nil, nil, nil] = plates(view)
    assert key == "r#{soup.id}x4"
    assert [%{"id" => ^key, "name" => "Soppa", "min" => 30}] = data(view, "dishes")
  end

  test "opens in the room its address names, and nowhere for any other", %{conn: conn} do
    for {at, room} <- [{"shop", "shop"}, {"home", "home"}] do
      {:ok, lv, _html} = live(conn, ~p"/today?at=#{at}")
      assert has_element?(lv, ~s(#kitchen[data-at="#{room}"]))
    end

    {:ok, lv, _html} = live(conn, ~p"/today?at=cellar")
    refute has_element?(lv, "#kitchen[data-at]")
  end

  test "two plates change places, and Ångra puts them back", %{conn: conn} do
    soup = plan(dish("Soppa"), day(0))
    stew = plan(dish("Gryta"), day(3))
    {:ok, view, _html} = live(conn, ~p"/today")

    send_event(view, "swap", %{a: iso(0), b: iso(3)})
    assert ["r#{stew.id}x4", nil, nil, "r#{soup.id}x4", nil, nil, nil] == plates(view)

    send_event(view, "undo", %{})
    assert ["r#{soup.id}x4", nil, nil, "r#{stew.id}x4", nil, nil, nil] == plates(view)
  end

  test "a plate moved elsewhere moves here too", %{conn: conn} do
    soup = plan(dish("Soppa"), day(0))
    {:ok, view, _html} = live(conn, ~p"/today")
    :ok = Planning.swap(home_scope(), {day(0), :dinner}, {day(1), :dinner})
    assert [nil, "r#{soup.id}x4", nil, nil, nil, nil, nil] == plates(view)
  end

  test "a dish is put on a day, taken off, and the day set to eating out", %{conn: conn} do
    soup = dish("Soppa")
    {:ok, view, _html} = live(conn, ~p"/today")

    send_event(view, "serve", %{day: iso(2), dish: "r#{soup.id}x6"})
    assert Enum.at(plates(view), 2) == "r#{soup.id}x6"

    send_event(view, "clear", %{day: iso(2), out: true})
    assert %{"out" => true, "dish" => nil} = data(view, "scene")["days"] |> Enum.at(2)

    send_event(view, "undo", %{})
    assert Enum.at(plates(view), 2) == "r#{soup.id}x6"
  end

  test "a dish goes on a day's lunch, and off again without a word about dinner", %{conn: conn} do
    soup = dish("Soppa")
    {:ok, view, _html} = live(conn, ~p"/today")
    lunch = fn -> data(view, "scene")["days"] |> Enum.at(1) |> Map.fetch!("lunch") end

    send_event(view, "serve", %{day: iso(1) <> "-lunch", dish: "r#{soup.id}x2"})
    assert %{"dish" => key} = lunch.()
    assert key == "r#{soup.id}x2"
    assert Enum.at(plates(view), 1) == nil

    # Carried down to dinner, and back with Ångra.
    send_event(view, "swap", %{a: iso(1) <> "-lunch", b: iso(1)})
    assert {lunch.(), Enum.at(plates(view), 1)} == {nil, key}
    send_event(view, "undo", %{})
    assert %{"dish" => ^key} = lunch.()

    send_event(view, "clear", %{day: iso(1) <> "-lunch", out: false})
    assert lunch.() == nil
    assert %{"off" => false} = data(view, "scene")["days"] |> Enum.at(1)
  end

  test "buns are offered for baking, and never for dinner", %{conn: conn} do
    dish("Soppa")
    buns = dish("Kanelbullar", [], %{recipe_type: :baking})
    {:ok, view, _html} = live(conn, ~p"/today")

    send_event(view, "choices", %{day: iso(1) <> "-bake"})
    assert_reply(view, %{dishes: [key]})
    assert key == "r#{buns.id}x4"

    send_event(view, "serve", %{day: iso(1) <> "-bake", dish: key})
    assert [%{"dish" => ^key, "day" => day}] = data(view, "scene")["bakes"]
    assert day == iso(1)
    assert Enum.all?(plates(view), &is_nil/1)
  end

  test "something at home is carried to the freezer, and back with Ångra", %{conn: conn} do
    soon = Date.add(Tore.Clock.today(), 1)

    {:ok, item} =
      Pantry.add_item(home_scope(), %{name: "kyckling", provenance: "manual", expires_at: soon})

    {:ok, view, _html} = live(conn, ~p"/today")
    shelf = fn -> hd(data(view, "scene")["shelf"]) |> Map.take(["place", "days"]) end
    before = shelf.()

    send_event(view, "move", %{id: item.id, place: "freezer"})
    assert %{"place" => "freezer", "days" => 90} = shelf.()

    send_event(view, "undo", %{})
    assert shelf.() == before
  end

  test "offers other dishes for a day, without the ones on the table", %{conn: conn} do
    plan(dish("Soppa"), day(0))
    stew = dish("Gryta")
    {:ok, view, _html} = live(conn, ~p"/today")

    send_event(view, "choices", %{day: iso(0)})
    assert_reply(view, %{dishes: [key]})
    assert key == "r#{stew.id}x4"
    # With what it takes and how it's made, so it can be laid out at once.
    assert Enum.any?(data(view, "dishes"), &(&1["id"] == key and is_list(&1["moves"])))
  end

  test "the pan finds dishes for what's put in it", %{conn: conn} do
    {:ok, salmon} = Pantry.add_item(home_scope(), %{name: "lax", provenance: "manual"})
    dish("Tacos", ["nötfärs"])
    pasta = dish("Laxpasta", ["lax", "pasta"])
    {:ok, view, _html} = live(conn, ~p"/today")

    send_event(view, "pan", %{items: [salmon.id]})
    assert_reply(view, %{dishes: [key]})
    assert key == "r#{pasta.id}x4"
  end

  test "the rack holds every recipe, starred first", %{conn: conn} do
    dish("Ärtsoppa")
    dish("Gryta")
    star = dish("Wok")
    Recipes.set_favorite(home_scope(), star.id, true)
    {:ok, view, _html} = live(conn, ~p"/today")

    send_event(view, "rack", %{})
    assert_reply(view, %{dishes: dishes})
    assert ["Wok", "Gryta", "Ärtsoppa"] = Enum.map(dishes, & &1.name)
  end

  describe "the bag" do
    test "something in the basket is put away at home, and taken back again", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")
      send_event(view, "add_line", %{line: "3 dl grädde"})
      assert [%{"id" => id, "name" => "grädde", "amount" => "3 dl"}] = data(view, "scene")["bag"]

      send_event(view, "tick", %{id: id})
      assert data(view, "scene")["bag"] == []
      assert_reply(view, %{in: true, back: back})
      assert %{missing: []} = Pantry.at_home(home_scope(), ["grädde"])

      # The phone slept, and the page came back with nothing but what the browser holds.
      {:ok, view, _html} = live(conn, ~p"/today")
      send_event(view, "tick", %{id: id, back: back})
      assert_reply(view, %{in: false})
      assert [%{"name" => "grädde"}] = data(view, "scene")["bag"]
      assert %{missing: ["grädde"]} = Pantry.at_home(home_scope(), ["grädde"])
    end

    test "what a dish lacks goes on the list once", %{conn: conn} do
      plan(dish("Gryta", ["lök", "grädde"]), day(0))
      {:ok, view, _html} = live(conn, ~p"/today")
      assert [_, _] = for([_, _, name, "missing", _, _] <- parts(view), do: name)

      send_event(view, "add_items", %{names: ["lök", "grädde"]})
      send_event(view, "add_items", %{names: ["lök", "grädde"]})

      assert ["grädde", "lök"] =
               data(view, "scene")["bag"] |> Enum.map(& &1["name"]) |> Enum.sort()

      assert [_, _] = for([_, _, name, "listed", _, _] <- parts(view), do: name)
    end
  end

  defp parts(view), do: view |> data("dishes") |> hd() |> Map.fetch!("parts")

  describe "a label in the shop" do
    test "says what it's for and what's at home, and the amount is changed there", %{conn: conn} do
      plan(dish("Tacos", ["ost"]), day(0))
      {:ok, _} = Pantry.add_item(home_scope(), %{name: "ost", quantity: 400, unit: "g"})
      {:ok, _} = add("ost", 2, nil)
      {:ok, view, _html} = live(conn, ~p"/today")
      id = bag(view)["ost"]

      send_event(view, "label", %{id: id})
      assert_reply view, %{amount: "2", less: true, home: "400 g", meal: "till " <> _}

      send_event(view, "amount", %{id: id, by: -1})
      assert_reply view, %{amount: "1", less: false}
    end

    test "something is taken off the list, and Ångra puts it back as it stood", %{conn: conn} do
      {:ok, _} = add("mjölk", 2, "l")
      {:ok, view, _html} = live(conn, ~p"/today")

      send_event(view, "unlist", %{id: bag(view)["mjölk"]})
      assert bag(view) == %{}

      send_event(view, "undo", %{})
      send_event(view, "label", %{id: bag(view)["mjölk"]})
      assert_reply view, %{amount: "2 l"}
    end

    test "a line says whether it's new, and what there is of it at home", %{conn: conn} do
      {:ok, _} = Pantry.add_item(home_scope(), %{name: "mjölk", quantity: 1, unit: "l"})
      {:ok, view, _html} = live(conn, ~p"/today")

      send_event(view, "add_line", %{line: "mjölk"})
      assert_reply view, %{ok: true, name: "mjölk", new: true, home: "1 l", id: id}

      # Written again with an amount: it stands there already, with that amount now.
      send_event(view, "add_line", %{line: "2 l mjölk"})
      assert_reply view, %{ok: true, new: false, id: ^id}
      send_event(view, "label", %{id: id})
      assert_reply view, %{amount: "2 l"}

      send_event(view, "off_list", %{names: ["Mjölk"]})
      assert bag(view) == %{}
    end

    test "what's being written is guessed from what the household has had", %{conn: conn} do
      dish("Pannkakor", ["mjölk", "kokosmjölk"])
      {:ok, _} = Pantry.add_item(home_scope(), %{name: "mjölk"})
      {:ok, _} = add("kokosmjölk", nil, nil)
      {:ok, view, _html} = live(conn, ~p"/today")

      send_event(view, "suggest", %{text: "2 l mj"})

      assert_reply view, %{
        foods: [%{name: "mjölk", line: "2 l mjölk", home: true, listed: false}]
      }

      send_event(view, "suggest", %{text: "ko"})
      assert_reply view, %{foods: [%{name: "kokosmjölk", listed: true}]}

      send_event(view, "suggest", %{text: ""})
      assert_reply view, %{foods: []}
    end
  end

  test "how much is left and its date are changed in its own note, and Ångra undoes it", %{
    conn: conn
  } do
    {:ok, item} = Pantry.add_item(home_scope(), %{name: "ägg", quantity: 6})
    {:ok, view, _html} = live(conn, ~p"/today")

    send_event(view, "kept", %{id: item.id})
    assert_reply view, %{amount: "6", less: true, date: nil}

    send_event(view, "best_before", %{id: item.id, date: iso(5)})
    send_event(view, "left", %{id: item.id, by: -1})
    send_event(view, "kept", %{id: item.id})
    five = iso(5)
    assert_reply view, %{amount: "5", date: ^five}

    send_event(view, "undo", %{})
    send_event(view, "kept", %{id: item.id})
    assert_reply view, %{amount: "6"}

    send_event(view, "best_before", %{id: item.id, date: ""})
    send_event(view, "kept", %{id: item.id})
    assert_reply view, %{date: nil}
  end

  test "something missing was at home after all", %{conn: conn} do
    plan(dish("Gryta", ["lök"]), day(0))
    {:ok, view, _html} = live(conn, ~p"/today")

    send_event(view, "have", %{name: "lök"})
    assert [[_, _, "lök", "home", nil, _]] = parts(view)
    send_event(view, "undo", %{})
    assert [[_, _, "lök", "missing", nil, _]] = parts(view)
  end

  test "something Tore isn't sure of is still there, or gone", %{conn: conn} do
    {:ok, item} =
      Pantry.add_item(home_scope(), %{name: "lök", provenance: "manual", belief: "uncertain"})

    plan(dish("Gryta", ["lök"]), day(0))
    {:ok, view, _html} = live(conn, ~p"/today")
    assert [[_, _, "lök", "unsure", id, _]] = parts(view)
    assert id == item.id

    send_event(view, "still_there", %{id: id})
    assert [[_, _, "lök", "home", nil, _]] = parts(view)

    send_event(view, "gone", %{id: id})
    assert [[_, _, "lök", "missing", nil, _]] = parts(view)
  end

  describe "cooking" do
    test "a served dinner marks the dish cooked and empties the shelf; Ångra undoes both", %{
      conn: conn
    } do
      {:ok, _} = Pantry.add_item(home_scope(), %{name: "lax", provenance: "manual"})
      {:ok, _} = Pantry.add_item(home_scope(), %{name: "gurka", provenance: "manual"})
      salmon = plan(dish("Lax", ["lax"]), day(0))
      {:ok, view, _html} = live(conn, ~p"/today")

      send_event(view, "cooked", %{dish: "r#{salmon.id}x4", sides: ["pressgurka"]})
      assert_reply(view, %{gone: gone})
      assert Enum.sort(gone) == ["gurka", "lax"]
      assert Recipes.get!(home_scope(), salmon.id).last_used_at
      assert data(view, "scene")["shelf"] == []

      send_event(view, "undo", %{})
      assert Recipes.get!(home_scope(), salmon.id).last_used_at == nil
      assert length(data(view, "scene")["shelf"]) == 2
    end

    test "tomorrow's dinner cooked today is today's, and today's waits till tomorrow", %{
      conn: conn
    } do
      stew = plan(dish("Gryta"), day(0))
      salmon = plan(dish("Lax"), day(1))
      {:ok, view, _html} = live(conn, ~p"/today")

      send_event(view, "cooked", %{dish: "r#{salmon.id}x4", sides: [], day: iso(1)})
      assert ["r#{salmon.id}x4", "r#{stew.id}x4"] == view |> plates() |> Enum.take(2)
      assert hd(data(view, "scene")["days"])["done"]

      send_event(view, "undo", %{})
      assert ["r#{stew.id}x4", "r#{salmon.id}x4"] == view |> plates() |> Enum.take(2)
      assert Recipes.get!(home_scope(), salmon.id).last_used_at == nil
    end

    test "eating out today doesn't follow to the day whose dinner was cooked", %{conn: conn} do
      {:ok, _} =
        Planning.eat_out(home_scope(), plan_id(day(0)), Streams.slot_key(day(0)), %{})

      salmon = plan(dish("Lax"), day(1))
      {:ok, view, _html} = live(conn, ~p"/today")

      send_event(view, "cooked", %{dish: "r#{salmon.id}x4", sides: [], day: iso(1)})

      assert [%{"out" => false}, %{"dish" => nil, "out" => false}] =
               Enum.take(data(view, "scene")["days"], 2)
    end

    test "a second dinner cooked the same evening keeps its day", %{conn: conn} do
      stew = plan(dish("Gryta"), day(0))
      salmon = plan(dish("Lax"), day(1))
      {:ok, view, _html} = live(conn, ~p"/today")
      send_event(view, "cooked", %{dish: "r#{stew.id}x4", sides: [], day: iso(0)})

      send_event(view, "cooked", %{dish: "r#{salmon.id}x4", sides: [], day: iso(1)})
      assert ["r#{stew.id}x4", "r#{salmon.id}x4"] == view |> plates() |> Enum.take(2)
      # It's ready when its day comes, and nothing is bought for it.
      assert [%{"made" => false}, %{"made" => true}] =
               view |> data("scene") |> Map.fetch!("days") |> Enum.take(2)

      send_event(view, "undo", %{})

      assert [%{"done" => done}, %{"made" => false}] =
               view |> data("scene") |> Map.fetch!("days") |> Enum.take(2)

      assert done
    end

    test "tomorrow's lunch made this evening keeps its day, and is ready then", %{conn: conn} do
      soup = plan(dish("Soppa"), day(1), :lunch)
      {:ok, view, _html} = live(conn, ~p"/today")

      send_event(view, "cooked", %{dish: "r#{soup.id}x4", sides: [], day: "#{iso(1)}-lunch"})

      assert %{"lunch" => %{"made" => true, "done" => nil}} =
               view |> data("scene") |> Map.fetch!("days") |> Enum.at(1)
    end

    test "what was cooked already is only warmed: its food has left the shelf, the side's hasn't",
         %{
           conn: conn
         } do
      for name <- ~w(lax gurka),
          do: {:ok, _} = Pantry.add_item(home_scope(), %{name: name, provenance: "manual"})

      salmon = plan(dish("Lax", ["lax"]), day(0))
      {:ok, view, _html} = live(conn, ~p"/today")

      send_event(view, "cooked", %{
        dish: "r#{salmon.id}x4",
        sides: ["pressgurka"],
        warmed: true
      })

      assert_reply(view, %{gone: ["gurka"]})
      assert hd(data(view, "scene")["days"])["done"]
    end

    test "a recipe's Laga lays it on the table, for the servings asked and with its swaps", %{
      conn: conn
    } do
      stew = dish("Gryta", ["vitlök"], %{instructions: "Finhacka vitlöken."})

      {:ok, view, _html} =
        live(
          conn,
          ~p"/recipes/#{stew.id}/cook?#{[servings: 2, from: "/recipes", swaps: %{"0" => %{for: "vitlök", use: "vitlökspulver"}}]}"
        )

      assert %{"dish" => key, "from" => "/recipes"} = data(view, "lay")
      assert key == "r#{stew.id}x2"

      assert %{"moves" => [%{"steps" => [step]}]} =
               data(view, "dishes") |> Enum.find(&(&1["id"] == key))

      assert step["text"] == "Finhacka vitlökspulver."
    end

    test "it doesn't send you to another site afterwards", %{conn: conn} do
      stew = dish("Gryta")
      {:ok, view, _html} = live(conn, ~p"/recipes/#{stew.id}/cook?from=https://example.com")
      assert %{"from" => "/today"} = data(view, "lay")
    end
  end

  test "a receipt logged anywhere is on the slip in the till", %{conn: conn, user: user} do
    {:ok, view, _html} = live(conn, ~p"/today")
    assert %{"paid" => nil} = data(view, "scene")["money"]

    {:ok, _} =
      Tore.Costs.log_receipt(home_scope(), %{
        user_id: user.id,
        store_name: "ICA",
        date: Tore.Clock.today(),
        week_start: Streams.monday(Tore.Clock.today()),
        total_amount: Decimal.new(612)
      })

    send(view.pid, {:run_changed, %{status: :applied, surface: :shop}})
    assert %{"paid" => "612"} = data(view, "scene")["money"]

    send_event(view, "till", %{})
    assert_reply(view, %{expected: "612", month: "612"})
  end

  test "several changes at once are read once, with all of them", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/today")
    parent = self()

    :telemetry.attach(
      parent,
      [:tore, :repo, :query],
      fn _, _, %{source: source}, _ ->
        if self() == view.pid and source == "pantry_items", do: send(parent, :read)
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(parent) end)

    # The page is held still while they come in, as when it's busy drawing.
    :sys.suspend(view.pid)

    for {title, n} <- [{"Gryta", 1}, {"Soppa", 2}, {"Paj", 3}],
        do: title |> dish() |> plan(day(n))

    {:ok, _} = Pantry.add_item(home_scope(), %{name: "mjölk"})
    for _ <- 1..2, do: send(view.pid, :pantry_changed)
    send(view.pid, {:run_changed, %{status: :applied, surface: :shop}})
    :sys.resume(view.pid)

    scene = data(view, "scene")
    assert [%{"name" => "mjölk"}] = scene["shelf"]
    assert [nil, _, _, _, nil, nil, nil] = dishes = Enum.map(scene["days"], & &1["dish"])
    assert dishes |> Enum.reject(&is_nil/1) |> length() == 3

    reads = fn reads, n ->
      receive do
        :read -> reads.(reads, n + 1)
      after
        0 -> n
      end
    end

    assert reads.(reads, 0) == 1
  end

  describe "Tore" do
    setup :fake_pi

    test "what's said goes to pi with the table, and the answer comes back", ctx do
      System.put_env("FAKE_PI_REPLY", "Då äter ni ute på fredag.")
      soup = plan(dish("Soppa"), day(0))
      {:ok, view, _html} = live(ctx.conn, ~p"/today")

      send_event(view, "tell", %{text: "Vi äter ute på fredag"})

      wait_for(fn ->
        data(view, "said") ==
          %{
            "text" => "Då äter ni ute på fredag.",
            "working" => nil,
            "note" => nil,
            "out" => false
          }
      end)

      asked = ctx.pi_log |> pi_records() |> inspect(limit: :infinity, printable_limit: :infinity)
      assert asked =~ "recipe #{soup.id}"
      assert asked =~ "Vi äter ute på fredag"
    end

    test "what he answers is said without its markdown", ctx do
      System.put_env(
        "FAKE_PI_REPLY",
        "Det blir **[ugnspannkaka](/recipes?id=1)**.\n\n- 10 minuter att vispa\n- 25 minuter i `ugnen`\n\n2 * 3 dl mjölk räcker."
      )

      {:ok, view, _html} = live(ctx.conn, ~p"/today")
      send_event(view, "tell", %{text: "Vad blir det?"})

      wait_for(fn ->
        data(view, "said")["text"] ==
          "Det blir ugnspannkaka.\n• 10 minuter att vispa\n• 25 minuter i ugnen\n2 * 3 dl mjölk räcker."
      end)
    end

    test "a receipt photographed in the shop goes to pi", ctx do
      System.put_env("FAKE_PI_REPLY", "612 kr på ICA.")
      {:ok, view, _html} = live(ctx.conn, ~p"/today")

      photo = %{name: "kvitto.jpg", content: "\xFF\xD8\xFF", type: "image/jpeg"}

      view
      |> file_input("#receipt-photo-form", :receipt_photo, [photo])
      |> render_upload("kvitto.jpg")

      wait_for(fn -> data(view, "said")["text"] == "612 kr på ICA." end)
      asked = ctx.pi_log |> pi_records() |> inspect(limit: :infinity, printable_limit: :infinity)
      assert asked =~ "a receipt, as a photo"
    end

    test "what went wrong is said at the table, until it's put away", ctx do
      Application.put_env(
        :tore,
        :pi,
        Keyword.put(Application.get_env(:tore, :pi), :command, ["false"])
      )

      {:ok, view, _html} = live(ctx.conn, ~p"/today")
      send_event(view, "tell", %{text: "Lägg till mjölk"})

      wait_for(fn ->
        match?(%{"note" => "Tore kunde inte" <> _, "working" => nil}, data(view, "said"))
      end)

      refute has_element?(view, "#flash-error")
      send_event(view, "dismiss_pi_reply", %{})
      assert data(view, "said")["note"] == nil
    end

    test "with AI off he's out, and asking again isn't offered", ctx do
      {:ok, view, _html} = live(ctx.conn, ~p"/today")

      Tore.Repo.update_all(Tore.Accounts.User, [set: [ai_enabled: false]], skip_household: true)
      send_event(view, "tell", %{text: "Lägg till mjölk"})

      assert %{"out" => true, "note" => "Tore är inte här just nu." <> _, "working" => nil} =
               data(view, "said")
    end
  end
end
