// The keyboard goes along: into what opens over a page, and back to where it was when that shuts.
let from = null;
const remember = (e) => {
  const at = e.target.closest?.("a, button, input, textarea, [tabindex]");
  if (at) from = at;
};
document.addEventListener("focusin", remember, true);
document.addEventListener("click", remember, true); // Safari doesn't focus a button that's pressed

const REACHED = "a[href], button, input, textarea, select, summary, [tabindex='0']";
const within = (el) =>
  [...el.querySelectorAll(REACHED)].filter((n) =>
    !n.disabled && !n.closest("[inert]") && n.getClientRects().length > 0
  );

// `el`, which has a tabindex, has just opened. Gives what to call when it's gone.
export function enter(el) {
  const back = el.contains(from) ? null : from;
  if (!el.contains(document.activeElement)) el.focus({ preventScroll: true });
  return () =>
    requestAnimationFrame(() => {
      const lost = !document.activeElement || document.activeElement === document.body;
      if (lost && back?.isConnected) back.focus({ preventScroll: true });
    });
}

// Tab stays inside what lies on top.
export function keepIn(el) {
  el.addEventListener("keydown", (e) => {
    if (e.key !== "Tab") return;
    const all = within(el), at = document.activeElement;
    const end = e.shiftKey ? all[0] : all.at(-1);
    if (!all.length || (at !== end && !(e.shiftKey && at === el))) return;
    e.preventDefault();
    (e.shiftKey ? all.at(-1) : all[0]).focus();
  });
}

// Tabs are one row: the arrows go along it.
document.addEventListener("keydown", (e) => {
  const step = { ArrowRight: 1, ArrowLeft: -1 }[e.key];
  const tab = step && e.target.closest?.("[role=tab]");
  if (!tab) return;
  const row = [...tab.closest("[role=tablist]").querySelectorAll("[role=tab]")];
  e.preventDefault();
  row[(row.indexOf(tab) + step + row.length) % row.length].focus();
});
