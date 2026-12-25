defmodule ToreWeb.Look do
  @moduledoc """
  How a recipe looks: a dish on a plate (`plate/1`), and how its collection is marked (ui.md §4.3).

  pi draws every recipe's dish (`Tore.Recipes.finish/3`). Until it has, the plate holds a sketch of
  the dish's foods: no model is asked. An icon read from the dish's name, in Swedish or English,
  otherwise the collection's own, stands there until the sketch is made.
  """

  use Phoenix.Component
  use Gettext, backend: ToreWeb.Gettext
  alias Phoenix.LiveView.JS
  alias ToreWeb.RecipeImage

  @collections [:meal, :baking, :component, :assembly]

  # Checked in order; the first word found in the name decides. Words are matched at the start
  # of a word or anywhere in a compound ("laxpasta" is fish), so short words that hide inside
  # others ("ost" in "rostbiff") are matched at a word's start only, with a leading "^".
  @dishes [
    {"ph-shrimp-duotone", ~w(räk scampi shrimp prawn)},
    {"ph-fish-duotone", ~w(lax torsk fisk sej tonfisk sill makrill salmon fish ^cod tuna)},
    {"ph-pizza-duotone", ~w(pizza)},
    {"ph-hamburger-duotone", ~w(hamburgare burgare burger)},
    {"ph-egg-duotone", ~w(omelett äggröra ^ägg ^egg frittata)},
    {"ph-leaf-duotone", ~w(sallad salad)},
    {"ph-bowl-steam-duotone", ~w(soppa soup ramen nudel noodle pho)},
    {"ph-cooking-pot-duotone", ~w(gryta stew curry chili gulasch ragu ^dal)},
    {"ph-knife-duotone", ~w(oxfilé biff entrecote fläskfilé kotlett steak schnitzel)},
    {"ph-bread-duotone", ~w(bröd limpa surdeg fralla baguette focaccia bread)},
    {"ph-cake-duotone", ~w(tårta sockerkaka kladdkaka cake muffin)},
    {"ph-cookie-duotone", ~w(bulle bullar kaka kakor cookie biscuit)},
    {"ph-ice-cream-duotone", ~w(glass ice-cream)},
    {"ph-jar-label-duotone", ~w(sås sauce dressing aioli pesto majonnäs mayo chutney sylt)},
    {"ph-cheese-duotone", ~w(^ost cheese)},
    {"ph-avocado-duotone", ~w(avokado guacamole avocado)},
    {"ph-pepper-duotone", ~w(paprika)},
    {"ph-carrot-duotone", ~w(morot morötter carrot)},
    {"ph-coffee-duotone", ~w(kaffe coffee)},
    {"ph-bowl-food-duotone", ~w(pasta risotto bowl wok)}
  ]

  @doc """
  The icon class for a dish: from its name, or its collection's.

      iex> ToreWeb.Look.icon(%{title: "Laxpasta", recipe_type: :meal})
      "ph-fish-duotone"
      iex> ToreWeb.Look.icon(%{title: "Rostad potatis", recipe_type: :meal})
      "ph-cooking-pot-duotone"
      iex> ToreWeb.Look.icon(%{title: "Kanelbullar", recipe_type: :baking})
      "ph-cookie-duotone"
  """
  @spec icon(%{required(:title) => String.t() | nil, optional(:recipe_type) => atom()}) ::
          String.t()
  def icon(%{title: title} = dish) do
    name = String.downcase(title || "")
    words = String.split(name, ~r/[^\p{L}-]+/u, trim: true)

    Enum.find_value(@dishes, collection_icon(Map.get(dish, :recipe_type, :meal)), fn {icon, keys} ->
      if Enum.any?(keys, &mentions?(name, words, &1)), do: icon
    end)
  end

  defp mentions?(_name, words, "^" <> key), do: Enum.any?(words, &String.starts_with?(&1, key))
  defp mentions?(name, _words, key), do: String.contains?(name, key)

  @doc "A collection's icon class."
  @spec collection_icon(atom() | String.t()) :: String.t()
  def collection_icon(type) when is_binary(type),
    do: collection_icon(String.to_existing_atom(type))

  def collection_icon(:meal), do: "ph-cooking-pot-duotone"
  def collection_icon(:baking), do: "ph-bread-duotone"
  def collection_icon(:component), do: "ph-jar-label-duotone"
  def collection_icon(:assembly), do: "ph-bowl-food-duotone"

  @doc "A collection's tag colour: the `.tag-…` and `.tint-…` suffix."
  @spec tint(atom() | String.t()) :: String.t()
  def tint(type) when is_binary(type), do: tint(String.to_existing_atom(type))
  def tint(:meal), do: "orange"
  def tint(:baking), do: "yellow"
  def tint(:component), do: "green"
  def tint(:assembly), do: "blue"

  @doc "The collections, in the order they're shown."
  def collections, do: @collections

  @doc """
  A dish on its plate: its drawing, or until someone has drawn it a sketch of what's in it, the same
  as on the table (`assets/js/dish_sketch.js`). Its photograph isn't on the plate: it leans by it on
  the recipe's page. The same blue-rimmed plate as on the table (`ToreWeb.KitchenLive`).
  """
  attr :dish, :map, required: true, doc: "a recipe, or anything with :title"
  attr :class, :any, default: "size-12"
  attr :rest, :global

  def plate(assigns) do
    dish = assigns.dish

    assigns =
      assign(assigns,
        drawing: Map.get(dish, :drawing) && RecipeImage.drawing(dish),
        type: Map.get(dish, :recipe_type) || :meal
      )

    ~H"""
    <span class={["dish-plate", @class]} data-role="plate" aria-hidden="true" {@rest}>
      <img :if={@drawing} src={@drawing} alt="" loading="lazy" decoding="async" />
      <dish-sketch :if={!@drawing} dish={Map.get(@dish, :id)} name={@dish.title}>
        <span class={[icon(@dish), "ink-#{tint(@type)}"]}></span>
      </dish-sketch>
    </span>
    """
  end

  @doc "The glass dome over what's cooked already, as on the table: laid over its plate."
  def dome(assigns) do
    ~H"""
    <span class="dish-dome" data-role="dome" aria-hidden="true"></span>
    """
  end

  attr :id, :string, required: true, doc: "the id of what's in it"
  attr :label, :string, required: true
  attr :tint, :string, required: true, doc: "one of the tags' colours"
  attr :count, :integer, default: nil
  attr :open, :boolean, default: true
  attr :class, :any, default: nil
  attr :rest, :global
  slot :inner_block, required: true

  @doc """
  A box of things: a white card with a coloured lid that says what's in it and how many, and shuts
  it when tapped. Every list in the app comes in these, so a page is a few boxes and not a column of
  lines.
  """
  def box(assigns) do
    ~H"""
    <section class={["box", @class]} {@rest}>
      <h2>
        <button
          type="button"
          phx-click={
            JS.toggle(to: "##{@id}")
            |> JS.toggle_attribute({"aria-expanded", "true", "false"})
          }
          aria-expanded={to_string(@open)}
          aria-controls={@id}
          data-role="group-head"
          class={["box-lid", "tag-#{@tint}"]}
        >
          <span class="min-w-0 truncate">{@label}</span>
          <span :if={@count} class="num box-count">{@count}</span>
          <span class="ph-caret-down box-caret" aria-hidden="true"></span>
        </button>
      </h2>
      <div id={@id} class={["box-in", !@open && "hidden"]}>{render_slot(@inner_block)}</div>
    </section>
    """
  end

  @doc "How many letters the longest word has, for a label that shrinks to hold it whole."
  @spec longest_word(String.t()) :: pos_integer()
  def longest_word(name),
    do: name |> String.split([" ", "-"]) |> Enum.map(&String.length/1) |> Enum.max(fn -> 1 end)

  attr :name, :string, required: true, doc: "one of `Tore.Pantry.Icons`"
  attr :class, :any, default: "size-11"
  attr :rest, :global

  @doc "The picture of a food, or of anything else that's bought."
  def food(assigns) do
    ~H"""
    <img
      src={"/images/food/#{@name}.svg"}
      alt=""
      class={["shrink-0", @class]}
      loading="lazy"
      decoding="async"
      {@rest}
    />
    """
  end

  @doc "A page's icon: a duotone icon on a soft tinted square, above the page's title."
  attr :icon, :string, required: true
  attr :tint, :string, default: "grey"
  attr :class, :any, default: "size-14 rounded-[var(--r-xl)]"

  def page_icon(assigns) do
    ~H"""
    <span
      class={["inline-flex items-center justify-center", "tint-#{@tint}", @class]}
      aria-hidden="true"
    >
      <span class={[@icon, "size-[58%]"]}></span>
    </span>
    """
  end

  @doc "A shop section's name, as on Shop. A string section is one of `Ingredient.sections/0`."
  @spec section_label(atom() | String.t()) :: String.t()
  def section_label(section) when is_binary(section),
    do: section_label(String.to_existing_atom(section))

  def section_label(:produce), do: gettext("Produce")
  def section_label(:meat), do: gettext("Meat")
  def section_label(:fish), do: gettext("Fish & Seafood")
  def section_label(:dairy), do: gettext("Dairy & Eggs")
  def section_label(:deli), do: gettext("Deli")
  def section_label(:frozen), do: gettext("Frozen")
  def section_label(:bread), do: gettext("Bread")
  def section_label(:canned), do: gettext("Canned Goods")
  def section_label(:beverages), do: gettext("Beverages")
  def section_label(:herbs_spices), do: gettext("Herbs & Spices")
  def section_label(:condiments), do: gettext("Condiments & Oils")
  def section_label(:household), do: gettext("Household")
  def section_label(:dry_goods), do: gettext("Dry Goods")
  def section_label(:other), do: gettext("Other")

  @doc "A shop section's tint: the tint of what's in it; most of the shop is quiet grey."
  @spec section_tint(atom() | String.t()) :: String.t()
  def section_tint(section) when is_binary(section),
    do: section_tint(String.to_existing_atom(section))

  def section_tint(section) when section in [:produce, :herbs_spices], do: "green"
  def section_tint(section) when section in [:dairy, :frozen, :fish], do: "blue"

  def section_tint(section) when section in [:dry_goods, :bread, :canned, :condiments],
    do: "yellow"

  def section_tint(section) when section in [:meat, :deli], do: "orange"
  def section_tint(_section), do: "grey"
end
