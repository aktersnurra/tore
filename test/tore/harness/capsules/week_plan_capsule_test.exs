defmodule Tore.Harness.Capsules.WeekPlanCapsuleTest do
  use Tore.DataCase, async: false

  alias Tore.Harness.Capsules.WeekPlanCapsule, as: Capsule
  alias Tore.{Planning, Recipes}

  defp ctx_for(week_start) do
    %{
      scope: home_scope(),
      plan_stream_id: Tore.Streams.plan(home_scope(), week_start),
      week_start: week_start
    }
  end

  test "build/1 has seven slots, Monday through Sunday, with statuses" do
    week_start = ~D[2026-06-08]
    ctx = ctx_for(week_start)

    {:ok, recipe} =
      Recipes.create(home_scope(), %{
        title: "Roast chicken",
        recipe_type: :meal,
        base_servings: 4,
        prep_time_minutes: 10,
        cook_time_minutes: 30
      })

    Planning.assign_recipe(home_scope(), ctx.plan_stream_id, "tue_dinner", recipe.id, 4)

    capsule = Capsule.build(ctx)
    assert length(capsule.slots) == 7
    [mon, tue | _] = capsule.slots
    assert mon.day == "Monday"
    assert mon.status == :empty
    assert tue.day == "Tuesday"
    assert tue.status == :assigned
  end

  test "a day eating out isn't empty" do
    ctx = ctx_for(~D[2026-06-08])
    {:ok, _} = Planning.eat_out(home_scope(), ctx.plan_stream_id, "fri_dinner", %{})

    assert %{date: ~D[2026-06-12], slot_key: "fri_dinner", status: :eating_out} =
             ctx |> Capsule.build() |> Map.fetch!(:slots) |> Enum.at(4)
  end

  test "a planned lunch and a day off are on their day" do
    ctx = ctx_for(~D[2026-06-08])

    {:ok, soup} =
      Recipes.create(home_scope(), %{title: "Ärtsoppa", recipe_type: :meal, base_servings: 4})

    Planning.assign_recipe(home_scope(), ctx.plan_stream_id, "thu_lunch", soup.id, 4)
    :ok = Planning.mark_days_off(home_scope(), [~D[2026-06-11]])

    capsule = Capsule.build(ctx)
    assert length(capsule.slots) == 7
    thu = Enum.at(capsule.slots, 3)
    assert %{lunch: "Ärtsoppa", lunch_day: true, day_off: true, status: :empty} = thu
  end

  test "there are no days when the plan cannot be loaded" do
    bad_ctx = %{scope: home_scope(), plan_stream_id: nil, week_start: ~D[2026-06-08]}
    capsule = Capsule.build(bad_ctx)
    assert capsule.slots == nil
  end
end
