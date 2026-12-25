defmodule ToreWeb.SettingsLiveTest do
  use ToreWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  setup do
    user = user_fixture(name: "Gustaf")
    conn = build_conn() |> Plug.Test.init_test_session(%{user_id: user.id})
    %{conn: conn, user: user}
  end

  test "lists the members, with no codes or roles", %{conn: conn, user: user} do
    {:ok, view, html} = live(conn, ~p"/settings/members")

    assert html =~ "Gustaf"
    assert html =~ user.username
    refute has_element?(view, ~s(button[phx-click="regenerate_code"]))
    refute has_element?(view, ~s(form[phx-submit="add_user"]))
  end

  test "Tore plans the coming week until someone turns it off on the list", %{conn: conn} do
    assert Tore.Household.get!(home_scope()).plans_week

    {:ok, view, _html} = live(conn, ~p"/settings")
    switch = ~s(button[role="switch"][phx-click="toggle_plans_week"])
    assert view |> element(switch) |> render() =~ ~s(aria-checked="true")

    view |> element(switch) |> render_click()
    assert view |> element(switch) |> render() =~ ~s(aria-checked="false")
    refute Tore.Household.get!(home_scope()).plans_week

    view |> element(switch) |> render_click()
    assert Tore.Household.get!(home_scope()).plans_week
  end

  describe "members" do
    defp add_member(view, username) do
      view |> form(~s(form[phx-submit="add_member"]), %{username: username}) |> render_submit()
    end

    test "adding someone who hasn't signed in says they join at their first sign-in", %{
      conn: conn
    } do
      {:ok, view, _html} = live(conn, ~p"/settings/members")

      add_member(view, "bo")

      # The new row flashes green; the field only empties.
      assert view |> element(~s([data-role="member"].row-added)) |> render() =~
               "Går med vid första inloggningen"

      assert has_element?(view, ~s([data-role="member"].row-added), "bo")
      refute has_element?(view, ~s(form[phx-submit="add_member"] .saved-flash))

      # The field empties: a new form, since the browser keeps what's typed in an input it's in.
      refute has_element?(view, "form#add-member-0")
      assert has_element?(view, ~s(form#add-member-1 input[name="username"]))
      refute view |> element(~s(form#add-member-1 input[name="username"])) |> render() =~ "bo"
    end

    test "a username that can't be added stays in the field", %{conn: conn, user: user} do
      {:ok, view, _html} = live(conn, ~p"/settings/members")
      add_member(view, user.username)

      assert view |> element(~s(form#add-member-0 input[name="username"])) |> render() =~
               user.username
    end

    test "adding someone who has an account flashes their row", %{conn: conn} do
      # Someone who signed in on their own, so they're in a household of their own.
      {:ok, _bo} =
        Tore.Accounts.sign_in(%{"sub" => "sub-bo", "preferred_username" => "bo", "name" => "Bo"})

      {:ok, view, _html} = live(conn, ~p"/settings/members")

      add_member(view, "bo")

      assert has_element?(view, ~s([data-role="member"].row-added), "Bo")
      refute has_element?(view, ~s{[data-role="member"]:not(.row-added)}, "Bo")
    end

    test "adding someone already a member says so", %{conn: conn, user: user} do
      {:ok, view, _html} = live(conn, ~p"/settings/members")

      assert add_member(view, user.username) =~ "Personen är redan medlem."
    end

    test "removing a member closes their open pages and their next request is elsewhere", %{
      conn: conn
    } do
      partner = user_fixture(name: "Partner")
      ToreWeb.Endpoint.subscribe("users_sessions:#{partner.id}")
      {:ok, view, _html} = live(conn, ~p"/settings/members")

      ask = ~s(button[phx-click="ask_remove_member"][phx-value-id="#{partner.id}"])
      yes = ~s(button[phx-click="remove_member"][phx-value-id="#{partner.id}"])

      # One tap only asks, and No leaves everything as it was.
      refute has_element?(view, yes)
      assert view |> element(ask) |> render_click() =~ "Ta bort Partner?"
      view |> element(~s(button[phx-click="keep_member"])) |> render_click()
      refute has_element?(view, yes)

      view |> element(ask) |> render_click()
      refute view |> element(yes) |> render_click() =~ "Partner"
      assert_receive %Phoenix.Socket.Broadcast{event: "disconnect"}
      {_partner, scope} = Tore.Accounts.get_session(partner.id)
      assert scope.household_id != home_scope().household_id
    end

    test "the switcher appears only for someone in two or more households", %{
      conn: conn,
      user: user
    } do
      {:ok, view, _html} = live(conn, ~p"/settings")
      refute has_element?(view, ~s(a[href="/settings/households"]))

      # Home holds something, so being added elsewhere adds a household rather than moving them.
      Tore.Repo.insert!(%Tore.Recipes.Recipe{
        household_id: home_scope().household_id,
        title: "Ärtsoppa",
        recipe_type: :meal
      })

      other = household_fixture(%{name: "Stugan"})
      {:ok, {:added, _}} = Tore.Members.add(scope_fixture(other), user.username)
      {:ok, view, _html} = live(conn, ~p"/settings")
      assert view |> element(~s(a[href="/settings/households"])) |> render() =~ "Dina hushåll"
      {:ok, view, _html} = live(conn, ~p"/settings/households")

      view
      |> element(~s(button[phx-click="switch_household"][phx-value-id="#{other.id}"]))
      |> render_click()

      assert {_user, %{household_id: id}} = Tore.Accounts.get_session(user.id)
      assert id == other.id
    end

    test "someone with the credits claim turns sponsorship on for the household" do
      user =
        user_fixture(name: "Sponsor")
        |> Ecto.Changeset.change(ai_enabled: true)
        |> Tore.Repo.update!()

      conn = build_conn() |> Plug.Test.init_test_session(%{user_id: user.id})
      {:ok, view, _html} = live(conn, ~p"/settings/ai")

      view |> element(~s(button[phx-click="toggle_ai_sponsor"])) |> render_click()

      assert Tore.Household.ai_sponsor(home_scope()).id == user.id
    end

    test "the sponsor adds $10 to this month's limit, and can take it back" do
      sponsor = Tore.Household.ai_sponsor(home_scope())
      conn = build_conn() |> Plug.Test.init_test_session(%{user_id: sponsor.id})
      {:ok, view, html} = live(conn, ~p"/settings/ai")

      assert html =~ "20,00 $"
      refute has_element?(view, ~s(button[phx-click="take_back_ai_extra"]))

      html = view |> element(~s(button[phx-click="add_ai_extra"])) |> render_click()

      assert html =~ "30,00 $"
      assert Tore.Household.ai_extra_this_month(home_scope()) == 10.0

      view |> element(~s(button[phx-click="take_back_ai_extra"])) |> render_click()

      assert Tore.Household.ai_extra_this_month(home_scope()) == 0.0
      refute has_element?(view, ~s(button[phx-click="take_back_ai_extra"]))
    end

    test "someone who isn't the sponsor sees the limit but can't add to it", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/settings/ai")

      assert html =~ "20,00 $"
      refute has_element?(view, ~s(button[phx-click="add_ai_extra"]))
    end

    test "says what each cost was for in words, whatever ran", %{conn: conn} do
      features = Enum.map(Tore.Agent.tasks(), &"pi_#{&1}") ++ ~w(learn pantry_lasts deal_picks)

      for feature <- features,
          do: Tore.Costs.log_llm_usage(home_scope(), %{feature: feature, cost_usd: 0.01})

      {:ok, _view, html} = live(conn, ~p"/settings/ai")
      for feature <- features, do: refute(html =~ ~r/>\s*#{feature}\s*</)
      assert html =~ "Hur länge varor håller"
    end

    test "someone without the claim sees no switch, and that AI is off", %{conn: conn} do
      Tore.Repo.update_all(Tore.Household.HouseholdSchema,
        set: [ai_sponsor_id: nil]
      )

      {:ok, view, html} = live(conn, ~p"/settings/ai")

      refute has_element?(view, ~s(button[phx-click="toggle_ai_sponsor"]))
      assert html =~ "AI är avstängt för det här hushållet."
    end

    test "the name is a plain field: Enter saves it, and saving flashes it green", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/settings/name")
      form = ~s(form[phx-submit="rename_household"])

      refute has_element?(view, form <> " .field [class*=ph-]")
      refute has_element?(view, form <> " .saved-flash")

      view |> form(form, %{name: "Rydholms"}) |> render_submit()
      assert home_household().name == "Rydholms"
      assert has_element?(view, form <> " .field.saved-flash")

      # Coming back to the page later, it's the field again, not a second flash.
      view |> element(~s(a[data-role="place-back"])) |> render_click()
      view |> element(~s(a[href="/settings/name"])) |> render_click()
      refute has_element?(view, form <> " .saved-flash")

      view |> form(form, %{name: "Rydholms"}) |> render_submit()
      assert has_element?(view, form <> " .field.saved-flash")

      # Typing again lets the next save flash anew.
      view |> form(form, %{name: "Rydholm"}) |> render_change()
      refute has_element?(view, form <> " .saved-flash")
    end
  end

  describe "an id the page didn't offer" do
    test "switching to a household you're not in leaves you where you are", %{
      conn: conn,
      user: user
    } do
      other = household_fixture(%{name: "Stugan"})
      {:ok, view, _html} = live(conn, ~p"/settings")

      render_click(view, "switch_household", %{"id" => to_string(other.id)})

      assert render(view) =~ "Inställningar"
      assert {_user, %{household_id: id}} = Tore.Accounts.get_session(user.id)
      assert id == home_scope().household_id
    end

    test "sponsoring without the credits claim changes nothing", %{conn: conn} do
      sponsor = Tore.Household.ai_sponsor(home_scope())
      {:ok, view, _html} = live(conn, ~p"/settings")

      render_click(view, "toggle_ai_sponsor", %{})

      assert render(view) =~ "Inställningar"
      assert Tore.Household.ai_sponsor(home_scope()).id == sponsor.id
    end
  end

  describe "kitchen memory" do
    setup do
      run =
        home_scope()
        |> Tore.Harness.KitchenRun.open(
          %{kind: "memory_update_run", actor: :system, input: %{}},
          DateTime.utc_now()
        )
        |> Tore.Repo.insert!()

      for {store, text} <- [{"profile", "Anna dislikes mushrooms"}, {"notes", "Friday pizza"}] do
        Tore.Repo.insert!(%Tore.Household.Memory{
          household_id: home_scope().household_id,
          store: store,
          text: text,
          run_id: run.id
        })
      end

      :ok
    end

    test "shows both parts and how full each is, with no confidence labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/settings/memory")

      # How full each part is, as a small blue bar beside the number, filled as far as that.
      for part <- ["profile", "notes"] do
        [meter] =
          html |> Floki.parse_document!() |> Floki.find(~s([data-part="#{part}"] [role="meter"]))

        [percent] = Floki.attribute(meter, "aria-valuenow")
        assert [_] = Floki.find(meter, ~s(.meter-fill[style="width: #{percent}%"]))
        assert html =~ "#{percent} % fullt"
      end

      assert html =~ "Anna dislikes mushrooms"
      assert html =~ "Friday pizza"
      assert html =~ "Hushållet"
      assert html =~ "Anteckningar"
      assert html =~ "2 % fullt"
      refute html =~ "säkerhet"
    end

    test "removing an entry forgets it for the household", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/settings/memory")
      [entry | _] = Tore.Household.Memory.list(home_scope(), "notes")

      html =
        view
        |> element(~s(button[phx-click="forget_memory"][phx-value-id="#{entry.id}"]))
        |> render_click()

      refute html =~ "Friday pizza"
      assert Tore.Household.Memory.list(home_scope(), "notes") == []
      # A part with nothing left in it isn't shown as an empty heading.
      refute html =~ "Anteckningar"
      assert html =~ "Hushållet"
    end
  end

  describe "the list" do
    test "each setting is a row with what it's set to, opening its page", %{conn: conn} do
      {:ok, _} = Tore.Household.update_preferences(home_scope(), %{allergies: ["nuts"]})
      {:ok, view, _html} = live(conn, ~p"/settings")

      for {section, value} <- [
            {"name", home_household().name},
            {"members", "#{length(Tore.Accounts.list_members(home_scope()))} personer"},
            {"food", "Aldrig nötter"},
            {"memory", "Inga än"},
            {"ai", "0,00 $"}
          ] do
        assert view
               |> element(~s(a[data-role="setting"][href="/settings/#{section}"]))
               |> render() =~
                 value
      end

      view |> element(~s(a[href="/settings/food"])) |> render_click()
      assert_patch(view, "/settings/food")

      assert has_element?(
               view,
               ~s(button[phx-click="toggle_allergy"][aria-pressed="true"]),
               "Nötter"
             )

      assert has_element?(view, ~s(a[data-role="place-back"][href="/settings"]))
    end

    test "light, dark or the system's look is chosen on the list", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/settings")

      for theme <- ~w(system light dark) do
        assert has_element?(view, ~s([data-role="look"] button[data-phx-theme="#{theme}"]))
      end
    end

    test "a section that isn't one is the list", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/settings/nope")
      assert has_element?(view, ~s(a[data-role="setting"]))
    end
  end

  test "a setting is a step in from the list, on the same wall", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/settings")
    assert has_element?(view, ~s(.place [data-thing="settings"]))
    refute has_element?(view, ~s([data-role="place-back"]))

    for {section, title} <- [{"members", "Medlemmar"}, {"food", "Kost och allergier"}] do
      {:ok, view, _html} = live(conn, ~p"/settings/#{section}")
      assert has_element?(view, ".place h1", title)
      assert has_element?(view, ~s(.place [data-thing="settings"]))
      assert has_element?(view, ~s(a[data-role="place-back"][href="/settings"]))
    end
  end

  test "has a way to sign out", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/settings")

    assert has_element?(view, ~s(a[href="/logout"][data-method="delete"]))
  end

  test "settings no longer links to run history", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/settings")

    refute html =~ "Körhistorik"
  end

  test "the household's language is shown and can't be changed", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/settings")

    assert html =~ "Svenska"
    refute has_element?(view, ~s(select[name="locale"]))
    refute has_element?(view, ~s(form[phx-change="update_locale"]))
  end
end
