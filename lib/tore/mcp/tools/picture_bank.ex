defmodule Tore.Mcp.Tools.PictureBank do
  @moduledoc """
  What's in the picture bank (`Tore.PictureBank`), read before drawing so nothing is drawn twice,
  and what the household keeps that isn't. How to draw a food is the `finish_recipe` job's own words
  (`harness/tasks/finish_recipe.md`), so a change to it reaches every drawing.
  """
  @behaviour Tore.Mcp.Tool

  alias Tore.Pantry.Icons
  alias Tore.PictureBank

  @how "## How a food is drawn"

  @impl true
  def name, do: "picture_bank"

  @impl true
  def description,
    do: """
    The drawings every household shares. `pieces` are what a dish is put together from: use one in \
    draw_dish as <use href="#shrimp" .../> without defining it, and Tore puts it in. `foods` are \
    the pictures things in the pantry, on the list and in a recipe's moves can have. `undrawn` are \
    this household's things that none of them fits, for draw_food, and then `how` says how.\
    """

  @impl true
  def schema, do: %{"type" => "object", "properties" => %{}, "additionalProperties" => false}

  @impl true
  def call(scope, _args) do
    undrawn = PictureBank.undrawn(scope)
    bank = %{pieces: PictureBank.pieces(), foods: Enum.sort(Icons.all()), undrawn: undrawn}
    {:ok, if(undrawn == [], do: bank, else: Map.put(bank, :how, how()))}
  end

  defp how do
    [_before, how] = String.split(Tore.Agent.task("finish_recipe"), @how, parts: 2)
    @how <> how
  end
end
