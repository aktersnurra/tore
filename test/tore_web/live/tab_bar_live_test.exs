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

  test "at the table Tore is told on the spot; elsewhere what's said goes to the chat", %{
    conn: conn
  } do
    {:ok, view, _html} = live(conn, ~p"/today")

    render_hook(bar(view), "here", %{"path" => "/today"})
    assert has_element?(bar(view), "#tell[data-at-table]")
    assert has_element?(bar(view), ~s([data-role="tab-table"][aria-current="page"]))

    render_hook(bar(view), "here", %{"path" => "/recipes/4/cook"})
    assert has_element?(bar(view), ~s([data-role="tab-table"][aria-current="page"]))

    render_hook(bar(view), "here", %{"path" => "/plan"})
    refute has_element?(bar(view), "#tell[data-at-table]")
    refute has_element?(bar(view), ~s([data-role="tab-table"][aria-current]))
  end

  test "the line to Tore, and Tore behind it, are on every page", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/today")

    for path <- ["/today", "/plan", "/settings"] do
      render_hook(bar(view), "here", %{"path" => path})
      assert has_element?(bar(view), ".bar-line #tore svg")
      assert has_element?(bar(view), ~s(.bar-line #tell textarea[name="text"]))
      assert has_element?(bar(view), ~s(#tell input[type="file"][accept*=".pdf"]))
    end
  end

  test "a room in the kitchen is the place its list is", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/today")

    for {at, place} <- [{"shop", "shop"}, {"home", "home"}] do
      render_hook(bar(view), "here", %{"path" => "/today", "search" => "?at=#{at}"})
      assert has_element?(bar(view), ~s([data-role="stands-#{place}"][aria-current="page"]))
      refute has_element?(bar(view), ~s([data-role="tab-table"][aria-current]))
      # Tore is still told on the spot.
      assert has_element?(bar(view), "#tell[data-at-table]")
    end
  end

  test "the chat opens over the page, which it returns to, query string and all", %{
    conn: conn
  } do
    {:ok, view, _html} = live(conn, ~p"/recipes")
    render_hook(bar(view), "here", %{"path" => "/recipes", "search" => "?tag=fisk"})

    assert bar(view) |> element(~s(#tell [data-role="to-chat"])) |> render() =~
             ~s(href="/capture?return_to=%2Frecipes%3Ftag%3Dfisk")
  end

  describe "the drawer" do
    test "holds the rest of the app, each place a thing", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/plan")
      render_hook(bar(view), "here", %{"path" => "/plan"})

      for {name, href} <- [
            plan: "/plan",
            shop: "/today?at=shop",
            home: "/today?at=home",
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

  test "every place also stands on the counter, for a screen that's wide enough", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/today")
    render_hook(bar(view), "here", %{"path" => "/recipes"})

    counter =
      bar(view)
      |> element(~s([data-role="tab-bar"]))
      |> render()
      |> Floki.parse_fragment!()

    assert Floki.attribute(counter, "a", "href") ==
             ~w(/today /plan /today?at=shop /today?at=home /recipes /capture?return_to=%2Frecipes /deals /budget
                /capture?return_to=%2Frecipes /settings)

    assert [_where_you_are] = Floki.find(counter, ~s([data-role="stands-recipes"][aria-current]))
  end

  test "a link to a collection opens Recipes on it", %{conn: conn} do
    {:ok, _} = Tore.Recipes.create(home_scope(), %{title: "Salsa verde", recipe_type: :component})
    {:ok, _} = Tore.Recipes.create(home_scope(), %{title: "Pannkakor", recipe_type: :baking})

    {:ok, _view, html} = live(conn, ~p"/recipes?type=component")
    assert html =~ "Salsa verde"
    refute html =~ "Pannkakor"
  end
end
