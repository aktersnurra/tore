import { FOOD, T } from "./core";

/* A recipe as a score: parts, and in each part a list of moves. This is all a new recipe needs. */
{
  const { sv, dishes } = T;
  // What Tore owns. `on: stove` stands on the hob; the rest stands on the counter.
  T.gear = {
    pan: { on: "stove", r: 12.5, name: "pannan" },
    pot: { on: "stove", r: 12, name: "grytan" },
    saucepan: { on: "stove", r: 9.4, name: "kastrullen" },
    grill: { on: "stove", r: 13, name: "grillen" },
    bowl: { r: 10, name: "bunken" },
    dish: { r: [17, 10], name: "formen" },
    plate: { r: 7.5, name: "tallriken" },
  };
  // A second one of the things people do own two of.
  for (const k of ["pan", "pot", "saucepan", "bowl", "dish"]) {
    T.gear[k + "2"] = {
      ...T.gear[k],
      name: {
        pan: "andra pannan",
        pot: "andra grytan",
        saucepan: "andra kastrullen",
        bowl: "andra bunken",
        dish: "andra formen",
      }[k],
    };
  }
  for (const k in T.gear) T.gear[k].kind = k.replace("2", "");
  T.moves = ["chop", "drop", "pour", "flip", "mix", "wait", "tip", "drain", "roll", "layer", "bake", "show"];
  const s = (move, food, to, text, how = "", more = {}) => ({
    do: move,
    food: [].concat(food || []),
    to,
    text,
    how,
    ...more,
  });
  const one = (...steps) => [{ name: "", steps }];

  const pours = [
    "cream",
    "milk",
    "tin",
    "lemon",
    "lime",
    "soup",
    "rice",
    "lentil",
    "flour",
    "corn",
    "jar",
    "olive_oil",
    "wine",
    "water",
    "sugar",
    "salt",
    "vinegar",
    "honey",
    "beer",
    "juice",
    "oats",
    "quinoa",
  ];
  const drops = ["butter", "egg", "pasta", "noodles", "shrimp", "meatball", "tortilla"],
    boils = ["rice", "pasta", "noodles", "potato"];
  T.boils = boils;
  // Without Claude, a made-up dish gets its moves from what its food can do.
  T.guess = (d) => {
    const out = d.parts.map((p) => {
      const k = T.kind(p), a = p[1];
      const n = sv[k] || k, to = boils.includes(k) ? "saucepan" : "pan";
      return pours.includes(k)
        ? s("pour", k, to, `Häll i ${n}.`, a)
        : drops.includes(k)
        ? s("drop", k, to, `Lägg i ${n}.`, a)
        : s("chop", k, to, `Skär ${n} i bitar.`, a);
    });
    out.sort((a, b) => (b.food[0] === "butter") - (a.food[0] === "butter"));
    const to = out[0].to;
    return one(
      ...out,
      s("wait", null, to, "Låt det gå ihop.", "Smaka av", { min: Math.max(5, Math.round(d.min / 3)) }),
    );
  };

  // A dish that's cooked already: what was in the pan goes back in one, done as it is ("färdig"), and gets hot. A
  // gratin does in the oven.
  T.warming = (d) => {
    const held = {},
      of = (g) => held[g] ||= new Set(),
      // What the dish is: not its fat, its seasoning or what was boiled beside it.
      aside = [...pours, ...boils, "butter", "onion", "red_onion", "leek", "garlic", "ginger"],
      main = (g) => [...held[g]].filter((k) => !aside.includes(k));
    for (const x of (T.scores[d.id] || T.guess(d)).flatMap((p) => p.steps)) {
      if (!x.to) continue;
      const to = of(x.to);
      for (const k of x.food || []) if (FOOD[k]) to.add(k);
      if (x.from && x.from !== x.to) {
        of(x.from).forEach((k) => to.add(k));
        if (!x.keep) delete held[x.from];
      }
    }
    const from = Object.keys(held).filter((g) => ["pan", "pot", "saucepan", "dish"].includes(T.gear[g].kind))
        .sort((a, b) => main(b).length - main(a).length)[0],
      to = from ? T.gear[from].kind : "pan",
      name = T.gear[to].name,
      had = from ? main(from) : [],
      food = (had.length ? had : d.parts.map(T.kind).filter((k) => FOOD[k])).slice(0, 3);
    return one(
      s("drop", food, to, `Lägg den färdiga rätten i ${name}.`, to === "dish" ? "" : "Medelvärme. Lite vatten gör den mjuk"),
      to === "dish"
        ? s("bake", null, to, "Värm i ugnen tills det är hett rakt igenom.", "175 grader", { min: 20 })
        : s("wait", null, to, "Värm utan att den får mer färg.", "Rör om tills allt är hett", { min: to === "pan" ? 6 : 8 }),
    );
  };

  // A recipe's moves as the server sends them (`Tore.Recipes.Moves`), read from its steps or written by pi. Whatever they
  // say, what comes out can be played: a move that doesn't add up becomes its words alone.
  // About how long moves take, for a recipe that doesn't say.
  T.minutes = (r) => r && Math.round(r.parts.flatMap((p) => p.steps).reduce((a, s) => a + (s.min || 2), 0));
  T.readScore = (r) => {
    if (!r || !Array.isArray(r.parts)) return null;
    const line = (x, n) => String(x ?? "").trim().slice(0, n),
      num = (x, lo, hi) => Math.min(hi, Math.max(lo, Math.round(+x) || lo));
    const filled = new Set(), has = {}, notes = [], kind = (g) => T.gear[g].kind;
    const parts = r.parts.slice(0, 8).map((p) => ({
      name: line(p && p.name, 28),
      steps: (Array.isArray(p && p.steps) ? p.steps : []).slice(0, 60).map((x) => {
        let move = T.moves.includes(x.do) ? x.do : "show",
          to = T.gear[x.to] ? x.to : null,
          from = T.gear[x.from] ? x.from : null;
        const food = [].concat(x.food || []).filter((k) => FOOD[k] || (move === "layer" && filled.has(k)))
            .slice(0, 4),
          was = move;
        if (["chop", "drop", "pour", "flip", "layer"].includes(move) && !(food.length && to)) move = "show";
        if (["wait", "mix", "bake", "drain"].includes(move) && !(to && filled.has(to))) {
          move = to && food.length && move === "mix" ? "drop" : "show";
        }
        if (move === "roll") {
          if (!to) move = "show";
          else if (!filled.has(from)) from = to;
        }
        if (move === "tip" && !(to && from && from !== to && filled.has(from))) move = "show";
        if (move === "flip" && !T.gear[to].on) move = "drop";
        if (move === "flip" && has[to]?.has(food[0])) move = "mix";
        if (move === "bake" && !["dish", "pot", "pan"].includes(kind(to))) move = "wait";
        if (move === "layer" && kind(to) !== "dish") move = "drop";
        if (move === "pour" && ["butter", "egg"].includes(food[0])) move = "drop";
        if (move === "drop" && !food.some((k) => FOOD[k])) move = "show";
        if (move === "flip") food.length = 1;
        if (move !== "layer" && food.length > 3) food.length = 3;
        // Food that already lies in another bowl comes from there.
        const lies = ["drop", "flip"].includes(move) && food.length === 1
          ? Object.keys(has).find((g) => g !== to && has[g].size === 1 && has[g].has(food[0]))
          : null;
        if (lies) {
          delete has[lies];
          filled.delete(lies);
        }
        if (move !== was) notes.push(`${was} → ${move}: ${line(x.text, 60)}`);
        if (move !== "show") {
          filled.add(to);
          const h = has[to] ??= new Set();
          if (!["mix", "wait", "bake", "drain"].includes(move)) food.forEach((k) => h.add(k));
          if (from && from !== to) {
            (has[from] || []).forEach((k) => h.add(k));
            delete has[from];
          }
        }
        if (from && from !== to && ["tip", "roll"].includes(move) && !x.keep) filled.delete(from);
        if (move === "layer") food.forEach((k) => filled.delete(k));
        return {
          do: move,
          food,
          ...(lies && { clears: lies }),
          to: move === "show" ? null : to,
          from: ["tip", "roll"].includes(move) ? from : null,
          keep: move === "tip" && !!x.keep,
          text: line(x.text, 180),
          how: x.min && /^(ca |cirka )?[\d.,–-]+ ?(min|tim|h)\S*( \d+ min)?$/.test(line(x.how, 60))
            ? ""
            : line(x.how, 60),
          min: x.min ? num(x.min, 1, 600) : 0,
          bg: !!x.bg && ["wait", "bake"].includes(move),
          times: num(x.times, 1, 4),
          color: /^#[0-9a-f]{6}$/i.test(x.color) ? x.color : null,
        };
      }).filter((x) => x.text),
    })).filter((p) => p.steps.length);
    if (!parts.length) return null;
    const seen = new Map();
    for (const p of parts) {
      for (const x of p.steps) {
        for (const k of x.food) if (FOOD[k] && !seen.has(k)) seen.set(k, x.food.length === 1 ? x.how : "");
      }
    }
    const art = [].concat(r.art || []).filter((k) => FOOD[k]).slice(0, 3);
    while (art.length < 3) art.push([...seen.keys()][art.length] || "parsley");
    return {
      dish: {
        name: line(r.name, 34) || "Nytt recept",
        min: num(r.min, 5, 900),
        art,
        buy: [],
        parts: [...seen].slice(0, 12),
      },
      parts,
      notes,
    };
  };
}
