defmodule ToreWeb.PrepLive do
  @moduledoc """
  Förberedelser: what can be done ahead for the week's dinners (`Tore.Prep`). The steps lie as cards
  on a cutting board, in order and by the clock; a tap follows them from there. What they leave
  stands below in lidded boxes with a strip of tape on each, and how to keep it is noted beside.
  """
  use ToreWeb, :live_view

  alias Tore.Pantry.Icons
  alias Tore.Prep
  alias ToreWeb.StepCards

  import ToreWeb.Rooms, only: [shelf: 1]

  @guide_timeout :timer.minutes(3)

  def mount(_params, _session, socket) do
    week_start = Tore.Streams.monday(Tore.Clock.today())
    plan_id = Tore.Streams.plan(socket.assigns.current_scope, week_start)
    guide = Prep.get_guide_for_week(socket.assigns.current_scope, week_start)

    if connected?(socket),
      do: Phoenix.PubSub.subscribe(Tore.PubSub, Prep.topic(socket.assigns.current_scope))

    {:ok,
     assign(socket,
       week_start: week_start,
       plan_id: plan_id,
       guide: guide,
       generating: false,
       # whether to write a new guide over this one has been asked
       asking: false,
       # nil, or the card the household is on while following the timeline
       step: nil,
       overview: false
     )}
  end

  def handle_event("start", _params, socket), do: {:noreply, assign(socket, step: 0)}

  def handle_event("step", %{"to" => to}, socket),
    do: {:noreply, assign(socket, step: String.to_integer(to), overview: false)}

  def handle_event("step_key", %{"key" => key}, socket) do
    %{step: step, guide: guide} = socket.assigns
    {:noreply, assign(socket, step: StepCards.key_target(key, step, length(guide.timeline)))}
  end

  def handle_event("toggle_overview", _params, socket),
    do: {:noreply, update(socket, :overview, &(not &1))}

  def handle_event("ask_new_guide", _params, socket), do: {:noreply, assign(socket, asking: true)}
  def handle_event("keep_guide", _params, socket), do: {:noreply, assign(socket, asking: false)}

  # pi writes it in the background and saves it; it shows when it lands.
  def handle_event("generate_guide", _params, socket) do
    %{week_start: week_start, current_scope: scope} = socket.assigns
    socket = assign(socket, asking: false)

    case Prep.start(scope, week_start) do
      :ok ->
        Process.send_after(self(), :guide_timeout, @guide_timeout)
        {:noreply, assign(socket, generating: true)}

      {:error, reason} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           Tore.Pi.refusal_text(reason) || gettext("Prep guide generation failed")
         )}
    end
  end

  def handle_info({:prep_guide_saved, %{week_start: week} = guide}, socket)
      when week == socket.assigns.week_start,
      do: {:noreply, assign(socket, guide: guide, generating: false)}

  def handle_info(:guide_timeout, %{assigns: %{generating: true}} = socket),
    do:
      {:noreply,
       socket
       |> assign(generating: false)
       |> put_flash(:error, gettext("Prep guide generation failed"))}

  def handle_info(_message, socket), do: {:noreply, socket}

  def render(assigns) do
    steps = (assigns.guide && assigns.guide.timeline) || []

    assigns =
      assign(assigns,
        steps: by_the_clock(steps),
        total_min: Enum.sum_by(steps, &(&1["duration_min"] || 0)),
        boxes: boxes(assigns.guide),
        notes: notes(assigns.guide)
      )

    ~H"""
    <Layouts.app flash={@flash} socket={@socket} current_user={@current_user}>
      <.page>
        <.place
          thing={:plan}
          title={gettext("Prep Guide")}
          back={{gettext("Plan"), navigate: ~p"/plan"}}
        >
          <p class="num">
            {ToreWeb.Dates.range(@week_start, Date.add(@week_start, 6))}<span :if={@total_min > 0}> · {gettext("%{duration} total", duration: format_duration(@total_min))}</span>
          </p>
        </.place>

        <StepCards.deck
          :if={@step}
          id="prep-steps"
          title={gettext("Prep Guide")}
          cards={timeline_cards(@guide)}
          index={@step}
          overview={@overview}
          close_to={~p"/prep"}
        />

        <div :if={@guide && !@generating} class="place-bar">
          <button
            :if={@steps != []}
            type="button"
            phx-click="start"
            data-role="start-prep"
            class="pill pill-lamp press"
          >
            {gettext("Start prepping")}
          </button>
          <button :if={!@asking} type="button" phx-click="ask_new_guide" class="pill press">
            {gettext("Make a new guide")}
          </button>
          <button
            :if={@asking}
            type="button"
            phx-click="generate_guide"
            class="pill is-removing press"
          >
            {gettext("Yes, replace this one")}
          </button>
          <button :if={@asking} type="button" phx-click="keep_guide" class="pill press">
            {gettext("No")}
          </button>
        </div>

        <%= cond do %>
          <% @generating -> %>
            <div class="chopping-board is-waiting" role="status">
              <span class="chat-dots" aria-hidden="true"><i></i><i></i><i></i></span>
              <p>{gettext("Generating your prep guide…")}</p>
            </div>
          <% @guide -> %>
            <ol :if={@steps != []} class="chopping-board">
              <li :for={{step, i} <- Enum.with_index(@steps)}>
                <button type="button" phx-click="step" phx-value-to={i} class="prep-card press-soft">
                  <span class="prep-clock num">{step.clock}</span>
                  <.food name={step.icon} class="size-16" />
                  <b>{step.task}</b>
                  <small :if={step.detail}>{step.detail}</small>
                  <span
                    :if={step.minutes}
                    class="prep-dial num"
                    style={"--m: #{min(step.minutes, 60)}"}
                  >
                    {gettext("%{minutes} min", minutes: step.minutes)}
                  </span>
                </button>
              </li>
            </ol>

            <section :if={@boxes != []} class="prep-boxes">
              <h2 class="t-head">{gettext("Ready for the week")}</h2>
              <.shelf>
                <ul>
                  <li :for={box <- @boxes} class={"box-of-#{box.kind}"}>
                    <span class="prep-box" aria-hidden="true"><.food name={box.icon} /></span>
                    <span class="tape">
                      <b>{box.name}</b>
                      <small :if={box.keeps}>{box.keeps}</small>
                    </span>
                  </li>
                </ul>
              </.shelf>
            </section>

            <div :if={@notes != []} class="notes prep-notes">
              <p :for={line <- @notes} class="note">{line}</p>
            </div>
          <% true -> %>
            <div class="chopping-board is-waiting">
              <span class="on-the-board" aria-hidden="true">
                <.food :for={name <- ~w(carrot onion tomato broccoli)} name={name} class="size-16" />
              </span>
              <p class="t-head">{gettext("No guide yet")}</p>
              <p>{gettext("Assign recipes in the planner, then generate your prep guide.")}</p>
              <button type="button" phx-click="generate_guide" class="pill pill-lamp press">
                {gettext("Generate guide")}
              </button>
            </div>
        <% end %>
      </.page>
    </Layouts.app>
    """
  end

  # The steps with when each starts, counted from the first.
  defp by_the_clock(steps) do
    {steps, _end} =
      Enum.map_reduce(steps, 0, fn step, at ->
        task = step["task"] || step["uppgift"]
        minutes = step["duration_min"]

        {%{
           task: task,
           detail: step["detail"] || step["komponent"],
           minutes: minutes,
           clock: format_clock_min(at),
           icon: picture(task)
         }, at + (minutes || 0)}
      end)

    steps
  end

  # What the prep leaves, each as "name — how long it keeps".
  defp boxes(%{prep_session: %{} = session}) do
    for kind <- ~w(proteins bases sauces vegetables), item <- session[kind] || [] do
      [name | keeps] = String.split(item, " — ", parts: 2)
      %{kind: kind, name: name, keeps: List.first(keeps), icon: picture(name)}
    end
  end

  defp boxes(_guide), do: []

  defp notes(%{storage_notes: notes}) when is_binary(notes),
    do: for(line <- String.split(notes, ~r/(?<=\.)\s+/, trim: true), do: line)

  defp notes(_guide), do: []

  defp picture(text), do: Icons.guess(text) || "jar"

  defp timeline_cards(guide) do
    Enum.map(guide.timeline, fn step ->
      %{
        text: step["task"] || step["uppgift"],
        needs: List.wrap(step["detail"] || step["komponent"]),
        minutes: step["duration_min"],
        icon: picture(step["task"] || step["uppgift"])
      }
    end)
  end

  defp format_clock_min(min) do
    h = div(min, 60)
    m = rem(min, 60)
    :io_lib.format("~B:~2..0B", [h, m]) |> IO.iodata_to_binary()
  end

  defp format_duration(min) when min >= 60 do
    case rem(min, 60) do
      0 -> "#{div(min, 60)} h"
      rest -> "#{div(min, 60)} h #{rest} min"
    end
  end

  defp format_duration(min), do: "#{min} min"
end
