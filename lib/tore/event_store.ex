defmodule Tore.EventStore do
  import Ecto.Query
  alias Tore.{Repo, Scope}

  defmodule Event do
    use Ecto.Schema

    schema "events" do
      field :household_id, :integer
      field :stream_id, :string
      field :stream_type, :string
      field :event_type, :string
      field :data, :string
      field :metadata, :string
      field :inserted_at, :naive_datetime
    end
  end

  @doc """
  The stream's state from its events, or from those stored by `until` (a UTC moment), to see it
  as it stood then.
  """
  @spec load(Scope.t(), String.t(), module(), NaiveDateTime.t() | nil) :: {:ok, term()}
  def load(%Scope{} = scope, stream_id, decider, until \\ nil),
    do: {:ok, load_many(scope, [stream_id], decider, until)[stream_id]}

  @doc "As `load/4`, for several streams at once: the state of each, by its id."
  @spec load_many(Scope.t(), [String.t()], module(), NaiveDateTime.t() | nil) ::
          %{String.t() => term()}
  def load_many(%Scope{} = scope, stream_ids, decider, until \\ nil) do
    events_module = events_module_for(decider)

    query = from(e in Event, where: e.stream_id in ^stream_ids, order_by: [asc: e.id])
    query = if until, do: where(query, [e], e.inserted_at <= ^until), else: query

    query
    |> Repo.all(Scope.repo_opts(scope))
    |> Enum.reduce(Map.new(stream_ids, &{&1, decider.initial()}), fn raw, states ->
      event = deserialize(events_module, raw.event_type, raw.data)
      Map.update!(states, raw.stream_id, &decider.evolve(&1, event))
    end)
  end

  @spec reset(Scope.t(), String.t()) :: :ok
  def reset(%Scope{} = scope, stream_id) do
    Repo.delete_all(from(e in Event, where: e.stream_id == ^stream_id), Scope.repo_opts(scope))
    :ok
  end

  @spec append(Scope.t(), String.t(), [struct()], keyword()) :: :ok
  def append(%Scope{household_id: household_id}, stream_id, events, opts \\ []) do
    now = NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)

    rows =
      Enum.map(events, fn event ->
        %{
          household_id: household_id,
          stream_id: stream_id,
          stream_type: stream_type_for(event),
          event_type: event.__struct__ |> Module.split() |> List.last(),
          data: Jason.encode!(Map.from_struct(event)),
          metadata: nil,
          inserted_at: now
        }
      end)

    Repo.insert_all(Event, rows)

    case Keyword.get(opts, :broadcast) do
      nil ->
        :ok

      topic when is_binary(topic) ->
        tag = Keyword.get(opts, :broadcast_tag, :event)

        Enum.each(events, fn ev ->
          Phoenix.PubSub.broadcast(Tore.PubSub, topic, {tag, stream_id, ev})
        end)

        :ok
    end
  end

  defp events_module_for(decider) do
    decider |> Module.split() |> List.replace_at(-1, "Events") |> Module.concat()
  end

  defp stream_type_for(event) do
    event.__struct__ |> Module.split() |> Enum.at(-3) |> String.downcase()
  end

  defp deserialize(events_module, event_type, data) do
    module = Module.concat([events_module, event_type])
    attrs = Jason.decode!(data, keys: :atoms)
    struct!(module, attrs)
  end
end
