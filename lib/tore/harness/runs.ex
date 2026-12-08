defmodule Tore.Harness.Runs do
  @moduledoc """
  Runs a kind through its steps and keeps the `runs` row in step with it.

      start ─ propose ─ resolve ─ verify ─┬─ apply ──────────────→ applied ─ revert → reverted
                 │                        ├─ review → needs_user ─ confirm → applied
                 └─ ask ──────────────────┼────────→ needs_user ─ discard → discarded
                                          └─ fail → failed

  Domain writes happen only in `apply_proposal`, in one transaction with the status change. Every
  row write is conditional on the status the caller read, so two changes racing (a confirm and
  the TTL sweep's discard, or two taps on Confirm) can't both win. After each commit
  `{:run_changed, run}` goes out on `runs:household:<id>`, then the kind's best-effort
  `after_commit/1` runs.

  A kind that fails its verifier ends `failed` and returns `{:ok, run}`. A step that errors ends
  `failed` too and returns `{:error, {:step_failed, reason}}`, so screens can say why through
  `Tore.Pi.refusal_text/1`; a crash, exit or throw returns `{:error, {:run_crashed, reason}}`.
  """

  require Logger
  import Ecto.Query

  alias Tore.{Repo, Scope}
  alias Tore.Harness.{Kinds, KitchenRun}
  alias Tore.Harness.KitchenRun.Transition

  @type result ::
          {:ok, KitchenRun.t()} | {:error, {:step_failed, term()} | {:run_crashed, term()}}

  @refusals [:ai_unavailable, :budget_exceeded]

  @doc "Opens a run of `kind` and takes it as far as it goes without a person."
  @spec start(Scope.t(), module(), map()) :: result()
  def start(%Scope{} = scope, kind, ctx) do
    ctx = Map.put(ctx, :scope, scope)
    run = open!(scope, kind, ctx)

    guard(run, kind, fn ->
      run = phase!(run, :proposing)

      case kind.propose(run, ctx) do
        {:ok, proposal} -> settle(run, kind, proposal, ctx)
        {:ask, question} -> finish!(run, kind, {:ask, question}, %{})
        {:error, reason} -> step_failed(run, kind, reason)
      end
    end)
  end

  @doc """
  Runs a proposal already made, by Capture or over MCP. No LLM call, so nothing needs to see the
  run while it is open: the row, the resolve, verify and apply, and the row's outcome go in one
  transaction. When it rolls back, the failed run is written after it.
  """
  @spec submit(Scope.t(), module(), Tore.Harness.Kind.proposal(), map()) :: result()
  def submit(%Scope{} = scope, kind, proposal, ctx) do
    ctx = Map.put(ctx, :scope, scope)
    run = opened(scope, kind, ctx, :verifying)

    try do
      Repo.transaction(fn ->
        # Stored first: a kind's writes may point at the run.
        run = Repo.insert!(run)
        {action, extra} = submitted(kind, proposal, Map.put(ctx, :run, run))
        {:ok, changes} = Transition.next(run, action, now())
        {:ok, run} = move(run, Map.merge(changes, extra))
        run
      end)
    catch
      class, reason -> {:crashed, logged(run, class, reason, __STACKTRACE__)}
    end
    |> case do
      {:ok, stored} ->
        committed(stored, kind)

      {:error, {:fail, code, repair}} ->
        committed(stored!(run, {:fail, code, nil, repair}, %{}), kind)

      {:error, {:step_failed, reason}} ->
        code = if reason in @refusals, do: reason, else: :internal_error
        Logger.warning("#{run.kind} #{run.id} failed: #{inspect(reason, limit: 20)}")
        committed(stored!(run, {:fail, code, nil, nil}, %{}), kind)
        {:error, {:step_failed, reason}}

      {:crashed, reason} ->
        committed(stored!(run, {:fail, :internal_error, nil, nil}, %{}), kind)
        {:error, {:run_crashed, reason}}
    end
  end

  @doc """
  Applies a run waiting for review, with the proposal as the person left it. A proposal that
  fails its verifier leaves the run waiting, so they can correct it.
  """
  @spec confirm(Scope.t(), String.t(), Tore.Harness.Kind.proposal()) ::
          {:ok, KitchenRun.t()}
          | {:error,
             :not_found
             | {:invalid_transition, atom(), atom()}
             | {:status_changed, atom()}
             | {:verifier_failed, atom(), term()}
             | {:run_crashed, term()}
             | term()}
  def confirm(%Scope{} = scope, run_id, proposal) do
    with {:ok, run} <- fetch(scope, run_id),
         :ok <- waiting(run, :confirm) do
      kind = Kinds.fetch!(run.kind)
      ctx = %{scope: scope, run: run}

      try do
        with {:ok, proposal} <- resolve(kind, proposal, ctx),
             :ok <- verified(kind.verify(proposal, ctx)) do
          commit_apply(run, kind, proposal, ctx, :confirm)
        end
      catch
        class, reason -> {:error, {:run_crashed, logged(run, class, reason, __STACKTRACE__)}}
      end
    end
  end

  @spec discard(Scope.t(), String.t(), :user_discarded | :ttl_expired) ::
          {:ok, KitchenRun.t()} | {:error, term()}
  def discard(%Scope{} = scope, run_id, reason) do
    with {:ok, run} <- fetch(scope, run_id) do
      finish(run, Kinds.fetch!(run.kind), {:discard, reason}, %{})
    end
  end

  @doc """
  Restores what the run changed, in one transaction with the status change. A step that can't
  be undone raises, and the run stays applied.
  """
  @spec revert(Scope.t(), String.t()) :: {:ok, KitchenRun.t()} | {:error, term()}
  def revert(%Scope{} = scope, run_id) do
    with {:ok, run} <- fetch(scope, run_id),
         kind = Kinds.fetch!(run.kind),
         {:ok, changes} <- Transition.next(run, :revert, now()) do
      Repo.transaction(fn ->
        undo!(scope, run.undo)

        case move(run, changes) do
          {:ok, reverted} -> reverted
          {:error, reason} -> Repo.rollback(reason)
        end
      end)
      |> case do
        {:ok, reverted} -> committed(reverted, kind)
        {:error, _} = error -> error
      end
    end
  end

  @spec get(Scope.t(), String.t()) :: KitchenRun.t() | nil
  def get(%Scope{} = scope, run_id), do: Repo.get(KitchenRun, run_id, Scope.repo_opts(scope))

  @doc "The status of each of `ids` the household has, by id."
  @spec statuses(Scope.t(), [String.t()]) :: %{String.t() => atom()}
  def statuses(%Scope{} = scope, ids) do
    from(r in KitchenRun, where: r.id in ^ids, select: {r.id, r.status})
    |> Repo.all(Scope.repo_opts(scope))
    |> Map.new()
  end

  @doc "Runs waiting for someone, newest first."
  @spec list_pending(Scope.t()) :: [KitchenRun.t()]
  def list_pending(%Scope{} = scope) do
    from(r in KitchenRun, where: r.status == :needs_user, order_by: [desc: r.opened_at])
    |> Repo.all(Scope.repo_opts(scope))
  end

  @doc "The applied runs of `kind` a pi session made, newest first."
  @spec applied_in_session(Scope.t(), String.t(), String.t()) :: [KitchenRun.t()]
  def applied_in_session(%Scope{} = scope, session, kind) do
    from(r in KitchenRun,
      where: r.session == ^session and r.kind == ^kind and r.status == :applied,
      order_by: [desc: r.applied_at]
    )
    |> Repo.all(Scope.repo_opts(scope))
  end

  @spec latest_on_surface(Scope.t(), atom()) :: KitchenRun.t() | nil
  def latest_on_surface(%Scope{} = scope, surface) do
    from(r in KitchenRun, where: r.surface == ^surface, order_by: [desc: r.opened_at], limit: 1)
    |> Repo.one(Scope.repo_opts(scope))
  end

  @doc """
  At boot every `running` row is dead, since runs live in the process that started them. Marks
  them failed with `:interrupted`, in every household.
  """
  @spec fail_interrupted() :: :ok
  def fail_interrupted do
    at = now()

    Enum.each(Tore.Household.list_ids(), fn household_id ->
      Repo.update_all(
        from(r in KitchenRun, where: r.status == :running),
        [set: [status: :failed, failure_code: :interrupted, closed_at: at, phase: nil]],
        household_id: household_id
      )
    end)
  end

  @doc false
  # A supervisor child that sweeps once, after migrations and before anything can open a run.
  def start_sweep do
    if Application.get_env(:tore, :fail_interrupted_runs_at_boot, true) do
      fail_interrupted()
      Tore.Agent.fail_interrupted()
    end

    :ignore
  end

  @doc false
  def child_spec(_arg), do: %{id: __MODULE__, start: {__MODULE__, :start_sweep, []}}

  @spec topic(Scope.t()) :: String.t()
  def topic(%Scope{household_id: household_id}), do: "runs:household:#{household_id}"

  # ----- the flow --------------------------------------------------------------------------

  defp settle(run, kind, proposal, ctx) do
    ctx = Map.put(ctx, :run, run)

    with {:ok, proposal} <- resolve(kind, proposal, ctx),
         run = phase!(run, :verifying),
         :ok <- kind.verify(proposal, Map.put(ctx, :run, run)) do
      case kind.review_question(proposal) do
        nil -> commit_apply(run, kind, proposal, ctx, :apply)
        question -> finish!(run, kind, {:review, question}, %{artifacts: List.wrap(proposal)})
      end
    else
      {:fail, code, repair} ->
        finish!(run, kind, {:fail, code, nil, repair}, %{artifacts: List.wrap(proposal)})

      {:error, reason} ->
        step_failed(run, kind, reason)
    end
  end

  # What a submitted proposal comes to, as the transition that ends its run. Inside the submit
  # transaction: a step that fails rolls the kind's writes back.
  defp submitted(kind, proposal, ctx) do
    with {:ok, proposal} <- resolve(kind, proposal, ctx),
         :ok <- kind.verify(proposal, ctx) do
      case kind.review_question(proposal) do
        nil -> applied(kind, proposal, ctx)
        question -> {{:review, question}, %{artifacts: List.wrap(proposal)}}
      end
    else
      {:fail, code, repair} -> {{:fail, code, nil, repair}, %{artifacts: List.wrap(proposal)}}
      {:error, reason} -> Repo.rollback({:step_failed, reason})
    end
  end

  defp applied(kind, proposal, ctx) do
    case kind.apply_proposal(proposal, ctx) do
      {:ok, undo, artifacts} -> {{:apply, undo}, %{artifacts: artifacts}}
      {:fail, code, repair} -> Repo.rollback({:fail, code, repair})
      {:error, reason} -> Repo.rollback({:step_failed, reason})
    end
  end

  defp resolve(kind, proposal, ctx) do
    if function_exported?(kind, :resolve, 2),
      do: kind.resolve(proposal, ctx),
      else: {:ok, proposal}
  end

  defp verified(:ok), do: :ok
  defp verified({:fail, code, repair}), do: {:error, {:verifier_failed, code, repair}}

  defp waiting(%KitchenRun{status: :needs_user}, _action), do: :ok

  defp waiting(%KitchenRun{status: status}, action),
    do: {:error, {:invalid_transition, status, action}}

  defp commit_apply(run, kind, proposal, ctx, action) do
    Repo.transaction(fn ->
      with {:ok, undo, artifacts} <- kind.apply_proposal(proposal, Map.put(ctx, :run, run)),
           {:ok, changes} <- Transition.next(run, {action, undo}, now()),
           {:ok, applied} <- move(run, Map.put(changes, :artifacts, artifacts)) do
        applied
      else
        {:fail, code, repair} -> Repo.rollback({:fail, code, repair})
        {:error, reason} -> Repo.rollback(reason)
      end
    end)
    |> case do
      {:ok, run} ->
        committed(run, kind)

      {:error, {:fail, code, repair}} when action == :apply ->
        finish!(run, kind, {:fail, code, nil, repair}, %{})

      {:error, {:fail, code, repair}} ->
        {:error, {:verifier_failed, code, repair}}

      {:error, reason} when action == :apply ->
        step_failed(run, kind, reason)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp finish(run, kind, action, extra) do
    with {:ok, changes} <- Transition.next(run, action, now()),
         {:ok, run} <- move(run, Map.merge(changes, extra)) do
      committed(run, kind)
    end
  end

  # Inside the flow a refused move is a bug in the kind (a blank question, say), so it fails the
  # run through `guard` rather than leaving it running.
  defp finish!(run, kind, action, extra) do
    {:ok, run} = finish(run, kind, action, extra)
    {:ok, run}
  end

  defp step_failed(run, kind, reason) do
    code = if reason in @refusals, do: reason, else: :internal_error
    Logger.warning("#{run.kind} #{run.id} failed: #{inspect(reason, limit: 20)}")
    {:ok, _failed} = finish(run, kind, {:fail, code, nil, nil}, %{})
    {:error, {:step_failed, reason}}
  end

  # A crash, exit or throw ends the run failed. The row is read again, because the crash may
  # have come after a status change the caller's copy doesn't show.
  defp guard(run, kind, fun) do
    fun.()
  catch
    class, reason ->
      reason = logged(run, class, reason, __STACKTRACE__)

      case get(Scope.for_household(run.household_id), run.id) do
        %KitchenRun{status: :running} = current ->
          finish(current, kind, {:fail, :internal_error, nil, nil}, %{})

        _ ->
          :ok
      end

      {:error, {:run_crashed, reason}}
  end

  defp logged(run, class, reason, stacktrace) do
    Logger.error("#{run.kind} #{run.id} crashed: " <> Exception.format(class, reason, stacktrace))
    if class == :error, do: Exception.normalize(:error, reason, stacktrace), else: reason
  end

  # The run has committed, so what follows can't change the result: the broadcast goes first,
  # and a failing `after_commit` is logged.
  defp committed(run, kind) do
    broadcast(run)

    if function_exported?(kind, :after_commit, 1) do
      try do
        kind.after_commit(run)
      catch
        class, reason ->
          Logger.error(
            "#{run.kind} #{run.id} after_commit failed: " <>
              Exception.format(class, reason, __STACKTRACE__)
          )
      end
    end

    {:ok, run}
  end

  # ----- rows --------------------------------------------------------------------------------

  defp open!(scope, kind, ctx) do
    run = scope |> opened(kind, ctx, :gathering_context) |> Repo.insert!()
    broadcast(run)
    run
  end

  # The run as it opens, not yet stored.
  defp opened(scope, kind, ctx, phase) do
    # A kind missing from the registry couldn't be confirmed, discarded or reverted later.
    ^kind = Kinds.fetch!(kind.kind())
    %{input: input, actor: actor} = kind.open(ctx)
    # Who asked, when the caller says (`:mcp`); otherwise the kind's own.
    actor = Map.get(ctx, :actor, actor)

    scope
    |> KitchenRun.open(
      %{kind: kind.kind(), surface: kind.surface(), actor: actor, input: input, phase: phase},
      now()
    )
    |> Ecto.Changeset.apply_action!(:insert)
  end

  # Stores a run whose transaction rolled back, already moved through `action`: one insert.
  defp stored!(run, action, extra) do
    {:ok, changes} = Transition.next(run, action, now())
    run |> KitchenRun.change(Map.merge(changes, extra)) |> Repo.insert!()
  end

  defp phase!(run, phase) do
    {:ok, changes} = Transition.next(run, {:phase, phase}, now())
    {:ok, run} = move(run, changes)
    broadcast(run)
    run
  end

  # Writes the changes only if the row still has the status the caller read, and returns the
  # row as stored.
  defp move(run, changes) do
    changeset = KitchenRun.change(run, changes)

    cond do
      not changeset.valid? ->
        raise Ecto.InvalidChangesetError, action: :update, changeset: changeset

      changeset.changes == %{} ->
        {:ok, run}

      true ->
        query =
          from(r in KitchenRun, where: r.id == ^run.id and r.status == ^run.status, select: r)

        case Repo.update_all(query, [set: Map.to_list(changeset.changes)],
               household_id: run.household_id
             ) do
          {1, [moved]} -> {:ok, moved}
          {0, []} -> {:error, {:status_changed, current_status(run)}}
        end
    end
  end

  defp current_status(run) do
    case get(Scope.for_household(run.household_id), run.id) do
      %KitchenRun{status: status} -> status
      nil -> :not_found
    end
  end

  defp fetch(scope, run_id) do
    case get(scope, run_id) do
      nil -> {:error, :not_found}
      run -> {:ok, run}
    end
  end

  defp broadcast(run) do
    Phoenix.PubSub.broadcast(
      Tore.PubSub,
      topic(Scope.for_household(run.household_id)),
      {:run_changed, run}
    )
  end

  defp now, do: DateTime.utc_now()

  # ----- undo --------------------------------------------------------------------------------

  # Each step restores one thing. A step this has no clause for raises, which rolls the whole
  # revert back: there is no undo that reports success without undoing.
  defp undo!(scope, {:steps, steps}),
    do: steps |> Enum.reverse() |> Enum.each(&undo_step!(scope, &1))

  # A receipt or recipe someone has since deleted is already undone.
  defp undo_step!(scope, {:delete_receipt, id}) do
    case Tore.Costs.delete_receipt(scope, id) do
      :ok -> :ok
      {:error, :not_found} -> :ok
    end
  end

  defp undo_step!(scope, {:restore_plan_slots, plan_id, befores}),
    do: :ok = Tore.Planning.restore_slots(scope, plan_id, befores)

  defp undo_step!(scope, {:restore_pantry_item, id, before}),
    do: :ok = Tore.Pantry.restore_item(scope, id, before)

  defp undo_step!(scope, {:delete_recipe, id}) do
    with %Tore.Recipes.Recipe{} = recipe <- Tore.Recipes.get(scope, id),
         do: {:ok, _} = Tore.Recipes.delete(scope, recipe)

    :ok
  end

  defp undo_step!(scope, {:restore_recipe, id, before}),
    do: :ok = Tore.Recipes.restore(scope, id, before)

  # An item someone has since removed from the list is already undone.
  defp undo_step!(scope, {:remove_shop_item, list_id, item_id}),
    do: shop_undo!(scope, list_id, %Tore.Shop.Commands.RemoveItem{item_id: item_id})

  defp undo_step!(scope, {:uncheck_shop_item, list_id, item_id}),
    do: shop_undo!(scope, list_id, %Tore.Shop.Commands.UncheckItem{item_id: item_id})

  defp undo_step!(scope, {:restore_memory, added, forgotten}),
    do: :ok = Tore.Household.Memory.restore(scope, added, forgotten)

  defp shop_undo!(scope, list_id, command) do
    case Tore.Shop.append(scope, list_id, command) do
      {:ok, _events} -> :ok
      {:error, :item_not_found} -> :ok
    end
  end
end
