import { T } from "./core";
import { beside } from "./desk";
import { light } from "./light";
import { fitted, pantry, tag } from "./pantry";
import { shop as stalls } from "./shop";

/* Bordet: the whole app is one kitchen you look down on. The week is seven plates on a table, with a smaller one where
   there's a lunch too. What's baked has a stand of its own at the corner. What's at home stands on the shelf above and
   in the fridge and cupboards over it (`pantry.js`), and the bag, the recipe book and a pan wait on the counter. You
   lean in on what you touch.

   The page (`ToreWeb.KitchenLive`) owns what is true. The table moves things at once when they're touched, tells the
   page, and is set again from what the page answers (`update`). */

const { el, food, art, dishes } = T;
const RAD = Math.PI / 180;
// Tonight in the middle, the next six days round it, clockwise from the top.
const SEATS = [
  { x: 0, y: 0, s: 38 },
  ...Array.from({ length: 6 }, (_, i) => ({
    x: 32.4 * Math.sin(i * 60 * RAD),
    y: -32.4 * Math.cos(i * 60 * RAD),
    s: 23,
  })),
];
// A lunch is a small plate before its dinner, going round. Tonight's makes room for it.
const LUNCHES = [
  { x: -19.5, y: 1, s: 14 },
  ...Array.from({ length: 6 }, (_, i) => ({
    x: 38.5 * Math.sin((i * 60 - 23) * RAD),
    y: -38.5 * Math.cos((i * 60 - 23) * RAD),
    s: 13,
  })),
];
const BESIDE = { x: 3, y: 0, s: 34 };
// Where things stand: on a phone the counter is below the table, on a wide screen on either side of it. The wall shows
// all round the table, which reaches 46 up and 47.6 down: the shelf hangs down to 4.4 below `board`.
const TALL = {
  table: [0, -.6],
  shelf: { y: -62.2, from: -42, step: 12, n: 8, board: -53.7, w: 98 },
  bag: [-33, 64],
  book: [0, 63],
  pan: [29, 66],
  make: [27, 80.2],
  stand: [41, 35.5, 17],
  lean: { x: 0, y: -38, s: 66, r: 50, squash: .86, across: 95 },
  dial: { x: 0, y: -41 },
};
const WIDE = {
  table: [0, 6.6],
  shelf: { y: -54.5, from: -84, step: 12, n: 15, board: -46, w: 186 },
  bag: [-72, 40],
  book: [70, -14],
  pan: [70, 27],
  make: [73, 46],
  stand: [-72, 6, 20],
  lean: { x: -46, y: -4, s: 62, r: 46, squash: 1, across: 92 },
  dial: { x: -45, y: 2 },
};
// On a desk there's room beside the table for the list and the open book (`desk.js`), and more of it the broader the
// screen is. Tore talks in the corner at the bottom left, by the shelf where he stands.
const deskOf = (W, H) => {
  const board = 20 - H / 2, top = board + 7.5, room = H / 2 - top, n = Math.floor((W - 16) / 12);
  const side = W / 2 - 50, w = Math.min(58, side - 5), x = 50 + side / 2 - .5;
  // The bag stands tall with the list on its front, and reaches down to what Tore says.
  const bag = room - 18, book = room * .6;
  return {
    table: [0, (board + 4 + H / 2) / 2 - .6],
    shelf: { y: board - 8.5, from: 6 - n * 6, step: 12, n, board, w: W - 10 },
    bag: [-x, top - 4 + bag / 2, w, bag],
    pad: [-x - w * .1, top - 4 + bag * .655, w * .74, bag * .65],
    spread: [x, top + book / 2, w, book],
    pan: [x - 4, top + book + 16.5],
    make: [x, top + book + 34],
    stand: [43.5, H / 2 - 11.5, 17],
    lean: { x: -W / 4, y: -4, s: 62, r: 46, squash: 1, across: W / 2 + 2 },
    dial: { x: 54 - W / 2, y: 2, s: .93 },
  };
};
// A phone taller than the scene needs a longer table: `long` more of it, what hangs above it further up and the
// counter further down, so the week's plates get the room.
const longer = (long) => {
  const up = ([x, y, ...more]) => [x, y + long / 2, ...more], { shelf } = TALL;
  return {
    ...TALL,
    long,
    shelf: { ...shelf, y: shelf.y - long / 2, board: shelf.board - long / 2 },
    bag: up(TALL.bag),
    book: up(TALL.book),
    pan: up(TALL.pan),
    make: up(TALL.make),
    stand: up(TALL.stand),
  };
};
const tilt = (i, by) => (i * 53 % (2 * by + 1)) - by;
const list = (names) =>
  names.length < 2 ? names.join("") : `${names.slice(0, -1).join(", ")} och ${names[names.length - 1]}`;
const low = (s) => s.charAt(0).toLowerCase() + s.slice(1);

const BOOK =
  '<svg viewBox="0 0 100 116" aria-hidden="true"><path d="M12 10h70c6 0 10 4 10 10v84c0 5-4 8-9 8H14c-6 0-10-4-10-10V18c0-5 3-8 8-8z" fill="#14255c" opacity=".25" transform="translate(3 4)"/><path d="M14 98h72v11H14c-7 0-7-11 0-11z" fill="#fff"/><path d="M14 101h70M14 104.500h70" stroke="#d9cfe0" stroke-width="1.400"/><path d="M12 6h72c4 0 7 3 7 7v86H14c-6 0-10 4-10 8V14c0-5 3-8 8-8z" fill="#2c5bd0"/><path d="M12 6h9v93h-7c-5 0-8 2-10 5V14c0-5 3-8 8-8z" fill="#1d3f99"/><circle cx="55" cy="44" r="25" fill="#fff"/><circle cx="55" cy="44" r="18" fill="none" stroke="#2c5bd0" stroke-width="2"/><path d="M50 30c0 7 1 9 3.200 10L52 57c0 3 6 3 6 0l-1.200-17c2.200-1 3.200-3 3.200-10h-2v8h-1.500v-8h-3v8H52v-8z" fill="#d3301b"/><path d="M71 6h9v25l-4.500-5-4.500 5z" fill="#ffd84d"/></svg>';

