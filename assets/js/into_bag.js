/* What's put on the list from a page flies into the shopping bag: the nearest one in sight, or on a phone the drawer
   that has it. `data-flies` is on the button, and its food is what flies. */
const BAGS = ".foot-bag, [data-role=stands-shop], #open-drawer"

const inSight = el => {
  const r = el.getBoundingClientRect()
  return r.width > 0 && r.top >= 0 && r.bottom <= innerHeight + r.height / 2
}

addEventListener("click", e => {
  const food = e.target.closest?.("[data-flies]")?.querySelector("img")
  const bag = [...document.querySelectorAll(BAGS)].find(inSight)
  if (!food || !bag || matchMedia("(prefers-reduced-motion: reduce)").matches) return
  // Ducked behind the counter (rooms.css), it comes up to take it: aim for where it will stand.
  const ducked = document.querySelector(".kitchen-bar[data-ducks]")
  if (ducked) {
    ducked.removeAttribute("data-ducks")
    bag.style.transition = "none"
  }
  const a = food.getBoundingClientRect(), b = (bag.querySelector(".thing") || bag).getBoundingClientRect()
  if (ducked) {
    bag.style.transition = ""
    bag.animate([{translate: "0 72%"}, {translate: "0 0"}], {duration: 400, easing: "cubic-bezier(.3,1.5,.5,1)"})
  }
  const x = b.left + b.width / 2 - a.left - a.width / 2, y = b.top + b.height * .35 - a.top - a.height / 2
  const up = Math.min(y, 0) - 60, time = 420 + Math.hypot(x, y) * .22
  const flying = food.cloneNode()
  flying.className = "in-flight"
  Object.assign(flying.style, {left: a.left + "px", top: a.top + "px", width: a.width + "px", height: a.height + "px"})
  document.body.append(flying)
  const spin = x < 0 ? -40 : 40
  flying.animate([
    {transform: "none", easing: "cubic-bezier(.2,.7,.5,1)"},
    {transform: `translate(${x * .45}px,${up}px) rotate(${spin / 2}deg) scale(1.05)`, offset: .45, easing: "cubic-bezier(.5,0,.8,.4)"},
    {transform: `translate(${x}px,${y}px) rotate(${spin}deg) scale(.3)`},
  ], {duration: time, fill: "forwards"}).finished.then(() => {
    flying.remove()
    const lands = bag.querySelector(".thing") || bag
    lands.animate(
      [{scale: "1"}, {scale: "1.16 .86"}, {scale: ".95 1.08"}, {scale: "1"}],
      {duration: 380, easing: "ease-out"},
    )
  }).catch(() => flying.remove())
}, true)
