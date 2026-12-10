defmodule Tore.Repo.Migrations.AddPlansWeekToHouseholds do
  use Ecto.Migration

  # Whether Tore plans the coming week by itself once the offers are in (`Tore.WeekAhead`). On,
  # as it has been.
  def change do
    alter table(:households) do
      add :plans_week, :boolean, null: false, default: true
    end
  end
end
