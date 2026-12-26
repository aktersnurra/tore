/* The line to Tore (`ToreWeb.Composer`), at the foot of every page and in the chat. It grows with what's written, up to a
   point. Enter sends, Shift+Enter starts a new line.

   At the foot of a page it unfolds while you write in it. What's said there at the table the kitchen answers itself; from
   another page, or with a photo, it's carried to the chat, which sends it. */
let carried = null

const ROOM = 176 // as tall as the words may get before they scroll, in pixels

export default {
  mounted() {
    const form = this.el, words = form.querySelector("textarea"), folds = "folds" in form.dataset
    this.grow = () => {
      words.style.height = ""
      if (!folds || "open" in form.dataset) words.style.height = `${Math.min(words.scrollHeight, ROOM)}px`
    }
    // While pi works, what's written waits: Stop is where Send was.
    this.send = () => { if (!form.querySelector('[data-role="stop"]')) form.requestSubmit() }
    words.addEventListener("input", this.grow)
    words.addEventListener("keydown", e => {
      if (e.key !== "Enter" || e.shiftKey || e.isComposing) return
      e.preventDefault()
      this.send()
    })
    // Wider or narrower, the words take up another height.
    let width = 0
    this.room = new ResizeObserver(() => {
      if (words.clientWidth === width) return
      width = words.clientWidth
      this.grow()
    })
    this.room.observe(words)
    if (folds) this.atTheFoot(form, words)
    else this.inTheChat(form, words)
  },
  updated() { this.grow() },
  destroyed() {
    this.room.disconnect()
    this.leave?.()
  },

  atTheFoot(form, words) {
    const photo = form.querySelector("input[type=file]")
    const unfold = on => {
      form.toggleAttribute("data-open", on)
      if (!on) words.scrollTop = 0
      this.grow()
      lift()
    }
    // The part of the screen the keyboard covers: an iPhone keeps the page its full height under it.
    const seen = window.visualViewport
    const lift = () => {
      const under = seen && "open" in form.dataset ? window.innerHeight - seen.height - seen.offsetTop : 0
      document.documentElement.style.setProperty("--keyboard", `${under > 80 ? Math.round(under) : 0}px`)
    }
    form.addEventListener("focusin", () => unfold(true))
    form.addEventListener("focusout", () => setTimeout(() => {
      if (!form.contains(document.activeElement)) unfold(false)
    }, 120))
    // A tap on what stands by the words leaves the keyboard up.
    form.addEventListener("mousedown", e => { if (e.target !== words) e.preventDefault() })
    const empty = () => {
      words.value = ""
      words.dispatchEvent(new Event("input", {bubbles: true}))
      words.blur()
    }
    const toTheChat = files => {
      carried = {said: words.value.trim(), files}
      empty()
      form.querySelector('[data-role="to-chat"]').click()
    }
    form.addEventListener("submit", e => {
      e.preventDefault()
      const said = words.value.trim()
      if (!said) return
      if (!("atTable" in form.dataset)) return toTheChat([])
      empty()
      window.dispatchEvent(new CustomEvent("tore:tell", {detail: {text: said}}))
    })
    photo.addEventListener("change", () => {
      const files = [...photo.files]
      photo.value = ""
      if (files.length) toTheChat(files)
    })
    seen?.addEventListener("resize", lift)
    seen?.addEventListener("scroll", lift)
    this.leave = () => {
      seen?.removeEventListener("resize", lift)
      seen?.removeEventListener("scroll", lift)
    }
  },

  // Once sent, the line is empty for the next thing. What was sent goes in `sent` first: with a photo, LiveView reads the
  // form only when the upload is done.
  inTheChat(form, words) {
    // Before LiveView hears of it (it listens on the window).
    form.addEventListener("submit", () => {
      form.elements.sent.value = words.value
      words.value = ""
      this.grow()
    })
    // Tore's hands lie on the counter, which rises with what's written.
    const counter = form.parentElement
    const rise = new ResizeObserver(() =>
      document.documentElement.style.setProperty("--counter", `${counter.offsetHeight}px`))
    rise.observe(counter)
    this.leave = () => rise.disconnect()
    if (!carried) return
    const {said, files} = carried
    carried = null
    words.value = said
    this.grow()
    // A photo waits for you to say what it's for, or just send it.
    if (!files.length) return this.send()
    const photo = form.querySelector("input[type=file]"), all = new DataTransfer()
    files.forEach(file => all.items.add(file))
    photo.files = all.files
    photo.dispatchEvent(new Event("input", {bubbles: true}))
  },
}
