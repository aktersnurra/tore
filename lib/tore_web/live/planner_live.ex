defmodule ToreWeb.PlannerLive do
  use ToreWeb, :live_view

  on_mount {ToreWeb.Live.Auth, :hears_runs}

  alias Tore.Harness.{KitchenRun, Runs}
  alias ToreWeb.{DaySheet, PiReply}

  alias Tore.{Recipes, Planning}
  alias Tore.Planning.State
  alias Phoenix.PubSub

  @days ~w[mon tue wed thu fri sat sun]

  def mount(_params, _session, socket) do
    today = Tore.Clock.today()
    week_start = Tore.Streams.monday(today)
    scope = socket.assigns.current_scope
    plan_id = plan_id(scope, week_start)

    if connected?(socket) do
      # Run changes come through ToreWeb.Live.Auth, which subscribes for every view.
      PubSub.subscribe(Tore.PubSub, Tore.Planning.topic(scope))
    end

    {:ok, plan_state} = Planning.load_plan(scope, plan_id)
    recipes = Recipes.list(scope, sort: :alphabetical)
    # Only a run still working is picked up on opening; one that finished, or a question left
    # waiting from another day, isn't news here. A result still shows if it lands while open.
    current_run =
      case Runs.latest_on_surface(scope, :plan) do
        %{status: :running} = run -> run
        _other -> nil
      end

    {:ok,
     socket
     |> assign(
       today: today,
       week_start: week_start,
       plan_id: plan_id,
       recipes: recipes,
       slot_action: nil,
       undo: [],
       current_week_mode: Tore.WeekMode.get_current_mode(scope),
       current_run: current_run,
       focused_slots: MapSet.new(),
       view: :week,
       month: nil,
       month_weeks: nil
     )
     |> PiReply.init()
     |> with_plan(plan_state)}
  end

  # The plan, how ready it is, and what it's estimated to cost against the week's budget.
  defp with_plan(socket, plan_state) do
    %{current_scope: scope, week_start: week_start} = socket.assigns

    assign(socket,
      plan_state: plan_state,
      budget: Tore.Budget.status(scope, plan_state, week_start),
      verdict: Tore.Budget.verdict(scope, week_start, socket.assigns.today),
      auto_planned: Tore.WeekAhead.planned(scope, week_start, socket.assigns.today)
    )
  end

  def handle_params(params, _uri, socket) do
    slots =
      case params["focus"] do
        f when is_binary(f) and f != "" -> f |> String.split(",", trim: true) |> MapSet.new()
        _ -> MapSet.new()
      end

    {:noreply, assign(socket, focused_slots: slots)}
  end

  def handle_event("prev_week", _params, socket) do
    week_start = Date.add(socket.assigns.week_start, -7)
    {:noreply, load_week(socket, week_start)}
  end

  def handle_event("next_week", _params, socket) do
    week_start = Date.add(socket.assigns.week_start, 7)
    {:noreply, load_week(socket, week_start)}
  end

  # The month opens on the month the week shown is in (its Thursday's, as week numbers count).
  def handle_event("set_plan_view", %{"view" => "month"}, socket) do
    month = socket.assigns.week_start |> Date.add(3) |> Date.beginning_of_month()
    {:noreply, socket |> assign(view: :month) |> load_month(month)}
  end

  def handle_event("set_plan_view", %{"view" => "week"}, socket),
    do: {:noreply, assign(socket, view: :week)}

  def handle_event("prev_month", _params, socket),
    do: {:noreply, load_month(socket, Date.shift(socket.assigns.month, month: -1))}

  def handle_event("next_month", _params, socket),
    do: {:noreply, load_month(socket, Date.shift(socket.assigns.month, month: 1))}

  # A day in the month opens its week.
  def handle_event("open_week", %{"date" => date}, socket) do
    week_start = date |> Date.from_iso8601!() |> Tore.Streams.monday()
    {:noreply, socket |> assign(view: :week) |> load_week(week_start)}
  end

  def handle_event("open_slot", %{"slot_key" => sk}, socket) do
    slot = Map.get(socket.assigns.plan_state.slots, sk)

    # Find which future slots are already marked as leftovers from this slot's recipe
    existing_leftover_days =
      if slot && slot.recipe_id do
        socket.assigns.plan_state.slots
        |> Enum.filter(fn {k, s} -> k != sk && s.leftover && s.recipe_id == slot.recipe_id end)
        |> Enum.map(fn {k, _} -> k end)
        |> MapSet.new()
      else
        MapSet.new()
      end

    initial = %{
      slot_key: sk,
      search: "",
      suggestions: [],
      prices: %{},
      loading_suggestions: true,
      selected_recipe_id: slot && slot.recipe_id,
      servings: (slot && slot.servings) || 4,
      leftover_days: existing_leftover_days,
      # Eating out is its own state, and picking a recipe replaces it.
      skipped: (slot && slot.skipped && !State.eating_out?(slot)) || false,
      eating_out: State.eating_out?(slot),
      eating_out_open: State.eating_out?(slot),
      dining: State.eating_out?(slot) && %{place: slot[:place], amount: slot[:amount]},
      # With nothing on the day yet there's one thing to do: choose.
      flipped: slot == nil,
      pinned: Map.has_key?(socket.assigns.plan_state.pins, sk)
    }

    %{plan_id: plan_id, current_scope: scope} = socket.assigns

    ToreWeb.Background.run(
      fn -> Planning.suggest_recipes_for_slot(scope, plan_id, sk, limit: 3) end,
      fn
        {:ok, suggestions} -> {:suggestions_loaded, sk, suggestions}
        _ -> {:suggestions_loaded, sk, []}
      end
    )

    {:noreply, assign(socket, slot_action: Map.put(initial, :saved, slot_choice(initial)))}
  end

  def handle_event("flip_slot", _, socket) do
    {:noreply, update_slot(socket, fn s -> %{s | flipped: !s.flipped, search: ""} end)}
  end

  def handle_event("close_slot", _params, socket) do
    # Auto-save pending state before closing
    socket = auto_save_slot(socket)
    {:noreply, assign(socket, slot_action: nil)}
  end

  def handle_event("search_slot_recipes", %{"q" => q}, socket) do
    {:noreply, update_slot(socket, fn s -> %{s | search: q} end)}
  end

  def handle_event("pick_recipe", %{"id" => rid}, socket) do
    rid = String.to_integer(rid)
    recipe = Enum.find(socket.assigns.recipes, &(&1.id == rid))

    socket =
      update_slot(socket, fn s ->
        %{
          s
          | selected_recipe_id: rid,
            servings: (recipe && recipe.base_servings) || s.servings || 4,
            flipped: false
        }
      end)

    # Laid at once, as on the table: the sheet is out of the way, and Ångra is there.
    said =
      gettext("%{dish} on %{day}.",
        dish: (recipe && recipe.title) || gettext("Dinner"),
        day:
          socket
          |> slot_date(socket.assigns.slot_action.slot_key)
          |> ToreWeb.Dates.weekday_in_sentence()
      )

    {:noreply, change_day(socket, said, &auto_save_slot/1)}
  end

  def handle_event("inc_servings", _, socket) do
    {:noreply, update_slot(socket, fn s -> %{s | servings: min((s.servings || 1) + 1, 12)} end)}
  end

  def handle_event("dec_servings", _, socket) do
    {:noreply, update_slot(socket, fn s -> %{s | servings: max((s.servings || 1) - 1, 1)} end)}
  end

  def handle_event("toggle_leftover_day", %{"day" => d}, socket) do
    socket =
      update_slot(socket, fn s ->
        new =
          if MapSet.member?(s.leftover_days, d),
            do: MapSet.delete(s.leftover_days, d),
            else: MapSet.put(s.leftover_days, d)

        %{s | leftover_days: new}
      end)

    {:noreply, auto_save_slot(socket)}
  end

  def handle_event("toggle_skipped", _, socket) do
    %{slot_key: sk, skipped: skipped} = socket.assigns.slot_action
    label = DaySheet.meal_label(slot_date(socket, sk), "dinner")

    said =
      if skipped,
        do: gettext("%{meal} is open again.", meal: label),
        else: gettext("%{meal} is skipped.", meal: label)

    {:noreply,
     change_day(socket, said, fn socket ->
       socket |> update_slot(&%{&1 | skipped: !skipped}) |> auto_save_slot()
     end)}
  end

  def handle_event("toggle_eating_out", _, socket) do
    {:noreply, update_slot(socket, &%{&1 | eating_out_open: !&1.eating_out_open, flipped: false})}
  end

  def handle_event("save_eating_out", %{"place" => place, "amount" => amount}, socket) do
    %{plan_id: plan_id, current_scope: scope, slot_action: %{slot_key: sk}} = socket.assigns
    before = before(socket)

    case Planning.eat_out(scope, plan_id, sk, %{place: place, amount: amount}) do
      {:ok, _events} ->
        said =
          gettext("Eating out on %{day}.",
            day: socket |> slot_date(sk) |> ToreWeb.Dates.weekday_in_sentence()
          )

        {:noreply,
         assign(socket,
           slot_action: nil,
           undo: [Map.put(before, :text, said) | socket.assigns.undo]
         )}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, gettext("Couldn't save that. Check the amount."))}
    end
  end

  def handle_event("clear_eating_out", _, socket) do
    {:noreply, clear_day(socket, socket.assigns.slot_action.slot_key)}
  end

  def handle_event("toggle_pinned", _, socket) do
    %{slot_key: sk, pinned: was_pinned} = socket.assigns.slot_action
    plan_id = socket.assigns.plan_id

    if was_pinned,
      do: Planning.unpin_slot(socket.assigns.current_scope, plan_id, sk),
      else: Planning.pin_slot(socket.assigns.current_scope, plan_id, sk, true)

    {:noreply, update_slot(socket, fn s -> %{s | pinned: !was_pinned} end)}
  end

  def handle_event("save_slot", _, socket) do
    {:noreply, assign(socket, slot_action: nil)}
  end

  def handle_event("remove_meal", %{"slot_key" => sk}, socket),
    do: {:noreply, clear_day(socket, sk)}

  # The line then says the change before that one, if it was still up when the last was made.
  def handle_event("undo", _params, %{assigns: %{undo: [last | before]}} = socket) do
    :ok = Planning.restore_slots(socket.assigns.current_scope, last.plan_id, last.slots)
    :ok = Planning.announce(socket.assigns.current_scope)
    {:noreply, assign(socket, undo: before)}
  end

  def handle_event("undo", _params, socket), do: {:noreply, socket}
  def handle_event("dismiss_undo", _params, socket), do: {:noreply, assign(socket, undo: [])}

  # From one of a day's meals to another of them, saving the first one.
  def handle_event("open_beside", %{"meal" => meal}, socket)
      when meal in ~w(dinner lunch bake) do
    socket = auto_save_slot(socket)
    [day, _meal] = String.split(socket.assigns.slot_action.slot_key, "_", parts: 2)
    handle_event("open_slot", %{"slot_key" => "#{day}_#{meal}"}, socket)
  end

  def handle_event("set_week_mode", %{"mode" => mode}, socket) do
    case Tore.WeekMode.set_mode(socket.assigns.current_scope, mode) do
      {:ok, _} ->
        {:noreply, assign(socket, current_week_mode: mode)}

      {:error, _} ->
        {:noreply, socket}
    end
  end

  def handle_event("slot_command", %{"command" => command}, socket) when command != "" do
    %{slot_key: slot_key} = socket.assigns.slot_action

    # Save pending sheet edits before pi is asked, so it changes the day as the person sees it.
    date = socket |> auto_save_slot() |> slot_date(slot_key)

    [_day, meal] = String.split(slot_key, "_", parts: 2)
    about = if meal == "bake", do: "baking", else: meal

    message =
      "From the Plan screen, about the #{about} on #{Calendar.strftime(date, "%A")} " <>
        "#{Date.to_iso8601(date)}: #{command}"

    {:noreply,
     socket
     |> assign(slot_action: nil)
     |> PiReply.ask(message, gettext("Changing the plan…"))}
  end

  def handle_event("slot_command", _params, socket), do: {:noreply, socket}

  # pi fills the days still open; they change on screen as it sets each one, and what it says
  # streams in below the buttons.
  def handle_event("plan_week", _params, socket) do
    %{week_start: week_start, today: today} = socket.assigns
    from = Enum.max([week_start, today], Date)

    message = """
    From the Plan screen: plan dinners for the open days from #{Date.to_iso8601(from)} to \
    #{week_start |> Date.add(6) |> Date.to_iso8601()}. Keep every day that already has a dinner, \
    is skipped or is eating out. Then say in a sentence or two what you planned.\
    """

    {:noreply, PiReply.ask(socket, message, gettext("Planning the open days…"))}
  end

  def handle_event("dismiss_pi_reply", _params, socket), do: {:noreply, PiReply.dismiss(socket)}

  # The dinners Tore planned by itself that nobody has changed come off again; the plan's events
  # redraw the week and drop the line.
  def handle_event("undo_auto_plan", _params, socket) do
    %{current_scope: scope, week_start: week_start, today: today} = socket.assigns
    :ok = Tore.WeekAhead.undo(scope, week_start, today)
    {:ok, plan_state} = Planning.load_plan(scope, socket.assigns.plan_id)
    {:noreply, socket |> with_plan(plan_state) |> put_flash(:info, gettext("Undone."))}
  end

  defp maybe_toast_reverted(socket, %KitchenRun{status: :reverted, surface: :plan}),
    do: put_flash(socket, :info, gettext("Undone."))

  defp maybe_toast_reverted(socket, _run), do: socket

  defp slot_date(socket, slot_key), do: day_of(socket.assigns.week_start, slot_key)

  defp day_of(week_start, slot_key) do
    [day, _meal] = String.split(slot_key, "_", parts: 2)
    Date.add(week_start, Enum.find_index(@days, &(&1 == day)))
  end

  # A change that closes the sheet, said in a line with Ångra.
  defp change_day(socket, said, change) do
    before = before(socket)

    change.(socket)
    |> assign(slot_action: nil, undo: [Map.put(before, :text, said) | socket.assigns.undo])
  end

  # The whole week as it is, since a dinner's leftovers reach into other days.
  defp before(%{assigns: %{plan_id: plan_id, plan_state: plan, slot_action: %{slot_key: key}}}) do
    keys = Enum.uniq([key | Enum.map(@days, &"#{&1}_dinner")])
    %{plan_id: plan_id, slots: Planning.slots_before(plan, keys)}
  end

  defp clear_day(socket, slot_key) do
    [_day, meal] = String.split(slot_key, "_", parts: 2)
    label = DaySheet.meal_label(slot_date(socket, slot_key), meal)

    change_day(socket, gettext("%{meal} is taken off.", meal: label), fn socket ->
      Planning.remove_recipe(socket.assigns.current_scope, socket.assigns.plan_id, slot_key)
      socket
    end)
  end

  def handle_info({:pi, _session, event}, socket), do: {:noreply, PiReply.event(socket, event)}

  def handle_info({:run_changed, %KitchenRun{} = run}, socket) do
    current = socket.assigns[:current_run]
    socket = maybe_toast_reverted(socket, run)

    if current && current.id == run.id do
      {:noreply, assign(socket, current_run: run)}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:events, _events}, socket) do
    {:ok, plan_state} = Planning.load_plan(socket.assigns.current_scope, socket.assigns.plan_id)
    socket = with_plan(socket, plan_state)

    {:noreply,
     if(socket.assigns.view == :month, do: load_month(socket, socket.assigns.month), else: socket)}
  end

  def handle_info({:suggestions_loaded, sk, suggestions}, socket) do
    case socket.assigns.slot_action do
      %{slot_key: ^sk} = s ->
        prices = suggestion_prices(socket, s, suggestions)

        {:noreply,
         assign(socket,
           slot_action: %{
             s
             | suggestions: suggestions,
               prices: prices,
               loading_suggestions: false
           }
         )}

      _ ->
        {:noreply, socket}
    end
  end

  defp update_slot(socket, fun) do
    case socket.assigns.slot_action do
      nil -> socket
      s -> assign(socket, slot_action: fun.(s))
    end
  end

  # What the sheet would write to the plan. The sheet saves on every change and on close;
  # comparing with what was last saved keeps an untouched sheet from writing the day again.
  defp slot_choice(s), do: {s.skipped, s.selected_recipe_id, s.servings, s.leftover_days}

  defp auto_save_slot(socket) do
    s = socket.assigns.slot_action

    if s == nil or s.saved == slot_choice(s) do
      socket
    else
      %{plan_id: plan_id, current_scope: scope} = socket.assigns

      cond do
        s.skipped ->
          slot = Map.get(socket.assigns.plan_state.slots, s.slot_key)
          if slot, do: Planning.skip_meal(scope, plan_id, s.slot_key)

        s.selected_recipe_id ->
          Planning.assign_with_leftovers(
            scope,
            plan_id,
            s.slot_key,
            s.selected_recipe_id,
            s.servings,
            MapSet.to_list(s.leftover_days)
          )

        # Skipped no more, with nothing that was going to be cooked: open again.
        Map.has_key?(socket.assigns.plan_state.slots, s.slot_key) ->
          Planning.remove_recipe(scope, plan_id, s.slot_key)

        true ->
          :noop
      end

      update_slot(socket, &%{&1 | saved: slot_choice(&1)})
    end
  end

  def render(assigns) do
    assigns =
      assign(assigns,
        days: @days,
        week_end: Date.add(assigns.week_start, 6),
        week_number: Tore.Streams.week_number(assigns.week_start)
      )

    ~H"""
    <Layouts.app
      flash={@flash}
      socket={@socket}
      current_user={@current_user}
    >
      <.page max_width={:xl}>
        <%!-- The page: the week, the way to the next one, and one line with the dates and the money --%>
        <.place
          thing={:plan}
          title={
            if @view == :month,
              do: ToreWeb.Dates.month_year(@month),
              else: gettext("Week %{week}", week: @week_number)
          }
        >
          <p
            :if={@view == :month}
            class="num"
          >
            {ngettext(
              "%{count} dinner planned",
              "%{count} dinners planned",
              planned_in(@month_weeks)
            )}
          </p>
          <p :if={@view == :week} class="num">
            {ToreWeb.Dates.range(@week_start, @week_end)}<span
              :if={@verdict}
              id={"week-verdict-#{@week_start}-#{@verdict.spent}-#{@verdict.budget}"}
              data-role="week-verdict"
              class={[
                "settle max-md:block",
                @verdict.budget && Decimal.gt?(@verdict.spent, @verdict.budget) &&
                  "font-bold underline decoration-[#ffd84d] decoration-2 underline-offset-4"
              ]}
            ><span class="max-md:hidden"> · </span>{verdict_line(@verdict)}</span>
            <.link
              :if={!@verdict and (@budget.estimate.total > 0 or @budget.budget)}
              navigate={~p"/budget"}
              class="finger hover:underline max-md:block"
            >
              <span
                id={"week-estimate-#{@week_start}-#{@budget.expected}-#{@budget.budget}"}
                data-role="week-estimate"
                class={[
                  "settle",
                  @budget.over &&
                    "font-bold underline decoration-[#ffd84d] decoration-2 underline-offset-4"
                ]}
              >
                <span class="max-md:hidden">·</span> {estimate_line(@budget)}
              </span>
            </.link>
          </p>
        </.place>

        <%!-- The two views and the way back and forth, then what to do with the week --%>
        <div class="place-bar is-plan">
          <.tabs
            items={[%{id: "week", label: gettext("Week")}, %{id: "month", label: gettext("Month")}]}
            active={to_string(@view)}
            event="set_plan_view"
            param="view"
          />
          <div class="place-turn">
            <button
              type="button"
              phx-click={if @view == :month, do: "prev_month", else: "prev_week"}
              class="icon-btn press"
              aria-label={
                if @view == :month, do: gettext("Previous month"), else: gettext("Previous week")
              }
            >
              <.icon name="ph-caret-left" class="size-5" />
            </button>
            <button
              type="button"
              phx-click={if @view == :month, do: "next_month", else: "next_week"}
              class="icon-btn press"
              aria-label={if @view == :month, do: gettext("Next month"), else: gettext("Next week")}
            >
              <.icon name="ph-caret-right" class="size-5" />
            </button>
          </div>
          <div :if={@view == :week} class="place-does">
            <.link
              navigate={~p"/prep"}
              data-role="prep-link"
              class="pill press"
            >
              {gettext("Prep this week")}
            </.link>
            <button
              :if={open_days(@plan_state, @week_start, @today) > 0}
              type="button"
              phx-click="plan_week"
              disabled={@pi_working != nil}
              data-role="plan-week"
              class="pill pill-lamp press"
            >
              {ngettext(
                "Plan %{count} day",
                "Plan %{count} days",
                open_days(@plan_state, @week_start, @today)
              )}
            </button>
          </div>
        </div>

        <%!-- Tore planned this week on its own: said once, quietly, with Ångra for what it put
             there that still stands. --%>
        <div
          :if={@view == :week and @auto_planned}
          data-role="auto-planned"
          class="settle mt-4 flex items-center gap-3 rounded-2xl bg-[var(--sunken)] py-2 pr-2 pl-4"
        >
          <.icon name="ph-calendar-blank" class="size-4 shrink-0 text-[color:var(--muted)]" />
          <p class="min-w-0 flex-1 text-[0.9375rem] leading-snug">
            {gettext("Tore planned the week by itself on %{day}.",
              day: ToreWeb.Dates.day(@auto_planned.on)
            )}
          </p>
          <button
            type="button"
            phx-click="undo_auto_plan"
            class="pill press"
          >
            {gettext("Undo")}
          </button>
        </div>

        <PiReply.pi_reply reply={@pi_reply} working={@pi_working} />

        <div :if={@current_run} class="mt-4">
          <.live_component
            module={ToreWeb.Components.ReceiptLive}
            id="planner-receipt"
            run={@current_run}
          />
        </div>

        <.month_grid
          :if={@view == :month}
          weeks={@month_weeks}
          recipes={@recipes}
          today={@today}
        />

        <ul
          :if={@view == :week}
          inert={if @slot_action, do: true}
          class="week-cloth on-cloth"
          data-role="week"
        >
          <.setting
            :for={{day, i} <- Enum.with_index(@days)}
            day={day}
            date={Date.add(@week_start, i)}
            today={@today}
            slot_key={"#{day}_dinner"}
            plan_state={@plan_state}
            recipes={@recipes}
            focused={MapSet.member?(@focused_slots, "#{day}_dinner")}
          />
        </ul>

        <%!-- Tuning, not the plan itself: kept quiet below the week --%>
        <details class="plan-mode">
          <summary>
            {gettext("Planning for: %{mode}", mode: week_mode_label(@current_week_mode))}
          </summary>
          <div class="flex flex-wrap justify-center gap-2">
            <button
              :for={mode <- ~w(normal low_effort budget_week use_pantry more_leftovers)}
              type="button"
              phx-click="set_week_mode"
              phx-value-mode={mode}
              aria-pressed={to_string(@current_week_mode == mode)}
              class="pill pill-sm press"
            >
              {week_mode_label(mode)}
            </button>
          </div>
        </details>

        <DaySheet.day_sheet
          :if={@slot_action}
          slot_action={@slot_action}
          date={day_of(@week_start, @slot_action.slot_key)}
          plan_state={@plan_state}
          recipes={@recipes}
        />
      </.page>
      <.undo_bar :if={@undo != []} text={hd(@undo).text} on_undo="undo" on_dismiss="dismiss_undo" />
    </Layouts.app>
    """
  end

  attr :meal, :string, required: true
  attr :slot_key, :string, required: true
  attr :recipe, :any, required: true
  attr :date, :any, required: true
  attr :made, :string, default: nil

  # What a day has beside its dinner, on small plates: the lunch above it, what's baked below.
  defp beside(assigns) do
    ~H"""
    <button
      type="button"
      id={"#{@meal}-#{@slot_key}-#{(@recipe && @recipe.id) || "open"}"}
      data-role={@meal}
      phx-click="open_slot"
      phx-value-slot_key={@slot_key}
      class={["setting-#{@meal} press", !@recipe && "is-bare"]}
      aria-label={DaySheet.meal_label(@date, @meal)}
    >
      <.plate
        :if={@recipe}
        dish={@recipe}
        class={["size-full", if(@meal == "bake", do: "is-stand", else: "is-lunch")]}
      />
      <.dome :if={@recipe && @made} />
      <span :if={!@recipe} class="dish-plate is-lunch size-full"></span>
      <span class="setting-tag">{DaySheet.meal_name(@meal)}</span>
      <span :if={@recipe} class="sr-only">{@recipe.title}</span>
    </button>
    """
  end

  attr :day, :string, required: true
  attr :date, :any, required: true
  attr :today, :any, required: true
  attr :slot_key, :string, required: true
  attr :plan_state, :any, required: true
  attr :recipes, :list, required: true
  attr :focused, :boolean, default: false

  # A day, laid on the cloth: its dinner on a plate, which opens the day, and the place card in
  # front of it, which opens the recipe.
  defp setting(assigns) do
    slot = Map.get(assigns.plan_state.slots, assigns.slot_key)
    recipe = recipe_by_id(assigns.recipes, slot[:recipe_id])
    is_today = assigns.date == assigns.today
    pinned = Map.has_key?(assigns.plan_state.pins, assigns.slot_key)
    lunch = assigns.plan_state.slots["#{assigns.day}_lunch"]
    bake = assigns.plan_state.slots["#{assigns.day}_bake"]

    assigns =
      assign(assigns,
        slot: slot,
        recipe: recipe,
        is_today: is_today,
        cooked: DaySheet.cooked_on?(recipe, assigns.date),
        made: DaySheet.made(assigns.plan_state.slots, assigns.slot_key, assigns.date),
        lunch_made: DaySheet.made(assigns.plan_state.slots, "#{assigns.day}_lunch", assigns.date),
        pinned: pinned,
        lunch: recipe_by_id(assigns.recipes, lunch[:recipe_id]),
        bake: recipe_by_id(assigns.recipes, bake[:recipe_id]),
        # Lunch is offered on weekends, holidays and days off, never filled in by itself.
        offer_lunch:
          State.lunch_day?(assigns.plan_state, assigns.date) and
            Date.compare(assigns.date, assigns.today) != :lt,
        day_off: MapSet.member?(assigns.plan_state.days_off, assigns.date)
      )

    ~H"""
    <li
      id={"slot-#{@slot_key}"}
      class={["setting", @focused && "is-focused"]}
      style={"--i: #{Date.day_of_week(@date) - 1}"}
    >
      <div class="setting-plates">
        <button
          type="button"
          id={"day-#{@slot_key}-#{(@recipe && @recipe.id) || "open"}"}
          phx-click="open_slot"
          phx-value-slot_key={@slot_key}
          class={["setting-dinner press", Date.compare(@date, @today) == :lt && "is-past"]}
          aria-label={DaySheet.meal_label(@date, "dinner")}
        >
          <.plate :if={@recipe} dish={@recipe} class="size-full" />
          <.dome :if={@recipe && @made && !@cooked} />
          <span :if={!@recipe} class="dish-plate size-full">
            <%= cond do %>
              <% @slot && @slot.leftover -> %>
                <b>{gettext("Leftovers")}</b>
              <% State.eating_out?(@slot) -> %>
                <b>{gettext("Eating out")}</b>
              <% @slot && @slot.skipped -> %>
                <b>{gettext("Skipped")}</b>
              <% Date.compare(@date, @today) == :lt -> %>
              <% true -> %>
                <b class="is-plus" data-role="new-dinner" title={gettext("New dinner")}>+</b>
            <% end %>
          </span>
          <span :if={@cooked} class="setting-stamp">{pgettext("dinner", "Cooked")}</span>
          <span class={["setting-tag num", @is_today && !@cooked && "is-today"]}>
            {if @is_today and !@cooked, do: gettext("Tonight"), else: day_letters(@date)} {@date.day}
          </span>
          <span
            :if={@pinned}
            data-pinned="true"
            title={gettext("Pinned")}
            class="setting-lock"
          >
            <.icon name="ph-lock" class="size-3.5" />
          </span>
        </button>
        <.beside
          :if={@lunch || @offer_lunch}
          meal="lunch"
          slot_key={"#{@day}_lunch"}
          recipe={@lunch}
          date={@date}
          made={@lunch_made}
        />
        <.beside :if={@bake} meal="bake" slot_key={"#{@day}_bake"} recipe={@bake} date={@date} />
      </div>
      <div :if={@recipe || @lunch || @bake || @day_off} class="setting-card">
        <button
          :if={@recipe}
          type="button"
          data-role="day-title"
          phx-click={JS.navigate(~p"/recipes?#{[id: @recipe.id]}")}
        >
          <b>{@recipe.title}</b>
        </button>
        <span :if={@recipe && @made}>{@made}</span>
        <span :if={!@made && leftover_day(@plan_state, @recipe, @date)}>
          {gettext("Leftovers for %{day}", day: leftover_day(@plan_state, @recipe, @date))}
        </span>
        <span :for={{meal, dish} <- [{"lunch", @lunch}, {"bake", @bake}]} :if={dish}>
          {DaySheet.meal_name(meal)}: {dish.title}
        </span>
        <span :if={@day_off} data-role="day-off">{gettext("Day off")}</span>
      </div>
    </li>
    """
  end

  defp planned_in(weeks) do
    weeks |> List.flatten() |> Enum.count(&(&1 && &1.slot && &1.slot.recipe_id))
  end

  attr :weeks, :list, required: true
  attr :recipes, :list, required: true
  attr :today, :any, required: true

  # The month as a calendar: each day's dinner as a small picture; a day opens its week.
  defp month_grid(assigns) do
    monday =
      assigns.weeks |> List.flatten() |> Enum.find(& &1) |> then(&Tore.Streams.monday(&1.date))

    assigns = assign(assigns, :weekdays, Enum.map(0..6, &Date.add(monday, &1)))

    ~H"""
    <div id="plan-month" class="month-page">
      <div class="month-days">
        <span :for={date <- @weekdays}>{day_letters(date)}</span>
      </div>
      <div :for={week <- @weeks} class="month-week">
        <%= for day <- week do %>
          <span :if={!day} aria-hidden="true"></span>
          <.month_day :if={day} day={day} recipes={@recipes} today={@today} />
        <% end %>
      </div>
    </div>
    """
  end

  attr :day, :map, required: true
  attr :recipes, :list, required: true
  attr :today, :any, required: true

  defp month_day(assigns) do
    slot = assigns.day.slot
    recipe = slot && recipe_by_id(assigns.recipes, slot.recipe_id)
    assigns = assign(assigns, slot: slot, recipe: recipe)

    ~H"""
    <button
      type="button"
      phx-click="open_week"
      phx-value-date={@day.date}
      data-date={@day.date}
      aria-label={
        Enum.join(
          [ToreWeb.Dates.long(@day.date), @recipe && @recipe.title] |> Enum.reject(&is_nil/1),
          ", "
        )
      }
      class={[
        "month-day press-soft",
        Date.compare(@day.date, @today) == :lt && "opacity-70"
      ]}
    >
      <span class={[
        "num",
        @day.date == @today && "is-today"
      ]}>
        {@day.date.day}
      </span>
      <.plate :if={@recipe} dish={@recipe} />
      <span :if={!@recipe} class="dish-plate is-empty"></span>
      <b>{@recipe && @recipe.title}</b>
    </button>
    """
  end

  # "mån", the way the week's rows start.
  defp day_letters(date),
    do: date |> ToreWeb.Dates.weekday() |> String.slice(0, 3) |> String.downcase()

  # Days from today on with nothing planned: no dinner, not skipped, not eating out.
  defp open_days(plan_state, week_start, today) do
    Enum.count(0..6, fn i ->
      date = Date.add(week_start, i)
      slot = plan_state.slots[Tore.Streams.slot_key(date)]

      Date.compare(date, today) != :lt and
        (slot == nil or (slot.recipe_id == nil and !slot.skipped))
    end)
  end

  # The next day that eats what's left of this day's dinner.
  defp leftover_day(_plan_state, nil, _date), do: nil

  defp leftover_day(plan_state, %{id: recipe_id}, date) do
    Enum.find_value((Date.day_of_week(date) + 1)..7//1, fn nth ->
      day = Date.add(date, nth - Date.day_of_week(date))

      if match?(
           %{leftover: true, recipe_id: ^recipe_id},
           plan_state.slots[Tore.Streams.slot_key(day)]
         ),
         do: ToreWeb.Dates.weekday_in_sentence(day)
    end)
  end

  # A month as weeks of seven days, Monday first; the days of the months around it are nil.
  defp load_month(socket, month) do
    scope = socket.assigns.current_scope
    first = Tore.Streams.monday(month)
    last = month |> Date.end_of_month() |> Tore.Streams.monday() |> Date.add(6)

    plans =
      Map.new(Date.range(first, last, 7), fn monday ->
        {:ok, plan_state} = Planning.load_plan(scope, plan_id(scope, monday))
        {monday, plan_state}
      end)

    weeks =
      first
      |> Date.range(last)
      |> Enum.map(fn date ->
        if date.month == month.month do
          slots = plans[Tore.Streams.monday(date)].slots
          %{date: date, slot: slots[Tore.Streams.slot_key(date)]}
        end
      end)
      |> Enum.chunk_every(7)

    assign(socket, month: month, month_weeks: weeks)
  end

  defp load_week(socket, week_start) do
    scope = socket.assigns.current_scope
    plan_id = plan_id(scope, week_start)
    {:ok, plan_state} = Planning.load_plan(scope, plan_id)

    socket
    |> assign(week_start: week_start, plan_id: plan_id)
    |> with_plan(plan_state)
  end

  defp verdict_line(%{spent: spent, budget: budget, off_by_percent: pct}) do
    spent_part =
      if budget,
        do:
          gettext("Spent %{spent} of %{budget} kr",
            spent: Tore.Money.format(spent),
            budget: Tore.Money.format(budget)
          ),
        else: gettext("Spent %{spent} kr", spent: Tore.Money.format(spent))

    cond do
      pct == nil ->
        spent_part

      pct > 0 ->
        gettext("%{spent}, about %{pct}% above the estimate", spent: spent_part, pct: pct)

      pct < 0 ->
        gettext("%{spent}, about %{pct}% below the estimate", spent: spent_part, pct: -pct)

      true ->
        gettext("%{spent}, as estimated", spent: spent_part)
    end
  end

  # The money in a few words after the dates: "about 575 of 900 kr".
  defp estimate_line(%{budget: nil} = status),
    do: gettext("about %{amount} kr", amount: Tore.Money.format(status.expected))

  defp estimate_line(%{budget: budget, over: nil} = status),
    do:
      gettext("about %{amount} of %{budget} kr",
        amount: Tore.Money.format(status.expected),
        budget: Tore.Money.format(budget)
      )

  defp estimate_line(%{budget: budget, over: over} = status),
    do:
      gettext("about %{amount} of %{budget} kr, %{over} kr over",
        amount: Tore.Money.format(status.expected),
        budget: Tore.Money.format(budget),
        over: Tore.Money.format(over)
      )

  # What each suggestion would cost on the day, as the difference from what's there now, or as an
  # amount when the day is empty. Nothing for a recipe nothing prices.
  defp suggestion_prices(socket, %{slot_key: sk, servings: servings}, suggestions) do
    %{current_scope: scope, week_start: week_start, plan_state: plan} = socket.assigns
    current_id = get_in(plan.slots, [sk, :recipe_id])
    current = current_id && Recipes.get_many(scope, [current_id])

    costs =
      Tore.Prices.recipe_costs(
        scope,
        Enum.map((current || []) ++ Enum.map(suggestions, & &1.recipe), &{&1, servings}),
        week_start
      )

    base = current_id && costs[current_id]

    Map.new(suggestions, fn %{recipe: r} ->
      {r.id, price_label(costs[r.id], base, r.id == current_id)}
    end)
  end

  defp price_label(_cost, _base, true = _already_there), do: nil
  defp price_label(nil, _base, _same), do: nil

  defp price_label(%{amount: amount, total: total}, base, _same) do
    cond do
      total == 0 or Decimal.eq?(amount, 0) ->
        nil

      base == nil or Decimal.eq?(base.amount, 0) ->
        gettext("about %{amount} kr", amount: Tore.Money.format(amount))

      true ->
        signed_kr(Decimal.sub(amount, base.amount))
    end
  end

  defp signed_kr(diff) do
    rounded = Decimal.round(diff, 0)

    cond do
      Decimal.gt?(rounded, 0) -> "+#{Tore.Money.format(rounded)} kr"
      Decimal.lt?(rounded, 0) -> "−#{Tore.Money.format(Decimal.abs(rounded))} kr"
      true -> gettext("same price")
    end
  end

  defp recipe_by_id(_recipes, nil), do: nil
  defp recipe_by_id(recipes, id), do: Enum.find(recipes, &(&1.id == id))

  defp week_mode_label("normal"), do: gettext("Normal")
  defp week_mode_label("low_effort"), do: gettext("Low effort")
  defp week_mode_label("budget_week"), do: gettext("Budget")
  defp week_mode_label("use_pantry"), do: gettext("Use pantry")
  defp week_mode_label("more_leftovers"), do: gettext("More leftovers")

  defp plan_id(scope, week_start), do: Tore.Streams.plan(scope, week_start)
end
