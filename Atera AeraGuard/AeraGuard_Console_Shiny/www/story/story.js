/* AeraGuard Console: animated story diagrams (www/story/story.js)
 * Follows docs/GUIDE_animated_story_diagrams.md:
 *  - plays on a CLONE of the still SVG (the still diagram is untouched; Restart = re-clone)
 *  - ONE clock drives everything (pause, speed 0.25x-2x, video recording); no setTimeout / CSS animation for motion
 *  - state in SVG attributes (inner <g> transforms, opacity), so a serialised frame looks like the screen
 *  - packets follow the drawn link path at one constant speed (160 px/s at 1x) in the link's colour
 *  - one thing moves at a time; hold = 900 ms + 55 ms per caption word; deterministic (no random)
 * Plain SVG + JS, no libraries, works offline.
 */
(function () {
  'use strict';
  var SVGNS = 'http://www.w3.org/2000/svg';
  var PX_PER_S = 160;
  var SPEEDS = [0.25, 0.5, 1, 2];
  var TWO_WAY = { data: 1, sync: 1, uses: 1 };
  var FRAMES = { wide: { w: 1920, h: 1080, label: 'Wide 16:9' }, li: { w: 1080, h: 1350, label: 'LinkedIn 4:5' } };
  function lin(k) { return k; }
  function easeOutBack(k) { var c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(k - 1, 3) + c1 * Math.pow(k - 1, 2); }
  function easeInOutQuad(k) { return k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2; }
  function el(tag, attrs, parent) { var e = document.createElementNS(SVGNS, tag); for (var k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; }
  function h(tag, attrs, text) { var e = document.createElement(tag); for (var k in (attrs || {})) e.setAttribute(k, attrs[k]); if (text != null) e.textContent = text; return e; }

  function Player(root) {
    var self = this;
    this.root = root;
    this.plan = JSON.parse(root.querySelector('.ag-story-plan').textContent);
    this.still = root.querySelector('.ag-story-still svg');
    this.clock = 0; this.tw = []; this.speedIdx = 2; this.playing = false; this.token = 0; this.scene = -1; this.done = false;
    this.reduced = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    this.frame = 'wide'; this.recording = false;
    this.buildUI();
    this.reset(0, false);
    var last = null;
    function loop(t) {
      if (last == null) last = t;
      var dt = Math.min(100, t - last); last = t;
      if (self.playing && !self.recording) self.tick(dt * SPEEDS[self.speedIdx]);
      self.raf = requestAnimationFrame(loop);
    }
    this.raf = requestAnimationFrame(loop);
  }

  // ------------------------------------------------------------------------------------------- the clock
  Player.prototype.tween = function (ms, fn, ease) {
    var self = this, tok = this.token;
    return new Promise(function (res) { self.tw.push({ t0: self.clock, d: Math.max(1, ms), fn: fn, e: ease || lin, res: res, tok: tok }); });
  };
  Player.prototype.wait = function (ms) { return this.tween(ms, null); };
  Player.prototype.tick = function (dt) {
    this.clock += dt;
    for (var i = this.tw.length - 1; i >= 0; i--) {
      var x = this.tw[i];
      if (x.tok !== this.token) { this.tw.splice(i, 1); continue; }
      var k = Math.min(1, (this.clock - x.t0) / x.d);
      if (x.fn) x.fn(x.e(k));
      if (k >= 1) { this.tw.splice(i, 1); x.res(); }
    }
  };
  // steps the clock in small frames and lets promises settle between them (tests, reduced motion, recording)
  Player.prototype.advance = async function (ms, step) {
    step = step || 1000 / 30;
    for (var t = 0; t < ms; t += step) { this.tick(Math.min(step, ms - t)); await Promise.resolve(); await Promise.resolve(); }
  };

  // ------------------------------------------------------------------------------------------- UI
  Player.prototype.buildUI = function () {
    var self = this, r = this.root;
    var panel = h('div', { 'class': 'ag-story-player', hidden: '' });
    var bar = h('div', { 'class': 'ag-story-caption' });
    this.cnum = h('span', { 'class': 'ag-story-num' }, '');
    this.ctext = h('span', { 'class': 'ag-story-text' }, 'Press Play');
    this.cdetail = h('div', { 'class': 'ag-story-detail' }, '');
    bar.appendChild(this.cnum); bar.appendChild(this.ctext); bar.appendChild(this.cdetail);
    var ctl = h('div', { 'class': 'ag-story-controls' });
    this.bPlay = h('button', { type: 'button', 'class': 'btn btn-primary btn-sm' }, 'Play');
    this.bRestart = h('button', { type: 'button', 'class': 'btn btn-default btn-sm' }, 'Restart');
    var sp = h('label', { 'class': 'ag-story-speed' });
    this.speedOut = h('b', null, '1x');
    this.range = h('input', { type: 'range', min: '0', max: '3', step: '1', value: '2', 'aria-label': 'Speed' });
    var ticks = h('span', { 'class': 'ag-story-ticks' }, '0.25x  0.5x  1x  2x');
    sp.appendChild(document.createTextNode('Speed ')); sp.appendChild(this.range); sp.appendChild(this.speedOut); sp.appendChild(ticks);
    this.selFrame = h('select', { 'class': 'form-control input-sm ag-story-frame', 'aria-label': 'Video frame' });
    for (var f in FRAMES) { var o = h('option', { value: f }, FRAMES[f].label); this.selFrame.appendChild(o); }
    this.bRec = h('button', { type: 'button', 'class': 'btn btn-default btn-sm' }, 'Record video');
    this.bClose = h('button', { type: 'button', 'class': 'btn btn-link btn-sm' }, 'Close');
    [this.bPlay, this.bRestart, sp, this.selFrame, this.bRec, this.bClose].forEach(function (x) { ctl.appendChild(x); });
    this.stage = h('div', { 'class': 'ag-story-stage' });
    this.list = h('ol', { 'class': 'ag-story-scenes' });
    this.plan.scenes.forEach(function (s, i) {
      var li = h('li', { 'data-i': i }); var a = h('button', { type: 'button', 'class': 'btn btn-link btn-xs' }, s.caption);
      a.addEventListener('click', function () { self.jump(i); }); li.appendChild(a); self.list.appendChild(li);
    });
    var legend = h('div', { 'class': 'ag-story-legend' }); legend.innerHTML = r.querySelector('.ag-story-legend-still').innerHTML;
    var notes = h('div', { 'class': 'ag-story-notes' });
    if (this.plan.notes.length) { notes.appendChild(h('b', null, 'What the app changed in this story: ')); var ul = h('ul'); this.plan.notes.forEach(function (n) { ul.appendChild(h('li', null, n)); }); notes.appendChild(ul); }
    else notes.appendChild(h('span', null, 'The story passed every check: nothing was changed.'));
    this.recOut = h('div', { 'class': 'ag-story-rec' });
    panel.appendChild(bar); panel.appendChild(ctl); panel.appendChild(this.stage); panel.appendChild(legend); panel.appendChild(this.list); panel.appendChild(notes); panel.appendChild(this.recOut);
    r.appendChild(panel); this.panel = panel;
    var btn = r.querySelector('.ag-story-animate');
    btn.addEventListener('click', function () {
      panel.hidden = false; r.querySelector('.ag-story-still').hidden = true; btn.hidden = true;
      self.reset(0, false);   // measure the paths now that the stage is on screen
      r.querySelector('.ag-story-legend-still').hidden = true;
    });
    this.bClose.addEventListener('click', function () {
      self.pause(); panel.hidden = true; r.querySelector('.ag-story-still').hidden = false; btn.hidden = false; r.querySelector('.ag-story-legend-still').hidden = false;
    });
    this.bPlay.addEventListener('click', function () { self.playing ? self.pause() : self.play(); });
    this.bRestart.addEventListener('click', function () { self.reset(0, false); self.play(); });
    this.range.addEventListener('input', function () { self.setSpeed(+self.range.value); });
    this.selFrame.addEventListener('change', function () { self.frame = self.selFrame.value; });
    this.bRec.addEventListener('click', function () { self.record(); });
  };
  Player.prototype.setSpeed = function (i) { this.speedIdx = Math.max(0, Math.min(3, i)); this.range.value = String(this.speedIdx); this.speedOut.textContent = SPEEDS[this.speedIdx] + 'x'; };
  Player.prototype.play = function () {
    if (this.reduced) { this.jump(Math.max(0, this.scene)); return; }   // reduced motion: never animate, show end states
    if (this.done) this.reset(0, false);
    if (!this.running) this.run(this.startAt || 0);
    this.playing = true; this.bPlay.textContent = 'Pause';
  };
  Player.prototype.pause = function () { this.playing = false; this.bPlay.textContent = 'Play'; };

  // ------------------------------------------------------------------------------------------- the stage
  Player.prototype.reset = function (from, fullView) {
    this.token++; this.tw = []; this.clock = 0; this.running = false; this.done = false; this.startAt = from; this.scene = from - 1;
    this.stage.innerHTML = '';
    var svg = this.still.cloneNode(true); svg.removeAttribute('width'); this.svg = svg;
    var vb = svg.getAttribute('viewBox').split(/\s+/).map(Number); this.vb0 = vb; this.vb = vb.slice();
    this.stage.appendChild(svg);
    this.fx = el('g', { 'class': 'ag-fx' }, svg);
    var self = this; this.nodes = {}; this.links = [];
    svg.querySelectorAll('[data-node]').forEach(function (g) {
      var m = /translate\(([-\d.]+),([-\d.]+)\)/.exec(g.getAttribute('transform'));
      var rect = g.querySelector('rect');
      var inner = g.querySelector('.ag-in');
      self.nodes[g.getAttribute('data-node')] = { outer: g, inner: inner, rect: rect, x: +m[1], y: +m[2], w: +rect.getAttribute('width'), h: +rect.getAttribute('height'),
        stroke: rect.getAttribute('stroke'), tech: inner.querySelector('.ag-tech'), s: 1, sx: 1, dx: 0, dy: 0 };
    });
    svg.querySelectorAll('[data-link]').forEach(function (g) {
      var p = g.querySelector('path');
      self.links[+g.getAttribute('data-link')] = { g: g, path: p, len: p.getTotalLength(), from: g.getAttribute('data-from'), to: g.getAttribute('data-to'),
        type: g.getAttribute('data-type'), colour: p.getAttribute('stroke'), lab: g.querySelector('.ag-lab'), marker: p.getAttribute('marker-end'), dash: p.getAttribute('stroke-dasharray') };
    });
    this.over = null;
    if (!fullView) {   // before the first build: nothing on stage
      for (var id in this.nodes) { this.nodes[id].outer.setAttribute('opacity', '0'); }
      this.links.forEach(function (L) { self.hideLink(L); });
    }
    this.markList(from - 1);
    this.ctext.textContent = fullView ? 'Press Play to continue from scene ' + (from + 1) : 'Press Play';
    this.cnum.textContent = ''; this.cdetail.textContent = '';
  };
  Player.prototype.hideLink = function (L) {
    L.path.setAttribute('stroke-dasharray', L.len + ' ' + L.len); L.path.setAttribute('stroke-dashoffset', String(L.len));
    L.path.removeAttribute('marker-end'); if (L.lab) L.lab.setAttribute('opacity', '0'); L.shown = false;
  };
  Player.prototype.showLink = function (L) {
    if (L.dash) L.path.setAttribute('stroke-dasharray', L.dash); else L.path.removeAttribute('stroke-dasharray');
    L.path.removeAttribute('stroke-dashoffset'); if (L.marker) L.path.setAttribute('marker-end', L.marker); if (L.lab) L.lab.setAttribute('opacity', '1'); L.shown = true;
  };
  Player.prototype.setNode = function (n) {
    var cx = n.w / 2, cy = n.h / 2;
    n.inner.setAttribute('transform', 'translate(' + cx + ',' + cy + ') scale(' + (n.s * n.sx) + ',' + n.s + ') translate(' + (-cx) + ',' + (-cy) + ') translate(' + n.dx + ',' + n.dy + ')');
  };
  Player.prototype.centre = function (id) { var n = this.nodes[id]; return { x: n.x + n.w / 2, y: n.y + n.h / 2 }; };
  Player.prototype.setView = function (vb) { this.vb = vb; this.svg.setAttribute('viewBox', vb.map(function (v) { return v.toFixed(1); }).join(' ')); };
  Player.prototype.camera = function (to, ms) {
    var self = this, from = this.vb.slice();
    return this.tween(ms, function (k) { self.setView(from.map(function (v, i) { return v + (to[i] - v) * k; })); }, easeInOutQuad);
  };
  // dim everything except the given blocks (and the links between them)
  Player.prototype.dim = function (keep, level, ms) {
    var self = this, set = {}; (keep || []).forEach(function (id) { set[id] = 1; });
    var all = keep == null;
    var targets = [];
    for (var id in this.nodes) targets.push({ e: this.nodes[id].outer, to: all || set[id] ? 1 : level });
    this.links.forEach(function (L) { if (L.shown) targets.push({ e: L.g, to: all || (set[L.from] && set[L.to]) ? 1 : level }); });
    targets.forEach(function (t) { t.from = +(t.e.getAttribute('opacity') || 1); });
    return this.tween(ms || 300, function (k) { targets.forEach(function (t) { t.e.setAttribute('opacity', (t.from + (t.to - t.from) * k).toFixed(3)); }); });
  };
  Player.prototype.pulse = function (id) {
    var n = this.nodes[id], self = this;
    return this.tween(300, function (k) { n.s = 1 + 0.08 * Math.sin(Math.PI * k); self.setNode(n); });
  };
  Player.prototype.packet = function (link, rev, chip) {
    var L = this.links[link], self = this, col = L.colour;
    var c = el('circle', { r: '6.5', fill: col, stroke: '#fff', 'stroke-width': '2' }, this.fx);
    var tag = null;
    if (chip) {
      tag = el('g', {}, this.fx);
      var w = Math.max(40, chip.length * 6.6 + 14);
      el('rect', { x: String(-w / 2), y: '-30', width: String(w), height: '19', rx: '9', fill: col }, tag);
      var t = el('text', { x: '0', y: '-16.5', 'font-size': '11', 'text-anchor': 'middle', fill: '#fff', 'font-family': 'system-ui, sans-serif', 'font-weight': '600' }, tag); t.textContent = chip;
    }
    var dur = L.len / PX_PER_S * 1000;
    return this.tween(dur, function (k) {
      var p = L.path.getPointAtLength(rev ? L.len * (1 - k) : L.len * k);
      c.setAttribute('cx', p.x.toFixed(1)); c.setAttribute('cy', p.y.toFixed(1));
      if (tag) tag.setAttribute('transform', 'translate(' + p.x.toFixed(1) + ',' + p.y.toFixed(1) + ')');
    }).then(function () { c.remove(); if (tag) tag.remove(); });
  };
  Player.prototype.caption = function (s) {
    if (!s) return;
    this.cnum.textContent = (s.n) + ' / ' + this.plan.scenes.length;
    this.ctext.textContent = s.caption;
    this.cdetail.textContent = s.move === 'overload' ? s.detail : '';
  };
  Player.prototype.markList = function (i) {
    this.list.querySelectorAll('li').forEach(function (li) { li.className = +li.getAttribute('data-i') === i ? 'on' : (+li.getAttribute('data-i') < i ? 'past' : ''); });
  };

  // ------------------------------------------------------------------------------------------- the moves
  var MOVES = {};
  MOVES.build = async function (P, s) {
    var order = P.plan.build_order.filter(function (id) { return !s.components.length || s.components.indexOf(id) >= 0 || P.plan.scenes[0] === s; });
    var tok = P.token;
    var shown = {};
    for (var id in P.nodes) if (+(P.nodes[id].outer.getAttribute('opacity') || 1) > 0.5) shown[id] = 1;
    var drops = order.filter(function (id) { return !shown[id]; }).map(function (id, i) {
      return P.wait(280 * i).then(function () {
        var n = P.nodes[id];
        return P.tween(650, function (k) { n.dy = -24 * (1 - k); P.setNode(n); n.outer.setAttribute('opacity', Math.min(1, k * 1.6).toFixed(3)); }, easeOutBack)
          .then(function () { shown[id] = 1; });
      });
    });
    await Promise.all(drops);
    if (tok !== P.token) return;
    // links in data order, each once both ends are visible
    var lo = P.plan.link_order.map(function (i) { return P.links[i]; }).filter(function (L) { return L && !L.shown; });
    await Promise.all(lo.map(function (L, i) {
      return P.wait(120 * i).then(function () {
        L.path.setAttribute('stroke-dasharray', L.len + ' ' + L.len); L.g.setAttribute('opacity', '1');
        return P.tween(Math.max(250, L.len / (PX_PER_S * 3) * 1000), function (k) { L.path.setAttribute('stroke-dashoffset', (L.len * (1 - k)).toFixed(1)); })
          .then(function () { P.showLink(L); });
      });
    }));
  };
  // packets fan out: at a block, they split along every outgoing hop of the scene; a visited block does not emit again
  async function stream(P, s, count, gap, chipText) {
    var hops = s.hops, starts = [];
    var targets = {}; hops.forEach(function (x) { targets[x.to] = 1; });
    hops.forEach(function (x) { if (!targets[x.from] && starts.indexOf(x.from) < 0) starts.push(x.from); });
    if (!starts.length && hops.length) starts.push(hops[0].from);
    async function one(first) {
      var visited = {};
      async function at(node) {
        if (visited[node]) return; visited[node] = 1;
        var outs = hops.filter(function (x) { return x.from === node; });
        await Promise.all(outs.map(function (x, j) {
          return P.packet(x.link, x.rev, first && j === 0 && chipText ? chipText : null).then(function () { P.pulse(x.to); return at(x.to); });
        }));
      }
      await Promise.all(starts.map(at));
    }
    var runs = [];
    for (var i = 0; i < count; i++) { runs.push(P.wait(gap * i).then((function (first) { return function () { return one(first); }; })(i === 0))); }
    await Promise.all(runs);
  }
  MOVES.flow = async function (P, s) {
    var ids = s.components.length ? s.components : [];
    await P.dim(ids, 0.35, 300);
    await stream(P, s, 3, 350, s.packet || null);
    await P.dim(null, 1, 300);
  };
  MOVES.spotlight = async function (P, s) { await P.dim(s.components, 0.22, 300); };
  MOVES.overload = async function (P, s) {
    var n = P.nodes[s.target], tok = P.token;
    await P.dim(s.components.concat([s.target]), 0.35, 300);
    n.rect.setAttribute('stroke', '#C0392B'); n.rect.setAttribute('stroke-width', '4');
    await P.tween(600, function (k) { n.dx = 6 * Math.sin(k * Math.PI * 6) * (1 - k * 0.3); P.setNode(n); });
    n.dx = 0; P.setNode(n);
    var tag = el('g', { transform: 'translate(' + (n.x + n.w / 2) + ',' + (n.y - 14) + ')' }, P.fx);
    var tw = Math.max(80, (s.detail || '').length * 6.8 + 18);
    el('rect', { x: String(-tw / 2), y: '-13', width: String(tw), height: '22', rx: '11', fill: '#C0392B' }, tag);
    var tt = el('text', { x: '0', y: '3', 'font-size': '12', 'text-anchor': 'middle', fill: '#fff', 'font-weight': '700', 'font-family': 'system-ui, sans-serif' }, tag); tt.textContent = s.detail || 'overloaded';
    var queue = [], qn = 0;
    var into = s.hops.filter(function (x) { return x.to === s.target; });
    if (into.length) {
      var arrivals = [];
      for (var i = 0; i < 6; i++) arrivals.push(P.wait(250 * i).then(function () {
        return P.packet(into[0].link, into[0].rev, null).then(function () {
          if (tok !== P.token) return;
          var q = el('rect', { x: String(n.x + n.w + 8), y: String(n.y + n.h - 12 - 11 * qn), width: '14', height: '9', rx: '2', fill: P.links[into[0].link].colour, stroke: '#fff' }, P.fx);
          qn++; queue.push(q);
        });
      }));
      await Promise.all(arrivals);
    } else await P.wait(1200);
    P.over = { id: s.target, queue: queue, tag: tag };
  };
  MOVES.scale = async function (P, s) {
    var n = P.nodes[s.target], copies = [], o = P.over || { queue: [], tag: null };
    for (var i = s.copies - 1; i >= 1; i--) {
      // plain cards behind the block (no text), in the block's own colours
      var c = el('g', { transform: 'translate(' + n.x + ',' + n.y + ')', opacity: '0.95' });
      el('rect', { width: String(n.w), height: String(n.h), rx: '10', fill: n.rect.getAttribute('fill'), stroke: n.stroke, 'stroke-width': '2' }, c);
      n.outer.parentNode.insertBefore(c, n.outer); copies.push({ e: c, i: i });
    }
    await P.tween(700, function (k) { copies.forEach(function (c) { c.e.setAttribute('transform', 'translate(' + (n.x + 10 * c.i * k) + ',' + (n.y - 10 * c.i * k) + ')'); }); }, easeOutBack);
    var badge = el('g', { transform: 'translate(' + (n.x + n.w + 10 * (s.copies - 1) - 4) + ',' + (n.y - 10 * (s.copies - 1) + 2) + ')' }, P.fx);
    el('circle', { r: '15', fill: '#1E8449', stroke: '#fff', 'stroke-width': '2' }, badge);
    var bt = el('text', { y: '5', 'font-size': '13', 'text-anchor': 'middle', fill: '#fff', 'font-weight': '700', 'font-family': 'system-ui, sans-serif' }, badge); bt.textContent = '\u00d7' + s.copies;
    var c0 = P.centre(s.target);
    var q0 = o.queue.map(function (q) { return { e: q, x: +q.getAttribute('x'), y: +q.getAttribute('y') }; });
    await P.tween(1100, function (k) {
      n.rect.setAttribute('stroke-width', (4 - 2 * k).toFixed(2));
      if (k > 0.5) n.rect.setAttribute('stroke', n.stroke);
      q0.forEach(function (q) { q.e.setAttribute('x', (q.x + (c0.x - q.x) * k).toFixed(1)); q.e.setAttribute('y', (q.y + (c0.y - q.y) * k).toFixed(1)); q.e.setAttribute('opacity', (1 - k).toFixed(2)); });
      if (o.tag) o.tag.setAttribute('opacity', (1 - k).toFixed(2));
    });
    n.rect.setAttribute('stroke', n.stroke); n.rect.setAttribute('stroke-width', '2');
    q0.forEach(function (q) { q.e.remove(); }); if (o.tag) o.tag.remove(); P.over = null;
    await P.dim(null, 1, 300);
  };
  MOVES.drill = async function (P, s) {
    var n = P.nodes[s.target], W = P.vb0[2], H = P.vb0[3];
    var vw = Math.min(W, n.w * 3.4), vh = vw * H / W;
    if (vh < n.h * 3.2) { vh = n.h * 3.2; vw = vh * W / H; }
    var c = P.centre(s.target);
    var to = [c.x - vw / 2, c.y - vh * 0.32, vw, vh];
    await Promise.all([P.dim([s.target], 0.3, 400), P.camera(to, 900)]);
    var px = to[0] + vw * 0.05, py = n.y + n.h + 14, pw = vw * 0.9, ph = Math.min(vh * 0.5, to[1] + vh - py - 8);
    var panel = el('g', {}, P.fx);
    var bg = el('rect', { x: String(px), y: String(py), width: String(pw), height: String(ph), rx: '10', fill: '#FFFFFF', stroke: n.stroke, 'stroke-width': '2' }, panel);
    var title = el('text', { x: String(px + 12), y: String(py + 18), 'font-size': '11', fill: '#566573', 'font-family': 'system-ui, sans-serif', 'font-weight': '700' }, panel); title.textContent = 'INSIDE ' + (P.plan.labels[s.target] || '').toUpperCase();
    panel.setAttribute('opacity', '0');
    await P.tween(400, function (k) { panel.setAttribute('opacity', k.toFixed(2)); bg.setAttribute('height', String(ph * (0.3 + 0.7 * k))); }, easeOutBack);
    var parts = s.parts, m = parts.length, gap = 14, cw = (pw - 24 - gap * (m - 1)) / m, ch = Math.min(40, ph - 40), cy = py + 28 + (ph - 28 - ch) / 2 - 4;
    for (var i = 0; i < m; i++) {
      var g = el('g', { opacity: '0' }, panel), x = px + 12 + i * (cw + gap);
      el('rect', { x: String(x), y: String(cy), width: String(cw), height: String(ch), rx: '8', fill: '#F4F6F7', stroke: n.stroke }, g);
      var words = parts[i].split(' '), l1 = '', l2 = '';
      words.forEach(function (w) { if ((l1 + ' ' + w).trim().length <= Math.max(8, cw / 6.4)) l1 = (l1 + ' ' + w).trim(); else l2 = (l2 + ' ' + w).trim(); });
      var t1 = el('text', { x: String(x + cw / 2), y: String(cy + (l2 ? ch / 2 - 2 : ch / 2 + 4)), 'font-size': '10.5', 'text-anchor': 'middle', fill: '#17202A', 'font-family': 'system-ui, sans-serif', 'font-weight': '600' }, g); t1.textContent = l1;
      if (l2) { var t2 = el('text', { x: String(x + cw / 2), y: String(cy + ch / 2 + 11), 'font-size': '10.5', 'text-anchor': 'middle', fill: '#17202A', 'font-family': 'system-ui, sans-serif' }, g); t2.textContent = l2.length > cw / 5.6 ? l2.slice(0, Math.floor(cw / 5.6) - 1) + '\u2026' : l2; }
      if (i < m - 1) el('path', { d: 'M' + (x + cw + 2) + ',' + (cy + ch / 2) + ' L' + (x + cw + gap - 3) + ',' + (cy + ch / 2), stroke: n.stroke, 'stroke-width': '2' }, g);
      if (i < m - 1) el('path', { d: 'M' + (x + cw + gap - 7) + ',' + (cy + ch / 2 - 4) + ' L' + (x + cw + gap - 2) + ',' + (cy + ch / 2) + ' L' + (x + cw + gap - 7) + ',' + (cy + ch / 2 + 4), fill: 'none', stroke: n.stroke, 'stroke-width': '2' }, g);
      await P.tween(380, (function (gg) { return function (k) { gg.setAttribute('opacity', k.toFixed(2)); }; })(g));
    }
    await P.wait(1400);
    await P.tween(300, function (k) { panel.setAttribute('opacity', (1 - k).toFixed(2)); });
    panel.remove();
    await Promise.all([P.camera(P.vb0.slice(), 800), P.dim(null, 1, 400)]);
  };
  MOVES.swap = async function (P, s) {
    var n = P.nodes[s.target];
    await P.dim([s.target], 0.35, 300);
    await P.tween(300, function (k) { n.sx = 1 - k; P.setNode(n); });
    if (n.tech) n.tech.textContent = s.tech.length > 34 ? s.tech.slice(0, 33) + '\u2026' : s.tech;
    var tag = el('g', { transform: 'translate(' + (n.x + n.w - 22) + ',' + (n.y - 2) + ')' }, P.fx);
    el('rect', { x: '-20', y: '-10', width: '40', height: '18', rx: '9', fill: '#1E8449' }, tag);
    var t = el('text', { y: '3', 'font-size': '11', 'text-anchor': 'middle', fill: '#fff', 'font-weight': '700', 'font-family': 'system-ui, sans-serif' }, tag); t.textContent = 'new';
    await P.tween(300, function (k) { n.sx = k; P.setNode(n); });
    n.sx = 1; P.setNode(n);
    await P.dim(null, 1, 300);
  };
  MOVES.result = async function (P, s) {
    await Promise.all([P.camera(P.vb0.slice(), 600), P.dim(null, 1, 300)]);
    P.cdetail.textContent = s.detail || '';
    var order = P.plan.link_order;
    await Promise.all(order.map(function (li, i) {
      var L = P.links[li]; if (!L) return Promise.resolve();
      return P.wait(120 * i).then(function () { return P.packet(li, false, null).then(function () { P.pulse(L.to); }); });
    }));
  };

  // ------------------------------------------------------------------------------------------- running
  Player.prototype.run = async function (from) {
    var tok = this.token; this.running = true;
    var sc = this.plan.scenes;
    for (var i = from; i < sc.length; i++) {
      if (tok !== this.token) return;
      var s = sc[i]; this.scene = i; this.phase = 'move'; this.markList(i); this.caption(s);
      try { await (MOVES[s.move] || MOVES.spotlight)(this, s); } catch (e) { if (window.console) console.warn('story move', s.move, e); }
      if (tok !== this.token) return;
      this.phase = 'hold';
      await this.wait(s.hold_ms);
    }
    if (tok !== this.token) return;
    this.running = false; this.done = true; this.pause(); this.bPlay.textContent = 'Play again';
    this.markList(sc.length);
  };
  // jump: restart from scene i with the full picture visible
  Player.prototype.jump = async function (i) {
    var full = i > 0;
    this.reset(i, full);
    if (this.reduced) {   // show the scene's end state at once
      this.run(i); var tok = this.token;
      var sc = this.plan.scenes[i];
      for (var k = 0; k < 400 && this.scene === i && tok === this.token; k++) { this.tick(200); await Promise.resolve(); await Promise.resolve(); }
      this.token++; this.running = false;
      this.caption(sc); this.markList(i);
      return;
    }
    this.play();
  };

  // ------------------------------------------------------------------------------------------- video (guide section 7)
  Player.prototype.drawFrame = function (ctx, F) {
    var self = this;
    return new Promise(function (res) {
      var W = F.w, H = F.h, li = self.frame === 'li';
      ctx.fillStyle = '#FFFFFF'; ctx.fillRect(0, 0, W, H);
      var top = 0, bottom = H;
      if (li) {
        ctx.fillStyle = '#002C3C'; ctx.fillRect(0, 0, W, 150);
        ctx.fillStyle = '#FFFFFF'; ctx.font = '700 46px system-ui, sans-serif'; ctx.textBaseline = 'middle'; ctx.fillText(self.plan.title, 48, 62);
        ctx.font = '400 28px system-ui, sans-serif'; ctx.fillStyle = '#9FD3C7'; ctx.fillText(self.plan.subtitle || 'AeraGuard', 48, 112);
        top = 150; bottom = H - 300;
      } else { bottom = H - 190; }
      var vb = self.vb, aw = W - 80, ah = bottom - top - 40;
      // the frame follows the blocks the scene is about (LinkedIn 4:5 would make a wide diagram tiny)
      var crop = vb.slice();
      if (li) {
        var want = self.focusBox(aw / ah);
        self.cam = self.cam ? self.cam.map(function (v, i) { return v + (want[i] - v) * 0.12; }) : want;
        crop = self.cam;
      }
      var scale = 2;   // render the SVG large so the text stays sharp
      var clone = self.svg.cloneNode(true);
      clone.setAttribute('viewBox', crop.join(' ')); clone.setAttribute('width', String(Math.round(crop[2] * scale))); clone.setAttribute('height', String(Math.round(crop[3] * scale)));
      var svgText = new XMLSerializer().serializeToString(clone);
      var img = new Image();
      img.onload = function () {
        var sc = Math.min(aw / crop[2], ah / crop[3]);
        var dw = crop[2] * sc, dh = crop[3] * sc;
        ctx.drawImage(img, (W - dw) / 2, top + 20 + (ah - dh) / 2, dw, dh);
        // caption band (large: reads on a phone with no sound)
        ctx.fillStyle = '#F4F6F7'; ctx.fillRect(0, bottom, W, H - bottom);
        ctx.fillStyle = '#0E8C7A'; ctx.fillRect(0, bottom, 12, H - bottom);
        ctx.textBaseline = 'alphabetic';
        ctx.fillStyle = '#566573'; ctx.font = '600 28px system-ui, sans-serif'; ctx.fillText(self.cnum.textContent, 48, bottom + 52);
        ctx.fillStyle = '#17202A'; ctx.font = '700 ' + (li ? 44 : 46) + 'px system-ui, sans-serif';
        wrap(ctx, self.ctext.textContent, 48, bottom + (li ? 112 : 108), W - 96, li ? 54 : 56, li ? 3 : 1);
        if (self.cdetail.textContent) { ctx.fillStyle = '#C0392B'; ctx.font = '600 32px system-ui, sans-serif'; ctx.fillText(self.cdetail.textContent, 48, H - (li ? 70 : 34)); }
        // legend and footer
        var x = W - 48; ctx.font = '400 22px system-ui, sans-serif'; ctx.textAlign = 'right'; ctx.fillStyle = '#566573';
        ctx.fillText('atera-analytics.co.uk', x, H - 22);
        var cols = { 'data / sync': '#2C3E50', 'control': '#8E44AD', 'event / async': '#E67E22', 'feedback': '#C0392B', 'creates': '#1E8449' };
        var lx = W - 48, ly = li ? top + 26 : 30;
        self.plan.types.slice().reverse().forEach(function (t) { var w = ctx.measureText(t).width; ctx.fillStyle = '#566573'; ctx.fillText(t, lx, ly + 8); ctx.fillStyle = cols[t]; ctx.fillRect(lx - w - 26, ly - 6, 18, 18); lx -= w + 46; });
        ctx.textAlign = 'left';
        res();
      };
      img.onerror = function () { res(); };
      img.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svgText);
    });
  };
  // the box round the blocks that are lit (not dimmed), at least three columns wide, at the frame's aspect
  Player.prototype.focusBox = function (aspect) {
    var vb = this.vb, x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity, n = 0;
    var sc = this.plan.scenes[this.scene] || null, keep = null;
    if (sc && sc.move !== 'build' && sc.move !== 'result' && sc.components && sc.components.length) {
      keep = {}; sc.components.forEach(function (c) { keep[c] = 1; }); (sc.hops || []).forEach(function (hp) { keep[hp.from] = 1; keep[hp.to] = 1; });
    }
    for (var id in this.nodes) {
      var N = this.nodes[id], op = +(N.outer.getAttribute('opacity') || 1);
      if (keep ? !keep[id] : op < 0.6) continue;
      n++; x0 = Math.min(x0, N.x); y0 = Math.min(y0, N.y); x1 = Math.max(x1, N.x + N.w); y1 = Math.max(y1, N.y + N.h);
    }
    if (!n || (x1 - x0) > vb[2] * 0.9) { x0 = vb[0]; y0 = vb[1]; x1 = vb[0] + vb[2]; y1 = vb[1] + vb[3]; }
    var pad = 40, w = Math.max(x1 - x0 + 2 * pad, Math.min(vb[2], 3 * 306 + 196)), h = y1 - y0 + 2 * pad;
    var cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
    if (w / h > aspect) h = w / aspect; else w = h * aspect;
    var bx = Math.max(vb[0], Math.min(cx - w / 2, vb[0] + vb[2] - w)), by = cy - h / 2;
    if (w > vb[2]) bx = vb[0] + (vb[2] - w) / 2;
    return [bx, by, w, h];
  };
  function wrap(ctx, text, x, y, w, lh, max) {
    var words = String(text).split(' '), line = '', n = 0;
    for (var i = 0; i < words.length; i++) {
      var t = line ? line + ' ' + words[i] : words[i];
      if (ctx.measureText(t).width > w && line) { ctx.fillText(line, x, y + n * lh); n++; line = words[i]; if (n >= max) return; } else line = t;
    }
    if (line && n < max) ctx.fillText(line, x, y + n * lh);
  }
  Player.prototype.record = async function () {
    if (this.recording) return;
    if (!window.MediaRecorder || !HTMLCanvasElement.prototype.captureStream) { this.recOut.textContent = 'This browser cannot record video.'; return; }
    var F = FRAMES[this.frame], cv = document.createElement('canvas'); cv.width = F.w; cv.height = F.h;
    var ctx = cv.getContext('2d'), stream = cv.captureStream(0), track = stream.getVideoTracks()[0];
    var mime = ['video/mp4;codecs=avc1', 'video/mp4', 'video/webm;codecs=vp9', 'video/webm'].filter(function (m) { return MediaRecorder.isTypeSupported(m); })[0] || '';
    var rec = new MediaRecorder(stream, mime ? { mimeType: mime, videoBitsPerSecond: 6e6 } : {}), chunks = [];
    rec.ondataavailable = function (e) { if (e.data && e.data.size) chunks.push(e.data); };
    this.recording = true; this.pause(); this.bRec.textContent = 'Recording...'; this.bRec.disabled = true;
    this.reset(0, false); this.cam = null; this.run(0);
    rec.start(500);
    var t0 = performance.now(), frame = 0, step = 1000 / 30, sp = SPEEDS[this.speedIdx];
    while (this.running && this.recording) {
      this.tick(step * sp); await Promise.resolve(); await Promise.resolve();
      await this.drawFrame(ctx, F); if (track.requestFrame) track.requestFrame();
      frame++;
      var due = t0 + frame * step, wait = due - performance.now();     // pace to wall time so the video length is right
      if (wait > 0) await new Promise(function (r) { setTimeout(r, wait); });
      if (frame > 30 * 240) break;
    }
    for (var k = 0; k < 15; k++) { await this.drawFrame(ctx, F); if (track.requestFrame) track.requestFrame(); await new Promise(function (r) { setTimeout(r, step); }); }
    await new Promise(function (r) { rec.onstop = r; rec.stop(); });
    var type = (mime || 'video/webm').split(';')[0], blob = new Blob(chunks, { type: type });
    var ext = type === 'video/mp4' ? 'mp4' : 'webm';
    var a = document.createElement('a'); a.href = URL.createObjectURL(blob); a.download = this.plan.id + '_' + this.frame + '.' + ext;
    a.textContent = 'Download the video (' + (blob.size / 1e6).toFixed(1) + ' MB, ' + (frame / 30).toFixed(0) + ' s, ' + ext.toUpperCase() + ')';
    this.recOut.innerHTML = ''; this.recOut.appendChild(a);
    if (ext === 'webm') this.recOut.appendChild(h('span', null, '  WebM: if LinkedIn refuses it, convert it to MP4 first.'));
    this.lastVideo = { size: blob.size, seconds: frame / 30, type: type };
    this.recording = false; this.bRec.textContent = 'Record video'; this.bRec.disabled = false;
  };

  // ------------------------------------------------------------------------------------------- start
  var registry = {};
  function init(root) {
    if (!root || root.__agStory) return;
    if (!root.querySelector('.ag-story-plan') || !root.querySelector('.ag-story-still svg') || !root.querySelector('.ag-story-animate')) return;   // not all in the page yet
    root.__agStory = new Player(root); registry[root.id] = root.__agStory;
  }
  function scan(ctx) { (ctx || document).querySelectorAll('.ag-story').forEach(init); }
  window.AGStory = { init: init, scan: scan, players: registry, SPEEDS: SPEEDS };
  if (document.readyState !== 'loading') scan(); else document.addEventListener('DOMContentLoaded', function () { scan(); });
  // Shiny renders some tabs later
  var pending = false;
  var mo = new MutationObserver(function () { if (pending) return; pending = true; requestAnimationFrame(function () { pending = false; scan(); }); });
  mo.observe(document.documentElement, { childList: true, subtree: true });
})();
