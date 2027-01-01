defmodule Tore.Mcp.TickUndo do
  @moduledoc """
  What a tick changed (`Tore.Shop.bought/0`), carried between two calls by the list card, or by the shop in the
  kitchen: signed
  by Tore, for one household, good for a day.
  """

  alias Tore.{Scope, Shop}

  @salt "list card undo"
  @max_age 24 * 60 * 60

  @spec sign(Scope.t(), Shop.bought()) :: String.t()
  def sign(%Scope{household_id: id}, bought),
    do: Phoenix.Token.sign(ToreWeb.Endpoint, @salt, {id, bought})

  @spec verify(Scope.t(), String.t()) :: {:ok, Shop.bought()} | :error
  def verify(%Scope{household_id: id}, token) do
    case Phoenix.Token.verify(ToreWeb.Endpoint, @salt, token, max_age: @max_age) do
      {:ok, {^id, bought}} -> {:ok, bought}
      _ -> :error
    end
  end
end
