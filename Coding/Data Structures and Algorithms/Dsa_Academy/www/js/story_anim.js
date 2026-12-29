/* DSA Academy — optional story animation for every step-by-step diagram (the "stepper" visuals).
 *
 * Follows the animated-story guide, adapted to diagrams whose pictures are drawn by the server step by step:
 *   Truth  — the server's step pictures (HTML cells, lanes, grids, Plotly graphs and bars). Never changed here.
 *   Story  — each step's change, worked out by comparing the picture before and after: pointers that moved,
 *            values that travelled, cells written, states marked, items created or removed. One move kind at a time.
 *   Motion — one clock per diagram (requestAnimationFrame × speed); no setTimeout or CSS animation drives story
 *            motion. Packets travel at one constant speed (160 px/s at 1x) and, on graphs, only along edges that exist,
 *            in their real direction. Arrival pulse 1 → 1.08 → 1 over 300 ms. New items drop in from −24 px
 *            (easeOutBack, 650 ms, stagger 280 ms, capped). Hold after a step = 900 ms + 55 ms per caption word.
 *
 * It is optional: nothing animates until the reader presses "✨ Animate" on a diagram. Speed slider: 0.25x, 0.5x,
 * 1x, 2x. Reduced-motion users get the caption bar and narration without motion. When a step's animation ends —
 * or is cut short by the next click — every overlay is removed and the server's picture is left exactly as drawn.
 */
