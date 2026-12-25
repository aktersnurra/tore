defmodule Tore.Pantry.Icons do
  @moduledoc """
  The pictures a pantry row can have, drawn by Claude for Tore in the style of its dishes. Those here
  came with the app, in `priv/static/images/food`; what nobody had a picture of is drawn when
  someone needs it, and kept in the bank every household shares (`Tore.PictureBank`). Jev picks one
  per ingredient (`Tore.Pantry.Lasts`), from what each stands for; until it has, or when none of them
  fits, a row has its category's.
  """

  alias Tore.PictureBank

  # Each picture, by name, and what it stands for, as Jev is told: in English, then in Swedish,
  # since Jev guesses at a Swedish name it doesn't know ("russin" got rice) but matches its word.
  @icons [
    {"milk", "milk, filmjölk, buttermilk; mjölk, filmjölk, kärnmjölk"},
    {"cream", "cream, crème fraîche, sour cream; grädde, crème fraîche, gräddfil"},
    {"butter", "butter, margarine; smör, margarin"},
    {"cheese", "cheese; ost, cheddar, parmesan, gräddost"},
    {"yogurt", "yoghurt, kvarg, cottage cheese; yoghurt, kvarg, keso"},
    {"egg", "eggs; ägg"},
    {"tofu", "tofu, halloumi, plant protein; tofu, halloumi, vegoprotein"},
    {"bread", "bread, a loaf, buns; bröd, limpa, bullar"},
    {"baguette", "baguette, white bread; baguette, vitt bröd"},
    {"croissant", "croissant, pastries; croissant, bakverk, wienerbröd"},
    {"tortilla", "tortillas, wraps, pita, flatbread; tortilla, wraps, pitabröd, tunnbröd"},
    {"crispbread", "crispbread (knäckebröd), rice cakes; knäckebröd, riskakor"},
    {"pancake", "pancakes, pancake mix; pannkakor, pannkaksmix"},
    {"pasta", "pasta, spaghetti, lasagne sheets; pasta, spaghetti, lasagneplattor"},
    {"noodles", "noodles; nudlar"},
    {"rice", "rice; ris"},
    {"quinoa", "quinoa, bulgur, couscous; quinoa, bulgur, couscous"},
    {"flour", "flour, baking powder, yeast; mjöl, bakpulver, jäst"},
    {"sugar", "sugar; socker, strösocker"},
    {"oats", "oats, muesli, cereal; havregryn, müsli, flingor"},
    {"bean", "beans; bönor"},
    {"chickpea", "chickpeas; kikärtor"},
    {"lentil", "lentils; linser"},
    {"almond", "almonds, nuts, seeds; mandel, nötter, frön"},
    {"walnut", "walnuts; valnötter"},
    {"peanut", "peanuts, peanut butter; jordnötter, jordnötssmör"},
    {"beef", "beef, steak, mince; nötkött, biff, köttfärs, nötfärs"},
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
    {"squid", "squid, mussels, seafood; bläckfisk, musslor, skaldjur"},
    {"tomato", "tomatoes; tomater"},
    {"potato", "potatoes; potatis"},
    {"carrot", "carrots, root vegetables; morot, morötter, rotfrukter"},
    {"onion", "onion, shallot; lök, gul lök, rödlök, schalottenlök"},
    {"garlic", "garlic; vitlök"},
    {"ginger", "ginger; ingefära"},
    {"cucumber", "cucumber; gurka"},
    {"zucchini", "zucchini, courgette; zucchini, squash"},
    {"lettuce", "lettuce, salad leaves; sallad, salladsblad, rucola"},
    {"spinach", "spinach; spenat"},
    {"kale", "kale; grönkål"},
    {"broccoli", "broccoli; broccoli"},
    {"bell_pepper", "bell pepper; paprika"},
    {"chili", "chili, hot pepper; chili, chilifrukt, chiliflingor"},
    {"corn", "corn; majs"},
    {"mushroom", "mushrooms; svamp, champinjoner"},
    {"avocado", "avocado; avokado"},
    {"olive", "olives; oliver"},
    {"basil", "basil; basilika"},
    {"parsley", "parsley, dill; persilja, dill"},
    {"cilantro", "coriander; koriander"},
    {"mint", "mint; mynta"},
    {"rosemary", "rosemary; rosmarin"},
    {"thyme", "thyme; timjan"},
    {"oregano", "oregano, dried herbs; oregano, torkade örter"},
    {"salt", "salt; salt"},
    {"olive_oil", "olive oil, cooking oil; olivolja, matolja, rapsolja"},
    {"vinegar", "vinegar, bottled sauces; vinäger, ättika, flasksåser"},
    {"mayonnaise", "mayonnaise, ketchup, sauces in tubes; majonnäs, ketchup, tubsåser"},
    {"jar",
     "a jar: jam, pesto, mustard, pickles, jarred sauces; burk: sylt, marmelad, pesto, senap, inlagt, burksåser"},
    {"tin",
     "a tin: crushed tomatoes, coconut milk, tinned food; konservburk: krossade tomater, kokosmjölk, konserver"},
    {"honey", "honey; honung"},
    {"maple_syrup", "syrup; sirap"},
    {"apple", "apples; äpplen"},
    {"banana", "bananas; bananer"},
    {"orange", "oranges, clementines; apelsiner, clementiner"},
    {"lemon", "lemons; citroner"},
    {"lime", "limes; lime"},
    {"grape", "grapes, raisins; vindruvor, russin"},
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
    {"leek", "leek, spring onion; purjolök, salladslök"},
    {"cauliflower", "cauliflower; blomkål"},
    {"cabbage",
     "cabbage, white cabbage, red cabbage, Brussels sprouts; vitkål, rödkål, spetskål, brysselkål"},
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
    {"spices",
     "pepper, ground spices, stock cubes; peppar, kryddor, kryddblandning, spiskummin, buljongtärningar"},
    {"soy", "soy sauce, fish sauce; soja, sojasås, fisksås"}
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
    {"medicine", "medicine, vitamins, plasters; medicin, vitaminer, plåster"}
  ]

  # For what's in no section of the shop.
  @box "box"

  @foods Enum.map(@icons, &elem(&1, 0))
  @own Map.new(@icons ++ @things)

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

  @doc "Every picture there is, by name."
  @spec all() :: [String.t()]
  def all, do: Map.keys(criteria())

  @doc "The pictures of something to cook with, by name."
  @spec to_cook_with() :: [String.t()]
  def to_cook_with, do: @foods ++ Map.keys(PictureBank.foods())

  @doc "Whether there's a picture called `name`."
  @spec known?(term()) :: boolean()
  def known?(name),
    do: own?(name) or name == @box or (is_binary(name) and PictureBank.food(name) != nil)

  @doc "Whether the picture called `name` came with the app."
  @spec own?(term()) :: boolean()
  def own?(name), do: is_map_key(@own, name)

  @doc "What an ingredient's `icon` is once Jev has found that no picture fits."
  @spec none() :: String.t()
  def none, do: @none

  @doc "The picture a row shows: Jev's pick, or its category's while there's none that fits."
  @spec shown(String.t() | nil, String.t() | nil) :: String.t()
  def shown(icon, category) when icon in [nil, @none], do: for_category(category)
  def shown(icon, _category), do: icon

  # More words stores use, for `guess/1` alone.
  @more ~w(
    fish:sill fish:strömming fish:makrill fish:sej fish:kolja fish:löjrom fish:kaviar fish:caviar
    pork:revben pork:kotlett pork:karré pork:griskött pork:grisfötter
    beef:nötst beef:entrecote beef:entrecôte beef:högrev beef:oxfilé beef:lövbiff beef:blandfärs
    ham:sylta ham:kassler ham:salami ham:leverpastej
    cheese:grevé cheese:präst cheese:herrgård cheese:svecia cheese:babybel cheese:mozzarella
    tofu:grilloumi milk:havredryck milk:mandeldryck milk:sojadryck
    croissant:smördeg croissant:pajdeg baguette:baguetter crispbread:knäcke
    orange:citrus orange:clementin orange:satsuma strawberry:jordgubb beetroot:rödbets
    lettuce:sallater soda:julmust soda:påskmust soda:tonic soda:energidryck
    beer:öl beer:folköl beer:lättöl wine:glögg wine:cider coffee:kaffe
    cookie:pepparkakor cookie:pepparkaka cookie:digestive candy:bilar chocolate:praliner
    mayonnaise:såser mayonnaise:dressing jar:sylt pet_food:tuggben candle:marschall
    flowers:bukett toothpaste:tandborst detergent:tvätt soap:deo
  )
        |> Enum.map(fn pair ->
          [name, word] = String.split(pair, ":")
          {word, name}
        end)

  # The Swedish words for each picture, the longest first, so "jordnötssmör" is not butter.
  @words @icons
         |> Kernel.++(@things)
         |> Enum.flat_map(fn {name, says} ->
           [_english | swedish] = String.split(says, ";")

           for word <- swedish |> Enum.join(",") |> String.split([",", ":"]),
               word = String.trim(word),
               String.length(word) > 2,
               do: {word, name}
         end)
         |> then(&(@more ++ &1))
         |> Enum.sort_by(&(-String.length(elem(&1, 0))))

  @doc """
  The picture for a product nobody has bought, by the words in its name, or nil. Nobody is asked:
  it's for what's only looked at, such as an offer.

      iex> Tore.Pantry.Icons.guess("Kronfågel Kycklinglårfilé")
      "chicken"
      iex> Tore.Pantry.Icons.guess("Arla Mellanmjölk")
      "milk"
      iex> Tore.Pantry.Icons.guess("Presentkort")
      nil
  """
  @spec guess(String.t()) :: String.t() | nil
  def guess(product) do
    words = product |> String.downcase() |> String.split(~r/[^\p{L}]+/u, trim: true)

    Enum.find_value(@words, fn {word, name} ->
      if Enum.any?(words, &about?(&1, word)), do: name
    end)
  end

  defp about?(said, "öl"), do: said == "öl"
  defp about?(said, word), do: String.starts_with?(said, word) or String.ends_with?(said, word)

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
  def for_category(_category), do: @box
end
