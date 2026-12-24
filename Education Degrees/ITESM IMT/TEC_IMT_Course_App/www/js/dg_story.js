/* www/js/dg_story.js - story player for animated diagrams (plain SVG + JS, no libraries, works offline).
 *
 * Rules it keeps (see the guide):
 *  - one clock drives everything (pause and speed act on it); no setTimeout / CSS animation for story motion
 *  - state lives in SVG attributes on a CLONE of the diagram; restart = re-clone
 *  - packets follow the link's own <path> at one constant speed (160 px/s at 1x); colour = link type
 *  - one move at a time, then a hold of 900 ms + 55 ms per caption word
 *  - deterministic: no random positions or timing; never autoplays; reduced motion shows end states
 */
(function () {
  'use strict';
  var NS = 'http://www.w3.org/2000/svg';
  var SPEEDS = [0.25, 0.5, 1, 2];
  var MOVE_ES = { build: 'construir', flow: 'flujo', spotlight: 'foco', overload: 'sobrecarga', scale: 'escalar', drill: 'detalle', swap: 'sustituir', result: 'resultado' };
  var PKT = 160;                                   // packet speed, px per second at 1x
  var lin = function (k) { return k; };
  var easeOutBack = function (k) { var c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(k - 1, 3) + c1 * Math.pow(k - 1, 2); };
  var easeInOutQuad = function (k) { return k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2; };
  var reduced = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  function el(tag, attrs, parent) { var e = document.createElementNS(NS, tag); for (var k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; }
  function words(s) { return (s || '').split(/\s+/).filter(Boolean).length; }

  function Player(root) {
    this.root = root;
    this.card = root.closest('.diagram-card');
    this.orig = this.card.querySelector('.dc-svg svg');
    this.plan = JSON.parse(root.querySelector('.dg-plan').textContent);
    this.ui = {
      wrap: root.querySelector('.dg-player'), stage: root.querySelector('.dg-stage'), n: root.querySelector('.dg-scene-n'),
      cap: root.querySelector('.dg-cap'), det: root.querySelector('.dg-detail'), play: root.querySelector('.dg-play'),
      restart: root.querySelector('.dg-restart'), speed: root.querySelector('.dg-speed-in'), speedVal: root.querySelector('.dg-speed-val'),
      legend: root.querySelector('.dg-legend'), scenes: root.querySelector('.dg-scenes'), notes: root.querySelector('.dg-notes')
    };
    this.clock = 0; this.tw = []; this.speed = 1; this.playing = false; this.token = 0; this.last = null; this.current = -1;
    var self = this;
    this.ui.play.addEventListener('click', function () { self.toggle(); });
    this.ui.restart.addEventListener('click', function () { self.start(0); });
    this.ui.speed.addEventListener('input', function () { self.setSpeed(+this.value); });
    this.buildChrome();
    requestAnimationFrame(function loop(t) { self.frame(t); requestAnimationFrame(loop); });
  }

  // ---- one clock ------------------------------------------------------------------------------------------------
  Player.prototype.tween = function (ms, fn, ease) { var self = this; return new Promise(function (res) { self.tw.push({ t0: self.clock, d: Math.max(1, ms), fn: fn, e: ease || lin, res: res }); }); };
  Player.prototype.wait = function (ms) { return this.tween(ms, null); };
  Player.prototype.tick = function (dt) {
    this.clock += dt;
    for (var i = this.tw.length - 1; i >= 0; i--) {
      var x = this.tw[i]; if (!x) continue; var k = Math.min(1, (this.clock - x.t0) / x.d);
      if (x.fn) x.fn(x.e(k)); if (k >= 1) { this.tw.splice(i, 1); x.res(); }
    }
  };
  Player.prototype.frame = function (t) {
    if (this.last === null) this.last = t; var dt = Math.min(100, t - this.last); this.last = t;
    if (this.playing) this.tick(dt * (this.turbo ? 1000 : this.speed));
  };
  Player.prototype.setSpeed = function (i) { this.speed = SPEEDS[i]; this.ui.speedVal.textContent = SPEEDS[i] + 'x'; };
  Player.prototype.toggle = function () {
    if (this.done) { this.start(0); return; }
    this.playing = !this.playing; this.ui.play.innerHTML = this.playing ? '<i class="fa fa-pause"></i>' : '<i class="fa fa-play"></i>';
  };

  // ---- chrome: legend, scene list, notes --------------------------------------------------------------------------
  Player.prototype.buildChrome = function () {
    var p = this.plan, self = this;
    this.ui.legend.innerHTML = (p.legend || []).map(function (t) {
      return '<span class="dg-lg"><i style="background:' + p.colors[t] + '"></i>' + p.legend_labels[t] + '</span>'; }).join('');
    this.ui.scenes.innerHTML = '';
    p.scenes.forEach(function (s, i) {
      var b = document.createElement('button'); b.type = 'button'; b.className = 'dg-chip';
      b.innerHTML = '<b>' + (i + 1) + '</b> ' + (MOVE_ES[s.move] || s.move); b.title = s.caption;
      b.addEventListener('click', function () { self.start(i, reduced); });
      self.ui.scenes.appendChild(b);
    });
    this.ui.notes.innerHTML = (p.notes || []).map(function (n) { return '<li>' + n.replace(/</g, '&lt;') + '</li>'; }).join('');
    this.ui.notes.style.display = (p.notes || []).length ? '' : 'none';
  };
  Player.prototype.caption = function (i) {
    var s = this.plan.scenes[i];
    this.ui.n.textContent = (i + 1) + ' / ' + this.plan.scenes.length;
    this.ui.cap.textContent = s.caption || '';
    var d = s.move === 'overload' ? '' : (s.detail || '');
    this.ui.det.textContent = d; this.ui.det.style.display = d ? '' : 'none';
    this.ui.det.className = 'dg-detail' + (s.move === 'result' ? ' dg-detail-result' : '');
    Array.prototype.forEach.call(this.ui.scenes.children, function (c, k) { c.classList.toggle('on', k === i); });
  };

  // ---- the stage: a clone of the diagram with attribute-only state -----------------------------------------------------------
  Player.prototype.setup = function (full) {
    this.ui.stage.innerHTML = '';
    var svg = this.orig.cloneNode(true); svg.removeAttribute('style'); svg.setAttribute('width', '100%');
    this.ui.stage.appendChild(svg); this.svg = svg;
    var vb = svg.getAttribute('viewBox').split(/\s+/).map(Number); this.vb0 = vb; this.vb = vb.slice();
    this.N = {}; this.L = {}; var self = this;
    Array.prototype.forEach.call(svg.querySelectorAll('[data-node]'), function (g) {
      var bb = g.getAttribute('data-bbox').split(',').map(Number);
      self.N[g.getAttribute('data-node')] = { outer: g, inner: g.querySelector('[data-inner]'), cx: +g.getAttribute('data-cx'), cy: +g.getAttribute('data-cy'),
        x: bb[0], y: bb[1], w: bb[2], h: bb[3], s: 1, sx: 1, dx: 0, dy: 0, op: 1, dim: 1 };
    });
    Array.prototype.forEach.call(svg.querySelectorAll('path[data-link]'), function (p) {
      var id = p.getAttribute('data-link');
      self.L[id] = { el: p, id: id, from: p.getAttribute('data-from'), to: p.getAttribute('data-to'), type: p.getAttribute('data-type'),
        visible: p.getAttribute('data-visible') === '1', len: p.getTotalLength(), marker: p.getAttribute('marker-end'), dash: p.getAttribute('stroke-dasharray'),
        label: svg.querySelector('[data-link-label="' + id.replace(/"/g, '\\"') + '"]'), dim: 1 };
    });
    this.fx = el('g', { 'data-fx': '1' }, svg);
    this.queue = []; this.over = null;
    var ids = Object.keys(this.N);
    if (!full) {
      ids.forEach(function (id) { var n = self.N[id]; n.op = 0; n.dy = -24; self.apply(n); });
      Object.keys(this.L).forEach(function (id) { var l = self.L[id]; if (!l.visible) return;
        l.el.setAttribute('stroke-dasharray', l.len); l.el.setAttribute('stroke-dashoffset', l.len); l.el.removeAttribute('marker-end');
        if (l.label) l.label.setAttribute('opacity', 0); });
    }
  };
  Player.prototype.apply = function (n) {
    n.inner.setAttribute('transform', 'translate(' + n.cx + ',' + n.cy + ') scale(' + (n.s * n.sx) + ',' + n.s + ') translate(' + (-n.cx) + ',' + (-n.cy) + ') translate(' + n.dx + ',' + n.dy + ')');
    n.inner.setAttribute('opacity', (n.op * n.dim).toFixed(3));
    if (n.copies && n.copiesReady) n.copies.forEach(function (c) { c.setAttribute('opacity', (0.95 * n.op * n.dim).toFixed(3)); });
  };
  Player.prototype.setView = function (v) { this.vb = v; this.svg.setAttribute('viewBox', v.map(function (x) { return x.toFixed(1); }).join(' ')); };
  Player.prototype.dimTo = function (nodeIds, level, linkIds, ms) {
    var self = this, from = {}, lfrom = {}, keep = {}, lkeep = {};
    (nodeIds || []).forEach(function (i) { keep[i] = 1; }); (linkIds || []).forEach(function (i) { lkeep[i] = 1; });
    Object.keys(this.N).forEach(function (i) { from[i] = self.N[i].dim; });
    Object.keys(this.L).forEach(function (i) { lfrom[i] = self.L[i].dim; });
    var all = !nodeIds;
    return this.tween(ms || 300, function (k) {
      Object.keys(self.N).forEach(function (i) { var t = all || keep[i] ? 1 : level; var n = self.N[i]; n.dim = from[i] + (t - from[i]) * k; self.apply(n); });
      Object.keys(self.L).forEach(function (i) { var t = all || lkeep[i] ? 1 : Math.max(0.12, level - 0.1); var l = self.L[i]; l.dim = lfrom[i] + (t - lfrom[i]) * k;
        l.el.setAttribute('opacity', l.dim.toFixed(3)); if (l.label) l.label.setAttribute('opacity', (l.labelOn === false ? 0 : l.dim).toFixed(3)); });
    }, lin);
  };
  Player.prototype.pulse = function (id) {
    var n = this.N[id], self = this; if (!n) return Promise.resolve();
    return this.tween(300, function (k) { n.s = 1 + 0.08 * Math.sin(Math.PI * k); self.apply(n); });
  };

  // ---- packets ------------------------------------------------------------------------------------------------------------
  Player.prototype.packet = function (hop, chip) {
    var l = this.L[hop.link], self = this; if (!l) return Promise.resolve();
    var col = this.plan.colors[l.type] || '#2C3E50';
    var dot = el('circle', { r: 6.5, fill: col, stroke: '#fff', 'stroke-width': 2.2 }, this.fx), tag = null;
    if (chip) { tag = el('g', {}, this.fx); var w = chip.length * 6.4 + 14;
      el('rect', { x: -w / 2, y: -30, width: w, height: 18, rx: 9, fill: col }, tag);
      var t = el('text', { x: 0, y: -17, 'font-size': 11, 'font-weight': 700, fill: '#fff', 'text-anchor': 'middle', 'font-family': 'Inter, Arial, sans-serif' }, tag); t.textContent = chip; }
    var pos = function (k) { var p = l.el.getPointAtLength(hop.rev ? l.len * (1 - k) : l.len * k);
      dot.setAttribute('cx', p.x.toFixed(1)); dot.setAttribute('cy', p.y.toFixed(1)); if (tag) tag.setAttribute('transform', 'translate(' + p.x.toFixed(1) + ',' + p.y.toFixed(1) + ')'); };
    pos(0);
    return this.tween(1000 * Math.max(l.len, 30) / PKT, pos, lin).then(function () { dot.remove(); if (tag) tag.remove(); });
  };
  // a stream of 3 packets 350 ms apart; the target pulses when the first arrives
  Player.prototype.stream = function (hop, chip) {
    var self = this, first = this.packet(hop, chip).then(function () { return self.pulse(hop.to); });
    return Promise.all([first, this.wait(350).then(function () { return self.packet(hop); }), this.wait(700).then(function () { return self.packet(hop); })]);
  };
  // fan-out: a block that receives sends along ALL its outgoing hops in the scene; a visited block does not emit again
  Player.prototype.traverse = function (hops, chip) {
    var self = this, visited = {}, out = {}, into = {};
    hops.forEach(function (h) { (out[h.from] = out[h.from] || []).push(h); into[h.to] = 1; });
    var starts = Object.keys(out).filter(function (f) { return !into[f]; }); if (!starts.length) starts = [hops[0].from];
    var chipUsed = false;
    function emit(node) {
      visited[node] = 1;
      return Promise.all((out[node] || []).map(function (h) {
        var c = (!chipUsed && chip) ? chip : null; if (c) chipUsed = true;
        return self.stream(h, c).then(function () { if (!visited[h.to]) return emit(h.to); });
      }));
    }
    return Promise.all(starts.map(emit));
  };
  Player.prototype.hopNodes = function (s) { var ids = {}; (s.ids || []).forEach(function (i) { ids[i] = 1; }); (s.hops || []).forEach(function (h) { ids[h.from] = 1; ids[h.to] = 1; }); return Object.keys(ids); };
  Player.prototype.hopLinks = function (s) { return (s.hops || []).map(function (h) { return h.link; }); };

  // ---- the move vocabulary ------------------------------------------------------------------------------------------------
  var MOVES = {};
  MOVES.build = function (s) {
    var self = this, order = (s.ids && s.ids.length ? s.ids : this.plan.build).filter(function (i) { return self.N[i]; });
    var shown = {}, jobs = [], k = 0;
    order.forEach(function (id) {
      jobs.push(self.wait(280 * k++).then(function () {
        var n = self.N[id]; shown[id] = 1;
        return self.tween(650, function (e) { n.dy = -24 * (1 - e); n.op = Math.min(1, e * 1.4); self.apply(n); }, easeOutBack);
      }));
    });
    return Promise.all(jobs).then(function () {
      // links draw themselves once both ends are visible, in build order
      var idx = {}; order.forEach(function (id, i) { idx[id] = i; });
      var links = Object.keys(self.L).map(function (i) { return self.L[i]; }).filter(function (l) { return l.visible; })
        .sort(function (a, b) { return Math.max(idx[a.from] || 0, idx[a.to] || 0) - Math.max(idx[b.from] || 0, idx[b.to] || 0); });
      return Promise.all(links.map(function (l, i) {
        return self.wait(90 * i).then(function () {
          return self.tween(Math.max(220, Math.min(700, l.len * 1.4)), function (e) { l.el.setAttribute('stroke-dashoffset', (l.len * (1 - e)).toFixed(1)); }, lin);
        }).then(function () { self.restoreLink(l); });
      }));
    });
  };
  Player.prototype.restoreLink = function (l) {
    l.el.removeAttribute('stroke-dashoffset');
    if (l.dash) l.el.setAttribute('stroke-dasharray', l.dash); else l.el.removeAttribute('stroke-dasharray');
    if (l.marker) l.el.setAttribute('marker-end', l.marker);
    if (l.label) { var lab = l.label; this.tween(250, function (k) { lab.setAttribute('opacity', k.toFixed(2)); }); }
  };
  MOVES.flow = function (s) {
    var self = this;
    return this.dimTo(this.hopNodes(s), 0.35, this.hopLinks(s), 300).then(function () { return self.traverse(s.hops, s.packet); });
  };
  MOVES.spotlight = function (s) {
    var ids = s.ids || [], keep = {}; ids.forEach(function (i) { keep[i] = 1; });
    var links = Object.keys(this.L).filter(function (i) { var l = this.L[i]; return keep[l.from] && keep[l.to]; }, this);
    var self = this;
    return this.dimTo(ids, 0.22, links, 300).then(function () { return Promise.all(ids.map(function (i) { return self.pulse(i); })); });
  };
  MOVES.overload = function (s) {
    var self = this, n = this.N[s.target]; if (!n) return Promise.resolve();
    var involved = this.hopNodes(s);
    return this.dimTo(involved, 0.35, this.hopLinks(s), 300).then(function () {
      var red = el('rect', { x: n.x - 6, y: n.y - 6, width: n.w + 12, height: n.h + 12, rx: 12, fill: 'none', stroke: '#C0392B', 'stroke-width': 3.5, opacity: 0 }, self.fx);
      var tag = el('g', { opacity: 0 }, self.fx), txt = s.detail || 'Sobrecargado', w = txt.length * 6.6 + 18;
      var tx = Math.min(Math.max(n.cx, w / 2 + 4), self.vb0[2] - w / 2 - 4), ty = Math.max(n.y - 14, 22);
      el('rect', { x: tx - w / 2, y: ty - 16, width: w, height: 22, rx: 11, fill: '#C0392B' }, tag);
      var t = el('text', { x: tx, y: ty, 'font-size': 12, 'font-weight': 800, fill: '#fff', 'text-anchor': 'middle', 'font-family': 'Inter, Arial, sans-serif' }, tag); t.textContent = txt;
      self.over = { id: s.target, red: red, tag: tag };
      var shake = self.tween(900, function (k) { red.setAttribute('opacity', Math.min(1, k * 3).toFixed(2)); tag.setAttribute('opacity', Math.min(1, k * 3).toFixed(2));
        n.dx = 6 * Math.sin(k * Math.PI * 6) * (1 - k * 0.3); self.apply(n); }).then(function () { n.dx = 0; self.apply(n); });
      // packets stream in and queue beside the block
      var last = (s.hops || []).filter(function (h) { return h.to === s.target; })[0];
      var qx = n.x + n.w + 12 > self.vb0[2] - 20 ? n.x - 22 : n.x + n.w + 10, qy = n.y + n.h - 4, jobs = [shake];
      if (last) for (var i = 0; i < 6; i++) (function (i) {
        jobs.push(self.wait(260 * i).then(function () { return self.packet(last); }).then(function () {
          var q = el('rect', { x: qx, y: qy - 12 * (i + 1), width: 12, height: 10, rx: 2, fill: self.plan.colors[self.L[last.link].type], stroke: '#fff', 'stroke-width': 1 }, self.fx);
          self.queue.push(q); return self.pulse(s.target);
        }));
      })(i);
      return Promise.all(jobs);
    });
  };
  MOVES.scale = function (s) {
    var self = this, n = this.N[s.target]; if (!n) return Promise.resolve();
    var copies = [], c = s.copies || 3;
    // stack the copies towards the side with more free space (no overlap with neighbouring blocks)
    var room = function (dir) { var best = 1e9; Object.keys(self.N).forEach(function (k) { var m = self.N[k]; if (m === n || m.y > n.y + n.h || m.y + m.h < n.y) return;
      var gap = dir > 0 ? m.x - (n.x + n.w) : n.x - (m.x + m.w); if (gap >= -1 && gap < best) best = gap; }); return best; };
    var dirX = room(1) >= room(-1) ? 1 : -1, dirY = n.y > 40 ? -1 : 1;
    var shape = n.inner.querySelector('rect,polygon,circle'), stroke = shape ? shape.getAttribute('stroke') : null;
    for (var i = 1; i <= c; i++) {
      var g = el('rect', { x: n.x, y: n.y, width: n.w, height: n.h, rx: 10, fill: '#ffffff', stroke: stroke && stroke !== 'none' ? stroke : '#1a3a6a', 'stroke-width': 2, opacity: 0 });
      n.outer.parentNode.insertBefore(g, n.outer); copies.push(g);
    }
    var badge = el('g', { opacity: 0 }, this.fx), bx = dirX > 0 ? Math.min(n.x + n.w + c * 8 - 4, this.vb0[2] - 18) : Math.max(n.x - c * 8 + 4, 18), by = n.y + (dirY < 0 ? -c * 8 - 4 : n.h + c * 8 + 4);
    el('circle', { cx: bx, cy: by, r: 15, fill: '#1D4ED8', stroke: '#fff', 'stroke-width': 2 }, badge);
    var bt = el('text', { x: bx, y: by + 4.5, 'font-size': 12, 'font-weight': 800, fill: '#fff', 'text-anchor': 'middle', 'font-family': 'Inter, Arial, sans-serif' }, badge); bt.textContent = '\u00d7' + c;
    var over = this.over;
    var slide = this.tween(900, function (k) {
      copies.forEach(function (g, j) { var off = 8 * (c - j) * k; g.setAttribute('transform', 'translate(' + (dirX * off).toFixed(1) + ',' + (dirY * off).toFixed(1) + ')'); g.setAttribute('opacity', (0.95 * Math.min(1, k * 1.5)).toFixed(2)); });
      badge.setAttribute('opacity', k.toFixed(2));
      if (over && over.id === s.target) { over.red.setAttribute('opacity', (1 - k).toFixed(2)); over.tag.setAttribute('opacity', (1 - k).toFixed(2)); }
    }, easeOutBack);
    var q = this.queue.slice(); this.queue = [];
    var drain = q.map(function (r, j) {
      var x0 = +r.getAttribute('x'), y0 = +r.getAttribute('y');
      return self.wait(500 + 120 * j).then(function () { return self.tween(350, function (k) {
        r.setAttribute('x', (x0 + (n.cx - x0) * k).toFixed(1)); r.setAttribute('y', (y0 + (n.cy - y0) * k).toFixed(1)); r.setAttribute('opacity', (1 - k).toFixed(2)); }); })
        .then(function () { r.remove(); });
    });
    n.copies = copies; return Promise.all([slide].concat(drain)).then(function () { self.over = null; n.copiesReady = true; return self.pulse(s.target); });
  };
  MOVES.drill = function (s) {
    var self = this, n = this.N[s.target]; if (!n) return Promise.resolve();
    var parts = Array.isArray(s.parts) ? s.parts : Object.values(s.parts || {}), pw = Math.max(n.w, 280), ch = 26, gap = 16, ph = parts.length * (ch + gap) + 18;
    var below = n.y + n.h + 14 + ph < this.vb0[3] - 4 || n.y - 14 - ph < 0;
    var px = Math.min(Math.max(n.cx - pw / 2, 4), this.vb0[2] - pw - 4), py = below ? n.y + n.h + 14 : n.y - 14 - ph;
    // camera: zoom to the block and its panel, keeping the frame's aspect ratio
    var x0 = Math.min(n.x, px) - 30, y0 = Math.min(n.y, py) - 30, x1 = Math.max(n.x + n.w, px + pw) + 30, y1 = Math.max(n.y + n.h, py + ph) + 30;
    var ar = this.vb0[2] / this.vb0[3], w = x1 - x0, h = y1 - y0; if (w / h < ar) { var nw = h * ar; x0 -= (nw - w) / 2; w = nw; } else { var nh = w / ar; y0 -= (nh - h) / 2; h = nh; }
    var to = [x0, y0, w, h], fromV = this.vb0.slice();
    var panel = el('g', { opacity: 1 }, this.fx), inner = el('g', {}, panel);
    el('rect', { x: px, y: py, width: pw, height: ph, rx: 12, fill: '#fffaf0', stroke: '#E8A020', 'stroke-width': 2 }, inner);
    el('path', { d: 'M' + n.cx + ',' + (below ? n.y + n.h : n.y) + ' L' + n.cx + ',' + (below ? py : py + ph), stroke: '#E8A020', 'stroke-width': 2, 'stroke-dasharray': '4 3' }, inner);
    inner.setAttribute('transform', 'translate(0,' + (below ? py : py + ph) + ') scale(1,0) translate(0,' + (-(below ? py : py + ph)) + ')');
    var self2 = this;
    return this.dimTo([s.target], 0.22, [], 300)
      .then(function () { return self.tween(900, function (k) { self.setView(fromV.map(function (v, i) { return v + (to[i] - v) * k; })); }, easeInOutQuad); })
      .then(function () { return self.tween(400, function (k) { var yy = below ? py : py + ph; inner.setAttribute('transform', 'translate(0,' + yy + ') scale(1,' + k.toFixed(3) + ') translate(0,' + (-yy) + ')'); }, easeOutBack); })
      .then(function () {
        var chain = Promise.resolve();
        parts.forEach(function (p, i) {
          chain = chain.then(function () {
            var cy = py + 12 + i * (ch + gap), g = el('g', { opacity: 0 }, panel), cw = Math.min(pw - 24, p.length * 6.9 + 26);
            el('rect', { x: px + (pw - cw) / 2, y: cy, width: cw, height: ch, rx: 13, fill: '#1a3a6a' }, g);
            var t = el('text', { x: px + pw / 2, y: cy + 17, 'font-size': 12, 'font-weight': 700, fill: '#fff', 'text-anchor': 'middle', 'font-family': 'Inter, Arial, sans-serif' }, g); t.textContent = p;
            if (i < parts.length - 1) el('path', { d: 'M' + (px + pw / 2) + ',' + (cy + ch + 1) + ' L' + (px + pw / 2) + ',' + (cy + ch + gap - 3), stroke: '#E8A020', 'stroke-width': 2, 'marker-end': 'url(#dgA-creates)' }, g);
            return self2.tween(350, function (k) { g.setAttribute('opacity', k.toFixed(2)); g.setAttribute('transform', 'translate(' + (-14 * (1 - k)).toFixed(1) + ',0)'); }, easeOutBack);
          });
        });
        return chain;
      })
      .then(function () { return self.wait(1400); })
      .then(function () { return self.tween(800, function (k) { self.setView(to.map(function (v, i) { return v + (fromV[i] - v) * k; })); panel.setAttribute('opacity', (1 - k).toFixed(2)); }, easeInOutQuad); })
      .then(function () { panel.remove(); });
  };
  MOVES.swap = function (s) {
    var self = this, n = this.N[s.target]; if (!n) return Promise.resolve();
    return this.dimTo([s.target], 0.35, [], 250).then(function () {
      return self.tween(300, function (k) { n.sx = 1 - k; self.apply(n); }, lin);
    }).then(function () {
      var g = el('g', {}, self.fx), txt = '\u2192 ' + (s.tech || ''), w = Math.min(Math.max(txt.length * 6.8 + 20, 120), self.vb0[2] - 8);
      var x = Math.min(Math.max(n.cx - w / 2, 4), self.vb0[2] - w - 4), y = Math.min(n.y + n.h + 8, self.vb0[3] - 30);
      el('rect', { x: x, y: y, width: w, height: 24, rx: 12, fill: '#fff', stroke: '#1D4ED8', 'stroke-width': 2 }, g);
      var t = el('text', { x: x + w / 2, y: y + 16, 'font-size': 12, 'font-weight': 800, fill: '#1D4ED8', 'text-anchor': 'middle', 'font-family': 'Inter, Arial, sans-serif' }, g); t.textContent = txt;
      el('rect', { x: x + w - 30, y: y - 10, width: 34, height: 16, rx: 8, fill: '#1D4ED8' }, g);
      var nt = el('text', { x: x + w - 13, y: y + 2, 'font-size': 10, 'font-weight': 800, fill: '#fff', 'text-anchor': 'middle', 'font-family': 'Inter, Arial, sans-serif' }, g); nt.textContent = 'nuevo';
      return self.tween(300, function (k) { n.sx = k; self.apply(n); }, easeOutBack);
    });
  };
  MOVES.result = function (s) {
    var self = this, idx = {}; this.plan.build.forEach(function (id, i) { idx[id] = i; });
    var cur = this.vb.slice();
    var back = this.tween(500, function (k) { self.setView(cur.map(function (v, i) { return v + (self.vb0[i] - v) * k; })); }, easeInOutQuad);
    var links = Object.keys(this.L).map(function (i) { return self.L[i]; })
      .sort(function (a, b) { return (idx[a.from] || 0) - (idx[b.from] || 0) || (idx[a.to] || 0) - (idx[b.to] || 0); });
    return Promise.all([back, this.dimTo(null, 1, null, 400)]).then(function () {
      return Promise.all(links.map(function (l, i) { return self.wait(120 * i).then(function () { return self.packet({ from: l.from, to: l.to, link: l.id, rev: false }).then(function () { return self.pulse(l.to); }); }); }));
    });
  };

  // ---- the scene loop ------------------------------------------------------------------------------------------------------------
  Player.prototype.start = function (from, onlyOne) {
    var self = this, my = ++this.token;
    this.tw = []; this.clock = 0; this.done = false; this.turbo = !!onlyOne && reduced;
    this.setup(from > 0);
    this.playing = true; this.ui.play.innerHTML = '<i class="fa fa-pause"></i>';
    var scenes = this.plan.scenes;
    (async function () {
      for (var i = from; i < scenes.length; i++) {
        if (my !== self.token) return;
        self.caption(i); self.current = i;
        var s = scenes[i];
        if (i > from || from === 0 || s.move === 'build') await self.dimTo(null, 1, null, 200);
        if (my !== self.token) return;
        await (MOVES[s.move] || MOVES.spotlight).call(self, s);
        if (my !== self.token) return;
        await self.wait(900 + 55 * words(s.caption) + (s.move === 'result' ? 55 * words(s.detail) : 0));
        if (onlyOne && reduced) break;
      }
      if (my !== self.token) return;
      self.playing = false; self.done = true; self.ui.play.innerHTML = '<i class="fa fa-redo"></i>';
    })();
  };

  // ---- wiring: "Animate this diagram" opens the player; nothing plays until asked ------------------------------------------------
  document.addEventListener('click', function (e) {
    var b = e.target.closest && e.target.closest('.dg-anim-btn'); if (!b) return;
    var root = b.closest('.dg-story'), wrap = root.querySelector('.dg-player');
    var open = wrap.style.display === 'none';
    wrap.style.display = open ? '' : 'none';
    b.classList.toggle('open', open);
    root.closest('.diagram-card').querySelector('.dc-svg').style.display = open ? 'none' : '';
    if (!root._player) root._player = new Player(root);
    var p = root._player;
    if (open) { if (reduced) { p.setup(true); p.caption(p.plan.scenes.length - 1); p.ui.play.innerHTML = '<i class="fa fa-play"></i>'; } else p.start(0); }
    else { p.token++; p.playing = false; }
  });
  window.dgStory = { Player: Player, SPEEDS: SPEEDS };
})();
