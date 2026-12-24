import { T } from "./core";

/* The dinner clock. The table is a dial: one ring for each dish, and all of them end at the top, where you eat.
   A thick arc is work for your hands, a thin one looks after itself. */
{
  const { el, art, dishes } = T,
    NS = "http://www.w3.org/2000/svg",
    svg = (tag, a = {}) => {
      const n = document.createElementNS(NS, tag);
      for (const k in a) n.setAttribute(k, a[k]);
      return n;
    };
  const R = (i) => 24.2 + i * 4.5, FULL = 360;

  T.dial = (plan, { onturn } = {}) => {
    const pic = svg("svg", { viewBox: "-50 -50 100 100", "aria-hidden": "true" }),
      base = svg("g"),
      arcs = svg("g", { transform: "rotate(-90)" }),
      hand = svg("g", { class: "hand" }),
      dialRim = el("div.hours"),
      flag = el("b.eat"),
      from = el("b.from"),
      node = el("div.dial", {}, pic, dialRim, from, flag),
      kept = new Map(),
      hours = new Map();
    hand.append(
      svg("path", {
        d: "M0 -20.500V-40.500",
        stroke: "#27183f",
        "stroke-width": .9,
        "stroke-linecap": "round",
      }),
      svg("circle", { cy: -41, r: 1.9, fill: "#27183f" }),
    );
    base.append(svg("circle", { r: 41.2, fill: "#fff" }));
    pic.append(base, arcs, hand);
    let L = 60, D = 0, turned = 0;
    const turn = (n, a, r) => {
      n.style.transform = `translate(-50%,-50%) rotate(${
        a.toFixed(2)
      }deg) translateY(calc(var(--u) * ${-r})) rotate(${(-a).toFixed(2)}deg)`;
    };
    const arc = (key, a, b, r, w, color, thin) => {
      let c = kept.get(key);
      if (!c) {
        c = svg("circle", { fill: "none", pathLength: FULL, class: "arc" + (thin ? " thin" : "") });
        c.style.strokeDasharray = `0 ${FULL}`;
        c.style.strokeDashoffset = -(((a % FULL) + FULL) % FULL);
        thin ? arcs.prepend(c) : arcs.append(c);
        void c.getBoundingClientRect();
        kept.set(key, c);
      }
      c.seen = true;
      c.setAttribute("r", r);
      c.setAttribute("stroke", color);
      c.setAttribute("stroke-width", w);
      const len = Math.max(.6, b - a);
      c.style.strokeDasharray = `${len.toFixed(2)} ${(FULL - len).toFixed(2)}`;
      c.style.strokeDashoffset = (-(((a % FULL) + FULL) % FULL)).toFixed(2);
      return c;
    };
    const show = (p, now) => {
      D = p.eat;
      const over = Math.max(0, ...p.tasks.map((t) => t.late || 0)), start = p.start;
      L = Math.max(60, D - start + (over ? over + 4 : 0));
      const deg = (m) => (m - D) / L * FULL, lines = p.ids.length;
      kept.forEach((c) => {
        c.seen = false;
      });
      while (base.children.length > 1 + lines) base.lastChild.remove();
      for (let i = base.children.length - 1; i < lines; i++) {
        base.append(svg("circle", { r: R(i), fill: "none", stroke: "#27183f12", "stroke-width": 3.3 }));
      }
      for (const t of p.tasks) {
        if (t.heats || t.at === null) continue;
        const c = T.colors[t.line], a = t.at, h = a + t.hands;
        if (t.free) arc(t.id + "f", deg(h) - .2, deg(h + t.free), R(t.line), 1.15, c, true);
        arc(t.id, deg(a) + .5, deg(h) - .5, R(t.line), 3.3, c);
      }
      kept.forEach((c, k) => {
        if (!c.seen) {
          c.style.strokeDasharray = `0 ${FULL}`;
          kept.delete(k);
          setTimeout(() => c.remove(), 500);
        }
      });
      const every = L > 240 ? 60 : L > 110 ? 30 : 15, want = new Set();
      for (let m = Math.ceil((D - L) / every) * every; m < D; m += every) want.add(m);
      const A = deg(start), near = (x, y) => Math.abs(((x - y) % FULL + FULL + 180) % FULL - 180);
      for (const m of want) {
        let n = hours.get(m);
        if (!n) {
          n = el("span", {}, T.clock(m));
          hours.set(m, n);
          turn(n, deg(m), 44.2);
          dialRim.append(n);
        }
        n.hidden = near(deg(m), 0) < 21 || near(deg(m), A) < 19;
        turn(n, deg(m), 44.2);
      }
      hours.forEach((n, m) => {
        if (!want.has(m)) {
          n.remove();
          hours.delete(m);
        }
      });
      flag.textContent = T.clock(D);
      turn(flag, 0, 44.2);
      from.textContent = T.clock(start);
      turn(from, near(A, 0) < 24 ? (A < -180 ? 24 : -24) : A, 44.2);
      hand.style.transform = `rotate(${deg(now ?? start).toFixed(2)}deg)`;
      hand.style.display = now === undefined ? "none" : "";
      return api;
    };
    // The rim turns, like a kitchen timer: another time comes up under the flag.
    if (onturn) {
      let a0 = null, D0 = 0;
      const ang = (e) => {
        const b = node.getBoundingClientRect();
        return Math.atan2(e.clientY - b.y - b.height / 2, e.clientX - b.x - b.width / 2) * 180 / Math.PI;
      };
      node.addEventListener("pointerdown", (e) => {
        a0 = ang(e);
        D0 = D;
        turned = 0;
        try {
          node.setPointerCapture(e.pointerId);
        } catch {}
        node.classList.add("held");
        e.preventDefault();
      });
      node.addEventListener("pointermove", (e) => {
        if (a0 === null) return;
        const a = ang(e);
        turned += ((a - a0 + 540) % 360) - 180;
        a0 = a;
        onturn(Math.round((D0 - turned / FULL * L) / 5) * 5);
      });
      const end = () => {
        a0 = null;
        node.classList.remove("held");
      };
      node.addEventListener("pointerup", end);
      node.addEventListener("pointercancel", end);
    }
    const api = { node, show };
    return show(plan);
  };
}
