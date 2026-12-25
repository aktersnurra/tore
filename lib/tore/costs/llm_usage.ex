defmodule Tore.Costs.LLMUsage do
  use Ecto.Schema
  import Ecto.Changeset

  schema "llm_usage" do
    field :household_id, :integer
    field :feature, :string
    field :cost_usd, :float
    timestamps(updated_at: false)
  end

  def changeset(usage, attrs) do
    usage
    |> cast(attrs, [:feature, :cost_usd])
    |> validate_required([:feature])
  end
end
