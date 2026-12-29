// life_anim.js — 13.1 animations for "Algorithms to Live By".
// Every chapter has two hosts: <div class="la-host" data-kind="flow" data-spec="{…}"> (the general principle,
// a step-by-step flow diagram) and <div class="la-host" data-kind="scene" data-scene="stop|bandit|…"> (the chapter's
// own algorithm, simulated and drawn frame by frame). Both share one player: ⏮ ◀ ▶ ▶| scrubber, speed, narration.
(function () {
  "use strict";
  var NS = "http://www.w3.org/2000/svg";
  var C = { ind: "#4F46E5", indL: "#A5B4FC", indXL: "#E0E7FF", grn: "#10B981", grnL: "#D1FAE5", amb: "#F59E0B", ambL: "#FEF3C7",
            red: "#EF4444", redL: "#FEE2E2", sl: "#334155", sl2: "#64748B", sl3: "#94A3B8", sl4: "#CBD5E1", sl5: "#E2E8F0", bg: "#F8FAFC", ink: "#0F172A" };

  function rng(seed) { var a = seed >>> 0; return function () { a |= 0; a = a + 0x6D2B79F5 | 0; var t = Math.imul(a ^ a >>> 15, 1 | a);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
  function gauss(r) { var u = 0, v = 0; while (!u) u = r(); while (!v) v = r(); return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v); }
  function fmt(x, d) { return (+x).toFixed(d === undefined ? 2 : d); }

  // ── retained-mode SVG: elements keyed, updated each frame; untouched ones fade out ─────────────────────────
  function Scene(svg) { this.svg = svg; this.m = {}; this.t = {}; }
  Scene.prototype.begin = function () { this.t = {}; };
  Scene.prototype.layer = function (key) { return this.el(key, "g", {}); };
  Scene.prototype.el = function (key, tag, a, parent) {
    var e = this.m[key];
    if (!e) { e = document.createElementNS(NS, tag); e.setAttribute("data-k", key);
      (parent ? this.m[parent] : this.svg).appendChild(e); this.m[key] = e;
      if (a && (a.tx !== undefined || a.tf)) { e.style.transition = "none"; } }
    this.t[key] = 1; a = a || {};
    for (var k in a) { var v = a[k];
      if (k === "text") e.textContent = v;
      else if (k === "tx" || k === "ty") continue;
      else if (k === "tf") e.style.transform = v;
      else if (k === "d") { e.setAttribute("d", v); e.style.d = "path('" + v + "')"; }
      else if (k === "fill" || k === "stroke" || k === "op") e.style[k === "op" ? "opacity" : k] = v;
      else e.setAttribute(k, v); }
    if (a.tx !== undefined) e.style.transform = "translate(" + a.tx + "px," + (a.ty || 0) + "px)" + (a.rot ? " rotate(" + a.rot + "deg)" : "");
    if (a.op === undefined) e.style.opacity = 1;
    if (e.style.transition === "none") { void e.getBoundingClientRect(); var ee = e; requestAnimationFrame(function () { ee.style.transition = ""; }); }
    return e;
  };
  Scene.prototype.end = function () { for (var k in this.m) if (!this.t[k]) this.m[k].style.opacity = 0; };
  // helpers
  Scene.prototype.rect = function (k, x, y, w, h, fill, extra, p) { var a = { x: x, y: y, width: Math.max(0, w), height: Math.max(0, h), fill: fill, rx: 6 }; for (var q in extra || {}) a[q] = extra[q]; return this.el(k, "rect", a, p); };
  Scene.prototype.text = function (k, x, y, s, extra, p) { var a = { x: x, y: y, text: s, "font-size": 13, fill: C.sl, "text-anchor": "middle", "font-family": "Inter, system-ui, sans-serif" }; for (var q in extra || {}) a[q] = extra[q]; return this.el(k, "text", a, p); };
  Scene.prototype.line = function (k, x1, y1, x2, y2, stroke, extra, p) { var a = { d: "M" + x1 + " " + y1 + " L" + x2 + " " + y2, stroke: stroke, fill: "none", "stroke-width": 2 }; for (var q in extra || {}) a[q] = extra[q]; return this.el(k, "path", a, p); };

  // ── player ───────────────────────────────────────────────────────────────────────────────────────────────
  function Player(host, frames, draw, opt) {
    opt = opt || {};
    host.innerHTML = '<div class="la-stage"><svg class="la-svg" viewBox="0 0 720 ' + (opt.h || 340) + '" preserveAspectRatio="xMidYMid meet">' +
      '<defs><marker id="la-ar-' + host.id + '" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="' + C.sl3 + '"/></marker>' +
      '<marker id="la-arA-' + host.id + '" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="' + C.ind + '"/></marker>' +
      '<marker id="la-arR-' + host.id + '" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="' + C.red + '"/></marker></defs></svg></div>' +
      '<div class="la-narr"></div><div class="la-bar">' +
      '<button type="button" class="la-btn" data-a="first" title="Start">⏮</button><button type="button" class="la-btn" data-a="prev" title="Previous step">◀</button>' +
      '<button type="button" class="la-btn la-play" data-a="play" title="Play / pause">▶ Play</button><button type="button" class="la-btn" data-a="next" title="Next step">▶|</button>' +
      '<input type="range" class="la-range" min="0" max="' + (frames.length - 1) + '" value="0">' +
      '<select class="la-speed"><option value="1800">slow</option><option value="1100" selected>normal</option><option value="550">fast</option></select>' +
      '<span class="la-count"></span></div>';
    var svg = host.querySelector("svg"), S = new Scene(svg), P = { i: 0, timer: null };
    S.mk = { arrow: "url(#la-ar-" + host.id + ")", arrowA: "url(#la-arA-" + host.id + ")", arrowR: "url(#la-arR-" + host.id + ")" };
    if (opt.setup) opt.setup(S);
    var narr = host.querySelector(".la-narr"), range = host.querySelector(".la-range"), cnt = host.querySelector(".la-count"), speed = host.querySelector(".la-speed"), pb = host.querySelector(".la-play");
    function setT() { host.style.setProperty("--la-t", Math.round(+speed.value * 0.5) + "ms"); }
    function go(i) { i = Math.max(0, Math.min(frames.length - 1, i)); P.i = i; S.begin(); draw(S, frames[i], i, frames); S.end();
      narr.innerHTML = frames[i].text || ""; range.value = i; cnt.textContent = "step " + (i + 1) + " / " + frames.length; }
    function stop() { if (P.timer) clearInterval(P.timer); P.timer = null; pb.textContent = "▶ Play"; }
    function play() { if (P.i >= frames.length - 1) go(0); setT(); P.timer = setInterval(function () { if (P.i >= frames.length - 1) { stop(); return; } go(P.i + 1); }, +speed.value); pb.textContent = "⏸ Pause"; }
    host.querySelectorAll(".la-btn").forEach(function (b) { b.addEventListener("click", function () { var a = b.getAttribute("data-a");
      if (a === "play") { P.timer ? stop() : play(); } else { stop(); go(a === "first" ? 0 : a === "prev" ? P.i - 1 : P.i + 1); } }); });
    range.addEventListener("input", function () { stop(); go(+range.value); });
    speed.addEventListener("change", function () { setT(); if (P.timer) { stop(); play(); } });
    setT(); go(0);
  }

  // ── 1. general-principle flow diagrams ───────────────────────────────────────────────────────────────────
  function flow(host, spec) {
    var W = 168, H = 58, nodes = {}; spec.nodes.forEach(function (n) { nodes[n[0]] = { x: n[2], y: n[3], label: n[1] }; });
    var frames = spec.steps.map(function (s, i) { var done = {}; for (var k = 0; k < i; k++) spec.steps[k].on.forEach(function (id) { done[id] = 1; });
      return { on: s.on, done: done, text: "<b>" + (i + 1) + ".</b> " + s.text, chip: s.chip }; });
    function edgePts(a, b) { var A = nodes[a], B = nodes[b], dx = B.x - A.x, dy = B.y - A.y;
      function cut(P, sx, sy) { var tx = Math.abs(sx) < 1e-9 ? 1e9 : (W / 2 + 6) / Math.abs(sx), ty = Math.abs(sy) < 1e-9 ? 1e9 : (H / 2 + 6) / Math.abs(sy), t = Math.min(tx, ty); return [P.x + sx * t, P.y + sy * t]; }
      var L = Math.hypot(dx, dy), ux = dx / L, uy = dy / L, p = cut(A, ux, uy), q = cut(B, -ux, -uy); return [p, q]; }
    Player(host, frames, function (S, f) {
      S.layer("L:edges"); S.layer("L:nodes");
      spec.edges.forEach(function (e, k) { var pq = edgePts(e[0], e[1]), act = f.on.indexOf(e[1]) >= 0 && (f.done[e[0]] || f.on.indexOf(e[0]) >= 0);
        var d = e[2] ? "M" + pq[0][0] + " " + pq[0][1] + " Q" + ((pq[0][0] + pq[1][0]) / 2 + e[2]) + " " + ((pq[0][1] + pq[1][1]) / 2 + e[2]) + " " + pq[1][0] + " " + pq[1][1] : "M" + pq[0][0] + " " + pq[0][1] + " L" + pq[1][0] + " " + pq[1][1];
        S.el("e" + k, "path", { d: d, stroke: act ? C.ind : C.sl4, fill: "none", "stroke-width": act ? 3 : 2, "marker-end": act ? S.mk.arrowA : S.mk.arrow }, "L:edges");
        if (e[3]) S.text("el" + k, (pq[0][0] + pq[1][0]) / 2 + (e[2] || 0) / 2, (pq[0][1] + pq[1][1]) / 2 + (e[2] || 0) / 2 - 6, e[3], { "font-size": 11, fill: act ? C.ind : C.sl2, "font-weight": 700 }, "L:edges"); });
      Object.keys(nodes).forEach(function (id) { var n = nodes[id], on = f.on.indexOf(id) >= 0, dn = !on && f.done[id];
        S.rect("n" + id, n.x - W / 2, n.y - H / 2, W, H, on ? C.ind : dn ? C.grnL : "#fff", { stroke: on ? C.ind : dn ? C.grn : C.sl4, "stroke-width": on ? 3 : 1.5, rx: 12 }, "L:nodes");
        var lines = n.label.split("\n"); lines.forEach(function (ln, j) { S.text("t" + id + j, n.x, n.y + 5 + (j - (lines.length - 1) / 2) * 16, ln, { fill: on ? "#fff" : C.ink, "font-weight": j === 0 ? 800 : 500, "font-size": j === 0 ? 13 : 11.5 }, "L:nodes"); });
        if (dn) S.text("ck" + id, n.x + W / 2 - 12, n.y - H / 2 + 15, "✓", { fill: C.grn, "font-weight": 900 }, "L:nodes"); });
      var a = nodes[f.on[0]]; S.el("tok", "circle", { r: 9, cx: 0, cy: 0, fill: C.amb, stroke: "#fff", "stroke-width": 3, tx: a.x - W / 2 + 4, ty: a.y - H / 2 + 4 }, "L:nodes");
      if (f.chip) { S.rect("chip", 10, (spec.h || 300) - 34, 700, 28, C.ambL, { stroke: C.amb }); S.text("chipt", 360, (spec.h || 300) - 15, f.chip, { fill: "#92400E", "font-weight": 700 }); }
    }, { h: spec.h || 300 });
  }

  // ── 2. chapter scenes ────────────────────────────────────────────────────────────────────────────────────
  var SCENES = {};

  SCENES.stop = function (host) {             // secretary problem: look 37 %, then leap
    var n = 16, r = Math.round(n / Math.E), R = rng(20), v = []; for (var i = 1; i <= n; i++) v.push(i);
    for (i = n - 1; i > 0; i--) { var j = Math.floor(R() * (i + 1)), t = v[i]; v[i] = v[j]; v[j] = t; }
    var F = [{ rev: 0, best: 0, hired: -1, text: "16 candidates will arrive in random order. Each card is face down until the interview. The shaded zone is the <b>look phase</b>: the first 37% (6 of 16), whom we reject whatever happens and only use to set a standard." }];
    var best = 0, hired = -1;
    for (i = 0; i < n; i++) {
      if (i < r) { best = Math.max(best, v[i]); F.push({ rev: i + 1, best: best, hired: -1, text: "Look phase, candidate " + (i + 1) + ": quality <b>" + v[i] + "</b>. Reject, but remember it. Standard so far = best seen = <b>" + best + "</b>." }); }
      else if (v[i] > best) { hired = i; F.push({ rev: i + 1, best: best, hired: i, text: "Leap phase, candidate " + (i + 1) + ": quality <b>" + v[i] + "</b> beats the standard " + best + ". <b>Hire on the spot</b> and stop searching." }); break; }
      else F.push({ rev: i + 1, best: best, hired: -1, text: "Leap phase, candidate " + (i + 1) + ": quality " + v[i] + " is below the standard " + best + ". Reject and keep going." });
    }
    var bi = v.indexOf(n);
    F.push({ rev: n, best: best, hired: hired, all: 1, text: "Revealing everyone. The best candidate (" + n + ") was number " + (bi + 1) + (hired === bi ? ": <b>we hired the very best</b>." : bi < r ? ": unluckily in the look phase, so no one could beat the standard until the end." : ": we stopped earlier on someone good but not the best.") + " Over many random orders this rule hires the best about 37% of the time, more than any other rule." });
    Player(host, F, function (S, f) {
      var cw = 41, x0 = 32, base = 292, hs = 13.5;
      S.rect("look", x0 - 4, 26, r * cw, 276, C.bg, { stroke: C.sl5, rx: 10 }); S.text("lookt", x0 - 4 + r * cw / 2, 44, "LOOK  (reject all, learn)", { "font-weight": 800, fill: C.sl2, "font-size": 12 });
      S.rect("leap", x0 - 4 + r * cw + 4, 26, (n - r) * cw - 4, 276, "#EEF2FF", { stroke: C.indXL, rx: 10 }); S.text("leapt", x0 + r * cw + (n - r) * cw / 2, 44, "LEAP  (take the first one better than the standard)", { "font-weight": 800, fill: C.ind, "font-size": 12 });
      for (var i = 0; i < n; i++) { var x = x0 + i * cw, shown = i < f.rev, h = v[i] * hs;
        if (shown) { var col = i === f.hired ? C.grn : i < r ? C.sl3 : C.indL; if (f.all && i >= f.rev) col = C.sl4;
          S.rect("c" + i, x, base - h, cw - 7, h, col, { stroke: f.all && v[i] === n ? C.amb : "none", "stroke-width": 3 }); S.text("cv" + i, x + (cw - 7) / 2, base - h - 6, v[i], { "font-weight": 800, fill: C.ink }); }
        else { S.rect("c" + i, x, base - 44, cw - 7, 44, C.sl, {}); S.text("cv" + i, x + (cw - 7) / 2, base - 16, "?", { fill: "#fff", "font-weight": 800 }); }
        S.text("ci" + i, x + (cw - 7) / 2, base + 16, "#" + (i + 1), { "font-size": 10.5, fill: C.sl2 }); }
      if (f.best) { var y = base - f.best * hs; S.line("thr", x0 - 4, y, x0 + n * cw, y, C.amb, { "stroke-dasharray": "6 5", "stroke-width": 2.5 }); S.text("thrt", x0 + n * cw - 4, y - 6, "standard = " + f.best, { "text-anchor": "end", fill: "#B45309", "font-weight": 800, "font-size": 12 }); }
      if (f.hired >= 0) S.text("hire", x0 + f.hired * cw + (cw - 7) / 2, base - v[f.hired] * hs - 24, "HIRED", { fill: C.grn, "font-weight": 900 });
    });
  };

  SCENES.bandit = function (host) {           // UCB1 on three slot machines
    var p = [0.35, 0.55, 0.75], K = 3, T = 34, R = rng(5), n = [0, 0, 0], s = [0, 0, 0], F = [], names = ["A", "B", "C"];
    F.push({ n: n.slice(), s: s.slice(), a: -1, text: "Three slot machines with <b>unknown</b> payout rates. Each pull either explores (learns) or exploits (uses the best so far). <b>UCB</b> scores each machine by its average payout plus a bonus that is big when we have tried it rarely, and plays the highest score: optimism about the unknown." });
    for (var t = 1; t <= T; t++) {
      var u = [], a;
      for (var k = 0; k < K; k++) u.push(n[k] ? s[k] / n[k] + Math.sqrt(2 * Math.log(t) / n[k]) : Infinity);
      a = 0; for (k = 1; k < K; k++) if (u[k] > u[a]) a = k;
      var win = R() < p[a] ? 1 : 0; n[a]++; s[a] += win;
      var why = isFinite(u[a]) ? "UCB scores " + names.map(function (nm, k) { return nm + " " + fmt(u[k]); }).join(", ") + " → pull <b>" + names[a] + "</b>." : "Machine " + names[a] + " has never been tried, so its score is infinite: try it.";
      F.push({ n: n.slice(), s: s.slice(), a: a, win: win, u: u, t: t, text: "Pull " + t + ": " + why + " It pays <b>" + (win ? "1" : "0") + "</b>." + (t > 12 ? " Bonuses shrink as counts grow, so play settles on the best machine while still checking the others now and then." : "") });
    }
    F.push({ n: n, s: s, a: -1, reveal: 1, text: "True rates revealed (dashed): " + p.map(function (q, k) { return names[k] + " " + q; }).join(", ") + ". UCB pulled them " + n.join(" / ") + " times: most effort went to the best machine, and the regret (payouts lost) grows only like log t." });
    Player(host, F, function (S, f) {
      for (var k = 0; k < K; k++) { var cx = 120 + k * 240, on = f.a === k;
        S.rect("m" + k, cx - 62, 22, 124, 92, on ? C.ind : C.sl, { rx: 14 }); S.text("mn" + k, cx, 44, "Machine " + names[k], { fill: "#fff", "font-weight": 800 });
        S.rect("w" + k, cx - 40, 54, 80, 44, on ? (f.win ? C.grnL : C.redL) : "#1E293B", { rx: 8 });
        S.text("wt" + k, cx, 84, on ? (f.win ? "★ +1" : "✗ 0") : "· · ·", { fill: on ? (f.win ? "#065F46" : "#991B1B") : C.sl3, "font-weight": 900, "font-size": 18 });
        S.el("lv" + k, "path", { d: "M0 0 L0 -46", stroke: C.sl2, "stroke-width": 5, "stroke-linecap": "round", fill: "none", tx: cx + 70, ty: 96, rot: on ? 55 : 0 });
        S.el("lb" + k, "circle", { cx: 0, cy: -46, r: 8, fill: C.red, tx: cx + 70, ty: 96, rot: on ? 55 : 0 });
        var base = 296, sc = 100, mean = f.n[k] ? f.s[k] / f.n[k] : 0, bon = f.n[k] && f.t ? Math.sqrt(2 * Math.log(Math.max(f.t, 2)) / f.n[k]) : 0;
        S.rect("bar" + k, cx - 30, base - mean * sc, 60, mean * sc, on ? C.ind : C.indL, { rx: 4 });
        var top = Math.min(1.3, mean + bon); if (f.n[k]) { S.line("wh" + k, cx, base - mean * sc, cx, base - top * sc, C.amb, { "stroke-width": 3 }); S.line("wc" + k, cx - 12, base - top * sc, cx + 12, base - top * sc, C.amb, { "stroke-width": 3 }); }
        S.text("bt" + k, cx, base + 0 - 4 - Math.max(mean, top) * sc - 6, f.n[k] ? "avg " + fmt(mean) + (bon ? "  + bonus " + fmt(bon) : "") : "untried", { "font-size": 11.5, fill: C.sl, "font-weight": 700 });
        S.text("cnt" + k, cx, base + 17, "pulled " + f.n[k] + "×", { "font-size": 12, fill: C.sl2 });
        if (f.reveal) S.line("tp" + k, cx - 44, base - p[k] * sc, cx + 44, base - p[k] * sc, C.grn, { "stroke-dasharray": "5 4", "stroke-width": 3 }); }
      S.line("base", 40, 296, 680, 296, C.sl4, {}); S.text("leg", 360, 336, "bar = average payout · orange = UCB bonus", { "font-size": 11, fill: C.sl2 });
    }, { h: 340 });
  };

  SCENES.sort = function (host) {             // merge sort with bars that slide between lanes
    var a = [7, 12, 3, 10, 1, 8, 11, 2, 9, 5, 6, 4], n = a.length, pos = {}, F = [], cmp = 0;
    a.forEach(function (v, i) { pos[v] = { s: i, l: 0 }; });
    function snap(extra) { var c = {}; for (var k in pos) c[k] = { s: pos[k].s, l: pos[k].l }; var f = { pos: c, cmp: cmp }; for (var q in extra) f[q] = extra[q]; F.push(f); }
    snap({ text: "Merge sort on 12 values. Divide the list in halves until each piece has one item, then <b>merge</b> sorted pieces: repeatedly compare the two front items and take the smaller. The book's point: this costs about n log₂ n comparisons, far fewer than comparing everything with everything." });
    function ms(lo, hi, d) { if (lo >= hi) return; var mid = (lo + hi) >> 1;
      snap({ lo: lo, hi: hi, text: "Split positions " + (lo + 1) + "–" + (hi + 1) + " into " + (lo + 1) + "–" + (mid + 1) + " and " + (mid + 2) + "–" + (hi + 1) + " (depth " + d + ")." });
      ms(lo, mid, d + 1); ms(mid + 1, hi, d + 1);
      var L = a.slice(lo, mid + 1), Rr = a.slice(mid + 1, hi + 1), i = 0, j = 0, k = lo, out = [];
      while (i < L.length && j < Rr.length) { cmp++; var take = L[i] <= Rr[j] ? L[i++] : Rr[j++];
        snap({ lo: lo, hi: hi, hl: [L[Math.min(i, L.length - 1)], Rr[Math.min(j, Rr.length - 1)], take], take: take, text: "Merging " + (lo + 1) + "–" + (hi + 1) + ": compare the two fronts, take <b>" + take + "</b> (comparison " + cmp + ")." });
        pos[take] = { s: k++, l: 1 }; out.push(take); }
      while (i < L.length) { pos[L[i]] = { s: k++, l: 1 }; out.push(L[i++]); }
      while (j < Rr.length) { pos[Rr[j]] = { s: k++, l: 1 }; out.push(Rr[j++]); }
      snap({ lo: lo, hi: hi, text: "One side is empty, so the rest is copied without comparing." });
      for (var q = 0; q < out.length; q++) { a[lo + q] = out[q]; pos[out[q]] = { s: lo + q, l: 0 }; }
      snap({ lo: lo, hi: hi, sorted: 1, text: "Positions " + (lo + 1) + "–" + (hi + 1) + " are now sorted and move back up." }); }
    ms(0, n - 1, 0);
    snap({ done: 1, text: "Sorted with <b>" + cmp + "</b> comparisons. Comparing every pair (bubble sort) would take " + (n * (n - 1) / 2) + "; the theoretical minimum is ⌈log₂ 12!⌉ = 29. For a big pile, the gap between n² and n log n is the difference between hours and minutes." });
    Player(host, F, function (S, f) {
      var w = 52, x0 = 48, b0 = 152, b1 = 322, hs = 9.5;
      S.layer("L:bg"); S.layer("L:fg");
      if (f.lo !== undefined) S.rect("rng", x0 + f.lo * w - 4, 18, (f.hi - f.lo + 1) * w, b1 - 10, f.sorted ? C.grnL : "#EEF2FF", { stroke: f.sorted ? C.grn : C.indXL, rx: 10 }, "L:bg");
      S.text("l0", 22, 140, "list", { "font-size": 11, fill: C.sl2, transform: "rotate(-90 22 140)" }, "L:bg"); S.text("l1", 22, 300, "merge", { "font-size": 11, fill: C.sl2, transform: "rotate(-90 22 300)" }, "L:bg");
      S.line("ln0", x0 - 6, b0, x0 + n * w, b0, C.sl4, {}, "L:bg"); S.line("ln1", x0 - 6, b1, x0 + n * w, b1, C.sl4, {}, "L:bg");
      for (var v in f.pos) { var P = f.pos[v], x = x0 + P.s * w, y = P.l ? b1 : b0, h = v * hs, hl = f.hl && f.hl.indexOf(+v) >= 0;
        var col = f.done ? C.grn : +v === f.take ? C.amb : hl ? C.ind : P.l ? C.indL : C.sl3;
        S.el("g" + v, "g", { tx: x, ty: y }, "L:fg");
        S.rect("b" + v, 0, -h, w - 10, h, col, { rx: 5 }, "g" + v); S.text("t" + v, (w - 10) / 2, -h - 5, v, { "font-weight": 800, fill: C.ink, "font-size": 12 }, "g" + v); }
      S.text("cmp", 700, 30, "comparisons: " + f.cmp, { "text-anchor": "end", "font-weight": 800, fill: C.ind }, "L:fg");
    });
  };

  SCENES.cache = function (host) {            // LRU cache between fast slots and slow memory
    var items = "ABCDEF".split(""), req = "ABCADABEABCDAE".split(""), k = 3, slot = [null, null, null], last = {}, F = [], hits = 0, miss = 0, hist = [];
    function snap(x) { var f = { slot: slot.slice(), last: JSON.parse(JSON.stringify(last)), hits: hits, miss: miss, hist: hist.slice() }; for (var q in x) f[q] = x[q]; F.push(f); }
    snap({ t: -1, text: "A desk (fast cache, 3 spots) in front of a cupboard (slow memory). Requests arrive along the top. When the desk is full and something new is needed, <b>Least Recently Used</b> sends back whatever has gone longest without use; the small number under each item is when it was last used." });
    req.forEach(function (x, t) { var i = slot.indexOf(x);
      if (i >= 0) { hits++; last[x] = t; hist.push(1); snap({ t: t, cur: x, hit: 1, text: "Request " + (t + 1) + ": <b>" + x + "</b> is already on the desk: a <b>hit</b>, instant. Its last-used time becomes " + (t + 1) + "." }); return; }
      miss++; hist.push(0);
      var e = slot.indexOf(null);
      if (e >= 0) { slot[e] = x; last[x] = t; snap({ t: t, cur: x, text: "Request " + (t + 1) + ": <b>" + x + "</b> is not on the desk (a miss). There is a free spot, so fetch it from the cupboard." }); return; }
      var v = 0; for (var q = 1; q < k; q++) if (last[slot[q]] < last[slot[v]]) v = q;
      var vic = slot[v];
      snap({ t: t, cur: x, vic: vic, text: "Request " + (t + 1) + ": <b>" + x + "</b> is a miss and the desk is full. The least recently used item is <b>" + vic + "</b> (last used at " + (last[vic] + 1) + "), so it goes back." });
      slot[v] = x; last[x] = t; snap({ t: t, cur: x, text: "<b>" + vic + "</b> returns to the cupboard and <b>" + x + "</b> takes its spot." }); });
    // Belady for comparison
    var bs = [], bm = 0; req.forEach(function (x, t) { if (bs.indexOf(x) >= 0) return; bm++; if (bs.length < k) { bs.push(x); return; }
      var far = -1, fi = 0; bs.forEach(function (y, j) { var nx = req.indexOf(y, t + 1); nx = nx < 0 ? 1e9 : nx; if (nx > far) { far = nx; fi = j; } }); bs[fi] = x; });
    snap({ t: req.length, text: "Done: <b>" + hits + " hits, " + miss + " misses</b> with LRU. Belady's clairvoyant rule (evict whatever is needed furthest in the future) would miss " + bm + " times; LRU gets close without seeing the future. This is the authors' case for the pile on your desk: put what you just used on top." });
    Player(host, F, function (S, f) {
      req.forEach(function (x, t) { var c = t === f.t ? C.amb : t < f.t || f.t >= req.length ? (f.hist[t] ? C.grnL : C.redL) : C.sl5;
        S.rect("r" + t, 34 + t * 47, 16, 38, 30, c, { stroke: t === f.t ? "#B45309" : "none", "stroke-width": 2 }); S.text("rt" + t, 53 + t * 47, 36, x, { "font-weight": 800, fill: C.ink }); });
      S.rect("desk", 210, 82, 300, 104, "#EEF2FF", { stroke: C.indL, rx: 14 }); S.text("deskt", 360, 202, "DESK: fast cache (3 spots)", { "font-weight": 800, fill: C.ind, "font-size": 12 });
      S.rect("cup", 40, 226, 640, 94, C.bg, { stroke: C.sl4, rx: 14 }); S.text("cupt", 360, 336, "CUPBOARD: slow memory", { "font-weight": 800, fill: C.sl2, "font-size": 12 });
      for (var q = 0; q < k; q++) S.rect("sl" + q, 228 + q * 96, 96, 72, 72, "#fff", { stroke: C.sl4, "stroke-dasharray": "5 4", rx: 10 });
      items.forEach(function (x, i) { var si = f.slot.indexOf(x), X = si >= 0 ? 228 + si * 96 : 84 + i * 100, Y = si >= 0 ? 96 : 238;
        var col = x === f.vic ? C.red : x === f.cur ? (f.hit ? C.grn : C.amb) : si >= 0 ? C.ind : C.sl3;
        S.el("i" + x, "g", { tx: X, ty: Y }); S.rect("ib" + x, 0, 0, 72, 72, col, { rx: 12 }, "i" + x); S.text("it" + x, 36, 46, x, { fill: "#fff", "font-weight": 900, "font-size": 26 }, "i" + x);
        if (si >= 0) S.text("iu" + x, 36, 66, "used " + (f.last[x] + 1), { fill: "#fff", "font-size": 10.5 }, "i" + x); else S.text("iu" + x, 36, 66, "", {}, "i" + x); });
      S.text("score", 700, 120, "hits " + f.hits, { "text-anchor": "end", fill: C.grn, "font-weight": 800 }); S.text("score2", 700, 142, "misses " + f.miss, { "text-anchor": "end", fill: C.red, "font-weight": 800 });
    });
  };

  SCENES.sched = function (host) {            // Moore–Hodgson: fewest late tasks
    var tasks = [["A", 2, 3], ["B", 3, 6], ["C", 1, 6], ["D", 4, 9], ["E", 2, 9], ["F", 3, 10], ["G", 2, 12]].map(function (t) { return { n: t[0], p: t[1], d: t[2] }; });
    var on = [], late = [], F = [], sc = 34, x0 = 54;
    function snap(x) { var f = { on: on.slice(), late: late.slice() }; for (var q in x) f[q] = x[q]; F.push(f); }
    snap({ text: "Seven tasks, each with a length and a due date, already sorted by <b>due date</b>. Goal: as few late tasks as possible. <b>Moore's algorithm</b>: add tasks in due-date order; whenever the newest one would finish late, drop the <b>longest</b> task scheduled so far to the end." });
    tasks.forEach(function (t) { on.push(t.n); var end = 0; on.forEach(function (n) { end += tasks.find(function (q) { return q.n === n; }).p; });
      if (end <= t.d) { snap({ cur: t.n, text: "Add <b>" + t.n + "</b> (length " + t.p + ", due " + t.d + "): it finishes at " + end + ", on time." }); return; }
      snap({ cur: t.n, bad: 1, text: "Add <b>" + t.n + "</b> (length " + t.p + ", due " + t.d + "): it would finish at " + end + ", <b>late</b>." });
      var lg = on[0]; on.forEach(function (n) { if (tasks.find(function (q) { return q.n === n; }).p > tasks.find(function (q) { return q.n === lg; }).p) lg = n; });
      on.splice(on.indexOf(lg), 1); late.push(lg);
      snap({ cur: t.n, moved: lg, text: "Drop the longest scheduled task, <b>" + lg + "</b> (length " + tasks.find(function (q) { return q.n === lg; }).p + "), to the end. Everything after it moves earlier, so the rest are on time again." }); });
    snap({ fin: 1, text: "Final order: " + on.join(" → ") + ", then the late ones " + late.join(", ") + ". Only <b>" + late.length + "</b> tasks are late, the minimum possible. The authors' point: decide what you are minimising (lateness? number of late tasks? total waiting?) and the right order follows." });
    Player(host, F, function (S, f) {
      var tl = 252; S.line("ax", x0, tl + 2, x0 + 19 * sc, tl + 2, C.sl3, {});
      for (var u = 0; u <= 18; u += 2) { S.line("tk" + u, x0 + u * sc, tl + 2, x0 + u * sc, tl + 8, C.sl3, {}); S.text("tn" + u, x0 + u * sc, tl + 22, u, { "font-size": 11, fill: C.sl2 }); }
      S.text("q", 20, 20, "waiting (by due date)", { "text-anchor": "start", "font-size": 11.5, fill: C.sl2, "font-weight": 700 });
      S.text("lb", 470, 110, "dropped: done after, late", { "text-anchor": "start", "font-size": 11.5, fill: C.red, "font-weight": 700 });
      var tEnd = 0, schedEnd = {}; f.on.forEach(function (n) { var t = tasks.find(function (q) { return q.n === n; }); schedEnd[n] = [tEnd, tEnd + t.p]; tEnd += t.p; });
      var lx = f.fin ? tEnd : null;
      tasks.forEach(function (t, i) { var X, Y, col = C.sl3;
        if (schedEnd[t.n]) { X = x0 + schedEnd[t.n][0] * sc; Y = tl - 52; col = schedEnd[t.n][1] <= t.d ? C.grn : C.red; if (t.n === f.cur && f.bad) col = C.red; }
        else if (f.late.indexOf(t.n) >= 0) { var li = f.late.indexOf(t.n);
          if (f.fin) { var st = tEnd; for (var q = 0; q < li; q++) st += tasks.find(function (z) { return z.n === f.late[q]; }).p; X = x0 + st * sc; Y = tl - 52; } else { X = 470 + li * 120; Y = 124; } col = C.amb; }
        else { X = 20; for (var z = 0; z < i; z++) X += tasks[z].p * sc + 6; Y = 28; }
        S.el("tk_" + t.n, "g", { tx: X, ty: Y }); S.rect("tb" + t.n, 0, 0, t.p * sc - 4, 46, col, { stroke: t.n === f.cur ? C.ink : "none", "stroke-width": 2.5 }, "tk_" + t.n);
        S.text("tt" + t.n, (t.p * sc - 4) / 2, 20, t.n, { fill: "#fff", "font-weight": 900 }, "tk_" + t.n); S.text("ts" + t.n, (t.p * sc - 4) / 2, 37, t.p + "h · due " + t.d, { fill: "#fff", "font-size": 9.5 }, "tk_" + t.n); });
      if (f.cur && !f.fin) { var ct = tasks.find(function (q) { return q.n === f.cur; }); S.line("due", x0 + ct.d * sc, tl - 70, x0 + ct.d * sc, tl + 4, C.red, { "stroke-dasharray": "4 3", "stroke-width": 2.5 }); S.text("duet", x0 + ct.d * sc, tl - 76, "due " + ct.d, { fill: C.red, "font-weight": 800, "font-size": 11.5 }); }
    });
  };

  SCENES.bayes = function (host) {            // posterior predictions under three priors
    var TM = 2000;
    function pri(kind, T) { return kind === "pow" ? 1 / T : kind === "norm" ? Math.exp(-Math.pow((T - 76) / 13, 2) / 2) : T * Math.exp(-T / 30); }
    function post(kind, t) { var w = [], s = 0; for (var T = 1; T <= TM; T++) { var x = T >= t ? pri(kind, T) / T : 0; w.push(x); s += x; }
      var c = 0, med = t; for (T = 1; T <= TM; T++) { c += w[T - 1]; if (c >= s / 2) { med = T; break; } } return { w: w, med: med }; }
    var names = { pow: "power law (box-office takes, city sizes)", norm: "normal (human lifespans)", erl: "Erlang / memoryless (waiting for a call back)" };
    var rule = { pow: "multiplicative rule: about 2 × t", norm: "average rule: stay near the average (≈ 76)", erl: "additive rule: about t + 21" };
    var F = [];
    F.push({ k: "pow", t: 0, show: "p", text: "How long will something last, given it has lasted <b>t</b> so far? Bayes's rule combines a <b>prior</b> (what totals are common) with the evidence. First quantity: film takings, which follow a <b>power law</b> (a few huge hits, many small ones)." });
    F.push({ k: "pow", t: 20, show: "pt", text: "We learn a film has made <b>20</b> so far. Totals below 20 are now impossible." });
    F.push({ k: "pow", t: 20, show: "ptl", text: "Likelihood: if the total is T, the chance of catching it at any particular moment is 1/T, so long-lived totals are less likely to be caught early." });
    F.push({ k: "pow", t: 20, show: "ptlq", text: "Posterior = prior × likelihood, kept only for T ≥ 20 (shaded). Its median, the best guess, is <b>" + post("pow", 20).med + "</b>." });
    [8, 45, 80].forEach(function (t) { F.push({ k: "pow", t: t, show: "ptq", text: "Power-law prior, observed t = " + t + ": prediction <b>" + post("pow", t).med + "</b>. The " + rule.pow + " (Gott's Copernican principle)." }); });
    [20, 60, 85, 95].forEach(function (t, i) { F.push({ k: "norm", t: t, show: "ptq", text: (i ? "" : "Now a <b>normal</b> prior, like human lifespans. ") + "Observed age " + t + ": prediction <b>" + post("norm", t).med + "</b>. The " + rule.norm + "; once you are past it, expect only a little more." }); });
    [10, 50, 120].forEach(function (t, i) { F.push({ k: "erl", t: t, show: "ptq", text: (i ? "" : "Finally a memoryless-style prior, like waiting for someone to call back. ") + "Waited " + t + ": prediction <b>" + post("erl", t).med + "</b>. The " + rule.erl + ", however long you have already waited." }); });
    F.push({ k: "erl", t: 120, show: "ptq", text: "The authors' lessons: our intuitive predictions match these rules surprisingly well (Griffiths and Tenenbaum's experiments), so the key is having <b>accurate priors</b>, which news coverage of rare events can distort." });
    var X = function (T) { return 60 + Math.min(T, 200) / 200 * 620; };
    function curve(fn, mx) { var d = ""; for (var T = 1; T <= 200; T += 2) { var y = 286 - fn(T) / mx * 230; d += (d ? " L" : "M") + X(T).toFixed(1) + " " + y.toFixed(1); } return d; }
    Player(host, F, function (S, f) {
      S.line("ax", 60, 288, 690, 288, C.sl3, {}); for (var T = 0; T <= 200; T += 25) S.text("x" + T, X(T), 306, T, { "font-size": 11, fill: C.sl2 });
      S.text("xt", 375, 330, "total T (" + names[f.k] + ")", { "font-size": 12, fill: C.sl });
      var pm = 0; for (T = 1; T <= 200; T++) pm = Math.max(pm, pri(f.k, T));
      S.el("prior", "path", { d: curve(function (T) { return pri(f.k, T); }, pm), stroke: C.sl3, "stroke-width": 3, fill: "none" }); S.text("pl", 120, 40, "prior", { fill: C.sl2, "font-weight": 800 });
      if (f.show.indexOf("t") >= 0) { S.line("tl", X(f.t), 40, X(f.t), 288, C.amb, { "stroke-width": 3 }); S.text("tlt", X(f.t) + 6, 54, "seen t = " + f.t, { "text-anchor": "start", fill: "#B45309", "font-weight": 800 }); }
      if (f.show.indexOf("l") >= 0) S.el("lik", "path", { d: curve(function (T) { return T >= f.t ? 1 / T : 0; }, 1 / Math.max(f.t, 1)), stroke: C.sl2, "stroke-dasharray": "5 4", "stroke-width": 2, fill: "none" });
      if (f.show.indexOf("q") >= 0) { var P = post(f.k, f.t), m = 0; for (T = 1; T <= 200; T++) m = Math.max(m, P.w[T - 1]);
        var d = curve(function (T) { return P.w[T - 1]; }, m), area = d + " L" + X(200) + " 286 L" + X(Math.max(f.t, 1)) + " 286 Z";
        S.el("pa", "path", { d: area, fill: "rgba(79,70,229,.16)", stroke: "none" }); S.el("po", "path", { d: d, stroke: C.ind, "stroke-width": 3.5, fill: "none" });
        S.line("med", X(P.med), 60, X(P.med), 288, C.grn, { "stroke-width": 3, "stroke-dasharray": "7 4" });
        S.text("medt", Math.min(X(P.med) + 6, 610), 80, "prediction " + P.med + (P.med > 200 ? " (off chart)" : ""), { "text-anchor": "start", fill: "#047857", "font-weight": 900 });
        S.text("rule", 690, 24, rule[f.k], { "text-anchor": "end", fill: C.ind, "font-weight": 800 }); }
    });
  };

  SCENES.overfit = function (host) {          // polynomial degree vs held-out error
    var R = rng(12), pts = [];
    for (var i = 0; i < 12; i++) { var x = -1 + 2 * i / 11 + (R() - 0.5) * 0.08; pts.push({ x: x, y: Math.sin(2.6 * x) + gauss(R) * 0.25, v: i % 4 === 2 }); }
    var tr = pts.filter(function (p) { return !p.v; }), va = pts.filter(function (p) { return p.v; });
    function fit(deg) { var m = deg + 1, A = [], b = [];
      for (var r = 0; r < m; r++) { A.push([]); for (var c = 0; c < m; c++) { var s = 0; tr.forEach(function (p) { s += Math.pow(p.x, r + c); }); A[r].push(s + (r === c ? 1e-9 : 0)); }
        var sb = 0; tr.forEach(function (p) { sb += Math.pow(p.x, r) * p.y; }); b.push(sb); }
      for (var k = 0; k < m; k++) { var mx = k; for (r = k + 1; r < m; r++) if (Math.abs(A[r][k]) > Math.abs(A[mx][k])) mx = r;
        var t = A[k]; A[k] = A[mx]; A[mx] = t; t = b[k]; b[k] = b[mx]; b[mx] = t;
        for (r = k + 1; r < m; r++) { var q = A[r][k] / A[k][k]; for (c = k; c < m; c++) A[r][c] -= q * A[k][c]; b[r] -= q * b[k]; } }
      var w = new Array(m); for (k = m - 1; k >= 0; k--) { var s2 = b[k]; for (c = k + 1; c < m; c++) s2 -= A[k][c] * w[c]; w[k] = s2 / A[k][k]; }
      return function (x) { var y = 0; for (var k = 0; k < m; k++) y += w[k] * Math.pow(x, k); return y; }; }
    function mse(h, set) { var s = 0; set.forEach(function (p) { s += Math.pow(h(p.x) - p.y, 2); }); return s / set.length; }
    var E = [], F = [];
    F.push({ deg: -1, text: "Twelve noisy measurements of a smooth pattern. The <b>purple</b> points are used to fit a curve; the <b>orange</b> ones are held back to test it (cross-validation). Watch what happens as the curve gets more flexible." });
    for (var d = 0; d <= 8; d++) { var h = fit(d); E.push([mse(h, tr), mse(h, va)]);
      F.push({ deg: d, h: h, E: E.slice(), text: "Degree " + d + ": error on the fitted points <b>" + fmt(E[d][0], 3) + "</b>, on the held-back points <b>" + fmt(E[d][1], 3) + "</b>." + (d >= 6 ? " The curve now bends to hit every purple point, chasing the noise: the test error explodes. This is <b>overfitting</b>." : d <= 1 ? " Too simple: it misses the pattern (underfitting)." : "") }); }
    var best = 0; E.forEach(function (e, i) { if (e[1] < E[best][1]) best = i; });
    F.push({ deg: best, h: fit(best), E: E, best: best, text: "The held-back points pick degree <b>" + best + "</b>: complex enough for the pattern, simple enough to ignore the noise. The authors' advice follows: when data is noisy or the future uncertain, <b>think less</b>; prefer simpler rules, and stop deliberating early." });
    var px = function (x) { return 40 + (x + 1) * 200; }, py = function (y) { return 170 - Math.max(-2.2, Math.min(2.2, y)) * 62; };
    Player(host, F, function (S, f) {
      S.rect("pa", 30, 20, 420, 300, C.bg, { stroke: C.sl5, rx: 10 });
      var td = ""; for (var x = -1; x <= 1.001; x += 0.02) td += (td ? " L" : "M") + px(x).toFixed(1) + " " + py(Math.sin(2.6 * x)).toFixed(1);
      S.el("true", "path", { d: td, stroke: C.grn, "stroke-dasharray": "5 5", "stroke-width": 2, fill: "none" });
      if (f.h) { var cd = ""; for (x = -1; x <= 1.001; x += 0.01) cd += (cd ? " L" : "M") + px(x).toFixed(1) + " " + py(f.h(x)).toFixed(1); S.el("fit", "path", { d: cd, stroke: C.amb, "stroke-width": 3.5, fill: "none" }); }
      pts.forEach(function (p, i) { S.el("p" + i, "circle", { cx: px(p.x), cy: py(p.y), r: 6.5, fill: p.v ? "#fff" : C.ind, stroke: p.v ? C.amb : C.ind, "stroke-width": 3 }); });
      S.text("deg", 240, 44, f.deg >= 0 ? "polynomial degree " + f.deg : "data", { "font-weight": 900, fill: C.ink, "font-size": 15 });
      S.text("et", 590, 34, "error by degree", { "font-weight": 800, fill: C.sl }); S.line("eax", 470, 290, 710, 290, C.sl3, {});
      for (var k = 0; k <= 8; k++) { var bx = 474 + k * 26, e = f.E && f.E[k];
        S.text("ek" + k, bx + 11, 306, k, { "font-size": 11, fill: k === f.best ? C.grn : C.sl2, "font-weight": k === f.best ? 900 : 500 });
        var hh = function (v) { return Math.min(230, Math.sqrt(v / 1.5) * 230); };
        S.rect("et" + k, bx, 290 - (e ? hh(e[0]) : 0), 10, e ? hh(e[0]) : 0, C.ind, { rx: 2 }); S.rect("ev" + k, bx + 11, 290 - (e ? hh(e[1]) : 0), 10, e ? hh(e[1]) : 0, C.amb, { rx: 2 }); }
      S.text("el", 590, 328, "purple: fitted points · orange: held back", { "font-size": 11, fill: C.sl2 });
    });
  };

  SCENES.relax = function (host) {            // TSP: MST relaxation, tree walk, 2-opt
    var R = rng(9), n = 9, P = []; for (var i = 0; i < n; i++) P.push([115 + (i % 3) * 245 + (R() - 0.5) * 150, 62 + Math.floor(i / 3) * 105 + (R() - 0.5) * 60]);
    var D = function (a, b) { return Math.hypot(P[a][0] - P[b][0], P[a][1] - P[b][1]) / 100; };
    var inT = [0], E = [], F = [], mst = 0;
    F.push({ E: [], tour: [], text: "Nine cities. The exact shortest round trip (travelling salesman) is NP-hard. <b>Relaxation</b>: first solve an easier problem by dropping a constraint. Drop \"it must be a single loop\" and you get a <b>minimum spanning tree</b>, easy to find greedily." });
    while (inT.length < n) { var bi = -1, bj = -1, bd = 1e9; inT.forEach(function (a) { for (var b = 0; b < n; b++) if (inT.indexOf(b) < 0 && D(a, b) < bd) { bd = D(a, b); bi = a; bj = b; } });
      inT.push(bj); E.push([bi, bj]); mst += bd; F.push({ E: E.slice(), tour: [], text: "Prim's algorithm: add the shortest edge that reaches a new city (" + fmt(bd) + "). Tree so far: " + fmt(mst) + "." }); }
    F.push({ E: E.slice(), tour: [], text: "The relaxed problem is solved: tree length <b>" + fmt(mst) + "</b>. Any round trip, minus one edge, is a spanning tree, so <b>no tour can be shorter than " + fmt(mst) + "</b>: a lower bound for free." });
    var adj = {}; E.forEach(function (e) { (adj[e[0]] = adj[e[0]] || []).push(e[1]); (adj[e[1]] = adj[e[1]] || []).push(e[0]); });
    var order = [], seen = {}; (function dfs(u) { seen[u] = 1; order.push(u); (adj[u] || []).forEach(function (v) { if (!seen[v]) dfs(v); }); })(0);
    var L = function (t) { var s = 0; for (var k = 0; k < t.length; k++) s += D(t[k], t[(k + 1) % t.length]); return s; };
    for (var k = 2; k <= n; k++) F.push({ E: E.slice(), tour: order.slice(0, k), open: 1, text: "Now add the constraint back. Walk around the tree, skipping cities already visited: visit " + order.slice(0, k).map(function (c) { return c + 1; }).join(" → ") + "." });
    var tour = order.slice();
    F.push({ E: E.slice(), tour: tour.slice(), text: "Return home: a real tour of length <b>" + fmt(L(tour)) + "</b>, guaranteed at most twice the tree (" + fmt(2 * mst) + ")." });
    for (var pass = 0; pass < 12; pass++) { var imp = false;
      for (var a = 0; a < n - 1 && !imp; a++) for (var b = a + 2; b < n && !imp; b++) { if (a === 0 && b === n - 1) continue; var t2 = tour.slice(0, a + 1).concat(tour.slice(a + 1, b + 1).reverse(), tour.slice(b + 1));
        if (L(t2) < L(tour) - 1e-9) { var old = L(tour); tour = t2; imp = true; F.push({ E: E.slice(), tour: tour.slice(), faint: 1, text: "2-opt: two edges crossed or were wasteful; reverse the stretch between them. Tour " + fmt(old) + " → <b>" + fmt(L(tour)) + "</b>." }); } }
      if (!imp) break; }
    F.push({ E: E.slice(), tour: tour, faint: 1, text: "No improving swap left. Tour <b>" + fmt(L(tour)) + "</b> vs lower bound " + fmt(mst) + ": within " + Math.round(100 * (L(tour) / mst - 1)) + "% of the bound, so within that of the true optimum too. The authors' lesson: when a problem is too hard, <b>relax</b> it, solve the easy version, and use it to get a good-enough answer with a guarantee." });
    Player(host, F, function (S, f) {
      S.layer("L:e"); S.layer("L:t"); S.layer("L:c");
      f.E.forEach(function (e, k) { S.line("m" + k, P[e[0]][0], P[e[0]][1], P[e[1]][0], P[e[1]][1], C.amb, { "stroke-width": f.faint ? 2 : 4, "stroke-dasharray": f.faint ? "4 4" : "none", op: f.faint ? 0.5 : 1 }, "L:e"); });
      var t = f.tour; for (var k = 0; k < t.length - (f.open ? 1 : 0); k++) { var a = P[t[k]], b = P[t[(k + 1) % t.length]];
        S.line("r" + k, a[0], a[1], b[0], b[1], C.ind, { "stroke-width": 3.5 }, "L:t"); }
      P.forEach(function (p, i) { var vis = t.indexOf(i) >= 0; S.el("c" + i, "circle", { cx: p[0], cy: p[1], r: 13, fill: vis ? C.ind : "#fff", stroke: C.ind, "stroke-width": 3 }, "L:c");
        S.text("ct" + i, p[0], p[1] + 4.5, i + 1, { fill: vis ? "#fff" : C.ind, "font-weight": 900, "font-size": 12 }, "L:c"); });
      S.text("leg", 700, 330, "orange: spanning tree (relaxed) · purple: tour", { "text-anchor": "end", "font-size": 11.5, fill: C.sl2 });
    });
  };

  SCENES.random = function (host) {           // simulated annealing vs hill climbing
    var f = function (x) { return 1.1 * Math.sin(1.25 * x) + 0.85 * Math.sin(3.1 * x + 1) + 0.16 * x; };
    var R = rng(4), T0 = 1.6, N = 46, xa = 1.0, xh = 1.0, F = [];
    F.push({ xa: xa, xh: xh, T: T0, text: "Find the highest point. The grey climber only accepts moves uphill (hill climbing). The purple one uses <b>simulated annealing</b>: it sometimes accepts a downhill move, with probability e<sup>−drop/T</sup>, and the temperature T cools over time." });
    for (var s = 1; s <= N; s++) { var T = T0 * (1 - s / N) + 0.02, pa = Math.max(0, Math.min(10, xa + gauss(R) * 1.2)), ph = Math.max(0, Math.min(10, xh + gauss(R) * 0.6));
      var d = f(pa) - f(xa), pr = d >= 0 ? 1 : Math.exp(d / T), acc = R() < pr, oldA = xa; if (acc) xa = pa; if (f(ph) > f(xh)) xh = ph;
      F.push({ xa: xa, xh: xh, pa: pa, acc: acc, from: oldA, T: T, text: "Step " + s + ", temperature " + fmt(T) + ": proposal " + (d >= 0 ? "is higher, always accepted." : "is lower by " + fmt(-d) + "; accept with probability e<sup>−" + fmt(-d) + "/" + fmt(T) + "</sup> = " + fmt(pr) + ": <b>" + (acc ? "accepted" : "rejected") + "</b>.") }); }
    var g = 0, gx = 0; for (var x = 0; x <= 10; x += 0.005) if (f(x) > g) { g = f(x); gx = x; }
    F.push({ xa: xa, xh: xh, T: 0.02, end: 1, text: "Annealer ends at height <b>" + fmt(f(xa)) + "</b>, the climber at <b>" + fmt(f(xh)) + "</b> (the top is " + fmt(g) + "). The climber got stuck on the first hill. The authors' lesson: some randomness, more early and less later, helps escape local optima; try a random restaurant now and then." });
    var lo = 1e9, hi = -1e9; for (var z = 0; z <= 10; z += 0.01) { lo = Math.min(lo, f(z)); hi = Math.max(hi, f(z)); }
    var px = function (x) { return 40 + x * 52; }, py = function (y) { return 310 - (y - lo) / (hi - lo) * 240; };
    Player(host, F, function (S, fr) {
      var d = ""; for (var x = 0; x <= 10.001; x += 0.05) d += (d ? " L" : "M") + px(x).toFixed(1) + " " + py(f(x)).toFixed(1);
      S.el("land", "path", { d: d + " L" + px(10) + " 330 L" + px(0) + " 330 Z", fill: "#EEF2FF", stroke: C.indL, "stroke-width": 2 });
      if (fr.pa !== undefined) { S.line("jump", px(fr.from), py(f(fr.from)) - 12, px(fr.pa), py(f(fr.pa)) - 12, fr.acc ? C.grn : C.red, { "stroke-dasharray": "4 3", "stroke-width": 2 });
        S.el("ghost", "circle", { cx: 0, cy: 0, r: 9, fill: "none", stroke: fr.acc ? C.grn : C.red, "stroke-width": 3, tx: px(fr.pa), ty: py(f(fr.pa)) - 12 }); }
      S.el("bh", "circle", { cx: 0, cy: 0, r: 10, fill: C.sl3, stroke: "#fff", "stroke-width": 3, tx: px(fr.xh), ty: py(f(fr.xh)) - 12 });
      S.el("ba", "circle", { cx: 0, cy: 0, r: 11, fill: C.ind, stroke: "#fff", "stroke-width": 3, tx: px(fr.xa), ty: py(f(fr.xa)) - 12 });
      S.rect("th", 640, 40, 26, 240, C.sl5, { rx: 13 }); var h = fr.T / T0 * 236; S.rect("thv", 642, 278 - h, 22, h, C.red, { rx: 11 });
      S.text("tht", 653, 30, "T = " + fmt(fr.T), { "font-weight": 800, fill: C.red }); S.text("thl", 653, 300, "temperature", { "font-size": 11, fill: C.sl2 });
      S.text("lg", 300, 24, "● annealing", { "font-size": 12.5, fill: C.ind, "font-weight": 800 }); S.text("lg2", 420, 24, "● hill climbing", { "font-size": 12.5, fill: C.sl2, "font-weight": 800 });
    });
  };

  SCENES.net = function (host) {              // AIMD with a router buffer
    var Cap = 4, B = 3, w = 1, F = [], hist = [];
    F.push({ w: w, ph: 0, hist: [], text: "A sender shares a link through a router. Each round it sends a <b>window</b> of w packets. The link carries 4 per round and the router can queue 3 more; anything beyond is dropped. TCP's rule, <b>additive increase, multiplicative decrease</b>: +1 per good round, halve after a loss." });
    for (var r = 1; r <= 14; r++) { var drop = Math.max(0, w - Cap - B);
      F.push({ w: w, r: r, ph: 1, drop: drop, hist: hist.slice(), text: "Round " + r + ": send <b>" + w + "</b> packets. " + Math.min(w, Cap) + " go straight onto the link" + (w > Cap ? ", " + Math.min(w - Cap, B) + " wait in the buffer" : "") + (drop ? ", and <b>" + drop + " are dropped</b>." : ".") });
      hist.push(w);
      var nw = drop ? Math.max(1, Math.floor(w / 2)) : w + 1;
      F.push({ w: w, r: r, ph: 2, drop: drop, hist: hist.slice(), nw: nw, text: drop ? "Acknowledgements are missing for the dropped packets: a sign of congestion. <b>Halve</b> the window: " + w + " → " + nw + "." : "All " + w + " acknowledgements came back: the network has room. <b>Add one</b>: " + w + " → " + nw + "." });
      w = nw; }
    F.push({ w: w, ph: 0, hist: hist, text: "The sawtooth: probe gently upwards, back off sharply when you hit the limit. The authors apply the same idea to people: increase commitments slowly, cut back decisively; and to exponential back-off with unreliable contacts or offenders: wait longer after each failure." });
    Player(host, F, function (S, f) {
      S.rect("snd", 20, 50, 110, 110, C.ind, { rx: 14 }); S.text("sndt", 75, 100, "Sender", { fill: "#fff", "font-weight": 800 }); S.text("sndw", 75, 122, "window " + (f.ph === 2 ? f.nw : f.w), { fill: "#fff", "font-size": 12 });
      S.rect("rt", 250, 60, 150, 90, C.bg, { stroke: C.sl3, rx: 14 }); S.text("rtt", 325, 54, "router buffer (3)", { "font-size": 11.5, fill: C.sl2, "font-weight": 700 });
      for (var q = 0; q < B; q++) S.rect("bs" + q, 262 + q * 46, 86, 36, 38, "#fff", { stroke: C.sl4, "stroke-dasharray": "4 3" });
      S.line("link", 400, 105, 590, 105, C.sl4, { "stroke-width": 8 }); S.rect("rcv", 590, 50, 110, 110, C.grn, { rx: 14 }); S.text("rcvt", 645, 150, "Receiver", { fill: "#fff", "font-weight": 800 });
      if (f.r) for (var i = 0; i < f.w; i++) { var X, Y, col = C.ind, key = "pk" + i;
        if (f.ph === 1) { if (i < Cap) { X = 420 + i * 40; Y = 92; } else if (i < Cap + B) { X = 265 + (i - Cap) * 46; Y = 90; col = C.amb; } else { X = 260 + (i - Cap - B) * 32; Y = 12; col = C.red; } }
        else { if (i < Cap + B) { X = 597 + (i % 4) * 26; Y = 58 + Math.floor(i / 4) * 32; col = C.grn; } else { X = 260 + (i - Cap - B) * 32; Y = 176; col = C.red; } }
        S.el(key, "g", { tx: X, ty: Y }); S.rect(key + "b", 0, 0, 28, 26, col, { rx: 5 }, key); S.text(key + "t", 14, 18, f.ph === 2 && i >= Cap + B ? "✗" : i + 1, { fill: "#fff", "font-weight": 800, "font-size": 12 }, key); }
      if (f.ph === 2 && f.r) for (i = 0; i < Math.min(f.w, Cap + B); i++) S.el("ack" + i, "circle", { cx: 0, cy: 0, r: 5, fill: C.grn, tx: 140 + i * 14, ty: 178 });
      var ox = 60, oy = 322, sx = 42, sy = 12; S.line("cx", ox, oy, ox + 15 * sx, oy, C.sl3, {}); S.line("cap", ox, oy - (Cap + B) * sy, ox + 15 * sx, oy - (Cap + B) * sy, C.red, { "stroke-dasharray": "5 4", "stroke-width": 1.5 });
      S.text("capt", ox + 15 * sx, oy - (Cap + B) * sy - 5, "link + buffer = 7", { "text-anchor": "end", "font-size": 11, fill: C.red });
      var d = ""; f.hist.forEach(function (v, k) { d += (k ? " L" : "M") + (ox + (k + 1) * sx) + " " + (oy - v * sy); });
      if (f.hist.length) { S.el("saw", "path", { d: d, stroke: C.ind, "stroke-width": 3, fill: "none" }); f.hist.forEach(function (v, k) { S.el("sd" + k, "circle", { cx: ox + (k + 1) * sx, cy: oy - v * sy, r: 4, fill: v > Cap + B ? C.red : C.ind }); }); }
      S.text("sawt", ox, 222, "window per round", { "text-anchor": "start", "font-size": 11.5, fill: C.sl2, "font-weight": 700 });
    });
  };

  SCENES.games = function (host) {            // prisoner's dilemma: dominance, equilibrium, iteration
    var pay = { CC: [3, 3], CD: [0, 5], DC: [5, 0], DD: [1, 1] }, F = [];
    F.push({ text: "The <b>prisoner's dilemma</b>. Each player cooperates (C) or defects (D). Cells show (your points, their points). Rows are your choice, columns theirs." });
    F.push({ hl: ["CC", "DC"], arrow: ["CC", "DC"], text: "Suppose they cooperate (left column). Cooperating earns you 3, defecting <b>5</b>: defect." });
    F.push({ hl: ["CD", "DD"], arrow: ["CD", "DD"], text: "Suppose they defect (right column). Cooperating earns you 0, defecting <b>1</b>: defect again. Defect is your <b>dominant strategy</b>: best whatever they do. The same holds for them." });
    F.push({ hl: ["DD"], nash: 1, text: "So both defect: (1, 1) is the <b>Nash equilibrium</b>, where neither gains by changing alone. Yet (3, 3) was better for both. The <b>price of anarchy</b> is the gap between selfish and cooperative outcomes." });
    var opp = "CCDCCDDCCC".split(""), mine = [], sa = 0, sb = 0;
    opp.forEach(function (b, t) { var a = t ? opp[t - 1] : "C"; mine.push(a); var p = pay[a + b]; sa += p[0]; sb += p[1];
      F.push({ hl: [a + b], round: t, mine: mine.slice(), opp: opp.slice(0, t + 1), sa: sa, sb: sb, text: "Repeated game, round " + (t + 1) + ": you play <b>tit for tat</b> (cooperate first, then copy their last move): " + a + ". They play " + b + ". Points " + p[0] + " – " + p[1] + "." + (a === "D" ? " You retaliated for their last defection." : "") }); });
    F.push({ round: opp.length - 1, mine: mine, opp: opp, sa: sa, sb: sb, text: "After 10 rounds: you " + sa + ", them " + sb + ". When the game repeats, cooperation can pay, and tit for tat (nice, retaliatory, forgiving) did well in Axelrod's tournaments. The book's bigger point: rather than out-thinking others, <b>change the game</b> (mechanism design) so that honest, cooperative play is the best strategy." });
    var cell = { CC: [140, 80], CD: [270, 80], DC: [140, 180], DD: [270, 180] };
    Player(host, F, function (S, f) {
      S.text("you", 50, 190, "you", { "font-weight": 800, fill: C.ind, transform: "rotate(-90 50 190)" }); S.text("them", 270, 40, "them", { "font-weight": 800, fill: C.amb });
      S.text("cC", 205, 66, "C", { "font-weight": 900 }); S.text("cD", 335, 66, "D", { "font-weight": 900 }); S.text("rC", 120, 134, "C", { "font-weight": 900 }); S.text("rD", 120, 234, "D", { "font-weight": 900 });
      for (var k in cell) { var c = cell[k], on = f.hl && f.hl.indexOf(k) >= 0;
        S.rect("cl" + k, c[0], c[1], 126, 96, on ? (f.nash ? C.redL : "#EEF2FF") : "#fff", { stroke: on ? (f.nash ? C.red : C.ind) : C.sl4, "stroke-width": on ? 3 : 1.5, rx: 10 });
        S.text("cv" + k, c[0] + 63, c[1] + 56, pay[k][0] + ", " + pay[k][1], { "font-size": 22, "font-weight": 900, fill: on ? C.ink : C.sl2 }); }
      if (f.arrow) { var a = cell[f.arrow[0]], b = cell[f.arrow[1]]; S.el("arr", "path", { d: "M" + (a[0] + 110) + " " + (a[1] + 70) + " L" + (b[0] + 110) + " " + (b[1] + 22), stroke: C.ind, "stroke-width": 3.5, fill: "none", "marker-end": S.mk.arrowA }); }
      if (f.nash) { S.text("ne", 333, 296, "Nash equilibrium", { fill: C.red, "font-weight": 900 }); S.rect("po", 140, 80, 126, 96, "none", { stroke: C.grn, "stroke-width": 3, "stroke-dasharray": "6 4", rx: 10 }); S.text("pot", 203, 300, "better for both", { fill: C.grn, "font-weight": 800 }); }
      if (f.mine) { S.text("h1", 430, 120, "you", { "text-anchor": "start", "font-weight": 800, fill: C.ind }); S.text("h2", 430, 170, "them", { "text-anchor": "start", "font-weight": 800, fill: C.amb });
        f.mine.forEach(function (m, t) { S.el("hm" + t, "circle", { cx: 478 + t * 23, cy: 115, r: 9, fill: m === "C" ? C.grn : C.red }); S.text("hmt" + t, 478 + t * 23, 119, m, { fill: "#fff", "font-size": 10, "font-weight": 900 }); });
        f.opp.forEach(function (m, t) { S.el("ho" + t, "circle", { cx: 478 + t * 23, cy: 165, r: 9, fill: m === "C" ? C.grn : C.red }); S.text("hot" + t, 478 + t * 23, 169, m, { fill: "#fff", "font-size": 10, "font-weight": 900 }); });
        S.text("sc", 570, 225, "score  " + f.sa + " – " + f.sb, { "font-weight": 900, "font-size": 18, fill: C.ink }); S.text("scl", 570, 248, "green = cooperate · red = defect", { "font-size": 11, fill: C.sl2 }); }
    });
  };

  function init(root) {
    (root || document).querySelectorAll(".la-host:not([data-done])").forEach(function (h, i) {
      h.setAttribute("data-done", "1"); if (!h.id) h.id = "la" + Math.random().toString(36).slice(2, 8);
      try { if (h.getAttribute("data-kind") === "flow") flow(h, JSON.parse(h.getAttribute("data-spec"))); else SCENES[h.getAttribute("data-scene")](h); }
      catch (e) { h.innerHTML = '<div class="la-err">Animation failed to load: ' + e.message + "</div>"; if (window.console) console.error(e); } });
  }
  window.LifeAnim = { init: init, scenes: SCENES };
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", function () { init(); }); else init();
  $(document).on("shiny:connected", function () { init(); });
})();
