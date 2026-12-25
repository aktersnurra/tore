import { T } from "./core";

/* Everything at home, as you find it: the fridge with the freezer under it, the cupboard and the crates of fruit and
   vegetables, all open at once above the table. Every package is a thing of its own. What goes off soon wears a tag. A thing is carried
   to the pan, to the bag or to another place, and frozen or thawed on the way. Lean in on a place to read the labels. */

const { el, food } = T;

export const PLACES = {
  fridge: "Kylen",
  freezer: "Frysen",
  cupboard: "Skafferiet",
  produce: "Frukt och grönt",
};
const TO = {
  fridge: "Till kylen",
  freezer: "Till frysen",
  cupboard: "Till skafferiet",
  produce: "Till frukt och grönt",
};
const IN = {
  fridge: "i kylen",
  freezer: "i frysen",
  cupboard: "i skafferiet",
  produce: "bland frukt och grönt",
};
// As the server guesses (`Tore.Pantry.move/3`): shown at once, and set right by its answer.
const FROZEN = 90, THAWED = 2;

// Where the four stand, [left, top, width, height] from the middle of the room.
const stand = (W, H, wide) => {
  if (wide) {
    const y = 15 - H / 2, h = H - 50, x = -94;
    return {
      fridge: [x, y, 46, h],
      freezer: [x + 47.5, y, 40, h],
      cupboard: [x + 91, y, 56, h],
      produce: [x + 149, y, 39, h],
    };
  }
  const y = 18 - H / 2, h = H - 62, L = -48.2, R = 1.2, w = 47;
  return {
    fridge: [L, y, w, h * .66],
    freezer: [L, y + h * .66 + .8, w, h * .34 - .8],
    cupboard: [R, y, w, h * .6],
    produce: [R, y + h * .6 + 2, w, h * .4 - 2],
  };
};
// "kyck-ling-lår-filé", "kokos-mjölk": a long word may break before what starts its next syllable.
export const divided = (name) =>
  name.replace(
    /([aeiouyåäöé][^aeiouyåäöé\s]*?)(?=(?:(?<!n)[bdfgkpt]r|(?<!n)[bdfghklmnpst]j|[^aeiouyåäöé\s])[aeiouyåäöé])/g,
    "$1\u00ad",
  );
const BAND = 3.4; // the shelf's front edge, where the labels are

const tilt = (i, by) => (i * 53 % (2 * by + 1)) - by;
// How long it has, short enough for a tag.
export const tag = (days) =>
  days < 0 ? "gick ut" : days === 0 ? "i dag" : days === 1 ? "1 dag" : `${days} dgr`;
const lasts = (days) =>
  days === null || days === undefined
    ? ""
    : days < -1
    ? `Gick ut för ${-days} dagar sedan.`
    : days === -1
    ? "Gick ut i går."
    : days === 0
    ? "Ska ätas i dag."
    : days === 1
    ? "Håller till i morgon."
    : days <= 45
    ? `Håller ${days} dagar till.`
    : `Håller ${Math.round(days / 30)} månader till.`;

