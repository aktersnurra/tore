defmodule Tore.Mcp.Tools.UntickItem do
  @moduledoc "A second tap on a row the list card ticked: the list and the pantry as they were."
  @behaviour Tore.Mcp.Tool

  alias Tore.Mcp.{TickUndo, Tool}
  alias Tore.Shop

  @impl true
  def name, do: "untick_item"

  @impl true
  def description, do: "The list card's own: takes back a tick, with the undo tick_item gave."

  @impl true
  def schema,
    do: %{
      "type" => "object",
      "properties" => %{"undo" => %{"type" => "string"}},
      "required" => ["undo"],
      "additionalProperties" => false
    }

  @impl true
  def card, do: Tool.card_only()

  @impl true
  def call(scope, %{"undo" => undo}) when is_binary(undo) do
    with {:ok, bought} <- TickUndo.verify(scope, undo),
         {:ok, %{items: items}} <- Shop.load_list(scope, bought.list_id),
         %{checked: true} <- items[bought.on_list] do
      :ok = Shop.take_back(scope, bought, scope.user_id)
      {:ok, %{done: true}}
    else
      # Not Tore's, too old, or the list was made anew since.
      _ -> {:error, "That tick can't be taken back any more."}
    end
  end

  def call(_scope, _args), do: {:error, "untick_item needs the undo tick_item gave."}
end
