defmodule Tore.EventStoreTest do
  use Tore.DataCase, async: false

  import Ecto.Query

  alias Tore.{EventStore, Planning, Streams}
  alias Tore.EventStore.Event
  alias Tore.Planning.Decider

  @weeks [~D[2026-11-16], ~D[2026-11-23], ~D[2026-11-30]]

  test "several streams at once are what each is alone, now and as they stood" do
    scope = home_scope()
    [first, second, empty] = ids = Enum.map(@weeks, &Streams.plan(scope, &1))

    # The two weeks' events lie between each other, a day apart.
    changes = [
      {first, "mon_dinner"},
      {second, "mon_dinner"},
      {first, "tue_dinner"},
      {second, "fri_dinner"}
    ]

    for {id, slot} <- changes, do: {:ok, _} = Planning.eat_out(scope, id, slot, %{})

    from(e in Event, order_by: e.id, select: e.id)
    |> Repo.all(Tore.Scope.repo_opts(scope))
    |> Enum.with_index(fn id, day ->
      at = NaiveDateTime.add(~N[2026-11-01 12:00:00], day, :day)

      Repo.update_all(
        from(e in Event, where: e.id == ^id),
        [set: [inserted_at: at]],
        Tore.Scope.repo_opts(scope)
      )
    end)

    for until <- [nil, ~N[2026-11-02 12:00:00], ~N[2026-10-01 00:00:00]] do
      together = EventStore.load_many(scope, ids, Decider, until)
      assert together == Map.new(ids, &{&1, elem(EventStore.load(scope, &1, Decider, until), 1)})
      assert together[empty] == Decider.initial()
    end

    slots = fn until ->
      for {id, plan} <- EventStore.load_many(scope, ids, Decider, until),
          slot <- Map.keys(plan.slots),
          into: MapSet.new(),
          do: {id, slot}
    end

    assert slots.(nil) == MapSet.new(changes)
    assert slots.(~N[2026-11-02 12:00:00]) == MapSet.new(Enum.take(changes, 2))
  end

  test "no streams is no states" do
    assert EventStore.load_many(home_scope(), [], Decider) == %{}
  end
end
