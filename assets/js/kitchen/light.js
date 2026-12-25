import { T } from "./core";

/* The light in the kitchen is the light outside: the sun comes in through the window and its patch moves over the table
   with the hours, low and golden at the ends of the day. When it has set, the lamp over the table is on. */
const { el } = T;
const RAD = Math.PI / 180;
const LATITUDE = 59; // Stockholm's: near enough for the whole country

// How high the sun stands, and how far from noon it is, in degrees.
export const sun = (now = new Date()) => {
  const jan = new Date(now.getFullYear(), 0, 1), day = (now - jan) / 864e5;
  const summertime = (jan.getTimezoneOffset() - now.getTimezoneOffset()) / 60;
  const turn = (now.getHours() + now.getMinutes() / 60 - 12 - summertime) * 15;
  const tilt = -23.44 * Math.cos(2 * Math.PI * (day + 10) / 365) * RAD;
  const high = Math.asin(
    Math.sin(LATITUDE * RAD) * Math.sin(tilt) +
      Math.cos(LATITUDE * RAD) * Math.cos(tilt) * Math.cos(turn * RAD),
  ) / RAD;
  return { high, turn };
};

const PANES =
  '<svg viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true"><path d="M0 0h47v47H0zM53 0h47v47H53zM0 53h47v47H0zM53 53h47v47H53z" fill="currentColor"/></svg>';
const between = (a, b, x) => Math.min(1, Math.max(0, (x - a) / (b - a)));

// `cam` is what the camera moves, `root` the screen: the patch lies on the table, the dusk is all over.
export const light = (root, cam) => {
  const patch = el("div.sunlight"), dusk = el("div.dusk");
  patch.innerHTML = PANES;
  cam.append(patch);
  root.append(dusk);
  const set = () => {
    const { high, turn } = sun(), low = 1 - between(4, 26, high);
    patch.style.setProperty("--lit", between(-1, 5, high) * (.95 - .2 * low));
    patch.style.setProperty("--low", low);
    patch.style.setProperty("--slant", `${turn * -.42}deg`);
    patch.style.setProperty("--x", turn * -.24);
    dusk.style.opacity = 1 - between(-7, 3, high);
  };
  set();
  return set;
};
