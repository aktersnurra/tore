defmodule Tore.Harness.Capsules.WeekPlanCapsule do
  @behaviour Tore.Harness.Capsule

  import Ecto.Query
  alias Tore.Planning
  alias Tore.Planning.State
  alias Tore.Recipes.Recipe
  alias Tore.Repo

  @day_names ~w(Monday Tuesday Wednesday Thursday Friday Saturday Sunday)

  defstruct [:week_start, :slots]

  @type slot :: %{
          day: String.t(),
          date: Date.t(),
          slot_key: String.t(),
          status: :empty | :assigned | :skipped | :eating_out,
          recipe_id: integer() | nil,
          recipe_title: String.t() | nil,
          servings: integer() | nil,
          made: boolean(),
          pinned: boolean(),
          lunch: String.t() | nil,
          bake: String.t() | nil,
          lunch_day: boolean(),
          day_off: boolean()
        }
  @type t :: %__MODULE__{week_start: Date.t() | nil, slots: [slot()] | nil}

  @impl true
  def build(%{plan_stream_id: nil} = ctx), do: %__MODULE__{week_start: ctx.week_start, slots: nil}

  def build(%{scope: scope} = ctx) do
    case Planning.load_plan(scope, ctx.plan_stream_id) do
      {:ok, state} ->
        %__MODULE__{week_start: ctx.week_start, slots: build_slots(scope, state, ctx.week_start)}

      _ ->
        %__MODULE__{week_start: ctx.week_start, slots: nil}
    end
  end

  @impl true
  def to_prompt(%__MODULE__{slots: nil}), do: nil

  def to_prompt(%__MODULE__{slots: slots}) do
    lines =
      Enum.map_join(slots, "\n", fn s ->
        body =
          case {s.status, s.recipe_title} do
            {:assigned, title} when is_binary(title) -> title
            {status, _} -> Atom.to_string(status)
          end

        lunch = if s.lunch, do: "; lunch (#{beside(s.slot_key, "lunch")}): #{s.lunch}", else: ""
        bake = if s.bake, do: "; baking (#{beside(s.slot_key, "bake")}): #{s.bake}", else: ""
        off = if s.day_off, do: " [day off]", else: ""

        "  #{s.day} #{Date.to_iso8601(s.date)} (#{s.slot_key}): #{body}#{lunch}#{bake}#{off}"
      end)

    "This week's dinner plan:\n#{lines}"
  end

  defp build_slots(scope, state, week_start) do
    title_lookup = recipe_titles(scope, state)

    Enum.with_index(@day_names, fn day_name, i ->
      date = Date.add(week_start, i)
      slot_key = "#{String.downcase(String.slice(day_name, 0..2))}_dinner"
      slot = Map.get(state.slots, slot_key)

      %{
        day: day_name,
        date: date,
        slot_key: slot_key,
        status: slot_status(slot),
        recipe_id: slot && slot[:recipe_id],
        recipe_title: slot_recipe_title(slot, title_lookup),
        servings: slot && slot[:servings],
        made: !!(slot && slot[:leftover]),
        pinned: Map.has_key?(state.pins, slot_key),
        lunch: slot_recipe_title(state.slots[beside(slot_key, "lunch")], title_lookup),
        bake: slot_recipe_title(state.slots[beside(slot_key, "bake")], title_lookup),
        lunch_day: State.lunch_day?(state, date),
        day_off: MapSet.member?(state.days_off, date)
      }
    end)
  end

  defp beside(dinner_key, meal), do: String.replace_suffix(dinner_key, "dinner", meal)

  defp recipe_titles(scope, state) do
    ids =
      state.slots
      |> Enum.map(fn {_k, slot} -> slot[:recipe_id] end)
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    case ids do
      [] ->
        %{}

      ids ->
        Repo.all(
          from(r in Recipe, where: r.id in ^ids, select: {r.id, r.title}),
          Tore.Scope.repo_opts(scope)
        )
        |> Map.new()
    end
  end

  defp slot_recipe_title(%{recipe_id: id}, titles) when not is_nil(id), do: Map.get(titles, id)
  defp slot_recipe_title(_, _), do: nil

  defp slot_status(nil), do: :empty
  defp slot_status(%{reason: "eating_out"}), do: :eating_out
  defp slot_status(%{recipe_id: nil}), do: :empty
  defp slot_status(%{skipped: true}), do: :skipped
  defp slot_status(_slot), do: :assigned
end
