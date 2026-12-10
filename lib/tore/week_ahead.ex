defmodule Tore.WeekAhead do
  @moduledoc """
  Plans the coming week once its offers are in. Runs on Friday, Saturday and Sunday mornings,
  after that morning's fetch of every store (`Tore.Deals.scrape_all/0`, daily), and at the Sunday
  deadline. A household that lets Tore plan its week (Settings, `plans_week`) and can use pi gets its coming week planned once, by the `plan_week` job (`Tore.Agent`): as soon as all its stores' new offers are
  in, or at the Sunday deadline with whatever prices there are. Offers arriving after that change
  the estimate and the alternatives, never the plan.
  """

  alias Tore.{Agent, Deals, Household, Pi, Planning, Scope, Streams}
  alias Tore.Harness.Artifact.PlanDiff
  alias Tore.Harness.Runs
  alias Tore.Planning.Events.RecipeAssigned

  @from_weekday 5
  @deadline ~T[18:00:00]

  @spec run(NaiveDateTime.t()) :: :ok
  def run(%NaiveDateTime{} = now \\ Tore.Clock.now()) do
    today = NaiveDateTime.to_date(now)

    if Date.day_of_week(today) >= @from_weekday do
      deadline? =
        Date.day_of_week(today) == 7 and
          Time.compare(NaiveDateTime.to_time(now), @deadline) != :lt

      week = today |> Streams.monday() |> Date.add(7)

      Household.each_scope(fn scope ->
        if Household.get!(scope).plans_week and Pi.check(scope) == :ok and
             not Agent.ran?(scope, "plan_week", week) and
             (deadline? or Deals.coming_week_in?(scope, today)),
           do: Agent.run(scope, "plan_week", week)
      end)
    end

    :ok
  end

  @doc """
  What the `plan_week` job planned for `week_start` that still stands: the days from `today` on
  whose dinner is still the one it put there, and the day it planned them. A day changed since,
  by a tap or in the chat, isn't its any more; nil when no day is.
  """
  @spec planned(Scope.t(), Date.t(), Date.t()) ::
          %{on: Date.t(), days: [Date.t()], runs: [Tore.Harness.KitchenRun.t()]} | nil
  def planned(%Scope{} = scope, %Date{} = week_start, %Date{} = today) do
    with %Agent.Job{} = job <- Agent.last(scope, "plan_week", week_start),
         [_ | _] = runs <- Runs.applied_in_session(scope, Agent.session(job), "set_plan_slot_run") do
      {:ok, plan} = Planning.load_plan(scope, Streams.plan(scope, week_start))

      # Newest first, so a day the job set twice is judged by what it left there.
      standing =
        runs
        |> Enum.group_by(&slot(&1).slot_key)
        |> Enum.filter(fn {key, [last | _]} ->
          not Date.before?(date(week_start, key), today) and
            plan.slots[key][:recipe_id] == slot(last).recipe_id
        end)

      case standing do
        [] ->
          nil

        _ ->
          %{
            on: Tore.Clock.local(job.inserted_at) |> NaiveDateTime.to_date(),
            days:
              standing |> Enum.map(fn {key, _} -> date(week_start, key) end) |> Enum.sort(Date),
            runs: standing |> Enum.flat_map(fn {_key, runs} -> runs end)
          }
      end
    else
      _ -> nil
    end
  end

  @doc "Takes back what `planned/3` says still stands: those days are as before the job."
  @spec undo(Scope.t(), Date.t(), Date.t()) :: :ok
  def undo(%Scope{} = scope, %Date{} = week_start, %Date{} = today) do
    case planned(scope, week_start, today) do
      nil -> :ok
      %{runs: runs} -> Enum.each(runs, &({:ok, _} = Runs.revert(scope, &1.id)))
    end
  end

  defp slot(%{artifacts: [%PlanDiff{plan_events: [%RecipeAssigned{} = assigned]}]}), do: assigned

  defp date(week_start, slot_key),
    do: Date.add(week_start, slot_key |> Streams.slot_order() |> elem(0))
end
