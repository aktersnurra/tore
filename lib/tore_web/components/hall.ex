defmodule ToreWeb.Hall do
  @moduledoc """
  What hangs by the front door, which is where the settings are: the household's name plate, a key
  each on the rack, the embroidered cloth that says what's eaten, the meter that counts what Tore's
  thinking costs, the lamp, and the door out. `assets/css/rooms.css` hangs them up.
  """

  use Phoenix.Component

  attr :name, :string, required: true
  attr :tint, :integer, required: true, doc: "which of the tags' colours, counted round"
  attr :waiting, :boolean, default: false, doc: "it hasn't been picked up yet"
  attr :class, :any, default: nil

  @doc "A key on its ring, with its owner's first letter on the tag."
  def key(assigns) do
    ~H"""
    <svg
      viewBox="0 0 60 86"
      class={["key", "key-#{rem(@tint, 5)}", @waiting && "is-waiting", @class]}
      aria-hidden="true"
    >
      <circle cx="30" cy="13" r="9.500" fill="none" stroke="#9aa3b5" stroke-width="3" />
      <g transform="rotate(9 30 20)">
        <path
          d="M36 34h7v44l-3.500 4-3.500-4v-4l-6 0v-6h6v-5h-4v-6h4z"
          fill="#d9a520"
          stroke="#b98412"
          stroke-width="1"
        />
        <circle cx="39.500" cy="30" r="9.500" fill="#f4c22e" />
        <circle cx="39.500" cy="27" r="3.500" fill="#b98412" />
      </g>
      <g transform="rotate(-7 24 24)">
        <path class="key-tag" d="M17 24h14l6 8v38a5 5 0 0 1-5 5H16a5 5 0 0 1-5-5V32z" />
        <circle cx="24" cy="31" r="3" fill="#fff" />
        <text x="24" y="60" text-anchor="middle">{@name |> String.first() |> String.upcase()}</text>
      </g>
    </svg>
    """
  end

  attr :amount, :string, required: true
  attr :used, :float, required: true, doc: "of the month's limit, 0 to 1"

  @doc "An electricity meter: what's been used on its counter, and the needle towards the limit."
  def meter(assigns) do
    ~H"""
    <svg viewBox="0 0 160 170" class="ai-meter" aria-hidden="true">
      <path d="M22 60h116v84a12 12 0 0 1-12 12H34a12 12 0 0 1-12-12z" fill="#4c4660" />
      <path d="M22 132h116v12a12 12 0 0 1-12 12H34a12 12 0 0 1-12-12z" fill="#383249" />
      <circle cx="80" cy="72" r="64" fill="#8d96a8" />
      <circle cx="80" cy="70" r="60" fill="#c9d1de" />
      <circle cx="80" cy="70" r="53" fill="#fffdf6" />
      <path d="M40 74A40 40 0 0 1 120 74" fill="none" stroke="#e6dcee" stroke-width="8" />
      <path
        d="M40 74A40 40 0 0 1 120 74"
        fill="none"
        stroke={if @used >= 1, do: "#d3301b", else: "#1f9d6b"}
        stroke-width="8"
        pathLength="100"
        stroke-dasharray={"#{round(min(@used, 1.0) * 100)} 200"}
      />
      <g class="needle" style={"--used: #{min(@used, 1.0)}"}>
        <path d="M80 74 46 73" stroke="#27183f" stroke-width="3.500" stroke-linecap="round" />
      </g>
      <circle cx="80" cy="74" r="5" fill="#27183f" />
      <rect x="47" y="84" width="66" height="20" rx="3" fill="#27183f" />
      <text x="80" y="99" text-anchor="middle" fill="#fff" class="num">{@amount}</text>
      <path
        d="M42 44c8-15 22-22 36-23"
        stroke="#fff"
        stroke-width="6"
        stroke-linecap="round"
        fill="none"
        opacity=".9"
      />
      <path d="M70 145h20" stroke="#ffd84d" stroke-width="5" stroke-linecap="round" />
    </svg>
    """
  end

  @doc "The lamp over it all, lit when it's evening in the app."
  def lamp(assigns) do
    ~H"""
    <svg viewBox="0 0 160 120" class="hall-lamp" aria-hidden="true">
      <path class="lamp-light" d="M44 66h72l36 54H8z" fill="#ffe08a" />
      <path d="M80 0v26" stroke="#4c4660" stroke-width="3" />
      <path d="M72 22h16v12H72z" fill="#4c4660" />
      <path d="M80 30c26 0 38 18 40 38H40c2-20 14-38 40-38z" fill="#d3301b" />
      <path
        d="M62 36c-9 6-13 16-14 26"
        stroke="#f0776a"
        stroke-width="5"
        stroke-linecap="round"
        fill="none"
      />
      <path d="M38 66h84v6H38z" fill="#a82413" />
      <path class="lamp-bulb" d="M66 72h28a14 14 0 0 1-28 0z" fill="#fff6d8" />
    </svg>
    """
  end

  @doc "The front door, with a mat in front of it."
  def door(assigns) do
    ~H"""
    <svg viewBox="0 0 200 380" class="hall-door" aria-hidden="true">
      <path d="M8 14a8 8 0 0 1 8-8h168a8 8 0 0 1 8 8v346H8z" fill="#fff" />
      <path d="M8 352h184v8H8z" fill="#d9cfe6" />
      <path d="M24 22h152v338H24z" fill="#8fd6ff" />
      <path d="M24 250c30-22 60-22 82-8s46 10 70-6v124H24z" fill="#7cc65a" />
      <circle cx="140" cy="70" r="18" fill="#ffd84d" />
      <g class="door-leaf">
        <path d="M24 22h152v338H24z" fill="#1f7a5e" />
        <path d="M24 22h10v338H24z" fill="#17644d" />
        <path d="M54 48h92a6 6 0 0 1 6 6v92H48V54a6 6 0 0 1 6-6z" fill="#17644d" />
        <path d="M56 56h40v38H56zm48 0h40v38h-40zM56 102h40v38H56zm48 0h40v38h-40z" fill="#bfe6f7" />
        <path d="m58 88 26-32h10L58 100zM106 88l26-32h10l-36 44z" fill="#fff" opacity=".6" />
        <path
          d="M52 256h96v80H52z"
          fill="none"
          stroke="#17644d"
          stroke-width="7"
          stroke-linejoin="round"
        />
        <circle cx="157" cy="206" r="8" fill="#ffd84d" />
        <path d="M157 206h-22" stroke="#f4c22e" stroke-width="7" stroke-linecap="round" />
      </g>
      <path d="M20 360h160l14 18H6z" fill="#c98a55" />
      <path d="M30 366h140" stroke="#e8bc86" stroke-width="3" stroke-dasharray="7 5" />
    </svg>
    """
  end
end