export const mount = (root, page) => {
  let scene = page.read("scene"), days = scene.days, W = 100, H = 205, P = TALL, wide = false;
  let open = null, // what is leaned in over: a spot, "bag", "home", "book", or null
    moving = null, // a plate that waits for the day it goes to
    placing = null, // a dish that waits for a day
    carrying = null, // a plate in the hand
    asked = null, // a lunch being chosen, where there was none
    laid = null, // the dinner that is being timed
    stove = null; // the dinner on the stove
  const plates = {}, extras = T.kept("sides") || {}, chosen = {};
  const cam = el("div.cam"), hud = el("div.hud"), near = el("div.near-plate"), bubble = el("div.bubble");
  root.classList.add("tb");
  bubble.setAttribute("aria-live", "polite");
  /* ---- the spots: a day's dinner, its lunch, and what's baked. A day is its dinner, and the others are named after
     it: "2026-12-26", "2026-12-26-lunch", "2026-12-26-bake". ---- */
  let spots = new Map();
  const day = (key) => spots.get(key);
  const isBake = (id) => dishes[id]?.type === "baking";
  const dateOf = (key) => key.slice(0, 10);
  const lunchOf = (key) => day(`${dateOf(key)}-lunch`);
  // Tonight is only for dinner.
  const byDay = (name) => name.replace(/^i ?kväll/, "i dag").replace(/^I ?kväll/, "I dag");
  const lay0 = () => {
    spots = new Map();
    days.forEach((d, i) => {
      const today = byDay(d.name) !== d.name, key = `${d.key}-lunch`;
      spots.set(d.key, Object.assign(d, { meal: "dinner", i }));
      spots.set(key, {
        key,
        meal: "lunch",
        i,
        name: `till lunch ${byDay(d.name)}`,
        flag: "Lunch",
        dish: d.lunch?.dish || null,
        done: d.lunch?.done || null,
        made: !!d.lunch?.made,
        // On a free day an empty plate is set out, while there's still time for lunch.
        offered: d.lunch_day && !(today && T.today > 14 * 60),
      });
    });
    for (const b of scene.bakes || []) {
      spots.set(b.key, { ...b, meal: "bake", name: byDay(b.name), flag: byDay(b.flag) });
    }
    if (![...spots.values()].some((q) => q.meal === "bake")) standFor(bakeDay());
  };
  // The stand, for something baked that day.
  const standFor = (d) => {
    const key = `${d.key}-bake`;
    if (!spots.has(key)) {
      spots.set(key, {
        key,
        meal: "bake",
        day: d.key,
        name: byDay(d.name),
        flag: byDay(d.flag),
        dish: null,
        done: null,
      });
    }
    return key;
  };
  // Baking is for a free day that has none yet, or the first day that hasn't.
  const bakeDay = () => {
    const none = days.filter((d) => !day(`${d.key}-bake`)?.dish);
    return none.find((d) => d.lunch_day) || none[0] || days[0];
  };
  const shown = () =>
    [...spots.values()].filter((q) =>
      q.meal === "lunch"
        ? q.dish || q.offered || q.key === asked || waiting()
        : q.meal !== "bake" || q.dish || ![...spots.values()].some((z) => z.meal === "bake" && z.dish)
    );
  // A dish is on its way somewhere: a lunch could be the place for it, unless it's something baked.
  const waiting = () =>
    carrying ? carrying !== "bake" : moving ? day(moving)?.meal !== "bake" : !!placing && !isBake(placing.id);
  const hasLunch = (d) => {
    const q = lunchOf(d.key);
    return !!(q && (q.dish || q.offered || q.key === asked || waiting()));
  };
  // Where a spot is, in the camera's unit.
  const seatOf = (q) => {
    if (q.meal === "bake") {
      const n = [...spots.values()].filter((z) => z.meal === "bake" && z.dish).findIndex((z) =>
          z.key === q.key
        ),
        [x, y, size] = P.stand;
      return { x: x - Math.max(0, n) * 4, y: y - Math.max(0, n) * 5, s: size };
    }
    const c = q.meal === "lunch" ? LUNCHES[q.i] : q.i === 0 && hasLunch(q) ? BESIDE : SEATS[q.i];
    return { x: c.x + P.table[0], y: c.y * (1 + (P.long || 0) / 65) + P.table[1], s: c.s };
  };
  const at = (n, x, y) => {
    n.style.setProperty("--x", x);
    n.style.setProperty("--y", y);
    return n;
  };
  const kick = (n, cls) => {
    n.classList.remove(cls);
    void n.offsetWidth;
    n.classList.add(cls);
  };

  /* ---- the dishes, as the page sends them ---- */
  const learn = () => {
    for (const d of page.read("dishes") || []) {
      const was = dishes[d.id], raw = JSON.stringify(d);
      if (was && was.raw === raw) continue;
      T.learnFoods(d.cuts);
      const read = T.readScore({ name: d.name, min: d.min, art: d.art, parts: d.moves });
      dishes[d.id] = {
        ...d,
        raw,
        min: d.min || T.minutes(read) || 30,
        draw: d.draw ? T.readDrawing(d.draw) : null,
        lacks: d.parts.filter((p) => p[3] === "missing").map((p) => p[2]),
        waits: d.parts.filter((p) => p[3] === "listed").map((p) => p[2]),
      };
      if (dishes[d.id].draw) T.keepParts(dishes[d.id].draw);
      if (read) T.scores[d.id] = read.parts;
      else delete T.scores[d.id];
    }
  };
  // A plate from the book: how it looks, before what it takes is known.
  const face0 = (d) =>
    dishes[d.id] || { ...d, parts: d.art.map((k) => [k]), draw: d.draw ? T.readDrawing(d.draw) : null };

  /* ---- the camera ---- */
  const look = (x = 0, y = 0, s = 1, atX = 0, atY = 0) => {
    cam.style.transform = `translate(calc(var(--u) * ${atX - x * s}), calc(var(--u) * ${
      atY - y * s
    })) scale(${s})`;
  };

  /* ---- what Tore says, with at most one thing to do about it ---- */
  let quiet = null;
  const say = (text, act, fn, more = {}) => {
    clearTimeout(quiet);
    bubble.classList.toggle("busy", !!more.busy);
    bubble.classList.toggle("answer", !!more.answer);
    bubble.hidden = !text;
    if (!text) return;
    const ways = [
      act && el("button", { onclick: fn }, act),
      more.shut && el("button.shut", { onclick: more.shut }, more.no || "Okej"),
    ].filter(Boolean);
    // What he asks stands by its answers, below what else he says.
    const asks = more.no ? text.search(/[^.!?\n]*\?\s*$/) : text.length;
    bubble.replaceChildren(...[
      asks > 0 && el("p", {}, text.slice(0, asks).trim()),
      more.no && el("p.asks", {}, text.slice(asks).trim()),
      ways.length > 0 && el("div.then", {}, ways),
    ].filter(Boolean));
    kick(bubble, "pop");
    if (more.ms) quiet = setTimeout(() => greet(), more.ms);
  };
  const undo = async () => {
    say("Som det var.", null, null, { ms: 2600 });
    const r = await page.push("undo", {});
    if (r.ok === false) say("Det går inte att ångra längre.", null, null, { ms: 4000 });
  };
  // What is worth knowing when nothing has just happened.
  const greet = () => {
    // With a dinner on the stove, that's it, and its own line says so.
    if (saved()) return say("");
    const n = scene.note, due = scene.shelf.filter((i) => i.soon), soon = due.filter((i) => i.days >= 0);
    if (n) {
      return say(
        n.text + ".",
        n.label,
        n.act === "bag" ? () => shop() : async () => {
          bump();
          say(`${T.cap(list(n.names))} ligger på listan.`, "Ångra", async () => {
            await page.push("off_list", { names: n.names });
            greet();
          });
          await page.push(n.act, { names: n.names });
        },
      );
    }
    if (soon.length) {
      const a = soon.filter((i) => i.soon === soon[0].soon).slice(0, 2).map((i) => low(i.name));
      return say(`${T.cap(list(a))}: ${soon[0].soon}. Lägg i pannan så hittar jag en rätt.`);
    }
    // Past its date is nothing to cook without looking at it first.
    const past = [...new Set(due.map((i) => low(i.name)))];
    if (past.length) {
      return say(
        `${past.length > 2 ? `${past.length} saker` : T.cap(list(past))} har gått ut.`,
        "Se efter",
        () => (enter(), larder.firsts()),
      );
    }
    if (days.every((d) => !d.dish)) {
      return say("Bordet är tomt.", "Planera veckan", () => tell("Planera veckan"));
    }
    say(T.kept("moved") ? "" : "Dra en tallrik dit du vill ha den.");
  };

  /* ---- the table ---- */
  const cloth = el("div.cloth");
  cam.append(cloth);
  const daylight = light(root, cloth);
  const flags = {};
  const put = (p, q) => {
    const s = seatOf(q);
    at(p, s.x, s.y);
    p.style.setProperty("--s", s.s);
    p.classList.toggle("lunch", q.meal === "lunch");
    p.classList.toggle("stand", q.meal === "bake");
  };
  // Dinner is on the table for as long as it takes to eat it.
  const eaten = (d) => d.done && d.meal !== "bake" && Date.now() - d.done > 40 * 6e4;
  const named = (d, dish = dishes[d.dish], over = dish && eaten(d)) =>
    `${
      d.meal === "dinner" ? d.long : d.meal === "lunch" ? T.cap(d.name) : dish ? `Bak ${d.name}` : "Kakfatet"
    }: ${
      dish
        ? [
          dish.name,
          ...(extras[d.key] || []).filter((k) => dishes[k]).map((k) => `med ${low(dishes[k].name)}`),
        ]
          .join(" ") + (over
            ? ", uppäten"
            : d.done
            ? (d.meal === "bake" ? ", bakat" : ", lagad")
            : d.made
            ? ", redan lagad"
            : "")
        : d.out
        ? "ni äter ute"
        : d.off
        ? "ingen middag"
        : d.meal === "bake"
        ? "baka något"
        : "inget planerat"
    }`;
  const face = (p, d) => {
    const dish = dishes[d.dish],
      over = dish && eaten(d),
      beside = dish ? (extras[d.key] || []).filter((k) => dishes[k]) : [];
    p.replaceChildren(
      ...over
        ? []
        : beside.map((k, i) => el("span.xtra", { style: { "--a": `${besides(d)[i]}deg` } }, art(dishes[k]))),
      over
        ? ""
        : dish
        ? art(dish)
        : el("span.out", {}, d.out ? "Ute" : d.off ? "–" : d.meal === "lunch" ? "Lunch" : "+"),
    );
    p.classList.toggle("bare", !dish);
    p.classList.toggle("done", !!d.done);
    p.classList.toggle("over", !!over);
    if (over) p.insertAdjacentHTML("afterbegin", T.eaten(dish));
    if (dish && d.done && !over && d.meal !== "bake") {
      p.append(el("span.steam", {}, el("i"), el("i"), el("i")));
    }
    if (dish && d.made && !d.done) p.append(el("span.dome"));
  };
  // The small plates beside a dinner keep to the side where its lunch isn't.
  const besides = (d) => {
    if (d.meal !== "dinner" || !hasLunch(d)) return [-52, 52, 128];
    const a = seatOf(d), b = seatOf(lunchOf(d.key)), to = Math.atan2(b.x - a.x, a.y - b.y) / RAD;
    const off = (x) => Math.abs((x - to + 540) % 360 - 180);
    return [-52, 52, 128, -128].sort((x, y) => off(y) - off(x));
  };
  const set = () => {
    const here = shown(), keys = new Set(here.map((q) => q.key));
    for (const k in plates) {
      if (!keys.has(k)) {
        const [p, f] = [plates[k], flags[k]];
        delete plates[k];
        delete flags[k];
        f.remove();
        p.classList.add("leaves");
        setTimeout(() => p.remove(), T.still.matches ? 0 : 220);
      }
    }
    for (const d of here) {
      let p = plates[d.key];
      if (!p) {
        p = plates[d.key] = el("button.plate" + (d.meal === "dinner" ? "" : ".comes"));
        p.dataset.day = d.key;
        grab(p);
        flags[d.key] = el("span.daytag");
        cam.append(p, flags[d.key]);
      }
      if (open !== d.key) put(p, d);
      p.setAttribute("aria-label", named(d));
      const s = seatOf(d), flag = flags[d.key];
      // Tonight's hangs on its own plate, clear of the one below, and on the left a day's keeps clear of its lunch.
      const aside = d.meal === "dinner" && d.i > 4 && hasLunch(d) ? 3.5 : 0;
      at(flag, s.x + aside, s.y + s.s / 2 - (d.meal !== "dinner" ? .4 : d.i ? 1.5 : 4.4));
      flag.textContent = d.meal === "bake" && !d.dish
        ? "Baka"
        : d.done && d.meal === "bake"
        ? "Nybakat"
        : d.flag;
      flag.hidden = d.meal === "lunch" && !d.dish;
      flag.className = "daytag" + (d.meal === "dinner" ? "" : ` ${d.meal}`) +
        (d.meal === "dinner" && d.i === 0 ? " lit" : "");
      const looks = [
        d.dish,
        d.out,
        d.off,
        !!d.done,
        !!d.made,
        eaten(d),
        dishes[d.dish] && dishes[d.dish].raw.length,
        extras[d.key],
        extras[d.key] && besides(d),
      ].join();
      if (p.looks !== looks && !root.classList.contains("laying")) {
        const turn = p.looks !== undefined && p.is !== d.dish && !p.still;
        p.looks = looks;
        p.is = d.dish;
        p.still = false;
        if (turn) {
          p.classList.add("turn");
          setTimeout(() => {
            face(p, day(p.dataset.day) || d);
            p.classList.remove("turn");
          }, T.still.matches ? 0 : 230);
        } else face(p, d);
      }
    }
  };

  // Two plates change places: they slide past each other, and the page hears about it.
  const swap = async (a, b) => {
    if (a === b) return;
    const A = day(a), B = day(b), p = plates[a], q = plates[b];
    // Only a dinner is eaten out or skipped: that doesn't follow to a lunch.
    const held = (s, to) =>
      s.dish ? { dish: s.dish, out: false, off: false, done: s.done, made: s.made } : {
        dish: null,
        out: to.meal === "dinner" && !!s.out,
        off: to.meal === "dinner" && !!s.off,
        done: null,
        made: false,
      };
    const [ha, hb] = [held(A, B), held(B, A)];
    Object.assign(A, hb);
    Object.assign(B, ha);
    [extras[a], extras[b]] = [extras[b], extras[a]];
    keepSides();
    plates[a] = q;
    plates[b] = p;
    q.dataset.day = a;
    p.dataset.day = b;
    for (const [n, d] of [[p, B], [q, A]]) {
      n.classList.add("up");
      n.is = d.dish;
      n.still = true;
      put(n, d);
      setTimeout(() => n.classList.remove("up"), 420);
    }
    T.keep("moved", true);
    const d = dishes[B.dish] ? B : A;
    say(
      `${dishes[d.dish] ? T.short(dishes[d.dish]) : "Bytt"} ${dishes[d.dish] ? d.name : ""}.`.replace(
        " .",
        ".",
      ),
      "Ångra",
      undo,
    );
    await page.push("swap", { a, b });
  };
  const serve = async (key, id) => {
    const d = day(key), was = d.dish !== id && dishes[d.dish];
    asked = null;
    delete extras[key];
    keepSides();
    Object.assign(d, { dish: id, out: false, off: false, done: null, made: false });
    set();
    say(
      `${T.short(dishes[id])} ${d.name}${was ? `, i stället för ${low(T.short(was))}` : ""}.`,
      "Ångra",
      undo,
    );
    await page.push("serve", { day: key, dish: id });
  };
  const clear = async (key, out) => {
    const d = day(key), none = { dinner: "Ingen middag", lunch: "Ingen lunch", bake: "Inget bak" }[d.meal];
    const text = `${none} ${d.name.replace("till lunch ", "")}.`;
    if (!out && !d.dish && !d.out) return say(text);
    delete extras[key];
    Object.assign(d, { dish: null, out, off: !out && d.meal === "dinner", done: null, made: false });
    home();
    say(out ? `Ni äter ute ${d.name}.` : text, "Ångra", undo);
    await page.push("clear", { day: key, out });
  };
  // Another day for something baked. The stand stays where it is, and only its flag changes.
  const rebake = async (key, d) => {
    const b = day(key), to = `${d.key}-bake`;
    if (key === to) return say("Den står kvar.", null, null, { ms: 2600 });
    if (!spots.has(to)) {
      spots.delete(key);
      spots.set(to, Object.assign(b, { key: to, day: d.key, name: byDay(d.name), flag: byDay(d.flag) }));
      for (const m of [plates, flags]) {
        m[to] = m[key];
        delete m[key];
      }
      plates[to].dataset.day = to;
      set();
      kick(flags[to], "pop");
    }
    say(`${T.short(dishes[b.dish])} ${byDay(d.name)}.`, "Ångra", undo);
    await page.push("swap", { a: key, b: to });
  };
  const keepSides = () =>
    T.keep(
      "sides",
      Object.fromEntries(Object.entries(extras).filter(([k, v]) => v && v.length && k >= days[0].key)),
    );

  /* ---- pick up, carry, put down. A tap opens. ---- */
  const carry = (node, { over, drop, tap, start, stop }) => {
    node.addEventListener("pointerdown", (e) => {
      if (e.button) return;
      const x0 = e.clientX, y0 = e.clientY;
      let on = false, to = null;
      try {
        node.setPointerCapture(e.pointerId);
      } catch {}
      const move = (ev) => {
        const dx = ev.clientX - x0, dy = ev.clientY - y0;
        if (!on && Math.hypot(dx, dy) > 7 && !open) {
          on = true;
          node.classList.add("held");
          start && start();
        }
        if (!on) return;
        node.style.translate = `${dx}px ${dy}px`;
        const n = over(ev.clientX, ev.clientY);
        if (n !== to) {
          to && to.classList.remove("near");
          n && n.classList.add("near");
          to = n;
        }
      };
      const end = (ev) => {
        node.removeEventListener("pointermove", move);
        node.removeEventListener("pointerup", end);
        node.removeEventListener("pointercancel", end);
        to && to.classList.remove("near");
        node.classList.remove("held");
        node.style.translate = "";
        if (on) {
          node.dataset.dragged = "1";
          setTimeout(() => delete node.dataset.dragged, 60);
          if (ev.type === "pointerup" && to) drop(to);
          stop && stop();
        }
      };
      node.addEventListener("pointermove", move);
      node.addEventListener("pointerup", end);
      node.addEventListener("pointercancel", end);
    });
    node.addEventListener("click", () => {
      if (!node.dataset.dragged) tap();
    });
  };
  // The one the finger is over; of a small plate on a big one, the one whose middle is nearest for its size.
  const hit = (nodes, x, y, skip) => {
    let best = null, least = .55;
    for (const n of nodes) {
      if (n === skip) continue;
      const r = n.getBoundingClientRect(),
        d = Math.hypot(x - r.x - r.width / 2, y - r.y - r.height / 2) / r.width;
      if (d < least) [best, least] = [n, d];
    }
    return best;
  };
  // Where a dish can go: any meal, or for something baked a day.
  const goals = (bake) =>
    Object.values(plates).filter((p) => {
      const { meal } = day(p.dataset.day) || {};
      return bake ? meal === "dinner" : meal !== "bake";
    });
  const grab = (p) =>
    carry(p, {
      over: (x, y) => hit(goals(day(p.dataset.day).meal === "bake"), x, y, p),
      start: () => {
        const q = day(p.dataset.day);
        carrying = q.meal;
        root.classList.add("carrying");
        set();
      },
      stop: () => {
        carrying = null;
        root.classList.remove("carrying");
        set();
      },
      drop: (n) => go(p.dataset.day, n.dataset.day),
      tap: () => {
        const key = p.dataset.day;
        if (placing) return place(key);
        if (moving) {
          const from = moving;
          stopMoving();
          return from === key ? say("Den står kvar.", null, null, { ms: 2600 }) : go(from, key);
        }
        if (open) return home();
        dishes[day(key).dish] ? lean(key) : choose(key);
      },
    });
  const go = (from, to) => day(from).meal === "bake" ? rebake(from, day(dateOf(to))) : swap(from, to);
  const stopMoving = () => {
    moving && plates[moving] && plates[moving].classList.remove("up");
    moving = null;
    root.classList.remove("moving");
    set();
  };

  /* ---- a dish in the hand, on its way to a day ---- */
  const hold = (id) => {
    drop0();
    home();
    const p = el(
      "button.plate.fresh",
      { "aria-label": `${dishes[id].name}, tryck på dagen den ska till` },
      art(dishes[id]),
    );
    at(p, ...P.pan);
    p.style.setProperty("--s", 27);
    carry(p, {
      over: (x, y) => hit(goals(isBake(id)), x, y),
      drop: (n) => place(n.dataset.day),
      tap: () => place(days.find((d) => !d.dish && !d.out)?.key || days[0].key),
    });
    placing = { id, p };
    root.classList.add("moving", "placing");
    set();
    cam.append(p);
    say(`${dishes[id].name}. Tryck på dagen den ska till.`, "Avbryt", () => {
      drop0();
      greet();
    });
    // Picked up with the keyboard, the plates are where you go next.
    if (document.activeElement?.matches(":focus-visible")) {
      plates[(days.find((d) => !d.dish && !d.out) || days[0]).key].focus();
    }
  };
  const place = (key) => {
    const { id } = placing;
    drop0();
    emptyPan();
    serve(isBake(id) ? standFor(day(dateOf(key))) : key, id);
  };
  const drop0 = () => {
    placing && placing.p.remove();
    placing = null;
    root.classList.remove("moving", "placing");
    set();
  };

  /* ---- leaning in ---- */
  const lean0 = (key, cls = "close") => {
    open = key;
    root.classList.add(cls);
    page.busy(true);
    near.remove();
    aim();
  };
  // Only what you can see can be reached: the rest is out of the way of a keyboard and a screen reader too.
  const aim = () => {
    const at0 = open === "home" ? larder.node : open === "bag" ? stall.node : null;
    for (const n of cam.children) {
      n.inert = at0
        ? n !== at0
        : [larder.node, stall.node].includes(n) || (open !== null && !n.matches(".mine,.dial"));
    }
    // On a desk Tore is there to ask whatever you're doing.
    const reached = ["desk", "asking"].some((c) => root.classList.contains(c));
    talk.inert = open !== null && !reached;
    cam.inert = !!stove;
    hud.inert = !!stove && !reached;
  };
  // On a phone the stove's buttons are where the line to Tore is, so his face by the step brings the line up, and it
  // goes again when he has answered or nothing was asked.
  const ask = (on) => {
    if (!stove || root.classList.contains("desk") || on === root.classList.contains("asking")) return;
    root.classList.toggle("asking", on);
    page.busy(!on);
    aim();
    if (on) page.line(() => setTimeout(() => told || ask(false), 250));
  };
  T.stove.ask = () => ask(true);
  // A note by what it's about. Set again it stays where it is, and only what changed in it moves.
  const sheet = (kids, again) => {
    near.classList.toggle("set", !!again);
    near.replaceChildren(...kids);
    hud.append(near);
    page.step();
    if (again) return;
    const n = near.querySelector(".napkin");
    n.tabIndex = -1;
    n.focus({ preventScroll: true });
  };
  // The top layer put away, as by the corner of its note: Escape and the browser's back. Answers whether there was one.
  const up = () => {
    const x = !stove && near.isConnected && near.querySelector(".napkin .x");
    if (stove) stove.up();
    else if (x) x.click();
    else if (open === "home" && larder.up()) return true;
    else if (open !== null) home();
    else if (moving || placing) {
      stopMoving();
      drop0();
      greet();
    } else return false;
    return true;
  };
  const escape = (e) => {
    if (
      e.key !== "Escape" || e.defaultPrevented ||
      (e.target.closest?.("input,textarea") && !root.contains(e.target))
    ) return;
    if (up()) e.preventDefault();
  };
  document.addEventListener("keydown", escape);
  const home = (keep) => {
    if (root.classList.contains("laying")) {
      if (plates[open]) {
        put(plates[open], day(open));
        plates[open].looks = null;
        plates[open].still = true;
      }
      guest && guest.remove();
      guest = null;
      cam.querySelectorAll(".dial").forEach((n) => {
        n.classList.add("gone");
        setTimeout(() => n.remove(), 300);
      });
    }
    const was = near.contains(document.activeElement) && plates[open];
    laid = null;
    open = null;
    just = null;
    asked = typeof keep === "string" ? keep : null;
    larder.shut();
    stall.shut();
    root.classList.remove("close", "laying", "inside", "reading-book");
    stopMoving();
    Object.values(plates).forEach((p) => p.classList.remove("mine"));
    near.remove();
    look();
    aim();
    was && was.focus({ preventScroll: true });
    page.busy(!!stove);
    page.at(null);
  };
  const lift = (key) => {
    plates[key].classList.add("mine");
    const s = seatOf(day(key)), L = P.lean;
    look(s.x, s.y, L.s / s.s, L.x, L.y);
  };
  const napkin = (title, line, ...buttons) =>
    el(
      "div.napkin",
      {},
      title && el("h3", {}, title),
      line && el("p", {}, line),
      el("div.btns", {}, ...buttons),
    );
  // The same buttons in the same places whatever can be done just now: what can't is grey.
  const grid = (n, title, line, ...buttons) => {
    const node = napkin(title, line, ...buttons);
    node.querySelector(".btns").classList.add(n);
    return node;
  };
  const slot = (sel, name, onclick, can = true) =>
    el(`button${sel}`, { onclick, disabled: can ? null : "" }, name);
  // An amount with less and more beside it; `less` is false when it can't go down.
  const stepper = (name, value, less, more) =>
    el(
      "div.when.much",
      {},
      el("span", {}, name),
      slot("", "−", less || null, !!less),
      el("b", { "aria-live": "polite" }, value),
      slot("", "+", more),
    );
  // What's missing, put on the list from where that always stands in a note. When it's there, the same place takes it
  // off again.
  let just = null;
  const wanted = (lacks, waits, then) => {
    if (just && !lacks.length) {
      return slot(".sun.takeback", "Ångra", async () => {
        const names = just;
        just = null;
        await page.push("off_list", { names });
        then();
      });
    }
    const name = lacks.length ? "Lägg på listan" : waits.length ? "På listan" : "Allt hemma";
    const node = slot(".sun", name, async () => {
      near.querySelectorAll(".part.missing img").forEach((img, i) =>
        setTimeout(() => fly(img, node, .3), i * 90)
      );
      just = lacks;
      await page.push("add_items", { names: just });
      then();
    }, lacks.length > 0);
    return node;
  };
  // "lax, dill och 2 till"
  const few = (names) =>
    names.length > 3 ? [...names.slice(0, 2).map(low), `${names.length - 2} till`] : names.map(low);
  // Every note is put away from the same corner, as a page's sheet is: × shuts it, ‹ goes back a step.
  const corner = (word, d, onclick) => {
    const b = el("button.x", { "aria-label": word, onclick });
    b.innerHTML = `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="${d}"/></svg>`;
    return b;
  };
  const shut = (fn = home) => corner("Stäng", "M6.5 6.5l11 11M17.5 6.5l-11 11", fn);
  const back = (fn) => corner("Tillbaka", "M14.5 5.5L8 12l6.5 6.5", fn);

  // Over a plate: what it takes lies round it, what is missing first, and stays where it was laid.
  let lies = [];
  const lean = (key, again) => {
    const d = day(key);
    let dish = dishes[d.dish];
    if (!dish) return home();
    // Cooked already, it takes nothing more: it's only to be warmed.
    if (d.made) dish = { ...dish, lacks: [], waits: [], parts: [] };
    // Back from the clock: everything goes back on the table before the plate is lifted again.
    if (root.classList.contains("laying")) home();
    if (d.done) return after(key, d, dish);
    const rank = { missing: 0, listed: 1, unsure: 2, home: 3 };
    if (!again) {
      just = null;
      lean0(key);
      lift(key);
      lies = [...dish.parts].sort((a, b) => rank[a[3]] - rank[b[3]]).map((p) => p[2]);
    }
    const all = [...dish.parts].sort((a, b) => lies.indexOf(a[2]) - lies.indexOf(b[2])),
      some = all.length > 6 ? all.slice(0, 5) : all,
      L = P.lean,
      word = { missing: "saknas", listed: "på listan", unsure: "slut?" };
    // Round the plate's lower edge from right to left, each with the room its words take, so none lies on the next.
    const many = some.length > 4,
      size = many ? 3 : 3.6,
      pad = many ? 1.6 : 3,
      parts = some.map((p) => [p, ...fitted(p[2], many ? 14 : 18, size, .85), word[p[3]] || p[1]]),
      wide = (words) => Math.max(...words.split(/[ \u00ad]/).map(T.wide)) * size + pad + .4,
      rooms = parts.map(([, name, f, says]) =>
        Math.max(12, wide(name) * f, says ? T.wide(says) * size + pad : 0)
      );
    if (all.length > 6) rooms.push(17);
    const total = rooms.reduce((a, b) => a + b, 0),
      gap = Math.min(4, (L.across - total) / (rooms.length - 1)),
      half = (total + gap * (rooms.length - 1)) / 2,
      flat = Math.max(L.r * L.squash, half - 3);
    let from = half;
    const spot1 = (i) => {
      const x = from - rooms[i] / 2;
      from -= rooms[i] + gap;
      return {
        "--x": L.x + x,
        "--y": L.y + L.r * Math.sqrt(1 - (x / flat) ** 2),
        "--i": i,
        "--l": size,
        "--p": pad / 2,
      };
    };
    const lay1 = parts.map(([p, name, f, says], i) =>
      el(
        `button.part.${p[3]}`,
        {
          "aria-label": `${p[2]}, ${word[p[3]] || p[1] || "finns hemma"}`,
          style: spot1(i),
          onclick: () => part(key, p),
        },
        food(p[0]),
        el("b", { style: { "--f": f.toFixed(2) } }, name),
        says && el("i", {}, says),
      )
    );
    if (all.length > 6) {
      lay1.push(
        el(
          "button.part",
          {
            "aria-label": `${all.length - 5} saker till`,
            style: spot1(5),
            onclick: () => page.go(`/recipes?id=${dish.recipe}`),
          },
          el("span.more", {}, all.slice(5, 8).map((p) => food(p[0]))),
          el("i", {}, `${all.length - 5} till`),
        ),
      );
    }
    const unsure = dish.parts.filter((p) => p[3] === "unsure").length,
      beside = (extras[key] || []).filter((k) => dishes[k]),
      bake = d.meal === "bake",
      on = saved()?.day === key;
    const onList = just && !dish.lacks.length;
    sheet([
      ...lay1,
      grid(
        "six",
        dish.name,
        [
          `${T.cap(d.name)}, ${d.made ? "" : `${T.long(dish.min)}, `}för ${dish.servings}.`,
          beside.length > 0 && `Med ${list(beside.map((k) => low(dishes[k].name)))}.`,
          d.made
            ? "Redan lagad, bara att värma."
            : onList
            ? `${T.cap(list(few(just)))} ligger på listan.`
            : dish.lacks.length
            ? `${T.cap(list(few(dish.lacks)))} saknas.`
            : dish.waits.length
            ? "Resten ligger på listan."
            : unsure
            ? ""
            : "Allt finns hemma.",
        ].filter(Boolean).join(" "),
        slot(".main", on ? "Fortsätt" : d.made ? "Värm" : bake ? "Baka" : "Laga", () => lay(key)),
        wanted(dish.lacks, dish.waits, () => open === key && lean(key, true)),
        d.meal === "dinner"
          ? slot("", "Lunch också", () => choose(`${key}-lunch`), !lunchOf(key).dish)
          : slot("", "Ta bort", () => clear(key, false)),
        slot("", "Byt dag", () => {
          home();
          moving = key;
          root.classList.add("moving");
          set();
          plates[key].classList.add("up");
          say("Tryck på dagen den ska till.", "Avbryt", () => {
            stopMoving();
            greet();
          });
        }),
        slot("", bake ? "Byt bak" : "Byt rätt", () => choose(key)),
        slot("", "Receptet", () => page.go(`/recipes?id=${dish.recipe}`)),
        shut(),
      ),
    ], again);
  };
  // Cooked and served: it takes nothing more, so nothing lies round the plate.
  const after = (key, d, dish) => {
    just = null;
    lean0(key);
    lift(key);
    const at = new Date(d.done), bake = d.meal === "bake";
    sheet([
      grid(
        "three",
        dish.name,
        `${bake ? "Nybakat" : "Lagad"} klockan ${T.clock(at.getHours() * 60 + at.getMinutes())}${
          eaten(d) ? " och uppäten. Hoppas den smakade." : bake ? "." : ". Smaklig måltid."
        }`,
        slot(".main", "Receptet", () => page.go(`/recipes?id=${dish.recipe}`)),
        slot("", bake ? "Baka igen" : "Laga igen", () => lay(key)),
        slot("", bake ? "Byt bak" : "Byt rätt", () => choose(key)),
        shut(),
      ),
    ]);
  };
  // One thing the dish takes: where it is, and what to do about it.
  const part = (key, [icon, amount, name, state, id]) => {
    const then = () => open === key && lean(key, true), dish = dishes[day(key).dish];
    const does = (event, more) => async () => {
      await page.push(event, more);
      then();
    };
    const line = {
      missing: "Den finns inte hemma.",
      listed: "Den ligger på listan.",
      unsure: "Jag är inte säker på att den finns kvar.",
      home: "Den finns hemma.",
    }[state];
    near.querySelector(".napkin").replaceWith(
      grid(
        "three",
        T.cap(name),
        [amount && `${amount}.`, line].filter(Boolean).join(" "),
        state === "listed"
          ? slot(".sun.takeback", "Ta av listan", does("off_list", { names: [name] }))
          : state === "unsure"
          ? slot("", "Slut", does("gone", { id }))
          : slot(".sun", "Lägg på listan", does("add_items", { names: [name] })),
        state === "unsure"
          ? slot(".main", "Finns kvar", does("still_there", { id }))
          : slot("", "Finns hemma", does("have", { name }), state !== "home"),
        slot("", "Byt ut", () => {
          home();
          tell(`Vad kan jag ta i stället för ${low(name)} i ${dish.name}?`);
        }),
        back(then),
      ),
    );
    near.querySelectorAll(".part").forEach((n) =>
      n.classList.toggle("now", n.querySelector("img")?.dataset.k === icon)
    );
  };

  /* ---- something else for a day ---- */
  const choose = async (key) => {
    if (open) home();
    asked = key;
    set();
    const d = day(key), was = dishes[d.dish], eats = d.meal === "dinner";
    lean0(key);
    lift(key);
    const row = el("div.picks", { "aria-busy": "true" });
    sheet([
      row,
      grid(
        eats ? "four" : "one",
        d.meal === "bake"
          ? was ? "Baka något annat?" : `Vad ska du baka ${d.name}?`
          : was
          ? `Något annat ${d.name}?`
          : d.out
          ? `Ni äter ute ${d.name}`
          : `Vad blir det ${d.name}?`,
        null,
        slot(".main", "Ur receptboken", () => book(key)),
        ...(eats
          ? [
            slot("", "Vi äter ute", () => clear(key, true), !d.out),
            slot("", "Ingen middag", () => clear(key, false), !!(was || d.out)),
            slot("", "Lunch också", () => choose(`${key}-lunch`), !lunchOf(key).dish),
          ]
          : []),
        was ? back(() => (home(), lean(key))) : shut(),
      ),
    ]);
    const { dishes: ids = [] } = await page.push("choices", { day: key });
    if (open !== key || !row.isConnected) return;
    learn();
    row.removeAttribute("aria-busy");
    offer(row, ids, (id) => {
      home(key);
      serve(key, id);
    });
  };
  // A few dishes to choose between, as plates.
  const offer = (row, ids, pick) =>
    row.replaceChildren(
      ...ids.filter((id) => dishes[id]).map((id, i) => {
        const d = dishes[id];
        return el(
          "button.pick",
          { style: { "--i": i }, onclick: () => pick(id) },
          el("span.with", {}, art(d)),
          el("b", {}, T.short(d)),
          el("i", {}, `${d.min} min`),
          d.lacks.length > 0 && el("i", {}, `${d.lacks.length} att köpa`),
        );
      }),
    );

  /* ---- the dinner clock: the table turns into a dial, and you say when you want to eat ---- */
  let guest = null;
  const lay = (key, other) => {
    const id = !other && day(key).made ? warmed(day(key).dish) : other || day(key).dish, dish = dishes[id];
    if (!dish) return;
    const on = saved();
    if (on && on.ids[0] === id && on.day === key) return resume(on);
    if (open) home();
    lean0(key, "close");
    root.classList.add("laying");
    if (other) {
      guest = el("button.plate.mine", { "aria-label": dish.name }, art(dish));
      cam.append(guest);
    }
    const p = guest || plates[key];
    const bake = isBake(id), lunch = !other && day(key).meal === "lunch";
    let mine = (extras[key] || []).filter((k) => dishes[k] && !other),
      // Lunch is at noon, and buns are ready as soon as they can be.
      eat = bake ? 1 : lunch ? 12 * 60 : 0,
      plan = T.dinner([id, ...mine], eat);
    p.classList.add("mine");
    p.querySelectorAll(".xtra").forEach((n) => n.remove());
    at(p, ...P.table);
    p.style.setProperty("--s", 41);
    look(...P.table, P.dial.s || 1, P.dial.x, P.dial.y);
    const dial = T.dial(plan, { onturn: (m) => when(m) }),
      time = el("b", { "aria-live": "polite" }),
      line = el("p"),
      less = el("button", { "aria-label": "Fem minuter tidigare", onclick: () => when(plan.eat - 5) }, "−"),
      more = el("button", { "aria-label": "Fem minuter senare", onclick: () => when(plan.eat + 5) }, "+");
    at(dial.node, ...P.table);
    cam.append(dial.node);
    const tell1 = () => {
      time.textContent = T.clock(plan.eat);
      less.disabled = plan.eat - 5 < plan.soon;
      const work = plan.steps.filter((s) => s.do !== "rest" && s.do !== "serve")
        .reduce((a, s) => a + (["wait", "bake"].includes(s.do) && !s.take ? .5 : s.hands), 0);
      const all = Math.round(plan.eat - plan.start);
      const late = mine.find((k) => dishes[k].late),
        lacks = [...new Set([id, ...mine].flatMap(sideLacks))],
        onList = just && !lacks.length;
      line.textContent = [
        `Börja ${T.clock(plan.start)}${
          late ? `, så är ${low(T.short(dishes[late]))} klar ${T.clock(plan.eat + dishes[late].late)}` : ""
        }.`,
        // Worth knowing when much of it looks after itself.
        all - work >= 10 && `Av ${T.long(all)} behövs du i ${Math.max(1, Math.round(work))}.`,
        !mine.length && row.length > 0 && "Tryck på det du vill ha till.",
        onList
          ? `${T.cap(list(few(just)))} ligger på listan.`
          : lacks.length
          ? `${T.cap(list(few(lacks)))} saknas.`
          : "",
      ].filter(Boolean).join(" ");
      const next = wanted(lacks, dish.waits, () => near.contains(buy) && tell1());
      buy.replaceWith(next);
      buy = next;
      dial.show(plan);
    };

    // The plan from this minute. The clock may have gone on while you looked, or there may be time to spare: a little
    // is a break before the first step, and with a lot of it you cook now and eat when it's done.
    const ready = () => {
      const spare = plan.start - T.today;
      if (spare < -1) return T.dinner([id, ...mine], eat);
      if (spare < 2) return plan;
      if (spare > 30) return T.shift(plan, plan.soon);
      return { ...plan, start: T.today, steps: [T.pause(spare), ...plan.steps] };
    };
    const when = (m) => {
      m = Math.max(plan.soon, Math.min(23 * 60 + 30, m));
      if (m === plan.eat) return;
      plan = T.shift(plan, m);
      eat = m;
      tell1();
    };
    const row = bake ? [] : T.sidesFor(id, mine),
      offers = row.map((k, i) => {
        const b = el(
          "button.offer",
          {
            "aria-pressed": mine.includes(k),
            style: { "--dx": (i - (row.length - 1) / 2) * 24, "--i": i },
            onclick: () => {
              if (mine.includes(k)) mine = mine.filter((q) => q !== k);
              else if (mine.length < 3) mine = [...mine, k];
              else return kick(b, "no");
              if (!other) {
                extras[key] = mine;
                keepSides();
              }
              plan = T.dinner([id, ...mine], eat);
              paint();
              tell1();
            },
          },
          el("span.with", {}, art(dishes[k])),
          el(T.short(dishes[k]).length > 10 ? "b.long" : "b", {}, T.short(dishes[k])),
        );
        b.k = k;
        return b;
      });
    const paint = () =>
      offers.forEach((b) => {
        const i = mine.indexOf(b.k);
        b.setAttribute("aria-pressed", i >= 0);
        b.style.setProperty("--c", i >= 0 ? T.colors[i + 1] : "#fff");
      });
    let buy = el("button");
    const begin = el("button.main", { onclick: () => cook(key, ready()) }, "Börja nu");
    sheet([
      ...offers,
      el(
        "div.napkin",
        {},
        el("h3", {}, dish.name),
        line,
        el("div.when", {}, el("span", {}, bake ? "Klart" : "Ät"), less, time, more),
        el(
          "div.btns.pair",
          {},
          begin,
          buy,
          back(other ? leaveFor : () => lean(key)),
        ),
      ),
    ]);
    paint();
    tell1();
  };
  // A dish that's cooked already goes on the stove as another one, which only gets hot and takes nothing.
  const WARM = "~",
    warmed = (id) => {
      const d = dishes[id];
      if (d) {
        learnOne({ ...JSON.parse(d.raw), id: id + WARM, min: 0, moves: T.warming(d) });
        dishes[id + WARM].draw = d.draw;
      }
      return id + WARM;
    };
  const sideLacks = (k) => scene.sides[k] || (dishes[k] && dishes[k].lacks) || [];

  /* ---- the stove, below the table. The plate comes along and goes back full. ---- */
  const cook = (key, plan, from) => {
    const plate = guest || plates[key];
    const seat = () => {
      const f = hud.getBoundingClientRect(),
        u = parseFloat(getComputedStyle(root).getPropertyValue("--u")),
        s = seatOf(day(key) || days[0]),
        w = s.s * u;
      return {
        x: f.x + f.width / 2 + s.x * u - w / 2,
        y: f.y + f.height / 2 + s.y * u - w / 2,
        width: w,
        height: w,
      };
    };
    T.stove.day = key;
    page.busy(true);
    chip.hidden = true;
    stove = T.cook(root, plan, plate, seat, async (full, _used, later, stopped) => {
      stove = null;
      root.classList.remove("asking");
      aim();
      page.busy(false);
      const L = later && later[0], done = full && !!dishes[plan.ids[0]];
      if (stopped) {
        const put = T.stove.take();
        watch();
        if (guestFrom) return leaveFor();
        return say(`${T.short(dishes[plan.ids[0]])} är av spisen.`, "Ångra", () => {
          put();
          watch();
          greet();
        });
      }
      if (!done) {
        watch();
        return guestFrom ? leaveFor() : greet();
      }
      const d = day(key), dish = plan.ids[0].replace(WARM, "");
      if (d && d.dish === dish) {
        d.done = dateOf(key) === days[0].key ? Date.now() : null;
        d.made = !d.done;
        plates[key].looks = null;
        set();
      }
      say(
        `${plan.ids.length > 1 ? "Middagen är serverad" : dishes[plan.ids[0]].name}. ${
          isBake(plan.ids[0]) ? "Dags för fika." : "Smaklig måltid."
        }${L ? ` ${T.short(dishes[L.id])} kommer ut ${T.clock(L.at)}.` : ""}`,
        "Ångra",
        undo,
      );
      if (L) {
        setTimeout(
          () => (T.ring(), say(`${T.short(dishes[L.id])} är klar. Ta ut den.`)),
          Math.max(0, (L.at - T.today) * 60000 / T.rate),
        );
      }
      await page.push("cooked", { dish, sides: plan.ids.slice(1), day: key, warmed: dish !== plan.ids[0] });
    }, from);
    aim();
    setTimeout(home, T.still.matches ? 0 : 450);
  };
  // A dinner left on the stove: its clocks go on, and the table keeps an eye on them.
  const saved = () => T.stove.read();
  const resume = (s) => {
    for (const raw of s.raw) {
      const d = JSON.parse(raw);
      if (!dishes[d.id]) learnOne(d);
    }
    cook(day(s.day) ? s.day : days[0].key, s.snap.plan, s);
  };
  const learnOne = (d) => {
    T.learnFoods(d.cuts);
    const read = T.readScore({ name: d.name, min: d.min, art: d.art, parts: d.moves });
    dishes[d.id] = {
      ...d,
      raw: JSON.stringify(d),
      draw: d.draw ? T.readDrawing(d.draw) : null,
      lacks: [],
      waits: [],
    };
    if (read) T.scores[d.id] = read.parts;
  };
  const chip = el("button.onstove", { hidden: "", onclick: () => resume(saved()) });
  let rang = null, warm = false;
  const watch = () => {
    const s = saved();
    if (warm !== !!s) fry();
    chip.hidden = !s || !!stove || !!open;
    if (!s) return;
    const min = (Date.now() - s.saved) / 60000 * T.rate,
      next =
        Object.values(s.snap.jobs).filter((j) => j.left > 0).map((j) => j.left / 60 - min).sort((a, b) =>
          a - b
        )[0];
    const name = `${T.short(JSON.parse(s.raw[0]))} står på spisen`,
      left = next === undefined ? "Fortsätt" : next > 0 ? `${Math.ceil(next)} min kvar` : "Klockan har ringt";
    chip.setAttribute("aria-label", `${name}. ${left}`);
    chip.replaceChildren(el("b", {}, name), el("i", {}, left));
    if (next !== undefined && next <= 0 && rang !== s.saved) {
      rang = s.saved;
      T.ring();
    }
  };
  const watching = setInterval(watch, 1000);
  // Once a minute: the sun moves on, and a dinner that was served has been eaten.
  const passing = setInterval(() => {
    daylight();
    if (!root.classList.contains("laying")) set();
  }, 6e4);

  /* ---- the cupboard on the wall, and the room with all of them. A thing goes in the pan with a tap or a drag. ---- */
  const sign = el("button.board", { onclick: () => enter() }), items = new Map();
  const inPan = [],
    pan = el("button.pan", { onclick: () => pan0() }, el("span.iron")),
    make = el("button.make");
  cam.append(sign, pan, make);
  const shelve = () => {
    const S = P.shelf, room = scene.shelf.slice(0, S.n), more = scene.shelf.length - room.length;
    sign.replaceChildren(
      el("span.door"),
      el("b", {}, "Hemma"),
      el(
        "i",
        {},
        more > 0 ? `${more} till i skåpen` : "Öppna skåpen",
      ),
      el("span.door"),
    );
    at(sign, 0, S.board);
    sign.style.setProperty("--w", S.w);
    const seen = new Set();
    room.forEach((it, i) => {
      seen.add(it.id);
      let b = items.get(it.id);
      if (!b) {
        b = el("button.item", { style: { "--r": tilt(i, 4) + "deg" } });
        items.set(it.id, b);
        carry(b, { over: (x, y) => hit([pan], x, y), drop: () => toPan(it), tap: () => toPan(it) });
        cam.append(b);
      }
      at(b, S.from + i * S.step, S.y);
      const says = it.soon ? tag(it.days) : it.unsure ? "slut?" : "";
      b.classList.toggle("unsure", !it.soon && it.unsure);
      b.classList.toggle("mild", !!it.soon && it.days > 1);
      b.classList.toggle("past", !!it.soon && it.days < 0);
      b.setAttribute(
        "aria-label",
        `${it.name}${it.soon ? `, ${it.soon}` : it.unsure ? ", kanske slut" : ""}, lägg i pannan`,
      );
      b.replaceChildren(
        food(it.icon),
        el("span.name", { "aria-hidden": "true" }, T.cap(it.name)),
        ...(says ? [el("i", {}, says)] : []),
      );
      const used = inPan.some((q) => q.id === it.id);
      b.classList.toggle("used", used);
      b.disabled = used;
    });
    for (const [id, b] of items) {
      if (!seen.has(id)) {
        b.remove();
        items.delete(id);
      }
    }
    fry();
  };
  const toPan = (it) => {
    if (inPan.length > 2 || inPan.some((q) => q.id === it.id)) {
      return larder.on ? larder.full() : kick(make, "no");
    }
    inPan.push(it);
    shelve();
  };
  const emptyPan = () => {
    inPan.length = 0;
    shelve();
  };
  const fry = () => {
    // With dinner begun it's what's in the pan, and the pan is the way back to it.
    const on = saved(), begun = !inPan.length && on && JSON.parse(on.raw[0]);
    warm = !!on;
    pan.replaceChildren(
      el("span.iron"),
      ...(begun ? begun.art : inPan.map((it) => it.icon)).slice(0, 3).map((k, i) => food(k, `in p${i + 1}`)),
    );
    pan.setAttribute(
      "aria-label",
      inPan.length
        ? `I pannan: ${list(inPan.map((i) => i.name))}. Ta ur`
        : begun
        ? `${T.short(begun)} står på spisen. Fortsätt`
        : "Pannan",
    );
    make.textContent = inPan.length ? "Hitta en rätt" : begun ? "Fortsätt laga" : "Lägg något i pannan";
    make.disabled = !inPan.length && !begun;
    larder.fry();
  };
  const pan0 = () =>
    inPan.length
      ? emptyPan()
      : warm
      ? resume(saved())
      : say("Tryck på det du vill laga av, så hittar jag en rätt.", null, null, { ms: 4000 });
  const find0 = make.onclick = async () => {
    if (!inPan.length) return warm && resume(saved());
    // Found among the shelves: back to the table with it, where the days are.
    if (larder.on) home();
    const what = [...new Set(inPan.map((i) => low(i.name)))];
    make.disabled = true;
    make.textContent = "Letar";
    pan.classList.add("fry");
    const [{ dishes: ids = [] }] = await Promise.all([
      page.push("pan", { items: inPan.map((i) => i.id) }),
      T.wait(500),
    ]).finally(() => {
      pan.classList.remove("fry");
      fry();
    });
    learn();
    const ask = () => {
      home();
      emptyPan();
      tell(`Hitta på en middag av ${list(what)} och lägg den i kväll.`);
    };
    if (!ids.length) return say(`Inget i boken använder ${list(what)}.`, "Hitta på något", ask);
    lean0("pan");
    const row = el("div.picks");
    offer(row, ids, hold);
    sheet([
      row,
      napkin(
        `Med ${list(what)}`,
        "Välj en, så lägger du den på en dag sedan.",
        el("button", { onclick: ask }, "Hitta på något nytt"),
        shut(),
      ),
    ]);
  };

  /* ---- everything at home, up the wall from the table ---- */
  const enter = () => {
    if (open) home();
    lean0("home", "inside");
    larder.open();
    page.at("home");
  };

  /* ---- the recipe book: every dish as a plate on the rack ---- */
  const cover = el(
    "button.book",
    { "aria-label": "Receptboken", onclick: () => book() },
    el("b", {}, "Recept"),
  );
  cover.insertAdjacentHTML("afterbegin", BOOK);
  cam.append(cover);
  let rack = null, find = "", kind = "all";
  // The same five as on Recept's own page, all in sight at once.
  const KINDS = [
    ["all", "Alla"],
    ["meal", "Middag", "soup"],
    ["baking", "Bakning", "croissant"],
    ["component", "Såser & tillbehör", "mayonnaise"],
    ["assembly", "Hopplock", "tortilla"],
  ];
  const book = async (forDay) => {
    if (open) home();
    lean0("book", "reading-book");
    // For a meal or for baking, only what belongs there.
    const forKind = forDay && (day(forDay).meal === "bake" ? "baking" : "meal");
    const plates1 = el("div.rack", { "aria-busy": rack ? "false" : "true" }), foot = el("div");
    const input = el("input", {
      type: "search",
      placeholder: "Sök recept",
      "aria-label": "Sök recept",
      autocomplete: "off",
      enterkeyhint: "search",
    });
    input.value = find = "";
    input.oninput = () => {
      find = input.value.trim().toLowerCase();
      fill();
    };
    const kinds = el(
      "div.doors",
      { role: "group", "aria-label": "Sort" },
      KINDS.map(([k, name, icon]) =>
        el(
          "button",
          {
            "data-k": k,
            onclick: () => {
              kind = k;
              fill();
            },
          },
          icon ? food(icon) : el("span.tiny"),
          name,
        )
      ),
    );
    kinds.querySelector(".tiny").innerHTML = BOOK;
    const fill = () => {
      kinds.querySelectorAll("button").forEach((b) => b.setAttribute("aria-pressed", b.dataset.k === kind));
      const some = (rack || []).filter((d) =>
        (!find || d.name.toLowerCase().includes(find)) &&
        (forDay
          ? d.type === forKind || (forKind === "meal" && d.type === "assembly")
          : find || kind === "all" || d.type === kind)
      );
      plates1.replaceChildren(
        ...some.map((d, i) =>
          el(
            "button.pick",
            {
              style: { "--i": Math.min(i, 11) },
              onclick: () => forDay ? take(d.id, (id) => (home(forDay), serve(forDay, id))) : page1(d),
            },
            el("span.with", {}, art(face0(d)), d.star && el("u", { "aria-label": "favorit" }, "★")),
            el("b", {}, d.name),
            d.min > 0 && el("i", {}, T.long(d.min)),
          )
        ),
        ...(rack && !some.length
          ? [el("p", {}, find ? "Inget recept heter så." : "Här finns inget än.")]
          : []),
      );
    };
    const rest = () =>
      foot.replaceChildren(napkin(
        null,
        null,
        el("button.main", { onclick: () => page.go("/recipes?new") }, "Lägg in ett recept"),
        forDay ? back(() => choose(forDay)) : shut(),
      ));
    const page1 = (d) =>
      foot.replaceChildren(napkin(
        d.name,
        d.min > 0 ? `${T.long(d.min)}, för ${d.servings}.` : `För ${d.servings}.`,
        // A dinner goes on a day's plate and something baked on the stand. A sauce is only made.
        d.type === "baking"
          ? el("button.main", {
            onclick: () => take(d.id, (id) => (home(), serve(standFor(bakeDay()), id))),
          }, `Baka ${byDay(bakeDay().name)}`)
          : d.type !== "component" &&
            el("button.main", { onclick: () => take(d.id, hold) }, "Lägg på en dag"),
        el("button" + (d.type === "component" ? ".main" : ""), {
          onclick: () =>
            take(d.id, (id) => {
              home();
              lay(days[0].key, id);
            }),
        }, d.type === "baking" ? "Baka nu" : "Laga nu"),
        el("button", { onclick: () => page.go(`/recipes?id=${d.recipe}`) }, "Receptet"),
        back(rest),
      ));
    rest();
    fill();
    sheet([
      el("div.closet.opening.shelfed", {}, el("div.find", {}, input), !forDay && kinds, plates1),
      foot,
    ]);
    const { dishes: all, cuts } = await page.push("rack", {});
    T.learnFoods(cuts);
    rack = all;
    plates1.setAttribute("aria-busy", "false");
    if (open === "book") fill();
  };
  const take = async (id, then) => {
    if (!dishes[id] || !dishes[id].raw) {
      await page.push("take", { dish: id });
      learn();
    }
    dishes[id] && then(id);
  };

  /* ---- the bag: how much there is to buy, and the way to the shop ---- */
  const slip = el("b.slip"),
    bag = el(
      "button.bag",
      { onclick: () => shop() },
      T.bag(el("span.greens", {}, food("baguette"), food("lettuce"), food("carrot")), slip),
    ),
    counterTop = el("div.counter");
  const bump = () => kick(bag, "bump");
  const count = () => {
    const n = scene.bag.length;
    slip.textContent = n ? `${n} att köpa` : "Tom lista";
    bag.setAttribute("aria-label", `Påsen, ${slip.textContent}`);
  };
  const fly = (img, to = bag, end = .4) => {
    if (T.still.matches) return;
    const a = img.getBoundingClientRect(), z = to.getBoundingClientRect(), n = img.cloneNode();
    Object.assign(n.style, {
      position: "fixed",
      left: a.x + "px",
      top: a.y + "px",
      width: a.width + "px",
      height: a.height + "px",
      margin: 0,
      zIndex: 60,
      pointerEvents: "none",
    });
    document.body.append(n);
    const dx = z.x + z.width / 2 - a.x - a.width / 2, dy = z.y + z.height * .2 - a.y - a.height / 2;
    n.animate([
      { transform: "none" },
      {
        transform: `translate(${dx * .6}px, ${Math.min(dy * .2, -40)}px) scale(1.1) rotate(80deg)`,
        offset: .45,
      },
      { transform: `translate(${dx}px, ${dy}px) scale(${end}) rotate(200deg)`, opacity: .9 },
    ], { duration: 520, easing: "cubic-bezier(.4,0,.6,1)" }).finished.finally(() => n.remove());
  };
  const shop = () => {
    if (open) home();
    lean0("bag", "inside");
    stall.open();
    page.at("shop");
  };
  cam.prepend(counterTop);
  cam.append(bag);

  /* ---- said to Tore ---- */
  const YES_OR_NO = /(^|[.!?\n]\s*)(Ska|Vill|Kan|Får|Är|Har|Behöver|Går|Räcker|Passar)\s[^.!?\n]*\?\s*$/;
  let told = false, noted = null;
  const tell = (text) => {
    page.mood("think");
    told = text;
    say("Tore ordnar det", null, null, { busy: true, answer: true });
    noted = null;
    // It didn't get there: what was written goes back on the line.
    page.push("tell", { text }).then(heard, () => {
      told = false;
      quieten();
      page.unsaid(text);
    });
  };
  // In the shop it's said on the line over the stall, since the bubble is at the table.
  const speak = (text, act, fn, more = {}) =>
    stall.on ? stall.tell(text, act, fn, more) : say(text, act, fn, { ...more, answer: true });
  const quieten = () => {
    page.mood("");
    stall.on ? stall.greet() : greet();
    ask(false);
  };
  const heard = () => {
    const s = page.read("said");
    if (!s?.note) noted = null;
    else if (s.note !== noted) {
      noted = s.note;
      // It went wrong, or a page we came from had something to say.
      const again = told;
      told = false;
      page.mood("oops");
      // Off, or out of money: asking again won't help, so what was written goes back on the line.
      const mine = typeof again === "string";
      if (mine && s.out) page.unsaid(again);
      const act = !mine
        ? []
        : s.out
        ? ["Inställningar", () => page.go("/settings/ai")]
        : ["Försök igen", () => tell(again)];
      return speak(s.note, act[0], act[1], {
        shut: () => (page.push("dismiss_pi_reply", {}), quieten()),
      });
    }
    if (!told || !s) return;
    page.mood(s.text && !s.working ? "say" : "think");
    if (s.text && s.working) return speak(s.text, null, null, { busy: true });
    if (s.text) {
      const shut = () => (told = false, page.push("dismiss_pi_reply", {}), quieten());
      // Asked something that's answered with yes, it's a tap.
      return YES_OR_NO.test(s.text)
        ? speak(s.text, "Ja", () => tell("Ja"), { shut, no: "Nej" })
        : speak(s.text, null, null, { shut });
    }
    if (s.working) return speak(s.working, null, null, { busy: true });
    told = false;
    quieten();
  };

  /* ---- where a dinner laid from a recipe's own page goes back to ---- */
  let guestFrom = null;
  const leaveFor = () => {
    const to = guestFrom;
    guestFrom = null;
    home();
    to && to !== "/today" ? page.go(to) : greet();
  };

  const talk = el("div.talk", {}, bubble, chip);
  hud.append(talk);
  root.append(cam, hud);
  const stage = () => {
    at(cloth, ...P.table);
    at(pan, ...P.pan);
    at(make, ...P.make);
    P.book ? at(cover, ...P.book) : cover.remove();
    P.book && !cover.isConnected && cam.append(cover);
    side.set(P);
    at(bag, ...P.bag);
    bag.style.setProperty("--w", P.bag[2]);
    bag.style.setProperty("--h", P.bag[3]);
    set();
    shelve();
    larder.set();
    stall.set();
    aim();
  };
  const lent = {
    root,
    cam,
    hud,
    sheet,
    unsheet: () => (near.remove(), page.step()),
    page,
    at,
    look,
    napkin,
    grid,
    slot,
    stepper,
    back,
    shut,
    kick,
    list,
    low,
    inPan,
    toPan,
    emptyPan,
    fly,
    shop: () => shop(),
    // The same things as a plain list, where they can be changed and added to.
    asList: (href) => el("button", { "aria-label": "Visa som lista", onclick: () => page.go(href) }, "Lista"),
    find: find0,
    leave: home,
    photo: () =>
      page.photo(() => {
        told = true;
        noted = null;
      }),
    scene: () => scene,
    size: () => ({ W, H, wide, desk: root.classList.contains("desk") }),
    // What the app's shelf takes to the left of the kitchen, on a desk. Asking has the page laid out.
    rail: () => hud.offsetLeft / lent.u(),
    u: () => parseFloat(getComputedStyle(root).getPropertyValue("--u")),
  };
  const larder = pantry(lent), stall = stalls(lent);
  const side = beside({
    ...lent,
    say,
    carry,
    serve,
    hold,
    take,
    book: () => book(),
    days: () => days,
    face: (d) => art(face0(d)),
    // A dish on its way to a day, from the book.
    toDay: {
      over: (x, y) => hit(goals(false), x, y),
      start: () => {
        carrying = "dinner";
        root.classList.add("carrying");
        set();
      },
      stop: () => {
        carrying = null;
        root.classList.remove("carrying");
        set();
      },
    },
  });
  learn();
  lay0();
  const unwatch = T.unit(root, (w, h, isWide, desk) => {
    const turned = isWide !== wide;
    // What the notch and the home bar take isn't room to grow in.
    const css = getComputedStyle(root), edge = (k) => parseFloat(css.getPropertyValue(k)) || 0;
    const long = Math.min(
      24,
      Math.max(0, h - 205 - (edge("--notch") + edge("--foot")) / (root.offsetHeight / h)),
    );
    [W, H, wide, P] = [w, h, isWide, desk ? deskOf(w, h) : isWide ? WIDE : longer(long)];
    root.style.setProperty("--long", isWide ? 0 : long);
    root.style.setProperty("--top", -H / 2);
    root.style.setProperty("--bot", H / 2);
    root.style.setProperty("--w2", W / 2);
    if (turned && open && !stove) home();
    stage();
  });
  look();
  count();
  watch();
  greet();

  const first = page.read("lay");
  if (first && dishes[first.dish]) {
    guestFrom = first.from;
    const on = [...spots.values()].find((q) => q.dish === first.dish);
    lay(on ? on.key : days[0].key, on ? null : first.dish);
  }

  /* ---- the shop or the shelves, asked for from the counter or by the address; answers whether it could ---- */
  const room = (to) => {
    if (stove) return false;
    if (to !== (stall.on ? "shop" : larder.on ? "home" : null) || (!to && open)) {
      to === "shop" ? shop() : to === "home" ? enter() : home();
    }
    return true;
  };
  // Come straight to a room, you're there already.
  if (root.dataset.at) {
    cam.style.transition = "none";
    room(root.dataset.at);
    void cam.offsetWidth;
    cam.style.transition = "";
  }

  return {
    tell,
    room,
    up,
    // Leaned in on something: the browser's back puts it away first.
    get over() {
      return !!stove || (open !== null && (near.isConnected || larder.close || !(larder.on || stall.on)));
    },
    home: () => stove || home(),
    // The line went down with something on its way.
    lost: () =>
      (stall.on ? stall : larder.on ? larder : { tell: (text) => say(text, null, null, { ms: 6000 }) })
        .tell("Kontakten bröts. Se efter att det sista kom med."),
    update() {
      scene = page.read("scene");
      const was = open && day(open)?.dish;
      days = scene.days;
      learn();
      lay0();
      set();
      shelve();
      larder.set();
      stall.set();
      side.set(P);
      aim();
      count();
      heard();
      if (
        open && open !== asked && was !== undefined && !root.classList.contains("laying") &&
        was !== day(open)?.dish
      ) home();
    },
    destroy() {
      document.removeEventListener("keydown", escape);
      clearInterval(watching);
      clearInterval(passing);
      clearTimeout(quiet);
      stove && stove.stop();
      unwatch();
      page.busy(false);
      // What it looks like stays: you see it slide away as you walk on.
    },
  };
};
