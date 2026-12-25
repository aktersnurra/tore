defmodule ToreWeb.DaySheet do
  @moduledoc """
  A day on the plan, up close. Its dinner lies on the cloth with the lunch and the baking beside it,
  and below are the things to do with it. "Change dish" opens the recipe book; a day with nothing on
  it opens there at once.

  `ToreWeb.PlannerLive` holds what's chosen (`slot_action`) and takes the events.
  """
  use Phoenix.Component
  use Gettext, backend: ToreWeb.Gettext

  use Phoenix.VerifiedRoutes,
    endpoint: ToreWeb.Endpoint,
    router: ToreWeb.Router,
    statics: ToreWeb.static_paths()

  import ToreWeb.CoreComponents
  import ToreWeb.DishChoices
  import ToreWeb.Look, only: [dome: 1, plate: 1]

  @meals ~w(dinner lunch bake)
  @days ~w[mon tue wed thu fri sat sun]

  @doc "A meal's name: \"Lunch\"."
  @spec meal_name(String.t()) :: String.t()
  def meal_name("lunch"), do: gettext("Lunch")
  def meal_name("bake"), do: gettext("Baking")
  def meal_name(_dinner), do: gettext("Dinner")

  @doc "A meal of a day: \"Saturday's dinner\"."
  @spec meal_label(Date.t(), String.t()) :: String.t()
  def meal_label(%Date{} = date, meal) do
    {first, rest} =
      gettext("%{days} %{meal}",
        days: ToreWeb.Dates.weekday_possessive(date),
        meal: String.downcase(meal_name(meal))
      )
      |> String.split_at(1)

    String.upcase(first) <> rest
  end

  @doc """
  What's said about food that is ready already: which day it's left from, or that it was cooked
  ahead. Nil for what is still to be cooked.
  """
  @spec made(map(), String.t(), Date.t()) :: String.t() | nil
  def made(slots, slot_key, date) do
    case slots[slot_key] do
      %{leftover: true, recipe_id: recipe_id} ->
        case cooked_on(slots, recipe_id, Date.day_of_week(date) - 1) do
          nil ->
            gettext("Cooked already")

          nth ->
            gettext("Left from %{day}",
              day:
                date
                |> Tore.Streams.monday()
                |> Date.add(nth)
                |> ToreWeb.Dates.weekday_in_sentence()
            )
        end

      _slot ->
        nil
    end
  end

  @doc "Cooked that day: Done at the stove records when a recipe was last made."
  @spec cooked_on?(Tore.Recipes.Recipe.t() | nil, Date.t()) :: boolean()
  def cooked_on?(%{last_used_at: %DateTime{} = at}, date), do: Tore.Clock.date_of(at) == date
  def cooked_on?(_recipe, _date), do: false

  defp cooked_on(slots, recipe_id, before) do
    @days
    |> Enum.take(before)
    |> Enum.find_index(fn day ->
      match?(%{recipe_id: ^recipe_id, leftover: false}, slots["#{day}_dinner"])
    end)
  end

  attr :slot_action, :map, required: true
  attr :date, :any, required: true
  attr :plan_state, :any, required: true
  attr :recipes, :list, required: true

  def day_sheet(assigns) do
    %{slot_action: chosen, plan_state: %{slots: slots}} = assigns
    [day, meal] = String.split(chosen.slot_key, "_", parts: 2)
    suggested = MapSet.new(chosen.suggestions, & &1.recipe.id)

    assigns =
      assign(assigns,
        meal: meal,
        dish: find(assigns.recipes, chosen.selected_recipe_id),
        made: made(slots, chosen.slot_key, assigns.date),
        cooked: cooked_on?(find(assigns.recipes, chosen.selected_recipe_id), assigns.date),
        planned?: Map.has_key?(slots, chosen.slot_key),
        beside:
          for(
            m <- @meals,
            m != meal,
            do: {m, find(assigns.recipes, slots["#{day}_#{m}"][:recipe_id])}
          ),
        others:
          assigns.recipes
          |> Enum.filter(&(&1.recipe_type == Tore.Streams.recipe_type(chosen.slot_key)))
          |> Enum.reject(&(chosen.search == "" and MapSet.member?(suggested, &1.id)))
          |> matching(chosen.search)
      )

    ~H"""
    <.bottom_sheet
      id="day-sheet"
      title={meal_label(@date, @meal)}
      back={if @slot_action.flipped and @planned?, do: "flip_slot"}
      on_close="close_slot"
      class=""
    >
      <div :if={!@slot_action.flipped} class="day-sheet settle">
        <.plates {assigns} />
        <div class="day-acts">
          <.amounts :if={@dish && !@slot_action.skipped} {assigns} />
          <.deeds {assigns} />
          <.eating_out :if={@slot_action.eating_out_open} slot_action={@slot_action} />
        </div>
      </div>
      <.book :if={@slot_action.flipped} {assigns} />
      <form phx-submit="slot_command" class="day-foot">
        <.field
          id="slot-command"
          name="command"
          autocomplete="off"
          placeholder={gettext("Anything about this day…")}
          aria-label={gettext("Anything about this day…")}
          send={gettext("Send")}
          enterkeyhint="send"
        />
      </form>
    </.bottom_sheet>
    """
  end

  # The day's three plates: the one this is about in the middle, the others beside it, to turn to.
  defp plates(assigns) do
    ~H"""
    <div class="day-cloth on-cloth">
      <div class="day-table">
        <span
          id={"day-main-#{@slot_action.slot_key}-#{(@dish && @dish.id) || "open"}"}
          class={["day-main", @slot_action.skipped && "is-off"]}
        >
          <.plate :if={@dish} dish={@dish} class={["size-full", rim(@meal)]} />
          <span :if={!@dish} class={["dish-plate size-full", rim(@meal)]}></span>
          <.dome :if={@made} />
        </span>
        <button
          :for={{meal, dish} <- @beside}
          type="button"
          phx-click="open_beside"
          phx-value-meal={meal}
          data-role={if(dish, do: "to-#{meal}", else: "add-#{meal}")}
          class={["day-beside press", "is-#{meal}"]}
          aria-label={Enum.join([meal_label(@date, meal) | List.wrap(dish && dish.title)], ", ")}
        >
          <.plate :if={dish} dish={dish} class={["size-full", rim(meal)]} />
          <span :if={!dish} class={["dish-plate size-full", rim(meal)]}><b>+</b></span>
          <span class="setting-tag">{meal_name(meal)}</span>
        </button>
      </div>
      <p class="day-card">
        <b>
          {cond do
            @slot_action.skipped -> gettext("Skipped")
            @dish -> @dish.title
            @slot_action.eating_out -> gettext("Eating out")
            true -> gettext("Nothing planned")
          end}
        </b>
        <span :if={@made && !@slot_action.skipped}>{@made}</span>
        <span :if={!@made && !@slot_action.skipped && @cooked}>
          {pgettext("dinner", "Cooked")}
        </span>
      </p>
    </div>
    """
  end

  defp amounts(assigns) do
    assigns = assign(assigns, days_after: days_after(assigns.slot_action.slot_key, assigns.date))

    ~H"""
    <div class="day-amounts">
      <div class="day-for" role="group" aria-label={gettext("Portions")}>
        <button
          type="button"
          phx-click="dec_servings"
          class="step-btn press"
          aria-label={gettext("Fewer")}
        >
          <.icon name="ph-minus" class="size-4" />
        </button>
        <span>{gettext("for")}</span> <span class="num">{@slot_action.servings}</span>
        <button
          type="button"
          phx-click="inc_servings"
          class="step-btn press"
          aria-label={gettext("More")}
        >
          <.icon name="ph-plus" class="size-4" />
        </button>
      </div>
      <div :if={@days_after != [] and !@made} class="day-for" role="group">
        <span>{gettext("Leftovers for")}</span>
        <button
          :for={{key, date} <- @days_after}
          type="button"
          phx-click="toggle_leftover_day"
          phx-value-day={key}
          aria-pressed={to_string(MapSet.member?(@slot_action.leftover_days, key))}
          aria-label={ToreWeb.Dates.weekday(date)}
          class="pill pill-sm press"
        >
          {date |> ToreWeb.Dates.weekday_in_sentence() |> String.slice(0, 3)}
        </button>
      </div>
    </div>
    """
  end

  # Always in the same places: the dish to the left, the day to the right. A day that's been cooked
  # isn't eaten out or skipped any more.
  defp deeds(assigns) do
    ~H"""
    <div class="day-deeds">
      <button type="button" phx-click="flip_slot" class={["pill press", !@cooked && "is-main"]}>
        {cond do
          !@dish -> gettext("Choose a dish")
          @meal == "bake" -> gettext("Change baking")
          true -> gettext("Change dish")
        end}
      </button>
      <.link :if={@dish} navigate={~p"/recipes?#{[id: @dish.id]}"} class="pill press">
        {gettext("The recipe")}
      </.link>
      <button
        :if={@meal == "dinner" and !@cooked}
        type="button"
        phx-click="toggle_eating_out"
        aria-pressed={to_string(@slot_action.eating_out_open)}
        class="pill press"
      >
        {gettext("Eating out")}
      </button>
      <button
        :if={@meal == "dinner" and !@cooked and (@dish || @slot_action.skipped)}
        type="button"
        phx-click="toggle_skipped"
        aria-pressed={to_string(@slot_action.skipped)}
        class="pill press"
      >
        {if @slot_action.skipped, do: gettext("Skipped"), else: gettext("Skip it")}
      </button>
      <button
        :if={@dish}
        type="button"
        phx-click="remove_meal"
        phx-value-slot_key={@slot_action.slot_key}
        data-role={"remove-#{@meal}"}
        class="pill press"
      >
        {gettext("Take it off")}
      </button>
      <.lock :if={!@cooked} slot_action={@slot_action} />
    </div>
    """
  end

  attr :slot_action, :map, required: true

  defp lock(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="toggle_pinned"
      aria-pressed={to_string(@slot_action.pinned)}
      title={gettext("Tore leaves the day as it is")}
      class="pill press"
    >
      {if @slot_action.pinned, do: gettext("Pinned"), else: gettext("Pin this day")}
    </button>
    """
  end

  attr :slot_action, :map, required: true

  defp eating_out(assigns) do
    ~H"""
    <form id="eating-out-form" phx-submit="save_eating_out" class="settle space-y-3">
      <.field
        name="place"
        label={gettext("Place (optional)")}
        value={@slot_action.dining && @slot_action.dining.place}
      />
      <.field
        name="amount"
        type="number"
        step="0.01"
        min="0"
        label={gettext("Total, kr (optional)")}
        value={@slot_action.dining && @slot_action.dining.amount}
      />
      <div class="flex gap-3">
        <button type="submit" class="pill is-main press flex-1">{gettext("Save")}</button>
        <button
          :if={@slot_action.eating_out}
          type="button"
          phx-click="clear_eating_out"
          class="pill press"
        >
          {gettext("Not eating out")}
        </button>
      </div>
    </form>
    """
  end

  # The recipe book, open at what's worth cooking that day.
  defp book(assigns) do
    ~H"""
    <div class="day-book settle">
      <form phx-change="search_slot_recipes" phx-submit="search_slot_recipes">
        <.field
          id="slot-search"
          name="q"
          value={@slot_action.search}
          autocomplete="off"
          placeholder={gettext("Search recipes…")}
          aria-label={gettext("Search recipes…")}
        >
          <:leading>
            <.icon name="ph-magnifying-glass" class="size-5 shrink-0 text-[color:var(--muted)]" />
          </:leading>
        </.field>
      </form>
      <div :if={!@planned? and @slot_action.search == ""} class="day-instead">
        <button
          :if={@meal == "dinner"}
          type="button"
          phx-click="toggle_eating_out"
          class="pill press"
        >
          {gettext("Eating out")}
        </button>
        <button
          :for={{meal, dish} <- @beside}
          type="button"
          phx-click="open_beside"
          phx-value-meal={meal}
          data-role={if(dish, do: "to-#{meal}", else: "add-#{meal}")}
          class="pill press"
        >
          {meal_name(meal)}
        </button>
        <.lock slot_action={@slot_action} />
      </div>
      <section :if={@slot_action.search == ""}>
        <h3>{gettext("Suggested")}</h3>
        <.dish_choices
          choices={@slot_action.suggestions}
          event="pick_recipe"
          prices={@slot_action.prices}
          selected_id={@slot_action.selected_recipe_id}
          loading={@slot_action.loading_suggestions}
        />
      </section>
      <section :if={@others != []}>
        <h3>
          {if @slot_action.search == "", do: gettext("All recipes"), else: gettext("Results")}
        </h3>
        <.dish_choices
          choices={Enum.map(@others, &%{recipe: &1, reasons: minutes(&1)})}
          event="pick_recipe"
          selected_id={@slot_action.selected_recipe_id}
        />
      </section>
      <p :if={@others == [] and @slot_action.search != ""} class="day-none">
        {gettext("No recipes match.")}
      </p>
    </div>
    """
  end

  defp rim("lunch"), do: "is-lunch"
  defp rim("bake"), do: "is-stand"
  defp rim(_dinner), do: nil

  defp find(_recipes, nil), do: nil
  defp find(recipes, id), do: Enum.find(recipes, &(&1.id == id))

  defp days_after(slot_key, date) do
    if String.ends_with?(slot_key, "_dinner") do
      for n <- Date.day_of_week(date)..6//1 do
        {"#{Enum.at(@days, n)}_dinner", Date.add(Tore.Streams.monday(date), n)}
      end
    else
      []
    end
  end

  defp minutes(recipe) do
    case (recipe.prep_time_minutes || 0) + (recipe.cook_time_minutes || 0) do
      0 -> []
      n -> [gettext("%{n} min", n: n)]
    end
  end

  defp matching(recipes, ""), do: recipes

  defp matching(recipes, words) do
    words = String.downcase(words)
    Enum.filter(recipes, &String.contains?(String.downcase(&1.title), words))
  end
end
