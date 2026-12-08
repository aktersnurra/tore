defmodule Tore.Repo.Migrations.AddSessionToRuns do
  use Ecto.Migration

  # The pi session that made the run, when pi did: a person's chat, a screen, or a background
  # job ("plan_week-12"), so a job's runs can be found again.
  def change do
    alter table(:runs) do
      add :session, :string
    end
  end
end
