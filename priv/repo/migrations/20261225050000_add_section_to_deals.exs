defmodule Tore.Repo.Migrations.AddSectionToDeals do
  use Ecto.Migration

  # Where in the store an offer is found. Those here get theirs the next time the store is read.
  def change do
    alter table(:deals) do
      add :section, :string
    end
  end
end
