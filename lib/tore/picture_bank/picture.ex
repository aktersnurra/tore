defmodule Tore.PictureBank.Picture do
  @moduledoc """
  One picture in the bank (`Tore.PictureBank`): a `food`, with what it stands for and the piece it
  becomes when cut, or a `piece`, the `<g>` it is in a drawing.
  """
  use Ecto.Schema

  @type t :: %__MODULE__{}

  schema "bank_pictures" do
    field :kind, Ecto.Enum, values: [:food, :piece]
    field :name, :string
    field :stands_for, :string
    field :piece, :string
    field :svg, :string

    timestamps(type: :utc_datetime)
  end
end
