defmodule Tore.Harness.RunsTest do
  use Tore.DataCase, async: false

  alias Tore.Costs
  alias Tore.Harness.{KitchenRun, Runs, TestKind}
  alias Tore.Harness.Artifact.CostEntry

  @entry %CostEntry{
    store_name: "ICA",
    date: ~D[2026-11-09],
    total: Decimal.new("120.00"),
    line_items: []
  }

  # A member of Home, since a receipt records who logged it.
  setup do
    scope = scope_fixture(user_fixture())
    Process.put(:scope, scope)
    Phoenix.PubSub.subscribe(Tore.PubSub, Runs.topic(scope))
    :ok
  end

  defp scope, do: Process.get(:scope)
  defp start(ctx), do: Runs.start(scope(), TestKind, ctx)
  defp receipts, do: Costs.recent_receipts(scope(), 10)

  describe "start" do
    test "applies a verified proposal, and the run reads back the same" do
      assert {:ok, %KitchenRun{status: :applied} = run} = start(%{entry: @entry})

      assert run == Runs.get(scope(), run.id)
      assert run.actor == :user and run.surface == :shop
      assert [%CostEntry{store_name: "ICA"}] = run.artifacts
      assert [%{store_name: "ICA"}] = receipts()
      assert_receive {:run_changed, %KitchenRun{id: id, status: :applied}}
      assert id == run.id
    end

    test "a proposal the verifier refuses fails the run and writes nothing" do
      assert {:ok, %KitchenRun{status: :failed, failure_code: :missing_store}} =
               start(%{entry: %{@entry | store_name: ""}})

      assert receipts() == []
    end

    test "a refused LLM call fails the run with the refusal, so the screen can say why" do
      assert {:error, {:step_failed, :ai_unavailable}} = start(%{mode: "refuse"})

      assert %KitchenRun{failure_code: :ai_unavailable} =
               Runs.latest_on_surface(scope(), :shop)
    end

    test "a crash fails the run" do
      assert {:error, {:run_crashed, %RuntimeError{}}} = start(%{mode: "crash"})

      assert %KitchenRun{status: :failed, failure_code: :internal_error} =
               Runs.latest_on_surface(scope(), :shop)
    end

    test "an exit fails the run, as a crash does" do
      assert {:error, {:run_crashed, :timeout}} = start(%{mode: "exit"})
      assert %KitchenRun{status: :failed} = Runs.latest_on_surface(scope(), :shop)
    end

    test "a move the kind gets wrong, such as a made-up failure code, fails the run instead of leaving it running" do
      assert {:error, {:run_crashed, %Ecto.InvalidChangesetError{}}} =
               start(%{mode: "made_up_code", entry: @entry})

      assert %KitchenRun{status: :failed, failure_code: :internal_error} =
               Runs.latest_on_surface(scope(), :shop)
    end

    test "a failing after_commit doesn't undo the result, and the change is still announced" do
      assert {:ok, %KitchenRun{status: :applied}} =
               start(%{mode: "after_commit_raises", entry: @entry})

      assert_receive {:run_changed, %KitchenRun{status: :applied}}
      assert [_] = receipts()
    end

    test "an apply whose check fails inside the transaction fails the run with that code" do
      assert {:ok, %KitchenRun{status: :failed, failure_code: :sum_mismatch}} =
               start(%{mode: "write_then_fail", entry: @entry})

      assert receipts() == []
    end

    test "an apply that errors after writing leaves no write behind" do
      assert {:error, {:step_failed, :later_step_failed}} =
               start(%{mode: "write_then_error", entry: @entry})

      assert receipts() == []

      assert %KitchenRun{status: :failed, failure_code: :internal_error} =
               Runs.latest_on_surface(scope(), :shop)
    end
  end

  test "a run changed by someone else while it applies writes nothing" do
    assert {:error, {:step_failed, {:status_changed, :failed}}} =
             start(%{mode: "changed_underneath", entry: @entry})

    assert receipts() == []
    assert %KitchenRun{status: :failed} = Runs.latest_on_surface(scope(), :shop)
  end

  test "submit applies a proposal without proposing" do
    assert {:ok, %KitchenRun{status: :applied}} =
             Runs.submit(scope(), TestKind, @entry, %{})

    assert [_] = receipts()
  end

  describe "revert" do
    test "another household can't see or revert it" do
      {:ok, run} = start(%{entry: @entry})
      other = scope_fixture(household_fixture())

      assert Runs.get(other, run.id) == nil
      assert {:error, :not_found} = Runs.revert(other, run.id)
    end

    test "restores what the run changed, once" do
      {:ok, run} = start(%{entry: @entry})

      assert {:ok, %KitchenRun{status: :reverted}} = Runs.revert(scope(), run.id)
      assert receipts() == []

      assert {:error, {:invalid_transition, :reverted, :revert}} =
               Runs.revert(scope(), run.id)
    end

    test "a step that can't be undone rolls the whole revert back" do
      {:ok, run} = start(%{entry: @entry, mode: "undo_fails"})

      assert_raise MatchError, fn -> Runs.revert(scope(), run.id) end
      assert %KitchenRun{status: :applied} = Runs.get(scope(), run.id)
      assert [_] = receipts()
    end

    test "a receipt deleted by hand since counts as undone" do
      {:ok, run} = start(%{entry: @entry})
      [receipt] = receipts()
      :ok = Costs.delete_receipt(scope(), receipt.id)

      assert {:ok, %KitchenRun{status: :reverted}} = Runs.revert(scope(), run.id)
    end
  end

  test "at boot, runs still running in any household fail as interrupted, and nothing else changes" do
    other = scope_fixture(household_fixture())
    {:ok, applied} = start(%{entry: @entry})

    running =
      for scope <- [scope(), other] do
        scope
        |> KitchenRun.open(%{kind: "test_run", actor: :system, input: %{}}, DateTime.utc_now())
        |> Tore.Repo.insert!()
      end

    assert :ok = Runs.fail_interrupted()

    for %{id: id, household_id: hh} <- running do
      assert %KitchenRun{status: :failed, failure_code: :interrupted} =
               Runs.get(Tore.Scope.for_household(hh), id)
    end

    assert Runs.get(scope(), applied.id) == applied
  end
end
