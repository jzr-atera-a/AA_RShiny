/* www/js/story_player.js
 * ============================================================================
 * The motion engine for story diagrams.
 *
 * Self-contained: plain SVG + JS, no library, no CDN. It has to work offline in
 * saved HTML, in an export pipeline and inside a WebView, so nothing here may
 * depend on anything being fetched.
 *
 * FIVE DECISIONS THAT THE REST OF THE FILE DEPENDS ON
 * --------------------------------------------------
 * 1. ONE CLOCK. Pause, speed and recording all drive tick(). There is no
 *    setTimeout and no CSS animation anywhere in the motion path, because
 *    neither can be paused, sped up or stepped frame by frame.
 * 2. STATE LIVES IN SVG ATTRIBUTES. Recording serialises the SVG into an
 *    image, and classes and external styles do not survive that. Every
 *    transform and opacity is written as an attribute.
 * 3. THE INNER GROUP MOVES. Each node is <g transform="translate(x,y)">
 *    <g class="st-in">...</g></g>. Animating the outer group would destroy
 *    its translate. The rect is centred on the origin, so the inner transform
 *    is a plain scale() and grows about the node's own centre.
 * 4. PACKETS WALK THE REAL PATH. getPointAtLength() on the link's own <path>,
 *    with duration = length / speed. A longer link takes longer. A hop is
 *    never sped up to look good.
 * 5. RESTART RE-CLONES. The stage is rebuilt from a pristine template string,
 *    so every run starts from an identical DOM. That is what makes the same
 *    story produce the same frames.
 * ============================================================================ */
