/* DSA Academy — LeetCode 150 diagrams: animated D3 player (D3 v7, bundled in www/vendor/d3.min.js).
 *
 * Every algorithm has a diagram spec (practice/lc150/*.py, "diagram=D(...)") whose frames illustrate its guiding
 * principles. The player works like the Technical Designs animations of the Atera Operations Hub:
 *   ▶ Play / ⏸ Pause, ↺ Reset, ◀ Previous / Next ▶, Speed 0.25x – 2x (slider), and a clickable list of the steps.
 * v9.5.0: the frames are the full worked example (practice/lc150/traces — every step until the algorithm finishes), and
 * each step's text sits under the picture: what happens (bold) and why (second line), in step with the animation.
 * Between steps the elements MOVE instead of being redrawn (keyed D3 transitions): pointers and windows slide, tree and
 * list nodes travel to their new places, stack items drop in and fly out, values fly into hash maps and stacks. Active
 * connections show the flow: dashes run along them and a token travels along the active path (recursion path in a
 * tree, the list walk, BFS edges, the grid path, the arrows of a group's steps). Parts not involved in a step fade
 * (focus mode). The "Step i / n" counter and .viz-explain caption are what the diagram exporter reads.
 *
 * Types: array, grid, tree, ntree, list, graph, stack, map, intervals, bits, flow.
 */
