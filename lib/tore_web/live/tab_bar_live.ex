defmodule ToreWeb.TabBarLive do
  @moduledoc """
  The way round the app: the table (`ToreWeb.KitchenLive`), a line to Tore, and the rest as things
  (`ToreWeb.Things`): Plan, Shop, what's at home, Recipes, offers, the weekly budget, the chats and
  Settings. On a phone it's the counter at the foot of the screen, with the things in a drawer on the
  right, which opens and closes in the browser. On a desk the things stand on a shelf along the left
  wall and Tore has a bit of counter below it (`kitchen.css`, `--rail`). At the table the line is
  a field and the answer comes on the table; on the other pages it opens the chat
  (`ToreWeb.CaptureLive`) over the page.

  Shop and what's at home are rooms in the kitchen (`/today?at=shop`): from the table you walk there
  without a page being fetched (`data-at`, `assets/js/kitchen_hook.js`).

  Tore stands behind that line (`ToreWeb.Things.tore/1`): up at the table, looking over the edge of the
  counter everywhere else. He listens while you write, thinks while pi works and nods at the answer
  (`tore:mood`), and late at night he's asleep until you touch him.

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

    {:ok, assign(socket, path: "/", at: nil, return_to: "/"), layout: false}
  end

  @impl true
  def handle_event("here", %{"path" => path} = here, socket) when is_binary(path) do
    search = here["search"] || ""
    at = search |> String.trim_leading("?") |> URI.decode_query() |> Map.get("at")
    {:noreply, assign(socket, path: path, at: at, return_to: path <> search)}
  end

  # Everything but the table, in the order you'd reach for it.
  defp places(return_to) do
    [
      {:plan, ~p"/plan", gettext("Plan")},
      {:shop, ~p"/today?at=shop", gettext("Shop")},
      {:home, ~p"/today?at=home", gettext("At home")},
      {:recipes, ~p"/recipes", gettext("Recipes")},
      {:deals, ~p"/deals", gettext("Offers")},
      {:budget, ~p"/budget", gettext("Weekly budget")},
      {:chats, ~p"/capture?#{[return_to: return_to]}", gettext("Chats")},
      {:settings, ~p"/settings", gettext("Settings")}
    ]
  end

  # Prep belongs to the week's plan, and a recipe's pages to Recipes. A room in the kitchen is the
  # place its list is.
  defp current?(place, "/today", at) when at in ["shop", "home"], do: place == String.to_atom(at)
  defp current?(:table, path, _at), do: kitchen?(path)
  defp current?(:plan, path, _at), do: path in ["/plan", "/prep"]
  defp current?(:home, path, _at), do: path == "/pantry"
  defp current?(:chats, path, _at), do: path == "/capture"

  defp current?(place, path, _at),
    do: String.starts_with?(path, "/#{place}") and not kitchen?(path)

  # The kitchen's own rooms, for the kitchen to walk to when it's the page on screen.
  defp room(:table), do: ""
  defp room(place) when place in [:shop, :home], do: to_string(place)
  defp room(_place), do: nil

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
      phx-mounted={JS.ignore_attributes(["data-ducks"])}
      data-role="tab-bar"
      data-at-table={@at_table}
      aria-label={gettext("Tabs")}
      class="kitchen-bar"
    >
      <.link
        navigate={~p"/today"}
        aria-current={current?(:table, @path, @at) && "page"}
        data-at={room(:table)}
        data-role="tab-table"
        class="bar-thing press"
      >
        <.thing name={:table} />
        <span class="tab-label">{gettext("The table")}</span>
      </.link>
      <.standing :for={place <- Enum.take(@places, 4)} place={place} path={@path} at={@at} />
      <%!-- At the table you say it here; elsewhere the chat opens over the page. --%>
      <div class="bar-line">
        <div id="tore" phx-update="ignore" class="tore" aria-hidden="true"><.tore /></div>
        <form :if={@at_table} id="tell" data-role="tell" class="bar-tell">
          <input
            name="text"
            placeholder={gettext("Tell Tore")}
            aria-label={gettext("Tell Tore")}
            autocomplete="off"
            enterkeyhint="send"
          />
          <button type="submit" aria-label={gettext("Send")} class="press">
            <.icon name="ph-arrow-up" class="size-5" />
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
        <.tore_hands />
      </div>
      <.standing :for={place <- Enum.drop(@places, 4)} place={place} path={@path} at={@at} />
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
          aria-current={current?(name, @path, @at) && "page"}
          data-at={room(name)}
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
            const wall = getComputedStyle(document.body).getPropertyValue("--wall").trim()
            document.querySelector("meta[name=theme-color]").content = wall
          }
          this.report()
          this.up = () => this.el.removeAttribute("data-ducks")
          window.addEventListener("phx:page-loading-stop", this.up)
          window.addEventListener("phx:page-loading-stop", this.report)
          window.addEventListener("tore:here", this.report)
          const tore = this.el.querySelector("#tore")
          const line = () => this.el.querySelector("#tell input")
          // Late at night he has nodded off, until there's something to hear.
          const rest = () => [23, 0, 1, 2, 3, 4].includes(new Date().getHours()) ? "asleep" : ""
          this.mood = e => {
            clearTimeout(this.resting)
            tore.dataset.mood = e.detail || rest()
            if (e.detail === "say" || e.detail === "oops")
              this.resting = setTimeout(() => { tore.dataset.mood = "" }, 4000)
          }
          this.mood({})
          window.addEventListener("tore:mood", this.mood)
          this.el.addEventListener("focusin", e => {
            if (e.target === line() && tore.dataset.mood !== "think") tore.dataset.mood = "listen"
          })
          this.el.addEventListener("focusout", e => {
            if (tore.dataset.mood === "listen") tore.dataset.mood = ""
          })
          // His eyes follow what you write.
          this.el.addEventListener("input", e =>
            tore.style.setProperty("--look", Math.min(e.target.value.length, 24) / 24))
          tore.addEventListener("click", () => line()?.focus())
          // Over a page he ducks behind the counter while you scroll down it, so he's never in the way of what you
          // read, and looks up again when you turn back or get to its end.
          let page = null, last = 0
          this.duck = ({target}) => {
            const over = target === document ? document.documentElement : target
            if (over !== page) [page, last] = [over, 0]
            const at = over.scrollTop, end = at + over.clientHeight >= over.scrollHeight - 8
            if (at < 40 || end || at < last - 4) this.el.removeAttribute("data-ducks")
            else if (at > last + 4) this.el.setAttribute("data-ducks", "")
            else return
            last = at
          }
          document.addEventListener("scroll", this.duck, {capture: true, passive: true})
          // Said at the table: the kitchen passes it on, and shows the answer.
          this.el.addEventListener("submit", e => {
            e.preventDefault()
            const input = e.target.elements.text
            const text = input.value.trim()
            if (!text) return
            input.value = ""
            tore.style.setProperty("--look", 0)
            input.blur()
            window.dispatchEvent(new CustomEvent("tore:tell", {detail: {text}}))
          })
          // He wasn't in: what you wrote is still there.
          this.unsaid = e => { if (line() && !line().value) line().value = e.detail }
          window.addEventListener("tore:unsaid", this.unsaid)
        },
        destroyed() {
          window.removeEventListener("phx:page-loading-stop", this.up)
          window.removeEventListener("phx:page-loading-stop", this.report)
          window.removeEventListener("tore:here", this.report)
          window.removeEventListener("tore:mood", this.mood)
          window.removeEventListener("tore:unsaid", this.unsaid)
          document.removeEventListener("scroll", this.duck, {capture: true})
        }
      }
    </script>
    """
  end

  attr :place, :any, required: true
  attr :path, :string, required: true
  attr :at, :string, required: true

  # A place's thing standing on the counter, where there's room for it.
  defp standing(%{place: {name, href, label}} = assigns) do
    assigns = assign(assigns, name: name, href: href, label: label)

    ~H"""
    <.link
      navigate={@href}
      aria-current={current?(@name, @path, @at) && "page"}
      data-at={room(@name)}
      data-role={"stands-#{@name}"}
      class="bar-thing only-wide press"
    >
      <.thing name={@name} />
      <span class="tab-label">{@label}</span>
    </.link>
    """
  end
end
