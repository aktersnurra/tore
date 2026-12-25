defmodule ToreWeb.PrepLiveTest do
  use ToreWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  setup %{conn: conn} do
    user = user_fixture(name: "Gustaf")

    {:ok, _guide} =
      Tore.Prep.save_guide(home_scope(), %{
        week_start: Tore.Streams.monday(Tore.Clock.today()),
        timeline: [
          %{"task" => "Koka riset", "detail" => "Ris till tre middagar", "duration_min" => 20},
          %{"task" => "Rosta grönsakerna", "detail" => nil, "duration_min" => 35}
        ]
      })

    %{conn: Plug.Test.init_test_session(conn, %{user_id: user.id})}
  end

  test "the timeline can be followed one card at a time", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/prep")
    refute html =~ ~s(id="prep-steps")

    html = view |> element(~s([data-role="start-prep"])) |> render_click()
    assert html =~ ~s(id="prep-steps")
    assert html =~ "1 av 2"
    assert html =~ "Ris till tre middagar"
    assert html =~ "20 min"

    html = view |> element(~s([data-role="step-card"])) |> render_click()
    assert html =~ "2 av 2"
    assert html =~ "Klar"
  end

  test "all the steps are one tap away", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/prep")
    view |> element(~s([data-role="start-prep"])) |> render_click()

    render_click(view, "toggle_overview")
    assert has_element?(view, "#prep-steps-overview", "Rosta grönsakerna")

    view |> element(~s(#prep-steps-overview button[phx-value-to="1"])) |> render_click()
    assert render(view) =~ "2 av 2"
  end

  describe "a week without a guide" do
    import Tore.FakePi
    setup :fake_pi

    test "a new guide over an old one is asked about first", %{conn: conn} do
      monday = Tore.Streams.monday(Tore.Clock.today())

      {:ok, _} =
        Tore.Prep.save_guide(home_scope(), %{
          week_start: monday,
          timeline: [%{"task" => "Koka linserna", "duration_min" => 25}]
        })

      {:ok, view, _html} = live(conn, ~p"/prep")
      refute has_element?(view, ~s(button[phx-click="generate_guide"]))

      view |> element(~s(button[phx-click="ask_new_guide"])) |> render_click()
      assert has_element?(view, ~s(button[phx-click="generate_guide"]), "Ja, byt ut den här")

      view |> element(~s(button[phx-click="keep_guide"])) |> render_click()
      refute has_element?(view, ~s(button[phx-click="generate_guide"]))
      assert render(view) =~ "Koka linserna"
    end

    test "Generate guide asks pi, and the guide shows once pi saves it", %{
      conn: conn,
      pi_log: log
    } do
      monday = Tore.Streams.monday(Tore.Clock.today())
      Tore.Repo.delete_all(Tore.Prep.PrepGuide, household_id: home_scope().household_id)
      hold(log)

      {:ok, view, _html} = live(conn, ~p"/prep")

      assert view |> element(~s(button[phx-click="generate_guide"])) |> render_click() =~
               "Genererar din prepguide"

      {:ok, _} =
        Tore.Prep.save_guide(home_scope(), %{
          week_start: monday,
          timeline: [%{"task" => "Koka linserna", "duration_min" => 25}]
        })

      assert render(view) =~ "Koka linserna"
      release(log)
    end
  end
end
