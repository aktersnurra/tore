defmodule Tore.Pantry.PictureWords do
  @moduledoc """
  Which picture (`Tore.Pantry.Icons`) the words in a name ask for. Nobody is asked: it's how
  a Swedish name is read. The last part of a compound says what a thing is, so "vitlöksbaguette" is
  a baguette and "äppelcidervinäger" vinegar, and what comes before "med", "från" or "i" says more
  than what comes after. Of several words, what a thing has been made into (juice, sauce, bread)
  says more than what it's of, and that more than what it's flavoured with.
  """

  # What something has been made into, or is kept in: "apelsinjuice" is juice.
  @made %{
    "juice" => "juice, saft, nektar, smoothie, äppelmust, lingondricka, cordial",
    "jar" =>
      "sylt, marmelad, gelé, chutney, relish, lemon curd, sås, såser, sauce, tomatsås, pastasås, pizzasås, salsa, ragu, jam, marmalade",
    "mayonnaise" =>
      "majonnäs, majo, mayo, mayonnaise, aioli, dressing, dressingar, remoulad, remouladsås, bearnaise, bearnaisesås, bea, hollandaise, hollandaisesås, vitlökssås, kebabsås, hamburgersås, tartarsås, dippsås, rhode island",
    "ketchup" => "ketchup",
    "mustard" => "senap, senapsfrön, mustard, dijon",
    "pesto" => "pesto",
    "hot_sauce" =>
      "chilisås, tacosås, hot sauce, chili crisp, chiliolja, sriracha, tabasco, sambal, sambal oelek, het sås",
    "soy" =>
      "soja, sojasås, soya, soy, tamari, fisksås, ostronsås, oystersås, oysterås, hoisin, hoisinsås, teriyaki, teriyakisås, worcester, worcestersås, worcestershiresås, worcestershire, ponzu, kecap",
    "vinegar" => "vinäger, vinegar, ättika, ättiksprit, balsamico, balsamvinäger",
    "olive_oil" => "olja, oil, olivolja, rapsolja, matolja, solrosolja",
    "stock" =>
      "buljong, buljongtärning, buljongtärningar, fond, stock, broth, bouillon, dashi, stekskyn, stekskysås",
    "paste" =>
      "currypasta, curry paste, miso, misopasta, tahini, harissa, gochujang, tamarind, tamarindpasta",
    "tomato_paste" => "tomatpuré, tomato paste, tomatkoncentrat",
    "spices" =>
      "krydda, kryddor, kryddmix, kryddblandning, kryddpulver, spices, garam masala, masala, ras el hanout, sumak, summak, zaatar, dipmix, msg, umami",
    "bread" =>
      "bröd, limpa, limpor, bread, loaf, levain, rostbröd, toast, smörgås, guldkorn, lingongrova",
    "bun" =>
      "hamburgerbröd, korvbröd, brioche, briochebröd, fralla, frallor, burgerbröd, buns, burger buns",
    "baguette" => "baguette, baguetter, ciabatta, vitt bröd, focaccia, pain riche",
    "tortilla" =>
      "tortilla, tortillas, tortillabröd, majstortillas, wraps, wrap, pita, pitabröd, tunnbröd, naan, naanbröd, flatbröd, libabröd, lavash, tacoskal, tortillaskal, flatbread",
    "crispbread" =>
      "knäckebröd, knäcke, riskakor, riskaka, majskakor, skorpor, crispbread, rice cakes, smörgåsrån",
    "breadcrumbs" => "ströbröd, panko, breadcrumbs, krutonger",
    "croissant" =>
      "croissant, croissanter, bakverk, wienerbröd, bullar, bulle, kanelbullar, kanelbulle, kardemummabullar, lussekatter, lussebullar, semla, semlor, smördeg, pajdeg, filodeg, pastries",
    "cake" =>
      "tårta, tårtor, kaka, kladdkaka, sockerkaka, mjuk kaka, ostkaka, cheesecake, muffins, muffin, cake, paj, tårtbotten, biskvi",
    "cookie" =>
      "kex, kakor, småkakor, pepparkaka, pepparkakor, digestive, digestivekex, ballerina, mariekex, cookies, cookie, biscuits, havrekakor",
    "pancake" =>
      "pannkaka, pannkakor, plättar, våffla, våfflor, crepes, pannkaksmix, våffelmix, pancakes",
    "ice_cream" => "glass, isglass, sorbet, gelato, ice cream",
    "candy" =>
      "godis, lösgodis, smågodis, lakrits, kola, karameller, tuggummi, klubba, klubbor, marshmallows, marsipan, skumtomtar, ahlgrens, bilar, candy, sweets, chewing gum",
    "chocolate" =>
      "choklad, bakchoklad, chokladkaka, chocolate, kakao, cocoa, praliner, nutella, marabou, toblerone, daim, oboy, chokladkräm",
    "fries" =>
      "chips, potatischips, tortillachips, nachos, nachochips, ostbågar, snacks, pommes, pommes frites, strips, fries, crisps",
    "soup" => "soppa, soppor, soup",
    "pizza" => "pizza, pizzadeg, pizzakit",
    "gratin" => "gratäng, lasagne, moussaka",
    "porridge" => "gröt, risgrynsgröt, risifrutti, välling, porridge",
    "dumpling" => "dumplings, dumpling, gyoza, vårrulle, vårrullar, wonton, mandu",
    "yogurt" =>
      "yoghurt, yogurt, kvarg, skyr, tzatziki, turkisk yoghurt, grekisk yoghurt, proteinpudding",
    "tin" =>
      "kokosmjölk, kokosgrädde, krossade tomater, krossad tomat, passerade tomater, passerad tomat, skalade tomater, konserverade tomater, hela tomater, körsbärstomater på burk, san marzano, passata, konserv, konserver, bakade bönor, coconut milk, crushed tomatoes, tinned tomatoes",
    "pickles" =>
      "ättiksgurka, saltgurka, smörgåsgurka, inlagd gurka, bostongurka, cornichoner, cornichons, pickles, gherkins, pickle",
    "oats" =>
      "havregryn, havre, müsli, granola, flingor, frukostflingor, cornflakes, weetabix, oats, muesli, cereal, mannagryn, rågflingor",
    "flour" =>
      "mjöl, vetemjöl, flour, majsstärkelse, maizena, stärkelse, cornstarch, surdeg, manitoba, manitoba cream, idealmakaronmjöl",
    "sugar" =>
      "socker, strösocker, farinsocker, brunsocker, florsocker, råsocker, muscovadosocker, muscovado, pärlsocker, sugar, sötningsmedel, stevia",
    "maple_syrup" => "sirap, lönnsirap, agave, agavesirap, glukos, glykos, syrup, maple syrup",
    "beer" =>
      "öl, folköl, lättöl, starköl, julöl, mellanöl, ipa, ale, lager, porter, stout, pilsner, beer, humle",
    "wine" =>
      "vin, rödvin, vitt vin, rött vin, matlagningsvin, glögg, champagne, prosecco, cava, riesling, chardonnay, madeira, marsala, portvin, sherry, vermouth, vermut, mirin, shaoxing, wine",
    "cider" => "cider, äppelcider, päroncider",
    "spirits" =>
      "whisky, whiskey, vodka, gin, mörk rom, ljus rom, vit rom, snaps, akvavit, brännvin, calvados, konjak, cognac, brandy, likör, tequila, bourbon, rum, sake, punsch, sprit",
    "soda" =>
      "läsk, julmust, påskmust, tonic, energidryck, cola, coca, pepsi, fanta, sprite, trocadero, sockerdricka, zingo, nocco, soda, lemonade, ginger ale, ginger beer, ingefärsdricka",
    "coffee" =>
      "kaffe, snabbkaffe, bryggkaffe, kaffebönor, hela bönor, espresso, coffee, kaffefilter, kaffekapslar",
    "tea" => "te, tea, tepåsar, rooibos, chai, matcha"
  }

  # What it is.
  @foods %{
    "milk" =>
      "mjölk, standardmjölk, mellanmjölk, lättmjölk, filmjölk, fil, kärnmjölk, kefir, havredryck, mandeldryck, sojadryck, havremjölk, milk, buttermilk",
    "cream" =>
      "grädde, vispgrädde, matlagningsgrädde, gräddfil, creme fraiche, fraiche, vaniljsås, vaniljkräm, sour cream, cream, havregrädde",
    "butter" =>
      "smör, margarin, bregott, lätta, ghee, flora, talg, ister, butter, margarine, smör rapsolja",
    "cheese" =>
      "ost, ostar, cheddar, gräddost, herrgård, herrgårdsost, präst, prästost, grevé, svecia, gouda, brie, camembert, ädelost, gorgonzola, västerbottensost, västerbotten, gruyere, emmentaler, babybel, burgarcheddar, manchego, comte, cheese",
    "mozzarella" => "mozzarella, burrata, minimozzarella",
    "feta" => "feta, fetaost, salladsost, vitost, cotija, chevre, getost",
    "parmesan" =>
      "parmesan, parmesanost, parmigiano, pecorino, grana padano, grana, hårdost, parmigiano reggiano",
    "soft_cheese" =>
      "färskost, philadelphia, mascarpone, ricotta, keso, cottage cheese, messmör, mjukost, cream cheese, kesella",
    "egg" => "ägg, äggula, äggulor, äggvita, äggvitor, egg, eggs",
    "tofu" =>
      "tofu, halloumi, grilloumi, halloumiost, tempeh, vegofärs, sojafärs, vegoprotein, quorn, seitan, sojaprotein",
    "pasta" =>
      "pasta, spaghetti, makaroner, makaron, snabbmakaroner, penne, fusilli, tagliatelle, linguine, lasagneplattor, rigatoni, orzo, risoni, gnocchi, ravioli, tortellini, farfalle, pappardelle, cannelloni, lasagne sheets",
    "noodles" => "nudlar, nudel, noodles, noodle, ramen, udon, glasnudlar, äggnudlar, risnudlar",
    "rice" =>
      "ris, basmatiris, jasminris, risottoris, arborioris, risotto, risgryn, avorioris, rice, sushiris",
    "quinoa" => "quinoa, bulgur, couscous, matvete, korngryn, hirs, pärlkorn, matkorn, bovete",
    "bean" =>
      "bönor, böna, haricots verts, haricot verts, brytbönor, vaxbönor, gröna bönor, skärbönor, böngroddar, groddar, green beans, beans",
    "black_bean" => "svarta bönor, kidneybönor, röda bönor, black beans, kidney beans",
    "white_bean" =>
      "vita bönor, stora vita bönor, cannellinibönor, cannellini, smörbönor, borlottibönor, white beans, butter beans",
    "chickpea" => "kikärtor, kikärter, kikärta, hummus, falafel, chickpeas",
    "lentil" => "linser, belugalinser, lins, lentils",
    "almond" =>
      "mandel, mandlar, mandelspån, nötter, nötmix, nötblandning, pinjenötter, paranötter, macadamianötter, almond, almonds, nuts, pine nuts",
    "hazelnut" => "hasselnöt, hasselnötter, hazelnuts",
    "walnut" => "valnöt, valnötter, pekannötter, pekannöt, walnuts, pecans",
    "cashew" => "cashew, cashewnöt, cashewnötter, cashews",
    "pistachio" => "pistage, pistagenötter, pistaschnötter, pistasch, pistaschmandel, pistachios",
    "peanut" => "jordnöt, jordnötter, jordnötssmör, peanuts, peanut butter",
    "coconut" => "kokos, kokosnöt, kokosflingor, kokosfett, kokosolja, kokosvatten, coconut",
    "sesame" =>
      "sesam, sesamfrön, sesamfrö, chiafrön, chiafrö, linfrön, linfrö, frön, frö, fröer, solroskärnor, solrosfrön, pumpakärnor, pumpafrön, vallmofrön, sesame seeds",
    "beef" =>
      "nötkött, nöt, kött, biff, biffar, entrecote, entrecoteskivor, oxfilé, högrev, ryggbiff, rostbiff, lövbiff, flankstek, flank steak, fransyska, innanlår, grytbitar, märgpipa, oxkind, oxsvans, bringa, stek, renskav, skav, älg, älgstek, älgfärs, vilt, hjort, lever, hamburgare, burgare, nötstek, kalv, kalvkött, beef, steak",
    "mince" => "färs, köttfärs, nötfärs, blandfärs, mince, minced beef, ground beef",
    "marrow_bone" => "märgben, köttben, oxben",
    "pork" =>
      "fläsk, fläskkött, fläskfilé, fläskytterfilé, fläskkotlett, kotlett, kotletter, fläskkarré, karré, fläskstek, gris, griskött, grisfötter, stekfläsk, pulled pork, pork",
    "ribs" => "revben, revbensspjäll, fläskrevben, spareribs, short ribs, ribs, rib",
    "lamb" => "lamm, lammkött, lammstek, lammkotletter, lammracks, lammfilé, lamb",
    "ham" =>
      "skinka, julskinka, kassler, sylta, leverpastej, pastej, prosciutto, serrano, serranoskinka, pålägg, rökt skinka, ham",
    "bacon" => "bacon, sidfläsk, pancetta, guanciale, tärnat bacon",
    "sausage" =>
      "korv, korvar, falukorv, chorizo, prinskorv, varmkorv, grillkorv, isterband, salsiccia, bratwurst, kabanoss, merguez, wienerkorv, sausage, sausages, hot dogs",
    "salami" => "salami, pepperoni, nduja, medvurst, mortadella",
    "chicken" =>
      "kyckling, kycklingfilé, kycklingbröst, kycklingkött, höns, höna, chicken, chicken breast",
    "drumstick" =>
      "kycklinglår, kycklingben, kycklingklubba, kycklingklubbor, trumpinnar, trumpinne, kycklingvingar, vingar, drumsticks, chicken thighs, chicken legs",
    "whole_chicken" =>
      "hel kyckling, helkyckling, grillad kyckling, majskyckling, anka, ankbröst, anklår, gås, whole chicken, duck",
    "turkey" => "kalkon, turkey",
    "meatball" => "köttbullar, köttbulle, frikadeller, meatballs",
    "fish" =>
      "fisk, torsk, sej, kolja, sill, strömming, makrill, abborre, gös, rödspätta, hoki, vitfisk, alaska pollock, kummel, hälleflundra, piggvar, fiskpinnar, fiskbullar, fiskgratäng, fish, cod, herring",
    "salmon" => "lax, röding, öring, forell, regnbåge, gravlax, salmon, trout",
    "tuna" => "tonfisk, tuna",
    "anchovy" =>
      "ansjovis, sardeller, sardell, sardellfiléer, sardelfiléer, sardiner, sardin, anchovies, sardines",
    "roe" =>
      "löjrom, stenbitsrom, laxrom, forellrom, sikrom, torskrom, kaviar, caviar, tångkaviar, roe",
    "shrimp" => "räkor, räka, räk, scampi, jätteräkor, surimi, crabsticks, shrimp, prawns",
    "crayfish" =>
      "kräftor, kräfta, hummer, krabba, krabbkött, havskräftor, langust, lobster, crab, crayfish",
    "mussel" => "musslor, mussla, vongole, ostron, pilgrimsmusslor, mussels, clams, oysters",
    "squid" => "bläckfisk, bläckfiskringar, calamari, skaldjur, squid, octopus, seafood",
    "tomato" => "tomat, tomater, körsbärstomater, kvisttomater, tomato, tomatoes",
    "potato" =>
      "potatis, potatisar, färskpotatis, bakpotatis, klyftpotatis, potatismos, potatisbullar, potatissallad, rösti, pytt, pyttipanna, jordärtskocka, jordärtskockor, potato, potatoes",
    "sweet_potato" => "sötpotatis, sötpotatisar, sweet potato, sweet potatoes",
    "carrot" => "morot, morötter, rotfrukter, rotsaker, grönsaker, carrot, carrots, vegetables",
    "parsnip" =>
      "palsternacka, palsternackor, rotpersilja, pepparrot, svartrot, parsnip, horseradish",
    "celeriac" => "rotselleri, kålrot, celeriac",
    "celery" => "selleri, stjälkselleri, blekselleri, selleristjälk, celery",
    "beetroot" =>
      "rödbeta, rödbetor, rödbets, rödbetssallad, gulbeta, gulbetor, polkabeta, polkabetor, beetroot, beets",
    "radish" => "rädisa, rädisor, rättika, daikon, majrova, majrovor, radish, radishes",
    "onion" =>
      "lök, gul lök, gullök, silverlök, steklök, schalottenlök, schalottenlökar, lökar, onion, onions, shallot, shallots",
    "red_onion" => "rödlök, rödlökar, röd lök, red onion",
    "spring_onion" =>
      "salladslök, vårlök, knipplök, grön lök, spring onion, spring onions, scallions",
    "leek" => "purjolök, purjo, leek, leeks",
    "garlic" => "vitlök, vitlöksklyfta, vit lök, garlic",
    "ginger" => "ingefära, ingefärapasta, galangal, ginger",
    "cucumber" => "gurka, gurkor, slanggurka, cucumber",
    "zucchini" => "zucchini, squash, courgette",
    "pumpkin" => "pumpa, butternut, butternutpumpa, hokkaidopumpa, pumpkin",
    "eggplant" => "aubergine, auberginer, eggplant",
    "bell_pepper" => "paprika, paprikor, spetspaprika, bell pepper",
    "lettuce" =>
      "sallad, sallater, salladsmix, grönsallad, isbergssallad, romansallad, rucola, ruccola, ruccolasallad, machesallad, salladsblad, lettuce, salad",
    "spinach" =>
      "spenat, babyspenat, bladspenat, mangold, pak choi, bok choy, ramslök, nässlor, spinach",
    "kale" => "grönkål, svartkål, kale",
    "broccoli" => "broccoli, broccolini, sparrisbroccoli, wokgrönsaker",
    "cauliflower" => "blomkål, cauliflower",
    "cabbage" =>
      "kål, vitkål, rödkål, spetskål, savojkål, salladskål, kinakål, surkål, kimchi, coleslaw, vitkålssallad, cabbage",
    "brussels_sprout" => "brysselkål, brussels sprouts",
    "fennel" => "fänkål, fennel",
    "asparagus" => "sparris, asparagus",
    "corn" => "majs, majskorn, majskolv, majskolvar, popcorn, polenta, corn, sweetcorn",
    "peas" =>
      "ärtor, ärter, ärta, sockerärtor, sockerärter, salladsärtor, edamame, sojabönor, peas, sugar snaps",
    "mushroom" =>
      "svamp, champinjon, champinjoner, kantarell, kantareller, karljohan, shiitake, ostronskivling, portabello, skogschampinjoner, tryffel, mushroom, mushrooms",
    "avocado" => "avokado, avocado, guacamole",
    "olive" => "oliv, oliver, olives, tapenade",
    "capers" => "kapris, capers",
    "apple" => "äpple, äpplen, äppelmos, äppelklyftor, frukt, apple, apples",
    "pear" => "päron, pear, pears",
    "banana" => "banan, bananer, banana, bananas",
    "orange" =>
      "apelsin, apelsiner, clementin, clementiner, klementin, klementiner, mandarin, mandariner, satsuma, satsumas, småcitrus, citrus, citrusfrukt, citrusfrukter, blodapelsin, grapefrukt, pomerans, pomeransskal, orange, oranges",
    "grape" => "vindruva, vindruvor, druvor, grapes",
    "raisins" => "russin, korinter, dadlar, dadel, fikon, torkad frukt, raisins, dates",
    "strawberry" => "jordgubbe, jordgubbar, jordgubb, smultron, strawberries",
    "blueberry" =>
      "blåbär, svarta vinbär, svartvinbär, björnbär, bär, bärmix, blueberries, berries, blackberries",
    "raspberry" => "hallon, hjortron, raspberries",
    "lingonberry" => "lingon, tranbär, röda vinbär, vinbär, lingonberries, cranberries",
    "cherry" => "körsbär, bigarråer, cherry, cherries",
    "plum" => "plommon, katrinplommon, plum, plums, prunes",
    "peach" =>
      "persika, persikor, nektarin, nektariner, aprikos, aprikoser, kaki, sharon, peach, peaches, apricots",
    "pomegranate" => "granatäpple, granatäpplen, granatäppelkärnor, pomegranate",
    "kiwi" => "kiwi, kiwifrukt",
    "mango" => "mango, papaya",
    "pineapple" => "ananas, pineapple",
    "watermelon" => "melon, vattenmelon, honungsmelon, galiamelon, cantaloupe, watermelon",
    "rhubarb" => "rabarber, rhubarb",
    "honey" => "honung, honey",
    "yeast" => "jäst, torrjäst, färskjäst, kronjäst, jästflingor, yeast",
    "baking_powder" =>
      "bakpulver, bikarbonat, vinsten, gelatin, gelatinblad, pektin, baking powder, baking soda",
    "water" =>
      "vatten, kolsyrat vatten, mineralvatten, bubbelvatten, loka, ramlösa, sparkling water, water",
    "frozen" => "is, isbitar, frysvaror, ice"
  }

  # What it's flavoured with.
  @flavours %{
    "salt" => "salt, flingsalt, havssalt, grovsalt, kryddsalt, örtsalt",
    "pepper" =>
      "peppar, svartpeppar, vitpeppar, grönpeppar, rosépeppar, kryddpeppar, citronpeppar, pepparkorn, pepper",
    "paprika_powder" =>
      "paprikapulver, paprikakrydda, rökt paprika, cayenne, cayennepeppar, chilipulver, chilipeppar, piment d espelette, piment, gochugaru, pimenton",
    "curry" => "curry, currypulver, gurkmeja, turmeric",
    "cinnamon" => "kanel, kanelstång, kanelstänger, cinnamon",
    "bay_leaf" => "lagerblad, lagerbär, bay leaf, bay leaves",
    "star_anise" => "stjärnanis, star anise",
    "nutmeg" => "muskot, muskotnöt, muskotblomma, nutmeg",
    "clove" => "nejlika, nejlikor, kryddnejlika, kryddnejlikor, cloves",
    "cumin" =>
      "spiskummin, kummin, kumminfrön, korianderfrön, fänkålsfrön, dillfrön, bockhornsklöver, anis, anisfrön, cumin",
    "saffron" => "saffran, saffron",
    "vanilla" =>
      "vanilj, vaniljstång, vaniljstänger, vaniljsocker, vaniljextrakt, vaniljpulver, vaniljpasta, vaniljessens, vanilla",
    "cardamom" => "kardemumma, kardemummakärnor, cardamom",
    "chili" => "chili, chilifrukt, chilifrukter, chile, habanero, röd chili, färsk chili",
    "jalapeno" => "jalapeño, jalapeños, grön chili",
    "dried_chili" =>
      "chiliflingor, chiliflakes, torkad chili, anchochili, ancho, guajillochili, guajillo, chipotle, chile de arbol, peperoncini, peperoncino, chili flakes",
    "basil" => "basilika, thaibasilika, basil",
    "parsley" => "persilja, bladpersilja, körvel, parsley",
    "dill" => "dill, dillkronor",
    "chives" => "gräslök, citrongräs, chives, lemongrass",
    "cilantro" => "koriander, krasse, cilantro, coriander",
    "mint" => "mynta, citronmeliss, mint",
    "rosemary" => "rosmarin, rosemary",
    "thyme" => "timjan, örtbukett, bouquet garni, thyme",
    "oregano" =>
      "oregano, mejram, örter, provensalska örter, herbes de provence, italiensk örtkrydda",
    "sage" => "salvia, sage",
    "tarragon" => "dragon, tarragon",
    "lemon" =>
      "citron, citroner, citronsaft, citronjuice, citronskal, citronklyftor, lemon, lemons, lemon juice",
    "lime" => "lime, limefrukt, limejuice, limesaft, lime juice"
  }

  # What a household keeps and nobody eats.
  @things %{
    "cleaner" =>
      "rengöringsmedel, rengöring, allrengöring, rengöringsspray, fönsterputs, toarengöring, toalettrengöring, ajax, såpa, propplösare, avkalkning, klorin, cleaner",
    "dish_soap" =>
      "diskmedel, maskindiskmedel, maskindisk, maskindisktabletter, disktabletter, spolglans, diskmaskinstabletter, yes, washing up liquid",
    "detergent" => "tvättmedel, tvätt, sköljmedel, fläckborttagning, detergent",
    "toilet_paper" =>
      "toalettpapper, toapapper, hushållspapper, servett, servetter, näsdukar, papper, toilet paper, kitchen roll",
    "soap" =>
      "tvål, schampo, shampoo, balsam, duschkräm, duschtvål, handtvål, handkräm, hudkräm, hudlotion, solkräm, deo, deodorant, raklödder, rakhyvel, rakblad, soap",
    "toothpaste" =>
      "tandkräm, tandborste, tandborstar, tandborst, tandtråd, munskölj, toothpaste, toothbrush",
    "sponge" =>
      "disksvamp, disksvampar, disktrasa, disktrasor, diskborste, diskborstar, svinto, trasor, sponge",
    "bin_bag" =>
      "soppåsar, sopsäckar, avfallspåse, avfallspåsar, fryspåsar, plastpåsar, bärkasse, bin bags",
    "foil" =>
      "aluminiumfolie, folie, bakplåtspapper, bakpapper, plastfolie, smörpapper, muffinsformar, foil",
    "pet_food" => "kattmat, hundmat, kattsand, hundgodis, kattgodis, tuggben, cat food, dog food",
    "nappies" =>
      "blöja, blöjor, våtservett, våtservetter, tvättlappar, bindor, tamponger, nappies, wet wipes",
    "battery" => "batteri, batterier, glödlampa, glödlampor, led lampa, batteries, light bulb",
    "candle" =>
      "stearinljus, värmeljus, kronljus, blockljus, antikljus, gravljus, doftljus, marschall, marschaller, tändstickor, tändare, tändpåsar, candles, matches",
    "flowers" =>
      "blommor, blomma, bukett, tulpaner, rosor, krukväxt, krukväxter, julstjärna, amaryllis, hyacint, hyacinter, flowers",
    "medicine" =>
      "medicin, vitamin, vitaminer, plåster, alvedon, ipren, värktabletter, nässpray, halstabletter, resorb, medicine, vitamins",
    "gift" =>
      "present, presenter, presentkort, presentpapper, inslagspapper, inslagspapper jul, presentsnöre, julklapp, julklappar",
    "cotton_buds" => "bomullspinnar, bomull, bomullsrondeller, tops, topz, cotton buds"
  }

  # What there's no picture of, and holds a word there is one of: a "skål" is no "kål".
  @nothing "kålrabbi, krusbär, havtorn, passionsfrukt, kronärtskocka, kronärtskockor, skål, skålar, glas, kost, kvast, kompost, rost, post, trosor, stekpanna, kastrull"

  # Words that only count on their own: inside others they mean something else ("te" in "tefat").
  @alone ~w(ham oil ice ale rum gin fil ipa tea nöt yes loka lätta flora präst bea kött lager
    msg cola coca rib sake dates cod crab deo ancho piment lins oliv frö chai gris vilt stock grana
    dijon kale fanta gås anka tops corn mint mince steak present orange bilar stek lever tvätt skav sprit)

  # Short words a compound may begin with: "laxsida", "lökringar".
  @first ~w(lax lök ägg räk)

  # Words for how a thing is, that begin like something else: "färsk" is no "färs".
  @says_nothing ~w(färsk färska färskt mjölig mjöliga salta saltad saltade saltat sockrad sockrade
    sockerfri sockerfritt kryddig kryddiga kryddad kryddade kryddat kryddstark smörig smöriga
    äggfri mjölkfri mjölkfritt citronig chokladig vinter kaffefri)

  # Between what a thing is and what more there is to say of it.
  @between ~w(från med utan i på eller för till och av à samt from with without in or for and of)

  @most 3

  # é and the like as they're often written without; å, ä and ö are letters of their own.
  @plain %{
    ?é => ?e,
    ?è => ?e,
    ?ê => ?e,
    ?ë => ?e,
    ?á => ?a,
    ?à => ?a,
    ?â => ?a,
    ?î => ?i,
    ?í => ?i,
    ?ï => ?i,
    ?ó => ?o,
    ?ô => ?o,
    ?ñ => ?n,
    ?ú => ?u,
    ?û => ?u,
    ?ü => ?u,
    ?ç => ?c,
    ?ø => ?ö,
    ?æ => ?ä
  }

  plain = fn text ->
    text
    |> String.downcase()
    |> String.to_charlist()
    |> Enum.map(&Map.get(@plain, &1, &1))
    |> List.to_string()
    |> String.trim()
  end

  alone = MapSet.new(@alone, plain)
  first = MapSet.new(@first, plain)

  words =
    for {rank, pictures} <- [{3, @things}, {3, @made}, {2, @foods}, {1, @flavours}],
        {picture, words} <- pictures,
        word <- String.split(words, ","),
        do: {plain.(word), {rank, picture}}

  words = for(word <- String.split(@nothing, ","), do: {plain.(word), {3, nil}}) ++ words

  twice = words |> Enum.frequencies_by(&elem(&1, 0)) |> Enum.filter(&(elem(&1, 1) > 1))
  if twice != [], do: raise("asks for two pictures: #{inspect(twice)}")

  {phrases, words} = Enum.split_with(words, fn {word, _} -> String.contains?(word, " ") end)

  # What a word asks for: `{rank, picture}`, and where in another word it may stand.
  @words Map.new(words, fn {word, {_rank, picture} = asks} ->
           place =
             cond do
               picture == nil -> :last
               word in alone or String.length(word) < 3 -> :alone
               word in first or String.length(word) > 3 -> :anywhere
               true -> :last
             end

           {word, {asks, place}}
         end)
  @phrases Map.new(phrases, fn {phrase, {_rank, picture}} -> {phrase, picture} end)
  @longest_phrase phrases |> Enum.map(fn {p, _} -> length(String.split(p)) end) |> Enum.max()
  @between_words MapSet.new(@between)
  @skipped MapSet.new(@says_nothing)

  @doc "Every picture some word asks for."
  @spec pictures() :: [String.t()]
  def pictures, do: Enum.flat_map([@things, @made, @foods, @flavours], &Map.keys/1) |> Enum.uniq()

  @doc """
  The picture the words in `name` ask for, or nil.

      iex> Tore.Pantry.PictureWords.picture("Vitlöksbaguetter")
      "baguette"
      iex> Tore.Pantry.PictureWords.picture("olja från soltorkade tomater")
      "olive_oil"
      iex> Tore.Pantry.PictureWords.picture("röd lök")
      "red_onion"
      iex> Tore.Pantry.PictureWords.picture("Tidning")
      nil
  """
  @spec picture(String.t()) :: String.t() | nil
  def picture(name) do
    name
    |> String.downcase()
    |> read("", [], [])
    |> Enum.find_value(fn said -> phrase(said) || best(said) end)
  end

  # The words of each part of the name, in order: a comma, a bracket or an ampersand parts them too.
  defp read(<<c::utf8, rest::binary>>, word, words, parts) do
    case Map.get(@plain, c, c) do
      c when c in ?a..?z or c in [?å, ?ä, ?ö] ->
        read(rest, <<word::binary, c::utf8>>, words, parts)

      c when c in [?,, ?(, ?&, ?+, ?/] ->
        read(rest, "", [], part(said(word, words, parts)))

      _ ->
        between(rest, said(word, words, parts))
    end
  end

  defp read("", word, words, parts),
    do: word |> said(words, parts) |> part() |> Enum.reverse()

  defp between(rest, {words, parts}), do: read(rest, "", words, parts)

  defp said("", words, parts), do: {words, parts}

  defp said(word, words, parts) do
    cond do
      word in @between_words -> {[], part({words, parts})}
      word in @skipped -> {words, parts}
      true -> {[word | words], parts}
    end
  end

  defp part({[], parts}), do: parts
  defp part({words, parts}), do: [Enum.reverse(words) | parts]

  defp phrase([_, _ | _] = words) do
    Enum.find_value(@longest_phrase..2//-1, fn size ->
      words
      |> Enum.chunk_every(size, 1, :discard)
      |> Enum.find_value(&Map.get(@phrases, Enum.join(&1, " ")))
    end)
  end

  defp phrase(_words), do: nil

  # The word that says most, and of those that say as much the last.
  defp best(words) do
    Enum.reduce_while(Enum.reverse(words), nil, fn word, best ->
      case {asks(word), best} do
        {{@most, _picture} = asks, _best} -> {:halt, asks}
        {{rank, _} = asks, {than, _}} when rank > than -> {:cont, asks}
        {asks, nil} -> {:cont, asks}
        {_asks, best} -> {:cont, best}
      end
    end)
    |> case do
      nil -> nil
      {_rank, picture} -> picture
    end
  end

  defp asks(word) do
    case @words do
      %{^word => {asks, _place}} -> asks
      _ -> ends(word) || begins(word, byte_size(word) - 1)
    end
  end

  # The longest word it ends with.
  defp ends(<<_::utf8, rest::binary>>) when byte_size(rest) >= 3 do
    case @words do
      %{^rest => {asks, place}} when place != :alone -> asks
      _ -> ends(rest)
    end
  end

  defp ends(_word), do: nil

  # The longest word it begins with.
  defp begins(word, size) when size >= 3 do
    start = binary_part(word, 0, size)

    case @words do
      %{^start => {asks, :anywhere}} -> asks
      _ -> begins(word, size - 1)
    end
  end

  defp begins(_word, _size), do: nil
end