(function () {
  "use strict";
  var SPEEDS = [0.25, 0.5, 1, 2];
  var PX_PER_S = 160;
  var COL = { data: "#2C3E50", control: "#8E44AD", event: "#E67E22", feedback: "#C0392B", creates: "#1E8449" };
  var MAX_FLOWS = 4, MAX_DROP_SPAN = 1400, MAX_MARKS = 14;
  var reduced = !!(window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches);

  // ── one clock: tweens advance only when the clock ticks ─────────────────────────────────────────────────────
  function Clock() { this.t = 0; this.tw = []; }
  Clock.prototype.tween = function (dur, fn) {
    var self = this;
    return new Promise(function (res) { var w = { s: self.t, d: Math.max(1, dur), fn: fn, res: res }; self.tw.push(w); fn(0); });
  };
  Clock.prototype.wait = function (ms) { return this.tween(ms, function () {}); };
  Clock.prototype.tick = function (dt) {
    this.t += dt;
    var t = this.t, done = [];
    this.tw = this.tw.filter(function (w) { var k = Math.min(1, (t - w.s) / w.d); w.fn(k); if (k >= 1) { done.push(w); return false; } return true; });
    done.forEach(function (w) { w.res(); });
  };
  Clock.prototype.flush = function () { var g = 0; while (this.tw.length && g++ < 50) this.tick(1e7); };

  var ease = {
    inOut: function (k) { return k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2; },
    outBack: function (k) { var c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(k - 1, 3) + c1 * Math.pow(k - 1, 2); }
  };
  function words(s) { return (s || "").trim().split(/\s+/).filter(Boolean).length; }
  function dist(a, b) { return Math.hypot(b.x - a.x, b.y - a.y); }
  function centre(r) { return { x: r.left + r.width / 2, y: r.top + r.height / 2 }; }
  function pageRect(el) {
    var r = el.getBoundingClientRect();
    return { left: r.left + window.scrollX, top: r.top + window.scrollY, width: r.width, height: r.height };
  }

  // ── snapshots of an output: HTML atoms, or the Plotly figure ────────────────────────────────────────────────
  function pathKey(el, root) {
    var parts = [];
    while (el && el !== root) {
      var i = 0, s = el; while ((s = s.previousElementSibling)) if (s.tagName === el.tagName) i++;
      parts.push(el.tagName + i); el = el.parentElement;
    }
    return parts.reverse().join("/");
  }
  function isAtom(el) {
    if (el.children.length && !(el.children.length === 1 && el.children[0].tagName === "BR")) return false;
    var t = (el.textContent || "").trim();
    if (!t || t.length > 16) return false;                                   // sentences are content, not atoms
    if (/\s/.test(t) && !/\d/.test(t)) return false;                         // labels such as 'bits counted' are not values
    if (el.closest(".viz-explain, .hint, .callout, pre, .code-title, .story-ignore, .vempty, .lane-lab")) return false;
    var r = el.getBoundingClientRect(); return r.width > 0 && r.height > 0;
  }
  function snapHtml(out) {
    var atoms = [], ptrs = [];
    out.querySelectorAll("*").forEach(function (el) {
      if (!isAtom(el)) return;
      var a = { el: el, key: pathKey(el, out), text: el.textContent.trim(), cls: el.className || "", style: el.getAttribute("style") || "",
                rect: pageRect(el), idx: el.classList.contains("vidx") };
      var cell = el.closest(".vcell"); if (cell) { var ix = cell.querySelector(".vidx"); if (ix) a.pos = ix.textContent.trim(); }
      if (el.classList.contains("vptr")) a.text.split("·").forEach(function (tok) { if (tok.trim()) ptrs.push({ tok: tok.trim(), rect: a.rect, el: el, pos: a.pos }); });
      else atoms.push(a);
    });
    return { kind: "html", atoms: atoms, ptrs: ptrs };
  }
  function plotGeom(gd) {
    var fl = gd._fullLayout; if (!fl || !fl.xaxis || !fl.yaxis) return null;
    var svg = gd.querySelector(".main-svg"); if (!svg) return null;
    var base = pageRect(svg), xa = fl.xaxis, ya = fl.yaxis;
    function px(x, y) {
      try { return { x: base.left + xa._offset + xa.l2p(xa.d2l(x)), y: base.top + ya._offset + ya.l2p(ya.d2l(y)) }; } catch (e) { return null; }
    }
    return px;
  }
  function snapPlot(gd) {
    if (!gd.data || !gd._fullLayout) return null;
    var px = plotGeom(gd); if (!px) return null;
    var pts = [], bars = [];
    gd.data.forEach(function (tr, ti) {
      var n = (tr.x || []).length, mc = tr.marker && tr.marker.color, lc = tr.marker && tr.marker.line && tr.marker.line.color;
      for (var i = 0; i < n; i++) {
        var col = String(Array.isArray(mc) ? mc[i] : mc) + "|" + String(Array.isArray(lc) ? lc[i] : lc);
        var lab = tr.text ? String(Array.isArray(tr.text) ? tr.text[i] : tr.text) : "";
        if (tr.type === "bar") {
          var top = px(tr.x[i], tr.y[i]), bot = px(tr.x[i], 0);
          if (top) bars.push({ key: ti + ":" + i, x: tr.x[i], y: tr.y[i], col: col, lab: String(tr.y[i]), p: top, b: bot });
        } else if (tr.x[i] != null && tr.y[i] != null && /markers/.test(tr.mode || "markers")) {
          var p = px(tr.x[i], tr.y[i]);
          if (p) pts.push({ key: lab ? "L" + lab : ti + ":" + i, x: tr.x[i], y: tr.y[i], col: col, lab: lab, p: p, size: (tr.marker && +tr.marker.size) || 12 });
        }
      }
    });
    var edges = [], lay = gd.layout || {};
    (lay.shapes || []).forEach(function (s) {
      if (s.type === "line" && s.xref !== "paper") edges.push({ a: [s.x0, s.y0], b: [s.x1, s.y1], two: true });
    });
    (lay.annotations || []).forEach(function (a) {
      if (a.showarrow && a.axref === "x" && a.ax != null) edges.push({ a: [a.ax, a.ay], b: [a.x, a.y], two: false });
    });
    return { kind: "plot", pts: pts, bars: bars, edges: edges, px: px };
  }
  function snap(out) {
    if (out.classList.contains("plotly") || out.classList.contains("html-widget-output")) {
      var gd = out.querySelector(".js-plotly-plot") || (out.classList.contains("js-plotly-plot") ? out : null);
      return gd ? snapPlot(gd) : null;
    }
    return snapHtml(out);
  }

  // ── the Story layer: what changed in this step, as moves from a fixed vocabulary ────────────────────────────
  // moves: remove · pointer · flow (value travels) · write (value changes in place) · mark (state changes) · drop (new item)
  function diffHtml(a, b) {
    var moves = { remove: [], pointer: [], flow: [], write: [], mark: [], drop: [] }, said = [];
    var oldBy = {}; a.atoms.forEach(function (x) { oldBy[x.key] = x; });
    var newBy = {}; b.atoms.forEach(function (x) { newBy[x.key] = x; });
    var vacated = a.atoms.filter(function (x) { return !x.idx && (!newBy[x.key] || newBy[x.key].text !== x.text); });
    var usedSrc = {};
    b.atoms.forEach(function (n) {
      if (n.idx) return;
      var o = oldBy[n.key];
      if (o && o.text === n.text) { if (o.cls !== n.cls || o.style !== n.style) moves.mark.push(n); return; }
      var valueLike = /[\w\u00C0-\uFFFF]/.test(n.text.replace(/[·␣]/g, "")) || n.text === "␣";       // '·' or '-' are fillers, not values
      // a value that left one place and arrived here travels; else it is written in place or created
      var src = null, best = 1e9;
      vacated.forEach(function (s) { if (s.text === n.text && !usedSrc[s.key] && s.key !== n.key) { var d = dist(centre(s.rect), centre(n.rect)); if (d < best) { best = d; src = s; } } });
      if (!src && !o && n.text.length <= 6) {                     // copied from a cell that still shows it (e.g. pushed onto a queue)
        a.atoms.forEach(function (s) {
          if (s.idx || s.text !== n.text || s.key === n.key || usedSrc[s.key]) return;
          if (!newBy[s.key] || newBy[s.key].text !== s.text) return;
          var sameBox = s.el.closest(".vrow, .lane, table, .board") === (n.el.closest(".vrow, .lane, table, .board"));
          if (sameBox) return;
          var d = dist(centre(s.rect), centre(n.rect)); if (d < best) { best = d; src = s; }
        });
        if (src) src = Object.assign({ copy: true }, src);
      }
      if (src && valueLike && moves.flow.length < MAX_FLOWS) { if (!src.copy) usedSrc[src.key] = 1; moves.flow.push({ from: src.rect, to: n, text: n.text, kind: src.copy ? "creates" : "data" }); }
      else if (o) moves.write.push({ n: n, old: o.text });
      else moves.drop.push(n);
    });
    a.atoms.forEach(function (o) { if (!o.idx && !newBy[o.key] && !usedSrc[o.key]) moves.remove.push(o); });
    // pointers: each named pointer glides from its old cell to its new one
    var oldP = {}; a.ptrs.forEach(function (p) { oldP[p.tok] = p; });
    var newP = {}; b.ptrs.forEach(function (p) { newP[p.tok] = p; });
    b.ptrs.forEach(function (p) {
      var o = oldP[p.tok];
      if (o && o.pos != null && o.pos === p.pos) return;                       // same cell, label only re-laid out
      if (o && Math.abs(o.rect.left - p.rect.left) + Math.abs(o.rect.top - p.rect.top) > 2) {
        moves.pointer.push({ tok: p.tok, from: o.rect, to: p });
        said.push(p.tok + (o.pos != null && p.pos != null ? ": " + o.pos + " → " + p.pos : (p.rect.left > o.rect.left ? " moves right" : " moves left")));
      } else if (!o) { moves.pointer.push({ tok: p.tok, from: null, to: p }); said.push(p.tok + " appears" + (p.pos != null ? " at " + p.pos : "")); }
    });
    a.ptrs.forEach(function (p) { if (!newP[p.tok]) said.push(p.tok + " done"); });
    if (moves.flow.length) said.push(moves.flow.length + (moves.flow.length > 1 ? " values travel" : " value travels") + " (" + moves.flow.map(function (f) { return f.text; }).join(", ") + ")");
    if (moves.write.length) said.push(moves.write.length === 1 ? "wrote " + moves.write[0].old + " → " + moves.write[0].n.text : moves.write.length + " cells written");
    if (moves.mark.length) said.push(moves.mark.length + (moves.mark.length > 1 ? " cells change state" : " cell changes state"));
    if (moves.drop.length) said.push(moves.drop.length + " new");
    if (moves.remove.length) said.push(moves.remove.length + " removed");
    return { moves: moves, said: said };
  }
  function near(p, q) { return Math.abs(p[0] - q.x) < 1e-6 && Math.abs(p[1] - q.y) < 1e-6; }
  function diffPlot(a, b, prevActive) {
    var moves = { remove: [], pointer: [], flow: [], write: [], mark: [], drop: [] }, said = [], active = [];
    var oldBy = {}; a.pts.forEach(function (p) { oldBy[p.key] = p; });
    var changed = [];
    b.pts.forEach(function (p) {
      var o = oldBy[p.key];
      if (!o) { moves.drop.push({ plot: p }); return; }
      if (Math.abs(o.x - p.x) + Math.abs(o.y - p.y) > 1e-9) { moves.flow.push({ fromP: o.p, toP: p.p, text: p.lab, kind: "data", plotTo: p }); return; }
      if (o.col !== p.col) changed.push(p);
    });
    // a node that changes state next to the node that changed last step: a packet travels the edge that joins them
    var fromSet = prevActive.concat([]);
    changed.forEach(function (p) {
      var via = null;
      b.edges.forEach(function (e) {
        if (via) return;
        fromSet.forEach(function (q) {
          if (via || q.key === p.key) return;
          if (near(e.a, q) && near(e.b, p)) via = q;                      // along the arrow's direction
          else if (e.two && near(e.b, q) && near(e.a, p)) via = q;          // undirected edge: either way
        });
      });
      if (via && moves.flow.length < MAX_FLOWS) moves.flow.push({ fromP: via.p, toP: p.p, text: p.lab, kind: "event", plotTo: p, edge: true });
      else moves.mark.push({ plot: p });
      active.push(p);
    });
    // bars: a value that moved to another bar travels there (swap / rotate); otherwise the bar is rewritten
    var oldBars = {}; a.bars.forEach(function (x) { oldBars[x.key] = x; });
    var vac = a.bars.filter(function (x) { var n = b.bars.find(function (y) { return y.key === x.key; }); return !n || n.y !== x.y; });
    var used = {};
    b.bars.forEach(function (n) {
      var o = oldBars[n.key];
      if (o && o.y === n.y) { if (o.col !== n.col) moves.mark.push({ bar: n }); return; }
      var src = vac.find(function (s) { return s.y === n.y && s.key !== n.key && !used[s.key]; });
      if (src && moves.flow.length < MAX_FLOWS) { used[src.key] = 1; moves.flow.push({ fromP: src.p, toP: n.p, text: n.lab, kind: "data", arc: true, bar: n }); }
      else if (o) moves.write.push({ bar: n, old: o.lab });
      else moves.drop.push({ bar: n });
    });
    var nf = moves.flow.length;
    if (nf) said.push(moves.flow.some(function (f) { return f.edge; }) ? "follows edge" + (nf > 1 ? "s" : "") + " to " + moves.flow.filter(function (f) { return f.edge; }).map(function (f) { return f.text; }).join(", ") : nf + (nf > 1 ? " values move" : " value moves"));
    if (moves.mark.length) said.push(moves.mark.length + (moves.mark.length > 1 ? " nodes change state" : " node changes state"));
    if (moves.write.length) said.push(moves.write.length + (moves.write.length > 1 ? " bars change" : " bar changes"));
    if (moves.drop.length) said.push(moves.drop.length + " new");
    return { moves: moves, said: said, active: active.length ? active : prevActive };
  }

  // ── a diagram's story player ────────────────────────────────────────────────────────────────────────────────
  function Story(root) {
    this.root = root; this.sid = root.getAttribute("data-sid");
    this.clock = new Clock(); this.speed = 1; this.on = false; this.playing = false;
    this.snaps = {}; this.pending = {}; this.run = 0; this.prevActive = {}; this.waiters = [];
    this.layer = null; this.touched = []; this.raf = null; this.last = null; this.animating = false;
    this.caption = ""; this.lastSaid = "";
    var self = this, ctl = root.querySelector(".story-ctl");
    this.ctl = ctl;
    ctl.querySelector(".story-toggle").addEventListener("click", function () { self.toggle(); });
    ctl.querySelector(".story-speed").addEventListener("input", function (e) {
      self.speed = SPEEDS[Number(e.target.value)] || 1; ctl.querySelector(".story-speed-val").textContent = self.speed + "x";
    });
  }
  Story.prototype.outputs = function () {
    var pre = this.sid + "_";
    return Array.prototype.filter.call(document.querySelectorAll("[id^='" + pre + "']"), function (el) {
      var rest = el.id.slice(pre.length);
      return /^[a-z0-9_]+$/i.test(rest) && rest !== "prog" && el.classList.contains("shiny-bound-output");
    });
  };
  Story.prototype.toggle = function (force) {
    this.on = force == null ? !this.on : !!force;
    this.root.classList.toggle("story-on", this.on);
    var b = this.ctl.querySelector(".story-toggle");
    b.textContent = this.on ? "✨ Animation on" : "✨ Animate";
    b.setAttribute("aria-pressed", this.on ? "true" : "false");
    if (!this.on) { this.stopPlay(); this.cancel(); }
    else this.updateCaption(this.lastSaid);
  };
  Story.prototype.state = function () {
    var c = this.root.querySelector(".stepper-count"); if (!c) return null;
    var m = /Step\s+(\d+)\s*\/\s*(\d+)/.exec(c.textContent); return m ? { i: +m[1], n: +m[2] } : null;
  };
  Story.prototype.captionText = function () {
    var outs = this.outputs(), t = "";
    for (var k = 0; k < outs.length && !t; k++) { var e = outs[k].querySelector(".viz-explain"); if (e) t = e.textContent; }
    if (!t) outs.forEach(function (o) { if (!t && /_(explain|note)$/.test(o.id)) t = o.textContent; });
    t = (t || "").replace(/\s+/g, " ").trim();
    var first = t.split(/(?<=[.!?])\s+|\s[—–]\s/)[0] || t;
    var w = first.split(" ");
    return w.length > 12 ? w.slice(0, 12).join(" ") + " …" : first;
  };
  Story.prototype.updateCaption = function (said) {
    var st = this.state(), bar = this.ctl;
    this.caption = this.captionText();
    bar.querySelector(".story-scene").textContent = st ? "Step " + st.i + " / " + st.n : "";
    bar.querySelector(".story-cap").textContent = this.caption || "—";
    bar.querySelector(".story-detail").textContent = said || "";
  };

  // snapshot before Shiny swaps the picture in; after it lands, collect every output of this step, then animate
  Story.prototype.before = function (out) {
    if (!this.on) return;
    if (this.animating) this.cancel();
    try { var s = snap(out); if (s) this.snaps[out.id] = s; } catch (e) { /* no snapshot: that output just appears */ }
    this.pending[out.id] = true;
  };
  Story.prototype.landed = function (out) {
    if (!this.on || !this.pending[out.id]) return;
    var self = this;
    clearTimeout(this.collectTimer);
    this.collectTimer = setTimeout(function () { self.collect(); }, 140);      // control timing only (not story motion)
  };
  Story.prototype.collect = function () {
    var self = this, ids = Object.keys(this.pending), steps = [], said = [];
    this.pending = {};
    ids.forEach(function (id) {
      var out = document.getElementById(id), a = self.snaps[id]; if (!out || !a) return;
      var b; try { b = snap(out); } catch (e) { b = null; }
      self.snaps[id] = b; if (!b || b.kind !== a.kind) return;
      var d = a.kind === "html" ? diffHtml(a, b) : diffPlot(a, b, self.prevActive[id] || []);
      if (d.active) self.prevActive[id] = d.active;
      steps.push(d); said = said.concat(d.said);
    });
    this.stats = this.stats || { steps: 0, edge: 0, flow: 0, pointer: 0, write: 0, mark: 0, drop: 0, remove: 0 };
    var st = this.stats; st.steps++;
    steps.forEach(function (d) { var m = d.moves; ["flow", "pointer", "write", "mark", "drop", "remove"].forEach(function (k) { st[k] += m[k].length; });
      st.edge += m.flow.filter(function (f) { return f.edge; }).length; });
    said = said.filter(function (x, i) { return said.indexOf(x) === i; });
    this.lastSaid = said.slice(0, 4).join(" · ");
    this.updateCaption(this.lastSaid);
    this.animate(steps);
  };

  // ── Motion layer ────────────────────────────────────────────────────────────────────────────────────────────
  Story.prototype.ensureLayer = function () {
    if (this.layer && this.layer.isConnected) return this.layer;
    var l = document.createElement("div"); l.className = "story-layer"; l.setAttribute("aria-hidden", "true");
    document.body.appendChild(l); this.layer = l; return l;
  };
  Story.prototype.chip = function (text, kind, at) {
    var c = document.createElement("div"); c.className = "story-chip";
    c.style.background = COL[kind] || COL.data; c.textContent = text;
    c.style.left = at.x + "px"; c.style.top = at.y + "px";
    this.ensureLayer().appendChild(c); return c;
  };
  Story.prototype.ring = function (rect, kind) {
    var r = document.createElement("div"); r.className = "story-ring";
    r.style.borderColor = COL[kind] || COL.event;
    r.style.left = rect.left - 3 + "px"; r.style.top = rect.top - 3 + "px";
    r.style.width = rect.width + 6 + "px"; r.style.height = rect.height + 6 + "px";
    this.ensureLayer().appendChild(r); return r;
  };
  Story.prototype.hide = function (el) {
    if (!el || this.touched.indexOf(el) >= 0) return;
    this.touched.push(el); el.dataset.storyStyle = el.getAttribute("style") || ""; el.style.opacity = "0";
  };
  Story.prototype.restore = function (el) {
    if (!el || el.dataset.storyStyle == null) return;
    var s = el.dataset.storyStyle; delete el.dataset.storyStyle;
    if (s) el.setAttribute("style", s); else el.removeAttribute("style");
    var i = this.touched.indexOf(el); if (i >= 0) this.touched.splice(i, 1);
  };
  Story.prototype.cancel = function () {                 // cut short: the server's picture, exactly as drawn
    this.run++; this.clock.flush();
    var self = this; this.touched.slice().forEach(function (el) { self.restore(el); });
    if (this.layer) this.layer.innerHTML = "";
    this.animating = false; this.resolveWaiters();
  };
  Story.prototype.resolveWaiters = function () { var w = this.waiters; this.waiters = []; w.forEach(function (f) { f(); }); };
  Story.prototype.loop = function () {
    var self = this; if (this.raf) return;
    var f = function (ts) {
      if (self.last != null) self.clock.tick(Math.min(100, ts - self.last) * self.speed);
      self.last = ts;
      if (self.clock.tw.length || self.animating) self.raf = requestAnimationFrame(f);
      else { self.raf = null; self.last = null; }
    };
    this.raf = requestAnimationFrame(f);
  };
  Story.prototype.pulse = function (rect, kind) {
    var r = this.ring(rect, kind), w = rect.width + 6, h = rect.height + 6, l0 = rect.left - 3, t0 = rect.top - 3;
    return this.clock.tween(300, function (k) {
      var s = k >= 1 ? 1 : 1 + 0.08 * Math.sin(Math.PI * k);
      r.style.transform = "scale(" + s + ")"; r.style.opacity = String(k >= 1 ? 0 : 1 - 0.4 * k);
    }).then(function () { r.remove(); });
  };
  Story.prototype.travel = function (from, to, text, kind, arc) {
    var self = this, c = this.chip(text, kind, from), d = dist(from, to), lift = arc ? Math.min(70, 18 + d * 0.25) : 0;
    var dur = Math.max(220, d / PX_PER_S * 1000);
    return this.clock.tween(dur, function (k) {
      var x = from.x + (to.x - from.x) * k, y = from.y + (to.y - from.y) * k - lift * Math.sin(Math.PI * k);
      c.style.left = x + "px"; c.style.top = y + "px";
    }).then(function () { c.remove(); });
  };
  Story.prototype.animate = function (steps) {
    var self = this, run = ++this.run;
    if (!steps.length) { this.resolveWaiters(); return; }
    if (reduced) { this.resolveWaiters(); return; }
    this.animating = true; this.ensureLayer(); this.loop();
    var M = { remove: [], pointer: [], flow: [], write: [], mark: [], drop: [] };
    steps.forEach(function (s) { Object.keys(M).forEach(function (k) { M[k] = M[k].concat(s.moves[k]); }); });
    var alive = function () { return run === self.run; };
    // everything that will arrive is hidden first, so nothing appears before its move
    M.pointer.forEach(function (p) { self.hide(p.to.el); });
    M.flow.forEach(function (f) { if (f.to && f.to.el) self.hide(f.to.el); });
    M.drop.forEach(function (n) { if (n.el) self.hide(n.el); });
    var rectOf = function (o) {
      if (o.rect) return o.rect;
      var p = o.plot ? o.plot.p : o.bar.p, s = o.plot ? o.plot.size : 22;
      if (o.bar) return { left: p.x - 12, top: p.y - 4, width: 24, height: Math.max(8, o.bar.b.y - p.y + 4) };
      return { left: p.x - s / 2, top: p.y - s / 2, width: s, height: s };
    };
    (async function () {
      // 1. removed items fade out where they were
      if (M.remove.length) {
        var gh = M.remove.slice(0, 24).map(function (o) {
          var g = document.createElement("div"); g.className = "story-ghost"; g.textContent = o.text;
          g.style.left = o.rect.left + "px"; g.style.top = o.rect.top + "px"; g.style.width = o.rect.width + "px"; g.style.height = o.rect.height + "px";
          self.layer.appendChild(g); return g;
        });
        await self.clock.tween(320, function (k) { gh.forEach(function (g) { g.style.opacity = String(1 - k); g.style.transform = "translateY(" + (8 * k) + "px)"; }); });
        gh.forEach(function (g) { g.remove(); }); if (!alive()) return;
      }
      // 2. pointers glide to their new cells (control colour), together — they are one move
      if (M.pointer.length) {
        await Promise.all(M.pointer.map(function (p) {
          var to = centre(p.to.rect);
          if (!p.from) return self.clock.tween(260, function (k) { if (k >= 1) self.restore(p.to.el); });
          return self.travel(centre(p.from), to, p.tok, "control", false).then(function () { self.restore(p.to.el); return self.pulse(p.to.rect, "control"); });
        }));
        M.pointer.forEach(function (p) { self.restore(p.to.el); }); if (!alive()) return;
      }
      // 3. values travel, fan-out: one packet starts every 350 ms, each at the constant speed
      if (M.flow.length) {
        await Promise.all(M.flow.map(function (f, i) {
          return self.clock.wait(i * 350).then(function () {
            if (!alive()) return;
            var from = f.fromP || centre(f.from), to = f.toP || centre(f.to.rect);
            return self.travel(from, to, f.text, f.kind, f.arc).then(function () {
              if (f.to && f.to.el) self.restore(f.to.el);
              return self.pulse(f.to ? f.to.rect : rectOf(f.plotTo ? { plot: f.plotTo } : { bar: f.bar }), f.kind === "creates" ? "creates" : "event");
            });
          });
        }));
        if (!alive()) return;
      }
      // 4. cells written in place: the old value lifts away, the new one pulses
      if (M.write.length) {
        await Promise.all(M.write.slice(0, MAX_MARKS).map(function (w) {
          var r = w.n ? w.n.rect : rectOf(w), g = document.createElement("div");
          g.className = "story-ghost story-old"; g.textContent = w.old;
          g.style.left = r.left + "px"; g.style.top = r.top + "px"; g.style.width = r.width + "px"; g.style.height = r.height + "px";
          self.layer.appendChild(g);
          return Promise.all([self.clock.tween(420, function (k) { g.style.opacity = String(1 - k); g.style.transform = "translateY(" + (-16 * k) + "px)"; }).then(function () { g.remove(); }),
                              self.pulse(r, "event")]);
        }));
        if (!alive()) return;
      }
      // 5. state changes pulse together
      if (M.mark.length) { await Promise.all(M.mark.slice(0, MAX_MARKS).map(function (m) { return self.pulse(m.rect || rectOf(m), "feedback"); })); if (!alive()) return; }
      // 6. new items drop in from −24 px (easeOutBack 650 ms), staggered
      if (M.drop.length) {
        var gap = Math.min(280, MAX_DROP_SPAN / M.drop.length);
        await Promise.all(M.drop.map(function (n, i) {
          return self.clock.wait(i * gap).then(function () {
            if (!alive()) return;
            if (!n.el) return self.pulse(rectOf(n), "creates");
            var inline = getComputedStyle(n.el).display.indexOf("table") === 0;
            return self.clock.tween(650, function (k) {
              n.el.style.opacity = String(Math.min(1, k * 1.4));
              if (!inline) n.el.style.transform = k >= 1 ? "" : "translateY(" + (-24 * (1 - ease.outBack(k))) + "px)";
            }).then(function () { self.restore(n.el); });
          });
        }));
      }
    })().catch(function () {}).then(function () {
      if (run !== self.run) return;
      self.touched.slice().forEach(function (el) { self.restore(el); });
      if (self.layer) self.layer.innerHTML = "";
      self.animating = false; self.resolveWaiters();
    });
  };

  // ── Play in animation mode: the browser drives the steps so each step's story finishes before the next ─────
  Story.prototype.setPlayLabel = function () {
    var b = document.getElementById(this.sid + "_play");
    if (b) b.innerHTML = this.playing ? "⏸ Pause" : "▶ Play";
  };
  Story.prototype.stopPlay = function () { this.playing = false; this.token = (this.token || 0) + 1; this.setPlayLabel(); };
  Story.prototype.goto = function (i) { if (window.Shiny) Shiny.setInputValue(this.sid + "_goto", { i: i, at: Date.now() }, { priority: "event" }); };
  Story.prototype.waitStep = function () {
    var self = this;
    return new Promise(function (res) {
      var done = false, fin = function () { if (!done) { done = true; res(); } };
      self.waiters.push(fin);
      setTimeout(function () { if (!self.animating && !Object.keys(self.pending).length) fin(); }, 1500);   // nothing changed on screen
      setTimeout(fin, 15000);
    });
  };
  Story.prototype.hold = function () { return this.clock.wait(900 + 55 * words(this.caption)); };
  Story.prototype.play = function () {
    var self = this, tok = (this.token = (this.token || 0) + 1);
    this.playing = true; this.setPlayLabel(); this.loop();
    (async function () {
      var st = self.state(); if (!st) { self.stopPlay(); return; }
      if (st.i >= st.n) { self.goto(1); await self.waitStep(); if (tok !== self.token) return; await self.holdLoop(); }
      while (tok === self.token) {
        st = self.state(); if (!st || st.i >= st.n) break;
        self.goto(st.i + 1); await self.waitStep(); if (tok !== self.token) return;
        await self.holdLoop(); if (tok !== self.token) return;
      }
      if (tok === self.token) self.stopPlay();
    })();
  };
  Story.prototype.holdLoop = function () { this.animating = true; this.loop(); var self = this; return this.hold().then(function () { self.animating = false; }); };

  // ── wiring ──────────────────────────────────────────────────────────────────────────────────────────────────
  var stories = {};
  function storyFor(id) {
    var best = null;
    Object.keys(stories).forEach(function (sid) { if (id.indexOf(sid + "_") === 0 && (!best || sid.length > best.length)) best = sid; });
    return best ? stories[best] : null;
  }
  function scan() {
    document.querySelectorAll(".stepper[data-sid]").forEach(function (root) {
      var sid = root.getAttribute("data-sid");
      if (!stories[sid] || stories[sid].root !== root) stories[sid] = new Story(root);
    });
  }
  $(document).on("shiny:connected shiny:bound", function () { scan(); });
  $(function () { scan(); });
  $(document).on("shiny:value", function (e) {
    var s = storyFor(e.target.id || ""); if (!s || !s.on || /_prog$/.test(e.target.id)) return;
    s.before(e.target);
    var out = e.target;
    requestAnimationFrame(function () { requestAnimationFrame(function () {
      if (out.querySelector(".js-plotly-plot")) {                         // wait for Plotly to finish drawing
        var gd = out.querySelector(".js-plotly-plot"), tries = 0;
        (function poll() { if ((gd._fullLayout && gd._fullLayout._size && !gd._transitioning) || tries++ > 30) s.landed(out); else setTimeout(poll, 40); })();
      } else s.landed(out);
    }); });
  });
  $(document).on("shiny:value", function (e) {                          // keep the caption bar's step number current
    var m = /^(.*)_prog$/.exec(e.target.id || ""); if (!m || !stories[m[1]] || !stories[m[1]].on) return;
    var s = stories[m[1]]; setTimeout(function () { s.updateCaption(s.lastSaid); }, 0);
  });
  // Play / Pause in animation mode is handled here (capture phase, before Shiny's own click binding)
  document.addEventListener("click", function (e) {
    var b = e.target.closest && e.target.closest("button[id$='_play']"); if (!b) return;
    var s = stories[b.id.replace(/_play$/, "")]; if (!s || !s.on) return;
    e.stopPropagation(); e.preventDefault();
    if (s.playing) s.stopPlay(); else s.play();
  }, true);
  document.addEventListener("click", function (e) {                    // a manual step while playing pauses the story
    var b = e.target.closest && e.target.closest("button[id$='_next'], button[id$='_prev'], button[id$='_first'], button[id$='_last']"); if (!b) return;
    var s = stories[b.id.replace(/_(next|prev|first|last)$/, "")]; if (s && s.playing) s.stopPlay();
  }, true);

  window.DSAStory = {
    all: function () { scan(); return stories; },
    get: function (sid) { scan(); return stories[sid]; },
    // tests: advance the clock by hand (deterministic), e.g. DSAStory.tick('arrays-bs', 33)
    tick: function (sid, ms) { var s = stories[sid]; if (s) s.clock.tick(ms); return s ? s.clock.t : null; },
    SPEEDS: SPEEDS
  };
})();
