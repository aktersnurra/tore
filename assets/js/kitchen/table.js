import { T } from "./core";

/* Bordet: the whole app is one kitchen you look down on. The week is seven plates on a table, what's at home stands on
   the shelf above it, and the bag, the recipe book and a pan wait on the counter. You lean in on what you touch.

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
// Where things stand: on a phone the counter is below the table, on a wide screen on either side of it.
const TALL = {
  table: [0, -3],
  shelf: { y: -61, from: -42, step: 12, n: 8, board: -52.5, w: 98 },
  bag: [-33, 64],
  book: [0, 63],
  pan: [33, 62],
  make: [27, 81],
  lean: { x: 0, y: -38, s: 66, r: 50, squash: .86 },
  dial: { x: 0, y: -41 },
};
const WIDE = {
  table: [0, 4],
  shelf: { y: -52.5, from: -84, step: 12, n: 15, board: -44, w: 186 },
  bag: [-72, 33],
  book: [70, -14],
  pan: [70, 27],
  make: [73, 46],
  lean: { x: -46, y: -4, s: 62, r: 46, squash: 1 },
  dial: { x: -45, y: 2 },
};
const tilt = (i, by) => (i * 53 % (2 * by + 1)) - by;
const list = (names) =>
  names.length < 2 ? names.join("") : `${names.slice(0, -1).join(", ")} och ${names[names.length - 1]}`;
const low = (s) => s.charAt(0).toLowerCase() + s.slice(1);

const BOOK =
  '<svg viewBox="0 0 100 116" aria-hidden="true"><path d="M12 10h70c6 0 10 4 10 10v84c0 5-4 8-9 8H14c-6 0-10-4-10-10V18c0-5 3-8 8-8z" fill="#14255c" opacity=".25" transform="translate(3 4)"/><path d="M14 98h72v11H14c-7 0-7-11 0-11z" fill="#fff"/><path d="M14 101h70M14 104.500h70" stroke="#d9cfe0" stroke-width="1.400"/><path d="M12 6h72c4 0 7 3 7 7v86H14c-6 0-10 4-10 8V14c0-5 3-8 8-8z" fill="#2c5bd0"/><path d="M12 6h9v93h-7c-5 0-8 2-10 5V14c0-5 3-8 8-8z" fill="#1d3f99"/><circle cx="55" cy="44" r="25" fill="#fff"/><circle cx="55" cy="44" r="18" fill="none" stroke="#2c5bd0" stroke-width="2"/><path d="M50 30c0 7 1 9 3.200 10L52 57c0 3 6 3 6 0l-1.200-17c2.200-1 3.200-3 3.200-10h-2v8h-1.500v-8h-3v8H52v-8z" fill="#d3301b"/><path d="M71 6h9v25l-4.500-5-4.500 5z" fill="#ffd84d"/></svg>';

export const mount = (root, page) => {
  let scene = page.read("scene"), days = scene.days, W = 100, H = 205, P = TALL, wide = false;
  let open = null, // what is leaned in over: a day, "bag", "home", "book", or null
    moving = null, // a plate that waits for the day it goes to
    placing = null, // a dish that waits for a day
    laid = null, // the dinner that is being timed
    stove = null; // the dinner on the stove
  const plates = {}, extras = T.kept("sides") || {}, chosen = {};
  const cam = el("div.cam"), hud = el("div.hud"), near = el("div.near-plate"), bubble = el("div.bubble");
  root.classList.add("tb");
  bubble.setAttribute("aria-live", "polite");
  const day = (key) => days.find((d) => d.key === key);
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
    bubble.hidden = !text;
    if (!text) return;
    bubble.replaceChildren(
      el("p", {}, text),
      ...(act ? [el("button", { onclick: fn }, act)] : []),
      ...(more.shut ? [el("button.shut", { "aria-label": "Stäng", onclick: more.shut }, "×")] : []),
    );
    kick(bubble, "pop");
    if (more.ms) quiet = setTimeout(() => greet(), more.ms);
  };
  const undo = async () => {
    say("Som det var.", null, null, { ms: 2600 });
    await page.push("undo", {});
  };
  // What is worth knowing when nothing has just happened.
  const greet = () => {
    const n = scene.note, soon = scene.shelf.filter((i) => i.soon);
    if (n) {
      return say(
        n.text + ".",
        n.label,
        n.act === "bag" ? () => shop() : async () => {
          await page.push(n.act, { names: n.names });
          say("Det ligger på listan.", null, null, { ms: 3000 });
        },
      );
    }
    if (soon.length) {
      const a = soon.filter((i) => i.soon === soon[0].soon).slice(0, 2).map((i) => low(i.name));
      return say(`${T.cap(list(a))}: ${soon[0].soon}. Lägg i pannan så hittar jag en rätt.`);
    }
    if (days.every((d) => !d.dish)) {
      return say("Bordet är tomt.", "Planera veckan", () => tell("Planera veckan"));
    }
    say(T.kept("moved") ? "" : "Dra en tallrik dit du vill ha den.");
  };

  /* ---- the table ---- */
  const cloth = el("div.cloth");
  cam.append(cloth);
  const flags = {};
  const put = (p, i) => {
    const s = SEATS[i];
    at(p, s.x + P.table[0], s.y + P.table[1]);
    p.style.setProperty("--s", s.s);
  };
  const face = (p, d) => {
    const dish = dishes[d.dish], beside = dish ? (extras[d.key] || []).filter((k) => dishes[k]) : [];
    p.replaceChildren(
      ...beside.map((k, i) =>
        el("span.xtra", { style: { "--a": `${[-52, 52, 128][i]}deg` } }, art(dishes[k]))
      ),
      dish ? art(dish) : el("span.out", {}, d.out ? "Ute" : d.off ? "–" : "+"),
    );
    p.classList.toggle("bare", !dish);
    p.classList.toggle("done", d.done);
    p.setAttribute(
      "aria-label",
      `${d.long}: ${
        dish
          ? dish.name + (d.done ? ", lagad" : "")
          : d.out
          ? "ni äter ute"
          : d.off
          ? "ingen middag"
          : "inget planerat"
      }`,
    );
  };
  const set = () => {
    for (const k in plates) {
      if (!day(k)) {
        plates[k].remove();
        flags[k].remove();
        delete plates[k];
        delete flags[k];
      }
    }
    days.forEach((d, i) => {
      let p = plates[d.key];
      if (!p) {
        p = plates[d.key] = el("button.plate");
        p.dataset.day = d.key;
        grab(p);
        flags[d.key] = el("span.daytag");
        cam.append(p, flags[d.key]);
      }
      if (open !== d.key) put(p, i);
      const s = SEATS[i];
      at(flags[d.key], s.x + P.table[0], s.y + P.table[1] + s.s / 2 - 1.5);
      flags[d.key].textContent = d.flag;
      flags[d.key].classList.toggle("lit", i === 0);
      const looks = [d.dish, d.out, d.off, d.done, dishes[d.dish] && dishes[d.dish].raw.length, extras[d.key]]
        .join();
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
    });
  };

  // Two plates change places: they slide past each other, and the page hears about it.
  const swap = async (a, b) => {
    if (a === b) return;
    const A = day(a), B = day(b), i = days.indexOf(A), j = days.indexOf(B), p = plates[a], q = plates[b];
    const held = { dish: A.dish, out: A.out, off: A.off, done: A.done };
    Object.assign(A, { dish: B.dish, out: B.out, off: B.off, done: B.done });
    Object.assign(B, held);
    [extras[a], extras[b]] = [extras[b], extras[a]];
    keepSides();
    plates[a] = q;
    plates[b] = p;
    q.dataset.day = a;
    p.dataset.day = b;
    for (const [n, d, k] of [[p, B, j], [q, A, i]]) {
      n.classList.add("up");
      n.is = d.dish;
      n.still = true;
      put(n, k);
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
    const d = day(key);
    delete extras[key];
    keepSides();
    Object.assign(d, { dish: id, out: false, off: false, done: false });
    set();
    say(`${T.short(dishes[id])} ${d.name}.`, "Ångra", undo);
    await page.push("serve", { day: key, dish: id });
  };
  const clear = async (key, out) => {
    const d = day(key);
    if (!out && !d.dish && !d.out) return say(`Ingen middag ${d.name}.`);
    delete extras[key];
    Object.assign(d, { dish: null, out, off: !out, done: false });
    home();
    set();
    say(out ? `Ni äter ute ${d.name}.` : `Ingen middag ${d.name}.`, "Ångra", undo);
    await page.push("clear", { day: key, out });
  };
  const keepSides = () =>
    T.keep(
      "sides",
      Object.fromEntries(Object.entries(extras).filter(([k, v]) => v && v.length && k >= days[0].key)),
    );

  /* ---- pick up, carry, put down. A tap opens. ---- */
  const carry = (node, { over, drop, tap }) => {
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
  const hit = (nodes, x, y, skip) =>
    nodes.find((n) => {
      if (n === skip) return false;
      const r = n.getBoundingClientRect();
      return Math.hypot(x - r.x - r.width / 2, y - r.y - r.height / 2) < r.width * .55;
    }) || null;
  const grab = (p) =>
    carry(p, {
      over: (x, y) => hit(Object.values(plates), x, y, p),
      drop: (n) => swap(p.dataset.day, n.dataset.day),
      tap: () => {
        const key = p.dataset.day;
        if (placing) return place(key);
        if (moving) {
          const from = moving;
          stopMoving();
          return from === key ? say("Den står kvar.", null, null, { ms: 2600 }) : swap(from, key);
        }
        if (open) return home();
        dishes[day(key).dish] ? lean(key) : choose(key);
      },
    });
  const stopMoving = () => {
    moving && plates[moving] && plates[moving].classList.remove("up");
    moving = null;
    root.classList.remove("moving");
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
      over: (x, y) => hit(Object.values(plates), x, y),
      drop: (n) => place(n.dataset.day),
      tap: () => place(days.find((d) => !d.dish && !d.out)?.key || days[0].key),
    });
    placing = { id, p };
    root.classList.add("moving", "placing");
    cam.append(p);
    say(`${dishes[id].name}. Tryck på dagen den ska till.`, "Avbryt", () => {
      drop0();
      greet();
    });
  };
  const place = (key) => {
    const { id } = placing;
    drop0();
    emptyPan();
    serve(key, id);
  };
  const drop0 = () => {
    placing && placing.p.remove();
    placing = null;
    root.classList.remove("moving", "placing");
  };

  /* ---- leaning in ---- */
  const lean0 = (key, cls = "close") => {
    open = key;
    root.classList.add(cls);
    page.busy(true);
    near.remove();
  };
  const home = () => {
    if (root.classList.contains("laying")) {
      const i = days.findIndex((d) => d.key === open);
      if (i >= 0) {
        put(plates[open], i);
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
    laid = null;
    open = null;
    stopMoving();
    root.classList.remove("close", "shop", "laying", "inside", "reading-book");
    Object.values(plates).forEach((p) => p.classList.remove("mine"));
    near.remove();
    look();
    page.busy(!!stove);
    set();
  };
  const lift = (key) => {
    plates[key].classList.add("mine");
    const i = days.findIndex((d) => d.key === key), s = SEATS[i], L = P.lean;
    look(s.x + P.table[0], s.y + P.table[1], L.s / s.s, L.x, L.y);
  };
  const napkin = (title, line, ...buttons) =>
    el(
      "div.napkin",
      {},
      title && el("h3", {}, title),
      line && el("p", {}, line),
      el("div.btns", {}, ...buttons),
    );
  const back = (fn = home, word = "Tillbaka") => el("button", { onclick: fn }, word);

  // Over a plate: what it takes lies round it, what is missing first.
  const lean = (key) => {
    const d = day(key), dish = dishes[d.dish];
    if (!dish) return home();
    lean0(key);
    lift(key);
    const rank = { missing: 0, listed: 1, unsure: 2, home: 3 },
      all = [...dish.parts].sort((a, b) => rank[a[3]] - rank[b[3]]),
      some = all.length > 6 ? all.slice(0, 5) : all,
      L = P.lean,
      word = { missing: "saknas", listed: "på listan", unsure: "finns kvar?" };
    const lay1 = some.map((p, i) => {
      const a = (32 + i * (all.length > 5 ? 23.5 : 29)) * RAD;
      return el(
        `button.part.${p[3]}`,
        {
          "aria-label": `${p[2]}, ${word[p[3]] || p[1] || "finns hemma"}`,
          style: { "--x": L.x + Math.cos(a) * L.r * L.squash, "--y": L.y + Math.sin(a) * L.r, "--i": i },
          onclick: () => part(key, p),
        },
        food(p[0]),
        el("b", {}, T.cap(p[2])),
        (word[p[3]] || p[1]) && el("i", {}, word[p[3]] || p[1]),
      );
    });
    if (all.length > 6) {
      const a = (32 + 5 * 23.5) * RAD;
      lay1.push(
        el(
          "button.part",
          {
            "aria-label": `${all.length - 5} saker till`,
            style: { "--x": L.x + Math.cos(a) * L.r * L.squash, "--y": L.y + Math.sin(a) * L.r, "--i": 5 },
            onclick: () => page.go(`/recipes?id=${dish.recipe}`),
          },
          el("span.more", {}, all.slice(5, 8).map((p) => food(p[0]))),
          el("i", {}, `${all.length - 5} till`),
        ),
      );
    }
    const unsure = dish.parts.filter((p) => p[3] === "unsure").length;
    near.replaceChildren(
      ...lay1,
      napkin(
        dish.name,
        [
          `${T.cap(d.name)}, ${T.long(dish.min)}, för ${dish.servings}.`,
          d.lunch && key === days[0].key && `Lunch: ${low(d.lunch)}.`,
          dish.lacks.length
            ? `${T.cap(list(dish.lacks.slice(0, 3).map(low)))}${
              dish.lacks.length > 3 ? ` och ${dish.lacks.length - 3} till` : ""
            } saknas.`
            : dish.waits.length
            ? "Resten ligger på listan."
            : unsure
            ? ""
            : "Allt finns hemma.",
        ].filter(Boolean).join(" "),
        el("button.main", { onclick: () => lay(key) }, saved()?.day === key ? "Fortsätt laga" : "Laga"),
        dish.lacks.length > 0 && el("button.sun", { onclick: () => fetchAll(key) }, "Lägg på listan"),
        el("button", {
          onclick: () => {
            home();
            moving = key;
            root.classList.add("moving");
            plates[key].classList.add("up");
            say("Tryck på dagen den ska till.", "Avbryt", () => {
              stopMoving();
              greet();
            });
          },
        }, "Byt dag"),
        el("button", { onclick: () => choose(key) }, "Byt rätt"),
        el("button", { onclick: () => page.go(`/recipes?id=${dish.recipe}`) }, "Receptet"),
        back(),
      ),
    );
    hud.append(near);
  };
  const fetchAll = async (key) => {
    const names = dishes[day(key).dish].lacks;
    await page.push("add_items", { names });
    bump();
    if (open === key) lean(key);
  };
  // One thing the dish takes: where it is, and what to do about it.
  const part = (key, [icon, amount, name, state, id]) => {
    const then = () => open === key && lean(key), dish = dishes[day(key).dish];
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
      napkin(
        T.cap(name),
        [amount && `${amount}.`, line].filter(Boolean).join(" "),
        state === "missing" &&
          el("button.main", { onclick: does("add_items", { names: [name] }) }, "Lägg på listan"),
        state === "unsure" && el("button.main", { onclick: does("still_there", { id }) }, "Finns kvar"),
        ["missing", "listed"].includes(state) &&
          el("button", { onclick: does("have", { name }) }, "Finns hemma"),
        state === "unsure" && el("button", { onclick: does("gone", { id }) }, "Slut"),
        state !== "home" && el("button", {
          onclick: () => {
            home();
            tell(`Vad kan jag ta i stället för ${low(name)} i ${dish.name}?`);
          },
        }, "Byt ut"),
        back(then),
      ),
    );
    near.querySelectorAll(".part").forEach((n) =>
      n.classList.toggle("now", n.querySelector("img")?.dataset.k === icon)
    );
  };

  /* ---- something else for a day ---- */
  const choose = async (key) => {
    const d = day(key), was = dishes[d.dish];
    lean0(key);
    lift(key);
    const row = el("div.picks", { "aria-busy": "true" });
    near.replaceChildren(
      row,
      napkin(
        was ? `Något annat ${d.name}?` : d.out ? `Ni äter ute ${d.name}` : `Vad blir det ${d.name}?`,
        d.lunch && key === days[0].key ? `Lunch: ${low(d.lunch)}.` : null,
        el("button.main", { onclick: () => book(key) }, "Ur receptboken"),
        !d.out && el("button", { onclick: () => clear(key, true) }, "Vi äter ute"),
        (was || d.out) && el("button", { onclick: () => clear(key, false) }, "Ingen middag"),
        back(was ? () => lean(key) : home),
      ),
    );
    hud.append(near);
    const { dishes: ids = [] } = await page.push("choices", { day: key });
    if (open !== key || !row.isConnected) return;
    learn();
    row.removeAttribute("aria-busy");
    offer(row, ids, (id) => {
      home();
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
    const id = other || day(key).dish, dish = dishes[id];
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
    let mine = (extras[key] || []).filter((k) => dishes[k] && !other),
      eat = 0,
      plan = T.dinner([id, ...mine], eat);
    p.classList.add("mine");
    p.querySelectorAll(".xtra").forEach((n) => n.remove());
    at(p, ...P.table);
    p.style.setProperty("--s", 41);
    look(...P.table, 1, P.dial.x, P.dial.y);
    const dial = T.dial(plan, { onturn: (m) => when(m) }),
      time = el("b", { "aria-live": "polite" }),
      line = el("p"),
      less = el("button", { "aria-label": "Fem minuter tidigare", onclick: () => when(plan.eat - 5) }, "−"),
      more = el("button", { "aria-label": "Fem minuter senare", onclick: () => when(plan.eat + 5) }, "+");
    at(dial.node, ...P.table);
    cam.append(dial.node);
    const tell1 = () => {
      time.textContent = T.clock(plan.eat);
      begin.textContent = plan.start - T.today > 30 ? "Börja nu" : "Börja";
      less.disabled = plan.eat - 5 < plan.soon;
      const work = plan.steps.filter((s) => s.do !== "rest" && s.do !== "serve")
        .reduce((a, s) => a + (["wait", "bake"].includes(s.do) && !s.take ? .5 : s.hands), 0);
      const late = mine.find((k) => dishes[k].late), lacks = mine.flatMap((k) => sideLacks(k));
      line.textContent = [
        `Börja ${T.clock(plan.start)}. ${Math.max(1, Math.round(work))} minuters arbete${
          late ? `, och ${low(T.short(dishes[late]))} är klar ${T.clock(plan.eat + dishes[late].late)}` : ""
        }.`,
        lacks.length ? `${T.cap(list([...new Set(lacks)]))} saknas.` : "",
      ].filter(Boolean).join(" ");
      buy.hidden = !lacks.length;
      buy.onclick = async () => {
        await page.push("add_items", { names: [...new Set(lacks)] });
        bump();
        line.textContent = "Det ligger på listan.";
        buy.hidden = true;
      };
      dial.show(plan);
    };
    // The plan from this minute. The clock may have gone on while you looked, or there may be time to spare: a little
    // is a break before the first step, and with a lot of it you cook now and eat when it's done.
    const ready = () => {
      const spare = plan.start - T.today;
      if (spare < -1) return T.dinner([id, ...mine], eat);
      if (spare < 2) return plan;
      if (spare > 30) return T.shift(plan, plan.soon);
      return { ...plan, start: T.today, steps: [T.pause(spare, "Du har gott om tid."), ...plan.steps] };
    };
    const when = (m) => {
      m = Math.max(plan.soon, Math.min(23 * 60 + 30, m));
      if (m === plan.eat) return;
      plan = T.shift(plan, m);
      eat = m;
      tell1();
    };
    const row = T.sidesFor(id, mine),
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
    const buy = el("button.sun", { hidden: "" }, "Lägg på listan"),
      begin = el("button.main", { onclick: () => cook(key, ready()) });
    near.replaceChildren(
      ...offers,
      el(
        "div.napkin",
        {},
        el("h3", {}, dish.name),
        line,
        el("div.when", {}, el("span", {}, "Ät"), less, time, more),
        el(
          "div.btns",
          {},
          begin,
          buy,
          back(other ? leaveFor : () => lean(key)),
        ),
      ),
    );
    hud.append(near);
    paint();
    tell1();
  };
  const sideLacks = (k) => scene.sides[k] || (dishes[k] && dishes[k].lacks) || [];

  /* ---- the stove, below the table. The plate comes along and goes back full. ---- */
  const cook = (key, plan, from) => {
    const plate = guest || plates[key], i = Math.max(0, days.findIndex((d) => d.key === key));
    const seat = () => {
      const f = root.getBoundingClientRect(),
        u = parseFloat(getComputedStyle(root).getPropertyValue("--u")),
        s = SEATS[i],
        w = s.s * u;
      return {
        x: f.x + f.width / 2 + (s.x + P.table[0]) * u - w / 2,
        y: f.y + f.height / 2 + (s.y + P.table[1]) * u - w / 2,
        width: w,
        height: w,
      };
    };
    T.stove.day = key;
    page.busy(true);
    chip.hidden = true;
    stove = T.cook(root, plan, plate, seat, async (full, _used, later) => {
      stove = null;
      page.busy(false);
      const L = later && later[0], done = full && !!dishes[plan.ids[0]];
      if (!done) {
        watch();
        return guestFrom ? leaveFor() : greet();
      }
      const d = day(key);
      if (d && d.dish === plan.ids[0]) {
        d.done = d.key === days[0].key;
        plates[key].looks = null;
        set();
      }
      say(
        `${plan.ids.length > 1 ? "Middagen är serverad" : dishes[plan.ids[0]].name}. Smaklig måltid.${
          L ? ` ${T.short(dishes[L.id])} kommer ut ${T.clock(L.at)}.` : ""
        }`,
        "Ångra",
        undo,
      );
      if (L) {
        setTimeout(
          () => (T.ring(), say(`${T.short(dishes[L.id])} är klar. Ta ut den.`)),
          Math.max(0, (L.at - T.today) * 60000 / T.rate),
        );
      }
      await page.push("cooked", { dish: plan.ids[0], sides: plan.ids.slice(1) });
    }, from);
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
  let rang = null;
  const watch = () => {
    const s = saved();
    chip.hidden = !s || !!stove || !!open;
    if (!s) return;
    const min = (Date.now() - s.saved) / 60000 * T.rate,
      next =
        Object.values(s.snap.jobs).filter((j) => j.left > 0).map((j) => j.left / 60 - min).sort((a, b) =>
          a - b
        )[0];
    const name = T.short(JSON.parse(s.raw[0]));
    chip.replaceChildren(
      el("b", {}, `${name} står på spisen`),
      el(
        "i",
        {},
        next === undefined ? "Fortsätt" : next > 0 ? `${Math.ceil(next)} min kvar` : "Klockan har ringt",
      ),
    );
    if (next !== undefined && next <= 0 && rang !== s.saved) {
      rang = s.saved;
      T.ring();
    }
  };
  const watching = setInterval(watch, 1000);

  /* ---- the shelf, and the cupboard behind it. A thing goes in the pan with a tap or a drag. ---- */
  const sign = el("button.board", { onclick: () => cupboard() }), items = new Map();
  const inPan = [],
    pan = el("button.pan", { onclick: () => pan0() }, el("span.iron")),
    make = el("button.make");
  cam.append(sign, pan, make);
  const shelve = () => {
    const S = P.shelf, room = scene.shelf.slice(0, S.n), more = scene.shelf.length - room.length;
    sign.replaceChildren(
      el("b", {}, "Hemma"),
      el(
        "i",
        {},
        more > 0 ? `${more} till i skåpet` : scene.shelf.length ? "Öppna skåpet" : "Skåpet är tomt",
      ),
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
      const tag = it.soon || (it.unsure ? "?" : "");
      b.classList.toggle("unsure", !it.soon && it.unsure);
      b.setAttribute(
        "aria-label",
        `${it.name}${it.soon ? `, ${it.soon}` : it.unsure ? ", kanske slut" : ""}, lägg i pannan`,
      );
      b.replaceChildren(food(it.icon), ...(tag ? [el("i", {}, tag)] : []));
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
    if (inPan.length > 2 || inPan.some((q) => q.id === it.id)) return kick(make, "no");
    inPan.push(it);
    shelve();
  };
  const emptyPan = () => {
    inPan.length = 0;
    shelve();
  };
  const fry = () => {
    pan.replaceChildren(el("span.iron"), ...inPan.map((it, i) => food(it.icon, `in p${i + 1}`)));
    pan.setAttribute(
      "aria-label",
      inPan.length ? `I pannan: ${list(inPan.map((i) => i.name))}. Ta ur` : "Pannan",
    );
    make.textContent = inPan.length ? "Hitta en rätt" : "Lägg något i pannan";
    make.disabled = !inPan.length;
  };
  const pan0 = () =>
    inPan.length
      ? emptyPan()
      : say("Tryck på det du vill laga av, så hittar jag en rätt.", null, null, { ms: 4000 });
  make.onclick = async () => {
    const what = inPan.map((i) => low(i.name));
    make.disabled = true;
    make.textContent = "Letar";
    pan.classList.add("fry");
    const [{ dishes: ids = [] }] = await Promise.all([
      page.push("pan", { items: inPan.map((i) => i.id) }),
      T.wait(500),
    ]);
    pan.classList.remove("fry");
    fry();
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
    near.replaceChildren(
      row,
      napkin(
        `Med ${list(what)}`,
        "Välj en, så lägger du den på en dag sedan.",
        el("button", { onclick: ask }, "Hitta på något nytt"),
        back(),
      ),
    );
    hud.append(near);
  };

  /* ---- everything at home, on its shelves ---- */
  const PLACES = [["fridge", "Kylen"], ["produce", "Frukt och grönt"], ["cupboard", "Skafferiet"], [
    "freezer",
    "Frysen",
  ]];
  let where = "fridge";
  const cupboard = (focus) => {
    if (open && open !== "home") home();
    lean0("home", "inside");
    const has = PLACES.filter(([p]) => scene.shelf.some((i) => i.place === p));
    if (has.length && !has.some(([p]) => p === where)) where = has[0][0];
    const here = scene.shelf.filter((i) => i.place === where);
    const mine = focus && here.find((i) => i.id === focus);
    const old = near.querySelector(".shelves")?.scrollTop || 0;
    const shelves = el(
      "div.shelves",
      {},
      here.map((it, i) =>
        el(
          "button.thing",
          {
            "aria-pressed": !!mine && mine.id === it.id,
            style: { "--i": Math.min(i, 14), "--r": tilt(i, 4) + "deg" },
            onclick: () => cupboard(mine && mine.id === it.id ? null : it.id),
          },
          food(it.icon),
          el("b", {}, T.cap(it.name)),
          (it.soon || it.unsure) && el("i", {}, it.soon || "kvar?"),
        )
      ),
      !here.length && el("p", {}, "Här är det tomt. Det du handlar hamnar här av sig självt."),
    );
    const act = (event, id) => async () => {
      await page.push(event, { id });
      if (open === "home") cupboard();
    };
    const fresh = !near.isConnected;
    near.replaceChildren(
      el(
        "div.closet" + (fresh ? ".opening" : ""),
        {},
        el(
          "div.doors",
          { role: "group", "aria-label": "Var" },
          PLACES.map(([p, name]) =>
            el("button", {
              "aria-pressed": p === where,
              onclick: () => {
                where = p;
                cupboard();
              },
            }, name)
          ),
        ),
        shelves,
      ),
      mine
        ? napkin(
          T.cap(mine.name),
          [
            mine.amount && `${mine.amount}.`,
            mine.soon && `${T.cap(mine.soon)}.`,
            mine.unsure && "Jag är inte säker på att det finns kvar.",
          ]
            .filter(Boolean).join(" ") || "Finns hemma.",
          mine.unsure && el("button.main", { onclick: act("still_there", mine.id) }, "Finns kvar"),
          el("button" + (mine.unsure ? "" : ".main"), {
            onclick: () => {
              home();
              toPan(mine);
            },
          }, "I pannan"),
          el("button", { onclick: act("gone", mine.id) }, "Slut"),
          back(() => cupboard()),
        )
        : napkin(
          null,
          null,
          el("button", { onclick: () => page.go("/pantry") }, "Alla uppgifter"),
          back(home, "Stäng skåpet"),
        ),
    );
    hud.append(near);
    shelves.scrollTop = old;
  };

  /* ---- the recipe book: every dish as a plate on the rack ---- */
  const cover = el(
    "button.book",
    { "aria-label": "Receptboken", onclick: () => book() },
    el("b", {}, "Recept"),
  );
  cover.insertAdjacentHTML("afterbegin", BOOK);
  cam.append(cover);
  let rack = null, find = "", kind = "meal";
  const KINDS = [["meal", "Middag"], ["baking", "Bakat"], ["component", "Såser och tillbehör"]];
  const book = async (forDay) => {
    if (open) home();
    lean0("book", "reading-book");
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
      KINDS.map(([k, name]) =>
        el("button", {
          "data-k": k,
          onclick: () => {
            kind = k;
            fill();
          },
        }, name)
      ),
    );
    const fill = () => {
      kinds.querySelectorAll("button").forEach((b) => b.setAttribute("aria-pressed", b.dataset.k === kind));
      const some = (rack || []).filter((d) =>
        find
          ? d.name.toLowerCase().includes(find)
          : d.type === kind || (kind === "meal" && d.type === "assembly")
      );
      plates1.replaceChildren(
        ...some.map((d, i) =>
          el(
            "button.pick",
            {
              style: { "--i": Math.min(i, 11) },
              onclick: () => forDay ? take(d.id, (id) => (home(), serve(forDay, id))) : page1(d),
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
        el("button.main", { onclick: () => page.go("/recipes") }, "Lägg in ett recept"),
        back(forDay ? () => choose(forDay) : home, "Stäng boken"),
      ));
    const page1 = (d) =>
      foot.replaceChildren(napkin(
        d.name,
        d.min > 0 ? `${T.long(d.min)}, för ${d.servings}.` : `För ${d.servings}.`,
        el("button.main", { onclick: () => take(d.id, hold) }, "Lägg på en dag"),
        el("button", {
          onclick: () =>
            take(d.id, (id) => {
              home();
              lay(days[0].key, id);
            }),
        }, "Laga nu"),
        el("button", { onclick: () => page.go(`/recipes?id=${d.recipe}`) }, "Receptet"),
        back(rest),
      ));
    near.replaceChildren(
      el("div.closet.opening.shelfed", {}, el("div.find", {}, input), kinds, plates1),
      foot,
    );
    rest();
    fill();
    hud.append(near);
    const { dishes: all } = await page.push("rack", {});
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

  /* ---- the bag: what to buy lies on the counter, you toss it in ---- */
  const slip = el("b.slip"),
    bag = el(
      "button.bag",
      { onclick: () => bag0() },
      el("span.greens", {}, food("baguette"), food("lettuce"), food("carrot")),
      el("span.paper"),
      slip,
    ),
    counter = el("div.goods"),
    counterTop = el("div.counter");
  let goods = []; // this visit's things, in their places: what is in the bag leaves a gap, so nothing moves under your finger
  const left = () => goods.filter((g) => !g.in);
  const bump = () => kick(bag, "bump");
  const count = () => {
    const n = scene.bag.length;
    slip.textContent = n ? `${n} att köpa` : goods.length ? "Allt med" : "Tom lista";
    bag.setAttribute("aria-label", `Påsen, ${slip.textContent}`);
  };
  const stock = () => {
    for (const it of scene.bag) {
      const g = goods.find((x) => x.id === it.id);
      if (g) Object.assign(g, it, { in: g.busy ? g.in : false });
      else goods.push({ ...it, in: false });
    }
    const on = new Set(scene.bag.map((i) => i.id));
    for (const g of goods) if (!on.has(g.id) && !g.busy) g.in = true;
  };
  const shelfGoods = () => {
    const kept = new Map([...counter.children].map((n) => [n.dataset.id, n]));
    goods.forEach((g, i) => {
      let b = kept.get(g.id);
      if (!b) {
        b = el("button.good", {
          "data-id": g.id,
          style: { "--i": Math.min(i, 14), "--r": tilt(i, 7) + "deg", "--dy": tilt(i * 3, 3) },
        });
        b.onclick = () => toss(g, b);
        counter.append(b);
      }
      kept.delete(g.id);
      b.replaceChildren(
        food(g.icon),
        el("b", {}, T.cap(g.name)),
        ...(g.amount ? [el("i", {}, g.amount)] : []),
      );
      b.classList.toggle("in", g.in);
      b.setAttribute("aria-pressed", g.in);
      b.tabIndex = g.in ? -1 : 0;
    });
    kept.forEach((n) => n.remove());
  };
  const toss = async (g, b) => {
    if (g.busy) return;
    g.busy = true;
    if (!g.in) fly(b.querySelector("img"));
    g.in = !g.in;
    shelfGoods();
    bump();
    if (g.in) lastIn.push(g);
    const r = await page.push("tick", { id: g.id });
    g.in = !!r.in;
    g.busy = false;
    stock();
    shelfGoods();
    count();
    if (!left().length) say("Allt är med. Vi ses hemma.");
  };
  const lastIn = [];
  const fly = (img) => {
    if (T.still.matches) return;
    const a = img.getBoundingClientRect(), z = bag.getBoundingClientRect(), n = img.cloneNode();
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
      { transform: `translate(${dx}px, ${dy}px) scale(.4) rotate(200deg)`, opacity: .9 },
    ], { duration: 520, easing: "cubic-bezier(.4,0,.6,1)" }).finished.finally(() => n.remove());
  };
  const bag0 = () => {
    if (open !== "bag") return shop();
    // Once open, the bag gives back what went in last.
    const g = lastIn.pop();
    g && g.in ? toss(g, [...counter.children].find((n) => n.dataset.id === g.id)) : home();
  };
  const shop = () => {
    if (open) home();
    goods = goods.filter((g) => !g.in);
    lastIn.length = 0;
    counter.replaceChildren();
    shelfGoods();
    lean0("bag", "shop");
    look(...P.bag, 1.2, wide ? -72 : -30, H / 2 - (wide ? 34 : 40));
    say(goods.length ? "Tryck på det du lagt i korgen." : "Listan är tom.");
  };
  const line = el("input", {
    placeholder: "Skriv till något",
    "aria-label": "Skriv till något på listan",
    autocomplete: "off",
    enterkeyhint: "done",
  });
  const shopBar = el(
    "form.shopbar",
    {
      onsubmit: async (e) => {
        e.preventDefault();
        const v = line.value.trim();
        if (!v) return;
        line.value = "";
        await page.push("add_line", { line: v });
        counter.scrollTop = 1e6;
      },
    },
    line,
    el("button.main", { type: "submit", "aria-label": "Lägg till" }, "+"),
    el("button", { onclick: () => page.go("/shop") }, "Kvitto"),
    el("button", { onclick: home }, "Till köket"),
  );
  cam.prepend(counterTop);
  cam.append(bag);

  /* ---- said to Tore ---- */
  let told = false, noted = null;
  const tell = (text) => {
    told = text;
    say("Tore ordnar det", null, null, { busy: true });
    noted = null;
    page.push("tell", { text }).then(heard);
  };
  const heard = () => {
    const s = page.read("said");
    if (!s?.note) noted = null;
    else if (s.note !== noted) {
      noted = s.note;
      // It went wrong, or a page we came from had something to say.
      const again = told;
      told = false;
      return say(s.note, again ? "Försök igen" : null, () => tell(again), {
        shut: () => (page.push("dismiss_pi_reply", {}), greet()),
      });
    }
    if (!told || !s) return;
    if (s.text) {
      return say(s.text, null, null, {
        busy: !!s.working,
        shut: s.working ? null : () => (told = false, page.push("dismiss_pi_reply", {}), greet()),
      });
    }
    if (s.working) return say(s.working, null, null, { busy: true });
    told = false;
    greet();
  };

  /* ---- where a dinner laid from a recipe's own page goes back to ---- */
  let guestFrom = null;
  const leaveFor = () => {
    const to = guestFrom;
    guestFrom = null;
    home();
    to && to !== "/today" ? page.go(to) : greet();
  };

  hud.append(counter, shopBar, el("div.talk", {}, bubble, chip));
  root.append(cam, hud);
  const stage = () => {
    at(cloth, ...P.table);
    at(pan, ...P.pan);
    at(make, ...P.make);
    at(cover, ...P.book);
    at(bag, ...P.bag);
    set();
    shelve();
  };
  learn();
  stock();
  const unwatch = T.unit(root, (w, h, isWide) => {
    const turned = isWide !== wide;
    [W, H, wide, P] = [w, h, isWide, isWide ? WIDE : TALL];
    root.style.setProperty("--top", -H / 2);
    root.style.setProperty("--bot", H / 2);
    root.style.setProperty("--w2", W / 2);
    if (turned && open && !stove) home();
    stage();
  });
  look();
  count();
  shelfGoods();
  watch();
  greet();

  const first = page.read("lay");
  if (first && dishes[first.dish]) {
    guestFrom = first.from;
    const on = days.find((d) => d.dish === first.dish);
    lay(on ? on.key : days[0].key, on ? null : first.dish);
  }

  return {
    tell,
    home: () => stove || home(),
    update() {
      scene = page.read("scene");
      const was = JSON.stringify(days.map((d) => [d.key, d.dish]));
      days = scene.days;
      learn();
      stock();
      set();
      shelve();
      count();
      shelfGoods();
      heard();
      if (
        open && day(open) && !root.classList.contains("laying") &&
        was !== JSON.stringify(days.map((d) => [d.key, d.dish]))
      ) home();
    },
    destroy() {
      clearInterval(watching);
      clearTimeout(quiet);
      stove && stove.stop();
      unwatch();
      page.busy(false);
      root.replaceChildren();
    },
  };
};
