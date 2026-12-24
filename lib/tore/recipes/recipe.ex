defmodule Tore.Recipes.Recipe do
  use Ecto.Schema
  import Ecto.Changeset

  schema "recipes" do
    field :title, :string
    field :description, :string
    field :instructions, :string
    field :steps, :string
    # How the kitchen on screen cooks it, as JSON (`Tore.Recipes.Moves`), and the dish as SVG,
    # drawn from above (`Tore.Recipes.Drawing`). Written by pi; the kitchen does without.
    field :moves, :string
    field :drawing, :string
    field :recipe_type, Ecto.Enum, values: [:meal, :baking, :component, :assembly], default: :meal
    field :base_servings, :integer
    field :prep_time_minutes, :integer
    field :cook_time_minutes, :integer
    field :source_url, :string
    field :video_url, :string
    field :image_path, :string
    field :last_used_at, :utc_datetime
    field :favorite, :boolean, default: false
    field :created_by, :integer
    field :household_id, :integer
    has_many :recipe_ingredients, Tore.Recipes.RecipeIngredient
    # A meal put together from other recipes: its parts in order, loaded by `Tore.Recipes`, which
    # also gives the meal their ingredients.
    field :parts, :any, virtual: true, default: []

    many_to_many :tags, Tore.Recipes.Tag,
      join_through: Tore.Recipes.RecipeTag,
      on_replace: :delete

    timestamps()
  end

  def changeset(recipe, attrs) do
    recipe
    |> cast(attrs, [
      :title,
      :description,
      :instructions,
      :steps,
      :moves,
      :drawing,
      :recipe_type,
      :base_servings,
      :prep_time_minutes,
      :cook_time_minutes,
      :source_url,
      :video_url,
      :image_path,
      :last_used_at,
      :created_by
    ])
    |> validate_required([:title])
    |> validate_inclusion(:recipe_type, [:meal, :baking, :component, :assembly])
    |> forget_moves()
  end

  # Moves describe the steps they were written from. Forced, since `recipe` can have been read
  # before pi wrote them.
  defp forget_moves(%{changes: %{moves: _}} = changeset), do: changeset

  defp forget_moves(%{changes: changes} = changeset)
       when is_map_key(changes, :steps) or is_map_key(changes, :instructions),
       do: force_change(changeset, :moves, nil)

  defp forget_moves(changeset), do: changeset

  def decode_steps(%__MODULE__{steps: nil}), do: []
  def decode_steps(%__MODULE__{steps: json}), do: Jason.decode!(json)

  def tag_changeset(recipe, tags) do
    recipe
    |> change()
    |> put_assoc(:tags, tags)
  end
end
