defmodule Tore.Recipes.MovesTest do
  use Tore.DataCase, async: false

  alias Tore.Recipes.{Ingredient, Moves, Recipe, RecipeIngredient}

  defp recipe(steps, things, attrs \\ %{}) do
    struct!(
      %Recipe{
        base_servings: 4,
        steps:
          Jason.encode!(
            for {step, i} <- Enum.with_index(steps, 1) do
              {text, min, names} = step
              %{order: i, action: text, duration_minutes: min, ingredients: names}
            end
          ),
        recipe_ingredients:
          for {name, quantity, unit, icon} <- things do
            %RecipeIngredient{
              quantity: quantity && Decimal.new(quantity),
              unit: unit,
              ingredient: %Ingredient{name: name, icon: icon}
            }
          end
      },
      attrs
    )
  end

  # {move, food, gear, minutes}: what the kitchen acts out, without the words.
  defp played(recipe, servings \\ 4) do
    for %{"steps" => steps} <- Moves.derive(recipe, servings), s <- steps do
      to = if s["from"] && s["from"] != s["to"], do: {s["from"], s["to"]}, else: s["to"]
      {s["do"], s["food"], to, s["min"]}
    end
  end

  @stew [
    {"kycklinglårfilé", 600, "g", "chicken"},
    {"ris", 4, "dl", "rice"},
    {"gul lök", 2, "st", "onion"},
    {"vitlök", 2, "klyftor", "garlic"},
    {"grädde", 3, "dl", "cream"},
    {"smör", 25, "g", "butter"}
  ]

  test "a stew: the rice boils by itself, the onion waits in a bowl, the rest happens in the pan" do
    recipe =
      recipe(
        [
          {"Koka riset enligt paketet. Håll det varmt under lock.", 18, ["ris"]},
          {"Skala och skiva löken. Finhacka vitlöken.", nil, ["gul lök", "vitlök"]},
          {"Bryn kycklingen i smör på hög värme tills den fått fin färg.", 8,
           ["kycklinglårfilé", "smör"]},
          {"Lägg i lök och vitlök. Häll på grädden och låt sjuda tills såsen tjocknar.", 15,
           ["gul lök", "vitlök", "grädde"]},
          {"Smaka av med salt, peppar och lite citron. Servera över riset.", nil, []}
        ],
        @stew
      )

    assert played(recipe) == [
             {"pour", ["rice"], "saucepan", 18},
             {"show", [], nil, nil},
             {"chop", ["onion"], "bowl", nil},
             {"chop", ["garlic"], "bowl", nil},
             {"drop", ["butter"], "pan", nil},
             {"flip", ["chicken"], "pan", 8},
             {"tip", [], {"bowl", "pan"}, nil},
             {"pour", ["cream"], "pan", nil},
             {"wait", [], "pan", 15},
             {"pour", ["salt"], "pan", nil}
           ]
  end

  test "keeps the cook's own words, and says how much" do
    [%{"steps" => [chop, onion | _]}] =
      Moves.derive(
        recipe(
          [{"Skala och skiva löken. Finhacka vitlöken.", nil, []}, {"Stek löken.", 5, []}],
          @stew
        ),
        4
      )

    assert chop["text"] == "Skala och skiva löken."
    assert chop["how"] == "2 st"
    assert onion["text"] == "Finhacka vitlöken."
  end

  test "amounts follow the servings" do
    [%{"steps" => [step]}] = Moves.derive(recipe([{"Häll grädden i grytan.", nil, []}], @stew), 2)
    assert step["how"] == "1,5 dl"
  end

  test "the oven: cut into the dish, baked there, at the heat the recipe says" do
    recipe =
      recipe([{"Halvera potatisen och rosta i ugnen på 225 grader.", 35, ["potatis"]}], [
        {"potatis", 1, "kg", "potato"}
      ])

    assert played(recipe) == [{"chop", ["potato"], "dish", nil}, {"bake", [], "dish", 35}]
  end

  test "an oven set early gives its heat to the baking after it" do
    recipe =
      recipe(
        [
          {"Sätt ugnen på 175 grader.", nil, []},
          {"Rör ihop smör och mjöl i en bunke.", nil, []},
          {"Häll smeten i en form.", nil, []},
          {"Grädda mitt i ugnen.", 30, []}
        ],
        [{"smör", 150, "g", "butter"}, {"vetemjöl", 3, "dl", "flour"}]
      )

    [%{"steps" => steps}] = Moves.derive(recipe, 4)
    bake = Enum.find(steps, &(&1["do"] == "bake"))
    assert bake["how"] == "175 grader"
    assert bake["to"] == "dish"
    refute Enum.any?(steps, &(&1["text"] =~ "Sätt ugnen"))
    assert Enum.any?(steps, &(&1["do"] == "tip" and &1["from"] == "bowl" and &1["to"] == "dish"))
  end

  test "cooked meat isn't cut raw again" do
    recipe =
      recipe(
        [
          {"Stek köttet i smör på hög värme, två minuter per sida.", 4, ["entrecote", "smör"]},
          {"Skiva köttet och servera med bearnaisen.", nil, []}
        ],
        [{"entrecote", 800, "g", "beef"}, {"smör", 25, "g", "butter"}]
      )

    assert played(recipe) == [
             {"drop", ["butter"], "pan", nil},
             {"flip", ["beef"], "pan", 4},
             {"show", [], nil, nil}
           ]
  end

  test "English recipes too" do
    recipe =
      recipe(
        [
          {"Boil the pasta.", 10, []},
          {"Chop the onion and fry it in butter.", 5, []},
          {"Stir in the cream.", nil, []}
        ],
        [
          {"pasta", 400, "g", "pasta"},
          {"onion", 1, nil, "onion"},
          {"butter", 25, "g", "butter"},
          {"cream", 3, "dl", "cream"}
        ]
      )

    moves = played(recipe)
    assert {"drop", ["pasta"], "pot", 10} in moves
    assert {"chop", ["onion"], "bowl", nil} in moves
    assert {"drop", ["butter"], "pan", nil} in moves
    assert {"pour", ["cream"], "pan", nil} in moves
  end

  test "without steps, the instructions are read line by line, times and all" do
    recipe = %{
      recipe([], [{"röda linser", 3, "dl", "lentil"}])
      | steps: nil,
        instructions: "1. Häll linserna i en gryta.\n2. Koka i 15-20 minuter."
    }

    assert played(recipe) == [{"pour", ["lentil"], "pot", nil}, {"wait", [], "pot", 20}]
  end

  test "a recipe with nothing written has no moves" do
    assert Moves.derive(%{recipe([], []) | steps: nil}, 4) == [%{"name" => "", "steps" => []}]
  end

  test "everything it derives is something the kitchen can play" do
    texts = [
      "Koka riset enligt paketet.",
      "Vispa ihop grädden och låt den stå kallt.",
      "Lägg allt i en form och grädda i 20 minuter.",
      "Häll av vattnet.",
      "Forma till bullar.",
      "Stek på medelvärme, vänd ofta.",
      "Torka av köttet.",
      "Smält smöret, rör ner grädden och låt koka upp."
    ]

    for a <- texts, b <- texts, a != b do
      parts = Moves.derive(recipe([{a, 5, []}, {b, nil, []}], @stew), 4)
      assert {:ok, _parts} = Moves.validate(parts), "#{a} / #{b}"
    end
  end

  describe "for_recipe/2" do
    test "uses the moves pi wrote, their amounts for the servings cooked" do
      parts = [
        %{
          name: "",
          steps: [%{do: "pour", food: ["rice"], to: "pot", text: "Häll i riset.", how: "4 dl"}]
        }
      ]

      recipe = recipe([], [], %{moves: Jason.encode!(parts)})

      assert [%{"steps" => [%{"how" => "4 dl"}]}] = Moves.for_recipe(recipe, 4)
      assert [%{"steps" => [%{"how" => "6 dl"}]}] = Moves.for_recipe(recipe, 6)
    end
  end

  describe "validate/1" do
    test "says which step is wrong, and why" do
      steps = fn step ->
        [%{"steps" => [%{"do" => "show", "text" => "Dra upp ärmarna."}, step]}]
      end

      assert {:error, "part 1, step 2: do must be one of" <> _} =
               Moves.validate(steps.(%{"do" => "fly", "text" => "Flyg."}))

      assert {:error, "part 1, step 2: \"unicorn\" isn't a food" <> _} =
               Moves.validate(
                 steps.(%{
                   "do" => "drop",
                   "food" => ["unicorn"],
                   "to" => "pan",
                   "text" => "I med den."
                 })
               )

      assert {:error, "part 1, step 2: tip needs from"} =
               Moves.validate(steps.(%{"do" => "tip", "to" => "pan", "text" => "Häll över."}))

      assert {:error, _} = Moves.validate([])
      assert {:error, _} = Moves.validate("hej")
    end
  end
end
