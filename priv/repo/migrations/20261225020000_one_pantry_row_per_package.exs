defmodule Tore.Repo.Migrations.OnePantryRowPerPackage do
  use Ecto.Migration

  # Chicken of 600 g and of 820 g are two things at home, each its own row (Tore.Pantry.Packs), so
  # an ingredient can have several. Rows there already stay as they are.
  #
  # There is no `down`: with two packages of anything at home, the unique index can't come back.
  def up do
    drop unique_index(:pantry_items, [:household_id, :ingredient_id])
    create index(:pantry_items, [:household_id, :ingredient_id])
  end
end
