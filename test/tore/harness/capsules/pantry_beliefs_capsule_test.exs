defmodule Tore.Harness.Capsules.PantryBeliefsCapsuleTest do
  use Tore.DataCase, async: false

  alias Tore.Harness.Capsules.PantryBeliefsCapsule, as: Capsule

  defp ctx do
    scope = home_scope()

    %{
      scope: scope,
      plan_stream_id: Tore.Streams.plan(scope, ~D[2026-06-08]),
      week_start: ~D[2026-06-08]
    }
  end

  test "build/1 caps names at 20 but keeps the full total" do
    for n <- 1..25, do: Tore.Pantry.add_item(home_scope(), %{name: "item #{n}", quantity: 1})

    capsule = Capsule.build(ctx())
    assert length(capsule.names) == 20
    assert capsule.total == 25
  end

  test "to_prompt/1 lists names and the overflow count" do
    for n <- 1..25, do: Tore.Pantry.add_item(home_scope(), %{name: "item #{n}", quantity: 1})

    prompt = ctx() |> Capsule.build() |> Capsule.to_prompt()
    assert prompt =~ "Pantry has:"
    assert prompt =~ "and 5 more"
    assert String.ends_with?(prompt, ".")
  end

  test "to_prompt/1 has no overflow clause at or below 20 items" do
    for n <- 1..3, do: Tore.Pantry.add_item(home_scope(), %{name: "item #{n}", quantity: 1})

    prompt = ctx() |> Capsule.build() |> Capsule.to_prompt()
    assert prompt =~ "Pantry has:"
    refute prompt =~ "more"
  end

  test "to_prompt/1 is nil for an empty pantry" do
    capsule = Capsule.build(ctx())
    assert capsule.names == []
    assert capsule.total == 0
    assert Capsule.to_prompt(capsule) == nil
  end

  test "items that need using soon come first and are called out" do
    for n <- 1..25, do: Tore.Pantry.add_item(home_scope(), %{name: "item #{n}", quantity: 1})

    {:ok, _} =
      Tore.Pantry.add_item(home_scope(), %{
        name: "öl",
        expires_at: Date.add(Tore.Clock.today(), 90)
      })

    {:ok, _} =
      Tore.Pantry.add_item(home_scope(), %{
        name: "ägg",
        expires_at: Date.add(Tore.Clock.today(), 3)
      })

    {:ok, _} = Tore.Pantry.add_item(home_scope(), %{name: "ål", expires_at: Tore.Clock.today()})

    capsule = Capsule.build(ctx())

    assert Enum.take(capsule.names, 2) == ["ål", "ägg"]
    assert capsule.use_soon == ["ål", "ägg"]
    assert Capsule.to_prompt(capsule) =~ "Use soon: ål, ägg."
  end

  test "several packages of one thing are told apart by amount and date" do
    today = Tore.Clock.today()
    best_before = Date.add(today, 30)

    for attrs <- [
          %{quantity: 600, unit: "g"},
          %{quantity: 820, unit: "g", expires_at: best_before}
        ],
        do: {:ok, _} = Tore.Pantry.add_item(home_scope(), Map.put(attrs, :name, "kyckling"))

    {:ok, _} = Tore.Pantry.add_item(home_scope(), %{name: "mjöl", quantity: 1, unit: "kg"})

    assert Capsule.build(ctx()).names == [
             "kyckling (600 g, bought #{today})",
             "kyckling (820 g, best before #{best_before})",
             "mjöl"
           ]
  end

  test "items past their date aren't in the pantry" do
    {:ok, _} =
      Tore.Pantry.add_item(home_scope(), %{
        name: "gammal",
        expires_at: Date.add(Tore.Clock.today(), -1)
      })

    assert Capsule.build(ctx()) |> Capsule.to_prompt() == nil
  end
end
