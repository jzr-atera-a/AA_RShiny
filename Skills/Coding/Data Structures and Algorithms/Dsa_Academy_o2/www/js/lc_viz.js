/* DSA Academy — LeetCode 150: animated "story" diagrams of the algorithms.
 *
 * Follows the project's guide for animated story diagrams (README › "Animated algorithm stories"):
 *   Truth   — each algorithm's data structure: blocks (array cells, tree / list / graph nodes, grid cells, stack items …)
 *             and the links between them (row neighbours, tree edges, next pointers, graph edges, grid neighbours).
 *   Story   — an ordered list of scenes, each ONE move from a fixed vocabulary with ONE caption (≤ 12 words) and a
 *             highlighted detail line. The storyboard is data (practice/lc150/*.py frames + story.py captions); this
 *             file checks it (plan(), notes shown under the player) and plays it. It never invents positions or numbers.
 *   Motion  — one engine, one clock: pause, speed (0.25x – 2x slider) and video recording all drive the same clock.
 *             No setTimeout / CSS animation for story motion; all animated state is in SVG attributes.
 *
 * Moves: build · pointer · write · flow · rearrange · spotlight · mark · push · store · result.
 * Packets travel only along links that exist, at one constant speed (160 px/s at 1x), coloured by what they mean
 * (data = reading, control = pointer, event = write / push, feedback = reject / backtrack, creates = result).
 * Plain SVG + JS, no libraries, so it works offline, in saved HTML / PDF / PNG exports and in the Flutter WebView.
 */
