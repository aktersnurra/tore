defmodule Tore.Mcp.Tools.AddToPantry do
  @moduledoc """
  Says something is at home: brought in, or seen there, as on a photo of a shelf or the fridge.
  """
  @behaviour Tore.Mcp.Tool

  alias Tore.Capture.Dispatch
  alias Tore.Mcp.Tool
  alias Tore.Pantry.Expiry

  @impl true
  def name, do: "add_to_pantry"

  @impl true
  def description,
    do: """
    Records that something is at home, with how much if known. What comes in by weight or volume \
    is a package of its own beside those already there; what's counted, and fruit and veg, is \
    added to what's there. Set `seen` when you see it there, as on a photo of a shelf or the \
    fridge, or are told what's left: then the quantity is what's there now rather than what came \
    in, `best_before` is a date printed on it, and `keeps_days` is your guess at how many days \
    this food keeps once bought. When the pantry in `get_context` has several packages of it, \
    give the `id` of the one you mean with what's left of it. A package on a photo that the \
    pantry doesn't have, beside one of the same food that it does, has come in: leave `seen` \
    out. For equal packs give `pack_size`, how much one holds in `unit`, and the quantity in all \
    (two packs of 820 g: quantity 1640, unit g, pack_size 820). One call per item, and per \
    package when they differ.\
    """

  @impl true
  def schema,
    do: %{
      "type" => "object",
      "properties" => %{
        "name" => %{"type" => "string"},
        "quantity" => %{"type" => "number", "exclusiveMinimum" => 0},
        "unit" => %{"type" => "string"},
        "pack_size" => %{"type" => "number", "exclusiveMinimum" => 0},
        "seen" => %{"type" => "boolean"},
        "id" => %{"type" => "integer"},
        "best_before" => %{"type" => "string", "format" => "date"},
        "keeps_days" => %{"type" => "integer", "minimum" => 1, "maximum" => 3650}
      },
      "required" => ["name"],
      "additionalProperties" => false
    }

  @impl true
  def call(_scope, %{"id" => id}) when not is_integer(id),
    do: {:error, "id is a pantry row's, a number from get_context."}

  def call(scope, %{"name" => name} = args) when is_binary(name) do
    with {:ok, seen} <- seen(args) do
      Tool.reply(
        Dispatch.add_to_pantry(
          name,
          args["quantity"],
          args["unit"],
          Tool.ctx(scope),
          seen,
          args["pack_size"]
        )
      )
    end
  end

  def call(_scope, _args), do: {:error, "add_to_pantry needs a name."}

  # A package named by its `id` is one that's there, so that's seen too.
  defp seen(args) do
    if args["seen"] == true or args["id"] != nil do
      with {:ok, printed} <- best_before(args["best_before"]) do
        {:ok,
         %{
           expires_on: printed,
           shelf_life_days: Expiry.parse_shelf_life(args["keeps_days"]),
           item_id: args["id"]
         }}
      end
    else
      {:ok, nil}
    end
  end

  defp best_before(nil), do: {:ok, nil}
  defp best_before(value), do: Tool.date(value)
end
