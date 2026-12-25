defmodule Tore.Pantry.PantryItem do
  use Ecto.Schema
  import Ecto.Changeset

  alias Tore.Recipes.Ingredient

  @provenances ~w[manual receipt vision belief grocery_checkoff barcode]
  @beliefs ~w[confirmed probable uncertain missing]
  @expires_sources ~w[label estimate manual]
  @places ~w[fridge produce freezer cupboard]

  schema "pantry_items" do
    field :name, :string
    field :quantity, :decimal
    field :unit, :string
    # How much one pack holds, in `unit`, so 24 eggs show as two packs of 12. Packs by weight or
    # volume are a row each (`Tore.Pantry.Packs`), so only a pile has it, and rows from before that.
    field :pack_size, :decimal
    field :category, :string
    # Where it's kept, when the household moved it from where its section puts it (`kept_in/1`).
    field :place, :string
    field :added_at, :date
    field :expires_at, :date
    field :expires_source, :string
    field :provenance, :string, default: "manual"
    field :belief, :string, default: "confirmed"
    field :last_seen_at, :utc_datetime
    field :household_id, :integer
    # Its basic's rhythm, when it's eaten between dinners; loaded with the row, never stored here.
    field :half_life_days, :integer, virtual: true
    belongs_to :ingredient, Tore.Recipes.Ingredient
    timestamps()
  end

  # A row is sorted by the shop's sections, as its ingredient is (it takes the ingredient's when
  # nothing else is said), so the two lists are one.
  def categories, do: Enum.map(Ingredient.sections(), &String.to_atom/1)

  def category_values, do: Ingredient.sections()

  def beliefs, do: @beliefs

  @doc "Where things are kept: the fridge, the fruit and veg, the freezer and the cupboard."
  def places, do: @places

  @doc """
  Where it's kept: where the household moved it, else where its section puts it (the
  ingredient's, when loaded, over the row's own).
  """
  @spec kept_in(%__MODULE__{}) :: String.t()
  def kept_in(%__MODULE__{place: place}) when is_binary(place), do: place

  def kept_in(%__MODULE__{} = item) do
    case section(item) do
      section when section in ~w(dairy meat fish deli) -> "fridge"
      "produce" -> "produce"
      "frozen" -> "freezer"
      _ -> "cupboard"
    end
  end

  @doc "Its shop section: the ingredient's, when loaded, over the row's own."
  @spec section(%__MODULE__{}) :: String.t() | nil
  def section(%__MODULE__{ingredient: %Ingredient{category: category}}) when category != nil,
    do: category

  def section(%__MODULE__{category: category}), do: category

  @doc """
  Maps a provenance value to the belief we'd assign by default. Receipt and
  grocery-checkoff items are downgraded to `probable` because they tell us
  what was bought, not whether it's still in the cupboard.
  """
  def derive_belief("manual"), do: "confirmed"
  def derive_belief("vision"), do: "confirmed"
  def derive_belief("receipt"), do: "probable"
  def derive_belief("grocery_checkoff"), do: "probable"
  def derive_belief("belief"), do: "uncertain"
  def derive_belief(_), do: "confirmed"

  @doc """
  How sure Tore is that the item is still there: the stored belief, as of `now`, with its date
  judged against `today` (`Tore.Clock.today/0`). Pure: the stored row keeps the strongest
  observation; this is read at render time.

  What's only cooked with (pasta, spices, the salmon for Friday) changes when a dinner or the
  household says so, never by itself. Something eaten between dinners (a basic: milk, bread) has
  a half-life, its rhythm (`half_life_days`): the chance it's still there halves every rhythm
  since it was last seen. At a half or less it's unsure, at a quarter or less it's gone. Past its
  date anything is unsure. Stored `uncertain` and `missing` stay as they are.
  """
  @spec effective_belief(%__MODULE__{}, DateTime.t(), Date.t()) ::
          :confirmed | :probable | :uncertain | :missing
  def effective_belief(%__MODULE__{belief: "missing"}, _now, _today), do: :missing
  def effective_belief(%__MODULE__{belief: "uncertain"}, _now, _today), do: :uncertain

  def effective_belief(%__MODULE__{belief: belief} = item, %DateTime{} = now, %Date{} = today) do
    stored = String.to_existing_atom(belief || "uncertain")

    cond do
      past_date?(item, today) -> :uncertain
      still_there(item, now) <= 0.25 -> :missing
      still_there(item, now) <= 0.5 -> :uncertain
      true -> stored
    end
  end

  @doc "The chance the item is still there, by its half-life; 1.0 for what doesn't have one."
  @spec still_there(%__MODULE__{}, DateTime.t()) :: float()
  def still_there(%__MODULE__{half_life_days: days, last_seen_at: %DateTime{} = seen}, now)
      when is_integer(days) and days > 0,
      do: :math.pow(0.5, DateTime.diff(now, seen, :second) / (days * 86_400))

  def still_there(%__MODULE__{}, _now), do: 1.0

  @spec past_date?(%__MODULE__{}, Date.t()) :: boolean()
  def past_date?(%__MODULE__{expires_at: %Date{} = expires_at}, %Date{} = today),
    do: Date.after?(today, expires_at)

  def past_date?(%__MODULE__{}, %Date{}), do: false

  def changeset(item, attrs) do
    item
    |> cast(attrs, [
      :name,
      :quantity,
      :unit,
      :pack_size,
      :category,
      :place,
      :ingredient_id,
      :added_at,
      :expires_at,
      :expires_source,
      :provenance,
      :belief,
      :last_seen_at
    ])
    |> validate_required([:name, :added_at, :provenance])
    |> update_change(:name, &normalize_name/1)
    |> validate_number(:pack_size, greater_than: 0)
    |> validate_inclusion(:category, category_values())
    |> validate_inclusion(:provenance, @provenances)
    |> validate_inclusion(:belief, @beliefs)
    |> validate_inclusion(:expires_source, @expires_sources)
    |> validate_inclusion(:place, @places)
  end

  defp normalize_name(name), do: name |> String.trim() |> String.downcase()
end
