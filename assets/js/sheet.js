import { enter, keepIn } from "./focus";

// A sheet pulled down by its head (`<.bottom_sheet>`): it follows the finger, and let go far or fast enough it closes as
// its × does; otherwise it springs back.
export default {
  destroyed() {
    this.leave();
  },
  mounted() {
    this.leave = enter(this.el);
    keepIn(this.el);
    const head = this.el.querySelector(".sheet-head");
    let from = null, at = 0, since = 0;
    const put = (y, spring) => {
      this.el.style.transition = spring ? "transform var(--dur-base) var(--ease-out)" : "none";
      this.el.style.transform = y ? `translateY(${y}px)` : "";
    };
    head.addEventListener("pointerdown", (e) => {
      if (e.pointerType === "mouse" || e.target.closest("button")) return;
      from = e.clientY;
      at = 0;
      since = e.timeStamp;
      this.el.style.animation = "none";
      head.setPointerCapture(e.pointerId);
    });
    head.addEventListener("pointermove", (e) => {
      if (from === null) return;
      at = Math.max(0, e.clientY - from);
      put(at);
    });
    const end = (e) => {
      if (from === null) return;
      from = null;
      if (at > this.el.offsetHeight / 3 || (at > 24 && at / (e.timeStamp - since) > 0.6)) {
        put(this.el.offsetHeight + 80, true);
        head.querySelector("[data-role=close-sheet]").click();
      } else put(0, true);
    };
    head.addEventListener("pointerup", end);
    head.addEventListener("pointercancel", () => {
      from = null;
      put(0, true);
    });
  },
};
