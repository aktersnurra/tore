defmodule ToreWeb.Rooms do
  @moduledoc """
  What the places outside the kitchen's own scene are furnished with (ui.md, "The rooms"): a shelf
  that things stand on, the coins in a jar. Drawn here as SVG and set out by `assets/css/rooms.css`.
  """
  use Phoenix.Component
  use Gettext, backend: ToreWeb.Gettext

  alias Phoenix.LiveView.JS

  slot :inner_block, required: true
  attr :class, :any, default: nil
  attr :rest, :global

  @doc "A wooden shelf on the wall, with what stands on it."
  def shelf(assigns) do
    ~H"""
    <div class={["shelf", @class]} {@rest}>
      {render_slot(@inner_block)}
      <span class="plank" aria-hidden="true"></span>
    </div>
    """
  end

  slot :inner_block, required: true

  slot :sign, doc: "a sign hung from the awning, to go to one kind of wares by" do
    attr :to, :string, required: true, doc: "the wares' `id`"
  end

  attr :class, :any, default: nil

  @doc """
  A market stall: an awning, and under it the shelves with the wares (`wares/1`). The awning's edge
  and the signs that hang from it stay in sight however far down the shelves you are.
  """
  def stall(assigns) do
    ~H"""
    <div class={["market", @class]}>
      <div class="market-top">
        <span class="market-awning" aria-hidden="true"></span>
        <nav
          :if={@sign != []}
          id="signs"
          phx-hook="Signs"
          data-role="signs"
          class="aisles"
          aria-label={gettext("Departments")}
        >
          <a :for={sign <- @sign} href={"#at-#{sign.to}"}>{render_slot(sign)}</a>
        </nav>
      </div>
      {render_slot(@inner_block)}
    </div>
    """
  end

  attr :id, :string, required: true
  attr :label, :string, required: true
  attr :count, :integer, required: true
  attr :tint, :string, required: true, doc: "one of the tags' colours"
  attr :crate, :boolean, default: false, doc: "in a crate with its lid on until it's opened"
  attr :class, :any, default: nil
  attr :rest, :global
  slot :inner_block, required: true, doc: "each a `li.ware`"

  @doc "A stall's shelves of one kind of wares, under its sign; or a crate of them."
  def wares(assigns) do
    # The lids of the crates stay where they are, side by side, and what's in the open one lies under
    # them (rooms.css): so it's the lid that is the place to go to.
    ~H"""
    <section
      id={!@crate && "at-#{@id}"}
      class={["wares", @crate && "is-crate", @class]}
      style={"--n: #{max(@count, 2)}; --rows: #{rows(@count)}"}
      {@rest}
    >
      <h2 id={@crate && "at-#{@id}"}>
        <button
          type="button"
          phx-click={@id |> toggle() |> shut_others(@crate && @id)}
          aria-expanded={to_string(!@crate)}
          aria-controls={@id}
          data-role="group-head"
          class={["wares-sign press-soft", "tag-#{@tint}"]}
        >
          {@label}
          <span class="num">{@count}</span>
          <span class="ph-caret-down wares-caret" aria-hidden="true"></span>
        </button>
      </h2>
      <ul id={@id} class={["wares-shelves", @crate && "hidden"]}>{render_slot(@inner_block)}</ul>
    </section>
    """
  end

  defp toggle(id) do
    JS.toggle(to: "##{id}", display: "grid")
    |> JS.toggle_attribute({"aria-expanded", "true", "false"})
  end

  # One crate is open at a time.
  defp shut_others(js, id) when is_binary(id) do
    js
    |> JS.hide(to: ".is-crate > .wares-shelves:not(##{id})")
    |> JS.set_attribute({"aria-expanded", "false"},
      to: ".is-crate .wares-sign:not([aria-controls=#{id}])"
    )
  end

  defp shut_others(js, _shelves), do: js

  # On a phone a kind of wares is pulled past sideways, on more shelves the more there is of it.
  defp rows(count) when count > 24, do: 3
  defp rows(count) when count > 8, do: 2
  defp rows(_count), do: 1

  # The jar's inside, in the drawing's own units.
  @floor 118
  @row 8.4
  # Six coins in one row and five in the next.
  @a_row 5.5
  @full 58

  @doc "How much one coin is, in kronor, for the fullest jar to hold `most`."
  @spec coin_value(Decimal.t()) :: pos_integer()
  def coin_value(most) do
    most = Decimal.to_float(most)
    Enum.find([10, 25, 50, 100, 200, 500, 1000], 2000, &(most / &1 <= @full))
  end

  attr :coins, :integer, required: true, doc: "coins in it"
  attr :coming, :integer, default: 0, doc: "coins still expected, drawn as empty rings"
  attr :line, :any, default: nil, doc: "the mark on the glass, in coins"
  attr :line_label, :string, default: nil, doc: "what the mark is, written over it"
  attr :falling, :boolean, default: false, doc: "its coins drop in as the page arrives"
  attr :class, :any, default: nil

  @doc "A glass jar of coins, each worth the same (`coin_value/1`), so its height is an amount."
  def jar(assigns) do
    assigns =
      assign(assigns,
        spots: spots(assigns.coins + assigns.coming),
        mark: assigns.line && height(assigns.line)
      )

    ~H"""
    <svg viewBox="0 0 100 128" class={["jar", @class]} aria-hidden="true">
      <ellipse cx="50" cy="123" rx="40" ry="4" fill="#14255c" opacity=".18" />
      <path
        d="M22 15h56v6c0 4 14 6 14 18v72c0 8-5 12-12 12H20c-7 0-12-4-12-12V39c0-12 14-14 14-18z"
        fill="#fff"
        opacity=".55"
      />
      <g :for={{{x, y}, i} <- Enum.with_index(@spots)}>
        <g :if={i < @coins} class={@falling && "drop"} style={@falling && "--n: #{i}"}>
          <circle cx={x} cy={y + 0.9} r="6.5" fill="#b8790b" />
          <circle cx={x} cy={y} r="6.3" fill="#f2b705" />
          <circle cx={x} cy={y} r="4.3" fill="none" stroke="#ffe27a" stroke-width="1.3" />
        </g>
        <circle
          :if={i >= @coins}
          cx={x}
          cy={y}
          r="5.8"
          fill="#fff"
          fill-opacity=".5"
          stroke="#b8790b"
          stroke-width="1"
          stroke-dasharray="2.4 2"
        />
      </g>
      <g :if={@mark}>
        <path d={"M8 #{@mark}h84"} stroke="#c5281a" stroke-width="2.6" stroke-dasharray="5 3" />
        <text :if={@line_label} class="bud-l" x="50" y={@mark - 4} text-anchor="middle">
          {@line_label}
        </text>
      </g>
      <path
        d="M22 15h56v6c0 4 14 6 14 18v72c0 8-5 12-12 12H20c-7 0-12-4-12-12V39c0-12 14-14 14-18z"
        fill="none"
        stroke="#7fb3a4"
        stroke-width="2.4"
      />
      <path d="M17 44c0-7 5-9 9-12" stroke="#fff" stroke-width="4" stroke-linecap="round" fill="none" />
      <path d="M16.500 54v34" stroke="#fff" stroke-width="4" stroke-linecap="round" opacity=".85" />
      <rect x="18" y="8" width="64" height="9" rx="4" fill="#fff" opacity=".8" />
      <rect
        x="18"
        y="8"
        width="64"
        height="9"
        rx="4"
        fill="none"
        stroke="#7fb3a4"
        stroke-width="2.400"
      />
    </svg>
    """
  end

  defp height(coins), do: Float.round(@floor - 5.5 - coins / @a_row * @row, 1)

  # Where each coin lies: rows from the bottom up, the last one heaped in the middle.
  defp spots(count) do
    0
    |> Stream.iterate(&(&1 + 1))
    |> Stream.flat_map(fn row ->
      n = if rem(row, 2) == 0, do: 6, else: 5

      for i <- 0..(n - 1) do
        x = 50 + (i - (n - 1) / 2) * 12.6
        {abs(x - 50), {wobble(x, row, i, 1.1), wobble(@floor - 6.5 - row * @row, i, row, 0.9)}}
      end
      |> Enum.sort()
      |> Enum.map(&elem(&1, 1))
    end)
    |> Enum.take(count)
  end

  # Nobody stacks coins by the ruler, but the same jar looks the same every time.
  defp wobble(at, a, b, by), do: Float.round(at + (rem(a * 7 + b * 13, 5) - 2) / 2 * by, 1)
end
