import { evening, sun } from "../sun";
import { T } from "./core";

/* The light in the kitchen is the light outside: the sun comes in through the window and its patch moves over the table
   with the hours, low and golden at the ends of the day. When it has set, the lamp over the table is on. */
const { el } = T;
const PANES =
  '<svg viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true"><path d="M0 0h47v47H0zM53 0h47v47H53zM0 53h47v47H0zM53 53h47v47H53z" fill="currentColor"/></svg>';
const between = (a, b, x) => Math.min(1, Math.max(0, (x - a) / (b - a)));

// The patch lies on the cloth, the dusk is all over the screen.
export const light = (root, cloth) => {
  const patch = el("div.sunlight"), dusk = el("div.dusk");
  patch.innerHTML = PANES;
  cloth.append(patch);
  root.append(dusk);
  const set = () => {
    const { high, turn } = sun(), low = 1 - between(4, 26, high);
    patch.style.setProperty("--lit", between(-1, 5, high) * (.95 - .2 * low));
    patch.style.setProperty("--low", low);
    patch.style.setProperty("--slant", `${turn * -.42}deg`);
    patch.style.setProperty("--x", turn * -.24);
    document.documentElement.style.setProperty("--evening", evening(high));
  };
  set();
  return set;
};