/* `k` is what the table lends: its camera and layers, the pan's things, and the way back. */
export const pantry = (k) => {
  const { root, cam, hud, near, at, look, napkin, back, shut, page, kick } = k;
  const room = el("div.room", { lang: "sv" }), zones = {}, things = new Map();
  let RY = 230, Z = {}, at1 = null, picked = null, first = false, on = false;

  for (const p in PLACES) {
    zones[p] = el(
      `button.zone.${p}`,
      { "aria-label": `${PLACES[p]}, titta närmare`, onclick: () => lean(at1 === p ? null : p) },
      el("span.in"),
      ...(p === "cupboard" ? [el("span.leaf"), el("span.leaf.right")] : [el("span.leaf")]),
      el("b.sign", {}, PLACES[p]),
    );
    // What stands in front of the food: the drawers' and the crates' fronts.
    if (p === "freezer" || p === "produce") zones[p].front = el(`span.front.${p}`);
    room.append(zones[p], ...(zones[p].front ? [zones[p].front] : []));
  }
  cam.append(room);

  const shelf = () => k.scene().shelf;
  const thing = (id) => shelf().find((i) => i.id === id);
  const soon = () => shelf().filter((i) => i.soon).sort((a, b) => a.days - b.days);

  /* ---- everything in its place ---- */
  const arrange = () => {
    const { W, H, wide } = k.size();
    RY = H + 6;
    Z = stand(W, H, wide);
    at(room, 0, -RY);
    const names = {};
    for (const it of shelf()) names[it.name] = (names[it.name] || 0) + 1;
    const seen = new Set();
    for (const p in PLACES) {
      const [x, y, w, h] = Z[p], here = shelf().filter((i) => i.place === p);
      const ix = x + 2.2, iy = y + 7.5, iw = w - 4.4, ih = h - 9;
      // As few across as there is room for, so things are as big as they can be.
      let c = 3;
      const rows = () => Math.max(1, Math.floor(ih / (iw / c * 1.12 + BAND)));
      while (rows() * c < here.length && c < 8) c++;
      const n = rows(), row = ih / n, cell = iw / c, size = Math.min(cell * .94, row - BAND - .6, 17);
      for (const z of [zones[p], zones[p].front]) {
        if (!z) continue;
        at(z, x + w / 2, y + h / 2);
        for (const [v, q] of [["--w", w], ["--h", h], ["--row", row]]) z.style.setProperty(v, q);
      }
      zones[p].classList.toggle("empty", !here.length);
      here.slice(0, n * c).forEach((it, i) => {
        seen.add(it.id);
        const b = things.get(it.id) || make(it), pile = p === "produce";
        at(
          b,
          ix + (i % c + .5) * cell + (pile ? tilt(i * 3, 3) * .12 : 0),
          iy + (Math.floor(i / c) + 1) * row - BAND - size / 2 + (p === "freezer" ? 1 : .3),
        );
        b.style.setProperty("--s", size);
        b.style.setProperty("--c", cell);
        b.style.setProperty("--r", `${tilt(i, pile ? 14 : 4)}deg`);
        // Letters that fit its label.
        dress(b, it, names[it.name] > 1, wide ? (cell - 1.8) / 1.52 : 10.2);
      });
    }
    for (const [id, b] of things) {
      if (seen.has(id)) continue;
      b.classList.add("gone");
      setTimeout(() => b.remove(), 300);
      things.delete(id);
    }
    frame();
  };
  const make = (it) => {
    const b = el("button.kept", {});
    things.set(it.id, b);
    b.dataset.id = it.id;
    grab(b, it.id);
    room.append(b);
    return b;
  };
  const dress = (b, it, twin, fit) => {
    const looks = [it.icon, it.name, it.amount, it.days, it.soon, it.unsure, it.place, twin, fit].join();
    b.classList.toggle("used", k.inPan.some((q) => q.id === it.id));
    b.classList.toggle("picked", picked === it.id);
    if (b.looks === looks) return;
    b.looks = looks;
    const frozen = it.place === "freezer";
    b.classList.toggle("frozen", frozen);
    b.classList.toggle("twin", twin);
    b.classList.toggle("pile", it.place === "produce");
    b.classList.toggle("soon", !!it.soon);
    b.classList.toggle("tired", !frozen && it.days !== null && it.days <= 0);
    b.classList.toggle("old", !frozen && it.days !== null && it.days < 0);
    b.classList.toggle("unsure", it.unsure);
    b.setAttribute(
      "aria-label",
      [T.cap(it.name), it.amount, IN[it.place], it.soon, it.unsure && "kanske slut"].filter(Boolean).join(
        ", ",
      ),
    );
    // A long word gets somewhat smaller letters, so it keeps to its own shelf; a very long one is divided.
    const long = Math.max(...it.name.split(" ").map((w) => w.length));
    b.style.setProperty("--f", Math.max(.8, Math.min(1, fit / long)).toFixed(2));
    const name = long * .8 > fit ? divided(it.name) : it.name;
    b.replaceChildren(
      food(it.icon),
      el("b", {}, el("span", {}, T.cap(name)), it.amount && el("u", {}, it.amount)),
      ...(it.soon
        ? [el("i" + (it.days > 1 ? ".mild" : ""), {}, tag(it.days))]
        : it.unsure
        ? [el("i.ask", {}, "?")]
        : []),
    );
  };

  /* ---- the camera: the whole room, or one place ---- */
  const frame = () => {
    if (!on) return;
    const { H, wide } = k.size(), z = at1 && !wide && Z[at1];
    root.classList.toggle("reading-labels", !!z || wide);
    root.classList.toggle("leaning", !!z);
    if (!z) {
      root.style.setProperty("--z", 1);
      look(0, -RY);
    } else {
      const s = Math.min(97 / z[2], (H - 60) / z[3]);
      root.style.setProperty("--z", s);
      look(z[0] + z[2] / 2, -RY + z[1] + z[3] / 2, s, 0, -12);
    }
    for (const p in zones) zones[p].classList.toggle("now", at1 === p);
    out.textContent = z ? "Se allt" : "Bordet";
    if (!quiet) greet();
  };
  const lean = (p) => {
    if (k.size().wide) p = null;
    first && firsts(false);
    unpick();
    at1 = p;
    frame();
  };

  /* ---- the line at the top: where you are, what to eat first, and what just happened ---- */
  const head = el("div.roomhead", { "aria-live": "polite" });
  let quiet = null; // while something just happened is being said
  const greet = () => {
    clearTimeout(quiet);
    quiet = null;
    const past = soon().filter((i) => i.days < 0).length, n = soon().length - past;
    head.replaceChildren(
      el("h2", {}, "Hemma"),
      n || past
        ? el(
          "button.sun",
          { "aria-pressed": first, onclick: () => firsts(!first) },
          n ? `${n} att äta först` : `${past} har gått ut`,
        )
        : el("p", {}, shelf().length ? "Inget håller på att bli gammalt." : "Det du handlar hamnar här."),
    );
  };
  const tell = (text, act, fn) => {
    clearTimeout(quiet);
    head.replaceChildren(el("p.said", {}, text), ...(act ? [el("button.sun", { onclick: fn }, act)] : []));
    quiet = setTimeout(greet, 7000);
  };
  const undo = async () => {
    tell("Som det var.");
    await page.push("undo", {});
  };

  /* ---- what goes off, in the light, and the rest of it in the shade ---- */
  const firsts = (yes) => {
    first = yes;
    unpick();
    root.classList.toggle("first", yes);
    at1 = null;
    greet();
    frame();
    if (!yes) return;
    const groups = new Map();
    for (const it of soon()) groups.set(it.soon, [...groups.get(it.soon) || [], k.low(it.name)]);
    // What has gone past its date is for you to judge, so it isn't cooked without asking.
    const three = soon().filter((i) => i.days >= 0).slice(0, 3);
    near.replaceChildren(napkin(
      three.length ? "Ät det här först" : "Har gått ut",
      three.length
        ? [...groups].map(([when, names]) => `${T.cap(k.list([...new Set(names)]))}: ${when}.`).join(" ")
        : `${
          T.cap(k.list([...new Set([...groups.values()].flat())]))
        }. Titta och lukta, och tryck på det som ska bort.`,
      three.length > 0 && el("button.main", {
        onclick: () => {
          k.emptyPan();
          three.forEach(k.toPan);
          k.find();
        },
      }, three.length > 1 ? "Hitta en rätt av det" : "Hitta en rätt"),
      shut(() => firsts(false)),
    ));
    hud.append(near);
  };

  /* ---- one thing in the hand ---- */
  const unpick = () => {
    picked = null;
    things.forEach((b) => b.classList.remove("picked"));
    near.remove();
  };
  const pick = (id) => {
    const it = thing(id);
    if (!it || picked === id) return unpick();
    if (first) firsts(false);
    unpick();
    picked = id;
    things.get(id).classList.add("picked");
    const inside = k.inPan.some((q) => q.id === id);
    near.replaceChildren(napkin(
      T.cap(it.name),
      [
        [it.amount, IN[it.place]].filter(Boolean).join(" ") + ".",
        lasts(it.days),
        it.unsure && "Jag är inte säker på att det finns kvar.",
      ].filter(Boolean).map(T.cap).join(" "),
      it.unsure && el("button.main", { onclick: act("still_there", it) }, "Finns kvar"),
      !inside && el("button" + (it.unsure ? "" : ".main"), {
        onclick: () => {
          unpick();
          fling(it);
        },
      }, "I pannan"),
      el("button", { onclick: () => moves(it) }, "Flytta"),
      el("button", { onclick: act("gone", it) }, "Slut"),
      el("button", { onclick: () => (unpick(), again(it)) }, "Köp ny"),
      shut(unpick),
    ));
    hud.append(near);
  };
  // The same as carrying it, for a thumb that would rather tap.
  const moves = (it) => {
    near.replaceChildren(napkin(
      `Vart ska ${it.amount || "det"}?`,
      it.place === "freezer" ? "Upptinat håller det två dagar." : "I frysen håller det tre månader.",
      ...Object.keys(PLACES).filter((p) => p !== it.place).map((p) =>
        el("button" + (p === "freezer" ? ".main" : ""), {
          onclick: () => (unpick(), carryTo(it, p)),
        }, PLACES[p])
      ),
      back(() => (picked = null, pick(it.id))),
    ));
  };
  const act = (event, it) => async () => {
    unpick();
    if (event === "gone") {
      things.get(it.id)?.classList.add("gone");
      tell(`${T.cap(it.name)} är slut.`, "Ångra", undo);
    } else tell(`${T.cap(it.name)} finns kvar.`);
    await page.push(event, { id: it.id });
  };
  const again = async (it) => {
    kick(bag, "bump");
    tell(`${T.cap(it.name)} står på listan.`);
    await page.push("add_items", { names: [it.name] });
  };
  const carryTo = async (it, place) => {
    if (place === it.place) return;
    const cold = place === "freezer", thaws = it.place === "freezer", b = things.get(it.id);
    it.place = place;
    if (cold) it.days = Math.max(it.days ?? 0, FROZEN);
    if (thaws && it.days !== null) it.days = Math.min(it.days, THAWED);
    it.soon = it.days !== null && it.days <= 3 ? it.soon || tag(it.days) : null;
    arrange();
    if (b && (cold || thaws)) {
      kick(b, cold ? "freezing" : "thawing");
      b.append(el(cold ? "span.flakes" : "span.drips"));
      setTimeout(
        () => (b.classList.remove("freezing", "thawing"), b.querySelector(".flakes,.drips")?.remove()),
        1600,
      );
    }
    kick(zones[place], "got");
    tell(
      `${T.cap(it.name)} ${IN[place]}. ${cold ? "Håller i tre månader." : thaws ? "Håller i två dagar." : ""}`
        .trim(),
      "Ångra",
      undo,
    );
    await page.push("move", { id: it.id, place });
  };

  /* ---- the counter below: the pan, the way back, and the bag ---- */
  const pan = el("button.pan", {
      onclick: () => k.inPan.length ? k.emptyPan() : tell("Dra hit det du vill laga av."),
    }),
    cook = el("button.sun", { onclick: () => k.find() }),
    out = el("button", { onclick: () => at1 ? lean(null) : k.leave() }, "Bordet"),
    bag = el(
      "button.bag",
      { "aria-label": "Påsen, till inköpslistan", onclick: () => k.shop() },
      T.bag(
        el("span.greens", {}, food("baguette"), food("lettuce"), food("carrot")),
        el("b.slip", {}, "Köp ny"),
      ),
    );
  const strip = el(
    "div.strip",
    {},
    pan,
    el("div.two", {}, cook, el("div.ways", {}, out, k.asList("/pantry"))),
    bag,
  );
  const fry = () => {
    pan.replaceChildren(
      el("span.iron"),
      ...k.inPan.map((it, i) => food(it.icon, `in p${i + 1}`)),
    );
    pan.setAttribute(
      "aria-label",
      k.inPan.length ? `I pannan: ${k.list(k.inPan.map((i) => i.name))}. Ta ur` : "Pannan",
    );
    cook.textContent = k.inPan.length ? "Hitta en rätt" : "Dra något till pannan";
    cook.disabled = !k.inPan.length;
    things.forEach((b, id) => b.classList.toggle("used", k.inPan.some((q) => q.id === +id || q.id === id)));
  };
  // Into the pan from where it stands, in an arc.
  const fling = (it) => {
    const img = things.get(it.id)?.querySelector("img");
    if (k.inPan.length > 2) return kick(cook, "no");
    if (img && !T.still.matches) k.fly(img, pan, .7);
    setTimeout(() => k.toPan(it), T.still.matches ? 0 : 430);
  };

  /* ---- carrying. The thing itself stays put in the shade while its picture follows the finger, so the camera is
     free to lean back and show the whole room to put it in. ---- */
  const grab = (b, id) => {
    b.addEventListener("pointerdown", (e) => {
      if (e.button) return;
      const x0 = e.clientX, y0 = e.clientY;
      let ghost = null, word = null, to = null;
      try {
        b.setPointerCapture(e.pointerId);
      } catch {}
      const over = (x, y) => {
        const inside = (n, pad = 0) => {
          const r = n.getBoundingClientRect();
          return x > r.x - pad && x < r.right + pad && y > r.y - pad && y < r.bottom + pad;
        };
        if (inside(pan, 8)) return pan;
        if (inside(bag, 4)) return bag;
        return Object.values(zones).find((z) => inside(z)) || null;
      };
      const says = (n, it) => {
        if (n === pan) return "I pannan";
        if (n === bag) return "Köp ny";
        const p = Object.keys(zones).find((q) => zones[q] === n);
        if (!p || p === it.place) return T.cap(it.name);
        return p === "freezer" ? "Frys in: 3 månader" : it.place === "freezer" ? "Tina: 2 dagar" : TO[p];
      };
      const move = (ev) => {
        const x = ev.clientX, y = ev.clientY, it = thing(id);
        if (!it) return;
        if (!ghost) {
          if (Math.hypot(x - x0, y - y0) <= 7) return;
          unpick();
          if (first) firsts(false);
          const r = b.getBoundingClientRect(), f = root.getBoundingClientRect();
          word = el("b", {}, T.cap(it.name));
          ghost = el(
            "span.ghost",
            { style: { width: `${Math.max(r.width, 64)}px`, "--left": `${f.x}px`, "--top0": `${f.y}px` } },
            food(it.icon),
            word,
          );
          hud.append(ghost);
          b.classList.add("lifted");
          if (at1) lean(null);
        }
        ghost.style.transform =
          `translate(calc(${x}px - var(--left) - 50%),calc(${y}px - var(--top0) - 62%))`;
        const n = over(x, y);
        if (n !== to) {
          to && to.classList.remove("near");
          n && n.classList.add("near");
          to = n;
          word.textContent = says(n, it);
        }
      };
      const end = (ev) => {
        b.removeEventListener("pointermove", move);
        b.removeEventListener("pointerup", end);
        b.removeEventListener("pointercancel", end);
        if (!ghost) return;
        to && to.classList.remove("near");
        b.classList.remove("lifted");
        b.dataset.dragged = "1";
        setTimeout(() => delete b.dataset.dragged, 60);
        ghost.remove();
        const it = thing(id), place = Object.keys(zones).find((p) => zones[p] === to);
        if (!it || ev.type !== "pointerup") return;
        // It falls into place from where it was let go.
        if (to !== pan) letGo(b, ev.clientX, ev.clientY);
        if (to === pan) k.toPan(it);
        else if (to === bag) again(it);
        else if (place) carryTo(it, place);
      };
      b.addEventListener("pointermove", move);
      b.addEventListener("pointerup", end);
      b.addEventListener("pointercancel", end);
    });
    b.addEventListener("click", () => {
      if (!b.dataset.dragged) pick(id);
    });
  };
  const letGo = (b, x, y) => {
    const f = root.getBoundingClientRect(),
      u = k.u(),
      x1 = b.style.getPropertyValue("--x"),
      y1 = b.style.getPropertyValue("--y");
    b.classList.add("jump");
    at(b, (x - f.x - f.width / 2) / u, (y - f.y - f.height / 2) / u);
    void b.offsetWidth;
    b.classList.remove("jump");
    at(b, x1, y1);
  };

  return {
    open() {
      on = true;
      at1 = null;
      arrange();
      fry();
      hud.append(head, strip);
      // The doors swing open once you're there.
      setTimeout(() => on && room.classList.add("open"), T.still.matches ? 0 : 240);
    },
    firsts: () => firsts(true),
    shut() {
      if (!on) return;
      on = first = false;
      at1 = null;
      unpick();
      clearTimeout(quiet);
      quiet = null;
      root.classList.remove("first", "leaning", "reading-labels");
      room.classList.remove("open");
      head.remove();
      strip.remove();
    },
    set() {
      if (on) arrange();
      else at(room, 0, -k.size().H - 6);
      if (on && picked && !thing(picked)) unpick();
    },
    fry: () => on && fry(),
    full: () => kick(cook, "no"),
    get on() {
      return on;
    },
  };
};
