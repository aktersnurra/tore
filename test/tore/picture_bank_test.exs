defmodule Tore.PictureBankTest do
  use Tore.DataCase, async: false

  import Ecto.Query
  import Tore.FakePi

  alias Tore.{Agent, PictureBank, Recipes, Scope}
  alias Tore.Pantry.Icons
  alias Tore.Recipes.Ingredient

  @xmlns ~s|xmlns="http://www.w3.org/2000/svg"|
  @slice ~s|<g id="kohlrabi-slice" data-heat="#e6efc0 . #c9a04a veg"><circle r="13" fill="#e6efc0"/></g>|
  @kohlrabi ~s|<svg #{@xmlns} viewBox="-50 -50 100 100"><defs>#{@slice}</defs>| <>
              ~s|<circle r="38" fill="#a3d050"/><circle r="8" cx="-12" cy="-12" fill="#e6f3c0"/></svg>|

  defp food(attrs \\ %{}) do
    Map.merge(
      %{name: "kohlrabi", stands_for: "kohlrabi; kålrabbi", svg: @kohlrabi, shown_on: []},
      attrs
    )
  end

  # A household's ingredient, that Jev has found no picture of.
  defp undrawn(scope, name) do
    {:ok, _} = Recipes.create(scope, %{title: "Med #{name}", ingredients: [%{name: name}]})
    called = from(i in Ingredient, where: i.name == ^name)
    Repo.update_all(called, [set: [icon: Icons.none()]], Scope.repo_opts(scope))
  end

  defp icon(scope, name),
    do: Repo.get_by!(Ingredient, [name: name], Scope.repo_opts(scope)).icon

  describe "a food" do
    test "is drawn once, for every household" do
      other = scope_fixture(household_fixture())
      undrawn(home_scope(), "kålrabbi")
      undrawn(home_scope(), "bläckfisk")
      undrawn(other, "kålrabbi")

      assert PictureBank.undrawn(home_scope()) == ["bläckfisk", "kålrabbi"]

      assert PictureBank.add_food(home_scope(), food(%{shown_on: ["Kålrabbi", "okänd"]})) ==
               {:ok, ["kålrabbi"]}

      # On it at once here, and Jev is asked again where it wasn't known what it's for.
      assert icon(home_scope(), "kålrabbi") == "kohlrabi"
      assert PictureBank.undrawn(home_scope()) == ["bläckfisk"]
      assert icon(other, "kålrabbi") == nil

      assert Icons.known?("kohlrabi")
      assert Icons.criteria()["kohlrabi"] == "kohlrabi; kålrabbi"
      assert "kohlrabi" in Icons.to_cook_with()
      assert Icons.shown("kohlrabi", "produce") == "kohlrabi"
      assert PictureBank.food("kohlrabi") == @kohlrabi
    end

    test "has the piece it becomes when it's cut" do
      {:ok, _} = PictureBank.add_food(home_scope(), food())

      assert PictureBank.piece("kohlrabi-slice") == @slice
      assert PictureBank.cuts(["kohlrabi", "onion", "unicorn"]) == %{"kohlrabi" => @slice}
      assert PictureBank.cuts(["onion"]) == %{}
    end

    test "keeps its first picture, and needs a name of its own" do
      {:ok, _} = PictureBank.add_food(home_scope(), food())
      refused = fn attrs -> home_scope() |> PictureBank.add_food(food(attrs)) |> elem(1) end

      assert refused.(%{}) =~ "already a picture called kohlrabi"
      assert refused.(%{name: "onion"}) =~ "already a picture called onion"
      assert refused.(%{name: "pan"}) =~ "something to cook in"
      assert refused.(%{name: "none"}) =~ "plain English"
      assert refused.(%{name: "Kål rabbi"}) =~ "plain English"
      assert refused.(%{name: "turnip", svg: "<svg></svg>"}) =~ "one <svg"
    end
  end

  describe "a piece" do
    test "that came with the app is the one the stove draws" do
      assert "carrot-slice" in PictureBank.pieces()
      assert PictureBank.piece("carrot-slice") =~ ~s|<g id="carrot-slice"><path |
      assert PictureBank.piece("unicorn-slice") == nil
    end

    test "is put in a dish that uses it, and a new one is kept for the next" do
      dish = fn inside ->
        ~s|<svg #{@xmlns} viewBox="-100 -100 200 200">#{inside}| <>
          ~s|<circle r="60" fill="#ffe9a6"/><use href="#carrot-slice"/><use href="#kohlrabi-slice"/></svg>|
      end

      {:ok, %{id: id}} = Recipes.create(home_scope(), %{title: "Gryta"})
      draw = fn inside -> Recipes.put_drawing(home_scope(), id, dish.(inside)) end

      assert {:error, reason} = draw.("")
      assert reason =~ "#kohlrabi-slice is used but not defined"

      assert :ok = draw.("<defs>#{@slice}</defs>")
      assert Recipes.get!(home_scope(), id).drawing =~ ~s|<g id="carrot-slice"><path |
      assert PictureBank.piece("kohlrabi-slice") == @slice

      # The next dish only names it. One of its own by the same name is that dish's alone.
      assert :ok = draw.("")
      assert Recipes.get!(home_scope(), id).drawing =~ @slice
      assert :ok = draw.(~s|<defs><g id="kohlrabi-slice"><circle r="2" fill="#000"/></g></defs>|)
      assert PictureBank.piece("kohlrabi-slice") == @slice
    end
  end

  describe "draw_undrawn/0" do
    setup :fake_pi

    test "asks pi once a week for what nobody has drawn", ctx do
      PictureBank.draw_undrawn()
      assert Agent.last(home_scope(), "draw_foods", week()) == nil

      undrawn(home_scope(), "kålrabbi")
      PictureBank.draw_undrawn()
      PictureBank.draw_undrawn()

      asked = ctx.pi_log |> pi_records() |> inspect(limit: :infinity, printable_limit: :infinity)
      assert [_, _] = String.split(asked, "Draw these: kålrabbi.")
    end
  end

  defp week, do: Tore.Streams.monday(Tore.Clock.today())
end
