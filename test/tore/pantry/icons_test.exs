defmodule Tore.Pantry.IconsTest do
  use Tore.DataCase, async: false

  doctest Tore.Pantry.Icons, only: [guess: 1]

  alias Tore.Pantry.Icons

  test "every picture Jev can pick, and every category's, is there" do
    for name <- Icons.all() ++ Enum.map(Tore.Recipes.Ingredient.sections(), &Icons.for_category/1) do
      path = Application.app_dir(:tore, "priv/static/images/food/#{name}.svg")
      assert File.exists?(path), "no picture #{name} at #{path}"
    end
  end

  test "a guess at what a store calls it" do
    for {product, picture} <- [
          {"Vitlöksbaguetter", "baguette"},
          {"Pepparkakor", "cookie"},
          {"Lammhultsylta", "ham"},
          {"Öl 3,5%", "beer"},
          {"Vetemjöl", "flour"},
          {"Färskost", "cheese"},
          {"Kaffe hela bönor", "coffee"},
          {"Tonic", "soda"}
        ],
        do: assert({product, Icons.guess(product)} == {product, picture})
  end

  test "a row shows Jev's pick, and its category's while there's none that fits" do
    assert Icons.shown("butter", "dairy") == "butter"
    assert Icons.shown(nil, "dairy") == "milk"
    assert Icons.shown(Icons.none(), "canned") == "tin"
    # What isn't food never looks like it, whether or not Tore knows what it is.
    assert Icons.shown(nil, "household") == "cleaner"
    assert Icons.shown(nil, nil) == "box"
  end

  # Jev picked rice for "russin" and crispbread after: it doesn't know the Swedish word, so each
  # picture says what it stands for in Swedish too.
  test "each picture says what it stands for in Swedish as well as English" do
    criteria = Icons.criteria()
    assert criteria["grape"] =~ "raisins" and criteria["grape"] =~ "russin"
    assert criteria["carrot"] =~ "morot"

    for {name, description} <- criteria,
        do: assert(description =~ ";", "#{name} has no Swedish words")
  end

  test "only the pictures there are are known" do
    assert Icons.known?("crispbread")
    refute Icons.known?("spaceship")
    refute Icons.known?(nil)
    refute Icons.known?(Icons.none())
  end

  test "what isn't eaten has pictures too, and no recipe can ask for them" do
    assert Icons.known?("dish_soap")
    refute "dish_soap" in Icons.to_cook_with()
    assert "leek" in Icons.to_cook_with()
  end
end
