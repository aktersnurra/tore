import { T } from "./core";

/* What heat does to food. Every part that can be cooked has a scale with four stops: 0 raw, 1 cooked through, 2 browned, 3 burnt.
   A part needs three colours for it (raw, cooked, browned). The shapes stay the same, so any point between two stops can be shown.
   Water never gets hotter than water, so what boils stops at 1. That is why boiled meat is grey. */
{
  const { el } = T, clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));

  /* ---- colour, in OKLab, so halfway between red and brown is not mud ---- */
  const labs = {},
    lab = (h) =>
      labs[h] ??= (() => {
        let s = h.slice(1);
        if (s.length === 3) s = [...s].map((c) => c + c).join("");
        const [r, g, b] = [0, 2, 4].map((i) => {
          const v = parseInt(s.slice(i, i + 2), 16) / 255;
          return v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4;
        });
        const l = Math.cbrt(.4122214708 * r + .5363325363 * g + .0514459929 * b),
          m = Math.cbrt(.2119034982 * r + .6806995451 * g + .1073969566 * b),
          q = Math.cbrt(.0883024619 * r + .2817188376 * g + .6299787005 * b);
        return [
          .2104542553 * l + .793617785 * m - .0040720468 * q,
          1.9779984951 * l - 2.428592205 * m + .4505937099 * q,
          .0259040371 * l + .7827717662 * m - .808675766 * q,
        ];
      })();
  const hex = ([L, A, B]) => {
    const l = (L + .3963377774 * A + .2158037573 * B) ** 3,
      m = (L - .1055613458 * A - .0638541728 * B) ** 3,
      q = (L - .0894841775 * A - 1.291485548 * B) ** 3;
    return "#" +
      [
        4.0767416621 * l - 3.3077115913 * m + .2309699292 * q,
        -1.2684380046 * l + 2.6097574011 * m - .3413193965 * q,
        -.0041960863 * l - .7034186147 * m + 1.707614701 * q,
      ].map((v) => {
        v = clamp(v);
        return Math.round(255 * (v <= .0031308 ? 12.92 * v : 1.055 * v ** (1 / 2.4) - .055)).toString(16)
          .padStart(2, "0");
      }).join("");
  };
  const mix = T.mix = (a, b, t) => {
      const p = lab(a), q = lab(b);
      return hex(p.map((v, i) => v + (q[i] - v) * t));
    },
    CHAR = "#2a1a1a";
  // The same drawing with another main colour. What is near the main colour follows it; a green rim or a white stalk stays.
  const retone = (list, base, to) => {
    const B = lab(base), G = lab(to);
    return list.map((c) => {
      const C = lab(c),
        w = clamp(1.15 - Math.hypot(C[1] - B[1], C[2] - B[2]) / .15),
        L = C[0] <= B[0] ? C[0] * G[0] / B[0] : 1 - (1 - C[0]) * (1 - G[0]) / Math.max(.03, 1 - B[0]);
      const k = Math.min(1, .45 + .55 * L / Math.max(.1, G[0])), go = (i) => (G[i] + (C[i] - B[i]) * .45) * k;
      return hex([C[0] + (L - C[0]) * w, C[1] + (go(1) - C[1]) * w, C[2] + (go(2) - C[2]) * w]);
    });
  };

  /* ---- the scales. '.' is the drawing as it is, '-' means the food skips that stop. Then: family, how much it shrinks (less than nothing: it swells), which colour is the main one ---- */
  const RED = "#d6454a #a87a6c", PINK = "#f8c0b0 #f8e3cb", DOUGH = "#fbe7bf #f5d28e", W = "#faf2e0";
  const SHEET = {
    "beef-chunk": `${RED} .|meat|.14`,
    "entrecote-steak": [
      ["#9e2531", "#d6454a", "#e8696a", "#f0a19a"],
      ["#7d5248", "#a87a6c", "#bd9384", "#946a5e"],
      ".",
      "|meat|.12",
    ],
    "mince-crumb": "#dd5d5c #b38a78 .|meat|.12",
    "mince-crumble": "#dd5d5c #b38a78 .|meat|.12",
    meatball: "#e29088 #b8907c .|meat|.08",
    "chicken-piece": `${PINK} .|meat|.14`,
    "grilled-chicken-chunk": [
      ["#e0968a", "#f8c0b0", "#ffdcd0", "#f0aa9a", "#ffffff"],
      ["#dcb492", "#f8e3cb", "#fff3e4", "#e6bd98", "#ffffff"],
      ".",
      "|meat|.08",
    ],
    "pork-piece": [
      ["#dc8580", "#f3aba4", "#fbcac2", "#ffe3dc", "#fff6f0", "#fff6f0"],
      ["#cfa68c", "#ecd2bd", "#f8e6d8", "#d9b49a", "#fff6f0", "#fff6f0"],
      ".",
      "|meat|.1",
    ],
    "pork-belly-slice": "#f3aba4 #e6c4ac .|meat|.08",
    "bacon-strip": [
      ["#cf5560", "#ffe6dc", "#ee8a8c", "#dd6f76", "#ffc6bf"],
      ["#b8605a", "#fbe3cc", "#dd8f80", "#b8605a", "#f3c4ae"],
      ".",
      "|bacon|.08|2",
    ],
    "bacon-piece": [
      ["#cf5560", "#ffd9d0", "#e58084", "#ffc6bf"],
      ["#b8605a", "#f3c4ae", "#d08070", "#a5604f"],
      ".",
      "|bacon|.08|2",
    ],
    "ham-strip": ". - #cf7a4a|ham|.06",
    "sausage-slice": "#dd8378 #cd7a62 .|meat|.05",
    shrimp: [["#a9b4bd", "#7f8d99", "#7f8d99", "#c3ccd3", "#eef2f4", "#3d3540"], ".", [
      "#ec6a2e",
      "#b5401c",
      "#b5401c",
      "#f2935a",
      "#ffe0b0",
      "#5e2a1c",
    ], "|shrimp|.12"],
    "squid-ring": "#f6e8ec . #eab368|shrimp|.14|1",
    "fish-piece": "#efe4ea . #efbd62|fish|.05|1",
    "salmon-piece": "#f2643e #f9ac8c #dd8c50|fish|.05",
    "salmon-fillet": "#f2643e #f9ac8c #dd8c50|fish|.04",
    "salmon-chunk": "#f2643e #f9ac8c #dd8c50|fish|.05",
    "tuna-piece": ". #cf9f88 #9a6242|fish|.05",
    "tofu-cube": "#f6ecd4 #f7e6bf .|tofu|.06",
    "onion-dice": `${W} . #dc9440|onion|.1`,
    "garlic-slice": `${W} . #d98e3a|onion|.1`,
    "onion-ring": ". #f3dc9e #cf8a3c|onion|.08|1",
    "pearl-onion": `${W} #f7e6b8 .|onion|.05`,
    "spring-onion": ". #5f9e3a #96862e|leaf|.1",
    "ginger-slice": ". #f5cf5c #c98a30|veg|.06",
    mushroom: "#ecdac2 #d3a67a .|mushroom|.2",
    "carrot-slice": ". #ff9d33 #c8641a|veg|.05",
    "carrot-piece": ". #ff9d33 #c8641a|veg|.04",
    "roast-potato": "#f4e2a2 #ffdb70 .|potato|.03",
    potato: "#f0dc9a . #dc962a|potato|.02",
    "tomato-dice": ". #d2452c #a83818|veg|.1",
    "tomato-wedge": ". #d2452c #a83818|veg|.08",
    "tomato-half": ". #d2452c #a83818|veg|.06",
    "pepper-dice": ". #dd4f30 #a8401e|veg|.08",
    "pepper-strip": ". #dd4f30 #a8401e|veg|.08|0",
    "chili-ring": ". #cf3f24 #9a3418|veg|.08|0",
    "broccoli-floret": "#5d9763 . #7d7626|green|.05|2",
    "green-bean": "#6a9f62 . #8a8030|green|.06",
    "zucchini-slice": [
      ["#256b2c", "#c6e08a", "#f6f8dc", "#c6e08a", "#fffaf0", "#dfe0ae"],
      ["#2f6a2a", "#aecb5a", "#eeeaa6", "#d8cf74", "#fffaf0", "#c9b85a"],
      ".",
      "|veg|.07",
    ],
    "corn-kernels": "#ffe27a . #d98a1c|veg|.04|0",
    "spinach-leaf": ". #1f6a34 #4d5a22|leaf|.36",
    "kale-leaf": ". #256b32 #5c5a24|leaf|.24",
    "basil-leaf": ". #2c6a30 #4d5a22|leaf|.28",
    "parsley-leaf": ". #2c6a30 #4d5a22|leaf|.2",
    "coriander-leaf": ". #2c6a30 #4d5a22|leaf|.2",
    "parsley-sprig": ". #2c6a30 #4d5a22|leaf|.25",
    "thyme-sprig": ". #5a7a3a #6a5a2c|leaf|.1",
    "rosemary-sprig": ". #3f6a3a #5f5628|leaf|.08",
    "bay-leaf": ". #7a8a3e #6a5a2c|leaf|.05",
    "cheese-cube": ". #ffd44a #d98526|cheese|.1",
    "mozzarella-melt": "#fffaf0 . #eab75c|cheese|0|1",
    "butter-knob": ". #ffe27a #b5702a|butter|1",
    "boiled-egg-half": [["#e8cc98", "#fffaf0", "#f07a08", "#ff9410", "#ffb84a", "#fff", "#fff"], ".", [
      "#e8cc98",
      "#fffaf0",
      "#eebd4e",
      "#ffdf86",
      "#ffecb0",
      "#fff",
      "#fff",
    ], "|egg|0"],
    "fried-egg": [
      ["#efe6cc", "#f4ecd6", "#f07a08", "#ff9410", "#ffb84a", "#fff"],
      ["#f0e4c4", "#fffaf0", "#e8801a", "#ffb21f", "#ffd75e", "#fff"],
      ".",
      "|egg|0",
    ],
    "baked-egg": [["#efe6cc", "#f4ecd6", "#f07a08", "#ff9410", "#ffb84a", "#fff"], ".", [
      "#e8cc98",
      "#fff6e0",
      "#eebd4e",
      "#ffdf86",
      "#ffecb0",
      "#fff",
    ], "|egg|0"],
    "noodle-nest": "#e6b850 . #d9922e|pasta|-.16",
    "pasta-ribbon": "#e6b850 . #d9922e|pasta|-.16",
    penne: "#e0a83c . #c9852a|pasta|-.16",
    dumpling: "#fff8e8 . #dc9440|dough|-.08",
    chickpea: ". - #b26e2a|veg|.08",
    "french-fry": "#fff0b4 #ffe08a .|fries|.06|1",
    pancake: [
      ["#ecd9a4", "#fff0c4", "#f6e2ae", "#f9e9bc", "#f0dba4", "#f0dba4", "#fffaf0"],
      ["#e6b964", "#ffe09a", "#efc36c", "#f6d488", "#e0a850", "#e0a850", "#fff3d6"],
      ".",
      "|dough|0",
    ],
    tortilla: "#fff6dc . #d99a45|bread|0",
    "folded-tortilla": "#f9e6bc . #c98a3a|bread|0|1",
    "cinnamon-bun": [
      ["#ecd0a0", "#fbe7bf", "#fff2d6", "#c08a5a", "#ffeec4", "#e8d9bd", "#fffaf0"],
      ["#dcb070", "#f3cd86", "#fbe0a6", "#a8683a", "#ffe6a4", "#e8d9bd", "#fffaf0"],
      ".",
      "|dough|-.12",
    ],
    cookie: `${DOUGH} .|dough|-.12`,
    cracker: `${DOUGH} .|dough|0`,
    "burger-bun": `${DOUGH} .|dough|-.12`,
    "bread-piece": ". - #c9802f|bread|.02|3",
    "bread-slice": ". - #c9802f|bread|.02|1",
    "baguette-slice": ". - #d09038|bread|.02|3",
    almond: ". - #7d3a16|nut|0",
    "walnut-half": ". - #8f5524|nut|0",
    peanut: ". - #a8622a|nut|0",
    "apple-slice": ". #ffe3a0 #dc9a3e|fruit|.06|3",
    "banana-slice": ". #ffdf88 #cf8a34|fruit|.05|1",
    "lasagne-slice": [
      [
        "#a82216",
        "#fff3d6",
        "#8a4326",
        "#f3d9a0",
        "#ffe9b0",
        "#fff3d0",
        "#c98a5a",
        "#f3d9a0",
        "#e23b22",
        "#c98a5a",
        "#f3d9a0",
        "#fff3d6",
        "#fff3d6",
      ],
      [
        "#a82216",
        "#ffeebc",
        "#8a4326",
        "#f0c060",
        "#ffd06a",
        "#ffe28a",
        "#c97a3a",
        "#f0c060",
        "#e23b22",
        "#c97a3a",
        "#f0c060",
        "#fff3d6",
        "#fff3d6",
      ],
      ".",
      "|gratin|0",
    ],
  };
  // What the stops are called, what a cook usually wants, and what it ends as when it boils too long.
  const KIND = {
    meat: [["Rå", "Genomstekt", "Brynt", "Bränd"], 2],
    bacon: [["Rå", "Mjukt", "Knaprigt", "Bränt"], 2],
    ham: [["Kall", "", "Brynt", "Bränd"], 2],
    shrimp: [["Rå", "Klar", "Brynt", "Seg"], 1.25],
    fish: [["Rå", "Klar", "Brynt", "Torr"], 1.5],
    tofu: [["Blek", "Varm", "Gyllene", "Bränd"], 2],
    onion: [["Rå", "Glansig", "Gyllene", "Bränd"], 1.35],
    mushroom: [["Rå", "Mjuk", "Gyllene", "Bränd"], 2],
    veg: [["Rå", "Mjuk", "Rostad", "Bränd"], 1.25],
    green: [["Rå", "Klar", "Rostad", "Bränd"], 1],
    potato: [["Rå", "Mjuk", "Gyllene", "Bränd"], 1.7],
    leaf: [["Färsk", "Vissnad", "Torr", "Bränd"], 1],
    cheese: [["Kall", "Smält", "Gyllene", "Bränd"], 1],
    butter: [["Kallt", "Smält", "Brynt", "Bränt"], 1],
    egg: [["Rinnig", "Krämig", "Hård", "Torr"], 1],
    pasta: [["Hård", "Al dente", "Stekt", "Bränd"], 1],
    dough: [["Deg", "Ljus", "Gyllene", "Bränd"], 2],
    bread: [["Mjukt", "", "Rostat", "Bränt"], 1],
    fries: [["Rå", "Mjuk", "Gyllene", "Bränd"], 2],
    nut: [["Rå", "", "Rostad", "Bränd"], 0],
    fruit: [["Rå", "Mjuk", "Gyllene", "Bränd"], 0],
    gratin: [["Blek", "Ljus", "Gyllene", "Bränd"], 2],
    any: [["Rå", "Klar", "Brynt", "Bränd"], 1.5],
  };
  const OF = {
    "halloumi-slice": "tofu",
    "aubergine-slice": "veg",
    "red-onion-wedge": "veg",
    "battered-fish": "fish",
    "waffle-heart": "dough",
    schnitzel: "fries",
    pea: "green",
    "asparagus-spear": "green",
    "hasselback-potato": "potato",
    "pork-medallion": "meat",
  }; // the first five were drawn before Claude was asked for the kind
  // The heat where the size has stopped changing: meat draws together at once, dough springs up before it browns.
  const SIZED = { meat: .6, dough: .7, pasta: 1, butter: 1, bacon: 2 };

  /* ---- what heat does to the shape. Nothing is drawn twice: the points of the drawing are moved, a small step at a time ---- */
  const STEPS = 16,
    between = (a, b, t) => a + (b - a) * t,
    // f takes a point, how far along its line it lies, and how many points the line has (the light on a thing is a short
    // one). The drawings that bend are written with M, L, C and Q only.
    bend = (markup, f) =>
      markup.replace(/ d="([^"]+)"/g, (_, d) => {
        const pts = d.match(/-?\d*\.?\d+/g).length / 2;
        let i = 0;
        return ` d="${
          d.replace(
            /(-?\d*\.?\d+)[\s,]*(-?\d*\.?\d+)/g,
            (_, x, y) => `${f(+x, +y, i++ / (pts - 1), pts).map((v) => v.toFixed(1)).join(" ")} `,
          )
        }"`;
      }).replace(/cx="([^"]+)" cy="([^"]+)"/g, (_, x, y) => {
        const [a, b] = f(+x, +y, .5, 1);
        return `cx="${a.toFixed(1)}" cy="${b.toFixed(1)}"`;
      });
  // A leaf folds along its middle and hangs.
  const slump = {
    to: 1,
    draw: (m, t) =>
      bend(
        m,
        (x, y) => [x * (1 - .05 * t), y * (1 - .5 * t) + t * (.02 * x * x - 1.5 + 1.2 * Math.sin(x * .7))],
      ),
  };
  // Dry pasta is a stick. It gives way where it lies in the water, and ends as it is drawn.
  const soften = {
    to: .7,
    draw: (m, t) => {
      const q = t * t * (3 - 2 * t);
      return bend(m, (x, y, along, n) => [
        between(n < 6 ? -11 + 10 * along : -15 + 30 * along, x, q),
        between(n < 6 ? -1 : 0, y, q),
      ]);
    },
  };
  // How the strip of bacon is drawn: its waves, as they lie along it. Raw it is flat, and crisp it has more of them than it was given.
  const WAVES = [[-17, 2], [-11, -5], [-6, -1], [0, 2], [6, 5], [10, -5], [17, -1]],
    wave = (x) => {
      const i = clamp(WAVES.findIndex((p) => p[0] >= x), 1, WAVES.length - 1),
        [a, p] = WAVES[i - 1],
        [b, q] = WAVES[i];
      return between(p, q, clamp((x - a) / (b - a)));
    };
  // Where the batter's bubbles come up, the ones by the edge first.
  const HOLES = Array.from({ length: 15 }, (_, i) => {
    const r = 12.2 * Math.sqrt(1 - i / 16), a = i * 2.4;
    return [r * Math.cos(a) - .8, r * Math.sin(a) - .8, .1 + i * .045, 1 + i * 7 % 5 * .22];
  });
  // `from` and `to` are the heats between which it happens, `room` how much wider than the drawing it gets.
  const FORM = {
    "spinach-leaf": slump,
    "kale-leaf": slump,
    "basil-leaf": slump,
    "parsley-leaf": slump,
    "parsley-sprig": slump,
    "coriander-leaf": slump,
    "bacon-strip": {
      from: .3,
      to: 2.2,
      draw: (m, t) =>
        bend(m, (x, y, _, n) => [
          x * between(1.04, .84, t),
          y + wave(x) * between(-.85, .5, t) * (n === 6 ? .3 : 1),
        ]),
    },
    "bacon-piece": {
      from: .3,
      to: 2.2,
      draw: (m, t) => bend(m, (x, y) => [x * (1 - .14 * t), y * (1 - .1 * t) + 2.6 * t * Math.sin(x * .42)]),
    },
    // It is drawn as a C. Raw it lies nearly straight: the same shrimp along a wider ring. Past done it closes to an O.
    shrimp: {
      from: .1,
      to: 1.15,
      room: 1.4,
      draw: (m, t) => {
        const c = between(.34, 1.04, t), R = 11;
        return bend(m, (x, y) => {
          const a = Math.atan2(y - 1, 2 - x), r = R / c + Math.hypot(x - 2, y - 1) - R;
          return [2 - R + R / c - r * Math.cos(a * c) + 5 * (1 - t), t + r * Math.sin(a * c)];
        });
      },
    },
    "pasta-ribbon": soften,
    "noodle-nest": soften,
    // Batter lies raw side up: bubbles rise and stay open as the other side sets, and then it is time to turn.
    pancake: {
      at: (h, under = 0) => (under - h - .15) / 1.3,
      draw: (m, t) =>
        m.replace(
          /<\/g>$/,
          HOLES.map(([x, y, when, r]) => {
            const age = (t - when) * 5, at = `cx="${x.toFixed(1)}" cy="${y.toFixed(1)}"`;
            return age <= 0
              ? ""
              : age < 1
              ? `<circle ${at} r="${
                (r * (.5 + .8 * age)).toFixed(2)
              }" fill="#fffaf0" stroke="#e3c27e" stroke-width=".5"/>`
              : `<circle ${at} r="${r.toFixed(2)}" fill="#cf9f4e" stroke="#fff6dc" stroke-width=".7"/>`;
          }).join("") + "</g>",
        ),
    },
  };
  T.heatOf = T.heatOf || {}; // what Claude wrote with a part of its own: 'raw cooked browned'
  const scales = new Map(),
    INK = "#4a1626",
    inks = (id) =>
      (T.parts[id].match(/(?:fill|stroke)="#[0-9a-f]{3,8}"/gi) || []).map((m) =>
        m.split('"')[1].toLowerCase()
      ).filter((c) => c !== INK);
  T.scaleOf = (id) => {
    if (!T.parts[id]) return null;
    const wrote = T.heatOf[id] && T.heatOf[id].split(" "),
      said = SHEET[id] || (wrote && `${wrote.slice(0, 3).join(" ")}|${OF[id] || wrote[3] || "any"}|.05`);
    if (!said) return null;
    if (scales.has(id)) return scales.get(id);
    const own = inks(id),
      list = Array.isArray(said),
      [look, kind = "meat", shrink = 0, nth] = list ? ["", ...said[3].split("|").slice(1)] : said.split("|"),
      stops = list ? said.slice(0, 3) : look.split(" "),
      base = own[Math.min(own.length - 1, +(nth ?? 1))];
    const out = [];
    stops.forEach((s, h) => {
      if (s === "-") return;
      const cs = s === "."
        ? own
        : Array.isArray(s)
        ? s.map((c, i) => c.length === 4 ? "#" + [...c.slice(1)].map((q) => q + q).join("") : c)
        : retone(own, base, s);
      out.push({
        h,
        cs,
        tone: s === "." ? base : Array.isArray(s) ? s[Math.min(s.length - 1, +(nth ?? 1))] : s,
      });
    });
    const top = out[out.length - 1];
    out.push({ h: 3, cs: top.cs.map((c) => mix(c, CHAR, .74)), tone: mix(top.tone, CHAR, .74) });
    const S = {
      id,
      stops: out,
      shrink: +shrink,
      sized: SIZED[kind] || 1.4,
      form: FORM[id],
      room: FORM[id]?.room || 1,
      kind,
      words: (KIND[kind] || KIND.meat)[0],
      goal: (KIND[kind] || KIND.meat)[1],
      drawn: Math.max(0, stops.indexOf(".")),
    };
    scales.set(id, S);
    return S;
  };
  // The main colour anywhere on the scale. In water the far end is grey and mushy, not black.
  T.toneAt = (id, h, wet) => {
    const S = T.scaleOf(id);
    if (!S) return null;
    if (wet && h > 1) return mix(T.toneAt(id, 1), "#b3a888", Math.min(1, h - 1) * .7);
    let i = S.stops.findIndex((s) => s.h >= h);
    if (i <= 0) return S.stops[i < 0 ? S.stops.length - 1 : 0].tone;
    const a = S.stops[i - 1], b = S.stops[i];
    return mix(a.tone, b.tone, (h - a.h) / (b.h - a.h));
  };

  /* ---- a piece of food that knows how done it is: its stops lie on top of each other, each as visible as it should be ---- */
  const srcs = new Map(),
    src = (id, i, bent = 0) => {
      const k = `${id} ${i} ${bent}`;
      if (!srcs.has(k)) {
        const S = T.scaleOf(id), r = T.part(id).size / 2 * S.room;
        let n = 0;
        const dyed = T.parts[id].replace(
          /(fill|stroke)="(#[0-9a-f]{3,8})"/gi,
          (m, a, c) =>
            c.toLowerCase() === INK ? (i ? `${a}="none"` : m) : `${a}="${S.stops[i].cs[n++] || c}"`,
        );
        srcs.set(
          k,
          T.pic(S.form ? S.form.draw(dyed, bent / STEPS) : dyed, {}, `${-r} ${-r} ${2 * r} ${2 * r}`),
        );
      }
      return srcs.get(k);
    };
  const layer = (s) => el("img", { src: s, alt: "", draggable: "false" });
  // What isn't a picture (a grain, an egg) is told how far it has come, and the styles know what that looks like.
  T.setHeat = (n, h) => {
    n.h = h;
    const S = T.scaleOf(n.what);
    if (!S) {
      n.style.setProperty("--heat", h.toFixed(3));
      return n;
    }
    n.looks ??= [n.firstChild];
    const { from = 0, to = 1, at = (h) => (h - from) / (to - from) } = S.form || {},
      bent = S.form ? Math.round(clamp(at(h, n.under)) * STEPS) : 0;
    if (bent !== n.bent) n.looks.forEach((l, i) => l.src = src(n.what, i, bent));
    n.bent = bent;
    S.stops.forEach((s, i) => {
      if (!i) return;
      const a = S.stops[i - 1].h, o = clamp((h - a) / (s.h - a));
      if (!n.looks[i]) {
        if (!o) return;
        n.append(n.looks[i] = layer(src(n.what, i, bent)));
      }
      n.looks[i].style.opacity = o.toFixed(3);
    });
    const hot = Math.max(h, n.under || 0);
    n.style.setProperty("--k", (S.room * (1 - S.shrink * clamp(hot / S.sized))).toFixed(3));
    return n;
  };
  // h left out: the part as it was drawn.
  T.piece = (id, h, cls = "span.piece") => {
    const S = T.scaleOf(id), n = el(cls, {}, layer(S && h !== undefined ? src(id, 0) : T.part(id).src));
    n.what = id;
    n.piece = true;
    return S && h !== undefined ? T.setHeat(n, h) : n;
  };
  // A whole dish at one stop, for the plate you can cook backwards.
  T.dishAt = (d, i) => {
    const at = {};
    const dress = (id) => {
      const S = T.scaleOf(id);
      if (!S) return d.parts[id] || T.parts[id];
      const s = S.stops.filter((q) => q.h <= i).pop() || S.stops[0];
      let n = 0;
      return T.parts[id].replace(
        /(fill|stroke)="(#[0-9a-f]{3,8})"/gi,
        (m, a, c) => c.toLowerCase() === INK ? m : `${a}="${s.cs[n++] || c}"`,
      );
    };
    for (const m of d.layers.join("").matchAll(/href="#([a-z0-9-]+)"/g)) at[m[1]] ??= dress(m[1]);
    return T.dishSrc({ layers: d.layers, parts: { ...d.parts, ...at } });
  };
  // How far the recipe wants it. The words decide; otherwise what people usually want.
  T.goalOf = (id, words, { wet, oven } = {}) => {
    const S = T.scaleOf(id);
    if (!S) return 0;
    const w = String(words || "").toLowerCase(), sea = ["shrimp", "fish"].includes(S.kind);
    if (wet && !oven) return 1;
    if (/glansig|blank|genomskinlig|svett|mjuk|utan (att )?.*färg|sjud/.test(w)) return 1;
    if (/knaprig|krisp/.test(w)) return 2.2;
    if (S.kind !== "leaf" && /gyllen|bryn|stek|rost|grill|grädd|karamell/.test(w)) {
      return sea ? 1.5 : S.kind === "onion" ? 1.9 : 2;
    }
    return S.goal;
  };

  /* ---- a slice, seen from the side, for what is judged by its middle ---- */
  const ramp = (r, t) => {
    let i = r.findIndex((p) => p[0] >= t);
    if (i < 0) return r[r.length - 1][1];
    if (!i) return r[0][1];
    const [a, x] = r[i - 1], [b, y] = r[i];
    return mix(x, y, (t - a) / (b - a));
  };
  const CORE = {
    beef: {
      ramp: [[20, "#8e1b38"], [45, "#a81c3c"], [50, "#cc2f48"], [56, "#e8697a"], [61, "#e3a396"], [
        68,
        "#b3907e",
      ], [75, "#8f7362"]],
      crust: ["#5e2a1c", "#8a4326", "#b38a78"],
      raw: "#a81c3c",
      likes: [["Blodig", 50], ["Rosa", 56], ["Genomstekt", 68]],
      likely: 56,
    },
    salmon: {
      ramp: [[20, "#ee5a34"], [40, "#f3683f"], [46, "#f7835a"], [52, "#fbab8c"], [60, "#f6cdb8"], [
        70,
        "#e6cbb4",
      ]],
      crust: ["#c9783c", "#eda56a", "#fbc4a6"],
      raw: "#ee5a34",
      likes: [["Glasig", 44], ["Saftig", 50], ["Fast", 60]],
      likely: 50,
    },
  };
  T.coreOf = (id) => ({ "entrecote-steak": CORE.beef, "salmon-fillet": CORE.salmon })[id] || null;
  const warm = (t) => clamp((t - 22) / 26), slices = new Map();
  T.slice = (C, t) => {
    t = Math.round(t);
    const k = C.raw + t;
    if (!slices.has(k)) {
      const P =
          "M-29 -4C-31 -16 -20 -20 -6 -18C8 -21 25 -20 29 -7C32 5 27 17 14 18C0 20 -14 20 -23 16C-30 13 -28 4 -29 -4Z",
        c = ramp(C.ramp, t),
        out = ramp(C.ramp, t + 9),
        edge = ramp(C.ramp, t + 17),
        w = warm(t),
        sc = (x, y, f, dy = 0) =>
          `<path d="${P}" transform="translate(0 ${dy}) scale(${x.toFixed(3)} ${
            y.toFixed(3)
          })" fill="${f}"/>`,
        grow = clamp((t - 30) / 40);
      slices.set(
        k,
        T.pic(
          `<path d="${P}" fill="${INK}" opacity=".18" transform="translate(2 4)"/>` +
            sc(1, 1, mix(C.raw, C.crust[0], w)) + sc(.975, .92, mix(C.raw, C.crust[1], w), -.6) +
            sc(.93 - .02 * grow, .83 - .08 * grow, mix(edge, C.crust[2], w * .8)) +
            sc(.88 - .12 * grow, .74 - .2 * grow, out) + sc(.76 - .24 * grow, .58 - .26 * grow, c) +
            `<path d="M-20 -7C-14 -12 -7 -12 -1 -11C-7 -9 -14 -7 -18 -3Z" fill="#fff" opacity="${
              (.42 - .22 * grow).toFixed(2)
            }"/><path d="M3 7C10 9 17 7 21 3" fill="none" stroke="#fff" stroke-width="1.8" stroke-linecap="round" opacity=".28"/>`,
          {},
          "-33 -33 66 66",
        ),
      );
    }
    return slices.get(k);
  };
  T.coreRamp = (C, t) => ramp(C.ramp, t);

  /* ---- the rail: the food's own colours from raw to burnt, a small plate that shows where yours should be, and a flag where the recipe stops ---- */
  T.rail = ({ part, core, wet, goal, get, set, done, like }) => {
    const S = T.scaleOf(part),
      C = core,
      far = wet ? 2 : 3,
      X = C
        ? (t) => t < 42 ? clamp((t - 18) / 24) * .2 : .2 + clamp((t - 42) / 32) * .8
        : (h) => clamp(h / far),
      back = (x) => C ? (x < .2 ? 18 + x / .2 * 24 : 42 + (x - .2) / .8 * 32) : x * far,
      INSET = 9;
    const tone = (v) => C ? T.coreRamp(C, v) : T.toneAt(part, v, wet),
      at = (x) => `${(INSET + x * (100 - 2 * INSET)).toFixed(2)}%`,
      steps = Array.from({ length: 13 }, (_, i) => i / 12);
    const food = C ? el("span.cutof", {}, layer(T.slice(C, get()))) : T.piece(part, get()),
      thumb = el("button.thumb", {
        role: "slider",
        "aria-label": C ? "Innertemperatur" : "Så ser min ut",
        "aria-valuemin": C ? 18 : 0,
        "aria-valuemax": C ? 74 : far,
      }, food),
      flag = el("span.flag", {}, C ? "" : "Hit"),
      mark = el("span.mark");
    const names = wet ? [S.words[0], S.words[1], "Mosig"] : S && S.words,
      words = C
        ? el(
          "div.likes",
          { role: "group", "aria-label": "Så vill jag ha den" },
          C.likes.map(([w, t]) =>
            el("button", {
              onclick: () => {
                like(t);
                face();
              },
            }, w)
          ),
        )
        : el("div.words", {}, names.map((w, i) => w && el("span", { style: { left: at(i / far) } }, w)));
    const track = el("div.track", {
        style: {
          background: `linear-gradient(90deg,${steps.map((x) => `${tone(back(x))} ${at(x)}`).join(",")})`,
        },
      }),
      hint = el(
        "div.hint",
        {},
        el(
          "span",
          {},
          C ? "Har du termometer? Dra skivan dit" : "Ser din annorlunda ut? Dra tallriken dit",
        ),
      ),
      n = el(
        "div.rail" + (C ? ".core" : ""),
        {},
        track,
        C && mark,
        flag,
        words,
        hint,
        thumb,
      );
    let held = false;
    const face = () => {
      const v = get(), g = goal();
      thumb.style.left = at(X(v));
      flag.style.left = at(X(g));
      if (C) {
        food.firstChild.src = T.slice(C, v);
        flag.textContent = `${Math.round(v)}°`;
        flag.style.left = at(X(v));
        mark.style.left = at(X(g));
        [...words.children].forEach((b, i) => b.setAttribute("aria-pressed", C.likes[i][1] === g));
      } else {
        T.setHeat(food, v);
        [...words.children].forEach((b) => b.classList.toggle("now", b.textContent === names[Math.round(v)]));
      }
      thumb.setAttribute("aria-valuenow", v.toFixed(1));
      thumb.setAttribute("aria-valuetext", C ? `${Math.round(v)} grader` : names[Math.round(v)] || "");
    };
    const drag = (e) => {
      const b = n.getBoundingClientRect();
      set(back(clamp(((e.clientX - b.left) / b.width * 100 - INSET) / (100 - 2 * INSET))));
      face();
    };
    const down = (e) => {
      held = true;
      n.classList.add("held");
      try {
        n.setPointerCapture(e.pointerId);
      } catch {}
      drag(e);
      e.preventDefault();
    };
    thumb.onpointerdown = down;
    track.onpointerdown = down;
    n.onpointermove = (e) => held && drag(e);
    n.onpointerup = n.onpointercancel = () => {
      if (!held) return;
      held = false;
      n.classList.remove("held");
      done();
    };
    thumb.onkeydown = (e) => {
      const d = { ArrowRight: 1, ArrowUp: 1, ArrowLeft: -1, ArrowDown: -1 }[e.key];
      if (!d) return;
      e.preventDefault();
      set(clamp(get() + d * (C ? 1 : .1), C ? 18 : 0, C ? 74 : far));
      face();
      done();
    };
    n.face = () => held || face();
    n.held = () => held;
    face();
    return n;
  };
}
