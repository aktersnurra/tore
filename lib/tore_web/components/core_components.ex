defmodule ToreWeb.CoreComponents do
  @moduledoc """
  What every page is made of: notices, icons, buttons, fields, sheets and tabs. The things in the
  kitchen are in `ToreWeb.Things` and `ToreWeb.Look`.
  """
  use Phoenix.Component
  use Gettext, backend: ToreWeb.Gettext

  alias Phoenix.LiveView.JS

  @doc """
  Renders flash notices.

  ## Examples

      <.flash kind={:info} flash={@flash} />
      <.flash kind={:info} phx-mounted={show("#flash")}>Welcome Back!</.flash>
  """
  attr :id, :string, doc: "the optional id of flash container"
  attr :flash, :map, default: %{}, doc: "the map of flash messages to display"
  attr :title, :string, default: nil
  attr :kind, :atom, values: [:info, :error], doc: "used for styling and flash lookup"
  attr :rest, :global, doc: "the arbitrary HTML attributes to add to the flash container"

  slot :inner_block, doc: "the optional inner block that renders the flash message"

  def flash(assigns) do
    assigns = assign_new(assigns, :id, fn -> "flash-#{assigns.kind}" end)

    ~H"""
    <div
      :if={msg = render_slot(@inner_block) || Phoenix.Flash.get(@flash, @kind)}
      id={@id}
      phx-click={JS.push("lv:clear-flash", value: %{key: @kind}) |> hide("##{@id}")}
      role="alert"
      phx-hook={if @kind == :info, do: "AutoDismiss"}
      class="fixed inset-x-0 bottom-[calc(env(safe-area-inset-bottom)+5.5rem)] z-50 flex justify-center px-4 lg:bottom-6 lg:left-[var(--rail)]"
      {@rest}
    >
      <div class={[
        "rise-in flex w-full max-w-md cursor-pointer items-start gap-3 rounded-[var(--r-lg)] px-4 py-3.5 shadow-[var(--shadow-pop)]",
        @kind == :info && "bg-[var(--text)] text-[color:var(--bg)]",
        @kind == :error && "bg-[var(--danger-soft)] text-[color:var(--text)]"
      ]}>
        <.icon
          :if={@kind == :info}
          name="ph-check-circle-fill"
          class="pop size-5 shrink-0 mt-px"
        />
        <.icon
          :if={@kind == :error}
          name="ph-warning-circle"
          class="size-5 shrink-0 mt-px text-[color:var(--danger)]"
        />
        <div class="flex-1 min-w-0 font-medium" style="font-size: 0.9375rem; line-height: 1.35;">
          <p :if={@title} class="font-semibold mb-0.5">{@title}</p>
          <p>{msg}</p>
        </div>
        <button type="button" class="group shrink-0 cursor-pointer" aria-label={gettext("close")}>
          <.icon name="ph-x" class="size-4 opacity-50 group-hover:opacity-80" />
        </button>
      </div>
    </div>
    """
  end

  @doc """
  The undo line: what was just done and Ångra, fixed above the tab bar where a flash shows, so
  it's in the same place whatever was done. `on_undo` puts it back; tapping the line elsewhere,
  or a few seconds, lets it go (`on_dismiss`). A sheet opened meanwhile lies over it.
  """
  attr :text, :string, required: true
  attr :on_undo, :string, required: true
  attr :on_dismiss, :string, required: true

  def undo_bar(assigns) do
    ~H"""
    <div
      id="undo-bar"
      role="status"
      phx-click={@on_dismiss}
      phx-hook="AutoDismiss"
      data-ms="7000"
      class="fixed inset-x-0 bottom-[calc(env(safe-area-inset-bottom)+5.5rem)] z-40 flex justify-center px-4 lg:bottom-6 lg:left-[var(--rail)]"
    >
      <div class="rise-in flex w-full max-w-md items-center gap-3 rounded-[var(--r-lg)] bg-[var(--text)] py-1.5 pr-1.5 pl-4 text-[color:var(--bg)] shadow-[var(--shadow-pop)]">
        <span class="min-w-0 flex-1 truncate font-medium" style="font-size: 0.9375rem;">{@text}</span>
        <button
          type="button"
          phx-click={@on_undo}
          class="word-btn press text-[color:var(--bg)]!"
        >
          {gettext("Undo")}
        </button>
      </div>
    </div>
    """
  end

  @doc """
  Renders a [Phosphor icon](https://phosphoricons.com): `ph-NAME` (regular), `ph-NAME-fill` or
  `ph-NAME-duotone`. The icon takes the text colour; size it with width and height classes.

  Only the icons the app uses are kept, under `assets/vendor/phosphor`, and the plugin in
  `assets/vendor/phosphor.js` bundles them into app.css. Write the full name as a literal so
  Tailwind finds it.

  ## Examples

      <.icon name="ph-x" />
      <.icon name="ph-arrows-clockwise" class="ml-1 size-3 motion-safe:animate-spin" />
  """
  attr :name, :string, required: true
  attr :class, :any, default: "size-4"

  def icon(assigns) do
    ~H"""
    <span class={[@name, @class]} />
    """
  end

  ## JS Commands

  def show(js \\ %JS{}, selector) do
    JS.show(js,
      to: selector,
      time: 300,
      transition:
        {"transition-all ease-out duration-300",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95",
         "opacity-100 translate-y-0 sm:scale-100"}
    )
  end

  def hide(js \\ %JS{}, selector) do
    JS.hide(js,
      to: selector,
      time: 200,
      transition:
        {"transition-all ease-in duration-200", "opacity-100 translate-y-0 sm:scale-100",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"}
    )
  end

  # ----------------------------------------------------------------------
  # Design system primitives — see SPEC_FEAT_ui-redesign.md
  # ----------------------------------------------------------------------

  @doc ~S"""
  Page container.

      <.page>...</.page>
  """
  slot :inner_block, required: true

  def page(assigns) do
    ~H"""
    <div class="mx-auto w-full max-w-6xl">
      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc ~S"""
  Button: a pill, written by hand. Variant: :primary (the page's one main action, default),
  :secondary, :ghost.

      <.button>Save</.button>
      <.button variant={:ghost} phx-click="cancel">Cancel</.button>
  """
  attr :variant, :atom, values: [:primary, :secondary, :ghost], default: :primary
  attr :type, :string, default: "button"
  attr :full, :boolean, default: false

  attr :rest, :global,
    include: ~w(phx-click phx-value-id href disabled form name value phx-disable-with)

  slot :inner_block, required: true

  def button(assigns) do
    ~H"""
    <button
      type={@type}
      class={[
        "pill press disabled:pointer-events-none disabled:opacity-40",
        @variant == :primary && "pill-lamp",
        @variant == :ghost && "pill-quiet",
        @full && "w-full"
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  @doc ~S"""
  Square 2.75rem icon button.

      <.icon_button icon="ph-x" label="Close" phx-click="close" />
      <.icon_button icon="ph-plus" label="Add" type="submit" />
  """
  attr :icon, :string, required: true
  attr :label, :string, required: true
  attr :type, :string, values: ~w(button submit), default: "button"
  attr :rest, :global, include: ~w(phx-click phx-value-id href)

  def icon_button(assigns) do
    ~H"""
    <button
      type={@type}
      class="press inline-flex items-center justify-center size-11 shrink-0 rounded-[var(--r-pill)] text-[color:var(--muted)] hover:bg-[var(--sunken)] hover:text-[var(--text)]"
      {@rest}
    >
      <.icon name={@icon} class="size-5" />
      <span class="sr-only">{@label}</span>
    </button>
    """
  end

  @doc ~S"""
  A sheet over the page: up from the bottom edge on a phone, a card in the middle on a laptop. Its
  title and its × are in the same place on every one, and on a phone it can be pulled down by its
  head (the `Sheet` hook, `assets/js/sheet.js`).

      <.bottom_sheet id="item-sheet" title={@item.name} on_close="close_item_sheet">…</.bottom_sheet>
  """
  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :on_close, :string, required: true
  attr :back, :string, default: nil, doc: "an event: a ‹ before the title that goes back a step"
  attr :class, :any, default: "px-5", doc: "classes for what's under the head"
  slot :inner_block, required: true

  def bottom_sheet(assigns) do
    ~H"""
    <div
      id={@id}
      class="fixed inset-0 z-50 flex items-end justify-center lg:items-center lg:p-6"
      phx-window-keydown={@on_close}
      phx-key="Escape"
    >
      <div class="scrim absolute inset-0 bg-[#27183f]/45" phx-click={@on_close}></div>
      <div
        id={"#{@id}-paper"}
        role="dialog"
        aria-modal="true"
        aria-labelledby={"#{@id}-title"}
        phx-hook="Sheet"
        tabindex="-1"
        class="sheet"
      >
        <header class="sheet-head">
          <button
            :if={@back}
            type="button"
            phx-click={@back}
            aria-label={gettext("Back")}
            class="sheet-btn press -ml-2"
          >
            <.icon name="ph-caret-left" class="size-5" />
          </button>
          <h2 id={"#{@id}-title"} class="t-head min-w-0 flex-1 truncate">{@title}</h2>
          <button
            type="button"
            phx-click={@on_close}
            aria-label={gettext("Close")}
            data-role="close-sheet"
            class="sheet-btn press"
          >
            <.icon name="ph-x" class="size-5" />
          </button>
        </header>
        <div class={["sheet-in", @class]}>{render_slot(@inner_block)}</div>
      </div>
    </div>
    """
  end

  @doc ~S"""
  A text field, the one way every field looks (the chat's own box aside): a box that's blue while
  typing in it, flashes green when `saved`, and is red with the reason under it when it has
  `errors`. Icons or buttons go inside the box, before or after the input.

  A field that sends something off (a link to read, a question for Tore) gives `send` the label of
  its send button: it then looks like the chat's box, with no border while typing and the return
  icon inside, grey until something is written. That button comes first in the form, so Enter
  sends. `busy` holds it while the last one is on its way.

      <.field name="name" label="Name" value={@name} saved={@just_saved} errors={List.wrap(@error)}>
        <:trailing><button type="submit">…</button></:trailing>
      </.field>

      <.field name="url" send={gettext("Get recipe")} enterkeyhint="go" />
  """
  attr :id, :string, default: nil
  attr :name, :string, required: true
  attr :value, :any, default: ""
  attr :type, :string, default: "text", doc: "an input type, or \"textarea\""
  attr :label, :string, default: nil
  attr :placeholder, :string, default: nil
  attr :errors, :list, default: []
  attr :saved, :boolean, default: false, doc: "just saved: the box flashes green"
  attr :send, :string, default: nil, doc: "the send button's label: a chat-style box that sends"
  attr :busy, :boolean, default: false, doc: "with `send`: sending, so it waits"
  attr :class, :any, default: nil, doc: "for the field as a whole, e.g. its width"
  attr :input_class, :any, default: nil, doc: "for the input inside the box"

  attr :rest, :global,
    include:
      ~w(required disabled autocomplete autocapitalize autofocus spellcheck inputmode enterkeyhint
         pattern step min max maxlength readonly rows form)

  slot :leading, doc: "an icon or button inside the box, before the input"
  slot :trailing, doc: "an icon or button inside the box, after the input"

  def field(assigns) do
    assigns = assign_new(assigns, :id, fn -> assigns.name end)

    ~H"""
    <div class={@class}>
      <label
        :if={@label}
        for={@id}
        class="mb-1.5 block text-[color:var(--muted)]"
        style="font-size: var(--t-meta); font-weight: 500;"
      >
        {@label}
      </label>
      <div class={[
        "field",
        @errors != [] && "field-invalid",
        @saved && "saved-flash",
        @type == "textarea" && "field-area",
        @send && "field-send"
      ]}>
        {render_slot(@leading)}
        <textarea
          :if={@type == "textarea"}
          id={@id}
          name={@name}
          placeholder={@placeholder}
          aria-invalid={@errors != [] && "true"}
          aria-describedby={@errors != [] && "#{@id}-error"}
          class={@input_class}
          {@rest}
        >{@value}</textarea>
        <input
          :if={@type != "textarea"}
          id={@id}
          name={@name}
          type={@type}
          value={@value}
          placeholder={@placeholder}
          aria-invalid={@errors != [] && "true"}
          aria-describedby={@errors != [] && "#{@id}-error"}
          class={@input_class}
          {@rest}
        />
        {render_slot(@trailing)}
        <button
          :if={@send}
          type="submit"
          data-role="send"
          aria-label={@send}
          title={@send}
          disabled={@busy}
          class="press -mr-2 grid size-9 shrink-0 place-items-center rounded-full text-[color:var(--muted)] hover:bg-[var(--sunken)] hover:text-[color:var(--text)]"
        >
          <.icon name="ph-arrow-elbow-down-left" class="size-5" />
        </button>
      </div>
      <p :if={@errors != []} id={"#{@id}-error"} role="alert" class="field-error settle">
        <.icon name="ph-warning-circle" class="mt-px size-4 shrink-0" />
        <span>{Enum.join(@errors, " ")}</span>
      </p>
    </div>
    """
  end

  @doc ~S"""
  One thing seen several ways (week or month, gallery or list): a track of words, or of icons with
  the word in a tooltip, and the open one lies on top. The caller handles `event` and says which is
  `active`.

      <.tabs items={[%{id: "week", label: "Week"}, ...]} active="week" event="set_view" />
  """
  attr :items, :list,
    required: true,
    doc: "maps with :id and :label, and :icon to show that instead"

  attr :active, :string, required: true
  attr :event, :string, default: "set_tab"
  attr :param, :string, default: "tab"

  def tabs(assigns) do
    ~H"""
    <div class="segs" role="tablist">
      <button
        :for={item <- @items}
        type="button"
        role="tab"
        phx-click={@event}
        {%{"phx-value-#{@param}" => item.id}}
        aria-selected={to_string(item.id == @active)}
        aria-label={item.label}
        title={item[:icon] && item.label}
        data-view={item.id}
        class="press"
      >
        <.icon :if={item[:icon]} name={item.icon} class="size-5" />
        <%= if !item[:icon] do %>
          {item.label}
        <% end %>
      </button>
    </div>
    """
  end
end
