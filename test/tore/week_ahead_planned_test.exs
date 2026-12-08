defmodule Tore.WeekAheadPlannedTest do
  use Tore.DataCase, async: false

  alias Tore.{Mcp, Planning, Recipes, Repo, Streams, WeekAhead}
  alias Tore.Agent.Job
  alias Tore.Harness.KitchenRun

  # Next week, so every day of it is still to come.
  defp week, do: Tore.Clock.today() |> Streams.monday() |> Date.add(7)
  defp day(n), do: Date.add(week(), n)

  defp recipe(title) do
    {:ok, recipe} =
      Recipes.create(home_scope(), %{
        title: title,
        recipe_type: :meal,
        ingredients: [%{name: "Ost", quantity: 1, unit: "st"}]
      })

    recipe
  end

  defp job do
    Repo.insert!(%Job{
      household_id: home_scope().household_id,
      task: "plan_week",
      week: week(),
      status: :succeeded
    })
  end

  # pi, in the job's own session, puts a dinner on a day.
  defp set_dinner(job, date, recipe) do
    scope = %{home_scope() | pi_session: "plan_week-#{job.id}"}

    {:reply, %{"result" => %{"isError" => false}}} =
      Mcp.handle(scope, %{
        "jsonrpc" => "2.0",
        "id" => 1,
        "method" => "tools/call",
        "params" => %{
          "name" => "set_dinner",
          "arguments" => %{"date" => Date.to_iso8601(date), "recipe_id" => recipe.id}
        }
      })
  end

  defp dinner(date) do
    {:ok, plan} = Planning.load_plan(home_scope(), Streams.plan(home_scope(), date))
    plan.slots[Streams.slot_key(date)][:recipe_id]
  end

  test "a run says which pi session made it" do
    job = job()
    set_dinner(job, day(0), recipe("Tacos"))

    assert [%KitchenRun{session: session}] =
             Repo.all(KitchenRun, Tore.Scope.repo_opts(home_scope()))

    assert session == "plan_week-#{job.id}"
  end

  test "nothing to say for a week no job planned" do
    assert WeekAhead.planned(home_scope(), week(), Tore.Clock.today()) == nil
  end

  test "the job's dinners still as it left them can be taken back; a day changed since stays" do
    job = job()
    tacos = recipe("Tacos")
    soup = recipe("Soppa")
    pasta = recipe("Pasta")
    set_dinner(job, day(0), tacos)
    set_dinner(job, day(1), soup)
    set_dinner(job, day(2), tacos)
    # It changed its mind about Wednesday: the later dinner is the one it left.
    set_dinner(job, day(2), soup)

    # Someone put pasta on Tuesday by hand.
    plan_id = Streams.plan(home_scope(), week())
    {:ok, _} = Planning.assign_recipe(home_scope(), plan_id, "tue_dinner", pasta.id, 4)

    assert %{days: [d0, d2]} = WeekAhead.planned(home_scope(), week(), Tore.Clock.today())
    assert {d0, d2} == {day(0), day(2)}

    :ok = WeekAhead.undo(home_scope(), week(), Tore.Clock.today())

    assert dinner(day(0)) == nil
    assert dinner(day(1)) == pasta.id
    assert dinner(day(2)) == nil
    assert WeekAhead.planned(home_scope(), week(), Tore.Clock.today()) == nil
  end

  test "a day already gone by is left as it was" do
    job = job()
    tacos = recipe("Tacos")
    set_dinner(job, day(0), tacos)
    set_dinner(job, day(1), tacos)

    # It's Tuesday of that week: Monday's dinner has been eaten.
    assert %{days: [tuesday]} = WeekAhead.planned(home_scope(), week(), day(1))
    assert tuesday == day(1)

    :ok = WeekAhead.undo(home_scope(), week(), day(1))
    assert dinner(day(0)) == tacos.id
    assert dinner(day(1)) == nil
  end
end
