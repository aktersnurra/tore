// A dish nobody has drawn yet, on its plate on a page (`ToreWeb.Look.plate/1`): sketched from its foods, as on the
// table. What stands in the element, its icon, shows until then and when that fails.
import { load } from "./kitchen_hook"

// What each undrawn dish is made of, asked for once and again when a dish isn't among them: a new recipe.
let asked = null
const ask = () => asked = fetch("/images/undrawn").then(r => r.ok ? r.json() : { art: {} })
const made = async id => {
  let { art, cuts } = await (asked || ask())
  if (!art[id]) ({ art, cuts } = await ask())
  return { art: art[id], cuts }
}

customElements.define(
  "dish-sketch",
  class extends HTMLElement {
    static observedAttributes = ["dish"]
    constructor() {
      super()
      this.attachShadow({ mode: "open" }).append(document.createElement("slot"))
    }
    async attributeChangedCallback(_name, _was, id) {
      const [kitchen, { art, cuts }] = await Promise.all([load(), made(id)])
      if (this.getAttribute("dish") !== id || !art) return
      const img = new Image()
      img.alt = ""
      img.src = kitchen.sketch({ name: this.getAttribute("name") || "", art, cuts, parts: [] })
      img.style.cssText = "display:block;width:100%;height:100%"
      this.shadowRoot.replaceChildren(img)
    }
  },
)
