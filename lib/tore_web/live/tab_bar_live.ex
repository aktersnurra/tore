defmodule ToreWeb.TabBarLive do
  @moduledoc """
  The bar at the foot of every screen: the table on the left (`ToreWeb.KitchenLive`), a line to
  Tore in the middle, the kitchen drawer on the right. At the table the line is a field and the
  answer comes on the table; on the other pages it opens the chat (`ToreWeb.CaptureLive`) over the
  page.

  The drawer holds the rest of the app as things (`ToreWeb.Things`): Plan, Shop, what's at home,
  Recipes, the weekly budget, offers, the chats and Settings. It opens and closes in the browser.

  On a wide screen (1024 px and up) a sidebar stays open instead: the same places, then this week,
  starred recipes and the collections. Its sections are read on every navigation, and only when
  the screen is wide.

  It is a sticky LiveView in `Layouts.tab_bar`, so it survives live navigation. It isn't routed, so
  it can't see the page's URL: a hook reports `location.pathname` after every navigation, which
  marks the current place and tells the chat where to go back to. It also says whether the screen
  is wide.
  """

  use ToreWeb, :live_view

  @impl true
  def mount(_params, %{"user_id" => user_id}, socket) do
    scope =
      case Tore.Accounts.get_session(user_id) do
        {user, scope} ->
          Gettext.put_locale(ToreWeb.Gettext, user.locale)
          scope

        nil ->
          nil
      end

    if scope && connected?(socket), do: :ok = Tore.Household.subscribe(scope)

    {:ok, assign(socket, path: "/", return_to: "/", scope: scope, side: nil), layout: false}
  end

  # The household renamed, here or by another member: the sidebar says so at once.
  @impl true
  def handle_info({:household_renamed, name}, socket) do
    {:noreply, update(socket, :side, &(&1 && %{&1 | household: name}))}
  end

  # Every navigation reports where it landed. On a wide
  # screen the sidebar's sections are read again, so they show what just changed.
  @impl true
  def handle_event("here", %{"path" => path} = here, socket) when is_binary(path) do
    side =
      case {here["wide"], socket.assigns.scope} do
        {true, %Tore.Scope{} = scope} -> menu(scope, Tore.Clock.today())
        _narrow -> nil
      end

    {:noreply, assign(socket, path: path, return_to: path <> (here["search"] || ""), side: side)}
  end

  defp menu(scope, today) do
    {:ok, plan} =
      Tore.Planning.load_plan(scope, Tore.Streams.plan(scope, Tore.Streams.monday(today)))

    recipes = Tore.Recipes.list(scope)
    by_id = Map.new(recipes, &{&1.id, &1})
    counts = Enum.frequencies_by(recipes, & &1.recipe_type)
    sunday = Date.add(Tore.Streams.monday(today), 6)

    %{
      household: Tore.Household.get!(scope).name,
      week:
        for date <- Date.range(today, sunday) do
          slot = Map.get(plan.slots, Tore.Streams.slot_key(date))
          recipe = slot && !slot[:skipped] && slot[:recipe_id] && by_id[slot.recipe_id]

          %{
            date: date,
            today?: date == today,
            recipe: recipe || nil,
            out?: Tore.Planning.State.eating_out?(slot)
          }
        end,
      favorites: Tore.Recipes.list_favorites(scope),
      collections: for(type <- ToreWeb.Look.collections(), do: {type, Map.get(counts, type, 0)})
    }
  end

  defp collection_label(:meal), do: gettext("Dinner")
  defp collection_label(:baking), do: gettext("Baking")
  defp collection_label(:component), do: gettext("Sauces & sides")
  defp collection_label(:assembly), do: gettext("Assemblies")

  defp day_line(%{recipe: %{title: title}}), do: title
  defp day_line(%{out?: true}), do: gettext("Eating out")
  defp day_line(%{today?: true}), do: gettext("Tonight is open")
  defp day_line(%{date: date}), do: gettext("%{day} is open", day: ToreWeb.Dates.weekday(date))

  defp day_mark(%{today?: true}), do: gettext("tonight")

  defp day_mark(%{date: date}),
    do: date |> ToreWeb.Dates.weekday() |> String.slice(0, 3) |> String.downcase()

  defp day_href(%{recipe: %{id: id}}), do: ~p"/recipes?#{[id: id]}"
  defp day_href(%{today?: true}), do: ~p"/today"
  defp day_href(_day), do: ~p"/plan"

  # Everything but the table, in the order you'd reach for it.
  defp places(return_to) do
    [
      {:plan, ~p"/plan", gettext("Plan")},
      {:shop, ~p"/shop", gettext("Shop")},
      {:home, ~p"/pantry", gettext("At home")},
      {:recipes, ~p"/recipes", gettext("Recipes")},
      {:deals, ~p"/deals", gettext("Offers")},
      {:budget, ~p"/budget", gettext("Weekly budget")},
      {:chats, ~p"/capture?#{[return_to: return_to]}", gettext("Chats")},
      {:settings, ~p"/settings", gettext("Settings")}
    ]
  end

  # Prep belongs to the week's plan, and a recipe's pages to Recipes.
  defp current?(:table, path), do: kitchen?(path)
  defp current?(:plan, path), do: path in ["/plan", "/prep"]
  defp current?(:home, path), do: path == "/pantry"
  defp current?(:chats, path), do: path == "/capture"
  defp current?(place, path), do: String.starts_with?(path, "/#{place}") and not kitchen?(path)

  defp kitchen?(path), do: path == "/today" or String.ends_with?(path, "/cook")

  defp open_drawer,
    do:
      JS.set_attribute({"data-open", ""}, to: "#drawer")
      |> JS.set_attribute({"aria-expanded", "true"}, to: "#open-drawer")
      |> JS.focus_first(to: "#drawer nav")

  defp close_drawer(js \\ %JS{}),
    do:
      js
      |> JS.remove_attribute("data-open", to: "#drawer")
      |> JS.set_attribute({"aria-expanded", "false"}, to: "#open-drawer")

  @impl true
  def render(assigns) do
    assigns = assign(assigns, at_table: kitchen?(assigns.path), places: places(assigns.return_to))

    ~H"""
    <nav
      id="tab-bar"
      phx-hook=".Here"
      data-role="tab-bar"
      data-at-table={@at_table}
      aria-label={gettext("Tabs")}
      class="kitchen-bar"
    >
      <.link
        navigate={~p"/today"}
        aria-current={@at_table && "page"}
        data-role="tab-table"
        class="bar-thing press"
      >
        <.thing name={:table} class="size-10" />
        <span class="tab-label">{gettext("The table")}</span>
      </.link>
      <%!-- At the table you say it here; elsewhere the chat opens over the page. --%>
      <form :if={@at_table} id="tell" data-role="tell" class="bar-tell">
        <input
          name="text"
          placeholder={gettext("Tell Tore")}
          aria-label={gettext("Tell Tore")}
          autocomplete="off"
          enterkeyhint="send"
        />
        <button type="submit" aria-label={gettext("Send")} class="press">
          <.icon name="ph-paper-plane-right-fill" class="size-5" />
        </button>
      </form>
      <.link
        :if={!@at_table}
        navigate={~p"/capture?#{[return_to: @return_to]}"}
        data-role="tab-tore"
        class="bar-tell press press-soft"
      >
        {gettext("Tell Tore")}
      </.link>
      <button
        type="button"
        id="open-drawer"
        phx-click={open_drawer()}
        aria-controls="drawer"
        aria-expanded="false"
        data-role="open-menu"
        class="bar-thing press"
      >
        <.thing name={:drawer} class="size-10" />
        <span class="tab-label">{gettext("The drawer")}</span>
      </button>
    </nav>

    <div id="drawer" class="kitchen-drawer" phx-window-keydown={close_drawer()} phx-key="Escape">
      <div class="drawer-scrim" phx-click={close_drawer()} aria-hidden="true"></div>
      <nav aria-label={gettext("Menu")} data-role="menu">
        <button
          type="button"
          class="drawer-front press-soft"
          phx-click={close_drawer()}
          aria-label={gettext("Close")}
        >
          <span></span>
        </button>
        <.link
          :for={{name, href, label} <- @places}
          navigate={href}
          phx-click={close_drawer()}
          aria-current={current?(name, @path) && "page"}
          data-role={"menu-#{name}"}
          class="press"
        >
          <.thing name={name} class="size-16" />
          <span>{label}</span>
        </.link>
      </nav>
    </div>
    <.sidebar side={@side} path={@path} places={@places} />
    <script :type={Phoenix.LiveView.ColocatedHook} name=".Here">
      export default {
        mounted() {
          // The same width as Tailwind's lg, where the sidebar shows.
          this.wide = window.matchMedia("(min-width: 1024px)")
          this.report = () => {
            this.pushEvent("here", {
              path: window.location.pathname,
              search: window.location.search,
              wide: this.wide.matches
            })
            // The phone's own bar takes the colour of the page's wall.
            const wall = document.querySelector("[data-wall]")
            const colour = wall && getComputedStyle(wall).getPropertyValue("--wall").trim()
            document.querySelectorAll("meta[name=theme-color]").forEach(m => {
              m.dataset.own ||= m.content
              m.content = colour || m.dataset.own
            })
          }
          this.report()
          window.addEventListener("phx:page-loading-stop", this.report)
          this.wide.addEventListener("change", this.report)
          // Said at the table: the kitchen passes it on, and shows the answer.
          this.el.addEventListener("submit", e => {
            e.preventDefault()
            const input = e.target.elements.text
            const text = input.value.trim()
            if (!text) return
            input.value = ""
            input.blur()
            window.dispatchEvent(new CustomEvent("tore:tell", {detail: {text}}))
          })
        },
        destroyed() {
          window.removeEventListener("phx:page-loading-stop", this.report)
          this.wide.removeEventListener("change", this.report)
        }
      }
    </script>
    """
  end

  attr :side, :map, default: nil
  attr :path, :string, required: true
  attr :places, :list, required: true

  # The sidebar on a wide screen. The places are there from the first paint; the sections come once
  # the hook has said the screen is wide.
  defp sidebar(assigns) do
    ~H"""
    <aside
      id="sidebar"
      data-role="sidebar"
      aria-label={gettext("Menu")}
      class="fixed inset-y-0 left-0 z-30 hidden w-[248px] flex-col bg-[var(--surface)] shadow-[1px_0_0_var(--border)] lg:flex"
    >
      <div class="flex-1 overflow-y-auto px-3 pt-3 pb-6">
        <p class="t-head flex h-11 items-center truncate px-2" data-role="side-household">
          {@side && @side.household}
        </p>
        <.link
          :for={{name, href, label} <- [{:table, ~p"/today", gettext("The table")} | @places]}
          navigate={href}
          aria-current={current?(name, @path) && "page"}
          data-role="side-tab"
          class={["menu-row menu-place row-hover", current?(name, @path) && "is-current"]}
        >
          <.thing name={name} class="size-7 shrink-0" />
          {label}
        </.link>
        <div :if={@side} data-role="menu-sections">
          <.sections menu={@side} />
        </div>
      </div>
    </aside>
    """
  end

  attr :menu, :map, required: true

  # This week, starred recipes and the collections.
  defp sections(assigns) do
    ~H"""
    <p class="menu-sec">{gettext("This week")}</p>
    <.link
      :for={day <- @menu.week}
      navigate={day_href(day)}
      data-role="menu-day"
      class="menu-row row-hover"
    >
      <span
        class="mx-1.5 size-2.5 shrink-0 rounded-[3px]"
        style={"background: var(#{cond do
          day.today? and day.recipe != nil -> "--tag-red-ink"
          day.recipe != nil -> "--tag-blue-ink"
          true -> "--subtle"
        end})"}
      >
      </span>
      <span class={["truncate", !day.recipe && "text-[color:var(--muted)]"]}>
        {day_line(day)}
      </span>
      <span class="menu-count">{day_mark(day)}</span>
    </.link>

    <%= if @menu.favorites != [] do %>
      <p class="menu-sec">{gettext("Favourites")}</p>
      <.link
        :for={recipe <- @menu.favorites}
        navigate={~p"/recipes?#{[id: recipe.id]}"}
        data-role="menu-favorite"
        class="menu-row row-hover"
      >
        <span class={[
          "size-5 shrink-0",
          ToreWeb.Look.icon(recipe),
          "ink-#{ToreWeb.Look.tint(recipe.recipe_type)}"
        ]}>
        </span>
        <span class="truncate">{recipe.title}</span>
      </.link>
    <% end %>

    <p class="menu-sec">{gettext("Collections")}</p>
    <.link
      :for={{type, count} <- @menu.collections}
      navigate={~p"/recipes?#{[type: type]}"}
      data-role="menu-collection"
      class="menu-row row-hover"
    >
      <span class={[
        "size-5 shrink-0",
        ToreWeb.Look.collection_icon(type),
        "ink-#{ToreWeb.Look.tint(type)}"
      ]}>
      </span>
      <span class="truncate">{collection_label(type)}</span>
      <span class="menu-count num">{count}</span>
    </.link>
    """
  end
end
