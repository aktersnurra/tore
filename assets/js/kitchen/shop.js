import { T } from "./core";
import { divided } from "./pantry";

/* The shop: you go left from the table, bag in hand, to a stall where what's on the list stands on the shelves in the
   order you walk your store. A tap puts a thing in the bag and leaves its label crossed out on the shelf, so nothing
   moves under your finger; a tap on the label, or on the bag, takes it out again. Everything is in sight at once as
   far as it can be; when it can't, the last shelf is cut in half and a tag says how much is below. */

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
    size = { row: 30, fit: 10 },
    quiet = null; // while something just happened is being said
  const lastIn = [];
  cam.append(stall);

  const left = () => goods.filter((g) => !g.in);
  // The list as the page has it: what's new gets a place at the end, and what's ticked elsewhere is in the bag.
  const stock = () => {
    const list = k.scene().bag;
    for (const it of list) {
      const g = goods.find((x) => x.id === it.id);
      if (g) Object.assign(g, it, { in: g.busy ? g.in : false });
      else goods.push({ ...it, in: false });
    }
    for (const g of goods) if (!g.busy && !list.some((i) => i.id === g.id)) g.in = true;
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
    let c = least;
    while (c < most && Math.ceil(goods.length / c) * low(c) > inner) c++;
    const need = Math.ceil(goods.length / c), fits = Math.floor(inner / low(c)), over = need > fits;
    const row = over ? inner / (fits - .45) : inner / Math.max(need, Math.round(inner / 36));
    size.row = row;
    for (
      const [v, q] of [["--c", c], ["--row", row], ["--s", Math.min((w - 6) / c * .8, row - RAIL - SIGN, 22)]]
    ) {
      stall.style.setProperty(v, q);
    }
    shelves.classList.toggle("long", over);
    // How many letters fit on a label, at its full size.
    size.fit = ((w - 6) / c - 3.8) / (wide ? 1.65 : 2.08);
    dress();
    deeper();
  };
  // How much is further down than you can see.
  const deeper = () => {
    const end = shelves.scrollTop + shelves.clientHeight;
    const n =
      [...shelves.children].filter((b) =>
        !b.classList.contains("in") && b.offsetTop + b.offsetHeight * .7 > end
      ).length;
    below.hidden = !n || !shelves.classList.contains("long");
    below.textContent = `${n} till`;
  };
  shelves.addEventListener("scroll", deeper, { passive: true });

  const dress = () => {
    const kept = new Map([...shelves.children].map((n) => [n.dataset.id, n]));
    goods.forEach((g, i) => {
      const b = kept.get(g.id) || el("button.good", {
        "data-id": g.id,
        style: { "--i": Math.min(i, 14), "--r": `${(i * 53 % 9) - 4}deg` },
        onclick: () => toss(g),
      });
      if (!kept.delete(g.id)) shelves.append(b);
      b.classList.toggle("in", g.in);
      b.setAttribute("aria-pressed", g.in);
      const aisle = g.aisle !== goods[i - 1]?.aisle && AISLES[g.aisle];
      const looks = [g.icon, g.name, g.amount, g.deal?.price, g.deal?.store, size.fit, aisle].join();
      if (b.looks === looks) return;
      b.looks = looks;
      // A long word gets somewhat smaller letters, and a very long one is divided: a name is always read whole.
      const long = Math.max(...g.name.split(" ").map((x) => x.length));
      b.style.setProperty("--f", Math.max(.84, Math.min(1, size.fit / long)).toFixed(2));
      const name = long * .84 > size.fit ? divided(g.name) : g.name;
      b.replaceChildren(
        ...(aisle ? [el("em." + aisle[1], {}, aisle[0])] : []),
        food(g.icon),
        el("b", {}, el("span", {}, T.cap(name)), g.amount && el("u", {}, g.amount)),
        ...(g.deal ? [el("i", {}, g.deal.price, g.deal.store && el("u", {}, g.deal.store))] : []),
      );
    });
    kept.forEach((n) => n.remove());
  };

  /* ---- the line at the top: what's left, and what just happened ---- */
  const head = el("div.roomhead", { "aria-live": "polite" });
  const greet = () => {
    clearTimeout(quiet);
    quiet = null;
    const n = left().length;
    head.replaceChildren(
      el("h2", {}, "Inköp"),
      el(
        "p",
        {},
        n
          ? goods.length > n ? `${n} kvar` : "Tryck på det du lagt i påsen."
          : goods.length
          ? "Allt är med. Vi ses hemma."
          : "Listan är tom.",
      ),
      el("button.sun", { onclick: () => page.go("/shop?scan=1") }, "Skanna"),
    );
  };
  const tell = (text, act, fn, { busy, shut } = {}) => {
    clearTimeout(quiet);
    head.replaceChildren(
      el("p.said" + (busy ? ".busy" : ""), {}, text),
      ...(act
        ? [el("button.sun", { onclick: fn }, act)]
        : shut
        ? [el("button.sun", { onclick: shut }, "Okej")]
        : []),
    );
    // What Tore says stays until it's read, or until there's more.
    quiet = busy || shut ? -1 : setTimeout(greet, 5000);
  };

  /* ---- in the bag, and out of it ---- */
  const toss = async (g) => {
    if (g.busy) return;
    g.busy = true;
    const b = [...shelves.children].find((n) => n.dataset.id === g.id);
    if (!g.in) k.fly(b.querySelector("img"), bag);
    g.in = !g.in;
    const was = lastIn.indexOf(g);
    if (was >= 0) lastIn.splice(was, 1);
    if (g.in) lastIn.push(g);
    dress();
    pack();
    deeper();
    kick(bag, "bump");
    if (g.in && left().length) tell(`${T.cap(g.name)} ligger i påsen.`, "Ångra", () => g.in && toss(g));
    else greet();
    const r = await page.push("tick", { id: g.id });
    g.in = !!r.in;
    g.busy = false;
    set();
  };

  /* ---- the counter below: the slip, a line to write on, the way back, and the bag ---- */
  const line = el("input", {
      placeholder: "Något mer?",
      "aria-label": "Skriv till något på listan",
      autocomplete: "off",
      enterkeyhint: "done",
    }),
    write = el(
      "form.line",
      {
        onsubmit: async (e) => {
          e.preventDefault();
          const v = line.value.trim();
          if (!v) return line.focus();
          line.value = "";
          await page.push("add_line", { line: v });
          shelves.scrollTop = 1e6;
        },
      },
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
    slip.textContent = n ? `${n} kvar` : goods.length ? "Allt med" : "Tom";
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
    const n = k.napkin(
      budget ? `Veckan landar runt ${m.expected} kr` : `Veckan har kostat ${paid || 0} kr`,
      [
        budget && (m.over ? `${m.over} kr över budget.` : `Betalt ${paid || 0} av ${budget} kr.`),
        `I ${m.month_name} har ni handlat för ${m.month} kr.`,
      ].filter(Boolean).join(" "),
      el("button.main", { onclick: () => (k.near.remove(), k.photo()) }, "Fota kvitto"),
      el(
        "button",
        { onclick: () => page.go("/deals") },
        m.offers ? `Erbjudanden, ${m.offers} nya` : "Erbjudanden",
      ),
      el("button", { onclick: () => page.go("/budget") }, "Veckobudget"),
      k.shut(() => k.near.remove()),
    );
    if (m.paid_share !== null) {
      n.querySelector("h3").after(
        el("div.spent" + (m.over ? ".over" : ""), {
          style: { "--paid": m.paid_share, "--lands": Math.max(m.paid_share, m.expected_share) },
        }),
      );
    }
    k.near.replaceChildren(n);
    hud.append(k.near);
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
    if (on && !quiet) greet();
  };

  return {
    open() {
      on = true;
      goods = [];
      lastIn.length = 0;
      shelves.replaceChildren();
      set();
      shelves.scrollTop = 0;
      look(-(k.size().W + 8), 0);
      hud.append(head, strip);
    },
    shut() {
      if (!on) return;
      on = false;
      clearTimeout(quiet);
      quiet = null;
      head.remove();
      strip.remove();
    },
    set() {
      if (on) set(), look(-(k.size().W + 8), 0);
      else arrange();
    },
    tell,
    greet,
    get on() {
      return on;
    },
  };
};
