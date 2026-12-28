defmodule ToreWeb.PlannerLiveTest do
  use ToreWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Mox
  import Tore.FakePi

  alias Tore.{Recipes, Planning}

  setup :verify_on_exit!

  setup do
    user = user_fixture(name: "Gustaf")

    {:ok, recipe} =
      Recipes.create(home_scope(), %{
        title: "Roast chicken",
        recipe_type: :meal,
        base_servings: 6,
        prep_time_minutes: 10,
        cook_time_minutes: 60
      })

    %{user: user, recipe: recipe}
  end

  defp authed(conn, user), do: Plug.Test.init_test_session(conn, %{user_id: user.id})

  defp this_plan_id do
    today = Tore.Clock.today()
    dow = Date.day_of_week(today)
    week_start = Date.add(today, -(dow - 1))
    Tore.Streams.plan(home_scope(), week_start)
  end

  describe "a week Tore planned itself" do
    test "says so, and Ångra takes its dinners back off", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      week = Tore.Clock.today() |> Tore.Streams.monday() |> Date.add(7)

      job =
        Tore.Repo.insert!(%Tore.Agent.Job{
          household_id: home_scope().household_id,
          task: "plan_week",
          week: week,
          status: :succeeded
        })

      {:reply, %{"result" => %{"isError" => false}}} =
        Tore.Mcp.handle(%{home_scope() | pi_session: "plan_week-#{job.id}"}, %{
          "jsonrpc" => "2.0",
          "id" => 1,
          "method" => "tools/call",
          "params" => %{
            "name" => "set_dinner",
            "arguments" => %{"date" => Date.to_iso8601(week), "recipe_id" => recipe.id}
          }
        })

      {:ok, lv, _html} = live(authed(conn, user), ~p"/plan")
      refute has_element?(lv, ~s([data-role="auto-planned"]))

      render_click(lv, "next_week", %{})
      assert lv |> element(~s([data-role="auto-planned"])) |> render() =~ "Tore planerade veckan"

      lv |> element(~s([data-role="auto-planned"] button), "Ångra") |> render_click()

      refute has_element?(lv, ~s([data-role="auto-planned"]))
      {:ok, plan} = Planning.load_plan(home_scope(), Tore.Streams.plan(home_scope(), week))
      assert plan.slots["mon_dinner"][:recipe_id] == nil
    end
  end

  describe "the week's list" do
    test "tonight's dish is tagged, and the open days ahead are New dinner rows", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      today = Tore.Clock.today()
      key = Tore.Streams.slot_key(today)
      {:ok, _} = Planning.assign_recipe(home_scope(), this_plan_id(), key, recipe.id, 4)

      {:ok, lv, _html} = conn |> authed(user) |> live(~p"/plan")

      tonight = lv |> element("#slot-#{key}") |> render()
      assert tonight =~ "Roast chicken"
      assert tonight =~ "Ikväll"

      open_ahead = 7 - Date.day_of_week(today)
      rows = Regex.scan(~r/data-role="new-dinner"/, render(lv))
      assert length(rows) == open_ahead

      # The row says what the day is, not how many it serves.
      refute tonight =~ "4 portioner"
    end

    test "a dinner's name opens its recipe; its plate opens the day", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      key = Tore.Streams.slot_key(Tore.Clock.today())
      {:ok, _} = Planning.assign_recipe(home_scope(), this_plan_id(), key, recipe.id, 4)
      {:ok, lv, _html} = conn |> authed(user) |> live(~p"/plan")

      assert {:error, {:live_redirect, %{to: to}}} =
               lv |> element("#slot-#{key} [data-role=day-title]") |> render_click()

      assert to == "/recipes?id=#{recipe.id}"
    end

    test "a dinner cooked on its day is tagged Cooked instead of Tonight", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      today = Tore.Clock.today()
      key = Tore.Streams.slot_key(today)
      {:ok, _} = Planning.assign_recipe(home_scope(), this_plan_id(), key, recipe.id, 4)
      :ok = Recipes.record_used(home_scope(), recipe.id)

      {:ok, lv, _html} = conn |> authed(user) |> live(~p"/plan")

      tonight = lv |> element("#slot-#{key}") |> render()
      assert tonight =~ "Lagad"
      refute tonight =~ "Ikväll"

      # What's been eaten isn't eaten out or skipped any more.
      sheet = render_click(lv, "open_slot", %{"slot_key" => key})
      assert sheet =~ "Byt rätt"
      refute has_element?(lv, "#day-sheet button[phx-click=toggle_eating_out]")
      refute has_element?(lv, "#day-sheet button[phx-click=toggle_skipped]")
    end
  end

  describe "the month" do
    test "shows each day's dinner, steps by month, and a day opens its week", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      today = Tore.Clock.today()
      key = Tore.Streams.slot_key(today)
      {:ok, _} = Planning.assign_recipe(home_scope(), this_plan_id(), key, recipe.id, 4)

      {:ok, lv, _html} = conn |> authed(user) |> live(~p"/plan")
      html = lv |> element(~s([data-view="month"])) |> render_click()

      assert has_element?(lv, "#plan-month")
      assert html =~ "1 middag planerad"
      # The heading is the month, capitalised: "November 2026".
      assert html =~ ~r/[A-ZÅÄÖ][a-zåäö]+ #{today.year}/u
      assert has_element?(lv, ~s(#plan-month [data-date="#{today}"]), "Roast chicken")
      refute has_element?(lv, "#slot-#{key}")

      lv |> element(~s(button[aria-label="Nästa månad"])) |> render_click()
      refute has_element?(lv, ~s(#plan-month [data-date="#{today}"]))
      lv |> element(~s(button[aria-label="Föregående månad"])) |> render_click()

      lv |> element(~s(#plan-month [data-date="#{today}"])) |> render_click()
      refute has_element?(lv, "#plan-month")
      assert lv |> element("#slot-#{key}") |> render() =~ "Roast chicken"
    end
  end

  describe "slot modal" do
    test "open_slot loads suggestions and shows modal", %{conn: conn, user: user, recipe: recipe} do
      conn = authed(conn, user)
      {:ok, lv, _html} = live(conn, "/plan")

      html = render_click(lv, "open_slot", %{"slot_key" => "mon_dinner"})
      assert html =~ "Måndagens middag"

      # With nothing on the day the book is open at once, and the recipe is in it.
      :timer.sleep(150)
      html = render(lv)
      assert html =~ recipe.title
    end

    test "save with selected recipe fires assign and closes modal", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      conn = authed(conn, user)
      {:ok, lv, _html} = live(conn, "/plan")
      render_click(lv, "open_slot", %{"slot_key" => "tue_dinner"})
      :timer.sleep(150)
      render_click(lv, "pick_recipe", %{"id" => to_string(recipe.id)})
      render_click(lv, "close_slot", %{})

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      assert state.slots["tue_dinner"].recipe_id == recipe.id
    end

    test "leftover day chips create leftover events on save", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      conn = authed(conn, user)
      {:ok, lv, _html} = live(conn, "/plan")
      render_click(lv, "open_slot", %{"slot_key" => "mon_dinner"})
      :timer.sleep(150)
      render_click(lv, "pick_recipe", %{"id" => to_string(recipe.id)})
      render_click(lv, "open_slot", %{"slot_key" => "mon_dinner"})
      render_click(lv, "toggle_leftover_day", %{"day" => "tue_dinner"})
      render_click(lv, "close_slot", %{})

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      assert state.slots["mon_dinner"].recipe_id == recipe.id
      assert state.slots["tue_dinner"].leftover == true
    end

    test "'No dinner planned' toggle saves as MealSkipped", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      # Pre-assign a meal so skip has something to act on
      Planning.assign_recipe(home_scope(), this_plan_id(), "wed_dinner", recipe.id, 4)

      conn = authed(conn, user)
      {:ok, lv, _html} = live(conn, "/plan")
      render_click(lv, "open_slot", %{"slot_key" => "wed_dinner"})
      :timer.sleep(150)
      render_click(lv, "toggle_skipped", %{})
      render_click(lv, "close_slot", %{})

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      assert state.slots["wed_dinner"].skipped == true
    end

    test "marks an empty day as eating out with a place and amount", %{conn: conn, user: user} do
      {:ok, lv, _html} = live(authed(conn, user), "/plan")
      render_click(lv, "open_slot", %{"slot_key" => "thu_dinner"})
      render_click(lv, "toggle_eating_out", %{})

      lv
      |> form("#eating-out-form", %{place: "Sushi", amount: "450"})
      |> render_submit()

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      assert Tore.Planning.State.eating_out?(state.slots["thu_dinner"])
      assert %{place: "Sushi", amount: "450"} = state.slots["thu_dinner"]

      assert lv |> element("#slot-thu_dinner") |> render() =~ "Äta ute"

      # Ångra opens the day again.
      lv |> element("#undo-bar button") |> render_click()
      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      refute Map.has_key?(state.slots, "thu_dinner")
    end

    test "a recipe is laid at once, and Ångra puts back what was there", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      {:ok, other} = Tore.Recipes.create(home_scope(), %{title: "Fiskgratäng"})
      Planning.assign_recipe(home_scope(), this_plan_id(), "wed_dinner", recipe.id, 3)

      {:ok, lv, _html} = live(authed(conn, user), "/plan")
      render_click(lv, "open_slot", %{"slot_key" => "wed_dinner"})
      render_click(lv, "pick_recipe", %{"id" => to_string(other.id)})

      refute has_element?(lv, "#day-sheet")
      assert has_element?(lv, "#undo-bar", "Fiskgratäng på onsdag.")
      lv |> element("#undo-bar button") |> render_click()

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      assert %{recipe_id: id, servings: 3} = state.slots["wed_dinner"]
      assert id == recipe.id
      assert lv |> element("#slot-wed_dinner") |> render() =~ recipe.title
      refute has_element?(lv, "#undo-bar")
    end

    test "Ångra goes back through each change", %{conn: conn, user: user, recipe: recipe} do
      {:ok, other} = Tore.Recipes.create(home_scope(), %{title: "Fiskgratäng"})
      {:ok, lv, _html} = live(authed(conn, user), "/plan")

      for id <- [recipe.id, other.id] do
        render_click(lv, "open_slot", %{"slot_key" => "wed_dinner"})
        render_click(lv, "pick_recipe", %{"id" => to_string(id)})
      end

      lv |> element("#undo-bar button") |> render_click()
      assert has_element?(lv, "#undo-bar", "#{recipe.title} på onsdag.")
      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      assert state.slots["wed_dinner"].recipe_id == recipe.id

      lv |> element("#undo-bar button") |> render_click()
      refute has_element?(lv, "#undo-bar")
      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      refute state.slots["wed_dinner"][:recipe_id]
    end

    test "a dinner can be taken off, and put back", %{conn: conn, user: user, recipe: recipe} do
      Planning.assign_recipe(home_scope(), this_plan_id(), "wed_dinner", recipe.id, 4)

      {:ok, lv, _html} = live(authed(conn, user), "/plan")
      render_click(lv, "open_slot", %{"slot_key" => "wed_dinner"})
      lv |> element("[data-role=remove-dinner]") |> render_click()

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      refute Map.has_key?(state.slots, "wed_dinner")

      assert has_element?(lv, "#undo-bar", "Onsdagens middag är borttagen.")
      lv |> element("#undo-bar button") |> render_click()
      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      assert state.slots["wed_dinner"].recipe_id == recipe.id
    end

    test "a skipped day can be opened again", %{conn: conn, user: user, recipe: recipe} do
      Planning.assign_recipe(home_scope(), this_plan_id(), "wed_dinner", recipe.id, 4)
      Planning.skip_meal(home_scope(), this_plan_id(), "wed_dinner")

      {:ok, lv, _html} = live(authed(conn, user), "/plan")
      render_click(lv, "open_slot", %{"slot_key" => "wed_dinner"})
      lv |> element("[phx-click=toggle_skipped]") |> render_click()

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      refute match?(%{skipped: true}, state.slots["wed_dinner"])
    end

    test "leftovers say which day they're from, and what's cooked ahead that it is", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      {:ok, soup} = Tore.Recipes.create(home_scope(), %{title: "Soppa"})
      plan = this_plan_id()

      Planning.assign_with_leftovers(home_scope(), plan, "mon_dinner", recipe.id, 4, [
        "wed_dinner"
      ])

      Planning.assign_recipe(home_scope(), plan, "fri_dinner", soup.id, 4)
      Planning.mark_made(home_scope(), plan, "fri_dinner")

      {:ok, lv, _html} = live(authed(conn, user), "/plan")
      day = fn key -> lv |> element("#slot-#{key}_dinner") |> render() end

      assert day.("mon") =~ "Rester till onsdag"
      assert day.("wed") =~ "Rester från måndag"
      assert day.("wed") =~ ~s(data-role="dome")
      assert day.("fri") =~ "Redan lagad"
      refute day.("mon") =~ "dome"
    end

    test "eating out cancels the day's recipe and needs no amount", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      Planning.assign_recipe(home_scope(), this_plan_id(), "wed_dinner", recipe.id, 4)
      {:ok, lv, _html} = live(authed(conn, user), "/plan")
      render_click(lv, "open_slot", %{"slot_key" => "wed_dinner"})
      render_click(lv, "toggle_eating_out", %{})
      lv |> form("#eating-out-form", %{place: "", amount: ""}) |> render_submit()

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      assert %{recipe_id: nil, amount: nil} = state.slots["wed_dinner"]
    end

    test "the sheet shows what was saved, and can add an amount later", %{conn: conn, user: user} do
      Planning.eat_out(home_scope(), this_plan_id(), "thu_dinner", %{place: "Sushi"})

      {:ok, lv, _html} = live(authed(conn, user), "/plan")
      html = render_click(lv, "open_slot", %{"slot_key" => "thu_dinner"})
      assert html =~ ~s(value="Sushi")

      lv |> form("#eating-out-form", %{place: "Sushi", amount: "300"}) |> render_submit()

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      assert %{place: "Sushi", amount: "300"} = state.slots["thu_dinner"]
    end

    test "'Not eating out' clears the day and its cost", %{conn: conn, user: user} do
      Planning.eat_out(home_scope(), this_plan_id(), "thu_dinner", %{amount: 300})

      {:ok, lv, _html} = live(authed(conn, user), "/plan")
      render_click(lv, "open_slot", %{"slot_key" => "thu_dinner"})
      render_click(lv, "clear_eating_out", %{})

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      refute Map.has_key?(state.slots, "thu_dinner")
    end

    test "picking a recipe replaces eating out", %{conn: conn, user: user, recipe: recipe} do
      Planning.eat_out(home_scope(), this_plan_id(), "thu_dinner", %{amount: 300})

      {:ok, lv, _html} = live(authed(conn, user), "/plan")
      render_click(lv, "open_slot", %{"slot_key" => "thu_dinner"})
      :timer.sleep(150)
      render_click(lv, "pick_recipe", %{"id" => to_string(recipe.id)})
      render_click(lv, "close_slot", %{})

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      assert state.slots["thu_dinner"].recipe_id == recipe.id
      refute Tore.Planning.State.eating_out?(state.slots["thu_dinner"])
    end

    test "search_slot_recipes event updates search state", %{conn: conn, user: user} do
      conn = authed(conn, user)
      {:ok, lv, _html} = live(conn, "/plan")
      render_click(lv, "open_slot", %{"slot_key" => "mon_dinner"})
      # drive the event directly rather than via form helper (avoids phx-click-away)
      html = render_change(lv, "search_slot_recipes", %{"q" => "salmon"})
      # modal still visible and search query reflected in input value
      assert html =~ ~s(value="salmon") or html =~ "salmon"
    end

    test "servings stepper bounded to 1..12", %{conn: conn, user: user, recipe: recipe} do
      Planning.assign_recipe(home_scope(), this_plan_id(), "mon_dinner", recipe.id, 4)
      conn = authed(conn, user)
      {:ok, lv, _html} = live(conn, "/plan")
      render_click(lv, "open_slot", %{"slot_key" => "mon_dinner"})
      :timer.sleep(150)

      # default 4 → click dec 5 times, should land on 1
      for _ <- 1..5, do: render_click(lv, "dec_servings", %{})
      html = render(lv)
      # extract the displayed number — the modal renders portions as "1"
      assert html =~ ~r/>\s*1\s*<\/span>\s*<button[^>]*phx-click="inc_servings"/

      # click inc 20 times, should cap at 12
      for _ <- 1..20, do: render_click(lv, "inc_servings", %{})
      html = render(lv)
      assert html =~ ~r/>\s*12\s*<\/span>\s*<button[^>]*phx-click="inc_servings"/
    end
  end

  describe "planning the open days" do
    setup :fake_pi

    test "one button asks pi to plan what's still open, and what pi says streams in", %{
      conn: conn,
      user: user,
      pi_log: log
    } do
      System.put_env("FAKE_PI_REPLY", "Planerade resten av veckan.")
      {:ok, view, _} = live(authed(conn, user), "/plan")
      today = Tore.Clock.today()
      open = 8 - Date.day_of_week(today)

      button = view |> element(~s([data-role="plan-week"]))

      assert render(button) =~
               if(open == 1, do: "Planera 1 dag", else: "Planera #{open} dagar")

      html = render_click(button)
      assert html =~ "Planerar de lediga dagarna…"

      # pi's words arrive before it settles, and settling ends the loading state.
      assert eventually_renders(view, "Planerade resten av veckan.", 80)
      assert eventually(fn -> not (render(view) =~ "Planerar de lediga dagarna…") end)

      [header, %{"type" => "prompt", "message" => message}] = pi_records(log)
      assert header["session"] == Tore.Pi.screen_session(scope_fixture(user))
      assert message =~ "open days from #{Date.to_iso8601(today)}"
    end

    test "a household that may not use pi is told why", %{conn: conn, user: user} do
      Application.delete_env(:tore, :pi)
      {:ok, view, _} = live(authed(conn, user), "/plan")

      html = view |> element(~s([data-role="plan-week"])) |> render_click()
      assert html =~ "Tore är inte här just nu."
      refute has_element?(view, ~s([data-role="pi-reply"]))
    end

    test "a week with every day planned has no button", %{conn: conn, user: user, recipe: recipe} do
      for day <- ~w(mon tue wed thu fri sat sun),
          do: Planning.assign_recipe(home_scope(), this_plan_id(), "#{day}_dinner", recipe.id, 4)

      {:ok, view, _} = live(authed(conn, user), "/plan")
      refute has_element?(view, ~s([data-role="plan-week"]))
    end
  end

  describe "opening a day and closing it again" do
    setup %{conn: conn, user: user, recipe: recipe} do
      Planning.assign_with_leftovers(home_scope(), this_plan_id(), "mon_dinner", recipe.id, 4, [
        "tue_dinner"
      ])

      %{conn: authed(conn, user)}
    end

    defp event_count do
      Tore.Repo.aggregate(Tore.EventStore.Event, :count, Tore.Scope.repo_opts(home_scope()))
    end

    test "writes nothing to the plan", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/plan")
      before = event_count()

      render_click(lv, "open_slot", %{"slot_key" => "mon_dinner"})
      render_click(lv, "close_slot", %{})

      assert event_count() == before
    end

    test "leaves a leftover day's portions alone", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/plan")

      render_click(lv, "open_slot", %{"slot_key" => "tue_dinner"})
      render_click(lv, "close_slot", %{})

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      assert %{servings: 2, leftover: true} = state.slots["tue_dinner"]
    end

    test "a leftover day with changed portions keeps them", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/plan")

      render_click(lv, "open_slot", %{"slot_key" => "tue_dinner"})
      render_click(lv, "inc_servings", %{})
      render_click(lv, "close_slot", %{})

      {:ok, state} = Planning.load_plan(home_scope(), this_plan_id())
      assert state.slots["tue_dinner"].servings == 3
    end
  end

  describe "a request from a day's sheet" do
    setup :fake_pi

    setup %{conn: conn, user: user} do
      %{conn: authed(conn, user)}
    end

    defp ask_about_monday(view, command) do
      view
      |> element(~s([phx-click="open_slot"][phx-value-slot_key="mon_dinner"]))
      |> render_click()

      view
      |> form(~s(form[phx-submit="slot_command"]), %{command: command})
      |> render_submit()
    end

    test "goes to their chat with the day it's about, and pi's answer shows", %{
      conn: conn,
      user: user,
      pi_log: log
    } do
      System.put_env("FAKE_PI_REPLY", "Vegetariskt på måndag nu.")
      {:ok, view, _} = live(conn, "/plan")
      html = ask_about_monday(view, "make it vegetarian")

      refute html =~ ~s(phx-submit="slot_command")
      assert html =~ "Ändrar planen…"
      assert eventually_renders(view, "Vegetariskt på måndag nu.", 80)
      assert eventually(fn -> not (render(view) =~ "Ändrar planen…") end)

      monday = Tore.Streams.monday(Tore.Clock.today())
      [header, %{"type" => "prompt", "message" => message}] = pi_records(log)
      assert header["session"] == Tore.Pi.screen_session(scope_fixture(user))
      assert message =~ "From the Plan screen"
      assert message =~ "Monday #{Date.to_iso8601(monday)}"
      assert message =~ "make it vegetarian"
    end

    test "without pi, says so", %{conn: conn} do
      Application.delete_env(:tore, :pi)
      {:ok, view, _} = live(conn, "/plan")

      assert ask_about_monday(view, "skip it") =~ "Tore är inte här just nu."
      refute has_element?(view, ~s([data-role="pi-working"]))
    end
  end

  describe "pinning a slot" do
    test "toggling pin in the modal persists a SlotPinned event", %{conn: conn, user: user} do
      conn = authed(conn, user)
      plan = this_plan_id()
      {:ok, lv, _html} = live(conn, "/plan")

      lv
      |> element(~s([phx-click="open_slot"][phx-value-slot_key="mon_dinner"]))
      |> render_click()

      lv |> element(~s(button[phx-click="toggle_pinned"])) |> render_click()

      {:ok, state} = Planning.load_plan(home_scope(), plan)
      assert Map.has_key?(state.pins, "mon_dinner")
    end

    test "toggling pin off persists a SlotUnpinned event", %{conn: conn, user: user} do
      conn = authed(conn, user)
      plan = this_plan_id()
      Planning.pin_slot(home_scope(), plan, "mon_dinner", true)
      {:ok, lv, _html} = live(conn, "/plan")

      lv
      |> element(~s([phx-click="open_slot"][phx-value-slot_key="mon_dinner"]))
      |> render_click()

      lv |> element(~s(button[phx-click="toggle_pinned"])) |> render_click()

      {:ok, state} = Planning.load_plan(home_scope(), plan)
      refute Map.has_key?(state.pins, "mon_dinner")
    end

    test "the day row shows a lock indicator when the slot is pinned", %{conn: conn, user: user} do
      conn = authed(conn, user)
      plan = this_plan_id()
      Planning.pin_slot(home_scope(), plan, "mon_dinner", true)
      {:ok, lv, _html} = live(conn, "/plan")

      # structural: the indicator lives inside the pinned slot's row, not just somewhere
      assert has_element?(lv, ~s(#slot-mon_dinner [data-pinned="true"]))
    end

    test "the day row shows no lock indicator when not pinned", %{conn: conn, user: user} do
      conn = authed(conn, user)
      {:ok, _lv, html} = live(conn, "/plan")
      refute html =~ ~s(data-pinned="true")
    end

    test "the pin toggle renders its Swedish label", %{conn: conn, user: user} do
      conn = authed(conn, user)
      {:ok, lv, _html} = live(conn, "/plan")

      html =
        lv
        |> element(~s([phx-click="open_slot"][phx-value-slot_key="mon_dinner"]))
        |> render_click()

      assert html =~ "Lås dagen"
    end

    test "opening an already-pinned slot shows the toggle in its 'on' state", %{
      conn: conn,
      user: user
    } do
      conn = authed(conn, user)
      plan = this_plan_id()
      Planning.pin_slot(home_scope(), plan, "mon_dinner", true)
      {:ok, lv, _html} = live(conn, "/plan")

      html =
        lv
        |> element(~s([phx-click="open_slot"][phx-value-slot_key="mon_dinner"]))
        |> render_click()

      # the modal's pin toggle reflects the pinned state: label "Låst", not "Lås dagen"
      assert html =~ "Låst"
      refute html =~ "Lås dagen"
    end
  end

  describe "focus param" do
    test "focus param highlights the named slot and not others", %{conn: conn, user: user} do
      conn = authed(conn, user)
      {:ok, _lv, html} = live(conn, "/plan?focus=mon_dinner")
      assert html =~ ~r/id="slot-mon_dinner"[^>]*is-focused/
      refute html =~ ~r/id="slot-tue_dinner"[^>]*is-focused/
    end

    test "no focus param highlights nothing", %{conn: conn, user: user} do
      conn = authed(conn, user)
      {:ok, _lv, html} = live(conn, "/plan")
      refute html =~ "ring-2 ring-[color:var(--accent)]"
    end
  end

  defp eventually_renders(view, substr, attempts)

  defp eventually_renders(view, substr, 0) do
    flunk(
      "Timed out waiting for #{inspect(substr)}.\nRendered:\n#{Phoenix.LiveViewTest.render(view)}"
    )
  end

  defp eventually_renders(view, substr, attempts) do
    if Phoenix.LiveViewTest.render(view) =~ substr do
      true
    else
      Process.sleep(25)
      eventually_renders(view, substr, attempts - 1)
    end
  end

  defp eventually(fun, attempts \\ 80)
  defp eventually(_fun, 0), do: false

  defp eventually(fun, attempts) do
    fun.() || (Process.sleep(25) && eventually(fun, attempts - 1))
  end

  test "links to this week's prep", %{conn: conn, user: user} do
    {:ok, view, _html} = conn |> authed(user) |> live(~p"/plan")

    {:ok, _prep, html} =
      view
      |> element(~s(a[data-role="prep-link"]))
      |> render_click()
      |> follow_redirect(conn |> authed(user), ~p"/prep")

    assert html =~ "phx-click=\"generate_guide\""
  end

  describe "lunch" do
    # Next week: every day is still ahead.
    defp next_week do
      today = Tore.Clock.today()
      Date.add(today, 8 - Date.day_of_week(today))
    end

    defp lunch_rows(lv),
      do: lv |> render() |> then(&Regex.scan(~r/data-role="lunch"/, &1)) |> length()

    # Next week's Saturday, Sunday and holidays, and `extra` days off.
    defp days_offering_lunch(extra \\ []) do
      Enum.count(0..6, fn n ->
        date = Date.add(next_week(), n)
        n >= 5 or Tore.Holidays.holiday?(date) or date in extra
      end)
    end

    # Next week's first working day that isn't a holiday, as its slots are keyed: a holiday offers lunch.
    defp plain_weekday do
      Enum.find_value(~w(mon tue wed thu fri) |> Enum.with_index(), fn {key, n} ->
        date = Date.add(next_week(), n)
        if not Tore.Holidays.holiday?(date), do: {key, date}
      end)
    end

    test "offered on the weekend, and on a day off, which says so", %{conn: conn, user: user} do
      {:ok, lv, _} = live(authed(conn, user), "/plan")
      render_click(lv, "next_week", %{})
      assert lunch_rows(lv) == days_offering_lunch()

      tuesday = Date.add(next_week(), 1)
      :ok = Planning.mark_days_off(home_scope(), [tuesday])
      {:ok, lv, _} = live(authed(conn, user), "/plan")
      render_click(lv, "next_week", %{})

      assert lunch_rows(lv) == days_offering_lunch([tuesday])
      assert has_element?(lv, "#slot-tue_dinner [data-role=day-off]", "Fridag")
    end

    test "+ Lunch plans one above the day's dinner", %{conn: conn, user: user, recipe: recipe} do
      {:ok, lv, _} = live(authed(conn, user), "/plan")
      render_click(lv, "next_week", %{})

      lv |> element("#slot-sat_dinner [data-role=lunch]") |> render_click()
      assert render(lv) =~ "Lördagens lunch"
      refute has_element?(lv, "button", "Hoppa över")
      assert has_element?(lv, "[data-role=add-lunch]") == false

      render_click(lv, "pick_recipe", %{"id" => to_string(recipe.id)})
      render_click(lv, "close_slot", %{})

      {:ok, plan} = Planning.load_plan(home_scope(), Tore.Streams.plan(home_scope(), next_week()))
      assert %{recipe_id: id} = plan.slots["sat_lunch"]
      assert id == recipe.id
      refute Map.has_key?(plan.slots, "sat_dinner")
      assert has_element?(lv, "#slot-sat_dinner [data-role=lunch]", recipe.title)
    end

    test "any day's sheet adds one, and a lunch's sheet removes it", %{
      conn: conn,
      user: user,
      recipe: recipe
    } do
      {day, date} = plain_weekday()
      {:ok, lv, _} = live(authed(conn, user), "/plan")
      render_click(lv, "next_week", %{})
      refute has_element?(lv, "#slot-#{day}_dinner [data-role=lunch]")

      render_click(lv, "open_slot", %{"slot_key" => "#{day}_dinner"})
      lv |> element("[data-role=add-lunch]") |> render_click()

      assert render(lv) =~
               "#{date |> ToreWeb.Dates.weekday_possessive() |> String.capitalize()} lunch"

      render_click(lv, "pick_recipe", %{"id" => to_string(recipe.id)})
      render_click(lv, "close_slot", %{})
      assert has_element?(lv, "#slot-#{day}_dinner [data-role=lunch]", recipe.title)

      render_click(lv, "open_slot", %{"slot_key" => "#{day}_lunch"})
      lv |> element("[data-role=remove-lunch]") |> render_click()

      {:ok, plan} = Planning.load_plan(home_scope(), Tore.Streams.plan(home_scope(), next_week()))
      refute Map.has_key?(plan.slots, "#{day}_lunch")
    end
  end

  describe "baking" do
    test "any day's sheet adds some, from the baking recipes, below that day's dinner", %{
      conn: conn,
      user: user,
      recipe: dinner
    } do
      {:ok, buns} =
        Tore.Recipes.create(home_scope(), %{title: "Kanelbullar", recipe_type: :baking})

      {:ok, lv, _} = live(authed(conn, user), "/plan")
      render_click(lv, "next_week", %{})
      refute has_element?(lv, "[data-role=bake]")

      render_click(lv, "open_slot", %{"slot_key" => "sat_dinner"})
      lv |> element("[data-role=add-bake]") |> render_click()
      assert render(lv) =~ "Lördagens bakning"
      refute has_element?(lv, "button", "Hoppa över")
      assert has_element?(lv, "[phx-click=pick_recipe][phx-value-id='#{buns.id}']")
      refute has_element?(lv, "[phx-click=pick_recipe][phx-value-id='#{dinner.id}']")

      render_click(lv, "pick_recipe", %{"id" => to_string(buns.id)})
      render_click(lv, "close_slot", %{})
      assert has_element?(lv, "#slot-sat_dinner [data-role=bake]", "Kanelbullar")

      render_click(lv, "open_slot", %{"slot_key" => "sat_bake"})
      lv |> element("[data-role=remove-bake]") |> render_click()
      refute has_element?(lv, "[data-role=bake]")
    end
  end
end
