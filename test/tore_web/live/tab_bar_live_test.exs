defmodule ToreWeb.TabBarLiveTest do
  use ToreWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  setup do
    user = user_fixture(name: "Gustaf")
    %{conn: build_conn() |> Plug.Test.init_test_session(%{user_id: user.id})}
  end

  defp bar(view), do: find_live_child(view, "tab-bar-live")

  test "every screen has the bar: the table, a line to Tore and the drawer", %{conn: conn} do
    for path <- [~p"/today", ~p"/plan", ~p"/shop", ~p"/recipes", ~p"/settings"] do
      {:ok, view, _html} = live(conn, path)
      render_hook(bar(view), "here", %{"path" => path})
      html = bar(view) |> element(~s([data-role="tab-bar"])) |> render()

      for label <- ["Bordet", "Säg till Tore", "Lådan"],
          do: assert(html =~ label, "no #{label} on #{path}")
    end
  end

  test "at the table Tore is told on the spot; elsewhere the chat opens", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/today")

    render_hook(bar(view), "here", %{"path" => "/today"})
    assert has_element?(bar(view), ~s(#tell input[name="text"]))
    refute has_element?(bar(view), ~s([data-role="tab-tore"]))
    assert has_element?(bar(view), ~s([data-role="tab-table"][aria-current="page"]))

    render_hook(bar(view), "here", %{"path" => "/recipes/4/cook"})
    assert has_element?(bar(view), ~s([data-role="tab-table"][aria-current="page"]))

    render_hook(bar(view), "here", %{"path" => "/plan"})
    refute has_element?(bar(view), "#tell")
    refute has_element?(bar(view), ~s([data-role="tab-table"][aria-current]))
  end

  test "Tore opens the chat over the page, which it returns to, query string and all", %{
    conn: conn
  } do
    {:ok, view, _html} = live(conn, ~p"/recipes")
    render_hook(bar(view), "here", %{"path" => "/recipes", "search" => "?tag=fisk"})

    assert bar(view) |> element(~s([data-role="tab-tore"])) |> render() =~
             ~s(href="/capture?return_to=%2Frecipes%3Ftag%3Dfisk")
  end

  describe "the drawer" do
    test "holds the rest of the app, each place a thing", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/plan")
      render_hook(bar(view), "here", %{"path" => "/plan"})

      for {name, href} <- [
            plan: "/plan",
            shop: "/shop",
            home: "/pantry",
            recipes: "/recipes",
            deals: "/deals",
            budget: "/budget",
            chats: "/capture?return_to=%2Fplan",
            settings: "/settings"
          ] do
        assert has_element?(
                 bar(view),
                 ~s([data-role="menu"] [data-role="menu-#{name}"][href="#{href}"] [data-thing="#{name}"])
               )
      end
    end

    test "marks where you are; prep counts as the plan, a recipe's page as Recipes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")
      here = ~s([data-role="menu"] a[aria-current="page"])

      for {path, name} <- [
            {"/prep", "plan"},
            {"/recipes", "recipes"},
            {"/budget/receipts/1", "budget"}
          ] do
        render_hook(bar(view), "here", %{"path" => path})
        assert bar(view) |> element(here) |> render() =~ ~s(data-role="menu-#{name}")
      end

      render_hook(bar(view), "here", %{"path" => "/today"})
      refute has_element?(bar(view), here)
    end
  end

  describe "the sidebar, on a wide screen" do
    setup do
      {:ok, buns} =
        Tore.Recipes.create(home_scope(), %{title: "Kanelbullar", recipe_type: :baking})

      :ok = Tore.Recipes.set_favorite(home_scope(), buns.id, true)
      :ok
    end

    test "a new name for the household shows in the sidebar at once", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/settings/name")
      render_hook(bar(view), "here", %{"path" => "/settings/name", "wide" => true})

      view
      |> form(~s(form[phx-submit="rename_household"]), %{name: "Rydholms"})
      |> render_submit()

      assert bar(view) |> element(~s([data-role="sidebar"])) |> render() =~ "Rydholms"
    end

    test "holds the table and every place in the drawer, and marks where you are", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")
      render_hook(bar(view), "here", %{"path" => "/recipes", "wide" => true})

      places =
        bar(view)
        |> element(~s([data-role="sidebar"]))
        |> render()
        |> Floki.parse_fragment!()
        |> Floki.find(~s([data-role="side-tab"]))
        |> Enum.flat_map(&Floki.attribute(&1, "href"))

      assert places ==
               ~w(/today /plan /shop /pantry /recipes /deals /budget /capture?return_to=%2Frecipes /settings)

      assert bar(view)
             |> element(~s([data-role="sidebar"] a[aria-current="page"]))
             |> render() =~ ~s(href="/recipes")
    end

    test "has the rest of the week, starred recipes and the collections", %{conn: conn} do
      {:ok, stew} =
        Tore.Recipes.create(home_scope(), %{title: "Kycklinggryta", recipe_type: :meal})

      today = Tore.Clock.today()
      plan_id = Tore.Streams.plan(home_scope(), Tore.Streams.monday(today))
      Tore.Planning.assign_recipe(home_scope(), plan_id, Tore.Streams.slot_key(today), stew.id, 4)

      {:ok, view, _html} = live(conn, ~p"/plan")
      render_hook(bar(view), "here", %{"path" => "/plan", "wide" => true})

      tonight =
        bar(view)
        |> element(~s([data-role="menu-day"][href="/recipes?id=#{stew.id}"]))
        |> render()

      assert tonight =~ "Kycklinggryta"
      assert tonight =~ "ikväll"

      days = Regex.scan(~r/data-role="menu-day"/, render(bar(view)))
      assert length(days) == 8 - Date.day_of_week(today)

      assert bar(view)
             |> element(~s([data-role="menu-collection"][href="/recipes?type=meal"]))
             |> render() =~ ~r/Middag.*1/s
    end

    test "shows the menu's sections, read again on every move", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")
      render_hook(bar(view), "here", %{"path" => "/today", "wide" => true})

      assert bar(view)
             |> element(~s([data-role="sidebar"] [data-role="menu-favorite"]))
             |> render() =~ "Kanelbullar"

      assert [_where_you_are] =
               Regex.scan(
                 ~r/is-current/,
                 bar(view) |> element(~s([data-role="sidebar"])) |> render()
               )

      {:ok, salsa} =
        Tore.Recipes.create(home_scope(), %{title: "Salsa verde", recipe_type: :component})

      :ok = Tore.Recipes.set_favorite(home_scope(), salsa.id, true)
      render_hook(bar(view), "here", %{"path" => "/plan", "wide" => true})
      assert render(bar(view)) =~ "Salsa verde"
    end

    test "a narrow screen reads nothing for it", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/today")
      render_hook(bar(view), "here", %{"path" => "/today"})
      assert has_element?(bar(view), ~s([data-role="sidebar"]))
      refute has_element?(bar(view), ~s([data-role="sidebar"] [data-role="menu-favorite"]))
    end
  end

  test "a collection picked in the sidebar opens Recipes on it", %{conn: conn} do
    {:ok, _} = Tore.Recipes.create(home_scope(), %{title: "Salsa verde", recipe_type: :component})
    {:ok, _} = Tore.Recipes.create(home_scope(), %{title: "Pannkakor", recipe_type: :baking})

    {:ok, _view, html} = live(conn, ~p"/recipes?type=component")
    assert html =~ "Salsa verde"
    refute html =~ "Pannkakor"
  end
end
