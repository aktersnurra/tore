import {shutDrawer} from "./walk"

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
   browser's back takes you to the table. The kitchen moves at once and says where it is; the address follows, with no
   round to the server. */
const roomNow = () => new URLSearchParams(location.search).get("at")
const address = hook => {
  const room = hook.room || null, was = roomNow()
  if (location.pathname !== "/today" || room === was) return
  if (room && !was) {
    history.pushState(history.state, "", `/today?at=${room}`)
    hook.stepped = true
  } else if (!room && hook.stepped) {
    hook.stepped = false
    return history.back()
  } else history.replaceState(history.state, "", room ? `/today?at=${room}` : "/today")
  window.dispatchEvent(new Event("tore:here"))
}

export default {
  mounted() {
    const page = {
      read: name => JSON.parse(this.el.dataset[name] || "null"),
      push: (event, payload) => new Promise(done => this.pushEvent(event, payload, reply => done(reply || {}))),
      go: href => this.js().navigate(href),
      // A receipt's photo: the page holds the file field, and only a tap may open it.
      photo: chosen => {
        const file = document.querySelector("#receipt-photo-form input[type=file]")
        file.oninput = chosen
        file.click()
      },
      // Leaned in over something, or at the stove: the bar at the foot of the screen makes room.
      busy: on => document.documentElement.toggleAttribute("data-kitchen-busy", on),
      // How Tore, at the counter, takes it (`ToreWeb.TabBarLive`).
      mood: mood => window.dispatchEvent(new CustomEvent("tore:mood", {detail: mood})),
      // Which room you're in. From one to another passes the table, so it's the last word that counts.
      at: room => {
        this.room = room
        queueMicrotask(() => address(this))
      },
    }
    this.back = () => {
      if (location.pathname !== "/today") return
      this.stepped = !!roomNow()
      this.table?.room(roomNow())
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
    window.addEventListener("popstate", this.back)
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
    window.removeEventListener("popstate", this.back)
    document.removeEventListener("click", this.steer, true)
    window.removeEventListener("tore:tell", this.tell)
    window.removeEventListener("tore:home", this.home)
    this.table?.destroy()
  },
}
