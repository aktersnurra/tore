/* Every page is a place in one kitchen, so going to one is a walk there: the page slides the way the place lies, and its
   thing comes along, from the counter or the drawer to where it stands at the head of the page (`ToreWeb.Things`), and
   back when you leave. The places lie round the table as they do in the kitchen itself (./kitchen/table.js): the shop to
   the left, what's at home above. It's drawn with view transitions, styled in ../css/walk.css. */
const PLACES = {
  table: [0, 0],
  home: [0, -1],
  shop: [-1, 0],
  deals: [-2, 0],
  budget: [-1, 1],
  plan: [0, 1],
  settings: [1, 1],
  recipes: [1, 0],
}

const placeOf = ({pathname: path, searchParams}) =>
  path === "/today" || path.endsWith("/cook") ? searchParams.get("at") || "table"
  : path === "/pantry" ? "home"
  : path === "/prep" ? "plan"
  : path.split("/")[1]

const root = document.documentElement
let here = placeOf(new URL(location.href)), next = here

window.addEventListener("phx:page-loading-start", e => {
  if (e.detail.to) next = placeOf(new URL(e.detail.to, location.href))
})
// Inside the kitchen you walk without a page changing (./kitchen_hook.js).
window.addEventListener("tore:here", () => { here = next = placeOf(new URL(location.href)) })

// Sets off for the page about to be shown. Answers what to do when it's there.
export const setOff = () => {
  const was = here, from = PLACES[was], to = PLACES[next]
  here = next
  if (!from || !to || from === to) return () => {}
  root.dataset.walk = next
  // One way at a time: on a slant there'd be nothing in the corners.
  const across = Math.sign(to[0] - from[0])
  root.style.setProperty("--walk-x", across)
  root.style.setProperty("--walk-y", across ? 0 : Math.sign(to[1] - from[1]))
  carry([was, next])
  return () => delete root.dataset.walk
}

// Only what's taken along, or put back, moves on its own. The rest stay where they stand.
const carry = things =>
  document.querySelectorAll("#tab-bar .thing, .kitchen-drawer .thing").forEach(thing =>
    thing.classList.toggle("carried", things.includes(thing.dataset.thing)))

// The drawer stays open while the page is fetched, so the thing is taken out of it, and shuts on the way. `js` is
// LiveView's: what it once set it sets again on every patch, unless it's the one to take it away.
export const shutDrawer = js => {
  const drawer = document.getElementById("drawer")
  if (!drawer?.hasAttribute("data-open")) return
  js.removeAttribute(drawer, "data-open")
  js.setAttribute(document.getElementById("open-drawer"), "aria-expanded", "false")
}

// A thing does its move again when it's tapped.
document.addEventListener("click", e => {
  const thing = e.target.closest(".place-thing")
  if (!thing) return
  for (const move of thing.getAnimations({subtree: true})) {
    move.currentTime = move.effect.getTiming().delay
    move.play()
  }
})
