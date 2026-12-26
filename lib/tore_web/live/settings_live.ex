defmodule ToreWeb.SettingsLive do
  @moduledoc """
  Settings are what hangs by the front door (`ToreWeb.Hall`), each thing showing what it's set to.
  One opens on a page of its own (`/settings/<section>`), patched in so going back is instant. The
  light (by the sun, always day, always evening) is the device's, kept in the browser.
  """
  use ToreWeb, :live_view

  alias Tore.Household.Memory
  alias Tore.{Accounts, Costs, Household, Members}
  alias ToreWeb.{Hall, UserSession}

  def mount(_params, _session, socket) do
    scope = socket.assigns.current_scope

    ai = %{
      this_month: Costs.llm_spend_this_month(scope),
      last_30_days: Costs.llm_spend_last_30_days(scope),
      total: Costs.llm_spend_total(scope),
      by_feature: Costs.llm_calls_this_month_by_feature(scope)
    }

    {:ok,
     socket
     |> assign_members()
     |> assign_ai_sponsor()
     |> assign_ai_limit()
     |> assign(
       member_username: "",
       member_form_generation: 0,
       name_saved?: false,
       member_added: nil,
       removing: nil,
       member_error: nil,
       households: Members.list_households(socket.assigns.current_user),
       ai: ai,
       memory: Memory.stores(socket.assigns.current_scope),
       household: Household.get!(socket.assigns.current_scope),
       prefs: Household.get_preferences(scope)
     )}
  end

  @sections ~w(name members food memory ai households)

  def handle_params(params, _uri, socket) do
    section = if params["section"] in @sections, do: params["section"]

    # A page opened again starts as it is, not with the last save's flash or note.
    {:noreply,
     assign(socket,
       section: section,
       name_saved?: false,
       member_added: nil,
       member_error: nil
     )}
  end

  @dietary_restrictions ~w(vegetarian vegan gluten_free lactose_free low_carb high_protein nut_free)
  @allergies ~w(nuts shellfish gluten lactose eggs)

  def handle_event("toggle_restriction", %{"item" => value}, socket),
    do: toggle_preference(socket, :dietary_restrictions, value)

  def handle_event("toggle_allergy", %{"item" => value}, socket),
    do: toggle_preference(socket, :allergies, value)

  def handle_event("add_member", %{"username" => username}, socket) do
    case Members.add(socket.assigns.current_scope, username) do
      {:ok, result} ->
        # The new row flashes green; it already says whether they've joined or join later.
        added =
          case result do
            {:pending, username} ->
              {:pending, username}

            {:moved, user} ->
              # Their empty household is gone, so their open pages move here.
              UserSession.disconnect(user.id)
              {:user, user.id}

            {:added, user} ->
              {:user, user.id}
          end

        {:noreply,
         socket
         |> assign_members()
         |> assign(member_username: "", member_added: added, member_error: nil)
         |> update(:member_form_generation, &(&1 + 1))}

      {:error, reason} ->
        {:noreply,
         assign(socket,
           member_username: username,
           member_added: nil,
           member_error: member_error(reason)
         )}
    end
  end

  # The first tap only takes the key off its hook: a member is brought back by nothing but adding
  # them again, and they're signed out at once.
  def handle_event("ask_remove_member", %{"id" => id}, socket),
    do: {:noreply, assign(socket, removing: String.to_integer(id))}

  def handle_event("keep_member", _params, socket),
    do: {:noreply, assign(socket, removing: nil)}

  def handle_event("remove_member", %{"id" => id}, socket) do
    id = String.to_integer(id)

    case Members.remove(socket.assigns.current_scope, id) do
      :ok ->
        UserSession.disconnect(id)

        if id == socket.assigns.current_user.id,
          do: {:noreply, redirect(socket, to: ~p"/")},
          else: {:noreply, assign_members(socket)}

      {:error, _} ->
        {:noreply, assign_members(socket)}
    end
  end

  def handle_event("cancel_pending", %{"id" => id}, socket) do
    :ok = Members.cancel_pending(socket.assigns.current_scope, String.to_integer(id))
    {:noreply, assign_members(socket)}
  end

  def handle_event("switch_household", %{"id" => id}, socket) do
    user = socket.assigns.current_user

    case Members.switch(user, String.to_integer(id)) do
      :ok ->
        UserSession.disconnect(user.id)
        {:noreply, redirect(socket, to: ~p"/")}

      {:error, :not_member} ->
        {:noreply, assign_members(socket)}
    end
  end

  def handle_event("toggle_plans_week", _params, socket) do
    %{current_scope: scope, household: household} = socket.assigns
    {:ok, household} = Household.set_plans_week(scope, !household.plans_week)
    {:noreply, assign(socket, household: household)}
  end

  def handle_event("toggle_ai_sponsor", _params, socket) do
    %{current_scope: scope, current_user: user, sponsoring: sponsoring} = socket.assigns
    _ = Household.set_ai_sponsor(scope, user, !sponsoring)
    {:noreply, assign_ai_sponsor(socket)}
  end

  # $10 at a time, for this month only; taking back undoes one tap.
  def handle_event("add_ai_extra", _params, socket),
    do: set_ai_extra(socket, socket.assigns.ai_extra + 10.0)

  def handle_event("take_back_ai_extra", _params, socket),
    do: set_ai_extra(socket, max(socket.assigns.ai_extra - 10.0, 0.0))

  # Typing again lets the next save flash anew.
  def handle_event("edit_name", _params, socket),
    do: {:noreply, assign(socket, name_saved?: false)}

  def handle_event("rename_household", %{"name" => name}, socket) do
    case Household.rename(socket.assigns.current_scope, name) do
      {:ok, household} ->
        {:noreply, assign(socket, household: household, name_saved?: true)}

      {:error, _changeset} ->
        {:noreply, socket}
    end
  end

  # An entry removed meanwhile by someone else is already gone, which is what was asked.
  def handle_event("forget_memory", %{"id" => id}, socket) do
    scope = socket.assigns.current_scope
    _ = Memory.forget(scope, String.to_integer(id))
    {:noreply, assign(socket, memory: Memory.stores(scope))}
  end

  defp assign_members(socket) do
    scope = socket.assigns.current_scope
    assign(socket, users: Accounts.list_members(scope), pending: Members.list_pending(scope))
  end

  defp assign_ai_sponsor(socket) do
    sponsor = Household.ai_sponsor(socket.assigns.current_scope)

    assign(socket,
      ai_sponsor: sponsor,
      sponsoring: sponsor != nil and sponsor.id == socket.assigns.current_user.id
    )
  end

  defp assign_ai_limit(socket) do
    scope = socket.assigns.current_scope

    assign(socket,
      ai_limit: Tore.Pi.limit_this_month(scope),
      ai_extra: Household.ai_extra_this_month(scope)
    )
  end

  defp set_ai_extra(socket, usd) do
    _ = Household.set_ai_extra(socket.assigns.current_scope, usd)
    {:noreply, assign_ai_limit(socket)}
  end

  defp member_error(:username_missing), do: gettext("Enter their Pocket ID username.")
  defp member_error(:already_member), do: gettext("They're already a member.")
  defp member_error(:already_added), do: gettext("They're already added.")

  # What AI costs is paid in dollars, written the household's way: "$0.42", "0,42 $".
  defp format_usd(nil), do: format_usd(0)

  defp format_usd(v) do
    [whole, cents] = (v / 1) |> :erlang.float_to_binary(decimals: 2) |> String.split(".")
    gettext("$%{whole}.%{cents}", whole: whole, cents: cents)
  end

  defp section_title("name"), do: gettext("Name")
  defp section_title("members"), do: gettext("Members")
  defp section_title("food"), do: gettext("Diet and allergies")
  defp section_title("memory"), do: gettext("Things Tore has learned")
  defp section_title("ai"), do: gettext("AI usage")
  defp section_title("households"), do: gettext("Your households")

  # What a row shows it's set to.
  defp food_value(prefs) do
    foods = fn chosen -> Enum.map_join(chosen || [], ", ", &preference_label/1) end

    case {foods.(prefs.dietary_restrictions), foods.(prefs.allergies)} do
      {"", ""} -> gettext("Anything")
      {eats, ""} -> eats
      {"", never} -> gettext("Never %{foods}", foods: String.downcase(never))
      {eats, never} -> eats <> ". " <> gettext("Never %{foods}", foods: String.downcase(never))
    end
  end

  defp memory_value(memory) do
    case Enum.sum_by(memory, &length(&1.entries)) do
      0 -> gettext("None yet")
      n -> ngettext("%{count} thing", "%{count} things", n)
    end
  end

  defp members_value(users, pending),
    do: ngettext("%{count} person", "%{count} people", length(users) + length(pending))

  defp memory_part_label("profile"), do: gettext("Your household")
  defp memory_part_label("notes"), do: gettext("Notes")

  defp feature_label("deal_picks"), do: gettext("Sorting offers")
  defp feature_label(f) when f in ~w(pi_learn learn), do: gettext("Pantry item matching")
  defp feature_label("pantry_lasts"), do: gettext("How long things keep")
  defp feature_label("pi_draw_foods"), do: gettext("Drawing foods")
  defp feature_label("pi_prep_guide"), do: gettext("Prep guide")
  defp feature_label("pi_home_pick"), do: gettext("Home screen pick")
  defp feature_label("pi_chat"), do: gettext("Chat")
  defp feature_label("pi_finish_recipe"), do: gettext("Recipe steps and pictures")
  defp feature_label("recipe_picture"), do: gettext("Drawing recipe pictures")
  defp feature_label("pi_find_recipes"), do: gettext("Recipe search on the web")
  defp feature_label("pi_plan_week"), do: gettext("Planning")
  defp feature_label("pi_weekly_reflection"), do: gettext("Memory review")
  defp feature_label("suggest_substitution"), do: gettext("Substitution suggestions")
  defp feature_label(f), do: f

  defp toggle_preference(socket, field, value) do
    current = Map.get(socket.assigns.prefs, field) || []
    updated = if value in current, do: List.delete(current, value), else: current ++ [value]

    case Household.update_preferences(socket.assigns.current_scope, %{field => updated}) do
      {:ok, prefs} -> {:noreply, assign(socket, prefs: prefs)}
      {:error, _} -> {:noreply, socket}
    end
  end

  defp preference_label("vegetarian"), do: gettext("Vegetarian")
  defp preference_label("vegan"), do: gettext("Vegan")
  defp preference_label("gluten_free"), do: gettext("Gluten-free")
  defp preference_label("lactose_free"), do: gettext("Lactose-free")
  defp preference_label("low_carb"), do: gettext("Low carb")
  defp preference_label("high_protein"), do: gettext("High protein")
  defp preference_label("nut_free"), do: gettext("Nut-free")
  defp preference_label("nuts"), do: gettext("Nuts")
  defp preference_label("shellfish"), do: gettext("Shellfish")
  defp preference_label("gluten"), do: gettext("Gluten")
  defp preference_label("lactose"), do: gettext("Lactose")
  defp preference_label("eggs"), do: gettext("Eggs")

  attr :items, :list, required: true
  attr :chosen, :list, required: true
  attr :event, :string, required: true

  defp preference_chips(assigns) do
    ~H"""
    <div class="flex flex-wrap gap-2">
      <button
        :for={item <- @items}
        type="button"
        phx-click={@event}
        phx-value-item={item}
        aria-pressed={to_string(item in (@chosen || []))}
        class="pill pill-sm press"
      >
        {preference_label(item)}
      </button>
    </div>
    """
  end

  def render(assigns) do
    assigns = assign(assigns, dietary_restrictions: @dietary_restrictions, allergies: @allergies)

    ~H"""
    <Layouts.app flash={@flash} socket={@socket} current_user={@current_user}>
      <.page>
        <.place
          thing={:settings}
          title={if @section, do: section_title(@section), else: gettext("Settings")}
          back={@section && {gettext("Settings"), patch: ~p"/settings"}}
        >
          <p :if={@section}>{@household.name}</p>
        </.place>
        <div :if={!@section} id="settings-list" class="hall settle">
          <.hung section="name" class="hall-name">
            <span class="name-plate">{@household.name}</span>
          </.hung>

          <.hung section="members" class="hall-keys">
            <span class="key-rack">
              <span class="rack-board">
                <b>{gettext("Members")}</b> {members_value(@users, @pending)}
              </span>
              <span class="rack-keys">
                <span :for={{user, i} <- Enum.with_index(@users)}>
                  <Hall.key name={user.name} tint={i} />{user.name}
                </span>
                <span :for={{pending, i} <- Enum.with_index(@pending, length(@users))}>
                  <Hall.key name={pending.username} tint={i} waiting />{pending.username}
                </span>
              </span>
            </span>
          </.hung>

          <.hung section="food" class="hall-cloth">
            <span class="bonad">
              <b>{gettext("Diet and allergies")}</b>
              <span class="bonad-says">{food_value(@prefs)}</span>
            </span>
          </.hung>

          <.hung section="memory" class="hall-cork">
            <span class="cork">
              <span :for={entry <- newest(@memory)} class="cork-note">
                <span class="line-clamp-3">{entry.text}</span>
              </span>
              <span class="hall-tag">
                <b>{gettext("Things Tore has learned")}</b> {memory_value(@memory)}
              </span>
            </span>
          </.hung>

          <.hung section="ai" class="hall-meter">
            <Hall.meter amount={format_usd(@ai.this_month)} used={share(@ai.this_month, @ai_limit)} />
            <span class="hall-tag">
              <b>{gettext("AI usage")}</b> {gettext("%{amount} this month",
                amount: format_usd(@ai.this_month)
              )}
            </span>
          </.hung>

          <div class="hall-week">
            <.thing name={:plan} />
            <span class="hall-tag">
              <b>{gettext("Plan the coming week")}</b>
              {gettext("From Friday to Sunday, once the offers are in. You can undo it.")}
            </span>
            <button
              type="button"
              role="switch"
              aria-checked={to_string(@household.plans_week)}
              aria-label={gettext("Plan the coming week")}
              phx-click="toggle_plans_week"
              class="switch"
            >
            </button>
          </div>

          <div class="hall-light">
            <Hall.lamp />
            <.look />
          </div>

          <div class="hall-more">
            <.hung :if={length(@households) >= 2} section="households">
              <span class="hall-tag is-link">
                <b>{gettext("Your households")}</b> {@household.name}
              </span>
            </.hung>
            <span class="hall-tag">
              <b>{gettext("Language")}</b>
              {Household.locale_label(@household.locale)}, {gettext("chosen once")}
            </span>
          </div>

          <.link href={~p"/logout"} method="delete" class="hall-out">
            <Hall.door />
            <span class="name-plate">{gettext("Sign out")}</span>
          </.link>
        </div>

        <%!-- One setting, on its own page --%>
        <div :if={@section} id={"settings-#{@section}"} class="settle mt-8">
          <%!-- A plain field: Enter saves it, and it flashes green when saved. --%>
          <form
            :if={@section == "name"}
            phx-submit="rename_household"
            phx-change="edit_name"
            class="name-plate is-big"
          >
            <.field
              id="household-name"
              name="name"
              value={@household.name}
              saved={@name_saved?}
              aria-label={gettext("Household name")}
              required
              maxlength="100"
              autocomplete="off"
              enterkeyhint="done"
              input_class="font-medium"
            />
          </form>

          <div :if={@section == "members"} class="key-rack is-big">
            <span class="rack-board"></span>
            <div class="rack-keys">
              <div
                :for={{user, i} <- Enum.with_index(@users)}
                data-role="member"
                class={[
                  "member-row",
                  @member_added == {:user, user.id} && "row-added",
                  @removing == user.id && "is-leaving"
                ]}
              >
                <Hall.key name={user.name} tint={i} />
                <b :if={@removing != user.id}>{user.name}</b>
                <small :if={@removing != user.id}>{user.username}</small>
                <div :if={@removing == user.id} class="member-asks settle" role="group">
                  {if user.id == @current_user.id,
                    do: gettext("Leave %{household}?", household: @household.name),
                    else: gettext("Remove %{name}?", name: user.name)}
                  <span>
                    <button
                      type="button"
                      phx-click="remove_member"
                      phx-value-id={user.id}
                      class="pill pill-sm is-removing press"
                    >
                      {if user.id == @current_user.id, do: gettext("Leave"), else: gettext("Remove")}
                    </button>
                    <button
                      type="button"
                      phx-click="keep_member"
                      phx-mounted={JS.focus()}
                      class="pill pill-sm press"
                    >
                      {gettext("No")}
                    </button>
                  </span>
                </div>
                <button
                  :if={length(@users) > 1 and @removing != user.id}
                  type="button"
                  phx-click="ask_remove_member"
                  phx-value-id={user.id}
                  aria-label={
                    if user.id == @current_user.id,
                      do: gettext("Leave"),
                      else: gettext("Remove %{name}", name: user.name)
                  }
                  class="unhook press"
                >
                  <.icon name="ph-x" class="size-4" />
                </button>
              </div>
              <div
                :for={{pending, i} <- Enum.with_index(@pending, length(@users))}
                data-role="member"
                class={["member-row", @member_added == {:pending, pending.username} && "row-added"]}
              >
                <Hall.key name={pending.username} tint={i} waiting />
                <b>{pending.username}</b>
                <small>{gettext("Joins at their first sign-in")}</small>
                <button
                  type="button"
                  phx-click="cancel_pending"
                  phx-value-id={pending.id}
                  aria-label={gettext("Remove %{name}", name: pending.username)}
                  class="unhook press"
                >
                  <.icon name="ph-x" class="size-4" />
                </button>
              </div>
            </div>

            <%!-- Each one added gets a new form, so the field empties (the browser keeps what's
               typed in an input it's in, whatever the server says), with the cursor in it for
               the next. --%>
            <form
              id={"add-member-#{@member_form_generation}"}
              phx-submit="add_member"
              phx-mounted={@member_form_generation > 0 && JS.focus_first()}
              class="new-key"
            >
              <b>{gettext("Hang up a key for someone")}</b>
              <div>
                <.field
                  id={"member-username-#{@member_form_generation}"}
                  name="username"
                  value={@member_username}
                  placeholder={gettext("Pocket ID username")}
                  aria-label={gettext("Pocket ID username")}
                  autocomplete="off"
                  autocapitalize="off"
                  required
                  errors={List.wrap(@member_error)}
                  enterkeyhint="done"
                />
                <button type="submit" class="pill pill-lamp press">{gettext("Add")}</button>
              </div>
            </form>
          </div>

          <div :if={@section == "food"} class="bonad is-big space-y-6">
            <div>
              <p class="section-label mb-2">{gettext("We eat")}</p>
              <.preference_chips
                items={@dietary_restrictions}
                chosen={@prefs.dietary_restrictions}
                event="toggle_restriction"
              />
            </div>
            <div>
              <p class="section-label mb-2">{gettext("Never include")}</p>
              <.preference_chips items={@allergies} chosen={@prefs.allergies} event="toggle_allergy" />
            </div>
            <p>
              {gettext("Tore checks every plan against these. Tastes it learns as you plan.")}
            </p>
          </div>

          <%!-- Each part is a board of notes; a part with nothing in it isn't shown. --%>
          <div :if={@section == "memory"} class="grid gap-6">
            <div :if={Enum.all?(@memory, &(&1.entries == []))} class="cork is-big">
              <p class="cork-note">{gettext("No memories yet. Tore learns as you cook.")}</p>
            </div>
            <section
              :for={part <- @memory}
              :if={part.entries != []}
              data-part={part.store}
              class="cork is-big"
            >
              <h3 class="hall-tag">
                <b>{memory_part_label(part.store)}</b>
                <span
                  role="meter"
                  aria-valuemin="0"
                  aria-valuemax="100"
                  aria-valuenow={part.percent}
                  aria-label={gettext("%{percent}% full", percent: part.percent)}
                  class="meter"
                >
                  <span class="meter-fill" style={"width: #{part.percent}%"}></span>
                </span>
                <span class="num" aria-hidden="true">
                  {gettext("%{percent}% full", percent: part.percent)}
                </span>
              </h3>
              <ul>
                <li :for={entry <- part.entries} class="cork-note">
                  {entry.text}
                  <button
                    type="button"
                    phx-click="forget_memory"
                    phx-value-id={entry.id}
                    class="forget press"
                  >
                    {gettext("Forget")}
                  </button>
                </li>
              </ul>
            </section>
          </div>

          <div :if={@section == "ai"} class="meter-page">
            <Hall.meter amount={format_usd(@ai.this_month)} used={share(@ai.this_month, @ai_limit)} />
            <div class="paper-sheet">
              <div :if={@current_user.ai_enabled} class="mb-4 flex items-center justify-between gap-3">
                <p class="flex-1 min-w-0 text-[var(--text)]" style="font-size: var(--t-body);">
                  {gettext("Use my credits for this household")}
                </p>
                <button
                  type="button"
                  role="switch"
                  aria-checked={to_string(@sponsoring)}
                  aria-label={gettext("Use my credits for this household")}
                  phx-click="toggle_ai_sponsor"
                  class="switch shrink-0"
                >
                </button>
              </div>
              <p
                :if={@ai_sponsor && @ai_sponsor.id != @current_user.id}
                class="mb-4 text-[color:var(--muted)]"
                style="font-size: var(--t-meta);"
              >
                {gettext("AI uses %{name}'s credits.", name: @ai_sponsor.name)}
              </p>
              <p
                :if={!@ai_sponsor && !@current_user.ai_enabled}
                class="mb-4 text-[color:var(--muted)]"
                style="font-size: var(--t-meta);"
              >
                {gettext("AI is off for this household.")}
              </p>
              <div class="flex flex-col gap-2">
                <div class="flex justify-between">
                  <span class="text-[color:var(--muted)]" style="font-size: var(--t-body);">
                    {gettext("This month")}
                  </span>
                  <span class="font-medium tabular-nums" style="font-size: var(--t-body);">
                    {format_usd(@ai.this_month)}
                  </span>
                </div>
                <div class="flex justify-between">
                  <span class="text-[color:var(--muted)]" style="font-size: var(--t-body);">
                    {gettext("Limit this month")}
                  </span>
                  <span class="font-medium tabular-nums" style="font-size: var(--t-body);">
                    {format_usd(@ai_limit)}
                  </span>
                </div>
                <div class="flex justify-between">
                  <span class="text-[color:var(--muted)]" style="font-size: var(--t-body);">
                    {gettext("Last 30 days")}
                  </span>
                  <span class="font-medium tabular-nums" style="font-size: var(--t-body);">
                    {format_usd(@ai.last_30_days)}
                  </span>
                </div>
                <div class="flex justify-between">
                  <span class="text-[color:var(--muted)]" style="font-size: var(--t-body);">
                    {gettext("Total")}
                  </span>
                  <span class="font-medium tabular-nums" style="font-size: var(--t-body);">
                    {format_usd(@ai.total)}
                  </span>
                </div>
              </div>
              <div :if={@sponsoring} class="mt-3 flex items-center gap-2">
                <.button variant={:secondary} phx-click="add_ai_extra">
                  {gettext("Add $10 this month")}
                </.button>
                <.button :if={@ai_extra > 0} variant={:ghost} phx-click="take_back_ai_extra">
                  {gettext("Take back $10")}
                </.button>
              </div>
              <div
                :if={@ai.by_feature != []}
                class="mt-6 flex flex-col gap-1.5"
              >
                <p class="mb-1 font-bold" style="font-size: var(--t-meta);">
                  {gettext("This month by feature")}
                </p>
                <div
                  :for={{feature, calls, cost} <- @ai.by_feature}
                  class="flex justify-between items-center"
                >
                  <span class="text-[color:var(--muted)]" style="font-size: var(--t-meta);">
                    {feature_label(feature)}
                  </span>
                  <span
                    class="text-[color:var(--muted)] tabular-nums"
                    style="font-size: var(--t-meta);"
                  >
                    {calls}× · {format_usd(cost)}
                  </span>
                </div>
              </div>
            </div>
          </div>

          <div :if={@section == "households"} class="paper-sheet">
            <div class="flex flex-col gap-3">
              <div :for={entry <- @households} class="flex items-center gap-3">
                <p
                  class="flex-1 min-w-0 font-medium text-[var(--text)] truncate"
                  style="font-size: var(--t-body);"
                >
                  {entry.household.name}
                </p>
                <span
                  :if={entry.active}
                  class="text-[color:var(--muted)]"
                  style="font-size: var(--t-meta);"
                >
                  {gettext("Current")}
                </span>
                <button
                  :if={!entry.active}
                  type="button"
                  phx-click="switch_household"
                  phx-value-id={entry.household.id}
                  class="pill pill-sm press"
                >
                  {gettext("Switch")}
                </button>
              </div>
            </div>
          </div>
        </div>
      </.page>
    </Layouts.app>
    """
  end

  # A thing on the wall that opens its setting's page.
  attr :section, :string, required: true
  attr :class, :any, default: nil
  slot :inner_block, required: true

  defp hung(assigns) do
    ~H"""
    <.link patch={~p"/settings/#{@section}"} data-role="setting" class={["hung", @class]}>
      {render_slot(@inner_block)}
    </.link>
    """
  end

  # The last few things learned, for the board by the door.
  defp newest(memory),
    do:
      memory
      |> Enum.flat_map(& &1.entries)
      |> Enum.sort_by(& &1.id, :desc)
      |> Enum.take(2)

  defp share(_used, limit) when limit in [nil, 0, 0.0], do: 0.0
  defp share(used, limit), do: (used || 0) / limit

  # By the sun, always day or always evening: the browser keeps it (see the root layout), so which one is on is shown
  # from the page's own data-theme rather than from the server.
  defp look(assigns) do
    ~H"""
    <div
      data-role="look"
      role="group"
      aria-label={gettext("The light")}
      class="segs segs-sm"
    >
      <button
        :for={
          {theme, label} <- [
            {"system", gettext("By the sun")},
            {"light", gettext("Day")},
            {"dark", gettext("Evening")}
          ]
        }
        type="button"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme={theme}
        class="press"
      >
        {label}
      </button>
    </div>
    """
  end
end
