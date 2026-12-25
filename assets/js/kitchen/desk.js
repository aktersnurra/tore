import { T } from "./core";
import { writer, wrote } from "./line";
import { fitted } from "./pantry";

/* Beside the table on a desk's screen, where there's room: the list on its pad, to write on, and the recipe book lying
   open, so a dish is dragged from it straight to its day (or tapped, and then the day). On a phone the bag and the
   closed book stand for the same. `k` is what the table lends. */
const { el } = T;
const ROW = 4.2, HEAD = 8.6, FOOT = 10.6; // of the pad: a line, its heading, and the line to write on

export const beside = (k) => {
  const { cam, at, page } = k;

  /* ---- the list ---- */
  const lines = el("button.lines", { onclick: () => k.shop() }),
    left = el("i"),
    write = writer(page, async (line) => {
      const r = await page.push("add_line", { line });
      if (!r.ok) return;
      r.new
        ? k.say(wrote(r), "Ångra", async () => {
          await page.push("off_list", { names: [r.name] });
          k.say(`${T.cap(r.name)} är av listan.`, null, null, { ms: 2600 });
        })
        : k.say(wrote(r), null, null, { ms: 6000 });
    }, "Skriv till"),
    pad = el(
      "div.list",
      {},
      el("button.top", { onclick: () => k.shop() }, el("b", {}, "Inköp"), left),
      lines,
      write.node,
    );

  const list = (h) => {
    const all = k.scene().bag, fits = Math.floor((h - HEAD - FOOT) / ROW);
    const some = all.length > fits ? all.slice(0, fits - 1) : all;
    left.textContent = all.length || "";
    left.hidden = !all.length;
    lines.setAttribute(
      "aria-label",
      all.length ? `Att köpa: ${k.list(all.map((i) => i.name))}` : "Tom lista",
    );
    lines.replaceChildren(
      ...some.map((i) => el("span", {}, el("b", {}, T.cap(i.name)), i.amount && el("i", {}, i.amount))),
      ...(some.length < all.length
        ? [el("span.more", {}, `och ${all.length - some.length} till`)]
        : all.length
        ? []
        : [el("span.more", {}, "Inget att köpa.")]),
    );
  };

  /* ---- the book ---- */
  const pages = el("div.pages"),
    back = el("button.turn.back", { "aria-label": "Bläddra tillbaka", onclick: () => turn(-1) }, "‹"),
    on = el("button.turn.on", { "aria-label": "Bläddra fram", onclick: () => turn(1) }, "›"),
    book = el(
      "div.spread",
      {},
      el("button.top", { onclick: () => k.book() }, el("b", {}, "Recept"), el("i", {}, "Sök")),
      pages,
      back,
      on,
    );
  let rack = null, page0 = 0, across = 2, cell = 14, shown = "";
  const DOWN = 2;
  // The dinners, the starred ones first (as the page sends them), and last those on the table already.
  const dinners = () => {
    const all = (rack || []).filter((d) => ["meal", "assembly"].includes(d.type)),
      out = new Set(k.days().map((d) => d.dish));
    return [...all.filter((d) => !out.has(d.id)), ...all.filter((d) => out.has(d.id))];
  };
  const turn = (by) => {
    page0 += by;
    open(by);
  };
  const open = (by = 0) => {
    const all = dinners(), per = across * DOWN, last = Math.max(0, Math.ceil(all.length / per) - 1);
    page0 = Math.min(last, Math.max(0, page0));
    back.disabled = page0 === 0;
    on.disabled = page0 === last;
    const some = all.slice(page0 * per, page0 * per + per),
      looks = `${across} ${cell} ${some.map((d) => d.id)}`;
    if (looks === shown) return;
    shown = looks;
    pages.replaceChildren(...some.map((d, i) => {
      const [name, small] = fitted(d.name, cell, 2.8, .8);
      const b = el(
        "button.pick",
        { style: { "--i": by ? i % across : 0 }, "aria-label": `${d.name}, lägg på en dag` },
        el("span.with", {}, k.face(d), d.star && el("u", { "aria-label": "favorit" }, "★")),
        el("b", { style: { "font-size": `calc(var(--u)*${(2.8 * small).toFixed(2)})` } }, name),
      );
      k.carry(b, {
        ...k.toDay,
        drop: (n) => k.take(d.id, (id) => k.serve(n.dataset.day, id)),
        tap: () => k.take(d.id, k.hold),
      });
      return b;
    }));
    if (by) k.kick(pages, "turned");
  };
  const fetch = async () => {
    if (rack) return;
    rack = [];
    const { dishes, cuts } = await page.push("rack", {});
    T.learnFoods(cuts);
    rack = dishes || [];
    open();
  };

  return {
    // Where they lie, on a desk (`P.pad` and `P.spread`: x, y, how wide and how high); away otherwise.
    set(P) {
      if (!P.pad) return pad.remove(), book.remove();
      for (const [n, [x, y, w, h]] of [[pad, P.pad], [book, P.spread]]) {
        at(n, x, y);
        n.style.setProperty("--w", w);
        n.style.setProperty("--h", h);
        n.isConnected || cam.append(n);
      }
      across = P.spread[2] >= 48 ? 3 : 2;
      cell = (P.spread[2] - 6) / across - 1.6; // the room for a name
      pages.style.setProperty("--n", across);
      list(P.pad[3]);
      fetch();
      open();
    },
    learned: (all) => rack = all,
  };
};
