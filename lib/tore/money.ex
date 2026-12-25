defmodule Tore.Money do
  @moduledoc "Amounts as people read them, thousands spaced."

  @doc "Whole kronor: \"1 850\"."
  @spec format(Decimal.t()) :: String.t()
  def format(%Decimal{} = amount) do
    {sign, digits} =
      case amount |> Decimal.round(0) |> Decimal.to_integer() do
        n when n < 0 -> {"-", Integer.to_string(-n)}
        n -> {"", Integer.to_string(n)}
      end

    spaced =
      digits
      |> String.reverse()
      |> String.graphemes()
      |> Enum.chunk_every(3)
      |> Enum.map_join(" ", &Enum.join/1)
      |> String.reverse()

    sign <> spaced
  end

  @doc "A price: whole kronor without decimals, else with öre and a decimal comma: \"30\", \"49,90\"."
  @spec price(Decimal.t()) :: String.t()
  def price(%Decimal{} = amount) do
    if whole?(amount),
      do: format(amount),
      else: amount |> Decimal.round(2) |> Decimal.to_string(:normal) |> String.replace(".", ",")
  end

  @doc "A price with its currency when it's whole, as a price tag has it: \"89 kr\", \"49,90\"."
  @spec tag(Decimal.t()) :: String.t()
  def tag(%Decimal{} = amount),
    do: if(whole?(amount), do: "#{format(amount)} kr", else: price(amount))

  defp whole?(amount), do: Decimal.eq?(amount, Decimal.round(amount, 0))
end
