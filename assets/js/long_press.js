// Long-press (500 ms) → pushes the event named in data-long-press-event.
// The payload carries the element's other data-* attributes under their
// original hyphenated names mapped to snake_case (data-item-id → "item_id"),
// so server handlers pattern-match snake_case keys rather than the browser's
// camelCased dataset. Release, or a finger that moves further than a fingertip wobbles (a
// scroll or a swipe), cancels.
const LongPress = {
  mounted() {
    const DURATION = 500
    const WOBBLE = 10
    let timer = null
    let x0 = 0, y0 = 0

    const payload = () => {
      const out = {}
      for (const attr of this.el.attributes) {
        if (attr.name.startsWith("data-") && attr.name !== "data-long-press-event") {
          out[attr.name.slice(5).replace(/-/g, "_")] = attr.value
        }
      }
      return out
    }

    const start = () => {
      timer = setTimeout(() => {
        this.pushEvent(this.el.dataset.longPressEvent, payload())
      }, DURATION)
    }
    const cancel = () => timer && (clearTimeout(timer), (timer = null))

    this.el.addEventListener("touchstart", (e) => {
      x0 = e.touches[0].clientX
      y0 = e.touches[0].clientY
      start()
    }, {passive: true})
    this.el.addEventListener("touchend", cancel)
    this.el.addEventListener("touchmove", (e) => {
      const t = e.touches[0]
      if (Math.hypot(t.clientX - x0, t.clientY - y0) > WOBBLE) cancel()
    }, {passive: true})
    this.el.addEventListener("touchcancel", cancel)
    this.el.addEventListener("mousedown", start)
    this.el.addEventListener("mouseup", cancel)
    this.el.addEventListener("mouseleave", cancel)
    this.el.addEventListener("contextmenu", (e) => e.preventDefault())
  },
}

export default LongPress
