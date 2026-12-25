defmodule Tore.Mcp.Tools.DrawFood do
  @moduledoc """
  A picture of one food, as SVG the AI drew by hand, for the bank every household shares
  (`Tore.PictureBank`). How to draw one is in `harness/tasks/finish_recipe.md`.
  """
  @behaviour Tore.Mcp.Tool

  use Gettext, backend: ToreWeb.Gettext

  alias Tore.PictureBank

  @impl true
  def name, do: "draw_food"

  @impl true
  def description,
    do: """
    Puts your own drawing of one thing people keep at home (a food, or something like dish soap) \
    in the picture bank, which every household shares, so it needs drawing only once. Call \
    picture_bank first and draw only what isn't there. `svg` is one \
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="-50 -50 100 100">, written by hand in flat \
    shapes and hex colours: the thing whole, seen from the front, with the one piece it becomes \
    when cut in <defs> if it goes in a pan. There's no undo. Draw the thing itself, never a brand \
    or anything about the household.\
    """

  @impl true
  def schema,
    do: %{
      "type" => "object",
      "properties" => %{
        "name" => %{
          "type" => "string",
          "pattern" => "^[a-z][a-z_]{1,30}$",
          "description" => "What it is, in plain English: sweet_potato, dish_soap."
        },
        "stands_for" => %{
          "type" => "string",
          "minLength" => 3,
          "maxLength" => 160,
          "description" =>
            "What the picture will do for: a few words in English, a semicolon, the same in " <>
              "Swedish. \"leek, spring onion; purjolök, salladslök\"."
        },
        "svg" => %{"type" => "string", "minLength" => 1},
        "shown_on" => %{
          "type" => "array",
          "maxItems" => 20,
          "items" => %{"type" => "string"},
          "description" => "The household's ingredients that get it, by name, as in `undrawn`."
        }
      },
      "required" => ["name", "stands_for", "svg"],
      "additionalProperties" => false
    }

  @impl true
  def call(scope, %{"name" => name, "stands_for" => stands_for, "svg" => svg} = args)
      when is_binary(name) and is_binary(stands_for) and is_binary(svg) do
    food = %{
      name: name,
      stands_for: stands_for,
      svg: svg,
      shown_on: args |> Map.get("shown_on", []) |> List.wrap() |> Enum.filter(&is_binary/1)
    }

    case PictureBank.add_food(scope, food) do
      {:ok, shown_on} -> {:ok, %{done: gettext("Set."), shown_on: shown_on}}
      {:error, reason} -> {:error, "Not saved: #{reason}."}
    end
  end

  def call(_scope, _args), do: {:error, "draw_food needs name, stands_for and svg."}
end
