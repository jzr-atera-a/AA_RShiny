/* td_story.js - animated story player for architecture diagrams (Atera guide).
 * Plain SVG + JS, no libraries. One clock drives everything (play, speed,
 * pause, recording). State lives in SVG attributes, never CSS classes.
 * Packets travel only along drawn links, at one constant speed.
 * Frames: App view, Wide 16:9 (left-to-right layout), LinkedIn 4:5
 * (top-to-bottom layout). Record video exports exactly the framed preview. */
(function () {
  'use strict';
  var NS = 'http://www.w3.org/2000/svg';
  var COLORS = { data: '#2C3E50', sync: '#2C3E50', uses: '#2C3E50', control: '#8E44AD', event: '#E67E22', async: '#E67E22', feedback: '#C0392B', creates: '#1E8449' };
  var TYPE_LABEL = { data: 'data / sync', sync: 'data / sync', uses: 'data / sync', control: 'control', event: 'event / async', async: 'event / async', feedback: 'feedback', creates: 'creates' };
  var SPEED = 160;                    // px per second at 1x
  var SPEEDS = [0.25, 0.5, 1, 2];
  var RED = '#C0392B', NODE_STROKE = '#9fb3c8';
  var FONT = 'Arial, Helvetica, sans-serif';
  var FRAMES = { wide: { W: 1920, H: 1080, title: 110, cap: 190, foot: 46 }, li: { W: 1080, H: 1350, title: 150, cap: 300, foot: 46 } };

  function lin(k) { return k; }
  function outBack(k) { var c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * Math.pow(k - 1, 3) + c1 * Math.pow(k - 1, 2); }
  function inOut(k) { return k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2; }
  function el(tag, attrs, parent) { var e = document.createElementNS(NS, tag); for (var k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; }
  function h(tag, cls, parent, text) { var e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; if (parent) parent.appendChild(e); return e; }
  function hexLerp(a, b, k) {
    var pa = parseInt(a.slice(1), 16), pb = parseInt(b.slice(1), 16);
    var r = Math.round(((pa >> 16) & 255) + (((pb >> 16) & 255) - ((pa >> 16) & 255)) * k);
    var g = Math.round(((pa >> 8) & 255) + (((pb >> 8) & 255) - ((pa >> 8) & 255)) * k);
    var bl = Math.round((pa & 255) + ((pb & 255) - (pa & 255)) * k);
    return 'rgb(' + r + ',' + g + ',' + bl + ')';
  }
  function words(s) { return (s || '').split(/\s+/).filter(function (x) { return x; }).length; }
  function textLen(t) { try { return t.getComputedTextLength(); } catch (e) { return 0; } }
  /* estimate when the SVG is not on screen (hidden tab): bold ~0.6em, regular ~0.55em per char */
  function estLen(str, size, bold) { return (str || '').length * size * (bold ? 0.6 : 0.55); }
  function measure(t, str, size, bold) { var m = textLen(t); return m > 0 ? m : estLen(str, size, bold); }
  /* a text chip whose rect always fits its text */
  function chip(parent, x, y, text, size, fill, color, align, minW) {
    var g = el('g', {}, parent);
    var r = el('rect', { x: x, y: y, width: 10, height: size + 10, rx: (size + 10) / 2, fill: fill }, g);
    var t = el('text', { x: x, y: y + size + 2, 'font-size': size, 'font-weight': 'bold', fill: color, 'text-anchor': 'middle' }, g); t.textContent = text;
    var w = Math.max(minW || 0, measure(t, text, size, true) + size + 8);
    var x0 = align === 'center' ? x - w / 2 : x;
    r.setAttribute('x', x0); r.setAttribute('width', w); t.setAttribute('x', x0 + w / 2);
    return { g: g, w: w };
  }

  var players = {};

  function Player(id) {
    var root = document.getElementById(id);
    var data = JSON.parse(document.getElementById(id + '-data').textContent);
    this.id = id; this.root = root; this.d = data;
    this.frame = 'app'; this.lkey = 'h';
    this.clock = 0; this.tw = []; this.playing = false; this.speed = 1; this.token = 0;
    this.instant = false; this.recording = false; this.finished = false; this.started = false;
    this.reduced = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    this.buildChrome();
    this.render();
    this.showAll();
    this.setCaption(-1);
    var self = this;
    if (window.IntersectionObserver) {
      new IntersectionObserver(function (es) { es.forEach(function (e) { if (e.isIntersecting) self.fit(); }); }).observe(root);
    }
  }

  /* ---------- clock ---------- */
  Player.prototype.tween = function (ms, fn, ease) {
    var self = this;
    return new Promise(function (res) {
      if (self.instant) { if (fn) fn(1); res(); return; }
      self.tw.push({ t0: self.clock, d: Math.max(1, ms), fn: fn, e: ease || lin, res: res });
    });
  };
  Player.prototype.wait = function (ms) { return this.tween(ms, null); };
  Player.prototype.tick = function (dt) {
    this.clock += dt;
    for (var i = this.tw.length - 1; i >= 0; i--) {
      var x = this.tw[i], k = Math.min(1, (this.clock - x.t0) / x.d);
      if (x.fn) x.fn(x.e(k));
      if (k >= 1) { this.tw.splice(i, 1); x.res(); }
    }
  };
  Player.prototype.loop = function () {
    var self = this, last = null;
    if (this.looping) return; this.looping = true;
    function frame(t) {
      if (!self.playing || self.recording) { last = null; self.looping = false; return; }
      if (last != null) self.tick(Math.min(100, t - last) * self.speed);
      last = t; requestAnimationFrame(frame);
    }
    requestAnimationFrame(frame);
  };

  /* ---------- chrome ---------- */
  Player.prototype.buildChrome = function () {
    var self = this, d = this.d, r = this.root;
    r.setAttribute('data-frame', 'app');
    var head = h('div', 'tds-head', r);
    this.capNum = h('span', 'tds-num', head, '');
    this.capText = h('div', 'tds-cap', head, d.title);
    this.capDetail = h('div', 'tds-detail', head, d.subtitle || '');
    // framed preview (Wide / LinkedIn): title band, stage, caption band, footer
    this.frameWrap = h('div', 'tds-frame', r);
    var ft = h('div', 'tds-ftitle', this.frameWrap);
    h('div', 'tds-ftitle-main', ft, d.title);
    if (d.subtitle) h('div', 'tds-ftitle-sub', ft, d.subtitle);
    this.stage = h('div', 'tds-stage', this.frameWrap);
    this.stage.title = 'Click to play or pause the animation';
    this.stage.onclick = function () { if (self.recording) return; if (self.playing) self.pause(); else self.play(); };
    var fc = h('div', 'tds-fcap', this.frameWrap);
    this.fNum = h('div', 'tds-fnum', fc, '');
    this.fCap = h('div', 'tds-fcaption', fc, '');
    this.fDet = h('div', 'tds-fdet', fc, '');
    var ff = h('div', 'tds-ffoot', this.frameWrap);
    var ffl = h('span', 'tds-ffoot-leg', ff);
    h('span', 'tds-ffoot-url', ff, 'atera-analytics.co.uk');
    this.hint = h('div', 'tds-hint', r, '\u25B6 Click the diagram to animate');
    var leg = h('div', 'tds-legend', r), seen = {};
    d.types.forEach(function (t) {
      var lab = TYPE_LABEL[t] || t; if (seen[lab]) return; seen[lab] = 1;
      [leg, ffl].forEach(function (L) {
        var it = h('span', 'tds-leg', L); var sw = h('i', null, it); sw.style.background = COLORS[t] || '#2C3E50';
        if (t === 'feedback') sw.style.background = 'repeating-linear-gradient(90deg,#C0392B 0 6px,transparent 6px 10px)';
        it.appendChild(document.createTextNode(lab));
      });
    });
    var ctl = h('div', 'tds-ctl', r);
    function btn(label, fn, cls) { var b = h('button', 'tds-btn ' + (cls || ''), ctl, label); b.type = 'button'; b.onclick = fn; return b; }
    this.bPlay = btn('\u25B6 Play', function () { if (self.playing) self.pause(); else self.play(); }, 'tds-primary');
    btn('\u21BA Restart', function () { self.restart(0); });
    var sw = h('span', 'tds-speed', ctl);
    h('label', 'tds-lab', sw, 'Speed');
    var rg = h('input', 'tds-range', sw); rg.type = 'range'; rg.min = 0; rg.max = 3; rg.step = 1; rg.value = 2;
    var rv = h('span', 'tds-rv', sw, '1\u00d7');
    h('span', 'tds-ticks', sw, '0.25\u00d7 \u00b7 0.5\u00d7 \u00b7 1\u00d7 \u00b7 2\u00d7');
    rg.oninput = function () { self.speed = SPEEDS[+rg.value]; rv.textContent = self.speed + '\u00d7'; };
    this.range = rg;
    h('label', 'tds-lab', ctl, 'Frame');
    this.frameSel = h('select', 'tds-sel', ctl);
    [['app', 'App view'], ['wide', 'Wide 16:9'], ['li', 'LinkedIn 4:5']].forEach(function (v) { var o = h('option', null, self.frameSel, v[1]); o.value = v[0]; });
    this.frameSel.onchange = function () { self.setFrame(self.frameSel.value); };
    this.bRec = btn('\u25CF Record video', function () { self.record(); }, 'tds-rec');
    btn('\u2913 SVG', function () { self.exportImg('svg'); }, 'tds-ghost');
    btn('\u2913 PNG', function () { self.exportImg('png'); }, 'tds-ghost');
    this.recInfo = h('span', 'tds-recinfo', ctl, '');
    var list = h('div', 'tds-scenes', r);
    this.sceneBtns = d.scenes.map(function (s, i) {
      var b = h('button', 'tds-scene', list, (i + 1) + '. ' + s.move); b.type = 'button'; b.title = s.caption;
      b.onclick = function () { self.jump(i); };
      return b;
    });
    var nt = h('div', 'tds-notes', r);
    if (d.notes && d.notes.length) {
      h('div', 'tds-notes-title', nt, 'Validator notes (what the app changed and why)');
      var ul = h('ul', null, nt); d.notes.forEach(function (n) { h('li', null, ul, n); });
    } else h('div', 'tds-notes-title', nt, 'Validator notes: none \u2013 every scene uses real components and links.');
    if (this.reduced) h('div', 'tds-notes-title', nt, 'Reduced motion is on: click a scene to see its final state.');
  };

  Player.prototype.setFrame = function (f) {
    if (this.recording) { this.frameSel.value = this.frame; return; }
    this.frame = f; this.lkey = f === 'li' ? 'v' : 'h';
    this.root.setAttribute('data-frame', f);
    this.token++; this.playing = false; this.finished = false; this.started = false;
    this.bPlay.textContent = '\u25B6 Play';
    this.render(); this.showAll(); this.setCaption(-1);
    this.hint.textContent = f === 'app' ? '\u25B6 Click the diagram to animate' : '\u25B6 ' + (f === 'li' ? 'LinkedIn 4:5' : 'Wide 16:9') + ' preview \u2013 click to animate, or Record video to export it';
    this.hint.style.display = 'block';
  };

  /* ---------- render the SVG (a clean state every time) ---------- */
  Player.prototype.render = function () {
    var L = this.d.layouts[this.lkey], self = this;
    this.L = L; this.tw = []; this.clock = 0;
    this.stage.innerHTML = '';
    this.full = [0, 0, L.width, L.height];
    var style = this.frame === 'app' ? 'width:100%;height:auto;max-height:' + (this.root.getAttribute('data-height') || 560) + 'px' : 'width:100%;height:100%';
    var svg = el('svg', { xmlns: NS, viewBox: this.full.join(' '), preserveAspectRatio: 'xMidYMid meet', 'font-family': FONT, style: style }, this.stage);
    this.svg = svg; this.vb = this.full.slice();
    var defs = el('defs', {}, svg);
    Object.keys(COLORS).forEach(function (t) {
      var m = el('marker', { id: self.id + '-m-' + t, viewBox: '0 0 10 10', refX: 9, refY: 5, markerWidth: 7, markerHeight: 7, orient: 'auto-start-reverse' }, defs);
      el('path', { d: 'M0,0 L10,5 L0,10 z', fill: COLORS[t] }, m);
    });
    el('rect', { x: -3000, y: -3000, width: L.width + 6000, height: L.height + 6000, fill: '#F7F9FB' }, svg);
    var gl = el('g', {}, svg), gn = el('g', {}, svg);
    this.links = L.links.map(function (l, i) {
      var c = COLORS[l.type] || '#2C3E50';
      var dash = l.type === 'feedback' ? '7 5' : 'none';
      var p = el('path', { d: l.path, fill: 'none', stroke: c, 'stroke-width': 2.2, 'stroke-dasharray': dash, 'marker-end': 'url(#' + self.id + '-m-' + l.type + ')', opacity: 1 }, gl);
      var lt = null;
      if (l.label) {
        var lg = el('g', { opacity: 1 }, gl);
        var r = el('rect', { x: l.lx, y: l.ly - 10, width: 10, height: 18, rx: 4, fill: '#F7F9FB', opacity: 0.94 }, lg);
        var t = el('text', { x: l.lx, y: l.ly + 4, 'text-anchor': 'middle', 'font-size': 12, fill: c }, lg); t.textContent = l.label;
        lt = { g: lg, r: r, t: t, x: l.lx, s: l.label };
      }
      return { i: i, from: l.from, to: l.to, type: l.type, color: c, path: p, label: lt ? lt.g : null, lab: lt, dash: dash, marker: 'url(#' + self.id + '-m-' + l.type + ')', op: 1, len: null };
    });
    this.nodes = {};
    L.nodes.forEach(function (n) {
      var outer = el('g', { transform: 'translate(' + n.x + ',' + n.y + ')' }, gn);
      var back = el('g', {}, outer);
      var inner = el('g', {}, outer);
      var rect = el('rect', { x: 0, y: 0, width: n.w, height: n.h, rx: 10, fill: '#FFFFFF', stroke: NODE_STROKE, 'stroke-width': 1.6 }, inner);
      el('rect', { x: 0, y: 0, width: 6, height: n.h, rx: 3, fill: '#002C3C' }, inner);
      var nm = el('text', { x: 15, y: 27, 'font-size': 16, 'font-weight': 'bold', fill: '#0f2233' }, inner); nm.textContent = n.name;
      var lines = Array.isArray(n.tech_lines) ? n.tech_lines : [n.tech];
      var tc = el('text', { x: 15, y: 48, 'font-size': 12.5, fill: '#5b6b7a' }, inner);
      lines.forEach(function (ln, j) { var sp = el('tspan', { x: 15, dy: j ? 16 : 0 }, tc); sp.textContent = ln; });
      self.nodes[n.id] = { id: n.id, x: n.x, y: n.y, w: n.w, h: n.h, outer: outer, back: back, inner: inner, rect: rect, name: nm, tech: tc, nameStr: n.name, lines: lines, sx: 1, sy: 1, dx: 0, dy: 0, op: 1 };
    });
    this.fx = el('g', {}, svg);
    this.queue = []; this.overloaded = null; this.tags = {};
    this.fit();
  };

  /* make every text fit its box: shrink node text, size link-label backgrounds */
  Player.prototype.fit = function () {
    var self = this, vis = this.svg && this.svg.getBoundingClientRect().width > 0;
    Object.keys(this.nodes).forEach(function (k) {
      var n = self.nodes[k], avail = n.w - 24;
      var lw = vis ? textLen(n.name) : estLen(n.nameStr, 16, true);
      n.name.setAttribute('font-size', lw > avail ? Math.max(10, 16 * avail / lw).toFixed(1) : 16);
      var tw = 0; n.lines.forEach(function (ln, j) { var sp = n.tech.childNodes[j]; var m = vis ? textLen(sp) : estLen(ln, 12.5); if (m > tw) tw = m; });
      n.tech.setAttribute('font-size', tw > avail ? Math.max(9, 12.5 * avail / tw).toFixed(1) : 12.5);
    });
    this.links.forEach(function (l) {
      if (!l.lab) return;
      var w = (vis ? textLen(l.lab.t) : estLen(l.lab.s, 12)) + 12;
      l.lab.r.setAttribute('x', l.lab.x - w / 2); l.lab.r.setAttribute('width', w);
    });
  };

  Player.prototype.setNode = function (n) {
    var cx = n.w / 2, cy = n.h / 2;
    n.inner.setAttribute('transform', 'translate(' + cx + ',' + cy + ') scale(' + n.sx + ',' + n.sy + ') translate(' + (-cx) + ',' + (-cy) + ') translate(' + n.dx + ',' + n.dy + ')');
    n.outer.setAttribute('opacity', n.op);
  };
  Player.prototype.setLinkOp = function (l, op) { l.op = op; l.path.setAttribute('opacity', op); if (l.label && l.drawn !== false) l.label.setAttribute('opacity', op); };
  Player.prototype.len = function (l) { if (!l.len) l.len = l.path.getTotalLength() || 100; return l.len; };
  Player.prototype.showAll = function () {
    var self = this;
    Object.keys(this.nodes).forEach(function (k) { var n = self.nodes[k]; n.op = 1; n.dx = 0; n.dy = 0; n.sx = n.sy = 1; self.setNode(n); });
    this.links.forEach(function (l) { l.drawn = true; self.setLinkOp(l, 1); });
  };
  Player.prototype.hideAll = function () {
    var self = this;
    Object.keys(this.nodes).forEach(function (k) { var n = self.nodes[k]; n.op = 0; n.dy = -24; self.setNode(n); });
    this.links.forEach(function (l) { l.drawn = false; l.path.setAttribute('opacity', 0); if (l.label) l.label.setAttribute('opacity', 0); });
  };
  Player.prototype.fade = function (nodeOp, linkOp, ms) {
    var self = this, ns = Object.keys(this.nodes).map(function (k) { return self.nodes[k]; });
    var n0 = ns.map(function (n) { return n.op; }), l0 = this.links.map(function (l) { return l.op; });
    return this.tween(ms || 300, function (k) {
      ns.forEach(function (n, i) { n.op = n0[i] + (nodeOp(n) - n0[i]) * k; self.setNode(n); });
      self.links.forEach(function (l, i) { if (l.drawn === false) return; self.setLinkOp(l, l0[i] + (linkOp(l) - l0[i]) * k); });
    });
  };
  Player.prototype.normalize = function (ms) { return this.fade(function () { return 1; }, function () { return 1; }, ms || 250); };
  Player.prototype.pulse = function (id) {
    var n = this.nodes[id], self = this; if (!n) return Promise.resolve();
    return this.tween(300, function (k) { n.sx = n.sy = 1 + 0.08 * Math.sin(Math.PI * k); self.setNode(n); });
  };

  /* packet along one hop: exact path, constant speed */
  Player.prototype.travel = function (hop, label) {
    var l = this.links[hop.link], len = this.len(l);
    var g = el('g', {}, this.fx);
    el('circle', { r: 6.5, fill: l.color, stroke: '#ffffff', 'stroke-width': 2 }, g);
    if (label) chip(g, 10, -26, label, 11.5, l.color, '#ffffff', 'left');
    return this.tween(len / SPEED * 1000, function (k) {
      var p = l.path.getPointAtLength(hop.rev ? len * (1 - k) : len * k);
      g.setAttribute('transform', 'translate(' + p.x + ',' + p.y + ')');
    }, lin).then(function () { if (g.parentNode) g.parentNode.removeChild(g); });
  };

  /* ---------- moves ---------- */
  var MOVES = {};
  MOVES.build = function (s) {
    var self = this, ps = [];
    var order = s.ids && s.ids.length ? s.ids : this.d.order;
    var chain = Promise.resolve();
    order.forEach(function (id) {
      chain = chain.then(function () {
        var n = self.nodes[id]; if (!n) return;
        ps.push(self.tween(650, function (k) { n.dy = -24 * (1 - k); n.op = Math.min(1, k * 1.6); self.setNode(n); }, outBack));
        return self.wait(280);
      });
    });
    return chain.then(function () { return Promise.all(ps); }).then(function () {
      var vis = function (id) { return self.nodes[id] && self.nodes[id].op > 0.5; };
      var lp = [], c2 = Promise.resolve();
      var add = function (l) { if (!l.drawn && vis(l.from) && vis(l.to)) { l.drawn = 'pending'; c2 = c2.then(function () { lp.push(self.drawLink(l)); return self.wait(110); }); } };
      self.d.order.forEach(function (src) { self.links.forEach(function (l) { if (l.from === src) add(l); }); });
      self.links.forEach(add);
      return c2.then(function () { return Promise.all(lp); });
    });
  };
  Player.prototype.drawLink = function (l) {
    var len = this.len(l), self = this; l.drawn = true;
    l.path.setAttribute('opacity', 1); l.op = 1;
    l.path.removeAttribute('marker-end');
    l.path.setAttribute('stroke-dasharray', len); l.path.setAttribute('stroke-dashoffset', len);
    return this.tween(Math.max(260, len / 0.9), function (k) { l.path.setAttribute('stroke-dashoffset', len * (1 - k)); }, lin).then(function () {
      l.path.setAttribute('stroke-dasharray', l.dash); l.path.setAttribute('stroke-dashoffset', 0); l.path.setAttribute('marker-end', l.marker);
      if (l.label) self.tween(200, function (k) { l.label.setAttribute('opacity', k); });
    });
  };

  MOVES.flow = function (s) {
    var self = this, hops = s.hops || [];
    var inv = {}; (s.ids || []).forEach(function (i) { inv[i] = 1; });
    var hopLinks = {}; hops.forEach(function (hp) { hopLinks[hp.link] = 1; });
    return this.fade(function (n) { return inv[n.id] ? 1 : 0.35; }, function (l) { return hopLinks[l.i] ? 1 : 0.25; }).then(function () {
      var tos = {}; hops.forEach(function (hp) { tos[hp.to] = 1; });
      var starts = []; hops.forEach(function (hp) { if (!tos[hp.from] && starts.indexOf(hp.from) < 0) starts.push(hp.from); });
      if (!starts.length && hops.length) starts = [hops[0].from];
      function emit(node, visited, label) {
        var out = hops.filter(function (hp) { return hp.from === node; });
        return Promise.all(out.map(function (hp) {
          return self.travel(hp, label).then(function () {
            self.pulse(hp.to);
            if (visited[hp.to]) return;
            visited[hp.to] = 1;
            return emit(hp.to, visited, label);
          });
        }));
      }
      return Promise.all([0, 1, 2].map(function (k) {
        return self.wait(350 * k).then(function () {
          var vis = {}; starts.forEach(function (x) { vis[x] = 1; });
          return Promise.all(starts.map(function (st) { return emit(st, vis, k === 0 ? s.packet : null); }));
        });
      }));
    });
  };

  MOVES.spotlight = function (s) {
    var inv = {}; (s.ids || []).forEach(function (i) { inv[i] = 1; });
    return this.fade(function (n) { return inv[n.id] ? 1 : 0.22; }, function (l) { return inv[l.from] && inv[l.to] ? 1 : 0.22; }, 300);
  };

  Player.prototype.tag = function (id, text, color, key) {
    var n = this.nodes[id];
    var c = chip(this.fx, n.x + n.w / 2, n.y - 32, text, 12, color, '#ffffff', 'center');
    c.g.setAttribute('opacity', 0);
    this.tags[key || id] = c.g;
    return this.tween(250, function (k) { c.g.setAttribute('opacity', k); });
  };

  MOVES.overload = function (s) {
    var self = this, n = this.nodes[s.target], hops = s.hops || [];
    this.overloaded = s.target;
    var inv = {}; (s.ids || []).forEach(function (i) { inv[i] = 1; });
    return this.fade(function (x) { return inv[x.id] || x.id === s.target ? 1 : 0.4; }, function () { return 1; }, 250).then(function () {
      n.rect.setAttribute('stroke', RED); n.rect.setAttribute('stroke-width', 3.2);
      var shake = self.tween(700, function (k) { n.dx = 6 * Math.sin(k * 6 * Math.PI) * (1 - k * 0.3); self.setNode(n); });
      var tg = self.tag(s.target, s.detail, RED, 'ovl');
      var ps = [0, 1, 2, 3, 4].map(function (k) {
        return self.wait(280 * k).then(function () {
          var p = Promise.resolve();
          hops.forEach(function (hp) { p = p.then(function () { return self.travel(hp, k === 0 ? s.packet : null); }); });
          return p.then(function () {
            var lc = hops.length ? self.links[hops[hops.length - 1].link].color : RED;
            var q = el('circle', { cx: n.x + n.w + 14, cy: n.y + n.h - 8 - self.queue.length * 12, r: 5.5, fill: lc, stroke: '#fff', 'stroke-width': 1.5, opacity: 0 }, self.fx);
            self.queue.push(q);
            return self.tween(150, function (kk) { q.setAttribute('opacity', kk); });
          });
        });
      });
      return Promise.all([shake, tg].concat(ps)).then(function () { return self.wait(hops.length ? 200 : 1600); });
    });
  };

  MOVES.scale = function (s) {
    var self = this, n = this.nodes[s.target], N = s.copies || 3, copies = [];
    for (var i = 1; i <= N - 1; i++) copies.push(el('rect', { x: 0, y: 0, width: n.w, height: n.h, rx: 10, fill: '#eef3f8', stroke: NODE_STROKE, 'stroke-width': 1.4 }, n.back));
    var badge = el('g', { opacity: 0 }, this.fx);
    el('circle', { cx: n.x + n.w + 6 + 10 * (N - 1), cy: n.y - 8 - 10 * (N - 1), r: 15, fill: '#1E8449' }, badge);
    var bt = el('text', { x: n.x + n.w + 6 + 10 * (N - 1), y: n.y - 3.5 - 10 * (N - 1), 'text-anchor': 'middle', 'font-size': 12.5, 'font-weight': 'bold', fill: '#fff' }, badge); bt.textContent = '\u00d7' + N;
    var slide = this.tween(700, function (k) { copies.forEach(function (c, j) { var o = 10 * (j + 1) * k; c.setAttribute('x', o); c.setAttribute('y', -o); }); badge.setAttribute('opacity', k); }, outBack);
    var calm = this.tween(800, function (k) { n.rect.setAttribute('stroke', hexLerp(RED, NODE_STROKE, k)); n.rect.setAttribute('stroke-width', 3.2 - 1.6 * k); var t = self.tags.ovl; if (t) t.setAttribute('opacity', 1 - k); });
    var q = this.queue.slice(); this.queue = [];
    var drains = q.map(function (c, j) {
      var x0 = +c.getAttribute('cx'), y0 = +c.getAttribute('cy'), x1 = n.x + n.w / 2, y1 = n.y + n.h / 2;
      return self.wait(400 + 150 * j).then(function () { return self.tween(380, function (k) { c.setAttribute('cx', x0 + (x1 - x0) * k); c.setAttribute('cy', y0 + (y1 - y0) * k); c.setAttribute('opacity', 1 - k * 0.9); }); })
        .then(function () { if (c.parentNode) c.parentNode.removeChild(c); return self.pulse(s.target); });
    });
    this.overloaded = null;
    return Promise.all([slide, calm].concat(drains));
  };

  Player.prototype.clearOverload = function () {
    var id = this.overloaded; if (!id) return Promise.resolve();
    var n = this.nodes[id], q = this.queue.slice(), t = this.tags.ovl; this.queue = []; this.overloaded = null; delete this.tags.ovl;
    return this.tween(500, function (k) { n.rect.setAttribute('stroke', hexLerp(RED, NODE_STROKE, k)); n.rect.setAttribute('stroke-width', 3.2 - 1.6 * k); q.forEach(function (c) { c.setAttribute('opacity', 1 - k); }); if (t) t.setAttribute('opacity', 1 - k); })
      .then(function () { q.forEach(function (c) { if (c.parentNode) c.parentNode.removeChild(c); }); if (t && t.parentNode) t.parentNode.removeChild(t); });
  };

  Player.prototype.camera = function (to, ms) {
    var self = this, from = this.vb.slice();
    return this.tween(ms || 700, function (k) {
      var v = from.map(function (a, i) { return a + (to[i] - a) * k; }); self.vb = v; self.svg.setAttribute('viewBox', v.join(' '));
    }, inOut);
  };

  /* drill: zoom in, panel of inner parts as chips with arrows (stacked when the frame is narrow) */
  MOVES.drill = function (s) {
    var self = this, n = this.nodes[s.target], parts = s.parts || [];
    var F = this.full, ar = F[2] / F[3], vertical = ar < 1.15;
    var vw, vh;
    if (vertical) { vw = Math.max(n.w * 2.4, 520); vh = vw / ar; } else { vw = Math.max(n.w * 3.2, 620); vh = vw / ar; if (vh < n.h * 4) { vh = n.h * 4; vw = vh * ar; } }
    var cx = n.x + n.w / 2, cy = n.y + n.h / 2 + vh * (vertical ? 0.25 : 0.18);
    var to = [cx - vw / 2, cy - vh / 2, vw, vh];
    var panel = el('g', { opacity: 0 }, this.fx);
    var pw = vw * 0.88, px = cx - pw / 2, py = n.y + n.h + 18, gap = vertical ? 14 : 24, chipH = 40;
    var ph = vertical ? 24 + parts.length * chipH + (parts.length - 1) * gap : chipH + 32;
    el('rect', { x: px, y: py, width: pw, height: ph, rx: 12, fill: '#002C3C', opacity: 0.96 }, panel);
    var cw = vertical ? pw - 40 : (pw - 24 - gap * (parts.length - 1)) / parts.length;
    var chips = [];
    parts.forEach(function (p, i) {
      var g = el('g', { opacity: 0 }, panel);
      var x = vertical ? px + 20 : px + 12 + i * (cw + gap), y = vertical ? py + 12 + i * (chipH + gap) : py + 16;
      el('rect', { x: x, y: y, width: cw, height: chipH, rx: 8, fill: '#ffffff' }, g);
      var t = el('text', { x: x + cw / 2, y: y + 25, 'text-anchor': 'middle', 'font-size': 14, 'font-weight': 'bold', fill: '#002C3C' }, g); t.textContent = p;
      // fit: shrink to 10px, then split into two lines
      var m = measure(t, p, 14, true), avail = cw - 14;
      if (m > avail) {
        var fs = Math.max(10, 14 * avail / m); t.setAttribute('font-size', fs.toFixed(1));
        if (14 * avail / m < 10) {
          var ws = p.split(' '), half = Math.ceil(ws.length / 2); t.textContent = '';
          [ws.slice(0, half).join(' '), ws.slice(half).join(' ')].forEach(function (ln, j) { var sp = el('tspan', { x: x + cw / 2, dy: j ? 12 : -5 }, t); sp.textContent = ln; });
        }
      }
      if (i > 0) {
        var d = vertical ? 'M' + (x + cw / 2) + ',' + (y - gap + 2) + ' L' + (x + cw / 2) + ',' + (y - 3) : 'M' + (x - gap + 3) + ',' + (y + chipH / 2) + ' L' + (x - 4) + ',' + (y + chipH / 2);
        el('path', { d: d, stroke: '#7ec8e3', 'stroke-width': 2.2, 'marker-end': 'url(#' + self.id + '-m-data)' }, g);
      }
      chips.push(g);
    });
    // keep the panel inside the zoomed frame
    if (py + ph > to[1] + vh - 10) { to[1] = py + ph + 20 - vh; }
    return this.fade(function (x) { return x.id === s.target ? 1 : 0.22; }, function () { return 0.22; }, 300)
      .then(function () { return self.camera(to, 800); })
      .then(function () { return self.tween(350, function (k) { panel.setAttribute('opacity', k); }); })
      .then(function () { var c = Promise.resolve(); chips.forEach(function (g) { c = c.then(function () { return self.tween(320, function (k) { g.setAttribute('opacity', k); }).then(function () { return self.wait(260); }); }); }); return c; })
      .then(function () { return self.wait(1500); })
      .then(function () { return self.tween(300, function (k) { panel.setAttribute('opacity', 1 - k); }); })
      .then(function () { if (panel.parentNode) panel.parentNode.removeChild(panel); return self.camera(self.full, 700); })
      .then(function () { return self.normalize(250); });
  };

  MOVES.swap = function (s) {
    var self = this, n = this.nodes[s.target];
    return MOVES.spotlight.call(this, { ids: [s.target] }).then(function () {
      return self.tween(300, function (k) { n.sx = 1 - k; self.setNode(n); });
    }).then(function () {
      // new technology text, wrapped to two lines and shrunk if needed
      var avail = n.w - 24, words_ = s.tech.split(' '), lines = [s.tech];
      if (estLen(s.tech, 12.5) > avail && words_.length > 1) { var hlf = Math.ceil(words_.length / 2); lines = [words_.slice(0, hlf).join(' '), words_.slice(hlf).join(' ')]; }
      n.tech.textContent = ''; n.lines = lines;
      lines.forEach(function (ln, j) { var sp = el('tspan', { x: 15, dy: j ? 15 : 0 }, n.tech); sp.textContent = ln; });
      if (lines.length > 1 && n.h < 76) { n.tech.setAttribute('y', 44); }
      var tw = 0; lines.forEach(function (ln, j) { var m = measure(n.tech.childNodes[j], ln, 12.5); if (m > tw) tw = m; });
      n.tech.setAttribute('font-size', tw > avail ? Math.max(9, 12.5 * avail / tw).toFixed(1) : 12.5);
      n.rect.setAttribute('stroke', '#1E8449'); n.rect.setAttribute('stroke-width', 2.4);
      return self.tween(300, function (k) { n.sx = k; self.setNode(n); });
    }).then(function () { return self.tag(s.target, 'new', '#1E8449', 'new-' + s.target); });
  };

  MOVES.result = function () {
    var self = this;
    return Promise.all([this.normalize(300), this.camera(this.full, 600)]).then(function () {
      var ps = [], c = Promise.resolve();
      self.d.order.forEach(function (src) {
        self.links.forEach(function (l) {
          if (l.from !== src) return;
          c = c.then(function () { ps.push(self.travel({ link: l.i, rev: false }, null).then(function () { return self.pulse(l.to); })); return self.wait(120); });
        });
      });
      return c.then(function () { return Promise.all(ps); });
    });
  };

  /* ---------- captions ---------- */
  Player.prototype.setCaption = function (i) {
    var d = this.d, num, cap, det;
    if (i < 0) { num = d.scenes.length + ' scenes'; cap = d.title; det = d.subtitle || 'Click the diagram to watch the story.'; }
    else { var s = d.scenes[i]; num = (i + 1) + ' / ' + d.scenes.length; cap = s.caption; det = s.detail || ''; }
    this.capNum.textContent = num; this.capText.textContent = cap; this.capDetail.textContent = det;
    this.fNum.textContent = i < 0 ? '' : num; this.fCap.textContent = i < 0 ? 'Click to play' : cap; this.fDet.textContent = i < 0 ? '' : det;
    this.curCap = { cap: i < 0 ? '' : cap, det: i < 0 ? '' : det, num: i < 0 ? '' : num };
    this.sceneBtns.forEach(function (b, j) { b.setAttribute('data-on', j === i ? '1' : '0'); });
  };

  /* ---------- run ---------- */
  Player.prototype.run = async function (from, only) {
    var token = ++this.token, d = this.d;
    this.finished = false; this.started = true;
    this.render();
    if (from === 0) this.hideAll(); else this.showAll();
    for (var i = from; i < d.scenes.length; i++) {
      if (token !== this.token) return;
      var s = d.scenes[i];
      this.setCaption(i);
      if (this.overloaded && s.move !== 'scale') await this.clearOverload();
      if (s.move !== 'build' && s.move !== 'result' && s.move !== 'scale' && s.move !== 'swap') await this.normalize(200);
      if (token !== this.token) return;
      await MOVES[s.move].call(this, s);
      if (token !== this.token) return;
      await this.wait(900 + 55 * words(s.caption));
      if (only) break;
    }
    if (token !== this.token) return;
    this.finished = true; this.playing = false;
    if (!this.recording) { this.bPlay.textContent = '\u25B6 Play'; this.hint.textContent = '\u21BA Click the diagram to watch again'; this.hint.style.display = 'block'; }
  };
  Player.prototype.play = function () {
    if (this.recording) return;
    if (this.reduced) { this.jump(0); return; }
    if (this.finished || !this.started) { this.instant = false; this.run(0); }
    this.playing = true; this.bPlay.textContent = '\u275A\u275A Pause'; this.hint.style.display = 'none'; this.loop();
  };
  Player.prototype.pause = function () {
    this.playing = false; this.bPlay.textContent = '\u25B6 Resume';
    this.hint.textContent = '\u275A\u275A Paused \u2013 click the diagram to resume'; this.hint.style.display = 'block';
  };
  Player.prototype.restart = function (from) {
    if (this.recording) return;
    if (this.reduced) { this.jump(from || 0); return; }
    this.instant = false; this.run(from || 0);
    this.playing = true; this.bPlay.textContent = '\u275A\u275A Pause'; this.hint.style.display = 'none'; this.loop();
  };
  Player.prototype.jump = function (i) {
    if (this.recording) return;
    if (this.reduced) { var self = this; this.instant = true; this.playing = false; this.run(i, true).then(function () { self.instant = false; }); return; }
    this.restart(i);
  };

  /* ---------- recording: draws the same framed preview into a canvas ---------- */
  function wrap(ctx, text, maxW) {
    var ws = (text || '').split(' '), lines = [], cur = '';
    ws.forEach(function (w) { var t = cur ? cur + ' ' + w : w; if (ctx.measureText(t).width > maxW && cur) { lines.push(cur); cur = w; } else cur = t; });
    if (cur) lines.push(cur); return lines;
  }
  Player.prototype.drawFrame = function (ctx, fr) {
    var self = this, W = fr.W, H = fr.H, li = W < H;
    return new Promise(function (res) {
      ctx.textAlign = 'left';
      ctx.fillStyle = '#F7F9FB'; ctx.fillRect(0, 0, W, H);
      ctx.fillStyle = '#002C3C'; ctx.fillRect(0, 0, W, fr.title);
      ctx.fillStyle = '#ffffff'; ctx.textBaseline = 'middle';
      ctx.font = 'bold ' + (li ? 40 : 42) + 'px ' + FONT;
      var tl = wrap(ctx, self.d.title, W - 80);
      if (tl.length > 1 || self.d.subtitle) {
        ctx.fillText(tl[0], 40, fr.title * 0.36);
        ctx.font = (li ? 26 : 26) + 'px ' + FONT; ctx.fillStyle = '#7ec8e3';
        ctx.fillText(wrap(ctx, tl.length > 1 ? tl.slice(1).join(' ') : self.d.subtitle, W - 80)[0], 40, fr.title * 0.72);
      } else ctx.fillText(tl[0], 40, fr.title / 2);
      var clone = self.svg.cloneNode(true);
      var areaY = fr.title + 12, areaH = H - fr.title - fr.cap - fr.foot - 24, areaW = W - 60;
      clone.setAttribute('width', areaW); clone.setAttribute('height', areaH); clone.removeAttribute('style');
      var xml = new XMLSerializer().serializeToString(clone);
      var img = new Image();
      img.onload = function () {
        ctx.drawImage(img, 30, areaY, areaW, areaH);
        var cy = H - fr.cap - fr.foot;
        ctx.fillStyle = '#002C3C'; ctx.fillRect(0, cy, W, fr.cap);
        var cap = self.curCap || { cap: '', det: '', num: '' };
        ctx.textBaseline = 'top';
        ctx.fillStyle = '#7ec8e3'; ctx.font = 'bold 28px ' + FONT; ctx.fillText(cap.num || '', 40, cy + 22);
        var cs = li ? 44 : 40, lh = li ? 54 : 50;
        ctx.fillStyle = '#ffffff'; ctx.font = 'bold ' + cs + 'px ' + FONT;
        var lines = wrap(ctx, cap.cap, W - 80).slice(0, li ? 3 : 2);
        lines.forEach(function (l, i) { ctx.fillText(l, 40, cy + 62 + i * lh); });
        if (cap.det) {
          ctx.fillStyle = '#f39c12'; ctx.font = 'bold ' + (li ? 30 : 30) + 'px ' + FONT;
          wrap(ctx, cap.det, W - 80).slice(0, li ? 2 : 1).forEach(function (l, i) { ctx.fillText(l, 40, cy + 70 + lines.length * lh + i * 38); });
        }
        var fy = H - fr.foot; ctx.fillStyle = '#e9eef3'; ctx.fillRect(0, fy, W, fr.foot);
        ctx.font = '20px ' + FONT; ctx.textBaseline = 'middle'; var x = 30, seen = {};
        self.d.types.forEach(function (t) { var lab = TYPE_LABEL[t] || t; if (seen[lab]) return; seen[lab] = 1; ctx.fillStyle = COLORS[t]; ctx.fillRect(x, fy + fr.foot / 2 - 4, 24, 8); x += 30; ctx.fillStyle = '#2C3E50'; ctx.fillText(lab, x, fy + fr.foot / 2); x += ctx.measureText(lab).width + 18; });
        ctx.fillStyle = '#002C3C'; ctx.textAlign = 'right'; ctx.font = 'bold 20px ' + FONT; ctx.fillText('atera-analytics.co.uk', W - 30, fy + fr.foot / 2); ctx.textAlign = 'left';
        URL.revokeObjectURL(img.src); res();
      };
      img.onerror = function () { res(); };
      img.src = URL.createObjectURL(new Blob([xml], { type: 'image/svg+xml;charset=utf-8' }));
    });
  };
  /* static export of the current picture (all components shown) */
  Player.prototype.exportImg = function (kind) {
    if (!this.svg) return;
    var L = this.L, c = this.svg.cloneNode(true);
    c.setAttribute('xmlns', NS); c.setAttribute('viewBox', this.full.join(' '));
    c.setAttribute('width', L.width); c.setAttribute('height', L.height); c.removeAttribute('style');
    var xml = '<?xml version="1.0" encoding="UTF-8"?>\n' + new XMLSerializer().serializeToString(c);
    var name = (this.d.title || 'story').replace(/[^A-Za-z0-9 _-]+/g, '').trim().replace(/\s+/g, '_');
    function dl(href, fn) { var a = document.createElement('a'); a.href = href; a.download = fn; document.body.appendChild(a); a.click(); a.remove(); }
    var url = URL.createObjectURL(new Blob([xml], { type: 'image/svg+xml;charset=utf-8' }));
    if (kind === 'svg') { dl(url, name + '.svg'); return; }
    var img = new Image();
    img.onload = function () { var cv = document.createElement('canvas'); cv.width = L.width * 2; cv.height = L.height * 2; var cx = cv.getContext('2d');
      cx.fillStyle = '#fff'; cx.fillRect(0, 0, cv.width, cv.height); cx.drawImage(img, 0, 0, cv.width, cv.height); dl(cv.toDataURL('image/png'), name + '.png'); URL.revokeObjectURL(url); };
    img.src = url;
  };
  Player.prototype.storyLength = function () {
    // seconds, from a silent instant dry run is not exact; estimate from the plan for the progress label
    var t = 0; this.d.scenes.forEach(function (s) { t += 900 + 55 * words(s.caption) + 2500; }); return Math.round(t / 1000);
  };
  Player.prototype.record = async function () {
    if (this.recording) return;
    var self = this;
    if (!window.MediaRecorder || !HTMLCanvasElement.prototype.captureStream) { this.recInfo.textContent = 'Video recording needs a recent Chrome, Edge or Firefox.'; return; }
    if (this.frame === 'app') { this.frameSel.value = 'wide'; this.setFrame('wide'); }
    var fr = FRAMES[this.frame];
    var cv = document.createElement('canvas'); cv.width = fr.W; cv.height = fr.H; var ctx = cv.getContext('2d');
    var stream = cv.captureStream(0), track = stream.getVideoTracks()[0], manual = !!(track && track.requestFrame);
    if (!manual) { stream = cv.captureStream(30); track = stream.getVideoTracks()[0]; }
    var mimes = ['video/mp4;codecs=avc1.42E01E', 'video/mp4', 'video/webm;codecs=vp9', 'video/webm;codecs=vp8', 'video/webm'];
    var mime = mimes.filter(function (m) { return MediaRecorder.isTypeSupported(m); })[0];
    var rec, chunks = [];
    try { rec = mime ? new MediaRecorder(stream, { mimeType: mime, videoBitsPerSecond: 8e6 }) : new MediaRecorder(stream); mime = rec.mimeType || mime || 'video/webm'; }
    catch (e) { this.recInfo.textContent = 'Could not start recording: ' + e.message; return; }
    rec.ondataavailable = function (e) { if (e.data && e.data.size) chunks.push(e.data); };
    var keepSpeed = this.speed;
    this.recording = true; this.playing = false; this.instant = false; this.speed = 1;
    this.root.setAttribute('data-rec', '1');
    this.bRec.disabled = true; this.bRec.textContent = '\u25CF Recording\u2026';
    this.hint.style.display = 'block';
    var done = false, est = this.storyLength();
    this.run(0).then(function () { done = true; });
    try {
      await this.drawFrame(ctx, fr);
      rec.start(1000);
      var t0 = performance.now(), f = 0, tail = 30;
      while (tail > 0) {
        this.tick(1000 / 30);
        await this.drawFrame(ctx, fr);
        if (manual) track.requestFrame();
        f++; if (done) tail--;
        if (f % 15 === 0) { var sec = Math.round(f / 30); this.hint.textContent = '\u25CF Recording ' + (this.frame === 'li' ? 'LinkedIn 4:5' : 'Wide 16:9') + ': ' + sec + ' s (about ' + Math.max(sec, est) + ' s) \u2013 keep this tab open'; }
        var wt = t0 + f * (1000 / 30) - performance.now(); if (wt > 0) await new Promise(function (r) { setTimeout(r, wt); });
        if (f > 30 * 240) break;
      }
      var stopped = new Promise(function (r) { rec.onstop = r; });
      rec.stop(); await stopped;
      var ext = mime.indexOf('mp4') >= 0 ? 'mp4' : 'webm';
      var blob = new Blob(chunks, { type: mime.split(';')[0] });
      var a = document.createElement('a');
      a.href = URL.createObjectURL(blob); a.download = this.id.replace(/^story_/, '') + (this.frame === 'li' ? '_linkedin_4x5.' : '_wide_16x9.') + ext;
      a.textContent = '\u2B07 Download ' + ext.toUpperCase() + ' (' + Math.round(f / 30) + ' s, ' + (blob.size / 1e6).toFixed(1) + ' MB)';
      this.recInfo.textContent = ''; this.recInfo.appendChild(a);
      if (ext === 'webm') this.recInfo.appendChild(document.createTextNode(' \u2013 convert to MP4 if LinkedIn refuses WebM.'));
      this.hint.textContent = '\u2714 Video ready \u2013 downloading. Click the diagram to watch again.';
      a.click();
    } catch (e) {
      this.recInfo.textContent = 'Recording failed: ' + e.message;
    } finally {
      this.recording = false; this.speed = keepSpeed; this.root.removeAttribute('data-rec');
      this.bRec.disabled = false; this.bRec.textContent = '\u25CF Record video';
      this.bPlay.textContent = '\u25B6 Play';
    }
  };

  window.TDStory = {
    mount: function (id) {
      var r = document.getElementById(id); if (!r) return;
      if (players[id] && players[id].root === r) return;
      players[id] = new Player(id);
    },
    get: function (id) { return players[id]; }
  };
})();
