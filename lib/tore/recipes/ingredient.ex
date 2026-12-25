defmodule Tore.Recipes.Ingredient do
  use Ecto.Schema
  import Ecto.Changeset

  schema "ingredients" do
    field :name, :string
    field :key, :string
    field :category, :string
    field :default_unit, :string
    field :shelf_life_days, :integer
    field :estimated_price, :decimal
    field :estimated_unit, :string
    # How long a pack lasts the household, as Jev judged it (`Tore.Pantry.Lasts`).
    field :lasts, :string
    field :lasts_confidence, :float
    # How many days a pack has been seen to last, from it running out (`Tore.Pantry.mark_gone/2`).
    field :lasts_days, :integer
    # Its picture on the pantry row, by name, as Jev picked it (`Tore.Pantry.Icons`).
    field :icon, :string
    field :household_id, :integer
    has_many :recipe_ingredients, Tore.Recipes.RecipeIngredient
    timestamps()
  end

  # The shop's sections. An ingredient's category is the section it's found in.
  @sections ~w(produce meat fish dairy deli frozen bread dry_goods canned beverages herbs_spices condiments household other)

  @doc "The sections of a shop, in no order. An ingredient's `category` is one of them."
  @spec sections() :: [String.t()]
  def sections, do: @sections

  def changeset(ingredient, attrs) do
    ingredient
    |> cast(attrs, [:name, :key, :category, :default_unit, :shelf_life_days])
    |> validate_required([:name])
    |> validate_inclusion(:category, @sections)
    |> derive_key()
    |> unique_constraint([:household_id, :name])
    |> unique_constraint([:household_id, :key])
  end

  defp derive_key(changeset) do
    case get_change(changeset, :key) do
      nil ->
        case get_change(changeset, :name) || get_field(changeset, :name) do
          nil -> changeset
          name -> put_change(changeset, :key, to_key(name))
        end

      _ ->
        update_change(changeset, :key, &to_key/1)
    end
  end

  @doc """
  A name as names are held against each other: small letters without their dots and rings, digits,
  and one `_` for the space, `-` or `/` between words. "Gul Lök" is `gul_lok`.
  """
  @spec to_key(String.t()) :: String.t()
  def to_key(name), do: name |> String.downcase() |> plain(false, "") |> String.trim("_")

  # Spaces, as `\s` has them in Unicode, and what else stands between words.
  @between Enum.concat([
             ~c" -/\t\n\v\f\r",
             [0x85, 0xA0, 0x1680, 0x180E],
             0x2000..0x200A,
             [0x2028, 0x2029, 0x202F, 0x205F, 0x3000]
           ])

  # Every page compares some hundreds of names, so it's one walk through the letters. `between?`:
  # the last one was a space, which has its `_` already.
  defp plain(<<c, rest::binary>>, _between?, key) when c in ?a..?z or c in ?0..?9 or c == ?_,
    do: plain(rest, false, <<key::binary, c>>)

  defp plain(<<c::utf8, rest::binary>>, _between?, key) when c in ~c"åä",
    do: plain(rest, false, <<key::binary, ?a>>)

  defp plain(<<?ö::utf8, rest::binary>>, _between?, key),
    do: plain(rest, false, <<key::binary, ?o>>)

  defp plain(<<c::utf8, rest::binary>>, true, key) when c in @between, do: plain(rest, true, key)

  defp plain(<<c::utf8, rest::binary>>, false, key) when c in @between,
    do: plain(rest, true, <<key::binary, ?_>>)

  defp plain(<<_::utf8, rest::binary>>, _between?, key), do: plain(rest, false, key)
  defp plain(<<>>, _between?, key), do: key
end
