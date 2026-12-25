defmodule Tore.Deals.Deal do
  @moduledoc """
  One store's offer on one product for one week. `price` is what the offer costs for `quantity`
  items, per `price_unit` ("st", "kg" or "l"); `regular_price` is the usual price per item.
  Ended offers are kept as the price history.
  """

  use Ecto.Schema
  use Gettext, backend: ToreWeb.Gettext

  import Ecto.Changeset

  alias Tore.Money

  schema "deals" do
    field :chain, :string
    field :store, :string
    field :store_location, :string
    field :product_name, :string
    field :brand, :string
    field :size, :string
    field :price, :decimal
    field :quantity, :integer, default: 1
    field :price_unit, :string
    field :regular_price, :decimal
    field :comparison_price, :decimal
    field :comparison_unit, :string
    field :offer_condition, :string
    field :valid_from, :date
    field :valid_until, :date
    # The day the store stopped listing it before it ended; kept, as the price history.
    field :withdrawn_on, :date
    # Where in the store it is: one of the shop's sections (`Tore.Recipes.Ingredient.sections/0`),
    # or "home" for what isn't groceries, such as books and televisions. Nil when it isn't said.
    field :section, :string
    field :source, Ecto.Enum, values: [:scraped, :vision, :manual]
    timestamps()
  end

  @type t :: %__MODULE__{}

  def changeset(deal, attrs) do
    deal
    |> cast(attrs, [
      :chain,
      :store,
      :store_location,
      :product_name,
      :brand,
      :size,
      :price,
      :quantity,
      :price_unit,
      :regular_price,
      :comparison_price,
      :comparison_unit,
      :offer_condition,
      :valid_from,
      :valid_until,
      :section,
      :source
    ])
    |> validate_required([:chain, :store, :product_name, :valid_until, :source])
    |> validate_number(:quantity, greater_than: 0)
  end

  @doc "The offer's price for one item (or one kg or litre), or nil when the offer has no price."
  @spec unit_price(t()) :: Decimal.t() | nil
  def unit_price(%__MODULE__{price: nil}), do: nil

  def unit_price(%__MODULE__{price: price, quantity: quantity}),
    do: price |> Decimal.div(quantity) |> Decimal.round(2)

  @doc """
  Whether it's something a kitchen buys. A big store has as many offers on books, clothes and
  televisions as on food, and nobody, no model either, is asked about those.
  """
  @spec groceries?(t()) :: boolean()
  def groceries?(%__MODULE__{section: section}), do: section != "home"

  @doc """
  What the offer says on its price tag: "2 för 30", "89 kr/kg", "49,90", "89 kr". One without a
  price says what it gives instead: "3 för 2", "−25 %", "−10 kr".
  """
  @spec tag(t()) :: String.t()
  def tag(%__MODULE__{price: nil, offer_condition: condition}), do: gives(condition || "")

  def tag(%__MODULE__{price: price, quantity: quantity}) when quantity > 1,
    do: gettext("%{n} for %{price}", n: quantity, price: Money.price(price))

  def tag(%__MODULE__{price: price, price_unit: unit}) when unit in ["kg", "l"],
    do: "#{Money.price(price)} kr/#{unit}"

  def tag(%__MODULE__{price: price}), do: Money.tag(price)

  defp gives(condition) do
    cond do
      match = Regex.run(~r/köp\s+(\d+)\s+betala\s+för\s+(\d+)/iu, condition) ->
        [_, get, pay] = match
        gettext("%{n} for %{price}", n: get, price: pay)

      match = Regex.run(~r/(\d+)\s*%/u, condition) ->
        "−#{Enum.at(match, 1)} %"

      match = Regex.run(~r/spara\s+(\d+)\s*kr/iu, condition) ->
        "−#{Enum.at(match, 1)} kr"

      true ->
        "–"
    end
  end
end
