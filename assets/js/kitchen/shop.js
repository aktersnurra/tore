import { T } from "./core";
import { headline } from "./head";
import { fitted } from "./pantry";

/* The shop: you go left from the table, bag in hand, to a stall where what's on the list stands on the shelves in the
   order you walk your store. A tap puts a thing in the bag and leaves its label crossed out on the shelf, so nothing
   moves under your finger; a tap there again, or on the bag, takes it out. A tap on a label turns it over: how much,
   what it's for, and off the list. Everything is in sight at once as far as it can be; when it can't, the last shelf
   is cut in half and a tag says how much is below. */

const { el, food } = T;
const RAIL = 11; // the shelf's edge, where the labels are
const SIGN = 3.4; // and over a department's first thing its sign
const AISLES = {
  produce: ["Frukt & grönt", "green"],
  herbs_spices: ["Kryddor & örter", "green"],
  meat: ["Kött", "orange"],
  deli: ["Chark", "orange"],
  fish: ["Fisk & skaldjur", "blue"],
  dairy: ["Mejeri & ägg", "blue"],
  frozen: ["Fryst", "blue"],
  bread: ["Bröd", "yellow"],
  canned: ["Konserver", "yellow"],
  condiments: ["Såser & oljor", "yellow"],
  dry_goods: ["Torrvaror", "yellow"],
  beverages: ["Drycker", "grey"],
  household: ["Hushåll", "grey"],
};

