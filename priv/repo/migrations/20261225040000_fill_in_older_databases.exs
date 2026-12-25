defmodule Tore.Repo.Migrations.FillInOlderDatabases do
  use Ecto.Migration

  # Until 2026-11-20 a new table was written into the migration that made its neighbours, so a
  # database made before then has those migrations marked as run and lacks what was added to them:
  # these two tables, and the budget's move out of `household_preferences`. A database made since
  # has them, and nothing happens here.
  def up do
    create_if_not_exists table(:budget_changes) do
      add :household_id, references(:households, on_delete: :delete_all), null: false
      add :from_week, :date, null: false
      add :amount, :decimal
      timestamps()
    end

    create_if_not_exists unique_index(:budget_changes, [:household_id, :from_week])

    create_if_not_exists table(:deal_picks) do
      add :household_id, references(:households, on_delete: :delete_all), null: false
      add :deal_id, references(:deals, on_delete: :delete_all), null: false
      add :kind, :string, null: false
      add :confidence, :float, null: false
      timestamps(updated_at: false)
    end

    create_if_not_exists unique_index(:deal_picks, [:household_id, :deal_id])

    if budget_in_preferences?() do
      # From the Monday of the week the budget was set.
      execute """
      INSERT INTO budget_changes (household_id, from_week, amount, inserted_at, updated_at)
      SELECT household_id, date(inserted_at, 'weekday 0', '-6 days'), weekly_budget, inserted_at, updated_at
      FROM household_preferences
      WHERE weekly_budget IS NOT NULL
      ON CONFLICT DO NOTHING
      """
    end
  end

  def down, do: :ok

  defp budget_in_preferences? do
    %{rows: rows} = repo().query!("PRAGMA table_info(household_preferences)")
    Enum.any?(rows, fn [_, name | _] -> name == "weekly_budget" end)
  end
end
