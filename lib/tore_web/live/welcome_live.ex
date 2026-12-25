defmodule ToreWeb.WelcomeLive do
  @moduledoc """
  Where a new household picks its language, once. Every other page sends its members here until it has
  one (`ToreWeb.Live.Auth`, `:require_language`).
  """
  use ToreWeb, :live_view

  alias Tore.Household

  def mount(_params, _session, socket) do
    if Household.locale(socket.assigns.current_scope) do
      {:ok, push_navigate(socket, to: ~p"/")}
    else
      {:ok, assign(socket, locales: ~w(sv en))}
    end
  end

  def handle_event("pick", %{"locale" => locale}, socket) do
    # Picked now, or by another member a moment ago: either way the household has a language.
    _ = Household.set_locale(socket.assigns.current_scope, locale)
    {:noreply, push_navigate(socket, to: ~p"/")}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <%!-- Tore at the counter, asking (as in the chat) --%>
      <div class="chat-room place-chats is-welcome">
        <div class="chat-air">
          <div class="chat-said">
            <div class="says is-big">
              <h1 class="t-title">{gettext("Welcome to Tore")}</h1>
              <p>
                {gettext(
                  "Pick the language your household keeps its recipes, lists and receipts in. It can't be changed later."
                )}
              </p>
            </div>
          </div>
        </div>
        <div class="chat-tore" aria-hidden="true">
          <div class="tore"><.tore /></div>
          <.tore_hands />
        </div>
        <div class="composer-foot">
          <button
            :for={locale <- @locales}
            type="button"
            phx-click="pick"
            phx-value-locale={locale}
            class="pill pill-lg press"
          >
            {Household.locale_label(locale)}
          </button>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
