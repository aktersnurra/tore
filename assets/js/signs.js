/* The signs that hang from a stall's awning (`ToreWeb.Rooms.stall/1`): the one for the shelves you're at is lit, and
   where they don't all fit it's brought into view. */
const Signs = {
  mounted() {
    this.look = () => {
      cancelAnimationFrame(this.frame)
      this.frame = requestAnimationFrame(() => this.light())
    }
    addEventListener("scroll", this.look, {passive: true})
    addEventListener("resize", this.look)
    this.el.addEventListener("click", e => {
      this.asked = e.target.closest("a")
    })
    this.look()
  },
  // The page came again without what was lit.
  updated() {
    this.lit = null
    this.look()
  },
  destroyed() {
    cancelAnimationFrame(this.frame)
    removeEventListener("scroll", this.look)
    removeEventListener("resize", this.look)
  },
  light() {
    const signs = [...this.el.querySelectorAll("a")], line = this.el.getBoundingClientRect().bottom + 48
    const top = a => Math.round(document.getElementById(a.hash.slice(1))?.getBoundingClientRect().top ?? Infinity)
    const root = document.documentElement, foot = scrollY + innerHeight >= root.scrollHeight - 2
    let at = scrollY > 0 && foot ? signs.at(-1) : signs.findLast(a => top(a) <= line)
    // Two kinds can share a shelf: then it's the one that was asked for.
    if (at && this.asked && (foot || top(this.asked) === top(at))) at = this.asked
    if (at === this.lit) return
    this.lit?.removeAttribute("aria-current")
    this.lit = at
    if (!at) return
    at.setAttribute("aria-current", "true")
    const calm = matchMedia("(prefers-reduced-motion: reduce)").matches
    this.el.scrollTo({
      left: at.offsetLeft - (this.el.clientWidth - at.offsetWidth) / 2,
      behavior: calm ? "auto" : "smooth",
    })
  },
}

export default Signs
