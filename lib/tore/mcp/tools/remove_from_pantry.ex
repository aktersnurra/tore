defmodule Tore.Mcp.Tools.RemoveFromPantry do
  @moduledoc "Says something has run out, as telling Capture does."
  @behaviour Tore.Mcp.Tool

  alias Tore.Capture.Dispatch
  alias Tore.Mcp.Tool

  @impl true
  def name, do: "remove_from_pantry"

  @impl true
  def description,
    do: """
    Records that something has run out or is gone, by name: every package of it. When only one of \
    several is gone, give its `id` from the pantry in `get_context` too.\
    """

  @impl true
  def schema,
    do: %{
      "type" => "object",
      "properties" => %{"name" => %{"type" => "string"}, "id" => %{"type" => "integer"}},
      "required" => ["name"],
      "additionalProperties" => false
    }

  @impl true
  def call(_scope, %{"id" => id}) when not is_integer(id),
    do: {:error, "id is a pantry row's, a number from get_context."}

  def call(scope, %{"name" => name} = args) when is_binary(name),
    do: Tool.reply(Dispatch.remove_from_pantry(name, Tool.ctx(scope), args["id"]))

  def call(_scope, _args), do: {:error, "remove_from_pantry needs a name."}
end
