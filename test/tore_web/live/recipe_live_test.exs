defmodule ToreWeb.RecipeLiveTest do
  use ToreWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias Tore.Recipes

  setup do
    user = user_fixture(name: "Gustaf")
    {:ok, recipe} = Recipes.create(home_scope(), %{title: "Roast chicken", recipe_type: :meal})
    %{user: user, recipe: recipe}
  end

  defp eventually(fun, tries \\ 40) do
    cond do
      fun.() -> true
      tries == 0 -> false
      true -> Process.sleep(25) && eventually(fun, tries - 1)
    end
  end

  defp authed(conn, user), do: Plug.Test.init_test_session(conn, %{user_id: user.id})

  describe "page render" do
    test "shows the recipes and the search", %{conn: conn, user: user, recipe: recipe} do
      {:ok, _lv, html} = live(authed(conn, user), "/recipes")
      assert html =~ "Recept"
      assert html =~ recipe.title
      assert html =~ "Sök recept"
    end

    test "more filters hidden by default", %{conn: conn, user: user} do
      {:ok, _lv, html} = live(authed(conn, user), "/recipes")
      refute html =~ "quick"
      refute html =~ "Sortera"
    end
  end

  describe "a new recipe" do
    import Tore.FakePi
    setup :fake_pi

    @soup %{
      "title" => "Morotssoppa",
      "base_servings" => 4,
      "ingredients" => [%{"item" => "morot", "quantity" => 6, "unit" => "st"}],
      "steps" => [%{"order" => 1, "phase" => "COOKING", "action" => "Koka.", "ingredients" => []}],
      "tags" => []
    }

    test "starts from a link, and writing it yourself is the way out", %{conn: conn, user: user} do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")

      html = render_click(lv, "new_recipe")
      assert has_element?(lv, "#import-link input[name=url]")

      # Sending is an icon in the field, and it's the form's first submit button, so Enter (a
      # phone's Go key too) fetches the link rather than writing it yourself.
      assert html =~ ~s(aria-label="Hämta recept")
      assert [first | _] = Floki.find(Floki.parse_document!(html), "#import-link [type=submit]")
      assert Floki.attribute(first, "data-role") == ["send"]
      assert Floki.find(Floki.parse_document!(html), "#import-link .field [data-role=send]") != []
      refute has_element?(lv, ~s(input[name="recipe[title]"]))

      lv
      |> form("#import-link", %{url: "https://example.com/soppa"})
      |> put_submitter(~s(button[name="write"]))
      |> render_submit()

      assert has_element?(lv, ~s(input[name="recipe[title]"]))

      assert has_element?(
               lv,
               ~s(input[name="recipe[source_url]"][value="https://example.com/soppa"])
             )
    end

    # What pi does with the link: read the page and save it, as an MCP run. The chat that's held
    # stays held; the job the save starts isn't.
    defp pi_saves(recipe) do
      System.delete_env("FAKE_PI_WAIT")

      request = %{
        "jsonrpc" => "2.0",
        "id" => 1,
        "method" => "tools/call",
        "params" => %{"name" => "save_recipe", "arguments" => recipe}
      }

      {:reply, %{"result" => %{"isError" => false}}} = Tore.Mcp.handle(home_scope(), request)
      [saved] = Enum.filter(Recipes.list(home_scope()), &(&1.title == recipe["title"]))
      saved
    end

    defp asked?(log, text) do
      Enum.any?(1..100, fn _ ->
        Process.sleep(10)

        File.exists?(log) and
          Enum.any?(pi_records(log), &(&1["type"] == "prompt" and &1["message"] =~ text))
      end)
    end

    test "a link goes to pi in the person's chat, the sheet closes, and a toast says it's saved",
         %{conn: conn, user: user, pi_log: log} do
      hold(log)
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_click(lv, "new_recipe")

      lv |> form("#import-link", %{url: " https://example.com/soppa "}) |> render_submit()
      refute has_element?(lv, "#import-link")
      assert asked?(log, "save the recipe at https://example.com/soppa.")
      refute has_element?(lv, "#flash-info")

      pi_saves(Map.put(@soup, "source_url", "https://example.com/soppa"))
      release(log)

      assert eventually(fn -> has_element?(lv, "#flash-info", "Sparade Morotssoppa.") end)
      assert has_element?(lv, "a", "Morotssoppa")
    end

    test "a page pi can't save says why, in a toast", %{conn: conn, user: user} do
      System.put_env("FAKE_PI_REPLY", "Sidan är inte ett recept.")
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_click(lv, "new_recipe")
      lv |> form("#import-link", %{url: "https://example.com/hej"}) |> render_submit()
      refute has_element?(lv, "#import-link")

      assert eventually(fn -> has_element?(lv, "#flash-error", "Sidan är inte ett recept.") end)
    end

    test "a link shared to Tore is read in straight away, and the address drops it", %{
      conn: conn,
      user: user,
      pi_log: log
    } do
      hold(log)

      # Instagram and others put the link in `text`, among other words.
      {:ok, lv, _html} =
        live(
          authed(conn, user),
          "/recipes?text=Kolla%20h%C3%A4r%20https%3A%2F%2Fexample.com%2Fsoppa"
        )

      assert asked?(log, "save the recipe at https://example.com/soppa.")
      refute has_element?(lv, "#import-link")

      pi_saves(Map.put(@soup, "source_url", "https://example.com/soppa"))
      release(log)
      assert eventually(fn -> has_element?(lv, "#flash-info", "Sparade Morotssoppa.") end)
    end

    test "the kitchen's way in opens the sheet at once", %{conn: conn, user: user} do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes?new")

      assert has_element?(lv, "#import-link")
      refute has_element?(lv, "#import-error")
    end

    test "something shared without a link opens the sheet and says what's missing", %{
      conn: conn,
      user: user
    } do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes?text=Morotssoppa")

      assert has_element?(lv, "#import-error")
      assert has_element?(lv, ~s(#import-link input[value="Morotssoppa"]))
    end

    test "something that isn't a link is caught before anything is fetched", %{
      conn: conn,
      user: user
    } do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_click(lv, "new_recipe")

      html = lv |> form("#import-link", %{url: "morotssoppa"}) |> render_submit()
      assert html =~ "https://"
      assert has_element?(lv, "#import-error")
      # What was typed stays, so the error sits next to its cause.
      assert has_element?(lv, ~s(#import-link input[value="morotssoppa"]))

      # Writing it in by hand from there: it wasn't a link, so it's taken as the name.
      lv |> form("#import-link") |> put_submitter(~s(button[name="write"])) |> render_submit()
      assert has_element?(lv, ~s(input[name="recipe[title]"][value="morotssoppa"]))
      assert has_element?(lv, ~s(input[name="recipe[source_url]"][value=""]))
    end
  end

  describe "a recipe's page" do
    setup do
      {:ok, pasta} =
        Recipes.create(
          home_scope(),
          %{
            title: "Pasta",
            recipe_type: :meal,
            base_servings: 4,
            ingredients: [%{name: "Spaghetti", quantity: Decimal.new(400), unit: "g"}]
          }
        )

      %{pasta: pasta}
    end

    test "servings scale the amounts", %{conn: conn, user: user, pasta: pasta} do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes?id=#{pasta.id}")
      assert lv |> element(~s([data-role="amount"])) |> render() =~ "400 g"

      lv |> element(~s(button[phx-value-by="1"])) |> render_click()
      lv |> element(~s(button[phx-value-by="1"])) |> render_click()

      assert lv |> element(~s([data-role="servings"])) |> render() =~ "6"
      assert lv |> element(~s([data-role="amount"])) |> render() =~ "600 g"
      # Pasta isn't all at home, so Cook now asks first; the servings go along.
      lv |> element(~s(button[data-role="start-cooking"])) |> render_click()
      assert has_element?(lv, ~s(a[data-role="cook-anyway"][href*="servings=6"]))
    end

    test "it goes on a day of the week, and Undo puts the day back", %{
      conn: conn,
      user: user,
      pasta: pasta
    } do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes?id=#{pasta.id}")
      lv |> element(~s([data-role="put-on-week"])) |> render_click()

      tomorrow = Date.add(Tore.Clock.today(), 1)
      plan = Tore.Streams.plan(home_scope(), Tore.Streams.monday(tomorrow))
      key = Tore.Streams.slot_key(tomorrow)

      html = lv |> element(~s([data-day="#{Date.to_iso8601(tomorrow)}"])) |> render_click()
      assert html =~ "Ångra"
      {:ok, state} = Tore.Planning.load_plan(home_scope(), plan)
      assert %{recipe_id: id, servings: 4} = state.slots[key]
      assert id == pasta.id

      lv |> element("button", "Ångra") |> render_click()
      {:ok, state} = Tore.Planning.load_plan(home_scope(), plan)
      assert state.slots[key] in [nil] or state.slots[key].recipe_id == nil
    end

    test "another day moves it there, and the same day again takes it off", %{
      conn: conn,
      user: user,
      pasta: pasta
    } do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes?id=#{pasta.id}")
      lv |> element(~s([data-role="put-on-week"])) |> render_click()

      [first, second] = for n <- [1, 2], do: Date.add(Tore.Clock.today(), n)

      on = fn date ->
        plan = Tore.Streams.plan(home_scope(), Tore.Streams.monday(date))
        {:ok, state} = Tore.Planning.load_plan(home_scope(), plan)
        get_in(state.slots, [Tore.Streams.slot_key(date), :recipe_id])
      end

      lv |> element(~s([data-day="#{Date.to_iso8601(first)}"])) |> render_click()
      lv |> element(~s([data-day="#{Date.to_iso8601(second)}"])) |> render_click()
      assert on.(first) == nil
      assert on.(second) == pasta.id
      assert has_element?(lv, ~s([data-day="#{Date.to_iso8601(second)}"][aria-pressed="true"]))

      assert lv |> element(~s([data-role="put-done"])) |> render() =~
               "Lagd på #{String.downcase(ToreWeb.Dates.weekday(second))}"

      lv |> element(~s([data-day="#{Date.to_iso8601(second)}"])) |> render_click()
      assert on.(second) == nil
      refute has_element?(lv, ~s([data-role="put-done"]))
    end

    test "the hero has the words beside the picture: collection, name, times and what to do", %{
      conn: conn,
      user: user
    } do
      {:ok, dish} =
        Recipes.create(home_scope(), %{
          title: "Tagliatelle al ragù",
          recipe_type: :meal,
          prep_time_minutes: 30,
          cook_time_minutes: 180,
          description: "Långkokt ragù med pancetta.",
          image_path: "recipes/1.png"
        })

      {:ok, lv, _html} = live(authed(conn, user), "/recipes?id=#{dish.id}")

      assert has_element?(lv, ~s([data-role="hero"] a[href="/recipes?type=meal"]), "Middag")
      assert has_element?(lv, ~s([data-role="hero"] h1), "Tagliatelle al ragù")
      assert has_element?(lv, ~s([data-role="hero"] [data-role="times"]), "3 h 30 min")
      assert has_element?(lv, ~s([data-role="hero"] p), "Långkokt ragù med pancetta.")
      assert has_element?(lv, ~s([data-role="hero"] [data-role="start-cooking"]))

      # Nobody has drawn it yet: a sketch on the plate, as on the table, and its photograph beside it.
      assert has_element?(lv, ~s([data-role="hero"] dish-sketch[dish="#{dish.id}"]))
      assert has_element?(lv, ~s([data-role="recipe-photo"]))
    end

    test "a drawn dish lies on the plate, and its photograph leans beside it", %{
      conn: conn,
      user: user
    } do
      {:ok, dish} =
        Recipes.create(home_scope(), %{
          title: "Kycklinggryta",
          recipe_type: :meal,
          image_path: "recipes/1.png",
          drawing: ~s(<svg xmlns="http://www.w3.org/2000/svg" viewBox="-100 -100 200 200"></svg>)
        })

      {:ok, lv, _html} = live(authed(conn, user), "/recipes?id=#{dish.id}")

      assert has_element?(
               lv,
               ~s([data-role="hero"] [data-role="plate"] img[src="#{ToreWeb.RecipeImage.drawing(dish)}"])
             )

      assert has_element?(
               lv,
               ~s([data-role="recipe-photo"][src="#{ToreWeb.RecipeImage.path(dish, 256)}"])
             )
    end

    test "baking is started, not planned", %{conn: conn, user: user} do
      {:ok, buns} =
        Recipes.create(home_scope(), %{title: "Kanelbullar", recipe_type: :baking})

      {:ok, lv, html} = live(authed(conn, user), "/recipes?id=#{buns.id}")

      assert html =~ "Baka nu"
      assert lv |> element(~s([data-role="collection"])) |> render() =~ "Bakning"
      refute has_element?(lv, ~s([data-role="put-on-week"]))
    end
  end

  describe "collections" do
    test "Bakning shows the baking, and only that", %{conn: conn, user: user, recipe: recipe} do
      {:ok, _} =
        Recipes.create(home_scope(), %{title: "Kanelbullar", recipe_type: :baking})

      {:ok, lv, _html} = live(authed(conn, user), "/recipes")

      html = lv |> element(~s([data-collection="baking"])) |> render_click()

      assert html =~ "Kanelbullar"
      refute html =~ recipe.title
      assert has_element?(lv, ~s([data-collection="baking"][aria-selected="true"]))

      # Every kind stays where it was, with how many it has.
      assert has_element?(lv, ~s([data-collection="meal"] .num), "1")
      assert has_element?(lv, ~s([data-collection="assembly"] .num), "0")

      html = lv |> element(~s([data-collection="all"])) |> render_click()
      assert html =~ "Kanelbullar"
      assert html =~ recipe.title
    end
  end

  describe "views" do
    test "the gallery groups by collection, and the list is remembered", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      {:ok, _} =
        Recipes.create(home_scope(), %{title: "Kanelbullar", recipe_type: :baking})

      {:ok, lv, html} = live(authed(conn, user), "/recipes")
      assert has_element?(lv, ~s([data-view="gallery"][aria-selected="true"]))
      assert has_element?(lv, ~s([data-collection="meal"]))
      assert has_element?(lv, ~s([data-collection="baking"]))
      assert html =~ recipe.title

      lv |> element(~s([data-view="list"])) |> render_click()
      assert has_element?(lv, ~s([data-view="list"][aria-selected="true"]))

      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      assert has_element?(lv, ~s([data-view="list"][aria-selected="true"]))
      assert render(lv) =~ "Kanelbullar"
    end

    test "a gallery tile is the dish on its plate with the name under it, and quick actions in the order of its page",
         %{conn: conn, user: user} do
      {:ok, dish} =
        Recipes.create(home_scope(), %{
          title: "Spaghetti all'assassina",
          recipe_type: :meal,
          image_path: "recipes/1.png"
        })

      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      tile = ~s([data-dish="#{dish.id}"])

      assert has_element?(lv, tile <> ~s( [data-role="plate"] dish-sketch[dish="#{dish.id}"]))

      assert has_element?(lv, tile <> " .dish-name", "Spaghetti all'assassina")

      actions =
        lv
        |> element(~s([data-role="tile-actions"][data-for="#{dish.id}"]))
        |> render()
        |> Floki.parse_fragment!()
        |> Floki.find("[data-action]")
        |> Enum.map(&(&1 |> Floki.attribute("data-action") |> hd()))

      assert actions == ["cook", "week", "ask", "favorite"]
    end

    test "a tile's actions: the star stars it, cook and the week open its page doing that", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      actions = ~s([data-role="tile-actions"][data-for="#{recipe.id}"])

      lv |> element(actions <> ~s( [data-action="favorite"])) |> render_click()
      assert Recipes.get!(home_scope(), recipe.id).favorite
      assert has_element?(lv, actions <> ~s( [data-action="favorite"][aria-pressed="true"]))

      lv |> element(actions <> ~s( [data-action="week"])) |> render_click()
      assert has_element?(lv, ~s([data-role="put-on-week"][aria-expanded="true"]))

      # Nothing is missing at home, so it goes straight to cooking.
      assert {:error, {:live_redirect, %{to: to}}} =
               live(authed(conn, user), "/recipes?id=#{recipe.id}&then=cook")

      assert to =~ "/recipes/#{recipe.id}/cook"
    end

    test "gallery, list and new are icons, named for a screen reader", %{conn: conn, user: user} do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")

      for selector <- [
            ~s([data-view="gallery"]),
            ~s([data-view="list"]),
            ~s([data-role="new-recipe"])
          ] do
        assert has_element?(lv, selector <> ~s([aria-label] [class*="ph-"]))

        refute lv |> element(selector) |> render() |> Floki.parse_fragment!() |> Floki.text() =~
                 ~r/\S/
      end
    end

    test "search opens from the toolbar", %{conn: conn, user: user} do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      refute has_element?(lv, ~s(form[phx-change="search"]))
      render_click(lv, "toggle_search")
      assert has_element?(lv, ~s(form[phx-change="search"]))
    end
  end

  describe "toggle_more_filters" do
    test "expands and collapses filter panel", %{conn: conn, user: user} do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      html = render_click(lv, "toggle_more_filters")
      assert html =~ "quick"
      assert html =~ "Sortera"
      html = render_click(lv, "toggle_more_filters")
      refute html =~ "Sortera"
    end
  end

  describe "live recipe update" do
    test "shows a dish on its plate once pi has drawn it", %{conn: conn, user: user} do
      # A recipe with no image — inserted directly so no async image task fires.
      {:ok, recipe} =
        %Tore.Recipes.Recipe{
          household_id: home_scope().household_id,
          title: "Carbonara",
          recipe_type: :meal
        }
        |> Tore.Repo.insert()

      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      refute render(lv) =~ "/images/drawings/"

      {:ok, drawn} =
        Recipes.update(home_scope(), recipe, %{
          drawing: ~s(<svg xmlns="http://www.w3.org/2000/svg" viewBox="-100 -100 200 200"></svg>)
        })

      Phoenix.PubSub.broadcast(
        Tore.PubSub,
        Tore.Recipes.topic(home_scope()),
        {:recipe_changed, recipe.id}
      )

      assert render(lv) =~ ToreWeb.RecipeImage.drawing(drawn)
    end
  end

  describe "the recipe's menu" do
    test "can ask for a new picture", %{conn: conn, user: user, recipe: recipe} do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_click(lv, "select_recipe", %{"id" => to_string(recipe.id)})
      render_click(lv, "toggle_recipe_menu")

      html = lv |> element(~s(button[phx-click="make_image"])) |> render_click()

      assert html =~ "Gör en bild"
      refute has_element?(lv, ~s(button[phx-click="make_image"]))
    end

    test "stars the recipe, and takes the star away", %{conn: conn, user: user, recipe: recipe} do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_click(lv, "select_recipe", %{"id" => to_string(recipe.id)})
      render_click(lv, "toggle_recipe_menu")

      lv |> element(~s([data-role="toggle-favorite"])) |> render_click()
      assert %{favorite: true} = Recipes.get(home_scope(), recipe.id)

      render_click(lv, "toggle_recipe_menu")

      assert lv |> element(~s([data-role="toggle-favorite"])) |> render() =~
               "Ta bort från favoriter"

      lv |> element(~s([data-role="toggle-favorite"])) |> render_click()
      assert %{favorite: false} = Recipes.get(home_scope(), recipe.id)
    end
  end

  describe "filter_type" do
    test "filters recipes by type", %{conn: conn, user: user} do
      {:ok, _} = Recipes.create(home_scope(), %{title: "Salsa verde", recipe_type: :component})
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      html = render_click(lv, "filter_type", %{"type" => "component"})
      assert html =~ "Salsa verde"
      refute html =~ "Roast chicken"
    end
  end

  describe "search" do
    test "filters recipes by title", %{conn: conn, user: user} do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      html = render_change(lv, "search", %{"query" => "roast"})
      assert html =~ "Roast chicken"
    end

    test "a search that finds nothing in one kind shows the way to those it finds in all", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_click(lv, "filter_type", %{"type" => "baking"})
      assert render_change(lv, "search", %{"query" => "roast"}) =~ "Inget under Bakning passar."

      lv |> element(~s([data-role="look-in-all"]), "Visa det i Alla") |> render_click()
      assert has_element?(lv, "#recipe-shelves", recipe.title)

      # Closed, the search lets go of what it hid.
      render_change(lv, "search", %{"query" => "xyz"})
      refute has_element?(lv, "#recipe-shelves", recipe.title)
      render_click(lv, "toggle_search")
      refute has_element?(lv, "#recipe-search")
      assert has_element?(lv, "#recipe-shelves", recipe.title)
    end

    test "a filter narrows what was searched for", %{conn: conn, user: user, recipe: recipe} do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_change(lv, "search", %{"query" => "xyz"})
      render_click(lv, "sort", %{"by" => "alphabetical"})
      refute has_element?(lv, "#recipe-shelves", recipe.title)
    end

    test "empty search shows all recipes", %{conn: conn, user: user, recipe: recipe} do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_change(lv, "search", %{"query" => "xyz"})
      html = render_change(lv, "search", %{"query" => ""})
      assert html =~ recipe.title
    end
  end

  describe "ingredient editor" do
    test "shows ingredient rows when editing a recipe", %{conn: conn, user: user} do
      {:ok, recipe} =
        Recipes.create(home_scope(), %{
          title: "Pasta",
          recipe_type: :meal,
          ingredients: [%{name: "Spaghetti", quantity: "200", unit: "g"}]
        })

      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_click(lv, "select_recipe", %{"id" => to_string(recipe.id)})
      html = render_click(lv, "edit_recipe")
      assert html =~ ~s(value="Spaghetti")
      assert html =~ ~s(value="200")
    end

    test "there's always an empty line to write on, and nothing written is lost", %{
      conn: conn,
      user: user
    } do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_click(lv, "new_recipe")
      lv |> form("#import-link") |> put_submitter(~s(button[name="write"])) |> render_submit()

      assert has_element?(lv, "#ingredient-0-name")
      refute has_element?(lv, "#ingredient-1-name")

      lv
      |> form("#recipe-form", %{
        "recipe" => %{"title" => "Morotssoppa", "recipe_type" => "component"},
        "ingredients" => %{"0" => %{"name" => "morot", "quantity" => "6", "unit" => "st"}}
      })
      |> render_change()

      lv
      |> form("#recipe-form", %{"ingredients" => %{"1" => %{"name" => "smör"}}})
      |> render_change()

      for {id, value} <- [
            {"ingredient-0-name", "morot"},
            {"ingredient-0-quantity", "6"},
            {"ingredient-1-name", "smör"},
            {"ingredient-2-name", ""}
          ],
          do: assert(has_element?(lv, ~s(##{id}[value="#{value}"])))

      assert has_element?(lv, ~s(input[name="recipe[title]"][value="Morotssoppa"]))
      assert has_element?(lv, ~s(input[type="radio"][value="component"][checked]))
      # The plate fills with what's written.
      assert has_element?(lv, "#on-plate-carrot")
    end

    test "a recipe with steps only shows them as its method, and keeps them when saved", %{
      conn: conn,
      user: user
    } do
      {:ok, recipe} =
        Recipes.create(home_scope(), %{
          title: "Te",
          recipe_type: :meal,
          steps:
            Jason.encode!([
              %{"order" => 1, "action" => "Koka vattnet."},
              %{"order" => 2, "action" => "Låt teet dra."}
            ])
        })

      {:ok, lv, _html} = live(authed(conn, user), "/recipes?id=#{recipe.id}")
      render_click(lv, "edit_recipe")

      assert lv |> element("#recipe-instructions") |> render() =~ "Koka vattnet.\nLåt teet dra."

      lv |> form("#recipe-form", %{"recipe" => %{"title" => "Grönt te"}}) |> render_submit()

      # Back on the recipe, as it is now.
      assert has_element?(lv, ~s([data-role="recipe-page"] h1), "Grönt te")
      saved = Recipes.get!(home_scope(), recipe.id)
      assert {saved.steps, saved.instructions} == {recipe.steps, nil}
    end

    test "Cancel goes back to the recipe", %{conn: conn, user: user} do
      {:ok, recipe} = Recipes.create(home_scope(), %{title: "Pasta", recipe_type: :meal})
      {:ok, lv, _html} = live(authed(conn, user), "/recipes?id=#{recipe.id}")
      render_click(lv, "edit_recipe")
      refute has_element?(lv, ~s([data-role="recipe-page"]))

      lv |> element(".written-foot button[type=button]") |> render_click()
      assert has_element?(lv, ~s([data-role="recipe-page"] h1), "Pasta")
    end

    test "what was written can be had back after Cancel", %{conn: conn, user: user} do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_click(lv, "new_recipe")
      render_submit(lv, "import_link", %{"url" => "", "write" => ""})

      written = %{
        "recipe" => %{"title" => "Ugnspannkaka"},
        "ingredients" => %{"0" => %{"name" => "mjöl", "quantity" => "3", "unit" => "dl"}}
      }

      render_change(lv, "write", written)
      lv |> element(".written-foot button[type=button]") |> render_click()
      refute has_element?(lv, ".written-foot")

      lv |> element("#undo-bar button") |> render_click()
      assert has_element?(lv, ~s(input[value="Ugnspannkaka"]))
      assert has_element?(lv, ~s(input[value="mjöl"]))
      refute has_element?(lv, "#undo-bar")
    end

    test "a method written line by line is a step a line on its page", %{conn: conn, user: user} do
      {:ok, recipe} =
        Recipes.create(home_scope(), %{
          title: "Stekt ägg",
          recipe_type: :meal,
          instructions: "1. Smält smöret.\nStek äggen."
        })

      {:ok, lv, _html} = live(authed(conn, user), "/recipes?id=#{recipe.id}")
      assert has_element?(lv, ".book-steps li:first-child", ~r/1\s+Smält smöret\.\s*$/)
      assert has_element?(lv, ".book-steps li:last-child", ~r/2\s+Stek äggen\.\s*$/)
    end

    test "remove_ingredient_row removes a row", %{conn: conn, user: user} do
      {:ok, recipe} =
        Recipes.create(home_scope(), %{
          title: "Pasta",
          recipe_type: :meal,
          ingredients: [%{name: "Spaghetti", quantity: "200", unit: "g"}]
        })

      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_click(lv, "select_recipe", %{"id" => to_string(recipe.id)})
      render_click(lv, "edit_recipe")
      html = render_click(lv, "remove_ingredient_row", %{"index" => "0"})
      refute html =~ ~s(value="Spaghetti")
    end

    test "saving recipe persists ingredient rows", %{conn: conn, user: user} do
      {:ok, recipe} = Recipes.create(home_scope(), %{title: "Pasta", recipe_type: :meal})
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_click(lv, "select_recipe", %{"id" => to_string(recipe.id)})
      render_click(lv, "edit_recipe")

      html =
        render_submit(lv, "save_recipe", %{
          "recipe" => %{
            "title" => "Pasta",
            "recipe_type" => "meal",
            "prep_time_minutes" => "",
            "cook_time_minutes" => "",
            "base_servings" => "",
            "tags" => "",
            "source_url" => "",
            "instructions" => ""
          },
          "ingredients" => %{
            "0" => %{"name" => "Spaghetti", "quantity" => "200", "unit" => "g"}
          }
        })

      refute html =~ "Could not"
      updated = Recipes.get!(home_scope(), recipe.id)
      assert length(updated.recipe_ingredients) == 1
      assert hd(updated.recipe_ingredients).ingredient.name == "Spaghetti"
    end
  end

  describe "what's at home" do
    test "the page says what's missing and puts it on the list", %{conn: conn, user: user} do
      Mox.set_mox_global()

      {:ok, buns} =
        Recipes.create(
          home_scope(),
          %{
            title: "Kanelbullar",
            recipe_type: :baking,
            ingredients: [%{name: "smör"}, %{name: "kanel"}]
          }
        )

      {:ok, _} = Tore.Pantry.add_item(home_scope(), %{name: "smör"})
      {:ok, view, _} = live(authed(conn, user), ~p"/recipes?#{[id: buns.id]}")

      assert view |> element(~s([data-role="at-home"])) |> render() =~ "Saknas: kanel"
      refute render(view) =~ "Saknas något?"
      # Asking Tore about it is one of the buttons under the title, beside Cook now.
      assert view |> element(~s([data-role="actions"] [data-role="ask-tore"])) |> render() =~
               "recipe=#{buns.id}"

      view |> element(~s([data-role="at-home"] button)) |> render_click()
      assert has_element?(view, "#home-added")

      list_id = Tore.Streams.shop_list(home_scope(), Tore.Streams.monday(Tore.Clock.today()))
      {:ok, state} = Tore.Shop.load_list(home_scope(), list_id)
      assert state.items |> Map.values() |> Enum.map(& &1.name) == ["kanel"]

      # Opened again, it says so straight away: there's nothing left to put on the list.
      {:ok, again, _} = live(authed(conn, user), ~p"/recipes?#{[id: buns.id]}")

      assert again |> element(~s([data-role="at-home"])) |> render() =~
               "Resten ligger på listan: kanel"

      assert has_element?(again, ~s([data-role="to-pantry"][href="/today?at=home"]))
      refute has_element?(again, ~s([data-role="at-home"] button))
    end
  end

  describe "before cooking" do
    import Tore.FakePi
    setup :fake_pi

    setup do
      {:ok, stew} =
        Recipes.create(
          home_scope(),
          %{
            title: "Kycklinggryta",
            recipe_type: :meal,
            ingredients: [%{name: "kyckling"}, %{name: "gul lök"}, %{name: "crème fraîche"}]
          }
        )

      {:ok, _} = Tore.Pantry.add_item(home_scope(), %{name: "kyckling"})
      %{stew: stew}
    end

    test "with everything at home, Cook now goes straight to cook mode", %{conn: conn, user: user} do
      {:ok, buns} =
        Recipes.create(home_scope(), %{title: "Bullar", ingredients: [%{name: "salt"}]})

      {:ok, view, _} = live(authed(conn, user), ~p"/recipes?#{[id: buns.id]}")
      assert view |> element(~s(a[data-role="start-cooking"])) |> render() =~ "/cook"
    end

    test "ticking what you have is free; all ticked, you cook", %{
      conn: conn,
      user: user,
      stew: stew
    } do
      {:ok, view, _} = live(authed(conn, user), ~p"/recipes?#{[id: stew.id]}")

      view |> element(~s(button[data-role="start-cooking"])) |> render_click()
      assert has_element?(view, ~s([data-role="before-cooking"]))
      assert has_element?(view, ~s([data-role="cook-anyway"]))
      refute has_element?(view, ~s([data-role="cook-with"]))

      view |> element(~s([data-missing="gul lök"] button)) |> render_click()
      view |> element(~s([data-missing="crème fraîche"] button)) |> render_click()

      assert view |> element(~s([data-role="cook-with"])) |> render() =~ "Laga nu"
      refute has_element?(view, "#before-cooking-check")
      refute has_element?(view, ~s([data-role="cook-anyway"]))
    end

    test "Check asks pi once for the rest, in the person's chat, and cooks with the swaps", %{
      conn: conn,
      user: user,
      stew: stew,
      pi_log: log
    } do
      result = %{
        "done" => "Swaps for Kycklinggryta. Nothing is saved.",
        "swaps" => [
          %{
            "for" => "crème fraîche",
            "use" => "gräddfil",
            "note" => "Rör ner på låg värme.",
            "at_home" => false
          }
        ]
      }

      System.put_env(
        "FAKE_PI_TOOL",
        Jason.encode!(%{
          name: "mcp__tore__suggest_swaps",
          args: %{recipe_id: stew.id, swaps: result["swaps"]},
          result: Jason.encode!(result)
        })
      )

      {:ok, view, _} = live(authed(conn, user), ~p"/recipes?#{[id: stew.id]}")
      view |> element(~s(button[data-role="start-cooking"])) |> render_click()
      view |> element(~s([data-missing="gul lök"] button)) |> render_click()
      view |> element("#before-cooking-check") |> render_submit(%{offered: "gräddfil"})

      assert eventually(fn -> render(view) =~ "Rör ner på låg värme." end)
      link = view |> element(~s([data-role="cook-with"])) |> render()
      assert link =~ "Laga med det här"
      assert link =~ "swaps[0][use]=gr%C3%A4ddfil"
      assert has_element?(view, ~s([data-role="cook-anyway"]))
      assert Tore.Pantry.at_home(home_scope(), ["gräddfil"]).missing == ["gräddfil"]

      [header | commands] = pi_records(log)
      assert header["session"] == Tore.Pi.screen_session(scope_fixture(user))
      # A screen's request isn't one of their chats.
      assert Tore.Chats.list(scope_fixture(user)) == []
      %{"message" => message} = Enum.find(commands, &(&1["type"] == "prompt"))
      assert message =~ "recipe #{stew.id}"
      assert message =~ "crème fraîche"
      refute message =~ "gul lök"
      assert message =~ "gräddfil"
    end

    test "says so when pi answers without swaps", %{conn: conn, user: user, stew: stew} do
      {:ok, view, _} = live(authed(conn, user), ~p"/recipes?#{[id: stew.id]}")
      view |> element(~s(button[data-role="start-cooking"])) |> render_click()
      view |> element("#before-cooking-check") |> render_submit(%{offered: ""})

      assert eventually(fn ->
               has_element?(view, ~s([data-role="before-cooking"] [role="alert"]))
             end)

      refute has_element?(view, ~s([data-role="cook-with"]))
    end
  end

  describe "a hand-written recipe" do
    import Tore.FakePi
    setup :fake_pi

    test "is finished by pi once saved: steps and a picture", %{
      conn: conn,
      user: user,
      pi_log: log
    } do
      {:ok, lv, _html} = live(authed(conn, user), "/recipes")
      render_click(lv, "new_recipe")

      render_submit(lv, "save_recipe", %{
        "recipe" => %{
          "title" => "Linssoppa",
          "recipe_type" => "meal",
          "prep_time_minutes" => "",
          "cook_time_minutes" => "",
          "base_servings" => "",
          "tags" => "",
          "source_url" => "",
          "instructions" => "Koka linserna mjuka."
        },
        "ingredients" => %{"0" => %{"name" => "linser", "quantity" => "", "unit" => ""}}
      })

      [recipe] = Recipes.search(home_scope(), "Linssoppa")
      prompt = Enum.find(pi_records(log), &(&1["type"] == "prompt"))["message"]
      assert prompt =~ "Background job: finish_recipe."
      assert prompt =~ "Recipe #{recipe.id}."
    end
  end

  describe "a meal of parts" do
    setup do
      {:ok, sauce} =
        Recipes.create(
          home_scope(),
          %{
            title: "Bearnaise",
            recipe_type: :component,
            base_servings: 4,
            steps: Jason.encode!([%{"order" => 1, "phase" => "SÅS", "action" => "Smält smöret"}]),
            ingredients: [%{name: "Smör", quantity: Decimal.new(200), unit: "g"}]
          }
        )

      {:ok, meat} =
        Recipes.create(
          home_scope(),
          %{
            title: "Stekt entrecote",
            recipe_type: :component,
            base_servings: 2,
            instructions: "Stek köttet.",
            ingredients: [%{name: "Entrecote", quantity: Decimal.new(400), unit: "g"}]
          }
        )

      {:ok, meal} =
        Recipes.put_together(
          home_scope(),
          %{title: "Entrecote med bearnaise", servings: 4, part_ids: [meat.id, sauce.id]}
        )

      %{sauce: sauce, meat: meat, meal: meal}
    end

    test "shows its parts, their ingredients under each, and their methods until cooked", %{
      conn: conn,
      user: user,
      sauce: sauce,
      meat: meat,
      meal: meal
    } do
      {:ok, view, _} = live(authed(conn, user), ~p"/recipes?#{[id: meal.id]}")

      parts = view |> element(~s([data-role="parts"])) |> render()
      assert parts =~ ~s(href="/recipes?id=#{meat.id}")
      assert parts =~ ~s(href="/recipes?id=#{sauce.id}")

      meat_list = view |> element(~s([data-part="#{meat.id}"])) |> render()
      assert meat_list =~ "Stekt entrecote"
      assert meat_list =~ "Entrecote"
      assert meat_list =~ "800 g"

      method = view |> element(~s([data-role="part-methods"])) |> render()
      assert method =~ "Stek köttet."
      assert method =~ "Smält smöret"
    end

    test "a part says which meals it's in", %{conn: conn, user: user, sauce: sauce, meal: meal} do
      {:ok, view, _} = live(authed(conn, user), ~p"/recipes?#{[id: sauce.id]}")

      assert view |> element(~s([data-role="part-of"])) |> render() =~
               ~s(href="/recipes?id=#{meal.id}")
    end

    test "Sätt ihop puts a new meal together from the recipes picked", %{
      conn: conn,
      user: user,
      sauce: sauce,
      meat: meat,
      meal: meal
    } do
      {:ok, view, _} = live(authed(conn, user), ~p"/recipes")
      view |> element(~s([data-role="new-recipe"])) |> render_click()
      view |> element(~s([data-role="compose"])) |> render_click()

      # A meal that has parts isn't offered as one.
      refute has_element?(view, ~s(#compose input[value="#{meal.id}"]))

      assert view |> form("#compose", %{title: "Middag", part_ids: [sauce.id]}) |> render_submit() =~
               "Välj minst två"

      view
      |> form("#compose", %{title: "Biff med bearnaise", part_ids: [meat.id, sauce.id]})
      |> render_submit()

      new = Enum.find(Recipes.list(home_scope()), &(&1.title == "Biff med bearnaise"))
      assert Enum.map(Recipes.get!(home_scope(), new.id).parts, & &1.id) == [meat.id, sauce.id]
      assert has_element?(view, ~s([data-role="parts"]))
    end
  end
end
