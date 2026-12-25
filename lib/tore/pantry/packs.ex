defmodule Tore.Pantry.Packs do
  @moduledoc """
  What's a package at home and what's a pile. Pure.

  Something with an amount by weight or volume is a package, as it was bought: 600 g of chicken
  and 820 g of chicken are two things, each a pantry row with its own amount, date and place, and
  never one lump of 1420 g. The rest is a pile, one row per ingredient that more is added to:
  what's counted ("3 st"), what has no amount, and fruit and veg, by weight too (potatoes).

  A `section` is the ingredient's shop section, or nil when it has none yet.
  """

  alias Tore.Pantry.PantryItem
  alias Tore.Prices.Units

  # More packs than anyone carries home at once: then the pack's size was misread.
  @most_packs 24

  @typedoc "Something with an amount: a pantry row, or what comes in."
  @type amount :: %{
          :quantity => Decimal.t() | nil,
          :unit => String.t() | nil,
          optional(any()) => any()
        }

  @typedoc """
  Where something goes: a row of its own, a used-up row that starts over, onto a pile, or a
  package it only says is there.
  """
  @type place ::
          :new | {:again, PantryItem.t()} | {:onto, PantryItem.t()} | {:confirm, PantryItem.t()}

  @spec package?(amount(), String.t() | nil) :: boolean()
  def package?(%{quantity: nil}, _section), do: false
  def package?(_amount, "produce"), do: false
  def package?(%{unit: unit}, _section), do: Units.base(unit) in ~w(kg l)

  @doc """
  `coming`, a package at a time: 1640 g in packs of 820 g is two of 820 g, and an opened pack is a
  package of what's in it. A pile stays whole and keeps its `pack_size`.
  """
  @spec split(amount(), String.t() | nil) :: [amount()]
  def split(%{pack_size: %Decimal{} = size, quantity: quantity} = coming, section) do
    if package?(coming, section) and Decimal.gt?(size, 0) and
         Decimal.lte?(Decimal.div(quantity, size), @most_packs) do
      packs = quantity |> Decimal.div_int(size) |> Decimal.to_integer()
      rest = Decimal.rem(quantity, size)
      amounts = List.duplicate(size, packs) ++ if(Decimal.gt?(rest, 0), do: [rest], else: [])
      Enum.map(amounts, &%{coming | quantity: &1, pack_size: nil})
    else
      [coming]
    end
  end

  def split(coming, _section), do: [coming]

  @doc """
  Where something that comes in goes, among its ingredient's rows: those with some `left` and
  those `gone` (used up), each oldest first. A used-up row is taken over rather than left behind.
  """
  @spec place(amount(), [PantryItem.t()], [PantryItem.t()], String.t() | nil) :: place()
  def place(coming, left, gone, section) do
    cond do
      left != [] and not package?(coming, section) ->
        case Enum.find(left, &(not package?(&1, section))) do
          nil -> {:confirm, List.last(left)}
          pile -> {:onto, pile}
        end

      gone != [] ->
        {:again, hd(gone)}

      true ->
        :new
    end
  end

  @doc """
  The same for something seen at home, as on a photo. The only row there is, is what was seen.
  With several, the one with the same amount is; any other amount is one more package.
  """
  @spec place_seen(amount(), [PantryItem.t()], [PantryItem.t()], String.t() | nil) :: place()
  def place_seen(seen, left, gone, section) do
    case left ++ gone do
      [only] ->
        {:onto, only}

      rows ->
        case Enum.find(rows, &same_amount?(&1, seen)) do
          nil -> place(seen, left, gone, section)
          same -> {:onto, same}
        end
    end
  end

  defp same_amount?(a, b) do
    with {a, base} <- base_amount(a),
         {b, ^base} <- base_amount(b) do
      Decimal.equal?(a, b)
    else
      _ -> false
    end
  end

  @doc "`rows` in the order a dinner takes them: what goes off first, then what came in first."
  @spec first_to_go_off([PantryItem.t()]) :: [PantryItem.t()]
  def first_to_go_off(rows), do: Enum.sort_by(rows, &(&1.expires_at || ~D[9999-12-31]), Date)

  @doc """
  What a dinner that needs `use` takes from `rows`: the first, then the next, until it has its
  amount. Answers each row it touches with what's left of it, in the row's own unit. Rows whose
  amount can't be compared with the dinner's (a count and a weight) are passed over;
  `:not_comparable` when that's all of them.
  """
  @spec take([PantryItem.t()], amount()) ::
          [{PantryItem.t(), {:left, Decimal.t()} | :gone}] | :not_comparable
  def take(rows, use) do
    with {need, base} <- base_amount(use),
         [_ | _] = rows <- Enum.filter(rows, &match?({_, ^base}, base_amount(&1))) do
      take_in_turn(rows, need)
    else
      _ -> :not_comparable
    end
  end

  defp take_in_turn([], _need), do: []

  defp take_in_turn([row | rest], need) do
    {have, _base} = base_amount(row)

    case Decimal.compare(have, need) do
      :gt -> [{row, {:left, have |> Decimal.sub(need) |> in_unit(row.unit)}}]
      :eq -> [{row, :gone}]
      :lt -> [{row, :gone} | take_in_turn(rest, Decimal.sub(need, have))]
    end
  end

  defp base_amount(%{quantity: %Decimal{} = quantity, unit: unit}),
    do: Units.to_base(quantity, unit)

  defp base_amount(_no_amount), do: :unknown

  defp in_unit(quantity, unit) do
    {per_unit, _base} = Units.to_base(Decimal.new(1), unit)
    quantity |> Decimal.div(per_unit) |> Decimal.round(3) |> Decimal.normalize()
  end
end
