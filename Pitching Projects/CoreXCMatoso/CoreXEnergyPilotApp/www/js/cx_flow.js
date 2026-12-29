/* cx_flow.js - CoreX Energy Pilot architecture diagrams (adapted from the AgentForge Academy flow engine).
   Changes for CoreX: click to play only (no autoplay, no ambient dots), CoreX lane colours, longer link labels,
   click the picture to play or pause, and an API (host.__flow) used by tests/validate.R and the browser checks.
   Input: a spec {title, caption, lanes[{id,label}], nodes[{id,label,sub,kind,lane,row}], edges[{from,to,label,style}],
   steps[{title, why, nodes[], edges["a>b"]}]} stored as JSON in data-spec of a .flow-host element.
   Layout is computed from the spec (lanes = columns, rows stacked), text is wrapped to the box, labels avoid each other,
   so nothing is placed by hand. Steps play with travelling tokens on active edges, a "what / why" caption under the
   picture, a clickable step list and a 0.25x-2x speed control. SVG and PNG export included. No libraries needed. */
(function () {
  'use strict';
  var NS = 'http://www.w3.org/2000/svg';
  var FONT = "Inter, 'Segoe UI', system-ui, -apple-system, sans-serif";
  var KIND = {
    actor:    { f: '#FFF7ED', s: '#EA580C', t: 'ACTOR' },
    gateway:  { f: '#ECFEFF', s: '#0891B2', t: 'GATEWAY' },
    process:  { f: '#EEF2FF', s: '#4F46E5', t: 'PROCESS' },
    model:    { f: '#F5F3FF', s: '#7C3AED', t: 'MODEL' },
    store:    { f: '#F0FDF4', s: '#16A34A', t: 'STORE' },
    service:  { f: '#F0F9FF', s: '#0284C7', t: 'SERVICE' },
    external: { f: '#F8FAFC', s: '#64748B', t: 'EXTERNAL' },
    guard:    { f: '#FFF1F2', s: '#E11D48', t: 'GUARDRAIL' },
    monitor:  { f: '#FFFBEB', s: '#D97706', t: 'MONITOR' },
    data:     { f: '#F0FDFA', s: '#0D9488', t: 'DATA' }
  };
  var ESTYLE = {
    data:     { c: '#475569', dash: null,  name: 'Data flow' },
    control:  { c: '#0284C7', dash: '4 4', name: 'Control / call' },
    feedback: { c: '#7C3AED', dash: '7 5', name: 'Feedback loop' },
    event:    { c: '#D97706', dash: '2 4', name: 'Event / async' }
  };
  var SPEEDS = [0.25, 0.5, 1, 2];

  function el(tag, attrs, parent, text) {
    var e = document.createElementNS(NS, tag);
    for (var k in attrs) if (attrs[k] !== null && attrs[k] !== undefined) e.setAttribute(k, attrs[k]);
    if (text !== undefined) e.textContent = text;
    if (parent) parent.appendChild(e);
    return e;
  }
  function h(tag, cls, parent, html) {
    var e = document.createElement(tag); if (cls) e.className = cls;
    if (html !== undefined) e.innerHTML = html; if (parent) parent.appendChild(e); return e;
  }
  function arr(x) { return x === null || x === undefined ? [] : (Array.isArray(x) ? x : [x]); }
  function wrap(text, maxChars, maxLines) {
    var words = String(text || '').split(/\s+/).filter(Boolean), lines = [], cur = '';
    words.forEach(function (w) {
      while (w.length > maxChars) { if (cur) { lines.push(cur); cur = ''; } lines.push(w.slice(0, maxChars - 1) + '-'); w = w.slice(maxChars - 1); }
      if ((cur + ' ' + w).trim().length <= maxChars) cur = (cur + ' ' + w).trim(); else { lines.push(cur); cur = w; }
    });
    if (cur) lines.push(cur);
    if (maxLines && lines.length > maxLines) { lines = lines.slice(0, maxLines); lines[maxLines - 1] = lines[maxLines - 1].replace(/.{0,2}$/, '') + '\u2026'; }
    return lines;
  }
  function bez(p, t) {
    var u = 1 - t;
    return { x: u*u*u*p[0] + 3*u*u*t*p[2] + 3*u*t*t*p[4] + t*t*t*p[6], y: u*u*u*p[1] + 3*u*u*t*p[3] + 3*u*t*t*p[5] + t*t*t*p[7] };
  }
  function hit(a, b, m) { m = m || 0; return !(a.x2 + m < b.x1 || b.x2 + m < a.x1 || a.y2 + m < b.y1 || b.y2 + m < a.y1); }

  function layout(spec) {
    var W = 1040, pad = 20, gap = 30;
    var lanes = arr(spec.lanes); if (!lanes.length) lanes = [{ id: '_', label: '' }];
    var laneIx = {}; lanes.forEach(function (l, i) { laneIx[l.id] = i; });
    var hasHead = lanes.some(function (l) { return l.label; });
    var nL = lanes.length, colW = (W - 2 * pad - (nL - 1) * gap) / nL;
    var boxW = Math.min(colW - 28, 300);
    var LF = nL >= 5 ? 13 : 14, SF = 12.5;
    var mcL = Math.max(8, Math.floor((boxW - 22) / (LF * 0.58))), mcS = Math.max(10, Math.floor((boxW - 22) / (SF * 0.52)));
    var nodes = arr(spec.nodes).map(function (n) { return Object.assign({}, n); });
    var used = {};
    nodes.forEach(function (n) {
      n.li = laneIx[n.lane] !== undefined ? laneIx[n.lane] : 0;
      if (n.row === undefined || n.row === null) { var r = 1; while (used[n.li + ':' + r]) r++; n.row = r; }
      used[n.li + ':' + n.row] = 1;
      n.ll = wrap(n.label, mcL, 3); n.sl = n.sub ? wrap(n.sub, mcS, 3) : [];
      n.h = 16 + 14 + n.ll.length * (LF + 4) + (n.sl.length ? 4 + n.sl.length * (SF + 3.5) : 0) + 10;
      n.w = boxW;
    });
    var rows = {}; nodes.forEach(function (n) { rows[n.row] = Math.max(rows[n.row] || 0, n.h); });
    var rk = Object.keys(rows).map(Number).sort(function (a, b) { return a - b; });
    var y = (hasHead ? 46 : 14) + 10, rowY = {};
    rk.forEach(function (r) { rowY[r] = y; y += rows[r] + 62; });
    var H = y - 62 + 24;
    nodes.forEach(function (n) {
      n.x = pad + n.li * (colW + gap) + (colW - boxW) / 2;
      n.y = rowY[n.row] + (rows[n.row] - n.h) / 2;
    });
    return { W: W, H: H, pad: pad, gap: gap, colW: colW, lanes: lanes, hasHead: hasHead, nodes: nodes, LF: LF, SF: SF };
  }

  // Orthogonal routing: out of the side facing the target, along the gap between lanes, into the target.
  function edgeGeom(a, b, k, L, gapUse) {
    var off = (k % 3) * 8 - (k > 0 ? 4 : 0), pts;
    var laneL = function (i) { return L.pad + i * (L.colW + L.gap); }, laneR = function (i) { return laneL(i) + L.colW; };
    if (a.li === b.li) {
      var adj = b.y > a.y && b.row - a.row === 1;
      if (adj) { var x = a.x + a.w / 2 + off; pts = [[x, a.y + a.h], [x, b.y]]; }
      else { var gx = Math.min(laneR(a.li) - 5, a.x + a.w + 10 + (k % 2) * 4); pts = [[a.x + a.w, a.y + a.h / 2 + off], [gx, a.y + a.h / 2 + off], [gx, b.y + b.h / 2 + off], [b.x + b.w, b.y + b.h / 2 + off]]; }
    } else {
      var right = b.li > a.li, sx = right ? a.x + a.w : a.x, ex = right ? b.x : b.x + b.w;
      var sy = a.y + a.h / 2 + off, ey = b.y + b.h / 2 + off;
      var g1i = right ? a.li : a.li - 1, g2i = right ? b.li - 1 : b.li;
      var gapX = function (i) { var key = 'g' + i, n = gapUse[key] = (gapUse[key] || 0) + 1; return laneR(i) + L.gap / 2 + ((n % 3) - 1) * 5; };
      var g1 = gapX(g1i);
      var lo = Math.min(a.li, b.li), hi = Math.max(a.li, b.li);
      var blocked = L.nodes.some(function (n) { return n.li > lo && n.li < hi && sy > n.y - 4 && sy < n.y + n.h + 4; });
      if (Math.abs(sy - ey) < 2 && !blocked) pts = [[sx, sy], [ex, ey]];
      else if (g1i === g2i) pts = [[sx, sy], [g1, sy], [g1, ey], [ex, ey]];
      else { var g2 = gapX(g2i), cy = b.y - 14 - (k % 2) * 5;
             L.nodes.forEach(function (n) { if (n.li > lo && n.li < hi && cy > n.y - 6 && cy < n.y + n.h + 6) cy = n.y - 14; });
             pts = [[sx, sy], [g1, sy], [g1, cy], [g2, cy], [g2, ey], [ex, ey]]; }
    }
    return pts;
  }
  function polyD(pts, r) {
    var d = 'M' + pts[0][0] + ' ' + pts[0][1];
    for (var i = 1; i < pts.length - 1; i++) {
      var p0 = pts[i - 1], p1 = pts[i], p2 = pts[i + 1];
      var l1 = Math.hypot(p1[0] - p0[0], p1[1] - p0[1]), l2 = Math.hypot(p2[0] - p1[0], p2[1] - p1[1]), rr = Math.min(r, l1 / 2, l2 / 2);
      var a = [p1[0] - (p1[0] - p0[0]) / (l1 || 1) * rr, p1[1] - (p1[1] - p0[1]) / (l1 || 1) * rr];
      var c = [p1[0] + (p2[0] - p1[0]) / (l2 || 1) * rr, p1[1] + (p2[1] - p1[1]) / (l2 || 1) * rr];
      d += 'L' + a[0] + ' ' + a[1] + 'Q' + p1[0] + ' ' + p1[1] + ' ' + c[0] + ' ' + c[1];
    }
    var e = pts[pts.length - 1]; return d + 'L' + e[0] + ' ' + e[1];
  }
  function polyAt(pts, t) {   // point at fraction t of the polyline's length, and the longest segment's middle
    var seg = [], tot = 0;
    for (var i = 1; i < pts.length; i++) { var l = Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]); seg.push(l); tot += l; }
    var d = t * tot;
    for (var j = 0; j < seg.length; j++) { if (d <= seg[j] || j === seg.length - 1) { var f = seg[j] ? d / seg[j] : 0; return { x: pts[j][0] + (pts[j + 1][0] - pts[j][0]) * f, y: pts[j][1] + (pts[j + 1][1] - pts[j][1]) * f }; } d -= seg[j]; }
    return { x: pts[0][0], y: pts[0][1] };
  }
  function labelAt(pts) {   // middle of the longest horizontal segment if there is one, else of the longest segment
    var best = null, bl = -1;
    for (var i = 1; i < pts.length; i++) { var dx = pts[i][0] - pts[i - 1][0], dy = pts[i][1] - pts[i - 1][1], l = Math.hypot(dx, dy) * (Math.abs(dy) < 1 ? 1.6 : 1);
      if (l > bl) { bl = l; best = { x: (pts[i][0] + pts[i - 1][0]) / 2, y: (pts[i][1] + pts[i - 1][1]) / 2 }; } }
    return best;
  }

  function build(host) {
    var spec;
    try { spec = JSON.parse(host.getAttribute('data-spec')); } catch (e) { host.innerHTML = '<div class="flow-err">This diagram could not be read.</div>'; return; }
    host.setAttribute('data-ready', '1'); host.innerHTML = '';
    var L = layout(spec), byId = {}; L.nodes.forEach(function (n) { byId[n.id] = n; });
    var steps = arr(spec.steps).map(function (s) { return { title: s.title || '', why: s.why || '', nodes: arr(s.nodes), edges: arr(s.edges) }; });

    var wrapEl = h('div', 'flow-wrap', host);
    var head = h('div', 'flow-head', wrapEl);
    h('div', 'flow-title', head).textContent = spec.title || '';
    var ctl = h('div', 'flow-ctl', head);
    var bPlay = null, bPrev = null, bNext = null, bReset = null, speedIn = null, speedLab = null;
    if (steps.length) {
      bPlay = h('button', 'flow-btn flow-play', ctl, '\u25B6 Play'); bPrev = h('button', 'flow-btn', ctl, '\u25C0'); bNext = h('button', 'flow-btn', ctl, '\u25B6\u2223');
      bReset = h('button', 'flow-btn', ctl, '\u21BA');
      bPrev.title = 'Previous step'; bNext.title = 'Next step'; bReset.title = 'Reset';
      var sp = h('label', 'flow-speed', ctl); sp.appendChild(document.createTextNode('Speed '));
      speedIn = h('input', '', sp); speedIn.type = 'range'; speedIn.min = 0; speedIn.max = 3; speedIn.step = 1; speedIn.value = 2;
      speedLab = h('span', 'flow-speed-l', sp, '1x');
    }
    var bSvg = h('button', 'flow-btn flow-ghost', ctl, '\u2913 SVG'), bPng = h('button', 'flow-btn flow-ghost', ctl, '\u2913 PNG');
    var canvas = h('div', 'flow-canvas', wrapEl);
    var svg = el('svg', { viewBox: '0 0 ' + L.W + ' ' + L.H, width: '100%', 'font-family': FONT, role: 'img', 'aria-label': spec.title || 'diagram', 'class': 'flow-svg' }, canvas);
    var defs = el('defs', {}, svg);
    Object.keys(ESTYLE).forEach(function (k) {
      var m = el('marker', { id: host.id + '-m-' + k, viewBox: '0 0 10 10', refX: 9, refY: 5, markerWidth: 7, markerHeight: 7, orient: 'auto-start-reverse' }, defs);
      el('path', { d: 'M0 0L10 5L0 10z', fill: ESTYLE[k].c }, m);
    });
    el('rect', { x: 0, y: 0, width: L.W, height: L.H, fill: '#FFFFFF' }, svg);
    if (L.hasHead) L.lanes.forEach(function (l, i) {
      var x = L.pad + i * (L.colW + L.gap);
      el('rect', { x: x, y: 8, width: L.colW, height: L.H - 16, rx: 12, fill: i % 2 ? '#F8FAFC' : '#F1F5F9', stroke: '#E2E8F0' }, svg);
      el('rect', { x: x, y: 8, width: L.colW, height: 32, rx: 12, fill: '#002C3C' }, svg);
      el('rect', { x: x, y: 28, width: L.colW, height: 12, fill: '#002C3C' }, svg);
      el('text', { x: x + L.colW / 2, y: 29, 'text-anchor': 'middle', 'font-size': 13, 'font-weight': 700, fill: '#FFFFFF', 'letter-spacing': '0.02em' }, svg, l.label || '');
    });

    // edges
    var gE = el('g', { 'class': 'flow-edges' }, svg), gL = el('g', { 'class': 'flow-elabels' }, svg), gN = el('g', { 'class': 'flow-nodes' }, svg), gT = el('g', { 'class': 'flow-tokens' }, svg);
    var pairCount = {}, gapUse = {}, edges = [], labelBoxes = [];
    L.nodes.forEach(function (n) { labelBoxes.push({ x1: n.x, y1: n.y, x2: n.x + n.w, y2: n.y + n.h }); });
    if (L.hasHead) L.lanes.forEach(function (l, i) { var x = L.pad + i * (L.colW + L.gap); labelBoxes.push({ x1: x, y1: 0, x2: x + L.colW, y2: 42 }); });
    arr(spec.edges).forEach(function (e) {
      var a = byId[e.from], b = byId[e.to]; if (!a || !b || a === b) return;
      var pk = [e.from, e.to].sort().join('|'); var k = pairCount[pk] || 0; pairCount[pk] = k + 1;
      var st = ESTYLE[e.style] || ESTYLE.data, p = edgeGeom(a, b, k, L, gapUse);
      var path = el('path', { d: polyD(p, 9),
        fill: 'none', stroke: st.c, 'stroke-width': 1.6, 'stroke-dasharray': st.dash, 'marker-end': 'url(#' + host.id + '-m-' + (e.style in ESTYLE ? e.style : 'data') + ')', opacity: 0.85 }, gE);
      var rec = { key: e.from + '>' + e.to, from: e.from, to: e.to, p: p, path: path, st: st, lab: null };
      if (e.label) {
        var tw = Math.min(232, e.label.length * 6.4 + 14), th = 18, m = labelAt(p), best = null;
        var hh = Math.max(a.h, b.h) / 2, vy = [hh + 14, hh + 32, hh + 50];   // the free band between rows
        var cands = [[0,0],[0,-16],[0,16],[-40,0],[40,0],[0,-30],[0,30],[-70,0],[70,0],[-40,-16],[40,-16],[-40,16],[40,16],[0,-44],[0,44],[-100,0],[100,0],[-70,-22],[70,22],[0,-58],[0,58]];
        vy.forEach(function (d) { [0, -40, 40, -80, 80].forEach(function (dx) { cands.push([dx, -d]); cands.push([dx, d]); }); });
        cands.some(function (o) {
          var bx = { x1: m.x - tw / 2 + o[0], y1: m.y - th / 2 + o[1], x2: m.x + tw / 2 + o[0], y2: m.y + th / 2 + o[1] };
          if (bx.x1 >= 2 && bx.x2 <= L.W - 2 && bx.y2 <= L.H - 2 && !labelBoxes.some(function (o) { return hit(bx, o, 2); })) { best = bx; return true; } return false; });
        if (!best) best = { x1: m.x - tw / 2, y1: m.y - th / 2, x2: m.x + tw / 2, y2: m.y + th / 2 };
        labelBoxes.push(best);
        var g = el('g', {}, gL);
        el('rect', { x: best.x1, y: best.y1, width: tw, height: th, rx: 9, fill: '#FFFFFF', stroke: st.c, 'stroke-width': 0.8, opacity: 0.95 }, g);
        el('text', { x: (best.x1 + best.x2) / 2, y: best.y1 + 12.6, 'text-anchor': 'middle', 'font-size': 11.5, fill: st.c, 'font-weight': 600 }, g,
          e.label.length > 34 ? e.label.slice(0, 33) + '\u2026' : e.label);
        rec.lab = g;
      }
      edges.push(rec);
    });

    // nodes
    var nodeEls = {};
    L.nodes.forEach(function (n) {
      var k = KIND[n.kind] || KIND.process, g = el('g', { 'class': 'flow-node', 'data-id': n.id, tabindex: 0 }, gN);
      el('rect', { x: n.x, y: n.y, width: n.w, height: n.h, rx: 11, fill: k.f, stroke: k.s, 'stroke-width': 1.6, 'stroke-dasharray': n.kind === 'external' ? '5 4' : null }, g);
      if (n.kind === 'store') el('path', { d: 'M' + (n.x + 10) + ' ' + (n.y + 7) + 'H' + (n.x + n.w - 10), stroke: k.s, 'stroke-width': 1, opacity: 0.6 }, g);
      el('text', { x: n.x + n.w / 2, y: n.y + 19, 'text-anchor': 'middle', 'font-size': 11, 'font-weight': 700, fill: k.s, 'letter-spacing': '0.08em' }, g, k.t);
      var yy = n.y + 22 + 14;
      n.ll.forEach(function (ln) { el('text', { x: n.x + n.w / 2, y: yy + L.LF - 4, 'text-anchor': 'middle', 'font-size': L.LF, 'font-weight': 700, fill: '#0F172A' }, g, ln); yy += L.LF + 4; });
      if (n.sl.length) { yy += 2; n.sl.forEach(function (ln) { el('text', { x: n.x + n.w / 2, y: yy + L.SF - 3, 'text-anchor': 'middle', 'font-size': L.SF, fill: '#475569' }, g, ln); yy += L.SF + 3.5; }); }
      var t = el('title', {}, g, n.label + (n.sub ? ' \u2014 ' + n.sub : ''));
      nodeEls[n.id] = g;
    });

    // caption, step list, legend
    var cap = h('div', 'flow-caption', wrapEl);
    var cnt = h('div', 'flow-count', cap), what = h('div', 'flow-what', cap), why = h('div', 'flow-why', cap);
    var list = steps.length ? h('ol', 'flow-steps', wrapEl) : null;
    var legend = h('div', 'flow-legend', wrapEl);
    var kinds = {}; L.nodes.forEach(function (n) { kinds[n.kind || 'process'] = 1; });
    Object.keys(kinds).forEach(function (k) { var c = KIND[k] || KIND.process; h('span', 'flow-lg', legend, '<i style="background:' + c.f + ';border-color:' + c.s + '"></i>' + k); });
    var styles = {}; edges.forEach(function (e) { styles[e.st.name] = e.st; });
    Object.keys(styles).forEach(function (k) { var s = styles[k]; h('span', 'flow-lg', legend, '<svg width="26" height="8"><line x1="0" y1="4" x2="26" y2="4" stroke="' + s.c + '" stroke-width="2"' + (s.dash ? ' stroke-dasharray="' + s.dash + '"' : '') + '/></svg>' + k); });
    if (spec.caption) h('div', 'flow-note', wrapEl).innerHTML = spec.caption;

    var S = { i: -1, playing: false, speed: 1, timer: null, tokens: [], active: [], user: false, auto: false };
    var AMB = false, LOOP = false;   // CoreX rule: animation is optional and starts only on a click if (AMB) host.classList.add('flow-live');
    function ambient() { if (!AMB) return; edges.forEach(function (e, k) { for (var j = 0; j < 2; j++) S.tokens.push({ e: e, amb: 1, off: ((k * 0.37) + j * 0.5) % 1, c: el('circle', { r: 3.4, fill: e.st.c, 'fill-opacity': 0.7 }, gT) }); }); }
    function idle() {
      ambient();
      cnt.textContent = steps.length ? steps.length + ' steps \u00B7 click the diagram or press Play; hover a box to see its links' : 'Hover a box to see what it connects to';
      what.textContent = spec.title || ''; why.textContent = steps.length ? 'Each step lights up the parts involved and explains why it happens.' : '';
    }
    function clearTokens() { S.tokens.forEach(function (t) { t.c.remove(); }); S.tokens = []; }
    function show(i) {
      S.i = i; clearTokens();
      L.nodes.forEach(function (n) { nodeEls[n.id].classList.remove('on', 'dim'); });
      edges.forEach(function (e) { e.path.classList.remove('on', 'dim'); if (e.lab) e.lab.classList.remove('dim'); e.path.setAttribute('stroke-width', 1.6); e.path.setAttribute('stroke-dasharray', e.st.dash || ''); });
      if (list) Array.prototype.forEach.call(list.children, function (li, k) { li.classList.toggle('on', k === i); li.classList.toggle('done', k < i); });
      if (i < 0) { idle(); return; }
      var s = steps[i], on = {}; s.nodes.forEach(function (id) { on[id] = 1; });
      var eon = {}; s.edges.forEach(function (k) { eon[k] = 1; });
      L.nodes.forEach(function (n) { nodeEls[n.id].classList.add(on[n.id] ? 'on' : 'dim'); });
      S.active = [];
      edges.forEach(function (e) {
        if (eon[e.key]) {
          e.path.classList.add('on'); e.path.setAttribute('stroke-width', 2.6); e.path.setAttribute('stroke-dasharray', '9 6'); S.active.push(e);
          for (var k = 0; k < 2; k++) S.tokens.push({ e: e, off: k * 0.5, c: el('circle', { r: 5.5, fill: e.st.c, stroke: '#fff', 'stroke-width': 1.5 }, gT) });
        } else { e.path.classList.add('dim'); if (e.lab) e.lab.classList.add('dim'); }
      });
      cnt.textContent = 'Step ' + (i + 1) + ' / ' + steps.length;
      what.textContent = s.title; why.textContent = s.why;
    }
    function holdMs(i) { var w = (steps[i].title + ' ' + steps[i].why).split(/\s+/).length; return (1800 + w * 140) / S.speed; }
    function stop() { S.playing = false; clearTimeout(S.timer); if (bPlay) bPlay.innerHTML = '\u25B6 Play'; }
    function tick() {
      if (!S.playing) return;
      if (S.i >= steps.length - 1) {
        stop(); bPlay.innerHTML = '\u21BB Replay';
        if (LOOP && !S.user) S.timer = setTimeout(function () { show(-1); S.timer = setTimeout(function () { if (!S.user && host.offsetParent !== null) play(); else S.auto = false; }, 3500); }, 2500);
        return;
      }
      show(S.i + 1); S.timer = setTimeout(tick, holdMs(S.i));
    }
    function play() {
      if (S.playing) { stop(); return; }
      if (S.i >= steps.length - 1) show(-1);
      S.playing = true; bPlay.innerHTML = '\u23F8 Pause'; tick();
    }
    if (steps.length) {
      steps.forEach(function (s, k) {
        var li = h('li', '', list, '<b></b><span></span>'); li.firstChild.textContent = s.title; li.lastChild.textContent = s.why;
        li.addEventListener('click', function () { S.user = true; stop(); show(k); });
      });
      bPlay.addEventListener('click', play);
      bNext.addEventListener('click', function () { S.user = true; stop(); show(Math.min(steps.length - 1, S.i + 1)); });
      bPrev.addEventListener('click', function () { S.user = true; stop(); show(Math.max(0, S.i - 1)); });
      bReset.addEventListener('click', function () { S.user = true; stop(); show(-1); });
      speedIn.addEventListener('input', function () { S.speed = SPEEDS[+speedIn.value]; speedLab.textContent = S.speed + 'x'; if (S.playing) { clearTimeout(S.timer); S.timer = setTimeout(tick, holdMs(Math.max(0, S.i))); } });
    }
    if (steps.length) { canvas.style.cursor = 'pointer'; canvas.title = 'Click to play or pause'; canvas.addEventListener('click', function () { S.user = true; play(); }); }
    // hover highlights a box and its links while not playing
    L.nodes.forEach(function (n) {
      var g = nodeEls[n.id];
      g.addEventListener('mouseenter', function () {
        if (S.playing || S.i >= 0) return;
        L.nodes.forEach(function (m) { nodeEls[m.id].classList.add('dim'); }); g.classList.remove('dim'); g.classList.add('on');
        edges.forEach(function (e) { var c = e.from === n.id || e.to === n.id; e.path.classList.toggle('dim', !c); if (e.lab) e.lab.classList.toggle('dim', !c);
          if (c) { nodeEls[e.from].classList.remove('dim'); nodeEls[e.to].classList.remove('dim'); } });
        what.textContent = n.label; why.textContent = n.sub || ''; cnt.textContent = (KIND[n.kind] || KIND.process).t.toLowerCase();
      });
      g.addEventListener('mouseleave', function () { if (S.playing || S.i >= 0) return; show(-1); });
    });
    // animation clock: tokens travel along active edges, dashes flow (only while the diagram is on screen)
    var t0 = performance.now();
    function frame(now) {
      if (!document.body.contains(host)) return;
      if (LOOP && !S.auto && !S.user && steps.length && host.offsetParent !== null) { S.auto = true; setTimeout(function () { if (!S.playing && S.i < 0 && !S.user) play(); }, 900); }
      if (host.offsetParent !== null && S.tokens.length) {
        var t = (now - t0) / 1000 * S.speed;
        S.tokens.forEach(function (k) { var q = polyAt(k.e.p, ((t / (k.amb ? 3.2 : 1.6)) + k.off) % 1); k.c.setAttribute('cx', q.x); k.c.setAttribute('cy', q.y); });
        S.active.forEach(function (e) { e.path.setAttribute('stroke-dashoffset', (-(t * 30)) % 60); });
      }
      requestAnimationFrame(frame);
    }
    requestAnimationFrame(frame);
    idle();

    // export
    function svgText() {
      var c = svg.cloneNode(true); c.setAttribute('xmlns', NS); c.setAttribute('width', L.W); c.setAttribute('height', L.H);
      c.querySelectorAll('.flow-tokens').forEach(function (g) { g.remove(); });
      c.querySelectorAll('.dim').forEach(function (g) { g.classList.remove('dim'); });
      return '<?xml version="1.0" encoding="UTF-8"?>\n' + new XMLSerializer().serializeToString(c);
    }
    function fname(ext) { return (spec.title || 'diagram').replace(/[^A-Za-z0-9 _-]+/g, '').trim().replace(/\s+/g, '_') + '.' + ext; }
    function dl(href, name) { var a = document.createElement('a'); a.href = href; a.download = name; document.body.appendChild(a); a.click(); a.remove(); }
    bSvg.addEventListener('click', function () { dl(URL.createObjectURL(new Blob([svgText()], { type: 'image/svg+xml' })), fname('svg')); });
    bPng.addEventListener('click', function () {
      var img = new Image(), url = URL.createObjectURL(new Blob([svgText()], { type: 'image/svg+xml' }));
      img.onload = function () { var cv = document.createElement('canvas'); cv.width = L.W * 2; cv.height = L.H * 2; var cx = cv.getContext('2d');
        cx.fillStyle = '#fff'; cx.fillRect(0, 0, cv.width, cv.height); cx.drawImage(img, 0, 0, cv.width, cv.height); dl(cv.toDataURL('image/png'), fname('png')); URL.revokeObjectURL(url); };
      img.src = url;
    });
    host.__flow = { show: show, play: play, stop: stop, steps: steps.length, layout: L, labels: labelBoxes.slice(L.nodes.length + (L.hasHead ? L.lanes.length : 0)), nodes: L.nodes };
  }

  function scan(root) { (root || document).querySelectorAll('.flow-host:not([data-ready])').forEach(function (h0) { try { build(h0); } catch (e) { h0.innerHTML = '<div class="flow-err">Diagram error: ' + String(e.message || e) + '</div>'; } }); }
  window.CXflow = { scan: scan, build: build };
  document.addEventListener('DOMContentLoaded', function () {
    scan();
    new MutationObserver(function (ms) { var need = false; ms.forEach(function (m) { if (m.addedNodes.length) need = true; }); if (need) scan(); })
      .observe(document.body, { childList: true, subtree: true });
  });
})();
