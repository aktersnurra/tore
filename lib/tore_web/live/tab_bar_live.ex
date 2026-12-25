defmodule ToreWeb.TabBarLive do
  @moduledoc """
  The counter at the foot of every screen: the table (`ToreWeb.KitchenLive`), a line to Tore, and
  the rest of the app as things (`ToreWeb.Things`): Plan, Shop, what's at home, Recipes, offers, the
  weekly budget, the chats and Settings. On a wide screen they all stand on the counter; on a phone
  they lie in a drawer on the right, which opens and closes in the browser. At the table the line is
  a field and the answer comes on the table; on the other pages it opens the chat
  (`ToreWeb.CaptureLive`) over the page.

  Going to a place is a walk there with its thing in hand (`assets/js/walk.js`).

  It is a sticky LiveView in `Layouts.tab_bar`, so it survives live navigation. It isn't routed, so
  it can't see the page's URL: a hook reports `location.pathname` after every navigation, which
  marks the current place and tells the chat where to go back to.
  """

  use ToreWeb, :live_view

  @impl true
  def mount(_params, %{"user_id" => user_id}, socket) do
    with {user, _scope} <- Tore.Accounts.get_session(user_id),
         do: Gettext.put_locale(ToreWeb.Gettext, user.locale)

    {:ok, assign(socket, path: "/", return_to: "/"), layout: false}
  end

  @impl true
  def handle_event("here", %{"path" => path} = here, socket) when is_binary(path),
    do: {:noreply, assign(socket, path: path, return_to: path <> (here["search"] || ""))}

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
        <.thing name={:table} />
        <span class="tab-label">{gettext("The table")}</span>
      </.link>
      <.standing :for={place <- Enum.take(@places, 4)} place={place} path={@path} />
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
      <.standing :for={place <- Enum.drop(@places, 4)} place={place} path={@path} />
      <button
        type="button"
        id="open-drawer"
        phx-click={open_drawer()}
        aria-controls="drawer"
        aria-expanded="false"
        data-role="open-menu"
        class="bar-thing only-phone press"
      >
        <.thing name={:drawer} />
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
          aria-current={current?(name, @path) && "page"}
          data-role={"menu-#{name}"}
          class="press"
        >
          <.thing name={name} class="size-16" />
          <span>{label}</span>
        </.link>
      </nav>
    </div>
    <script :type={Phoenix.LiveView.ColocatedHook} name=".Here">
      export default {
        mounted() {
          this.report = () => {
            this.pushEvent("here", {path: window.location.pathname, search: window.location.search})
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
        }
      }
    </script>
    """
  end

  attr :place, :any, required: true
  attr :path, :string, required: true

  # A place's thing standing on the counter, where there's room for it.
  defp standing(%{place: {name, href, label}} = assigns) do
    assigns = assign(assigns, name: name, href: href, label: label)

    ~H"""
    <.link
      navigate={@href}
      aria-current={current?(@name, @path) && "page"}
      data-role={"stands-#{@name}"}
      class="bar-thing only-wide press"
    >
      <.thing name={@name} />
      <span class="tab-label">{@label}</span>
    </.link>
    """
  end
end