(function () {
  "use strict";
  var LC = window.LCViz = {};
  var NS = "http://www.w3.org/2000/svg";
  var C = { pri: "#4f46e5", priL: "#eef2ff", line: "#94a3b8", text: "#0f172a", mute: "#64748b", cell: "#ffffff", stroke: "#cbd5e1",
            hl: "#fef3c7", hlS: "#f59e0b", ok: "#dcfce7", okS: "#16a34a", bad: "#fee2e2", badS: "#dc2626", win: "#e0e7ff",
            rand: "#a855f7", token: "#f97316" };
  var FONT = "Inter, 'Segoe UI', Arial, sans-serif";
  var BASE_MS = 2400;                       // one step at 1x (tokens need time to travel)
  var SPEEDS = [0.25, 0.5, 1, 2];           // the speed slider's four stops
  var uidSeq = 0;

  // ── helpers ──────────────────────────────────────────────────────────────
  function has(list, v) { return (list || []).some(function (x) { return String(x) === String(v); }); }
  function hasRC(list, r, c) { return (list || []).some(function (x) { return x[0] === r && x[1] === c; }); }
  function fit(text, max) { text = String(text); return text.length > max ? text.slice(0, Math.max(1, max - 1)) + "…" : text; }
  function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
  function stateOf(f, bucket, v) {            // bucket: function(key) -> list
    if (has(bucket("bad"), v)) return "bad";
    if (has(bucket("ok"), v)) return "ok";
    if (has(bucket("hl"), v)) return "hl";
    return "";
  }
  function colors(state, plainFill, plainStroke) {
    if (state === "bad") return { fill: C.bad, stroke: C.badS, w: 2.4 };
    if (state === "ok") return { fill: C.ok, stroke: C.okS, w: 2.4 };
    if (state === "hl") return { fill: C.hl, stroke: C.hlS, w: 2.4 };
    return { fill: plainFill || C.cell, stroke: plainStroke || C.stroke, w: 1.3 };
  }
  function hasFocus(f) {
    var any = function (o) { if (!o) return false; if (Array.isArray(o)) return o.length > 0; return Object.keys(o).some(function (k) { return (o[k] || []).length; }); };
    return any(f.hl) || any(f.ok) || any(f.bad) || (f.path && f.path.length) || any(f.edges_hl);
  }

  // A scene is a list of primitives (keyed SVG elements) plus effects.
  function Scene(ctx) { this.p = []; this.fx = []; this.h = 100; this.w = 0; this.ctx = ctx; }
  Scene.prototype.add = function (k, tag, a, o) {
    o = o || {};
    this.p.push({ k: k, tag: tag, a: a, tx: o.tx, l: o.l == null ? 2 : o.l, cls: o.cls || "", en: o.en, op: o.op == null ? 1 : o.op });
  };
  Scene.prototype.token = function (pts, color, text) { if (pts && pts.length > 1) this.fx.push({ type: "token", pts: pts, color: color || C.token, text: text }); };
  Scene.prototype.pulse = function (x, y, w, h, color) { this.fx.push({ type: "pulse", x: x, y: y, w: w, h: h, color: color || C.hlS }); };
  Scene.prototype.fly = function (from, to, text, color) { this.fx.push({ type: "fly", from: from, to: to, text: text, color: color || C.pri }); };

  function shadow(ctx) { return "url(#lcvsh-" + ctx.uid + ")"; }
  function marker(ctx, name) { return "url(#lcvar-" + ctx.uid + "-" + name + ")"; }

  // ── array ────────────────────────────────────────────────────────────────
  function arrayVals(spec, f, name) {
    var r = (spec.rows || []).filter(function (x) { return x[0] === name; })[0];
    var vals = r ? r[1].slice() : [];
    var set = (f && f.set || {})[name] || {};
    Object.keys(set).forEach(function (k) { vals[+k] = set[k]; });
    return vals;
  }
  function buildArray(sc, spec, f, W, ctx, prev) {
    if (f.rows_after) spec = Object.assign({}, spec, { rows: f.rows_after });     // rows that grow / shrink in the example
    var pspec = prev && prev.rows_after ? Object.assign({}, spec, { rows: prev.rows_after }) : spec;
    var rows = spec.rows || [];
    var n = Math.max.apply(null, rows.map(function (r) { return r[1].length; }).concat([1]));
    var labelW = clamp(7.2 * Math.max.apply(null, rows.map(function (r) { return r[0].length; })) + 18, 54, 140);
    var cw = clamp((W - labelW - 24) / n, 24, 60), ch = 40;
    var y = 10, focus = hasFocus(f);
    rows.forEach(function (r, ri) {
      var name = r[0], vals = arrayVals(spec, f, name), pvals = prev ? arrayVals(pspec, prev, name) : null;
      var lv = ctx.ptrLv[name] || 0;
      var top = y + (lv ? lv * 16 + 6 : 0);
      sc.add("lab:" + name, "text", { x: labelW - 12, y: top + ch / 2 + 4.5, "text-anchor": "end", "font-size": 12.5, "font-weight": 700, fill: C.mute }, { tx: name, l: 3 });
      var win = (f.win || {})[name];
      if (win) sc.add("win:" + name, "rect", { x: labelW + win[0] * cw - 4, y: top - 5, width: (win[1] - win[0] + 1) * cw + 2, height: ch + 10, rx: 11,
                                              fill: C.win, stroke: C.pri, "stroke-width": 2, "stroke-dasharray": "6 4" }, { l: 0, cls: "lcv-flow-slow" });
      vals.forEach(function (v, i) {
        var st = stateOf(f, function (k) { return (f[k] || {})[name]; }, i);
        var col = colors(st);
        var x = labelW + i * cw;
        var dim = win && (i < win[0] || i > win[1]) ? 0.45 : 1;
        sc.add("c:" + name + ":" + i, "rect", { x: x + 3, y: top, width: cw - 6, height: ch, rx: 9, fill: col.fill, stroke: col.stroke, "stroke-width": col.w, filter: shadow(ctx) }, { op: dim });
        sc.add("t:" + name + ":" + i, "text", { x: x + cw / 2, y: top + ch / 2 + 5, "text-anchor": "middle", "font-size": cw < 32 ? 11.5 : 14, "font-weight": 700, fill: C.text },
               { tx: fit(v === null ? "·" : v, Math.max(2, Math.floor(cw / 8.4))), l: 3, op: dim });
        if (ri === 0) sc.add("ix:" + i, "text", { x: x + cw / 2, y: top + ch + 14, "text-anchor": "middle", "font-size": 9.5, fill: C.mute }, { tx: i, l: 3 });
        if (pvals && String(pvals[i]) !== String(v)) sc.pulse(x + 3, top, cw - 6, ch, st === "bad" ? C.badS : st === "ok" ? C.okS : C.hlS);
      });
      var ptr = (f.ptr || {})[name] || {}, stack = {};
      Object.keys(ptr).forEach(function (pn) {
        var i = ptr[pn], lvl = (stack[i] = (stack[i] || 0) + 1);
        var x = i < 0 ? labelW - 6 : labelW + i * cw + cw / 2;
        sc.add("p:" + name + ":" + pn, "text", { x: x, y: top - 8 - (lvl - 1) * 16, "text-anchor": "middle", "font-size": 12, "font-weight": 800, fill: C.pri },
               { tx: pn + (i < 0 ? " (before)" : "") + " ▾", l: 3 });
      });
      y = top + ch + (ri === 0 ? 26 : 16);
    });
    sc.h = y + 4;
  }

  // ── grid ─────────────────────────────────────────────────────────────────
  function buildGrid(sc, spec, f, W, ctx, prev) {
    var g0 = spec.grid || [[]], R = g0.length, Cn = Math.max.apply(null, g0.map(function (r) { return r.length; }));
    var cs = clamp(Math.min((W - 44) / Cn, 380 / R), 20, 54), ox = 28, oy = 20;
    var vals = g0.map(function (r) { return r.slice(); }), pv = g0.map(function (r) { return r.slice(); });
    (f.set || []).forEach(function (t) { if (vals[t[0]]) vals[t[0]][t[1]] = t[2]; });
    if (prev) (prev.set || []).forEach(function (t) { if (pv[t[0]]) pv[t[0]][t[1]] = t[2]; });
    var focus = hasFocus(f);
    var onPath = function (r, c) { return hasRC(f.path, r, c); };
    for (var r = 0; r < R; r++) for (var c = 0; c < Cn; c++) {
      var st = hasRC(f.bad, r, c) ? "bad" : hasRC(f.ok, r, c) ? "ok" : hasRC(f.hl, r, c) ? "hl" : "";
      var col = colors(st, onPath(r, c) ? C.priL : C.cell, onPath(r, c) ? C.pri : C.stroke);
      var op = focus && !st && !onPath(r, c) ? 0.55 : 1;
      sc.add("g:" + r + ":" + c, "rect", { x: ox + c * cs + 1.5, y: oy + r * cs + 1.5, width: cs - 3, height: cs - 3, rx: 6, fill: col.fill, stroke: col.stroke, "stroke-width": col.w, filter: shadow(ctx) }, { op: op });
      var v = (vals[r] || [])[c];
      sc.add("gt:" + r + ":" + c, "text", { x: ox + c * cs + cs / 2, y: oy + r * cs + cs / 2 + 4.5, "text-anchor": "middle", "font-size": cs < 28 ? 10.5 : 13.5, "font-weight": 700, fill: C.text },
             { tx: v === undefined || v === null ? "" : fit(v, Math.max(2, Math.floor(cs / 8))), l: 3, op: op });
      if (prev && String((pv[r] || [])[c]) !== String(v)) sc.pulse(ox + c * cs + 1.5, oy + r * cs + 1.5, cs - 3, cs - 3, st === "bad" ? C.badS : C.okS);
    }
    for (var c2 = 0; c2 < Cn; c2++) sc.add("gx:" + c2, "text", { x: ox + c2 * cs + cs / 2, y: oy - 5, "text-anchor": "middle", "font-size": 9.5, fill: C.mute }, { tx: c2, l: 3 });
    for (var r2 = 0; r2 < R; r2++) sc.add("gy:" + r2, "text", { x: ox - 8, y: oy + r2 * cs + cs / 2 + 3, "text-anchor": "end", "font-size": 9.5, fill: C.mute }, { tx: r2, l: 3 });
    if (f.path && f.path.length) {
      var pts = f.path.map(function (p) { return [ox + p[1] * cs + cs / 2, oy + p[0] * cs + cs / 2]; });
      // on top of the cells (layer 3), semi-transparent so the numbers stay readable
      sc.add("path", "path", { d: "M" + pts.map(function (p) { return p[0] + "," + p[1]; }).join(" L"), fill: "none", stroke: C.pri, "stroke-width": 4,
                               "stroke-linecap": "round", "stroke-linejoin": "round", "stroke-opacity": 0.55 }, { l: 3, cls: "lcv-flow" });
      pts.forEach(function (p, k) {
        var r0 = f.path[k], cx = ox + r0[1] * cs + 8, cy = oy + r0[0] * cs + 8;       // order badge in the cell's corner
        sc.add("pp:" + k, "circle", { cx: cx, cy: cy, r: 6.5, fill: k === 0 ? C.okS : C.pri, stroke: "#fff", "stroke-width": 1.5 }, { l: 3 });
        sc.add("ppt:" + k, "text", { x: cx, y: cy + 3.2, "text-anchor": "middle", "font-size": 8.5, "font-weight": 800, fill: "#fff" }, { tx: k + 1, l: 3 });
      });
      sc.token(pts, C.token);
    }
    sc.h = oy + R * cs + 12;
  }

  // ── binary tree (level-order list) and nested trees (trie, recursion tree) ──
  function levelToHier(list) {
    if (!list || !list.length || list[0] === null) return null;
    var root = { name: list[0], children: [] }, q = [root], i = 1;
    while (q.length && i < list.length) {
      var node = q.shift();
      [0, 1].forEach(function (side) {
        if (i < list.length) {
          var v = list[i++];
          var child = v === null ? { name: null, ghost: true, children: [] } : { name: v, children: [] };
          node.children[side] = child;
          if (v !== null) q.push(child);
        }
      });
    }
    (function clean(n) {
      if (!n.children.length) { delete n.children; return; }
      if (n.children.length === 1) n.children.push({ name: null, ghost: true });
      if (n.children.every(function (c) { return c.ghost; })) { delete n.children; return; }
      n.children.forEach(function (c) { if (!c.ghost) clean(c); });
    })(root);
    return root;
  }
  function buildHier(sc, data, f, W, ctx, nested) {
    if (!data) { sc.add("empty", "text", { x: 20, y: 30, fill: C.mute, "font-size": 13 }, { tx: "(empty tree)", l: 3 }); sc.h = 50; return; }
    var root = d3.hierarchy(data, function (d) { return d.children; });
    var leaves = root.leaves().length;
    var H = Math.max(120, Math.min(80 * (root.height + 1), 460));
    var w = Math.max(W - 50, Math.min(leaves * (nested ? 92 : 70), 2200));
    d3.tree().size([w, H - 56]).separation(function (a, b) { return a.parent === b.parent ? 1 : 1.3; })(root);
    var seen = {};
    root.each(function (d) {                                  // stable keys: value (+ occurrence), so nodes move between frames
      if (d.data.ghost) return;
      if (nested) { d.key = d.ancestors().reverse().map(function (a) { return a.data.name; }).join("/"); return; }
      var v = String(d.data.name); seen[v] = (seen[v] || 0) + 1; d.key = v + "#" + seen[v];
    });
    var ox = 25, oy = 28;
    var focus = hasFocus(f);
    var st = function (d) { return stateOf(f, function (k) { return f[k]; }, d.data.name); };
    root.links().forEach(function (l) {
      if (l.target.data.ghost) return;
      var active = st(l.source) && st(l.target);
      sc.add("e:" + l.target.key, "line", { x1: ox + l.source.x, y1: oy + l.source.y, x2: ox + l.target.x, y2: oy + l.target.y,
                                             stroke: active ? C.pri : C.line, "stroke-width": active ? 3 : 1.8, "stroke-linecap": "round" },
             { l: 1, cls: active ? "lcv-flow" : "", op: focus && !active ? 0.5 : 1 });
    });
    root.descendants().forEach(function (d) {
      if (d.data.ghost) return;
      var s = st(d), col = colors(s, "#ffffff", C.pri), v = d.data.name, x = ox + d.x, y = oy + d.y, op = focus && !s ? 0.55 : 1;
      if (nested) {
        var tw = Math.max(32, String(v).length * 7.6 + 18);
        sc.add("n:" + d.key, "rect", { x: x - tw / 2, y: y - 14, width: tw, height: 28, rx: 14, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: op, en: { y: y - 40 } });
      } else {
        sc.add("n:" + d.key, "circle", { cx: x, cy: y, r: 19, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: op });
      }
      sc.add("nt:" + d.key, "text", { x: x, y: y + 4.8, "text-anchor": "middle", "font-size": 13, "font-weight": 800, fill: C.text }, { tx: fit(v, nested ? 15 : 6), l: 3, op: op });
      var lab = (f.label || {})[String(v)];
      if (lab !== undefined) {
        var lw = String(lab).length * 6.6 + 12, ly = y + (nested ? 15 : 22);
        sc.add("lb:" + d.key, "rect", { x: x - lw / 2, y: ly, width: lw, height: 17, rx: 8.5, fill: C.pri }, { l: 3 });
        sc.add("lbt:" + d.key, "text", { x: x, y: ly + 12.3, "text-anchor": "middle", "font-size": 10.5, "font-weight": 700, fill: "#ffffff" }, { tx: lab, l: 3 });
      }
    });
    // flow: a token runs from the root down to the nodes the step is about (the recursion / search path)
    var targets = root.descendants().filter(function (d) { return !d.data.ghost && d.depth > 0 && (st(d) === "ok" || st(d) === "hl" || st(d) === "bad"); });
    targets.sort(function (a, b) { return b.depth - a.depth; });
    targets.slice(0, 2).forEach(function (t) {
      sc.token(t.ancestors().reverse().map(function (a) { return [ox + a.x, oy + a.y]; }), st(t) === "bad" ? C.badS : C.token);
    });
    sc.h = H + 22;
    sc.w = w + 50;
  }

  // ── linked list ──────────────────────────────────────────────────────────
  function buildList(sc, spec, f, W, ctx, prev) {
    var vals = f.order || spec.nodes || [];
    var n = vals.length, nw = clamp((W - 70) / Math.max(n, 1) - 28, 40, 66), gap = clamp((W - 50 - n * nw) / Math.max(n, 1), 24, 40);
    var y = spec.randoms ? 74 : 40, x0 = 26, focus = hasFocus(f);
    var occ = {}, keys = vals.map(function (v) { var s = String(v); occ[s] = (occ[s] || 0) + 1; return s + "#" + occ[s]; });
    var xs = vals.map(function (_, i) { return x0 + i * (nw + gap); });
    var st = function (i) { return has(f.bad, i) ? "bad" : has(f.ok, i) ? "ok" : has(f.hl, i) ? "hl" : ""; };
    vals.forEach(function (v, i) {
      var col = colors(st(i), "#ffffff", C.pri), op = focus && !st(i) ? 0.6 : 1;
      sc.add("n:" + keys[i], "rect", { x: xs[i], y: y, width: nw, height: 38, rx: 10, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: op });
      sc.add("nt:" + keys[i], "text", { x: xs[i] + nw / 2, y: y + 24, "text-anchor": "middle", "font-size": 14, "font-weight": 800, fill: C.text }, { tx: fit(v, 6), l: 3, op: op });
      if (i < n - 1) sc.add("a:" + keys[i], "line", { x1: xs[i] + nw + 2, y1: y + 19, x2: xs[i + 1] - 4, y2: y + 19, stroke: C.line, "stroke-width": 2.2, "marker-end": marker(ctx, "line") }, { l: 1 });
    });
    var cyc = spec.cycle !== undefined && spec.cycle !== null && !f.order;
    if (n && !cyc && !f.order) sc.add("none", "text", { x: xs[n - 1] + nw + 10, y: y + 24, "font-size": 12, fill: C.mute }, { tx: "→ None", l: 3 });
    if (n && cyc) {
      var a = xs[n - 1] + nw / 2, b = xs[spec.cycle] + nw / 2;
      sc.add("cyc", "path", { d: "M" + a + "," + (y + 38) + " C" + a + "," + (y + 92) + " " + b + "," + (y + 92) + " " + b + "," + (y + 41),
                              fill: "none", stroke: C.badS, "stroke-width": 2.4, "marker-end": marker(ctx, "bad") }, { l: 1, cls: "lcv-flow" });
    }
    if (spec.randoms && !f.order) spec.randoms.forEach(function (t, i) {
      if (t === null || t === undefined) return;
      var a2 = xs[i] + nw / 2, b2 = xs[t] + nw / 2, h = 26 + 10 * Math.abs(i - t);
      sc.add("r:" + i, "path", { d: "M" + a2 + "," + y + " C" + a2 + "," + (y - h) + " " + b2 + "," + (y - h) + " " + b2 + "," + (y - 3),
                                 fill: "none", stroke: C.rand, "stroke-width": 1.8, "marker-end": marker(ctx, "rand") }, { l: 1, cls: "lcv-flow" });
    });
    var stack = {}, far = -1;
    Object.keys(f.ptr || {}).forEach(function (k) {
      var i = f.ptr[k], lvl = (stack[i] = (stack[i] || 0) + 1);
      far = Math.max(far, i);
      var x = i < 0 ? x0 - 4 : xs[i] + nw / 2;
      sc.add("p:" + k, "text", { x: x, y: y + 38 + 17 * lvl + 3, "text-anchor": "middle", "font-size": 12, "font-weight": 800, fill: C.pri }, { tx: "▴ " + k + (i < 0 ? " (dummy)" : ""), l: 3 });
    });
    ["ok", "hl", "bad"].forEach(function (k) { (f[k] || []).forEach(function (i) { far = Math.max(far, i); }); });
    // flow: walk the list from the head to the furthest node this step is about (round the cycle if there is one)
    if (n > 1) {
      var to = far > 0 ? far : (cyc ? n - 1 : 0), pts = [];
      for (var i = 0; i <= to; i++) pts.push([xs[i] + nw / 2, y + 19]);
      if (cyc && to === n - 1) { pts.push([xs[n - 1] + nw / 2, y + 60]); pts.push([xs[spec.cycle] + nw / 2, y + 60]); pts.push([xs[spec.cycle] + nw / 2, y + 19]); }
      sc.token(pts, C.token);
    }
    sc.h = y + 38 + 24 + 17 * Math.max(1, Math.max.apply(null, [0].concat(Object.keys(stack).map(function (k) { return stack[k]; })))) + (cyc ? 40 : 0);
  }

  // ── graph ────────────────────────────────────────────────────────────────
  function graphLayout(spec, W, H) {
    var nodes = (spec.nodes || []).map(function (id) { return { id: id }; });
    var links = (spec.edges || []).map(function (e) { return { source: e[0], target: e[1], label: e[2] }; });
    var sim = d3.forceSimulation(nodes).force("link", d3.forceLink(links).id(function (d) { return d.id; }).distance(Math.min(120, W / 5)))
      .force("charge", d3.forceManyBody().strength(-520)).force("center", d3.forceCenter(W / 2, H / 2)).force("collide", d3.forceCollide(40)).stop();
    for (var i = 0; i < 320; i++) sim.tick();
    var pos = {};
    nodes.forEach(function (d) { pos[String(d.id)] = [clamp(d.x, 48, W - 48), clamp(d.y, 32, H - 32)]; });
    return pos;
  }
  function buildGraph(sc, spec, f, W, ctx) {
    var H = 300;
    if (!ctx.gpos || ctx.gposW !== W) { ctx.gpos = graphLayout(spec, W, H); ctx.gposW = W; }
    var pos = ctx.gpos, focus = hasFocus(f);
    var st = function (id) { return stateOf(f, function (k) { return f[k]; }, id); };
    var ehl = (f.edges_hl || []).map(function (e) { return String(e[0]) + "→" + String(e[1]); });
    (spec.edges || []).forEach(function (e) {
      var a = String(e[0]), b = String(e[1]), p = pos[a], q = pos[b];
      // flowing edges: the ones named by the step; otherwise processed → newly reached (the BFS / DFS frontier),
      // or, when nothing is being reached any more, the edges between processed nodes (the answer path)
      var anyHl = (f.hl || []).length > 0, sa = st(a), sb = st(b);
      var hot = ehl.length ? (ehl.indexOf(a + "→" + b) >= 0 || (!spec.directed && ehl.indexOf(b + "→" + a) >= 0))
              : anyHl ? ((sa === "ok" && sb === "hl") || (!spec.directed && sa === "hl" && sb === "ok"))
              : (sa === "ok" && sb === "ok");
      var dx = q[0] - p[0], dy = q[1] - p[1], len = Math.sqrt(dx * dx + dy * dy) || 1, rr = 26;
      var x1 = p[0] + dx / len * rr, y1 = p[1] + dy / len * rr, x2 = q[0] - dx / len * (rr + 3), y2 = q[1] - dy / len * (rr + 3);
      sc.add("e:" + a + ">" + b, "line", { x1: x1, y1: y1, x2: x2, y2: y2, stroke: hot ? C.okS : C.line, "stroke-width": hot ? 3.2 : 1.8,
                                           "marker-end": spec.directed ? marker(ctx, hot ? "ok" : "line") : null }, { l: 1, cls: hot ? "lcv-flow" : "", op: focus && !hot ? 0.45 : 1 });
      if (e[2]) sc.add("el:" + a + ">" + b, "text", { x: (p[0] + q[0]) / 2, y: (p[1] + q[1]) / 2 - 7, "text-anchor": "middle", "font-size": 12, "font-weight": 800, fill: C.pri,
                                                       stroke: "#fff", "stroke-width": 3, "paint-order": "stroke" }, { tx: e[2], l: 3 });
      if (hot) sc.token(!spec.directed && sa === "hl" && sb === "ok" ? [[x2, y2], [x1, y1]] : [[x1, y1], [x2, y2]], C.token);
    });
    (spec.nodes || []).forEach(function (id) {
      var k = String(id), p = pos[k], s = st(k), col = colors(s, "#ffffff", C.pri), op = focus && !s ? 0.55 : 1, wide = k.length > 3;
      if (wide) sc.add("n:" + k, "rect", { x: p[0] - k.length * 4 - 10, y: p[1] - 15, width: k.length * 8 + 20, height: 30, rx: 15, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: op });
      else sc.add("n:" + k, "circle", { cx: p[0], cy: p[1], r: 23, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: op });
      sc.add("nt:" + k, "text", { x: p[0], y: p[1] + 4.8, "text-anchor": "middle", "font-size": 12.5, "font-weight": 800, fill: C.text }, { tx: k, l: 3, op: op });
      var lab = (f.label || {})[k];
      if (lab) sc.add("lb:" + k, "text", { x: p[0], y: p[1] + 40, "text-anchor": "middle", "font-size": 11, "font-weight": 800, fill: C.pri, stroke: "#fff", "stroke-width": 3, "paint-order": "stroke" }, { tx: lab, l: 3 });
    });
    sc.h = H;
  }

  // ── tokens row (stack and hash map) ─────────────────────────────────────
  function tokensRow(sc, toks, cur, W, y) {
    var cw = clamp((W - 24) / Math.max(toks.length, 1), 28, 70), centers = [];
    toks.forEach(function (t, i) {
      var on = i === cur, done = cur !== undefined && i < cur;
      sc.add("tk:" + i, "rect", { x: 12 + i * cw, y: y, width: cw - 5, height: 32, rx: 8, fill: on ? C.hl : done ? C.priL : "#ffffff",
                                  stroke: on ? C.hlS : done ? "#c7d2fe" : C.stroke, "stroke-width": on ? 2.4 : 1.2 });
      sc.add("tkt:" + i, "text", { x: 12 + i * cw + cw / 2 - 2.5, y: y + 21, "text-anchor": "middle", "font-size": 13, "font-weight": 700, fill: C.text }, { tx: fit(t, Math.floor(cw / 8)), l: 3 });
      centers.push([12 + i * cw + cw / 2 - 2.5, y + 16]);
    });
    if (cur !== undefined && toks.length) sc.add("tkptr", "text", { x: centers[Math.min(cur, toks.length - 1)][0], y: y + 48, "text-anchor": "middle", "font-size": 12, "font-weight": 800, fill: C.pri }, { tx: "▴ now", l: 3 });
    return { y: y + 58, centers: centers };
  }
  function buildStack(sc, spec, f, W, ctx, prev) {
    var row = tokensRow(sc, spec.tokens || [], f.i, W, 10);
    var st = f.stack || [], bw = Math.min(190, W - 50), x = 34;
    sc.add("stlab", "text", { x: x, y: row.y + 10, "font-size": 11.5, "font-weight": 700, fill: C.mute }, { tx: "stack (top ↑)", l: 3 });
    var maxLen = ctx.maxStack || 1, base = row.y + 24 + maxLen * 32;
    st.forEach(function (v, i) {
      var top = i === st.length - 1, col = top && f.bad ? colors("bad") : top ? colors("ok") : colors("", "#ffffff", C.pri);
      var yy = base - (i + 1) * 32;
      sc.add("s:" + i + ":" + v, "rect", { x: x, y: yy, width: bw, height: 28, rx: 7, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { en: { y: yy - 46 } });
      sc.add("st:" + i + ":" + v, "text", { x: x + bw / 2, y: yy + 19, "text-anchor": "middle", "font-size": 13, "font-weight": 800, fill: C.text }, { tx: fit(v, 24), l: 3, en: { y: yy - 27 } });
    });
    if (!st.length) sc.add("stempty", "text", { x: x + 10, y: base - 10, "font-size": 12.5, fill: C.mute }, { tx: "(empty)", l: 3 });
    sc.add("stbase", "line", { x1: x - 8, x2: x + bw + 8, y1: base + 3, y2: base + 3, stroke: C.text, "stroke-width": 2.4, "stroke-linecap": "round" }, { l: 1 });
    if (f.i !== undefined && st.length && row.centers[f.i]) {
      var pst = prev && prev.stack || [];
      if (st.length >= pst.length) sc.fly(row.centers[f.i], [x + bw / 2, base - st.length * 32 + 14], (spec.tokens || [])[f.i], f.bad ? C.badS : C.pri);
    }
    sc.h = base + 16;
  }
  function buildMap(sc, spec, f, W, ctx, prev) {
    var row = tokensRow(sc, spec.tokens || [], f.i, W, 10);
    var m = f.map || {}, pm = prev && prev.map || {}, keys = Object.keys(m), kw = Math.min(200, W / 2 - 40), vw = Math.min(280, W - kw - 70);
    sc.add("mlab", "text", { x: 22, y: row.y + 10, "font-size": 11.5, "font-weight": 700, fill: C.mute }, { tx: "hash map: key → value", l: 3 });
    keys.forEach(function (k, i) {
      var yy = row.y + 22 + i * 32, changed = !(k in pm) || String(pm[k]) !== String(m[k]);
      sc.add("mk:" + k, "rect", { x: 22, y: yy, width: kw, height: 27, rx: 7, fill: C.priL, stroke: C.pri, "stroke-width": 1.6, filter: shadow(ctx) }, { en: { x: -kw } });
      sc.add("mkt:" + k, "text", { x: 32, y: yy + 18, "font-size": 13, "font-weight": 800, fill: C.text }, { tx: fit(k, Math.floor(kw / 8)), l: 3 });
      sc.add("ma:" + k, "text", { x: 22 + kw + 9, y: yy + 18, "font-size": 14, fill: C.mute }, { tx: "→", l: 3 });
      sc.add("mv:" + k, "rect", { x: 22 + kw + 28, y: yy, width: vw, height: 27, rx: 7, fill: changed && prev ? C.hl : "#ffffff", stroke: changed && prev ? C.hlS : C.stroke, "stroke-width": changed && prev ? 2 : 1.2, filter: shadow(ctx) });
      sc.add("mvt:" + k, "text", { x: 22 + kw + 38, y: yy + 18, "font-size": 13, fill: C.text }, { tx: fit(m[k], Math.floor(vw / 7.6)), l: 3 });
      if (changed && prev && f.i !== undefined && row.centers[f.i]) sc.fly(row.centers[f.i], [22 + kw / 2, yy + 13], (spec.tokens || [])[f.i], C.pri);
    });
    sc.h = row.y + 32 + Math.max(ctx.maxMap || 1, 1) * 32;
  }

  // ── intervals ────────────────────────────────────────────────────────────
  function buildIntervals(sc, spec, f, W, ctx) {
    var items = spec.items || [], out = f.out || [];
    var x = d3.scaleLinear().domain(ctx.ivDomain).range([34, W - 24]);
    var focus = hasFocus(f), y = 14;
    items.forEach(function (iv, i) {
      var s = has(f.bad, i) ? "bad" : has(f.hl, i) ? "hl" : "", col = colors(s, C.priL, C.pri), op = focus && !s ? 0.55 : 1;
      sc.add("iv:" + i, "rect", { x: x(iv[0]), y: y + i * 30, width: Math.max(8, x(iv[1]) - x(iv[0])), height: 22, rx: 7, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: op });
      sc.add("ivt:" + i, "text", { x: x(iv[0]) + 6, y: y + i * 30 + 15.5, "font-size": 11.5, "font-weight": 800, fill: C.text }, { tx: "[" + iv[0] + ", " + iv[1] + "]", l: 3, op: op });
    });
    var yo = y + items.length * 30 + 12;
    sc.add("oLab", "text", { x: 34, y: yo + 11, "font-size": 11.5, fill: C.okS, "font-weight": 800 }, { tx: out.length ? "result" : "", l: 3 });
    out.forEach(function (iv, i) {
      sc.add("o:" + i, "rect", { x: x(iv[0]), y: yo + 18, width: Math.max(8, x(iv[1]) - x(iv[0])), height: 22, rx: 7, fill: C.ok, stroke: C.okS, "stroke-width": 2.2, filter: shadow(ctx) }, { en: { width: 0 } });
      sc.add("ot:" + i, "text", { x: x(iv[0]) + 6, y: yo + 33.5, "font-size": 11.5, "font-weight": 800, fill: C.text }, { tx: "[" + iv[0] + ", " + iv[1] + "]", l: 3 });
    });
    var ya = yo + 52;
    sc.add("axis", "line", { x1: 34, x2: W - 24, y1: ya, y2: ya, stroke: C.mute, "stroke-width": 1.4 }, { l: 1 });
    x.ticks(Math.min(14, ctx.ivDomain[1] - ctx.ivDomain[0])).forEach(function (t) {
      if (Math.round(t) !== t) return;
      sc.add("tk:" + t, "line", { x1: x(t), x2: x(t), y1: ya, y2: ya + 5, stroke: C.mute }, { l: 1 });
      sc.add("tkt:" + t, "text", { x: x(t), y: ya + 17, "text-anchor": "middle", "font-size": 10, fill: C.mute }, { tx: t, l: 3 });
    });
    sc.h = ya + 26;
  }

  // ── bits ─────────────────────────────────────────────────────────────────
  function buildBits(sc, spec, f, W, ctx, prev) {
    var w = spec.width || 8, rows = f.rows || [], cw = clamp((W - 170) / w, 20, 38);
    var prevRows = {};
    (prev && prev.rows || []).forEach(function (r) { prevRows[r[0]] = Number(r[1]); });
    rows.forEach(function (r, ri) {
      var y = 14 + ri * 38, v = Number(r[1]), lab = String(r[0]);
      sc.add("bl:" + lab, "text", { x: 104, y: y + 20, "text-anchor": "end", "font-size": 12.5, "font-weight": 700, fill: C.mute }, { tx: fit(lab, 13), l: 3 });
      for (var b = w - 1; b >= 0; b--) {
        var bit = Math.floor(v / Math.pow(2, b)) % 2, x = 112 + (w - 1 - b) * cw;
        sc.add("b:" + lab + ":" + b, "rect", { x: x, y: y, width: cw - 4, height: 30, rx: 6, fill: bit ? "#c7d2fe" : "#ffffff", stroke: bit ? C.pri : C.stroke, "stroke-width": bit ? 2.2 : 1.2, filter: shadow(ctx) });
        sc.add("bt:" + lab + ":" + b, "text", { x: x + cw / 2 - 2, y: y + 20, "text-anchor": "middle", "font-size": 14, "font-weight": 800, fill: C.text }, { tx: bit, l: 3 });
        if (lab in prevRows && (Math.floor(prevRows[lab] / Math.pow(2, b)) % 2) !== bit) sc.pulse(x, y, cw - 4, 30, C.pri);
      }
      sc.add("bv:" + lab, "text", { x: 112 + w * cw + 10, y: y + 20, "font-size": 13, "font-weight": 700, fill: C.mute }, { tx: "= " + v, l: 3 });
    });
    sc.h = 22 + Math.max(ctx.maxBits || 1, 1) * 38;
  }

  // ── flow: the steps of a group's general approach ───────────────────────
  function buildFlow(sc, spec, f, W, ctx) {
    var steps = spec.steps || [], n = steps.length, perRow = W > 760 ? n : W > 360 ? Math.ceil(n / 2) : 1;
    var bw = Math.min(210, (W - 30) / perRow - 28), bh = 60;
    var pos = steps.map(function (_, i) { var row = Math.floor(i / perRow), col = i % perRow; if (row % 2) col = perRow - 1 - col; return [16 + col * (bw + 28), 14 + row * (bh + 34)]; });
    var ends = [];
    steps.forEach(function (t, i) {
      if (i) {
        var a = pos[i - 1], b = pos[i], same = a[1] === b[1];
        var x1 = same ? (a[0] < b[0] ? a[0] + bw : a[0]) : a[0] + bw / 2, y1 = same ? a[1] + bh / 2 : a[1] + bh;
        var x2 = same ? (a[0] < b[0] ? b[0] - 3 : b[0] + bw + 3) : b[0] + bw / 2, y2 = same ? b[1] + bh / 2 : b[1] - 3;
        var active = f.at === i;
        sc.add("a:" + i, "line", { x1: x1, y1: y1, x2: x2, y2: y2, stroke: active ? C.hlS : C.pri, "stroke-width": active ? 3 : 2, "marker-end": marker(ctx, active ? "hl" : "pri") }, { l: 1, cls: active ? "lcv-flow" : "" });
        ends[i] = [[x1, y1], [x2, y2]];
      }
      var on = f.at === i, past = f.at !== undefined && i < f.at;
      var col = on ? colors("hl") : past ? colors("ok") : colors("", C.priL, C.pri);
      sc.add("s:" + i, "rect", { x: pos[i][0], y: pos[i][1], width: bw, height: bh, rx: 12, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: f.at !== undefined && !on && !past ? 0.7 : 1 });
      sc.add("sn:" + i, "text", { x: pos[i][0] + 11, y: pos[i][1] + 16, "font-size": 10, "font-weight": 800, fill: C.pri }, { tx: "STEP " + (i + 1), l: 3 });
      var words = String(t).split(/\s+/), lines = [""], maxc = Math.floor((bw - 18) / 6.7);
      words.forEach(function (w) { var cur = lines[lines.length - 1]; if ((cur + " " + w).trim().length > maxc) lines.push(w); else lines[lines.length - 1] = (cur + " " + w).trim(); });
      lines.slice(0, 2).forEach(function (ln, k) {
        sc.add("st:" + i + ":" + k, "text", { x: pos[i][0] + 11, y: pos[i][1] + 34 + k * 14.5, "font-size": 11.8, "font-weight": 600, fill: C.text },
               { tx: k === 1 && lines.length > 2 ? fit(ln, maxc - 1) + "…" : ln, l: 3 });
      });
    });
    if (f.at && ends[f.at]) sc.token(ends[f.at], C.token);
    sc.h = 22 + Math.ceil(n / perRow) * (bh + 34);
  }

  var BUILD = { array: buildArray, grid: buildGrid, list: buildList, graph: buildGraph, stack: buildStack, map: buildMap,
                intervals: buildIntervals, bits: buildBits, flow: buildFlow,
                tree: function (sc, s, f, W, ctx) { buildHier(sc, levelToHier(f.tree_after || s.tree), f, W, ctx, false); },
                ntree: function (sc, s, f, W, ctx) { buildHier(sc, f.root_after || s.root, f, W, ctx, true); } };

  // Layout facts that must not change between frames (so nothing jumps)
  function context(spec, frames, uid) {
    var ctx = { uid: uid, ptrLv: {} };
    frames.forEach(function (f) {
      Object.keys(f.ptr || {}).forEach(function (row) {
        if (spec.type !== "array") return;
        var cnt = {}, m = 0;
        Object.keys(f.ptr[row]).forEach(function (k) { var i = f.ptr[row][k]; cnt[i] = (cnt[i] || 0) + 1; m = Math.max(m, cnt[i]); });
        ctx.ptrLv[row] = Math.max(ctx.ptrLv[row] || 0, m);
      });
      ctx.maxStack = Math.max(ctx.maxStack || 1, (f.stack || []).length);
      ctx.maxMap = Math.max(ctx.maxMap || 1, Object.keys(f.map || {}).length);
      ctx.maxBits = Math.max(ctx.maxBits || 1, (f.rows || []).length);
    });
    if (spec.type === "intervals") {
      var all = (spec.items || []).slice();
      frames.forEach(function (f) { all = all.concat(f.out || []); });
      ctx.ivDomain = [d3.min(all, function (d) { return d[0]; }) - 1, d3.max(all, function (d) { return d[1]; }) + 1];
    }
    return ctx;
  }

  // ── renderer: keyed join with transitions, then the effects ─────────────
  function frames(spec) {
    if (spec.type === "flow") return (spec.steps || []).map(function (t, i) { return { at: i, note: "Step " + (i + 1) + ": " + t }; });
    return spec.frames && spec.frames.length ? spec.frames : [{ note: "" }];
  }
  function stepMs(st) {                    // the animation plus time to read the step's two lines of text
    var f = st.frames[st.i] || {}, words = String((f.cap || f.note || "") + " " + (f.detail || "")).split(/\s+/).length;
    return Math.round(Math.min(BASE_MS + 90 * words, 5200) / (st.speed || 1));
  }

  function buildScenes(st, W) {
    st.ctx = context(st.spec, st.frames, st.uid);
    st.scenes = st.frames.map(function (f, i) {
      var sc = new Scene(st.ctx);
      try { (BUILD[st.spec.type] || buildArray)(sc, st.spec, f, W, st.ctx, i ? st.frames[i - 1] : null); }
      catch (e) { sc.p = []; sc.add("err", "text", { x: 10, y: 22, fill: C.badS, "font-size": 13 }, { tx: "Diagram error: " + e.message, l: 3 }); sc.h = 40; }
      return sc;
    });
    st.H = Math.max.apply(null, st.scenes.map(function (s) { return s.h; }));
    st.VW = Math.max(W, Math.max.apply(null, st.scenes.map(function (s) { return s.w || 0; })));
    st.W = W;
  }

  function setupSvg(st, canvas) {
    d3.select(canvas).selectAll("*").remove();
    var svg = d3.select(canvas).append("svg").attr("width", "100%").attr("font-family", FONT).attr("class", "lcv-svg");
    var defs = svg.append("defs");
    defs.append("filter").attr("id", "lcvsh-" + st.uid).attr("x", "-20%").attr("y", "-20%").attr("width", "140%").attr("height", "150%")
      .append("feDropShadow").attr("dx", 0).attr("dy", 1.6).attr("stdDeviation", 1.6).attr("flood-color", "#0f172a").attr("flood-opacity", 0.16);
    var glow = defs.append("filter").attr("id", "lcvgl-" + st.uid).attr("x", "-100%").attr("y", "-100%").attr("width", "300%").attr("height", "300%");
    glow.append("feGaussianBlur").attr("stdDeviation", 3).attr("result", "b");
    var mg = glow.append("feMerge"); mg.append("feMergeNode").attr("in", "b"); mg.append("feMergeNode").attr("in", "SourceGraphic");
    [["line", C.line], ["pri", C.pri], ["ok", C.okS], ["bad", C.badS], ["rand", C.rand], ["hl", C.hlS]].forEach(function (m) {
      defs.append("marker").attr("id", "lcvar-" + st.uid + "-" + m[0]).attr("viewBox", "0 -5 10 10").attr("refX", 9).attr("refY", 0)
        .attr("markerUnits", "userSpaceOnUse").attr("markerWidth", 11).attr("markerHeight", 11)      // same size whatever the line width
        .attr("orient", "auto").append("path").attr("d", "M0,-4.5L10,0L0,4.5Z").attr("fill", m[1]);
    });
    st.layers = [0, 1, 2, 3, 4].map(function (l) { return svg.append("g").attr("class", "lcv-l" + l); });
    st.svg = svg;
  }

  function setAttrs(node, a) { Object.keys(a).forEach(function (k) { if (a[k] === null || a[k] === undefined) node.removeAttribute(k); else node.setAttribute(k, a[k]); }); }

  function apply(el, instant) {
    var st = el.__lc, sc = st.scenes[st.i], ver = ++st.ver;
    var dur = instant ? 0 : Math.min(950, stepMs(st) * 0.4);
    st.svg.attr("viewBox", "0 0 " + st.VW + " " + st.H).attr("height", st.H * Math.min(1, st.W / st.VW));
    el.querySelector(".lcv-canvas").style.setProperty("--lcv-dash", (1.1 / (st.speed || 1)).toFixed(2) + "s");
    for (var l = 0; l < 4; l++) {
      var data = sc.p.filter(function (d) { return d.l === l; });
      var sel = st.layers[l].selectChildren().data(data, function (d) { return d.k; });
      sel.exit().each(function () { var s = d3.select(this); if (dur) s.transition().duration(dur * 0.6).style("opacity", 0).remove(); else s.remove(); });
      var ent = sel.enter().append(function (d) { return document.createElementNS(NS, d.tag); })
        .each(function (d) { setAttrs(this, d.en ? Object.assign({}, d.a, d.en) : d.a); this.style.opacity = 0; });
      ent.merge(sel).each(function (d) {
        var node = this, s = d3.select(node);
        node.setAttribute("class", d.cls || "");
        if (d.tag === "text" && node.textContent !== String(d.tx === undefined ? "" : d.tx)) node.textContent = d.tx === undefined ? "" : d.tx;
        if (!dur) { s.interrupt(); setAttrs(node, d.a); node.style.opacity = d.op; return; }
        var t = s.transition().duration(dur).ease(d3.easeCubicInOut);
        Object.keys(d.a).forEach(function (k) { if (k === "filter" || k === "marker-end" || k === "paint-order") node.setAttribute(k, d.a[k]); else if (d.a[k] !== null && d.a[k] !== undefined) t.attr(k, d.a[k]); });
        t.style("opacity", d.op);
      });
      // keep the drawing order of the data (later = on top)
      st.layers[l].selectChildren().sort(function (a, b) { return data.indexOf(a) - data.indexOf(b); });
    }
    // effects
    var fxl = st.layers[4];
    fxl.selectAll("*").interrupt().remove();
    sc.fx.forEach(function (fx) { runFx(st, ver, fxl, fx, instant, dur); });
    paintControls(el);
  }

  function polyline(pts) {
    var cum = [0];
    for (var i = 1; i < pts.length; i++) cum.push(cum[i - 1] + Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]));
    return function (t) {
      var d = t * cum[cum.length - 1], i = 1;
      while (i < cum.length - 1 && cum[i] < d) i++;
      var seg = cum[i] - cum[i - 1] || 1, u = (d - cum[i - 1]) / seg;
      return [pts[i - 1][0] + (pts[i][0] - pts[i - 1][0]) * u, pts[i - 1][1] + (pts[i][1] - pts[i - 1][1]) * u];
    };
  }

  function runFx(st, ver, layer, fx, instant, dur) {
    if (fx.type === "token") {
      var at = polyline(fx.pts);
      var g = layer.append("g").attr("class", "lcv-token");
      g.append("circle").attr("r", 11).attr("fill", fx.color).attr("opacity", 0.22);
      g.append("circle").attr("r", 6).attr("fill", fx.color).attr("stroke", "#fff").attr("stroke-width", 2).attr("filter", "url(#lcvgl-" + st.uid + ")");
      if (instant) { var p = at(0.6); g.attr("transform", "translate(" + p[0] + "," + p[1] + ")"); return; }
      var travel = Math.max(700, stepMs(st) * 0.62);
      var loop = function () {
        if (st.ver !== ver || !g.node().isConnected) return;
        g.transition().delay(dur * 0.5).duration(travel).ease(d3.easeSinInOut).tween("move", function () {
          return function (t) {
            var q = at(t);
            g.attr("transform", "translate(" + q[0] + "," + q[1] + ")").attr("opacity", t < 0.07 ? t / 0.07 : t > 0.93 ? (1 - t) / 0.07 : 1);
          };
        }).on("end", function () { setTimeout(loop, 260); });
      };
      g.attr("opacity", 0); loop();
    } else if (fx.type === "pulse") {
      if (instant) return;
      layer.append("rect").attr("x", fx.x).attr("y", fx.y).attr("width", fx.w).attr("height", fx.h).attr("rx", 9)
        .attr("fill", "none").attr("stroke", fx.color).attr("stroke-width", 3).attr("opacity", 0.9)
        .transition().delay(dur * 0.6).duration(900).ease(d3.easeCubicOut)
        .attr("x", fx.x - 8).attr("y", fx.y - 8).attr("width", fx.w + 16).attr("height", fx.h + 16).attr("opacity", 0).remove();
    } else if (fx.type === "fly") {
      if (instant) return;
      var chip = layer.append("g").attr("transform", "translate(" + fx.from[0] + "," + fx.from[1] + ")").attr("opacity", 0);
      var tw = String(fx.text == null ? "" : fx.text).length * 7.5 + 16;
      chip.append("rect").attr("x", -tw / 2).attr("y", -12).attr("width", tw).attr("height", 24).attr("rx", 12).attr("fill", fx.color).attr("filter", "url(#lcvgl-" + st.uid + ")");
      chip.append("text").attr("y", 4.5).attr("text-anchor", "middle").attr("font-size", 12).attr("font-weight", 800).attr("fill", "#fff").text(fit(fx.text == null ? "" : fx.text, 14));
      chip.transition().duration(160).attr("opacity", 1)
        .transition().duration(Math.max(500, stepMs(st) * 0.4)).ease(d3.easeCubicInOut).attr("transform", "translate(" + fx.to[0] + "," + fx.to[1] + ")")
        .transition().duration(260).attr("opacity", 0).remove();
    }
  }

  // ── player UI ────────────────────────────────────────────────────────────
  var LEGEND = {
    array: [["hl", "looking at"], ["ok", "kept / answer"], ["bad", "rejected"], ["win", "window"], ["tok", "change"]],
    grid: [["hl", "looking at"], ["ok", "kept / answer"], ["bad", "rejected"], ["path", "path (flow)"]],
    tree: [["hl", "visiting"], ["ok", "answer / done"], ["bad", "violates"], ["tok", "recursion flow"]],
    ntree: [["hl", "exploring"], ["ok", "found / complete"], ["bad", "pruned"], ["tok", "search flow"]],
    list: [["hl", "current"], ["ok", "kept / result"], ["bad", "removed"], ["tok", "pointer walk"]],
    graph: [["hl", "in queue / visiting"], ["ok", "processed"], ["bad", "blocked"], ["tok", "edge flow"]],
    stack: [["ok", "top"], ["bad", "mismatch"], ["tok", "push / pop"]],
    map: [["hl", "new / changed"], ["tok", "stored"]],
    intervals: [["hl", "looking at"], ["ok", "result"]],
    bits: [["bit", "bit = 1"], ["tok", "flipped"]],
    flow: [["hl", "current step"], ["ok", "done"], ["tok", "flow"]]
  };
  function legendHtml(type) {
    var sw = { hl: "background:#fef3c7;border-color:#f59e0b", ok: "background:#dcfce7;border-color:#16a34a", bad: "background:#fee2e2;border-color:#dc2626",
               win: "background:#e0e7ff;border:2px dashed #4f46e5", path: "background:#eef2ff;border-color:#4f46e5", bit: "background:#c7d2fe;border-color:#4f46e5",
               tok: "background:#f97316;border-color:#fff;border-radius:50%;box-shadow:0 0 0 3px rgba(249,115,22,.25)" };
    return (LEGEND[type] || LEGEND.array).map(function (l) { return '<span class="lcv-leg"><i style="' + sw[l[0]] + '"></i>' + l[1] + "</span>"; }).join("");
  }

  function paintControls(el) {
    var st = el.__lc;
    el.querySelector(".stepper-count").textContent = "Step " + (st.i + 1) + " / " + st.frames.length;
    var fr = st.frames[st.i] || {}, ex = el.querySelector(".viz-explain");
    ex.innerHTML = "";
    var cap = document.createElement("div"); cap.className = "lcv-cap"; cap.textContent = fr.cap || fr.note || ""; ex.appendChild(cap);
    if (fr.detail) { var det = document.createElement("div"); det.className = "lcv-detail"; det.textContent = fr.detail; ex.appendChild(det); }
    el.querySelector(".lcv-prev").disabled = st.i === 0;
    el.querySelector(".lcv-next").disabled = st.i >= st.frames.length - 1;
    el.querySelector(".lcv-play").innerHTML = st.timer ? "⏸ Pause" : "▶ Play";
    el.classList.toggle("lcv-playing", !!st.timer);
    var lis = el.querySelectorAll(".lcv-steps li");
    lis.forEach(function (li, k) { li.classList.toggle("lcv-active", k === st.i); li.classList.toggle("lcv-done", k < st.i); });
    var list = el.querySelector(".lcv-steps"), act = lis[st.i];
    if (list && act) { var top = act.offsetTop - list.offsetTop; if (top < list.scrollTop || top > list.scrollTop + list.clientHeight - 30) list.scrollTop = top - 8; }
  }

  function stop(el) { var st = el.__lc; if (st && st.timer) { clearTimeout(st.timer); st.timer = null; } }
  function play(el) {
    var st = el.__lc;
    if (st.i >= st.frames.length - 1) { st.i = 0; draw(el, false); }
    var tick = function () {
      if (st.i >= st.frames.length - 1) { st.timer = null; paintControls(el); return; }
      st.i++; draw(el, false);
      st.timer = setTimeout(tick, stepMs(st));
    };
    st.timer = setTimeout(tick, stepMs(st));
    paintControls(el);
  }

  function draw(el, instant) {
    var st = el.__lc;
    if (!st) return;
    var canvas = el.querySelector(".viz-canvas");
    var W = canvas.clientWidth || el.clientWidth;
    if (!W) { st.pending = true; return; }
    st.pending = false;
    if (!st.scenes || Math.abs(W - st.W) > 2) { buildScenes(st, W); setupSvg(st, canvas); instant = true; }
    apply(el, instant);
  }

  LC.render = function (el, spec) {
    if (!el) return;
    if (el.__lc) stop(el);
    var isFlow = spec.type === "flow";
    if (!el.querySelector(".viz-canvas")) {
      el.innerHTML = "";
      var bar = document.createElement("div");
      bar.className = "lcv-bar";
      bar.innerHTML = '<button type="button" class="btn btn-dsa btn-sm lcv-play">▶ Play</button>' +
        '<button type="button" class="btn btn-dsa-outline btn-sm lcv-reset" title="Back to the first step">↺ Reset</button>' +
        '<button type="button" class="btn btn-dsa-outline btn-sm lcv-prev">◀ Previous</button>' +
        '<button type="button" class="btn btn-dsa-outline btn-sm lcv-next">Next ▶</button>' +
        '<label class="lcv-speed-lab">Speed <input type="range" class="lcv-speed" min="0" max="3" step="1" value="2" aria-label="Animation speed">' +
        '<span class="lcv-speedval">1x</span></label>' +
        '<span class="stepper-count"></span>';
      var canvas = document.createElement("div"); canvas.className = "viz-canvas lcv-canvas";
      var note = document.createElement("div"); note.className = "viz-explain lcv-note";
      var leg = document.createElement("div"); leg.className = "lcv-legend";
      var steps = document.createElement("ol"); steps.className = "lcv-steps";
      el.appendChild(bar); el.appendChild(canvas); el.appendChild(note); el.appendChild(leg);
      if (!isFlow) el.appendChild(steps);
      bar.querySelector(".lcv-prev").addEventListener("click", function () { stop(el); LC.goto(el, el.__lc.i - 1); });
      bar.querySelector(".lcv-next").addEventListener("click", function () { stop(el); LC.goto(el, el.__lc.i + 1); });
      bar.querySelector(".lcv-reset").addEventListener("click", function () { stop(el); LC.goto(el, 0); });
      bar.querySelector(".lcv-play").addEventListener("click", function () { if (el.__lc.timer) { stop(el); paintControls(el); } else play(el); });
      bar.querySelector(".lcv-speed").addEventListener("input", function (e) {
        var st = el.__lc; st.speed = SPEEDS[Number(e.target.value)] || 1;
        el.querySelector(".lcv-speedval").textContent = st.speed + "x";
        el.querySelector(".lcv-canvas").style.setProperty("--lcv-dash", (1.1 / st.speed).toFixed(2) + "s");
        if (st.timer) { stop(el); play(el); }                       // carry on at the new pace (as in the Atera Hub)
      });
      steps.addEventListener("click", function (e) {
        var li = e.target.closest("li"); if (!li) return;
        stop(el); LC.goto(el, Number(li.getAttribute("data-i")));
      });
    }
    var speedSel = el.querySelector(".lcv-speed");
    el.__lc = { spec: spec, frames: frames(spec), i: 0, timer: null, ver: 0, uid: ++uidSeq, speed: SPEEDS[Number(speedSel.value)] || 1 };
    el.setAttribute("data-steps", el.__lc.frames.length);
    el.querySelector(".lcv-legend").innerHTML = legendHtml(spec.type);
    var ol = el.querySelector(".lcv-steps");
    var esc = function (t) { return String(t).replace(/&/g, "&amp;").replace(/</g, "&lt;"); };
    if (ol) ol.innerHTML = el.__lc.frames.map(function (f, k) {
      return '<li data-i="' + k + '"><span>' + esc(f.cap || f.note || "Step " + (k + 1)) + (f.detail ? '<span class="lcv-sd">' + esc(f.detail) + "</span>" : "") + "</span></li>"; }).join("");
    draw(el, true);
  };

  // instant = true jumps without animation (used by the diagram exporter for each GIF / HTML frame)
  LC.goto = function (el, i, instant) {
    var st = el && el.__lc;
    if (!st) return;
    st.i = Math.max(0, Math.min(st.frames.length - 1, i));
    draw(el, !!instant);
  };

  // Elements with a data-lcspec attribute (the group flow diagrams) draw themselves.
  function scan(root) {
    (root || document).querySelectorAll("[data-lcspec]").forEach(function (el) {
      if (el.__lc) { if (el.__lc.pending) draw(el, true); return; }
      try { LC.render(el, JSON.parse(el.getAttribute("data-lcspec"))); } catch (e) { /* ignore */ }
    });
    document.querySelectorAll(".lc-viz").forEach(function (el) { if (el.__lc && el.__lc.pending) draw(el, true); });
  }
  LC.scan = scan;
  function redrawAll() { document.querySelectorAll(".lc-viz").forEach(function (el) { if (el.__lc && !el.__lc.timer) draw(el, true); }); }

  document.addEventListener("DOMContentLoaded", function () { scan(); });
  $(document).on("shown.bs.tab", function () { setTimeout(function () { scan(); redrawAll(); }, 30); });
  $(document).on("shiny:value", function (e) { setTimeout(scan, 50); if (/ovtable$/.test(e.name || "")) setTimeout(LCOverview.filter, 60); });
  var rt = null;
  window.addEventListener("resize", function () { clearTimeout(rt); rt = setTimeout(redrawAll, 150); });
  $(document).on("click", ".sidebar-menu a", function () { setTimeout(function () { scan(); redrawAll(); }, 120); });

  function onShiny() {
    Shiny.addCustomMessageHandler("lc-viz", function (m) { LC.render(document.getElementById(m.id), m.spec); });
  }
  if (window.Shiny && Shiny.addCustomMessageHandler) onShiny();
  else document.addEventListener("shiny:connected", onShiny, { once: true });

  // ── Overview tab: filter the study-plan list in the browser ─────────────
  window.LCOverview = {
    filter: function () {
      var q = ((document.getElementById("lc-ov-q") || {}).value || "").trim().toLowerCase();
      var stv = (document.getElementById("lc-ov-status") || {}).value || "";
      var dv = (document.getElementById("lc-ov-diff") || {}).value || "";
      var shown = 0, total = 0;
      document.querySelectorAll(".lc-ov-group").forEach(function (g) {
        var any = false;
        g.querySelectorAll(".lc-ov-row").forEach(function (r) {
          total++;
          var ok = (!q || r.getAttribute("data-name").indexOf(q) >= 0) && (!dv || r.getAttribute("data-diff") === dv) &&
                   (!stv || (stv === "run" ? r.getAttribute("data-run") === "1" : stv === "acc" ? r.getAttribute("data-acc") === "1" : r.getAttribute("data-done") === stv));
          r.style.display = ok ? "" : "none";
          if (ok) { any = true; shown++; }
        });
        g.classList.toggle("lc-ov-empty", !any);
      });
      var c = document.getElementById("lc-ov-count");
      if (c) c.textContent = shown === total ? total + " algorithms" : shown + " of " + total + " shown";
    }
  };
})();
