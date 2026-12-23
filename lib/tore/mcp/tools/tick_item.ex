defmodule Tore.Mcp.Tools.TickItem do
  @moduledoc """
  A tap on the list card: ticks the row by its id, as a tick on Shop does. Answers with an `undo`
  for `untick_item`: what the tick changed, signed, since the server keeps nothing between calls.
  """
  @behaviour Tore.Mcp.Tool

  alias Tore.{Shop, Streams}
  alias Tore.Mcp.Tool

  @impl true
  def name, do: "tick_item"

  @impl true
  def description, do: "The list card's own: ticks a row by its id. Claude uses check_off."

  @impl true
  def schema,
    do: %{
      "type" => "object",
      "properties" => %{"id" => %{"type" => "string"}},
      "required" => ["id"],
      "additionalProperties" => false
    }

  @impl true
  def card, do: Tool.card_only()

  @impl true
  def call(scope, %{"id" => id}) when is_binary(id) do
    list_id = Streams.shop_list(scope, Streams.monday(Tore.Clock.today()))

    case Shop.tick(scope, list_id, id, scope.user_id) do
      {:ok, bought} -> {:ok, %{undo: Tore.Mcp.TickUndo.sign(scope, bought)}}
      {:error, :not_on_list} -> {:error, "That row isn't on the list any more, or is ticked."}
    end
  end

  def call(_scope, _args), do: {:error, "tick_item needs the row's id."}
end
