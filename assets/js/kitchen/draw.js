import { FOOD, T } from "./core";

/* A paper bag from a little above: its inside, what sticks up out of it, and its front and side before that. */
{
  const layer = (cls, body) => {
    const n = T.el("span." + cls);
    n.innerHTML = `<svg viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true">${body}</svg>`;
    return n;
  };
  T.bag = (greens, slip) => [
    layer(
      "paper.back",
      '<path d="M12 100 86 100 100 92 108 98 24 108z" fill="#0f463666"/><path d="m24 9 5-6 6 5 6-6 6 5 6-6 6 5 6-6 6 5 6-6 6 5 6-6 9 5-2 60H20z" fill="#7d4f24"/><path d="m24 9 5-6 6 5 6-6 6 5 6-6 6 5 6-6 6 5 6-6 6 5 6-6 9 5-1 7-76 4z" fill="#a8743a"/>',
    ),
    greens,
    layer(
      "paper",
      '<path d="M80 24 98 7l-5 84-14 9z" fill="#a8743a"/><path d="M80 24 90 14.500 86 62l-7 38z" fill="#bb8547"/><path d="m90 14.500-4 47.500 7 29" fill="none" stroke="#8a5a2a" stroke-width="1" vector-effect="non-scaling-stroke"/><path d="m2 20 5.600-5 5.600 5.500 5.600-5 5.600 5.500 5.600-5 5.600 5.500 5.600-5 5.600 5.500 5.600-5 5.600 5.500 5.600-5 5.600 5.500L74.800 19l5.200 5-1 76H7z" fill="#dcae6e"/><path d="m2 20 5.600-5 5.600 5.500L17 100H7z" fill="#e8c088"/><path d="M7 92h72.100l-.1 8H7.500z" fill="#c4924f"/>',
    ),
    slip,
  ];
}

