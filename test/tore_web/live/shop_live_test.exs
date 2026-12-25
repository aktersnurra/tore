defmodule ToreWeb.ShopLiveTest do
  use ToreWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  import Mox
  import Tore.FakePi

  setup :verify_on_exit!
  setup :set_mox_from_context

  setup do
    user = user_fixture(name: "Gustaf")
    conn = build_conn() |> Plug.Test.init_test_session(%{user_id: user.id})
    %{conn: conn, user: user}
  end

  defp eventually(fun, attempts \\ 50)
  defp eventually(_fun, 0), do: flunk("Timed out waiting for condition")

  defp eventually(fun, attempts) do
    if fun.() do
      true
    else
      Process.sleep(10)
      eventually(fun, attempts - 1)
    end
  end

  describe "an item from an offer the store withdrew" do
    defp offer(name, attrs \\ %{}) do
      {:ok, _} =
        Tore.Deals.upsert_deals([
          Map.merge(
            %{
              chain: "ica",
              store: "ICA Maxi",
              product_name: name,
              valid_until: Date.add(Tore.Clock.today(), 2)
            },
            attrs
          )
        ])

      Tore.Repo.get_by!(Tore.Deals.Deal, product_name: name)
    end

    defp withdraw(deal),
      do: deal |> Ecto.Changeset.change(withdrawn_on: Tore.Clock.today()) |> Tore.Repo.update!()

    defp from_offer(deal, name) do
      list = Tore.Streams.shop_list(home_scope(), Tore.Streams.monday(Tore.Clock.today()))
      {:ok, _} = Tore.Shop.add_item(home_scope(), list, name, nil, nil, nil, deal_id: deal.id)
      list
    end

    defp names(list) do
      {:ok, %{items: items}} = Tore.Shop.load_list(home_scope(), list)
      items |> Map.values() |> Enum.map(& &1.name)
    end

    test "asks whether to keep it; Keep keeps it and doesn't ask again", %{conn: conn} do
      deal = offer("Laxfilé")
      list = from_offer(deal, "Lax")
      withdraw(deal)

      {:ok, view, _} = live(conn, ~p"/shop")
      assert has_element?(view, "[data-role=deal-gone]", "Erbjudandet")

      view |> element("[data-role=deal-gone] [data-role=keep]") |> render_click()

      refute has_element?(view, "[data-role=deal-gone]")
      assert names(list) == ["Lax"]
      {:ok, view, _} = live(conn, ~p"/shop")
      refute has_element?(view, "[data-role=deal-gone]")
    end

    test "Remove takes it off the list", %{conn: conn} do
      deal = offer("Laxfilé")
      list = from_offer(deal, "Lax")
      withdraw(deal)

      {:ok, view, _} = live(conn, ~p"/shop")
      view |> element("[data-role=deal-gone] [data-role=remove]") |> render_click()

      assert names(list) == []
      refute has_element?(view, "[data-role=deal-gone]")
    end

    test "an offer still on, or one that ran to its end, asks nothing", %{conn: conn} do
      from_offer(offer("Laxfilé"), "Lax")
      from_offer(offer("Glass", %{valid_until: Date.add(Tore.Clock.today(), -1)}), "Glass")

      {:ok, view, _} = live(conn, ~p"/shop")
      refute has_element?(view, "[data-role=deal-gone]")
    end

    test "nor does one already in the basket", %{conn: conn} do
      deal = offer("Laxfilé")
      list = from_offer(deal, "Lax")
      {:ok, %{items: items}} = Tore.Shop.load_list(home_scope(), list)
      [id] = Map.keys(items)
      {:ok, _} = Tore.Shop.check_item(home_scope(), list, id, nil)
      withdraw(deal)

      {:ok, view, _} = live(conn, ~p"/shop")
      refute has_element?(view, "[data-role=deal-gone]")
    end
  end

  test "sections follow a walk through the store: fruit and veg first, frozen last", %{
    conn: conn
  } do
    week = Tore.Streams.monday(Tore.Clock.today())
    list = Tore.Streams.shop_list(home_scope(), week)

    items =
      for {name, section} <- [
            {"Glass", "frozen"},
            {"Mjölk", "dairy"},
            {"Limpa", "bread"},
            {"Äpple", "produce"}
          ] do
        %{
          "id" => Ecto.UUID.generate(),
          "name" => name,
          "quantity" => nil,
          "unit" => nil,
          "section" => section,
          "checked" => false,
          "basic" => false
        }
      end

    {:ok, _} =
      Tore.Shop.append(home_scope(), list, %Tore.Shop.Commands.BuildList{
        week_start: week,
        items: items
      })

    {:ok, _view, html} = live(conn, ~p"/shop")

    positions =
      for label <- ["Frukt &amp; grönt", "Bröd", "Mejeri &amp; ägg", "Fryst"],
          do: :binary.match(html, label)

    assert Enum.all?(positions, &(&1 != :nomatch))
    assert positions == Enum.sort(positions)
  end

  test "the page says what's left, sections are boxes that shut, and ticked items are gone", %{
    conn: conn
  } do
    week = Tore.Streams.monday(Tore.Clock.today())
    list = Tore.Streams.shop_list(home_scope(), week)

    items =
      for {name, checked} <- [{"Äpple", false}, {"Päron", false}, {"Mjölk", true}] do
        %{
          "id" => Ecto.UUID.generate(),
          "name" => name,
          "quantity" => nil,
          "unit" => nil,
          "section" => if(name == "Mjölk", do: "dairy", else: "produce"),
          "checked" => checked,
          "basic" => false
        }
      end

    {:ok, _} =
      Tore.Shop.append(home_scope(), list, %Tore.Shop.Commands.BuildList{
        week_start: week,
        items: items
      })

    {:ok, view, html} = live(conn, ~p"/shop")

    assert html =~ "2 kvar · vecka #{Tore.Streams.week_number(week)}"

    assert view |> element(~s([aria-controls="items-produce"])) |> render() =~
             ~r/tag-green.*Frukt &amp; grönt.*2/s

    assert has_element?(view, ~s[#items-produce:not(.hidden)])
    refute has_element?(view, "#items-basket")
    refute has_element?(view, ~s([data-item-name="Mjölk"]))
  end

  describe "adding" do
    test "the add form has a submit button, so Enter adds, and it clears after each item", %{
      conn: conn
    } do
      {:ok, view, _} = live(conn, ~p"/shop")

      # A form of several text fields with no submit button never submits on Enter.
      assert has_element?(view, ~s(#add-item button[type="submit"]))

      # The scanner and send share the end of the field: scan while it's empty, send once there's
      # text (the page's CSS swaps them). Send is the form's only submit button.
      assert has_element?(view, ~s(#add-item .field-send [data-role="scan"]))
      assert has_element?(view, ~s(#add-item .field-send [data-role="send"][type="submit"]))
      refute has_element?(view, ~s{#add-item [type="submit"]:not([data-role="send"])})

      view |> form("#add-item", %{name: "feta"}) |> render_submit()
      assert_push_event(view, "reset_form", %{id: "add-item"})
      assert has_element?(view, ~s([data-item-name="feta"]))
    end
  end

  describe "one add field" do
    test "reads the amount and unit typed before the name", %{conn: conn} do
      {:ok, view, _} = live(conn, ~p"/shop")

      view |> form("#add-item", %{name: "2 l mjölk"}) |> render_submit()

      assert eventually(fn -> has_element?(view, ~s([data-item-name="mjölk"])) end)
      assert view |> element(~s([data-item-name="mjölk"])) |> render() =~ ~r/>\s*2 l\s*</
    end
  end

  describe "the week's dinners" do
    setup do
      {:ok, tacos} =
        Tore.Recipes.create(
          home_scope(),
          %{title: "Tacos", ingredients: [%{name: "tortilla", quantity: 8, unit: "st"}]}
        )

      today = Tore.Clock.today()
      plan = Tore.Streams.plan(home_scope(), Tore.Streams.monday(today))

      {:ok, _} =
        Tore.Planning.assign_recipe(home_scope(), plan, Tore.Streams.slot_key(today), tacos.id, 4)

      :ok
    end

    test "an empty list offers to make itself from them, and does", %{conn: conn} do
      {:ok, view, _} = live(conn, ~p"/shop")

      view |> element(~s([data-role="make-list"])) |> render_click()

      assert eventually(fn -> has_element?(view, ~s([data-item-name="tortilla"])) end)
      refute has_element?(view, ~s([data-role="make-list"]))
    end

    test "an item says which dinner it's for", %{conn: conn} do
      {:ok, view, _} = live(conn, ~p"/shop")
      view |> form("#add-item", %{name: "tortilla"}) |> render_submit()

      assert view |> element(~s([data-role="for-dinner"])) |> render() =~ "till kvällens tacos"
    end
  end

  describe "the offers" do
    alias Tore.Deals

    defp ica_offer(name) do
      store = Tore.Repo.insert!(%Deals.Store{name: "ICA Maxi", url: "https://example.test/ica"})

      Tore.Repo.insert!(%Deals.HouseholdStore{
        household_id: home_scope().household_id,
        store_id: store.id
      })

      {:ok, _} =
        Deals.upsert_deals([
          %{
            chain: "ica",
            store: "ICA Maxi",
            product_name: name,
            price: Decimal.new("15"),
            regular_price: Decimal.new("19"),
            valid_until: Date.add(Tore.Clock.today(), 2)
          }
        ])
    end

    test "are a tap away, saying how many usually bought aren't on the list", %{conn: conn} do
      ica_offer("MELLANMJÖLK")
      :ok = Tore.Basics.ask(home_scope(), [%{name: "Mjölk"}])

      mjolk =
        Tore.Repo.get_by!(
          Tore.Recipes.Ingredient,
          [name: "Mjölk"],
          Tore.Scope.repo_opts(home_scope())
        )

      :ok = Tore.Prices.Products.put(home_scope(), "MELLANMJÖLK", mjolk.id)

      {:ok, view, _} = live(conn, ~p"/shop")
      link = view |> element(~s(a[data-role="to-deals"][href="/deals"])) |> render()
      assert link =~ "Erbjudanden"
      assert link =~ "1 inte på listan"

      view |> form("#add-item", %{name: "Mjölk"}) |> render_submit()
      {:ok, view, _} = live(conn, ~p"/shop")
      refute view |> element(~s(a[data-role="to-deals"])) |> render() =~ "inte på listan"
    end

    test "are linked from an empty list too, beside what's at home", %{conn: conn} do
      {:ok, view, _} = live(conn, ~p"/shop")
      assert has_element?(view, ~s(a[data-role="to-deals"][href="/deals"]))
      assert has_element?(view, ~s(a[data-role="to-pantry"][href="/today?at=home"]))
    end
  end

  describe "changing and removing an item" do
    defp add(view, line), do: view |> form("#add-item", %{name: line}) |> render_submit()
    defp row(name), do: ~s(li[data-swipe-event="remove_item"][data-name="#{name}"])

    test "a swipe removes it, and Ångra puts it back with its amount", %{conn: conn} do
      {:ok, view, _} = live(conn, ~p"/shop")
      add(view, "2 st gurka")
      id = item_id_from_render(view)

      view |> element(row("gurka")) |> render_hook("remove_item", %{"id" => id})
      refute has_element?(view, ~s([data-item-name="gurka"]))
      assert view |> element("#undo-bar") |> render() =~ "gurka togs bort"

      view |> element("#undo-bar button", "Ångra") |> render_click()
      assert view |> element(row("gurka")) |> render() =~ "2 st"
      refute has_element?(view, "#undo-bar")
    end

    test "tapping its amount opens its sheet, where the amount is changed", %{conn: conn} do
      {:ok, view, _} = live(conn, ~p"/shop")
      add(view, "2 st gurka")

      view |> element(row("gurka") <> ~s( [data-role="amount"])) |> render_click()
      view |> form("#item-amount", %{amount: "3 st"}) |> render_submit()

      assert view |> element(row("gurka")) |> render() =~ "3 st"
      refute has_element?(view, "#item-sheet")
    end

    test "an item with no amount opens its sheet from its row too, and gets one there", %{
      conn: conn
    } do
      {:ok, view, _} = live(conn, ~p"/shop")
      add(view, "gurka")

      view |> element(row("gurka") <> ~s( [data-role="amount"])) |> render_click()
      assert has_element?(view, ~s(#item-amount [data-role="send"]))
      assert has_element?(view, ~s(#item-sheet [data-role="less"][disabled]))

      view |> element(~s(#item-sheet [data-role="more"])) |> render_click()
      assert view |> element(row("gurka")) |> render() =~ "2"
      assert has_element?(view, "#item-sheet")
    end

    test "− and + in its sheet change the amount a step at a time, never below one step", %{
      conn: conn
    } do
      {:ok, view, _} = live(conn, ~p"/shop")
      add(view, "2 st gurka")
      add(view, "500 g färs")

      view |> element(row("gurka") <> ~s( [data-role="amount"])) |> render_click()
      view |> element(~s(#item-sheet [data-role="more"])) |> render_click()
      assert view |> element(row("gurka")) |> render() =~ "3 st"
      view |> element(~s(#item-sheet [data-role="less"])) |> render_click()
      view |> element(~s(#item-sheet [data-role="less"])) |> render_click()
      assert view |> element(row("gurka")) |> render() =~ "1 st"
      assert has_element?(view, ~s(#item-sheet [data-role="less"][disabled]))

      render_click(view, "close_item_sheet", %{})
      view |> element(row("färs") <> ~s( [data-role="amount"])) |> render_click()
      view |> element(~s(#item-sheet [data-role="more"])) |> render_click()
      assert view |> element(row("färs")) |> render() =~ "600 g"
    end

    test "a tick puts it away at home, and Ångra takes it back off the pantry", %{conn: conn} do
      {:ok, view, _} = live(conn, ~p"/shop")
      add(view, "2 st gurka")
      id = item_id_from_render(view)
      assert Tore.Pantry.list_by_name(home_scope(), "gurka") == []

      view
      |> element(row("gurka") <> ~s( button[data-tick="#{id}"][aria-checked]))
      |> render_click()

      refute has_element?(view, ~s([data-item-name="gurka"]))
      # The list is done, so it says so, and there's no list to show as text.
      assert has_element?(view, ~s([data-role="all-bought"]))
      refute has_element?(view, ~s([data-role="as-text"]))
      assert [%{name: "gurka"}] = Tore.Pantry.list_by_name(home_scope(), "gurka")
      assert view |> element("#undo-bar") |> render() =~ "gurka lagd hemma"

      view |> element("#undo-bar button", "Ångra") |> render_click()

      assert view |> element(row("gurka")) |> render() =~ "2 st"
      assert Tore.Pantry.list_by_name(home_scope(), "gurka") == []
      refute has_element?(view, "#undo-bar")
    end

    test "Ta bort in its sheet removes it, with Ångra", %{conn: conn} do
      {:ok, view, _} = live(conn, ~p"/shop")
      add(view, "2 st gurka")

      view |> element(row("gurka") <> ~s( [data-role="amount"])) |> render_click()
      view |> element(~s(#item-sheet [data-role="sheet-remove"])) |> render_click()

      refute has_element?(view, ~s([data-item-name="gurka"]))
      assert has_element?(view, "#undo-bar")
    end
  end

  describe "grocery item object sheet" do
    setup :fake_pi

    test "long-pressing a grocery row opens an item sheet whose words go to pi about the item",
         %{conn: conn, user: user, pi_log: log} do
      System.put_env("FAKE_PI_REPLY", "Bytte till Apetina.")

      {:ok, view, _} = live(conn, ~p"/shop")

      view
      |> form(~s(form[phx-submit="add_item"]), %{name: "feta"})
      |> render_submit()

      item_id = item_id_from_render(view)

      view
      |> element(~s([phx-hook="LongPress"][data-item-name="feta"]))
      |> render_hook("open_item_sheet", %{"item_id" => item_id})

      assert render(view) =~ ~s(phx-submit="item_command")
      assert render(view) =~ "feta"

      view
      |> form(~s(form[phx-submit="item_command"]), %{command: "byt till Apetina 200 g"})
      |> render_submit()

      refute render(view) =~ ~s(phx-submit="item_command")
      assert eventually(fn -> has_element?(view, ~s([data-role="pi-reply"]), "Bytte") end)

      [header, %{"type" => "prompt", "message" => message}] = pi_records(log)
      assert header["session"] == Tore.Pi.screen_session(scope_fixture(user))
      assert message =~ ~s(From the Shop screen, about "feta")
      assert message =~ "byt till Apetina 200 g"
    end

    test "escape closes the item sheet without routing", %{conn: conn} do
      {:ok, view, _} = live(conn, ~p"/shop")

      view
      |> form(~s(form[phx-submit="add_item"]), %{name: "feta"})
      |> render_submit()

      item_id = item_id_from_render(view)

      view
      |> element(~s([phx-hook="LongPress"][data-item-name="feta"]))
      |> render_hook("open_item_sheet", %{"item_id" => item_id})

      assert render(view) =~ ~s(phx-submit="item_command")

      render_hook(view, "close_item_sheet", %{})

      refute render(view) =~ ~s(phx-submit="item_command")
    end
  end

  defp item_id_from_render(view) do
    [_, id] =
      Regex.run(~r/data-item-id="([^"]+)"/, render(view)) ||
        flunk("no grocery row with data-item-id rendered")

    id
  end
end
