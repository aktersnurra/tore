defmodule Tore.Mcp.Tools.SaveMoves do
  @moduledoc """
  How the kitchen on screen cooks a recipe, as pi wrote it (`Tore.Recipes.Moves`), replacing the
  moves it had. How to write them is in `harness/tasks/finish_recipe.md`.
  """
  @behaviour Tore.Mcp.Tool

  use Gettext, backend: ToreWeb.Gettext

  alias Tore.Pantry.Icons
  alias Tore.Recipes
  alias Tore.Recipes.Moves

  @impl true
  def name, do: "save_moves"

  @impl true
  def description,
    do: """
    Saves a recipe as moves, which the kitchen on screen acts out at the stove, replacing the ones \
    it has. `parts` is one per component of the dish, with its steps in cooking order. A step's \
    `do` is the move, `food` what it's done to (the nearest there is; `text` names the real \
    thing), `to` and `from` the gear, `text` the instruction and `how` the amounts, in the \
    recipe's own language. They go when the recipe's steps or ingredients change. There's no \
    undo. Mostly for the finish_recipe job.\
    """

  @impl true
  def schema do
    gear = %{"type" => "string", "enum" => Moves.gear()}

    %{
      "type" => "object",
      "properties" => %{
        "recipe_id" => %{"type" => "integer"},
        "parts" => %{
          "type" => "array",
          "minItems" => 1,
          "maxItems" => 8,
          "items" => %{
            "type" => "object",
            "properties" => %{
              "name" => %{
                "type" => "string",
                "maxLength" => 28,
                "description" => "The component's name, or \"\" when there's only one."
              },
              "steps" => %{
                "type" => "array",
                "minItems" => 1,
                "maxItems" => 24,
                "items" => %{
                  "type" => "object",
                  "properties" => %{
                    "do" => %{"type" => "string", "enum" => Moves.moves()},
                    "food" => %{
                      "type" => "array",
                      "description" => "Foods; for layer, gear too.",
                      "items" => %{
                        "type" => "string",
                        "enum" => Icons.to_cook_with() ++ Moves.gear()
                      }
                    },
                    "to" => gear,
                    "from" => gear,
                    "text" => %{"type" => "string", "minLength" => 1, "maxLength" => 110},
                    "how" => %{"type" => "string", "maxLength" => 60},
                    "min" => %{"type" => "integer", "minimum" => 1, "description" => "Minutes."},
                    "bg" => %{
                      "type" => "boolean",
                      "description" => "The cook does the next steps meanwhile."
                    },
                    "keep" => %{
                      "type" => "boolean",
                      "description" => "For tip: the liquid stays in `from`."
                    },
                    "times" => %{
                      "type" => "integer",
                      "minimum" => 1,
                      "maximum" => 4,
                      "description" => "For layer: how many rounds."
                    },
                    "color" => %{"type" => "string", "pattern" => "^#[0-9a-f]{6}$"}
                  },
                  "required" => ["do", "text"],
                  "additionalProperties" => false
                }
              }
            },
            "required" => ["steps"],
            "additionalProperties" => false
          }
        }
      },
      "required" => ["recipe_id", "parts"],
      "additionalProperties" => false
    }
  end

  @impl true
  def call(scope, %{"recipe_id" => id, "parts" => parts}) when is_integer(id) do
    case Recipes.put_moves(scope, id, parts) do
      :ok -> {:ok, %{done: gettext("Set.")}}
      {:error, reason} -> {:error, "Not saved: #{reason}."}
    end
  end

  def call(_scope, _args),
    do: {:error, "save_moves needs recipe_id, a number, and parts, a list."}
end
