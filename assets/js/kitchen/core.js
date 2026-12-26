/* What every part of the kitchen shares: making elements, food pictures, the dishes on the table and how each is
   cooked (`T.dishes`, `T.scores`, filled from the page by table.js), and the clock. */
let hand = ""; // the typeface of the scene, wherever it is mounted
export const T = {
  dishes: {}, // what is on the table or can be put there, by the name the server gave it
  scores: {}, // how each is cooked: parts, and in each part a list of moves
  sv: {
    chicken: "kyckling",
    rice: "ris",
    onion: "lök",
    garlic: "vitlök",
    cream: "grädde",
    beef: "nötkött",
    potato: "potatis",
    tomato: "tomat",
    butter: "smör",
    egg: "ägg",
    salmon: "lax",
    pasta: "pasta",
    noodles: "nudlar",
    spinach: "spenat",
    lemon: "citron",
    lentil: "linser",
    tin: "kokosmjölk",
    carrot: "morot",
    ginger: "ingefära",
    cilantro: "koriander",
    tortilla: "tortilla",
    avocado: "avokado",
    corn: "majs",
    chili: "chili",
    milk: "mjölk",
    jar: "lingon",
    flour: "mjöl",
    bacon: "bacon",
    shrimp: "räkor",
    bell_pepper: "paprika",
    lime: "lime",
    mushroom: "svamp",
    cheese: "ost",
    yogurt: "yoghurt",
    bread: "bröd",
    banana: "banan",
    salt: "salt",
    coffee: "kaffe",
    cucumber: "gurka",
    apple: "äpple",
    parsley: "persilja",
    meatball: "köttbullar",
    soup: "soppa",
    pancake: "pannkaka",
    strawberry: "jordgubbar",
    broccoli: "broccoli",
    basil: "basilika",
    fish: "fisk",
    sausage: "korv",
    pizza: "pizza",
    bean: "bönor",
    zucchini: "zucchini",
    wine: "vin",
    cake: "tårta",
    almond: "mandel",
    baguette: "baguette",
    beer: "öl",
    blueberry: "blåbär",
    candy: "godis",
    chickpea: "kikärtor",
    chocolate: "choklad",
    cookie: "kaka",
    crispbread: "knäckebröd",
    croissant: "croissant",
    dumpling: "dumplings",
    fries: "pommes",
    frozen: "frysvara",
    grape: "vindruvor",
    ham: "skinka",
    honey: "honung",
    ice_cream: "glass",
    juice: "juice",
    kale: "grönkål",
    lamb: "lamm",
    lettuce: "sallad",
    maple_syrup: "lönnsirap",
    mayonnaise: "majonnäs",
    mint: "mynta",
    oats: "havre",
    olive: "oliver",
    olive_oil: "olivolja",
    orange: "apelsin",
    oregano: "oregano",
    peanut: "jordnötter",
    pork: "fläskkött",
    quinoa: "quinoa",
    rosemary: "rosmarin",
    soda: "läsk",
    squid: "bläckfisk",
    sugar: "socker",
    tea: "te",
    thyme: "timjan",
    tofu: "tofu",
    tuna: "tonfisk",
    turkey: "kalkon",
    vinegar: "vinäger",
    walnut: "valnötter",
    water: "vatten",
    watermelon: "vattenmelon",
    leek: "purjolök",
    cauliflower: "blomkål",
    cabbage: "kål",
    beetroot: "rödbetor",
    sweet_potato: "sötpotatis",
    eggplant: "aubergine",
    asparagus: "sparris",
    peas: "ärtor",
    pumpkin: "pumpa",
    pear: "päron",
    raspberry: "hallon",
    pineapple: "ananas",
    mango: "mango",
    spices: "kryddor",
    soy: "soja",
  },
  still: matchMedia("(prefers-reduced-motion: reduce)"),
  long: (min) =>
    min < 60 ? `${min} minuter` : `${Math.floor(min / 60)} h${min % 60 ? ` ${min % 60} min` : ""}`,
  wait: (ms) => new Promise((r) => setTimeout(r, T.still.matches ? Math.min(ms, 60) : ms)),
  cap: (s) => s.charAt(0).toUpperCase() + s.slice(1),

  // How fast the kitchen clock goes: 1 is the clock on the wall. `?fast=60` runs a dinner in a minute, to look at it.
  rate: Math.max(1, +new URLSearchParams(location.search).get("fast") || 1),
  // Minutes into the day, now.
  get today() {
    const d = new Date();
    return d.getHours() * 60 + d.getMinutes() + d.getSeconds() / 60;
  },

  // How wide a word is in the kitchen's own bold letters, at a size of 1.
  wide(word) {
    const pen = T.pen ||= document.createElement("canvas").getContext("2d");
    pen.font = `900 100px ${hand}`;
    return pen.measureText(word).width / 95;
  },

  // Small things kept on this phone.
  kept(name) {
    try {
      return JSON.parse(localStorage.getItem("tore:" + name));
    } catch {
      return null;
    }
  },
  keep(name, value) {
    try {
      value === null
        ? localStorage.removeItem("tore:" + name)
        : localStorage.setItem("tore:" + name, JSON.stringify(value));
    } catch {}
    window.dispatchEvent(new Event("tore:" + name));
  },

  // The dinner on the stove, kept so that it is still there after a reload or a look at the shopping list.
  stove: {
    day: null,
    save(s) {
      if (s.ids.every((id) => T.dishes[id])) {
        T.keep("cooking", {
          ...s,
          day: T.stove.day,
          saved: Date.now(),
          raw: s.ids.map((id) => T.dishes[id].raw || ""),
        });
      }
    },
    clear: () => T.keep("cooking", null),
    // Off the stove; what it answers puts it back.
    take() {
      const s = T.kept("cooking");
      T.keep("cooking", null);
      return () => T.keep("cooking", s);
    },
    // Six hours later nobody is coming back to it.
    read() {
      const s = T.kept("cooking");
      return s && Date.now() - s.saved < 6 * 3600e3 ? s : null;
    },
  },

  // The kitchen timer: two soft strokes on a bell, and a buzz. A browser lets a page sound once it has been touched.
  ring() {
    navigator.vibrate?.([160, 90, 160]);
    try {
      const a = T.bell ||= new AudioContext(), t0 = a.currentTime + .02;
      a.resume();
      for (const [at, f] of [[0, 1318.5], [.24, 1046.5]]) {
        for (const [k, v, len] of [[1, .22, 1.5], [2.76, .07, .7], [5.4, .03, .35]]) {
          const o = a.createOscillator(), g = a.createGain();
          o.frequency.value = f * k;
          g.gain.setValueAtTime(0, t0 + at);
          g.gain.linearRampToValueAtTime(v, t0 + at + .006);
          g.gain.exponentialRampToValueAtTime(.0001, t0 + at + len);
          o.connect(g).connect(a.destination);
          o.start(t0 + at);
          o.stop(t0 + at + len + .05);
        }
      }
    } catch {}
  },

  // el('button.a.b', {onclick, style}, child, 'text')
  el(sel, props = {}, ...kids) {
    const [tag, ...cls] = sel.split("."), n = document.createElement(tag || "div");
    if (cls.length) n.className = cls.join(" ");
    if (tag === "button") n.type = "button";
    for (const [k, v] of Object.entries(props)) {
      if (k.startsWith("on")) n[k] = v;
      else if (k === "style") { for (const [p, x] of Object.entries(v)) n.style.setProperty(p, x); }
      else if (v !== null && v !== undefined && v !== false) n.setAttribute(k, v);
    }
    n.append(...kids.flat().filter((k) => k !== null && k !== undefined && k !== false));
    return n;
  },
  // What the stove takes one of a dish's parts for: its picture is a red onion's, and it cooks as onion.
  kind: (part) => part[5] || part[0],
  src: (key) => `/images/food/${key}.svg`,
  food: (key, cls = "") => {
    const i = T.el("img", { src: T.src(key), alt: "", draggable: "false" });
    i.className = cls;
    i.dataset.k = key;
    return i;
  },
  // The picture of a dish: its drawing, or parts from the library until there is one.
  art: (d) => {
    const i = T.el("img", {
      src: d.src ||= T.dishSrc(d.draw || (d.sketch ||= T.sketch(d))),
      alt: "",
      draggable: "false",
    });
    return T.el("span.art", { "aria-hidden": "true" }, i);
  },

  // Everything is laid out in one unit, so the kitchen keeps its proportions on any screen.
  // `fn` gets the scene's size in that unit.
  unit(root, fn) {
    hand = getComputedStyle(root).fontFamily;
    const set = () => {
      // On a desk the app's own shelf hangs along the left (`--rail`), and the kitchen is what's beside it.
      const rail = parseFloat(getComputedStyle(root).paddingLeft) || 0;
      const W = root.offsetWidth - rail, H = root.offsetHeight;
      if (W <= 0 || !H) return;
      const u = Math.min(W / 100, H / 205), wide = W / H > 1.05, desk = wide && rail > 0;
      const v = desk ? Math.min(H / 122, W / 180) : wide ? Math.min(H / 132, W / 190) : u;
      // The stove keeps its own proportions. On a desk the words are beside it, so it can be bigger.
      root.style.setProperty("--k", (desk ? Math.min(H / 165, W / 214) : u) + "px");
      root.classList.toggle("wide", wide);
      root.classList.toggle("desk", desk);
      root.classList.toggle("broad", W / H > 1.3);
      root.style.setProperty("--u", v + "px");
      fn(W / v, H / v, wide, desk);
    };
    set();
    // It answers once at the start too, with the size there is already.
    let is = `${root.offsetWidth} ${root.offsetHeight}`;
    const ro = new ResizeObserver(() => {
      const now = `${root.offsetWidth} ${root.offsetHeight}`;
      if (now !== is) set(is = now);
    });
    ro.observe(root);
    // Words are fitted to their labels again once their letters are here.
    document.fonts.load(`900 1em ${hand}`).then(set, () => {});
    return () => ro.disconnect();
  },
};

/* The foods there are pictures of (`Tore.Pantry.Icons`), as keys. Those drawn since the app was made are added when a
   dish that uses one comes (`T.learnFoods`). */
export const FOOD = Object.fromEntries(Object.keys(T.sv).map((k) => [k, true]));