/* `k` is what the table lends: its camera and layers, and the way back. */
export const shop = (k) => {
  const { root, cam, hud, at, look, page, kick } = k;
  const shelves = el("div.goods"),
    below = el("button.below", {
      onclick: () => shelves.scrollBy({ top: size.row * 2, behavior: "smooth" }),
    }),
    stall = el("div.stall", { lang: "sv" }, shelves, el("span.awning"), below);
  let goods = [], // this visit's things, in their places
    on = false,
    size = { row: 30, fit: [20, 3.6] },
    set0 = null; // how the shelves were put up when you came: they stay so while you're here
  const lastIn = [];
  cam.append(stall);

  // `off` is a thing taken off the list: its place stays empty, for when it comes back.
  const left = () => goods.filter((g) => !g.in && !g.off);
  // The list as the page has it: what's new gets a place at the end, and what's ticked elsewhere is in the bag.
  const stock = () => {
    const list = k.scene().bag;
    for (const it of list) {
      const g = goods.find((x) => x.id === it.id);
      if (g) Object.assign(g, it, { off: false, in: g.busy ? g.in : false });
      else goods.push({ ...it, in: false, late: set0 !== null });
    }
    for (const g of goods) if (!g.busy && !g.off && !list.some((i) => i.id === g.id)) g.in = true;
  };

  /* ---- as few across as there is room for, so things are as big as they can be ---- */
  const arrange = () => {
    const { W, H, wide } = k.size(), foot = wide ? 32 : 39, top = wide ? 14 : 16;
    const w = wide ? Math.floor(Math.min(W - 8, 186) / 12) * 12 : 96,
      h = H - top - foot + 1.5,
      inner = h - 15;
    at(stall, -(W + 8), top + h / 2 - H / 2);
    stall.style.setProperty("--w", w);
    stall.style.setProperty("--h", h);
    const [least, most] = wide ? [6, 9] : [3, 4], low = (c) => (w - 6) / c * .62 + RAIL;
    const room = `${w} ${h}`;
    if (!on || set0?.room !== room) {
      let c = least;
      while (c < most && Math.ceil(goods.length / c) * low(c) > inner) c++;
      const need = Math.ceil(goods.length / c), fits = Math.floor(inner / low(c));
      set0 = {
        room,
        c,
        row: need > fits ? inner / (fits - .45) : inner / Math.max(need, Math.round(inner / 36)),
      };
    }
    // What's added later goes on the last shelf, or on one more below it.
    const { c, row } = set0, over = Math.ceil(goods.length / c) * row > inner + 1;
    size.row = row;
    for (
      const [v, q] of [["--c", c], ["--row", row], ["--s", Math.min((w - 6) / c * .8, row - RAIL - SIGN, 22)]]
    ) {
      stall.style.setProperty(v, q);
    }
    shelves.classList.toggle("long", over);
    // The room on a label, for letters of its full size.
    size.fit = [(w - 6) / c - 4, wide ? 2.9 : 3.6];
    dress();
    deeper();
  };
  // How much is further down than you can see.
  const deeper = () => {
    const end = shelves.scrollTop + shelves.clientHeight;
    const n =
      [...shelves.children].filter((b) => !b.matches(".in,.off") && b.offsetTop + b.offsetHeight * .7 > end)
        .length;
    below.hidden = !n || !shelves.classList.contains("long");
    below.textContent = `${n} till`;
  };
  shelves.addEventListener("scroll", deeper, { passive: true });

  const dress = () => {
    const kept = new Map([...shelves.children].map((n) => [n.dataset.id, n]));
    goods.forEach((g, i) => {
      const b = kept.get(g.id) || el(
        "div.good" + (g.late ? ".lands" : ""),
        { "data-id": g.id, style: { "--i": g.late ? 0 : Math.min(i, 14), "--r": `${(i * 53 % 9) - 4}deg` } },
        el("button.thing", { onclick: () => toss(g) }),
        el("button.label", { onclick: () => g.in ? toss(g) : turn(g) }),
      );
      if (!kept.delete(g.id)) shelves.append(b);
      const [thing, label] = b.querySelectorAll("button");
      b.classList.toggle("in", g.in);
      b.classList.toggle("off", !!g.off);
      b.inert = !!g.off;
      thing.setAttribute("aria-pressed", g.in);
      const aisle = g.aisle !== goods[i - 1]?.aisle && AISLES[g.aisle];
      const looks = [g.icon, g.name, g.amount, g.deal?.price, g.deal?.store, size.fit, aisle].join();
      if (b.looks === looks) return;
      b.looks = looks;
      const [name, f] = fitted(g.name, ...size.fit, .8);
      b.style.setProperty("--f", f.toFixed(2));
      const says = [T.cap(g.name), g.amount];
      thing.setAttribute("aria-label", [...says, "i påsen"].filter(Boolean).join(", "));
      label.setAttribute("aria-label", [...says, "ändra"].filter(Boolean).join(", "));
      thing.replaceChildren(
        ...(aisle ? [el("em." + aisle[1], {}, aisle[0])] : []),
        food(g.icon),
        ...(g.deal ? [el("i", {}, g.deal.price, g.deal.store && el("u", {}, g.deal.store))] : []),
      );
      label.replaceChildren(
        el("b", {}, el("span", {}, name), ...(g.amount ? [el("u", {}, g.amount)] : [])),
      );
    });
    kept.forEach((n) => n.remove());
  };

  /* ---- the line at the top: what's left, and what just happened ---- */
  const head = headline(() => {
    const n = left().length, all = goods.filter((g) => !g.off).length;
    return [
      el("h2", {}, "Inköp"),
      el(
        "p",
        {},
        n
          ? all > n ? `${n} kvar` : "Tryck på det du lagt i påsen."
          : all
          ? "Allt är med. Vi ses hemma."
          : "Listan är tom.",
      ),
      el("button.sun", { onclick: () => page.go("/shop?scan=1") }, "Skanna"),
    ];
  });
  const { greet, tell } = head;
  const at0 = (g) => [...shelves.children].find((n) => n.dataset.id === g?.id);

  /* ---- in the bag, and out of it ---- */
  const toss = async (g) => {
    if (g.busy) return;
    g.busy = true;
    if (!g.in) k.fly(at0(g).querySelector("img"), bag);
    g.in = !g.in;
    const was = lastIn.indexOf(g);
    if (was >= 0) lastIn.splice(was, 1);
    if (g.in) lastIn.push(g);
    dress();
    pack();
    deeper();
    kick(bag, "bump");
    const undo = () => g.in && toss(g);
    if (!g.in) tell(`${T.cap(g.name)} står på hyllan igen.`, { undo: null });
    else tell(left().length ? `${T.cap(g.name)} ligger i påsen.` : "Allt är med. Vi ses hemma.", { undo });
    const r = await page.push("tick", { id: g.id });
    g.in = !!r.in;
    g.busy = false;
    set();
  };

  /* ---- a label turned over: how much, what it's for, and off the list ---- */
  const turn = async (g) => {
    const says = await page.push("label", { id: g.id });
    if (!on) return;
    let open = false;
    const step = (by) => async () => paint(await page.push("amount", { id: g.id, by }));
    const paint = (now) => {
      if (now.amount === undefined) return k.unsheet();
      k.sheet([el(
        "div.napkin",
        {},
        el("h3", {}, T.cap(g.name)),
        el(
          "p",
          {},
          [
            now.meal ? `${T.cap(now.meal)}.` : now.basic ? "Köps ofta." : "Skriven för hand.",
            now.home !== null && athome(now.home),
            g.deal && `${g.deal.price}${g.deal.store ? ` på ${g.deal.store}` : ""} den här veckan.`,
          ].filter(Boolean).join(" "),
        ),
        k.stepper("Mängd", now.amount || "1", now.less && step(-1), step(1)),
        el(
          "div.btns.pair",
          {},
          k.slot(".main", "I påsen", () => (k.unsheet(), toss(g))),
          k.slot("", "Ta av listan", () => off(g)),
          k.shut(k.unsheet),
        ),
      )], open);
      open = true;
    };
    paint(says);
  };
  const athome = (amount) => `Du har ${amount || "det"} hemma.`;
  const off = async (g) => {
    k.unsheet();
    g.off = true;
    dress();
    pack();
    tell(`${T.cap(g.name)} är av listan.`, { undo: () => page.push("undo", {}) });
    await page.push("unlist", { id: g.id });
  };

  /* ---- something written on the line lands on the shelf, and what's there already gives a wave ---- */
  const add = async (text) => {
    line.value = "";
    hint([]);
    const r = await page.push("add_line", { line: text });
    if (!r.ok) return;
    const g = goods.find((x) => x.id === r.id), b = at0(g), name = T.cap(r.name);
    const home = r.home === null ? "" : ` ${athome(r.home)}`;
    if (r.new) {
      const undo = () => {
        if (g) g.off = true;
        return page.push("off_list", { names: [r.name] });
      };
      tell(`${name} på listan.${home}`, { undo });
    } else {
      tell(`${name} står redan på listan.${home}`);
      b && k.kick(b, "waves");
    }
    b?.scrollIntoView({ block: "nearest", behavior: T.still.matches ? "auto" : "smooth" });
  };
  // What it could be, as you write.
  const hints = el("div.hints", { role: "group", "aria-label": "Förslag" });
  let asked = 0, wait = null;
  const hint = (foods) => {
    clearTimeout(wait);
    ++asked;
    hints.replaceChildren(
      ...foods.map((f) => {
        const [name, small] = fitted(f.name, 19, 3.4, .8);
        return el(
          "button",
          { onclick: () => (add(f.line), line.focus()) },
          food(f.icon),
          el("b", { style: { "font-size": `${small}em` } }, name),
          (f.listed || f.home) && el("i", {}, f.listed ? "på listan" : "hemma"),
        );
      }),
    );
  };
  const suggest = () => {
    clearTimeout(wait);
    const text = line.value.trim(), mine = ++asked;
    if (text.length < 2) return hint([]);
    wait = setTimeout(async () => {
      const { foods = [] } = await page.push("suggest", { text });
      if (mine === asked) hint(foods);
    }, 140);
  };

  /* ---- the counter below: the slip, a line to write on, the way back, and the bag ---- */
  const line = el("input", {
      placeholder: "Något mer?",
      "aria-label": "Skriv till något på listan",
      autocomplete: "off",
      enterkeyhint: "done",
      oninput: suggest,
    }),
    write = el(
      "form.line",
      {
        onsubmit: (e) => {
          e.preventDefault();
          const v = line.value.trim();
          v ? add(v) : line.focus();
        },
      },
      hints,
      line,
      el("button.sun", { type: "submit", "aria-label": "Lägg till" }, "+"),
    ),
    slip = el("b.slip"),
    got = el("span.greens"),
    bag = el(
      "button.bag",
      {
        onclick: () => lastIn.length ? toss(lastIn[lastIn.length - 1]) : tell("Tryck på en vara på hyllan."),
      },
      T.bag(got, slip),
    );
  // What went in last sticks up out of the bag: that is what a tap on it takes out.
  const pack = () => {
    const n = left().length, last = lastIn[lastIn.length - 1];
    got.replaceChildren(...lastIn.slice(-3).reverse().map((g) => food(g.icon)));
    slip.textContent = n ? `${n} kvar` : goods.some((g) => !g.off) ? "Allt med" : "Tom";
    bag.setAttribute("aria-label", last ? `Påsen. Ta upp ${last.name} igen` : `Påsen, ${slip.textContent}`);
  };

  /* ---- the slip in the till: what the week has cost, and pulled out where it lands ---- */
  const till = el("button.till", { onclick: () => pull() });
  const ring = () => {
    const { paid, budget, over } = k.scene().money;
    const [sum, of] = paid || budget
      ? [`${paid || 0} kr`, budget ? `av ${budget}` : "i veckan"]
      : ["Kvitto", "fota det"];
    till.classList.toggle("over", over);
    till.replaceChildren(el("span", {}, "Veckan"), el("b", {}, sum), el("span", {}, of));
    till.setAttribute("aria-label", `Veckan: ${sum} ${of}`);
  };
  const pull = async () => {
    const m = await page.push("till", {}), { paid, budget } = k.scene().money;
    if (!on) return;
    // When what's paid has passed what the plan was thought to cost, there's no guess left to give.
    const n0 = left().length, landed = !budget || m.expected === paid;
    const n = k.napkin(
      landed ? `Veckan har kostat ${paid || 0} kr` : `Veckan landar runt ${m.expected} kr`,
      [
        budget &&
        (m.over
          ? `${m.over} kr över budget.`
          : landed
          ? `Budgeten är ${budget} kr.`
          : `Betalt ${paid || 0} av ${budget} kr.`),
        landed && n0 > 0 && `${n0} ${n0 === 1 ? "vara" : "varor"} kvar att köpa.`,
        `I ${m.month_name} har ni handlat för ${m.month.replaceAll(" ", "\u00a0")}\u00a0kr.`,
      ].filter(Boolean).join(" "),
      el("button.main", { onclick: () => (k.unsheet(), k.photo()) }, "Fota kvitto"),
      el(
        "button",
        { onclick: () => page.go("/deals") },
        m.offers ? `Erbjudanden, ${m.offers} nya` : "Erbjudanden",
      ),
      el("button", { onclick: () => page.go("/budget") }, "Veckobudget"),
      k.shut(k.unsheet),
    );
    if (m.paid_share !== null) {
      n.querySelector("h3").after(
        el("div.spent" + (m.over ? ".over" : ""), {
          style: { "--paid": m.paid_share, "--lands": Math.max(m.paid_share, m.expected_share) },
        }),
      );
    }
    k.sheet([n]);
  };

  const strip = el(
    "div.strip.till-strip",
    {},
    till,
    el(
      "div.two",
      {},
      write,
      el("div.ways", {}, el("button", { onclick: () => k.leave() }, "Bordet"), k.asList("/shop")),
    ),
    bag,
  );

  const set = () => {
    stock();
    arrange();
    pack();
    ring();
    on && head.set();
  };

  return {
    open() {
      goods = [];
      set0 = null;
      lastIn.length = 0;
      shelves.replaceChildren();
      set();
      on = true;
      shelves.scrollTop = 0;
      look(-(k.size().W + 8), 0);
      hud.append(head.node, strip);
      greet();
    },
    shut() {
      if (!on) return;
      on = false;
      hint([]);
      line.value = "";
      head.stop();
      strip.remove();
    },
    node: stall,
    set() {
      if (on) set(), look(-(k.size().W + 8), 0);
      else arrange();
    },
    // What Tore says, when he's asked from here.
    tell: (text, act, fn, more) => tell(text, { act, fn, ...more }),
    greet,
    get on() {
      return on;
    },
  };
};
