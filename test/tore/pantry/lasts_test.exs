defmodule Tore.Pantry.LastsTest do
  use Tore.DataCase, async: false

  import Ecto.Query

  alias Tore.{Costs, Pantry}
  alias Tore.Pantry.{Icons, Lasts}

  setup do
    for name <- ["Mjölk", "Spaghetti", "Smör"] do
      {:ok, _, _, _} =
        Pantry.upsert_belief(home_scope(), %{catalogue_name: name, provenance: "manual"})
    end

    :ok
  end

  defp req, do: Req.new(plug: {Req.Test, __MODULE__})

  # Jev, as a household would have it: milk goes in days, butter lasts weeks, pasta is for dinner.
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
              key =~ "icon" and text =~ "mjölk" -> "milk"
              key =~ "icon" and text =~ "smör" -> "butter"
              key =~ "icon" -> "pasta"
              text =~ "mjölk" -> "days"
              text =~ "smör" -> "weeks"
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

    assert half_lives() == %{"mjölk" => 3, "smör" => 21, "spaghetti" => nil}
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
    assert Tore.PictureBank.undrawn(home_scope()) == ["Mjölk", "Smör", "Spaghetti"]
  end

  # "morot" alone got salt and "russin" rice: a Swedish word, out of context, is a guess.
  test "Jev is told what language the names are in, and the section of each it asks about" do
    jev()

    {:ok, recipe} =
      Tore.Recipes.create(home_scope(), %{title: "Morotskaka", ingredients: [%{name: "morot"}]})

    [%{ingredient: carrot}] =
      Tore.Repo.preload(recipe, recipe_ingredients: :ingredient).recipe_ingredients

    {:ok, _} = carrot |> Ecto.Changeset.change(category: "produce") |> Tore.Repo.update()

    assert {:ok, 1} = Lasts.icons(home_scope(), [carrot.id], req: req(), api_key: "k")
    assert_received {:state, state}
    assert Enum.any?(state, &(&1 =~ "Swedish"))
    assert_received {:asked, questions}
    %{"instructions" => question} = questions["icon_#{carrot.id}"]
    assert question =~ "morot" and question =~ "produce"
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
    [butter] = for item <- Pantry.list_kept(home_scope()), item.name == "smör", do: item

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
      Tore.Recipes.create(home_scope(), %{title: "Aglio", ingredients: [%{name: "Vitlök"}]})

    [%{ingredient: garlic}] =
      Tore.Repo.preload(recipe, recipe_ingredients: :ingredient).recipe_ingredients

    assert {:ok, 1} = Lasts.icons(home_scope(), [garlic.id], req: req(), api_key: "k")
    assert_received {:asked, questions}
    assert Map.keys(questions) == ["icon_#{garlic.id}"]

    garlic = Tore.Repo.reload!(garlic, Tore.Scope.repo_opts(home_scope()))
    assert garlic.icon == "pasta" and garlic.lasts == nil

    # Once it has one, it isn't asked again.
    assert {:ok, 0} = Lasts.icons(home_scope(), [garlic.id], req: req(), api_key: "k")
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

    assert icons() == %{"mjölk" => "milk", "smör" => "butter", "spaghetti" => "pasta"}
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

    assert icons() == %{"mjölk" => nil, "smör" => nil, "spaghetti" => nil}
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
    assert icons()["mjölk"] == "milk"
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
    :ok = Tore.Basics.ask(home_scope(), [%{name: "Mjölk"}])

    assert %{"mjölk" => 7} = half_lives()
  end

  test "a household without AI isn't asked about" do
    jev()
    unsponsored = scope_fixture(household_fixture())
    {:ok, _} = Pantry.add_item(unsponsored, %{name: "Mjölk"})

    assert {:error, :ai_unavailable} = Lasts.sort(unsponsored, req: req(), api_key: "k")
    refute_received {:asked, _}
  end
end
