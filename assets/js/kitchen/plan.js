import { T } from "./core";

/* The whole dinner as one plan. Give it the dishes and the time you want to eat; it counts backwards and weaves the
   steps of all of them into one order: one pair of hands, four burners, one oven, and everything hot at the same time.
   The stove (kitchen.js) asks again after every step, with what is really on the clocks, so the plan follows the cook. */
{
  const { dishes, gear: G } = T;
  for (const [g, name] of [["bowl3", "tredje bunken"], ["dish3", "plåten"]]) {
    G[g] = { ...G[g.slice(0, -1)], name, kind: g.slice(0, -1) };
  }
  const OWN = { pan: 2, pot: 2, saucepan: 2, grill: 1, bowl: 3, dish: 3 },
    ELSE = { saucepan: "pot", pot: "saucepan", pan: "pot" },
    kindOf = (v) => G[v] ? G[v].kind : v,
    onHob = (k) => !!(G[k] && G[k].on);
  T.clock = (m) => {
    m = Math.round(m);
    return `${Math.floor(m / 60) % 24}:${String(m % 60).padStart(2, "0")}`;
  };
  T.colors = ["#d3301b", "#2c5bd0", "#1f8a5f", "#8a3f9e"];
  T.short = (d) => d.short || d.name.split(/ (?:med|på|i|och) /)[0];

  /* ---- how long a step keeps your hands, and what looks after itself ---- */
  const perSide = (s) => {
      const m = `${s.how} ${s.text}`.match(/(\d+)(?:\s*[-–]\s*(\d+))? min\S* per sida/);
      return m ? 2 * +(m[2] || m[1]) : 0;
    },
    temp = (s) => {
      const m = `${s.how} ${s.text}`.match(/(\d{3})\s*(?:grader|°)/);
      return m ? +m[1] : 0;
    };
  const minded = (s) => /hela tiden|oavbrutet|under omrörning/i.test(`${s.text} ${s.how}`);
  const handsOf = (s) =>
    ({
      chop: Math.min(6, 1 + 1.5 * s.food.length + (s.food.includes("potato") ? 2 : 0)),
      drop: s.min > 2 ? s.min : 1,
      pour: s.min || 1,
      tip: s.min > 2 ? s.min : perSide(s) || 1,
      flip: (s.min || 4) / T.hob,
      mix: s.min ? s.min / (onHob(s.to) ? T.hob : 1) : 2,
      drain: 1,
      roll: 5,
      layer: 1 + (s.times || 1),
      show: 1,
      bake: .5,
      wait: minded(s) ? s.min || 5 : .5,
    })[s.do] ?? 1;
  const guessed = {}, scoreOf = T.scoreOf = (id) => T.scores[id] || (guessed[id] ??= T.guess(dishes[id]));
  const WET = ["cream", "milk", "tin", "soup", "wine", "water", "tomato", "juice", "beer", "fish", "yogurt"],
    FAT = ["butter", "olive_oil"];
  // What waiting costs, per minute, once a thing is where this step leaves it. Pasta can't wait; a stew can.
  const waiting = (s, v, foods, baked) => {
    const f = foods.filter((k) => !["water", "salt"].includes(k));
    if (!f.length) return [0, 0];
    if (s.do === "bake" && !s.take) return [8, .2];
    if (v === "plate") return [.5, 3];
    if (!onHob(v)) {
      return baked
        ? [f.includes("baguette") || f.includes("bread") ? 2 : .8, 6]
        : f.some((k) => ["lettuce", "spinach"].includes(k)) && f.includes("olive_oil")
        ? [.6, 2]
        : [.03, 0];
    }
    if (f.some((k) => ["pasta", "noodles"].includes(k)) && !f.some((k) => ["cream", "tin"].includes(k))) {
      return s.do === "wait" || s.do === "drop" ? [4, 1] : [1.5, 2];
    }
    if (f.every((k) => FAT.includes(k))) return [2.5, .5];
    if (f.includes("rice")) return [.25, 4];
    if (f.every((k) => ["potato", "milk", "butter"].includes(k))) return [.7, 2];
    if (f.some((k) => WET.includes(k))) return [.05, 5];
    return [1.8, 4];
  };

  /* ---- a dish as tasks that know what they have to wait for ---- */
  // "Bred på fyllningen" waits for the part called Fyllning, though nothing says which bowl it is in.
  const needs = (id, list) => {
    const words = (text) => text.toLowerCase().match(/\p{L}+/gu) || [],
      waits = (t, on, seen = new Set()) =>
        t === on || t.pre.some(([p]) => !seen.has(p) && (seen.add(p), waits(p, on, seen)));
    scoreOf(id).forEach((p, part) => {
      const name = words(p.name || "").at(-1), last = list.findLast((t) => t.part === part && !t.loose);
      if (!name || !last) return;
      const user = list.find((t) =>
        t.part !== part && words(t.s.text).some((w) => w.startsWith(name) && w.length <= name.length + 3)
      );
      if (!user || waits(user, last) || waits(last, user)) return;
      user.pre.push([last, true]);
      if (last.s.to && !last.next[last.s.to]) user.s.with = last.s.to;
    });
  };
  const build = (id, k) => {
    const list = [],
      add = (s, part, more) => {
        const t = { s, part, id: `${k}:${list.length}`, dish: id, line: k, ...more };
        list.push(t);
        return t;
      };
    const flat = scoreOf(id).flatMap((p, part) =>
        p.steps.map((s) => ({ s: { ...s, food: [...s.food] }, part }))
      ),
      uses = (s) => [
        ...new Set([
          s.to,
          s.from,
          s.clears,
          ...(s.do === "layer" ? s.food.filter((f) => G[f]) : []),
        ].filter(Boolean)),
      ];
    flat.forEach(({ s, part }, i) => {
      const heats = s.do === "show" &&
        (/ugn/i.test(s.text) && flat.slice(i + 1).some((x) => x.s.do === "bake")
          ? "oven"
          : /grill/i.test(s.text) && flat.slice(i + 1).some((x) => kindOf(x.s.to) === "grill")
          ? "grill"
          : null);
      if (s.do === "bake") {
        const c = temp(s) || (list.findLast((t) => t.heats === "oven") || {}).temp || 200;
        let h = list.findLast((t) => t.heats === "oven" && !t.for);
        if (!h || (h.temp && Math.abs(h.temp - c) > 25)) {
          h = add({ do: "show", food: [], to: null, text: `Sätt ugnen på ${c} grader.`, how: "" }, part, {
            heats: "oven",
            loose: true,
          });
        }
        h.temp = c;
        const b = add(s, part, { temp: c });
        h.for = b;
        h.s.oven = c;
        const next = flat.slice(i + 1).find((x) => uses(x.s).includes(s.to));
        if (dishes[id].late && !flat.slice(i + 1).some((x) => x.s.do === "bake")) b.late = dishes[id].late;
        else if (!next || !/ta ut/i.test(next.s.text)) {
          add(
            {
              do: "bake",
              take: true,
              food: [],
              to: s.to,
              text: s.out || `Ta ut ${G[s.to].name}.`,
              how: "",
              min: 0,
            },
            part,
            { loose: true, takes: b },
          );
        }
        return;
      }
      const t = add(s, part, heats && { heats, loose: true, temp: temp(s) });
      if (kindOf(s.to) === "grill") {
        const h = list.find((x) => x.heats === "grill" && !x.for);
        if (h) h.for = t;
      }
    });
    // What lies where, so that everything knows how badly it wants to be served.
    const has = {}, last = {}, baked = {}, prev = {};
    for (const t of list) {
      const s = t.s;
      t.v = uses(s);
      t.hands = t.heats ? .5 : handsOf(s);
      t.free = t.heats === "oven"
        ? 12
        : t.heats
        ? 8
        : ["wait", "bake"].includes(s.do) && !s.take && !minded(s)
        ? s.min || 10
        : 0;
      t.pre = [];
      t.next = {};
      t.cost = {};
      const soaked = (has[s.to] || []).some((f) => WET.includes(f)),
        over2 = s.min > 2 || (s.do === "tip" && perSide(s) > 0);
      s.fries = !!over2 && onHob(s.to) && !soaked &&
        (s.do === "drop" || (s.do === "tip" && /grill|stek|bryn|halstra/i.test(s.text)));
      if (["drop", "pour", "tip"].includes(s.do) && s.min > 2 && !s.fries) {
        t.hands = 1;
        t.free = s.min;
      }
      for (const v of t.v) {
        if (last[v]) {
          t.pre.push([last[v], true]);
          last[v].next[v] = t;
        }
        last[v] = t;
        has[v] ??= [];
      }
      if (!t.loose) {
        if (prev[t.part]) t.pre.push([prev[t.part], false]);
        prev[t.part] = t;
      }
      if (s.clears) has[s.clears] = [];
      if (s.do === "layer") {
        s.food.forEach((f) => {
          if (G[f]) has[f] = [];
        });
        has[s.to].push("cheese");
      }
      if (s.do === "drain") has[s.to] = has[s.to].filter((f) => !WET.includes(f));
      if (s.from && s.from !== s.to) {
        has[s.to].push(...has[s.from]);
        if (baked[s.from]) baked[s.to] = true;
        has[s.from] = s.keep ? has[s.from].filter((f) => WET.includes(f) && f !== "water") : [];
      }
      if (s.to && s.do !== "layer") has[s.to].push(...s.food);
      if (s.do === "bake") baked[s.to] = true;
      for (const v of t.v) {
        t.cost[v] = waiting(s, v, has[v], baked[v]);
        (t.full ??= {})[v] = has[v].some((f) => !["water", "salt"].includes(f));
      }
    }
    for (const t of list) if (t.for) t.for.pre.push([t, true]);
    needs(id, list);
    for (const t of list) t.post = [];
    for (const t of list) for (const [p, hard] of t.pre) p.post.push([t, hard]);
    return list;
  };

  /* ---- weaving. Backwards from dinner: the last thing first, everything as late as it can be, never two things for the hands at once ---- */
  const dice = (seed) => () => {
    seed = seed * 16807 % 2147483647;
    return seed / 2147483647;
  };
  const lay = (todo, noise, rnd, rank) => {
    const at = new Map(),
      busy = [],
      ovens = [],
      left = new Map(todo.map((t) => [t, t.post.filter(([p]) => p.todo).length]));
    let open = todo.filter((t) => !left.get(t)), line = -1;
    const latest = (t) => {
      let hard = t.late || 0, soft = 0;
      for (const [p, h] of t.post) {
        if (p.todo) {
          const a = at.get(p);
          if (h) hard = Math.min(hard, a);
          else soft = Math.min(soft, a);
        }
      }
      let s = Math.min(hard - t.hands - t.free, soft - t.hands, -t.hands);
      for (let again = true; again;) {
        again = false;
        for (const [a, b] of busy) {
          if (s < b - .01 && s + t.hands > a + .01) {
            s = a - t.hands;
            again = true;
          }
        }
        if (t.temp && !t.heats) {
          for (const o of ovens) {
            if (Math.abs(o.temp - t.temp) > 25 && s < o.b + 6 && s + t.hands + t.free > o.a - 12) {
              s = o.a - 12 - t.free - t.hands;
              again = true;
            }
          }
        }
      }
      return s;
    };
    while (open.length) {
      let best = null, top = -1e9, when = 0;
      for (const t of open) {
        const s = latest(t),
          v = rank ? rank.get(t.id) ?? -1 : s + t.hands * .5 + (t.line === line ? 1.5 : 0) + rnd() * noise;
        if (v > top) {
          top = v;
          best = t;
          when = s;
        }
      }
      at.set(best, when);
      busy.push([when, when + best.hands]);
      if (best.temp && !best.heats) {
        ovens.push({ a: when, b: when + best.hands + best.free, temp: best.temp });
      }
      line = best.line;
      open = open.filter((t) => t !== best);
      for (const [p] of best.pre) {
        if (p.todo) {
          const n = left.get(p) - 1;
          left.set(p, n);
          if (!n) open.push(p);
        }
      }
    }
    return at;
  };
  const over = (at, all, st, D) => { // more pots than the kitchen has?
    const lives = {};
    for (const t of all) {
      for (const v of t.v) {
        if (v === "plate") continue;
        const key = t.line + "/" + v,
          a = t.todo ? at.get(t) : -1e6,
          e = t.todo ? a + t.hands + t.free : -1e6,
          l = lives[key] ??= { a, b: e, k: kindOf(v) };
        l.a = Math.min(l.a, a);
        l.b = t.next[v] ? Math.max(l.b, e) : t.full[v] ? Math.max(e, 0) : Math.max(l.b, e);
      }
    }
    let bad = 0;
    const L = Object.values(lives);
    for (const l of L) {
      const now = L.filter((m) => m.a <= l.a && m.b > l.a + .01);
      if (l.b <= l.a) continue;
      const same = now.filter((m) => m.k === l.k).length;
      if (same > OWN[l.k]) bad += same - OWN[l.k];
      if (onHob(l.k)) {
        const hot = now.filter((m) => onHob(m.k)).length;
        if (hot > 4) bad += hot - 4;
      }
    }
    return bad;
  };
  const price = (at, all, st, D, rank) => {
    let c = 0;
    const order = [...at.keys()].sort((a, b) => at.get(a) - at.get(b));
    const first = order.length ? at.get(order[0]) : 0;
    c -= first * .5;
    for (const t of all) {
      for (const v of t.v) {
        const n = t.next[v];
        if (n && !n.todo) continue;
        const end = t.todo ? at.get(t) + t.hands + t.free : (st.running[t.id] ?? st.now) - D,
          gap = (n ? at.get(n) : t.full[v] ? 0 : end) - end,
          [rate, ease] = t.cost[v];
        c += rate * (n || !t.v.some(onHob) ? 1 : 3) * Math.max(0, gap - ease);
      }
    }
    order.forEach((t, i) => {
      const p = order[i - 1];
      if (!p) return;
      if (p.line !== t.line) c += .5;
      const gap = at.get(t) - at.get(p) - p.hands;
      if (gap > .6) {
        let rest = 0, sum = 0;
        order.forEach((q, j) => {
          sum += q.hands;
          if (j >= i) rest += q.hands;
        });
        c += (gap < 2 ? .9 : .5) + gap * .35 * rest / sum;
      }
    });
    if (rank) {
      order.forEach((t, i) => {
        const p = order[i - 1];
        if (p && (rank.get(p.id) ?? 0) > (rank.get(t.id) ?? 0)) c += 1.2;
      });
    }
    return c + 40 * over(at, all, st, D);
  };
  // Dinner is when you wished, unless something on the clock or the clock on the wall says later.
  const dinner = (at, all, st) => {
    let D = st.eat;
    for (const [t, a] of at) {
      D = Math.max(D, st.now - a);
      for (const [p, hard] of t.pre) {
        if (!p.todo && hard && st.running[p.id]) D = Math.max(D, st.running[p.id] - a);
      }
    }
    for (const t of all) {
      if (!t.todo && st.running[t.id] && !t.late && !t.post.some(([p]) => p.todo)) {
        D = Math.max(D, st.running[t.id]);
      }
    }
    return D;
  };
  // Cold work can be done early: do it now, sit down later.
  const early = (at, all, st, D) => {
    const cool = (t) =>
        t.v.length && !t.temp && t.v.every((v) => t.cost[v][0] <= .05) && t.v.every((v) => !onHob(v)),
      from = Math.max(Math.min(...at.values()), st.now - D);
    for (const t of [...at.keys()].sort((a, b) => at.get(a) - at.get(b))) {
      if (!cool(t)) continue;
      let lo = from;
      for (const [p, hard] of t.pre) {
        lo = Math.max(
          lo,
          p.todo
            ? at.get(p) + p.hands + (hard ? p.free : 0)
            : hard && st.running[p.id]
            ? st.running[p.id] - D
            : from,
        );
      }
      const old = at.get(t),
        busy = [...at].filter(([q]) => q !== t).map(([q, a]) => [a, a + q.hands]).sort((a, b) => a[0] - b[0]);
      let s = lo;
      for (const [a, b] of busy) if (s < b - .01 && s + t.hands > a + .01) s = b;
      if (s < old - 1) {
        const was = over(at, all, st, D);
        at.set(t, s);
        if (over(at, all, st, D) > was) at.set(t, old);
      }
    }
  };

  // A break with work left after it: move that work up, if what it makes can stand and wait.
  const closeUp = (at, all, st, D, rank) => {
    let cost = price(at, all, st, D, rank);
    for (let round = 0; round < 6; round++) {
      let better = false;
      const order = [...at.keys()].filter((t) => !t.heats).sort((a, b) => at.get(a) - at.get(b));
      for (let i = 1; i < order.length && !better; i++) {
        const p = order[i - 1], gap = at.get(order[i]) - at.get(p) - p.hands;
        if (gap < 1) continue;
        let slack = gap;
        const run = new Set();
        for (let j = i; j < order.length && j < i + 14; j++) {
          const t = order[j];
          run.add(t);
          for (const [q, hard] of t.pre) {
            if (run.has(q)) continue;
            const e = q.todo
              ? at.get(q) + q.hands + (hard ? q.free : 0)
              : hard && st.running[q.id]
              ? st.running[q.id] - D
              : -1e6;
            slack = Math.min(slack, at.get(t) - e);
          }
          if (t.temp || slack < .5) break;
          const next = new Map(at);
          for (const q of run) next.set(q, at.get(q) - slack);
          const c = price(next, all, st, D, rank);
          if (c < cost - .1) {
            cost = c;
            at = next;
            better = true;
            break;
          }
        }
      }
      if (!better) break;
    }
    for (const t of at.keys()) {
      if (t.heats) {
        let s = at.get(t);
        for (let again = true; again;) {
          again = false;
          for (const [q, a] of at) {
            if (q !== t && s < a + q.hands - .01 && s + t.hands > a + .01) {
              s = a - t.hands;
              again = true;
            }
          }
        }
        at.set(t, s);
      }
    }
    return at;
  };

  /* T.weave(['kottbullar', 'pressgurka'], { eat }) → the plan. While cooking it also gets what is done, what is running, and which pot holds what. */
  T.weave = (ids, o = {}) => {
    const st = {
        eat: 0,
        now: -1e6,
        done: new Set(),
        running: {},
        gear: {},
        rests: [],
        tries: 300,
        seed: 7,
        ...o,
      },
      all = ids.flatMap(build),
      live = !!o.done;
    for (const t of all) t.todo = !st.done.has(t.id);
    const todo = all.filter((t) => t.todo), rank = o.order && new Map(o.order.map((id, i) => [id, i]));
    let best = null, cheap = 1e9;
    const rnd = dice(st.seed);
    for (let i = 0; i < st.tries; i++) {
      const same = rank && !i,
        at = lay(todo, i < 2 ? 0 : [2, 6, 14, 30][i % 4], rnd, same ? rank : null),
        D = dinner(at, all, st),
        c = price(at, all, st, D, rank) + (D - st.eat) * 4 * (live ? 1 : 0);
      if (c < cheap - .01) {
        cheap = c;
        best = at;
      }
    }
    let D = dinner(best, all, st);
    early(best, all, st, D);
    best = closeUp(best, all, st, D, rank);
    D = dinner(best, all, st);
    const order = todo.sort((a, b) =>
        best.get(a) - best.get(b) || a.id.localeCompare(b.id, "en", { numeric: true })
      ),
      steps = [],
      gear = {};
    for (const t of all) {
      if (!t.todo) {
        for (const v of t.v) {
          const k = t.line + "/" + v;
          if (st.gear[k]) gear[k] = st.gear[k];
        }
      }
    }

    /* which pot is which: the same one again once it is empty */
    const ends = {}, held = {};
    for (const t of all) {
      for (const v of t.v) {
        const k = t.line + "/" + v;
        if (t.todo) ends[k] = t.next[v] ? 1e9 : t.full[v] ? 1e9 : best.get(t) + t.hands;
      }
    }
    for (const t of all) {
      for (const v of t.v) {
        if (!t.todo && t.next[v] && !t.next[v].todo) continue;
        else if (!t.todo && (t.next[v] || t.full[v])) held[gear[t.line + "/" + v]] = t.line + "/" + v;
      }
    }
    const claim = (t, v) => {
      if (v === "plate") return v;
      const key = t.line + "/" + v;
      if (!gear[key]) {
        const k = kindOf(v), free = (q) => [q, q + 2, q + 3].slice(0, OWN[q]).find((g) => !held[g]);
        let g = free(k) || (ELSE[k] && free(ELSE[k]));
        if (!g) {
          let n = 4;
          while (held[k + n]) n++;
          g = k + n;
          G[g] ??= { ...G[k] };
        }
        gear[key] = g;
      }
      held[gear[key]] = key;
      return gear[key];
    };
    const put = (t, more) => {
      const s = t.s,
        m = (v) => v && claim(t, v),
        out = {
          ...s,
          food: s.food.map((f) => G[f] ? m(f) : f),
          to: m(s.to),
          from: m(s.from),
          clears: m(s.clears),
          task: t.id,
          tasks: [t.id],
          dish: t.dish,
          line: t.line,
          part: t.part,
          at: D + best.get(t),
          hands: t.hands,
          free: t.free,
          heats: t.heats,
          temp: t.temp,
          late: t.late,
          ...more,
        };
      for (const v of t.v) {
        if (v !== "plate" && !t.next[v] && !t.full[v]) delete held[gear[t.line + "/" + v]];
        else if (v !== "plate" && t.s.from === v && t.s.to !== v && !t.s.keep && !t.next[v]) {
          delete held[gear[t.line + "/" + v]];
        }
      }
      steps.push(out);
      return out;
    };

    /* one after the other, with the breaks said out loud */
    let cursor = live ? st.now : order.length ? D + best.get(order[0]) : D;
    const skip = new Set(), breaks = [];
    const pause = (until, need = until) => {
      const min = until - cursor;
      if (min < .7 || (min < 2.5 && need <= cursor + .4)) return;
      const s = {
        do: "rest",
        food: [],
        to: null,
        from: null,
        text: "",
        how: "",
        min,
        at: cursor,
        hands: min,
        free: 0,
        tasks: [],
        line: -1,
      };
      breaks.push(s);
      steps.push(s);
      cursor = until;
    };
    const ran = {},
      ready = (t) =>
        Math.max(
          ...t.pre.map(([p, hard]) => !hard ? 0 : ran[p.id] ?? (p.todo ? 0 : st.running[p.id] || 0)),
          0,
        );
    let hot = null;
    for (let i = 0; i < order.length; i++) {
      const t = order[i];
      if (skip.has(t)) continue;
      const a = D + best.get(t);
      if (t.heats === "oven") {
        if (hot && Math.abs(hot - t.temp) <= 25) {
          const f = steps.findLast((s) => s.heats === "oven") || steps[steps.length - 1];
          if (f) f.tasks.push(t.id);
          else st.done.add(t.id);
          continue;
        }
        if (hot || st.oven && Math.abs(st.oven - t.temp) > 25) {
          t.s = {
            ...t.s,
            text: `${(hot || st.oven) < t.temp ? "Höj" : "Sänk"} ugnen till ${t.temp} grader.`,
          };
        }
        hot = t.temp;
      }
      pause(a, ready(t));
      if (t.free && !t.heats) {
        const n = order.slice(i + 1).find((x) => !skip.has(x)),
          end = a + t.hands + t.free,
          idle = (n ? D + best.get(n) : t.late ? -1e9 : D) >= end - .3 && !(t.late && !n);
        const s = put(t, { bg: !idle });
        s.at = cursor;
        ran[t.id] = cursor + t.hands + t.free;
        cursor += t.hands;
        if (idle) {
          s.hands = t.hands + t.free;
          s.free = 0;
          cursor = s.at + s.hands;
          if (n && n.takes === t) {
            s.tasks.push(n.id);
            skip.add(n);
          }
        }
      } else {
        const s = put(t);
        s.at = cursor;
        ran[t.id] = cursor + t.hands + t.free;
        cursor += t.hands;
      }
    }
    pause(
      D,
      Math.max(
        0,
        ...all.filter((t) => t.free && !t.heats && !t.late).map((t) =>
          ran[t.id] ?? (t.todo ? D + best.get(t) + t.hands + t.free : st.running[t.id] || 0)
        ),
      ),
    );
    const kinds = ["duka", "diska", "sitt"].filter((k) => !st.rests.includes(k)),
      words = {
        duka: ["Duka bordet.", "plate"],
        diska: ["Diska det du är klar med.", "bowl"],
        sitt: ["Sätt dig en stund.", "coffee"],
      };
    breaks.forEach((s, i) => {
      const lastOne = i === breaks.length - 1;
      s.rest = s.min >= 25
        ? "sitt"
        : lastOne && kinds.includes("duka")
        ? "duka"
        : kinds.includes("diska") && !breaks.slice(0, i).some((b) => b.rest === "diska") && (live || i)
        ? "diska"
        : "sitt";
      s.text = s.min < 3 ? "Andas. Snart är det dags." : words[s.rest][0];
    });
    const nth = {}, of = {}, group = (t) => ids.length > 1 ? t.line : t.part;
    for (const t of all) nth[t.id] = of[group(t)] = (of[group(t)] || 0) + 1;
    for (const s of steps) {
      if (s.task) {
        s.nth = nth[s.task];
        s.of = of[group(s)];
      }
    }
    const all0 = dishes[ids[0]];
    steps.push({
      do: "serve",
      food: [],
      to: "plate",
      from: null,
      text: ids.length > 1 ? "Lägg upp allt och bär ut." : "Lägg upp och bär ut.",
      how: ids.map((i) => dishes[i]).filter((d) => !d.late).map((d) => T.short(d)).join(", "),
      tasks: [],
      dish: ids[0],
      line: 0,
      part: 0,
      nth: 0,
      at: D,
      hands: 1,
      free: 0,
    });
    if (ids.length === 1) steps[steps.length - 1].how = all0.name;
    return {
      ids,
      steps,
      eat: D,
      wish: st.eat,
      start: steps[0].at,
      order: order.map((t) => t.id),
      gear,
      cost: cheap,
      tasks: all.map((t) => ({
        id: t.id,
        line: t.line,
        dish: t.dish,
        at: !t.todo ? null : ran[t.id] === undefined ? D + best.get(t) : ran[t.id] - t.hands - t.free,
        hands: t.hands,
        free: t.free,
        late: t.late,
        heats: t.heats,
        takes: t.takes && t.takes.id,
        v: t.v,
        pre: t.pre.map(([p, h]) => [p.id, h]),
        temp: t.temp,
      })),
    };
  };
  // When a dinner is eaten unless someone says otherwise.
  const SIX = 18 * 60;
  // A new plan, for a dinner that hasn't started: at six, or as soon as it can be, or when you say.
  // A break of `min` minutes, before the first step.
  T.pause = (min, text) => ({
    do: "rest",
    food: [],
    to: null,
    from: null,
    text,
    how: "",
    rest: "sitt",
    min,
    at: T.today,
    hands: min,
    free: 0,
    tasks: [],
    line: -1,
  });
  T.dinner = (ids, eat) => {
    const p = T.weave(ids, { eat: 0 }),
      span = -p.start,
      soon = Math.ceil((T.today + span + 3) / 5) * 5,
      when = Math.max(eat || SIX, soon);
    return T.shift({ ...p, eat: 0, span, soon }, when);
  };
  T.shift = (p, eat) => {
    const d = eat - p.eat, mv = (x) => x.at === null ? x : { ...x, at: x.at + d };
    return { ...p, eat, wish: eat, start: p.start + d, steps: p.steps.map(mv), tasks: p.tasks.map(mv) };
  };
}
