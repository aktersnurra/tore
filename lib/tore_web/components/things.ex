defmodule ToreWeb.Things do
  @moduledoc """
  The things in the kitchen, drawn: what a place in the app is called by. The calendar is Plan, the
  bag Shop, the jar what's at home. A thing stands at the head of its page (`<.place>`) and on the
  counter, or in the drawer, that goes there (`ToreWeb.TabBarLive`), and travels between them
  (`assets/js/walk.js`).

  Each has one small move of its own: the calendar turns a page, the pig is fed a coin. What moves in
  a drawing is marked `m-…`, and `assets/css/walk.css` moves it.
  """

  use Phoenix.Component
  use Gettext, backend: ToreWeb.Gettext

  @things ~w(table drawer plan shop home recipes budget deals chats settings)a

  attr :name, :atom, required: true, values: @things
  attr :class, :any, default: nil

  @doc "One thing, as a drawing. It says nothing on its own: the label beside it does."
  def thing(assigns) do
    ~H"""
    <svg
      viewBox="0 0 100 100"
      class={["thing", @class]}
      style={"--as: thing-#{@name}"}
      aria-hidden="true"
      data-thing={@name}
    >
      <.drawing name={@name} />
    </svg>
    """
  end

  @doc """
  Tore himself, behind the line you tell him things on. Which of his
  mouths and eyes are shown is the mood's (`.tore[data-mood]` in `assets/css/walk.css`).
  """
  def tore(assigns) do
    ~H"""
    <svg viewBox="0 0 100 120" class="tore-self">
      <path d="M8 120c0-21 14-33 42-33s42 12 42 33z" fill="#fff" />
      <path
        d="M50 96v24M43 104h.1M43 114h.1"
        stroke="#cfd8ea"
        stroke-width="3"
        stroke-linecap="round"
      />
      <path d="M31 88c8 9 30 9 38 0l2 7c-9 10-33 10-42 0z" fill="#d3301b" />
      <path d="m46 96 4-3 5 3 3 11-7-4-8 3z" fill="#a82413" />
      <g class="t-head">
        <circle cx="17" cy="62" r="8" fill="#eca47a" />
        <circle cx="83" cy="62" r="8" fill="#eca47a" />
        <path d="M17 58c0-20 13-31 33-31s33 11 33 31c0 21-14 34-33 34S17 79 17 58z" fill="#f9c39a" />
        <path
          d="M15 57c-2-22 13-35 35-35s37 13 35 35c-3-2-5-6-6-11-4 1-8-1-10-4-6 5-13 5-17 1-7 6-16 6-22 3-3 3-7 4-9 3-1 4-3 7-6 8z"
          fill="#5b3a2c"
        />
        <g class="t-hat">
          <path
            d="M27 28C14 26 13 8 28 9 32-1 46-3 51 4c7-7 21-4 22 6 14 0 14 17 2 19l-2 7c-14-5-31-5-44 0z"
            fill="#fff"
          />
          <path d="M27 28c14-5 33-5 48 1l-2 7c-14-5-31-5-44 0z" fill="#dfe6f5" />
          <path
            d="M41 21c-1-4-1-7 1-10M59 21c1-4 1-7-1-10"
            stroke="#dfe6f5"
            stroke-width="3"
            stroke-linecap="round"
            fill="none"
          />
        </g>
        <ellipse cx="29" cy="72" rx="6.500" ry="4" fill="#f08f77" />
        <ellipse cx="71" cy="72" rx="6.500" ry="4" fill="#f08f77" />
        <path d="M27 71h.1M31 73h.1" stroke="#b9593f" stroke-width="1.800" stroke-linecap="round" />
        <g class="t-brows" stroke="#5b3a2c" stroke-width="3" stroke-linecap="round" fill="none">
          <path class="t-brow-l" d="M32 52c2-2 6-2 8-1" />
          <path class="t-brow-r" d="M60 51c2-1 6-1 8 1" />
        </g>
        <g class="t-eyes" fill="#27183f">
          <ellipse cx="37" cy="61" rx="3.800" ry="5" />
          <ellipse cx="63" cy="61" rx="3.800" ry="5" />
          <circle cx="38.300" cy="59" r="1.300" fill="#fff" />
          <circle cx="64.300" cy="59" r="1.300" fill="#fff" />
        </g>
        <path
          class="t-lids"
          d="M32 62c3 3 7 3 10 0M58 62c3 3 7 3 10 0"
          stroke="#27183f"
          stroke-width="2.600"
          stroke-linecap="round"
          fill="none"
        />
        <ellipse cx="50" cy="69" rx="4.500" ry="3.400" fill="#e58a63" />
        <path class="t-smile" d="M39 76c6 3 16 3 22 0-1 7-5 10-11 10s-10-3-11-10z" fill="#7a2331" />
        <ellipse class="t-oh" cx="50" cy="80" rx="4" ry="4.500" fill="#7a2331" />
        <path
          class="t-hmm"
          d="M44 80c4 1.500 8 1 11-1.500"
          stroke="#7a2331"
          stroke-width="3"
          stroke-linecap="round"
          fill="none"
        />
        <path
          class="t-sad"
          d="M43 82c4-4 10-4 14 0"
          stroke="#7a2331"
          stroke-width="3"
          stroke-linecap="round"
          fill="none"
        />
      </g>
    </svg>
    """
  end

  @doc "His hands, over the edge of the line he stands behind."
  def tore_hands(assigns) do
    ~H"""
    <svg viewBox="0 0 100 20" class="tore-hands">
      <g fill="#f9c39a" stroke="#eca47a" stroke-width="1.500">
        <path class="t-hand-l" d="M6 14C4 4 10 1 15 4c3-4 8-3 9 1 5-1 8 4 6 9-1 5-22 6-24 0z" />
        <path class="t-hand-r" d="M70 14c-2-5 1-10 6-9 1-4 6-5 9-1 5-3 11 0 9 10-2 6-23 5-24 0z" />
      </g>
    </svg>
    """
  end

  attr :thing, :atom, required: true
  attr :title, :string, required: true
  attr :title_attrs, :map, default: %{}

  attr :back, :any,
    default: nil,
    doc: "the page this one is a step in from, and the way there: `{name, navigate: path}`"

  slot :inner_block, doc: "what's under the title"

  @doc """
  The head of a page: its wall, its name written on it, and its thing standing on the edge. The
  wall reaches the screen's sides however wide the page is.
  """
  def place(assigns) do
    ~H"""
    <header class={["place", "place-#{@thing}"]}>
      <.back :if={@back} to={elem(@back, 1)} data-role="place-back" class="place-back">
        {elem(@back, 0)}
      </.back>
      <div class="place-words">
        <h1 class="t-display num" {@title_attrs}>{@title}</h1>
        {render_slot(@inner_block)}
      </div>
      <.thing name={@thing} class="place-thing" />
    </header>
    """
  end

  attr :to, :list, required: true, doc: "`[patch: path]` or `[navigate: path]`"
  attr :class, :string, default: nil
  attr :rest, :global
  slot :inner_block, required: true, doc: "the name of the page it leads to"

  @doc "The way back from a page that's a step in: a slip of paper that says where it leads."
  def back(assigns) do
    ~H"""
    <.link {@to} class={["paper-slip press", @class]} {@rest}>
      <span class="ph-caret-left"></span>
      <span class="sr-only">{gettext("Back to")}</span>
      {render_slot(@inner_block)}
    </.link>
    """
  end

  attr :name, :atom, required: true

  # The table from above, one plate on it.
  defp drawing(%{name: :table} = assigns) do
    ~H"""
    <circle cx="50" cy="54" r="45" fill="#1d3f99" />
    <circle cx="50" cy="49" r="45" fill="#fff" />
    <g stroke="#2c5bd0" stroke-width="8" opacity=".55">
      <path d="M18 23V75M34 11V87M50 8V90M66 11V87M82 23V75" />
    </g>
    <g stroke="#2c5bd0" stroke-width="8" opacity=".55">
      <path d="M24 17H76M12 33H88M9 49H91M12 65H88M24 81H76" />
    </g>
    <circle cx="50" cy="49" r="43" fill="none" stroke="#fff" stroke-width="4" />
    <g class="on-plate">
      <circle cx="50" cy="51" r="27" fill="#14255c" opacity=".3" />
      <circle cx="50" cy="48" r="27" fill="#fff" />
      <circle cx="50" cy="48" r="23.500" fill="none" stroke="#2c5bd0" stroke-width="2.500" />
      <g class="m-turn">
        <circle cx="50" cy="48" r="16" fill="#f3892f" />
        <path
          d="M39 45c4-7 14-9 20-4s2 13-5 13-8-7-2-7"
          fill="none"
          stroke="#fff1d6"
          stroke-width="3"
          stroke-linecap="round"
        />
        <path d="M56 55c3-4 7-3 8-1-2 3-5 4-8 1z" fill="#2f8f4e" />
      </g>
    </g>
    <%!-- a dinner on the stove (`assets/js/cooking.js`) --%>
    <g class="on-stove">
      <circle cx="48" cy="54" r="27" fill="#14255c" opacity=".3" />
      <path d="M66 62 92 80" stroke="#1a1723" stroke-width="10" stroke-linecap="round" />
      <circle cx="48" cy="50" r="27" fill="#1a1723" />
      <circle cx="48" cy="50" r="21" fill="#e2792a" />
      <path
        d="M37 46c4-7 14-9 20-4s2 13-5 13-8-7-2-7"
        fill="none"
        stroke="#ffd9a8"
        stroke-width="3"
        stroke-linecap="round"
      />
      <g class="steam" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round">
        <path d="M38 40c-5-6 4-9 0-16" />
        <path d="M50 37c-5-6 4-9 0-16" />
        <path d="M62 40c-5-6 4-9 0-16" />
      </g>
    </g>
    """
  end

  # The drawer's front, with its knob.
  defp drawing(%{name: :drawer} = assigns) do
    ~H"""
    <path d="M6 30h88v52c0 4-3 7-7 7H13c-4 0-7-3-7-7z" fill="#7d4522" />
    <g class="m-peek">
      <path d="M22 34 34 10c1-3 6-3 6 1l-3 23z" fill="#dfe5f3" />
      <path d="M46 33V13c0-6 12-6 12 0v20z" fill="#d3301b" />
      <path d="M50 33V13c0-3 3-3 3 0v20z" fill="#ff8b70" />
      <path d="m64 34 6-22c3-7 13-4 11 3l-8 19z" fill="#d99a63" />
    </g>
    <path d="M4 34c0-3 2-5 5-5h82c3 0 5 2 5 5v46c0 4-3 6-6 6H10c-3 0-6-2-6-6z" fill="#b06a3c" />
    <path d="M12 38h76v38H12z" fill="none" stroke="#8a4d28" stroke-width="3" stroke-linejoin="round" />
    <circle cx="50" cy="59" r="8.500" fill="#7d4522" />
    <circle cx="50" cy="57" r="8" fill="#ffd84d" />
    <path
      d="M45 54c1-3 4-4 7-4"
      fill="none"
      stroke="#fff6cf"
      stroke-width="2.500"
      stroke-linecap="round"
    />
    """
  end

  # A tear-off calendar: tonight's plate on the page.
  defp drawing(%{name: :plan} = assigns) do
    ~H"""
    <path d="M14 20h76v72c0 4-3 6-6 6H20c-3 0-6-2-6-6z" fill="#14255c" opacity=".28" />
    <path d="M10 16h78v72c0 4-3 6-6 6H16c-3 0-6-2-6-6z" fill="#e6dcee" />
    <path d="M10 16h78v66L74 94H16c-3 0-6-2-6-6z" fill="#fff" />
    <path d="M88 82 74 94V85c0-2 1-3 3-3z" fill="#cbbdd6" />
    <path d="M16 9h66c3 0 6 3 6 6v15H10V15c0-3 3-6 6-6z" fill="#d3301b" />
    <path d="M10 25h78v5H10z" fill="#a3200f" />
    <circle cx="29" cy="18" r="4.500" fill="#7d1709" /><circle
      cx="69"
      cy="18"
      r="4.500"
      fill="#7d1709"
    />
    <path d="M29 18V5M69 18V5" stroke="#c9d0e2" stroke-width="4.500" stroke-linecap="round" />
    <circle cx="48" cy="58" r="20" fill="#2c5bd0" /><circle cx="48" cy="58" r="17.500" fill="#fff" />
    <circle cx="48" cy="58" r="12" fill="#f3892f" />
    <path
      d="M40 56c3-5 11-6 15-2s1 9-4 9-5-5-1-5"
      fill="none"
      stroke="#fff1d6"
      stroke-width="2.500"
      stroke-linecap="round"
    />
    <path d="M52 63c2-3 6-3 7-1-2 3-5 3-7 1z" fill="#2f8f4e" />
    <path
      d="M18 48v22M18 48c-3 2-3 9 0 11"
      stroke="#8a93ab"
      stroke-width="2.500"
      fill="none"
      stroke-linecap="round"
    />
    <path
      d="M77 46v24M74 46v7c0 3 6 3 6 0v-7"
      stroke="#8a93ab"
      stroke-width="2.200"
      fill="none"
      stroke-linecap="round"
    />
    <g class="m-page">
      <path d="M10 30h78v52L74 94H16c-3 0-6-2-6-6z" fill="#fff" />
      <path d="M88 82 74 94V85c0-2 1-3 3-3z" fill="#cbbdd6" />
      <circle cx="48" cy="58" r="20" fill="#2c5bd0" /><circle cx="48" cy="58" r="17.500" fill="#fff" />
      <circle cx="48" cy="58" r="12" fill="#f3892f" />
      <path
        d="M40 56c3-5 11-6 15-2s1 9-4 9-5-5-1-5"
        fill="none"
        stroke="#fff1d6"
        stroke-width="2.500"
        stroke-linecap="round"
      />
      <path d="M52 63c2-3 6-3 7-1-2 3-5 3-7 1z" fill="#2f8f4e" />
      <path
        d="M18 48v22M18 48c-3 2-3 9 0 11"
        stroke="#8a93ab"
        stroke-width="2.500"
        fill="none"
        stroke-linecap="round"
      />
      <path
        d="M77 46v24M74 46v7c0 3 6 3 6 0v-7"
        stroke="#8a93ab"
        stroke-width="2.200"
        fill="none"
        stroke-linecap="round"
      />
    </g>
    """
  end

  defp drawing(%{name: :shop} = assigns) do
    ~H"""
    <g class="m-hop">
      <path d="M29 4c5-4 12 0 12 7L38 50H22L23 16c0-5 2-9 6-12z" fill="#d98a35" />
      <path d="M29 4c5-4 12 0 12 7l-1 14c-5-1-12-4-17-9 0-5 2-9 6-12z" fill="#eaa650" />
      <path d="m26 17 12 5M25 27l13 5" stroke="#f8cf8b" stroke-width="3.500" stroke-linecap="round" />
    </g>
    <g class="m-hop" style="--n: 2">
      <path d="M74 12c4-6 9-6 9-2 5-3 9 1 5 5 5 1 4 6-2 6l-10 3z" fill="#2f8f4e" />
      <path d="M60 48 74 19c3-4 10 0 8 5L72 50z" fill="#f3892f" />
    </g>
    <g class="m-hop" style="--n: 1">
      <path d="M38 34c-3-9 6-15 12-11 4-7 16-4 15 4 7 1 9 10 3 14H40c-5 0-7-5-2-7z" fill="#57b947" />
      <path d="M45 38c0-8 6-12 11-9 6 0 9 7 5 11z" fill="#a5e06a" />
    </g>
    <path
      d="m14 40 7-5 7 5 7-5 7 5 7-5 7 5 7-5 7 5 7-5 7 5 3-2-4 56c0 3-2 5-5 5H26c-3 0-5-2-5-5z"
      fill="#c2904f"
    />
    <path d="m24 37 4 3 7-5 7 5 7-5 7 5 7-5 7 5 7-5-3 64H29z" fill="#dcb072" />
    <path d="m26 60 45-4 1 15-45 4z" fill="#fff" />
    <path
      d="m33 66 26-2.500M33.500 71l16-1.500"
      stroke="#27183f"
      stroke-width="2.600"
      stroke-linecap="round"
    />
    """
  end

  # A jar of beans, a smaller one behind it.
  defp drawing(%{name: :home} = assigns) do
    ~H"""
    <path d="M59 42h32v50c0 4-3 6-6 6H65c-3 0-6-2-6-6z" fill="#dfeef2" />
    <path d="M62 62h26v29c0 3-2 4-4 4H66c-2 0-4-1-4-4z" fill="#2f8f4e" />
    <path
      d="M66 66c5 4 12-3 18 1M66 77c5 4 12-3 18 1M66 88c5 4 12-3 18 1"
      stroke="#8fd46a"
      stroke-width="3"
      fill="none"
      stroke-linecap="round"
    />
    <path d="M57 34c0-2 1-3 3-3h30c2 0 3 1 3 3v9H57z" fill="#2c5bd0" /><path
      d="M57 39h36v4H57z"
      fill="#1d3f99"
    />
    <path d="M10 26c-4 4-5 8-5 13v51c0 5 3 8 8 8h40c5 0 8-3 8-8V39c0-5-1-9-5-13z" fill="#eef6f8" />
    <path d="M9 50h48v39c0 4-2 6-6 6H15c-4 0-6-2-6-6z" fill="#a3200f" />
    <g fill="#d3301b">
      <ellipse cx="17" cy="55" rx="7" ry="5" /><ellipse
        cx="33"
        cy="53"
        rx="7"
        ry="5"
        transform="rotate(20 33 53)"
      />
      <ellipse cx="49" cy="56" rx="7" ry="5" transform="rotate(-20 49 56)" /><ellipse
        cx="17"
        cy="89"
        rx="7"
        ry="4.500"
      />
      <ellipse cx="33" cy="90" rx="7" ry="4" /><ellipse cx="49" cy="88" rx="7" ry="4.500" />
    </g>
    <path d="M12 62h42v19H12z" fill="#fff" />
    <path d="M18 69h26M18 75h16" stroke="#27183f" stroke-width="2.800" stroke-linecap="round" />
    <g class="m-lid">
      <path d="M7 15c0-3 2-5 5-5h42c3 0 5 2 5 5v11H7z" fill="#ffd84d" />
      <path d="M7 21h52v6H7z" fill="#dba728" />
    </g>
    <path
      d="M12 34c-2 3-2 8-2 13"
      stroke="#fff"
      stroke-width="3.500"
      fill="none"
      stroke-linecap="round"
    />
    """
  end

  # The same book as on the counter (assets/js/kitchen/table.js).
  defp drawing(%{name: :recipes} = assigns) do
    ~H"""
    <g transform="translate(9 0) scale(.86)">
      <path d="M14 98h72v11H14c-7 0-7-11 0-11z" fill="#fff" />
      <path d="M14 101h70M14 104.500h70" stroke="#d9cfe0" stroke-width="1.400" />
      <path d="M12 8h72c3 0 5 2 5 5v85H14c-6 0-10 4-10 8V14c0-5 3-6 8-6z" fill="#fffaf0" />
      <path
        d="M22 26h54M22 40h42M22 54h54M22 68h34"
        stroke="#cbbdd6"
        stroke-width="5"
        stroke-linecap="round"
      />
      <g class="m-cover">
        <path d="M12 6h72c4 0 7 3 7 7v86H14c-6 0-10 4-10 8V14c0-5 3-8 8-8z" fill="#2c5bd0" />
        <path d="M12 6h9v93h-7c-5 0-8 2-10 5V14c0-5 3-8 8-8z" fill="#1d3f99" />
        <circle cx="55" cy="50" r="25" fill="#fff" />
        <circle cx="55" cy="50" r="18" fill="none" stroke="#2c5bd0" stroke-width="2" />
        <path
          transform="translate(0 6)"
          d="M50 30c0 7 1 9 3.200 10L52 57c0 3 6 3 6 0l-1.200-17c2.200-1 3.200-3 3.200-10h-2v8h-1.500v-8h-3v8H52v-8z"
          fill="#d3301b"
        />
        <path d="M71 6h9v25l-4.500-5-4.500 5z" fill="#ffd84d" />
      </g>
    </g>
    """
  end

  # The coin is behind the pig, so it goes in when it falls.
  defp drawing(%{name: :budget} = assigns) do
    ~H"""
    <g class="m-coin">
      <circle cx="55" cy="17" r="15" fill="#e0a92a" /><circle
        cx="54"
        cy="15.500"
        r="14"
        fill="#ffd84d"
      />
      <path
        d="m50 12 5-4v15"
        fill="none"
        stroke="#b57f0d"
        stroke-width="3"
        stroke-linecap="round"
        stroke-linejoin="round"
      />
    </g>
    <path
      d="M24 82h12v13c0 3-2 4-4 4h-5c-2 0-3-2-3-4zM62 82h12v13c0 3-2 4-4 4h-5c-2 0-3-2-3-4z"
      fill="#c95f7d"
    />
    <path
      d="M89 52c7 0 8-7 4-8-3 0-4 4-1 5"
      fill="none"
      stroke="#e98aa3"
      stroke-width="3.500"
      stroke-linecap="round"
    />
    <path
      d="M49 32c25 0 41 12 41 30S74 92 49 92C31 92 18 85 13 75H6c-2 0-3-2-3-4V58c0-2 1-4 3-4h5c2-6 6-10 11-14l-2-13c0-3 3-4 5-3l12 9c4-1 8-1 12-1z"
      fill="#f4a3b8"
    />
    <path
      d="M13 75c5 10 18 17 36 17 25 0 41-12 41-30-4 13-20 21-41 21-17 0-29-2-36-8z"
      fill="#dd7f99"
    />
    <path d="m22 29 11 8-9 5z" fill="#dd7f99" />
    <circle cx="27" cy="54" r="3.600" fill="#27183f" />
    <path d="M7 62v5M11.500 62v5" stroke="#b34a69" stroke-width="2.800" stroke-linecap="round" />
    <path d="M44 41h20" stroke="#a83f5e" stroke-width="5" stroke-linecap="round" />
    """
  end

  defp drawing(%{name: :deals} = assigns) do
    ~H"""
    <g class="m-swing">
      <path
        d="M34 26C20 6 46-4 58 10"
        fill="none"
        stroke="#fff1d6"
        stroke-width="3.500"
        stroke-linecap="round"
      />
      <path
        d="M12 40 32 17c1-2 3-2 5-2l37 5c3 0 5 2 5 5l9 60c1 3-1 5-4 6l-47 7c-3 1-5-1-6-4z"
        fill="#dba728"
      />
      <path
        d="M12 38 32 14c1-1 3-2 5-2l37 5c3 0 5 2 5 5l9 60c1 3-1 5-4 6l-47 7c-3 0-5-1-6-4L11 42c0-1 0-3 1-4z"
        fill="#ffd84d"
      />
      <circle cx="36" cy="28" r="6" fill="#fff" /><circle cx="36" cy="28" r="3.600" fill="#8d2414" />
      <g
        transform="rotate(-9 54 60)"
        fill="none"
        stroke="#27183f"
        stroke-width="6.500"
        stroke-linecap="round"
      >
        <circle cx="42" cy="50" r="6.500" /><circle cx="66" cy="72" r="6.500" /><path d="M66 45 43 77" />
      </g>
    </g>
    """
  end

  defp drawing(%{name: :chats} = assigns) do
    ~H"""
    <g class="m-pop" style="--n: 2">
      <path
        d="M44 34h40c8 0 13 5 13 13v20c0 8-5 13-13 13l2 15-16-15H44c-8 0-13-5-13-13V47c0-8 5-13 13-13z"
        fill="#1d3f99"
      />
      <path
        d="M44 31h40c8 0 13 5 13 13v20c0 8-5 13-13 13l2 14-16-14H44c-8 0-13-5-13-13V44c0-8 5-13 13-13z"
        fill="#2c5bd0"
      />
    </g>
    <g class="m-pop">
      <path
        d="M16 9h46c8 0 13 5 13 12v20c0 8-5 12-13 12H34L16 70l2-17h-2C8 53 3 49 3 41V21C3 14 8 9 16 9z"
        fill="#cfc2dc"
      />
      <path
        d="M16 5h46c8 0 13 5 13 12v20c0 8-5 12-13 12H34L16 66l2-17h-2C8 49 3 45 3 37V17C3 10 8 5 16 5z"
        fill="#fff"
      />
      <path d="M18 20h42M18 32h26" stroke="#27183f" stroke-width="4.500" stroke-linecap="round" />
    </g>
    """
  end

  # The stove's knob.
  defp drawing(%{name: :settings} = assigns) do
    ~H"""
    <path d="M13 6h74c4 0 7 3 7 7v78c0 4-3 7-7 7H13c-4 0-7-3-7-7V13c0-4 3-7 7-7z" fill="#cbbdd6" />
    <path d="M13 2h74c4 0 7 3 7 7v77c0 4-3 7-7 7H13c-4 0-7-3-7-7V9c0-4 3-7 7-7z" fill="#fff" />
    <g stroke="#cbbdd6" stroke-width="4" stroke-linecap="round">
      <path d="M50 9v4M22 20l3 3M78 20l-3 3M12 48h4M88 48h-4M22 76l3-3" />
    </g>
    <path d="m75 73 3 3" stroke="#d3301b" stroke-width="5" stroke-linecap="round" />
    <circle cx="50" cy="51" r="28" fill="#14255c" opacity=".3" />
    <circle cx="50" cy="48" r="28" fill="#1d3f99" /><circle cx="50" cy="46" r="26" fill="#2c5bd0" />
    <path class="m-knob" d="m50 46 16-17" stroke="#fff" stroke-width="7" stroke-linecap="round" />
    """
  end
end
