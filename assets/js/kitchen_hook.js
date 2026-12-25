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
    }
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
    window.removeEventListener("tore:tell", this.tell)
    window.removeEventListener("tore:home", this.home)
    this.table?.destroy()
  },
}
