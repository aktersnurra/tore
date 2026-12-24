defmodule Tore.Repo.Migrations.AddMovesAndDrawingToRecipes do
  use Ecto.Migration

  # How the kitchen on screen cooks a recipe (Tore.Recipes.Moves), and its dish drawn as SVG.
  def change do
    alter table(:recipes) do
      add :moves, :text
      add :drawing, :text
    end
  end
end
