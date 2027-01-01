import { T } from "./core";
import { headline } from "./head";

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
const stand = (W, H, wide, desk) => {
  if (desk) {
    // The whole wall beside the app's own shelf.
    const y = 15 - H / 2, h = H - 47, f = (W - 14) / 181;
    let x = 4 - W / 2;
    const next = (w) => [x, y, w * f, h, x += w * f + 2].slice(0, 4);
    return { fridge: next(46), freezer: next(40), cupboard: next(56), produce: next(39) };
  }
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
// "torsk-filé", "kycklinglår-filé": a long word may break before the food it ends with, and one with no room even then
// also at the start of a syllable, three letters from its ends: "kros-sade".
const LAST =
  /^(?!sparris)(.{3,}?)(bröd|bullar|bönor|chips|druvor|dryck|filé|frön|färs|fond|gryn|grädde|gubbar|juice|korv|krydda|kål|kött|lök|medel|melon|mjöl|mjölk|morötter|nötter|olja|ost|pasta|peppar|potatis|puré|ris|rötter|skinka|smör|socker|sylt|sås|tomater|yoghurt|ägg|ärtor)$/;
const divided = (name, syllables) =>
  name.split(" ").map((word) => {
    const [, head, last] = word.match(LAST) || [0, word];
    if (!syllables) return head + (last ? "\u00ad" + last : "");
    const bits = head.replace(
      /([aeiouyåäöé][^aeiouyåäöé]*?)(?=(?:(?<!n)[bdfgkpt]r|(?<!n)[bdfghklmnpst]j|[^aeiouyåäöé])[aeiouyåäöé])/g,
      "$1\u00ad",
    ).split("\u00ad");
    const glue = (at) => bits.splice(at, 2, bits[at] + bits[at + 1]);
    while (bits.length > 1 && bits[0].length < 3) glue(0);
    while (bits.length > 1 && !last && bits.at(-1).length < 3) glue(bits.length - 2);
    return [...bits, ...(last ? [last] : [])].join("\u00ad");
  }).join(" ");
// A name on a label with so much room, in letters of `size`: [name, how much smaller they must be]. A long word gets
// somewhat smaller letters, down to `least`; a longer one is divided where two words meet, or stays whole in letters a
// little smaller still, before it's divided anywhere else. A name is always read whole.
export const fitted = (name, room, size, least) => {
  const f = (words) => room / size / Math.max(...T.cap(words).split(" ").map(T.wide)), whole = f(name);
  if (whole >= least) return [T.cap(name), Math.min(1, whole)];
  const cut = (syllables) => {
    const parts = divided(name, syllables);
    return [T.cap(parts), f(parts.replaceAll("\u00ad", "- "))];
  };
  const [joined, g] = cut(false);
  if (g > whole && g >= least * .8) return [joined, Math.min(.9, g)];
  if (whole >= least * .82) return [T.cap(name), whole];
  const [parts, h] = cut(true);
  return [parts, Math.max(least * .9, Math.min(.9, h))];
};
const FAR = 3.1; // a label's letters on a phone, from across the room
const BAND = 3.4; // the shelf's front edge, where the labels are

const tilt = (i, by) => (i * 53 % (2 * by + 1)) - by;
// How long it has, short enough for a tag.
export const tag = (days) =>
  days < 0 ? "gick ut" : days === 0 ? "i dag" : days === 1 ? "1 dag" : `${days} dgr`;
const lasts = (days) =>
  days === null || days === undefined
    ? "Utan datum."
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
  const { root, cam, hud, at, look, napkin, grid, slot, stepper, back, shut, sheet, unsheet, page, kick } = k;
  const room = el("div.room", { lang: "sv" }), zones = {}, holds = {}, things = new Map();
  let RY = 230, Z = {}, at1 = null, picked = null, first = false, on = false;
  // Who stands where: a thing keeps its place while you're here, also for when it comes back, and what's new to a
  // place goes last.
  let seats = {};

  for (const p in PLACES) {
    zones[p] = el(
      `button.zone.${p}`,
      { "aria-label": `${PLACES[p]}, titta närmare`, onclick: () => lean(at1 === p ? null : p) },
      el("span.in"),
      ...(p === "cupboard" ? [el("span.leaf"), el("span.leaf.right")] : [el("span.leaf")]),
      el("b.sign", {}, PLACES[p]),
    );
    // Its shelves and what stands on them, which can be taller than the cabinet: then they roll by in it, and a tag
    // on its edge says how much is further down.
    const racks = el("div.racks"),
      hold = el(`div.hold.in-${p}`, {
        onclick: (e) => e.target.closest(".kept") || (k.size().wide ? unpick() : lean(at1 === p ? null : p)),
      }, racks),
      below = el("button.below", {
        onclick: () =>
          at1 === p || k.size().wide
            ? hold.scrollBy({ top: 2 * seats[p].row * k.u(), behavior: "smooth" })
            : lean(p),
      });
    hold.addEventListener("scroll", () => deeper(p), { passive: true });
    holds[p] = { hold, racks, below };
    room.append(zones[p], hold, below);
  }
  // All of them are measured before any is changed, so the room is laid out once and not once for each.
  const deeper = (...places) => {
    const u = k.u(), rolled = places.map((p) => [holds[p].hold.scrollTop, holds[p].hold.clientHeight]);
    places.forEach((p, nth) => {
      const { hold, below } = holds[p], { ids = [], c, row, long } = seats[p] || {}, [top, height] = rolled[nth];
      const end = (top + height) / u;
      const n = long
        ? ids.filter((id, i) => thing(id)?.place === p && (Math.floor(i / c) + .7) * row > end).length
        : 0;
      below.hidden = !n;
      hold.classList.toggle("deep", top > 4);
      below.textContent = `${n} till`;
    });
  };
  cam.append(room);

  const shelf = () => k.scene().shelf;
  const thing = (id) => shelf().find((i) => i.id === id);
  const soon = () => shelf().filter((i) => i.soon).sort((a, b) => a.days - b.days);

  /* ---- everything in its place ---- */
  const arrange = () => {
    const { W, H, wide, desk } = k.size();
    RY = H + 6;
    Z = stand(W, H, wide, desk);
    at(room, 0, -RY);
    const seen = new Set();
    // On a phone a name may take two lines, so the shelf is that much further up.
    const lift = wide ? 0 : 2.6, band = BAND + lift;
    for (const p in PLACES) {
      const [x, y, w, h] = Z[p], here = shelf().filter((i) => i.place === p), seat = seats[p] ||= { ids: [] };
      const iy = y + 7.5, iw = w - 4.4, ih = h - 9;
      // As few across as there is room for, so things are as big as they can be; more when more comes.
      if (seat.w !== w || seat.h !== h) Object.assign(seat, { w, h, c: 3 });
      let c = seat.c;
      const rows = () => Math.max(1, Math.floor(ih / (iw / c * 1.12 + band)));
      // Never so many that a name can't be read.
      while (rows() * c < here.length && c < Math.max(3, Math.floor(iw / (wide ? 10 : 13)))) c++;
      seat.c = c;
      const n = rows(), fresh = here.map((it) => it.id).filter((id) => !seat.ids.includes(id));
      // What's gone leaves its place empty, until that place is needed.
      if (seat.ids.length + fresh.length > n * c && (fresh.length || here.length <= n * c)) {
        seat.ids = seat.ids.filter((id) => here.some((it) => it.id === id));
      }
      seat.ids.push(...fresh);
      // More than it has room for goes on more shelves, below the ones you see: the last of those is cut in half.
      const all = Math.ceil(seat.ids.length / c), long = seat.long = all > n;
      const row = seat.row = ih / (long ? Math.max(1.55, n - .45) : n), cell = iw / c;
      const size = Math.min(cell * .94, row - band - .6, 17), { hold, racks, below } = holds[p];
      at(zones[p], x + w / 2, y + h / 2);
      zones[p].tabIndex = wide ? -1 : 0; // there's nothing to lean in to, it's all in sight
      at(hold, x + w / 2, iy + ih / 2);
      at(below, x + w / 2, iy + ih - 1.6);
      zones[p].style.setProperty("--h", h);
      hold.style.setProperty("--h", ih);
      racks.style.setProperty("--h", Math.max(all, n) * row);
      for (const z of [zones[p], hold]) z.style.setProperty("--w", w);
      hold.style.setProperty("--row", row);
      hold.style.setProperty("--sh", row - lift);
      hold.classList.toggle("long", long);
      zones[p].classList.toggle("empty", !here.length);
      here.forEach((it) => {
        const i = seat.ids.indexOf(it.id);
        seen.add(it.id);
        const b = things.get(it.id) || make(it), pile = p === "produce";
        if (b.parentNode !== racks) rehome(b, racks);
        at(
          b,
          (i % c + .5) * cell - iw / 2 + (pile ? tilt(i * 3, 3) * .12 : 0),
          (Math.floor(i / c) + 1) * row - band - size / 2 + (p === "freezer" ? 1 : .3),
        );
        b.style.setProperty("--s", size);
        b.style.setProperty("--c", cell);
        b.style.setProperty("--r", `${tilt(i, pile ? 14 : 4)}deg`);
        // Two of the same side by side say how much each of them holds, in place of the name.
        const twin = [i - 1, i + 1].some((j) => here.some((o) => o.id === seat.ids[j] && o.name === it.name));
        // Letters that fit its label.
        dress(b, it, twin, cell - 1.9, wide ? 0 : zoom(Z[p]));
      });
    }
    deeper(...Object.keys(PLACES));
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
    return b;
  };
  // To another place's shelves, from where it is just now.
  const rehome = (b, racks) => {
    const was = b.isConnected && b.getBoundingClientRect();
    racks.append(b);
    was && put(b, was.x + was.width / 2, was.y + was.height / 2);
  };
  // To a spot on the screen, at once.
  const put = (b, x, y) => {
    const f = b.parentNode.getBoundingClientRect(), u = k.u();
    b.classList.add("jump");
    at(b, (x - f.x - f.width / 2) / u, (y - f.y) / u);
    void b.offsetWidth;
    b.classList.remove("jump");
  };
  // `zoom` is how near you come when you lean in, 0 where you don't.
  const dress = (b, it, twin, room, zoom) => {
    const looks = [it.icon, it.name, it.amount, it.days, it.soon, it.unsure, it.place, twin, room, zoom]
      .join();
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
    // Seen from afar a name of several words that won't fit is its last: "krossade tomater" are tomatoes.
    const words = it.name.split(" "),
      tight = words.length > 2 || Math.max(...words.map(T.wide)) * FAR * .8 > room,
      [near, g] = fitted(it.name, room, zoom ? 3.3 / zoom : 2.3, .8),
      [afar, f] = zoom ? fitted(tight ? words[words.length - 1] : it.name, room, FAR, .9) : [near, g];
    b.style.setProperty("--f", f.toFixed(2));
    b.style.setProperty("--g", g.toFixed(2));
    b.replaceChildren(
      food(it.icon),
      el(
        "b",
        {},
        el("span.near", {}, near),
        zoom > 0 && el("span.afar", {}, afar),
        it.amount && el("u", {}, it.amount),
      ),
      ...(it.soon
        ? [el("i" + (it.days > 1 ? ".mild" : ""), {}, tag(it.days))]
        : it.unsure
        ? [el("i.ask", {}, "slut?")]
        : []),
    );
  };

  /* ---- the camera: the whole room, or one place ---- */
  const zoom = (z) => Math.min(97 / z[2], (k.size().H - 60) / z[3]);
  const frame = () => {
    if (!on) return;
    const z = at1 && !k.size().wide && Z[at1];
    root.classList.add("reading-labels");
    root.classList.toggle("leaning", !!z);
    if (!z) {
      root.style.setProperty("--z", 1);
      look(0, -RY);
    } else {
      const s = zoom(z);
      root.style.setProperty("--z", s);
      look(z[0] + z[2] / 2, -RY + z[1] + z[3] / 2, s, 0, -12);
    }
    for (const p in zones) {
      const { hold, below } = holds[p];
      for (const n of [zones[p], hold, below]) n.classList.toggle("now", at1 === p);
      // From afar you see what's at the front, which goes off first.
      if (at1 !== p && !k.size().wide) hold.scrollTop = 0;
    }
    out.textContent = z ? "Se allt" : "Bordet";
    head.set();
  };
  const lean = (p) => {
    if (k.size().wide) p = null;
    first && firsts(false);
    unpick();
    at1 = p;
    frame();
    page.step();
  };

  /* ---- the line at the top: where you are, what to eat first, and what just happened ---- */
  const head = headline(() => {
    const past = soon().filter((i) => i.days < 0).length, n = soon().length - past;
    return [
      el("h2", {}, "Hemma"),
      n || past
        ? el(
          "button.sun",
          { "aria-pressed": first, onclick: () => firsts(!first) },
          n ? `${n} att äta först` : `${past} har gått ut`,
        )
        : el("p", {}, shelf().length ? "Inget håller på att bli gammalt." : "Det du handlar hamnar här."),
    ];
  });
  const { greet, tell } = head;
  const undo = () => page.push("undo", {});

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
    sheet([napkin(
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
    )]);
  };

  /* ---- one thing in the hand ---- */
  const unpick = () => {
    picked = null;
    things.forEach((b) => b.classList.remove("picked"));
    unsheet();
  };
  const pick = (id) => {
    const it = thing(id);
    if (!it || picked === id) return unpick();
    if (first) firsts(false);
    unpick();
    picked = id;
    spot = null;
    things.get(id).classList.add("picked");
    note(it);
  };
  // On a desk its note comes up beside it, and stays there while it's turned over.
  let spot = null;
  const lay = (kids, again) => {
    sheet(kids, again);
    const b = things.get(picked), n = kids[0];
    if (!b || !k.size().desk) return;
    if (!spot) {
      const u = k.u(), f = root.getBoundingClientRect(), t = b.getBoundingClientRect(), g = 3 * u;
      const from = n.offsetParent.getBoundingClientRect(), w = n.offsetWidth, h = n.offsetHeight;
      const x = t.right + g + w < f.right - g ? t.right + g : t.x - g - w,
        y = Math.min(f.bottom - g, Math.max(f.y + g + h, t.y + t.height / 2 + h / 2));
      spot = [(x - from.x) / u, (from.bottom - y) / u];
    }
    n.style.left = `calc(var(--u)*${spot[0].toFixed(1)})`;
    n.style.right = "auto";
    n.style.bottom = `calc(var(--u)*${spot[1].toFixed(1)})`;
  };
  const note = (it, again) => {
    const { id } = it, inside = k.inPan.some((q) => q.id === id);
    lay([grid(
      "six",
      T.cap(it.name),
      [
        [it.amount, IN[it.place]].filter(Boolean).join(" ") + ".",
        lasts(it.days),
        it.unsure && "Jag är inte säker på att det finns kvar.",
      ].filter(Boolean).map(T.cap).join(" "),
      slot(it.unsure ? "" : ".main", "I pannan", () => {
        unpick();
        fling(it);
      }, !inside),
      slot("", "Köp ny", () => (unpick(), buy(it))),
      slot("", "Slut", act("gone", it)),
      slot("", "Flytta", () => moves(it)),
      slot("", "Ändra", () => change(it)),
      slot(it.unsure ? ".main" : "", "Finns kvar", act("still_there", it), it.unsure),
      shut(unpick),
    )], again);
  };
  // The same as carrying it, for a thumb that would rather tap.
  const moves = (it) =>
    lay([grid(
      "four",
      T.cap(it.name),
      `Vart ska det? ${
        it.place === "freezer" ? "Upptinat håller det i två dagar." : "I frysen håller det i tre månader."
      }`,
      ...Object.keys(PLACES).map((p) =>
        slot(p === "freezer" ? ".main" : "", PLACES[p], () => (unpick(), carryTo(it, p)), p !== it.place)
      ),
      back(() => note(it, true)),
    )], true);
  // How much there is of it, and its date.
  const change = async (it) => {
    const says = await page.push("kept", { id: it.id });
    if (picked !== it.id) return;
    const set = (event, more) => async () => paint(await page.push(event, { id: it.id, ...more() }));
    const paint = (now) => {
      if (now.amount === undefined) return unpick();
      const date = el("input", { type: "date", value: now.date || "", "aria-label": "Bäst före" });
      date.onchange = set("best_before", () => ({ date: date.value }));
      lay([el(
        "div.napkin",
        {},
        el("h3", {}, T.cap(it.name)),
        stepper(
          "Mängd",
          now.amount || "–",
          now.less && set("left", () => ({ by: -1 })),
          set("left", () => ({ by: 1 })),
        ),
        el("label.when.date", {}, el("span", {}, "Bäst före"), date),
        el("div.btns", {}, back(() => note(thing(it.id) || it, true))),
      )], true);
    };
    paint(says);
  };
  const act = (event, it) => async () => {
    unpick();
    if (event === "gone") {
      things.get(it.id)?.classList.add("gone");
      tell(`${T.cap(it.name)} är slut.`, { undo });
    } else tell(`${T.cap(it.name)} finns kvar.`, { undo: null });
    await page.push(event, { id: it.id });
  };
  const buy = async (it) => {
    const names = [it.name];
    if (k.scene().bag.some((i) => k.low(i.name) === k.low(it.name))) {
      return tell(`${T.cap(it.name)} står redan på listan.`);
    }
    kick(bag, "bump");
    tell(`${T.cap(it.name)} står på listan.`, { undo: () => page.push("off_list", { names }) });
    await page.push("add_items", { names });
  };
  // `spot` is where on the screen it was let go.
  const carryTo = async (it, place, spot) => {
    if (place === it.place) return;
    // In a cabinet with more than you see at once it goes in where you put it. If something's there, that and the
    // rest move along.
    const seat = seats[place];
    if (seat.long) {
      const f = holds[place].racks.getBoundingClientRect(), u = k.u();
      const across = Math.floor((spot[0] - f.x) / f.width * seat.c),
        down = Math.floor((spot[1] - f.y) / u / seat.row);
      const i = Math.max(0, down) * seat.c + Math.min(seat.c - 1, Math.max(0, across));
      seat.ids = seat.ids.map((id) => id === it.id ? null : id);
      seat.ids.splice(i, thing(seat.ids[i])?.place === place ? 0 : 1, it.id);
    }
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
      { undo },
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
      const x0 = e.clientX, y0 = e.clientY, rolls = getComputedStyle(b).touchAction === "pan-y";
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
        return p === "freezer"
          ? "Frys in, håller i 3 månader"
          : it.place === "freezer"
          ? "Tina, håller i 2 dagar"
          : TO[p];
      };
      const move = (ev) => {
        const x = ev.clientX, y = ev.clientY, it = thing(id);
        if (!it) return;
        if (!ghost) {
          if (Math.hypot(x - x0, y - y0) <= 7) return;
          // Where there's more further down, a finger going up or down is on its way there.
          if (ev.pointerType === "touch" && rolls && Math.abs(y - y0) > Math.abs(x - x0)) return;
          unpick();
          if (first) firsts(false);
          const r = b.getBoundingClientRect(), f = hud.getBoundingClientRect();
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
        // What it says stays on the screen, also at its edge.
        const f = hud.getBoundingClientRect(), half = word.offsetWidth / 2 + 6;
        word.style.marginLeft = `${Math.min(f.right - half, Math.max(f.x + half, x)) - x}px`;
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
        else if (to === bag) buy(it);
        else if (place) carryTo(it, place, [ev.clientX, ev.clientY]);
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
    const x1 = b.style.getPropertyValue("--x"), y1 = b.style.getPropertyValue("--y");
    put(b, x, y);
    at(b, x1, y1);
  };

  return {
    open() {
      on = true;
      at1 = null;
      seats = {};
      arrange();
      fry();
      hud.append(head.node, strip);
      greet();
      // The doors swing open once you're there.
      setTimeout(() => on && room.classList.add("open"), T.still.matches ? 0 : 240);
    },
    firsts: () => firsts(true),
    shut() {
      if (!on) return;
      on = first = false;
      at1 = null;
      unpick();
      root.classList.remove("first", "leaning", "reading-labels");
      room.classList.remove("open");
      head.stop();
      strip.remove();
    },
    // Leaned in on one place: back to seeing them all.
    up() {
      if (!at1) return false;
      lean(null);
      return true;
    },
    // Leaned in on one place.
    get close() {
      return on && !!at1;
    },
    node: room,
    set() {
      if (on) arrange();
      else at(room, 0, -k.size().H - 6);
      if (on && picked && !thing(picked)) unpick();
    },
    fry: () => on && fry(),
    tell: (text) => tell(text, { undo: null }),
    full: () => kick(cook, "no"),
    get on() {
      return on;
    },
  };
};