(function (root) {
  "use strict";
  var LC = {};
  var NS = "http://www.w3.org/2000/svg";
  var C = { pri: "#4f46e5", priL: "#eef2ff", line: "#94a3b8", text: "#0f172a", mute: "#64748b", cell: "#ffffff", stroke: "#cbd5e1",
            hl: "#fef3c7", hlS: "#f59e0b", ok: "#dcfce7", okS: "#16a34a", bad: "#fee2e2", badS: "#dc2626", win: "#e0e7ff", rand: "#a855f7" };
  var LINK = { data: "#2C3E50", control: "#8E44AD", event: "#E67E22", feedback: "#C0392B", creates: "#1E8449" };
  var LINK_LABEL = { data: "reading / visiting", control: "pointer move", event: "write / push / store", feedback: "reject / backtrack", creates: "result" };
  var FONT = "Inter, 'Segoe UI', Arial, sans-serif";
  var SPEEDS = [0.25, 0.5, 1, 2];                         // the speed slider's four stops
  var PX_PER_S = 160;                                    // constant packet speed at 1x
  var MOVES = ["build", "pointer", "write", "flow", "rearrange", "spotlight", "mark", "push", "store", "result"];
  var MAX_SCENES = 14;

  // ── small helpers ────────────────────────────────────────────────────────
  function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
  function fit(t, m) { t = String(t); return t.length > m ? t.slice(0, Math.max(1, m - 1)) + "…" : t; }
  function has(list, v) { return (list || []).some(function (x) { return String(x) === String(v); }); }
  function hasRC(list, r, c) { return (list || []).some(function (x) { return x[0] === r && x[1] === c; }); }
  function words(s) { return String(s || "").trim().split(/\s+/).filter(Boolean).length; }
  function holdMs(sc) { return 900 + 55 * words(sc.caption); }
  function lin(k) { return k; }
  function easeOutBack(k) { var c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(k - 1, 3) + c1 * Math.pow(k - 1, 2); }
  function easeInOutQuad(k) { return k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2; }
  function dist(a, b) { return Math.hypot(b[0] - a[0], b[1] - a[1]); }
  function polyLen(pts) { var s = 0; for (var i = 1; i < pts.length; i++) s += dist(pts[i - 1], pts[i]); return s; }
  function polyAt(pts) {
    var cum = [0];
    for (var i = 1; i < pts.length; i++) cum.push(cum[i - 1] + dist(pts[i - 1], pts[i]));
    var L = cum[cum.length - 1] || 1;
    return function (t) {
      var d = clamp(t, 0, 1) * L, j = 1;
      while (j < cum.length - 1 && cum[j] < d) j++;
      var seg = (cum[j] - cum[j - 1]) || 1, u = (d - cum[j - 1]) / seg;
      return [pts[j - 1][0] + (pts[j][0] - pts[j - 1][0]) * u, pts[j - 1][1] + (pts[j][1] - pts[j - 1][1]) * u];
    };
  }
  function bezier(p0, p1, p2, p3, n) {
    var out = [];
    for (var i = 0; i <= n; i++) {
      var t = i / n, u = 1 - t;
      out.push([u * u * u * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t * t * t * p3[0],
                u * u * u * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t * t * t * p3[1]]);
    }
    return out;
  }
  function stateOf(f, get, v) {
    if (has(get("bad"), v)) return "bad";
    if (has(get("ok"), v)) return "ok";
    if (has(get("hl"), v)) return "hl";
    return "";
  }
  function colors(state, plainFill, plainStroke) {
    if (state === "bad") return { fill: C.bad, stroke: C.badS, w: 2.4 };
    if (state === "ok") return { fill: C.ok, stroke: C.okS, w: 2.4 };
    if (state === "hl") return { fill: C.hl, stroke: C.hlS, w: 2.4 };
    return { fill: plainFill || C.cell, stroke: plainStroke || C.stroke, w: 1.4 };
  }
  function anyList(o) { if (!o) return false; if (Array.isArray(o)) return o.length > 0; return Object.keys(o).some(function (k) { return (o[k] || []).length; }); }
  function hasFocus(f) { return anyList(f.hl) || anyList(f.ok) || anyList(f.bad) || (f.path && f.path.length) || anyList(f.edges_hl); }

  // ── views: one frame of the structure as keyed SVG items + blocks (anchors) + links ──────────────
  function View(ctx) { this.items = []; this.anch = {}; this.order = []; this.links = []; this.ptr = {}; this.h = 100; this.w = 0; this.ctx = ctx; this.vals = {}; }
  View.prototype.add = function (k, tag, a, o) {
    o = o || {};
    this.items.push({ k: k, tag: tag, a: a, tx: o.tx, l: o.l == null ? 2 : o.l, op: o.op == null ? 1 : o.op, grp: o.grp || null, link: o.link || null });
  };
  View.prototype.block = function (id, x, y, w, h, val) {
    this.anch[id] = { x: x, y: y, w: w, h: h, cx: x + w / 2, cy: y + h / 2 };
    this.order.push(id);
    if (val !== undefined) this.vals[id] = val;
  };
  View.prototype.link = function (a, b, pts, o) {
    o = o || {};
    this.links.push({ a: a, b: b, pts: pts, key: o.key || null, two: o.two !== false, kind: o.kind || "data" });
  };
  function shadow(ctx) { return "url(#lcvsh-" + ctx.uid + ")"; }
  function marker(ctx, name) { return "url(#lcvar-" + ctx.uid + "-" + name + ")"; }

  // array ─────────────────────────────────────────────────────────────────
  function arrayVals(spec, f, name) {
    var r = (spec.rows || []).filter(function (x) { return x[0] === name; })[0];
    var vals = r ? r[1].slice() : [];
    var set = (f && f.set || {})[name] || {};
    Object.keys(set).forEach(function (k) { vals[+k] = set[k]; });
    return vals;
  }
  function viewArray(v, spec, f, W, ctx) {
    var rows = spec.rows || [];
    var n = Math.max.apply(null, rows.map(function (r) { return r[1].length; }).concat([1]));
    var labelW = clamp(7.2 * Math.max.apply(null, rows.map(function (r) { return r[0].length; })) + 18, 54, 140);
    var cw = clamp((W - labelW - 24) / n, 24, 60), ch = 40, y = 10;
    rows.forEach(function (r, ri) {
      var name = r[0], vals = arrayVals(spec, f, name), lv = ctx.ptrLv[name] || 0;
      var top = y + (lv ? lv * 16 + 6 : 0);
      v.add("lab:" + name, "text", { x: labelW - 12, y: top + ch / 2 + 4.5, "text-anchor": "end", "font-size": 12.5, "font-weight": 700, fill: C.mute }, { tx: name, l: 3 });
      var win = (f.win || {})[name];
      if (win) v.add("win:" + name, "rect", { x: labelW + win[0] * cw - 4, y: top - 5, width: (win[1] - win[0] + 1) * cw + 2, height: ch + 10, rx: 11,
                                             fill: C.win, stroke: C.pri, "stroke-width": 2, "stroke-dasharray": "6 4" }, { l: 0 });
      vals.forEach(function (val, i) {
        var id = name + ":" + i, st = stateOf(f, function (k) { return (f[k] || {})[name]; }, i), col = colors(st);
        var x = labelW + i * cw, dim = win && (i < win[0] || i > win[1]) ? 0.45 : 1;
        v.block(id, x + 3, top, cw - 6, ch, val);
        v.add("c:" + id, "rect", { x: x + 3, y: top, width: cw - 6, height: ch, rx: 9, fill: col.fill, stroke: col.stroke, "stroke-width": col.w, filter: shadow(ctx) }, { op: dim, grp: id });
        v.add("t:" + id, "text", { x: x + cw / 2, y: top + ch / 2 + 5, "text-anchor": "middle", "font-size": cw < 32 ? 11.5 : 14, "font-weight": 700, fill: C.text },
              { tx: fit(val === null ? "·" : val, Math.max(2, Math.floor(cw / 8.4))), l: 3, op: dim, grp: id });
        if (ri === 0) v.add("ix:" + i, "text", { x: x + cw / 2, y: top + ch + 14, "text-anchor": "middle", "font-size": 9.5, fill: C.mute }, { tx: i, l: 3 });
        if (i) v.link(name + ":" + (i - 1), id, [[x - cw / 2, top + ch / 2], [x + cw / 2, top + ch / 2]]);          // row neighbours
        if (ri) { var up = rows[ri - 1][0] + ":" + i; if (rows[ri - 1][1].length > i) v.link(up, id, null); }         // same index, row above
      });
      var ptr = (f.ptr || {})[name] || {}, stack = {};
      Object.keys(ptr).forEach(function (pn) {
        var i = ptr[pn], lvl = (stack[i] = (stack[i] || 0) + 1);
        var x = i < 0 ? labelW - 6 : labelW + i * cw + cw / 2;
        v.add("p:" + name + ":" + pn, "text", { x: x, y: top - 8 - (lvl - 1) * 16, "text-anchor": "middle", "font-size": 12, "font-weight": 800, fill: LINK.control },
              { tx: pn + (i < 0 ? " (before)" : "") + " ▾", l: 3 });
        v.ptr[name + ":" + pn] = { row: name, i: i, key: "p:" + name + ":" + pn };
      });
      y = top + ch + (ri === 0 ? 26 : 16);
    });
    // fill in the coordinates of the "same index" links now that every row has its blocks
    v.links.forEach(function (l) { if (!l.pts) { var a = v.anch[l.a], b = v.anch[l.b]; l.pts = [[a.cx, a.cy], [b.cx, b.cy]]; } });
    v.h = y + 4;
  }

  // grid ──────────────────────────────────────────────────────────────────
  function viewGrid(v, spec, f, W, ctx) {
    var g0 = spec.grid || [[]], R = g0.length, Cn = Math.max.apply(null, g0.map(function (r) { return r.length; }));
    var cs = clamp(Math.min((W - 44) / Cn, 380 / R), 20, 54), ox = 28, oy = 20;
    var vals = g0.map(function (r) { return r.slice(); });
    (f.set || []).forEach(function (t) { if (vals[t[0]]) vals[t[0]][t[1]] = t[2]; });
    var focus = hasFocus(f);
    for (var r = 0; r < R; r++) for (var c = 0; c < Cn; c++) {
      var id = r + "," + c, on = hasRC(f.path, r, c);
      var st = hasRC(f.bad, r, c) ? "bad" : hasRC(f.ok, r, c) ? "ok" : hasRC(f.hl, r, c) ? "hl" : "";
      var col = colors(st, on ? C.priL : C.cell, on ? C.pri : C.stroke), op = focus && !st && !on ? 0.6 : 1;
      var val = (vals[r] || [])[c];
      v.block(id, ox + c * cs + 1.5, oy + r * cs + 1.5, cs - 3, cs - 3, val);
      v.add("g:" + id, "rect", { x: ox + c * cs + 1.5, y: oy + r * cs + 1.5, width: cs - 3, height: cs - 3, rx: 6, fill: col.fill, stroke: col.stroke, "stroke-width": col.w, filter: shadow(ctx) }, { op: op, grp: id });
      v.add("gt:" + id, "text", { x: ox + c * cs + cs / 2, y: oy + r * cs + cs / 2 + 4.5, "text-anchor": "middle", "font-size": cs < 28 ? 10.5 : 13.5, "font-weight": 700, fill: C.text },
            { tx: val === undefined || val === null ? "" : fit(val, Math.max(2, Math.floor(cs / 8))), l: 3, op: op, grp: id });
      if (c) v.link(r + "," + (c - 1), id, [[ox + (c - 1) * cs + cs / 2, oy + r * cs + cs / 2], [ox + c * cs + cs / 2, oy + r * cs + cs / 2]]);
      if (r) v.link((r - 1) + "," + c, id, [[ox + c * cs + cs / 2, oy + (r - 1) * cs + cs / 2], [ox + c * cs + cs / 2, oy + r * cs + cs / 2]]);
    }
    for (var c2 = 0; c2 < Cn; c2++) v.add("gx:" + c2, "text", { x: ox + c2 * cs + cs / 2, y: oy - 5, "text-anchor": "middle", "font-size": 9.5, fill: C.mute }, { tx: c2, l: 3 });
    for (var r2 = 0; r2 < R; r2++) v.add("gy:" + r2, "text", { x: ox - 8, y: oy + r2 * cs + cs / 2 + 3, "text-anchor": "end", "font-size": 9.5, fill: C.mute }, { tx: r2, l: 3 });
    if (f.path && f.path.length) {
      var pts = f.path.map(function (p) { return [ox + p[1] * cs + cs / 2, oy + p[0] * cs + cs / 2]; });
      v.add("path", "path", { d: "M" + pts.map(function (p) { return p[0].toFixed(1) + "," + p[1].toFixed(1); }).join(" L"), fill: "none", stroke: C.pri, "stroke-width": 4,
                               "stroke-linecap": "round", "stroke-linejoin": "round", "stroke-opacity": 0.55 }, { l: 3, link: "path" });
      f.path.forEach(function (p, k) {
        var cx = ox + p[1] * cs + 8, cy = oy + p[0] * cs + 8;
        v.add("pp:" + k, "circle", { cx: cx, cy: cy, r: 6.5, fill: k === 0 ? C.okS : C.pri, stroke: "#fff", "stroke-width": 1.5 }, { l: 3 });
        v.add("ppt:" + k, "text", { x: cx, y: cy + 3.2, "text-anchor": "middle", "font-size": 8.5, "font-weight": 800, fill: "#fff" }, { tx: k + 1, l: 3 });
        if (k) {                                              // a path step is a link of the design (also a jump: ladder / snake)
          var a = f.path[k - 1];
          if (Math.abs(a[0] - p[0]) + Math.abs(a[1] - p[1]) !== 1) v.link(a[0] + "," + a[1], p[0] + "," + p[1], [pts[k - 1], pts[k]], { two: false, key: "path" });
        }
      });
      v.pathIds = f.path.map(function (p) { return p[0] + "," + p[1]; });
    }
    v.h = oy + R * cs + 12;
  }

  // trees: binary (level-order list) and nested (trie, recursion tree); own layout, no libraries ──────
  function levelToTree(list) {
    if (!list || !list.length || list[0] === null) return null;
    var rootN = { name: list[0], kids: [null, null] }, q = [rootN], i = 1;
    while (q.length && i < list.length) {
      var node = q.shift();
      for (var side = 0; side < 2; side++) {
        if (i < list.length) {
          var val = list[i++];
          if (val !== null) { var ch = { name: val, kids: [null, null] }; node.kids[side] = ch; q.push(ch); }
        }
      }
    }
    return rootN;
  }
  function nestedToTree(n) { return { name: n.name, kids: (n.children || []).map(nestedToTree), nested: true }; }
  function layoutTree(rootN, binary) {
    var nodes = [], slot = 0, maxD = 0;
    (function walk(n, d, parent) {                           // in-order slots (binary) / leaves in order (n-ary)
      if (!n) return;
      n.depth = d; n.parent = parent; maxD = Math.max(maxD, d);
      if (binary) {
        walk(n.kids[0], d + 1, n); n.slot = slot++; walk(n.kids[1], d + 1, n);
      } else {
        var kids = n.kids.filter(Boolean);
        if (!kids.length) n.slot = slot++;
        else { kids.forEach(function (k) { walk(k, d + 1, n); }); n.slot = (kids[0].slot + kids[kids.length - 1].slot) / 2; }
      }
      nodes.push(n);
    })(rootN, 0, null);
    return { nodes: nodes, slots: Math.max(slot, 1), depth: maxD + 1 };
  }
  function viewTree(v, data, f, W, ctx, binary) {
    var rootN = binary ? levelToTree(data) : nestedToTree(data);
    if (!rootN) { v.add("empty", "text", { x: 20, y: 30, fill: C.mute, "font-size": 13 }, { tx: "(empty tree)", l: 3 }); v.h = 50; return; }
    var L = layoutTree(rootN, binary);
    var gapX = binary ? 52 : 92, w = Math.max(W - 40, L.slots * gapX), H = Math.max(120, Math.min(82 * L.depth, 470));
    var sx = w / L.slots, dy = (H - 56) / Math.max(1, L.depth - 1), ox = 20 + sx / 2, oy = 30;
    var seen = {}, keyOf = function (n) { return n.key; };
    // BFS order (= the order data reaches the blocks) and stable keys
    var bfs = [rootN], qi = 0;
    while (qi < bfs.length) { var nn = bfs[qi++]; nn.kids.forEach(function (k) { if (k) bfs.push(k); }); }
    bfs.forEach(function (n) {
      if (binary) { var s = String(n.name); seen[s] = (seen[s] || 0) + 1; n.key = s + "#" + seen[s]; }
      else { var path = [], p = n; while (p) { path.unshift(p.name); p = p.parent; } n.key = path.join("/"); }
      n.x = ox + n.slot * sx; n.y = oy + n.depth * dy;
    });
    var focus = hasFocus(f), st = function (n) { return stateOf(f, function (k) { return f[k]; }, n.name); };
    bfs.forEach(function (n) {
      if (!n.parent) return;
      var active = st(n.parent) && st(n);
      v.add("e:" + n.key, "line", { x1: n.parent.x, y1: n.parent.y, x2: n.x, y2: n.y, stroke: active ? C.pri : C.line, "stroke-width": active ? 3 : 1.8, "stroke-linecap": "round" },
            { l: 1, op: focus && !active ? 0.5 : 1, link: "e:" + n.key });
      v.link(n.parent.key, n.key, [[n.parent.x, n.parent.y], [n.x, n.y]], { key: "e:" + n.key });
    });
    bfs.forEach(function (n) {
      var s = st(n), col = colors(s, "#ffffff", C.pri), op = focus && !s ? 0.6 : 1;
      if (binary) {
        v.block(n.key, n.x - 19, n.y - 19, 38, 38, n.name);
        v.add("n:" + n.key, "circle", { cx: n.x, cy: n.y, r: 19, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: op, grp: n.key });
      } else {
        var tw = Math.max(32, String(n.name).length * 7.6 + 18);
        v.block(n.key, n.x - tw / 2, n.y - 14, tw, 28, n.name);
        v.add("n:" + n.key, "rect", { x: n.x - tw / 2, y: n.y - 14, width: tw, height: 28, rx: 14, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: op, grp: n.key });
      }
      v.add("nt:" + n.key, "text", { x: n.x, y: n.y + 4.8, "text-anchor": "middle", "font-size": 13, "font-weight": 800, fill: C.text }, { tx: fit(n.name, binary ? 6 : 15), l: 3, op: op, grp: n.key });
      var lab = (f.label || {})[String(n.name)];
      if (lab !== undefined) {
        var lw = String(lab).length * 6.6 + 12, ly = n.y + (binary ? 22 : 15);
        v.add("lb:" + n.key, "rect", { x: n.x - lw / 2, y: ly, width: lw, height: 17, rx: 8.5, fill: C.pri }, { l: 3 });
        v.add("lbt:" + n.key, "text", { x: n.x, y: ly + 12.3, "text-anchor": "middle", "font-size": 10.5, "font-weight": 700, fill: "#ffffff" }, { tx: lab, l: 3 });
      }
    });
    v.byName = {};
    bfs.forEach(function (n) { (v.byName[String(n.name)] = v.byName[String(n.name)] || []).push(n.key); });
    v.rootKey = rootN.key;
    v.parentOf = {};
    bfs.forEach(function (n) { if (n.parent) v.parentOf[n.key] = n.parent.key; });
    v.h = H + 24;
    v.w = w + 40;
  }

  // linked list ───────────────────────────────────────────────────────────
  function viewList(v, spec, f, W, ctx) {
    var vals = f.order || spec.nodes || [];
    var n = vals.length, nw = clamp((W - 70) / Math.max(n, 1) - 28, 40, 66), gap = clamp((W - 50 - n * nw) / Math.max(n, 1), 24, 40);
    var y = spec.randoms ? 76 : 40, x0 = 26, focus = hasFocus(f);
    var occ = {}, keys = vals.map(function (val) { var s = String(val); occ[s] = (occ[s] || 0) + 1; return s + "#" + occ[s]; });
    var xs = vals.map(function (_, i) { return x0 + i * (nw + gap); });
    var st = function (i) { return has(f.bad, i) ? "bad" : has(f.ok, i) ? "ok" : has(f.hl, i) ? "hl" : ""; };
    v.keys = keys;
    vals.forEach(function (val, i) {
      var col = colors(st(i), "#ffffff", C.pri), op = focus && !st(i) ? 0.6 : 1;
      v.block(keys[i], xs[i], y, nw, 38, val);
      v.add("n:" + keys[i], "rect", { x: xs[i], y: y, width: nw, height: 38, rx: 10, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: op, grp: keys[i] });
      v.add("nt:" + keys[i], "text", { x: xs[i] + nw / 2, y: y + 24, "text-anchor": "middle", "font-size": 14, "font-weight": 800, fill: C.text }, { tx: fit(val, 6), l: 3, op: op, grp: keys[i] });
      if (i < n - 1) {
        v.add("a:" + keys[i], "line", { x1: xs[i] + nw + 2, y1: y + 19, x2: xs[i + 1] - 4, y2: y + 19, stroke: C.line, "stroke-width": 2.2, "marker-end": marker(ctx, "line") }, { l: 1, link: "a:" + keys[i] });
        v.link(keys[i], keys[i + 1], [[xs[i] + nw / 2, y + 19], [xs[i + 1] + nw / 2, y + 19]], { two: false, key: "a:" + keys[i] });
      }
    });
    var cyc = spec.cycle !== undefined && spec.cycle !== null && !f.order;
    if (n && !cyc && !f.order) v.add("none", "text", { x: xs[n - 1] + nw + 10, y: y + 24, "font-size": 12, fill: C.mute }, { tx: "→ None", l: 3 });
    if (n && cyc) {
      var a = xs[n - 1] + nw / 2, b = xs[spec.cycle] + nw / 2;
      v.add("cyc", "path", { d: "M" + a + "," + (y + 38) + " C" + a + "," + (y + 92) + " " + b + "," + (y + 92) + " " + b + "," + (y + 41),
                             fill: "none", stroke: C.badS, "stroke-width": 2.4, "stroke-dasharray": "7 5", "marker-end": marker(ctx, "bad") }, { l: 1, link: "cyc" });
      v.link(keys[n - 1], keys[spec.cycle], bezier([a, y + 38], [a, y + 92], [b, y + 92], [b, y + 41], 24), { two: false, key: "cyc" });
    }
    if (spec.randoms && !f.order) spec.randoms.forEach(function (t, i) {
      if (t === null || t === undefined) return;
      var a2 = xs[i] + nw / 2, b2 = xs[t] + nw / 2, h = 26 + 10 * Math.abs(i - t);
      v.add("r:" + i, "path", { d: "M" + a2 + "," + y + " C" + a2 + "," + (y - h) + " " + b2 + "," + (y - h) + " " + b2 + "," + (y - 3),
                                fill: "none", stroke: C.rand, "stroke-width": 1.8, "stroke-dasharray": "4 3", "marker-end": marker(ctx, "rand") }, { l: 1, link: "r:" + i });
      v.link(keys[i], keys[t], bezier([a2, y], [a2, y - h], [b2, y - h], [b2, y - 3], 20), { two: false, key: "r:" + i, kind: "data" });
    });
    var stack = {};
    Object.keys(f.ptr || {}).forEach(function (k) {
      var i = f.ptr[k], lvl = (stack[i] = (stack[i] || 0) + 1);
      var x = i < 0 ? x0 - 4 : xs[i] + nw / 2;
      v.add("p:" + k, "text", { x: x, y: y + 38 + 17 * lvl + 3, "text-anchor": "middle", "font-size": 12, "font-weight": 800, fill: LINK.control }, { tx: "▴ " + k + (i < 0 ? " (dummy)" : ""), l: 3 });
      v.ptr[k] = { i: i, key: "p:" + k, list: true };
    });
    v.cyc = cyc ? spec.cycle : null;
    v.h = y + 38 + 24 + 17 * Math.max(1, Math.max.apply(null, [0].concat(Object.keys(stack).map(function (k) { return stack[k]; })))) + (cyc ? 40 : 0);
  }

  // graph: deterministic force layout (no randomness, no library) ─────────
  function graphLayout(spec, W, H) {
    var ids = (spec.nodes || []).map(String), n = ids.length, idx = {};
    ids.forEach(function (id, i) { idx[id] = i; });
    var P = ids.map(function (_, i) { var a = 2 * Math.PI * i / Math.max(n, 1); return [W / 2 + 0.3 * W * Math.cos(a), H / 2 + 0.32 * H * Math.sin(a)]; });
    var E = (spec.edges || []).map(function (e) { return [idx[String(e[0])], idx[String(e[1])]]; });
    var k = Math.sqrt((W * H) / Math.max(n, 1)) * 0.62, temp = W / 8;
    for (var it = 0; it < 260; it++) {
      var D = P.map(function () { return [0, 0]; });
      for (var i = 0; i < n; i++) for (var j = i + 1; j < n; j++) {
        var dx = P[i][0] - P[j][0], dy = P[i][1] - P[j][1], d = Math.max(0.01, Math.hypot(dx, dy)), fr = k * k / d;
        D[i][0] += dx / d * fr; D[i][1] += dy / d * fr; D[j][0] -= dx / d * fr; D[j][1] -= dy / d * fr;
      }
      E.forEach(function (e) {
        var a = P[e[0]], b = P[e[1]], dx = a[0] - b[0], dy = a[1] - b[1], d = Math.max(0.01, Math.hypot(dx, dy)), fa = d * d / k;
        D[e[0]][0] -= dx / d * fa; D[e[0]][1] -= dy / d * fa; D[e[1]][0] += dx / d * fa; D[e[1]][1] += dy / d * fa;
      });
      for (var m = 0; m < n; m++) {
        var dl = Math.max(0.01, Math.hypot(D[m][0], D[m][1]));
        P[m][0] += D[m][0] / dl * Math.min(dl, temp); P[m][1] += D[m][1] / dl * Math.min(dl, temp);
      }
      temp *= 0.97;
    }
    var xs = P.map(function (p) { return p[0]; }), ys = P.map(function (p) { return p[1]; });
    var minX = Math.min.apply(null, xs), maxX = Math.max.apply(null, xs), minY = Math.min.apply(null, ys), maxY = Math.max.apply(null, ys);
    var pos = {};
    ids.forEach(function (id, i) {
      pos[id] = [50 + (maxX > minX ? (P[i][0] - minX) / (maxX - minX) : 0.5) * (W - 100), 36 + (maxY > minY ? (P[i][1] - minY) / (maxY - minY) : 0.5) * (H - 72)];
    });
    return pos;
  }
  function viewGraph(v, spec, f, W, ctx) {
    var H = 300;
    if (!ctx.gpos || ctx.gposW !== W) { ctx.gpos = graphLayout(spec, W, H); ctx.gposW = W; }
    var pos = ctx.gpos, focus = hasFocus(f), st = function (id) { return stateOf(f, function (k) { return f[k]; }, id); };
    (spec.edges || []).forEach(function (e) {
      var a = String(e[0]), b = String(e[1]), p = pos[a], q = pos[b];
      var dx = q[0] - p[0], dy = q[1] - p[1], len = Math.hypot(dx, dy) || 1, rr = 26;
      var x1 = p[0] + dx / len * rr, y1 = p[1] + dy / len * rr, x2 = q[0] - dx / len * (rr + 3), y2 = q[1] - dy / len * (rr + 3);
      var on = st(a) && st(b);
      v.add("e:" + a + ">" + b, "line", { x1: x1, y1: y1, x2: x2, y2: y2, stroke: on ? C.pri : C.line, "stroke-width": on ? 2.6 : 1.8, "marker-end": spec.directed ? marker(ctx, "line") : null },
            { l: 1, op: focus && !on ? 0.5 : 1, link: "e:" + a + ">" + b });
      v.link(a, b, [[x1, y1], [x2, y2]], { two: !spec.directed, key: "e:" + a + ">" + b });
      if (e[2]) v.add("el:" + a + ">" + b, "text", { x: (p[0] + q[0]) / 2, y: (p[1] + q[1]) / 2 - 7, "text-anchor": "middle", "font-size": 12, "font-weight": 800, fill: C.pri,
                                                      stroke: "#fff", "stroke-width": 3, "paint-order": "stroke" }, { tx: e[2], l: 3, link: "e:" + a + ">" + b });
    });
    var order = graphBfs(spec);
    order.forEach(function (k) {
      var p = pos[k], s = st(k), col = colors(s, "#ffffff", C.pri), op = focus && !s ? 0.6 : 1, wide = k.length > 3;
      if (wide) {
        v.block(k, p[0] - k.length * 4 - 10, p[1] - 15, k.length * 8 + 20, 30, k);
        v.add("n:" + k, "rect", { x: p[0] - k.length * 4 - 10, y: p[1] - 15, width: k.length * 8 + 20, height: 30, rx: 15, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: op, grp: k });
      } else {
        v.block(k, p[0] - 23, p[1] - 23, 46, 46, k);
        v.add("n:" + k, "circle", { cx: p[0], cy: p[1], r: 23, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: op, grp: k });
      }
      v.add("nt:" + k, "text", { x: p[0], y: p[1] + 4.8, "text-anchor": "middle", "font-size": 12.5, "font-weight": 800, fill: C.text }, { tx: k, l: 3, op: op, grp: k });
      var lab = (f.label || {})[k];
      if (lab) v.add("lb:" + k, "text", { x: p[0], y: p[1] + 40, "text-anchor": "middle", "font-size": 11, "font-weight": 800, fill: C.pri, stroke: "#fff", "stroke-width": 3, "paint-order": "stroke" }, { tx: lab, l: 3 });
    });
    v.directed = !!spec.directed;
    v.h = H;
  }
  function graphBfs(spec) {                                   // sources first, then breadth-first along the links
    var ids = (spec.nodes || []).map(String), adj = {}, indeg = {};
    ids.forEach(function (i) { adj[i] = []; indeg[i] = 0; });
    (spec.edges || []).forEach(function (e) { var a = String(e[0]), b = String(e[1]); adj[a].push(b); indeg[b]++; if (!spec.directed) adj[b].push(a); });
    var starts = spec.directed ? ids.filter(function (i) { return !indeg[i]; }) : [ids[0]];
    var out = [], seen = {};
    function bfs(s) { var q = [s]; seen[s] = 1; while (q.length) { var u = q.shift(); out.push(u); adj[u].forEach(function (w) { if (!seen[w]) { seen[w] = 1; q.push(w); } }); } }
    starts.concat(ids).forEach(function (s) { if (s !== undefined && !seen[s]) bfs(s); });
    return out;
  }

  // stack and hash map share a row of input tokens ─────────────────────────
  function tokens(v, toks, cur, W, y) {
    var cw = clamp((W - 24) / Math.max(toks.length, 1), 28, 70), centers = [];
    toks.forEach(function (t, i) {
      var on = i === cur, done = cur !== undefined && i < cur, id = "tok:" + i;
      v.block(id, 12 + i * cw, y, cw - 5, 32, t);
      v.add("tk:" + i, "rect", { x: 12 + i * cw, y: y, width: cw - 5, height: 32, rx: 8, fill: on ? C.hl : done ? C.priL : "#ffffff",
                                 stroke: on ? C.hlS : done ? "#c7d2fe" : C.stroke, "stroke-width": on ? 2.4 : 1.2 }, { grp: id });
      v.add("tkt:" + i, "text", { x: 12 + i * cw + cw / 2 - 2.5, y: y + 21, "text-anchor": "middle", "font-size": 13, "font-weight": 700, fill: C.text }, { tx: fit(t, Math.floor(cw / 8)), l: 3, grp: id });
      if (i) v.link("tok:" + (i - 1), id, [[12 + (i - 1) * cw + cw / 2 - 2.5, y + 16], [12 + i * cw + cw / 2 - 2.5, y + 16]]);
      centers.push([12 + i * cw + cw / 2 - 2.5, y + 16]);
    });
    if (cur !== undefined && toks.length) {
      v.add("tkptr", "text", { x: centers[Math.min(cur, toks.length - 1)][0], y: y + 48, "text-anchor": "middle", "font-size": 12, "font-weight": 800, fill: LINK.control }, { tx: "▴ now", l: 3 });
      v.ptr.now = { i: cur, key: "tkptr", tokens: true };
    }
    return { y: y + 58, centers: centers };
  }
  function viewStack(v, spec, f, W, ctx) {
    var row = tokens(v, spec.tokens || [], f.i, W, 10);
    var st = f.stack || [], bw = Math.min(190, W - 50), x = 34;
    v.add("stlab", "text", { x: x, y: row.y + 10, "font-size": 11.5, "font-weight": 700, fill: C.mute }, { tx: "stack (top ↑)", l: 3 });
    var base = row.y + 24 + (ctx.maxStack || 1) * 32;
    st.forEach(function (val, i) {
      var top = i === st.length - 1, col = top && f.bad ? colors("bad") : top ? colors("ok") : colors("", "#ffffff", C.pri);
      var yy = base - (i + 1) * 32, id = "s:" + i + ":" + val;
      v.block(id, x, yy, bw, 28, val);
      v.add("s:" + i + ":" + val, "rect", { x: x, y: yy, width: bw, height: 28, rx: 7, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { grp: id });
      v.add("st:" + i + ":" + val, "text", { x: x + bw / 2, y: yy + 19, "text-anchor": "middle", "font-size": 13, "font-weight": 800, fill: C.text }, { tx: fit(val, 24), l: 3, grp: id });
    });
    if (!st.length) v.add("stempty", "text", { x: x + 10, y: base - 10, "font-size": 12.5, fill: C.mute }, { tx: "(empty)", l: 3 });
    v.add("stbase", "line", { x1: x - 8, x2: x + bw + 8, y1: base + 3, y2: base + 3, stroke: C.text, "stroke-width": 2.4, "stroke-linecap": "round" }, { l: 1 });
    v.stack = st.map(function (val, i) { return "s:" + i + ":" + val; });
    v.slotTop = function (i) { return [x + bw / 2, base - (i + 1) * 32 + 14]; };
    v.h = base + 16;
  }
  function viewMap(v, spec, f, W, ctx) {
    var row = tokens(v, spec.tokens || [], f.i, W, 10);
    var m = f.map || {}, keys = Object.keys(m), kw = Math.min(200, W / 2 - 40), vw = Math.min(280, W - kw - 70);
    v.add("mlab", "text", { x: 22, y: row.y + 10, "font-size": 11.5, "font-weight": 700, fill: C.mute }, { tx: "hash map: key → value", l: 3 });
    keys.forEach(function (k, i) {
      var yy = row.y + 22 + i * 32, id = "m:" + k;
      v.block(id, 22, yy, kw, 27, m[k]);
      v.add("mk:" + k, "rect", { x: 22, y: yy, width: kw, height: 27, rx: 7, fill: C.priL, stroke: C.pri, "stroke-width": 1.6, filter: shadow(ctx) }, { grp: id });
      v.add("mkt:" + k, "text", { x: 32, y: yy + 18, "font-size": 13, "font-weight": 800, fill: C.text }, { tx: fit(k, Math.floor(kw / 8)), l: 3, grp: id });
      v.add("ma:" + k, "text", { x: 22 + kw + 9, y: yy + 18, "font-size": 14, fill: C.mute }, { tx: "→", l: 3, grp: id });
      v.add("mv:" + k, "rect", { x: 22 + kw + 28, y: yy, width: vw, height: 27, rx: 7, fill: "#ffffff", stroke: C.stroke, "stroke-width": 1.2, filter: shadow(ctx) }, { grp: id });
      v.add("mvt:" + k, "text", { x: 22 + kw + 38, y: yy + 18, "font-size": 13, fill: C.text }, { tx: fit(m[k], Math.floor(vw / 7.6)), l: 3, grp: id });
    });
    v.map = m;
    v.h = row.y + 32 + Math.max(ctx.maxMap || 1, 1) * 32;
  }

  // intervals on a number line ────────────────────────────────────────────
  function viewIntervals(v, spec, f, W, ctx) {
    var items = spec.items || [], out = f.out || [], d0 = ctx.ivDomain[0], d1 = ctx.ivDomain[1];
    var X = function (t) { return 34 + (t - d0) / (d1 - d0) * (W - 58); };
    var focus = hasFocus(f), y = 14;
    items.forEach(function (iv, i) {
      var s = has(f.bad, i) ? "bad" : has(f.hl, i) ? "hl" : "", col = colors(s, C.priL, C.pri), op = focus && !s ? 0.55 : 1, id = "iv:" + i;
      v.block(id, X(iv[0]), y + i * 30, Math.max(8, X(iv[1]) - X(iv[0])), 22, iv.join(","));
      v.add(id, "rect", { x: X(iv[0]), y: y + i * 30, width: Math.max(8, X(iv[1]) - X(iv[0])), height: 22, rx: 7, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { op: op, grp: id });
      v.add("ivt:" + i, "text", { x: X(iv[0]) + 6, y: y + i * 30 + 15.5, "font-size": 11.5, "font-weight": 800, fill: C.text }, { tx: "[" + iv[0] + ", " + iv[1] + "]", l: 3, op: op, grp: id });
    });
    var yo = y + items.length * 30 + 12;
    if (out.length) v.add("oLab", "text", { x: 34, y: yo + 11, "font-size": 11.5, fill: C.okS, "font-weight": 800 }, { tx: "result", l: 3 });
    out.forEach(function (iv, i) {
      var id = "o:" + i;
      v.block(id, X(iv[0]), yo + 18, Math.max(8, X(iv[1]) - X(iv[0])), 22, iv.join(","));
      v.add(id, "rect", { x: X(iv[0]), y: yo + 18, width: Math.max(8, X(iv[1]) - X(iv[0])), height: 22, rx: 7, fill: C.ok, stroke: C.okS, "stroke-width": 2.2, filter: shadow(ctx) }, { grp: id });
      v.add("ot:" + i, "text", { x: X(iv[0]) + 6, y: yo + 33.5, "font-size": 11.5, "font-weight": 800, fill: C.text }, { tx: "[" + iv[0] + ", " + iv[1] + "]", l: 3, grp: id });
    });
    var ya = yo + 52;
    v.add("axis", "line", { x1: 34, x2: W - 24, y1: ya, y2: ya, stroke: C.mute, "stroke-width": 1.4 }, { l: 1 });
    var span = d1 - d0, step = span > 28 ? 5 : span > 14 ? 2 : 1;
    for (var t = Math.ceil(d0); t <= d1; t += step) {
      v.add("tk:" + t, "line", { x1: X(t), x2: X(t), y1: ya, y2: ya + 5, stroke: C.mute }, { l: 1 });
      v.add("tkt:" + t, "text", { x: X(t), y: ya + 17, "text-anchor": "middle", "font-size": 10, fill: C.mute }, { tx: t, l: 3 });
    }
    v.out = out.map(function (_, i) { return "o:" + i; });
    v.h = ya + 26;
  }

  // bits ──────────────────────────────────────────────────────────────────
  function viewBits(v, spec, f, W, ctx) {
    var w = spec.width || 8, rows = f.rows || [], cw = clamp((W - 170) / w, 20, 38);
    rows.forEach(function (r, ri) {
      var y = 14 + ri * 38, val = Number(r[1]), lab = String(r[0]);
      v.add("bl:" + lab, "text", { x: 104, y: y + 20, "text-anchor": "end", "font-size": 12.5, "font-weight": 700, fill: C.mute }, { tx: fit(lab, 13), l: 3 });
      for (var b = w - 1; b >= 0; b--) {
        var bit = Math.floor(val / Math.pow(2, b)) % 2, x = 112 + (w - 1 - b) * cw, id = "b:" + lab + ":" + b;
        v.block(id, x, y, cw - 4, 30, bit);
        v.add(id, "rect", { x: x, y: y, width: cw - 4, height: 30, rx: 6, fill: bit ? "#c7d2fe" : "#ffffff", stroke: bit ? C.pri : C.stroke, "stroke-width": bit ? 2.2 : 1.2, filter: shadow(ctx) }, { grp: id });
        v.add("bt:" + lab + ":" + b, "text", { x: x + cw / 2 - 2, y: y + 20, "text-anchor": "middle", "font-size": 14, "font-weight": 800, fill: C.text }, { tx: bit, l: 3, grp: id });
        if (b < w - 1) v.link("b:" + lab + ":" + (b + 1), id, [[x - cw / 2 - 2, y + 15], [x + cw / 2 - 2, y + 15]]);
      }
      v.add("bv:" + lab, "text", { x: 112 + w * cw + 10, y: y + 20, "font-size": 13, "font-weight": 700, fill: C.mute }, { tx: "= " + val, l: 3 });
    });
    v.h = 22 + Math.max(ctx.maxBits || 1, 1) * 38;
  }

  // flow: the steps of a group's general approach ─────────────────────────
  function viewFlow(v, spec, f, W, ctx) {
    var steps = spec.steps || [], n = steps.length, perRow = W > 760 ? n : W > 360 ? Math.ceil(n / 2) : 1;
    var bw = Math.min(210, (W - 30) / perRow - 28), bh = 60;
    var pos = steps.map(function (_, i) { var row = Math.floor(i / perRow), col = i % perRow; if (row % 2) col = perRow - 1 - col; return [16 + col * (bw + 28), 14 + row * (bh + 34)]; });
    steps.forEach(function (t, i) {
      var id = "s:" + i;
      if (i) {
        var a = pos[i - 1], b = pos[i], same = a[1] === b[1];
        var x1 = same ? (a[0] < b[0] ? a[0] + bw : a[0]) : a[0] + bw / 2, y1 = same ? a[1] + bh / 2 : a[1] + bh;
        var x2 = same ? (a[0] < b[0] ? b[0] - 3 : b[0] + bw + 3) : b[0] + bw / 2, y2 = same ? b[1] + bh / 2 : b[1] - 3;
        v.add("a:" + i, "line", { x1: x1, y1: y1, x2: x2, y2: y2, stroke: C.pri, "stroke-width": 2, "marker-end": marker(ctx, "pri") }, { l: 1, link: "a:" + i });
        v.link("s:" + (i - 1), id, [[x1, y1], [x2, y2]], { two: false, key: "a:" + i, kind: "control" });
      }
      var on = f.at === i, past = f.at !== undefined && i < f.at;
      var col = on ? colors("hl") : past ? colors("ok") : colors("", C.priL, C.pri);
      v.block(id, pos[i][0], pos[i][1], bw, bh, t);
      v.add("s:" + i, "rect", { x: pos[i][0], y: pos[i][1], width: bw, height: bh, rx: 12, fill: col.fill, stroke: col.stroke, "stroke-width": Math.max(1.8, col.w), filter: shadow(ctx) }, { grp: id });
      v.add("sn:" + i, "text", { x: pos[i][0] + 11, y: pos[i][1] + 16, "font-size": 10, "font-weight": 800, fill: C.pri }, { tx: "STEP " + (i + 1), l: 3, grp: id });
      var ws = String(t).split(/\s+/), lines = [""], maxc = Math.floor((bw - 18) / 6.7);
      ws.forEach(function (w) { var cur = lines[lines.length - 1]; if ((cur + " " + w).trim().length > maxc) lines.push(w); else lines[lines.length - 1] = (cur + " " + w).trim(); });
      lines.slice(0, 2).forEach(function (ln, k) {
        v.add("st:" + i + ":" + k, "text", { x: pos[i][0] + 11, y: pos[i][1] + 34 + k * 14.5, "font-size": 11.8, "font-weight": 600, fill: C.text },
              { tx: k === 1 && lines.length > 2 ? fit(ln, maxc - 1) + "…" : ln, l: 3, grp: id });
      });
    });
    v.h = 22 + Math.ceil(n / perRow) * (bh + 34);
  }

  var VIEW = { array: viewArray, grid: viewGrid, list: viewList, graph: viewGraph, stack: viewStack, map: viewMap, intervals: viewIntervals, bits: viewBits, flow: viewFlow,
               tree: function (v, s, f, W, ctx) { viewTree(v, f.tree_after || s.tree, f, W, ctx, true); },
               ntree: function (v, s, f, W, ctx) { viewTree(v, s.root, f, W, ctx, false); } };

  function context(spec, frames, uid) {
    var ctx = { uid: uid, ptrLv: {} };
    frames.forEach(function (f) {
      if (spec.type === "array") Object.keys(f.ptr || {}).forEach(function (row) {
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
      ctx.ivDomain = [Math.min.apply(null, all.map(function (d) { return d[0]; })) - 1, Math.max.apply(null, all.map(function (d) { return d[1]; })) + 1];
    }
    return ctx;
  }
  function buildView(spec, f, W, ctx) {
    var v = new View(ctx);
    (VIEW[spec.type] || viewArray)(v, spec, f, W, ctx);
    v.byKey = {};
    v.items.forEach(function (it) { v.byKey[it.k] = it; });
    v.adj = {};
    v.links.forEach(function (l, i) {
      (v.adj[l.a] = v.adj[l.a] || []).push({ to: l.b, link: i, rev: false });
      if (l.two) (v.adj[l.b] = v.adj[l.b] || []).push({ to: l.a, link: i, rev: true });
    });
    return v;
  }

  // ── storyboard: the base view, one scene per frame, a result scene ─────────
  // The "base" state is the input with no highlights (what the build move shows).
  function baseFrame(spec, frames) {
    var f0 = frames[0] || {};
    var b = { note: "" };
    if (spec.type === "bits") b.rows = f0.rows;
    if (spec.type === "stack") b.stack = [];
    if (spec.type === "map") b.map = {};
    return b;
  }
  function framesOf(spec) {
    if (spec.type === "flow") return (spec.steps || []).map(function (t, i) { return { at: i, note: t, cap: t }; });
    return spec.frames && spec.frames.length ? spec.frames : [{ note: "" }];
  }
  var BUILD_CAPTION = { array: "The input", grid: "The grid", tree: "The tree", ntree: "The tree of choices", list: "The linked list",
                        graph: "The graph", stack: "The tokens to read and an empty stack", map: "The input and an empty hash map",
                        intervals: "The intervals on a number line", bits: "The numbers in binary", flow: "The steps" };
  function buildDetail(spec) {
    if (spec.type === "array") return (spec.rows || []).map(function (r) { return r[0] + " = [" + r[1].join(", ") + "]"; }).join(" · ");
    if (spec.type === "list") return (spec.nodes || []).join(" → ");
    if (spec.type === "intervals") return (spec.items || []).map(function (iv) { return "[" + iv.join(", ") + "]"; }).join(" ");
    if (spec.type === "stack" || spec.type === "map") return (spec.tokens || []).join(" ");
    if (spec.type === "graph") return (spec.nodes || []).length + " nodes, " + (spec.edges || []).length + " links";
    if (spec.type === "grid") return (spec.grid || []).length + " × " + Math.max.apply(null, (spec.grid || [[]]).map(function (r) { return r.length; }));
    return "";
  }
  function diffVals(a, b) { var out = []; Object.keys(b.vals).forEach(function (id) { if (id in a.vals && String(a.vals[id]) !== String(b.vals[id])) out.push(id); }); return out; }
  function ptrMoves(a, b) {
    var out = [];
    Object.keys(b.ptr).forEach(function (k) { var p = a.ptr[k]; if (!p || p.i !== b.ptr[k].i) out.push(k); });
    return out;
  }
  function focusIds(v, f) {
    var ids = [];
    v.order.forEach(function (id) {
      var it = v.byKey["c:" + id] || v.byKey["g:" + id] || v.byKey["n:" + id] || v.byKey[id] || v.byKey["s:" + id] || v.byKey["mk:" + id.slice(2)];
      if (it && it.a && (it.a.stroke === C.hlS || it.a.stroke === C.okS || it.a.stroke === C.badS)) ids.push(id);
    });
    return ids;
  }
  function stateIds(v, color) {
    return v.order.filter(function (id) {
      var it = v.byKey["c:" + id] || v.byKey["g:" + id] || v.byKey["n:" + id] || v.byKey[id] || v.byKey["s:" + id];
      return it && it.a && it.a.stroke === color;
    });
  }

  // Choose the move for a frame from what changes in it (the frame's own "move" wins when it is valid)
  function deriveMove(spec, pv, v, f, pf) {
    var t = spec.type;
    if (t === "flow") return "flow";
    if (t === "list" && JSON.stringify(f.order || null) !== JSON.stringify(pf.order || null)) return "rearrange";
    if (t === "tree" && JSON.stringify(f.tree_after || null) !== JSON.stringify(pf.tree_after || null)) return "rearrange";
    if (t === "stack" && JSON.stringify(f.stack || []) !== JSON.stringify(pf.stack || [])) return "push";
    if (t === "map" && JSON.stringify(f.map || {}) !== JSON.stringify(pf.map || {})) return "store";
    if (t === "grid" && f.path && f.path.length) return "flow";
    if (t === "intervals" && (f.out || []).length > (pf.out || []).length) return "write";
    if (t === "bits") return "write";
    if (diffVals(pv, v).length) return "write";
    if (ptrMoves(pv, v).length || JSON.stringify(f.win || null) !== JSON.stringify(pf.win || null)) return "pointer";
    if ((t === "tree" || t === "ntree" || t === "graph" || t === "list") && (anyList(f.ok) || anyList(f.hl) || anyList(f.bad))) return "flow";
    if (anyList(f.bad) || anyList(f.ok)) return "mark";
    return "spotlight";
  }

  // plan(): check the storyboard and turn it into playable scenes + notes (what the app changed and why)
  function plan(spec, W, uid) {
    var frames = framesOf(spec), notes = [];
    var ctx = context(spec, frames, uid || 0);
    W = W || 800;
    var views = [buildView(spec, baseFrame(spec, frames), W, ctx)].concat(frames.map(function (f) { return buildView(spec, f, W, ctx); }));
    var raw = spec.story && spec.story.length ? spec.story.slice() : null;
    var scenes = [];
    if (raw) {                                                // an explicit storyboard (validated like the guide says)
      raw.forEach(function (s, i) {
        var sc = { move: String(s.move || ""), caption: s.caption || "", detail: s.detail || "", packet: s.packet || "", explicit: true };
        sc.to = s.frame === undefined || s.frame === null ? (scenes.length ? scenes[scenes.length - 1].to : 0) : clamp(Number(s.frame) + 1, 0, views.length - 1);
        if (MOVES.indexOf(sc.move) < 0) { notes.push("Scene " + (i + 1) + ": unknown move '" + sc.move + "' → spotlight."); sc.move = "spotlight"; }
        if (s.ids) {
          var ids = String(s.ids).split(",").map(function (x) { return x.trim(); }).filter(Boolean);
          var known = ids.filter(function (id) { return views[sc.to].anch[id]; });
          if (known.length < ids.length) notes.push("Scene " + (i + 1) + ": unknown id(s) dropped: " + ids.filter(function (id) { return !views[sc.to].anch[id]; }).join(", ") + ".");
          sc.ids = known;
        }
        if (s.flow) {
          var path = String(s.flow).split(">").map(function (x) { return x.trim(); }).filter(Boolean), v = views[sc.to], hops = [];
          for (var k = 1; k < path.length; k++) {
            var a = path[k - 1], b = path[k];
            if (!v.anch[a] || !v.anch[b]) { notes.push("Scene " + (i + 1) + ": hop " + a + ">" + b + " uses an unknown id; dropped."); continue; }
            var route = shortest(v, a, b, 4);
            if (!route) { notes.push("Scene " + (i + 1) + ": no link from " + a + " to " + b + " within 4 hops; hop dropped."); continue; }
            if (route.length > 1) notes.push("Scene " + (i + 1) + ": no direct link " + a + ">" + b + "; re-routed via " + route.slice(0, -1).map(function (h) { return h.to; }).join(", ") + ".");
            hops = hops.concat(route);
          }
          sc.hops = hops;
        }
        scenes.push(sc);
      });
      if (!scenes.length || scenes[0].move !== "build") { notes.push("The story must start with build: one was inserted."); scenes.unshift({ move: "build", caption: "", detail: "", to: 0 }); }
    } else {                                                  // default story from the frames
      scenes.push({ move: "build", caption: BUILD_CAPTION[spec.type] || "The input", detail: buildDetail(spec), to: 0 });
      frames.forEach(function (f, i) {
        var pf = i ? frames[i - 1] : baseFrame(spec, frames);
        var mv = f.move && MOVES.indexOf(f.move) >= 0 ? f.move : deriveMove(spec, views[i], views[i + 1], f, pf);
        if (f.move && MOVES.indexOf(f.move) < 0) notes.push("Frame " + (i + 1) + ": unknown move '" + f.move + "' → " + mv + ".");
        scenes.push({ move: mv, caption: f.cap || f.note || "", detail: f.detail || "", packet: f.packet || "", to: i + 1 });
      });
    }
    if (scenes[scenes.length - 1].move !== "result") {
      var meta = spec.meta || {};
      scenes.push({ move: "result", caption: meta.pattern ? "The idea: " + meta.pattern : "The result", detail: meta.complexity || "", to: views.length - 1 });
    }
    if (scenes.length > MAX_SCENES) {
      notes.push("At most " + MAX_SCENES + " scenes: " + (scenes.length - MAX_SCENES) + " dropped before the result.");
      scenes = scenes.slice(0, MAX_SCENES - 1).concat([scenes[scenes.length - 1]]);
    }
    var DEFAULT_CAP = { build: "The input", pointer: "Move the pointer", write: "Write the new value", flow: "Follow the links",
                        rearrange: "Re-link the structure", spotlight: "Look at these", mark: "Keep or reject", push: "Push and pop",
                        store: "Store it in the hash map", result: "The result" };
    scenes.forEach(function (sc, i) {
      if (!sc.caption) { sc.caption = DEFAULT_CAP[sc.move]; if (raw && sc.explicit) notes.push("Scene " + (i + 1) + ": no caption; default used."); }
      if (words(sc.caption) > 16) { sc.caption = sc.caption.split(/\s+/).slice(0, 16).join(" ") + "…"; notes.push("Scene " + (i + 1) + ": caption cut to 16 words."); }
      sc.from = i ? scenes[i - 1].to : null;
    });
    return { scenes: scenes, notes: notes, views: views, frames: frames, ctx: ctx };
  }
  // shortest path along existing links in their real direction (two-way links can be travelled back as a reply)
  function shortest(v, a, b, maxHops) {
    var prev = {}, q = [a], seen = {}; seen[a] = 1;
    while (q.length) {
      var u = q.shift();
      if (u === b) break;
      (v.adj[u] || []).forEach(function (e) { if (!seen[e.to]) { seen[e.to] = 1; prev[e.to] = { from: u, e: e }; q.push(e.to); } });
    }
    if (!seen[b] || a === b) return null;
    var hops = [], cur = b;
    while (cur !== a) { var p = prev[cur]; hops.unshift({ from: p.from, to: cur, link: p.e.link, rev: p.e.rev }); cur = p.from; }
    return hops.length <= maxHops ? hops : null;
  }
  LC.plan = function (spec) { var p = plan(spec, 800, 0); return { scenes: p.scenes.map(function (s) { return { move: s.move, caption: s.caption, detail: s.detail, to: s.to, hops: (s.hops || []).length }; }), notes: p.notes }; };

  // ══════════════════════════ engine (browser only) ══════════════════════════
  if (typeof document === "undefined") { if (typeof module !== "undefined") module.exports = LC; return; }

  function Clock() { this.t = 0; this.tw = []; }
  Clock.prototype.tween = function (ms, fn, ease) {
    var self = this;
    return new Promise(function (res) { self.tw.push({ t0: self.t, d: Math.max(1, ms), fn: fn, e: ease || lin, res: res }); });
  };
  Clock.prototype.wait = function (ms) { return this.tween(ms, null); };
  Clock.prototype.tick = function (dt) {
    this.t += dt;
    var list = this.tw.slice();
    for (var i = 0; i < list.length; i++) {
      var x = list[i], k = Math.min(1, (this.t - x.t0) / x.d);
      if (x.fn) x.fn(x.e(k));
      if (k >= 1) { var j = this.tw.indexOf(x); if (j >= 0) this.tw.splice(j, 1); x.res(); }
    }
  };
  Clock.prototype.clear = function () { this.tw = []; };

  function hexRgb(h) { h = String(h); if (h[0] !== "#" || (h.length !== 7)) return null; return [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)]; }
  function mixColor(a, b, k) {
    var A = hexRgb(a), B = hexRgb(b);
    if (!A || !B) return k < 0.5 ? a : b;
    return "#" + [0, 1, 2].map(function (i) { var c = Math.round(A[i] + (B[i] - A[i]) * k); return (c < 16 ? "0" : "") + c.toString(16); }).join("");
  }
  var NUM = { x: 1, y: 1, width: 1, height: 1, cx: 1, cy: 1, r: 1, x1: 1, y1: 1, x2: 1, y2: 1, rx: 1, "stroke-width": 1, "stroke-opacity": 1, "font-size": 1 };

  // ── the player ─────────────────────────────────────────────────────────
  var uidSeq = 0;
  function Player(el, spec) {
    this.el = el; this.spec = spec; this.uid = ++uidSeq;
    this.clock = new Clock(); this.speed = 1; this.playing = false; this.run = 0; this.i = -1; this.dims = {};
    this.reduced = !!(window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches);
  }
  Player.prototype.setup = function () {
    var W = this.canvas.clientWidth || this.el.clientWidth;
    if (!W) return false;
    this.W = W;
    this.P = plan(this.spec, W, this.uid);
    this.VW = Math.max(W, Math.max.apply(null, this.P.views.map(function (v) { return v.w || 0; })));
    this.H = Math.max.apply(null, this.P.views.map(function (v) { return v.h; }));
    this.makeSvg();
    return true;
  };
  Player.prototype.makeSvg = function () {
    var c = this.canvas;
    while (c.firstChild) c.removeChild(c.firstChild);
    var svg = document.createElementNS(NS, "svg");
    svg.setAttribute("xmlns", NS);
    svg.setAttribute("width", "100%");
    svg.setAttribute("font-family", FONT);
    svg.setAttribute("viewBox", "0 0 " + this.VW + " " + this.H);
    svg.setAttribute("preserveAspectRatio", "xMidYMid meet");
    svg.setAttribute("class", "lcv-svg");
    var defs = document.createElementNS(NS, "defs"), u = this.uid;
    defs.innerHTML =
      '<filter id="lcvsh-' + u + '" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="1.6" stdDeviation="1.6" flood-color="#0f172a" flood-opacity="0.16"/></filter>' +
      '<filter id="lcvgl-' + u + '" x="-100%" y="-100%" width="300%" height="300%"><feGaussianBlur stdDeviation="2.6" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>' +
      [["line", C.line], ["pri", C.pri], ["ok", C.okS], ["bad", C.badS], ["rand", C.rand], ["hl", C.hlS]].map(function (m) {
        return '<marker id="lcvar-' + u + "-" + m[0] + '" viewBox="0 -5 10 10" refX="9" refY="0" markerUnits="userSpaceOnUse" markerWidth="11" markerHeight="11" orient="auto"><path d="M0,-4.5L10,0L0,4.5Z" fill="' + m[1] + '"/></marker>';
      }).join("");
    svg.appendChild(defs);
    svg.appendChild(document.createElementNS(NS, "rect"));
    svg.lastChild.setAttribute("x", 0); svg.lastChild.setAttribute("y", 0); svg.lastChild.setAttribute("width", this.VW); svg.lastChild.setAttribute("height", this.H);
    svg.lastChild.setAttribute("fill", "#ffffff");
    this.layers = [0, 1, 2, 3, 4].map(function (l) { var g = document.createElementNS(NS, "g"); g.setAttribute("data-layer", l); svg.appendChild(g); return g; });
    this.svg = svg; this.nodes = {}; this.cur = {};
    c.appendChild(svg);
  };

  // put a view on the stage instantly (opacity overrides allowed)
  Player.prototype.show = function (v, opts) {
    opts = opts || {};
    var keep = {}, self = this;
    v.items.forEach(function (it) {
      keep[it.k] = 1;
      var nd = self.nodes[it.k];
      if (!nd) { nd = document.createElementNS(NS, it.tag); nd.setAttribute("data-k", it.k); self.layers[it.l].appendChild(nd); self.nodes[it.k] = nd; }
      Object.keys(it.a).forEach(function (k) { if (it.a[k] === null || it.a[k] === undefined) nd.removeAttribute(k); else nd.setAttribute(k, it.a[k]); });
      if (it.tag === "text") nd.textContent = it.tx === undefined ? "" : it.tx;
      var op = opts.op !== undefined ? opts.op : it.op;
      nd.setAttribute("opacity", op);
      nd.removeAttribute("transform");
      self.cur[it.k] = { a: Object.assign({}, it.a), op: op, tx: it.tx, it: it };
    });
    Object.keys(this.nodes).forEach(function (k) { if (!keep[k]) { var nd = self.nodes[k]; if (nd.parentNode) nd.parentNode.removeChild(nd); delete self.nodes[k]; delete self.cur[k]; } });
    this.clearFx();
    this.view = v;
  };
  Player.prototype.clearFx = function () { var fx = this.layers[4]; while (fx.firstChild) fx.removeChild(fx.firstChild); };

  // morph the stage from what is shown to view v (positions, colours, opacity; new items fade in, gone items fade out)
  Player.prototype.morph = function (v, ms, ease, opFn) {
    var self = this, from = {}, keep = {};
    Object.keys(this.cur).forEach(function (k) { from[k] = self.cur[k]; });
    v.items.forEach(function (it) {
      keep[it.k] = 1;
      var nd = self.nodes[it.k];
      if (!nd) {
        nd = document.createElementNS(NS, it.tag); nd.setAttribute("data-k", it.k); self.layers[it.l].appendChild(nd); self.nodes[it.k] = nd;
        Object.keys(it.a).forEach(function (k) { if (it.a[k] !== null && it.a[k] !== undefined) nd.setAttribute(k, it.a[k]); });
        if (it.tag === "text") nd.textContent = it.tx === undefined ? "" : it.tx;
        nd.setAttribute("opacity", 0);
        from[it.k] = { a: Object.assign({}, it.a), op: 0, tx: it.tx };
      } else {
        Object.keys(it.a).forEach(function (k) { if (!NUM[k] && k !== "fill" && k !== "stroke") { if (it.a[k] === null || it.a[k] === undefined) nd.removeAttribute(k); else nd.setAttribute(k, it.a[k]); } });
      }
    });
    var gone = Object.keys(this.nodes).filter(function (k) { return !keep[k]; });
    var targets = {};
    v.items.forEach(function (it) { targets[it.k] = it; });
    return this.clock.tween(ms, function (k) {
      v.items.forEach(function (it) {
        var nd = self.nodes[it.k], f = from[it.k] || { a: it.a, op: it.op };
        Object.keys(it.a).forEach(function (a) {
          var b = it.a[a], s = f.a[a];
          if (NUM[a] && typeof b === "number") nd.setAttribute(a, typeof s === "number" ? s + (b - s) * k : b);
          else if (a === "fill" || a === "stroke") nd.setAttribute(a, mixColor(s === undefined ? b : s, b, k));
        });
        if (it.k === "path" && it.a.d && k >= 1) nd.setAttribute("d", it.a.d);
        if (it.tag === "text" && k >= 0.5 && nd.textContent !== String(it.tx === undefined ? "" : it.tx)) nd.textContent = it.tx === undefined ? "" : it.tx;
        var target = opFn ? opFn(it) : it.op;
        nd.setAttribute("opacity", f.op + (target - f.op) * k);
      });
      gone.forEach(function (key) { var nd = self.nodes[key]; if (nd) nd.setAttribute("opacity", (1 - k) * (from[key] ? from[key].op : 1)); });
    }, ease || easeInOutQuad).then(function () {
      gone.forEach(function (key) { var nd = self.nodes[key]; if (nd && nd.parentNode) nd.parentNode.removeChild(nd); delete self.nodes[key]; delete self.cur[key]; });
      v.items.forEach(function (it) { self.cur[it.k] = { a: Object.assign({}, it.a), op: opFn ? opFn(it) : it.op, tx: it.tx, it: it }; });
      self.view = v;
    });
  };

  // effects on a block (all its items, through the transform attribute, around the block centre)
  Player.prototype.grpNodes = function (id) {
    var self = this;
    return Object.keys(this.cur).filter(function (k) { return self.cur[k].it && self.cur[k].it.grp === id; }).map(function (k) { return self.nodes[k]; }).filter(Boolean);
  };
  Player.prototype.xform = function (id, s, dx, dy, sx) {
    var a = this.view && this.view.anch[id];
    if (!a) return;
    var t = "translate(" + a.cx + "," + a.cy + ") scale(" + (sx === undefined ? s : sx) + "," + s + ") translate(" + (-a.cx) + "," + (-a.cy) + ") translate(" + (dx || 0) + "," + (dy || 0) + ")";
    this.grpNodes(id).forEach(function (nd) { if (s === 1 && !dx && !dy && (sx === undefined || sx === 1)) nd.removeAttribute("transform"); else nd.setAttribute("transform", t); });
  };
  Player.prototype.pulse = function (id) {                     // arrival: 1 → 1.08 → 1 in 300 ms
    var self = this;
    return this.clock.tween(300, function (k) { self.xform(id, k >= 1 ? 1 : 1 + 0.08 * Math.sin(Math.PI * k)); });
  };
  Player.prototype.shake = function (id) {                     // rejected: shake 3×
    var self = this;
    return this.clock.tween(480, function (k) { self.xform(id, 1, k >= 1 ? 0 : 5 * Math.sin(k * Math.PI * 6)); });
  };
  Player.prototype.dropIn = function (id, delay) {             // build: from −24 px, opacity 0 → 1, overshoot
    var self = this, nodes = this.grpNodes(id);
    nodes.forEach(function (nd) { nd.setAttribute("opacity", 0); });
    return this.clock.wait(delay).then(function () {
      return self.clock.tween(650, function (k) {
        self.xform(id, 1, 0, -24 * (1 - k));
        nodes.forEach(function (nd) { var it = self.cur[nd.getAttribute("data-k")]; nd.setAttribute("opacity", clamp(k * 1.6, 0, 1) * (it ? it.it.op : 1)); });
      }, easeOutBack);
    });
  };
  Player.prototype.drawLink = function (key, delay) {         // a link draws itself (dash offset), marker restored after
    var self = this;
    var nds = Object.keys(this.cur).filter(function (k) { return self.cur[k].it && self.cur[k].it.link === key; }).map(function (k) { return self.nodes[k]; });
    var lines = nds.filter(function (nd) { return nd.tagName === "line" || nd.tagName === "path"; }), labels = nds.filter(function (nd) { return nd.tagName === "text"; });
    nds.forEach(function (nd) { nd.setAttribute("opacity", 0); });
    return this.clock.wait(delay).then(function () {
      var info = lines.map(function (nd) {
        var len = nd.getTotalLength ? nd.getTotalLength() : 100;
        return { nd: nd, len: len, dash: nd.getAttribute("stroke-dasharray"), mk: nd.getAttribute("marker-end"), op: self.cur[nd.getAttribute("data-k")].op };
      });
      info.forEach(function (x) { x.nd.removeAttribute("marker-end"); x.nd.setAttribute("stroke-dasharray", x.len + " " + x.len); x.nd.setAttribute("stroke-dashoffset", x.len); x.nd.setAttribute("opacity", x.op); });
      return self.clock.tween(420, function (k) { info.forEach(function (x) { x.nd.setAttribute("stroke-dashoffset", x.len * (1 - k)); }); }).then(function () {
        info.forEach(function (x) {
          x.nd.removeAttribute("stroke-dashoffset");
          if (x.dash) x.nd.setAttribute("stroke-dasharray", x.dash); else x.nd.removeAttribute("stroke-dasharray");
          if (x.mk) x.nd.setAttribute("marker-end", x.mk);
        });
        labels.forEach(function (nd) { nd.setAttribute("opacity", self.cur[nd.getAttribute("data-k")].op); });
      });
    });
  };
  // a packet travels a polyline at the constant speed; label chip optional; onStep(k, point) for followers
  Player.prototype.packet = function (pts, color, label, onStep) {
    var self = this, g = document.createElementNS(NS, "g");
    this.layers[4].appendChild(g);
    g.innerHTML = '<circle r="11" fill="' + color + '" opacity="0.22"/><circle r="6" fill="' + color + '" stroke="#ffffff" stroke-width="2" filter="url(#lcvgl-' + this.uid + ')"/>' +
      (label !== undefined && label !== null && label !== "" ? '<g transform="translate(10,-20)"><rect x="0" y="-11" rx="10" height="20" width="' + (String(label).length * 7.2 + 14) + '" fill="' + color +
        '"/><text x="7" y="3.5" font-size="11.5" font-weight="800" fill="#ffffff"></text></g>' : "");
    var tx = g.querySelector("text");
    if (tx) tx.textContent = fit(label, 18);
    var at = polyAt(pts), L = polyLen(pts);
    return this.clock.tween(Math.max(120, L / PX_PER_S * 1000), function (k) {
      var p = at(k);
      g.setAttribute("transform", "translate(" + p[0].toFixed(1) + "," + p[1].toFixed(1) + ")");
      if (onStep) onStep(k, p);
    }, lin).then(function () { if (g.parentNode) g.parentNode.removeChild(g); });
  };
  Player.prototype.dimExcept = function (ids, op, ms) {
    var self = this, keepGrp = {}, keepLink = {};
    ids.forEach(function (id) { keepGrp[id] = 1; });
    (this.view.links || []).forEach(function (l) { if (keepGrp[l.a] && keepGrp[l.b] && l.key) keepLink[l.key] = 1; });
    var target = {};
    Object.keys(this.cur).forEach(function (k) {
      var c = self.cur[k], it = c.it;
      if (!it) return;
      var involved = (it.grp && keepGrp[it.grp]) || (it.link && keepLink[it.link]) || (!it.grp && !it.link && it.l === 3);
      target[k] = involved ? c.op : Math.min(c.op, op);
    });
    var start = {};
    Object.keys(target).forEach(function (k) { start[k] = Number(self.nodes[k] ? self.nodes[k].getAttribute("opacity") : 1); });
    return this.clock.tween(ms, function (k) { Object.keys(target).forEach(function (key) { var nd = self.nodes[key]; if (nd) nd.setAttribute("opacity", start[key] + (target[key] - start[key]) * k); }); });
  };

  // route between two blocks along the links of the view (array: along the row, then across rows)
  Player.prototype.route = function (v, a, b) {
    if (a === b) return [[v.anch[a].cx, v.anch[a].cy]];
    var hops = shortest(v, a, b, 1e9);
    if (!hops) return [[v.anch[a].cx, v.anch[a].cy], [v.anch[b].cx, v.anch[b].cy]];
    var pts = [[v.anch[a].cx, v.anch[a].cy]];
    hops.forEach(function (h) {
      var l = v.links[h.link], seg = l.pts.slice();
      if (h.rev) seg.reverse();
      if (seg.length > 2) pts = pts.concat(seg.slice(1)); else pts.push([v.anch[h.to].cx, v.anch[h.to].cy]);
    });
    return pts;
  };

  // ── the moves ───────────────────────────────────────────────────────────
  var MOVE = {};
  MOVE.build = function (pl, sc, v) {
    pl.show(v, { op: 0 });
    var n = v.order.length, stagger = Math.min(280, 2600 / Math.max(1, n)), jobs = [];
    var misc = Object.keys(pl.cur).filter(function (k) { var it = pl.cur[k].it; return it && !it.grp && !it.link; });
    jobs.push(pl.clock.tween(400, function (k) { misc.forEach(function (key) { var nd = pl.nodes[key]; if (nd) nd.setAttribute("opacity", k * pl.cur[key].op); }); }));
    v.order.forEach(function (id, i) { jobs.push(pl.dropIn(id, i * stagger)); });
    var visible = {}, linkJobs = [];
    v.order.forEach(function (id, i) { visible[id] = i * stagger + 650; });
    var drawn = {}, lk = v.links.filter(function (l) { return l.key && !drawn[l.key] && (drawn[l.key] = 1); });
    lk.forEach(function (l) { jobs.push(pl.drawLink(l.key, Math.max(visible[l.a] || 0, visible[l.b] || 0))); });     // a link is drawn once both ends are visible
    return Promise.all(jobs);
  };
  MOVE.pointer = function (pl, sc, v, pv) {
    return movePointers(pl, v, pv).then(function () { return pl.morph(v, 380); });
  };
  function movePointers(pl, v, pv) {
    var moves = ptrMoves(pv, v), chain = Promise.resolve();
    moves.forEach(function (k) {
      chain = chain.then(function () {
        var p = v.ptr[k], q = pv.ptr[k];
        var target = p.tokens ? "tok:" + p.i : p.list ? v.keys && v.keys[p.i] : p.row + ":" + p.i;
        var start = q ? (q.tokens ? "tok:" + q.i : q.list ? pv.keys && pv.keys[q.i] : q.row + ":" + q.i) : null;
        var lab = pl.nodes[p.key];
        if (!start || !pv.anch[start] || !v.anch[target] || p.i < 0 || q.i < 0) return null;
        var pts = pl.route(pv, start, target);
        var lx0 = lab ? Number(lab.getAttribute("x")) : 0, ax0 = pv.anch[start].cx;
        if (lab) lab.setAttribute("opacity", 1);
        return pl.packet(pts, LINK.control, k.split(":").pop(), function (kk, pt) { if (lab) lab.setAttribute("x", lx0 + (pt[0] - ax0)); }).then(function () { return pl.pulse(target); });
      });
    });
    return chain;
  }
  MOVE.write = function (pl, sc, v, pv) {
    var changed = diffVals(pv, v), chain = Promise.resolve();
    var growing = (v.out || []).filter(function (id) { return !pv.anch[id]; });
    if (growing.length) {                                     // intervals: result bars grow one after another
      chain = pl.morph(v, 300, null, function (it) { return it.grp && growing.indexOf(it.grp) >= 0 ? 0 : it.op; });
      growing.forEach(function (id) {
        chain = chain.then(function () {
          var nodes = pl.grpNodes(id), rect = nodes.filter(function (nd) { return nd.tagName === "rect"; })[0], w = rect ? Number(rect.getAttribute("width")) : 0;
          return pl.clock.tween(520, function (k) { nodes.forEach(function (nd) { nd.setAttribute("opacity", 1); }); if (rect) rect.setAttribute("width", Math.max(1, w * k)); }, easeInOutQuad).then(function () { return pl.pulse(id); });
        });
      });
      return chain.then(function () { pl.cur && Object.keys(pl.cur).forEach(function (k) { var it = pl.cur[k].it; if (it && it.grp && growing.indexOf(it.grp) >= 0) pl.cur[k].op = it.op; }); return pl.morph(v, 200); });
    }
    if (pl.spec.type === "bits") {                            // bits flip like cards (scaleX 1 → 0 → 1)
      var newRows = v.order.filter(function (id) { return !pv.anch[id]; });
      chain = pl.morph(v, 350, null, function (it) { return it.grp && newRows.indexOf(it.grp) >= 0 ? 0 : it.op; });
      if (newRows.length) chain = chain.then(function () { return Promise.all(newRows.map(function (id, i) { pl.grpNodes(id).forEach(function (nd) { nd.setAttribute("opacity", 0); }); return pl.dropIn(id, i * 40); })); });
      if (changed.length) chain = chain.then(function () { return pl.clock.tween(600, function (k) { changed.forEach(function (id) { pl.xform(id, 1, 0, 0, Math.abs(Math.cos(k * Math.PI))); }); }); });
      return chain.then(function () { newRows.concat(changed).forEach(function (id) { pl.xform(id, 1); }); return pl.morph(v, 150); });
    }
    if (changed.length > 4) {                                 // many values at once: they rearrange together
      return pl.morph(v, 650).then(function () { return Promise.all(changed.map(function (id) { return pl.pulse(id); })); });
    }
    changed.forEach(function (id) {
      chain = chain.then(function () {
        var val = v.vals[id], src = null;
        var ptrCells = Object.keys(pv.ptr).map(function (k) { var p = pv.ptr[k]; return p.row !== undefined ? p.row + ":" + p.i : null; }).filter(Boolean);
        var cands = Object.keys(pv.vals).filter(function (s) { return s !== id && String(pv.vals[s]) === String(val); });
        src = cands.filter(function (s) { return ptrCells.indexOf(s) >= 0; })[0] || cands.sort(function (a, b) { return dist([pv.anch[a].cx, pv.anch[a].cy], [pv.anch[id].cx, pv.anch[id].cy]) - dist([pv.anch[b].cx, pv.anch[b].cy], [pv.anch[id].cx, pv.anch[id].cy]); })[0];
        var pts = src ? pl.route(pv, src, id) : [[pv.anch[id].cx, pv.anch[id].cy - 46], [pv.anch[id].cx, pv.anch[id].cy]];
        return pl.packet(pts, LINK.event, val).then(function () {
          var t = pl.grpNodes(id).filter(function (nd) { return nd.tagName === "text"; })[0];
          if (t) t.textContent = fit(val, 8);
          return pl.pulse(id);
        });
      });
    });
    return chain.then(function () { return pl.morph(v, 380); });
  };
  MOVE.rearrange = function (pl, sc, v) { return pl.morph(v, 800, easeInOutQuad).then(function () { return Promise.all(stateIds(v, C.okS).slice(0, 6).map(function (id) { return pl.pulse(id); })); }); };
  MOVE.spotlight = function (pl, sc, v) {
    var ids = focusIds(v);
    return pl.morph(v, 300).then(function () { return ids.length ? pl.dimExcept(ids, 0.22, 300) : null; });
  };
  MOVE.mark = function (pl, sc, v) {
    var ok = stateIds(v, C.okS), bad = stateIds(v, C.badS);
    return pl.morph(v, 350).then(function () {
      var chain = Promise.resolve();
      ok.forEach(function (id, i) { chain = chain.then(function () { return pl.pulse(id); }); });
      bad.forEach(function (id) { chain = chain.then(function () { return pl.shake(id); }); });
      return chain;
    });
  };
  // flow: hops along existing links in their real direction, with fan-out; 3 packets 350 ms apart; others dim to 35%
  function flowHops(pl, sc, v, pv) {
    var t = pl.spec.type;
    if (sc.hops && sc.hops.length) return sc.hops;
    if (t === "flow") { var i = sc.to - 1; return i > 0 ? [{ from: "s:" + (i - 1), to: "s:" + i, link: v.links.findIndex(function (l) { return l.key === "a:" + i; }) }] : []; }
    if (t === "grid" && v.pathIds) {
      var hp = [];
      for (var k = 1; k < v.pathIds.length; k++) {
        var a = v.pathIds[k - 1], b = v.pathIds[k], r = shortest(v, a, b, 1);
        if (r) hp = hp.concat(r);
      }
      return hp;
    }
    var targets = focusIds(v);
    if (t === "tree" || t === "ntree") {                    // root → every node the step is about (fan-out at branches)
      var need = {}, hops = [];
      targets.forEach(function (id) { var c = id; while (v.parentOf[c]) { need[c] = 1; c = v.parentOf[c]; } });
      v.order.forEach(function (id) { if (need[id]) hops.push({ from: v.parentOf[id], to: id, link: v.links.findIndex(function (l) { return l.key === "e:" + id; }) }); });
      return hops;
    }
    if (t === "list") {                                     // the walk from the head to the furthest node of the step
      var far = -1;
      (v.keys || []).forEach(function (id, i) { if (targets.indexOf(id) >= 0) far = Math.max(far, i); });
      Object.keys(v.ptr).forEach(function (k) { far = Math.max(far, v.ptr[k].i); });
      var hl = [];
      for (var j = 1; j <= far; j++) hl.push({ from: v.keys[j - 1], to: v.keys[j], link: v.links.findIndex(function (l) { return l.key === "a:" + v.keys[j - 1]; }) });
      if (v.cyc !== null && v.cyc !== undefined && far === v.keys.length - 1) hl.push({ from: v.keys[far], to: v.keys[v.cyc], link: v.links.findIndex(function (l) { return l.key === "cyc"; }) });
      return hl;
    }
    if (t === "graph") {                                    // processed → newly reached (frontier); or the answer path
      var okIds = stateIds(v, C.okS), hlIds = stateIds(v, C.hlS), hg = [];
      v.links.forEach(function (l, li) {
        var aOk = okIds.indexOf(l.a) >= 0, bOk = okIds.indexOf(l.b) >= 0, aH = hlIds.indexOf(l.a) >= 0, bH = hlIds.indexOf(l.b) >= 0;
        if (hlIds.length ? (aOk && bH) : (aOk && bOk)) hg.push({ from: l.a, to: l.b, link: li });
        else if (l.two && (hlIds.length ? (bOk && aH) : false)) hg.push({ from: l.b, to: l.a, link: li, rev: true });
      });
      var eh = (pl.P.frames[sc.to - 1] || {}).edges_hl;
      if (eh && eh.length) hg = eh.map(function (e) { var li = v.links.findIndex(function (l) { return l.a === String(e[0]) && l.b === String(e[1]); }); return li >= 0 ? { from: String(e[0]), to: String(e[1]), link: li } : null; }).filter(Boolean);
      return hg;
    }
    return [];
  }
  MOVE.flow = function (pl, sc, v, pv) {
    var hops = flowHops(pl, sc, v, pv);
    if (!hops.length) return MOVE.spotlight(pl, sc, v);
    var involved = {};
    hops.forEach(function (h) { involved[h.from] = 1; involved[h.to] = 1; });
    var badIds = stateIds(v, C.badS);
    var color = badIds.length && hops.some(function (h) { return badIds.indexOf(h.to) >= 0; }) && !stateIds(v, C.okS).length ? LINK.feedback : (pl.spec.type === "flow" ? LINK.control : LINK.data);
    var label = sc.packet || { tree: "visit", ntree: "explore", list: "walk", graph: "BFS", grid: "path", flow: "next" }[pl.spec.type] || "";
    // schedule: each hop starts when its source has been reached (fan-out); a block emits once
    var reach = {}, plan = [];
    var starts = hops.filter(function (h) { return !hops.some(function (g) { return g.to === h.from; }); }).map(function (h) { return h.from; });
    starts.forEach(function (s) { reach[s] = 0; });
    var pending = hops.slice(), guard = 0;
    while (pending.length && guard++ < 500) {
      for (var i = 0; i < pending.length; i++) {
        var h = pending[i];
        if (reach[h.from] === undefined) continue;
        var l = v.links[h.link], pts = l ? l.pts.slice() : [[v.anch[h.from].cx, v.anch[h.from].cy], [v.anch[h.to].cx, v.anch[h.to].cy]];
        if (h.rev) pts.reverse();
        var dur = Math.max(120, polyLen(pts) / PX_PER_S * 1000);
        plan.push({ h: h, pts: pts, t0: reach[h.from], dur: dur });
        if (reach[h.to] === undefined) reach[h.to] = reach[h.from] + dur;
        pending.splice(i, 1); i--;
      }
      if (pending.length && pending.every(function (h) { return reach[h.from] === undefined; })) { reach[pending[0].from] = 0; }
    }
    return pl.morph(v, 300).then(function () { return pl.dimExcept(Object.keys(involved), 0.35, 250); }).then(function () {
      var jobs = [], pulsed = {};
      [0, 1, 2].forEach(function (s) {
        plan.forEach(function (p, pi) {
          jobs.push(pl.clock.wait(p.t0 + s * 350).then(function () {
            return pl.packet(p.pts, color, s === 0 && pi === 0 ? label : null).then(function () {
              if (s === 0 && !pulsed[p.h.to]) { pulsed[p.h.to] = 1; return pl.pulse(p.h.to); }
            });
          }));
        });
      });
      return Promise.all(jobs);
    }).then(function () { return pl.morph(v, 300); });
  };
  MOVE.push = function (pl, sc, v, pv) {
    var a = pv.stack || [], b = v.stack || [], common = 0;
    while (common < a.length && common < b.length && a[common] === b[common]) common++;
    var chain = Promise.resolve();
    if (pv.ptr.now && v.ptr.now && pv.ptr.now.i !== v.ptr.now.i) chain = movePointers(pl, v, pv);
    for (var i = a.length - 1; i >= common; i--) (function (id) {               // pops: the top flies up and fades
      chain = chain.then(function () { var nodes = pl.grpNodes(id); return pl.clock.tween(420, function (k) { pl.xform(id, 1, 0, -30 * k); nodes.forEach(function (nd) { nd.setAttribute("opacity", 1 - k); }); }); });
    })(a[i]);
    chain = chain.then(function () { return pl.morph(v, 300, null, function (it) { return it.grp && b.indexOf(it.grp) >= common ? 0 : it.op; }); });
    for (var j = common; j < b.length; j++) (function (id, j) {                // pushes: a packet from the current token, then the item drops in
      chain = chain.then(function () {
        var from = v.ptr.now ? "tok:" + v.ptr.now.i : null, to = v.slotTop(j);
        var pts = from && v.anch[from] ? [[v.anch[from].cx, v.anch[from].cy + 16], [v.anch[from].cx, to[1] - 30], [to[0], to[1] - 30], to] : [[to[0], to[1] - 40], to];
        return pl.packet(pts, LINK.event, v.vals[id]).then(function () { return pl.dropIn(id, 0); }).then(function () { pl.cur && Object.keys(pl.cur).forEach(function (k) { var it = pl.cur[k].it; if (it && it.grp === id) pl.cur[k].op = it.op; }); });
      });
    })(b[j], j);
    return chain.then(function () { return pl.morph(v, 250); }).then(function () { var bad = stateIds(v, C.badS); return bad.length ? pl.shake(bad[0]) : null; });
  };
  MOVE.store = function (pl, sc, v, pv) {
    var pm = pv.map || {}, m = v.map || {}, chain = Promise.resolve();
    var changed = Object.keys(m).filter(function (k) { return !(k in pm) || String(pm[k]) !== String(m[k]); });
    var fresh = changed.filter(function (k) { return !(k in pm); }).map(function (k) { return "m:" + k; });
    if (pv.ptr.now && v.ptr.now && pv.ptr.now.i !== v.ptr.now.i) chain = movePointers(pl, v, pv);
    chain = chain.then(function () { return pl.morph(v, 300, null, function (it) { return it.grp && fresh.indexOf(it.grp) >= 0 ? 0 : it.op; }); });
    changed.forEach(function (k) {
      var id = "m:" + k;
      chain = chain.then(function () {
        var from = v.ptr.now ? "tok:" + v.ptr.now.i : null, a = v.anch[id];
        var pts = from && v.anch[from] ? [[v.anch[from].cx, v.anch[from].cy + 16], [v.anch[from].cx, a.cy - 22], [a.x + 20, a.cy - 22], [a.x + 20, a.cy]] : [[a.x + 20, a.cy - 40], [a.x + 20, a.cy]];
        return pl.packet(pts, LINK.event, k + " → " + m[k]).then(function () {
          if (fresh.indexOf(id) >= 0) return pl.dropIn(id, 0).then(function () { Object.keys(pl.cur).forEach(function (kk) { var it = pl.cur[kk].it; if (it && it.grp === id) pl.cur[kk].op = it.op; }); });
          return pl.pulse(id);
        });
      });
    });
    return chain.then(function () { return pl.morph(v, 250); });
  };
  MOVE.result = function (pl, sc, v) {
    return pl.morph(v, 350).then(function () {
      var jobs = [], seenKey = {}, links = v.links.filter(function (l) { return l.key && !seenKey[l.key] && (seenKey[l.key] = 1); });
      if (!links.length) {                                  // no drawn links (arrays, grids): one packet along each row of blocks
        var rows = {};
        v.order.forEach(function (id) { var r = id.indexOf(":") >= 0 ? id.slice(0, id.lastIndexOf(":")) : id.split(",")[0]; (rows[r] = rows[r] || []).push(id); });
        Object.keys(rows).slice(0, 6).forEach(function (r, i) {
          var ids = rows[r]; if (ids.length < 2) return;
          var pts = ids.map(function (id) { return [v.anch[id].cx, v.anch[id].cy]; });
          jobs.push(pl.clock.wait(i * 120).then(function () { return pl.packet(pts, LINK.creates, null); }));
        });
      } else {
        links.slice(0, 40).forEach(function (l, i) {
          jobs.push(pl.clock.wait(i * 120).then(function () { return pl.packet(l.pts, LINK.creates, null).then(function () { return pl.pulse(l.b); }); }));
        });
      }
      return Promise.all(jobs);
    });
  };

  // ── running the story: one async loop per run; a new run cancels the old one ──
  Player.prototype.endState = function (i) {
    var sc = this.P.scenes[i];
    this.show(this.P.views[sc.to]);
    if (sc.move === "spotlight") { var ids = focusIds(this.P.views[sc.to]), self = this; if (ids.length) { this.dimExcept(ids, 0.22, 1); this.clock.tick(2); } }
  };
  Player.prototype.startState = function (i) {
    if (i === 0) { this.show(this.P.views[0], { op: 0 }); return; }
    this.show(this.P.views[this.P.scenes[i].from]);           // the full picture at the start of that scene
  };
  Player.prototype.runFrom = function (start) {
    var self = this, tok = ++this.run;
    this.clock.clear(); this.clock.t = 0;                         // every run starts at clock 0: same story, same frames
    this.startState(start);
    var loop = function (i) {
      if (tok !== self.run) return;
      if (i >= self.P.scenes.length) { self.i = self.P.scenes.length - 1; self.playing = false; self.idle = true; self.ui(); if (self.onEnd) self.onEnd(); return; }
      self.i = i; self.ui();
      var sc = self.P.scenes[i], v = self.P.views[sc.to], pv = sc.from === null ? null : self.P.views[sc.from];
      Promise.resolve(MOVE[sc.move](self, sc, v, pv)).then(function () {
        if (tok !== self.run) return;
        return self.clock.wait(holdMs(sc));
      }).then(function () { loop(i + 1); });
    };
    loop(start);
  };
  Player.prototype.goto = function (i) {                       // static: the end state of scene i (Previous / Next, export)
    this.run++; this.clock.clear(); this.playing = false; this.idle = true; this.fresh = false;
    this.i = clamp(i, 0, this.P.scenes.length - 1);
    this.endState(this.i);
    this.ui();
  };
  Player.prototype.play = function () {
    if (this.reduced) { this.goto(this.i + 1 >= this.P.scenes.length ? 0 : this.i + 1); return; }   // reduced motion: final state per click
    this.playing = true;
    if (!this.idle && this.clock.tw.length) { this.ui(); this.loopRaf(); return; }                       // resume a paused run
    var from = this.fresh || this.i < 0 || this.i >= this.P.scenes.length - 1 ? 0 : this.i + 1;            // first Play: the whole story
    this.idle = false; this.fresh = false;
    this.runFrom(from);
    this.loopRaf();
  };
  Player.prototype.pause = function () { this.playing = false; this.ui(); };
  Player.prototype.restart = function () { if (this.reduced) { this.goto(0); return; } this.idle = false; this.fresh = false; this.playing = true; this.runFrom(0); this.loopRaf(); };
  Player.prototype.loopRaf = function () {
    var self = this;
    if (this.raf) return;
    var last = null;
    var step = function (ts) {
      self.raf = null;
      if (!self.playing || !self.el.isConnected) return;
      if (last !== null) self.clock.tick(Math.min(100, ts - last) * self.speed);
      last = ts;
      self.raf = requestAnimationFrame(step);
    };
    this.raf = requestAnimationFrame(step);
  };

  // ── UI: caption bar above the stage, controls, scene list, notes, legend ──
  Player.prototype.build = function () {
    var el = this.el, self = this;
    el.innerHTML =
      '<div class="lcv-capbar"><span class="lcv-scene stepper-count"></span><div class="lcv-captext"><div class="lcv-cap viz-explain"></div><div class="lcv-detail"></div></div></div>' +
      '<div class="lcv-bar">' +
      '<button type="button" class="btn btn-dsa btn-sm lcv-play">▶ Play</button>' +
      '<button type="button" class="btn btn-dsa-outline btn-sm lcv-restart" title="Play from the first scene">↺ Restart</button>' +
      '<button type="button" class="btn btn-dsa-outline btn-sm lcv-prev">◀ Previous</button>' +
      '<button type="button" class="btn btn-dsa-outline btn-sm lcv-next">Next ▶</button>' +
      '<label class="lcv-lab">Speed <input type="range" class="lcv-speed story-range" min="0" max="3" step="1" value="2" aria-label="Animation speed"><span class="lcv-speedval">1x</span></label>' +
      '<label class="lcv-lab">Frame <select class="lcv-frame"><option value="fit">Fit</option><option value="wide">Wide 16:9</option><option value="li">LinkedIn 4:5</option></select></label>' +
      '<button type="button" class="btn btn-dsa-outline btn-sm lcv-rec" title="Record the whole story as a video">⏺ Record video</button>' +
      '<span class="lcv-recmsg"></span></div>' +
      '<div class="lcv-stage"><div class="lcv-band lcv-band-top"></div><div class="viz-canvas lcv-canvas"></div><div class="lcv-band lcv-band-bottom"></div></div>' +
      '<div class="lcv-legend"></div><ol class="lcv-scenes"></ol><div class="lcv-notes"></div>';
    this.canvas = el.querySelector(".lcv-canvas");
    el.querySelector(".lcv-play").addEventListener("click", function () { if (self.playing) self.pause(); else self.play(); });
    el.querySelector(".lcv-restart").addEventListener("click", function () { self.restart(); });
    el.querySelector(".lcv-prev").addEventListener("click", function () { self.goto(self.i - 1); });
    el.querySelector(".lcv-next").addEventListener("click", function () { self.goto(self.i + 1); });
    el.querySelector(".lcv-speed").addEventListener("input", function (e) {       // slider stops: 0.25x, 0.5x, 1x, 2x
      self.speed = SPEEDS[Number(e.target.value)] || 1; el.querySelector(".lcv-speedval").textContent = self.speed + "x"; });
    el.querySelector(".lcv-frame").addEventListener("change", function (e) { el.setAttribute("data-frame", e.target.value); self.ui(); });
    el.querySelector(".lcv-rec").addEventListener("click", function () { self.record(); });
    el.querySelector(".lcv-scenes").addEventListener("click", function (e) {
      var li = e.target.closest("li"); if (!li) return;
      var i = Number(li.getAttribute("data-i"));
      if (self.reduced) { self.goto(i); return; }
      self.playing = true; self.idle = false; self.runFrom(i); self.loopRaf();     // jump: restart from that scene, full picture visible
    });
  };
  Player.prototype.ui = function () {
    var el = this.el, P = this.P;
    if (!P) return;
    var i = Math.max(0, this.i), sc = P.scenes[i];
    el.querySelector(".lcv-scene").textContent = "Scene " + (i + 1) + " / " + P.scenes.length;
    el.querySelector(".lcv-cap").textContent = sc.caption;
    el.querySelector(".lcv-detail").textContent = sc.detail || "";
    el.querySelector(".lcv-detail").style.display = sc.detail ? "" : "none";
    el.querySelector(".lcv-play").innerHTML = this.playing ? "⏸ Pause" : "▶ Play";
    el.querySelector(".lcv-prev").disabled = i <= 0;
    el.querySelector(".lcv-next").disabled = i >= P.scenes.length - 1;
    el.classList.toggle("lcv-playing", this.playing);
    var lis = el.querySelectorAll(".lcv-scenes li");
    lis.forEach(function (li, k) { li.classList.toggle("lcv-active", k === i); li.classList.toggle("lcv-done", k < i); });
    var meta = this.spec.meta || {};
    el.querySelector(".lcv-band-top").textContent = meta.title || "";
    el.querySelector(".lcv-band-bottom").textContent = sc.caption;
    el.__lc = { i: i, frames: P.scenes };                       // read by the diagram exporter
  };
  Player.prototype.fillLists = function () {
    var P = this.P, el = this.el, used = {};
    el.querySelector(".lcv-scenes").innerHTML = P.scenes.map(function (s, k) {
      return '<li data-i="' + k + '"><span class="lcv-mv">' + s.move + "</span><span>" + String(s.caption).replace(/</g, "&lt;") + "</span></li>";
    }).join("");
    P.scenes.forEach(function (s) {
      var t = { pointer: "control", write: "event", push: "event", store: "event", flow: "data", result: "creates" }[s.move];
      if (t) used[t] = 1;
      if (s.move === "mark" || s.move === "flow") { /* feedback appears when something is rejected */ }
    });
    if (P.frames.some(function (f) { return anyList(f.bad); })) used.feedback = 1;
    var leg = Object.keys(LINK).filter(function (k) { return used[k]; }).map(function (k) {
      return '<span class="lcv-leg"><i style="background:' + LINK[k] + '"></i>' + LINK_LABEL[k] + "</span>";
    }).join("") + '<span class="lcv-leg lcv-leg-st"><i style="background:#fef3c7;border:2px solid #f59e0b"></i>looking at</span>' +
      '<span class="lcv-leg lcv-leg-st"><i style="background:#dcfce7;border:2px solid #16a34a"></i>kept / answer</span>' +
      '<span class="lcv-leg lcv-leg-st"><i style="background:#fee2e2;border:2px solid #dc2626"></i>rejected</span>';
    el.querySelector(".lcv-legend").innerHTML = '<span class="lcv-leg-title">Packets:</span>' + leg;
    this.legendTypes = Object.keys(LINK).filter(function (k) { return used[k]; });
    el.querySelector(".lcv-notes").innerHTML = P.notes.length ? "<b>Notes</b><ul>" + P.notes.map(function (n) { return "<li>" + n.replace(/</g, "&lt;") + "</li>"; }).join("") + "</ul>" : "";
  };

  // ── video: Wide 1920×1080 or LinkedIn 1080×1350, 30 fps, driven by the same clock ──
  Player.prototype.record = function () {
    var self = this, el = this.el, msg = el.querySelector(".lcv-recmsg");
    if (!window.MediaRecorder || !HTMLCanvasElement.prototype.captureStream) { msg.textContent = "This browser cannot record video."; return; }
    if (this.recording) return;
    var frame = el.querySelector(".lcv-frame").value, li = frame === "li";
    var Wd = li ? 1080 : 1920, Hd = li ? 1350 : 1080;
    var cv = document.createElement("canvas"); cv.width = Wd; cv.height = Hd;
    var g = cv.getContext("2d"), stream = cv.captureStream(0), track = stream.getVideoTracks()[0];
    var mime = ["video/mp4;codecs=avc1", "video/mp4", "video/webm;codecs=vp9", "video/webm"].filter(function (m) { return MediaRecorder.isTypeSupported(m); })[0] || "";
    var rec = new MediaRecorder(stream, mime ? { mimeType: mime, videoBitsPerSecond: 8e6 } : undefined), chunks = [];
    rec.ondataavailable = function (e) { if (e.data && e.data.size) chunks.push(e.data); };
    this.recording = true; this.playing = false;
    var done = false;
    this.onEnd = function () { done = true; };
    this.runFrom(0);
    rec.start();
    var t0 = performance.now(), n = 0, endFrames = 30;
    msg.textContent = "Recording…";
    var meta = this.spec.meta || {};
    var drawFrame = function () {
      return new Promise(function (resolve) {
        var xml = new XMLSerializer().serializeToString(self.svg);
        var img = new Image();
        img.onload = function () {
          g.fillStyle = "#ffffff"; g.fillRect(0, 0, Wd, Hd);
          var top = li ? 170 : 120, bottom = li ? 300 : 230;
          g.fillStyle = "#002C3C"; g.fillRect(0, 0, Wd, top);
          g.fillStyle = "#ffffff"; g.font = "800 " + (li ? 52 : 50) + "px Inter, Arial, sans-serif"; g.textBaseline = "middle";
          g.fillText(fit(meta.title || "", li ? 34 : 60), 60, top / 2 - 12);
          g.font = "600 " + (li ? 28 : 28) + "px Inter, Arial, sans-serif"; g.fillStyle = "#9fd3e0";
          g.fillText("LeetCode Top Interview 150 · how it works", 60, top / 2 + 32);
          var areaH = Hd - top - bottom, sc = Math.min((Wd - 100) / self.VW, (areaH - 30) / self.H);
          g.drawImage(img, (Wd - self.VW * sc) / 2, top + 15 + (areaH - 30 - self.H * sc) / 2, self.VW * sc, self.H * sc);
          var s = self.P.scenes[Math.max(0, self.i)];
          g.fillStyle = "#f8fafc"; g.fillRect(0, Hd - bottom, Wd, bottom);
          g.fillStyle = "#64748b"; g.font = "700 28px Inter, Arial, sans-serif";
          g.fillText("Scene " + (Math.max(0, self.i) + 1) + " / " + self.P.scenes.length, 60, Hd - bottom + 40);
          g.fillStyle = "#0f172a"; g.font = "800 " + (li ? 46 : 48) + "px Inter, Arial, sans-serif";
          g.fillText(fit(s.caption, li ? 40 : 70), 60, Hd - bottom + 96);
          if (s.detail) { g.fillStyle = "#4f46e5"; g.font = "700 " + (li ? 32 : 34) + "px Inter, Arial, sans-serif"; g.fillText(fit(s.detail, li ? 58 : 95), 60, Hd - bottom + 150); }
          var lx = 60;
          g.font = "600 24px Inter, Arial, sans-serif";
          (self.legendTypes || []).forEach(function (k) { g.fillStyle = LINK[k]; g.beginPath(); g.arc(lx + 10, Hd - 40, 10, 0, 7); g.fill(); g.fillStyle = "#334155"; g.fillText(LINK_LABEL[k], lx + 28, Hd - 40); lx += 40 + g.measureText(LINK_LABEL[k]).width; });
          g.fillStyle = "#64748b"; g.textAlign = "right"; g.fillText("atera-analytics.co.uk", Wd - 60, Hd - 40); g.textAlign = "left";
          resolve();
        };
        img.onerror = function () { resolve(); };
        img.src = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(xml);
      });
    };
    var stepRec = function () {
      self.clock.tick(1000 / 30);
      drawFrame().then(function () {
        track.requestFrame && track.requestFrame();
        n++;
        if (done) endFrames--;
        if (done && endFrames <= 0) {
          rec.onstop = function () {
            var blob = new Blob(chunks, { type: rec.mimeType || "video/webm" }), ext = /mp4/.test(rec.mimeType) ? "mp4" : "webm";
            var a = document.createElement("a");
            a.href = URL.createObjectURL(blob);
            a.download = String(meta.title || "algorithm").replace(/[^A-Za-z0-9]+/g, "_") + (li ? "_LinkedIn" : "_wide") + "." + ext;
            a.textContent = "⬇ Download the video (" + (n / 30).toFixed(1) + " s, " + ext.toUpperCase() + ")";
            a.className = "lcv-dl";
            msg.textContent = ext === "webm" ? "WebM: convert to MP4 if LinkedIn refuses it. " : "";
            msg.appendChild(a);
            self.recording = false; self.onEnd = null; self.lastVideo = { seconds: n / 30, frames: n, type: ext, size: blob.size };
          };
          rec.stop();
          return;
        }
        var wait = Math.max(0, t0 + n * (1000 / 30) - performance.now());          // paced to wall time at 30 fps
        setTimeout(stepRec, wait);
      });
    };
    stepRec();
  };

  // ── public API ─────────────────────────────────────────────────────────
  LC.render = function (el, spec) {
    if (!el) return;
    if (el.__player) { el.__player.run++; el.__player.playing = false; }
    var pl = new Player(el, spec);
    el.__player = pl;
    pl.build();
    if (!pl.setup()) { pl.pending = true; return; }
    pl.fillLists();
    pl.i = 0; pl.idle = true; pl.fresh = true;
    pl.endState(0);                                             // never autoplay: the built picture, waiting for Play
    pl.ui();
  };
  function ensure(el) {
    var pl = el && el.__player;
    if (pl && pl.pending && (pl.canvas.clientWidth || el.clientWidth)) { pl.pending = false; pl.setup(); pl.fillLists(); pl.i = 0; pl.idle = true; pl.fresh = true; pl.endState(0); pl.ui(); }
    return pl && !pl.pending ? pl : null;
  }
  LC.goto = function (el, i) { var pl = ensure(el); if (pl) pl.goto(i); };          // static end state of scene i (used by the exporter)
  LC.player = function (el) { return ensure(el); };
  // tests: run the story with fixed ticks up to `ms` of clock time and return the SVG markup (determinism checks)
  LC.seek = function (el, ms, step) {
    var pl = ensure(el); if (!pl) return Promise.resolve("");
    pl.playing = false; pl.runFrom(0);
    step = step || 1000 / 30;
    var t0 = pl.clock.t;                                                 // seek is relative to the story's start
    return new Promise(function (resolve) {
      var go = function () {
        if (pl.clock.t - t0 >= ms) { resolve(new XMLSerializer().serializeToString(pl.svg)); return; }
        pl.clock.tick(step);
        setTimeout(go, 0);
      };
      go();
    });
  };

  // tests: play the whole story on the clock with fixed ticks (dt = clock ms per tick); resolves with the story length
  // (clock ms), the SVG at the end and the scene sequence seen
  LC.runToEnd = function (el, dt) {
    var pl = ensure(el); if (!pl) return Promise.resolve(null);
    pl.playing = false; pl.idle = false;
    var seen = [], done = false;
    pl.onEnd = function () { done = true; };
    pl.runFrom(0);
    dt = dt || 1000 / 30;
    return new Promise(function (resolve) {
      var n = 0;
      var go = async function () {
        while (!done && n < 40000) {
          pl.clock.tick(dt); n++;
          for (var j = 0; j < 8; j++) await Promise.resolve();      // let the story's promise chain register its next motion
          if (seen[seen.length - 1] !== pl.i) seen.push(pl.i);
          if (n % 200 === 0) await new Promise(function (r) { setTimeout(r, 0); });
        }
        pl.onEnd = null;
        resolve({ ms: pl.clock.t, svg: new XMLSerializer().serializeToString(pl.svg), seen: seen, done: done });
      };
      go();
    });
  };
  function scan(rootEl) {
    (rootEl || document).querySelectorAll("[data-lcspec]").forEach(function (el) {
      if (el.__player) { ensure(el); return; }
      try { LC.render(el, JSON.parse(el.getAttribute("data-lcspec"))); } catch (e) { /* ignore */ }
    });
    document.querySelectorAll(".lc-viz").forEach(function (el) { ensure(el); });
  }
  LC.scan = scan;
  function redrawAll() {
    document.querySelectorAll(".lc-viz").forEach(function (el) {
      var pl = el.__player;
      if (!pl || pl.pending || pl.playing || pl.recording) return;
      var W = pl.canvas.clientWidth;
      if (W && Math.abs(W - pl.W) > 2) { var i = pl.i; pl.setup(); pl.fillLists(); pl.goto(i); }
    });
  }
  document.addEventListener("DOMContentLoaded", function () { scan(); });
  if (window.jQuery) {
    jQuery(document).on("shown.bs.tab", function () { setTimeout(function () { scan(); redrawAll(); }, 30); });
    jQuery(document).on("shiny:value", function (e) { setTimeout(scan, 50); if (/ovtable$/.test(e.name || "")) setTimeout(LCOverview.filter, 60); });
    jQuery(document).on("click", ".sidebar-menu a", function () { setTimeout(function () { scan(); redrawAll(); }, 120); });
  }
  var rt = null;
  window.addEventListener("resize", function () { clearTimeout(rt); rt = setTimeout(redrawAll, 200); });
  function onShiny() { Shiny.addCustomMessageHandler("lc-viz", function (m) { LC.render(document.getElementById(m.id), m.spec); }); }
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
  root.LCViz = LC;
})(typeof window !== "undefined" ? window : this);
