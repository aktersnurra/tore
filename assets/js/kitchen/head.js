import { T } from "./core";

const { el } = T;

/* The line at the top of a room: where you are, and for a while what just happened. Ångra has a place of its own at
   the end of it, where nothing else comes, and stays until the next thing is done. `greeting` answers what stands
   there when nothing just happened. */
export const headline = (greeting) => {
  const words = el("div.words", { "aria-live": "polite" }),
    undo = el("button.sun.undo", { disabled: "" }, "Ångra"),
    node = el("div.roomhead", {}, words, undo);
  let quiet = null, back = null; // while something is being said, and what takes the last thing back
  const greet = () => {
    clearTimeout(quiet);
    quiet = null;
    words.replaceChildren(...greeting().filter(Boolean));
  };
  // `undo` is how to take back what's told of, null when it can't be, and left out when nothing was done.
  const tell = (text, { undo: how, act, fn, busy, shut, no } = {}) => {
    clearTimeout(quiet);
    if (how !== undefined) undo.disabled = !(back = how);
    words.replaceChildren(
      ...[
        el("p.said" + (busy ? ".busy" : ""), {}, text),
        act && el("button.sun", { onclick: fn }, act),
        shut &&
        (no ? el("button", { onclick: shut }, no) : !act && el("button.sun", { onclick: shut }, "Okej")),
      ].filter(Boolean),
    );
    // What Tore says stays until it's read, or until there's more.
    quiet = busy || shut ? -1 : setTimeout(greet, 6000);
  };
  undo.onclick = async () => {
    const how = back;
    back = null;
    undo.disabled = true;
    tell("Som det var.");
    const r = how && await how();
    if (r?.ok === false) tell("Det går inte att ångra längre.");
  };
  return {
    node,
    greet,
    tell,
    // Set again, unless something is being said.
    set: () => quiet || greet(),
    stop() {
      clearTimeout(quiet);
      quiet = back = null;
      undo.disabled = true;
      node.remove();
    },
  };
};
