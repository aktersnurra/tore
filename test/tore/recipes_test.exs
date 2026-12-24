defmodule Tore.RecipesTest do
  use Tore.DataCase, async: false
  import Mox
  alias Tore.Recipes
  alias Tore.Recipes.Ingredient

  setup :set_mox_from_context
  setup :verify_on_exit!

  defp recipe_attrs(overrides \\ %{}) do
    Map.merge(%{title: "Test Recipe", recipe_type: :meal}, overrides)
  end

  describe "picture_prompt/2" do
    test "sides the description names are in, and nothing else" do
      prompt = Recipes.picture_prompt(1, "Butter chicken with rice on the side.")
      assert prompt =~ "sides included"
      refute prompt =~ "no other food"
    end

    # Told to vary it, pi put 44 of 70 dishes on a wooden table; a list of signs of eating was
    # drawn all at once. Tore picks the surface, and pi names the one sign.
    test "each recipe keeps its own surface, and neighbours differ" do
      surface = fn id ->
        Recipes.picture_prompt(id, "Soup.") |> String.split("\n\n") |> Enum.at(1)
      end

      assert surface.(7) == surface.(7)
      assert 1..5 |> Enum.map(surface) |> Enum.uniq() |> length() == 5
      refute Recipes.picture_prompt(1, "Soup.") =~ "a few crumbs"
    end
  end

  describe "draw_picture/3" do
    test "draws the dish in the house style and stores it, without setting it" do
      Tore.Storage.Mock.reset()
      {:ok, recipe} = Recipes.create(home_scope(), recipe_attrs())

      assert {:ok, key} =
               Recipes.draw_picture(home_scope(), recipe.id, "Cinnamon buns in a tin. ")

      assert_received {:image_prompt, prompt}
      assert prompt == Recipes.picture_prompt(recipe.id, "Cinnamon buns in a tin. ")
      assert prompt =~ ~r/\ACinnamon buns in a tin\.\n\nA casual phone photo/
      assert prompt =~ "the flat look of an unedited phone photo"
      # Image models multiply a cut dish into a spread of slices unless told how many.
      assert prompt =~ "exactly one piece cut"

      assert key =~ ~r"\Ahouseholds/#{home_scope().household_id}/recipes/#{recipe.id}/.+\.jpg\z"
      assert {:ok, _png} = Tore.Storage.Mock.get_object(Tore.Storage.Buckets.recipes(), key)
      assert Recipes.get!(home_scope(), recipe.id).image_path == nil
    end

    test "makes the picture's small widths as soon as it's stored" do
      Tore.Storage.Mock.reset()
      {:ok, recipe} = Recipes.create(home_scope(), recipe_attrs())

      assert {:ok, key} = Recipes.draw_picture(home_scope(), recipe.id, "Soup.")

      for w <- Tore.Recipes.Pictures.widths() do
        assert {:ok, _} =
                 Tore.Storage.Mock.get_object(Tore.Storage.Buckets.recipes(), "#{key}.w#{w}.webp")
      end
    end

    test "what drawing it cost counts toward the household's AI spend" do
      Tore.Storage.Mock.reset()
      {:ok, recipe} = Recipes.create(home_scope(), recipe_attrs())

      assert {:ok, _key} = Recipes.draw_picture(home_scope(), recipe.id, "Soup.")

      assert [{"recipe_picture", 1, cost}] =
               Tore.Costs.llm_calls_this_month_by_feature(home_scope())

      assert cost > 0
    end
  end

  describe "snapshot/1 and restore/3" do
    test "put a recipe back as it was, ingredients, tags and picture too" do
      {:ok, recipe} =
        Recipes.create(
          home_scope(),
          recipe_attrs(%{
            instructions: "Koka.",
            image_path: "old.jpg",
            tags: ["snabbt"],
            ingredients: [%{name: "Lök", quantity: Decimal.new("1.5"), unit: "st"}]
          })
        )

      before = recipe |> Recipes.snapshot() |> Jason.encode!() |> Jason.decode!()
      assert Enum.sort(Map.keys(before)) == Enum.sort(Recipes.snapshot_keys())

      {:ok, _} =
        Recipes.update(home_scope(), recipe, %{
          title: "Annat",
          instructions: nil,
          image_path: "new.jpg",
          tags: [],
          ingredients: [%{name: "Morot", quantity: nil, unit: nil}]
        })

      assert :ok = Recipes.restore(home_scope(), recipe.id, before)

      restored = Recipes.get!(home_scope(), recipe.id)

      assert {restored.title, restored.instructions, restored.image_path} ==
               {"Test Recipe", "Koka.", "old.jpg"}

      assert Enum.map(restored.tags, & &1.name) == ["snabbt"]

      assert [%{ingredient: %{name: "Lök"}, quantity: q, unit: "st"}] =
               restored.recipe_ingredients

      assert Decimal.equal?(q, Decimal.new("1.5"))
    end
  end

  describe "put_moves/3 and put_drawing/3" do
    @moves [%{"steps" => [%{"do" => "show", "text" => "Koka."}]}]
    @drawing ~s|<svg xmlns="http://www.w3.org/2000/svg" viewBox="-100 -100 200 200"><circle r="9"/><circle r="8"/><circle r="7"/></svg>|

    setup do
      {:ok, recipe} =
        Recipes.create(
          home_scope(),
          recipe_attrs(%{
            instructions: "Koka.",
            tags: ["snabbt"],
            ingredients: [%{name: "Lök", quantity: Decimal.new(500), unit: "g"}]
          })
        )

      :ok = Recipes.put_moves(home_scope(), recipe.id, @moves)
      :ok = Recipes.put_drawing(home_scope(), recipe.id, @drawing)
      # `recipe` was read before both, as a page that was open then has it.
      %{recipe: recipe}
    end

    defp kept(recipe) do
      now = Recipes.get!(home_scope(), recipe.id)
      {now.moves != nil, now.drawing != nil}
    end

    test "both stay when what they describe does, the ingredients sent back whole too", %{
      recipe: recipe
    } do
      {:ok, _} =
        Recipes.update(home_scope(), recipe, %{
          title: "Löksoppa",
          instructions: "Koka.",
          tags: [],
          ingredients: [%{name: "Lök", quantity: 500.0, unit: "g"}]
        })

      assert kept(recipe) == {true, true}
    end

    test "changed steps, instructions or ingredients take the moves, not the drawing", %{
      recipe: recipe
    } do
      for change <- [
            %{steps: Jason.encode!([%{"order" => 1, "action" => "Stek."}])},
            %{instructions: "Stek."},
            %{ingredients: [%{name: "Lök", quantity: 600, unit: "g"}]},
            %{ingredients: [%{name: "Morot", quantity: 600, unit: "g"}]}
          ] do
        :ok = Recipes.put_moves(home_scope(), recipe.id, @moves)
        {:ok, _} = Recipes.update(home_scope(), recipe, change)
        assert kept(recipe) == {false, true}, inspect(change)
      end
    end

    test "an undo that puts other steps back takes them too, and one of a picture doesn't", %{
      recipe: recipe
    } do
      undo = fn before -> Recipes.restore(home_scope(), recipe.id, before) end
      before = recipe |> Recipes.snapshot() |> Jason.encode!() |> Jason.decode!()

      {:ok, _} = Recipes.update(home_scope(), recipe, %{image_path: "new.jpg"})
      :ok = undo.(before)
      assert kept(recipe) == {true, true}

      {:ok, _} = Recipes.update(home_scope(), recipe, %{instructions: "Stek."})
      :ok = Recipes.put_moves(home_scope(), recipe.id, @moves)
      :ok = undo.(before)
      assert kept(recipe) == {false, true}
    end
  end

  describe "scale_quantity/3" do
    test "scales to the servings, whole numbers from 10, one decimal below" do
      assert Recipes.scale_quantity(Decimal.new(200), 4, 6) == Decimal.new(300)
      assert Recipes.scale_quantity(Decimal.new(1), 4, 6) == Decimal.new("1.5")
      assert Recipes.scale_quantity(Decimal.new(3), 4, 1) == Decimal.new("0.8")
      assert Recipes.scale_quantity(Decimal.new(125), 4, 3) == Decimal.new(94)
      assert Recipes.scale_quantity(Decimal.new("2.5"), 4, 4) == Decimal.new("2.5")
      assert Recipes.scale_quantity(nil, 4, 6) == nil
      assert Recipes.scale_quantity(Decimal.new(2), nil, 6) == Decimal.new(2)
    end
  end

  describe "restyle_images/0" do
    import Tore.FakePi
    setup :fake_pi

    test "has pi draw every recipe again, one job each", %{pi_log: log} do
      {:ok, a} = Recipes.create(home_scope(), recipe_attrs(%{title: "A"}))
      {:ok, b} = Recipes.create(home_scope(), recipe_attrs(%{title: "B"}))

      assert :ok = Recipes.restyle_images()

      prompts = for %{"type" => "prompt", "message" => m} <- pi_records(log), do: m

      for recipe <- [a, b],
          do: assert(Enum.any?(prompts, &(&1 =~ "Recipe #{recipe.id}. Draw its picture again.")))
    end

    test "finish_missing_moves has pi finish only the recipes without moves or drawing", %{
      pi_log: log
    } do
      {:ok, bare} = Recipes.create(home_scope(), recipe_attrs(%{title: "A"}))

      {:ok, done} =
        Recipes.create(home_scope(), recipe_attrs(%{title: "B", moves: "[]", drawing: "<svg/>"}))

      assert :ok = Recipes.finish_missing_moves()

      prompts = for %{"type" => "prompt", "message" => m} <- pi_records(log), do: m
      assert Enum.any?(prompts, &(&1 =~ "Recipe #{bare.id}."))
      refute Enum.any?(prompts, &(&1 =~ "Recipe #{done.id}."))
    end

    test "draw_missing_pictures has pi draw only the recipes without one, and only where it's on",
         %{pi_log: log} do
      {:ok, bare} = Recipes.create(home_scope(), recipe_attrs(%{title: "A"}))
      {:ok, drawn} = Recipes.create(home_scope(), recipe_attrs(%{title: "B"}))
      {:ok, _} = Recipes.update(home_scope(), drawn, %{image_path: "households/1/recipes/b.jpg"})

      assert :ok = Recipes.draw_missing_pictures()
      refute File.exists?(log)

      Application.put_env(:tore, :draw_missing_pictures, true)
      on_exit(fn -> Application.put_env(:tore, :draw_missing_pictures, false) end)

      assert :ok = Recipes.draw_missing_pictures()
      prompts = for %{"type" => "prompt", "message" => m} <- pi_records(log), do: m
      assert Enum.any?(prompts, &(&1 =~ "Recipe #{bare.id}."))
      refute Enum.any?(prompts, &(&1 =~ "Recipe #{drawn.id}."))
    end
  end

  describe "create/1" do
    test "inserts a basic recipe" do
      assert {:ok, recipe} = Recipes.create(home_scope(), recipe_attrs())
      assert recipe.title == "Test Recipe"
      assert recipe.recipe_type == :meal
    end

    test "inserts recipe with tags" do
      {:ok, recipe} = Recipes.create(home_scope(), recipe_attrs(%{tags: ["quick", "batch"]}))
      tag_names = Enum.map(recipe.tags, & &1.name)
      assert "quick" in tag_names
      assert "batch" in tag_names
    end

    test "upserts ingredients — no duplicate names" do
      {:ok, _} = Recipes.create(home_scope(), recipe_attrs(%{ingredients: [%{name: "garlic"}]}))

      {:ok, _} =
        Recipes.create(
          home_scope(),
          recipe_attrs(%{title: "Recipe 2", ingredients: [%{name: "garlic"}]})
        )

      assert Repo.aggregate(Tore.Recipes.Ingredient, :count, Tore.Scope.repo_opts(home_scope())) ==
               1
    end

    test "inserts recipe with ingredients" do
      attrs = recipe_attrs(%{ingredients: [%{name: "onion", quantity: 2, unit: "pcs"}]})
      {:ok, recipe} = Recipes.create(home_scope(), attrs)
      assert length(recipe.recipe_ingredients) == 1
      ri = hd(recipe.recipe_ingredients)
      assert ri.ingredient.name == "onion"
    end

    test "returns error for missing title" do
      assert {:error, changeset} = Recipes.create(home_scope(), %{})
      assert %{title: [_ | _]} = errors_on(changeset)
    end
  end

  describe "update/2" do
    test "updates fields" do
      {:ok, recipe} = Recipes.create(home_scope(), recipe_attrs())

      {:ok, updated} =
        Recipes.update(home_scope(), recipe, %{title: "Updated", prep_time_minutes: 15})

      assert updated.title == "Updated"
      assert updated.prep_time_minutes == 15
    end

    test "replaces tags" do
      {:ok, recipe} = Recipes.create(home_scope(), recipe_attrs(%{tags: ["quick"]}))
      {:ok, updated} = Recipes.update(home_scope(), recipe, %{tags: ["batch", "vegetarian"]})
      tag_names = Enum.map(updated.tags, & &1.name)
      assert "batch" in tag_names
      assert "vegetarian" in tag_names
      refute "quick" in tag_names
    end

    test "nil tags leaves existing tags unchanged" do
      {:ok, recipe} = Recipes.create(home_scope(), recipe_attrs(%{tags: ["quick"]}))
      {:ok, updated} = Recipes.update(home_scope(), recipe, %{title: "New title"})
      tag_names = Enum.map(updated.tags, & &1.name)
      assert "quick" in tag_names
    end
  end

  describe "update/2 with ingredients" do
    test "replaces all ingredients on update" do
      {:ok, recipe} =
        Recipes.create(home_scope(), %{
          title: "Soup",
          recipe_type: :meal,
          ingredients: [%{name: "Water", quantity: "1", unit: "L"}]
        })

      {:ok, updated} =
        Recipes.update(home_scope(), recipe, %{
          ingredients: [
            %{name: "Chicken", quantity: "500", unit: "g"},
            %{name: "Salt", quantity: "1", unit: "tsp"}
          ]
        })

      names = Enum.map(updated.recipe_ingredients, & &1.ingredient.name)
      assert length(updated.recipe_ingredients) == 2
      assert "Chicken" in names
      assert "Salt" in names
      refute "Water" in names
    end

    test "clears all ingredients when passed empty list" do
      {:ok, recipe} =
        Recipes.create(home_scope(), %{
          title: "Soup",
          recipe_type: :meal,
          ingredients: [%{name: "Water", quantity: "1", unit: "L"}]
        })

      {:ok, updated} = Recipes.update(home_scope(), recipe, %{ingredients: []})
      assert updated.recipe_ingredients == []
    end

    test "does not touch ingredients when key is absent" do
      {:ok, recipe} =
        Recipes.create(home_scope(), %{
          title: "Soup",
          recipe_type: :meal,
          ingredients: [%{name: "Water", quantity: "1", unit: "L"}]
        })

      {:ok, updated} = Recipes.update(home_scope(), recipe, %{title: "Updated Soup"})
      assert length(updated.recipe_ingredients) == 1
      assert hd(updated.recipe_ingredients).ingredient.name == "Water"
    end
  end

  describe "list/1" do
    setup do
      {:ok, r1} =
        Recipes.create(home_scope(), %{
          title: "Alpha",
          recipe_type: :meal,
          prep_time_minutes: 10,
          cook_time_minutes: 20,
          tags: ["quick"]
        })

      {:ok, r2} =
        Recipes.create(home_scope(), %{
          title: "Beta",
          recipe_type: :component,
          prep_time_minutes: 5,
          cook_time_minutes: 60,
          tags: ["batch"]
        })

      {:ok, r3} =
        Recipes.create(home_scope(), %{
          title: "Gamma",
          recipe_type: :assembly,
          prep_time_minutes: 5,
          cook_time_minutes: 10,
          tags: ["quick", "vegetarian"]
        })

      %{r1: r1, r2: r2, r3: r3}
    end

    test "returns all recipes by default" do
      assert length(Recipes.list(home_scope())) == 3
    end

    test "filters by single tag" do
      results = Recipes.list(home_scope(), tags: ["quick"])
      titles = Enum.map(results, & &1.title)
      assert "Alpha" in titles
      assert "Gamma" in titles
      refute "Beta" in titles
    end

    test "filters by multiple tags (AND)" do
      results = Recipes.list(home_scope(), tags: ["quick", "vegetarian"])
      assert length(results) == 1
      assert hd(results).title == "Gamma"
    end

    test "filters by type" do
      results = Recipes.list(home_scope(), type: :component)
      assert length(results) == 1
      assert hd(results).title == "Beta"
    end

    test "filters by max_minutes" do
      results = Recipes.list(home_scope(), max_minutes: 30)
      titles = Enum.map(results, & &1.title)
      assert "Alpha" in titles
      assert "Gamma" in titles
      refute "Beta" in titles
    end

    test "weeknight_friendly: quick tag + ≤45 min" do
      results = Recipes.list(home_scope(), weeknight_friendly: true)
      titles = Enum.map(results, & &1.title)
      assert "Alpha" in titles
      assert "Gamma" in titles
      refute "Beta" in titles
    end

    test "sorts alphabetically" do
      results = Recipes.list(home_scope(), sort: :alphabetical)
      titles = Enum.map(results, & &1.title)
      assert titles == Enum.sort(titles)
    end

    test "starred recipes come first, whatever the order", %{r3: r3} do
      :ok = Recipes.set_favorite(home_scope(), r3.id, true)

      for sort <- [:alphabetical, :last_used, :recently_added] do
        assert [%{title: "Gamma"} | _] = Recipes.list(home_scope(), sort: sort)
      end

      assert [%{title: "Gamma"}] = Recipes.list_favorites(home_scope())
    end
  end

  describe "search/1" do
    setup do
      {:ok, _} = Recipes.create(home_scope(), %{title: "Chicken Soup", recipe_type: :meal})

      {:ok, _} =
        Recipes.create(home_scope(), %{
          title: "Pasta",
          recipe_type: :meal,
          ingredients: [%{name: "garlic"}]
        })

      :ok
    end

    test "matches by title" do
      results = Recipes.search(home_scope(), "chicken")
      assert length(results) == 1
      assert hd(results).title == "Chicken Soup"
    end

    test "matches by ingredient name" do
      results = Recipes.search(home_scope(), "garlic")
      assert length(results) == 1
      assert hd(results).title == "Pasta"
    end

    test "returns empty list for no match" do
      assert [] = Recipes.search(home_scope(), "xyz123notarecipe")
    end

    test "returns empty list for empty query" do
      assert [] = Recipes.search(home_scope(), "")
    end
  end

  describe "cook_steps/1" do
    test "are the recipe's own steps, in order" do
      steps = [
        %{"phase" => "COOKING", "order" => 2, "action" => "Fry", "ingredients" => []},
        %{"phase" => "MISE EN PLACE", "order" => 1, "action" => "Chop", "ingredients" => []}
      ]

      {:ok, recipe} =
        Recipes.create(home_scope(), Map.put(recipe_attrs(), :steps, Jason.encode!(steps)))

      assert [%{"action" => "Chop"}, %{"action" => "Fry"}] = Recipes.cook_steps(recipe)
    end

    test "are none for a recipe pi hasn't written them for" do
      {:ok, recipe} =
        Recipes.create(home_scope(), Map.put(recipe_attrs(), :instructions, "Chop. Then fry."))

      assert Recipes.cook_steps(recipe) == []
    end
  end

  describe "record_used/1" do
    test "sets last_used_at" do
      {:ok, recipe} = Recipes.create(home_scope(), recipe_attrs())
      assert is_nil(recipe.last_used_at)
      :ok = Recipes.record_used(home_scope(), recipe.id)
      updated = Recipes.get!(home_scope(), recipe.id)
      refute is_nil(updated.last_used_at)
    end
  end

  describe "delete/1" do
    test "removes the recipe" do
      {:ok, recipe} = Recipes.create(home_scope(), recipe_attrs())
      {:ok, _} = Recipes.delete(home_scope(), recipe)
      assert_raise Ecto.NoResultsError, fn -> Recipes.get!(home_scope(), recipe.id) end
    end
  end

  describe "Ingredient.to_key/1" do
    test "lowercases and replaces spaces with underscores" do
      assert Ingredient.to_key("Gul Lök") == "gul_lok"
    end

    test "normalises Swedish characters" do
      assert Ingredient.to_key("lök") == "lok"
      assert Ingredient.to_key("räkor") == "rakor"
      assert Ingredient.to_key("grädde") == "gradde"
      assert Ingredient.to_key("åkerbär") == "akerbar"
    end

    test "strips punctuation" do
      assert Ingredient.to_key("salt & peppar") == "salt__peppar"
      assert Ingredient.to_key("mjöl (vetemjöl)") == "mjol_vetemjol"
    end

    test "collapses separators" do
      assert Ingredient.to_key("olja/fett") == "olja_fett"
      assert Ingredient.to_key("smör - till stekning") == "smor_till_stekning"
    end
  end

  describe "ingredient key on create" do
    test "key is auto-derived from name" do
      {:ok, recipe} =
        Recipes.create(home_scope(), recipe_attrs(%{ingredients: [%{name: "Gul Lök"}]}))

      ingredient = hd(recipe.recipe_ingredients).ingredient
      assert ingredient.key == "gul_lok"
    end

    test "two recipes sharing an ingredient share the same key" do
      {:ok, _} = Recipes.create(home_scope(), recipe_attrs(%{ingredients: [%{name: "vitlök"}]}))

      {:ok, _} =
        Recipes.create(
          home_scope(),
          recipe_attrs(%{title: "Recipe 2", ingredients: [%{name: "vitlök"}]})
        )

      ingredients = Repo.all(Ingredient, Tore.Scope.repo_opts(home_scope()))
      keys = Enum.map(ingredients, & &1.key)
      assert keys == ["vitlok"]
    end
  end

  describe "catalog_fingerprints/0" do
    test "returns titles with their ingredient names" do
      Tore.Storage.Mock.reset()

      {:ok, _} =
        Recipes.create(
          home_scope(),
          recipe_attrs(%{
            title: "Miso Ramen",
            base_servings: 4,
            ingredients: [%{name: "miso paste"}, %{name: "ramen noodles"}]
          })
        )

      assert [%{title: "Miso Ramen", ingredient_names: names}] =
               Recipes.catalog_fingerprints(home_scope())

      assert Enum.sort(names) == ["miso paste", "ramen noodles"]
    end
  end

  describe "households" do
    test "a household sees only its own recipes" do
      other = scope_fixture(household_fixture())
      {:ok, mine} = Recipes.create(home_scope(), recipe_attrs(%{title: "Ärtsoppa"}))
      {:ok, theirs} = Recipes.create(other, recipe_attrs(%{title: "Pannkakor"}))

      assert Enum.map(Recipes.list(home_scope()), & &1.id) == [mine.id]
      assert Recipes.search(home_scope(), "Pannkakor") == []
      assert Recipes.get(home_scope(), theirs.id) == nil
      assert_raise Ecto.NoResultsError, fn -> Recipes.get!(home_scope(), theirs.id) end
      assert_raise FunctionClauseError, fn -> Recipes.delete(home_scope(), theirs) end
      assert Recipes.get!(other, theirs.id)
    end

    test "two households can each have an ingredient with the same name" do
      other = scope_fixture(household_fixture())
      attrs = recipe_attrs(%{ingredients: [%{name: "vitlök"}]})

      {:ok, mine} = Recipes.create(home_scope(), attrs)
      {:ok, theirs} = Recipes.create(other, attrs)

      [%{ingredient: mine_ing}] = Recipes.get!(home_scope(), mine.id).recipe_ingredients
      [%{ingredient: their_ing}] = Recipes.get!(other, theirs.id).recipe_ingredients
      assert mine_ing.id != their_ing.id
      assert mine_ing.household_id == home_scope().household_id
      assert their_ing.household_id == other.household_id
    end
  end
end
