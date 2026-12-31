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
   browser's back takes you to the table. What you lean in over, a plate, the stove or a thing on a shelf, back puts away
   first: that has a step of its own in the history, on top of `base`, the room the page stands on without it. The kitchen
   moves at once and says where it is; the address follows, with no round to the server. */
const roomNow = () => new URLSearchParams(location.search).get("at")
const hrefOf = room => (room ? `/today?at=${room}` : "/today")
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
  window.dispatchEvent(new Event("tore:here"))
}

export default {
  // Asks the server, and always comes to an end: what's asked while the line is down waits until it's back, and what was
  // on its way when it went fails, since it may have got there.
  ask(event, payload) {
    return new Promise((done, failed) => {
      const question = {event, payload, done, failed}
      this.down ? this.held.push(question) : this.send(question)
    })
  },
  send(question) {
    const {event, payload, done, failed} = question
    this.sent.add(question)
    this.pushEvent(event, payload)
      .then(reply => done(reply || {}), failed)
      .finally(() => this.sent.delete(question))
  },
  disconnected() {
    this.down = true
    this.sent.forEach(({failed}) => failed(new Error("the line went down")))
  },
  reconnected() {
    this.down = false
    this.held.splice(0).forEach(question => this.send(question))
  },
  mounted() {
    this.held = []
    this.sent = new Set()
    const page = {
      read: name => JSON.parse(this.el.dataset[name] || "null"),
      push: (event, payload) => this.ask(event, payload),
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
      if (location.pathname !== "/today") return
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
