defmodule Tore.Repo.Migrations.AddAiExtraToHouseholds do
  use Ecto.Migration

  # What the sponsor added to the household's AI limit, for the month starting `ai_extra_month`.
  def change do
    alter table(:households) do
      add :ai_extra_usd, :float, null: false, default: 0.0
      add :ai_extra_month, :date
    end
  end
end
