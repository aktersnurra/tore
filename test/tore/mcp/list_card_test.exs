defmodule Tore.Mcp.ListCardTest do
  use Tore.DataCase, async: false

  import Mox

  alias Tore.{Mcp, Pantry, Shop, Streams}

  # No expectations: any call to the model fails the test.
  setup :verify_on_exit!

  setup do
    scope = home_scope()
    %{scope: scope, list_id: Streams.shop_list(scope, Streams.monday(Tore.Clock.today()))}
  end

  defp rpc(scope, method, params \\ %{}) do
    {:reply, reply} =
      Mcp.handle(scope, %{"jsonrpc" => "2.0", "id" => 1, "method" => method, "params" => params})

    reply
  end

  defp call(scope, name, args) do
    %{"result" => result} = rpc(scope, "tools/call", %{"name" => name, "arguments" => args})
    result |> Jason.encode!() |> Jason.decode!()
  end

  defp ok(scope, name, args \\ %{}) do
    assert %{"isError" => false, "structuredContent" => content} = call(scope, name, args)
    content
  end

  defp put_on_list(scope, list_id, name, quantity \\ nil, unit \\ nil),
    do: {:ok, _} = Shop.add_item(scope, list_id, name, quantity, unit, nil)

  defp items(content), do: Enum.flat_map(content["sections"], & &1["items"])

  test "show_list gives what's left, by section in the store's order", %{
    scope: scope,
    list_id: list
  } do
    put_on_list(scope, list, "mjölk", Decimal.new("2.0"), "l")
    put_on_list(scope, list, "bröd")

    content = ok(scope, "show_list")

    assert content["left"] == 2
    assert %{"amount" => "2 l"} = Enum.find(items(content), &(&1["name"] == "mjölk"))
    assert %{"amount" => nil} = Enum.find(items(content), &(&1["name"] == "bröd"))
    assert Enum.all?(content["sections"], &is_binary(&1["label"]))
  end

  test "an empty list has no sections", %{scope: scope} do
    assert %{"left" => 0, "sections" => []} = ok(scope, "show_list")
  end

  test "a tick is Shop's tick, and its undo takes back the list and the pantry",
       %{scope: scope, list_id: list} do
    put_on_list(scope, list, "mjölk")
    [%{"id" => id}] = items(ok(scope, "show_list"))

    %{"undo" => undo} = ok(scope, "tick_item", %{"id" => id})
    assert ok(scope, "show_list")["left"] == 0
    assert [_] = Pantry.list_by_name(scope, "mjölk")

    ok(scope, "untick_item", %{"undo" => undo})
    assert [%{"id" => ^id}] = items(ok(scope, "show_list"))
    assert Pantry.list_by_name(scope, "mjölk") == []
  end

  test "a row someone else ticked, a bad id and a bad undo are errors, not crashes",
       %{scope: scope, list_id: list} do
    put_on_list(scope, list, "mjölk")
    [%{"id" => id}] = items(ok(scope, "show_list"))
    ok(scope, "tick_item", %{"id" => id})

    assert %{"isError" => true} = call(scope, "tick_item", %{"id" => id})
    assert %{"isError" => true} = call(scope, "tick_item", %{"id" => 7})
    assert %{"isError" => true} = call(scope, "untick_item", %{"undo" => "made up"})
  end

  test "an undo from another household is refused", %{scope: scope, list_id: list} do
    put_on_list(scope, list, "mjölk")
    [%{"id" => id}] = items(ok(scope, "show_list"))
    %{"undo" => undo} = ok(scope, "tick_item", %{"id" => id})

    other = Tore.Scope.for_household(scope.household_id + 1)
    assert %{"isError" => true} = call(other, "untick_item", %{"undo" => undo})
    assert ok(scope, "show_list")["left"] == 0
  end

  test "tools/list names the card's page, and keeps its own tools from the model", %{scope: scope} do
    tools = Map.new(rpc(scope, "tools/list")["result"]["tools"], &{&1["name"], &1})

    assert tools["show_list"]["_meta"]["ui"]["resourceUri"] == "ui://tore/list"
    assert tools["show_list"]["title"]
    assert tools["tick_item"]["_meta"]["ui"]["visibility"] == ["app"]
    assert tools["untick_item"]["_meta"]["ui"]["visibility"] == ["app"]
    refute Map.has_key?(tools["get_context"], "_meta")
  end

  test "pi has no screen: its sessions neither see nor call the card's tools", %{scope: scope} do
    pi = %{scope | pi_session: "chat"}
    names = Enum.map(rpc(pi, "tools/list")["result"]["tools"], & &1["name"])

    assert "get_context" in names
    refute Enum.any?(~w[show_list tick_item untick_item], &(&1 in names))
    assert %{"error" => _} = rpc(pi, "tools/call", %{"name" => "show_list"})
  end

  test "the page is served whole, and an unknown one is an error", %{scope: scope} do
    assert rpc(scope, "initialize")["result"]["capabilities"]["resources"]

    assert [%{"uri" => uri, "mimeType" => "text/html;profile=mcp-app"}] =
             rpc(scope, "resources/list")["result"]["resources"]

    [page] = rpc(scope, "resources/read", %{"uri" => uri})["result"]["contents"]
    assert page["text"] =~ "<!doctype html>"
    refute page["text"] =~ "{{"
    assert page["_meta"]["ui"]["domain"] =~ ~r/^[0-9a-f]{32}\.claudemcpcontent\.com$/

    assert %{"error" => %{"code" => -32602}} =
             rpc(scope, "resources/read", %{"uri" => "ui://tore/nope"})
  end
end
