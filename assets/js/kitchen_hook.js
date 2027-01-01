import {asker} from "./ask"
import {shutDrawer} from "./walk"

// What the kitchen asks without changing anything.
const READS = ["choices", "dismiss_pi_reply", "kept", "label", "pan", "rack", "suggest", "take", "till"]

// The kitchen (`ToreWeb.KitchenLive`): fetches the scene's script the first time it's needed, and hands it the page.
let script = null
export const load = () =>
  (script ||= new Promise((done, failed) => {
    const s = document.createElement("script")
    s.src = document.querySelector("meta[name=kitchen]").content
    s.onload = () => done(window.ToreKitchen)
    s.onerror = () => {
      script = null
      failed(new Error("the kitchen didn't load"))
    }
    document.head.append(s)
  }))

/* The shop and the shelves are rooms with an address each (`/today?at=shop`), so a reload stays where you are and the
   browser's back takes you to the table. What you lean in over, a plate, the stove or a thing on a shelf, back puts away
   first: that has a step of its own in the history, on top of `base`, the room the page stands on without it. The kitchen
   moves at once and says where it is; the address follows, with no round to the server. */
// The kitchen's word on the browser's back. This listens from before LiveView does, so LiveView hears of it after.
let back = null
window.addEventListener("popstate", () => back?.())
const roomNow = () => new URLSearchParams(location.search).get("at")
const hrefOf = room => (room ? `/today?at=${room}` : "/today")
// LiveView goes by the last address it knew of: one it hasn't heard of is a page to fetch when you come back to it.
const walked = hook => hook.liveSocket.registerNewLocation(location)
const address = hook => {
  if (location.pathname !== "/today") return
  const room = hook.room || null, on = hook.table?.over || room !== null && room !== hook.base
  if (on && !hook.stepped) {
    history.pushState(history.state, "", hrefOf(room))
    hook.stepped = true
  } else if (!on && hook.stepped) {
    hook.stepped = false
    hook.stepping = true
    return history.back()
  } else if (room !== roomNow()) {
    history.replaceState(history.state, "", hrefOf(room))
    if (!hook.stepped) hook.base = room
  } else return
  walked(hook)
  window.dispatchEvent(new Event("tore:here"))
}

export default {
  disconnected() { this.asker.down() },
  reconnected() {
    // What was done but never got there is put back as the page has it, and said.
    if (!this.asker.up()) return
    this.table?.update()
    this.table?.lost()
  },
  mounted() {
    this.asker = asker(this, READS)
    const page = {
      read: name => JSON.parse(this.el.dataset[name] || "null"),
      push: this.asker.ask,
      go: href => this.js().navigate(href),
      // A receipt's photo: the page holds the file field, and only a tap may open it.
      photo: chosen => {
        const file = document.querySelector("#receipt-photo-form input[type=file]")
        file.oninput = chosen
        file.click()
      },
      // Leaned in over something, or at the stove: the bar at the foot of the screen makes room.
      busy: on => {
        document.documentElement.toggleAttribute("data-kitchen-busy", on)
        page.step()
      },
      // Something was put on top, or taken away again.
      step: () => queueMicrotask(() => address(this)),
      // How Tore, at the counter, takes it (`ToreWeb.TabBarLive`).
      mood: mood => window.dispatchEvent(new CustomEvent("tore:mood", {detail: mood})),
      // Up with the line to Tore, to write on; `left` when it's been left.
      line: left => {
        const line = document.querySelector("#tell textarea")
        line.addEventListener("blur", left, {once: true})
        line.focus({preventScroll: true})
      },
      // What was said to him while he's out goes back on the line.
      unsaid: text => window.dispatchEvent(new CustomEvent("tore:unsaid", {detail: text})),
      // Which room you're in. From one to another passes the table, so it's the last word that counts.
      at: room => {
        this.room = room
        queueMicrotask(() => address(this))
      },
    }
    this.base = roomNow()
    this.back = () => {
      if (location.pathname !== "/today" || !this.table) return
      walked(this)
      if (this.stepping) {
        // The kitchen's own step back: it's already where it should be.
        this.stepping = false
        this.base = this.room || null
        if (roomNow() !== this.base) history.replaceState(history.state, "", hrefOf(this.base))
      } else if (this.table?.over || this.room && this.stepped) {
        // What lies on top goes first; when there's more under it, that has its step again.
        this.stepped = false
        this.table.up()
        address(this)
      } else {
        this.base = roomNow()
        this.stepped = false
        this.table?.room(this.base)
      }
      window.dispatchEvent(new Event("tore:here"))
    }
    // The counter's things for the kitchen's own rooms: a walk, not a new page.
    this.steer = e => {
      const link = e.target.closest("a[data-at]")
      if (!link || e.metaKey || e.ctrlKey || e.shiftKey || location.pathname !== "/today") return
      if (!this.table?.room(link.dataset.at || null)) return
      e.preventDefault()
      e.stopPropagation()
      shutDrawer(this.js())
    }
    back = this.back
    document.addEventListener("click", this.steer, true)
    this.tell = e => this.table?.tell(e.detail.text)
    this.home = () => this.table?.home()
    window.addEventListener("tore:tell", this.tell)
    window.addEventListener("tore:home", this.home)
    load().then(kitchen => {
      if (!this.gone) this.table = kitchen.mount(this.el, page)
    })
  },
  updated() { this.table?.update() },
  destroyed() {
    this.gone = true
    if (back === this.back) back = null
    document.removeEventListener("click", this.steer, true)
    window.removeEventListener("tore:tell", this.tell)
    window.removeEventListener("tore:home", this.home)
    this.table?.destroy()
  },
}
