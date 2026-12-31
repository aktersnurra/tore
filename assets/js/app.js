// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import {hooks as colocatedHooks} from "phoenix-colocated/tore"
import {keepAlive} from "./alive"
import LongPress from "./long_press"
import Composer from "./composer"
import Kitchen from "./kitchen_hook"
import "./dish_sketch"
import "./cooking"
import "./into_bag"
import Scanner from "./scanner"
import {enter} from "./focus"
import Sheet from "./sheet"
import Signs from "./signs"
import Swipe from "./swipe"
import {evening} from "./sun"
import {setOff, shutDrawer} from "./walk"

import topbar from "../vendor/topbar"

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
// A confirmation says its piece and leaves (an undo line waits longer: data-ms); an error stays
// until it's dismissed.
// A line that lets go by itself. A new line has its own time, and none passes while a sheet lies over it.
const AutoDismiss = {
  mounted() { this.start() },
  updated() { if (this.el.textContent !== this.said) this.start() },
  destroyed() { clearTimeout(this.timer) },
  start() {
    const ms = Number(this.el.dataset.ms) || 3500
    const go = () => {
      if (this.el.id === "undo-bar" && document.querySelector("[aria-modal=true]")) this.timer = setTimeout(go, ms)
      else this.el.click()
    }
    clearTimeout(this.timer)
    this.said = this.el.textContent
    this.timer = setTimeout(go, ms)
  },
}

// A page change (navigate or patch), or a `tore:transition` event, patches the page inside a view
// transition: a walk to another place (./walk.js) or a short cross-fade within one, where a dish's
// photograph travels to where it lands (its `view-transition-name` is the same on both sides). Other
// patches apply as they come.
let transitionNext = false
let waiting = null
const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)")
window.addEventListener("phx:page-loading-start", e => {
  if (e.detail.kind === "redirect" || e.detail.kind === "patch") transitionNext = true
})
window.addEventListener("tore:transition", () => { transitionNext = true })
// Only the dish you tap travels; naming every photo would lift them all above the page.
document.addEventListener("click", e => {
  const card = e.target.closest("[data-dish]")
  card?.querySelector("img")?.style.setProperty("view-transition-name", `dish-${card.dataset.dish}`)
}, true)

// A page laid over another one.
const Over = {
  mounted() { this.leave = enter(this.el) },
  destroyed() { this.leave() },
}

const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: {Composer, Kitchen, LongPress, AutoDismiss, Over, Scanner, Sheet, Signs, Swipe, ...colocatedHooks},
  dom: {
    // A transition applies its patch a frame or more later, so patches that arrive meanwhile wait
    // behind it: applied ahead of it they'd be undone by it (the chat's history, read just after
    // the tray opens, vanished that way).
    onDocumentPatch(start) {
      if (waiting) return waiting.push(start)
      if (!transitionNext) return start()
      transitionNext = false
      const arrived = setOff()
      if (!document.startViewTransition || reducedMotion.matches) {
        start()
        shutDrawer(liveSocket.js())
        return arrived()
      }
      waiting = []
      document.startViewTransition(() => {
        const queued = [start, ...waiting]
        waiting = null
        queued.forEach(patch => patch())
        shutDrawer(liveSocket.js())
      }).finished.finally(arrived)
    },
  },
})

// Show progress bar on live navigation and form submits
topbar.config({barColors: {0: "#75726D"}, shadowColor: "rgba(0, 0, 0, 0)", barThickness: 2})
window.addEventListener("phx:page-loading-start", _info => topbar.show(300))
window.addEventListener("phx:page-loading-stop", _info => topbar.hide())

// Tore blinks now and then, wherever he stands. A blink at a time, by the clock: the browser draws the whole
// page again for every frame an endless animation of a drawing's part runs, moving or not.
setInterval(() => {
  if (document.hidden || reducedMotion.matches) return
  for (const eyes of document.querySelectorAll(".tore-self .t-eyes"))
    eyes.animate({scale: ["1", "1 .08", "1"]}, {duration: 260})
}, 5300)

// Something opened below the edge of the screen comes up into sight.
window.addEventListener("tore:see", ({target}) => {
  const still = matchMedia("(prefers-reduced-motion: reduce)").matches
  requestAnimationFrame(() => target.scrollIntoView({block: "nearest", behavior: still ? "auto" : "smooth"}))
})
window.addEventListener("phx:reset_form", ({detail: {id}}) => {
  document.getElementById(id)?.reset()
})

// connect if there are any LiveViews on the page
// Tore is an app, not a page: no pinch zoom, which iOS Safari allows despite user-scalable=no.
document.addEventListener("gesturestart", e => e.preventDefault())

liveSocket.connect()
keepAlive(liveSocket.getSocket())

// The evening comes over the pages (rooms.css) as it does over the table.
const dusk = () => document.documentElement.style.setProperty("--evening", evening())
dusk()
setInterval(dusk, 6e4)

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener("phx:live_reload:attached", ({detail: reloader}) => {
    // Enable server log streaming to client.
    // Disable with reloader.disableServerLogs()
    reloader.enableServerLogs()

    // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
    //
    //   * click with "c" key pressed to open at caller location
    //   * click with "d" key pressed to open at function component definition location
    let keyDown
    window.addEventListener("keydown", e => keyDown = e.key)
    window.addEventListener("keyup", _e => keyDown = null)
    window.addEventListener("click", e => {
      if(keyDown === "c"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtCaller(e.target)
      } else if(keyDown === "d"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtDef(e.target)
      }
    }, true)

    window.liveReloader = reloader
  })
}

