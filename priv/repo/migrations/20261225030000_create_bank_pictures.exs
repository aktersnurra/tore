defmodule Tore.Repo.Migrations.CreateBankPictures do
  use Ecto.Migration

  # Pictures the AI has drawn, shared by every household (Tore.PictureBank).
  def change do
    create table(:bank_pictures) do
      add :kind, :string, null: false
      add :name, :string, null: false
      add :stands_for, :string
      add :piece, :string
      add :svg, :text, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:bank_pictures, [:kind, :name])

    # A jar was what Jev took when nothing fitted, so what shows one is asked about again. So is
    # what kept an emoji from before the pictures: a name is now shown without checking it.
    execute "UPDATE ingredients SET icon = NULL WHERE icon = 'jar' OR icon GLOB '*[^a-z_]*'", ""
  end
end
