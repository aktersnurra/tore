defmodule Tore.Pantry.Icons do
  @moduledoc """
  The pictures a pantry row can have, drawn by Claude for Tore in the style of its dishes. Those here
  came with the app, in `priv/static/images/food`; what nobody had a picture of is drawn when
  someone needs it, and kept in the bank every household shares (`Tore.PictureBank`). The words in a
  name say which one it gets (`Tore.Pantry.PictureWords`). For a name whose words say nothing, Jev
  picks one (`Tore.Pantry.Lasts`) from what each stands for; until it has, or when none of them fits,
  a row has its category's.
  """

  alias Tore.Pantry.PictureWords
  alias Tore.PictureBank

  # Each picture, by name, and what it stands for, as Jev is told: in English, then in Swedish,
  # since Jev guesses at a Swedish name it doesn't know ("russin" got rice) but matches its word.
  @icons [
    {"milk", "milk, filmjölk, buttermilk; mjölk, filmjölk, kärnmjölk"},
    {"cream", "cream, crème fraîche, sour cream; grädde, crème fraîche, gräddfil"},
    {"butter", "butter, margarine; smör, margarin"},
    {"cheese", "cheese; ost, cheddar, gräddost"},
    {"yogurt", "yoghurt, kvarg; yoghurt, kvarg"},
    {"egg", "eggs; ägg"},
    {"tofu", "tofu, halloumi, plant protein; tofu, halloumi, vegoprotein"},
    {"bread", "bread, a loaf; bröd, limpa"},
    {"baguette", "baguette, white bread; baguette, vitt bröd"},
    {"croissant", "croissant, pastries, sweet buns; croissant, bakverk, wienerbröd, bullar"},
    {"tortilla", "tortillas, wraps, pita, flatbread; tortilla, wraps, pitabröd, tunnbröd"},
    {"crispbread", "crispbread (knäckebröd), rice cakes; knäckebröd, riskakor"},
    {"pancake", "pancakes, pancake mix; pannkakor, pannkaksmix"},
    {"pasta", "pasta, spaghetti, lasagne sheets; pasta, spaghetti, lasagneplattor"},
    {"noodles", "noodles; nudlar"},
    {"rice", "rice; ris"},
    {"quinoa", "quinoa, bulgur, couscous; quinoa, bulgur, couscous"},
    {"flour", "flour, starch; mjöl, stärkelse"},
    {"sugar", "sugar; socker, strösocker"},
    {"oats", "oats, muesli, cereal; havregryn, müsli, flingor"},
    {"bean", "green beans; gröna bönor, bönor"},
    {"chickpea", "chickpeas; kikärtor"},
    {"lentil", "lentils; linser"},
    {"almond", "almonds, nuts; mandel, nötter"},
    {"walnut", "walnuts; valnötter"},
    {"peanut", "peanuts, peanut butter; jordnötter, jordnötssmör"},
    {"beef", "beef, steak; nötkött, biff"},
    {"pork", "pork; fläskkött, fläsk"},
    {"lamb", "lamb; lamm"},
    {"ham", "ham, cold cuts; skinka, pålägg"},
    {"bacon", "bacon; bacon, pancetta"},
    {"sausage", "sausage, chorizo, hot dogs; korv, chorizo, varmkorv"},
    {"chicken", "chicken; kyckling"},
    {"turkey", "turkey; kalkon"},
    {"meatball", "meatballs; köttbullar"},
    {"fish", "fish, cod, white fish; fisk, torsk, vitfisk"},
    {"salmon", "salmon; lax"},
    {"tuna", "tuna; tonfisk"},
    {"shrimp", "shrimp, prawns; räkor"},
    {"squid", "squid, seafood; bläckfisk, skaldjur"},
    {"tomato", "tomatoes; tomater"},
    {"potato", "potatoes; potatis"},
    {"carrot", "carrots, root vegetables; morot, morötter, rotfrukter"},
    {"onion", "onion, shallot; lök, gul lök, schalottenlök"},
    {"garlic", "garlic; vitlök"},
    {"ginger", "ginger; ingefära"},
    {"cucumber", "cucumber; gurka"},
    {"zucchini", "zucchini, courgette; zucchini, squash"},
    {"lettuce", "lettuce, salad leaves; sallad, salladsblad, rucola"},
    {"spinach", "spinach; spenat"},
    {"kale", "kale; grönkål"},
    {"broccoli", "broccoli; broccoli"},
    {"bell_pepper", "bell pepper; paprika"},
    {"chili", "chili, hot pepper; chili, chilifrukt"},
    {"corn", "corn; majs"},
    {"mushroom", "mushrooms; svamp, champinjoner"},
    {"avocado", "avocado; avokado"},
    {"olive", "olives; oliver"},
    {"basil", "basil; basilika"},
    {"parsley", "parsley; persilja"},
    {"cilantro", "coriander; koriander"},
    {"mint", "mint; mynta"},
    {"rosemary", "rosemary; rosmarin"},
    {"thyme", "thyme; timjan"},
    {"oregano", "oregano, dried herbs; oregano, torkade örter"},
    {"salt", "salt; salt"},
    {"olive_oil", "olive oil, cooking oil; olivolja, matolja, rapsolja"},
    {"vinegar", "vinegar; vinäger, ättika"},
    {"mayonnaise", "mayonnaise, dressing, cold sauces; majonnäs, dressing, kalla såser"},
    {"jar", "a jar: jam, marmalade, jarred sauces; burk: sylt, marmelad, burksåser"},
    {"tin",
     "a tin: crushed tomatoes, coconut milk, tinned food; konservburk: krossade tomater, kokosmjölk, konserver"},
    {"honey", "honey; honung"},
    {"maple_syrup", "syrup; sirap"},
    {"apple", "apples; äpplen"},
    {"banana", "bananas; bananer"},
    {"orange", "oranges, clementines; apelsiner, clementiner"},
    {"lemon", "lemons; citroner"},
    {"lime", "limes; lime"},
    {"grape", "grapes; vindruvor"},
    {"strawberry", "strawberries; jordgubbar"},
    {"blueberry", "blueberries, berries; blåbär, svarta vinbär, bär"},
    {"watermelon", "melon; melon, vattenmelon"},
    {"chocolate", "chocolate, cocoa; choklad, kakao"},
    {"cookie", "biscuits, cookies; kex, kakor"},
    {"candy", "sweets; godis"},
    {"cake", "cake; tårta, kaka"},
    {"ice_cream", "ice cream; glass"},
    {"frozen", "frozen food, ice; frysvaror, is"},
    {"pizza", "pizza; pizza"},
    {"dumpling", "dumplings; dumplings"},
    {"fries", "chips, fries, crisps; chips, pommes frites"},
    {"soup", "soup; soppa"},
    {"coffee", "coffee; kaffe"},
    {"tea", "tea; te"},
    {"juice", "juice; juice"},
    {"soda", "soft drinks; läsk"},
    {"water", "bottled or sparkling water; vatten, kolsyrat vatten"},
    {"beer", "beer; öl"},
    {"wine", "wine; vin, rött vin, vitt vin"},
    {"leek", "leek; purjolök"},
    {"cauliflower", "cauliflower; blomkål"},
    {"cabbage", "cabbage, white cabbage, red cabbage; vitkål, rödkål, spetskål"},
    {"beetroot", "beetroot; rödbeta, rödbetor"},
    {"sweet_potato", "sweet potato; sötpotatis"},
    {"eggplant", "aubergine, eggplant; aubergine"},
    {"asparagus", "asparagus; sparris"},
    {"peas", "peas, sugar snaps; ärtor, sockerärtor"},
    {"pumpkin", "pumpkin, squash; pumpa, butternutpumpa"},
    {"pear", "pears; päron"},
    {"raspberry", "raspberries; hallon"},
    {"pineapple", "pineapple; ananas"},
    {"mango", "mango; mango"},
    {"spices", "ground spices, spice mixes; kryddor, kryddblandning"},
    {"soy", "soy sauce, fish sauce; soja, sojasås, fisksås"}
  ]

  # Those the stove cooks as something else, which that is, and what they stand for.
  @kept_apart [
    {"mince", "beef", "mince; köttfärs, nötfärs, färs"},
    {"marrow_bone", "beef", "marrow bones; märgben"},
    {"ribs", "pork", "ribs, spare ribs; revben, revbensspjäll"},
    {"salami", "sausage", "salami, pepperoni; salami, pepperoni"},
    {"drumstick", "chicken",
     "chicken legs, thighs and wings; kycklinglår, kycklingklubba, vingar"},
    {"whole_chicken", "chicken", "a whole chicken, duck; hel kyckling, anka"},
    {"anchovy", "fish", "anchovies, sardines; ansjovis, sardeller, sardiner"},
    {"roe", "jar", "fish roe, caviar; löjrom, stenbitsrom, kaviar"},
    {"mussel", "squid", "mussels, clams, oysters; musslor, ostron"},
    {"crayfish", "shrimp", "crayfish, lobster, crab; kräftor, hummer, krabba"},
    {"mozzarella", "cheese", "mozzarella, burrata; mozzarella, burrata"},
    {"feta", "cheese", "feta, goat's cheese; fetaost, salladsost, chèvre"},
    {"parmesan", "cheese", "parmesan, pecorino; parmesan, pecorino, hårdost"},
    {"soft_cheese", "cream",
     "cream cheese, ricotta, mascarpone, cottage cheese; färskost, ricotta, mascarpone, keso"},
    {"red_onion", "onion", "red onion; rödlök"},
    {"spring_onion", "leek", "spring onion; salladslök, vårlök"},
    {"chives", "leek", "chives, lemongrass; gräslök, citrongräs"},
    {"celery", "leek", "celery; selleri, stjälkselleri"},
    {"celeriac", "carrot", "celeriac, swede; rotselleri, kålrot"},
    {"parsnip", "carrot",
     "parsnip, parsley root, horseradish; palsternacka, persiljerot, pepparrot"},
    {"radish", "carrot", "radishes; rädisor, rättika"},
    {"fennel", "onion", "fennel; fänkål"},
    {"brussels_sprout", "cabbage", "Brussels sprouts; brysselkål"},
    {"jalapeno", "chili", "jalapeño, green chili; jalapeño, grön chili"},
    {"dried_chili", "chili", "dried chili, chili flakes; torkad chili, chiliflingor"},
    {"black_bean", "chickpea", "black beans, kidney beans; svarta bönor, kidneybönor"},
    {"white_bean", "chickpea", "white beans, butter beans; vita bönor, smörbönor"},
    {"dill", "parsley", "dill; dill"},
    {"sage", "basil", "sage; salvia"},
    {"tarragon", "thyme", "tarragon; dragon"},
    {"bay_leaf", "oregano", "bay leaves; lagerblad"},
    {"pepper", "spices", "pepper, peppercorns, allspice; peppar, pepparkorn, kryddpeppar"},
    {"paprika_powder", "spices", "ground paprika, cayenne; paprikapulver, cayennepeppar"},
    {"curry", "spices", "curry powder, turmeric; curry, gurkmeja"},
    {"cinnamon", "spices", "cinnamon; kanel"},
    {"star_anise", "spices", "star anise; stjärnanis"},
    {"nutmeg", "spices", "nutmeg; muskot"},
    {"clove", "spices", "cloves; kryddnejlika"},
    {"cumin", "spices",
     "cumin, coriander seeds, fennel seeds; spiskummin, kummin, korianderfrön, fänkålsfrön"},
    {"saffron", "spices", "saffron; saffran"},
    {"vanilla", "spices", "vanilla; vanilj"},
    {"cardamom", "spices", "cardamom; kardemumma"},
    {"stock", "spices", "stock cubes, stock, broth; buljong, buljongtärning, fond"},
    {"sesame", "almond", "sesame and other seeds; sesamfrön, linfrön, solroskärnor"},
    {"cashew", "almond", "cashews; cashewnötter"},
    {"pistachio", "almond", "pistachios; pistagenötter"},
    {"hazelnut", "almond", "hazelnuts; hasselnötter"},
    {"coconut", "almond", "coconut, coconut flakes; kokos, kokosflingor"},
    {"baking_powder", "flour",
     "baking powder, baking soda, gelatine; bakpulver, bikarbonat, gelatin"},
    {"yeast", "flour", "yeast; jäst"},
    {"breadcrumbs", "flour", "breadcrumbs, panko; ströbröd, panko"},
    {"mustard", "jar", "mustard; senap"},
    {"pesto", "jar", "pesto; pesto"},
    {"paste", "jar", "curry paste, miso, tahini; currypasta, miso, tahini"},
    {"pickles", "cucumber", "pickled gherkins; ättiksgurka, saltgurka, cornichoner"},
    {"capers", "olive", "capers; kapris"},
    {"ketchup", "mayonnaise", "ketchup; ketchup"},
    {"hot_sauce", "vinegar", "chili sauce, hot sauce; chilisås, sriracha, sambal"},
    {"tomato_paste", "tin", "tomato purée; tomatpuré"},
    {"pomegranate", "grape", "pomegranate; granatäpple"},
    {"plum", "grape", "plums, prunes; plommon, katrinplommon"},
    {"cherry", "grape", "cherries; körsbär"},
    {"raisins", "grape", "raisins, dates, figs; russin, dadlar, fikon"},
    {"lingonberry", "blueberry",
     "lingonberries, cranberries, currants; lingon, tranbär, röda vinbär"},
    {"peach", "apple", "peaches, nectarines, apricots; persika, nektarin, aprikos"},
    {"kiwi", "apple", "kiwi; kiwi"},
    {"rhubarb", "apple", "rhubarb; rabarber"},
    {"bun", "bread", "burger buns, rolls; hamburgerbröd, korvbröd, frallor"},
    {"porridge", "oats", "porridge, rice pudding; gröt, risgrynsgröt"},
    {"gratin", "potato", "a gratin, lasagne; gratäng, lasagne"},
    {"cider", "juice", "cider; cider"},
    {"spirits", "wine", "spirits, liqueur; whisky, vodka, snaps, likör"}
  ]

  # What a household keeps and nobody eats.
  @things [
    {"cleaner", "cleaning spray, household cleaner; rengöringsmedel, allrengöring, fönsterputs"},
    {"dish_soap", "washing-up liquid, dishwasher tablets; diskmedel, maskindiskmedel"},
    {"detergent", "laundry detergent, fabric softener; tvättmedel, sköljmedel"},
    {"toilet_paper",
     "toilet paper, kitchen roll, tissues; toalettpapper, hushållspapper, servetter"},
    {"soap", "soap, shampoo, shower gel; tvål, schampo, duschkräm"},
    {"toothpaste", "toothpaste, toothbrushes; tandkräm, tandborstar"},
    {"sponge", "sponges, cloths, brushes; disksvamp, disktrasor, diskborste"},
    {"bin_bag", "bin bags, freezer bags; soppåsar, avfallspåsar, fryspåsar"},
    {"foil", "foil, baking paper, cling film; aluminiumfolie, bakplåtspapper, plastfolie"},
    {"pet_food", "cat food, dog food; kattmat, hundmat"},
    {"nappies", "nappies, wet wipes; blöjor, våtservetter"},
    {"battery", "batteries, light bulbs; batterier, glödlampor"},
    {"candle", "candles, matches; stearinljus, värmeljus, tändstickor"},
    {"flowers", "flowers, plants; blommor, krukväxter"},
    {"medicine", "medicine, vitamins, plasters; medicin, vitaminer, plåster"},
    {"gift", "presents, wrapping paper; presenter, presentpapper"},
    {"cotton_buds", "cotton buds, cotton wool; bomullspinnar, bomull"}
  ]

  # For something to eat that nothing is known of, and for what isn't groceries at all.
  @bag "bag"
  @box "box"

  @foods Enum.map(@icons, &elem(&1, 0))
  @kinds Map.new(@kept_apart, fn {name, kind, _stands_for} -> {name, kind} end)
  @own Map.new(
         @icons ++
           @things ++ for({name, _kind, stands_for} <- @kept_apart, do: {name, stands_for})
       )

  # What Jev answers when no picture fits (`Tore.Pantry.Lasts`).
  @none "none"

  @doc "What each picture stands for, by name, as Jev's criteria."
  @spec criteria() :: %{String.t() => String.t()}
  def criteria, do: Map.merge(PictureBank.foods(), @own)

  @doc "What each of the pictures `names` stands for, by name. One there's no picture of is left out."
  @spec stand_for([String.t()]) :: %{String.t() => String.t()}
  def stand_for(names) do
    all = if Enum.all?(names, &own?/1), do: @own, else: criteria()
    Map.take(all, names)
  end

  @doc """
  The food the stove takes the picture `name` for: red onion is cooked as onion, and mince as beef.
  Most are their own, and so is a food drawn since.
  """
  @spec kind(String.t()) :: String.t()
  def kind(name), do: Map.get(@kinds, name, name)

  @doc "Every picture there is, by name."
  @spec all() :: [String.t()]
  def all, do: Map.keys(criteria())

  @doc "The pictures of what the stove can cook with, by name."
  @spec to_cook_with() :: [String.t()]
  def to_cook_with, do: @foods ++ Enum.reject(Map.keys(PictureBank.foods()), &own?/1)

  @doc "The foods the stove came with, by name (`assets/js/kitchen/draw.js`)."
  @spec stove() :: [String.t()]
  def stove, do: @foods

  @doc "Whether there's a picture called `name`."
  @spec known?(term()) :: boolean()
  def known?(name),
    do: own?(name) or name in [@bag, @box] or (is_binary(name) and PictureBank.food(name) != nil)

  @doc "Whether the picture called `name` came with the app."
  @spec own?(term()) :: boolean()
  def own?(name), do: is_map_key(@own, name)

  @doc "What an ingredient's `icon` is once Jev has found that no picture fits."
  @spec none() :: String.t()
  def none, do: @none

  @doc """
  The picture of what's called `name`: the one drawn for it, or what its words ask for, or `icon`,
  Jev's pick, or its category's.
  """
  @spec shown(String.t() | nil, String.t() | nil, String.t()) :: String.t()
  def shown(icon, category, name) do
    pick = if icon != @none, do: icon
    if(pick && not own?(pick), do: pick, else: guess(name) || pick) || for_category(category)
  end

  @doc """
  The picture the words in a name ask for (`Tore.Pantry.PictureWords`), or nil.

      iex> Tore.Pantry.Icons.guess("Kronfågel Kycklinglårfilé")
      "drumstick"
      iex> Tore.Pantry.Icons.guess("Arla Mellanmjölk")
      "milk"
      iex> Tore.Pantry.Icons.guess("Tidning")
      nil
  """
  @spec guess(String.t()) :: String.t() | nil
  defdelegate guess(name), to: PictureWords, as: :picture

  @doc "A category's picture, for a row Jev hasn't been asked about."
  @spec for_category(String.t() | nil) :: String.t()
  def for_category("dairy"), do: "milk"
  def for_category("deli"), do: "ham"
  def for_category("meat"), do: "beef"
  def for_category("fish"), do: "fish"
  def for_category("produce"), do: "carrot"
  def for_category("frozen"), do: "frozen"
  def for_category("dry_goods"), do: "flour"
  def for_category("bread"), do: "bread"
  def for_category("beverages"), do: "juice"
  def for_category("herbs_spices"), do: "spices"
  def for_category("canned"), do: "tin"
  def for_category("condiments"), do: "jar"
  def for_category("household"), do: "cleaner"
  def for_category(_category), do: @bag
end
