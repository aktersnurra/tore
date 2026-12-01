defmodule Tore.Repo.Migrations.AddPlaceToPantryItems do
  use Ecto.Migration

  # Where the household keeps it (fridge, produce, freezer, cupboard), when they've moved it
  # from where its section puts it.
  def change do
    alter table(:pantry_items) do
      add :place, :string
    end
  end
end
