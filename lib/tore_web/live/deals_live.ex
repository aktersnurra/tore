defmodule ToreWeb.DealsLive do
  @moduledoc """
  Erbjudanden: this week's offers on things the household buys anyway, first what the meals
  call for, then what it usually buys, then by department what nobody has sorted yet, the rest
  folded away (ui.md, "Erbjudanden"). Everything is read from `Tore.Deals.page/3`. It's a stall: a
  tap puts a thing in the bag, which is this week's list, and a tap on its label takes out again
  what was put there from here.
  """
  use ToreWeb, :live_view

  alias Tore.{Deals, Money, Shop, Streams}
  alias Tore.Deals.Deal
  alias Tore.Pantry.Icons
  alias Tore.Recipes.Ingredient
  alias ToreWeb.{Look, Rooms}

  @impl true
  def mount(_params, _session, socket),
    do:
      {:ok,
       socket
       |> assign(
         store_url: "",
         store_error: nil,
         adding_store: false,
         removed: nil,
         reading_stores: false,
         put: %{}
       )
       |> load()}

  defp load(socket) do
    today = Tore.Clock.today()
    week = Streams.monday(today)
    page = Deals.page(socket.assigns.current_scope, week, today)
    logos = Map.new(page.stores, &{&1.store.store.name, &1.store.store.logo})
    icons = Tore.Kitchen.icons(socket.assigns.current_scope, Enum.map(entries(page), & &1.name))
    list = Streams.shop_list(socket.assigns.current_scope, week)
    {:ok, %{items: items}} = Shop.load_list(socket.assigns.current_scope, list)

    assign(socket,
      week: week,
      page: page,
      logos: logos,
      icons: icons,
      to_buy: Enum.count(items, fn {_id, item} -> !item.checked end)
    )
  end

  defp entries(page), do: page |> groups() |> Enum.flat_map(&elem(&1, 1))

  # The name comes from the page, not the click, so only a deal shown can be added.
  @impl true
  def handle_event("add", %{"id" => id}, socket) do
    %{page: page, week: week, current_scope: scope} = socket.assigns
    id = String.to_integer(id)

    case Enum.find(entries(page), &(&1.deal.id == id)) do
      nil ->
        {:noreply, socket}

      entry ->
        user_id = socket.assigns[:current_user] && socket.assigns.current_user.id

        {:ok, events} =
          Shop.add_item(scope, Streams.shop_list(scope, week), entry.name, nil, nil, user_id,
            deal_id: entry.deal.id
          )

        put = for %{item_id: item_id} <- events, into: socket.assigns.put, do: {id, item_id}
        {:noreply, socket |> assign(put: put) |> load()}
    end
  end

  # What was put in the bag here comes out again; what was on the list already is left alone.
  def handle_event("take_out", %{"id" => id}, socket) do
    %{put: put, week: week, current_scope: scope, current_user: user} = socket.assigns
    {item_id, put} = Map.pop(put, String.to_integer(id))

    if item_id,
      do: {:ok, _} = Shop.remove_item(scope, Streams.shop_list(scope, week), item_id, user.id)

    {:noreply, socket |> assign(put: put) |> load()}
  end

  # A store just added is read at once, in the background, and a toast says what came of it.
  def handle_event("add_store", %{"url" => url}, socket) do
    scope = socket.assigns.current_scope

    case Deals.add_store(scope, url) do
      {:ok, household_store} ->
        {:noreply,
         socket
         |> assign(store_url: "", store_error: nil, adding_store: false)
         |> load()
         |> start_async({:read_store, household_store.id}, fn ->
           Deals.read_store_now(scope, household_store)
         end)}

      {:error, :unsupported_store} ->
        {:noreply,
         assign(socket, store_url: url, store_error: gettext("Tore can't read that store yet"))}

      {:error, %Ecto.Changeset{}} ->
        {:noreply,
         assign(socket, store_url: url, store_error: gettext("That store is already added"))}
    end
  end

  # The morning's read, now: every store switched on.
  def handle_event("read_stores", _, %{assigns: %{reading_stores: true}} = socket),
    do: {:noreply, socket}

  def handle_event("read_stores", _, socket) do
    scope = socket.assigns.current_scope

    {:noreply,
     socket
     |> assign(reading_stores: true)
     |> start_async(:read_stores, fn -> Deals.read_stores_now(scope) end)}
  end

  def handle_event("open_store_form", _, socket),
    do: {:noreply, assign(socket, adding_store: true)}

  def handle_event("close_store_form", _, socket),
    do: {:noreply, assign(socket, adding_store: false, store_error: nil)}

  def handle_event("toggle_store", %{"id" => id}, socket) do
    _ = Deals.toggle_scraping(socket.assigns.current_scope, String.to_integer(id))
    {:noreply, load(socket)}
  end

  def handle_event("remove_store", %{"id" => id}, socket) do
    case Deals.remove_store(socket.assigns.current_scope, String.to_integer(id)) do
      {:ok, removed} -> {:noreply, socket |> assign(removed: removed) |> load()}
      {:error, :not_found} -> {:noreply, load(socket)}
    end
  end

  def handle_event("undo", _params, %{assigns: %{removed: %{} = removed}} = socket) do
    # Someone else at home may have hung it up again already.
    _ = Deals.restore_store(socket.assigns.current_scope, removed)
    {:noreply, socket |> assign(removed: nil) |> load()}
  end

  def handle_event("undo", _params, socket), do: {:noreply, socket}
  def handle_event("dismiss_undo", _params, socket), do: {:noreply, assign(socket, removed: nil)}

  @impl true
  def handle_async(:read_stores, result, socket) do
    socket =
      case result do
        {:ok, {:ok, count}} ->
          put_flash(
            socket,
            :info,
            ngettext(
              "Read your stores: %{count} offer this week.",
              "Read your stores: %{count} offers this week.",
              count
            )
          )

        {:ok, {:error, {:unread, names}}} ->
          put_flash(
            socket,
            :error,
            gettext("Tore couldn't read %{stores} just now.", stores: Enum.join(names, ", "))
          )

        {:exit, _reason} ->
          put_flash(socket, :error, gettext("Tore couldn't read the stores just now."))
      end

    {:noreply, socket |> assign(reading_stores: false) |> load()}
  end

  def handle_async({:read_store, id}, result, socket) do
    socket = load(socket)

    store =
      Enum.find_value(socket.assigns.page.stores, gettext("the store"), fn %{store: hs} ->
        hs.id == id && hs.store.name
      end)

    socket =
      case result do
        {:ok, {:ok, 0}} ->
          put_flash(
            socket,
            :error,
            gettext("Tore read %{store} but found no offers this week.", store: store)
          )

        {:ok, {:ok, count}} ->
          put_flash(
            socket,
            :info,
            ngettext(
              "Found %{count} offer at %{store}.",
              "Found %{count} offers at %{store}.",
              count,
              store: store
            )
          )

        _failed ->
          put_flash(
            socket,
            :error,
            gettext("Tore couldn't read %{store} just now. It tries again every morning.",
              store: store
            )
          )
      end

    {:noreply, socket}
  end

  # What's in the stall, in order, without what there's nothing of: `{group, entries}`, where a
  # group is one of `Tore.Deals.page/3`'s or a section of the store.
  defp groups(page) do
    first = for group <- [:meals, :usual, :maybe], do: {group, page[group]}
    last = for group <- [:others, :not_for_us, :home], do: {group, page[group]}
    sections = for {section, entries} <- page.sections, do: {{:section, section}, entries}

    Enum.reject(first ++ sections ++ last, fn {_group, entries} -> entries == [] end)
  end

  @impl true
  def render(assigns) do
    assigns = assign(assigns, groups: groups(assigns.page))

    ~H"""
    <Layouts.app flash={@flash} socket={@socket} current_user={@current_user}>
      <.page>
        <.place thing={:deals} title={gettext("Offers")}>
          <p>{week_line(@week)}</p>
          <p data-role="headline" class="place-says">{headline(@page)}</p>
          <p :if={sub = sub_line(@page)}>{sub}</p>
          <a :if={@groups != []} href="#stores" class="from-stores press-soft">
            <.store_mark
              :for={%{store: hs} <- @page.stores}
              name={hs.store.name}
              logo={hs.store.logo}
            />
            {ngettext("From %{count} store", "From %{count} stores", length(@page.stores))}
          </a>
        </.place>

        <Rooms.stall :if={@groups != []} class="is-red">
          <:sign :for={{group, _entries} <- signs(@groups)} to={"group-#{group_role(group)}"}>
            <.food name={sign_picture(group)} class="size-9" />
            <span>{group_label(group)}</span>
          </:sign>
          <.group
            :for={{group, entries} <- @groups}
            group={group}
            entries={entries}
            logos={@logos}
            icons={@icons}
            put={@put}
          />
        </Rooms.stall>
        <Rooms.stall :if={@groups == []} class="is-red is-bare">
          <.stores
            stores={@page.stores}
            url={@store_url}
            error={@store_error}
            adding={@adding_store}
            reading={@reading_stores}
          />
        </Rooms.stall>
        <div :if={@groups != []} class="stall-foot">
          <.stores
            stores={@page.stores}
            url={@store_url}
            error={@store_error}
            adding={@adding_store}
            reading={@reading_stores}
          />
          <.link navigate={~p"/shop"} data-role="to-shop" class="foot-bag press">
            <.thing name={:shop} />
            <span id={"to-buy-#{@to_buy}"} class="bag-label settle">
              {gettext("%{count} to buy", count: @to_buy)}
            </span>
          </.link>
        </div>
      </.page>
      <.undo_bar
        :if={@removed}
        text={gettext("%{store} is taken down.", store: @removed.store.name)}
        on_undo="undo"
        on_dismiss="dismiss_undo"
      />
    </Layouts.app>
    """
  end

  attr :stores, :list, required: true
  attr :url, :string, required: true
  attr :error, :string, default: nil
  attr :adding, :boolean, default: false
  attr :reading, :boolean, default: false, doc: "the stores are being read now"

  # The stores Tore reads offers from, each a sign that hangs by the stall and is turned to open or
  # shut.
  defp stores(assigns) do
    ~H"""
    <section id="stores" data-role="stores" class="store-signs">
      <header :if={@stores != []}>
        <h2 class="t-head">{gettext("Stores")}</h2>
        <p>{gettext("Tore reads their offers every morning.")}</p>
      </header>
      <div class="signs">
        <div
          :for={%{store: hs, deals: count} <- @stores}
          data-role="store"
          class={["store-sign", !hs.scrape_enabled && "is-shut"]}
        >
          <.store_mark name={hs.store.name} logo={hs.store.logo} class="size-10 text-[1.1rem]" />
          <b>{hs.store.name}</b>
          <span class="num">
            {if hs.scrape_enabled,
              do: ngettext("%{count} offer", "%{count} offers", count),
              else: gettext("not read")}
          </span>
          <button
            type="button"
            role="switch"
            aria-checked={to_string(hs.scrape_enabled)}
            aria-label={gettext("Read offers from %{store}", store: hs.store.name)}
            phx-click="toggle_store"
            phx-value-id={hs.id}
            class="turn-sign press"
          >
            {if hs.scrape_enabled, do: gettext("Open"), else: gettext("Shut")}
          </button>
          <button
            type="button"
            phx-click="remove_store"
            phx-value-id={hs.id}
            aria-label={gettext("Remove %{store}", store: hs.store.name)}
            class="unhook press"
          >
            <.icon name="ph-x" class="size-4" />
          </button>
        </div>
        <button
          :if={@stores != [] and not @adding and is_nil(@error)}
          type="button"
          data-role="add-store"
          phx-click="open_store_form"
          class="store-sign is-blank press"
        >
          <.icon name="ph-plus" class="size-7" />
          <b>{gettext("Add a store")}</b>
        </button>
        <form
          :if={@stores == [] or @adding or @error}
          id="store-form"
          phx-submit="add_store"
          class="store-sign is-form settle"
        >
          <b>{gettext("Link to a store's offers")}</b>
          <.field
            id="store-url"
            type="url"
            name="url"
            value={@url}
            placeholder="https://www.ica.se/erbjudanden/…"
            aria-label={gettext("Link to a store's offers")}
            errors={List.wrap(@error)}
            phx-mounted={@adding && JS.focus()}
            phx-keydown={@stores != [] && "close_store_form"}
            phx-key="Escape"
            required
            enterkeyhint="done"
          />
          <button type="submit" class="pill pill-lamp press">{gettext("Add")}</button>
        </form>
      </div>
      <button
        :if={@stores != []}
        type="button"
        phx-click="read_stores"
        disabled={@reading}
        data-role="read-stores"
        class="press pill disabled:opacity-60"
      >
        <.icon
          name="ph-arrows-clockwise"
          class={["size-4", @reading && "motion-safe:animate-spin"]}
        />
        {if @reading, do: gettext("Fetching…"), else: gettext("Fetch now")}
      </button>
    </section>
    """
  end

  attr :group, :atom, required: true
  attr :entries, :list, required: true
  attr :logos, :map, required: true, doc: "each store's logo, by its name"
  attr :icons, :map, required: true, doc: "the pictures of what the household knows, by key"
  attr :put, :map, required: true

  # What's for them stands on the shelves, and what nobody has sorted yet; the rest is in crates
  # under them until it's asked for.
  defp group(assigns) do
    assigns =
      assign(assigns,
        role: "group-#{group_role(assigns.group)}",
        crate?: assigns.group in [:others, :not_for_us, :home]
      )

    ~H"""
    <Rooms.wares
      id={@role}
      data-role={@role}
      label={group_label(@group)}
      count={length(@entries)}
      tint={group_tint(@group)}
      crate={@crate?}
      class={@group == :home && "is-tags"}
    >
      <.deal
        :for={{entry, i} <- Enum.with_index(@entries)}
        entry={entry}
        i={i}
        logos={@logos}
        icon={picture(entry, @icons)}
        put?={Map.has_key?(@put, entry.deal.id)}
      />
    </Rooms.wares>
    """
  end

  # A sign to each department, once there are more than are seen at a glance.
  defp signs(groups) do
    signs = Enum.filter(groups, fn {group, _entries} -> group == :home or is_tuple(group) end)
    if length(signs) > 4, do: signs, else: []
  end

  defp sign_picture({:section, section}), do: section |> to_string() |> Icons.for_category()
  defp sign_picture(:home), do: "battery"

  defp group_role({:section, section}), do: group_role(section)
  defp group_role(group), do: group |> to_string() |> String.replace("_", "-")

  # What it looks like: as the household's own does, or by the product's name, or as what else is in
  # its department when that's near enough, not a carrot for a pomegranate. A box holds anything.
  defp picture(%{deal: %Deal{section: "home"}}, _icons), do: "box"

  defp picture(%{name: name, deal: %Deal{section: section, product_name: product}}, icons) do
    {pick, _category} = Map.get(icons, Ingredient.to_key(name), {nil, nil})

    if(pick && Icons.known?(pick), do: Icons.shown(pick, nil, name)) || Icons.guess(product) ||
      if(section in ~w(meat fish deli bread frozen), do: Icons.for_category(section))
  end

  defp group_label({:section, section}), do: Look.section_label(section)
  defp group_label(:meals), do: gettext("For this week's meals")
  defp group_label(:usual), do: gettext("Things you usually buy")
  defp group_label(:maybe), do: gettext("Might be for you")
  defp group_label(:others), do: gettext("Other offers")
  defp group_label(:not_for_us), do: gettext("Not for you")
  defp group_label(:home), do: gettext("Not groceries")

  defp group_tint({:section, section}), do: Look.section_tint(section)
  defp group_tint(:meals), do: "orange"
  defp group_tint(:usual), do: "green"
  defp group_tint(:maybe), do: "blue"
  defp group_tint(_group), do: "grey"

  attr :entry, :map, required: true
  attr :i, :integer, required: true
  attr :logos, :map, required: true
  attr :icon, :string, default: nil
  attr :put?, :boolean, required: true

  # What it is, with its price on a sign and its name on the shelf's edge. On the list, only the shape
  # of it is left on the shelf and its label is crossed out.
  defp deal(assigns) do
    # A store's "Präst®, Herrgård®" is a mouthful.
    assigns = assign(assigns, says: String.replace(assigns.entry.deal.product_name, "®", ""))

    ~H"""
    <li data-role="deal" class={["ware", @entry.on_list? && "is-in"]} style={"--i: #{@i}"}>
      <button
        type="button"
        phx-click={if(@entry.on_list?, do: "take_out", else: "add")}
        phx-value-id={@entry.deal.id}
        data-role={if(@entry.on_list?, do: "on-list", else: "add-deal")}
        data-flies={!@entry.on_list?}
        disabled={@entry.on_list? and not @put?}
        aria-label={
          cond do
            @put? -> gettext("Take %{name} off the list", name: @entry.name)
            @entry.on_list? -> gettext("%{name}, on the list", name: @entry.name)
            true -> gettext("Put %{name} on the list", name: @entry.name)
          end
        }
      >
        <.food name={@icon || "bag"} class="ware-food" />
        <span :if={@entry.on_list?} class="ware-in">{gettext("On the list")}</span>
        <span class="shelf-price">
          <span class="price num">{Deal.tag(@entry.deal)}</span>
          <b data-role="deal-name" style={"--l: #{Look.longest_word(@says)}"}>{@says}</b>
          <small :if={@entry.meal}>
            {gettext("for %{meal}", meal: @entry.meal)}
          </small>
          <small :if={@entry.deal.size && !@entry.meal} class="num">{@entry.deal.size}</small>
          <small :if={was = was(@entry.deal)} class="num">
            {gettext("usually %{price}", price: was)}
          </small>
          <small>
            <.store_mark
              :for={{logo, [name | _]} <- Enum.group_by(@entry.stores, &@logos[&1])}
              name={name}
              logo={logo}
            />
            {ends(@entry.deal.valid_until) || only_at(@entry.stores, @logos)}
          </small>
          <small :if={ends(@entry.deal.valid_until) && only_at(@entry.stores, @logos)}>
            {only_at(@entry.stores, @logos)}
          </small>
        </span>
      </button>
    </li>
    """
  end

  defp headline(%{stores: []}), do: gettext("Offers from the stores you shop at")

  defp headline(%{saving: saving} = page) do
    cond do
      groups(page) == [] ->
        gettext("No offers in yet")

      Decimal.gt?(saving, 0) ->
        gettext("Save around %{amount} kr on things you buy anyway", amount: Money.format(saving))

      true ->
        gettext("Nothing you usually buy is on offer this week")
    end
  end

  defp sub_line(%{stores: []}),
    do: gettext("Add a link to a store or its offers below, and Tore reads them every morning.")

  defp sub_line(page),
    do: if(groups(page) == [], do: gettext("Tore reads the stores' offers every morning."))

  # The regular price, per item when the offer is for several. One by weight is by the same weight as
  # the offer.
  defp was(%{regular_price: nil}), do: nil
  defp was(%{regular_price: regular, quantity: q}) when q > 1, do: "#{Money.price(regular)}/st"

  defp was(%{regular_price: regular, price_unit: unit}) when unit in ["kg", "l"],
    do: Money.price(regular)

  defp was(%{regular_price: regular}), do: Money.tag(regular)

  # An offer runs the week out, as the page says at the top; one that doesn't says when it ends: a
  # day within the week by its name, one after it by its date.
  defp ends(nil), do: nil

  defp ends(date) do
    sunday = Tore.Clock.today() |> Streams.monday() |> Date.add(6)

    case Date.compare(date, sunday) do
      :eq -> nil
      :lt -> gettext("until %{day}", day: weekday(date))
      :gt -> gettext("until %{day}", day: "#{date.day}/#{date.month}")
    end
  end

  # What tells two stores of a chain apart, when only one of them has it; the logo says the rest.
  defp only_at([store | _] = stores, logos) do
    alike = for {name, logo} <- logos, logo == logos[store], do: name
    if logos[store] && length(alike) > length(stores), do: Enum.map_join(stores, ", ", &town/1)
  end

  @chain_words ~w(ICA Maxi Stormarknad Supermarket Kvantum Nära Coop Stora Willys Hemköp Lidl)

  defp town(store) do
    case String.split(store) -- @chain_words do
      [] -> store
      words -> Enum.join(words, " ")
    end
  end

  defp weekday(date),
    do: date |> ToreWeb.Dates.weekday() |> String.slice(0, 3) |> String.downcase()

  defp week_line(week_start) do
    gettext("Week %{n} · %{range}",
      n: Streams.week_number(week_start),
      range: ToreWeb.Dates.range(week_start, Date.add(week_start, 6))
    )
  end

  attr :name, :string, required: true
  attr :logo, :string, default: nil
  attr :class, :any, default: nil

  # A store's logo, from its own site; its first letter until Tore has read the page.
  defp store_mark(assigns) do
    ~H"""
    <img
      :if={@logo}
      src={@logo}
      alt=""
      class={["store-i", @class]}
      loading="lazy"
      referrerpolicy="no-referrer"
    />
    <span :if={!@logo} class={["store-i", @class]} aria-hidden="true">{initial(@name)}</span>
    """
  end

  defp initial(nil), do: "?"
  defp initial(name), do: name |> String.first() |> String.upcase()
end
