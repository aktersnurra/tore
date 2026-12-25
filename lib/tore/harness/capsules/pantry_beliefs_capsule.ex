defmodule Tore.Harness.Capsules.PantryBeliefsCapsule do
  @behaviour Tore.Harness.Capsule

  alias Tore.{Pantry, Shop}

  @use_soon_days 3

  defstruct names: [], use_soon: [], total: 0

  @type t :: %__MODULE__{
          names: [String.t()],
          use_soon: [String.t()],
          total: non_neg_integer()
        }

  @impl true
  def build(ctx) do
    items = Pantry.list_usable(ctx.scope)
    use_soon = items |> Enum.filter(&use_soon?/1) |> Enum.sort_by(& &1.expires_at, Date)
    label = &label(&1, Enum.frequencies_by(items, fn item -> item.name end))
    names = Enum.map(use_soon ++ (items -- use_soon), label) |> Enum.take(20)

    %__MODULE__{names: names, use_soon: Enum.map(use_soon, label), total: length(items)}
  end

  # A name kept once is just its name; several packages are told apart by amount and date.
  defp label(%{name: name} = item, counts) do
    if counts[name] == 1, do: name, else: "#{name} (#{amount(item)}#{date(item)})"
  end

  defp amount(%{quantity: nil}), do: ""
  defp amount(item), do: Shop.amount_label(item) <> ", "

  defp date(%{expires_at: %Date{} = expires_at}), do: "best before #{expires_at}"
  defp date(%{added_at: added_at}), do: "bought #{added_at}"

  @impl true
  def to_prompt(%__MODULE__{names: []}), do: nil

  def to_prompt(%__MODULE__{names: names, use_soon: use_soon, total: total}) do
    overflow = if total > 20, do: " and #{total - 20} more", else: ""
    "Pantry has: #{Enum.join(names, ", ")}#{overflow}." <> use_soon_clause(use_soon)
  end

  defp use_soon_clause([]), do: ""
  defp use_soon_clause(names), do: " Use soon: #{Enum.join(names, ", ")}."

  defp use_soon?(%{expires_at: %Date{} = expires_at}),
    do: Date.diff(expires_at, Tore.Clock.today()) <= @use_soon_days

  defp use_soon?(_item), do: false
end
