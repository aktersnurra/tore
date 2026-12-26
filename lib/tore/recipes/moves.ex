defmodule Tore.Recipes.Moves do
  @moduledoc """
  A recipe as moves: what the kitchen on screen acts out at the stove, step by step.

  A move says what is done (`do`: chop, drop, pour, flip, mix, wait, tip, drain, roll, layer, bake
  or show), to which food (`food`, a kind the stove knows: `Tore.Pantry.Icons.kind/1`), in which gear (`to`, `from`),
  with the cook's own instruction as `text` and the amounts as `how`. The full list of moves and
  gear is in `docs/specs/kitchen.md`; `assets/js/kitchen/scores.js` reads it.

  pi writes the best moves, since it reads the whole recipe (`save_moves`, kept in the recipe's
  `moves`). A recipe without them still cooks: `derive/2` reads its steps' verbs, in Swedish or
  English, and asks no model. What it can't place becomes `show`, the words alone, so nothing in
  the recipe is lost.
  """

  use Gettext, backend: ToreWeb.Gettext

  alias Tore.Pantry.Icons
  alias Tore.Recipes
  alias Tore.Recipes.Recipe

  @moves ~w(chop drop pour flip mix wait tip drain roll layer bake show)
  @gear ~w(pan pot saucepan grill bowl dish plate pan2 pot2 saucepan2 bowl2 dish2)
  # What the kitchen plays and has room to show (`assets/js/kitchen/scores.js`); it cuts the rest.
  @max_parts 8
  @max_steps 24
  @max_text 110
  @max_how 60

  @type step :: %{required(String.t()) => term()}
  @type part :: %{required(String.t()) => term()}

  @doc "The moves there are."
  @spec moves() :: [String.t()]
  def moves, do: @moves

  @doc "What things are done in."
  @spec gear() :: [String.t()]
  def gear, do: @gear

  @doc "The recipe's moves for `servings`: the ones pi wrote, otherwise read from its steps."
  @spec for_recipe(Recipe.t(), pos_integer()) :: [part()]
  def for_recipe(%Recipe{moves: json} = recipe, servings) when is_binary(json) do
    json |> Jason.decode!() |> scale(recipe.base_servings, servings)
  end

  def for_recipe(%Recipe{} = recipe, servings), do: derive(recipe, servings)

  @doc """
  Checks moves as pi sends them: `{:ok, parts}` with only what the kitchen reads, or
  `{:error, reason}` naming the step that is wrong, for pi to fix.
  """
  @spec validate(term()) :: {:ok, [part()]} | {:error, String.t()}
  def validate(parts) when is_list(parts) and length(parts) > @max_parts,
    do: {:error, "at most #{@max_parts} parts"}

  def validate([_ | _] = parts) do
    parts
    |> Enum.with_index(1)
    |> Enum.reduce_while({:ok, []}, fn {part, n}, {:ok, done} ->
      case validate_part(part, n) do
        {:ok, part} -> {:cont, {:ok, [part | done]}}
        {:error, _reason} = error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, parts} -> {:ok, Enum.reverse(parts)}
      error -> error
    end
  end

  def validate(_parts), do: {:error, "parts must be a list with at least one part"}

  defp validate_part(%{"steps" => steps}, n) when is_list(steps) and length(steps) > @max_steps,
    do: {:error, "part #{n} has #{length(steps)} steps; the most is #{@max_steps}"}

  defp validate_part(%{"steps" => [_ | _] = steps} = part, n) do
    steps
    |> Enum.with_index(1)
    |> Enum.find_value(fn {step, i} ->
      reason = wrong(step)
      reason && {:error, "part #{n}, step #{i}: #{reason}"}
    end)
    |> case do
      nil ->
        {:ok, %{"name" => part["name"] || "", "steps" => Enum.map(steps, &keep_known/1)}}

      error ->
        error
    end
  end

  defp validate_part(_part, n), do: {:error, "part #{n} has no steps"}

  defp wrong(%{"do" => move, "text" => text} = step) when is_binary(text) and text != "" do
    cond do
      move not in @moves ->
        "do must be one of #{Enum.join(@moves, ", ")}"

      move != "show" and step["to"] not in @gear ->
        "to must be one of #{Enum.join(@gear, ", ")}"

      move == "tip" and step["from"] not in @gear ->
        "tip needs from"

      move in ~w(chop drop pour flip) and foods(step) == [] ->
        "#{move} needs food"

      unknown = Enum.find(foods(step), &(not known_food?(move, &1))) ->
        "#{inspect(unknown)} isn't a food there is a picture of"

      String.length(text) > @max_text ->
        "text is #{String.length(text)} characters; the most is #{@max_text}"

      is_binary(step["how"]) and String.length(step["how"]) > @max_how ->
        "how is #{String.length(step["how"])} characters; the most is #{@max_how}"

      true ->
        nil
    end
  end

  defp wrong(_step), do: "needs do and text"

  defp foods(step), do: List.wrap(step["food"])

  defp known_food?("layer", food), do: food in @gear or Icons.known?(food)
  defp known_food?(_move, food), do: Icons.known?(food)

  defp keep_known(step) do
    step
    |> Map.take(~w(do food to from text how min bg keep times color out))
    |> Map.put("food", step |> foods() |> Enum.map(&Icons.kind/1))
  end

  # ── Amounts for another number of servings ────────────────────────────────

  @amount ~r/(\d+(?:[.,]\d+)?)(?=\s*(?:g|kg|ml|cl|dl|l|msk|tsk|krm|st|burk|burkar|klyftor|klyfta|paket|påse|påsar|knippe|tbsp|tsp|cups?)\b)/u

  defp scale(parts, base, servings) when base in [nil, servings], do: parts

  defp scale(parts, base, servings) do
    for part <- parts do
      Map.update!(part, "steps", fn steps ->
        Enum.map(steps, &scale_step(&1, base, servings))
      end)
    end
  end

  defp scale_step(%{"how" => how} = step, base, servings) when is_binary(how) do
    Map.put(
      step,
      "how",
      Regex.replace(@amount, how, fn _, n ->
        n
        |> String.replace(",", ".")
        |> Decimal.new()
        |> Recipes.scale_quantity(base, servings)
        |> number()
      end)
    )
  end

  defp scale_step(step, _base, _servings), do: step

  # ── Moves read from the steps' words ──────────────────────────────────────

  # Each move's verbs, as a recipe commands them, Swedish then English. Whole words only, so
  # "riven ost" isn't something to do.
  @verbs [
    {"serve", ~w(servera garnera serve garnish)},
    {"drain", ~w(sila drain strain)},
    {"roll", ~w(kavla forma rulla platta roll shape)},
    {"layer", ~w(varva layer)},
    {"bake", ~w(grädda gratinera ugnsbaka ugnsrosta bake)},
    {"chop", ~w(skala skiva hacka finhacka grovhacka tärna strimla klyfta halvera dela skär riv
         finriv krossa mortla putsa ansa rensa chop slice dice peel grate cut halve mince trim)},
    {"flip", ~w(stek bryn fräs grilla halstra woka rosta fry sear brown sauté saute grill roast)},
    {"wait", ~w(koka sjud puttra småkoka marinera blötlägg låt vila jäs svalna boil simmer let
         rest marinate soak)},
    {"mix", ~w(rör vispa blanda mixa knåda mosa arbeta stir whisk mix blend knead mash combine)},
    {"drop", ~w(lägg smält knäck släng put melt crack)},
    {"pour", ~w(häll tillsätt ringla späd strö krydda salta peppra smaka pressa vänd pour add
         sprinkle season squeeze fold)},
    {"show", ~w(sätt värm förvärm hetta ta torka tillaga preheat heat take pat cook)}
  ]

  # Where the words say it happens: "stekpannan" is a pan, "forma" and "pannkakor" aren't places.
  # What was made in a bowl is named by what it became.
  @mixture ~S"\p{L}*(?:smet|sås|röra|blandning|dressing|marinad|batter|sauce|mixture)\p{L}*"

  # What a recipe takes for granted, so it isn't among its ingredients.
  @staples [
    {"water", ~w(vatten water)},
    {"olive_oil", ~w(olja olivolja rapsolja oil)},
    {"salt", ~w(salt peppar pepper)},
    {"butter", ~w(smör butter)}
  ]

  @fats ~w(butter olive_oil)
  # What is boiled on its own, and how long when the recipe doesn't say.
  @boils %{
    "pasta" => 10,
    "noodles" => 4,
    "potato" => 20,
    "rice" => 18,
    "quinoa" => 15,
    "egg" => 8
  }
  @boiled Map.keys(@boils)
  @big ~w(pasta potato)
  # Poured rather than put in.
  @poured ~w(cream milk tin lemon lime soup rice lentil flour corn jar olive_oil wine water sugar
    salt vinegar honey maple_syrup beer juice oats quinoa yogurt coffee chocolate)

  @doc "Moves read from the recipe's own steps, or its instructions when it has none."
  @spec derive(Recipe.t(), pos_integer()) :: [part()]
  def derive(%Recipe{} = recipe, servings) do
    things = things(recipe, servings)

    clauses =
      recipe
      |> steps()
      |> Enum.flat_map(&clauses(&1, things))
      |> Enum.reject(&(&1.verb == "serve"))

    {steps, _kitchen} =
      clauses
      |> Enum.with_index()
      |> Enum.flat_map_reduce(
        %{in: %{}, at: nil, cut: [], cooked: MapSet.new(), oven: nil},
        fn {clause, i}, kitchen ->
          {steps, after_it} = play(clause, Enum.drop(clauses, i + 1), kitchen)
          {steps, %{after_it | cut: if(clause.verb == "chop", do: clause.things, else: [])}}
        end
      )

    [%{"name" => "", "steps" => steps}]
  end

  defp steps(recipe) do
    case Recipes.cook_steps(recipe) do
      [] ->
        for line <- String.split(recipe.instructions || "", ~r/\R+/u, trim: true),
            line = String.replace(line, ~r/^\s*(?:\d+[.)]|[-*•])\s*/u, ""),
            line != "",
            do: %{text: line, min: nil, names: []}

      steps ->
        for step <- steps,
            text = step["action"] || step["text"],
            is_binary(text),
            do: %{
              text: text,
              min: step["duration_minutes"] || step["minutes"],
              names: step["ingredients"] || []
            }
    end
  end

  # "18 minuter", "8-10 min", "1 timme": the longer of a span, since that is when to look again.
  defp minutes(text) do
    case Regex.run(~r/(\d+)(?:\s*[-–]\s*(\d+))?\s*(min|tim|hour)/iu, text) do
      [_, low, high, unit] ->
        String.to_integer(if high == "", do: low, else: high) * if(unit == "min", do: 1, else: 60)

      nil ->
        nil
    end
  end

  # What the recipe takes: `words` are its name's, each with its stem, and `like` the stems of what
  # its picture and its kind stand for.
  defp things(recipe, servings) do
    shown = &Icons.shown(&1.ingredient.icon, &1.ingredient.category, &1.ingredient.name)

    like =
      recipe.recipe_ingredients
      |> Enum.map(shown)
      |> Enum.flat_map(&[&1, Icons.kind(&1)])
      |> Icons.stand_for()

    for ri <- recipe.recipe_ingredients do
      picture = shown.(ri)
      kind = Icons.kind(picture)
      name = ri.ingredient.name

      %{
        name: name,
        words:
          for(
            word <- name |> String.downcase() |> words(),
            byte_size(word) > 2,
            do: {word, stem(word)}
          ),
        like:
          for(
            looks <- Enum.uniq([picture, kind]),
            word <- like |> Map.get(looks, "") |> String.downcase() |> words(),
            do: stem(word)
          ),
        icon: kind,
        amount:
          Tore.Shop.amount_label(%{
            quantity: Recipes.scale_quantity(ri.quantity, recipe.base_servings, servings),
            unit: ri.unit
          }) || ""
      }
    end
  end

  defp number(%Decimal{} = d),
    do: d |> Decimal.normalize() |> Decimal.to_string(:normal) |> String.replace(".", ",")

  # A step's text as the things it asks for, in order: one clause per verb. Its time belongs to
  # the clause that takes time.
  defp clauses(%{text: text, min: min, names: names}, things) do
    named = Enum.filter(things, fn t -> Enum.any?(names, &same?(&1, t.name)) end)

    clauses =
      text
      |> String.split(~r/(?<=[.!?])\s+/u, trim: true)
      |> Enum.flat_map(&split_sentence/1)
      |> Enum.map(fn {text, glue} ->
        %{
          text: sentence(text),
          glue: Enum.join(glue),
          verb: verb(text),
          things: mentioned(text, things),
          min: minutes(text)
        }
      end)
      |> join_same()

    # The step's time is the last slow thing's in it, unless the words already gave theirs.
    slow = Enum.find_index(Enum.reverse(clauses), &(&1.verb in ~w(wait bake flip mix)))
    slow = slow && Enum.all?(clauses, &is_nil(&1.min)) && length(clauses) - 1 - slow

    clauses
    |> Enum.with_index()
    |> Enum.map(fn {clause, i} ->
      clause = if i === slow, do: %{clause | min: min}, else: clause
      # A single thing to do, with what it's done to named only in the step's list.
      if clause.things == [] and length(clauses) == 1, do: %{clause | things: named}, else: clause
    end)
  end

  defp same?(a, b), do: String.downcase(a) == String.downcase(b)

  # Splits before a verb that follows "och", "medan du", "and" or a comma.
  defp split_sentence(sentence) do
    ~r/(?:,\s*|\s+)(?:och|and|sedan|medan du|while you|then)\s+(?:sedan\s+)?|,\s+/u
    |> Regex.split(sentence, include_captures: true)
    |> Enum.chunk_every(2)
    |> Enum.reduce([], fn
      [text | glue], [] ->
        [{text, glue}]

      [text | glue], [{last, last_glue} | rest] = done ->
        if starts_with_verb?(text),
          do: [{text, glue} | done],
          else: [{last <> Enum.join(last_glue) <> text, glue} | rest]
    end)
    |> Enum.reverse()
  end

  defp starts_with_verb?(text) do
    case words(String.downcase(text)) do
      [first | _] -> verb_of(first) != nil
      [] -> false
    end
  end

  # "Skala och skiva löken": two verbs for one thing to do.
  defp join_same([%{verb: verb, things: [], glue: glue} = a, %{verb: verb} = b | rest])
       when glue != "" do
    text = String.trim_trailing(a.text, ".") <> glue <> lower_first(b.text)
    join_same([%{b | text: sentence(text)} | rest])
  end

  defp join_same([clause | rest]), do: [clause | join_same(rest)]
  defp join_same([]), do: []

  defp sentence(text) do
    text = String.trim(text) |> String.trim_trailing(".") |> String.trim_trailing(",")
    {first, rest} = String.split_at(text, 1)
    String.upcase(first) <> rest <> "."
  end

  defp lower_first(text) do
    {first, rest} = String.split_at(text, 1)
    String.downcase(first) <> rest
  end

  defp words(text), do: Regex.scan(~r/\p{L}+/u, text) |> List.flatten()

  defp verb(text) do
    lower = String.downcase(text)
    first = lower |> words() |> Enum.find_value(&verb_of/1)
    oven? = Regex.match?(~r/\b(?:i|in the|av) (?:\p{L}+ )?(?:ugn(?:en)?|oven)\b/u, lower)

    cond do
      Regex.match?(~r/^(?:sätt|värm|förvärm|preheat|heat)\b.*(?:ugn|oven)/u, lower) -> "oven"
      Regex.match?(~r/^(?:häll|pour|drain) (?:av|bort|off)\b/u, lower) -> "drain"
      Regex.match?(~r/^(?:ta|take)\b/u, lower) -> "show"
      oven? and first in [nil | ~w(flip wait show pour drop)] -> "bake"
      true -> first || "show"
    end
  end

  # A verb that's in two moves is the first one's.
  @move_of for {move, verbs} <- Enum.reverse(@verbs), verb <- verbs, into: %{}, do: {verb, move}
  defp verb_of(word), do: @move_of[word]

  # The recipe's things a clause names, in the recipe's order, then what is taken for granted.
  defp mentioned(text, things) do
    stems = text |> String.downcase() |> words() |> Enum.map(&stem/1)
    named = Enum.flat_map(stems, &named_by(&1, things))
    found = Enum.filter(things, &(&1 in named))
    have = Enum.map(found, & &1.icon)

    staples =
      for {icon, starts} <- @staples,
          icon not in have,
          Enum.any?(stems, fn s -> Enum.any?(starts, &String.starts_with?(&1, s)) end),
          do: %{name: hd(starts), words: [], icon: icon, amount: ""}

    Enum.uniq_by(found ++ staples, & &1.icon)
  end

  defp called?({word, stem}, said), do: said == word or said == stem

  # "löken", "lök": the word without its Swedish ending. Verbs keep theirs, so "stek" isn't "stekt".
  defp stem(word) do
    Enum.find_value(~w(arna erna orna na en et n t), word, fn ending ->
      stem = String.trim_trailing(word, ending)
      if stem != word and String.length(stem) >= 3, do: stem
    end)
  end

  @kinds %{
    "kött" => ~w(beef pork lamb),
    "färs" => ~w(beef pork),
    "fisk" => ~w(fish salmon tuna),
    "nudl" => ~w(noodles)
  }

  # The things a word names: "löken" is the onion, and the garlic (vitlök) only if there is no
  # onion. What a compound ends with says more than what it begins with, so "mjölet" is the vetemjöl
  # and not the mjölk. "Kycklingen" is the kycklinglårfilé, "färsen" the nötfärs, "köttet" whatever meat it is,
  # and "pastan" the spaghetti, whose picture stands for that (`Tore.Pantry.Icons`).
  defp named_by(stem, things) do
    if String.length(stem) < 3 or verb_of(stem) do
      []
    else
      [
        fn t -> t.words != [] and called?(List.last(t.words), stem) end,
        fn t -> Enum.any?(t.words, &called?(&1, stem)) end,
        fn t -> Enum.any?(t.words, fn {word, _stem} -> String.ends_with?(word, stem) end) end,
        fn t -> Enum.any?(t.words, fn {word, _stem} -> String.starts_with?(word, stem) end) end,
        fn t -> t.icon in Map.get(@kinds, stem, []) or stem in t.like end
      ]
      |> Enum.find_value([], fn fits ->
        case Enum.filter(things, fits) do
          [] -> nil
          found -> found
        end
      end)
    end
  end

  defp place(text) do
    cond do
      text =~ ~r/(?<!\p{L})\p{L}*form(?:en)?(?!\p{L})|plåt|långpanna|baking (?:dish|tray)/iu ->
        "dish"

      text =~ ~r/kastrull|saucepan/iu ->
        "saucepan"

      text =~ ~r/gryt|\bpot\b/iu ->
        "pot"

      text =~ ~r/pann(?!kak)|\bpan\b|skillet/iu ->
        "pan"

      text =~ ~r/bunke|skål|\bbowl/iu ->
        "bowl"

      text =~ ~r/grillen|gallret/iu ->
        "grill"

      true ->
        nil
    end
  end

  # ── One clause at the stove ───────────────────────────────────────────────

  # `kitchen` is what lies in which gear (`in`), the gear last used (`at`), what was cut just now
  # (`cut`, for "chop the onion and fry it"), what has been cooked, and the oven's temperature.
  defp play(%{verb: "oven"} = clause, _next, kitchen) do
    {[], %{kitchen | oven: degrees(clause.text) || kitchen.oven}}
  end

  defp play(%{verb: "chop"} = clause, next, kitchen) do
    raw = Enum.reject(clause.things, &MapSet.member?(kitchen.cooked, &1.icon))

    if raw == [],
      do: say(clause, kitchen),
      else: into(clause, "chop", raw, board_to(raw, next, kitchen), kitchen)
  end

  defp play(%{verb: "flip"} = clause, _next, kitchen) do
    gear = if clause.text =~ ~r/grill/iu, do: "grill", else: "pan"
    {lying, new} = split(clause.things, kitchen)
    {fat, food} = Enum.split_with(new, &(&1.icon in @fats))
    lying = if lying == [] and food == [], do: kitchen.cut, else: lying
    {fats, kitchen} = fats(fat, gear, kitchen)

    # What waits elsewhere: cut in a bowl, or the batter when the clause names nothing.
    from =
      (lying |> Enum.map(&in_gear(&1, kitchen)) |> Enum.uniq() |> List.delete(gear)) ++
        if(lying == [] and food == [] and empty?(gear, kitchen),
          do: List.wrap(kitchen.at),
          else: []
        )

    {steps, kitchen} =
      cond do
        food == [] and from != [] ->
          {first, [last]} = Enum.split(from, -1)
          {tips, kitchen} = Enum.flat_map_reduce(first, kitchen, &tip(&1, gear, nil, &2))
          {fry, kitchen} = tip(last, gear, clause.text, kitchen)
          {tips ++ Enum.map(fry, &Map.merge(&1, time(clause.min || 4))), cooked(kitchen, gear)}

        food == [] ->
          work(clause, "mix", gear, clause.text, kitchen)

        true ->
          {tips, kitchen} = Enum.flat_map_reduce(from, kitchen, &tip(&1, gear, nil, &2))

          {fry, kitchen} =
            case food do
              [_one] -> into(clause, "flip", food, gear, kitchen)
              _more -> into(%{clause | min: clause.min || 4}, "drop", food, gear, kitchen)
            end

          {tips ++ fry, kitchen}
      end

    {fats ++ steps, kitchen}
  end

  defp play(%{verb: "wait"} = clause, _next, kitchen) do
    {lying, new} = split(clause.things, kitchen)
    boiled = Enum.filter(new, &(&1.icon in @boiled))

    cond do
      boiled != [] ->
        into(
          %{clause | min: clause.min || @boils[hd(boiled).icon]},
          how_in(boiled),
          boiled,
          boiler(boiled, kitchen),
          kitchen
        )

      new != [] and kitchen.at ->
        into(clause, how_in(new), new, kitchen.at, kitchen)

      true ->
        work(clause, "wait", where(lying, kitchen) || kitchen.at, clause.text, kitchen)
    end
  end

  defp play(%{verb: "bake"} = clause, _next, kitchen) do
    {lying, new} = split(clause.things, kitchen)
    from = where(lying, kitchen)
    gear = if from in ["pan", "pot"] and place(clause.text) == nil, do: from, else: "dish"

    {moved, kitchen} =
      if from in [nil, gear], do: {[], kitchen}, else: tip(from, gear, nil, kitchen)

    {more, kitchen} = if new == [], do: {[], kitchen}, else: put(new, gear, kitchen)
    # "Grädda i 20 minuter": what stood ready in a bowl or pan goes in.
    {rest, kitchen} =
      if moved == [] and more == [] and empty?(gear, kitchen) and kitchen.at,
        do: tip(kitchen.at, gear, nil, kitchen),
        else: {[], kitchen}

    how = if degrees(clause.text), do: "", else: "#{kitchen.oven || 200} grader"
    {bake, kitchen} = work(%{clause | min: clause.min || 20}, "bake", gear, clause.text, kitchen)
    {moved ++ more ++ rest ++ Enum.map(bake, &Map.put(&1, "how", how)), kitchen}
  end

  defp play(%{verb: verb} = clause, _next, kitchen) when verb in ~w(drop pour) do
    gear =
      place(clause.text) || kitchen.at ||
        if(clause.text =~ ~r/smält|melt/iu, do: "pan", else: "bowl")

    {lying, new} = split(clause.things, kitchen)
    over = where(lying, kitchen)
    lying = Enum.reject(lying, &(in_gear(&1, kitchen) == gear))

    cond do
      clause.things == [] ->
        mixture(clause, kitchen) || say(clause, kitchen)

      # "Häll såsen över laxen": the bowl's, where the salmon is.
      new == [] and clause.text =~ ~r/#{@mixture}/iu and over not in ~w(bowl bowl2) and
          not empty?("bowl", kitchen) ->
        tip("bowl", over, clause.text, kitchen)

      lying == [] and new == [] ->
        say(clause, kitchen)

      lying == [] ->
        into(clause, how_in(new), new, gear, kitchen)

      true ->
        {moved, kitchen} = fetch(lying, gear, clause, kitchen)
        {more, kitchen} = if new == [], do: {[], kitchen}, else: put(new, gear, kitchen)
        {moved ++ more, kitchen}
    end
  end

  defp play(%{verb: "mix"} = clause, _next, kitchen) do
    {lying, new} = split(clause.things, kitchen)
    in_it? = clause.text =~ ~r/^\p{L}+ (?:in|i|ner|ned|down)\b/u
    gears = lying |> Enum.map(&in_gear(&1, kitchen)) |> Enum.uniq()
    # Of two, the one on the stove; of two there, the last one, where the sauce is.
    on_hob = gears |> Enum.filter(&(&1 in ~w(pan pot saucepan))) |> List.last()

    gear =
      place(clause.text) || on_hob || List.first(gears) ||
        ((new == [] or in_it?) && kitchen.at) || "bowl"

    cond do
      new != [] ->
        into(clause, how_in(new), new, gear, kitchen)

      # "Blanda pastan med baconet": one goes to the other.
      from = Enum.find(gears, &(&1 != gear)) ->
        tip(from, gear, clause.text, kitchen)

      true ->
        mixture(clause, kitchen) || work(clause, "mix", gear, clause.text, kitchen)
    end
  end

  defp play(%{verb: "roll"} = clause, _next, kitchen) do
    case kitchen.at do
      nil -> say(clause, kitchen)
      at -> {[step("roll", [], at, clause.text, "", %{"from" => at})], kitchen}
    end
  end

  defp play(%{verb: "drain"} = clause, _next, kitchen) do
    {lying, _new} = split(clause.things, kitchen)
    work(clause, "drain", where(lying, kitchen) || kitchen.at, clause.text, kitchen)
  end

  defp play(clause, _next, kitchen), do: say(clause, kitchen)

  # "Rör ner äggsmeten" brings the bowl's to the pan; "rör ner det i smeten" the pan's to the bowl.
  defp mixture(clause, kitchen) do
    bowl = Enum.find(~w(bowl bowl2), &(&1 != kitchen.at and not empty?(&1, kitchen)))

    cond do
      bowl == nil or kitchen.at == nil ->
        nil

      clause.text =~ ~r/\b(?:i|into the) #{@mixture}/iu ->
        tip(kitchen.at, bowl, clause.text, kitchen)

      clause.text =~ ~r/#{@mixture}/iu ->
        tip(bowl, place(clause.text) || kitchen.at, clause.text, kitchen)

      true ->
        nil
    end
  end

  defp cooked(kitchen, gear),
    do: %{kitchen | cooked: MapSet.union(kitchen.cooked, MapSet.new(kitchen.in[gear] || []))}

  # The words alone.
  defp say(clause, kitchen) do
    {[step("show", [], nil, clause.text, "", time(clause.min))], kitchen}
  end

  # Something done to what is already in the gear. With nothing in it there is nothing to act out.
  defp work(clause, move, gear, text, kitchen) do
    if gear == nil or empty?(gear, kitchen) do
      say(clause, kitchen)
    else
      more = time(clause.min)

      more =
        if move in ~w(wait bake) and (clause.min || 0) >= 5,
          do: Map.put(more, "bg", true),
          else: more

      cooked =
        if move in ~w(wait bake mix), do: cooked(kitchen, gear).cooked, else: kitchen.cooked

      {[step(move, [], gear, text, "", more)], %{kitchen | at: gear, cooked: cooked}}
    end
  end

  # Food goes in the gear, by hand, knife or pouring.
  defp into(clause, move, things, gear, kitchen) do
    things = Enum.take(things, 3)
    icons = Enum.map(things, & &1.icon)

    cooked =
      if move in ~w(flip) or clause.min,
        do: MapSet.union(kitchen.cooked, MapSet.new(icons)),
        else: kitchen.cooked

    at = if move == "chop" and gear in ~w(bowl bowl2 plate), do: kitchen.at, else: gear

    {[step(move, icons, gear, clause.text, amounts(things), time(clause.min))],
     %{
       kitchen
       | in: Map.update(kitchen.in, gear, icons, &Enum.uniq(&1 ++ icons)),
         at: at,
         cooked: cooked
     }}
  end

  # Food the clause doesn't put in words of its own: "Lägg i smör."
  defp put(things, gear, kitchen) do
    verb = if how_in(things) == "pour", do: gettext("Pour in"), else: gettext("Put in")
    text = "#{verb} #{Enum.map_join(things, ", ", &String.downcase(&1.name))}."
    into(%{text: text, min: nil}, how_in(things), things, gear, kitchen)
  end

  defp fats([], _gear, kitchen), do: {[], kitchen}

  defp fats(fats, gear, kitchen) do
    {steps, kitchen} = put(fats, gear, kitchen)
    {steps, kitchen}
  end

  # What was cut into a bowl goes where it's asked for.
  defp fetch(things, gear, clause, kitchen) do
    things
    |> Enum.map(&in_gear(&1, kitchen))
    |> Enum.uniq()
    |> Enum.reject(&(&1 == gear))
    |> Enum.flat_map_reduce(kitchen, fn from, kitchen ->
      tip(from, gear, if(clause.verb in ~w(drop pour), do: clause.text), kitchen)
    end)
  end

  defp tip(from, gear, text, kitchen) do
    held = Map.get(kitchen.in, from, [])
    text = text || gettext("Tip it into the %{gear}.", gear: gear_name(gear))

    if held == [] or from == gear,
      do: {[], kitchen},
      else:
        {[step("tip", [], gear, text, "", %{"from" => from})],
         %{
           kitchen
           | in: kitchen.in |> Map.delete(from) |> Map.update(gear, held, &Enum.uniq(&1 ++ held)),
             at: gear
         }}
  end

  defp gear_name("pan" <> _), do: gettext("frying pan")
  defp gear_name("pot" <> _), do: gettext("pot")
  defp gear_name("saucepan" <> _), do: gettext("saucepan")
  defp gear_name("dish" <> _), do: gettext("oven dish")
  defp gear_name("grill"), do: gettext("grill")
  defp gear_name(_bowl), do: gettext("bowl")

  defp split(things, kitchen), do: Enum.split_with(things, &(in_gear(&1, kitchen) != nil))

  defp in_gear(thing, kitchen),
    do: Enum.find_value(kitchen.in, fn {gear, icons} -> if thing.icon in icons, do: gear end)

  defp where([], _kitchen), do: nil
  defp where([thing | _], kitchen), do: in_gear(thing, kitchen)

  defp empty?(gear, kitchen), do: Map.get(kitchen.in, gear, []) == []

  # What is cut goes straight where it's used next if that comes at once, otherwise in a bowl.
  defp board_to(things, next, kitchen) do
    icons = Enum.map(things, & &1.icon)
    user = Enum.find_index(next, fn c -> Enum.any?(c.things, &(&1.icon in icons)) end)
    at_once = user == 0 || (next != [] and hd(next).things == [])
    clause = if user == 0 or at_once, do: List.first(next)
    follows = List.first(next)

    cond do
      # "Skär broccolin och lägg i en form": straight in the dish.
      follows && follows.verb in ~w(drop pour) && place(follows.text) && user in [nil, 0] ->
        place(follows.text)

      clause && clause.verb == "bake" ->
        "dish"

      clause && clause.verb == "wait" && Enum.any?(things, &(&1.icon in @boiled)) ->
        boiler(things, kitchen)

      user == nil and next == [] ->
        "plate"

      empty?("bowl", kitchen) ->
        "bowl"

      Enum.all?(kitchen.in["bowl"], &(&1 in icons)) ->
        "bowl"

      together?(kitchen.in["bowl"], icons, next) ->
        "bowl"

      empty?("bowl2", kitchen) ->
        "bowl2"

      true ->
        "bowl"
    end
  end

  # Onion and garlic that go in the pan together can share a bowl.
  defp together?(held, icons, next) do
    Enum.any?(next, fn clause ->
      named = Enum.map(clause.things, & &1.icon)
      Enum.any?(held, &(&1 in named)) and Enum.any?(icons, &(&1 in named))
    end)
  end

  defp boiler(things, kitchen) do
    order =
      if Enum.any?(things, &(&1.icon in @big)),
        do: ~w(pot saucepan pot2 saucepan2),
        else: ~w(saucepan pot saucepan2 pot2)

    Enum.find(order, hd(order), &empty?(&1, kitchen))
  end

  defp how_in(things), do: if(Enum.all?(things, &(&1.icon in @poured)), do: "pour", else: "drop")

  defp amounts(things) do
    case things |> Enum.map(& &1.amount) |> Enum.reject(&(&1 in [nil, ""])) do
      [] -> ""
      amounts -> Enum.join(amounts, ", ")
    end
  end

  defp degrees(text) do
    case Regex.run(~r/(\d{3})\s*(?:grader|°|degrees)/iu, text) do
      [_, degrees] -> String.to_integer(degrees)
      nil -> nil
    end
  end

  defp time(min) when is_number(min) and min > 0, do: %{"min" => min}
  defp time(_min), do: %{}

  defp step(move, food, to, text, how, more) do
    Map.merge(%{"do" => move, "food" => food, "to" => to, "text" => text, "how" => how}, more)
  end
end
