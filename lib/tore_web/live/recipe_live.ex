defmodule ToreWeb.RecipeLive do
  use ToreWeb, :live_view
  alias Tore.Pantry.Icons
  alias Tore.Planning.State
  alias Tore.Recipes
  alias ToreWeb.RecipeForm

  @sorts [:recently_added, :last_used, :alphabetical]
  @time_filters [:any, 30, 45, 60]

  def mount(_params, _session, socket) do
    if connected?(socket),
      do: Phoenix.PubSub.subscribe(Tore.PubSub, Tore.Recipes.topic(socket.assigns.current_scope))

    {:ok,
     socket
     |> assign(
       recipes: Recipes.list(socket.assigns.current_scope),
       search: "",
       filter_tags: [],
       filter_type: :all,
       filter_max_min: :any,
       sort: :recently_added,
       selected: nil,
       opened: nil,
       form: nil,
       error: nil,
       adding: false,
       compose: nil,
       importing: false,
       import_error: nil,
       import_url: "",
       sorts: @sorts,
       view: recipes_view(socket.assigns.current_user),
       show_search: false,
       time_filters: @time_filters,
       show_more_filters: false,
       ingredient_rows: [],
       show_recipe_menu: false,
       before_cooking: false,
       written: false,
       undo: nil,
       servings: nil,
       week: nil,
       put: nil
     )
     |> ToreWeb.PiReply.init()}
  end

  # A recipe opens at its own address, so Back closes it and a link can open one.
  def handle_params(%{"id" => id} = params, _uri, socket) do
    {:noreply, socket |> select(String.to_integer(id)) |> then_do(params["then"])}
  end

  # A link shared to Tore, from the phone's share sheet or a Shortcut, is read in straight away.
  # Apps like Instagram put it in `text`, among other words. Once the import has started the
  # address drops the link, so reloading doesn't import it again.
  def handle_params(params, _uri, socket)
      when is_map_key(params, "url") or is_map_key(params, "text") do
    shared = Enum.find_value(["url", "text"], &shared_link(params[&1]))

    socket =
      assign(socket,
        adding: true,
        import_error: nil,
        import_url: shared || String.trim(params["url"] || params["text"] || ""),
        form: nil,
        selected: nil
      )

    cond do
      shared == nil ->
        {:noreply,
         assign(socket, import_error: gettext("Paste a link that starts with https://."))}

      connected?(socket) ->
        {:noreply, socket |> start_import(shared) |> push_patch(to: ~p"/recipes", replace: true)}

      true ->
        {:noreply, socket}
    end
  end

  # The kitchen's way in to a new recipe. The address drops it once the sheet is open, so reloading doesn't open it again.
  def handle_params(%{"new" => _}, _uri, socket) do
    socket = adding(socket)

    {:noreply,
     if(connected?(socket),
       do: push_patch(socket, to: ~p"/recipes", replace: true),
       else: socket
     )}
  end

  # The sheet stays open when the address is cleaned up.
  def handle_params(_params, _uri, %{assigns: %{adding: true}} = socket), do: {:noreply, socket}

  # A collection picked in the menu.
  def handle_params(%{"type" => type}, _uri, socket)
      when type in ~w(meal baking component assembly),
      do:
        {:noreply,
         socket |> closed() |> assign(filter_type: parse_type(type)) |> reload_recipes()}

  def handle_params(_params, _uri, socket), do: {:noreply, closed(socket)}

  # ── Events ─────────────────────────────────────────────────────────────────

  def handle_event("search", %{"query" => q}, socket) do
    {:noreply, socket |> assign(search: q) |> reload_recipes()}
  end

  def handle_event("filter_tag", %{"tag" => tag}, socket) do
    tags =
      if tag in socket.assigns.filter_tags,
        do: List.delete(socket.assigns.filter_tags, tag),
        else: [tag | socket.assigns.filter_tags]

    {:noreply, socket |> assign(filter_tags: tags) |> reload_recipes()}
  end

  def handle_event("filter_type", %{"type" => type}, socket) do
    {:noreply, assign(socket, filter_type: parse_type(type))}
  end

  def handle_event("filter_time", %{"max" => max}, socket) do
    {:noreply, socket |> assign(filter_max_min: parse_time(max)) |> reload_recipes()}
  end

  def handle_event("sort", %{"by" => by}, socket) do
    {:noreply, socket |> assign(sort: parse_sort(by)) |> reload_recipes()}
  end

  # Gallery or list; the choice is remembered for next time.
  def handle_event("set_view", %{"view" => view}, socket) when view in ~w(gallery list) do
    {:ok, user} = Tore.Accounts.put_preference(socket.assigns.current_user, "recipes_view", view)
    {:noreply, assign(socket, view: String.to_existing_atom(view), current_user: user)}
  end

  # Closed, it finds nothing more: every recipe is there again.
  def handle_event("toggle_search", _, %{assigns: %{show_search: open, search: search}} = socket)
      when open or search != "",
      do: {:noreply, socket |> assign(show_search: false, search: "") |> reload_recipes()}

  def handle_event("toggle_search", _, socket),
    do: {:noreply, assign(socket, show_search: true)}

  def handle_event("toggle_more_filters", _, socket) do
    {:noreply, assign(socket, show_more_filters: !socket.assigns.show_more_filters)}
  end

  # A new recipe starts from a link; writing it in by hand is the way out.
  def handle_event("new_recipe", _, socket), do: {:noreply, adding(socket)}

  # Writing it in by hand. What was typed comes along: a link as the recipe's source, anything
  # else as its title.
  def handle_event("import_link", %{"write" => _} = params, socket) do
    typed = String.trim(params["url"] || "")
    field = if web_link(typed), do: :source_url, else: :title

    {:noreply,
     assign(socket,
       adding: false,
       form: Map.put(blank_form(), field, typed),
       written: false,
       undo: nil,
       selected: nil,
       error: nil,
       ingredient_rows: RecipeForm.rows([])
     )}
  end

  def handle_event("import_link", %{"url" => text}, socket) do
    socket = assign(socket, import_url: text)

    case web_link(String.trim(text)) do
      url when is_binary(url) ->
        {:noreply, start_import(socket, url)}

      nil ->
        {:noreply,
         assign(socket, import_error: gettext("Paste a link that starts with https://."))}
    end
  end

  def handle_event("save_recipe", %{"recipe" => params} = payload, socket) do
    attrs =
      parse_recipe_params(Map.put(params, "ingredients", payload["ingredients"] || %{}))

    case socket.assigns.selected do
      nil ->
        case Recipes.create(socket.assigns.current_scope, attrs) do
          {:ok, recipe} ->
            Recipes.finish(socket.assigns.current_scope, recipe.id)

            {:noreply,
             socket
             |> assign(form: nil, error: nil)
             |> reload_recipes()
             |> push_patch(to: ~p"/recipes?#{[id: recipe.id]}")}

          {:error, changeset} ->
            {:noreply, assign(socket, error: error_message(changeset))}
        end

      recipe ->
        # The method it had, left as it was, isn't a new one for Tore to write steps from.
        attrs =
          if attrs.instructions == method(recipe),
            do: Map.delete(attrs, :instructions),
            else: attrs

        case Recipes.update(socket.assigns.current_scope, recipe, attrs) do
          {:ok, updated} ->
            if updated.instructions != recipe.instructions,
              do:
                Recipes.finish(
                  socket.assigns.current_scope,
                  recipe.id,
                  "Its instructions were changed by hand: write its steps again from them."
                )

            {:noreply, socket |> reload_recipes() |> select(recipe.id)}

          {:error, changeset} ->
            {:noreply, assign(socket, error: error_message(changeset))}
        end
    end
  end

  def handle_event("select_recipe", %{"id" => id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/recipes?#{[id: id]}")}
  end

  def handle_event("edit_recipe", _, socket) do
    recipe = socket.assigns.selected

    rows =
      Enum.map(recipe.recipe_ingredients, fn %{ingredient: ingredient} = ri ->
        icon = Icons.shown(ingredient.icon, ingredient.category)
        RecipeForm.row(ingredient.name, to_string(ri.quantity || ""), ri.unit || "", icon)
      end)

    {:noreply,
     assign(socket,
       form: recipe_to_form(recipe),
       written: false,
       undo: nil,
       ingredient_rows: RecipeForm.rows(rows),
       error: nil,
       show_recipe_menu: false
     )}
  end

  def handle_event("delete_recipe", _, socket) do
    case Recipes.delete(socket.assigns.current_scope, socket.assigns.selected) do
      {:ok, _} ->
        {:noreply, socket |> reload_recipes() |> push_patch(to: ~p"/recipes")}

      {:error, _} ->
        {:noreply, assign(socket, error: gettext("Could not delete recipe"))}
    end
  end

  # Sätt ihop: a dinner from recipes the household has. Sauces and sides come first, since
  # that's what a dinner is usually put together from.
  def handle_event("compose", _, socket) do
    options =
      socket.assigns.current_scope
      |> Recipes.list(without_parts: true, sort: :alphabetical)
      |> Enum.sort_by(&(&1.recipe_type != :component))

    {:noreply,
     assign(socket, adding: false, compose: %{options: options, servings: 4, error: nil})}
  end

  def handle_event("compose_servings", %{"by" => by}, socket) do
    compose = socket.assigns.compose
    servings = (compose.servings + String.to_integer(by)) |> max(1) |> min(24)
    {:noreply, assign(socket, compose: %{compose | servings: servings})}
  end

  def handle_event("put_together", params, socket) do
    scope = socket.assigns.current_scope
    compose = socket.assigns.compose

    attrs = %{
      title: String.trim(params["title"] || ""),
      servings: compose.servings,
      part_ids: Enum.map(params["part_ids"] || [], &String.to_integer/1)
    }

    case Recipes.put_together(scope, attrs) do
      {:ok, meal} ->
        Recipes.finish(scope, meal.id)

        {:noreply,
         socket
         |> assign(compose: nil, recipes: Recipes.list(scope))
         |> push_patch(to: ~p"/recipes?#{[id: meal.id]}")}

      {:error, :too_few_parts} ->
        {:noreply, assign(socket, compose: %{compose | error: gettext("Pick at least two.")})}

      {:error, %Ecto.Changeset{}} ->
        {:noreply, assign(socket, compose: %{compose | error: gettext("Give it a name.")})}

      {:error, _} ->
        {:noreply,
         assign(socket,
           compose: %{compose | error: gettext("Couldn't put it together. Try again.")}
         )}
    end
  end

  def handle_event("close", _, socket) do
    if socket.assigns.selected,
      do: {:noreply, push_patch(socket, to: ~p"/recipes")},
      else: {:noreply, closed(socket)}
  end

  # What's missing for this recipe goes on this week's list.
  def handle_event("add_missing", _params, %{assigns: %{home_added: false}} = socket) do
    %{current_scope: scope, current_user: user, home: home} = socket.assigns
    list_id = Tore.Streams.shop_list(scope, Tore.Streams.monday(Tore.Clock.today()))
    for name <- home.missing, do: Tore.Shop.add_item(scope, list_id, name, nil, nil, user.id)
    {:noreply, assign(socket, home_added: true)}
  end

  def handle_event("add_missing", _params, socket), do: {:noreply, socket}

  # Cook now, when something isn't at home: first the sheet that asks about it.
  def handle_event("before_cooking", _params, socket),
    do: {:noreply, assign(socket, before_cooking: true)}

  def handle_event("close_before_cooking", _params, socket),
    do: {:noreply, assign(socket, before_cooking: false)}

  def handle_event("servings", %{"by" => by}, socket) do
    servings = (socket.assigns.servings + String.to_integer(by)) |> max(1) |> min(24)
    {:noreply, assign(socket, servings: servings)}
  end

  def handle_event("toggle_week", _, socket) do
    week = if socket.assigns.week, do: nil, else: week_days(socket.assigns.current_scope)
    {:noreply, assign(socket, week: week, put: nil)}
  end

  # Puts the recipe on a day for the servings shown; what the day had is kept for Undo.
  # The same day again takes it back off; another day moves it there, and the first day gets
  # back what it had. Undo puts the day back.
  def handle_event("put_on", %{"date" => iso}, socket) do
    date = Date.from_iso8601!(iso)

    case socket.assigns.put do
      %{date: ^date} ->
        {:noreply, undo_put(socket)}

      _other ->
        %{current_scope: scope, selected: recipe, servings: servings} = socket.assigns
        socket = undo_put(socket)
        had = Enum.find(week_days(scope), &(&1.date == date)).recipe
        plan_id = Tore.Streams.plan(scope, Tore.Streams.monday(date))
        key = Tore.Streams.slot_key(date)
        {:ok, state} = Tore.Planning.load_plan(scope, plan_id)
        before = Tore.Planning.slots_before(state, [key])

        {:ok, _} = Tore.Planning.assign_recipe(scope, plan_id, key, recipe.id, servings)

        {:noreply,
         assign(socket,
           week: week_days(scope),
           put: %{date: date, plan_id: plan_id, before: before, instead: had && had.title}
         )}
    end
  end

  def handle_event("undo_put", _, socket), do: {:noreply, undo_put(socket)}

  def handle_event("toggle_recipe_menu", _, socket) do
    {:noreply, assign(socket, show_recipe_menu: !socket.assigns.show_recipe_menu)}
  end

  # The star on a gallery tile.
  def handle_event("toggle_favorite", %{"id" => id}, socket) do
    recipe = Enum.find(socket.assigns.recipes, &(&1.id == String.to_integer(id)))
    :ok = Recipes.set_favorite(socket.assigns.current_scope, recipe.id, !recipe.favorite)
    {:noreply, put_favorite(socket, recipe.id, !recipe.favorite)}
  end

  def handle_event("toggle_favorite", _, socket) do
    recipe = socket.assigns.selected
    :ok = Recipes.set_favorite(socket.assigns.current_scope, recipe.id, !recipe.favorite)

    {:noreply,
     socket |> assign(show_recipe_menu: false) |> put_favorite(recipe.id, !recipe.favorite)}
  end

  # The picture arrives on its own when pi has drawn it (`{:recipe_changed, id}`).
  def handle_event("make_image", _params, socket) do
    Recipes.finish(
      socket.assigns.current_scope,
      socket.assigns.selected.id,
      "Draw its picture again."
    )

    {:noreply,
     socket
     |> assign(show_recipe_menu: false)
     |> put_flash(:info, gettext("Making a picture. It shows up here when it's ready."))}
  end

  # Back to the recipe as it was, or to the book when it was a new one.
  # What was written can be had back from the line, as long as it's up.
  def handle_event("cancel_form", _, %{assigns: %{written: true}} = socket) do
    text =
      if socket.assigns.selected,
        do: gettext("Your changes are thrown away."),
        else: gettext("The recipe you were writing is thrown away.")

    undo = %{text: text, form: socket.assigns.form}
    {:noreply, assign(socket, form: nil, error: nil, undo: undo)}
  end

  def handle_event("cancel_form", _, socket),
    do: {:noreply, assign(socket, form: nil, error: nil)}

  def handle_event("undo", _, %{assigns: %{undo: %{form: form}}} = socket),
    do: {:noreply, assign(socket, form: form, undo: nil)}

  def handle_event("undo", _, socket), do: {:noreply, socket}
  def handle_event("dismiss_undo", _, socket), do: {:noreply, assign(socket, undo: nil)}

  # What's written so far: every field is kept, so nothing is lost when a line comes or goes.
  def handle_event("write", %{"recipe" => written} = params, socket) do
    form =
      Map.new(blank_form(), fn {field, blank} -> {field, written[to_string(field)] || blank} end)

    rows = params |> Map.get("ingredients", %{}) |> written_rows(socket.assigns.ingredient_rows)
    {:noreply, assign(socket, form: form, ingredient_rows: rows, written: true)}
  end

  def handle_event("remove_ingredient_row", %{"index" => idx}, socket) do
    rows = List.delete_at(socket.assigns.ingredient_rows, String.to_integer(idx))
    {:noreply, assign(socket, ingredient_rows: RecipeForm.rows(rows), written: true)}
  end

  # pi changed a recipe, or undo put it back: what's on screen shows it as it is now.
  def handle_info({:recipe_changed, id}, socket) do
    socket = reload_recipes(socket)

    case socket.assigns.selected do
      %{id: ^id} ->
        {:noreply, assign(socket, selected: Recipes.get!(socket.assigns.current_scope, id))}

      _other ->
        {:noreply, socket}
    end
  end

  # A star set here or on another phone.
  def handle_info({:recipe_favorite, id, favorite?}, socket),
    do: {:noreply, put_favorite(socket, id, favorite?)}

  # The recipe pi saved from the link: a toast says so, and it is in the list.
  def handle_info({:recipe_saved, id}, %{assigns: %{importing: true}} = socket) do
    title = Recipes.get!(socket.assigns.current_scope, id).title

    {:noreply,
     socket
     |> assign(importing: false)
     |> put_flash(:info, gettext("Saved %{title}.", title: title))
     |> reload_recipes()}
  end

  def handle_info({:recipe_saved, _id}, socket), do: {:noreply, reload_recipes(socket)}

  # pi answers the link in the person's chat. If it is done without saving a recipe, what it said
  # is why (not a recipe, the site refused), in a toast.
  def handle_info({:pi, _session, event}, socket) do
    if socket.assigns.before_cooking, do: ToreWeb.BeforeCooking.forward(event)
    socket = ToreWeb.PiReply.event(socket, event)

    case {event, socket.assigns} do
      {%{"type" => type}, %{importing: true}} when type in ["agent_settled", "exited"] ->
        why = blank_to_nil(socket.assigns.pi_reply) || gettext("Couldn't import that URL.")
        {:noreply, socket |> assign(importing: false) |> put_flash(:error, why)}

      _other ->
        {:noreply, socket}
    end
  end

  # ── Render ─────────────────────────────────────────────────────────────────

  defp undo_put(%{assigns: %{put: %{} = put}} = socket) do
    :ok = Tore.Planning.restore_slots(socket.assigns.current_scope, put.plan_id, put.before)
    assign(socket, week: week_days(socket.assigns.current_scope), put: nil)
  end

  defp undo_put(socket), do: socket

  defp select(socket, id) do
    recipe = Recipes.get!(socket.assigns.current_scope, id)

    scope = socket.assigns.current_scope
    names = Enum.map(recipe.recipe_ingredients, & &1.ingredient.name)
    home = Tore.Pantry.at_home(scope, names)
    list_id = Tore.Streams.shop_list(scope, Tore.Streams.monday(Tore.Clock.today()))
    listed = Tore.Shop.not_on_list(scope, list_id, home.missing) == []

    assign(socket,
      selected: recipe,
      part_of: Recipes.meals_with(scope, recipe.id),
      servings: recipe.base_servings || 4,
      home: home,
      # Already on the list when there's nothing left to put there.
      home_added: listed,
      home_listed: listed,
      week: nil,
      put: nil,
      opened: id,
      form: nil,
      error: nil,
      show_recipe_menu: false,
      before_cooking: false
    )
  end

  defp adding(socket),
    do: assign(socket, adding: true, import_error: nil, import_url: "", form: nil, selected: nil)

  defp closed(socket) do
    assign(socket,
      undo: nil,
      week: nil,
      put: nil,
      selected: nil,
      form: nil,
      adding: false,
      compose: nil,
      import_error: nil,
      error: nil,
      show_recipe_menu: false,
      before_cooking: false
    )
  end

  def render(assigns) do
    ~H"""
    <Layouts.app
      flash={@flash}
      socket={@socket}
      current_user={@current_user}
    >
      <.page max_width={:xl}>
        <div class="mb-5" inert={@selected != nil}>
          <.place thing={:recipes} title={gettext("Recipes")}>
            <p class="num">{recipe_count_label(of_type(@recipes, @filter_type))}</p>
          </.place>

          <%!-- The toolbar: the two views, then search, filters and New --%>
          <div class="place-bar">
            <.tabs
              items={[
                %{id: "gallery", icon: "ph-squares-four", label: gettext("Gallery")},
                %{id: "list", icon: "ph-list-bullets", label: gettext("List")}
              ]}
              active={to_string(@view)}
              event="set_view"
              param="view"
            />
            <span class="flex-1 lg:hidden"></span>
            <button
              type="button"
              phx-click="toggle_search"
              aria-label={gettext("Search recipes")}
              aria-expanded={to_string(@show_search or @search != "")}
              class="icon-btn press"
            >
              <.icon name="ph-magnifying-glass" class="size-5" />
            </button>
            <button
              type="button"
              phx-click="toggle_more_filters"
              aria-label={gettext("More filters")}
              aria-expanded={to_string(@show_more_filters)}
              class={[
                "icon-btn press",
                @show_more_filters && "bg-[var(--sunken)] text-[color:var(--text)]"
              ]}
            >
              <.icon name="ph-sliders-horizontal" class="size-5" />
            </button>
            <button
              type="button"
              phx-click="new_recipe"
              aria-label={gettext("New recipe")}
              title={gettext("New recipe")}
              data-role="new-recipe"
              class="press ml-1 grid size-11 place-items-center rounded-full bg-[var(--accent)] text-[color:var(--on-accent)] hover:bg-[var(--accent-hover)]"
            >
              <.icon name="ph-plus" class="size-5" />
            </button>
          </div>
        </div>

        <p :if={@error} class="mb-4 text-[color:var(--danger)]" style="font-size: var(--t-meta);">
          {@error}
        </p>

        <%!-- The kinds of recipe, every one of them always here, like the tabs down the side of a
             cookbook. They stay in sight down the page. --%>
        <div
          id="recipe-kinds"
          role="tablist"
          aria-label={gettext("Type")}
          phx-hook=".Kinds"
          data-chosen={@filter_type}
          inert={@selected != nil}
          class="recipe-kinds"
        >
          <button
            :for={type <- [:all | ToreWeb.Look.collections()]}
            type="button"
            role="tab"
            phx-click="filter_type"
            phx-value-type={type}
            aria-selected={to_string(@filter_type == type)}
            data-collection={type}
            class={["press", type != :all && "tag-#{ToreWeb.Look.tint(type)}"]}
          >
            <.thing :if={type == :all} name={:recipes} class="size-9" />
            <.food :if={type != :all} name={kind_picture(type)} class="size-9" />
            <b>{type_label(type)}</b>
            <span class="num">{length(of_type(@recipes, type))}</span>
          </button>
        </div>
        <script :type={Phoenix.LiveView.ColocatedHook} name=".Kinds">
          // Chosen from far down the page, a kind starts at its first recipe.
          export default {
            mounted() { this.chosen = this.el.dataset.chosen },
            updated() {
              if (this.chosen === this.el.dataset.chosen) return
              this.chosen = this.el.dataset.chosen
              const past = this.el.getBoundingClientRect().bottom + 8 -
                document.getElementById("recipe-shelves").getBoundingClientRect().top
              if (past > 16) window.scrollBy({top: -past, behavior: "instant"})
            },
          }
        </script>

        <%!-- What the search and the filters need opens below the kinds, which stay where they are. --%>
        <div
          :if={@show_search or @search != "" or @show_more_filters}
          inert={@selected != nil}
          class="mt-4 space-y-4"
        >
          <%!-- Search, once asked for --%>
          <form :if={@show_search or @search != ""} phx-change="search" class="settle">
            <.field
              id="recipe-search"
              name="query"
              value={@search}
              placeholder={gettext("Search recipes, ingredients, or meals…")}
              aria-label={gettext("Search recipes, ingredients, or meals…")}
              phx-mounted={@show_search && JS.focus()}
            >
              <:leading>
                <.icon name="ph-magnifying-glass" class="size-5 shrink-0 text-[color:var(--muted)]" />
              </:leading>
            </.field>
          </form>

          <%!-- Expanded filters --%>
          <div :if={@show_more_filters} class="reveal space-y-3 pt-1">
            <div class="flex flex-wrap gap-2">
              <button
                :for={tag <- common_tags()}
                phx-click="filter_tag"
                phx-value-tag={tag}
                aria-pressed={to_string(tag in @filter_tags)}
                class="pill pill-sm press"
              >
                {tag_label(tag)}
              </button>
            </div>
            <div class="flex flex-wrap items-center gap-2 text-[0.875rem] text-[color:var(--muted)]">
              <span class="mr-1">{gettext("Time")}</span>
              <button
                :for={t <- @time_filters}
                phx-click="filter_time"
                phx-value-max={t}
                aria-pressed={to_string(@filter_max_min == t)}
                class="pill pill-sm press"
              >
                {if t == :any, do: gettext("Any"), else: gettext("≤ %{n} min", n: t)}
              </button>
              <span class="mr-1 ml-3">{gettext("Sort")}</span>
              <button
                :for={s <- @sorts}
                phx-click="sort"
                phx-value-by={s}
                aria-pressed={to_string(@sort == s)}
                class="pill pill-sm press"
              >
                {sort_label(s)}
              </button>
            </div>
          </div>
        </div>

        <div :if={of_type(@recipes, @filter_type) == []} class="pt-6">
          <p class="t-head">
            {cond do
              !narrowed?(assigns) -> gettext("No recipes here")
              @filter_type == :all -> gettext("No recipes match.")
              true -> gettext("Nothing under %{kind} matches.", kind: type_label(@filter_type))
            end}
          </p>
          <button
            :if={narrowed?(assigns) and @filter_type != :all and @recipes != []}
            type="button"
            phx-click="filter_type"
            phx-value-type="all"
            data-role="look-in-all"
            class="pill press mt-3"
          >
            {ngettext("Show the one in All", "Show the %{count} in All", length(@recipes))}
          </button>
          <p
            :if={!narrowed?(assigns)}
            class="mt-1 text-[color:var(--muted)]"
            style="font-size: var(--t-meta);"
          >
            {gettext("Send Tore a link or a photo of a recipe, or write one yourself.")}
          </p>
        </div>

        <%!-- The library, a shelf for each collection, or the shelf of the one chosen above. --%>
        <div
          id="recipe-shelves"
          class={["plate-shelves", @view == :list && "is-index"]}
          inert={@selected != nil}
        >
          <section
            :for={{type, recipes} <- groups(@recipes, @filter_type)}
            class="wares"
            style={"--n: #{max(length(recipes), 2)}"}
          >
            <h2
              :if={@filter_type == :all}
              data-shelf={type}
              class={["wares-sign", "tag-#{ToreWeb.Look.tint(type)}"]}
            >
              {type_label(type)}
            </h2>

            <%!-- Gallery: the dishes on their plates, the name under each. On a laptop the pointer on
             a plate shows its quick actions, in the order of its page's buttons. --%>
            <ul
              :if={@view == :gallery}
              class="plate-rack"
            >
              <li
                :for={{recipe, i} <- Enum.with_index(recipes)}
                class="reveal"
                style={"--i: #{min(i, 8)}"}
              >
                <.link
                  patch={~p"/recipes?#{[id: recipe.id]}"}
                  data-dish={recipe.id}
                  class="on-rack press-soft group"
                >
                  <.plate
                    dish={recipe}
                    class="w-full transition-transform duration-500 ease-[var(--ease-spring)] group-hover:rotate-6"
                    style={
                      if @selected == nil and @opened == recipe.id,
                        do: "view-transition-name: dish-#{recipe.id}"
                    }
                  />
                  <span class="edge-label">
                    <b class="dish-name">
                      <.icon :if={recipe.favorite} name="ph-star-fill" class="is-star" />
                      {recipe.title}
                    </b>
                    <small :if={recipe_meta(recipe) != ""} class="num">{recipe_meta(recipe)}</small>
                  </span>
                </.link>
                <div
                  data-role="tile-actions"
                  data-for={recipe.id}
                  class="tile-actions absolute inset-x-2 top-2 flex gap-1.5"
                >
                  <.link
                    patch={~p"/recipes?#{[id: recipe.id, then: "cook"]}"}
                    data-action="cook"
                    aria-label={cook_label(recipe)}
                    title={cook_label(recipe)}
                    class="on-photo press"
                  >
                    <.icon name="ph-fire" class="size-4" />
                  </.link>
                  <.link
                    :if={recipe.recipe_type == :meal}
                    patch={~p"/recipes?#{[id: recipe.id, then: "week"]}"}
                    data-action="week"
                    aria-label={gettext("Put on the week")}
                    title={gettext("Put on the week")}
                    class="on-photo press"
                  >
                    <.icon name="ph-calendar-blank" class="size-4" />
                  </.link>
                  <.link
                    navigate={~p"/capture?#{[return_to: "/recipes", recipe: recipe.id]}"}
                    data-action="ask"
                    aria-label={gettext("Ask Tore")}
                    title={gettext("Ask Tore")}
                    class="on-photo press"
                  >
                    <.icon name="ph-chat-circle" class="size-4" />
                  </.link>
                  <button
                    type="button"
                    phx-click="toggle_favorite"
                    phx-value-id={recipe.id}
                    data-action="favorite"
                    aria-pressed={to_string(recipe.favorite)}
                    aria-label={gettext("Favourite")}
                    title={gettext("Favourite")}
                    class="on-photo press ml-auto"
                  >
                    <.icon
                      name={if recipe.favorite, do: "ph-star-fill", else: "ph-star"}
                      class="size-4"
                    />
                  </button>
                </div>
              </li>
            </ul>

            <%!-- List: a small plate each, for scanning and searching --%>
            <ul :if={@view == :list} class="book-index">
              <li :for={recipe <- recipes}>
                <.link
                  patch={~p"/recipes?#{[id: recipe.id]}"}
                  data-dish={recipe.id}
                  class="press-soft"
                >
                  <.plate dish={recipe} class="size-12" />
                  <b>{recipe.title}</b>
                  <.icon :if={recipe.favorite} name="ph-star-fill" class="is-star" />
                  <i></i>
                  <span class="num">{recipe_meta(recipe)}</span>
                </.link>
              </li>
            </ul>
          </section>
        </div>

        <%!-- A recipe is a page over the list, down to the counter on a wide screen. --%>
        <div
          :if={@selected && !@form}
          id="recipe-page"
          phx-hook="Over"
          tabindex="-1"
          data-role="recipe-page"
          class="book-page fixed inset-0 z-[38] overflow-y-auto lg:left-[var(--rail)]"
          phx-window-keydown={!sheet(assigns) && "close"}
          phx-key="Escape"
        >
          {render_detail(assigns)}
        </div>

        <RecipeForm.recipe_form
          :if={@form}
          form={@form}
          rows={@ingredient_rows}
          recipe={@selected}
          tags={tag_options(@selected)}
          type_label={&type_label/1}
          error={@error}
        />

        <.live_component
          :if={@selected && @before_cooking}
          module={ToreWeb.BeforeCooking}
          id="before-cooking"
          scope={@current_scope}
          recipe={@selected}
          missing={@home.missing}
          cook_params={[servings: @servings]}
          on_close="close_before_cooking"
        />

        <.bottom_sheet
          :if={sheet = sheet(assigns)}
          id="recipe-sheet"
          title={if sheet == :compose, do: gettext("Put together"), else: gettext("New recipe")}
          on_close="close"
        >
          <%= case sheet do %>
            <% :link -> %>
              {render_link(assigns)}
            <% :compose -> %>
              {render_compose(assigns)}
          <% end %>
        </.bottom_sheet>
      </.page>
      <.undo_bar :if={@undo} text={@undo.text} on_undo="undo" on_dismiss="dismiss_undo" />
    </Layouts.app>
    """
  end

  # What's open over the page: a link to read, or Sätt ihop.
  defp sheet(%{adding: true}), do: :link
  defp sheet(%{compose: compose}) when compose != nil, do: :compose
  defp sheet(_assigns), do: nil

  defp render_detail(assigns) do
    ~H"""
    <%!-- The book, open: on a laptop the dish and what can be done with it on the left page, what
         goes in and how on the right one; on a phone one page after the other. --%>
    <article class="cookbook">
      <span class="book-ribbon" aria-hidden="true"></span>
      <%!-- Back and ⋯ on the cloth, above the plate --%>
      <div class="book-tools">
        <.link
          patch={~p"/recipes"}
          aria-label={gettext("Back")}
          data-role="recipe-close"
          class="on-cloth-btn press"
        >
          <.icon name="ph-caret-left" class="size-5" />
        </.link>
        <div class="relative" id="recipe-actions">
          <button
            type="button"
            phx-click="toggle_recipe_menu"
            aria-label={gettext("More")}
            aria-expanded={to_string(@show_recipe_menu)}
            class="on-cloth-btn press"
          >
            <.icon name="ph-dots-three" class="size-5" />
          </button>
          <div
            :if={@show_recipe_menu}
            phx-click-away="toggle_recipe_menu"
            class="menu rise-in absolute top-12 right-0 z-10 w-60 origin-top-right"
          >
            <button
              type="button"
              phx-click="toggle_favorite"
              data-role="toggle-favorite"
              class="menu-row"
            >
              <.icon
                name={if @selected.favorite, do: "ph-star-fill", else: "ph-star"}
                class="size-[1.125rem] text-[color:var(--muted)]"
              />
              {if @selected.favorite,
                do: gettext("Remove from favourites"),
                else: gettext("Add to favourites")}
            </button>
            <button
              type="button"
              phx-click="edit_recipe"
              class="menu-row"
            >
              <.icon name="ph-pencil-simple" class="size-[1.125rem] text-[color:var(--muted)]" />
              {gettext("Edit")}
            </button>
            <.link
              navigate={
                ~p"/recipes/#{@selected.id}/cards?#{[servings: @servings, from: "/recipes?id=#{@selected.id}"]}"
              }
              data-role="step-cards"
              class="menu-row"
            >
              <.icon name="ph-list-bullets" class="size-[1.125rem] text-[color:var(--muted)]" />
              {gettext("The steps as cards")}
            </.link>
            <button
              type="button"
              phx-click="make_image"
              class="menu-row"
            >
              <.icon name="ph-image" class="size-[1.125rem] text-[color:var(--muted)]" />
              {gettext("New picture")}
            </button>
            <button
              type="button"
              phx-click="delete_recipe"
              class="menu-row text-[color:var(--danger)]!"
            >
              <.icon name="ph-trash" class="size-[1.125rem]" />
              {gettext("Delete")}
            </button>
          </div>
        </div>
      </div>

      <%!-- The hero: the dish on its plate on the cloth, and its photograph leaning by it when
           there is one. The words follow; on a laptop they stand to the left. --%>
      <section
        data-role="hero"
        class="book-dish"
      >
        <div class="on-cloth recipe-cloth reveal">
          <.plate
            dish={@selected}
            class="w-[min(68vw,17rem)] lg:w-[16rem]"
            style={"view-transition-name: dish-#{@selected.id}"}
          />
          <img
            :if={@selected.image_path}
            src={RecipeImage.path(@selected, 256)}
            alt=""
            class="recipe-photo"
            data-role="recipe-photo"
          />
        </div>

        <div class="mt-6">
          <nav
            aria-label={gettext("Collection")}
            data-role="collection"
            class="reveal t-eyebrow relative z-1 flex items-center gap-1"
            style="--i: 1"
          >
            <.link patch={~p"/recipes"} class="finger hover:text-[color:var(--text)]">
              {gettext("Recipes")}
            </.link>
            <.icon name="ph-caret-right" class="size-3" />
            <.link
              patch={~p"/recipes?#{[type: @selected.recipe_type]}"}
              class="finger hover:text-[color:var(--text)]"
            >
              {type_label(@selected.recipe_type)}
            </.link>
          </nav>
          <h1
            class={["reveal t-hero mt-2", String.length(@selected.title) > 45 && "is-long"]}
            style="--i: 2"
          >
            {@selected.title}
          </h1>

          <dl
            :if={total_minutes(@selected) > 0}
            data-role="times"
            class="reveal num mt-4 flex flex-wrap items-center gap-x-5 gap-y-1"
            style="--i: 3; font-size: 0.9375rem;"
          >
            <.icon name="ph-clock" class="size-5 text-[color:var(--muted)]" />
            <div :if={@selected.prep_time_minutes} class="flex gap-1">
              <dt class="font-semibold">{gettext("Prep:")}</dt>
              <dd>{ToreWeb.Dates.duration(@selected.prep_time_minutes)}</dd>
            </div>
            <div :if={@selected.cook_time_minutes} class="flex gap-1">
              <dt class="font-semibold">{gettext("Cook:")}</dt>
              <dd>{ToreWeb.Dates.duration(@selected.cook_time_minutes)}</dd>
            </div>
            <div class="flex gap-1">
              <dt class="font-semibold">{gettext("Total:")}</dt>
              <dd>{ToreWeb.Dates.duration(total_minutes(@selected))}</dd>
            </div>
          </dl>

          <p
            :if={@selected.description not in [nil, ""]}
            class="reveal mt-4 text-[color:var(--text)] lg:max-w-[52ch]"
            style="--i: 3; font-size: 1rem; line-height: 1.55;"
          >
            {@selected.description}
          </p>

          <%!-- What you can do with it --%>
          <%!-- On a phone the main action is the width of the page, the others a row under it. --%>
          <div
            data-role="actions"
            class="reveal mt-6 grid grid-cols-2 gap-2 lg:flex lg:flex-wrap [&>:first-child]:col-span-2 [&>:nth-child(2):last-child]:col-span-2"
            style="--i: 4"
          >
            <.link
              :if={@home.missing == []}
              navigate={~p"/recipes/#{@selected.id}/cook?#{[servings: @servings]}"}
              data-role="start-cooking"
              class="pill pill-lg pill-lamp press"
            >
              <.icon name="ph-fire-fill" />
              {if @selected.recipe_type == :baking, do: gettext("Bake now"), else: gettext("Cook now")}
            </.link>
            <button
              :if={@home.missing != []}
              type="button"
              phx-click="before_cooking"
              data-role="start-cooking"
              class="pill pill-lg pill-lamp press"
            >
              <.icon name="ph-fire-fill" />
              {if @selected.recipe_type == :baking, do: gettext("Bake now"), else: gettext("Cook now")}
            </button>
            <button
              :if={@selected.recipe_type == :meal}
              type="button"
              phx-click="toggle_week"
              aria-expanded={to_string(@week != nil)}
              data-role="put-on-week"
              class="pill pill-lg press"
            >
              <.icon name="ph-calendar-blank" /> {gettext("Put on the week")}
            </button>
            <.link
              navigate={
                ~p"/capture?#{[return_to: "/recipes?id=#{@selected.id}", recipe: @selected.id]}"
              }
              data-role="ask-tore"
              class="pill pill-lg press"
            >
              <.icon name="ph-chat-circle" /> {gettext("Ask Tore")}
            </.link>
          </div>
          <%!-- Which day: the next seven as they are on the table. The chosen one is tapped again to take it back. --%>
          <div
            :if={@week}
            id="week-days"
            phx-mounted={JS.dispatch("tore:see")}
            class="day-plates"
            data-role="week-days"
          >
            <p class="day-says" data-role={@put && "put-done"} role="status">
              <%= if @put do %>
                <span>
                  {if @put.instead,
                    do:
                      gettext("On %{day}, instead of %{dish}.",
                        day: ToreWeb.Dates.weekday_in_sentence(@put.date),
                        dish: @put.instead
                      ),
                    else: gettext("On %{day}.", day: ToreWeb.Dates.weekday_in_sentence(@put.date))}
                </span>
                <button type="button" phx-click="undo_put" class="word-btn press">
                  {gettext("Undo")}
                </button>
              <% else %>
                <span>{gettext("Which day?")}</span>
              <% end %>
            </p>
            <button
              :for={day <- @week}
              type="button"
              phx-click="put_on"
              phx-value-date={Date.to_iso8601(day.date)}
              disabled={day.recipe && day.recipe.id == @selected.id && !put_on?(@put, day.date)}
              aria-pressed={to_string(put_on?(@put, day.date))}
              aria-label={
                "#{ToreWeb.Dates.long(day.date)}, #{(day.recipe && day.recipe.title) || day.says || gettext("nothing yet")}"
              }
              data-day={Date.to_iso8601(day.date)}
              class="press"
            >
              <.plate :if={day.recipe} dish={day.recipe} />
              <span :if={!day.recipe} class="dish-plate"><b>{day.says || "+"}</b></span>
              <span class="day-tag">{day_tag(day.date)}</span>
            </button>
          </div>
        </div>
      </section>

      <div class="book-text">
        <%!-- The page's properties: quiet rows, a label and its value. Servings is a stepper. --%>
        <dl class="props reveal" style="--i: 5">
          <div>
            <dt><.icon name="ph-users" /> {gettext("Servings")}</dt>
            <dd class="flex items-center gap-1">
              <button
                type="button"
                phx-click="servings"
                phx-value-by="-1"
                disabled={@servings <= 1}
                aria-label={gettext("Fewer servings")}
                class="step-btn press"
              >
                <.icon name="ph-minus" class="size-4" />
              </button>
              <span
                id={"servings-#{@servings}"}
                data-role="servings"
                class="settle num w-8 text-center font-semibold"
              >
                {@servings}
              </span>
              <button
                type="button"
                phx-click="servings"
                phx-value-by="1"
                disabled={@servings >= 24}
                aria-label={gettext("More servings")}
                class="step-btn press"
              >
                <.icon name="ph-plus" class="size-4" />
              </button>
            </dd>
          </div>
          <div :if={source_host(@selected)}>
            <dt><.icon name="ph-link" /> {gettext("Source")}</dt>
            <dd>
              <a
                href={@selected.source_url}
                target="_blank"
                rel="noopener"
                class="word-link"
              >
                {source_host(@selected)}
              </a>
            </dd>
          </div>
          <div :if={@selected.parts != []}>
            <dt><.icon name="ph-squares-four" /> {gettext("Parts")}</dt>
            <dd data-role="parts" class="flex flex-wrap gap-x-3 gap-y-1 py-1.5">
              <.link
                :for={part <- @selected.parts}
                navigate={~p"/recipes?#{[id: part.id]}"}
                class="word-link"
              >
                {part.title}
              </.link>
            </dd>
          </div>
          <div :if={@part_of != []}>
            <dt><.icon name="ph-squares-four" /> {gettext("Part of")}</dt>
            <dd data-role="part-of" class="flex flex-wrap gap-x-3 gap-y-1 py-1.5">
              <.link
                :for={meal <- @part_of}
                navigate={~p"/recipes?#{[id: meal.id]}"}
                class="word-link"
              >
                {meal.title}
              </.link>
            </dd>
          </div>
          <div :if={@selected.recipe_ingredients != []} data-role="at-home">
            <dt>
              <.link
                navigate={~p"/today?at=home"}
                data-role="to-pantry"
                class="press flex items-center gap-2 hover:underline"
              >
                <.icon name="ph-house-simple" /> {gettext("At home")}
              </.link>
            </dt>
            <dd :if={@home.missing == []} class="font-semibold text-[color:var(--done)]">
              {gettext("All of it")}
            </dd>
            <dd :if={@home.missing != []} class="flex flex-wrap items-baseline gap-x-3 gap-y-1">
              <span class="text-[color:var(--muted)]">
                {if @home_listed,
                  do:
                    gettext("The rest is on the list: %{things}",
                      things: Enum.join(@home.missing, ", ")
                    ),
                  else: gettext("Missing: %{things}", things: Enum.join(@home.missing, ", "))}
              </span>
              <button
                :if={!@home_added}
                type="button"
                phx-click="add_missing"
                class="word-btn press"
              >
                {gettext("Put on the list")}
              </button>
              <.link
                :if={@home_added and not @home_listed}
                id="home-added"
                navigate={~p"/today?at=shop"}
                class="settle inline-flex items-center gap-1 font-semibold text-[color:var(--done)]"
              >
                <.icon name="ph-check" class="size-4" /> {gettext("On the list")}
              </.link>
            </dd>
          </div>
          <div :if={@selected.last_used_at}>
            <dt><.icon name="ph-calendar-blank" /> {gettext("Last made")}</dt>
            <dd>{ToreWeb.Dates.day(DateTime.to_date(@selected.last_used_at))}</dd>
          </div>
        </dl>

        <%!-- On a wide screen the ingredients sit beside the method, both in view while cooking --%>
        <div
          data-role="recipe-body"
          class="book-how"
        >
          <%!-- Ingredients for the servings above: the name on the left, the amount on the right --%>
          <section :if={@selected.recipe_ingredients != []} class="reveal" style="--i: 4">
            <h2 class="t-head mb-3">{gettext("Ingredients")}</h2>
            <ul :if={@selected.parts == []} class="book-goods">
              <.ingredient_line
                :for={ri <- @selected.recipe_ingredients}
                ri={ri}
                base={@selected.base_servings}
                servings={@servings}
              />
            </ul>
            <%!-- A meal of parts: each part's own, for the servings chosen --%>
            <div :for={part <- @selected.parts} data-part={part.id} class="mb-6 last:mb-0">
              <h3 class="t-eyebrow mb-1">{part.title}</h3>
              <ul class="book-goods">
                <.ingredient_line
                  :for={ri <- part.recipe_ingredients}
                  ri={ri}
                  base={part.base_servings}
                  servings={@servings}
                />
              </ul>
            </div>
          </section>

          <%!-- A meal of parts before its first cook: each part's method; one order is written then --%>
          <section
            :if={@selected.parts != [] and is_nil(@selected.steps)}
            data-role="part-methods"
          >
            <h2 class="t-head mb-1">{gettext("Method")}</h2>
            <p class="mb-5 text-[color:var(--muted)]" style="font-size: 0.9375rem;">
              {gettext("Tore puts the parts in one order when you start cooking.")}
            </p>
            <div :for={part <- @selected.parts} class="mb-7 last:mb-0">
              <h3 class="t-eyebrow mb-3">{part.title}</h3>
              <ol :if={part_actions(part) != []} class="list-decimal space-y-3 pl-5">
                <li
                  :for={action <- part_actions(part)}
                  class="text-[color:var(--text)]"
                  style="font-size: 1rem; line-height: 1.55;"
                >
                  {action}
                </li>
              </ol>
              <p
                :if={part_actions(part) == [] and part.instructions}
                class="whitespace-pre-line text-[color:var(--text)]"
                style="font-size: 1rem; line-height: 1.55;"
              >
                {part.instructions}
              </p>
            </div>
          </section>

          <%!-- The method: a real sequence, so it is numbered --%>
          <section :if={
            (@selected.steps || @selected.instructions) &&
              !(@selected.parts != [] and is_nil(@selected.steps))
          }>
            <h2 class="t-head mb-4">{gettext("Method")}</h2>
            <%= if (groups = grouped_steps(@selected)) != [] do %>
              <div :for={{phase, steps} <- groups} class="mb-7 last:mb-0">
                <h3 :if={phase} class="t-eyebrow mb-3">{phase}</h3>
                <ol class="book-steps">
                  <li :for={step <- steps}>
                    <span class="num">{step["order"]}</span>
                    <div>
                      <p>{step["action"]}</p>
                      <p :if={step["duration_minutes"]} class="num">
                        {gettext("%{minutes} min", minutes: step["duration_minutes"])}
                      </p>
                    </div>
                  </li>
                </ol>
              </div>
            <% else %>
              <div class="prose prose-sm max-w-none text-[color:var(--text)]">
                {raw(MDEx.to_html!(@selected.instructions || ""))}
              </div>
            <% end %>
          </section>
        </div>
      </div>
    </article>
    """
  end

  attr :ri, :map, required: true
  attr :base, :integer, default: nil
  attr :servings, :integer, required: true

  defp ingredient_line(assigns) do
    ~H"""
    <li>
      <img
        src={~p"/images/food/#{Icons.shown(@ri.ingredient.icon, @ri.ingredient.category) <> ".svg"}"}
        alt=""
      />
      <span>{@ri.ingredient.name}</span>
      <span
        id={"amount-#{@ri.id}-#{@servings}"}
        data-role="amount"
        class="settle num"
      >
        {amount(@ri, @base, @servings)}
      </span>
    </li>
    """
  end

  defp part_actions(part) do
    part
    |> Tore.Recipes.Recipe.decode_steps()
    |> Enum.sort_by(& &1["order"])
    |> Enum.map(& &1["action"])
  end

  defp amount(ri, base, servings) do
    quantity = Recipes.scale_quantity(ri.quantity, base, servings)
    Tore.Shop.amount_label(%{quantity: quantity, unit: ri.unit})
  end

  # The next seven days, each with the dinner it has now.
  defp week_days(scope) do
    today = Tore.Clock.today()
    dates = Enum.map(0..6, &Date.add(today, &1))

    slots =
      dates
      |> Enum.map(&Tore.Streams.monday/1)
      |> Enum.uniq()
      |> Enum.flat_map(fn monday ->
        {:ok, state} = Tore.Planning.load_plan(scope, Tore.Streams.plan(scope, monday))
        Enum.map(state.slots, fn {key, slot} -> {{monday, key}, slot} end)
      end)
      |> Map.new()

    planned =
      for {_, %{recipe_id: id, skipped: false}} when is_integer(id) <- slots, do: id

    recipes = scope |> Recipes.get_many(planned) |> Map.new(&{&1.id, &1})

    for date <- dates do
      slot = slots[{Tore.Streams.monday(date), Tore.Streams.slot_key(date)}]
      recipe_id = slot && !slot.skipped && slot.recipe_id
      %{date: date, recipe: recipes[recipe_id], says: day_says(slot)}
    end
  end

  # What a day without a dinner of its own has, as on the plan.
  defp day_says(nil), do: nil
  defp day_says(%{leftover: leftover}) when leftover not in [nil, false], do: gettext("Leftovers")

  defp day_says(slot) do
    cond do
      State.eating_out?(slot) -> pgettext("dinner", "Out")
      slot.skipped -> pgettext("dinner", "None")
      true -> nil
    end
  end

  defp put_on?(put, date), do: put != nil and put.date == date

  # "Lör", as the plates on the table are marked.
  defp day_tag(date), do: date |> ToreWeb.Dates.weekday() |> String.slice(0, 3)

  defp source_host(%{source_url: url}) when is_binary(url) and url != "" do
    case URI.parse(url) do
      %URI{host: host} when is_binary(host) -> String.replace_prefix(host, "www.", "")
      _ -> nil
    end
  end

  defp source_host(_recipe), do: nil

  defp render_link(assigns) do
    ~H"""
    <div>
      <p class="text-[color:var(--muted)]">
        {gettext("Paste a link to a recipe and Tore reads it in.")}
      </p>

      <form id="import-link" phx-submit="import_link" class="mt-5 space-y-3">
        <.field
          id="import"
          name="url"
          inputmode="url"
          autocomplete="off"
          autocapitalize="off"
          spellcheck="false"
          value={@import_url}
          placeholder="https://"
          aria-label={gettext("Link to the recipe")}
          errors={List.wrap(@import_error)}
          send={gettext("Get recipe")}
          enterkeyhint="go"
          phx-mounted={JS.focus()}
        />

        <%!-- The other ways: the link typed so far comes along as the recipe's source. --%>
        <div class="recipe-ways">
          <button type="submit" name="write" value="true" formnovalidate class="press">
            <RecipeForm.way of={:write} />
            {gettext("Write it yourself")}
          </button>
          <button type="button" phx-click="compose" data-role="compose" class="press">
            <RecipeForm.way of={:compose} />
            {gettext("Put together from other recipes")}
          </button>
        </div>
      </form>
    </div>
    """
  end

  defp render_compose(assigns) do
    ~H"""
    <div>
      <p class="text-[color:var(--muted)]">
        {gettext("Pick the parts of a dinner. It follows them when they change.")}
      </p>

      <form id="compose" phx-submit="put_together" class="mt-5">
        <.field
          id="compose-title"
          name="title"
          autocomplete="off"
          placeholder={gettext("Name, e.g. Entrecote with béarnaise")}
          aria-label={gettext("Name")}
          phx-mounted={JS.focus()}
        />

        <div class="mt-4 flex items-center justify-between">
          <span class="text-[color:var(--muted)]">{gettext("Servings")}</span>
          <span class="flex items-center gap-2">
            <button
              type="button"
              phx-click="compose_servings"
              phx-value-by="-1"
              disabled={@compose.servings <= 1}
              aria-label={gettext("Fewer servings")}
              class="step-btn press"
            >
              <.icon name="ph-minus" class="size-4" />
            </button>
            <span class="num w-8 text-center font-semibold">{@compose.servings}</span>
            <button
              type="button"
              phx-click="compose_servings"
              phx-value-by="1"
              disabled={@compose.servings >= 24}
              aria-label={gettext("More servings")}
              class="step-btn press"
            >
              <.icon name="ph-plus" class="size-4" />
            </button>
          </span>
        </div>

        <ul class="dish-choices part-plates mt-5">
          <li :for={{recipe, i} <- Enum.with_index(@compose.options)} style={"--i: #{min(i, 11)}"}>
            <label class="dish-choice press">
              <input type="checkbox" name="part_ids[]" value={recipe.id} class="sr-only" />
              <.plate dish={recipe} class="" />
              <b>{recipe.title}</b>
              <small>{type_label(recipe.recipe_type)}</small>
            </label>
          </li>
        </ul>

        <p
          :if={@compose.error}
          role="alert"
          class="settle mt-3 text-[color:var(--warn)]"
          style="font-size: var(--t-meta);"
        >
          {@compose.error}
        </p>
        <div class="sticky -bottom-5 -mx-5 mt-4 -mb-5 bg-[var(--surface)] px-5 pt-3 pb-5">
          <.button
            type="submit"
            variant={:primary}
            full
            phx-disable-with={gettext("Putting it together…")}
          >
            {gettext("Put together")}
          </.button>
        </div>
      </form>
    </div>
    """
  end

  # ── Helpers ─────────────────────────────────────────────────────────────────

  # What the filters let through, and of that what's searched for.
  defp reload_recipes(%{assigns: %{current_scope: scope, search: search}} = socket) do
    recipes =
      Recipes.list(scope,
        tags: socket.assigns.filter_tags,
        max_minutes: socket.assigns.filter_max_min,
        sort: socket.assigns.sort
      )

    found = if search != "", do: MapSet.new(Recipes.search(scope, search), & &1.id)
    assign(socket, recipes: Enum.filter(recipes, &(found == nil or &1.id in found)))
  end

  # A gallery tile's quick action, done as its page opens: Cook now (through the sheet before
  # cooking when something's missing, as the page's button does) or the week to put it on.
  defp then_do(%{assigns: %{selected: %{} = recipe}} = socket, "cook") do
    if socket.assigns.home.missing == [],
      do:
        push_navigate(socket,
          to: ~p"/recipes/#{recipe.id}/cook?#{[servings: socket.assigns.servings]}"
        ),
      else: assign(socket, before_cooking: true)
  end

  defp then_do(%{assigns: %{selected: %{recipe_type: :meal}}} = socket, "week"),
    do: assign(socket, week: week_days(socket.assigns.current_scope), put: nil)

  defp then_do(socket, _), do: socket

  defp cook_label(%{recipe_type: :baking}), do: gettext("Bake now")
  defp cook_label(_recipe), do: gettext("Cook now")

  defp put_favorite(socket, id, favorite?) do
    star = fn r -> if r.id == id, do: %{r | favorite: favorite?}, else: r end
    selected = socket.assigns.selected

    assign(socket,
      recipes: Enum.map(socket.assigns.recipes, star),
      selected: selected && star.(selected)
    )
  end

  # pi reads the page and saves it; changes to it are asked in the recipe's own chat (Ask Tore).
  # The sheet closes once pi has the link; the outcome comes as a toast. If pi can't take it, the
  # sheet stays, with why in a toast.
  defp start_import(socket, url) do
    socket
    |> assign(import_error: nil)
    |> ToreWeb.PiReply.ask(
      "From the Recipes screen: save the recipe at #{url}. Read the page itself.",
      gettext("Reading the recipe")
    )
    |> then(&if &1.assigns.pi_working, do: assign(&1, importing: true, adding: false), else: &1)
  end

  defp blank_to_nil(text) when text in [nil, ""], do: nil
  defp blank_to_nil(text), do: text

  # The first http(s) link in what was shared.
  defp shared_link(nil), do: nil

  defp shared_link(text) do
    Enum.find_value(Regex.scan(~r{https?://\S+}, text), fn [candidate] -> web_link(candidate) end)
  end

  # An http(s) link with a host, or nil.
  defp web_link(text) do
    case URI.parse(text) do
      %URI{scheme: scheme, host: host}
      when scheme in ["http", "https"] and host not in [nil, ""] ->
        text

      _ ->
        nil
    end
  end

  defp blank_form do
    %{
      title: "",
      recipe_type: "meal",
      prep_time_minutes: nil,
      cook_time_minutes: nil,
      base_servings: nil,
      tag_names: [],
      tags: "",
      source_url: "",
      instructions: ""
    }
  end

  # The lines as they stand in the form. A name left as it was keeps its picture.
  defp written_rows(lines, before) do
    pictures = Map.new(before, &{&1.name, &1.icon})

    lines
    |> Enum.sort_by(fn {i, _} -> String.to_integer(i) end)
    |> Enum.map(fn {_, line} ->
      RecipeForm.row(line["name"], line["quantity"], line["unit"], pictures[line["name"]])
    end)
    |> RecipeForm.rows()
  end

  # The tags the app knows, and any others the recipe has.
  defp tag_options(recipe) do
    own = if recipe, do: Enum.map(recipe.tags, & &1.name), else: []
    for tag <- Enum.uniq(common_tags() ++ own), do: {tag, tag_label(tag)}
  end

  defp recipe_to_form(recipe) do
    %{
      title: recipe.title,
      recipe_type: to_string(recipe.recipe_type),
      prep_time_minutes: recipe.prep_time_minutes,
      cook_time_minutes: recipe.cook_time_minutes,
      base_servings: recipe.base_servings,
      tag_names: Enum.map(recipe.tags, & &1.name),
      tags: "",
      source_url: recipe.source_url,
      instructions: method(recipe)
    }
  end

  # How it's made, in words: as it was written, or its steps, a line each.
  defp method(%{instructions: written}) when written not in [nil, ""], do: written
  defp method(recipe), do: recipe |> part_actions() |> Enum.join("\n")

  defp parse_recipe_params(params) do
    tag_names =
      (params["tags"] || "")
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    ingredients =
      (params["ingredients"] || %{})
      |> Enum.sort_by(fn {k, _} -> String.to_integer(k) end)
      |> Enum.map(fn {_, ing} ->
        %{
          name: String.trim(ing["name"] || ""),
          quantity: ing["quantity"],
          unit: ing["unit"]
        }
      end)
      |> Enum.reject(fn %{name: name} -> name == "" end)

    %{
      title: params["title"],
      recipe_type: String.to_existing_atom(params["recipe_type"] || "meal"),
      prep_time_minutes: parse_int(params["prep_time_minutes"]),
      cook_time_minutes: parse_int(params["cook_time_minutes"]),
      base_servings: parse_int(params["base_servings"]),
      source_url: params["source_url"],
      instructions: String.replace(params["instructions"] || "", "\r\n", "\n"),
      tags: Enum.uniq((params["tag_names"] || []) ++ tag_names),
      ingredients: ingredients
    }
  end

  defp parse_int(nil), do: nil
  defp parse_int(""), do: nil

  defp parse_int(s) do
    case Integer.parse(s) do
      {n, _} -> n
      :error -> nil
    end
  end

  # Searched or filtered, beyond the kind chosen.
  defp narrowed?(%{search: search, filter_tags: tags, filter_max_min: max}),
    do: search != "" or Enum.any?(tags) or max != :any

  defp parse_type("all"), do: :all
  defp parse_type(t), do: String.to_existing_atom(t)

  defp parse_time("any"), do: :any

  defp parse_time(s) do
    case Integer.parse(s) do
      {n, _} -> n
      :error -> :any
    end
  end

  defp parse_sort(s), do: String.to_existing_atom(s)

  # The steps by their part of the cooking. Until Tore has written them, a method put down line by
  # line is a step a line.
  defp grouped_steps(recipe) do
    case recipe.steps do
      nil ->
        case written_steps(recipe.instructions || "") do
          [_, _ | _] = steps -> [{nil, steps}]
          _ -> []
        end

      json ->
        Jason.decode!(json)
        |> Enum.sort_by(& &1["order"])
        |> Enum.chunk_by(& &1["phase"])
        |> Enum.map(fn steps -> {hd(steps)["phase"], steps} end)
    end
  end

  # None when it's laid out in some other way: with headings, lists or bold.
  defp written_steps(text) do
    lines = text |> String.split("\n") |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))

    if Enum.any?(lines, &(&1 =~ ~r/^([#>|`]|[-*+] )|\*\*|\]\(/)),
      do: [],
      else:
        for(
          {line, i} <- Enum.with_index(lines, 1),
          do: %{"order" => i, "action" => String.replace(line, ~r/^\d+[.)]\s+/, "")}
        )
  end

  # The collections a recipe lives in. Only dinners are planned; the rest are found and started.
  defp type_label(type) do
    case to_string(type) do
      "all" -> gettext("All")
      "meal" -> gettext("Dinner")
      "baking" -> gettext("Baking")
      "component" -> gettext("Sauces & sides")
      "assembly" -> gettext("Assemblies")
    end
  end

  defp of_type(recipes, :all), do: recipes
  defp of_type(recipes, type), do: Enum.filter(recipes, &(&1.recipe_type == type))

  defp kind_picture(:meal), do: "soup"
  defp kind_picture(:baking), do: "croissant"
  defp kind_picture(:component), do: "mayonnaise"
  defp kind_picture(:assembly), do: "tortilla"

  # The recipes by collection, in the collections' order; only the chosen one when one is.
  defp groups(recipes, filter) do
    by_type = Enum.group_by(recipes, & &1.recipe_type)

    for type <- ToreWeb.Look.collections(),
        filter in [:all, type],
        Map.has_key?(by_type, type),
        do: {type, by_type[type]}
  end

  defp recipes_view(%{preferences: %{"recipes_view" => "list"}}), do: :list
  defp recipes_view(_user), do: :gallery

  # "35 min, vegetarian, quick": time first, then up to two tags.
  defp recipe_meta(recipe) do
    time =
      if total_minutes(recipe) > 0, do: [ToreWeb.Dates.duration(total_minutes(recipe))], else: []

    Enum.join(time ++ (recipe.tags |> Enum.take(2) |> Enum.map(& &1.name)), ", ")
  end

  defp total_minutes(recipe),
    do: (recipe.prep_time_minutes || 0) + (recipe.cook_time_minutes || 0)

  defp error_message(changeset) do
    changeset.errors
    |> Enum.map(fn {field, {msg, _}} -> "#{field}: #{msg}" end)
    |> Enum.join(", ")
  end

  defp sort_label(:recently_added), do: gettext("Recent")
  defp sort_label(:last_used), do: gettext("Last used")
  defp sort_label(:alphabetical), do: gettext("A–Z")

  defp recipe_count_label([]), do: nil
  defp recipe_count_label([_]), do: gettext("1 recipe")
  defp recipe_count_label(list), do: gettext("%{n} recipes", n: length(list))

  defp common_tags, do: ["quick", "batch", "base-recipe", "vegetarian", "swedish", "asian"]

  defp tag_label("quick"), do: gettext("Quick")
  defp tag_label("batch"), do: gettext("Batch")
  defp tag_label("base-recipe"), do: gettext("Base recipe")
  defp tag_label("vegetarian"), do: gettext("Vegetarian")
  defp tag_label("swedish"), do: gettext("Swedish")
  defp tag_label("asian"), do: gettext("Asian")
  defp tag_label(tag), do: String.capitalize(tag)
end
