defmodule ToreWeb.BudgetLive do
  @moduledoc """
  Veckobudget: where this week lands against the budget, the eight weeks up to it, where the
  money went, and the receipts (ui.md, "Veckobudget"). Everything is read from
  `Tore.Budget.page/2`; the budget is changed where it's shown.
  """
  use ToreWeb, :live_view

  require Logger

  alias Tore.{Budget, Costs, Money, Streams}
  alias Tore.Budget.Forecast
  alias ToreWeb.Rooms

  # Which forecast rung has earned the page takes a backtest, so the page goes by the open-days
  # rung until that answer comes.
  @impl true
  def mount(_params, _session, socket) do
    scope = socket.assigns.current_scope

    socket =
      socket
      |> assign(editing: false, budget_error: nil, budget_text: "", receipt: nil, picking: nil)
      |> assign(undo: nil)
      |> assign(rung: Forecast.OpenDays, week: nil)
      |> load()

    {:ok,
     if(connected?(socket),
       do: start_async(socket, :rung, fn -> Forecast.live(scope) end),
       else: socket
     )}
  end

  @impl true
  def handle_async(:rung, {:ok, rung}, socket) do
    if rung == socket.assigns.rung,
      do: {:noreply, socket},
      else: {:noreply, socket |> assign(rung: rung) |> load()}
  end

  def handle_async(:rung, {:exit, reason}, socket) do
    Logger.error("the budget forecast's backtest failed: #{inspect(reason)}")
    {:noreply, socket}
  end

  # A receipt opens over the page: beside it on a laptop, over all of it on a phone.
  @impl true
  def handle_params(%{"id" => id}, _uri, socket) do
    case Costs.get_receipt(socket.assigns.current_scope, String.to_integer(id)) do
      nil -> {:noreply, push_navigate(socket, to: ~p"/budget")}
      receipt -> {:noreply, assign(socket, receipt: receipt, picking: nil)}
    end
  end

  def handle_params(_params, _uri, socket),
    do: {:noreply, assign(socket, receipt: nil, picking: nil)}

  defp load(socket) do
    week = Streams.monday(Tore.Clock.today())
    assign(socket, page: Budget.page(socket.assigns.current_scope, week, socket.assigns.rung))
  end

  @impl true
  def handle_event("edit_budget", _, socket) do
    budget = socket.assigns.page.status.budget

    {:noreply,
     assign(socket, editing: true, budget_error: nil, budget_text: budget && Money.format(budget))}
  end

  # A jar tapped: its week's receipts hang on the string, until it's tapped again.
  def handle_event("pick_week", %{"week" => week}, socket) do
    week = Date.from_iso8601!(week)
    {:noreply, assign(socket, week: if(socket.assigns.week != week, do: week))}
  end

  def handle_event("close_receipt", _, socket),
    do: {:noreply, push_patch(socket, to: ~p"/budget")}

  # Tapping a line opens where it can move; tapping it again closes that.
  def handle_event("pick_line", %{"id" => id}, socket) do
    id = String.to_integer(id)
    {:noreply, assign(socket, picking: if(socket.assigns.picking == id, do: nil, else: id))}
  end

  def handle_event("move_line", %{"id" => id, "section" => section}, socket) do
    {:ok, _} =
      Costs.set_line_section(socket.assigns.current_scope, String.to_integer(id), section)

    {:noreply, socket |> assign(picking: nil) |> reload_receipt() |> load()}
  end

  def handle_event("move_week", _, socket) do
    {:ok, _} = Costs.move_receipt_week(socket.assigns.current_scope, socket.assigns.receipt.id)
    {:noreply, socket |> reload_receipt() |> load()}
  end

  def handle_event("cancel_budget", _, socket),
    do: {:noreply, assign(socket, editing: false, budget_error: nil)}

  # The number shown is the number typed: it becomes the household's budget from the week shown
  # on, and that week's own budget, set by asking Tore, gives way to it. The weeks before keep
  # theirs. Blank means no budget from this week.
  def handle_event("set_budget", %{"amount" => text}, socket) do
    scope = socket.assigns.current_scope
    week = socket.assigns.page.week_start

    before = Budget.before(scope, week)

    with {:ok, amount} <- parse_amount(text),
         :ok <- Budget.set_from(scope, week, amount),
         :ok <- Budget.set_week(scope, week, nil) do
      said =
        if amount,
          do:
            gettext("The budget is %{amount} kr a week from here on.",
              amount: Money.format(amount)
            ),
          else: gettext("No budget from here on.")

      {:noreply,
       socket
       |> assign(
         editing: false,
         budget_error: nil,
         undo: %{text: said, week: week, before: before}
       )
       |> load()}
    else
      _ ->
        {:noreply,
         assign(socket, budget_error: gettext("Enter an amount in kronor."), budget_text: text)}
    end
  end

  def handle_event("undo", _params, %{assigns: %{undo: %{} = undo}} = socket) do
    :ok = Budget.restore(socket.assigns.current_scope, undo.week, undo.before)
    {:noreply, socket |> assign(undo: nil) |> load()}
  end

  def handle_event("undo", _params, socket), do: {:noreply, socket}
  def handle_event("dismiss_undo", _params, socket), do: {:noreply, assign(socket, undo: nil)}

  defp reload_receipt(socket),
    do:
      assign(socket,
        receipt: Costs.get_receipt(socket.assigns.current_scope, socket.assigns.receipt.id)
      )

  # Spaces and a decimal comma are fine ("2 000", "1999,50").
  defp parse_amount(text) do
    case text |> String.replace(~r/\s/u, "") |> String.replace(",", ".") do
      "" ->
        {:ok, nil}

      clean ->
        case Decimal.parse(clean) do
          {amount, ""} -> if Decimal.gt?(amount, 0), do: {:ok, amount}, else: :error
          _ -> :error
        end
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} socket={@socket} current_user={@current_user}>
      <.page max_width={:xl}>
        <div class="till-room">
          <.place
            thing={:budget}
            title={lands(@page.status)}
            title_attrs={
              %{id: "lands-#{@page.status.expected}-#{@page.status.low}", "data-role": "lands"}
            }
          >
            <p>{week_line(@page.week_start)}</p>
            <.budget_tag status={@page.status} />
          </.place>

          <div class="notes">
            <div data-role="kpi-budget" class="note is-yellow">
              <p>{gettext("Budget a week")}</p>
              <form
                :if={@editing}
                data-role="budget-form"
                phx-submit="set_budget"
                phx-window-keydown="cancel_budget"
                phx-key="Escape"
              >
                <.field
                  id="budget-input"
                  name="amount"
                  inputmode="decimal"
                  value={@budget_text}
                  placeholder={gettext("No budget")}
                  aria-label={gettext("Weekly budget in kronor")}
                  errors={List.wrap(@budget_error)}
                  phx-mounted={JS.focus()}
                  input_class="num font-semibold"
                  enterkeyhint="done"
                  send={gettext("Save")}
                />
              </form>
              <button
                :if={!@editing}
                type="button"
                id={"budget-#{@page.status.budget}"}
                phx-click="edit_budget"
                aria-label={gettext("Change the weekly budget")}
                class="note-value press settle num"
              >
                {if @page.status.budget,
                  do: "#{Money.format(@page.status.budget)} kr",
                  else: gettext("None")}
                <.icon name="ph-pencil-simple" class="size-4" />
              </button>
              <p :if={!@editing}>{gettext("the red mark on the jars")}</p>
            </div>
            <.note role="kpi-paid" label={gettext("Paid so far")} value={@page.paid}>
              {ngettext("%{count} receipt", "%{count} receipts", this_week_receipts(@page))}
            </.note>
            <.note role="kpi-left" label={gettext("Left by the plan")} value={@page.left}>
              {open_line(@page.status)}
            </.note>
            <.note role="kpi-average" label={gettext("Average a week")} value={@page.average}>
              {average_line(@page)}
            </.note>
          </div>

          <.jars page={@page} picked={@week} />
          <.hung_receipts page={@page} week={@week} />
          <.spent_on page={@page} />
        </div>
      </.page>
      <.receipt_sheet :if={@receipt} receipt={@receipt} picking={@picking} />
      <.undo_bar :if={@undo} text={@undo.text} on_undo="undo" on_dismiss="dismiss_undo" />
    </Layouts.app>
    """
  end

  attr :role, :string, required: true
  attr :label, :string, required: true
  attr :value, :any, required: true, doc: "kronor, or nil"
  slot :inner_block, required: true

  # A slip of paper on the wall, with one figure on it.
  defp note(assigns) do
    ~H"""
    <div data-role={@role} class="note">
      <p>{@label}</p>
      <p class="note-value num">{if @value, do: "#{Money.format(@value)} kr", else: "–"}</p>
      <p>{render_slot(@inner_block)}</p>
    </div>
    """
  end

  attr :page, :map, required: true
  attr :picked, :any, required: true

  # Eight weeks as eight jars of coins on a shelf. A coin is the same in all of them, so they
  # compare; the red mark is each week's own budget, and this week's jar has empty rings for what
  # the plan still expects.
  defp jars(assigns) do
    %{page: page} = assigns
    expected = page.status.expected

    most =
      [expected, page.status.budget | Enum.flat_map(page.weeks, &[&1.paid, &1.budget])]
      |> Enum.reject(&is_nil/1)
      |> Enum.max(Decimal, fn -> Decimal.new(1000) end)

    coin = Rooms.coin_value(most)
    coins = &round(Decimal.to_float(&1 || Decimal.new(0)) / coin)

    # The mark says its amount on the first jar, and wherever it changed.
    before = [nil | Enum.map(page.weeks, & &1.budget)]

    jars =
      for {week, before} <- Enum.zip(page.weeks, before) do
        now? = week.week_start == page.week_start
        paid = coins.(week.paid)

        %{
          week: week,
          now?: now?,
          paid: paid,
          coming: if(now?, do: max(coins.(expected) - paid, 0), else: 0),
          line: week.budget && Decimal.to_float(week.budget) / coin,
          line_label: line_label(week.budget, before),
          amount: if(now?, do: expected, else: week.paid),
          title: bar_title(week, now?, expected)
        }
      end

    assigns = assign(assigns, jars: jars, coin: coin)

    ~H"""
    <section data-role="chart" aria-label={chart_label(@page)} class="jars">
      <Rooms.shelf class="jar-shelf">
        <button
          :for={{jar, i} <- Enum.with_index(@jars)}
          type="button"
          phx-click="pick_week"
          phx-value-week={jar.week.week_start}
          aria-pressed={to_string(@picked == jar.week.week_start)}
          aria-label={jar.title}
          data-role="chart-week"
          class={["jar-spot press", jar.now? && "is-now"]}
          style={"--i: #{i}"}
        >
          <Rooms.jar
            coins={jar.paid}
            coming={jar.coming}
            line={jar.line}
            line_label={jar.line_label}
            falling={jar.now?}
          />
          <span class="edge-label">
            <span>{gettext("w. %{n}", n: Streams.week_number(jar.week.week_start))}</span>
            <b class={["num lab", jar.now? && "now", !jar.now? && jar.week.over? && "over"]}>
              {cond do
                jar.now? -> "≈#{Money.format(jar.amount)}"
                jar.amount -> Money.format(jar.amount)
                true -> "–"
              end}
            </b>
          </span>
        </button>
      </Rooms.shelf>
      <p class="under-shelf">
        <svg viewBox="0 0 16 16" aria-hidden="true">
          <circle cx="8" cy="8.700" r="6.500" fill="#b8790b" /><circle
            cx="8"
            cy="7.600"
            r="6.300"
            fill="#f2b705"
          /><circle cx="8" cy="7.600" r="4.200" fill="none" stroke="#ffe27a" stroke-width="1.300" />
        </svg>
        {gettext("A coin is %{amount} kr.", amount: @coin)}
        <span :if={Enum.any?(@jars, &(&1.coming > 0))}>
          {gettext("The empty rings are what the plan still expects.")}
        </span>
      </p>
    </section>
    """
  end

  defp line_label(nil, _before), do: nil

  defp line_label(budget, nil),
    do: gettext("Budget %{amount}", amount: Money.format(budget))

  defp line_label(budget, before),
    do: if(Decimal.eq?(budget, before), do: nil, else: Money.format(budget))

  attr :page, :map, required: true
  attr :week, :any, required: true

  # The receipts, pegged on a string: the latest ones, or a week's.
  defp hung_receipts(assigns) do
    assigns =
      assign(assigns,
        receipts:
          if(assigns.week,
            do: Enum.filter(assigns.page.receipts, &(&1.week_start == assigns.week)),
            else: assigns.page.receipts
          )
      )

    ~H"""
    <section :if={@page.receipts != []} class="string-wall">
      <h2 class="t-head">
        {if @week,
          do: gettext("Receipts, week %{n}", n: Streams.week_number(@week)),
          else: gettext("Receipts")}
      </h2>
      <div class="string">
        <.link
          :for={{receipt, i} <- Enum.with_index(@receipts)}
          id={"hung-#{receipt.id}"}
          patch={~p"/budget/receipts/#{receipt.id}"}
          data-role="receipt"
          class="pegged press"
          style={"--i: #{i}"}
        >
          <span class="peg" aria-hidden="true"></span>
          <span>{short_date(receipt.date)}</span>
          <b class="pegged-store">{receipt.store_name || gettext("Receipt")}</b>
          <span class="pegged-lines" aria-hidden="true"></span>
          <b class="num">{Money.format(receipt.total_amount || Decimal.new(0))} kr</b>
        </.link>
        <p :if={@receipts == []} class="string-empty">{gettext("No receipts that week.")}</p>
      </div>
    </section>
    """
  end

  attr :page, :map, required: true

  # What the money went to: each part of the shop as one of its foods, the more it cost the bigger.
  # Under it, what was bought the most.
  defp spent_on(assigns) do
    assigns =
      assign(assigns,
        total: sections_total(assigns.page.sections),
        top: List.first(assigns.page.sections)
      )

    ~H"""
    <section class="sections spent-on">
      <h2 class="t-head">
        {gettext("Where the money went")}
        <small :if={@page.sections != []}>{sections_line(@page)}</small>
      </h2>
      <p :if={@page.sections == []} class="on-wall">
        {gettext("No receipt lines to split up in these weeks yet.")}
      </p>
      <Rooms.shelf :if={@page.sections != []} class="food-shelf">
        <details :for={section <- @page.sections} name="spent-on" data-role="section" class="stands">
          <summary class="press">
            <.food
              name={Tore.Pantry.Icons.for_category(to_string(section.section))}
              class="stands-food"
              style={"--size: #{size(section.total, @top.total)}"}
            />
            <span class="edge-label">
              <span data-role="section-name">{ToreWeb.Look.section_label(section.section)}</span>
              <b class="num">{Money.format(section.total)} kr</b>
              <small class="num">{share(section.total, @total)} %</small>
            </span>
          </summary>
          <div class="most-bought">
            <div :for={item <- section.items} data-role="section-item">
              <span>{item.name}</span>
              <small>{ngettext("%{count} time", "%{count} times", item.times)}</small>
              <b class="num">{Money.format(item.total)} kr</b>
            </div>
          </div>
        </details>
      </Rooms.shelf>
    </section>
    """
  end

  # The costliest is drawn full size, and the area of the others is their part of it, down to
  # something you still recognise.
  defp size(total, top),
    do: total |> share(top) |> max(12) |> Kernel./(100) |> :math.sqrt() |> Float.round(2)

  attr :receipt, :map, required: true
  attr :picking, :integer, default: nil

  defp receipt_sheet(assigns) do
    assigns = assign(assigns, groups: receipt_groups(assigns.receipt.line_items))

    ~H"""
    <.bottom_sheet
      id="receipt-sheet"
      title={@receipt.store_name || gettext("Receipt")}
      on_close="close_receipt"
    >
      <dl class="grid grid-cols-[7rem_1fr] items-center gap-y-2" style="font-size: 0.9062rem;">
        <dt class="flex items-center gap-2 text-[color:var(--muted)]">
          <.icon name="ph-calendar-blank" class="size-4" />{gettext("Date")}
        </dt>
        <dd>{ToreWeb.Dates.long(@receipt.date)}</dd>
        <dt class="flex items-center gap-2 text-[color:var(--muted)]">
          <.icon name="ph-tag" class="size-4" />{gettext("Week")}
        </dt>
        <dd>
          <button
            type="button"
            id={"receipt-week-#{@receipt.week_start}"}
            phx-click="move_week"
            data-role="receipt-week"
            aria-label={gettext("Count it towards the other week")}
            class="tag tag-grey press settle phx-click-loading:opacity-60"
          >
            {gettext("Week %{n}", n: Streams.week_number(@receipt.week_start))}
            <.icon name="ph-arrows-left-right" />
          </button>
        </dd>
        <dt class="flex items-center gap-2 text-[color:var(--muted)]">
          <.icon name="ph-shopping-cart" class="size-4" />{gettext("Total")}
        </dt>
        <dd class="num font-semibold">
          {Money.format(@receipt.total_amount || Decimal.new(0))} kr
        </dd>
      </dl>

      <p :if={@groups == []} class="mt-6 text-[color:var(--muted)]" style="font-size: 0.9375rem;">
        {gettext("This receipt has no lines.")}
      </p>
      <section :for={{section, lines, subtotal} <- @groups} data-role="receipt-group" class="mt-6">
        <div class="flex items-center justify-between">
          <span class={"tag tag-#{ToreWeb.Look.section_tint(section)}"}>
            {ToreWeb.Look.section_label(section)}
          </span>
          <span class="num text-[color:var(--muted)]" style="font-size: 0.8125rem;">
            {ore(subtotal)}
          </span>
        </div>
        <div :for={line <- lines} class="relative">
          <button
            type="button"
            phx-click="pick_line"
            phx-value-id={line.id}
            data-role="receipt-line"
            aria-expanded={to_string(@picking == line.id)}
            class="row-hover press press-soft flex min-h-11 w-full items-center gap-3 rounded-[var(--r-sm)] text-left"
            style="font-size: 0.9062rem;"
          >
            <span class="min-w-0 flex-1 truncate">
              {line.product_name}
              <span
                :if={Tore.Shop.amount_label(line)}
                class="ml-1 text-[color:var(--muted)]"
                style="font-size: 0.8125rem;"
              >
                {Tore.Shop.amount_label(line)}
              </span>
            </span>
            <span class="num">{line.total_price && ore(line.total_price)}</span>
          </button>
          <div
            :if={@picking == line.id}
            role="listbox"
            aria-label={gettext("Section for %{name}", name: line.product_name)}
            class="settle mb-2 max-h-72 overflow-y-auto rounded-[var(--r-lg)] bg-[var(--surface)] p-1.5 shadow-[var(--shadow-card)]"
          >
            <p class="px-2 py-1 font-semibold" style="font-size: 0.75rem;">
              {gettext("Move to")}
            </p>
            <button
              :for={option <- Tore.Recipes.Ingredient.sections()}
              type="button"
              role="option"
              aria-selected={to_string(option == (line.category || "other"))}
              phx-click="move_line"
              phx-value-id={line.id}
              phx-value-section={option}
              data-role="move-to"
              class="row-hover press press-soft flex h-9 w-full items-center justify-between rounded-[var(--r-sm)] px-2 phx-click-loading:opacity-60"
            >
              <span class={"tag tag-#{ToreWeb.Look.section_tint(option)}"}>
                {ToreWeb.Look.section_label(option)}
              </span>
              <.icon :if={option == (line.category || "other")} name="ph-check" class="size-4" />
            </button>
          </div>
        </div>
      </section>
    </.bottom_sheet>
    """
  end

  # A receipt's lines by section, the costliest section first.
  defp receipt_groups(lines) do
    lines
    |> Enum.group_by(&(&1.category || "other"))
    |> Enum.map(fn {section, lines} ->
      {section, lines, Enum.reduce(lines, Decimal.new(0), &Decimal.add(&1.total_price || 0, &2))}
    end)
    |> Enum.sort_by(&elem(&1, 2), {:desc, Decimal})
  end

  # "109,00": a receipt's own amounts, öre and all.
  defp ore(amount),
    do: amount |> Decimal.round(2) |> Decimal.to_string(:normal) |> String.replace(".", ",")

  attr :status, :map, required: true

  defp budget_tag(%{status: %{budget: nil}} = assigns), do: ~H""

  defp budget_tag(assigns) do
    under = Decimal.sub(assigns.status.budget, assigns.status.expected)
    assigns = assign(assigns, under: under, over?: Decimal.lt?(under, 0))

    ~H"""
    <p class="mt-2.5">
      <span
        id={"budget-tag-#{@under}"}
        data-role="budget-tag"
        class={["tag settle", if(@over?, do: "tag-red", else: "tag-green")]}
      >
        <.icon name={if @over?, do: "ph-warning-circle", else: "ph-check"} />
        {if @over?,
          do: gettext("%{amount} kr over budget", amount: Money.format(Decimal.abs(@under))),
          else: gettext("%{amount} kr under budget", amount: Money.format(@under))}
      </span>
      <span
        :if={@status.risk}
        id={"risk-#{risk_percent(@status.risk)}"}
        data-role="risk"
        class="settle ml-2 text-[color:var(--muted)]"
        style="font-size: 0.8125rem;"
      >
        {gettext("%{percent} % risk of going over budget", percent: risk_percent(@status.risk))}
      </span>
    </p>
    """
  end

  # Whole percents; the runs can't tell a sure thing from a near one, so neither does the page.
  defp risk_percent(risk), do: risk |> Kernel.*(100) |> round() |> max(1) |> min(99)

  defp bar_title(week, true, expected),
    do:
      gettext("Week %{n}: %{paid} kr paid, expected to land around %{expected} kr",
        n: Streams.week_number(week.week_start),
        paid: Money.format(week.paid || Decimal.new(0)),
        expected: Money.format(expected)
      )

  defp bar_title(%{paid: nil} = week, false, _),
    do: gettext("Week %{n}: nothing paid", n: Streams.week_number(week.week_start))

  defp bar_title(week, false, _) do
    line =
      gettext("Week %{n}: %{paid} kr",
        n: Streams.week_number(week.week_start),
        paid: Money.format(week.paid)
      )

    if week.over?, do: line <> ", " <> gettext("over budget"), else: line
  end

  defp chart_label(page) do
    first = hd(page.weeks).week_start

    gettext("What weeks %{first} to %{last} cost",
      first: Streams.week_number(first),
      last: Streams.week_number(page.week_start)
    )
  end

  # A range is shown to the ten kronor, wide side out.
  defp lands(%{low: %Decimal{} = low, high: %Decimal{} = high}),
    do:
      gettext("The week lands at %{low}–%{high} kr",
        low: Money.format(to_ten(low, :floor)),
        high: Money.format(to_ten(high, :ceiling))
      )

  defp lands(status),
    do: gettext("The week lands around %{amount} kr", amount: Money.format(status.expected))

  defp to_ten(amount, rounding),
    do: amount |> Decimal.div(10) |> Decimal.round(0, rounding) |> Decimal.mult(10)

  defp week_line(week_start) do
    gettext("Week %{n} · %{range}",
      n: Streams.week_number(week_start),
      range: ToreWeb.Dates.range(week_start, Date.add(week_start, 6))
    )
  end

  defp this_week_receipts(page),
    do: Enum.count(page.receipts, &(&1.week_start == page.week_start))

  defp open_line(%{open_days: 0}), do: gettext("every dinner planned")

  defp open_line(%{open_days: days}),
    do: ngettext("%{count} open day counted", "%{count} open days counted", days)

  defp average_line(%{average: nil}), do: gettext("no weeks yet")

  defp average_line(page) do
    paid =
      for week <- page.weeks, week.paid, week.week_start != page.week_start, do: week.week_start

    case Enum.map([List.first(paid), List.last(paid)], &Streams.week_number/1) do
      [one, one] -> gettext("week %{n}", n: one)
      [first, last] -> gettext("weeks %{first}–%{last}", first: first, last: last)
    end
  end

  defp sections_line(page) do
    first = Date.add(page.week_start, -21)

    gettext("Weeks %{first}–%{last} · %{amount} kr",
      first: Streams.week_number(first),
      last: Streams.week_number(page.week_start),
      amount: Money.format(sections_total(page.sections))
    )
  end

  defp sections_total(sections),
    do: Enum.reduce(sections, Decimal.new(0), &Decimal.add(&1.total, &2))

  defp share(amount, total) do
    if Decimal.eq?(total, 0),
      do: 0,
      else:
        amount
        |> Decimal.mult(100)
        |> Decimal.div(total)
        |> Decimal.round(0)
        |> Decimal.to_integer()
  end

  # "Mån 16 nov": a receipt's day, short enough for its column.
  defp short_date(date) do
    [day, month] = String.split(ToreWeb.Dates.day(date), " ", parts: 2)
    "#{String.slice(ToreWeb.Dates.weekday(date), 0, 3)} #{day} #{String.slice(month, 0, 3)}"
  end
end