/* Pictures of food. pi draws a dish as SVG, made of named parts (harness/tasks/draw_dish.md); the kitchen reads it, keeps
   the parts and uses them again. Nothing a model writes reaches the page as it is: it is read into a dead document and
   written out again from a short list of shapes and numbers. */
{
  const TAGS = ["g", "path", "circle", "ellipse", "rect", "use", "polygon", "line"],
    NAME = /^[a-z][a-z0-9-]{0,30}$/,
    HEAT = /^(#[0-9a-f]{6}|\.)( (#[0-9a-f]{6}|\.|-)){2}( (meat|fish|veg|potato|dough|cheese|egg))?$/,
    N = /^-?\d*\.?\d+$/;
  const CHECK = {
    d: (v) => /^[\d\s.,eE+\-MmLlHhVvCcSsQqTtAaZz]+$/.test(v),
    points: (v) => /^[\d\s.,\-]+$/.test(v),
    transform: (v) => /^((translate|rotate|scale|skewX|skewY)\([\d\s.,\-]+\)[\s,]*)+$/.test(v.trim()),
    fill: (v) => /^(#[0-9a-f]{3,8}|none)$/i.test(v),
    stroke: (v) => /^(#[0-9a-f]{3,8}|none)$/i.test(v),
    "stroke-linecap": (v) => /^(round|butt|square)$/.test(v),
    "stroke-linejoin": (v) => /^(round|bevel|miter)$/.test(v),
    "stroke-dasharray": (v) => /^[\d\s.,]+$/.test(v),
    href: (v) => v[0] === "#" && NAME.test(v.slice(1)),
    id: (v) => NAME.test(v),
  };
  for (
    const k of [
      "cx",
      "cy",
      "r",
      "rx",
      "ry",
      "x",
      "y",
      "x1",
      "y1",
      "x2",
      "y2",
      "width",
      "height",
      "stroke-width",
      "opacity",
      "fill-opacity",
      "stroke-opacity",
    ]
  ) CHECK[k] = (v) => N.test(v);
  const write = (n, deep = 0) => {
    const tag = n.localName;
    if (!TAGS.includes(tag) || deep > 8) return "";
    let a = "";
    for (const { name, value } of n.attributes) {
      const k = name === "xlink:href" ? "href" : name, v = value.trim();
      if (CHECK[k] && CHECK[k](v)) a += ` ${k}="${v}"`;
    }
    const kids = [...n.children].map((c) => write(c, deep + 1)).join("");
    return kids ? `<${tag}${a}>${kids}</${tag}>` : `<${tag}${a}/>`;
  };
  const uses = (s) => [...s.matchAll(/href="#([a-z0-9-]+)"/g)].map((m) => m[1]);

  T.heatOf = T.heatOf || {}; // part → its colours raw, cooked and browned, when Claude wrote them
  T.parts = T.parts || {}; // the library: name → what it looks like, round its own middle
  // Also reads a drawing that isn't finished, so it can be shown while it is written.
  T.readDrawing = (text) => {
    const from = String(text).indexOf("<svg");
    if (from < 0) return null;
    const svg = new DOMParser().parseFromString(String(text).slice(from, from + 60000), "text/html")
      .querySelector("svg");
    if (!svg) return null;
    const parts = {}, layers = [], heat = {};
    for (const n of svg.children) {
      if (n.localName === "defs" || n.localName === "symbol") {
        for (const p of n.children) {
          const id = p.getAttribute("id") || "";
          if (NAME.test(id)) {
            const m = write(p).replace(` id="${id}"`, "");
            if (m) parts[id] = m;
            const h = (p.getAttribute("data-heat") || "").trim().toLowerCase();
            if (m && HEAT.test(h)) {
              heat[id] = h;
            }
          }
        }
      } else {
        const m = write(n);
        if (m) layers.push(m);
      }
    }
    return { parts, heat, layers: layers.slice(0, 160) };
  };
  // The parts a piece of drawing needs, and the parts those need.
  const defs = (markup, own) => {
    const got = {}, want = uses(markup);
    while (want.length) {
      const id = want.pop(), m = own[id] || T.parts[id];
      if (!m || got[id]) continue;
      got[id] = 1;
      want.push(...uses(m).filter((u) => u !== id));
    }
    return Object.keys(got).map((id) => `<g id="${id}">${own[id] || T.parts[id]}</g>`).join("");
  };
  const pic = (markup, own = {}, box = "-100 -100 200 200") =>
    "data:image/svg+xml," +
    encodeURIComponent(
      `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${box}"><defs>${
        defs(markup, own)
      }</defs>${markup}</svg>`,
    );
  const kept = new Map(),
    keep = (k, fn) => {
      if (!kept.has(k)) kept.set(k, fn());
      return kept.get(k);
    };

  T.drawings = T.drawings || {}; // dish → { parts of its own, layers }
  T.dishSrc = (d) => pic(d.layers.join(""), d.parts);
  // What's left on the plate when it has been eaten: a smear in the dish's own colours, crumbs, and the fork and knife
  // laid side by side to say so.
  T.eaten = (dish) => {
    const seen = {};
    for (const [c] of (dish.draw || T.sketch(dish)).layers.join("").matchAll(/#[0-9a-f]{6}/gi)) {
      const [r, g, b] = [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16));
      if (Math.max(r, g, b) - Math.min(r, g, b) > 60) {
        seen[c.toLowerCase()] = (seen[c.toLowerCase()] || 0) + 1;
      }
    }
    const [sauce = "#d98a35", bit = "#8a4d28"] = Object.entries(seen).sort((a, b) => b[1] - a[1]).map(([c]) =>
      c
    );
    return `<svg class="eaten" viewBox="0 0 100 100" aria-hidden="true"><g fill="none" stroke="${sauce}" stroke-linecap="round" opacity=".75"><path d="M27 47c3-12 14-21 27-19" stroke-width="5"/><path d="M34 59c-3-5-3-10-1-15" stroke-width="3.500"/><path d="M59 31c4 1 7 3 9 6" stroke-width="2.500"/></g><g fill="${bit}"><circle cx="41" cy="41" r="1.500"/><circle cx="47" cy="36" r="1"/><circle cx="38" cy="50" r="1.100"/><path d="m62 39 3-1 1 2-3 1z"/></g><g transform="rotate(-38 50 50)"><g transform="translate(0 2)" opacity=".22" fill="#14255c"><path d="M42 30h7v18l-1.500 32h-4L42 48zM55 28c5 4 5 16 3 24l1 28h-4z"/></g><path d="M42 28c0 9 1 12 2.500 14L43.500 78c0 3 4 3 4 0l-1-36c1.500-2 2.500-5 2.500-14h-1.500v9h-1.200v-9h-1.600v9h-1.200v-9z" fill="#aab4cc"/><path d="M55 26c5 4 6 16 3.500 25H55z" fill="#c9d0e2"/><path d="M55 51h3.500l.5 27c0 3-4 3-4 0z" fill="#8a93ab"/></g></svg>`;
  };
  // In a handful of layers, back to front, for a plate that is laid in front of you.
  T.dishLayers = (d, most = 9) => {
    const n = Math.min(most, d.layers.length), out = [];
    for (let i = 0; i < n; i++) {
      out.push(
        pic(
          d.layers.slice(Math.round(i * d.layers.length / n), Math.round((i + 1) * d.layers.length / n)).join(
            "",
          ),
          d.parts,
        ),
      );
    }
    return out;
  };
  T.newParts = (d) => Object.keys(d.parts).filter((id) => !T.parts[id]);
  T.keepParts = (d) => {
    const fresh = T.newParts(d);
    for (const id of fresh) {
      T.parts[id] = d.parts[id];
      if (d.heat && d.heat[id]) T.heatOf[id] = d.heat[id];
    }
    return fresh;
  };

  // A part on its own, cut out as tightly as it is drawn.
  let ruler;
  const NS = "http://www.w3.org/2000/svg";
  T.pic = pic;
  T.partIn = (id, markup) => {
    const r = T.part(id).size / 2;
    return pic(markup, {}, `${-r} ${-r} ${2 * r} ${2 * r}`);
  }; // the same cut-out in other colours
  T.part = (id) =>
    keep("part " + id, () => {
      if (!T.parts[id]) return null;
      if (!ruler) {
        ruler = document.createElementNS(NS, "svg");
        ruler.setAttribute("style", "position:absolute;width:0;height:0;left:-99px;visibility:hidden");
        document.body.append(ruler);
      }
      const doc = new DOMParser().parseFromString(
        `<svg xmlns="${NS}"><defs>${defs(T.parts[id], {})}</defs><g>${T.parts[id]}</g></svg>`,
        "image/svg+xml",
      ).documentElement;
      ruler.replaceChildren(...[...doc.childNodes].map((n) => document.importNode(n, true)));
      const b = ruler.lastElementChild.getBBox(),
        r = Math.max(Math.abs(b.x), Math.abs(b.y), Math.abs(b.x + b.width), Math.abs(b.y + b.height)) + 1 +
          Math.max(0, ...[...T.parts[id].matchAll(/stroke-width="([\d.]+)"/g)].map((m) => m[1] / 2));
      return { src: pic(T.parts[id], {}, `${-r} ${-r} ${2 * r} ${2 * r}`), size: 2 * r };
    });

  /* ---- what a food becomes under the knife, and what it is when it goes in whole ---- */
  const CUT = {
    chicken: ["chicken-piece"],
    turkey: ["chicken-piece"],
    beef: ["beef-chunk"],
    lamb: ["beef-chunk"],
    pork: ["pork-piece"],
    salmon: ["salmon-piece"],
    fish: ["fish-piece"],
    tuna: ["tuna-piece"],
    bacon: ["bacon-strip"],
    ham: ["ham-strip"],
    sausage: ["sausage-slice"],
    tofu: ["tofu-cube"],
    squid: ["squid-ring"],
    shrimp: ["shrimp"],
    meatball: ["meatball"],
    onion: ["onion-ring", "onion-dice", "onion-dice"],
    garlic: ["garlic-slice"],
    ginger: ["ginger-slice"],
    carrot: ["carrot-slice"],
    potato: ["roast-potato"],
    tomato: ["tomato-wedge"],
    bell_pepper: ["pepper-strip", "pepper-dice"],
    mushroom: ["mushroom"],
    spinach: ["spinach-leaf"],
    lettuce: ["lettuce-leaf"],
    kale: ["kale-leaf"],
    cucumber: ["cucumber-slice"],
    zucchini: ["zucchini-slice"],
    broccoli: ["broccoli-floret"],
    corn: ["corn-kernels"],
    avocado: ["avocado-slice"],
    chili: ["chili-ring"],
    bean: ["green-bean"],
    chickpea: ["chickpea"],
    olive: ["olive-slice"],
    lemon: ["lemon-slice"],
    lime: ["lime-wedge"],
    orange: ["orange-slice"],
    apple: ["apple-slice"],
    banana: ["banana-slice"],
    strawberry: ["strawberry-half"],
    blueberry: ["blueberry"],
    grape: ["grape"],
    almond: ["almond"],
    walnut: ["walnut-half"],
    peanut: ["peanut"],
    chocolate: ["chocolate-piece"],
    parsley: ["parsley-leaf"],
    cilantro: ["coriander-leaf"],
    basil: ["basil-leaf"],
    mint: ["mint-leaf"],
    thyme: ["thyme-sprig"],
    rosemary: ["rosemary-sprig"],
    oregano: ["parsley-leaf"],
    cheese: ["cheese-cube"],
    bread: ["bread-piece"],
    baguette: ["baguette-slice"],
    crispbread: ["cracker"],
    cookie: ["cookie"],
    tortilla: ["tortilla"],
    pasta: ["pasta-ribbon"],
    noodles: ["noodle-nest"],
    dumpling: ["dumpling"],
    fries: ["french-fry"],
    pancake: ["pancake"],
    egg: ["boiled-egg-half"],
    butter: ["butter-knob"],
    leek: ["spring-onion"],
    cabbage: ["lettuce-leaf"],
    sweet_potato: ["carrot-piece"],
    eggplant: ["aubergine-slice"],
    asparagus: ["asparagus-spear"],
    peas: ["pea"],
    pear: ["apple-slice"],
  };
  const WHOLE = {
    salmon: ["salmon-fillet", 1, 20],
    fish: ["fish-piece", 3, 11],
    chicken: ["chicken-piece", 6, 10],
    turkey: ["chicken-piece", 6, 10],
    pork: ["pork-piece", 5, 10],
    lamb: ["beef-chunk", 5, 10],
    beef: ["entrecote-steak", 1, 23],
    tofu: ["tofu-cube", 6, 8.5],
    shrimp: ["shrimp", 7, 10.5],
    squid: ["squid-ring", 7, 8],
    meatball: ["meatball", 8, 9],
    sausage: ["sausage-slice", 7, 8],
    bacon: ["bacon-strip", 6, 10],
    potato: ["potato", 7, 9.5],
    spinach: ["spinach-leaf", 9, 10],
    noodles: ["noodle-nest", 3, 14],
    pasta: ["pasta-ribbon", 6, 10],
    tortilla: ["tortilla", 3, 15],
    dumpling: ["dumpling", 6, 10],
    mushroom: ["mushroom", 7, 8.5],
    broccoli: ["broccoli-floret", 6, 9],
    bean: ["green-bean", 9, 9],
    fries: ["french-fry", 10, 9],
    pancake: ["pancake", 1, 22],
    onion: ["pearl-onion", 6, 8.5],
    butter: ["butter-knob", 1, 13],
    lettuce: ["lettuce-leaf", 6, 11],
    kale: ["kale-leaf", 7, 10],
    peas: ["pea", 16, 4],
    asparagus: ["asparagus-spear", 6, 14],
  };
  const mince = (k, words) =>
      ["beef", "pork", "lamb", "chicken", "turkey"].includes(k) && /färs|taco/i.test(words),
    steak = /entrec|biff|steak|oxfil|kotlett/i;
  // Foods from the picture bank a dish is made of, each with the piece it becomes under the knife, if it has one.
  T.learnFoods = (cuts) => {
    for (const [k, piece] of Object.entries(cuts || {})) {
      FOOD[k] = true;
      const d = piece && T.readDrawing(`<svg><defs>${piece}</defs></svg>`), id = d && Object.keys(d.parts)[0];
      if (!id) continue;
      T.keepParts(d);
      CUT[k] = [id];
    }
  };
  const have = (id) => T.parts[id] ? id : null;
  T.cut = (k, words, i = 0) => {
    if (mince(k, words)) return have("mince-crumb");
    const c = CUT[k];
    return c ? have(c[i % c.length]) || have(c[0]) : null;
  };
  T.whole = (k, words) => {
    const w = mince(k, words)
      ? ["mince-crumb", 14, 6.5]
      : /bitar|tärna/i.test(words) && CUT[k] && !["shrimp", "meatball"].includes(k)
      ? [CUT[k][0], 7, 9]
      : k === "beef" && !steak.test(words)
      ? ["beef-chunk", 7, 10]
      : WHOLE[k] || (CUT[k] && k !== "egg" ? [CUT[k][0], 5, 8.5] : null);
    return w && have(w[0]) ? { part: w[0], n: w[1], w: w[2] } : null;
  };

  // No drawing yet: a plate put together from the library, so it is never blank and never a stack of stickers.
  const BED = {
    rice: "#fffaf0",
    quinoa: "#efdcae",
    potato: "#ffe9a6",
    cream: "#f6cf7c",
    tin: "#f0b45a",
    soup: "#e0922f",
    lentil: "#d8862f",
    noodles: "#ffd75e",
    pasta: "#ffd98a",
    milk: "#fff3d6",
    yogurt: "#fff3d6",
    cheese: "#ffd75e",
    flour: "#f3d9a8",
  };
  T.sketch = (d) => {
    const all = [...new Set(d.art?.length ? d.art : d.parts.map((p) => p[0]))],
      bed = all.find((k) => BED[k]),
      green =
        all.find((k) =>
          ["parsley", "cilantro", "basil", "mint", "spinach", "thyme", "rosemary"].includes(k)
        ) || "parsley",
      main = all.filter((k) =>
        T.cut(k, "") && k !== green && !(k === bed && !["potato", "cheese"].includes(k))
      ).slice(0, 4),
      c = BED[bed] || "#ffe9a6";
    const at1 = (id, x, y, r, s) =>
        id &&
        `<use href="#${id}" transform="translate(${x.toFixed(1)} ${
          y.toFixed(1)
        }) rotate(${r}) scale(${s})"/>`,
      out = [
        `<path d="M-64 -14C-62 -52 -22 -70 14 -64C52 -58 72 -28 66 8C60 46 28 68 -8 64C-44 60 -66 24 -64 -14Z" fill="#4a1626" opacity=".16" transform="translate(2 4)"/>`,
        `<path d="M-64 -14C-62 -52 -22 -70 14 -64C52 -58 72 -28 66 8C60 46 28 68 -8 64C-44 60 -66 24 -64 -14Z" fill="${c}"/>`,
        '<path d="M-48 -22C-42 -46 -18 -56 4 -54C-20 -44 -36 -30 -48 -22Z" fill="#fff" opacity=".45"/>',
      ];
    main.forEach((k, j) => {
      const n = [8, 6, 5, 4][j];
      for (let i = 0; i < n; i++) {
        const a = i * 2.4 + j * 1.3, r = [44, 46, 38, 30][j] * Math.sqrt((i + .5) / n);
        out.push(
          at1(
            T.cut(k, d.name, i),
            Math.cos(a) * r,
            Math.sin(a) * r,
            (i * 67 + j * 40) % 360,
            [1.05, .95, .9, .85][j],
          ),
        );
      }
    });
    for (let i = 0; i < 4; i++) {
      out.push(at1(T.cut(green, ""), Math.cos(i * 1.9 + .6) * 30, Math.sin(i * 1.9 + .6) * 32, i * 80, .8));
    }
    return { parts: {}, layers: out.filter(Boolean) };
  };
}
