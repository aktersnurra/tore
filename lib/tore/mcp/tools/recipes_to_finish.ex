defmodule Tore.Mcp.Tools.RecipesToFinish do
  @moduledoc """
  The recipes from before the kitchen on screen could cook them, with how to give them their moves
  and drawing: for someone's own Claude, so the thinking is on their plan. The how is the
  `finish_recipe` job's own (`harness/tasks/finish_recipe.md`), so a change to it reaches both.
  """
  @behaviour Tore.Mcp.Tool

  alias Tore.Recipes

  @how "## How moves are written"

  @impl true
  def name, do: "recipes_to_finish"

  @impl true
  def description,
    do: """
    The household's recipes that lack moves (how the kitchen on screen cooks them) or a drawing of \
    the dish, and `how` to write both. For when someone asks to finish, migrate or draw their \
    recipes. Take them one at a time: read it with get_recipe, write what's missing from its steps \
    (from its `instructions` when it has none) and save with save_moves and draw_dish before the \
    next. What's saved is kept, so stop whenever and ask again for the rest.\
    """

  @impl true
  def schema, do: %{"type" => "object", "properties" => %{}, "additionalProperties" => false}

  @impl true
  def call(scope, _args) do
    recipes =
      for recipe <- Recipes.unfinished(scope) do
        %{
          recipe_id: recipe.id,
          title: recipe.title,
          has_moves: recipe.moves != nil,
          has_drawing: recipe.drawing != nil
        }
      end

    {:ok, if(recipes == [], do: %{recipes: []}, else: %{recipes: recipes, how: how()})}
  end

  defp how do
    [_the_job, how] = String.split(Tore.Agent.task("finish_recipe"), @how, parts: 2)
    @how <> how
  end
end
