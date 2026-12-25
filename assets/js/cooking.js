/* A dinner on the stove is kept on this phone (`T.stove`, kitchen/core.js), and the kitchen's way back to it shows it:
   the table on the shelf has a steaming pan on it (`ToreWeb.Things`) until the dinner is done. */
const KEY = "tore:cooking", HOURS = 6 * 3600e3

export const showCooking = () => {
  let on = null
  try {
    on = JSON.parse(localStorage.getItem(KEY))
  } catch {}
  document.documentElement.toggleAttribute("data-cooking", !!on && Date.now() - on.saved < HOURS)
}
window.addEventListener("storage", e => e.key === KEY && showCooking())
window.addEventListener("tore:cooking", showCooking)
showCooking()
