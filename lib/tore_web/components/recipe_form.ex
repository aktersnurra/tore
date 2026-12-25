defmodule ToreWeb.RecipeForm do
  @moduledoc """
  A recipe being written down, or changed, on the book's own pages: the dish to the left, what goes
  in and how to the right, where they're read afterwards. The plate fills with what's written.

  There's always one empty line after the last ingredient (`rows/1`), so nothing has to be pressed
  to write another. What happens when it changes (`write`), is saved (`save_recipe`) or given up
  (`cancel_form`) is the screen's (`ToreWeb.RecipeLive`).
  """

  use Phoenix.Component
  use Gettext, backend: ToreWeb.Gettext

  import ToreWeb.CoreComponents, only: [icon: 1]
  import ToreWeb.Look, only: [food: 1, plate: 1, tint: 1, collections: 0]

  alias Phoenix.LiveView.JS
  alias Tore.Pantry.Icons

  @type row :: %{name: String.t(), quantity: String.t(), unit: String.t(), icon: String.t() | nil}

  # What a dish is cooked with, rather than what it is.
  @basics ~w(water salt olive_oil butter sugar flour jar vinegar garlic)

  @doc "The lines as written, and an empty one after the last."
  @spec rows([row()]) :: [row()]
  def rows(rows) do
    if rows != [] and List.last(rows).name == "", do: rows, else: rows ++ [row("")]
  end

  @doc "A line. `icon` is its picture when that's known; otherwise it's guessed from the name."
  @spec row(String.t(), String.t(), String.t(), String.t() | nil) :: row()
  def row(name, quantity \\ "", unit \\ "", icon \\ nil),
    do: %{name: name, quantity: quantity, unit: unit, icon: icon || Icons.guess(name)}

  attr :form, :map, required: true, doc: "what's written, by field"
  attr :rows, :list, required: true
  attr :recipe, :any, default: nil, doc: "the recipe being changed, nil for a new one"
  attr :tags, :list, required: true, doc: "{tag, label} to choose from"
  attr :type_label, :any, required: true
  attr :error, :string, default: nil

  def recipe_form(assigns) do
    assigns = assign(assigns, last: length(assigns.rows) - 1, foods: foods(assigns.rows))

    ~H"""
    <div
      class="book-page fixed inset-0 z-[38] overflow-y-auto lg:left-[var(--rail)]"
      data-role="recipe-form"
    >
      <form
        id="recipe-form"
        class="cookbook is-writing"
        phx-submit="save_recipe"
        phx-change="write"
        phx-hook=".NextLine"
        autocomplete="off"
      >
        <span class="book-ribbon" aria-hidden="true"></span>
        <div class="book-tools">
          <button
            type="button"
            phx-click="cancel_form"
            aria-label={gettext("Cancel")}
            class="on-cloth-btn press"
          >
            <.icon name="ph-x" class="size-5" />
          </button>
        </div>

        <section class="book-dish">
          <div class="on-cloth recipe-cloth">
            <.plate :if={@recipe} dish={@recipe} class="w-[min(50vw,13rem)] lg:w-[16rem]" />
            <span
              :if={!@recipe}
              class="dish-plate is-filling w-[min(50vw,13rem)] lg:w-[16rem]"
              aria-hidden="true"
            >
              <.food :for={food <- @foods} name={food} class="" id={"on-plate-#{food}"} />
            </span>
          </div>

          <input
            name="recipe[title]"
            value={@form.title}
            required
            aria-label={gettext("Title")}
            placeholder={gettext("What's it called?")}
            enterkeyhint="next"
            phx-debounce="blur"
            phx-mounted={@form.title in [nil, ""] && JS.focus()}
            class="written-title"
          />

          <fieldset class="written-chips">
            <legend class="sr-only">{gettext("Type")}</legend>
            <label :for={type <- collections()} class={"tag-#{tint(type)}"}>
              <input
                type="radio"
                name="recipe[recipe_type]"
                value={type}
                checked={@form.recipe_type == to_string(type)}
              />
              {@type_label.(type)}
            </label>
          </fieldset>

          <div class="written-numbers">
            <.number
              name="recipe[prep_time_minutes]"
              value={@form.prep_time_minutes}
              says={gettext("min to prepare")}
              label={gettext("Prep (min)")}
            />
            <.number
              name="recipe[cook_time_minutes]"
              value={@form.cook_time_minutes}
              says={gettext("min on the stove")}
              label={gettext("Cook (min)")}
            />
            <.number
              name="recipe[base_servings]"
              value={@form.base_servings}
              says={gettext("servings")}
              label={gettext("Servings")}
            />
          </div>
        </section>

        <div class="book-text">
          <div class="book-how">
            <section>
              <h2 class="t-head mb-2">{gettext("Ingredients")}</h2>
              <ul class="book-goods written-goods">
                <li :for={{row, i} <- Enum.with_index(@rows)}>
                  <.food :if={row.icon} name={row.icon} class="settle" />
                  <i :if={!row.icon} aria-hidden="true"></i>
                  <input
                    id={"ingredient-#{i}-name"}
                    name={"ingredients[#{i}][name]"}
                    value={row.name}
                    placeholder={if @last == 0, do: gettext("What goes in?"), else: gettext("More?")}
                    aria-label={gettext("Ingredient")}
                    enterkeyhint="next"
                    phx-debounce="250"
                  />
                  <input
                    id={"ingredient-#{i}-quantity"}
                    name={"ingredients[#{i}][quantity]"}
                    value={row.quantity}
                    placeholder={i < @last && "–"}
                    aria-label={gettext("Qty")}
                    inputmode="decimal"
                    enterkeyhint="next"
                    phx-debounce="blur"
                    class="num"
                  />
                  <input
                    id={"ingredient-#{i}-unit"}
                    name={"ingredients[#{i}][unit]"}
                    value={row.unit}
                    placeholder={i < @last && gettext("pcs")}
                    aria-label={gettext("Unit")}
                    autocapitalize="off"
                    enterkeyhint="next"
                    phx-debounce="blur"
                    class="num"
                  />
                  <button
                    type="button"
                    phx-click="remove_ingredient_row"
                    phx-value-index={i}
                    disabled={i == @last}
                    aria-label={gettext("Remove %{name}", name: row.name)}
                    class="press"
                  >
                    <.icon name="ph-x" class="size-4" />
                  </button>
                </li>
              </ul>
            </section>

            <section>
              <h2 class="t-head mb-2">{gettext("Method")}</h2>
              <textarea
                id="recipe-instructions"
                name="recipe[instructions]"
                rows="7"
                aria-label={gettext("Method")}
                placeholder={gettext("One thing at a time, a line each.")}
                phx-debounce="blur"
                class="written-method"
              >{Phoenix.HTML.Form.normalize_value("textarea", @form.instructions)}</textarea>
            </section>
          </div>

          <div class="props written-more">
            <fieldset class="written-chips">
              <legend class="sr-only">{gettext("Tags")}</legend>
              <label :for={{tag, label} <- @tags}>
                <input
                  type="checkbox"
                  name="recipe[tag_names][]"
                  value={tag}
                  checked={tag in @form.tag_names}
                />
                {label}
              </label>
              <input
                name="recipe[tags]"
                value={@form.tags}
                aria-label={gettext("Tags")}
                placeholder={gettext("A tag of your own")}
                enterkeyhint="next"
                phx-debounce="blur"
              />
            </fieldset>
            <label class="written-link">
              <.icon name="ph-link" class="size-4" />
              <input
                name="recipe[source_url]"
                value={@form.source_url}
                inputmode="url"
                autocapitalize="off"
                spellcheck="false"
                aria-label={gettext("Source URL")}
                placeholder={gettext("A link to where it's from")}
                phx-debounce="blur"
              />
            </label>
          </div>
        </div>

        <div class="written-foot">
          <p :if={@error} role="alert" class="settle">{@error}</p>
          <button type="submit" class="pill pill-lg pill-lamp press">{gettext("Save")}</button>
          <button type="button" phx-click="cancel_form" class="pill pill-lg press">
            {gettext("Cancel")}
          </button>
        </div>
      </form>
      <script :type={Phoenix.LiveView.ColocatedHook} name=".NextLine">
        // Enter goes on to the next thing to fill in, as on paper: only Save saves. From an empty
        // line among what goes in, that's the method.
        export default {
          mounted() {
            this.el.addEventListener("keydown", e => {
              const at = e.target
              if (e.key !== "Enter" || at.tagName !== "INPUT") return
              e.preventDefault()
              const all = [...this.el.querySelectorAll("input:not([type=radio],[type=checkbox]), textarea")]
              const done = at.id.endsWith("-name") && !at.value.trim()
              const next = done ? this.el.querySelector("textarea") : all[all.indexOf(at) + 1]
              next?.focus()
            })
            // An iPhone leaves the cursor in its field when a button is tapped: what's in it goes first.
            this.el.addEventListener("click", e => {
              const at = document.activeElement
              if (e.target.closest("button") && at?.matches("input, textarea")) at.blur()
            }, true)
            // The method grows with what's written, where the browser doesn't see to that itself.
            const method = this.el.querySelector("textarea")
            const grow = () => { method.style.height = "auto"; method.style.height = `${method.scrollHeight}px` }
            if (CSS.supports("field-sizing", "content")) return
            method.addEventListener("input", grow)
            grow()
          },
        }
      </script>
    </div>
    """
  end

  attr :name, :string, required: true
  attr :value, :any, required: true
  attr :says, :string, required: true
  attr :label, :string, required: true

  defp number(assigns) do
    ~H"""
    <label>
      <input
        name={@name}
        value={@value}
        inputmode="numeric"
        pattern="[0-9]*"
        maxlength="4"
        placeholder="–"
        aria-label={@label}
        enterkeyhint="next"
        phx-debounce="blur"
      />
      <span aria-hidden="true">{@says}</span>
    </label>
    """
  end

  # The five that say most about the dish, on the plate: what it's cooked with only when there's room.
  defp foods(rows) do
    icons = for(%{icon: icon} when is_binary(icon) <- rows, do: icon) |> Enum.uniq()
    {basics, food} = Enum.split_with(icons, &(&1 in @basics))
    Enum.take(food ++ basics, 5)
  end

  attr :of, :atom, required: true, values: [:write, :compose]

  @doc "The two other ways to a new recipe, as pictures: a page to write on, and dishes put together."
  def way(%{of: :write} = assigns) do
    ~H"""
    <svg viewBox="0 0 80 64" aria-hidden="true">
      <path d="M17 8h38l8 8v42H17z" fill="#fffdf6" stroke="#dcd3e6" stroke-width="1.500" />
      <path d="M55 8v8h8z" fill="#dcd3e6" />
      <path
        d="M24 22h24M24 30h31M24 38h20M24 46h14"
        stroke="#9d8fab"
        stroke-width="2.200"
        stroke-linecap="round"
      />
      <g transform="rotate(38 58 40)">
        <rect x="54" y="14" width="8.500" height="30" fill="#ffd84d" />
        <rect x="56.800" y="14" width="2.900" height="30" fill="#f2b705" />
        <rect x="54" y="9" width="8.500" height="5.500" rx="2" fill="#ef7f86" />
        <path d="M54 44h8.500l-4.250 9z" fill="#f9dcb4" />
        <path d="M56.700 49.700h3.100L58.250 53z" fill="#27183f" />
      </g>
    </svg>
    """
  end

  def way(%{of: :compose} = assigns) do
    ~H"""
    <svg viewBox="0 0 80 64" aria-hidden="true">
      <g>
        <circle cx="27" cy="26" r="20" fill="#fff" />
        <circle cx="27" cy="26" r="18" fill="none" stroke="#2c5bd0" stroke-width="2.600" />
        <path d="M16 27c0-8 6-12 12-11s10 5 9 12-6 9-12 8-9-4-9-9z" fill="#a4512f" />
        <path d="M20 22l12 9M24 18l11 9" stroke="#7d3517" stroke-width="2" stroke-linecap="round" />
      </g>
      <circle cx="55" cy="40" r="17" fill="#fff" />
      <circle cx="55" cy="40" r="15" fill="none" stroke="#2c5bd0" stroke-width="2.400" />
      <circle cx="55" cy="40" r="9.500" fill="#ffd84d" />
      <path
        d="M50 41c2-4 8-4 10-1M51 36l2 1M58 44l2 .500"
        fill="none"
        stroke="#2f8a57"
        stroke-width="1.800"
        stroke-linecap="round"
      />
      <path
        d="M49 9h10M54 4v10"
        stroke="#17644d"
        stroke-width="3.600"
        stroke-linecap="round"
      />
    </svg>
    """
  end
end
