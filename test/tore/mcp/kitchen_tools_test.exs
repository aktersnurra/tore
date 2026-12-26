defmodule Tore.Mcp.KitchenToolsTest do
  @moduledoc "What pi writes for the kitchen on screen: save_moves and draw_dish."
  use Tore.DataCase, async: false

  alias Tore.{Mcp, Recipes}
  alias Tore.Mcp.Tools.SaveMoves
  alias Tore.Recipes.Moves

  defp call(name, args, scope \\ home_scope()) do
    request = %{
      "jsonrpc" => "2.0",
      "id" => 1,
      "method" => "tools/call",
      "params" => %{"name" => name, "arguments" => args}
    }

    {:reply, %{"result" => result}} = Mcp.handle(scope, request)
    result
  end

  defp ok(name, args) do
    assert %{"isError" => false, "structuredContent" => content} = call(name, args)
    content |> Jason.encode!() |> Jason.decode!()
  end

  defp refused(name, args, scope \\ home_scope()) do
    assert %{"isError" => true, "content" => [%{"text" => text}]} = call(name, args, scope)
    text
  end

  setup do
    {:ok, recipe} =
      Recipes.create(home_scope(), %{
        title: "Risgrynsgröt",
        base_servings: 4,
        ingredients: [%{name: "Ris", quantity: Decimal.new(4), unit: "dl"}]
      })

    Phoenix.PubSub.subscribe(Tore.PubSub, Recipes.topic(home_scope()))
    %{id: recipe.id}
  end

  @parts [
    %{
      "name" => "",
      "steps" => [
        %{
          "do" => "pour",
          "food" => ["rice"],
          "to" => "pot",
          "text" => "Häll i riset.",
          "how" => "4 dl"
        }
      ]
    }
  ]

  @svg ~s|<svg xmlns="http://www.w3.org/2000/svg" viewBox="-100 -100 200 200"><circle r="86" fill="#fff3d6"/><circle r="70" fill="#fffaf0"/><circle r="9" fill="#ffd75e"/></svg>|

  test "save_moves saves how the kitchen cooks the recipe, and tells the screens", %{id: id} do
    assert %{"has_moves" => false} = ok("get_recipe", %{"recipe_id" => id})

    ok("save_moves", %{"recipe_id" => id, "parts" => @parts})

    assert_received {:recipe_changed, ^id}
    assert %{"has_moves" => true} = ok("get_recipe", %{"recipe_id" => id})

    assert [%{"steps" => [%{"do" => "pour", "how" => "2 dl"}]}] =
             Moves.for_recipe(Recipes.get!(home_scope(), id), 2)
  end

  test "recipes_to_finish gives what lacks moves or a drawing, and how to write both", %{id: id} do
    assert %{
             "recipes" => [
               %{
                 "recipe_id" => ^id,
                 "title" => "Risgrynsgröt",
                 "has_moves" => false,
                 "has_drawing" => false
               }
             ],
             "how" => how
           } = ok("recipes_to_finish", %{})

    assert how =~ "## How a dish is drawn"
    refute how =~ "at the end of this message"

    ok("save_moves", %{"recipe_id" => id, "parts" => @parts})
    assert %{"recipes" => [%{"has_moves" => true}]} = ok("recipes_to_finish", %{})

    ok("draw_dish", %{"recipe_id" => id, "svg" => @svg})
    assert ok("recipes_to_finish", %{}) == %{"recipes" => []}
  end

  test "draw_dish saves the drawing, and tells the screens", %{id: id} do
    assert %{"has_drawing" => false} = ok("get_recipe", %{"recipe_id" => id})

    ok("draw_dish", %{"recipe_id" => id, "svg" => @svg})

    assert_received {:recipe_changed, ^id}
    assert %{"has_drawing" => true} = ok("get_recipe", %{"recipe_id" => id})
    assert Recipes.get!(home_scope(), id).drawing == @svg
  end

  test "picture_bank says what's drawn and what isn't, and draw_food fills it in", %{id: id} do
    assert %{"pieces" => pieces, "foods" => foods, "undrawn" => []} =
             bank = ok("picture_bank", %{})

    assert "carrot-slice" in pieces and "dish_soap" in foods
    refute Map.has_key?(bank, "how")

    # Its words ask for no picture, and Jev found none.
    [%{ingredient: ingredient} | _] = Recipes.get!(home_scope(), id).recipe_ingredients

    ingredient
    |> Ecto.Changeset.change(
      name: "krusbär",
      key: Tore.Recipes.Ingredient.to_key("krusbär"),
      icon: "none"
    )
    |> Repo.update!()

    assert %{"undrawn" => ["krusbär" = name], "how" => how} = ok("picture_bank", %{})
    assert how =~ "viewBox=\"-50 -50 100 100\"" and how =~ "Light comes from the top left"

    svg =
      ~s|<svg xmlns="http://www.w3.org/2000/svg" viewBox="-50 -50 100 100">| <>
        ~s|<circle r="40" fill="#e23b22"/><circle r="9" fill="#fff3d6"/></svg>|

    food = %{"name" => "gooseberry", "stands_for" => "gooseberry; krusbär", "svg" => svg}

    assert %{"shown_on" => [^name]} = ok("draw_food", Map.put(food, "shown_on", [name]))
    assert %{"undrawn" => [], "foods" => foods} = ok("picture_bank", %{})
    assert "gooseberry" in foods
    assert refused("draw_food", food) =~ "already a picture"
    assert refused("draw_food", %{"name" => "gooseberry"}) =~ "needs name"

    # And the kitchen can cook with it.
    parts = put_in(@parts, [Access.at(0), "steps", Access.at(0), "food"], ["gooseberry"])
    ok("save_moves", %{"recipe_id" => id, "parts" => parts})
  end

  test "a refusal says what to fix, and nothing is saved", %{id: id} do
    unknown = put_in(@parts, [Access.at(0), "steps", Access.at(0), "food"], ["unicorn"])

    assert refused("save_moves", %{"recipe_id" => id, "parts" => unknown}) =~
             "part 1, step 1: \"unicorn\" isn't a food"

    assert refused("save_moves", %{"recipe_id" => id}) =~ "needs recipe_id"
    assert refused("draw_dish", %{"recipe_id" => id, "svg" => "<svg></svg>"}) =~ "one <svg"
    assert refused("draw_dish", %{"recipe_id" => "gröt", "svg" => @svg}) =~ "needs recipe_id"

    recipe = Recipes.get!(home_scope(), id)
    assert {recipe.moves, recipe.drawing} == {nil, nil}
    refute_received {:recipe_changed, _}
  end

  test "another household's recipe isn't there", %{id: id} do
    other = scope_fixture(household_fixture())

    assert refused("save_moves", %{"recipe_id" => id, "parts" => @parts}, other) =~ "no recipe"
    assert refused("draw_dish", %{"recipe_id" => id, "svg" => @svg}, other) =~ "no recipe"
  end

  test "the schema's limits are the ones moves are checked by" do
    part = SaveMoves.schema()["properties"]["parts"]
    steps = part["items"]["properties"]["steps"]
    step = steps["items"]["properties"]

    moves = fn parts, steps, text, how ->
      step = %{
        "do" => "show",
        "text" => String.duplicate("å", text),
        "how" => String.duplicate("å", how)
      }

      Moves.validate(
        List.duplicate(%{"name" => "", "steps" => List.duplicate(step, steps)}, parts)
      )
    end

    most = [
      part["maxItems"],
      steps["maxItems"],
      step["text"]["maxLength"],
      step["how"]["maxLength"]
    ]

    assert {:ok, _parts} = apply(moves, most)

    for i <- 0..3,
        do: assert({:error, _reason} = apply(moves, List.update_at(most, i, &(&1 + 1))))
  end
end
