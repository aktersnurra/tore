defmodule Tore.Harness.Kind do
  @moduledoc """
  What a kind of run does at each step. `Tore.Harness.Runs` drives the steps; a kind only says
  what each one means for it.

  | Step             | May do                              | May not do         |
  |------------------|-------------------------------------|--------------------|
  | `propose`        | reads                               | write domain state |
  | `resolve`        | reads                               | write domain state |
  | `verify`         | nothing: a pure check               | any effect         |
  | `apply_proposal` | database writes, in the run's transaction | HTTP, storage |
  | `after_commit`   | best-effort effects, such as making a recipe's picture | |

  A proposal is a registered artifact or a list of them (`Tore.Harness.Artifact.Registry`),
  because a run that fails its check keeps the proposal.

  `ctx` always holds `:scope`, and from `resolve` on also `:run`, the row as it stands, beside the
  caller's own keys.
  """

  alias Tore.Harness.{KitchenRun, Undo}

  @type proposal :: struct() | [struct()]
  @type ctx :: %{required(:scope) => Tore.Scope.t(), optional(atom()) => term()}

  @callback kind() :: String.t()
  @callback surface() :: :today | :plan | :shop | nil
  @callback open(ctx()) :: %{input: map(), actor: :user | :system | :mcp}

  @callback propose(KitchenRun.t(), ctx()) ::
              {:ok, proposal()} | {:error, term()}
  @callback resolve(proposal(), ctx()) :: {:ok, proposal()} | {:error, term()}
  @callback verify(proposal(), ctx()) :: :ok | {:fail, code :: atom(), repair :: term()}

  @doc """
  Database writes only. Runs inside the run's transaction. A check that no longer holds once
  inside it (the state changed since `verify`) returns `{:fail, code, repair}`, which rolls back
  and fails the run as a verifier would.
  """
  @callback apply_proposal(proposal(), ctx()) ::
              {:ok, Undo.t(), artifacts :: [struct()]}
              | {:fail, code :: atom(), repair :: term()}
              | {:error, term()}

  @doc "Called after each committed status change; the kind matches on `run.status`."
  @callback after_commit(KitchenRun.t()) :: :ok

  @optional_callbacks propose: 2, resolve: 2, after_commit: 1
end
