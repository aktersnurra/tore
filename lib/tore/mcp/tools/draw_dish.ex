defmodule Tore.Mcp.Tools.DrawDish do
  @moduledoc """
  A recipe's finished dish as SVG pi drew by hand (`Tore.Recipes.Drawing`), replacing the drawing it
  had. How to draw one is in `harness/tasks/finish_recipe.md`. The photo is another tool,
  `draw_recipe_picture`, which pays an image model.
  """
  @behaviour Tore.Mcp.Tool

  use Gettext, backend: ToreWeb.Gettext

  alias Tore.Recipes

  @impl true
  def name, do: "draw_dish"

  @impl true
  def description,
    do: """
    Saves your own drawing of a recipe's finished dish, for the plate in the app's kitchen, \
    replacing the one it has. `svg` is one <svg xmlns="http://www.w3.org/2000/svg" \
    viewBox="-100 -100 200 200">, written by hand: only the food, seen straight from above with \
    the middle of the plate at 0 0, in layers, back to front, in flat shapes and hex colours, with \
    the pieces picture_bank lists and in <defs> only those it hasn't got. There's no undo. For a photo, use \
    draw_recipe_picture. Mostly for the finish_recipe job.\
    """

  @impl true
  def schema,
    do: %{
      "type" => "object",
      "properties" => %{
        "recipe_id" => %{"type" => "integer"},
        "svg" => %{"type" => "string", "minLength" => 1}
      },
      "required" => ["recipe_id", "svg"],
      "additionalProperties" => false
    }

  @impl true
  def call(scope, %{"recipe_id" => id, "svg" => svg}) when is_integer(id) and is_binary(svg) do
    case Recipes.put_drawing(scope, id, svg) do
      :ok -> {:ok, %{done: gettext("Set.")}}
      {:error, reason} -> {:error, "Not saved: #{reason}."}
    end
  end

  def call(_scope, _args),
    do: {:error, "draw_dish needs recipe_id, a number, and svg, a drawing."}
end
