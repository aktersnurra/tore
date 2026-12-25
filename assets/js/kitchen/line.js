import { T } from "./core";
import { fitted } from "./pantry";

/* A line to write something to buy on, in the shop and on the list beside the table. While you write it says what it
   could be, from what the household has had before; no model is asked. */
const { el, food } = T;

export const writer = (page, add, placeholder = "Något mer?") => {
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
          { type: "button", onclick: () => (send(f.line), line.focus()) },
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
  const clear = () => {
    line.value = "";
    hint([]);
  };
  const send = (text) => (clear(), add(text));
  const line = el("input", {
    placeholder,
    "aria-label": "Skriv till något på listan",
    autocomplete: "off",
    enterkeyhint: "done",
    oninput: suggest,
  });
  const node = el(
    "form.line",
    {
      onsubmit: (e) => {
        e.preventDefault();
        const v = line.value.trim();
        v ? send(v) : line.focus();
      },
    },
    hints,
    line,
    el("button.sun", { type: "submit", "aria-label": "Lägg till" }, "+"),
  );
  return { node, clear };
};

// What was said about something just written: "Ost på listan. Du har 400 g hemma."
export const wrote = (r) => {
  const home = r.home === null ? "" : ` ${athome(r.home)}`;
  return `${T.cap(r.name)} ${r.new ? "på listan" : "står redan på listan"}.${home}`;
};
export const athome = (much) => `Du har ${much || "det"} hemma.`;
