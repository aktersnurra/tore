defmodule Tore.Harness.Capsule do
  @moduledoc "A named, typed unit of run context."

  @doc "Build the capsule struct from a context map (scope, plan_stream_id, week_start)."
  @callback build(ctx :: map()) :: struct()
end
