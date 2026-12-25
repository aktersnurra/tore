import { FOOD, T } from "./core";

/* Bordet's stove. It plays a score (scores.js) and sets out only the gear that is in use right now:
   a pan arrives when it is first needed, stays while something is in it, and leaves when it is empty. */
{
  const { el, food, art, dishes, gear: GEAR } = T;
  const many = { potato: 4, meatball: 5, shrimp: 5, tortilla: 3, pasta: 2, spinach: 4 };
  // What comes out when you pour. Wet spreads over the bottom, dry falls as grains.
  const wet = {
    cream: "#fff0cf",
    milk: "#fdfaf4",
    tin: "#f6ecd9",
    lemon: "#ffe968",
    lime: "#d5ee7f",
    soup: "#d9793a",
    olive_oil: "#e9d25c",
    wine: "#7d1a34",
    water: "#b9def2",
    vinegar: "#e8c98a",
    honey: "#f2ab27",
    maple_syrup: "#b8641c",
    beer: "#e6a02c",
    juice: "#ff9f2e",
    yogurt: "#fffaf0",
    mayonnaise: "#fbeec2",
    coffee: "#4a2a18",
    butter: "#ffd968",
    tomato: "#c43a22",
    fish: "#d9a066",
    soda: "#4a2a18",
    soy: "#3a1c10",
  };
  const dry = {
      yeast: "#d8bf8e",
      rice: "#ffffff",
      lentil: "#c9873a",
      flour: "#fff6e4",
      corn: "#ffcf33",
      jar: "#b01d2b",
      cheese: "#ffd24a",
      sugar: "#ffffff",
      salt: "#ffffff",
      oats: "#ecd3a6",
      quinoa: "#f0dfae",
      parsley: "#4f8a3a",
      cilantro: "#4f8a3a",
      thyme: "#5d7f3c",
      oregano: "#5d7f3c",
      basil: "#4f8a3a",
      mint: "#4f8a3a",
      rosemary: "#5d7f3c",
      peanut: "#c98f4e",
      almond: "#e2b98a",
      walnut: "#a8713c",
      chili: "#c5281a",
      chocolate: "#5a3420",
      ginger: "#e6b85c",
      spices: "#b5601c",
    },
    dash = ["lemon", "lime", "olive_oil", "vinegar", "honey", "soy"];
  const WATER = wet.water,
    // Stays itself when it is stirred in a pan; flour and sugar go into what they lie in.
    GRAINS = ["rice", "lentil", "quinoa", "corn", "peanut", "almond", "walnut"],
    DRINKS = ["rice", "quinoa"], // takes up the water it is boiled in
    MELTS = ["salt", "sugar", "butter"], // is gone when heat has done its work
    DRY = { salt: .4, sugar: .4, rice: 0, lentil: 0, quinoa: 0 }, // and how far that goes with nothing wet around it
    // What doesn't wait for the clock, and how many quarters of a minute it takes.
    soon = (n) =>
      n.piece ? { leaf: 6, butter: 7 }[T.scaleOf(n.what).kind] : { salt: 4, sugar: 4, cheese: 8 }[n.k],
    LID = /(under|med|på) lock\b|lägg på (ett |locket)/i;
  const KIND = (g) => GEAR[g] ? GEAR[g].kind : g,
    SIZE = {
      grill: [44, 44],
      pan: [43, 43],
      pot: [46, 40],
      saucepan: [44, 34],
      bowl: [37, 37],
      dish: [55, 41],
      plate: [33, 33],
      board: [60, 47],
      scene: [58, 45],
      food: [30, 30],
      crowd: [50, 32],
    },
    F = 29;
  const still = () => T.still.matches,
    SVG =
      '<svg viewBox="0 0 60 260"><path fill="#e8ebf2" d="M14 150C6 100 12 40 40 6c6 40 6 96 4 144z"/><path fill="#c3cad8" d="M40 6c6 40 6 96 4 144h-9C38 100 40 50 40 6z"/><rect x="12" y="148" width="34" height="13" rx="3" fill="#8f97a8"/><path fill="#2c5bd0" d="M14 161h30l-2 84c0 12-26 12-26 0z"/><circle cx="29" cy="182" r="4" fill="#fff"/><circle cx="29" cy="222" r="4" fill="#fff"/></svg>';

  // Froth on butter: bubbles of every size, thickest where they have been pushed together.
  const FROTH = Array.from({ length: 120 }, (_, i) => {
    const a = i * 2.4 + Math.sin(i * 5), r = 97 * Math.sqrt((i + .5) / 120), size = 3.5 + i * 53 % 11 * .62;
    return `<circle cx="${(r * Math.cos(a)).toFixed(1)}" cy="${(r * Math.sin(a)).toFixed(1)}" r="${
      size.toFixed(1)
    }" fill="#fffbe6" stroke="#e8b94a" stroke-opacity=".55" stroke-width="1.3" opacity="${
      (.6 + i * 31 % 40 / 100).toFixed(2)
    }"/>`;
  }).join("");
  // Whipped: the whisk's track, and the peaks that stand when it is lifted. The styles say how much of them there is.
  const WHIPPED = (() => {
    const pts = Array.from({ length: 38 }, (_, i) => {
      const a = i * .52, r = 4 + i * .84 + 1.6 * Math.sin(i * 2.1);
      return [r * Math.cos(a), r * .95 * Math.sin(a)];
    });
    const track = "M" + pts.slice(1).map(([x, y], i) => {
      const [a, b] = pts[i];
      return `${i ? `${a.toFixed(1)} ${b.toFixed(1)} ` : ""}${((a + x) / 2).toFixed(1)} ${
        ((b + y) / 2).toFixed(1)
      }`;
    }).join("Q");
    const peaks = [[-4, -5, 1.2], [15, 9, 1], [-19, 10, .95], [8, -21, .9], [-14, -20, .8], [25, -8, .75], [
      -1,
      23,
      .85,
    ]];
    return `<svg viewBox="-50 -50 100 100"><path class="soft" d="M-41 -8C-40 -31 -20 -43 3 -41C27 -42 43 -24 41 0C43 24 26 42 1 41C-24 43 -43 22 -41 -8Z"/><g class="track" fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="${track}" transform="translate(1.200 2)" stroke="#a87b3a" stroke-opacity=".26" stroke-width="4.600"/><path d="${track}" stroke="#fff" stroke-width="3.800"/></g>${
      peaks.map(([x, y, s], i) =>
        `<g transform="translate(${x} ${y}) rotate(${
          i * 47 % 60 - 30
        }) scale(${s})"><g class="peak" style="--i:${i}"><path d="M-9 7C-10 -1 -4 -4 -1 -13C1 -15 4 -14 3 -11C3 -5 10 -2 9 6C7 13 -7 13 -9 7Z" fill="#a87b3a" opacity=".28" transform="translate(1.500 2.500)"/><path class="soft" d="M-9 7C-10 -1 -4 -4 -1 -13C1 -15 4 -14 3 -11C3 -5 10 -2 9 6C7 13 -7 13 -9 7Z"/><path d="M-6 5C-6 0 -2 -4 0 -11C0 -4 -2 1 -2 7C-3 9 -6 8 -6 5Z" fill="#fff"/></g></g>`
      ).join("")
    }</svg>`;
  })();

  /* Every loose thing is placed by its middle, in units from the middle of the screen (or of the gear it lies in). */
  // What is put away lies past the right edge, also of a wide screen.
  const tf = (n, p) =>
    `translate(calc(-50% + var(--u) * ${(p.x - (n.dx || 0)).toFixed(2)}${
      p.x >= 95 ? " + max(0px, 50vw - var(--u) * 50)" : ""
    }),calc(-50% + var(--u) * ${(p.y - (n.dy || 0)).toFixed(2)})) rotate(${p.r.toFixed(1)}deg) scale(${
      p.s.toFixed(3)
    })`;
  const at = (n, p) => {
    n.p = { x: 0, y: 0, s: 1, r: 0, ...n.p, ...p };
    n.style.transform = tf(n, n.p);
    return n;
  };
  const fly = (n, to, { h = 0, ms = 480, delay = 0, spin = 0 } = {}) => {
    const a = n.p, b = { ...a, ...to };
    at(n, b);
    if (still() || !n.isConnected) return Promise.resolve();
    const f = [];
    for (let i = 0; i <= 14; i++) {
      const t = i / 14, up = 4 * t * (1 - t);
      f.push({
        transform: tf(n, {
          x: a.x + (b.x - a.x) * t,
          y: a.y + (b.y - a.y) * t - h * up,
          s: (a.s + (b.s - a.s) * t) * (1 + (h > 0 ? .18 * up : 0)),
          r: a.r + (b.r + spin - a.r) * t,
        }),
      });
    }
    return n.animate(f, {
      duration: ms,
      delay,
      fill: "backwards",
      easing: h ? "linear" : "cubic-bezier(.3,.8,.3,1)",
    }).finished.catch(() => {});
  };
  // Even spread: a sunflower in round gear, a low-discrepancy scatter in the oven dish.
  const seat = (g, n, of = 0) => {
    const r = GEAR[g].r;
    if (Array.isArray(r)) {
      return [
        (((n + of * .37) * .7549 + .5) % 1 - .5) * 2 * r[0],
        (((n + of * .37) * .5698 + .5) % 1 - .5) * 2 * r[1],
      ];
    }
    const a = n * 2.4 + of, q = r * .92 * Math.sqrt((n % 9 + .6) / 9.6);
    return [Math.cos(a) * q, Math.sin(a) * q];
  };

  // Learnt while you cook, and kept on this phone: how strong the stove is, and how you like it.
  const learnt = T.kept("stove") || {};
  T.hob = learnt.hob || 1;
  T.likes = learnt.likes || {};
  const learn = () => T.keep("stove", { hob: T.hob, likes: T.likes });
  const REAL = T.rate === 1;

  // What you do while everything looks after itself.
  const SCENE = {
    duka:
      '<svg viewBox="0 0 120 92"><rect x="8" y="6" width="104" height="80" rx="7" fill="#fff"/><path fill="#2c5bd0" opacity=".32" d="M8 16h104v9H8zM8 41h104v9H8zM8 66h104v9H8zM22 6h9v80h-9zM55 6h9v80h-9zM88 6h9v80h-9z"/><circle cx="61" cy="49" r="27" fill="#14255c" opacity=".2"/><circle cx="60" cy="46" r="27" fill="#fff"/><circle cx="60" cy="46" r="25" fill="none" stroke="#2c5bd0" stroke-width="1.8"/><circle cx="60" cy="46" r="17" fill="none" stroke="#dfe5f3" stroke-width="1.6"/><g class="fork"><path d="M20 24v12c0 4 2.2 6 4.4 6.6L23.6 72c0 3 5.2 3 5.2 0L28 42.600c2.200-.6 4.400-2.600 4.400-6.600V24h-2.400v11h-2V24h-2.400v11h-2V24z" fill="#8f97a8"/></g><g class="kniv"><path d="M92 22c7 4 9 16 7 27h-4l1 23c0 3-5 3-5 0z" fill="#8f97a8"/></g><g class="glas"><circle cx="94.500" cy="15.500" r="9.500" fill="#14255c" opacity=".2"/><circle cx="94" cy="14" r="9.500" fill="#dff0fb"/><circle cx="94" cy="14" r="6.800" fill="#a5d3ff"/><path d="M89 11c1.500-2.500 4-3.500 6.500-3" stroke="#fff" stroke-width="1.800" fill="none" stroke-linecap="round"/></g></svg>',
    diska:
      '<svg viewBox="0 0 120 92"><rect x="8" y="8" width="104" height="78" rx="14" fill="#c9d0dc"/><rect x="14" y="14" width="92" height="66" rx="10" fill="#8ccbe8"/><path d="M18 30c12-8 24 6 38-1s26-7 46 2v40c0 5-3 8-8 8H26c-5 0-8-3-8-8z" fill="#a9dcf2"/><g class="skal"><circle cx="54" cy="50" r="22" fill="#14255c" opacity=".16"/><circle cx="52" cy="47" r="22" fill="#ffd84d"/><circle cx="52" cy="47" r="18" fill="#fff"/><path d="M41 41c2-5 7-8 12-8" stroke="#efe4c4" stroke-width="3" fill="none" stroke-linecap="round"/></g><g class="svamp"><rect x="66" y="40" width="28" height="18" rx="5" fill="#2b8568" transform="rotate(18 80 49)"/><rect x="66" y="37" width="28" height="13" rx="5" fill="#ffd24a" transform="rotate(18 80 44)"/></g><g class="bubb" fill="#fff"><circle cx="28" cy="30" r="6"/><circle cx="37" cy="24" r="4"/><circle cx="24" cy="66" r="7"/><circle cx="35" cy="72" r="4.500"/><circle cx="90" cy="27" r="7"/><circle cx="80" cy="22" r="4"/><circle cx="92" cy="68" r="5.500"/><circle cx="82" cy="73" r="3.500"/></g></svg>',
    sitt:
      '<svg viewBox="0 0 120 92"><circle cx="62" cy="51" r="37" fill="#14255c" opacity=".2"/><circle cx="60" cy="47" r="37" fill="#fff"/><circle cx="60" cy="47" r="33.500" fill="none" stroke="#c5281a" stroke-width="2"/><circle cx="62" cy="50" r="22" fill="#14255c" opacity=".14"/><path d="M78 36c8-7 19-3 18 6s-12 11-18 7z" fill="none" stroke="#c5281a" stroke-width="5"/><circle cx="60" cy="47" r="22" fill="#c5281a"/><circle cx="60" cy="47" r="18" fill="#4a2a18"/><g class="kaffe"><path d="M60 47c-8-9 4-16 9-8s-3 17-12 15-13-14-4-20" stroke="#c98f4e" stroke-width="3.400" fill="none" stroke-linecap="round"/></g><g class="kaka"><circle cx="31" cy="69" r="11" fill="#14255c" opacity=".18"/><circle cx="30" cy="67" r="11" fill="#d9a55f"/><circle cx="29" cy="65.500" r="8.500" fill="#ecc081"/><circle cx="26" cy="63" r="1.800" fill="#5a3420"/><circle cx="33" cy="66" r="1.900" fill="#5a3420"/><circle cx="28" cy="70" r="1.700" fill="#5a3420"/></g></svg>',
  };

  // what: a dish, or a whole dinner from T.dinner (plan.js).
  // from: a dinner that was left on the stove (`T.stove`), to go on where it stood.
  T.cook = (root, plan, plate, seatOf, onclose, from) => {
    const ids = plan.ids,
      id = ids[0],
      d = dishes[id],
      steps = [...plan.steps],
      several = ids.length > 1,
      nameNow = () => (dishes[doing.dish] || d).name,
      partOf = (s) => {
        const q = T.scoreOf(s.dish || id);
        return q.length > 1 && q[s.part] ? q[s.part].name : "";
      };
    let first = {}, last = {};
    const uses = (s, g) =>
      s.to === g || s.from === g || s.uses === g || (s.do === "layer" && s.food.includes(g));
    // What lies where at every step, so that work by hand shows the right food. Worked out again when the plan changes.
    const derive = () => {
      const has = {};
      for (const s of steps) {
        delete s.uses;
        if (s.clears) has[s.clears] = [];
        s.holds = Object.keys(has).filter((g) => g !== "plate" && has[g].length);
        const put = (g) => has[g] ??= [];
        s.pics = (s.food.some((f) =>
            FOOD[f]
          )
          ? s.food.filter((f) => FOOD[f])
          : [...new Set(put(s.from || s.to))].filter((f) => !["water", "salt"].includes(f))).slice(0, 2);
        if (s.do === "layer") {
          s.food.forEach((g) => {
            if (GEAR[g]) {
              put(s.to).push("cheese");
              has[g] = [];
            }
          });
        }
        if (s.do === "drain") has[s.to] = put(s.to).filter((k) => !wet[k]);
        if (s.do === "roll") {
          s.stuff = [...put(s.from)];
          s.dough = s.stuff.includes("flour") || !s.stuff.length;
          if (s.with) {
            has[s.with] = []; /* the filling is spread, so its bowl is empty */
            s.uses = s.with;
          }
        }
        if (s.from && s.from !== s.to) {
          put(s.to).push(...put(s.from).filter((k) => !s.keep || !wet[k]));
          has[s.from] = s.keep ? put(s.from).filter((k) => wet[k] && k !== "water") : [];
        }
        if (s.to && !["mix", "wait", "bake", "drain", "show"].includes(s.do)) {
          put(s.to).push(
            ...s.food.filter((f) => FOOD[f]),
          );
        }
        if (s.to) s.main = put(s.to).find((k) => !["butter", "olive_oil", "water", "salt"].includes(k));
      }
      first = {};
      last = {};
      steps.forEach((s, i) => {
        for (
          const g of new Set([
            s.to,
            s.from,
            s.uses,
            ...(s.do === "layer" ? s.food.filter((f) => GEAR[f]) : []),
          ])
        ) {
          if (g && g !== "plate") {
            first[g] ??= i;
            last[g] = i;
          }
        }
      });
    };
    const kit = [];
    // A thing is out when this step uses it, or when it holds something you will need. Empty and idle means put away.
    const alive = (g, i) =>
      uses(steps[i], g) ||
      (steps[i].holds.includes(g) &&
        (i < last[g] || steps[i].do === "serve" || (jobs[g] && jobs[g].left > 0) ? 2 : 1));

    /* ---- what stands in the kitchen ---- */
    const v = {}, inside = {}, sauce = {}, clock = {}, lays = {}, knob = {};
    const make = (g) => {
        sauce[g] = el(
          "span.sauce",
          {},
          Array.from({ length: 6 }, (_, i) => el("i", { style: { "--i": i } })),
        );
        Object.assign(sauce[g], { g: 0, k: 0, low: 0, sinks: 0, boil: 0 });
        inside[g] = el("div.inside");
        clock[g] = el("b.clock");
        lays[g] = el("div.lays");
        v[g] = el(
          `div.v.v-${KIND(g)}${g === KIND(g) ? "" : ".two"}.off`,
          {},
          GEAR[g].on && el("span.burner"),
          el("span.shape", {}, el("span.well", {}, lays[g], sauce[g])),
          g === "plate" && el("span.art.laid", { "aria-hidden": "true" }),
          inside[g],
          GEAR[g].on && KIND(g) !== "grill" && el("div.lid"),
          GEAR[g].on && el("div.steam", {}, el("i"), el("i"), el("i")),
          clock[g],
        );
        v[g].onclick = (e) => touch(g, e);
        if (/3$/.test(g)) v[g].classList.add("three");
        if (GEAR[g].on) knob[g] = el("span.knob");
        return v[g];
      },
      fetch = () => {
        derive();
        for (const g in first) {
          if (!v[g]) {
            kit.push(g);
            make(g);
            if (kk) {
              glass.before(v[g]);
              if (knob[g]) oven.before(knob[g]);
            }
          }
        }
      };
    make("plate");
    const fx = el("div.fx"),
      knife = el("div.knife", { "aria-hidden": "true" }),
      spoon = el("div.spoon", { "aria-hidden": "true" }, el("span")),
      pin = el("div.pin", { "aria-hidden": "true" }, el("span")),
      hob = el("div.hob"),
      deg = el("b.deg"),
      oven = el("div.oven", {}, el("i"), el("i"), deg),
      glass = el("div.glass"),
      scene = el("div.scene", { "aria-hidden": "true" }),
      due = el("b.due");
    knife.innerHTML = SVG;
    const board = el("button.chopping.off", { "aria-label": "Hacka" }),
      text = el("h3", { "aria-live": "polite" }),
      sub = el("p.how"),
      step0 = el("b.step"),
      jobsRow = el("div.jobs", { "aria-live": "polite" }),
      scale = el("div.scale");
    const told = el("div.told"),
      quit = el("button.quit", { "aria-label": "Tillbaka till bordet" }, "Bordet"),
      whole = el("button.whole", { "aria-expanded": "false" }, "Hela planen"),
      tore = el("button.face-tore", { "aria-label": "Fråga Tore", onclick: () => T.stove.ask() }),
      prev = el("button", {}, "Förra"),
      main = el("button.main");
    let kk = null;
    fetch();
    const list = el("div.all"), dial = T.dial && T.dial(plan);
    const fill = () => {
      list.replaceChildren(
        el("h3", {}, several ? `Middag ${T.clock(plan.eat)}` : d.name),
        dial && el("div.face", {}, dial.node),
        ...steps.map((s, i) =>
          s.do !== "serve" && el(
            s.do === "rest" ? "button.free" : "button",
            {
              "data-i": i,
              onclick: () => {
                peek(false);
                jump(i);
              },
            },
            el("span", {}, (s.pics || []).map((f) => food(f))),
            el("b", {}, s.text),
            el(
              "i",
              {},
              el("em", {}, T.clock(s.at)),
              several && s.dish && el("u", { style: { background: T.colors[s.line] } }),
              [
                several && s.dish ? T.short(dishes[s.dish]) : partOf(s),
                s.how,
                s.min >= 1 && `${Math.round(s.min)} min`,
              ].filter(Boolean).join(", "),
            ),
          )
        ).filter(Boolean),
        el("div.enough", {}, el("button.stop", { onclick: () => leave(false, true) }, "Sluta laga")),
      );
    };
    kk = el(
      "div.kk",
      { role: "group", "aria-label": `Laga ${d.name}` },
      el("div.floor"),
      hob,
      Object.values(knob),
      oven,
      board,
      Object.values(v),
      scene,
      glass,
      spoon,
      fx,
      pin,
      knife,
      scale,
      due,
      told,
      list,
      el("div.btns", {}, prev, main),
    );
    // The same Tore as at the counter, looking out of a button.
    tore.append(root.getRootNode().querySelector(".tore svg").cloneNode(true));
    kk.style.setProperty("--froth", `url("${T.pic(FROTH)}")`);
    told.append(...[el("div.top", {}, quit, whole, tore), text, el("div.under", {}, step0, jobsRow, sub)]);
    root.append(kk);
    at(knife, { x: 130, y: 40, r: 14 });

    for (const g of kit) if (knob[g] && !knob[g].isConnected) oven.before(knob[g]);
    fill();
    let now = -1,
      held = [],
      busy = false,
      turn = 0,
      toss = 0,
      gone = false,
      doing = steps[0],
      star = null,
      rail = null,
      note = null,
      frying = false;
    const jobs = {}, count = {}, pos = {}, off = {}, rise = {};
    const unit = () => parseFloat(getComputedStyle(kk).getPropertyValue("--u")) || 4,
      half = () => kk.offsetHeight / 2 / unit() || 102,
      notch = () => parseFloat(getComputedStyle(kk).paddingTop) / unit() || 0,
      // far enough to the side to be out of sight, on a wide screen too
      aside = () => Math.max(130, root.offsetWidth / 2 / unit() + 30);
    // On a broad screen the whole plan lies beside the stove, open where you are.
    const follow = () => {
      const b = root.classList.contains("broad") && list.querySelector(".now");
      if (!b) return;
      // The dish's name stays in sight until the first steps are behind you.
      const top = b.offsetTop - list.clientHeight * .3;
      list.scrollTo({ top: top < list.clientHeight * .2 ? 0 : top, behavior: still() ? "auto" : "smooth" });
    };
    const setText = (s) => {
      text.textContent = s.text;
      const n = s.text.length;
      // By how much there is to say, and then until its longest word has room.
      const sizes = ["", "s", "xs", "xxs"];
      let size = n > 84 ? 3 : n > 39 ? 2 : n > 28 ? 1 : 0;
      text.className = sizes[size];
      while (size < 3 && text.scrollWidth > text.clientWidth) text.className = sizes[++size];
    };
    const put = (n, p) => {
      n.style.setProperty("--x", p.x);
      n.style.setProperty("--y", p.y);
      n.style.setProperty("--z", p.s ?? 1);
    };

    /* ---- setting the stage: who is needed, and where there is room ---- */
    const fit = (list, y, h, lead) => {
      const out = {},
        one = (g, x, yy, w, hh, max) => {
          const [a, b] = SIZE[g === "hand" ? lead.size : KIND(g)];
          out[g] = { x, y: yy, s: Math.min(w / a, hh / b, max) };
        };
      if (list.length === 1) one(list[0], 0, y, 90, h * .95, 1.6);
      else if (star && list.length === 2 && list.includes(star.g)) {
        one(star.g, -14, y, 60, h * .95, 1.5);
        one(list.find((g) => g !== star.g), 31, y, 31, h * .95, 1);
      } else if (list.length === 2 && h > 100) {
        one(list[0], -14, y - h * .24, 62, h * .47, 1.35);
        one(list[1], 15, y + h * .25, 60, h * .47, 1.45);
      } else if (list.length === 2) {
        const wide = list[0] === "hand" && lead.size === "board";
        one(list[0], wide ? -20 : -24, y, wide ? 55 : 46, h * .95, 1.25);
        one(list[1], wide ? 29 : 24, y, wide ? 37 : 46, h * .95, 1.25);
      } else if (list.length) {
        const a = list.includes(lead.g) ? lead.g : list[0], rest = list.filter((g) => g !== a).slice(0, 3);
        one(a, -20, y, 55, h * .95, 1.3);
        rest.forEach((g, j) =>
          one(g, 29, y + (j - (rest.length - 1) / 2) * h / rest.length, 36, h * .92 / rest.length, 1.1)
        );
      }
      return out;
    };
    const baking = (g) => jobs[g] && jobs[g].oven && !jobs[g].out;
    const stage = (i, roof = -99) => {
      const s = steps[i]; // At most four things at once: what this step uses, then what comes back soonest. The rest wait out of sight.
      const soon = (g) => uses(s, g) ? -1 : steps.findIndex((t, j) => j > i && uses(t, g)) + 1 || 999,
        live = kit.filter((g) => alive(g, i)).sort((a, b) => soon(a) - soon(b)).filter((g, n) =>
          soon(g) < 0 || n < (s.do === "serve" ? 12 : 4)
        );
      for (const g of live) if (baking(g) && i > jobs[g].i && uses(s, g)) jobs[g].out = true;
      const resting = s.do === "rest",
        inOven = s.do === "bake"
          ? s.to
          : resting || s.heats === "oven"
          ? kit.filter(baking).sort((a, b) => jobs[a].left - jobs[b].left)[0] || null
          : null,
        lit = inOven || s.heats === "oven",
        seen = live.filter((g) => g !== inOven && !baking(g)),
        stove = seen.filter((g) => GEAR[g].on && !(star && inOven)),
        bench = seen.filter((g) => !GEAR[g].on && (!star || (uses(s, g) && !frying)));
      const hand = (resting && !(inOven && stove.length)) || s.do === "roll" ||
          (["chop", "drop", "pour", "show"].includes(s.do) && s.food.length),
        lead = {
          size: resting
            ? "scene"
            : ["chop", "roll"].includes(s.do)
            ? "board"
            : s.food.length > 1 || many[s.food[0]]
            ? "crowd"
            : "food",
          g: hand ? "hand" : s.to,
        };
      let up = stove,
        down = [
          ...(hand ? ["hand"] : []),
          ...(stove.length ? bench : []),
          ...(s.to === "plate" ? ["plate"] : []),
        ];
      if (!stove.length) up = bench;
      if (lit) {
        up = resting && hand ? ["hand"] : stove.length || resting ? stove : bench;
        down = ["oven"];
      }
      const low = star ? half() - 71 : 0,
        alone = !up.length || !down.length,
        T0 = star ? [(low - 57) / 2, low + 57] : alone ? [9, 126] : stove.length ? [-28, 59] : [-21, 54],
        B0 = alone ? [9, 126] : [43, 64],
        top = Math.max(T0[0] - T0[1] / 2, roof),
        end = T0[0] + T0[1] / 2;
      T0[0] = (top + end) / 2;
      T0[1] = end - top;
      if (alone) B0.splice(0, 2, ...T0);
      for (const k in pos) delete pos[k];
      const lift = stove.length ? 5 : 0;
      Object.assign(pos, fit(up, T0[0] - lift, T0[1] - lift * 2, { ...lead, g: s.to }));
      if (lit) {
        const [y, h] = [B0[0], Math.min(B0[1], 92)], [a, b] = SIZE[inOven ? KIND(inOven) : "dish"];
        for (const n of [oven, glass]) {
          n.style.setProperty("--y", y);
          n.style.setProperty("--h", h);
        }
        deg.textContent = s.heats === "oven" && s.temp ? `${s.temp}°` : "";
        if (inOven) pos[inOven] = { x: 0, y: y + h * .08, s: Math.min(68 / a, h * .52 / b, 1.4) };
      } else Object.assign(pos, fit(down, ...B0, lead));
      kk.classList.toggle("bake", !!lit);
      kk.classList.toggle("resting", resting);
      if (resting && pos.hand) {
        if (scene.dataset.is !== s.rest) {
          scene.dataset.is = s.rest;
          scene.innerHTML = SCENE[s.rest] || SCENE.sitt;
        }
        put(scene, pos.hand);
      }
      scene.classList.toggle("on", !!(resting && pos.hand));
      kk.classList.toggle("scaled", !!star);
      kk.classList.toggle("stove", stove.length > 0);
      hob.style.setProperty("--y", T0[0]);
      hob.style.setProperty("--h", T0[1] + 3);
      // The plate that waits, with when it's done: in the corner, or on a desk below the card with the step.
      if (!pos.plate) {
        pos.plate = root.classList.contains("desk")
          ? { x: -(47 + kk.offsetWidth / 2 / unit()) / 2, y: half() - 57, s: .95 }
          : { x: 37, y: -half() + 13.5 + notch(), s: .6 };
      }
      kk.classList.toggle("plating", s.to === "plate");
      for (const g of [...kit, "plate"]) {
        const n = v[g], here = pos[g];
        if (here) {
          if (n.classList.contains("off") && g !== "plate") {
            n.style.transition = "none";
            put(n, { x: GEAR[g].on ? -aside() : aside(), y: here.y, s: here.s });
            void n.offsetWidth;
            n.style.transition = "";
          }
          n.classList.remove("off");
          put(n, here);
        } else if (!n.classList.contains("off")) {
          put(n, {
            x: baking(g) ? 0 : GEAR[g].on ? -aside() : aside(),
            y: baking(g) ? 150 : +n.style.getPropertyValue("--y"),
            s: +n.style.getPropertyValue("--z"),
          });
          n.classList.add("off");
        }
        n.classList.toggle("hot", !!GEAR[g].on && !!here && s.do !== "serve" && !(baking(g) || inOven === g));
        n.classList.toggle("inoven", baking(g) || inOven === g);
        if (knob[g]) {
          knob[g].style.setProperty("--x", here && inOven !== g ? here.x : -aside());
          knob[g].style.setProperty("--y", T0[0] + T0[1] / 2 - 2.6);
          knob[g].classList.toggle("on", n.classList.contains("hot"));
        }
      }
      const b = pos.hand && s.do === "chop", c = pos.hand && (b || s.do === "roll");
      board.classList.toggle("off", !c);
      if (c) put(board, pos.hand);
      if (pos.hand) put(pin, pos.hand);
      pin.classList.toggle("on", s.do === "roll" && s.dough && !s.uses && !/skär|bitar/i.test(s.text));
      fly(
        knife,
        b
          ? { x: pos.hand.x + 27 * pos.hand.s, y: pos.hand.y + 2, r: 14, s: pos.hand.s }
          : { x: 130, y: 45, r: 30 },
        { ms: 420 },
      );
      return pos;
    };

    /* ---- small physics ---- */
    const bump = (g) => {
      if (!still()) {
        v[g].animate([{ transform: "translate(-50%,-50%) scale(1)" }, {
          transform: "translate(-50%,-50%) scale(1.05,.96)",
        }, { transform: "translate(-50%,-50%) scale(1)" }], { duration: 240 });
      }
    };
    // Its clock has rung.
    const rattle = (g) => {
      if (still()) return;
      const by = (deg) => ({ transform: `translate(-50%,-50%) rotate(${deg}deg)` });
      v[g].animate([by(0), by(-2.2), by(2.2), by(-2.2), by(2.2), by(0), by(0), by(0)], {
        duration: 620,
        iterations: 4,
      });
    };
    const splash = (g) => {
      const V = pos[g];
      if (still() || !V || !v[g].classList.contains("hot")) return;
      for (let i = 0; i < 7; i++) {
        const s = el("span.spark"), a = i * .9 + Math.random();
        fx.append(at(s, { x: V.x, y: V.y, s: V.s }));
        fly(s, { x: V.x + Math.cos(a) * 21 * V.s, y: V.y + Math.sin(a) * 18 * V.s, s: .1 }, { h: 7, ms: 420 })
          .then(() => s.remove());
      }
    };
    // From here on a thing belongs to the gear: it turns when you stir and comes along when the gear moves.
    const own = (n, g, p, quick) => {
      inside[g].append(n);
      at(n, p);
      if (n.h !== undefined) {
        if (!GEAR[g].on) return;
        if (n.what === "butter-knob") {
          n.classList.add("melts");
          pool(g, wetIn(g) ? T.mix(sauce[g].c, FAT[0], .15) : FAT[0], .62);
        } else if (DRINKS.includes(n.k) && sauce[g].c === WATER && !sauce[g].deep) {
          Object.assign(sauce[g], { deep: "#f6f1e3", k: 0 });
        }
        // Meat draws itself together when it touches a hot pan.
        if (!quick && T.scaleOf(n.what)?.kind === "meat" && v[g].classList.contains("hot")) {
          n.classList.add("seize");
        }
        return aim(n, g);
      }
      if (n.piece) return;
      if (v[g].classList.contains("hot") && ["pan", "grill"].includes(KIND(g))) {
        requestAnimationFrame(() => requestAnimationFrame(() => n.classList.add("brown")));
      }
    };
    const land = async (n, g, [x, y], s, r, quick, o = {}) => {
      if (quick) return own(n, g, { x, y, s, r }, true);
      const V = pos[g];
      await fly(n, { x: V.x + x * V.s, y: V.y + y * V.s, s: s * V.s, r }, o);
      if (!gone) own(n, g, { x, y, s, r });
    };
    const free = (g, n) => {
      const V = pos[g];
      fx.append(n);
      at(n, { x: V.x + n.p.x * V.s, y: V.y + n.p.y * V.s, s: n.p.s * V.s });
      return n;
    };
    const pool = (g, color, grow) => {
      if (KIND(g) === "grill") return; /* it runs through the grate */
      const s = sauce[g];
      if (s.c !== color) {
        s.k = 0;
        s.deep = color === WATER
          ? null
          : color === FAT[0]
          ? (/bryn/i.test(doing.text) ? "#a8662a" : "#f0b53c")
          // Cream goes golden, not pink.
          : color === wet.cream
          ? "#edcd90"
          : T.mix(color, "#8a3f12", .3);
      }
      s.c = color;
      s.g = Math.min(1, s.g + grow);
      s.tepid = /fingervarm|ljum/i.test(`${doing.text} ${doing.how}`);
      // More in the pan: the surface comes up again, and what is cold takes it off the boil.
      if (grow > .1) {
        Object.assign(s, { low: 0, due: false, boil: /kokande/i.test(doing.text) ? 1 : s.boil * .3 });
      }
      s.style.opacity = 1;
      surface(g);
    };
    const drain = (g) => {
      Object.assign(sauce[g], { g: 0, c: null, low: 0, due: false, boil: 0 });
      surface(g);
    };

    /* ---- heat (heat.js): every piece of food knows how done it is, and the clock moves it along ---- */
    const FAT = ["#ffd968", "#e9d25c"],
      wetIn = (g) => !!sauce[g].c && !FAT.includes(sauce[g].c),
      core = {},
      done = {},
      ovened = (g) => baking(g) || (steps[now] && steps[now].do === "bake" && steps[now].to === g);
    const bitsIn = (g) => [...inside[g].children].filter((n) => n.piece && T.scaleOf(n.what)),
      // Everything heat does something to, also what isn't a picture: grains and eggs.
      warmIn = (g) => [...inside[g].children].filter((n) => n.h !== undefined),
      full = (n) => n.under === undefined ? n.h : (n.h + n.under) / 2;
    const aim = (n, g, oven) => {
      const S = T.scaleOf(n.what);
      n.goal = S ? Math.max(n.h, T.goalOf(n.what, `${doing.text} ${doing.how}`, { wet: wetIn(g), oven })) : 1;
      n.rate = n.goal / (soon(n) || 4 * ({ onion: 3, shrimp: 3, bacon: 4, egg: 3 }[S ? S.kind : n.k] || 5));
      // Leaves give in one after the other.
      if (S && S.kind === "leaf") n.late = [...inside[g].children].indexOf(n) % 9 * .6;
    };
    // Sauce keeps food at a boil: what isn't brown by then never will be.
    const limit = (n, g) =>
      n.goal === undefined
        ? n.h
        : n.k in DRY && !wetIn(g)
        ? Math.max(n.h, DRY[n.k])
        : wetIn(g) && !n.oven
        ? Math.max(n.h, Math.min(n.goal, 1))
        : n.goal;
    const heat1 = (n, h) => {
      T.setHeat(n, h);
      if (h >= 1 && MELTS.includes(n.k)) n.remove();
    };
    const crust = (g, h) => {
      done[g] = h;
      v[g].style.setProperty("--bk", Math.min(1.4, h / 2).toFixed(3));
    };
    const inOven = (g) => {
      for (const n of warmIn(g)) {
        n.oven = true;
        aim(n, g, true);
      }
      crust(g, done[g] || 0);
    };
    // The food is ready when the clock is.
    const pace = (g) => {
      const j = jobs[g];
      if (!j) return;
      const beats = Math.max(1, j.left / 15);
      for (const n of warmIn(g)) {
        if (!soon(n)) n.rate = Math.max(.0001, (limit(n, g) - (n.under === undefined ? n.h : 0)) / beats);
      }
      if (core[g]) core[g].rate = (core[g].goal - core[g].t) / beats;
      j.bk = (2 - (done[g] || 0)) / beats;
    };
    // Food waits for the clock that is still to come: in a pot nothing is done before it has boiled, and what lies in a
    // pan is fried when it says so.
    const waits = (g, i) => {
      const timed = (t) => t.do === "wait" || (["mix", "flip"].includes(t.do) && t.min > 1),
        ahead = steps.slice(i);
      if (wetIn(g)) return !sauce[g].due && ahead.some((t) => t.to === g && timed(t));
      const next = ahead.find((t) => uses(t, g));
      return !!next && next !== steps[i] && timed(next);
    };
    // hold: only what doesn't wait for a clock.
    const settle = (g, oven, hold) => {
      for (const n of warmIn(g)) {
        if (n.goal === undefined || (!GEAR[g].on && !oven && !n.oven) || (hold && !soon(n))) continue;
        const to = limit(n, g);
        delete n.under;
        heat1(n, Math.max(n.h, to));
      }
      if (hold) return surface(g);
      if (core[g]) core[g].t = Math.max(core[g].t, core[g].goal);
      if (oven) crust(g, Math.max(done[g] || 0, 2));
      const s = sauce[g];
      if (GEAR[g].on && s.c) {
        if (s.due) s.low = s.boil = 1;
        if (s.due || s.c !== WATER) s.k = 1;
      }
      surface(g);
    };

    /* ---- what heat does to a liquid: still water, small bubbles at the edge, a rolling boil; a sauce sinks and leaves a ring ---- */
    const lidded = (g) => {
      const j = jobs[g], s = j && steps[j.i];
      return !!s && j.left > 0 && !baking(g) && LID.test(`${s.text} ${s.how}`);
    };
    // A clock starts over it. When it rings, this much has boiled away; nothing does under a lid.
    const simmers = (g, s) => {
      const q = sauce[g], says = `${s.text} ${s.how}`;
      if (!wetIn(g)) return;
      q.due = true;
      q.sinks = q.c === WATER || LID.test(says)
        ? 0
        : /reduc|koka? ihop|koka? in\b|tjock/i.test(says)
        ? .24
        : .13;
    };
    const liquid = (g, k) => {
      const s = sauce[g], j = jobs[g], run = !!j && j.left > 0, beats = run ? Math.max(1, j.left / 15) : 50;
      if (!s.c) return;
      const water = s.c === WATER, part = Math.min(1, k / beats);
      // Cold water waits for its clock before it boils in earnest, and what is to be lukewarm never does.
      const most = s.tepid ? .1 : water && !run ? .6 : 1;
      if (wetIn(g)) s.boil = Math.max(s.boil, Math.min(most, s.boil + k * (water ? .12 : .3)));
      if (run) s.low += (1 - s.low) * part;
      if (s.c === FAT[0]) { if (!knobs(g).length) s.k = Math.min(1, s.k + .09 * k); }
      else if (s.deep) s.k = Math.min(1, s.k + (run ? (1 - s.k) * part : .02 * k));
    };
    const knobs = (g) => warmIn(g).filter((n) => n.what === "butter-knob"),
      mean = (l) => l.reduce((a, n) => a + Math.min(1, n.h), 0) / l.length;
    // The one place that says how a liquid looks.
    const surface = (g) => {
      const s = sauce[g],
        V = v[g],
        fat = knobs(g),
        wetNow = wetIn(g),
        // Rice has drunk the water when its clock rings.
        boil = !wetNow ? 0 : s.c === WATER && s.deep ? s.boil * Math.min(1, 3 - 3 * s.k) : s.boil,
        shrooms = wetNow ? [] : warmIn(g).filter((n) => n.what === "mushroom"),
        m = shrooms.length && shrooms.reduce((a, n) => a + n.h, 0) / shrooms.length,
        say = (k, x) => V.style.setProperty(k, x.toFixed(3));
      if (s.c) s.style.background = s.deep ? T.mix(s.c, s.deep, s.k) : s.c;
      // Butter runs out from the knob while there is one.
      s.style.scale = s.g * (fat.length && !wetNow ? .3 + .7 * mean(fat) : 1) * (1 - s.sinks * s.low);
      s.classList.toggle("wet", wetNow);
      s.classList.toggle("edge", boil > .2 && boil < .75);
      s.classList.toggle("roll", boil >= .75 && s.c === WATER);
      s.classList.toggle("simmer", boil >= .75 && s.c !== WATER);
      V.classList.toggle("lively", boil >= .75);
      say("--steam", wetNow ? boil : 1);
      say("--ring", s.c && s.sinks ? Math.min(1, s.low * 1.6) : 0);
      say("--full", s.g);
      V.style.setProperty("--tide", s.c && s.deep ? T.mix(s.c, s.deep, 1) : "#0000");
      // Butter foams when its water boils off, and is quiet again when that is done.
      say("--foam", s.c === FAT[0] ? 4 * s.k * (1 - s.k) : 0);
      // Mushrooms let go of their water, and brown when it has boiled away.
      say("--juice", GEAR[g].on ? Math.max(0, m < .7 ? m / .7 : 1 - (m - .7) / .5) : 0);
    };
    // Where everything in it stands by its clock, after a jump or when the page has been away.
    const stand = (g) => {
      const j = jobs[g], s = sauce[g], f = 1 - j.left / j.all, beats = (j.all - j.left) / 15;
      for (const n of warmIn(g)) {
        const to = limit(n, g), wait = n.late || 0, own = soon(n);
        n.late = Math.max(0, wait - beats);
        const h = to * (own ? Math.min(1, Math.max(0, beats - wait) / own) : f);
        if (n.under === undefined) heat1(n, Math.max(n.h, h));
        else {
          n.under = Math.max(n.under, Math.min(to, h * 2));
          T.setHeat(n, Math.max(n.h, Math.min(.7, h)));
        }
      }
      if (core[g]) core[g].t = Math.max(core[g].t, 18 + (core[g].goal - 18) * f);
      if (j.oven) crust(g, 2 * f);
      Object.assign(s, { k: Math.max(s.k, f), low: f, boil: Math.max(s.boil, Math.min(1, beats * .12)) });
      surface(g);
      pace(g);
    };
    const warmUp = (k = 1) => {
      for (const g of kit) {
        const oven = ovened(g);
        if (!oven && !v[g].classList.contains("hot")) continue;
        const j = jobs[g], run = !waits(g, now) && (!j || j.left > 0 || j.i !== now);
        for (const n of warmIn(g)) {
          const to = limit(n, g);
          if (!(run || soon(n)) || n.goal === undefined) continue;
          if (n.late > 0) {
            n.late -= k;
            if (n.late > 0) continue;
          }
          if (n.under === undefined) { if (n.h < to) heat1(n, Math.min(to, n.h + n.rate * k)); }
          else {
            n.under = Math.max(n.under, Math.min(to, n.under + n.rate * 2 * k));
            T.setHeat(n, Math.max(n.h, Math.min(to, .7, n.h + n.rate * .5 * k)));
          }
        }
        if (core[g] && core[g].t < core[g].goal && j && j.left > 0) {
          core[g].t = Math.min(core[g].goal, core[g].t + core[g].rate * k);
        }
        if (oven && j && j.left > 0) crust(g, Math.min(2, (done[g] || 0) + j.bk * k));
        liquid(g, k);
        surface(g);
      }
      if (rail) rail.face();
    };
    // Turning: the side that was down comes up, browner than the one you were looking at.
    const flipNow = () => {
      if (!star) return;
      star.turned = true;
      const all = bitsIn(star.g).filter((n) => n.under !== undefined);
      all.forEach((n, j) => {
        const swap = () => {
          if (!n.isConnected || n.under === undefined) return;
          const a = n.h;
          n.classList.add("snap");
          T.setHeat(n, n.under);
          n.under = a;
          void n.offsetWidth;
          requestAnimationFrame(() => n.classList.remove("snap"));
        };
        if (still()) return swap();
        const p = n.p, f = [];
        for (let t = 0; t <= 12; t++) {
          const u = 4 * (t / 12) * (1 - t / 12);
          f.push({
            transform: tf(n, { ...p, y: p.y - (all.length > 1 ? 14 : 19) * u, s: p.s * (1 + .22 * u) }) +
              ` scaleY(${Math.max(.05, Math.abs(Math.cos(t / 12 * Math.PI))).toFixed(3)})`,
          });
        }
        n.animate(f, { duration: 620, delay: j * 50, fill: "backwards" });
        setTimeout(swap, 310 + j * 50);
      });
      const g = star.g;
      setTimeout(() => {
        if (!gone) {
          bump(g);
          splash(g);
        }
      }, still() ? 0 : 640);
      faces();
    };

    /* ---- two things that answer when you touch them ---- */
    // A finger in the dough: the more it has risen, the slower it comes back. That is how you know it is done.
    const poke = (n, e, risen = 0) => {
      const b = n.getBoundingClientRect(), slow = 420 + 1500 * risen;
      // A ball fills more of its box the more it has risen, and the dent keeps to the dough.
      const dx = e.clientX - b.x - b.width / 2, dy = e.clientY - b.y - b.height / 2;
      const most = n.matches(".ball") ? b.height * ((.62 + .38 * risen) / 2 - .14) : Infinity;
      const kept = Math.min(1, most / (Math.hypot(dx, dy) || 1));
      n.querySelector(".dent")?.remove();
      const d = el("i.dent", {
        style: {
          left: `${50 + dx * kept / b.width * 100}%`,
          top: `${50 + dy * kept / b.height * 100}%`,
        },
      });
      n.append(d);
      navigator.vibrate?.(8);
      d.animate([{ scale: .3, opacity: 0 }, { scale: 1, opacity: 1, offset: 90 / slow }, {
        scale: .5,
        opacity: 0,
      }], {
        duration: slow,
        easing: "ease-out",
      }).finished.catch(() => {}).then(() => d.remove());
    };
    // Iron, steel and china, each with its own note: a thin pot rings high, a full one is duller.
    const NOTE = {
      pan: [196, .35],
      pot: [330, .9],
      saucepan: [523, 1.1],
      grill: [165, .3],
      bowl: [784, .7],
      dish: [440, .4],
      plate: [988, .6],
    };
    const knock = (g) => {
      const [f, len] = NOTE[KIND(g)], full = sauce[g].g ? .55 : 1;
      if (!still()) {
        v[g].animate([0, 1.6, -1.2, .7, -.3, 0].map((r) => ({ rotate: `${r}deg` })), {
          duration: 420,
          easing: "ease-out",
        });
      }
      try {
        const a = T.bell ||= new AudioContext(), at0 = a.currentTime + .01;
        a.resume();
        for (const [k, loud] of [[1, .12], [2.7, .05], [5.1, .02]]) {
          const o = a.createOscillator(), vol = a.createGain();
          o.frequency.value = f * k * (.85 + .15 * full);
          vol.gain.setValueAtTime(loud, at0);
          vol.gain.exponentialRampToValueAtTime(.0001, at0 + len * full / Math.sqrt(k));
          o.connect(vol).connect(a.destination);
          o.start(at0);
          o.stop(at0 + len + .05);
        }
      } catch {}
    };
    const touch = (g, e) => {
      const dough = e.target.closest(".ball");
      dough ? poke(dough, e, rise[g]) : knock(g);
    };

    /* ---- the one to watch in this step, and the rail that shows how it should look by now ---- */
    const pick = (s, landed) => {
      star = rail = null;
      const g = s.to;
      if (!g || !GEAR[g] || s.bg) return void scale.replaceChildren();
      let q = null;
      if (s.do === "flip") {
        const W = T.whole(s.food[0], `${s.text} ${nameNow()}`);
        if (W && T.scaleOf(W.part)) {
          q = {
            part: W.part,
            C: W.n === 1 ? T.coreOf(W.part) : null,
            once: W.n < 4 || /en gång|per sida/i.test(`${s.text} ${s.how}`),
          };
        }
      } else if (s.do === "bake" && KIND(g) === "dish") {
        const b = bitsIn(g),
          fish = b.find((n) => T.coreOf(n.what)),
          dough = b.find((n) => T.scaleOf(n.what).kind === "dough");
        q = fish ? { part: fish.what, C: T.coreOf(fish.what) } : dough ? { part: dough.what, goal: 2 } : {
          part: sauce[g].c === "#ffe6a0" || inside[g].querySelector(".yolk") ? "pancake" : "mozzarella-melt",
          crust: true,
          goal: 2,
        };
      } else if ((["mix", "wait"].includes(s.do) || landed) && GEAR[g].on) {
        const b = bitsIn(g).filter((n) =>
          !["leaf", "nut", "butter", "cheese"].includes(T.scaleOf(n.what).kind) && limit(n, g) - full(n) > .2
        ).sort((x, y) =>
          limit(y, g) - full(y) - limit(x, g) + full(x)
        )[0];
        if (b) q = { part: b.what, wet: wetIn(g) };
      }
      if (!q || !T.parts[q.part]) return void scale.replaceChildren();
      star = { g, ...q };
      const mine = () => bitsIn(g).filter((n) => n.what === star.part);
      let was = null;
      if (q.C) {
        core[g] = { t: 18, goal: T.likes[q.part] || q.C.likely, rate: .5 };
        star.get = () => core[g] ? core[g].t : 18;
        star.set = (t) => {
          core[g].t = t;
        };
        star.goal = () => core[g] ? core[g].goal : 56;
      } else if (q.crust) {
        star.get = () => done[g] || 0;
        star.set = (h) => crust(g, h);
        star.goal = () => 2;
      } else {
        star.get = () => {
          const m = mine();
          return m.length ? m.reduce((a, n) => a + full(n), 0) / m.length : 0;
        };
        star.set = (h) =>
          mine().forEach((n) => {
            if (n.under !== undefined) n.under = h;
            T.setHeat(n, h);
          });
        star.goal = () => {
          const m = mine()[0];
          return m
            ? limit(m, g)
            : T.goalOf(q.part, `${s.text} ${s.how}`, { wet: q.wet, oven: s.do === "bake" });
        };
      }
      const at0 = star,
        tell = (text, more) => {
          note = { i: now, text, more };
          faces();
          measure();
        };
      // You say how yours looks. Tore moves the clock, and remembers how strong your stove is.
      const heard = (said) => {
        if (star !== at0) return;
        const C = q.C,
          j = jobs[g] && jobs[g].i === now ? jobs[g] : null,
          G = star.goal(),
          lo = C ? 18 : 0,
          p0 = (was - lo) / (G - lo),
          p1 = (star.get() - lo) / (G - lo),
          hob = s.do === "bake" ? "ugn" : "platta";
        was = null;
        if (p1 > (C ? 1.12 : 1.2)) {
          if (j) j.left = 0;
          hush();
          return tell(
            said ||
              (C
                ? "Lite över. Ta av den och låt den vila"
                : hob === "ugn"
                ? "För mörkt. Ta ut den nu"
                : "För mörkt. Dra av pannan och sänk värmen"),
          );
        }
        if (p1 > .94) {
          if (j) j.left = 0;
          hush();
          return tell(said || (hob === "ugn" ? "Klart. Ta ut den nu" : "Klart. Ta av det nu"));
        }
        if (j) {
          const past = j.all - j.left;
          if (p0 > .1 && hob !== "ugn") {
            T.hob = Math.min(1.7, Math.max(.6, T.hob * Math.min(1.8, Math.max(.55, p1 / p0)) ** .5));
          }
          learn();
          const speed = Math.max(past > 20 ? p1 / past : 0, .5 / j.all);
          j.left = Math.max(30, Math.min(j.all * 1.5, (1 - p1) / speed));
          j.all = past + j.left;
          pace(g);
        }
        tell(
          said ||
            (p1 > p0 + .1
              ? `Din ${hob} är het. Sänk den lite`
              : p1 < p0 - .1
              ? `Din ${hob} är svagare än min`
              : "Precis som det ska"),
          !!j,
        );
      };
      rail = T.rail({
        part: q.part,
        core: q.C,
        wet: q.wet,
        goal: star.goal,
        get: star.get,
        set: (x) => {
          was ??= star.get();
          star.set(x);
        },
        done: () => heard(),
        like: (t) => {
          T.likes[q.part] = t;
          learn();
          const c = core[g], j = jobs[g];
          if (!c) return;
          const k = (t - 18) / (c.goal - 18);
          c.goal = t;
          if (j && j.i === now) {
            const past = j.all - j.left;
            j.left = Math.max(c.t >= t ? 0 : 30, j.all * k - past);
            j.all = past + j.left;
            pace(g);
          }
          note = null;
          faces();
        },
      });
      scale.replaceChildren(rail);
    };
    // Browning something you just put in: the step stays until it has its colour.
    const fry = (i) => {
      const s = steps[i];
      pick(s, true);
      if (!star) return false;
      if (/en gång|per sida/i.test(`${s.text} ${s.how}`)) {
        star.once = true;
        bitsIn(s.to).forEach((n) => {
          n.under = n.h;
        });
        if (!s.min) {
          const m = `${s.how}`.match(/(\d+)(?:\s*[-–]\s*(\d+))? min\S* per sida/);
          if (m) s.min = 2 * +(m[2] || m[1]);
          else setTimeout(() => star && now === i && !star.turned && flipNow(), 2600);
        }
      }
      frying = true;
      ++turn;
      stage(i);
      measure();
      main.textContent = "Klart";
      if (s.min) start(s.to, s.min, i);
      return true;
    };

    /* ---- food in the hand ---- */
    const slices = (k, size, C) =>
      Array.from({ length: C * 2 }, (_, i) => {
        const c = i % C, r = Math.floor(i / C), n = food(k, "bit");
        n.c = c;
        n.r = r;
        n.C = C;
        n.size = size;
        n.style.width = `calc(var(--u) * ${size})`;
        n.style.clipPath = `inset(${r * 50}% ${100 - (c + 1) / C * 100}% ${50 - r * 50}% ${c / C * 100}%)`;
        n.style.transformOrigin = `${(c + .5) / C * 100}% ${(r + .5) * 50}%`;
        n.dx = ((c + .5) / C - .5) * size;
        n.dy = ((r + .5) / 2 - .5) * size;
        return n;
      });
    const solid = (list) => {
      const l = [...new Set(list)].filter((k) => !wet[k] && !dry[k] && k !== "butter").slice(0, 3);
      return l.length ? l : [...new Set(list)].slice(0, 1);
    };
    const piece = (id, words) => {
      const ready = /kokt|rökt|grillad|färdig/i.test(words), n = T.piece(id, 0, "span.bit.piece");
      return ready ? T.setHeat(n, 1) : n;
    };
    // The last cut: what was a carrot is now slices of carrot, lying where the knife left them.
    const dice = (list, words = steps[now].text) =>
      list.map((n, j) => {
        const id = T.cut(n.dataset.k, `${words} ${nameNow()}`, j);
        if (!id) return n;
        const q = piece(id, words), p = T.part(id);
        q.style.width = `calc(var(--u) * ${(p.size * (p.size < 25 ? .4 : .28)).toFixed(2)})`;
        q.item = n.item;
        if (n.isConnected) {
          const H = pos.hand;
          fx.append(
            at(q, {
              s: n.p.s,
              x: H.x + (n.p.x - H.x) * .8 + (j * 37 % 9 - 4) * .4 * H.s,
              y: H.y + (n.p.y - H.y) * .8 + (j * 53 % 11 - 5) * .8 * H.s,
              r: j * 67 % 180,
            }),
          );
          if (!still()) q.animate([{ opacity: 0 }, { opacity: 1 }], 140);
          n.classList.add("fade");
          setTimeout(() => n.remove(), 160);
        } else q.p = { x: 0, y: 0, s: 1, r: j * 67 % 180 };
        return q;
      });
    const cutUp = (foods) => {
      const m = foods.length;
      return foods.flatMap((k, j) =>
        slices(k, [F, 25, 19][m - 1], m === 1 ? 4 : 3).map((n) => {
          n.ox = (j - (m - 1) / 2) * [0, 25, 18.5][m - 1];
          n.item = j;
          return n;
        })
      );
    };
    const crowd = (foods, form) =>
      foods.flatMap((k, j) => {
        const W = form && T.whole(k, `${form} ${nameNow()}`),
          lump = foods.length > 1 && W && W.part === "mince-crumb",
          c = lump ? 9 : foods.length > 1 ? 1 : W ? W.n : many[k] || 1,
          w = lump
            ? 7
            : W
            ? (foods.length > 1 ? Math.max(W.w, 14) : W.w)
            : c > 1
            ? F * .52
            : foods.length > 1
            ? F * .72
            : F - 3;
        return Array.from({ length: c }, (_, i) => {
          const n = W ? piece(W.part, form) : food(k, "bit"),
            t = foods.length > 1 ? j - (foods.length - 1) / 2 : i - (c - 1) / 2;
          n.k = k;
          n.style.width = `calc(var(--u) * ${w})`;
          if (lump) {
            const a = i * 2.4, r = Math.sqrt(i) * 2.5;
            n.ox = (j - (foods.length - 1) / 2) * 19 + Math.cos(a) * r;
            n.oy = Math.sin(a) * r;
            n.tilt = i * 40;
            return n;
          }
          const two = c > 4, cols = Math.ceil(c / 2), step = Math.min(w + .5, 38 / cols);
          n.ox = foods.length > 1
            ? t * 19
            : two
            ? ((i >> 1) - (cols - 1) / 2 + (i % 2 ? .25 : -.25)) * step
            : t * Math.min(w + 1, 40 / c);
          n.oy = two ? (i % 2 ? 1 : -1) * w * .5 : c > 1 ? (i % 2 ? 3 : -3) : 0;
          n.tilt = c > 1 ? i * 40 % 60 - 30 : 0;
          return n;
        });
      });
    // Meat on sticks: three pieces each, side by side.
    const onSticks = (s) =>
      /spett|spjut/i.test(s.text) &&
      s.stuff.some((k) =>
        ["chicken", "turkey", "beef", "lamb", "pork", "shrimp", "salmon", "tofu"].includes(k)
      );
    const skewers = (s) => {
      const k = s.stuff.find((k) => T.cut(k, "") && !wet[k] && !dry[k]),
        id = ["chicken", "turkey"].includes(k) ? "grilled-chicken-chunk" : T.cut(k, "");
      return Array.from({ length: 12 }, (_, i) => {
        const n = piece(id, ""), c = i % 3, r = Math.floor(i / 3);
        n.k = k;
        n.style.width = "calc(var(--u) * 8.6)";
        n.row = [(c - 1) * 7.6, (r - 1.5) * 7.4];
        n.ox = n.row[0] * 1.15;
        n.oy = n.row[1] * 1.15;
        n.tilt = 0;
        if (!c) n.classList.add("stick");
        return n;
      });
    };
    // Where a slice rests on the board, given how far the knife has come.
    const rest = (n, cuts, split) => {
      const H = pos.hand, G = 2.3;
      return {
        x: H.x + H.s * (n.ox + n.dx + Math.min(n.c, cuts) * G - cuts * G / 2),
        y: H.y + H.s * (n.dy + (split ? (n.r - .5) * G * 1.5 : 0)),
        s: H.s,
        r: split ? (n.c * 37 + n.r * 53 + n.item * 29) % 16 - 8 : 0,
      };
    };

    const hit = async (x, flat) => {
      if (still()) return;
      const H = pos.hand, y = H.y + 2, S = 1.1 * H.s, k = (p) => ({ transform: tf(knife, p) });
      at(knife, { x: x + 1.2, y: y + 3, r: flat ? 90 : 9, s: S });
      knife.animate([k({ x: x + 5, y: y - 5, r: flat ? 78 : 22, s: S * 1.12 }), {
        ...k({ x: x + 1.2, y: y + 3, r: flat ? 90 : 2, s: S * .94 }),
        offset: .55,
      }, k({ x: x + 3, y: y + 1, r: flat ? 84 : 9, s: S })], {
        duration: 250,
        easing: "cubic-bezier(.5,0,.4,1)",
      });
      await T.wait(130);
      board.animate(
        [{ filter: "brightness(1)" }, { filter: "brightness(.94)" }, { filter: "brightness(1)" }],
        { duration: 130 },
      );
      await T.wait(95);
    };
    const sheathe = () =>
      pos.hand &&
      fly(knife, { x: pos.hand.x + 27 * pos.hand.s, y: pos.hand.y + 2, r: 14, s: pos.hand.s }, { ms: 320 });
    const chop = async (my) => {
      const H = pos.hand, items = [...new Set(held.map((n) => n.item))];
      for (const j of items) {
        // Pressed on meanwhile: what lay on the board is on its way.
        if (my !== turn) return;
        const mine = held.filter((n) => n.item === j), { C, size, ox } = mine[0];
        for (let c = 1; c < C; c++) {
          if (my !== turn) return;
          const go = hit(H.x + H.s * (ox + (c / C - .5) * size));
          await T.wait(120);
          if (my !== turn) return;
          mine.forEach((n) => fly(n, rest(n, c), { ms: 160 }));
          await go;
        }
      }
      if (my !== turn) return;
      const go = hit(H.x + 4, true);
      await T.wait(120);
      if (my !== turn) return;
      held.forEach((n) => fly(n, rest(n, n.C - 1, true), { ms: 170 }));
      await go;
      if (my !== turn) return;
      held = dice(held);
      sheathe();
    };

    /* ---- clocks: what simmers looks after itself and calls when it is done ---- */
    // The kitchen's own clock. Here a minute takes a second. What you do with your hands takes the minutes it should;
    // after that the clocks go on, slowly, while you read. If that makes you late, the plan moves.
    // away: seconds the page was gone, for the clock that starts again when you are back.
    let t = plan.start, spent = 0, oven0 = 0, rev = 0, away = 0;
    const heat = {}, rests = [], snap = {};
    const NAME = (g) => {
      const s = steps[jobs[g] ? jobs[g].i : first[g]] || steps[0], side = s.line > 0;
      return side ? T.short(dishes[s.dish]) : partOf(s) || T.cap(T.sv[s.main] || GEAR[g].name);
    };
    const left = () => {
      const s = steps[now], j = jobs[s.to];
      return s.do === "rest"
        ? Math.max(0, s.at + s.min - t)
        : j && j.i === now
        ? j.left / 60
        : Math.max(0, (s.hands || 0) - spent / 60);
    };
    // Skipping ahead is for looking at a dinner. At a real stove only the clock on the wall moves time.
    const ahead = (min) => {
      if (REAL || !(min > 0)) return;
      t += min;
      for (const g of kit) {
        const j = jobs[g];
        if (j && j.left > 0 && j.i !== now) {
          j.left = Math.max(0, j.left - min * 60);
          if (!j.left) j.rang = Date.now() + 4000;
        }
      }
      warmUp(min * 4);
      faces();
    };
    const face = () => {
      const D = plan.eat;
      v.plate.style.setProperty("--done", Math.min(1, Math.max(0, (t - plan.start) / (D - plan.start || 1))));
      const late = Math.round(D - plan.wish),
        say = `Klart ${T.clock(D)}${late > 1 ? `\n${late} min senare` : ""}`;
      if (due.textContent !== say) {
        due.textContent = say;
        if (due.dataset.on) {
          due.classList.remove("pop");
          void due.offsetWidth;
          due.classList.add("pop");
        }
        due.dataset.on = 1;
      }
      due.classList.toggle("late", late > 1);
      if (dial && kk.classList.contains("reading")) dial.show(plan, t);
    };
    // Ask for the rest of the plan again, with what is really on the clocks.
    const replan = () => {
      const s = steps[now];
      if (!s || s.do === "serve") return;
      const rem = s.do === "rest" ? 0 : left(),
        done = new Set(steps.slice(0, now + 1).flatMap((q) => q.tasks)),
        running = {};
      for (const g of kit) {
        const j = jobs[g];
        if (j && j.left > 0 && j.i !== now) {
          for (const k of steps[j.i].tasks) running[k] = t + j.left / 60;
        }
      }
      for (const k in heat) if (heat[k] > t) running[k] = heat[k];
      const mine = jobs[s.to];
      if (mine && mine.i === now && s.bg) running[s.task] = t + mine.left / 60;
      const old = plan,
        p = T.weave(ids, {
          // Someone in a hurry eats as soon as it's done, not at the time they first said.
          eat: hurry ? t : old.wish,
          now: t + (s.bg ? 0 : rem),
          done,
          running,
          gear: old.gear,
          rests,
          oven: oven0,
          order: old.order,
          tries: 60,
        });
      // A break that's skipped is gone, and no new one comes in its place.
      if (hurry && p.steps[0].do === "rest") p.steps.shift();
      const next = hurry ? now : now + 1;
      steps.splice(next, steps.length, ...p.steps);
      plan = {
        ...p,
        wish: hurry ? p.eat : old.wish,
        start: old.start,
        tasks: p.tasks.map((k) => k.at === null ? old.tasks.find((q) => q.id === k.id) : k),
      };
      for (const k in snap) if (+k >= next) delete snap[k];
      hurry = false;
      rev++;
      fetch();
      fill();
      list.querySelector(`[data-i="${now}"]`)?.classList.add("now");
      follow();
      face();
    };
    const start = (g, min, i, more = {}) => {
      if (star && star.g === g && !more.oven) min /= T.hob;
      const past = Math.max(0, Math.min(away, min * 60 - 20));
      away = 0;
      jobs[g] = { left: min * 60 - past, all: min * 60, i, ...more };
      if (more.oven) inOven(g);
      else simmers(g, steps[i]);
      past ? stand(g) : pace(g);
      faces();
    };
    // What a step waited for is done: that's what the words say now, with what comes next under them.
    const called = (s) => {
      const say = s.do === "bake" ? "Ta ut det ur ugnen." : star ? "Klart, ta av det nu." : "Klart nu.",
        next = steps[now + 1];
      if (text.textContent !== say) {
        text.textContent = say;
        text.className = "";
        main.classList.add("calls");
      }
      return next && next.do !== "rest"
        ? `Sedan: ${next.text.charAt(0).toLowerCase()}${next.text.slice(1)}`
        : "";
    };
    const faces = () => {
      for (const g of kit) {
        const j = jobs[g],
          show = j && !baking(g) && !(star && star.g === g) && (j.left > 0 || j.rang > Date.now());
        clock[g].textContent = !show ? "" : j.left > 0 ? `${Math.ceil(j.left / 60)} min` : "Klar";
        v[g].classList.toggle("timed", !!show);
        v[g].style.setProperty("--t", j ? 1 - j.left / j.all : 0);
        if (j && /jäs/i.test(steps[j.i].text)) grow(g, 1 - j.left / j.all);
        v[g].classList.toggle("lidded", lidded(g));
        v[g].classList.toggle("going", !!j && j.left > 0);
      }
      if (now >= 0 && whips(steps[now]) && !kk.classList.contains("served")) grow(steps[now].to, along());
      const s = steps[now], mine = s && jobs[s.to];
      jobsRow.replaceChildren(
        ...kit.filter((g) =>
          (baking(g) && !(s && s.do === "bake" && s.to === g)) ||
          (jobs[g] && (jobs[g].left > 0 || jobs[g].rang > Date.now() - 8000) && !pos[g])
        ).sort((a, b) => jobs[a].left - jobs[b].left).slice(0, several ? 2 : 1).map((g) => {
          const n = baking(g) && !several ? "Ugnen" : NAME(g);
          return el(
            "span",
            {},
            jobs[g].left > 0 ? `${n}: ${Math.ceil(jobs[g].left / 60)} min` : `${n} är klar`,
          );
        }),
      );
      const min = mine && mine.i === now ? Math.ceil(mine.left / 60) : 0;
      if (s && s.do === "rest") {
        const n = steps[now + 1], m = Math.ceil(left());
        sub.textContent = n ? `Om ${m} min: ${n.text.charAt(0).toLowerCase() + n.text.slice(1)}` : "";
      } else if (s && note && note.i === now) {
        sub.textContent = min && note.more ? `${note.text}. ${min} min kvar.` : note.text;
      } else if (s && star && mine && mine.i === now && !min) {
        sub.textContent = called(s);
      } else if (s && star && min && star.once && !star.turned) {
        sub.textContent = `Vänd om ${Math.max(1, Math.ceil((mine.left - mine.all / 2) / 60))} min.`;
      } else if (s && star && min) {
        sub.textContent = [
          `${min} min kvar${star.turned && star.once ? " på andra sidan" : ""}`,
          Math.abs(T.hob - 1) > .12 && GEAR[s.to].on && s.do !== "bake"
            ? "Anpassat till din platta"
            : star.C
            ? ""
            : s.how,
        ].filter(Boolean).join(". ") + ".";
      } else if (s && ["wait", "bake", "mix", "flip"].includes(s.do) && !s.bg && mine && mine.i === now) {
        sub.textContent = mine.left > 0
          ? `${Math.ceil(mine.left / 60)} min kvar${s.how ? ". " + s.how : ""}`
          : called(s);
      } else if (s && ["show", "drop", "pour", "tip"].includes(s.do) && s.min > 2) {
        sub.textContent = [s.how, `${s.min} min`].filter(Boolean).join(", ");
      } else if (s) {
        const g = [s.to, s.from, ...(s.do === "layer" ? s.food : [])].find((q) =>
          jobs[q] && jobs[q].left > 0 && jobs[q].i < now
        );
        sub.textContent = g && ["tip", "layer", "serve", "wait"].includes(s.do)
          ? `${NAME(g)} behöver ${Math.ceil(jobs[g].left / 60)} min till`
          : s.how;
      }
    };
    let last0 = Date.now(), hurry = false;
    const beat = setInterval(() => {
      if (gone) return clearInterval(beat);
      const real = (Date.now() - last0) / 1000;
      last0 = Date.now();
      if (now < 0) return;
      const s0 = steps[now],
        rest = s0.do === "rest",
        mine = jobs[s0.to],
        // Sped up, time slows down while nothing happens, so there is time to read.
        busyNow = rest || (mine && mine.i === now ? mine.left > 0 : spent < (s0.hands || 0) * 60),
        dt = REAL ? real : real * T.rate / (busyNow ? 1 : 15);
      t += dt / 60;
      spent += dt;
      warmUp(dt / 15);
      for (const g of kit) {
        const j = jobs[g];
        if (!j || j.left <= 0) continue;
        j.left = Math.max(0, j.left - dt);
        if (star && star.g === g && star.once && !star.turned && j.left <= j.all / 2) flipNow();
        if (!j.left) {
          j.rang = Date.now() + (REAL ? 60000 : 4000);
          T.ring();
          if (pos[g]) rattle(g);
          if (s0.to === g) hush();
          // What the break was waiting for is done, so the break is over.
          const n = rest && steps[now + 1];
          if (n && [n.to, n.from].includes(g) && !busy) step();
        }
      }
      if (kk.classList.contains("served")) return;
      faces();
      face();
      if (rest && !busy && left() < .01) {
        T.ring();
        step();
      }
    }, REAL ? 1000 : 250);
    const hush = () => {
      spoon.classList.remove("on", "whisk", "fast");
      for (const g of kit) inside[g].classList.remove("stir", "fast");
    };

    /* ---- a step comes on ---- */
    const measure = () => {
      if (root.classList.contains("desk")) return; // there they are beside it
      const need = told.offsetHeight / unit() + 6.5 - half();
      if (need > -57.5) stage(now, need);
    }; // long words push the stove down a little
    const LABEL = (s) =>
      ({ chop: 1, drop: 1 })[s.do]
        ? {
          pan: "Ner i pannan",
          pot: "Ner i grytan",
          saucepan: "Ner i kastrullen",
          grill: "På grillen",
          bowl: "Ner i bunken",
          dish: "Ner i formen",
          plate: "På tallriken",
        }[KIND(s.to)]
        : s.do === "pour"
        ? (s.to === "plate"
          ? "På tallriken"
          : (/^(strö|ringla|häll|pressa|smula|riv|droppa) (över|på|i)(?= )/i.exec(s.text)?.[0] || "Häll i"))
        : s.do === "tip"
        ? (/^(pensla|strö|bred)/i.exec(s.text)?.[0] || (s.keep ? "Lyft över" : "Häll över"))
        : s.do === "drain"
        ? "Häll av"
        : s.do === "roll"
        // Dough that goes back where it came from is only rolled or filled.
        ? s.from !== s.to && { dish: "Upp i formen", bowl: "Ner i bunken" }[KIND(s.to)] || "Klart"
        : s.do === "layer"
        ? "Varva"
        : s.do === "serve"
        ? "Lägg upp"
        : s.do === "rest"
        ? (REAL ? "Fortsätt" : "Spola fram")
        : s.do === "bake"
        ? (s.bg ? "In i ugnen" : "Ta ut")
        : s.do === "wait" && s.bg
        ? "Starta klockan"
        : "Klart";
    const throwIn = (n, j, p) => {
      fx.append(at(n, { ...p, y: -half() - 30 }));
      return fly(n, p, { h: -6, ms: 380, delay: 90 + j * 40 });
    };
    async function show(i) {
      now = i;
      const my = ++turn, s = doing = steps[i];
      s.at = t;
      if (s.do === "rest") s.min = Math.max(.1, Math.min(s.min, s.min));
      spent = 0;
      if (s.take && jobs[s.to]) jobs[s.to].i = i;
      snap[i] = {
        t,
        oven0,
        plan,
        steps: [...steps],
        rests: [...rests],
        heat: { ...heat },
        jobs: Object.fromEntries(Object.entries(jobs).map(([g, j]) => [g, { ...j }])),
      };
      T.stove.save({ ids, i, snap: snap[i], done: s.do === "serve" });
      clearInterval(toss);
      hush();
      note = null;
      frying = false;
      pick(s);
      stage(i);
      setText(s);
      measure();
      faces();
      T.playing && T.playing({
        id: ids.join("+"),
        ids,
        rev,
        i,
        steps,
        jump,
        at: t,
        eat: plan.eat,
        get star() {
          return star;
        },
        gear: kit.filter((g) => pos[g]),
      });
      main.textContent = LABEL(s);
      prev.disabled = i === 0;
      const p = several && s.dish ? T.short(dishes[s.dish]) : partOf(s);
      step0.textContent = s.do === "rest" || s.do === "serve"
        ? ""
        : `${p ? `${p}, ` : ""}${s.nth} av ${s.of}`;
      step0.classList.toggle("dyed", several && !!s.task);
      step0.style.setProperty("--dye", T.colors[s.line] || "#fff");
      main.classList.remove("calls");
      face();
      list.querySelectorAll("[data-i]").forEach((b) => b.classList.toggle("now", +b.dataset.i === i));
      follow();
      const f = s.food[0];
      fillPot(s);
      if (s.do === "bake") inOven(s.to);
      if (s.do === "chop") {
        held = cutUp(s.food);
        await Promise.all(held.map((n, j) => throwIn(n, n.item * 2, rest(n, 0))));
        if (my !== turn) return;
        return chop(my);
      }
      if (s.do === "rest") return;
      if (["drop", "pour", "show"].includes(s.do) && f) {
        const H = pos.hand;
        held = crowd(
          s.do === "pour" && s.food.length === 1 && many[f] ? [f, f] : s.food,
          s.do === "drop" && s.text,
        );
        if (s.do === "pour" && s.food.length === 1) held = held.slice(0, 1).map((n) => (n.ox = 0, n));
        held.forEach((n, j) =>
          throwIn(n, j, { x: H.x + n.ox * H.s, y: H.y + n.oy * H.s, s: H.s, r: n.tilt })
        );
        return;
      }
      if (s.do === "roll") {
        const H = pos.hand;
        inside[s.from].style.opacity = 0;
        sauce[s.from].style.opacity = 0;
        if (s.dough) {
          held = [
            el(
              "span.dough" +
                (/fyll|bred på|smör/i.test(s.text) ? ".filled" : /skär|bitar/i.test(s.text) ? ".log" : "") +
                (s.uses ? ".empty" : ""),
            ),
          ];
          held[0].onclick = (e) => poke(e.currentTarget, e);
          fx.append(at(held[0], { x: H.x, y: H.y, s: H.s * .5 }));
          await fly(held[0], { s: H.s }, { ms: s.uses ? 700 : 1500 });
          return void (s.uses && my === turn && spread(s.uses, my));
        }
        held = onSticks(s) ? skewers(s) : crowd(solid(s.stuff), s.text);
        held.forEach((n, j) =>
          throwIn(n, j, { x: H.x + n.ox * H.s, y: H.y + n.oy * H.s, s: H.s, r: n.tilt })
        );
        return;
      }
      if (s.do === "flip") {
        held = crowd([f], s.text);
        const V = pos[s.to];
        await Promise.all(held.map((n, j) => {
          const [x, y] = held.length > 1 ? seat(s.to, j, 1) : [0, 0];
          n.home = { x, y, r: j * 70, s: .84 };
          return throwIn(n, j, { x: V.x + x * V.s, y: V.y + y * V.s, s: .84 * V.s, r: j * 70 });
        }));
        if (my !== turn) return;
        bump(s.to);
        splash(s.to);
        held.forEach((n) => {
          own(n, s.to, n.home);
          if (n.piece) n.under = 0;
        });
        if (s.min > 1) start(s.to, s.min, i);
        if (star && star.once) {
          if (!s.min) {
            await T.wait(2600);
            if (my === turn) flipNow();
          }
          return;
        }
        await T.wait(700);
        if (my !== turn) return;
        flipNow();
        toss = setInterval(() => my !== turn || gone ? clearInterval(toss) : flipNow(), 2300);
        return;
      }
      if (kneads(s)) {
        await T.wait(420);
        if (my !== turn) return;
        const c = [...inside[s.to].children];
        c.forEach((n) => n.classList.add("fade"));
        const b = ball(s.to);
        b.classList.add("knead");
        drain(s.to);
        setTimeout(() => c.forEach((n) => n.remove()), 620);
      } else if (s.do === "mix" || (s.do === "wait" && !s.bg && GEAR[s.to].on)) {
        const V = pos[s.to];
        put(spoon, V);
        spoon.classList.toggle("whisk", s.do === "mix" && ["bowl", "saucepan"].includes(KIND(s.to)));
        // Under a lid nobody stirs.
        const stirs = !LID.test(`${s.text} ${s.how}`);
        spoon.classList.toggle("on", stirs);
        spoon.classList.toggle("fast", s.do === "mix" && !star);
        inside[s.to].classList.toggle("stir", stirs);
        inside[s.to].classList.toggle("fast", s.do === "mix" && !star);
      }
      if (
        (["wait", "bake"].includes(s.do) || (["mix", "flip"].includes(s.do) && s.min > 1)) && !s.bg &&
        s.min && !(jobs[s.to] && jobs[s.to].i === i)
      ) start(s.to, s.min, i, { oven: s.do === "bake", out: s.do === "bake" });
      if (s.do === "mix" && !kneads(s)) {
        const melt = blends(s.to);
        if (melt.length || whips(s)) {
          await T.wait(700);
          if (my !== turn) return;
          if (whips(s)) whip(s.to);
          melt.forEach((n) => n.classList.add("fade"));
          if (melt.length) pool(s.to, blend(s.to), .6);
        }
      }
      held = s.do === "layer" || s.do === "tip" ? [] : held;
    }
    // What boils needs water first. Rice and pasta go into water that boils already, potatoes start in cold.
    const fillPot = (s) => {
      const g = s.to, k = s.food[0];
      if (
        !T.boils.includes(k) || !["pot", "saucepan"].includes(KIND(g)) || s.dry || sauce[g].g ||
        inside[g].children.length
      ) return;
      pool(g, WATER, .96);
      if (k !== "potato" && !/kall/i.test(s.text)) sauce[g].boil = 1;
      surface(g);
    };
    // The filling's bowl comes over the board and is emptied, and the filling runs out over the dough.
    const spread = async (g, my) => {
      const dough = held[0],
        c = inside[g].querySelector(".grain") ? blend(g) : sauce[g].c,
        n = v[g],
        home = pos[g],
        H = pos.hand;
      if (c) dough.style.setProperty("--fill", T.mix(c, "#8f4f22", .35));
      if (home && !still()) {
        n.style.zIndex = 8;
        put(n, { x: H.x + 20 * H.s, y: H.y - 17 * H.s, s: home.s * .8 });
        await T.wait(520);
        if (my === turn) n.classList.add("tilt");
        await T.wait(240);
      }
      if (my === turn) {
        dough.classList.remove("empty");
        inside[g].replaceChildren();
        drain(g);
        await T.wait(620);
      }
      n.classList.remove("tilt");
      n.style.zIndex = "";
      if (my === turn && home) put(n, home);
    };
    // Dough: worked into a ball, and it grows while it rises.
    const kneads = (s) => s.do === "mix" && /knåd|\bdeg/i.test(s.text) && KIND(s.to) === "bowl";
    const grow = (g, h) => {
      rise[g] = h;
      v[g].style.setProperty("--rise", h.toFixed(3));
    };
    // Cream and egg whites: the whisk leaves ridges, they get higher, and in the end they stand.
    const whips = (s) =>
      s.do === "mix" && KIND(s.to) === "bowl" && /visp/i.test(s.text) &&
      /grädd|hårt|skum|fluff|pös|poröst|topp|maräng/i.test(`${s.text} ${s.how}`);
    const whip = (g) => {
      const w = el("span.whip", {
        style: {
          "--c": /äggvit|maräng/i.test(doing.text)
            ? "#fffdf8"
            : inside[g].querySelector(".yolk")
            ? "#ffefb8"
            : "#fff4da",
        },
      });
      w.innerHTML = WHIPPED;
      grow(g, 0);
      own(w, g, { x: 0, y: 0, s: 1, r: 0 });
    };
    // How far this step has come: by its clock, else by the minutes it takes your hands.
    const along = () => {
      const s = steps[now], j = jobs[s.to];
      return j && j.i === now ? 1 - j.left / j.all : Math.min(1, spent / 60 / (s.hands || 1));
    };
    const ball = (g) => {
      const b = el("span.ball");
      grow(g, 0);
      own(b, g, { x: 0, y: 0, s: 1, r: 0 });
      return b;
    };
    const spiced = (g) =>
      steps.slice(0, steps.indexOf(doing) + 1).some((t) => t.to === g && /kanel|kakao|choklad/i.test(t.text));
    // What goes into the rest when it is stirred. In a pan rice stays rice.
    const blends = (g) =>
      [...inside[g].querySelectorAll(".grain,.yolk")].filter((n) =>
        !n.classList.contains("fade") && !(GEAR[g].on && GRAINS.includes(n.k))
      );
    const minced = (g) => [...inside[g].children].some((n) => n.what === "mince-crumb");
    // Brushed on: it makes the food shine and doesn't fill the tray.
    const brushes = (s) => /pensl/i.test(s.text),
      glaze = (g) => [...inside[g].children].forEach((n) => n.classList.add("glazed"));
    const blend = (g) =>
      spiced(g)
        ? "#b9793f"
        : minced(g)
        ? "#e39c8c"
        : sauce[g].c === WATER
        ? "#cfe3ea"
        : inside[g].querySelector(".yolk")
        ? "#ffe6a0"
        : "#fbeecb";

    /* ---- the button does the move. quick = replaying it to get back to where you were ---- */
    let alight = new Map(); // while replaying: the steps whose clocks still run
    const finish = async (i, quick) => {
      const s = doing = steps[i], g = s.to, k = s.food[0];
      clearInterval(toss);
      count[g] ??= 0;
      // Tapped on while the food was still falling: it hurries down, and belongs to the pan like the rest.
      const late = s.do === "flip" && !quick ? held.filter((n) => n.parentNode === fx) : [];
      if (late.length) {
        late.forEach((n) => n.getAnimations().forEach((a) => a.updatePlaybackRate(5)));
        await T.wait(180);
        if (gone) return;
        late.forEach((n) => {
          n.getAnimations().forEach((a) => a.cancel());
          own(n, g, n.home);
          if (n.piece) n.under = 0;
        });
      }
      if (["wait", "mix", "flip"].includes(s.do) && !s.bg) simmers(g, s);
      for (const q of kit) {
        // What was on its way gets there before the next thing happens.
        if (!(jobs[q] && jobs[q].left > 0 && jobs[q].i !== i)) {
          settle(q, false, (q === g && s.bg) || waits(q, i));
        }
      }
      if (s.clears) {
        inside[s.clears].replaceChildren();
        drain(s.clears);
      }
      const mine = !quick
        ? (s.do === "chop" && held.length && !held[0].piece ? dice(held) : held)
        : s.do === "chop"
        ? dice(cutUp(s.food), s.text)
        : ["drop", "flip"].includes(s.do)
        ? crowd(s.food, s.text)
        : [];
      if (!quick) held = [];
      if (s.do === "rest") return void rests.push(s.rest);
      if (s.heats) {
        for (const k of s.tasks) heat[k] = t + s.free;
        if (s.heats === "oven") oven0 = s.temp;
      }
      if (s.do === "show") {
        return void mine.forEach((n) => fly(n, { x: 120 }, { ms: 380 }).then(() => n.remove()));
      }
      if (s.do === "chop" || s.do === "drop") {
        const base = count[g];
        count[g] += 3;
        const small = s.do === "chop" ? (g === "plate" ? .5 : .62) : mine.length > 1 ? .86 : .74;
        await Promise.all(mine.map(async (n, j) => {
          // On the stove it melts in its own time, and elsewhere it is worked in at once.
          if (s.do === "drop" && n.k === "butter" && !GEAR[g].on) {
            if (!quick) {
              await fly(n, { x: pos[g].x, y: pos[g].y, s: .6 }, { h: 20 });
              bump(g);
              splash(g);
            }
            pool(g, "#ffd968", .62);
            return quick ? n.remove() : void fly(n, { s: .06, r: 40 }, { ms: 900 }).then(() => n.remove());
          }
          if (s.do === "drop" && n.k === "egg" && !["pot", "saucepan"].includes(KIND(g))) {
            return crack(n, g, quick);
          }
          if (s.do === "drop" && !n.piece && (dry[n.k] || wet[n.k])) {
            if (!quick) {
              const V = pos[g];
              await fly(n, { x: V.x + 10 * V.s, y: V.y - 18 * V.s, s: .7 }, {
                h: 12,
                ms: 420,
                delay: j * 200,
              });
              await fly(n, { r: -112 }, { ms: 240 });
            }
            if (gone) return;
            if (dry[n.k]) await scatter(g, n.k, dry[n.k], quick);
            else pool(g, blendIn(g, n.k, wet[n.k]), .6);
            return quick ? n.remove() : void fly(n, { x: 95, r: 0 }, { ms: 360 }).then(() => n.remove());
          }
          const [x, y] = mine.length > 1 ? seat(g, j, base) : seat(g, 0, base).map((q) => q * .3);
          await land(
            n,
            g,
            [x, y],
            n.piece ? (g === "plate" ? .7 : 1) : small,
            (j * 67 + base * 31) % 180,
            quick,
            {
              h: g === "plate" ? 16 : 22,
              ms: 560,
              delay: j * (mine.length > 10 ? 24 : 38),
              spin: j % 2 ? 360 : -360,
            },
          );
          if (!quick && j % 4 === 0) {
            bump(g);
            splash(g);
          }
        }));
      } else if (s.do === "pour") {
        await Promise.all(s.food.map(async (k, e) => {
          const c = (e === 0 && s.color) || wet[k] || dry[k] || "#f3dcae",
            isDry = !(e === 0 && s.color) && dry[k],
            V = pos[g],
            n = mine[e];
          if (!quick) await T.wait(e * 420);
          if (gone) return;
          if (n) {
            await fly(n, { x: V.x + 13 * V.s, y: V.y - 21 * V.s, s: .92 * Math.min(1.1, V.s) }, {
              h: 10,
              ms: 420,
            });
            await fly(n, { r: -112 }, { ms: 260 });
          }
          if (isDry) {
            const N = k === "cheese" ? 34 : 22, base = count[g]++;
            await Promise.all(Array.from({ length: N }, (_, j) => {
              const q = grain(k, c),
                a = j * 2.4 + base,
                R = GEAR[g].r,
                r = Math.sqrt((j + .5) / N),
                at1 = Array.isArray(R) ? seat(g, j, base) : [
                  Math.cos(a) * r * R * (g === "plate" ? .6 : 1),
                  Math.sin(a) * r * R * (g === "plate" ? .6 : 1),
                ];
              if (quick) return land(q, g, at1, 1, j * 50, true);
              fx.append(at(q, { x: V.x + 3 * V.s, y: V.y - 17 * V.s, s: .8, r: 0 }));
              return land(q, g, at1, 1, j * 50, false, { ms: 330, delay: j * 24 });
            }));
            if (!quick) bump(g);
          } else {
            const little = dash.includes(k);
            if (!quick) {
              const q = el("span.stream", {
                style: { "--x": V.x + 2 * V.s, "--y": V.y - 18 * V.s, "--h": 18 * V.s, background: c },
              });
              fx.append(q);
              setTimeout(() => q.classList.add("end"), little ? 380 : 620);
              setTimeout(() => q.remove(), 900);
            }
            if (little && sauce[g].g) pool(g, sauce[g].c, .03);
            else pool(g, e === 0 && s.color ? c : blendIn(g, k, c), g === "plate" ? .42 : little ? .34 : .9);
            if (!quick) {
              await T.wait(300);
              bump(g);
              splash(g);
              await T.wait(380);
            }
          }
          if (n) fly(n, { r: 0, x: 95, y: V.y - 40 }, { ms: 380 }).then(() => n.remove());
        }));
      } else if (s.do === "flip") {
        if (quick) {
          mine.forEach((n, j) => {
            const [x, y] = mine.length > 1 ? seat(g, j, 1) : [0, 0];
            own(n, g, { x, y, s: .84, r: j * 70 });
          });
          settle(g);
        }
        if (jobs[g] && jobs[g].i === i) jobs[g].left = jobs[g].rang = 0;
      } else if (kneads(s)) {
        if (jobs[g] && jobs[g].i === i) jobs[g].left = jobs[g].rang = 0;
        inside[g].querySelectorAll(":scope > :not(.ball)").forEach((n) => n.remove());
        drain(g);
        (inside[g].querySelector(".ball") || ball(g)).classList.remove("knead");
      } else if (s.do === "mix") {
        if (!quick) {
          if (jobs[g] && jobs[g].i === i) jobs[g].left = jobs[g].rang = 0;
          hush();
          faces();
        }
        if (whips(s) && !inside[g].querySelector(".whip")) whip(g);
        const into = blends(g);
        if (into.length) pool(g, blend(g), .6);
        into.forEach((n) => n.remove());
        inside[g].querySelectorAll(".fade").forEach((n) => n.remove());
        if (whips(s)) grow(g, 1);
      } else if (s.do === "tip") {
        const A = s.from,
          c = sauce[A].c,
          all = [...inside[A].children].filter((n) => !n.matches(".whip")),
          base = count[g] += 2,
          spot = (n) => seat(g, n, base);
        if (!quick && pos[A]) {
          const a = pos[A], b = pos[g];
          v[A].style.zIndex = 8;
          put(v[A], { x: b.x + 17 * b.s, y: b.y - 22 * b.s, s: a.s * .8 });
          await T.wait(420);
          if (gone) return;
          v[A].classList.add("tilt");
          pos[A] = { x: b.x + 10 * b.s, y: b.y - 16 * b.s, s: a.s * .8 };
          await T.wait(160);
        }
        if (brushes(s)) glaze(g);
        if (!s.keep && c && c !== WATER) {
          if (!quick) {
            const b = pos[g],
              q = el("span.stream", {
                style: { "--x": b.x, "--y": b.y - 15 * b.s, "--h": 15 * b.s, background: c },
              });
            fx.append(q);
            setTimeout(() => q.classList.add("end"), 480);
            setTimeout(() => q.remove(), 760);
          }
          if (!brushes(s)) pool(g, c, .95);
        }
        await Promise.all(all.map((n, j) => {
          const q = quick || !pos[A], z = n.p.s;
          if (!q) free(A, n);
          return land(n, g, n.row || spot(j), z, n.p.r, q, { h: 6, ms: 380, delay: j * 16 });
        }));
        if (!quick) {
          bump(g);
          await T.wait(220);
        }
        inside[A].querySelector(".whip")?.remove();
        if (!s.keep) drain(A);
        v[A].classList.remove("tilt");
        v[A].style.zIndex = "";
      } else if (s.do === "drain") {
        if (!quick) {
          v[g].classList.add("tilt");
          await T.wait(260);
        }
        drain(g);
        if (!quick) {
          await T.wait(320);
          v[g].classList.remove("tilt");
        }
      } else if (s.do === "roll") {
        const A = s.from, n = GEAR[g].r.length ? 12 : 7, H = pos.hand;
        inside[A].replaceChildren();
        drain(A);
        inside[A].style.opacity = "";
        if (A !== g) {
          inside[g].replaceChildren();
          drain(g);
        }
        if (s.uses) {
          inside[s.uses].replaceChildren();
          drain(s.uses);
        }
        if (!s.dough) {
          if (quick) mine.push(...(onSticks(s) ? skewers(s) : crowd(solid(s.stuff), s.text)));
          return void await Promise.all(
            mine.map((n, j) =>
              land(
                n,
                g,
                n.row || (mine.length > 1 ? seat(g, j) : [0, 0]),
                n.piece ? 1 : .8,
                n.row ? 0 : j * 40,
                quick,
                { h: 18, ms: 520, delay: j * 50 },
              )
            ),
          );
        }
        if (KIND(g) === "bowl") {
          drain(g);
          if (!quick) {
            await fly(mine[0], { x: pos[g].x, y: pos[g].y, s: .3 }, { h: 18, ms: 460 });
            mine[0].remove();
          }
          ball(g);
          return void (!quick && bump(g));
        }
        grow(g, steps.some((t, j) => j > i && t.to === g && /jäs/i.test(t.text)) ? 0 : 1);
        if (!quick) {
          mine.forEach((d) => {
            d.classList.add("fade");
            setTimeout(() => d.remove(), 260);
          });
        }
        await Promise.all(Array.from({ length: n }, (_, j) => {
          const q = T.parts["cinnamon-bun"] && g !== A &&
                /bull|snurr|kanel/i.test(`${s.text} ${s.how} ${nameNow()}`)
              ? Object.assign(piece("cinnamon-bun", ""), { bun: true })
              : el("span.bun"),
            p = Array.isArray(GEAR[g].r) ? [(j % 4 - 1.5) * 10.6, (Math.floor(j / 4) - 1) * 10] : seat(g, j);
          if (q.bun) {
            q.style.width = "calc(var(--u) * 10.4)";
            q.classList.add("riser");
          }
          if (!quick) {
            fx.append(
              at(q, {
                x: H.x + (j % 4 - 1.5) * 11 * H.s,
                y: H.y + (Math.floor(j / 4) - 1) * 9 * H.s,
                s: .3 * H.s,
              }),
            );
          }
          return land(q, g, p, 1, 0, quick, { h: 18, ms: 520, delay: j * 45 });
        }));
        if (!quick) bump(g);
      } else if (s.do === "layer") {
        const look = (f) =>
          f === "pasta" ? el("span.lay.flat") : GEAR[f]
            ? el("span.lay.sauced", {
              style: {
                "--c": sauce[f].c || "#d9a066",
                "--b": inside[f].querySelector(".bit") ? "#8b2b1b" : "#fff9",
              },
            })
            : el("span.lay.tiled", { style: { "background-image": `url("${T.src(f)}")` } });
        const rounds = quick ? 1 : s.times || 1;
        for (let r = 0; r < rounds; r++) {
          for (const f of s.food) {
            const n = look(f);
            lays[g].append(n);
            if (!quick) {
              if (GEAR[f] && pos[f]) {
                bump(f);
                const q = el("span.scoop", { style: { background: sauce[f].c || "#d9a066" } });
                fx.append(at(q, { x: pos[f].x, y: pos[f].y, s: pos[f].s }));
                await fly(q, { x: pos[g].x, y: pos[g].y, s: pos[g].s * 2.2 }, { h: 14, ms: 300 });
                q.remove();
              }
              bump(g);
              await T.wait(210);
              if (gone) return;
            }
            while (lays[g].children.length > 3) lays[g].firstChild.remove();
          }
        }
        sauce[g].c = sauce[s.food.filter((f) => GEAR[f]).pop()]?.c || "#f3dcae";
        for (const f of s.food) {
          if (GEAR[f]) {
            inside[f].replaceChildren();
            drain(f);
          }
        }
      } else if (["wait", "bake"].includes(s.do)) {
        hush();
        if (/jäs/i.test(s.text)) grow(g, 1);
        if (s.do === "bake" && !s.bg) {
          inOven(g);
          settle(g, true);
        }
        if (s.bg) {
          if (quick) {
            if (s.do === "bake") inOven(g);
            if (alight.has(i)) {
              jobs[g] = { ...alight.get(i) };
              simmers(g, s);
              stand(g);
            } else {
              simmers(g, s);
              settle(g, s.do === "bake");
            }
          } else start(g, s.min || 10, i, { oven: s.do === "bake" });
        } else if (jobs[g]) {
          jobs[g].left = 0;
          jobs[g].rang = 0;
          jobs[g].out = true;
        }
        if (s.do === "bake" && !quick && s.bg) {
          kk.classList.add("shut");
          await T.wait(420);
          kk.classList.remove("shut");
        }
        faces();
      }
    };
    const grain = (k, c) => {
      const q = T.setHeat(el("span.grain." + k, { style: { background: c } }), 0);
      q.k = k;
      return q;
    };
    const scatter = (g, k, c, quick) => {
      const V = pos[g], N = 18, base = count[g]++, R = GEAR[g].r;
      return Promise.all(Array.from({ length: N }, (_, j) => {
        const q = grain(k, c),
          a = j * 2.4 + base,
          r = Math.sqrt((j + .5) / N) * .8,
          to = Array.isArray(R) ? seat(g, j, base) : [Math.cos(a) * r * R, Math.sin(a) * r * R];
        if (quick) return land(q, g, to, 1, j * 50, true);
        fx.append(at(q, { x: V.x + 3 * V.s, y: V.y - 17 * V.s, s: .8, r: 0 }));
        return land(q, g, to, 1, j * 50, false, { ms: 330, delay: j * 20 });
      }));
    };
    // A new liquid mixes with what is there. Water only thins it.
    const blendIn = (g, k, c) => {
      const o = sauce[g].c;
      return !o || !wetIn(g) || o === WATER ? c : k === "water" ? o : T.mix(o, c, .6);
    };
    const crack = async (n, g, quick) => {
      const V = pos[g];
      if (!quick) await fly(n, { x: V.x, y: V.y - 17 * V.s, s: .9 * V.s }, { h: 10, ms: 420 });
      const from = quick ? 0 : 200;
      const [, few] =
          `${doing.how} ${doing.text} ${
            ((dishes[doing.dish] || d).parts.find((p) => p[0] === "egg") || [])[1] || ""
          }`.match(/(\d+)\s*(?:st|ägg)/) || [],
        eggs = Math.min(4, +few || 1);
      const base = count[g]++,
        y = Array.from({ length: eggs }, (_, e) => {
          const q = T.setHeat(el("span.yolk" + (/äggvit/i.test(doing.text) ? ".white" : "")), 0);
          q.k = "egg";
          if (!quick) fx.append(at(q, { x: V.x, y: V.y - 12 * V.s, s: .2 }));
          return land(q, g, seat(g, e * 2 + 1, base + 1).map((c) => eggs > 1 ? c : c * .4), 1, 0, quick, {
            ms: 300,
            delay: from + e * 90,
          });
        });
      if (quick) return n.remove();
      const a = n.cloneNode();
      a.p = n.p;
      fx.append(a);
      n.style.clipPath = "polygon(0 0,52% 0,42% 22%,58% 42%,40% 62%,54% 82%,46% 100%,0 100%)";
      a.style.clipPath = "polygon(52% 0,100% 0,100% 100%,46% 100%,54% 82%,40% 62%,58% 42%,42% 22%)";
      await Promise.all([
        fly(n, { x: V.x - 12 * V.s, r: -50 }, { ms: 260 }),
        fly(a, { x: V.x + 12 * V.s, r: 50 }, { ms: 260 }),
        ...y,
      ]);
      bump(g);
      for (const q of [n, a]) fly(q, { y: -160 }, { ms: 380 }).then(() => q.remove());
    };
    const late = () =>
      ids.filter((k) => dishes[k].late).map((k) => {
        const j = Object.values(jobs).find((q) => steps[q.i] && steps[q.i].dish === k && q.left > 0);
        return { id: k, at: t + (j ? j.left / 60 : 0) };
      });
    const serve = async () => {
      const all = kit.filter((g) => pos[g] && alive(g, now)),
        sides = ids.slice(1).filter((k) => !dishes[k].late),
        out = {},
        owner = {};
      let j = 0;
      for (const q of steps) {
        for (const g of [q.to, q.from]) if (g && g !== "plate" && q.line >= 0) owner[g] = ids[q.line];
      }
      // What goes with it gets plates of its own.
      sides.forEach((k, n) => {
        const q = out[k] = el(
          "div.v.v-plate.sidep",
          {},
          el("span.shape", {}, el("span.well")),
          el("span.art.laid", { "aria-hidden": "true" }),
        );
        v.plate.before(q);
        q.spot = { x: (n - (sides.length - 1) / 2) * 33, y: 62, s: .92 };
        q.style.transition = "none";
        put(q, { x: q.spot.x, y: 130, s: .92 });
        void q.offsetWidth;
        q.style.transition = "";
        put(q, q.spot);
      });
      if (sides.length) {
        pos.plate = { x: 0, y: -8, s: 2 };
        put(v.plate, pos.plate);
      }
      const lay = (n, k) =>
        n.querySelector(".art").replaceChildren(
          ...T.dishLayers(dishes[k].draw || T.sketch(dishes[k])).map((src, i) =>
            el("img", { src, alt: "", style: { "--i": i } })
          ),
        );
      for (const g of all) {
        let bits = [...inside[g].children].filter((n) => !n.matches(".whip"));
        if (!bits.length && (sauce[g].c || lays[g].children.length)) {
          bits = Array.from({ length: 4 }, (_, q) => {
            const n = el("span.lump", { style: { background: sauce[g].c || "#d9a066" } }),
              [x, y] = seat(g, q * 2);
            inside[g].append(at(n, { x, y }));
            return n;
          });
        }
        const P = out[owner[g]] ? out[owner[g]].spot : pos.plate, m = out[owner[g]] ? 14 : 26;
        for (const n of bits.slice(0, m)) {
          free(g, n);
          const [x, y] = seat("plate", j, 2);
          fly(n, { x: P.x + x * P.s, y: P.y + y * P.s, s: n.p.s * .6 }, {
            h: 20,
            ms: 620,
            delay: j++ * 14,
            spin: 360,
          });
        }
        inside[g].replaceChildren();
        drain(g);
        lays[g].replaceChildren();
      }
      for (const g of kit) {
        if (!pos[g] && !baking(g)) {
          inside[g].replaceChildren();
          drain(g);
          lays[g].replaceChildren();
        }
      }
      await T.wait(640 + j * 14);
      if (gone) return;
      [...fx.children, ...inside.plate.children].forEach((n) => n.classList.add("fade"));
      drain("plate");
      lay(v.plate, id);
      v.plate.classList.add("ready");
      sides.forEach((k, n) =>
        setTimeout(() => {
          lay(out[k], k);
          out[k].classList.add("ready");
        }, still() ? 0 : 260 + n * 220)
      );
      // The pots leave and dinner takes the room.
      for (const g of kit) {
        if (pos[g]) {
          put(v[g], { x: GEAR[g].on ? -aside() : aside(), y: pos[g].y, s: pos[g].s });
          v[g].classList.add("off");
          delete pos[g];
          if (knob[g]) knob[g].style.setProperty("--x", -aside());
        }
      }
      kk.classList.remove("stove", "bake", "scaled");
      if (!sides.length) {
        pos.plate = { x: 0, y: 10, s: 2.5 };
        put(v.plate, pos.plate);
      }
      v.plate.style.setProperty("--done", 1);
      const L = late()[0], s = steps[now];
      s.was ??= s.how;
      text.textContent = "Varsågoda.";
      text.className = "";
      sub.textContent = [
        `Klart ${T.clock(t)}${Math.abs(t - plan.wish) < 1.6 ? ", precis i tid" : ""}.`,
        L && `${T.short(dishes[L.id])} kommer ut ${T.clock(L.at)}.`,
      ].filter(Boolean).join(" ");
      s.how = sub.textContent;
      main.textContent = "Till bordet";
      kk.classList.add("served");
      T.stove.clear();
      setTimeout(() => {
        fx.replaceChildren();
        inside.plate.replaceChildren();
      }, 320);
    };

    const step = async () => {
      if (busy || gone) return;
      if (kk.classList.contains("served")) return leave(true);
      busy = true;
      away = 0;
      const i = now, s = steps[i];
      ++turn;
      if (s.do === "chop" && !still()) {
        sheathe();
        held.forEach((n) => n.piece || at(n, rest(n, n.C - 1, true)));
      }
      try {
        if (s.do === "serve") {
          await serve();
          return;
        }
        if (s.do === "rest" && REAL) hurry = left() > .05;
        else if (s.do === "rest") {
          const m = left();
          if (!still() && m > .5) {
            for (let k = 0; k < 16 && !gone; k++) {
              ahead(m / 16);
              face();
              await T.wait(45);
            }
          } else ahead(m);
        }
        if (frying) settle(s.to);
        else {
          const early = s.fries ? 0 : left();
          await finish(i);
          if (gone) return;
          if (s.fries && fry(i)) return;
          if (s.do !== "rest") ahead(early);
          if (s.free && ["drop", "pour", "tip"].includes(s.do)) start(s.to, s.free, i);
        }
        if (frying) {
          const early = left();
          if (jobs[s.to]) jobs[s.to].left = jobs[s.to].rang = 0;
          ahead(early);
        }
        if (gone) return;
        spent = 1e6;
        const next = hurry ? i : i + 1;
        replan();
        show(next);
      } finally {
        busy = false;
      }
    };
    main.onclick = step;
    // Where the clocks stand at a step you haven't been to: where the plan says.
    const planned = (i) => {
      const T0 = steps[i].at,
        st = { t: T0, oven0: 0, plan, steps: [...steps], rests: [], heat: {}, jobs: {} };
      for (let j = 0; j < i; j++) {
        const s = steps[j];
        if (s.do === "rest") st.rests.push(s.rest);
        if (s.heats) {
          for (const k of s.tasks) st.heat[k] = s.at + s.hands + s.free;
          if (s.heats === "oven") st.oven0 = s.temp;
        } else if (s.free) {
          st.jobs[s.to] = {
            left: Math.max(0, s.at + s.hands + s.free - T0) * 60,
            all: s.free * 60,
            i: j,
            oven: s.do === "bake",
            out: false,
          };
        } else if (s.to && st.jobs[s.to] && s.do === "bake") st.jobs[s.to].left = 0;
        if (s.to && st.jobs[s.to] && st.jobs[s.to].i < j) st.jobs[s.to].out = true;
      }
      for (const g in st.jobs) {
        if (!st.jobs[g].left && !(st.jobs[g].oven && !st.jobs[g].out)) delete st.jobs[g];
      }
      return st;
    };
    const jump = async (i) => {
      if (busy || gone) return;
      busy = true;
      ++turn;
      clearInterval(toss);
      held = [];
      fx.replaceChildren();
      kk.classList.remove("served");
      kk.querySelectorAll(".sidep").forEach((n) => n.remove());
      v.plate.classList.remove("ready");
      steps[steps.length - 1].how = steps[steps.length - 1].was || steps[steps.length - 1].how;
      const st = snap[i] || planned(i);
      t = st.t;
      oven0 = st.oven0;
      plan = st.plan;
      steps.splice(0, steps.length, ...st.steps);
      rests.length = 0;
      for (const k in heat) delete heat[k];
      rev++;
      fetch();
      alight = new Map(Object.values(st.jobs).filter((j) => j.left > 0 && j.i < i).map((j) => [j.i, j]));
      for (const g of [...kit, "plate"]) {
        inside[g].style.opacity = "";
        inside[g].replaceChildren();
        lays[g].replaceChildren();
        drain(g);
        crust(g, 0);
        delete core[g];
        count[g] = 0;
        delete jobs[g];
      }
      for (let j = 0; j < i; j++) {
        const s = steps[j];
        fillPot(s);
        await finish(j, true);
        if (alight.has(j) && !jobs[s.to]) jobs[s.to] = { ...alight.get(j) };
        if (!s.bg && !alight.has(j) && GEAR[s.to] && (s.min || s.fries)) settle(s.to, s.do === "bake");
      }
      Object.assign(heat, st.heat);
      rests.splice(0, rests.length, ...st.rests);
      for (const g in st.jobs) jobs[g] ??= { ...st.jobs[g] };
      alight = new Map();
      fill();
      busy = false;
      if (!gone) show(i);
    };
    prev.onclick = () => {
      if (kk.classList.contains("served")) return jump(now);
      let i = now - 1;
      while (i > 0 && steps[i].do === "rest") i--;
      if (now > 0) jump(i);
    };
    board.onclick = () => {
      if (steps[now].do === "chop" && !busy && held.length) {
        hit(pos.hand.x + (Math.random() - .5) * 14 * pos.hand.s).then(sheathe);
        held.forEach((n) => fly(n, { r: n.p.r + (Math.random() - .5) * 24 }, { ms: 200 }));
      }
    };
    const peek = (on) => {
      kk.classList.toggle("reading", on);
      whole.setAttribute("aria-expanded", on);
      quit.textContent = on ? "Stäng" : "Bordet";
      if (on) {
        if (dial) dial.show(plan, t);
        list.querySelectorAll("[data-i]").forEach((b) => b.classList.toggle("now", +b.dataset.i === now));
        list.scrollTop = 0;
      }
    };
    whole.onclick = () => peek(true);
    quit.onclick = () => kk.classList.contains("reading") ? peek(false) : leave(false);

    /* ---- the plate comes along to the stove, and goes back full ---- */
    const carry = async (a, b, full) => {
      if (still()) return;
      const f = root.getBoundingClientRect(), z = f.width / root.offsetWidth, c = plate.cloneNode(true);
      c.className = "plate riding" + (full ? "" : " empty");
      const box = (m) => ({
        left: (m.x - f.x) / z + "px",
        top: (m.y - f.y) / z + "px",
        width: m.width / z + "px",
        height: m.height / z + "px",
      });
      root.append(c);
      await c.animate([box(a), box(b)], {
        duration: 720,
        easing: "cubic-bezier(.4,0,.1,1)",
        fill: "forwards",
      }).finished.catch(() => {});
      c.remove();
    };
    const spot = () => {
      const f = kk.getBoundingClientRect(),
        u = unit() * f.width / kk.offsetWidth,
        P = pos.plate,
        w = 30 * P.s * u;
      return {
        x: f.x + f.width / 2 + P.x * u - w / 2,
        y: f.y + f.height / 2 + P.y * u - w / 2,
        width: w,
        height: w,
      };
    };
    // The phone stays lit while you cook.
    let lamp = null;
    const awake = async (on) => {
      if (!on) return lamp && lamp.release().catch(() => {}), lamp = null;
      try {
        lamp = await navigator.wakeLock.request("screen");
      } catch {}
    };
    const seen = () => {
      if (gone) return document.removeEventListener("visibilitychange", seen);
      if (!document.hidden) awake(true);
    };
    document.addEventListener("visibilitychange", seen);
    // stopped: nothing is left on the stove, unless they change their mind.
    const leave = async (full, stopped) => {
      if (gone) return;
      gone = true;
      awake(false);
      clearInterval(toss);
      clearInterval(beat);
      ++turn;
      v.plate.style.visibility = "hidden";
      const ride = carry(spot(), seatOf(), full);
      root.classList.remove("cooking");
      onclose(full, steps.flatMap((s) => s.food), late(), stopped);
      await ride;
      plate.style.visibility = "";
      setTimeout(() => kk.remove(), 60);
    };
    (async () => {
      const r = plate.getBoundingClientRect();
      plate.style.visibility = v.plate.style.visibility = "hidden";
      void kk.offsetWidth;
      root.classList.add("cooking");
      awake(true);
      if (from) {
        snap[from.i] = from.snap;
        // The clocks went on while you were away, and so did what stands on them.
        const min = (Date.now() - from.saved) / 60000 * T.rate;
        away = min * 60;
        await jump(from.i);
        if (steps[now].do !== "flip") away = 0; // what is fried starts its clock when it has landed
        t += min;
        for (const g in jobs) {
          if (jobs[g].i === from.i) continue;
          jobs[g].left = Math.max(0, jobs[g].left - min * 60);
          stand(g);
        }
        faces();
      } else {
        t = REAL ? T.today : plan.start;
        show(0);
      }
      await carry(r, spot(), false);
      if (!gone) v.plate.style.visibility = "";
    })();
    return {
      leave,
      jump,
      // One layer up: from the whole plan to the stove, and from the stove to the table, with its clocks going on.
      up: () => quit.click(),
      // The page goes away: everything stops, and what is on the stove stays kept.
      stop() {
        gone = true;
        awake(false);
        clearInterval(beat);
        clearInterval(toss);
        kk.remove();
        root.classList.remove("cooking");
      },
      get state() {
        return { now, pos: { ...pos }, jobs, inside, sauce, lays, star, core, done };
      },
    };
  };
}
