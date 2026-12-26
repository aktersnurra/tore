defmodule Tore.Pantry.LastsTest do
  use Tore.DataCase, async: false

  import Ecto.Query

  alias Tore.{Costs, Pantry}
  alias Tore.Pantry.{Icons, Lasts}

  setup do
    for name <- ["Frukostdryck", "Kvällsmat", "Mackröra"] do
      {:ok, _, _, _} =
        Pantry.upsert_belief(home_scope(), %{catalogue_name: name, provenance: "manual"})
    end

    :ok
  end

  defp req, do: Req.new(plug: {Req.Test, __MODULE__})

  # Jev, as a household would have it: what's for breakfast goes in days, what's for sandwiches lasts
  # weeks, and what's for the evening is for dinner.
  defp jev do
    test = self()

    Req.Test.stub(__MODULE__, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      %{"questions" => questions, "state" => state} = Jason.decode!(body)
      send(test, {:asked, questions})
      send(test, {:state, state})

      answers =
        Map.new(questions, fn {key, %{"instructions" => text}} ->
          text = String.downcase(text)

          choice =
            cond do
              key =~ "icon" and text =~ "frukostdryck" -> "milk"
              key =~ "icon" and text =~ "mackröra" -> "butter"
              key =~ "icon" -> "pasta"
              text =~ "frukostdryck" -> "days"
              text =~ "mackröra" -> "weeks"
              true -> "cooking"
            end

          {key, %{"choice" => choice, "confidence" => 0.8}}
        end)

      Req.Test.json(conn, %{"answers" => answers, "usage" => %{"cost" => 0.0001}})
    end)
  end

  defp icons do
    for item <- Pantry.list_kept(home_scope()), into: %{}, do: {item.name, item.ingredient.icon}
  end

  defp half_lives,
    do: Map.new(Pantry.list_inventory(home_scope()), &{&1.name, &1.half_life_days})

  test "Jev says how each thing in the pantry is used, and that gives it its half-life" do
    jev()

    assert {:ok, 3} = Lasts.sort(home_scope(), req: req(), api_key: "k")
    assert_received {:asked, questions}

    {lasts, icons} = Enum.split_with(questions, fn {key, _q} -> key =~ "lasts" end)

    assert length(lasts) == 3 and length(icons) == 3
    assert Enum.all?(questions, fn {_key, q} -> q["type"] == "choice" end)

    assert Enum.all?(lasts, fn {_key, q} ->
             Map.keys(q["criteria"]) == ["cooking", "days", "week", "weeks"]
           end)

    pictures = Icons.none() |> then(&[&1 | Icons.all()]) |> Enum.sort()
    assert Enum.all?(icons, fn {_key, q} -> Enum.sort(Map.keys(q["criteria"])) == pictures end)

    assert half_lives() == %{"frukostdryck" => 3, "mackröra" => 21, "kvällsmat" => nil}
    assert [{"pantry_lasts", 1, _cost}] = Costs.llm_calls_this_month_by_feature(home_scope())
  end

  test "what no picture fits is remembered as that, and not asked about again" do
    Req.Test.stub(__MODULE__, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)

      answers =
        Map.new(Jason.decode!(body)["questions"], fn {key, _} ->
          {key,
           %{"choice" => if(key =~ "icon", do: "none", else: "cooking"), "confidence" => 0.8}}
        end)

      Req.Test.json(conn, %{"answers" => answers, "usage" => %{"cost" => 0.0001}})
    end)

    assert {:ok, 3} = Lasts.sort(home_scope(), req: req(), api_key: "k")
    assert {:ok, 0} = Lasts.sort(home_scope(), req: req(), api_key: "k")
    assert Tore.PictureBank.undrawn(home_scope()) == ["Frukostdryck", "Kvällsmat", "Mackröra"]
  end

  # "morot" alone got salt and "russin" rice: a Swedish word, out of context, is a guess.
  test "Jev is told what language the names are in, and the section of each it asks about" do
    jev()

    {:ok, recipe} =
      Tore.Recipes.create(home_scope(), %{title: "Gryta", ingredients: [%{name: "hemlis"}]})

    [%{ingredient: secret}] =
      Tore.Repo.preload(recipe, recipe_ingredients: :ingredient).recipe_ingredients

    {:ok, _} = secret |> Ecto.Changeset.change(category: "produce") |> Tore.Repo.update()

    assert {:ok, 1} = Lasts.icons(home_scope(), [secret.id], req: req(), api_key: "k")
    assert_received {:state, state}
    assert Enum.any?(state, &(&1 =~ "Swedish"))
    assert_received {:asked, questions}
    %{"instructions" => question} = questions["icon_#{secret.id}"]
    assert question =~ "hemlis" and question =~ "produce"
  end

  test "a household that hasn't chosen its language yet is asked without one" do
    jev()

    Tore.Repo.update_all(
      from(h in Tore.Household.HouseholdSchema, where: h.id == ^home_scope().household_id),
      set: [locale: nil]
    )

    assert {:ok, 3} = Lasts.sort(home_scope(), req: req(), api_key: "k")
    assert_received {:state, state}
    refute Enum.any?(state, &(&1 =~ "written in"))
  end

  # A learn job's merge can delete an ingredient while Jev is answering about it.
  test "something gone by the time Jev answers is skipped, and the rest is kept" do
    jev()
    [butter] = for item <- Pantry.list_kept(home_scope()), item.name == "mackröra", do: item

    Req.Test.stub(__MODULE__, fn conn ->
      :ok = Pantry.remove_item(home_scope(), butter.id)

      Tore.Repo.delete_all(
        from(i in Tore.Recipes.Ingredient, where: i.id == ^butter.ingredient_id),
        Tore.Scope.repo_opts(home_scope())
      )

      {:ok, body, conn} = Plug.Conn.read_body(conn)

      answers =
        Map.new(Jason.decode!(body)["questions"], fn {key, _} ->
          {key,
           %{"choice" => if(key =~ "icon", do: "pasta", else: "cooking"), "confidence" => 0.8}}
        end)

      Req.Test.json(conn, %{"answers" => answers, "usage" => %{"cost" => 0.0001}})
    end)

    assert {:ok, 2} = Lasts.sort(home_scope(), req: req(), api_key: "k")
  end

  test "tonight's ingredients that aren't kept get a picture, and nothing else is asked" do
    jev()

    {:ok, recipe} =
      Tore.Recipes.create(home_scope(), %{
        title: "Gryta",
        ingredients: [%{name: "hemlis"}, %{name: "vitlök"}]
      })

    [secret, garlic] =
      for %{ingredient: ingredient} <-
            Tore.Repo.preload(recipe, recipe_ingredients: :ingredient).recipe_ingredients,
          do: ingredient

    # The words in "vitlök" say what it looks like, so Jev isn't asked.
    ids = [secret.id, garlic.id]
    assert {:ok, 1} = Lasts.icons(home_scope(), ids, req: req(), api_key: "k")
    assert_received {:asked, questions}
    assert Map.keys(questions) == ["icon_#{secret.id}"]

    secret = Tore.Repo.reload!(secret, Tore.Scope.repo_opts(home_scope()))
    assert secret.icon == "pasta" and secret.lasts == nil

    # Once it has one, it isn't asked again.
    assert {:ok, 0} = Lasts.icons(home_scope(), [secret.id], req: req(), api_key: "k")
    refute_received {:asked, _}
  end

  test "what Jev says reaches the pantry's screens" do
    Phoenix.PubSub.subscribe(Tore.PubSub, Pantry.topic(home_scope()))
    jev()
    {:ok, 3} = Lasts.sort(home_scope(), req: req(), api_key: "k")

    assert_received :pantry_changed
  end

  test "Jev picks each thing's picture from the ones there are" do
    jev()
    {:ok, 3} = Lasts.sort(home_scope(), req: req(), api_key: "k")

    assert icons() == %{"frukostdryck" => "milk", "mackröra" => "butter", "kvällsmat" => "pasta"}
  end

  test "what its name says the picture of is asked only how it's used" do
    jev()
    {:ok, 3} = Lasts.sort(home_scope(), req: req(), api_key: "k")
    assert_received {:asked, _}

    {:ok, _, _, _} =
      Pantry.upsert_belief(home_scope(), %{catalogue_name: "Tomater", provenance: "manual"})

    assert {:ok, 1} = Lasts.sort(home_scope(), req: req(), api_key: "k")
    assert_received {:asked, questions}
    assert ["lasts_" <> _] = Map.keys(questions)
    assert {:ok, 0} = Lasts.sort(home_scope(), req: req(), api_key: "k")
  end

  test "a picture there isn't isn't kept, so it's asked again" do
    Req.Test.stub(__MODULE__, fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      %{"questions" => questions} = Jason.decode!(body)

      answers =
        Map.new(questions, fn {key, _q} ->
          choice = if key =~ "icon", do: "spaceship", else: "cooking"
          {key, %{"choice" => choice, "confidence" => 0.8}}
        end)

      Req.Test.json(conn, %{"answers" => answers, "usage" => %{"cost" => 0.0001}})
    end)

    {:ok, _} = Lasts.sort(home_scope(), req: req(), api_key: "k")

    assert icons() == %{"frukostdryck" => nil, "mackröra" => nil, "kvällsmat" => nil}
  end

  test "what's judged already is asked only for what it lacks" do
    jev()
    {:ok, 3} = Lasts.sort(home_scope(), req: req(), api_key: "k")
    assert_received {:asked, _}

    Tore.Repo.update_all(
      Tore.Recipes.Ingredient,
      [set: [icon: nil]],
      Tore.Scope.repo_opts(home_scope())
    )

    assert {:ok, 3} = Lasts.sort(home_scope(), req: req(), api_key: "k")
    assert_received {:asked, questions}
    assert Enum.all?(Map.keys(questions), &(&1 =~ "icon"))
    assert icons()["frukostdryck"] == "milk"
  end

  test "each thing is asked about once" do
    jev()
    {:ok, 3} = Lasts.sort(home_scope(), req: req(), api_key: "k")
    assert_received {:asked, _}

    assert {:ok, 0} = Lasts.sort(home_scope(), req: req(), api_key: "k")
    refute_received {:asked, _}
  end

  test "the household's own rhythm beats Jev's guess" do
    jev()
    {:ok, 3} = Lasts.sort(home_scope(), req: req(), api_key: "k")
    :ok = Tore.Basics.ask(home_scope(), [%{name: "Frukostdryck"}])

    assert %{"frukostdryck" => 7} = half_lives()
  end

  test "a household without AI isn't asked about" do
    jev()
    unsponsored = scope_fixture(household_fixture())
    {:ok, _} = Pantry.add_item(unsponsored, %{name: "Frukostdryck"})

    assert {:error, :ai_unavailable} = Lasts.sort(unsponsored, req: req(), api_key: "k")
    refute_received {:asked, _}
  end
end
