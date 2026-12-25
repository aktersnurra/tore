defmodule ToreWeb.DishChoices do
  @moduledoc """
  Dishes to choose between, each on its plate with its name and why it's offered: the recipe book as
  `ToreWeb.DaySheet` opens it. Tapping one sends `event` with the recipe's id; the screen decides
  what choosing means.
  """

  use Phoenix.Component
  use Gettext, backend: ToreWeb.Gettext

  import ToreWeb.Look, only: [plate: 1]

  attr :choices, :list, required: true, doc: "[%{recipe: recipe, reasons: [String.t()]}]"
  attr :event, :string, required: true
  attr :prices, :map, default: %{}, doc: "recipe id => a price line such as \"−35 kr\""
  attr :selected_id, :any, default: nil
  attr :loading, :boolean, default: false

  def dish_choices(assigns) do
    ~H"""
    <div :if={@loading and @choices == []} class="dish-choices" role="status">
      <span class="sr-only">{gettext("Finding dishes…")}</span>
      <span :for={_ <- 1..3} class="dish-choice"><span class="dish-plate is-empty"></span></span>
    </div>
    <ul :if={@choices != []} class="dish-choices" data-role="dish-choices">
      <li :for={{choice, i} <- Enum.with_index(@choices)} style={"--i: #{min(i, 11)}"}>
        <button
          type="button"
          phx-click={@event}
          phx-value-id={choice.recipe.id}
          data-choice={choice.recipe.id}
          aria-pressed={to_string(@selected_id == choice.recipe.id)}
          class="dish-choice press"
        >
          <.plate dish={choice.recipe} class="" />
          <span
            :if={@prices[choice.recipe.id]}
            data-role="price-diff"
            class={["num", String.starts_with?(@prices[choice.recipe.id], "−") && "is-less"]}
          >
            {@prices[choice.recipe.id]}
          </span>
          <b>{choice.recipe.title}</b>
          <small :if={choice.reasons != []}>{hd(choice.reasons)}</small>
        </button>
      </li>
    </ul>
    """
  end
end
