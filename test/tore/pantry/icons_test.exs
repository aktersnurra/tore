defmodule Tore.Pantry.IconsTest do
  use Tore.DataCase, async: false

  doctest Tore.Pantry.Icons, only: [guess: 1]
  doctest Tore.Pantry.PictureWords

  alias Tore.Pantry.{Icons, PictureWords}

  test "every picture there is, and every category's, is there" do
    for name <-
          Icons.all() ++
            PictureWords.pictures() ++
            ["box" | Enum.map([nil | Tore.Recipes.Ingredient.sections()], &Icons.for_category/1)] do
      path = Application.app_dir(:tore, "priv/static/images/food/#{name}.svg")
      assert File.exists?(path), "no picture #{name} at #{path}"
      assert Icons.known?(name)
    end
  end

  describe "the words in a name" do
    test "what a compound ends with says what it is" do
      for {name, picture} <- [
            {"Vitlöksbaguetter", "baguette"},
            {"äppelcidervinäger", "vinegar"},
            {"kycklingbuljong", "stock"},
            {"kycklingkrydda", "spices"},
            {"basilikapesto", "pesto"},
            {"majstortillas", "tortilla"},
            {"kokosmjölk", "tin"},
            {"jordnötssmör", "peanut"},
            {"Vetemjöl", "flour"},
            {"jasminris", "rice"},
            {"ströbröd", "breadcrumbs"},
            {"julskinka", "ham"},
            {"Lammhultsylta", "ham"},
            {"Pepparkakor", "cookie"}
          ],
          do: assert({name, Icons.guess(name)} == {name, picture})
    end

    test "and what it begins with, when the end says nothing" do
      for {name, picture} <- [
            {"kycklingbröst", "chicken"},
            {"laxfilé", "salmon"},
            {"torskryggfilé", "fish"},
            {"limeklyftor", "lime"},
            {"lökpulver", "onion"}
          ],
          do: assert({name, Icons.guess(name)} == {name, picture})
    end

    test "what comes first says more than what it's with, from or in" do
      for {name, picture} <- [
            {"olja från soltorkade tomater", "olive_oil"},
            {"Sill i glas", "fish"},
            {"köttbullar med potatismos", "meatball"},
            {"vatten eller buljong", "water"},
            {"kycklinglår, urbenade", "drumstick"},
            {"nötkött med ben (skank)", "beef"}
          ],
          do: assert({name, Icons.guess(name)} == {name, picture})
    end

    test "what something is made into says more than what it's of or tastes of" do
      for {name, picture} <- [
            {"Yoghurt vanilj", "yogurt"},
            {"Fanta orange", "soda"},
            {"Kaffe hela bönor", "coffee"},
            {"chili crisp", "hot_sauce"},
            {"mango chutney", "jar"},
            {"mörk choklad apelsin", "chocolate"},
            {"färsk basilika", "basil"}
          ],
          do: assert({name, Icons.guess(name)} == {name, picture})
    end

    test "one of a thing looks as several do, with or without its accents, in Swedish or English" do
      for {names, picture} <- [
            {["citron", "citroner", "lemon"], "lemon"},
            {["tomat", "Tomater", "tomatoes"], "tomato"},
            {["äpple", "äpplen"], "apple"},
            {["crème fraîche", "creme fraiche"], "cream"},
            {["jalapeño", "jalapeno"], "jalapeno"},
            {["röd lök", "rödlök", "red onion"], "red_onion"},
            {["kapris", "capers"], "capers"},
            {["lagerblad", "bay leaves"], "bay_leaf"},
            {["köttfärs", "nötfärs", "mince"], "mince"}
          ],
          name <- names,
          do: assert({name, Icons.guess(name)} == {name, picture})
    end

    test "a word inside another isn't that word" do
      for name <- ["Champagneskål", "Kalender", "tefat", "vinglas", "Tidning", "", "500"],
          do: assert({name, Icons.guess(name)} == {name, nil})
    end
  end

  describe "the picture that's shown" do
    test "is what the words ask for, whatever was picked before there was one of it" do
      assert Icons.shown("salt", "herbs_spices", "saffran") == "saffron"
      assert Icons.shown(Icons.none(), "produce", "fänkål") == "fennel"
      assert Icons.shown(nil, nil, "citron") == "lemon"
    end

    test "is Jev's pick when they ask for none, and its category's when there's no pick" do
      assert Icons.shown("meatball", "frozen", "Mammas favorit") == "meatball"
      assert Icons.shown(Icons.none(), "canned", "Mammas favorit") == "tin"
      # What isn't food never looks like it, whether or not Tore knows what it is.
      assert Icons.shown(nil, "household", "Mammas favorit") == "cleaner"
      assert Icons.shown(nil, nil, "Mammas favorit") == "bag"
    end

    test "is the one drawn for it, when there is one" do
      assert Icons.shown("kohlrabi_slice", "produce", "kål") == "kohlrabi_slice"
    end
  end

  # Jev picked rice for "russin" and crispbread after: it doesn't know the Swedish word, so each
  # picture says what it stands for in Swedish too.
  test "each picture says what it stands for in Swedish as well as English" do
    criteria = Icons.criteria()
    assert criteria["raisins"] =~ "raisins" and criteria["raisins"] =~ "russin"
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

  test "the stove cooks every food it didn't come with as one it did" do
    for name <- PictureWords.pictures(), not Map.has_key?(things(), name) do
      assert Icons.kind(name) in Icons.stove(), "nothing on the stove cooks #{name}"
    end

    assert Icons.kind("red_onion") == "onion"
    refute "red_onion" in Icons.to_cook_with()
  end

  test "what isn't eaten has pictures too, and no recipe can ask for them" do
    assert Icons.known?("dish_soap")
    refute "dish_soap" in Icons.to_cook_with()
    assert "leek" in Icons.to_cook_with()
  end

  defp things,
    do:
      Map.new(
        ~w(cleaner dish_soap detergent toilet_paper soap toothpaste sponge bin_bag foil pet_food
           nappies battery candle flowers medicine gift cotton_buds),
        &{&1, true}
      )
end
