defmodule ToreWeb.ShopLive do
  use ToreWeb, :live_view

  require Logger

  on_mount {ToreWeb.Live.Auth, :hears_runs}

  alias Tore.Shop
  alias Phoenix.PubSub

  def mount(_params, session, socket) do
    week_start = Tore.Streams.monday(Tore.Clock.today())
    scope = socket.assigns.current_scope
    list_id = Tore.Streams.shop_list(scope, week_start)

    if connected?(socket) do
      PubSub.subscribe(Tore.PubSub, Shop.topic(scope))
    end

    {:ok, grocery_state} = Shop.load_list(scope, list_id)
    user_id = Map.get(session, "user_id")

    {:ok,
     assign(socket,
       week_start: week_start,
       week_number: Tore.Streams.week_number(week_start),
       list_id: list_id,
       grocery_state: grocery_state,
       offers_gone: offers_gone(scope, grocery_state),
       offers_to_add: offers_to_add(scope, week_start),
       user_id: user_id,
       export_text: nil,
       item_sheet: nil,
       undo: nil,
       spending: ToreWeb.Spending.load(scope),
       section_order: Shop.Walk.order(scope),
       scanning: false,
       scanner: nil,
       making_list: false
     )
     |> ToreWeb.PiReply.init()
     |> assign_dinners()
     |> allow_upload(:receipt_photo,
       # What the model reads; an iPhone's camera sends JPEG to a web page, not HEIC. A PDF (a
       # receipt a shop mailed) goes as pictures of its pages.
       accept: ~w(.jpg .jpeg .png .webp .pdf),
       max_entries: 1,
       max_file_size: 10_000_000,
       auto_upload: true,
       progress: &handle_progress/3
     )}
  end

  # pi reads the receipt in the person's chat and logs it (`log_receipt`); the spending updates when
  # it does, and what pi says shows in the note.
  def handle_progress(:receipt_photo, %{done?: true} = entry, socket) do
    {mime, bytes} =
      consume_uploaded_entry(socket, entry, fn %{path: path} ->
        # Some browsers leave the type empty; the name the upload accepted says it.
        {:ok, {MIME.from_path(entry.client_name), File.read!(path)}}
      end)

    images = if Tore.Pdf.pdf?(bytes), do: Tore.Pdf.pages(bytes), else: {:ok, [{mime, bytes}]}

    case images do
      {:ok, images} ->
        socket =
          ToreWeb.PiReply.ask(
            socket,
            "From the Shop screen: a receipt, as a photo or the pages of a PDF. Log it, then " <>
              "check_off what it bought from this week's list.",
            gettext("Reading the receipt…"),
            images: images
          )

        {:noreply, assign(socket, scanning: socket.assigns.pi_working != nil)}

      {:error, _reason} ->
        {:noreply,
         put_flash(socket, :error, gettext("Tore couldn't open that PDF. Try a photo of it."))}
    end
  end

  def handle_progress(:receipt_photo, _entry, socket), do: {:noreply, socket}

  # A tick that went through: the item is put away at home, and gone from the list. Ångra takes
  # both back.
  def handle_event("toggle_item", %{"item_id" => id}, socket) do
    %{current_scope: scope, list_id: list_id, user_id: user_id} = socket.assigns

    case Shop.tick(scope, list_id, id, user_id) do
      {:ok, bought} ->
        name = socket.assigns.grocery_state.items[id].name
        text = gettext("%{name} put away at home", name: name)
        {:noreply, assign(socket, undo: %{bought: bought, text: text})}

      {:error, :not_on_list} ->
        {:noreply, socket}
    end
  end

  # From the item's sheet, or a swipe (`id`); Ångra puts it back as it was.
  def handle_event("remove_item", %{"item_id" => id}, socket), do: remove(socket, id)
  def handle_event("remove_item", %{"id" => id}, socket), do: remove(socket, id)

  def handle_event("undo", _params, %{assigns: %{undo: %{bought: bought}}} = socket) do
    :ok = Shop.take_back(socket.assigns.current_scope, bought, socket.assigns.user_id)
    {:noreply, assign(socket, undo: nil)}
  end

  def handle_event("undo", _params, %{assigns: %{undo: %{item: item}}} = socket) do
    %{current_scope: scope, list_id: list_id, user_id: user_id} = socket.assigns
    {:ok, _} = Shop.put_back(scope, list_id, item, user_id)
    {:noreply, assign(socket, undo: nil)}
  end

  def handle_event("undo", _params, socket), do: {:noreply, socket}
  def handle_event("dismiss_undo", _params, socket), do: {:noreply, assign(socket, undo: nil)}

  # The amount typed in the sheet, as "3 st" or "500 g"; anything else leaves it as it was.
  def handle_event("set_amount", %{"item_id" => id, "amount" => text}, socket) do
    %{current_scope: scope, list_id: list_id, user_id: user_id} = socket.assigns

    with {:ok, quantity, unit} <- Shop.parse_amount(text) do
      {:ok, _} = Shop.set_quantity(scope, list_id, id, quantity, unit, user_id)
    end

    {:noreply, assign(socket, item_sheet: nil)}
  end

  # − and + in an item's sheet: a step at a time, never below one step. No amount counts as one.
  def handle_event("step_amount", %{"by" => by}, %{assigns: %{item_sheet: item}} = socket)
      when item != nil do
    %{current_scope: scope, list_id: list_id, user_id: user_id} = socket.assigns
    step = amount_step(item)

    quantity =
      (item.quantity || Decimal.new(1))
      |> Decimal.add(Decimal.mult(step, String.to_integer(by)))
      |> Decimal.max(step)

    {:ok, _} = Shop.set_quantity(scope, list_id, item.id, quantity, item.unit, user_id)
    {:noreply, assign(socket, item_sheet: %{item | quantity: quantity})}
  end

  # Kept though its offer is gone: the list stops asking.
  def handle_event("keep_item", %{"item_id" => id}, socket) do
    %{current_scope: scope, list_id: list_id, user_id: user_id} = socket.assigns
    {:ok, _} = Shop.keep_item(scope, list_id, id, user_id)
    {:noreply, socket}
  end

  def handle_event("export_list", _params, socket) do
    case Shop.export_list(socket.assigns.current_scope, socket.assigns.list_id) do
      {:ok, text} -> {:noreply, assign(socket, export_text: text)}
      _ -> {:noreply, socket}
    end
  end

  def handle_event("clear_export", _params, socket) do
    {:noreply, assign(socket, export_text: nil)}
  end

  # One field: "2 l mjölk" is read into an amount, a unit and the name.
  def handle_event("add_item", %{"name" => line}, socket) do
    {name, quantity, unit} = Shop.parse_line(line)

    if name != "" do
      Shop.add_item(
        socket.assigns.current_scope,
        socket.assigns.list_id,
        name,
        quantity,
        unit,
        socket.assigns.user_id
      )
    end

    {:noreply, push_event(socket, "reset_form", %{id: "add-item"})}
  end

  # The list from the week's dinners, without what's at home. No model is asked.
  def handle_event("make_list", _params, socket) do
    scope = socket.assigns.current_scope

    ToreWeb.Background.run(
      fn -> Tore.Capture.Dispatch.generate_shopping_list_from_plan(nil, %{scope: scope}) end,
      &{:list_made, &1}
    )

    {:noreply, assign(socket, making_list: true)}
  end

  def handle_event("open_item_sheet", %{"item_id" => id}, socket) do
    case Map.get(socket.assigns.grocery_state.items, id) do
      nil -> {:noreply, socket}
      item -> {:noreply, assign(socket, item_sheet: item)}
    end
  end

  def handle_event("close_item_sheet", _params, socket) do
    {:noreply, assign(socket, item_sheet: nil)}
  end

  def handle_event("item_command", %{"command" => command}, socket) when command != "" do
    item = socket.assigns.item_sheet

    message =
      "From the Shop screen, about \"#{item.name}\" on this week's shopping list: #{command}"

    {:noreply,
     socket
     |> assign(item_sheet: nil)
     |> ToreWeb.PiReply.ask(message, gettext("Going through the list…"))}
  end

  def handle_event("item_command", _params, socket), do: {:noreply, socket}

  def handle_event("dismiss_pi_reply", _params, socket),
    do: {:noreply, ToreWeb.PiReply.dismiss(socket)}

  def handle_event("validate_upload", _params, socket), do: {:noreply, socket}

  def handle_event("move_receipt_week", %{"id" => id}, socket) do
    # The chip's id carries the week, so the moved receipt's chip settles in with its new one.
    _ = Tore.Costs.move_receipt_week(socket.assigns.current_scope, String.to_integer(id))
    {:noreply, reload_spending(socket)}
  end

  # The barcode scanner: a line per pack scanned, newest first, each with Undo.
  def handle_event("open_scanner", _params, socket),
    do: {:noreply, assign(socket, scanner: %{lines: [], asking: nil, busy: false, camera: :ok})}

  def handle_event("close_scanner", _params, socket), do: {:noreply, assign(socket, scanner: nil)}

  def handle_event("scanned", _params, %{assigns: %{scanner: %{busy: true}}} = socket),
    do: {:noreply, socket}

  def handle_event("scanned", %{"code" => code}, socket), do: {:noreply, scan(socket, code, [])}

  def handle_event("name_product", %{"name" => name}, socket) do
    case {socket.assigns.scanner.asking, String.trim(name)} do
      {nil, _} -> {:noreply, socket}
      {_code, ""} -> {:noreply, socket}
      {code, name} -> {:noreply, scan(socket, code, name: name)}
    end
  end

  def handle_event("undo_scan", %{"id" => id}, socket) do
    %{scanner: scanner, current_scope: scope} = socket.assigns

    case Enum.find(scanner.lines, &(&1.id == id)) do
      %{undone: false} = line ->
        :ok = undo(scope, socket.assigns, line)
        lines = Enum.map(scanner.lines, &if(&1.id == id, do: %{&1 | undone: true}, else: &1))
        {:noreply, assign(socket, scanner: %{scanner | lines: lines})}

      _ ->
        {:noreply, socket}
    end
  end

  # The scanner says what its camera did, so the log shows why a phone's stayed black.
  def handle_event("scanner_failed", params, socket) do
    Logger.warning("Scanner failed: #{params["reason"]}; #{params["detail"]}")
    {:noreply, update(socket, :scanner, &(&1 && %{&1 | camera: :failed}))}
  end

  def handle_event("scanner_stuck", %{"detail" => detail}, socket) do
    Logger.warning("Scanner still starting after 10 s: #{detail}")
    {:noreply, socket}
  end

  def handle_info({:pi, _session, event}, socket) do
    socket = ToreWeb.PiReply.event(socket, event)

    {:noreply,
     assign(socket, scanning: socket.assigns.scanning and socket.assigns.pi_working != nil)}
  end

  def handle_info({:list_made, %{error: true, text: text}}, socket),
    do: {:noreply, socket |> assign(making_list: false) |> put_flash(:error, text)}

  def handle_info({:list_made, _bubble}, socket),
    do: {:noreply, assign(socket, making_list: false)}

  def handle_info({:events, _events}, socket) do
    scope = socket.assigns.current_scope
    {:ok, grocery_state} = Shop.load_list(scope, socket.assigns.list_id)

    {:noreply,
     assign(socket,
       grocery_state: grocery_state,
       offers_gone: offers_gone(scope, grocery_state)
     )}
  end

  def handle_info({:run_changed, %{status: :reverted, surface: :shop}}, socket),
    do: {:noreply, put_flash(socket, :info, gettext("Undone."))}

  # A receipt saved or undone anywhere changes the month's spending.
  def handle_info({:run_changed, _run}, socket), do: {:noreply, reload_spending(socket)}

  def handle_info({:scanned, _code, _result}, %{assigns: %{scanner: nil}} = socket),
    do: {:noreply, socket}

  def handle_info({:scanned, code, result}, socket) do
    scanner = %{socket.assigns.scanner | busy: false, asking: nil}

    scanner =
      case result do
        {:ok, %{change: change, name: name} = done} ->
          line = %{id: Ecto.UUID.generate(), change: change, name: name, undone: false, ref: done}
          %{scanner | lines: [line | scanner.lines]}

        {:error, :unknown_product} ->
          %{scanner | asking: code}

        {:error, :not_a_barcode} ->
          scanner

        {:error, _} ->
          line = %{id: Ecto.UUID.generate(), change: :failed, name: nil, undone: false, ref: nil}
          %{scanner | lines: [line | scanner.lines]}
      end

    {:noreply, assign(socket, scanner: scanner)}
  end

  defp scan(socket, code, opts) do
    %{current_scope: scope, list_id: list_id, user_id: user_id} = socket.assigns

    ToreWeb.Background.run(
      fn -> Tore.Pantry.Scan.scan(scope, list_id, code, [user_id: user_id] ++ opts) end,
      &{:scanned, code, &1}
    )

    update(socket, :scanner, &%{&1 | busy: true})
  end

  # A pack put in the pantry is taken out again; a ticked item is unticked, as on the list.
  defp undo(scope, _assigns, %{change: :added, ref: %{run_id: run_id}}) do
    {:ok, _} = Tore.Harness.Runs.revert(scope, run_id)
    :ok
  end

  defp undo(scope, assigns, %{change: :ticked, ref: %{item_id: item_id}}) do
    {:ok, _} = Shop.uncheck_item(scope, assigns.list_id, item_id, assigns.user_id)
    :ok
  end

  # Which dinner each item is for, from the week's plan: "for Tuesday's tacos".
  defp assign_dinners(socket) do
    %{current_scope: scope, week_start: week_start} = socket.assigns
    assign(socket, dinners: Shop.meals_for(scope, week_start, Tore.Clock.today()))
  end

  # The unticked items whose offer the store withdrew before they were bought.
  defp offers_gone(scope, %{items: items}) do
    deal_ids = for {_id, %{checked: false, deal_id: id}} <- items, id, do: id
    withdrawn = Tore.Deals.withdrawn(scope, deal_ids)

    for {id, %{checked: false, deal_id: deal}} <- items,
        deal in withdrawn,
        into: MapSet.new(),
        do: id
  end

  # Things on offer that the week's meals call for or the household usually buys, not on the
  # list yet: one per name, though two stores have it.
  defp offers_to_add(scope, week_start) do
    page = Tore.Deals.page(scope, week_start, Tore.Clock.today())

    (page.meals ++ page.usual)
    |> Enum.reject(& &1.on_list?)
    |> Enum.uniq_by(& &1.name)
    |> length()
  end

  defp reload_spending(socket),
    do: assign(socket, spending: ToreWeb.Spending.load(socket.assigns.current_scope))

  def render(assigns) do
    items =
      assigns.grocery_state.items
      |> sorted_items()
      |> then(&Shop.annotate_with_pantry_belief(assigns.current_scope, &1))

    # Ticked items are bought and put away: only what's left is shown.
    {unchecked, _ticked} = Enum.split_with(items, &(!&1.checked))
    groups = group_by_section(unchecked, assigns.section_order)

    assigns =
      assign(assigns,
        groups: groups,
        total: length(items),
        unchecked_count: length(unchecked)
      )

    ~H"""
    <Layouts.app
      flash={@flash}
      socket={@socket}
      current_user={@current_user}
    >
      <.page max_width={:xl}>
        <.top_bar>
          <:actions :if={@total > 0}>
            <.page_menu id="shop-menu">
              <.menu_item menu="shop-menu" icon="ph-file-text" event="export_list">
                {gettext("Show as text")}
              </.menu_item>
            </.page_menu>
          </:actions>
        </.top_bar>

        <header class="pt-1">
          <.page_icon icon="ph-shopping-cart-duotone" tint="green" />
          <h1 class="t-display mt-3">{gettext("Shop")}</h1>
          <p class="num mt-1 text-[color:var(--muted)]" style="font-size: 15px;">
            {gettext("%{count} left · week %{week}", count: @unchecked_count, week: @week_number)}
          </p>
          <%!-- What's at home and what's on offer, a tap from the list. Offers say when something
               they buy is on offer and not on the list yet; a phone has room for the number only,
               and the label says what it counts. --%>
          <div class="mt-3 flex flex-wrap gap-2">
            <.link navigate={~p"/pantry"} data-role="to-pantry" class="pill press">
              <span class="ph-house-simple-duotone text-[color:var(--tag-orange-ink)]"></span>
              {gettext("At home")}
            </.link>
            <.link
              navigate={~p"/deals"}
              data-role="to-deals"
              aria-label={
                @offers_to_add > 0 &&
                  gettext("Offers, %{count} not on the list", count: @offers_to_add)
              }
              class="pill press"
            >
              <span class="ph-tag-duotone text-[color:var(--tag-red-ink)]"></span>
              {gettext("Offers")}
              <span :if={@offers_to_add > 0} class="num font-normal text-[color:var(--muted)]">
                ·
                <span class="sm:hidden">{@offers_to_add}</span><span class="hidden sm:inline">{gettext("%{count} not on the list", count: @offers_to_add)}</span>
              </span>
            </.link>
          </div>
        </header>

        <%!-- On a laptop the list is one column and what was spent the other. --%>
        <div class="lg:grid lg:grid-cols-[minmax(0,1fr)_minmax(0,380px)] lg:items-start lg:gap-x-16">
          <div class="min-w-0">
            <%!-- A receipt being read shows by its button instead. --%>
            <ToreWeb.PiReply.pi_reply reply={@pi_reply} working={!@scanning && @pi_working} />

            <%!-- One line, where the thumb starts: "2 l mjölk" is read as two litres of milk. Enter
             (and the phone's Go key) adds; cleared after, focus kept. The scanner sits at its end
             while it's empty, and send takes its place once something is typed. --%>
            <div class="sticky top-0 z-10 -mx-4 mt-3 bg-[var(--bg)] px-4">
              <form
                id="add-item"
                phx-submit="add_item"
                class="pb-2"
              >
                <.field
                  id="add-item-name"
                  name="name"
                  placeholder={gettext("Add, e.g. 2 l milk")}
                  aria-label={gettext("Add to the list")}
                  autocomplete="off"
                  required
                  send={gettext("Add")}
                  enterkeyhint="go"
                >
                  <:leading>
                    <.icon name="ph-plus" class="size-5 shrink-0 text-[color:var(--muted)]" />
                  </:leading>
                  <:trailing>
                    <button
                      type="button"
                      data-role="scan"
                      phx-click="open_scanner"
                      aria-label={gettext("Scan what you bought")}
                      class="icon-btn press -mr-2 shrink-0"
                    >
                      <.icon name="ph-barcode" class="size-5" />
                    </button>
                  </:trailing>
                </.field>
              </form>
            </div>

            <div
              :if={@export_text}
              class="rise-in mt-4 rounded-[var(--r-xl)] bg-[var(--surface)] p-4"
            >
              <div class="mb-2 flex items-center justify-between">
                <span class="section-label">{gettext("The list as text")}</span>
                <.icon_button icon="ph-x" label={gettext("Close")} phx-click="clear_export" />
              </div>
              <textarea
                readonly
                aria-label={gettext("The list as text")}
                class="w-full resize-none bg-transparent text-[var(--text)] focus:outline-none"
                style="font-size: var(--t-meta);"
                rows="6"
              ><%= @export_text %></textarea>
            </div>

            <div :if={@total == 0} class="pt-8 pb-2">
              <p class="t-head">{gettext("Nothing to buy")}</p>
              <p
                :if={@dinners == %{}}
                class="mt-1.5 text-[color:var(--muted)]"
                style="font-size: 15px;"
              >
                {gettext("Add what you need above, or plan some dinners and the list makes itself.")}
              </p>
              <p
                :if={@dinners != %{}}
                class="mt-1.5 text-[color:var(--muted)]"
                style="font-size: 15px;"
              >
                {gettext("The week's dinners are planned. The list leaves out what's at home.")}
              </p>
              <button
                :if={@dinners != %{}}
                type="button"
                phx-click="make_list"
                disabled={@making_list}
                data-role="make-list"
                class="pill pill-lamp press mt-5"
              >
                <.icon
                  name={if @making_list, do: "ph-arrows-clockwise", else: "ph-list-bullets"}
                  class={@making_list && "motion-safe:animate-spin"}
                />
                {if @making_list, do: gettext("Making the list…"), else: gettext("Make the list")}
              </button>
            </div>

            <%!-- The store's sections, each a tinted tag that folds its rows away. On a wide screen they
                 run down two columns in the store's order, each section kept whole. --%>
            <div class="xl:columns-2 xl:gap-x-10">
              <section
                :for={{section, section_items} <- @groups}
                class="break-inside-avoid pt-4"
              >
                <.group_head
                  id={"items-#{section}"}
                  label={ToreWeb.Look.section_label(section)}
                  tint={ToreWeb.Look.section_tint(section)}
                  count={length(section_items)}
                />
                <ul id={"items-#{section}"} class="pl-6" phx-hook=".Tick">
                  <.item_row
                    :for={item <- section_items}
                    item={item}
                    offer_gone={item.id in @offers_gone}
                    dinner={dinner_line(@dinners, item)}
                  />
                </ul>
              </section>
            </div>
          </div>

          <div class="min-w-0 lg:sticky lg:top-4 lg:[&>section]:mt-3">
            <ToreWeb.Spending.spending
              spending={@spending}
              scanning={@scanning}
              upload={@uploads.receipt_photo}
            />
          </div>
        </div>
      </.page>

      <.scanner :if={@scanner} scanner={@scanner} />

      <%!-- Grocery item object sheet (long-press) --%>
      <.bottom_sheet :if={@item_sheet} id="item-sheet" on_close="close_item_sheet">
        <div class="flex items-center gap-2 px-5 pb-1">
          <span class="t-head min-w-0 flex-1 truncate">{@item_sheet.name}</span>
          <button
            type="button"
            phx-click="remove_item"
            phx-value-item_id={@item_sheet.id}
            data-role="sheet-remove"
            class="press -mr-3 h-11 shrink-0 rounded-[var(--r-pill)] px-3 font-semibold text-[color:var(--danger)] hover:bg-[var(--danger-soft)]"
          >
            {gettext("Remove")}
          </button>
        </div>

        <%!-- − and + by a step, or type an amount and save it: the thumb can do either. --%>
        <div class="px-5 pt-3">
          <div class="flex items-center gap-2">
            <button
              type="button"
              phx-click="step_amount"
              phx-value-by="-1"
              data-role="less"
              aria-label={gettext("One less")}
              disabled={!can_step_down?(@item_sheet)}
              class="press grid size-12 shrink-0 place-items-center rounded-[var(--r-pill)] bg-[var(--sunken)] disabled:opacity-40"
            >
              <.icon name="ph-minus" class="size-5" />
            </button>
            <form
              id="item-amount"
              phx-submit="set_amount"
              phx-value-item_id={@item_sheet.id}
              class="min-w-0 flex-1"
            >
              <.field
                id="item-amount-field"
                name="amount"
                value={qty_label(@item_sheet)}
                placeholder={gettext("How much?")}
                aria-label={gettext("How much?")}
                autocomplete="off"
                enterkeyhint="done"
                send={gettext("Save")}
                class="num"
              />
            </form>
            <button
              type="button"
              phx-click="step_amount"
              phx-value-by="1"
              data-role="more"
              aria-label={gettext("One more")}
              class="press grid size-12 shrink-0 place-items-center rounded-[var(--r-pill)] bg-[var(--sunken)]"
            >
              <.icon name="ph-plus" class="size-5" />
            </button>
          </div>
          <form phx-submit="item_command" class="mt-3">
            <.field
              id="item-command"
              name="command"
              autocomplete="off"
              placeholder={gettext("Anything about this item…")}
              aria-label={gettext("Anything about this item…")}
              send={gettext("Send")}
              enterkeyhint="send"
            />
          </form>
        </div>
      </.bottom_sheet>
      <.undo_bar :if={@undo} text={@undo.text} on_undo="undo" on_dismiss="dismiss_undo" />
      <script :type={Phoenix.LiveView.ColocatedHook} name=".Tick">
        // Ticking an item checks it where it stands, as Reminders does: for a moment a second
        // tap takes the tick back, then the row folds away and is put away at home (Ångra on the
        // line below takes that back). Each row waits on its own, so several can be ticked in a row.
        // The waiting look is set at once and also through this.js(), which applies it a frame
        // later but keeps it through a patch from another tick.
        export default {
          mounted() {
            this.waiting = new Map()
            this.onClick = (e) => {
              const target = e.target.closest("[data-tick]")
              const row = target?.closest(".tick-row")
              if (!row) return
              e.stopPropagation()
              e.preventDefault()
              const id = target.dataset.tick
              if (this.waiting.has(id)) {
                clearTimeout(this.waiting.get(id))
                this.waiting.delete(id)
                this.pending(row, false)
                return
              }
              this.pending(row, true)
              this.waiting.set(id, setTimeout(() => this.tick(id), 2500))
            }
            this.el.addEventListener("click", this.onClick, true)
          },
          pending(row, on) {
            row.classList.toggle("is-pending", on)
            on ? this.js().addClass(row, "is-pending") : this.js().removeClass(row, "is-pending")
          },
          tick(id) {
            this.waiting.delete(id)
            const row = document.getElementById(`item-${id}`)
            const still = matchMedia("(prefers-reduced-motion: reduce)").matches
            if (row) {
              this.pending(row, false)
              if (!still) row.classList.add("is-ticking")
            }
            setTimeout(() => this.pushEvent("toggle_item", {item_id: id}), still ? 0 : 300)
          },
          destroyed() {
            this.el.removeEventListener("click", this.onClick, true)
            this.waiting.forEach((timer) => clearTimeout(timer))
          }
        }
      </script>
    </Layouts.app>
    """
  end

  attr :scanner, :map, required: true

  # The camera fills the top of the sheet; each pack scanned gets a line under it, with Undo.
  defp scanner(assigns) do
    ~H"""
    <.bottom_sheet id="scanner-sheet" on_close="close_scanner">
      <h2 class="t-head px-5 pb-3">{gettext("Scan what you unpack")}</h2>

      <div
        id="scanner"
        phx-hook="Scanner"
        phx-update="ignore"
        data-state="starting"
        class="scanner-view relative mx-5 aspect-[4/3] overflow-hidden rounded-[var(--r-xl)] bg-black"
      >
        <video class="size-full object-cover" playsinline muted autoplay></video>
        <p class="scanner-tap absolute inset-0 items-center justify-center text-[15px] font-semibold text-white">
          {gettext("Tap to start the camera")}
        </p>
        <div class="scanner-frame pointer-events-none absolute inset-x-[12%] top-1/2 h-[34%] -translate-y-1/2 rounded-[var(--r-lg)]">
        </div>
      </div>

      <p
        class="mx-5 mt-3 min-h-[1.5em] text-[15px] text-[color:var(--muted)]"
        role="status"
        aria-live="polite"
      >
        <%= cond do %>
          <% @scanner.camera == :failed -> %>
            <span class="text-[color:var(--danger)]">
              {gettext("Tore can't use the camera. Allow it for this site, or add items by name.")}
            </span>
          <% @scanner.busy -> %>
            <span class="inline-flex items-center gap-2">
              <.icon name="ph-arrows-clockwise" class="size-4 motion-safe:animate-spin" />
              {gettext("Looking it up…")}
            </span>
          <% true -> %>
            {gettext("Hold a barcode in the frame.")}
        <% end %>
      </p>

      <form
        :if={@scanner.asking}
        id="scanner-name"
        phx-submit="name_product"
        class="rise-in mx-5 mt-3"
      >
        <label for="scanner-name-input" class="block text-[15px] font-semibold">
          {gettext("Tore doesn't know this code. What is it?")}
        </label>
        <div class="mt-2">
          <.field
            id="scanner-name-input"
            name="name"
            autocomplete="off"
            required
            placeholder={gettext("Name")}
            enterkeyhint="done"
          />
          <button type="submit" class="sr-only">{gettext("Save")}</button>
        </div>
      </form>

      <ul id="scanner-lines" class="menu-lines mx-5 mt-2 overflow-y-auto">
        <li
          :for={line <- @scanner.lines}
          id={"scan-#{line.id}"}
          class={["rise-in flex min-h-[52px] items-center gap-3 py-2", line.undone && "opacity-50"]}
        >
          <.icon
            name={if line.change == :failed, do: "ph-warning-circle", else: "ph-check"}
            class={[
              "size-5 shrink-0",
              if(line.change == :failed,
                do: "text-[color:var(--danger)]",
                else: "text-[color:var(--done)]"
              )
            ]}
          />
          <span class="min-w-0 flex-1 text-[15px]">{scan_line(line)}</span>
          <button
            :if={line.change != :failed and not line.undone}
            type="button"
            phx-click="undo_scan"
            phx-value-id={line.id}
            class="press h-11 px-2 text-[15px] font-semibold text-[color:var(--accent-ink)]"
          >
            {gettext("Undo")}
          </button>
        </li>
      </ul>
    </.bottom_sheet>
    """
  end

  defp scan_line(%{undone: true}), do: gettext("Undone.")

  defp scan_line(%{change: :added, name: name}),
    do: gettext("%{name} is in the pantry", name: name)

  defp scan_line(%{change: :ticked, name: name}),
    do: gettext("%{name} ticked off the list", name: name)

  defp scan_line(%{change: :failed}), do: gettext("Couldn't look that code up. Try again.")

  attr :item, :map, required: true
  attr :dinner, :string, default: nil
  attr :offer_gone, :boolean, default: false, doc: "its offer was withdrawn before it was bought"

  # Ticking draws the check, waits a moment for a second tap, then folds the row away (the
  # `.Tick` hook tells the server after); with reduced motion it goes at once.
  defp item_row(assigns) do
    ~H"""
    <li
      id={"item-#{@item.id}"}
      phx-hook="Swipe"
      data-swipe-event="remove_item"
      data-id={@item.id}
      data-name={@item.name}
      class="tick-row relative overflow-hidden"
    >
      <%!-- What a swipe left does, shown as the row slides over it --%>
      <span
        data-swipe-label
        aria-hidden="true"
        class="absolute inset-y-0 right-0 flex items-center gap-1.5 pr-4 font-semibold text-[color:var(--danger)] opacity-0"
        style="font-size: 15px;"
      >
        <.icon name="ph-trash" class="size-5" /> {gettext("Remove")}
      </span>
      <div
        id={"item-body-#{@item.id}"}
        data-swipe-body
        phx-hook="LongPress"
        data-long-press-event="open_item_sheet"
        data-item-id={@item.id}
        data-item-name={@item.name}
        class="relative flex min-h-[56px] flex-wrap items-center gap-x-3 bg-[var(--bg)] py-1.5 sm:min-h-[44px]"
      >
        <button
          type="button"
          role="checkbox"
          aria-checked="false"
          aria-label={@item.name}
          phx-click="toggle_item"
          phx-value-item_id={@item.id}
          data-tick={@item.id}
          class="press tick-box"
        >
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M5.5 12.5l4.2 4.2L18.5 8" /></svg>
        </button>
        <button
          type="button"
          phx-click="toggle_item"
          phx-value-item_id={@item.id}
          data-tick={@item.id}
          class="press press-soft min-w-0 flex-1 text-left"
        >
          <span class="tick-name block truncate text-[17px] text-[var(--text)] sm:text-[15.5px]">
            <span :if={Map.get(@item, :pantry_belief)} class="mr-1 text-[color:var(--muted)]">?</span>{@item.name}
          </span>
          <span
            :if={Map.get(@item, :pantry_belief)}
            class="mt-0.5 block text-[color:var(--muted)]"
            style="font-size: var(--t-micro);"
          >
            {pantry_belief_hint(@item.pantry_belief, @item.pantry_last_seen_at)}
          </span>
          <span
            :if={@dinner && !Map.get(@item, :pantry_belief)}
            data-role="for-dinner"
            class="mt-0.5 block truncate text-[color:var(--muted)]"
            style="font-size: var(--t-micro);"
          >
            {@dinner}
          </span>
          <span
            :if={Map.get(@item, :basic) && !@dinner && !Map.get(@item, :pantry_belief)}
            data-role="basic"
            class="mt-0.5 block text-[color:var(--muted)]"
            style="font-size: var(--t-micro);"
          >
            {gettext("Basic")}
          </span>
        </button>
        <%!-- The amount opens the item's sheet, to change it or take the item off; an item with
             none shows … there, so every row has one. On a phone it's a pill the thumb can find. --%>
        <button
          type="button"
          phx-click="open_item_sheet"
          phx-value-item_id={@item.id}
          data-role="amount"
          aria-label={gettext("Change %{name}", name: @item.name)}
          class="press group -mr-1 flex h-11 shrink-0 items-center text-[color:var(--muted)] tabular-nums hover:text-[color:var(--text)]"
        >
          <span class="flex h-9 min-w-11 items-center justify-center rounded-[var(--r-pill)] bg-[var(--sunken)] px-3 text-[15px] sm:bg-transparent sm:px-2 sm:text-[length:var(--t-meta)] sm:group-hover:bg-[var(--sunken)]">
            <%= if qty_label(@item) != "" do %>
              {qty_label(@item)}
            <% else %>
              <.icon name="ph-dots-three" class="size-5" />
            <% end %>
          </span>
        </button>
        <div
          :if={@offer_gone}
          data-role="deal-gone"
          class="settle flex w-full items-center gap-2 pb-1 pl-9"
          style="font-size: var(--t-meta);"
        >
          <span class="min-w-0 flex-1 text-[color:var(--muted)]">
            {gettext("The offer is gone. Keep it?")}
          </span>
          <button
            type="button"
            phx-click="keep_item"
            phx-value-item_id={@item.id}
            data-role="keep"
            class="press pill phx-click-loading:opacity-60"
          >
            {gettext("Keep")}
          </button>
          <button
            type="button"
            phx-click="remove_item"
            phx-value-item_id={@item.id}
            data-role="remove"
            class="press pill phx-click-loading:opacity-60"
          >
            {gettext("Remove")}
          </button>
        </div>
      </div>
    </li>
    """
  end

  defp dinner_line(dinners, item) do
    case dinners[Tore.Recipes.Ingredient.to_key(item.name)] do
      nil ->
        nil

      %{date: date, title: title} ->
        dish = lowercase_first(title)

        if date == Tore.Clock.today(),
          do: gettext("for tonight's %{dish}", dish: dish),
          else:
            gettext("for %{day} %{dish}", day: ToreWeb.Dates.weekday_possessive(date), dish: dish)
    end
  end

  # A dish named inside a sentence: "Tacos" reads "tacos" there.
  defp lowercase_first(<<first::utf8, rest::binary>>),
    do: String.downcase(<<first::utf8>>) <> rest

  defp sorted_items(items) do
    items
    |> Map.values()
    |> Enum.sort_by(fn i -> {i.checked, String.downcase(i.name || "")} end)
  end

  # Sections in the order the household walks its store (`Tore.Shop.Walk`).
  defp group_by_section(items, order) do
    grouped = Enum.group_by(items, &(Map.get(&1, :section) || :other))

    order
    |> Enum.filter(&Map.has_key?(grouped, &1))
    |> Enum.map(fn section ->
      {section, Enum.sort_by(grouped[section], &String.downcase(&1.name))}
    end)
  end

  defp remove(socket, id) do
    %{current_scope: scope, list_id: list_id, user_id: user_id} = socket.assigns

    case Map.get(socket.assigns.grocery_state.items, id) do
      nil ->
        {:noreply, assign(socket, item_sheet: nil)}

      item ->
        {:ok, _} = Shop.remove_item(scope, list_id, id, user_id)

        {:noreply,
         assign(socket,
           item_sheet: nil,
           undo: %{item: item, text: gettext("%{name} removed", name: item.name)}
         )}
    end
  end

  defp amount_step(%{unit: unit}), do: Shop.amount_step(unit)

  defp can_step_down?(%{quantity: nil}), do: false

  defp can_step_down?(%{quantity: quantity} = item),
    do: Decimal.gt?(quantity, amount_step(item))

  defp qty_label(%{quantity: nil, unit: nil}), do: ""
  defp qty_label(%{quantity: nil, unit: unit}), do: unit
  defp qty_label(%{quantity: qty, unit: nil}), do: format_decimal(qty)
  defp qty_label(%{quantity: qty, unit: unit}), do: "#{format_decimal(qty)} #{unit}"

  defp format_decimal(%Decimal{} = d) do
    if Decimal.integer?(d),
      do: Decimal.to_string(Decimal.normalize(d)),
      else: Decimal.to_string(d)
  end

  defp format_decimal(other), do: to_string(other)

  defp pantry_belief_hint(:confirmed, last_seen),
    do: gettext("confirmed at home%{when}", when: last_seen_suffix(last_seen))

  defp pantry_belief_hint(:probable, last_seen),
    do: gettext("probably at home%{when}", when: last_seen_suffix(last_seen))

  defp pantry_belief_hint(:uncertain, last_seen),
    do: gettext("unknown%{when}", when: last_seen_suffix(last_seen))

  defp pantry_belief_hint(_, _), do: ""

  defp last_seen_suffix(nil), do: ""

  defp last_seen_suffix(%DateTime{} = ts) do
    days = DateTime.diff(DateTime.utc_now(), ts, :day)

    cond do
      days < 1 -> gettext(", last confirmed today")
      days == 1 -> gettext(", last confirmed yesterday")
      true -> gettext(", last confirmed %{n} days ago", n: days)
    end
  end
end
