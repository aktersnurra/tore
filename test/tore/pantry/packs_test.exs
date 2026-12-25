defmodule Tore.Pantry.PacksTest do
  use ExUnit.Case, async: true

  alias Tore.Pantry.{Packs, PantryItem}

  defp row(id, quantity, unit, attrs \\ []) do
    struct!(
      %PantryItem{id: id, quantity: quantity && Decimal.new(quantity), unit: unit},
      attrs
    )
  end

  defp coming(quantity, unit), do: %{quantity: quantity && Decimal.new(quantity), unit: unit}

  test "an amount by weight or volume is a package; counted, without an amount or produce isn't" do
    assert Packs.package?(coming("600", "g"), "meat")
    assert Packs.package?(coming("1", "l"), nil)
    refute Packs.package?(coming("3", "st"), "dairy")
    refute Packs.package?(coming("3", nil), "dairy")
    refute Packs.package?(coming("2", "förp"), "meat")
    refute Packs.package?(coming(nil, "g"), "meat")
    refute Packs.package?(coming("1", "kg"), "produce")
  end

  describe "split/2" do
    defp split(quantity, unit, pack_size, section \\ "meat") do
      coming(quantity, unit)
      |> Map.put(:pack_size, Decimal.new(pack_size))
      |> Packs.split(section)
      |> Enum.map(&{Decimal.to_string(&1.quantity, :normal), &1.pack_size && "packs"})
    end

    test "equal packs are that many packages, and an opened one is a package of its own" do
      assert split("1640", "g", "820") == [{"820", nil}, {"820", nil}]
      assert split("820", "g", "820") == [{"820", nil}]
      assert split("440", "g", "140") == [{"140", nil}, {"140", nil}, {"140", nil}, {"20", nil}]
      assert split("500", "g", "820") == [{"500", nil}]
    end

    test "what's counted, and produce, stays one amount that knows its packs" do
      assert split("24", "st", "12", "dairy") == [{"24", "packs"}]
      assert split("2", "kg", "1", "produce") == [{"2", "packs"}]
    end

    # "820 g, a pack" said by a model as pack_size 1 would be 820 rows.
    test "a pack size that would make a shelf full of packs isn't believed" do
      assert split("820", "g", "1") == [{"820", "packs"}]
    end
  end

  describe "place/4" do
    @chicken [
      %PantryItem{id: 1, quantity: Decimal.new(600), unit: "g"},
      %PantryItem{id: 2, quantity: Decimal.new(820), unit: "g"}
    ]

    test "a package gets a row of its own, or the row of one that's used up" do
      assert Packs.place(coming("500", "g"), @chicken, [], "meat") == :new
      gone = row(3, "400", "g")
      assert Packs.place(coming("500", "g"), @chicken, [gone], "meat") == {:again, gone}
    end

    test "anything else goes on the pile; with only packages at home, it says the newest is there" do
      pile = row(3, "2", "st")
      assert Packs.place(coming("1", "st"), [pile | @chicken], [], "meat") == {:onto, pile}

      assert Packs.place(coming(nil, nil), @chicken, [], "meat") ==
               {:confirm, List.last(@chicken)}

      assert Packs.place(coming(nil, nil), [], [pile], "meat") == {:again, pile}
      assert Packs.place(coming("1", "st"), [], [], "meat") == :new
    end

    test "produce is one pile, by weight too" do
      potatoes = row(1, "1", "kg")
      assert Packs.place(coming("1", "kg"), [potatoes], [], "produce") == {:onto, potatoes}
    end
  end

  describe "place_seen/4" do
    test "the only row is what's seen, whatever amount it had" do
      only = row(1, "820", "g")
      assert Packs.place_seen(coming("400", "g"), [only], [], "meat") == {:onto, only}
      assert Packs.place_seen(coming("400", "g"), [], [only], "meat") == {:onto, only}
    end

    test "with several, the one with that amount is it, in any unit; else it's another" do
      [_small, big] = @chicken
      assert Packs.place_seen(coming("0.82", "kg"), @chicken, [], "meat") == {:onto, big}
      assert Packs.place_seen(coming("500", "g"), @chicken, [], "meat") == :new
      assert Packs.place_seen(coming(nil, nil), @chicken, [], "meat") == {:confirm, big}
    end
  end

  describe "take/2" do
    defp take(rows, quantity, unit) do
      case Packs.take(rows, coming(quantity, unit)) do
        :not_comparable ->
          :not_comparable

        taken ->
          for {row, left} <- taken do
            case left do
              :gone -> {row.id, :gone}
              {:left, quantity} -> {row.id, Decimal.to_string(quantity, :normal)}
            end
          end
      end
    end

    test "takes from the first, then the next, until the dinner has its amount" do
      assert take(@chicken, "400", "g") == [{1, "200"}]
      assert take(@chicken, "600", "g") == [{1, :gone}]
      assert take(@chicken, "1", "kg") == [{1, :gone}, {2, "420"}]
      assert take(@chicken, "2", "kg") == [{1, :gone}, {2, :gone}]
    end

    test "passes over rows it can't compare, and says when it can compare none" do
      rows = [row(1, nil, nil), row(2, "3", "st"), row(3, "820", "g")]
      assert take(rows, "400", "g") == [{3, "420"}]
      assert take(rows, "1", "dl") == :not_comparable
      assert take(rows, nil, nil) == :not_comparable
    end
  end

  test "what goes off first is first; without a date it waits, the older of two before the newer" do
    rows = [
      row(1, "1", "l"),
      row(2, "1", "l"),
      row(3, "1", "l", expires_at: ~D[2027-01-09]),
      row(4, "1", "l", expires_at: ~D[2026-12-31])
    ]

    assert rows |> Packs.first_to_go_off() |> Enum.map(& &1.id) == [4, 3, 1, 2]
  end
end