(function (global) {
  "use strict";

  var SPEED = 160;              // px per second at 1x
  var PACKET_GAP = 350;         // ms between packets in a stream
  var PACKET_R = 5.5;

  /* ---------------------------------------------------------------- eases -- */
  function lin(k) { return k; }
  function easeOutBack(k) { var c1 = 1.70158, c3 = c1 + 1;
    return 1 + c3 * Math.pow(k - 1, 3) + c1 * Math.pow(k - 1, 2); }
  function easeInOutQuad(k) { return k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2; }

  /* ---------------------------------------------------------------- clock -- */
  function Clock() {
    this.t = 0;
    this.tw = [];
  }
  Clock.prototype.tween = function (ms, fn, ease) {
    var self = this;
    return new Promise(function (res) {
      self.tw.push({ t0: self.t, d: Math.max(1, ms), fn: fn, e: ease || lin, res: res });
    });
  };
  Clock.prototype.wait = function (ms) { return this.tween(ms, null); };
  Clock.prototype.tick = function (dt) {
    this.t += dt;
    // Iterate backwards so a splice does not skip an entry. Resolving a
    // promise cannot mutate this array synchronously, because continuations
    // run as microtasks after tick() returns.
    for (var i = this.tw.length - 1; i >= 0; i--) {
      var x = this.tw[i];
      var k = Math.min(1, (this.t - x.t0) / x.d);
      if (x.fn) x.fn(x.e(k));
      if (k >= 1) { this.tw.splice(i, 1); x.res(); }
    }
  };
  Clock.prototype.reset = function () {
    for (var i = 0; i < this.tw.length; i++) this.tw[i].res();
    this.tw = []; this.t = 0;
  };

  /* ------------------------------------------------------------- helpers -- */
  function attr(el, k, v) { if (el) el.setAttribute(k, v); }
  function num(el, k) { return parseFloat(el.getAttribute(k)); }
  function el(tag) { return document.createElementNS("http://www.w3.org/2000/svg", tag); }

  function nodeInner(n) { return n.querySelector(".st-in"); }

  function setNodeT(n, s, dx, dy) {
    attr(nodeInner(n), "transform",
      "scale(" + s.toFixed(4) + ") translate(" + (dx || 0).toFixed(2) + "," +
      (dy || 0).toFixed(2) + ")");
  }

  /* =========================================================== the player == */
  function Player(cfg) {
    this.cfg = cfg;
    this.plan = cfg.plan;
    this.stage = document.getElementById(cfg.stageId);
    // The SVG is already in the stage. Capture it once as the pristine
    // template; restart re-clones from this, never from the live DOM.
    this.templates = cfg.templates || { h: this.stage ? this.stage.innerHTML : "" };
    this.frame = "app";
    this.lkey = "h";
    this.template = this.templates.h;
    this.capEl = document.getElementById(cfg.captionId);
    this.detEl = document.getElementById(cfg.detailId);
    this.counterEl = document.getElementById(cfg.counterId);
    this.listEl = document.getElementById(cfg.listId);
    this.speed = 1;
    this.playing = false;
    this.token = 0;
    this.clock = new Clock();
    this.reduced = global.matchMedia &&
      global.matchMedia("(prefers-reduced-motion: reduce)").matches;
    this.buildList();
    this.reset();
  }

  Player.prototype.buildList = function () {
    if (!this.listEl) return;
    var self = this;
    this.listEl.innerHTML = "";
    this.plan.scenes.forEach(function (s, i) {
      var b = document.createElement("button");
      b.type = "button";
      b.className = "st-scene-btn";
      b.setAttribute("data-i", i);
      b.textContent = (i + 1) + ". " + s.move;
      b.title = s.caption;
      b.addEventListener("click", function () {
        if (self.onJump) self.onJump(i); else self.playFrom(i);
      });
      self.listEl.appendChild(b);
    });
  };

  Player.prototype.markList = function (i) {
    if (!this.listEl) return;
    var kids = this.listEl.children;
    for (var k = 0; k < kids.length; k++) {
      kids[k].setAttribute("data-on", k === i ? "1" : "0");
    }
  };

  // Re-clone. A clean state every time.
  /* Changing frame is not a crop. The diagram is re-laid out: "h" runs left to
     right, "v" runs top to bottom for a portrait canvas. Letterboxing a wide
     diagram into 4:5 leaves a thin strip in the middle of the frame and is
     exactly the bug this avoids. */
  Player.prototype.setFrame = function (f) {
    if (this.recording) return;
    this.frame = f;
    this.lkey = (FRAMES[f] && FRAMES[f].lkey) || "h";
    this.template = this.templates[this.lkey] || this.templates.h;
    var root = document.getElementById(this.cfg.frameWrapId);
    if (root) root.setAttribute("data-frame", f);
    this.reset();
    this.showAll();
    this.caption("Static view. Click to play the story.", "");
  };

  Player.prototype.reset = function () {
    this.token++;
    this.clock.reset();
    this.playing = false;
    this.stage.innerHTML = this.template;
    this.svg = this.stage.querySelector("svg");
    this.fx = this.svg.querySelector(".st-fx");
    this.vb0 = this.svg.getAttribute("viewBox").split(/\s+/).map(Number);
    this.nodes = {};
    var ns = this.svg.querySelectorAll(".st-node");
    for (var i = 0; i < ns.length; i++) this.nodes[ns[i].getAttribute("data-id")] = ns[i];
    this.links = this.svg.querySelectorAll(".st-link");
    this.labels = this.svg.querySelectorAll(".st-lnklbl");
    this.hideAll();
    this.caption("", "");
    if (this.counterEl) this.counterEl.textContent = "0 / " + this.plan.scenes.length;
    this.markList(-1);
  };

  Player.prototype.hideAll = function () {
    for (var id in this.nodes) { attr(this.nodes[id], "opacity", 0); setNodeT(this.nodes[id], 1, 0, 0); }
    for (var i = 0; i < this.links.length; i++) {
      var L = this.links[i];
      if (!L.hasAttribute("data-dash0")) {
        attr(L, "data-dash0", L.getAttribute("stroke-dasharray") || "none");
        attr(L, "data-marker0", L.getAttribute("marker-end") || "");
      }
      attr(L, "opacity", 0);
    }
    for (var j = 0; j < this.labels.length; j++) attr(this.labels[j], "opacity", 0);
  };

  Player.prototype.showAll = function () {
    for (var id in this.nodes) { attr(this.nodes[id], "opacity", 1); setNodeT(this.nodes[id], 1, 0, 0); }
    for (var i = 0; i < this.links.length; i++) {
      var L = this.links[i];
      attr(L, "opacity", 1);
      attr(L, "stroke-dasharray", L.getAttribute("data-dash0") || "none");
      if (L.getAttribute("data-marker0")) attr(L, "marker-end", L.getAttribute("data-marker0"));
      L.removeAttribute("stroke-dashoffset");
    }
    for (var j = 0; j < this.labels.length; j++) attr(this.labels[j], "opacity", 1);
  };

  Player.prototype.caption = function (text, detail) {
    if (this.capEl) this.capEl.textContent = text || "";
    if (this.detEl) {
      this.detEl.textContent = detail || "";
      this.detEl.style.display = detail ? "block" : "none";
    }
    // Mirror into the framed preview, which is what the recorder draws, so the
    // preview and the exported video can never disagree.
    var fc = document.getElementById(this.cfg.fCapId);
    var fd = document.getElementById(this.cfg.fDetId);
    var fn = document.getElementById(this.cfg.fNumId);
    if (fc) fc.textContent = text || "";
    if (fd) { fd.textContent = detail || ""; fd.style.visibility = detail ? "visible" : "hidden"; }
    if (fn && this.counterEl) fn.textContent = this.counterEl.textContent;
  };

  Player.prototype.dimAll = function (to, keep) {
    var self = this;
    var keepSet = {};
    (keep || []).forEach(function (k) { keepSet[k] = 1; });
    var jobs = [];
    for (var id in this.nodes) {
      var n = this.nodes[id];
      if (parseFloat(n.getAttribute("opacity")) === 0) continue;
      var from = parseFloat(n.getAttribute("opacity"));
      var target = keepSet[id] ? 1 : to;
      jobs.push(this.fade(n, from, target, 300));
    }
    for (var i = 0; i < this.links.length; i++) {
      var L = this.links[i];
      if (parseFloat(L.getAttribute("opacity")) === 0) continue;
      var both = keepSet[L.getAttribute("data-from")] && keepSet[L.getAttribute("data-to")];
      jobs.push(this.fade(L, parseFloat(L.getAttribute("opacity")), both ? 1 : to, 300));
    }
    return Promise.all(jobs);
  };

  Player.prototype.fade = function (node, from, to, ms) {
    return this.clock.tween(ms, function (k) {
      attr(node, "opacity", (from + (to - from) * k).toFixed(3));
    }, easeInOutQuad);
  };

  Player.prototype.undim = function () { return this.dimAll(1, Object.keys(this.nodes)); };

  /* ------------------------------------------------------------- moves ---- */
  Player.prototype.appear = function (id) {
    var n = this.nodes[id];
    if (!n) return Promise.resolve();
    attr(n, "opacity", 0);
    var self = this;
    return this.clock.tween(650, function (k) {
      attr(n, "opacity", Math.min(1, k * 2).toFixed(3));
      setNodeT(n, 1, 0, -24 * (1 - k));
    }, easeOutBack);
  };

  Player.prototype.drawLink = function (i) {
    var L = this.links[i];
    if (!L) return Promise.resolve();
    var len = L.getTotalLength();
    attr(L, "opacity", 1);
    attr(L, "stroke-dasharray", len);
    attr(L, "stroke-dashoffset", len);
    L.removeAttribute("marker-end");                 // no arrowhead while drawing
    var self = this;
    return this.clock.tween(420, function (k) {
      attr(L, "stroke-dashoffset", (len * (1 - k)).toFixed(2));
    }, easeInOutQuad).then(function () {
      attr(L, "stroke-dasharray", L.getAttribute("data-dash0") || "none");
      L.removeAttribute("stroke-dashoffset");
      if (L.getAttribute("data-marker0")) attr(L, "marker-end", L.getAttribute("data-marker0"));
      var lbl = document.getElementById(L.id.replace("-lnk-", "-lbl-"));
      if (lbl) return self.fade(lbl, 0, 1, 220);
    });
  };

  Player.prototype.visible = function (id) {
    var n = this.nodes[id];
    return n && parseFloat(n.getAttribute("opacity")) > 0.5;
  };

  Player.prototype.mBuild = function (scene) {
    var self = this;
    var order = this.plan.build_order.slice();
    if (scene.components && scene.components.length) {
      order = order.filter(function (id) { return scene.components.indexOf(id) >= 0; });
    }
    var chain = Promise.resolve();
    order.forEach(function (id, i) {
      chain = chain.then(function () {
        var p = self.appear(id);
        // Staggered, not serial: the next block starts before this one lands.
        return Promise.race([p, self.clock.wait(280)]).then(function () { return p; });
      });
    });
    return chain.then(function () {
      // A link is drawn only once both ends are visible.
      var jobs = [];
      for (var i = 0; i < self.links.length; i++) {
        var L = self.links[i];
        if (self.visible(L.getAttribute("data-from")) && self.visible(L.getAttribute("data-to"))) {
          jobs.push(self.drawLink(i));
        }
      }
      return Promise.all(jobs);
    });
  };

  // Pulse: the block is receiving.
  Player.prototype.pulse = function (id) {
    var n = this.nodes[id];
    if (!n) return Promise.resolve();
    return this.clock.tween(300, function (k) {
      var s = k < 0.5 ? 1 + 0.16 * k : 1.08 - 0.16 * (k - 0.5);
      setNodeT(n, s, 0, 0);
    }, easeInOutQuad).then(function () { setNodeT(n, 1, 0, 0); });
  };

  Player.prototype.linkColour = function (i) {
    return this.links[i] ? this.links[i].getAttribute("stroke") : "#224B4D";
  };

  // One packet along one hop. Colour = the link it is on, so a request that
  // becomes an event changes colour at the block.
  Player.prototype.packet = function (hop, label) {
    var L = this.links[hop.link];
    if (!L) return Promise.resolve();
    var len = L.getTotalLength();
    var col = this.linkColour(hop.link);
    var dot = el("circle");
    attr(dot, "r", PACKET_R); attr(dot, "fill", col);
    attr(dot, "stroke", "#FFFFFF"); attr(dot, "stroke-width", 1.2);
    this.fx.appendChild(dot);
    var chip = null;
    if (label) {
      chip = el("g");
      var bg = el("rect"), tx = el("text");
      attr(tx, "font-family", "Helvetica, Arial, sans-serif");
      attr(tx, "font-size", 10); attr(tx, "fill", "#FDFAF4");
      attr(tx, "text-anchor", "middle"); attr(tx, "y", 3.4);
      tx.textContent = label;
      var w = Math.max(44, label.length * 5.6 + 14);
      attr(bg, "x", -w / 2); attr(bg, "y", -8); attr(bg, "width", w);
      attr(bg, "height", 16); attr(bg, "rx", 8); attr(bg, "fill", "#FFFFFF");
      attr(bg, "opacity", 0.92);
      chip.appendChild(bg); chip.appendChild(tx);
      this.fx.appendChild(chip);
    }
    var self = this;
    return this.clock.tween(1000 * len / SPEED, function (k) {
      var at = hop.rev ? len * (1 - k) : len * k;
      var p = L.getPointAtLength(at);
      attr(dot, "cx", p.x.toFixed(2)); attr(dot, "cy", p.y.toFixed(2));
      if (chip) attr(chip, "transform",
        "translate(" + p.x.toFixed(2) + "," + (p.y - 15).toFixed(2) + ")");
    }, lin).then(function () {
      if (dot.parentNode) dot.parentNode.removeChild(dot);
      if (chip && chip.parentNode) chip.parentNode.removeChild(chip);
      return self.pulse(hop.to);
    });
  };

  Player.prototype.mFlow = function (scene) {
    var self = this;
    var hops = scene.hops || [];
    if (!hops.length) return Promise.resolve();
    var involved = {};
    hops.forEach(function (h) { involved[h.from] = 1; involved[h.to] = 1; });
    return this.dimAll(0.35, Object.keys(involved)).then(function () {
      // Three packets, PACKET_GAP apart. The first carries the label chip.
      var streams = [];
      for (var s = 0; s < 3; s++) {
        streams.push(
          self.clock.wait(s * PACKET_GAP).then(function (idx) {
            return function () { return self.runPath(hops, idx === 0 ? scene.packet : null); };
          }(s))
        );
      }
      return Promise.all(streams);
    }).then(function () { return self.undim(); });
  };

  // Walk a hop list. Hops that share a `from` fan out together: when a packet
  // reaches a block with several outgoing hops it splits along all of them.
  Player.prototype.runPath = function (hops, label) {
    var self = this;
    var byFrom = {};
    hops.forEach(function (h) { (byFrom[h.from] = byFrom[h.from] || []).push(h); });
    var done = {};
    function step(froms, lab) {
      var jobs = [];
      var next = [];
      froms.forEach(function (f) {
        if (done[f]) return;
        done[f] = 1;
        (byFrom[f] || []).forEach(function (h) {
          jobs.push(self.packet(h, lab));
          next.push(h.to);
        });
      });
      if (!jobs.length) return Promise.resolve();
      return Promise.all(jobs).then(function () {
        return next.length ? step(next, null) : null;
      });
    }
    return step([hops[0].from], label);
  };

  Player.prototype.mSpotlight = function (scene) {
    var self = this;
    var keep = scene.components && scene.components.length
      ? scene.components : Object.keys(this.nodes);
    return this.dimAll(0.22, keep).then(function () {
      return self.clock.wait(600);
    }).then(function () { return self.undim(); });
  };

  Player.prototype.mOverload = function (scene) {
    var self = this;
    var id = (scene.components || [])[0];
    var n = this.nodes[id];
    if (!n) return Promise.resolve();
    var box = n.querySelector(".st-box");
    var cx = num(n, "data-cx"), cy = num(n, "data-cy");

    attr(box, "stroke", "#C4452C"); attr(box, "stroke-width", 3);

    var tag = el("g");
    var tb = el("rect"), tt = el("text");
    attr(tb, "x", -62); attr(tb, "y", -11); attr(tb, "width", 124); attr(tb, "height", 22);
    attr(tb, "rx", 11); attr(tb, "fill", "#C4452C");
    attr(tt, "font-family", "Helvetica, Arial, sans-serif"); attr(tt, "font-size", 10.5);
    attr(tt, "fill", "#FFFFFF"); attr(tt, "text-anchor", "middle"); attr(tt, "y", 3.6);
    tt.textContent = scene.detail || "queue builds up";
    tag.appendChild(tb); tag.appendChild(tt);
    attr(tag, "transform", "translate(" + cx + "," + (cy - 52) + ")");
    attr(tag, "opacity", 0);
    this.fx.appendChild(tag);

    // Packets stream in and queue in a stack beside the block.
    var queue = el("g"); this.fx.appendChild(queue);
    var qn = 0;
    function enqueue() {
      var r = el("rect");
      attr(r, "x", cx + 92); attr(r, "y", cy - 26 + qn * 11);
      attr(r, "width", 20); attr(r, "height", 8); attr(r, "rx", 3);
      attr(r, "fill", "#C4452C"); attr(r, "opacity", 0.85);
      queue.appendChild(r); qn++;
    }

    var shake = this.clock.tween(900, function (k) {
      var ph = Math.sin(k * Math.PI * 6) * (1 - k) * 4;
      setNodeT(n, 1, ph, 0);
    }, lin).then(function () { setNodeT(n, 1, 0, 0); });

    var inflow = (scene.hops && scene.hops.length)
      ? this.runPath(scene.hops, scene.packet).then(enqueue)
      : Promise.resolve();

    return Promise.all([shake, inflow, this.fade(tag, 0, 1, 300)]).then(function () {
      var jobs = [];
      for (var i = 0; i < 4; i++) {
        jobs.push(self.clock.wait(i * 180).then(enqueue));
      }
      return Promise.all(jobs);
    }).then(function () {
      self._overload = { id: id, box: box, queue: queue, tag: tag, n: n };
      return self.clock.wait(500);
    });
  };

  Player.prototype.mScale = function (scene) {
    var self = this;
    var st = this._overload;
    var id = (scene.components || [])[0];
    var n = this.nodes[id];
    if (!n) return Promise.resolve();
    var copies = Math.max(2, Math.min(4, parseInt(scene.detail, 10) || 3));
    var cx = num(n, "data-cx"), cy = num(n, "data-cy");
    var w = num(n, "data-w"), h = num(n, "data-h");

    var cards = [];
    for (var i = 1; i <= copies - 1; i++) {
      var r = el("rect");
      attr(r, "x", cx - w / 2); attr(r, "y", cy - h / 2);
      attr(r, "width", w); attr(r, "height", h); attr(r, "rx", 9);
      attr(r, "fill", "#FFFFFF"); attr(r, "stroke", "#EE7159"); attr(r, "stroke-width", 1.2);
      attr(r, "opacity", 0);
      this.fx.insertBefore(r, this.fx.firstChild);
      cards.push({ el: r, off: i * 10 });
    }

    var badge = el("g");
    var bb = el("circle"), bt = el("text");
    attr(bb, "r", 13); attr(bb, "fill", "#276B55");
    attr(bt, "font-family", "Helvetica, Arial, sans-serif"); attr(bt, "font-size", 11);
    attr(bt, "font-weight", "700"); attr(bt, "fill", "#FFFFFF");
    attr(bt, "text-anchor", "middle"); attr(bt, "y", 4);
    bt.textContent = "\u00D7" + copies;
    badge.appendChild(bb); badge.appendChild(bt);
    attr(badge, "transform", "translate(" + (cx + w / 2 - 6) + "," + (cy - h / 2 + 2) + ")");
    attr(badge, "opacity", 0);
    this.fx.appendChild(badge);

    var box = st && st.id === id ? st.box : n.querySelector(".st-box");

    var slide = this.clock.tween(900, function (k) {
      cards.forEach(function (c) {
        attr(c.el, "opacity", (0.9 * k).toFixed(3));
        attr(c.el, "transform",
          "translate(" + (c.off * k).toFixed(2) + "," + (-c.off * k).toFixed(2) + ")");
      });
      // Red fades back to normal as the capacity arrives.
      if (box) {
        attr(box, "stroke", k > 0.5 ? "#EE7159" : "#C4452C");
        attr(box, "stroke-width", (3 - 1.5 * k).toFixed(2));
      }
    }, easeOutBack);

    return Promise.all([slide, this.fade(badge, 0, 1, 500)]).then(function () {
      // The queue drains into the block.
      if (st && st.queue) {
        var rects = st.queue.querySelectorAll("rect");
        var jobs = [];
        for (var i = 0; i < rects.length; i++) {
          (function (r, i) {
            var x0 = num(r, "x"), y0 = num(r, "y");
            jobs.push(self.clock.wait(i * 90).then(function () {
              return self.clock.tween(360, function (k) {
                attr(r, "x", (x0 + (cx - x0) * k).toFixed(2));
                attr(r, "y", (y0 + (cy - y0) * k).toFixed(2));
                attr(r, "opacity", (0.85 * (1 - k)).toFixed(3));
              }, easeInOutQuad);
            }));
          })(rects[i], i);
        }
        return Promise.all(jobs);
      }
    }).then(function () {
      if (st && st.tag) return self.fade(st.tag, 1, 0, 300);
    }).then(function () { self._overload = null; });
  };

  Player.prototype.mSwap = function (scene) {
    var self = this;
    var id = (scene.components || [])[0];
    var n = this.nodes[id];
    if (!n) return Promise.resolve();
    var inner = nodeInner(n);
    var techEl = n.querySelector(".st-tech");
    var half = this.clock.tween(300, function (k) {
      attr(inner, "transform", "scale(" + (1 - k).toFixed(3) + ",1)");
    }, easeInOutQuad);
    return half.then(function () {
      if (techEl) techEl.textContent = scene.detail || "";
      return self.clock.tween(300, function (k) {
        attr(inner, "transform", "scale(" + k.toFixed(3) + ",1)");
      }, easeOutBack);
    }).then(function () {
      attr(inner, "transform", "scale(1)");
      var cx = num(n, "data-cx"), cy = num(n, "data-cy");
      var w = num(n, "data-w"), h = num(n, "data-h");
      var tag = el("g");
      var tb = el("rect"), tt = el("text");
      attr(tb, "x", -17); attr(tb, "y", -9); attr(tb, "width", 34); attr(tb, "height", 18);
      attr(tb, "rx", 9); attr(tb, "fill", "#276B55");
      attr(tt, "font-family", "Helvetica, Arial, sans-serif"); attr(tt, "font-size", 10);
      attr(tt, "fill", "#FFFFFF"); attr(tt, "text-anchor", "middle"); attr(tt, "y", 3.4);
      tt.textContent = "new";
      tag.appendChild(tb); tag.appendChild(tt);
      attr(tag, "transform", "translate(" + (cx - w / 2 + 16) + "," + (cy - h / 2 - 2) + ")");
      attr(tag, "opacity", 0);
      self.fx.appendChild(tag);
      return self.fade(tag, 0, 1, 300);
    });
  };

  Player.prototype.mDrill = function (scene) {
    var self = this;
    var id = (scene.components || [])[0];
    var n = this.nodes[id];
    if (!n) return Promise.resolve();
    var parts = (scene.detail || "").split(";").map(function (s) { return s.trim(); })
      .filter(function (s) { return s.length; });
    var cx = num(n, "data-cx"), cy = num(n, "data-cy");
    var vb = this.vb0;

    var zoomTo = [cx - vb[2] * 0.26, cy - vb[3] * 0.30, vb[2] * 0.52, vb[3] * 0.60];
    var from = this.svg.getAttribute("viewBox").split(/\s+/).map(Number);
    var self2 = this;

    return this.dimAll(0.18, [id]).then(function () {
      return self.clock.tween(700, function (k) {
        var v = from.map(function (f, i) { return f + (zoomTo[i] - f) * k; });
        attr(self2.svg, "viewBox", v.map(function (x) { return x.toFixed(1); }).join(" "));
      }, easeInOutQuad);
    }).then(function () {
      var panel = el("g");
      self.fx.appendChild(panel);
      var pw = 184, ph = 22 + parts.length * 24;
      var px = cx + 100, py = cy - ph / 2;
      var bg = el("rect");
      attr(bg, "x", px); attr(bg, "y", py); attr(bg, "width", pw); attr(bg, "height", ph);
      attr(bg, "rx", 10); attr(bg, "fill", "#FFFFFF");
      attr(bg, "stroke", "#EE7159"); attr(bg, "stroke-width", 1.2);
      panel.appendChild(bg);
      attr(panel, "opacity", 0);
      self._drill = panel;
      return self.clock.tween(400, function (k) {
        attr(panel, "opacity", k.toFixed(3));
        attr(bg, "width", (pw * k).toFixed(1));
      }, easeOutBack).then(function () {
        var chain = Promise.resolve();
        parts.forEach(function (p, i) {
          chain = chain.then(function () {
            var g = el("g");
            var r = el("rect"), t = el("text"), ar = el("path");
            attr(r, "x", px + 30); attr(r, "y", py + 12 + i * 24);
            attr(r, "width", pw - 42); attr(r, "height", 18); attr(r, "rx", 9);
            attr(r, "fill", "#F5EFE6"); attr(r, "stroke", "#2E6F66"); attr(r, "stroke-width", 0.8);
            attr(t, "x", px + 38); attr(t, "y", py + 25 + i * 24);
            attr(t, "font-family", "Helvetica, Arial, sans-serif"); attr(t, "font-size", 10.5);
            attr(t, "fill", "#22403E");
            t.textContent = p;
            attr(ar, "d", "M " + (px + 12) + " " + (py + 21 + i * 24) +
                          " L " + (px + 27) + " " + (py + 21 + i * 24));
            attr(ar, "stroke", "#2E6F66"); attr(ar, "stroke-width", 1.4); attr(ar, "fill", "none");
            g.appendChild(ar); g.appendChild(r); g.appendChild(t);
            attr(g, "opacity", 0);
            panel.appendChild(g);
            return self.fade(g, 0, 1, 260);
          });
        });
        return chain;
      });
    }).then(function () {
      return self.clock.wait(500);
    }).then(function () {
      if (self._drill && self._drill.parentNode) self._drill.parentNode.removeChild(self._drill);
      self._drill = null;
      var cur = self2.svg.getAttribute("viewBox").split(/\s+/).map(Number);
      return self.clock.tween(600, function (k) {
        var v = cur.map(function (f, i) { return f + (vb[i] - f) * k; });
        attr(self2.svg, "viewBox", v.map(function (x) { return x.toFixed(1); }).join(" "));
      }, easeInOutQuad);
    }).then(function () { return self.undim(); });
  };

  Player.prototype.mResult = function (scene) {
    var self = this;
    this.showAll();
    attr(this.svg, "viewBox", this.vb0.join(" "));
    var jobs = [];
    // Every link carries one packet, in build order.
    var order = this.plan.build_order;
    var idx = [];
    for (var i = 0; i < this.links.length; i++) {
      idx.push({ i: i, r: order.indexOf(this.links[i].getAttribute("data-from")) });
    }
    idx.sort(function (a, b) { return a.r - b.r; });
    idx.forEach(function (o, k) {
      jobs.push(self.clock.wait(k * 120).then(function () {
        return self.packet({ link: o.i, rev: false,
                             to: self.links[o.i].getAttribute("data-to") }, null);
      }));
    });
    return Promise.all(jobs);
  };

  var MOVES = {
    build: "mBuild", flow: "mFlow", spotlight: "mSpotlight", overload: "mOverload",
    scale: "mScale", drill: "mDrill", swap: "mSwap", result: "mResult"
  };

  /* ------------------------------------------------------- the scene loop -- */
  Player.prototype.applyFinalState = function (upTo) {
    // Reduced motion, and the state a jump starts from: the full picture.
    this.showAll();
    attr(this.svg, "viewBox", this.vb0.join(" "));
  };

  Player.prototype.playFrom = function (start) {
    var self = this;
    this.reset();
    var tok = this.token;
    this.playing = true;
    if (start > 0) this.applyFinalState(start);

    var chain = Promise.resolve();
    for (var i = start; i < this.plan.scenes.length; i++) {
      (function (i) {
        chain = chain.then(function () {
          if (tok !== self.token) return Promise.reject("cancelled");
          var s = self.plan.scenes[i];
          self.caption(s.caption, s.detail && s.move !== "scale" && s.move !== "drill"
            ? s.detail : (s.move === "result" ? s.detail : ""));
          if (self.counterEl)
            self.counterEl.textContent = (i + 1) + " / " + self.plan.scenes.length;
          self.markList(i);
          if (self.reduced && !self._forcePlay) { self.applyFinalState(i); return; }
          return self[MOVES[s.move] || "mSpotlight"](s).then(function () {
            return self.clock.wait(s.hold);
          });
        });
      })(i);
    }
    return chain.then(function () {
      self.playing = false;
      self.markList(-1);
    }).catch(function () { /* cancelled */ });
  };

  Player.prototype.play = function () {
    this._forcePlay = true;
    return this.playFrom(0);
  };
  Player.prototype.pause = function () { this.playing = false; };
  Player.prototype.resume = function () { this.playing = true; };
  Player.prototype.setSpeed = function (s) { this.speed = s; };

  /* -------------------------------------------------------- the live loop -- */
  Player.prototype.startLoop = function () {
    var self = this, last = null;
    function frame(ts) {
      if (last === null) last = ts;
      var dt = Math.min(64, ts - last);
      last = ts;
      if (self.playing && !self.recording) self.clock.tick(dt * self.speed);
      global.requestAnimationFrame(frame);
    }
    global.requestAnimationFrame(frame);
  };

  /* ---------------------------------------------------------- recording --- */
  /* Three things that break a naive recorder, handled here:
     - serialising an SVG to an Image is ASYNCHRONOUS, so every frame awaits
       decode(); without it the canvas captures stale or blank frames;
     - a web font would not render inside the serialised image, so every text
       element in the SVG carries an inline system font stack;
     - any external reference taints the canvas and captureStream() then fails,
       which is why nothing in the SVG is fetched. */
  var FRAMES = {
    wide: { w: 1920, h: 1080, title: 0.102, caption: 0.176, foot: 0.043, lkey: "h" },
    li:   { w: 1080, h: 1350, title: 0.111, caption: 0.222, foot: 0.043, lkey: "v" }
  };

  Player.prototype.record = function (onDone, onProgress) {
    var self = this;
    // The export IS the framed preview. In App view there is no frame to
    // export, so fall back to Wide rather than recording a bare stage.
    if (this.frame === "app") this.setFrame("wide");
    var frameKey = this.frame;
    var F = FRAMES[frameKey] || FRAMES.wide;
    var titleH = Math.round(F.h * F.title);
    var capH = Math.round(F.h * F.caption);
    var footH = Math.round(F.h * F.foot);
    var C = this.cfg.frameColours || {};

    var cv = document.createElement("canvas");
    cv.width = F.w; cv.height = F.h;
    var ctx = cv.getContext("2d");

    var mimes = ["video/mp4", "video/webm;codecs=vp9", "video/webm"];
    var mime = null;
    for (var mi = 0; mi < mimes.length; mi++) {
      if (MediaRecorder.isTypeSupported(mimes[mi])) { mime = mimes[mi]; break; }
    }
    var stream = cv.captureStream(0);
    var track = stream.getVideoTracks()[0];
    var manual = !!(track && track.requestFrame);
    if (!manual) { stream = cv.captureStream(30); track = stream.getVideoTracks()[0]; }

    var rec;
    try {
      rec = mime ? new MediaRecorder(stream, { mimeType: mime, videoBitsPerSecond: 8e6 })
                 : new MediaRecorder(stream);
      mime = rec.mimeType || mime || "video/webm";
    } catch (e) {
      onDone(null, null, "This browser refused to start a recording.", frameKey);
      return;
    }

    var chunks = [];
    rec.ondataavailable = function (e) { if (e.data && e.data.size) chunks.push(e.data); };
    rec.onstop = function () {
      self.recording = false;
      self._forcePlay = false;
      onDone(new Blob(chunks, { type: mime }),
             mime.indexOf("mp4") >= 0 ? "mp4" : "webm", null, frameKey);
    };

    this.recording = true;
    this.reset();
    var tok = this.token;
    this._forcePlay = true;
    rec.start();

    var DT = 1000 / 30;
    var est = this.plan.scenes.reduce(function (a, sc) { return a + sc.hold + 2600; }, 0);
    var runner = this.playFrom(0);

    function paint() {
      var svgStr = new XMLSerializer().serializeToString(self.svg);
      var blob = new Blob([svgStr], { type: "image/svg+xml;charset=utf-8" });
      var url = URL.createObjectURL(blob);
      var img = new Image();
      img.src = url;
      // decode() is the whole point: serialising an SVG into an Image is
      // asynchronous, and without awaiting it the canvas captures blank or
      // stale frames.
      return img.decode().then(function () {
        ctx.fillStyle = C.stage || "#FDFAF4";
        ctx.fillRect(0, 0, F.w, F.h);

        ctx.fillStyle = C.band || "#224B4D";
        ctx.fillRect(0, 0, F.w, titleH);
        ctx.textBaseline = "middle";
        ctx.textAlign = "left";
        ctx.fillStyle = "#FFFFFF";
        ctx.font = "700 " + Math.round(titleH * 0.34) + "px Helvetica, Arial, sans-serif";
        ctx.fillText(self.plan.title, F.w * 0.025, titleH * 0.42);
        if (self.plan.subtitle) {
          ctx.fillStyle = C.bandSub || "#B0D4CC";
          ctx.font = Math.round(titleH * 0.20) + "px Helvetica, Arial, sans-serif";
          ctx.fillText(self.plan.subtitle, F.w * 0.025, titleH * 0.75);
        }

        var availH = F.h - titleH - capH - footH;
        var sw = num(self.svg, "data-w"), sh = num(self.svg, "data-h");
        var sc = Math.min((F.w * 0.94) / sw, (availH * 0.94) / sh);
        var dw = sw * sc, dh = sh * sc;
        ctx.drawImage(img, (F.w - dw) / 2, titleH + (availH - dh) / 2, dw, dh);
        URL.revokeObjectURL(url);

        // Caption band. Large type: it has to read on a phone with no sound.
        var cy0 = titleH + availH;
        ctx.fillStyle = C.band || "#224B4D";
        ctx.fillRect(0, cy0, F.w, capH);
        var fs = Math.round(F.w * (frameKey === "li" ? 0.041 : 0.021));
        ctx.fillStyle = C.bandSub || "#B0D4CC";
        ctx.font = "700 " + Math.round(fs * 0.60) + "px Helvetica, Arial, sans-serif";
        ctx.fillText(self.counterEl ? self.counterEl.textContent : "",
                     F.w * 0.025, cy0 + capH * 0.17);
        ctx.fillStyle = "#FFFFFF";
        ctx.font = "700 " + fs + "px Helvetica, Arial, sans-serif";
        wrapText(ctx, self.capEl ? self.capEl.textContent : "",
                 F.w * 0.025, cy0 + capH * 0.44, F.w * 0.95, fs * 1.24, 2);
        var det = self.detEl ? self.detEl.textContent : "";
        if (det) {
          ctx.fillStyle = C.detail || "#9A5F12";
          ctx.font = Math.round(fs * 0.70) + "px Helvetica, Arial, sans-serif";
          wrapText(ctx, det, F.w * 0.025, cy0 + capH * 0.84, F.w * 0.95, fs * 0.9, 1);
        }

        // Footer: the legend of the types that appear, and the site.
        var fy0 = F.h - footH;
        ctx.fillStyle = C.foot || "#FDFAF4";
        ctx.fillRect(0, fy0, F.w, footH);
        var lfs = Math.round(F.w * (frameKey === "li" ? 0.0175 : 0.0105));
        ctx.font = lfs + "px Helvetica, Arial, sans-serif";
        var lx = F.w * 0.02;
        (self.plan.types || []).forEach(function (t) {
          ctx.fillStyle = (self.cfg.typeColours || {})[t] || "#224B4D";
          ctx.fillRect(lx, fy0 + footH * 0.44, lfs * 1.8, lfs * 0.42);
          ctx.fillStyle = "#22403E";
          ctx.fillText(t, lx + lfs * 2.3, fy0 + footH * 0.52);
          lx += lfs * 2.3 + ctx.measureText(t).width + lfs * 1.4;
        });
        ctx.fillStyle = C.band || "#224B4D";
        ctx.font = "700 " + lfs + "px Helvetica, Arial, sans-serif";
        ctx.textAlign = "right";
        ctx.fillText("atera-analytics.co.uk", F.w * 0.98, fy0 + footH * 0.52);
        ctx.textAlign = "left";

        if (manual) track.requestFrame();
      }).catch(function () { URL.revokeObjectURL(url); });
    }

    function step(n) {
      if (tok !== self.token) { try { rec.stop(); } catch (e) {} return; }
      self.clock.tick(DT);
      return paint().then(function () {
        if (onProgress) onProgress(Math.round(n * DT / 1000), Math.round(est / 1000));
        // Stop once the story has run out of tweens, with a hard ceiling so a
        // stuck scene cannot record for ever.
        if (self.clock.tw.length === 0 && n * DT > est * 0.4) {
          try { rec.stop(); } catch (e) {}
          return;
        }
        if (n * DT > est * 2.4) { try { rec.stop(); } catch (e) {} return; }
        return step(n + 1);
      });
    }
    step(0);
    return runner;
  };

  function wrapText(ctx, text, x, y, maxW, lh, maxLines) {
    var words = (text || "").split(/\s+/), line = "", lines = [];
    for (var i = 0; i < words.length; i++) {
      var test = line ? line + " " + words[i] : words[i];
      if (ctx.measureText(test).width > maxW && line) { lines.push(line); line = words[i]; }
      else line = test;
    }
    if (line) lines.push(line);
    lines.slice(0, maxLines).forEach(function (l, i) { ctx.fillText(l, x, y + i * lh); });
  }

  /* ------------------------------------------------------------- wiring --- */
  global.MatresaStory = {
    players: {},
    init: function (cfg) {
      var p = new Player(cfg);
      this.players[cfg.rootId] = p;
      p.startLoop();
      var byId = function (s) { return document.getElementById(s); };
      var play = byId(cfg.playId), restart = byId(cfg.restartId),
          speed = byId(cfg.speedId), speedOut = byId(cfg.speedOutId),
          rec = byId(cfg.recordId),
          frameSel = byId(cfg.frameSelId), status = byId(cfg.statusId);

      var SPEEDS = cfg.speeds || [0.25, 0.5, 1, 2];

      /* The animation is opt-in. The diagram sits there as a correct static
         picture until someone asks for the story, which is both the
         accessibility position and the right default for a page people opened
         to read. The controls below the stage are the only affordance: the
         diagram itself is never covered. */
      function showStatic() {
        p.reset();
        p.showAll();                       // a correct picture, not a blank stage
        p.caption("Static view. Press Play to run the story.", "");
        if (play) play.textContent = "Play";
      }

      function start(from) {
        if (play) play.textContent = "Pause";
        p._forcePlay = true;               // an explicit click overrides reduced motion
        return p.playFrom(from || 0).then(function () {
          if (play) play.textContent = "Replay";
        });
      }
      p.onJump = function (i) { return start(i); };


      if (play) play.addEventListener("click", function () {
        if (p.playing) { p.pause(); play.textContent = "Resume"; return; }
        if (p.clock.tw.length) { p.resume(); play.textContent = "Pause"; return; }
        start(0);
      });
      if (restart) restart.addEventListener("click", showStatic);

      function applySpeed() {
        var i = Math.max(0, Math.min(SPEEDS.length - 1, parseInt(speed.value, 10) || 0));
        var v = SPEEDS[i];
        p.setSpeed(v);
        if (speedOut) speedOut.textContent = (v === 1 ? "1" : String(v)) + "\u00D7";
      }
      if (speed) {
        speed.addEventListener("input", applySpeed);
        speed.addEventListener("change", applySpeed);
        applySpeed();
      }

      if (frameSel) frameSel.addEventListener("change", function () {
        p.setFrame(frameSel.value);
        if (play) play.textContent = "Play";
        if (status) status.textContent = frameSel.value === "app" ? ""
          : (frameSel.value === "li"
              ? "LinkedIn 4:5 preview. Record exports exactly this."
              : "Wide 16:9 preview. Record exports exactly this.");
      });

      showStatic();
      if (rec) rec.addEventListener("click", function () {
        if (!global.MediaRecorder || !HTMLCanvasElement.prototype.captureStream) {
          if (status) status.textContent =
            "Video recording needs a recent Chrome, Edge or Firefox.";
          return;
        }
        // Recording always exports a real frame, so App view switches to Wide
        // first and the selector is kept in step with what is being recorded.
        if (p.frame === "app" && frameSel) frameSel.value = "wide";
        rec.disabled = true;
        p.record(function (blob, ext, err, usedFrame) {
          rec.disabled = false;
          if (play) play.textContent = "Play";
          if (err || !blob) {
            if (status) status.textContent = err || "Recording failed.";
            return;
          }
          var a = document.createElement("a");
          a.href = URL.createObjectURL(blob);
          a.download = cfg.rootId.replace(/^st_/, "") +
            (usedFrame === "li" ? "_linkedin_4x5." : "_wide_16x9.") + ext;
          a.click();
          if (status) status.textContent = ext === "webm"
            ? "Saved as WebM at " + (usedFrame === "li" ? "1080x1350" : "1920x1080") +
              ". LinkedIn may need it converted to MP4."
            : "Saved as MP4 at " + (usedFrame === "li" ? "1080x1350." : "1920x1080.");
        }, function (sec, est) {
          if (status) status.textContent = "\u25CF Recording " +
            (p.frame === "li" ? "LinkedIn 4:5" : "Wide 16:9") + ": " + sec +
            " s of about " + est + " s \u2013 keep this tab open";
        });
      });
      return p;
    }
  };
})(window);
