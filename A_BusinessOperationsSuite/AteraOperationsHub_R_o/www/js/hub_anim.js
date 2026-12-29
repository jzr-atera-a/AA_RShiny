/* =====================================================================================================================
   www/js/hub_anim.js  (1.4.32)  -  "Animate" for every diagram that has a flow to show
   Rules: claude/GUIDE_Animated_Story_Diagrams.md (meaning first: nothing moves without a reason).
   - Optional: a small "Animate" button above the diagram; nothing moves until it is pressed.
   - Speed slider with four stops: 0.25x, 0.5x, 1x, 2x (one clock drives everything, so pause and speed are exact).
   - Three kinds, chosen from the diagram itself:
       steps  : the renderer marked its content in story order (data-anim-step on groups, one caption per step in
                data-anim-caps on the <svg>). Each step is revealed in order with its caption, earlier steps stay
                visible but quieter, its arrows draw themselves and carry packets; at the end everything flows together.
       flow   : any other diagram with arrows (marker-end / marker-start, or data-anim-flow="1"): the picture is
                revealed in reading order, then every arrow carries packets from source to target, in reading order,
                at one constant on-screen speed, in the arrow's own colour. Explanatory pointers opt out with
                data-anim-flow="0".
       reveal : charts with no arrows (data-anim="reveal"): drawn in reading order, once.
   - Saved HTML pages carry this engine (www/js/bos_save.js), so the button works offline too.
   ===================================================================================================================== */
window.HubAnimFactory = function () {
  var SPEEDS = [0.25, 0.5, 1, 2], NS = "http://www.w3.org/2000/svg", live = [], raf = 0, lastTs = 0;
  var CSS = ".ha-bar{display:flex;flex-wrap:wrap;align-items:center;gap:8px;margin:2px 0 4px;font:12.5px 'Segoe UI',Helvetica,Arial,sans-serif;color:#002C3C}" +
    ".ha-bar button{border:1px solid #9CC9C4;background:#F4FAF9;color:#00695C;border-radius:14px;padding:2px 11px;font-weight:700;font-size:12px;cursor:pointer;line-height:18px}" +
    ".ha-bar .ha-lab{background:#E1F2EF;color:#00635D;border:1px solid #B9DEDA;border-radius:10px;padding:2px 9px;font-weight:600;font-size:11.5px}.ha-bar.run .ha-lab{display:none}" +
    ".ha-bar button:hover{background:#E1F2EF}.ha-bar .ha-on{display:none;align-items:center;gap:8px;flex-wrap:wrap}.ha-bar.run .ha-on{display:flex}.ha-bar.run .ha-go{display:none}" +
    ".ha-bar input[type=range]{width:110px;accent-color:#008A82;vertical-align:middle}.ha-bar .ha-sp{min-width:34px;font-weight:700}" +
    ".ha-bar .ha-cap{flex:1 1 260px;font-weight:700;color:#002C3C;font-size:13.5px}.ha-bar .ha-n{color:#008A82;font-weight:800;margin-right:6px;font-size:11.5px}" +
    ".ha-bar .ha-recl{display:inline-flex;align-items:center;gap:4px;font-weight:700;color:#C0392B;font-size:12px;cursor:pointer}.ha-bar.rec .ha-recl{animation:ha-blink 1s infinite}@keyframes ha-blink{50%{opacity:.35}}" +
    ".ha-bar.run{position:sticky;top:0;z-index:30;background:#fff;box-shadow:0 2px 6px rgba(0,44,60,.12);padding:3px 4px;border-radius:8px}" +
    "@media print{.ha-bar{display:none}}";
  function css() { if (document.getElementById("ha-css")) return; var s = document.createElement("style"); s.id = "ha-css"; s.textContent = CSS; document.head.appendChild(s); }
  function el(t, a, p) { var e = document.createElementNS(NS, t); for (var k in a) e.setAttribute(k, a[k]); if (p) p.appendChild(e); return e; }
  function vb(svg) { var v = (svg.getAttribute("viewBox") || "").split(/[ ,]+/).map(Number); if (v.length === 4 && v[2] > 0) return v;
    var b = svg.getBBox ? svg.getBBox() : {x: 0, y: 0, width: 600, height: 400}; return [b.x, b.y, b.width || 600, b.height || 400]; }
  function conns(root) {
    return [].filter.call(root.querySelectorAll("path,line,polyline"), function (e) {
      if (e.closest("marker,defs,.ha-fx,.td-stepbadge")) return false;
      var f = e.getAttribute("data-anim-flow"); if (f === "0") return false; if (f === "1") return true;
      return e.hasAttribute("marker-end") || e.hasAttribute("marker-start");
    });
  }
  function kind(svg) {
    if (svg.closest(".tds-stage,[data-anim-off],.ha-skip") || svg.classList.contains("main-svg")) return null;
    // 1.4.45: a technical design is played by its own Animation section in the app; where that section is not there (the
    // saved HTML), the design gets the standard Play + Speed bar like every other diagram
    if (svg.classList.contains("td-svg")) { var host = svg.closest(".export-capture-target") || document; if (host.querySelector(".tds") && !svg.querySelector("[data-anim-step]")) return null; }   /* 1.4.62: an advanced architecture plays its own story on the drawing */
    var v = vb(svg); if (v[2] < 260 && (svg.clientWidth || 0) < 260) { if ((svg.clientWidth || 0) > 0 || v[2] > 0) svg.__haNo = true; return null; }
    if (svg.querySelector("[data-mm-id]")) return "tree";   // 1.4.49: a mind map opens node by node
    if (svg.querySelector("[data-anim-step]")) return "steps";
    if (conns(svg).length >= 2) return "flow";
    svg.__haNo = true;   // 1.4.34: nothing with a real order or flow - no button (the left-to-right curtain is gone)
    return null;
  }
  // ---- one clock per diagram ----
  function tween(S, ms, fn, ease) { return new Promise(function (res) { S.tw.push({t0: S.clock, d: Math.max(1, ms), fn: fn, e: ease || function (k) { return k; }, res: res}); }); }
  function wait(S, ms) { return tween(S, ms, null); }
  function io(k) { return k < .5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2; }
  function tick(S, dt) { S.clock += dt; var a = S.tw.slice(); for (var i = 0; i < a.length; i++) { var x = a[i], k = Math.min(1, (S.clock - x.t0) / x.d);
    if (x.fn) x.fn(x.e(k)); if (k >= 1) { var j = S.tw.indexOf(x); if (j >= 0) S.tw.splice(j, 1); x.res(); } } if (S.loop) S.loop(S.clock); }
  function frame(ts) { var dt = Math.min(100, ts - (lastTs || ts)); lastTs = ts;
    live = live.filter(function (S) { if (S.root && S.root.isConnected) return true; S.run = (S.run || 0) + 1; S.running = false; S.loop = null; S.tw = []; return false; });
    live.forEach(function (S) { if (S.running && !S.paused && !S.rec) tick(S, dt * S.speed); });   /* a recording drives its own clock */ raf = live.some(function (S) { return S.running; }) ? requestAnimationFrame(frame) : 0; if (!raf) lastTs = 0; }
  function kick() { if (!raf) { lastTs = 0; raf = requestAnimationFrame(frame); } }
  // ---- geometry of an arrow: from its source to its target ----
  function geom(e) {
    var L = 0; try { L = e.getTotalLength(); } catch (x) {} if (!(L > 4)) return null;
    var rev = !e.hasAttribute("marker-end") && e.hasAttribute("marker-start");
    var col = e.getAttribute("data-anim-col") || e.getAttribute("stroke"); if (!col || col === "none" || /^url/.test(col)) { try { col = getComputedStyle(e).stroke; } catch (x) {} }
    if (!col || col === "none" || /^url/.test(col)) col = "#008A82";
    var p0 = e.getPointAtLength(rev ? L : 0);
    return {e: e, L: L, rev: rev, col: col, r: +e.getAttribute("data-anim-r") || 0, x0: p0.x, y0: p0.y, at: function (k) { return e.getPointAtLength(rev ? L * (1 - k) : L * k); }};
  }
  function order(gs, v) { var wide = v[2] >= v[3]; return gs.sort(function (a, b) { return wide ? (a.x0 - b.x0) || (a.y0 - b.y0) : (a.y0 - b.y0) || (a.x0 - b.x0); }); }
  // ---- remembering and restoring what the animation touches ----
  function setOp(S, e, o) { if (!S.saved.has(e)) S.saved.set(e, {o: e.getAttribute("opacity")}); e.setAttribute("opacity", o); }
  function restore(S) {
    if (S.drawSaved) S.drawSaved = null;
    S.saved.forEach(function (v, e) { if (v.o == null) e.removeAttribute("opacity"); else e.setAttribute("opacity", v.o);
      if ("dash" in v) { if (v.dash == null) e.removeAttribute("stroke-dasharray"); else e.setAttribute("stroke-dasharray", v.dash); e.removeAttribute("stroke-dashoffset");
        if (v.me) e.setAttribute("marker-end", v.me); if (v.ms) e.setAttribute("marker-start", v.ms); } });
    if (S.tsaved) { S.tsaved.forEach(function (v, e) { e.style.opacity = v.op || ""; if (v.c) { if (v.fill == null) v.c.removeAttribute("fill"); else v.c.setAttribute("fill", v.fill); } }); S.tsaved = null; }
    S.saved = new Map(); if (S.fx) S.fx.remove(); S.fx = null; if (S.cover) S.cover.remove(); S.cover = null;
  }
  function drawIn(S, g, ms) {
    var e = g.e, L = g.L; if (!S.saved.has(e)) S.saved.set(e, {o: e.getAttribute("opacity")});
    var v = S.saved.get(e); v.dash = e.getAttribute("stroke-dasharray"); v.me = e.getAttribute("marker-end"); v.ms = e.getAttribute("marker-start");
    e.removeAttribute("marker-end"); e.removeAttribute("marker-start"); e.setAttribute("stroke-dasharray", L + " " + L); e.setAttribute("stroke-dashoffset", g.rev ? -L : L);
    return tween(S, ms, function (k) { e.setAttribute("stroke-dashoffset", ((g.rev ? -1 : 1) * L * (1 - k)).toFixed(1)); }).then(function () {
      if (v.dash == null) e.removeAttribute("stroke-dasharray"); else e.setAttribute("stroke-dasharray", v.dash); e.removeAttribute("stroke-dashoffset");
      if (v.me) e.setAttribute("marker-end", v.me); if (v.ms) e.setAttribute("marker-start", v.ms); delete v.dash; });
  }
  function dot(S, g) { return el("circle", {r: g.r || S.r, fill: g.col, stroke: "#fff", "stroke-width": Math.max(1.2, S.r / 3.2), "pointer-events": "none"}, S.fx); }
  function send(S, g) { var c = dot(S, g); return tween(S, g.L / S.spd * 1000, function (k) { var p = g.at(k); c.setAttribute("cx", p.x.toFixed(1)); c.setAttribute("cy", p.y.toFixed(1)); }).then(function () { c.remove(); }); }
  // every arrow keeps sending packets, phase by reading order (stateless: the picture depends only on the clock)
  function flowRounds(S, gs, rounds, my) {
    var P = 2600, D = 0; gs.forEach(function (g) { D = Math.max(D, g.L / S.spd * 1000); });
    flowLoop(S, gs, S.clock);
    return wait(S, P * (rounds - 1) + P * .8 + D + 200).then(function () { if (my !== S.run) return; S.loop = null; finish(S); });
  }
  function flowLoop(S, gs, t0) {
    var P = 2600, pool = gs.map(function () { return []; });
    S.loop = function (t) { gs.forEach(function (g, i) { var ph = t0 + (i / Math.max(1, gs.length)) * P * .8, D = g.L / S.spd * 1000, used = 0;
      if (t >= ph) for (var n = Math.floor((t - ph) / P); n >= 0; n--) { var a = t - ph - n * P; if (a > D) break; if (a < 0) continue;
        var c = pool[i][used] || (pool[i][used] = dot(S, g)); var p = g.at(a / D); c.setAttribute("cx", p.x.toFixed(1)); c.setAttribute("cy", p.y.toFixed(1)); c.setAttribute("visibility", "visible"); used++; }
      for (var u = used; u < pool[i].length; u++) pool[i][u].setAttribute("visibility", "hidden"); }); };
  }
  function wipe(S, v, ms) {
    var wide = v[2] >= v[3], c = el("rect", {x: v[0] - 2, y: v[1] - 2, width: v[2] + 4, height: v[3] + 4, fill: "#FFFFFF", "pointer-events": "none"}, S.svg); S.cover = c;
    return tween(S, ms, function (k) { if (wide) { c.setAttribute("x", (v[0] - 2 + (v[2] + 4) * k).toFixed(1)); c.setAttribute("width", ((v[2] + 4) * (1 - k)).toFixed(1)); }
      else { c.setAttribute("y", (v[1] - 2 + (v[3] + 4) * k).toFixed(1)); c.setAttribute("height", ((v[3] + 4) * (1 - k)).toFixed(1)); } }, io).then(function () { c.remove(); S.cover = null; });
  }
  function caption(S, n, text) { S.capN.textContent = n || ""; S.capT.textContent = text || ""; }
  function words(t) { return String(t || "").split(/\s+/).length; }
  // ---- the three kinds ----
  function runSteps(S, my) {
    var svg = S.svg, v = vb(svg), caps = []; try { caps = JSON.parse(svg.getAttribute("data-anim-caps") || "[]"); } catch (x) {}
    var els = [].slice.call(svg.querySelectorAll("[data-anim-step]")).filter(function (e) { return !e.parentNode.closest("[data-anim-step]"); });
    var ks = []; els.forEach(function (e) { var k = +e.getAttribute("data-anim-step"); if (ks.indexOf(k) < 0) ks.push(k); }); ks.sort(function (a, b) { return a - b; });
    els.forEach(function (e) { setOp(S, e, 0); });
    var all = [], chain = Promise.resolve();
    ks.forEach(function (k, idx) {
      chain = chain.then(function () {
        if (my !== S.run) throw "stop";
        caption(S, "STEP " + (idx + 1) + " / " + ks.length, caps[idx] || "");
        var mine = els.filter(function (e) { return +e.getAttribute("data-anim-step") === k; }), before = els.filter(function (e) { return +e.getAttribute("data-anim-step") < k; });
        var gs = order(mine.reduce(function (a, e) { return a.concat(e.matches("path,line,polyline") ? conns(e.parentNode).filter(function (c) { return c === e; }) : conns(e)); }, []).map(geom).filter(Boolean), v);
        all = all.concat(gs);
        var fade = tween(S, 500, function (t) { mine.forEach(function (e) { e.setAttribute("opacity", t.toFixed(3)); }); before.forEach(function (e) { e.setAttribute("opacity", (1 - .5 * t).toFixed(3)); }); }, io);
        try { var bh = svg.getBoundingClientRect().height; if (!S.seeking && bh > window.innerHeight * 1.2 && mine[0]) { var r0 = mine[0].getBoundingClientRect(); if (r0.top < 60 || r0.bottom > window.innerHeight) mine[0].scrollIntoView({behavior: "smooth", block: "center"}); } } catch (x) {}
        var items = []; mine.forEach(function (e) { [].forEach.call(e.querySelectorAll("[data-anim-items]"), function (w) { [].forEach.call(w.children, function (c) { if (!/^(defs|title|style)$/i.test(c.tagName)) items.push(c); }); }); });
        if (items.length > 40) items = [];   // too many small parts: show the block at once
        items.forEach(function (c) { setOp(S, c, 0); });
        if (items.length) fade = fade.then(function () { var each = Math.max(120, Math.min(420, 2600 / items.length)), c0 = Promise.resolve();
          items.forEach(function (c) { c0 = c0.then(function () { return tween(S, each, function (t) { c.setAttribute("opacity", t.toFixed(3)); }); }); }); return c0; });
        return fade.then(function () { return Promise.all(gs.map(function (g) { return drawIn(S, g, 550); })); })
          .then(function () { return Promise.all(gs.map(function (g) { return Promise.all([0, 1, 2].map(function (d) { return wait(S, d * 320).then(function () { return send(S, g); }); })); })); })
          .then(function () { return wait(S, 900 + 55 * words(caps[idx])); });
      });
    });
    return chain.then(function () { if (my !== S.run) throw "stop";
      return tween(S, 500, function (t) { els.forEach(function (e) { e.setAttribute("opacity", Math.max(+e.getAttribute("opacity"), .5 + .5 * t).toFixed(3)); });
        S.saved.forEach(function (v, e) { if (els.indexOf(e) < 0 && e.getAttribute("opacity") !== null && +e.getAttribute("opacity") < 1) e.setAttribute("opacity", Math.max(+e.getAttribute("opacity"), t).toFixed(3)); }); }); })
      .then(function () { if (my !== S.run) return; caption(S, "ALL TOGETHER", all.length ? "Every step at once" : (caps[caps.length - 1] || ""));
        if (all.length) return flowRounds(S, all, 2, my); finish(S); });
  }
  function runFlow(S, my) {
    var v = vb(S.svg), gs = order(conns(S.svg).map(geom).filter(Boolean), v);
    caption(S, "", "The arrows, in reading order");
    var c = Promise.resolve(); gs.forEach(function (g, i) { c = c.then(function () { if (my !== S.run) throw "stop"; return drawIn(S, g, Math.max(250, 1600 / Math.max(1, gs.length))); }); });
    return c.then(function () { if (my !== S.run) return;
      caption(S, "", "Each dot follows an arrow from its source to its target"); return flowRounds(S, gs, 3, my); });
  }
  // 1.4.49 mind map (owner 26 Dec 2026): the whole map starts closed on its central idea; each node is opened in reading
  // order, branch by branch (top to bottom, depth first); a dot runs down each branch line and the node it reaches appears.
  // The cross-links come last. Works on the live map and on the saved HTML copy (it only uses the data-mm-* marks).
  function runTree(S, my) {
    var svg = S.svg, nodes = [].slice.call(svg.querySelectorAll("[data-mm-id]")), kids = {}, root = null, link = {};
    nodes.forEach(function (n) { var p = n.getAttribute("data-mm-parent") || ""; if (!p) { if (!root) root = n; } else (kids[p] = kids[p] || []).push(n); });
    [].forEach.call(svg.querySelectorAll("[data-mm-t]"), function (e) { link[e.getAttribute("data-mm-t")] = e; });
    var cross = [].slice.call(svg.querySelectorAll("[data-mm-cross]"));
    if (!root) return runFlow(S, my);
    if (!S.tsaved) S.tsaved = new Map();
    function sop(e, o) { if (!S.tsaved.has(e)) { var c = e.querySelector && e.querySelector(":scope > circle"); S.tsaved.set(e, {op: e.style.opacity, c: c, fill: c ? c.getAttribute("fill") : null}); } e.style.opacity = o; }
    function circ(n) { var v = S.tsaved.get(n); return v && v.c; }
    function ty(n) { var m = /translate\(\s*([-\d.e]+)[\s,]+([-\d.e]+)/.exec(n.getAttribute("transform") || ""); return m ? +m[2] : 0; }
    function label(n) { var t = n.querySelector("text"); return t ? t.textContent : ""; }
    nodes.forEach(function (n) { sop(n, n === root ? 1 : 0); var c = circ(n); if (c && kids[n.getAttribute("data-mm-id")]) c.setAttribute("fill", c.getAttribute("stroke") || "#008A82"); });
    Object.keys(link).forEach(function (k) { sop(link[k], 0); }); cross.forEach(function (e) { sop(e, 0); });
    function grow(e) { var g = geom(e); e.style.opacity = 1; if (!g) return Promise.resolve(); var ms = g.L / S.spd * 1000; return Promise.all([drawIn(S, g, ms), send(S, g)]); }
    function open(n) {
      if (my !== S.run) return Promise.reject("stop");
      var ch = (kids[n.getAttribute("data-mm-id")] || []).slice().sort(function (a, b) { return ty(a) - ty(b); });
      if (!ch.length) return Promise.resolve();
      caption(S, "", "Opening: " + label(n)); var c = circ(n); if (c) c.setAttribute("fill", "#fff");
      return Promise.all(ch.map(function (k) { var e = link[k.getAttribute("data-mm-id")];
          return (e ? grow(e) : Promise.resolve()).then(function () { return tween(S, 320, function (t) { k.style.opacity = t.toFixed(3); }, io); }); }))
        .then(function () { return wait(S, 260); })
        .then(function () { var c0 = Promise.resolve(); ch.forEach(function (k) { c0 = c0.then(function () { return open(k); }); }); return c0; });
    }
    return open(root).then(function () { if (my !== S.run) return;
      if (!cross.length) return;
      caption(S, "", "Cross-links between branches"); return Promise.all(cross.map(grow)); })
      .then(function () { return wait(S, 700); }).then(function () { if (my === S.run) finish(S); });
  }
  function runReveal(S, my) { var v = vb(S.svg); caption(S, "", "Built in reading order");
    return wipe(S, v, 1800).then(function () { if (my === S.run) finish(S); }); }
  function finish(S) { S.running = false; S.loop = null; S.bar.classList.remove("run"); S.go.innerHTML = "&#9654; Replay"; restore(S); if (S.kind === "recipe") hrestore(S); }
  function start(S) {
    [].forEach.call(S.bar.querySelectorAll(".ha-open"), function (x) { x.remove(); });
    stop(S); S.run = (S.run || 0) + 1; var my = S.run, v = S.svg ? vb(S.svg) : [0, 0, 1, 1];
    if (S.kind !== "recipe") {
      S.fx = el("g", {"class": "ha-fx", "pointer-events": "none", "data-html2canvas-ignore": "true"}, S.svg);
      S.r = Math.max(3.5, Math.min(9, v[2] / 170));
      S.spd = 130 * v[2] / Math.max(1, S.svg.getBoundingClientRect().width || v[2]);   // svg units per second for 130 screen px/s
    }
    S.clock = 0; S.tw = []; S.loop = null; S.running = true; S.paused = false; S.pause.textContent = "Pause";
    S.bar.classList.add("run"); if (live.indexOf(S) < 0) live.push(S); kick();
    (S.kind === "recipe" ? runRecipe : S.kind === "tree" ? runTree : S.kind === "steps" ? runSteps : S.kind === "flow" ? runFlow : runReveal)(S, my).catch(function () {});
  }
  function stop(S) { S.run = (S.run || 0) + 1; S.running = false; S.loop = null; S.tw = []; S.bar.classList.remove("run"); S.go.innerHTML = "&#9654; Play"; restore(S); if (S.kind === "recipe") hrestore(S); }
  // =================================================================================================================
  // 1.4.45 Record video (in the app only, owner 25 Dec 2026): tick "Record video", press Play: every frame is drawn from
  // the animation's own clock (30 per second, at the chosen speed) into a video, which is saved in the same folder as the
  // HTML, PDF and PNG of this visual. MP4 where the browser can make it; otherwise WebM, which the app turns into MP4.
  // =================================================================================================================
  function inApp() { return !!(window.Shiny && window.bosSaveVideo) && !document.querySelector(".bos-ctl"); }
  function xmlText(t) { return String(t).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }
  function usedCss(root) {   // the page's style rules that apply inside this visual (fonts from the system)
    var out = [];
    function keep(r) { if (r.selectorText) { try { return !!(root.matches(r.selectorText) || root.querySelector(r.selectorText)); } catch (e) { return false; } }
      if (r.cssRules && /^@media/i.test(r.cssText)) return [].some.call(r.cssRules, keep); return false; }
    [].forEach.call(document.styleSheets, function (sh) { var rs; try { rs = sh.cssRules; } catch (e) { return; } [].forEach.call(rs || [], function (r) { if (keep(r)) out.push(r.cssText); }); });
    return out.join("\n");
  }
  // the visual's ancestors (their classes only), so rules such as ".bns-scope .diagram-card" still apply in the frame
  function wrapIn(root, html) { var open = "", close = "";
    for (var a = root.parentElement; a && a !== document.documentElement; a = a.parentElement) {
      var c = typeof a.className === "string" ? a.className : ""; open = '<div class="' + xmlText(c).replace(/"/g, "&quot;") + '" style="display:block;margin:0;padding:0;border:0;width:auto;height:auto;max-width:none;background:none;box-shadow:none;position:static;overflow:visible">' + open; close += "</div>"; }
    return open + html + close; }
  function frameImage(S) {
    var str, w, h;
    if (S.svg) { var r = S.svg.getBoundingClientRect(); w = Math.max(1, Math.ceil(r.width)); h = Math.max(1, Math.ceil(r.height));
      var c = S.svg.cloneNode(true); c.setAttribute("width", w); c.setAttribute("height", h); if (!c.getAttribute("xmlns")) c.setAttribute("xmlns", NS);
      str = new XMLSerializer().serializeToString(c); }
    else { var rr = S.root.getBoundingClientRect(), bh = S.bar.getBoundingClientRect().height + 6; w = Math.max(1, Math.ceil(rr.width)); h = Math.max(1, Math.ceil(rr.height - bh));
      var cl = S.root.cloneNode(true); [].forEach.call(cl.querySelectorAll(".ha-bar"), function (b) { b.remove(); });
      var cs = getComputedStyle(S.root);
      str = '<svg xmlns="http://www.w3.org/2000/svg" width="' + w + '" height="' + h + '"><foreignObject x="0" y="0" width="' + w + '" height="' + h + '">' +
        '<div xmlns="http://www.w3.org/1999/xhtml" style="width:' + w + 'px;background:#fff;font-family:' + xmlText(cs.fontFamily).replace(/"/g, "'") + ';font-size:' + cs.fontSize + ';color:' + cs.color + ';">' +
        '<style>' + xmlText(S.css || "") + '</style>' + wrapIn(S.root, new XMLSerializer().serializeToString(cl)) + '</div></foreignObject></svg>'; }
    return new Promise(function (res) { var img = new Image(); img.onload = function () { res({img: img, w: w, h: h}); }; img.onerror = function () { res(null); };
      img.src = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(str); });
  }
  function wrapLines(ctx, text, maxW, n) { var w = String(text || "").split(/\s+/), line = "", out = [];
    for (var i = 0; i < w.length; i++) { var t = line ? line + " " + w[i] : w[i]; if (ctx.measureText(t).width > maxW && line) { out.push(line); line = w[i]; if (out.length >= n) return out; } else line = t; }
    if (line && out.length < n) out.push(line); return out; }
  function record(S) {
    var say = function (t) { caption(S, "", t); };
    if (!window.MediaRecorder || !HTMLCanvasElement.prototype.captureStream) { say("This browser cannot record video - use Chrome or Edge."); return; }
    var tgt = S.root.closest(".export-capture-target"); if (!tgt || !tgt.id) { say("This visual has no save folder - save it once with the Save bar, then record."); return; }
    if (!S.svg) S.css = usedCss(S.root);
    start(S); S.rec = true; S.seeking = true; S.bar.classList.add("rec");
    var cv = null, ctx = null, rec = null, track = null, chunks = [], mime = "", f = 0, t0 = 0, tail = 36, cb = 0, sc = 1;
    function setup(fr) {
      sc = Math.min(2, 1920 / fr.w); var W = Math.round(fr.w * sc / 2) * 2, Hp = Math.round(fr.h * sc / 2) * 2; cb = Math.max(96, Math.round(W * .07 / 2) * 2);
      cv = document.createElement("canvas"); cv.width = W; cv.height = Hp + cb; ctx = cv.getContext("2d");
      var stream = cv.captureStream(0); track = stream.getVideoTracks()[0];
      mime = ["video/mp4;codecs=avc1", "video/mp4", "video/webm;codecs=vp9", "video/webm"].filter(function (t) { return MediaRecorder.isTypeSupported(t); })[0] || "";
      rec = new MediaRecorder(stream, mime ? {mimeType: mime, videoBitsPerSecond: 6000000} : {});
      rec.ondataavailable = function (e) { if (e.data && e.data.size) chunks.push(e.data); };
      rec.onstop = function () { S.rec = false; S.seeking = false; S.bar.classList.remove("rec");
        var ext = /mp4/.test(mime) ? "mp4" : "webm", blob = new Blob(chunks, {type: mime || "video/webm"});
        say("Saving the video in the folder of this visual...");
        window.bosSaveVideo(tgt.id, blob, ext, function (t, open) { say(t); if (open) { var sp = document.createElement("span"); sp.className = "ha-open"; sp.innerHTML = open; S.capT.parentNode.appendChild(sp); } }); };
      rec.start(); t0 = performance.now();
    }
    function draw(fr) { var W = cv.width, H = cv.height - cb; ctx.fillStyle = "#fff"; ctx.fillRect(0, 0, cv.width, cv.height);
      if (fr) ctx.drawImage(fr.img, 0, 0, W, H);
      ctx.fillStyle = "#F4FAF9"; ctx.fillRect(0, H, W, cb); ctx.fillStyle = "#D5E3E2"; ctx.fillRect(0, H, W, 2);
      var fs = Math.round(cb * .22); ctx.textBaseline = "top";
      ctx.fillStyle = "#008A82"; ctx.font = "800 " + Math.round(fs * .75) + "px Segoe UI, Helvetica, Arial, sans-serif"; ctx.fillText(S.capN.textContent || "", W * .03, H + cb * .12);
      ctx.fillStyle = "#002C3C"; ctx.font = "700 " + fs + "px Segoe UI, Helvetica, Arial, sans-serif";
      wrapLines(ctx, S.capT.textContent, W * .94, 2).forEach(function (l, i) { ctx.fillText(l, W * .03, H + cb * .36 + i * fs * 1.2); });
      ctx.fillStyle = "#008A82"; ctx.font = Math.round(fs * .6) + "px Segoe UI, Helvetica, Arial, sans-serif"; ctx.textAlign = "right"; ctx.fillText("atera-analytics.co.uk", W * .97, H + cb * .12); ctx.textAlign = "left"; }
    (function next() {
      frameImage(S).then(function (fr) {
        if (!cv) { if (!fr) { S.rec = false; S.seeking = false; S.bar.classList.remove("rec"); stop(S); say("The video could not be made from this visual."); return; } setup(fr); }
        draw(fr); if (track && track.requestFrame) track.requestFrame(); f++;
        var due = t0 + f * 1000 / 30; return new Promise(function (r) { setTimeout(r, Math.max(0, due - performance.now())); }).then(function () {
          if (!S.running) tail--; if (tail <= 0) { setTimeout(function () { rec.stop(); }, 250); return; }
          if (S.running) tick(S, 1000 / 30 * S.speed); next(); });
      });
    })();
  }
  function makeBar() {
    var bar = document.createElement("div"); bar.className = "ha-bar"; bar.setAttribute("data-html2canvas-ignore", "true"); bar.setAttribute("data-bos-skip", "1");
    bar.innerHTML = '<span class="ha-lab"></span><button type="button" class="ha-go" title="Play the animation">&#9654; Play</button>' +
      '<span class="ha-on"><button type="button" class="ha-pause">Pause</button><button type="button" class="ha-stop">Stop</button>' +
      '<label>Speed <input type="range" class="ha-speed" min="0" max="3" step="1" value="2"></label><span class="ha-sp">1x</span></span>' +
      '<span class="ha-cap"><span class="ha-n"></span><span class="ha-t"></span></span>';
    return bar;
  }
  function state(root, bar, k) {
    var S = {svg: root.tagName.toLowerCase() === "svg" ? root : null, root: root, kind: k, bar: bar, go: bar.querySelector(".ha-go"), pause: bar.querySelector(".ha-pause"),
             capN: bar.querySelector(".ha-n"), capT: bar.querySelector(".ha-t"), speed: 1, saved: new Map(), tw: [], clock: 0};
    root.__ha = S;
    var lab = bar.querySelector(".ha-lab"); if (lab) lab.textContent = k === "tree" ? "Animation available: the map opens node by node" : k === "flow" ? "Animation available: arrow flow" : "Animation available: step by step";
    var spd = bar.querySelector(".ha-speed").parentNode, sp0 = bar.querySelector(".ha-sp"), on = bar.querySelector(".ha-on");
    bar.insertBefore(sp0, on); bar.insertBefore(spd, sp0);   // the speed is chosen before Play (1.4.45 in the app; 1.4.46 in saved pages too: Play + Speed)
    if (inApp()) {   // 1.4.45: in the app the video can be recorded
      var rl = document.createElement("label"); rl.className = "ha-recl"; rl.title = "Tick, then press Play: the animation is recorded and saved as a video in the same folder as the HTML, PDF and PNG";
      rl.innerHTML = '<input type="checkbox" class="ha-rec"> &#9679; Record video'; bar.insertBefore(rl, on);
    }
    S.go.addEventListener("click", function () { if (S.rec) return; var rc = bar.querySelector(".ha-rec"); if (rc && rc.checked) record(S); else start(S); });
    bar.querySelector(".ha-stop").addEventListener("click", function () { if (S.rec) return; stop(S); caption(S, "", ""); });
    S.pause.addEventListener("click", function () { S.paused = !S.paused; S.pause.textContent = S.paused ? "Continue" : "Pause"; kick(); });
    var sl = bar.querySelector(".ha-speed"), lab = bar.querySelector(".ha-sp");
    var ds = root.closest("[data-anim-speed]"), d0 = ds ? SPEEDS.indexOf(+ds.getAttribute("data-anim-speed")) : -1;   // the speed saved with the diagram
    if (d0 >= 0) { S.speed = SPEEDS[d0]; sl.value = d0; lab.textContent = S.speed + "x"; }
    sl.addEventListener("input", function () { S.speed = SPEEDS[+sl.value] || 1; lab.textContent = S.speed + "x"; });
    return S;
  }
  // 1.4.46 (owner, 25 Dec 2026: Play + Speed missing in Edge and Firefox): a saved page carries the bar as plain HTML, so it shows
  // in every browser even before (or without) this script; the script then wires that same bar instead of drawing a new one.
  function fixed(b) { if (!b || !b.classList || !b.classList.contains("ha-static")) return null; var n = makeBar(); b.parentNode.replaceChild(n, b); return n; }
  function attach(svg) {
    if (svg.__ha || svg.__haNo || !svg.isConnected) return; if (svg.closest("[data-anim-type]")) return; var k = kind(svg); if (!k) return;
    var bar = fixed(svg.previousElementSibling); if (!bar) { bar = makeBar(); svg.parentNode.insertBefore(bar, svg); } state(svg, bar, k);
  }
  // =================================================================================================================
  // 1.4.33 Recipes: diagrams built from page blocks (panels, tables, bands). The card carries data-anim-type; each
  // recipe lists the parts in meaning order with a caption made from the diagram's own content, and says where
  // something really passes from one part to the next (a packet travels only there).
  // =================================================================================================================
  function T(e) { return e ? String(e.textContent || "").replace(/\s+/g, " ").trim() : ""; }
  function short(s, n) { s = String(s || ""); return s.length > (n || 90) ? s.slice(0, (n || 90) - 1).replace(/\s+\S*$/, "") + "\u2026" : s; }
  function kids(e) { return e ? [].slice.call(e.children) : []; }
  function panels(root) {      // a panel = a block whose first child is a coloured header with white text
    var out = [];
    root.querySelectorAll("div").forEach(function (d) { var h = d.firstElementChild;
      if (!h || h.tagName !== "DIV" || d.closest(".hub-evidence,.ha-bar")) return; var st = (h.getAttribute("style") || "").replace(/\s/g, "").toLowerCase();
      if (/(^|;)color:#fff/.test(st) && /background:/.test(st) && T(h).length && T(h).length < 40) out.push({name: T(h), el: d, head: h}); });
    return out;
  }
  function pick(ps, rx) { for (var i = 0; i < ps.length; i++) if (rx.test(ps[i].name)) return ps[i]; return null; }
  function itemsOf(el, skipFirst) {
    var li = [].slice.call(el.querySelectorAll("li")).map(function (x) { return T(x).replace(/\s*\d+$/, ""); }).filter(Boolean);
    if (li.length) return li;
    var cards = [].slice.call(el.querySelectorAll("div")).filter(function (d) { var st = d.getAttribute("style") || ""; return /border:1px solid/.test(st) && /background:#fff/i.test(st) && !d.querySelector("div[style*='border:1px solid']"); });
    return cards.map(function (x) { return T(x).replace(/\s*\d+$/, ""); }).filter(Boolean);
  }
  function list(a, n) { a = a.slice(0, n || 3); return a.join(", "); }
  function ordered(ps, rxs) { return rxs.map(function (r) { return pick(ps, r); }).filter(Boolean); }
  function chainSteps(parts, capFn, opts) {   // parts in order; a packet passes from each part to the next
    return parts.map(function (p, i) { return {els: [p.el], cap: capFn(p, i), pass: i ? [[parts[i - 1].el, p.el]] : null, pstyle: opts && opts.pstyle ? opts.pstyle(i) : null}; });
  }
  function svgBands(svg) {       // stacked bands: each polygon and the texts that follow it
    var bands = [], cur = null;
    kids(svg).forEach(function (c) { if (c.tagName === "polygon") { cur = {poly: c, els: [c]}; bands.push(cur); } else if (cur && c.tagName !== "defs") cur.els.push(c); });
    return bands.map(function (b) { var tx = b.els.filter(function (x) { return x.tagName === "text"; });
      return {el: b.poly, els: b.els, name: T(tx[0]), sub: T(tx[1])}; });
  }
  function rowsOf(table) { return [].slice.call(table.querySelectorAll("tr")); }
  function cellsOf(tr) { return [].slice.call(tr.children); }
  var RECIPES = {
    sipoc: function (root) { var ps = ordered(panels(root), [/suppl/i, /input/i, /process/i, /output/i, /customer/i]);
      return {steps: chainSteps(ps, function (p) { var it = itemsOf(p.el); return p.name + ": " + (/process/i.test(p.name) ? it.join(" \u2192 ") : list(it)); }),
              final: "Suppliers feed the inputs; the process turns them into outputs for the customers"}; },
    cost_of_quality: function (root) { var ps = ordered(panels(root), [/prevent/i, /apprais/i, /internal/i, /external/i]);
      var why = ["stop defects before they happen - the cheapest place to spend", "find defects by checking", "defects caught before the customer - the cost grows", "defects reach the customer - the most expensive of all"];
      return {steps: chainSteps(ps, function (p, i) { return p.name + ": " + why[i] + (itemsOf(p.el).length ? " (" + short(list(itemsOf(p.el), 2), 60) + ")" : ""); },
                                {pstyle: function (i) { return {r: 6 + i * 3, col: ["#27AE60", "#2E86C1", "#E67E22", "#C0392B"][i]}; }}),
              final: "The later a defect is found, the more it costs: spend on prevention"}; },
    balanced_scorecard: function (root) { var ps = ordered(panels(root), [/learn/i, /internal|process/i, /customer/i, /financ/i]);
      return {steps: chainSteps(ps, function (p, i) { return (i ? "\u2192 " : "") + p.name + ": " + short(list(itemsOf(p.el), 2), 70); }),
              final: "Better people and systems \u2192 better processes \u2192 happier customers \u2192 financial results"}; },
    bcg_matrix: function (root) { var ps = panels(root), cow = pick(ps, /cow/i), star = pick(ps, /star/i), qm = pick(ps, /question/i), dog = pick(ps, /dog/i);
      if (!cow || !star || !qm || !dog) return null;
      return {steps: [
        {els: [cow.el], cap: "Cash cows: low growth, high share - they generate the cash (" + short(list(itemsOf(cow.el), 2), 50) + ")"},
        {els: [star.el, qm.el], cap: "Their cash funds the stars and the question marks", pass: [[cow.el, star.el], [cow.el, qm.el]], par: true, pstyle: {col: "#27AE60"}},
        {els: [dog.el], cap: "Dogs: low growth, low share - candidates to divest (" + short(list(itemsOf(dog.el), 2), 50) + ")"},
        {els: [], cap: "Over time a product moves: question mark \u2192 star \u2192 cash cow \u2192 dog", pass: [[qm.el, star.el], [star.el, cow.el], [cow.el, dog.el]], pstyle: {col: "#8E44AD"}}],
        final: "Milk the cows, invest in the stars, choose among the question marks, exit the dogs"}; },
    ansoff_matrix: function (root) { var ps = panels(root), pen = pick(ps, /penetr/i), md = pick(ps, /market dev/i), pd = pick(ps, /product dev/i), dv = pick(ps, /divers/i);
      if (!pen || !md || !pd || !dv) return null;
      return {steps: [
        {els: [pen.el], cap: "Market penetration: same products, same markets - lowest risk"},
        {els: [md.el], cap: "Market development: the same products in new markets - more risk", pass: [[pen.el, md.el]], pstyle: {col: "#E67E22"}},
        {els: [pd.el], cap: "Product development: new products for the same markets - more risk", pass: [[pen.el, pd.el]], pstyle: {col: "#E67E22"}},
        {els: [dv.el], cap: "Diversification: new products in new markets - the highest risk", pass: [[pen.el, dv.el]], pstyle: {col: "#C0392B", r: 10}}],
        final: "The further from the core, the higher the risk"}; },
    blue_ocean_errc: function (root) { var ps = ordered(panels(root), [/elimin/i, /reduc/i, /raise/i, /creat/i]);
      var why = ["what the industry takes for granted that you drop", "well below the industry standard", "well above the industry standard", "what the industry has never offered"];
      return {steps: ps.map(function (p, i) { return {els: [p.el], cap: p.name + ": " + why[i] + " (" + short(list(itemsOf(p.el), 2), 50) + ")"}; }),
              final: "Lower cost (eliminate, reduce) and new value (raise, create) at once: a new value curve"}; },
    value_chain: function (root) { var pr = [].slice.call(root.querySelectorAll(".diagram-vc-primary")), sp = [].slice.call(root.querySelectorAll(".diagram-vc-support")), mg = root.querySelector(".diagram-vc-margin");
      if (!pr.length) return null;
      var steps = pr.map(function (e, i) { var name = T(e.querySelector(".section-tag") || e).split(/\s{2,}/)[0]; var it = itemsOf(e);
        return {els: [e], cap: (i + 1) + ". " + short(name, 40) + (it.length ? ": " + short(list(it, 2), 60) : ""), pass: i ? [[pr[i - 1], e]] : null}; });
      if (sp.length) steps.push({els: sp, cap: "Support activities run across every primary step"});
      if (mg) steps.push({els: [mg], cap: "Margin: what customers pay for, minus the cost of all the activities", pass: [[pr[pr.length - 1], mg]]});
      return {steps: steps, final: "Every activity should add more value than it costs"}; },
    frame_diagnose_choose_act: function (root) { var cs = [].slice.call(root.querySelectorAll(".diagram-grid > .diagram-cell"));
      return {steps: cs.map(function (c, i) { return {els: [c], cap: T(c.querySelector(".section-tag")) + ": " + short(T(c.querySelector(".details-text")), 80), pass: i ? [[cs[i - 1], c]] : null}; }),
              final: "Frame the question, diagnose it, choose, then act - in that order"}; },
    five_s: function (root) { var bs = [].slice.call(root.querySelectorAll(".diagram-list-bar"));
      return {steps: bs.map(function (b, i) { return {els: [b], cap: T(b.querySelector(".diagram-list-bar-label")) + ": " + short(T(b.querySelector(".details-text")), 70), pass: i ? [[bs[i - 1], b]] : null}; }),
              final: "Sort, set in order, shine, standardise - and sustain it"}; },
    business_model_canvas: function (root) { return canvas(root, [/segment/i, /value prop/i, /channel/i, /relationship/i, /revenue/i, /resource/i, /activit/i, /partner/i, /cost/i],
      "Built in the recommended order: who it is for, what they get, how it reaches them, how it earns - then what it takes"); },
    lean_canvas: function (root) { return canvas(root, [/problem/i, /segment/i, /value prop/i, /solution/i, /channel/i, /revenue/i, /cost/i, /metric/i, /unfair|advantage/i],
      "Built in the recommended order: the problem and who has it first, then the solution and how it pays"); },
    five_whys: function (root) {
      var rows = kids(root).filter(function (d) { return [].some.call(d.querySelectorAll("span"), function (s) { return /^WHY$/i.test(T(s)); }); });
      if (!rows.length) return null; var steps = [];
      rows.forEach(function (r, i) { var prev = r.previousElementSibling, bar = prev && !T(prev) && i ? prev : null;
        var q = T(r.querySelector("div[style*='font-weight:700']")), a = T(r).replace(/^.*Because:\s*/i, "");
        steps.push({els: bar ? [bar, r] : [r], cap: "Why " + (i + 1) + ": " + short(q, 60) + " - because " + short(a, 60), pass: i ? [[rows[i - 1], r]] : null}); });
      var last = rows[rows.length - 1], rest = []; for (var n = last.nextElementSibling; n; n = n.nextElementSibling) if (!n.classList.contains("hub-evidence")) rest.push(n);
      if (rest.length) steps.push({els: rest, cap: "Root cause: " + short(T(rest[rest.length - 1]).replace(/^root cause:?\s*/i, ""), 90), pass: [[last, rest[rest.length - 1]]]});
      return {steps: steps, final: "Each answer causes the one before it - fix the root cause, not the symptom"}; },
    purpose_of_strategy: function (root) { var svg = root.querySelector("svg"); if (!svg) return null; var b = svgBands(svg);
      return {steps: b.map(function (x, i) { return {els: x.els, cap: x.name + ": " + short(x.sub, 80), pass: i ? [[b[i - 1].el, x.el]] : null}; }),
              final: "Each level serves the one above: the purpose drives everything below it"}; },
    six_sigma_roles_hierarchy: function (root) { var svg = root.querySelector("svg"); if (!svg) return null; var b = svgBands(svg);
      return {steps: b.map(function (x, i) { return {els: x.els, cap: x.name + ": " + short(x.sub, 80), pass: i ? [[b[i - 1].el, x.el]] : null}; }),
              final: "Sponsorship and coaching flow down; project results flow back up"}; },
    active_waiting: function (root) { var svg = [].slice.call(root.querySelectorAll("svg")).filter(function (s) { return s.getAttribute("viewBox"); })[0]; if (!svg) return null;
      var leg = [].slice.call(root.querySelectorAll("span")).filter(function (s) { return s.querySelector("svg line"); }).map(function (s) { return {name: T(s), col: s.querySelector("line").getAttribute("stroke")}; });
      var series = leg.map(function (l) { return {name: l.name, path: [].filter.call(svg.querySelectorAll("path"), function (p) { return p.getAttribute("stroke") === l.col && p.getAttribute("fill") === "none"; })[0],
        dots: [].filter.call(svg.querySelectorAll("circle"), function (c) { return c.getAttribute("stroke") === l.col; })}; }).filter(function (s) { return s.path; });
      if (!series.length) return null;
      var lastDot = series[series.length - 1].dots.slice(-1)[0], cross = []; if (lastDot) for (var n = lastDot.nextElementSibling; n; n = n.nextElementSibling) cross.push(n);
      return {steps: [
        {els: series.reduce(function (a, s) { return a.concat(s.dots); }, []), draw: series.map(function (s) { return {path: s.path, dots: s.dots}; }),
         cap: series.map(function (s) { return s.name; }).join(" and ") + " over time: one rises while the other falls"},
        {els: cross, cap: cross.length ? "The lines cross here: from this point, waiting costs more than it gains - commit" : "Where the lines cross, stop waiting and commit"}],
        final: "Wait while the opportunity grows faster than the threat; commit when they cross"}; },
    vrio: function (root) { var tb = root.querySelector("table"); if (!tb) return null; var rows = rowsOf(tb); if (rows.length < 2) return null;
      var head = cellsOf(rows[0]), qs = head.slice(1, 5).map(T);
      var steps = [{els: head, cap: "Each resource faces four questions in order: " + qs.join(" ")}];
      rows.slice(1).forEach(function (r) { var c = cellsOf(r); if (c.length < 6) return; var fail = -1;
        for (var k = 1; k <= 4; k++) if (/^\s*(no|n)\b/i.test(T(c[k]))) { fail = k; break; }
        var shown = fail < 0 ? c.slice(1, 5) : c.slice(1, fail + 1), dim = fail < 0 ? [] : c.slice(fail + 1, 5);
        steps.push({els: [c[0]].concat(shown, [c[5]]), seq: shown, dimEls: dim,
          cap: T(c[0]) + ": " + (fail < 0 ? "passes all four" : (fail > 1 ? "passes " + qs.slice(0, fail - 1).join(" ") + " " : "") + "fails " + qs[fail - 1]) + " \u2192 " + short(T(c[5]), 50)}); });
      return {steps: steps, final: "Only resources that pass all four questions give a lasting advantage"}; },
    tows_matrix: function (root) { var tb = root.querySelector("table"); if (!tb) return null; var rows = rowsOf(tb); if (rows.length < 3) return null;
      var head = cellsOf(rows[0]), ro = rows.slice(1).filter(function (r) { return /opportun/i.test(T(r.children[0])); })[0], rt = rows.slice(1).filter(function (r) { return /threat/i.test(T(r.children[0])); })[0];
      var sCol = head.findIndex(function (h) { return /strength/i.test(T(h)); }), wCol = head.findIndex(function (h) { return /weakness/i.test(T(h)); });
      if (!ro || !rt || sCol < 0 || wCol < 0) return null;
      var cell = function (r, k) { return r.children[k]; };
      var say = function (c) { var it = itemsOf(c); return short(it.length ? list(it, 2) : T(c), 60); };
      return {steps: [
        {els: head.concat([ro.children[0], rt.children[0]]), cap: "Inside (strengths, weaknesses) meets outside (opportunities, threats)"},
        {els: [cell(ro, sCol)], cap: "SO: use strengths to seize opportunities - " + say(cell(ro, sCol)), pass: [[head[sCol], cell(ro, sCol)], [ro.children[0], cell(ro, sCol)]], par: true},
        {els: [cell(rt, sCol)], cap: "ST: use strengths to counter threats - " + say(cell(rt, sCol)), pass: [[head[sCol], cell(rt, sCol)], [rt.children[0], cell(rt, sCol)]], par: true},
        {els: [cell(ro, wCol)], cap: "WO: use opportunities to fix weaknesses - " + say(cell(ro, wCol)), pass: [[head[wCol], cell(ro, wCol)], [ro.children[0], cell(ro, wCol)]], par: true},
        {els: [cell(rt, wCol)], cap: "WT: limit weaknesses and avoid threats - " + say(cell(rt, wCol)), pass: [[head[wCol], cell(rt, wCol)], [rt.children[0], cell(rt, wCol)]], par: true}],
        final: "Each strategy comes from a pairing of one inside factor with one outside factor"}; },
    house_of_quality: function (root) { var tb = root.querySelector("table"); if (!tb) return null; var rows = rowsOf(tb); if (rows.length < 2) return null;
      var head = cellsOf(rows[0]), body = rows.slice(1), firsts = body.map(function (r) { return r.children[0]; }).filter(Boolean);
      var tail = body.filter(function (r) { return /priorit|importan|score|target|total|weight/i.test(T(r.children[0])); });
      var main = body.filter(function (r) { return tail.indexOf(r) < 0; });
      var rel = main.reduce(function (a, r) { return a.concat(cellsOf(r).slice(1)); }, []);
      var steps = [{els: main.map(function (r) { return r.children[0]; }), cap: "Customer needs: what customers ask for (" + short(main.map(function (r) { return T(r.children[0]); }).slice(0, 2).join(", "), 60) + ")"},
        {els: head, cap: "Technical requirements: how we will deliver it (" + short(head.slice(1, 4).map(T).join(", "), 60) + ")"},
        {els: rel, cap: "Relationships: how strongly each 'how' meets each 'what'", seq: rel.filter(function (c) { return T(c); }).slice(0, 24)}];
      if (tail.length) steps.push({els: tail.reduce(function (a, r) { return a.concat(cellsOf(r)); }, []), cap: "Priorities: where the design effort should go"});
      return {steps: steps, final: "Read it the way it is built: needs, requirements, relationships, priorities"}; },
    smed_analysis: function (root) { var tb = root.querySelector("table"); if (!tb) return null; var rows = rowsOf(tb); if (rows.length < 2) return null;
      var steps = [{els: cellsOf(rows[0]), cap: "The changeover, step by step: internal steps stop the line, external steps do not"}];
      var conv = [];
      rows.slice(1).forEach(function (r, i) { var c = cellsOf(r); var cls = T(c[1]), act = T(c[2]);
        if (/internal/i.test(cls) && /extern|before|prepar|in advance|ahead|convert|parallel/i.test(act)) conv.push(r);
        steps.push({els: c, cap: (i + 1) + ". " + short(T(c[0]), 40) + " - " + cls + (act ? ": " + short(act, 50) : ""), pass: i ? [[rows[i].children[0], c[0]]] : null}); });
      steps.push({els: [], mark: conv, cap: conv.length ? conv.length + " internal step" + (conv.length > 1 ? "s" : "") + " can be done before the stop - the changeover gets shorter" : "Move internal steps outside the stop to shorten the changeover"});
      return {steps: steps, final: "Do outside the stop everything that can be done outside it"}; }
  };
  // =================================================================================================================
  // 1.4.37: every remaining diagram gets a real animation (no curtain). Charts: axes, zones, bars grow, lines draw with
  // their points, reference lines, then what to read. Tables: row by row in meaning order, the deciding cells marked.
  // Panels: one block at a time in the framework's own order. Phase diagrams: phase by phase with a packet passing.
  // =================================================================================================================
  var GRID = /^#(d5e3e2|4a5a63|e0e0e0|eceff1|cfd8dc|dde7e6)$/i;
  function attr(e, a) { return (e.getAttribute(a) || "").trim(); }
  function mainSvg(root) { var a = [].filter.call(root.querySelectorAll("svg"), function (s) { return s.getAttribute("viewBox") && !s.closest(".hub-evidence,.ha-bar"); });
    a.sort(function (x, y) { return vb(y)[2] * vb(y)[3] - vb(x)[2] * vb(x)[3]; }); return a[0] || null; }
  function legendOf(root) { return [].slice.call(root.querySelectorAll("span")).filter(function (s) { return !s.closest("svg") && s.querySelector("svg line,svg rect,svg circle"); })
    .map(function (s) { var m = s.querySelector("svg line,svg rect,svg circle"); return {name: T(s), col: (attr(m, "stroke") && attr(m, "stroke") !== "none" ? attr(m, "stroke") : attr(m, "fill")).toLowerCase()}; }); }
  function colName(leg, col) { col = (col || "").toLowerCase(); for (var i = 0; i < leg.length; i++) if (leg[i].col === col) return leg[i].name; return ""; }
  function fop(e) { var o = attr(e, "fill-opacity") || attr(e, "opacity"); return o === "" ? 1 : +o; }
  function chartPlan(root, final, opt) {
    opt = opt || {}; var svg = mainSvg(root); if (!svg) return null; var v = vb(svg), leg = legendOf(root);
    var all = [].filter.call(svg.querySelectorAll("line,rect,polyline,polygon,path,circle,ellipse,text,foreignObject"), function (e) { return !e.closest("defs,marker,text,foreignObject,.ha-fx") || e.tagName === "text" && !e.parentNode.closest("text") && !e.closest("defs,marker,foreignObject"); });
    all = all.filter(function (e) { return !(e.parentNode && e.parentNode.closest && e.parentNode.closest("text")); });
    var axes = [], zones = [], bars = [], series = {}, sOrder = [], refs = [], pts = [], areas = [], owner = new Map(), last = null;
    all.forEach(function (e) { var tg = e.tagName.toLowerCase(), st = attr(e, "stroke").toLowerCase(), fi = attr(e, "fill").toLowerCase();
      if (tg === "text" || tg === "foreignobject") { var isAx = /^#4a5a63$/i.test(fi) || /rotate/.test(attr(e, "transform")) || (+attr(e, "y") > v[1] + v[3] * .9);
        if (isAx || !last) axes.push(e); else { if (!owner.has(last)) owner.set(last, []); owner.get(last).push(e); } return; }
      if (tg === "line") { if (GRID.test(st) || !st) { axes.push(e); return; } refs.push(e); last = e; return; }
      if (tg === "rect") { var w = +attr(e, "width"), h = +attr(e, "height"); if (!(w > 0 && h > 0)) return;
        if (fop(e) <= .25 || w > v[2] * .6) { zones.push(e); last = e; return; } bars.push(e); last = e; return; }
      if (tg === "circle" || tg === "ellipse") { pts.push(e); last = e; return; }
      if (tg === "polyline" || tg === "path" || tg === "polygon") { var filled = fi && fi !== "none" && fop(e) > 0;
        if (filled && tg !== "polyline") { areas.push(e); last = e; return; }
        if (GRID.test(st)) { axes.push(e); return; } var k = st || "x"; if (!series[k]) { series[k] = []; sOrder.push(k); } series[k].push(e); last = e; } });
    function withLabels(list) { var out = list.slice(); list.forEach(function (e) { (owner.get(e) || []).forEach(function (t) { out.push(t); }); }); return out; }
    var xt = axes.filter(function (t) { return t.tagName === "text" && /700|bold/.test(attr(t, "font-weight")) && !/rotate/.test(attr(t, "transform")); }).map(T)[0] || "",
        yt = axes.filter(function (t) { return t.tagName === "text" && /rotate/.test(attr(t, "transform")); }).map(T)[0] || "";
    var steps = [];
    if (axes.length) steps.push({els: axes, cap: opt.axesCap || ((xt || yt) ? "The axes: " + (yt ? yt : "value") + (xt ? " against " + xt : "") : "The axes and scale")});
    if (zones.length) steps.push({els: withLabels(zones), cap: opt.zoneCap || (leg.filter(function (l) { return zones.some(function (z) { return attr(z, "fill").toLowerCase() === l.col; }); }).map(function (l) { return l.name; }).join(", ") || "The zones to read the chart against")});
    if (bars.length) { bars.sort(function (a, b) { return (+attr(a, "x")) - (+attr(b, "x")) || (+attr(a, "y")) - (+attr(b, "y")); });
      var horiz = bars.every(function (b) { return +attr(b, "x") <= bars[0].getAttribute("x") * 1 + .5; }) && bars.length > 1;
      if (horiz) bars.sort(function (a, b) { return (+attr(a, "y")) - (+attr(b, "y")); });
      var names = leg.filter(function (l) { return bars.some(function (b) { return attr(b, "fill").toLowerCase() === l.col; }); }).map(function (l) { return l.name; });
      var labs = bars.map(function (b) { return owner.get(b) || []; }), after = labs.reduce(function (a, l) { return a.concat(l); }, []);
      var cat = bars.map(function (b) { var bx = +attr(b, "x") + (+attr(b, "width")) / 2, by = +attr(b, "y") + (+attr(b, "height")), best = null, bd = 1e9;
        axes.forEach(function (t) { if (t.tagName !== "text" || /700|bold/.test(attr(t, "font-weight"))) return; var tx = +attr(t, "x"), ty = +attr(t, "y"); if (horiz || ty < by - 2) return; var d = Math.abs(tx - bx); if (d < bd) { bd = d; best = t; } });
        return best && bd < (+attr(b, "width")) ? T(best) : ""; });
      var top = 0; bars.forEach(function (b, i) { if ((horiz ? +attr(b, "width") : +attr(b, "height")) > (horiz ? +attr(bars[top], "width") : +attr(bars[top], "height"))) top = i; });
      var catTxt = cat.filter(Boolean).length >= 2 ? short(cat.filter(Boolean).join(", "), 70) + (cat[top] ? " - the largest is " + cat[top] : "") : "";
      steps.push({els: bars.concat(after), grow: bars, after: after, labs: labs, growFrom: horiz ? "left" : "bottom",
        cap: opt.barCap ? opt.barCap + (catTxt ? ": " + catTxt : "") : ((names.length ? names.join(" / ") + ": " : "") + (catTxt || bars.length + " bars, " + (horiz ? "top to bottom" : "left to right")))}); }
    if (areas.length) steps.push({els: withLabels(areas), cap: opt.areaCap || (leg.filter(function (l) { return areas.some(function (a) { return attr(a, "fill").toLowerCase() === l.col; }); }).map(function (l) { return l.name; }).join(", ") || "The shape of the curve")});
    var used = [];
    sOrder.forEach(function (k) { var ls = series[k], dots = pts.filter(function (c) { var s2 = (attr(c, "stroke") + "|" + attr(c, "fill")).toLowerCase(); return s2.indexOf(k) >= 0; });
      dots.forEach(function (d) { used.push(d); }); dots.sort(function (a, b) { return (+attr(a, "cx")) - (+attr(b, "cx")); });
      steps.push({els: withLabels(ls.concat(dots)), lines: ls, pop: dots, lineMs: 1600, cap: colName(leg, k) || (opt.lineCap || "The line, left to right")}); });
    var free = pts.filter(function (c) { return used.indexOf(c) < 0; }); free.sort(function (a, b) { return (+attr(a, "cx")) - (+attr(b, "cx")); });
    if (free.length) steps.push({els: withLabels(free), pop: free, cap: opt.pointCap || (leg.filter(function (l) { return free.some(function (c) { return attr(c, "fill").toLowerCase() === l.col; }); }).map(function (l) { return l.name; }).join(", ") || free.length + " points")});
    if (refs.length) { var rn = []; refs.forEach(function (r) { var n = colName(leg, attr(r, "stroke")); if (n && rn.indexOf(n) < 0) rn.push(n); });
      steps.push({els: withLabels(refs), lines: refs, lineMs: 900, cap: opt.refCap || (rn.length ? rn.join(", ") : "Reference lines")}); }
    if (opt.mark) { var m = opt.mark(svg, pts, bars); if (m && m.els.length) steps.push({els: [], mark: m.els, cap: m.cap}); }
    if (!steps.length) return null;
    return {steps: steps, final: final};
  }
  function phasePlan(root, final) { var svg = mainSvg(root); if (!svg) return null; var b = svgBands(svg); if (b.length < 2) return null;
    return {steps: b.map(function (x, i) { var tx = x.els.filter(function (e) { return e.tagName === "text"; }).map(T).filter(Boolean);
      return {els: x.els, cap: (i + 1) + ". " + x.name + (tx.length > 1 ? ": " + short(tx.slice(1).join(" - "), 90) : ""), pass: i ? [[b[i - 1].el, x.el]] : null}; }), final: final}; }
  function panelPlan(root, rxs, capFn, final, opts) { var ps = panels(root); if (rxs) { var o = ordered(ps, rxs); ps.forEach(function (p) { if (o.indexOf(p) < 0) o.push(p); }); ps = o; }
    if (!ps.length) return null; var uniq = []; ps.forEach(function (p) { if (!uniq.some(function (u) { return u.el === p.el || u.el.contains(p.el); })) uniq.push(p); }); ps = uniq;
    return {steps: ps.map(function (p, i) { var it = itemsOf(p.el); return {els: [p.el], cap: capFn ? capFn(p, i, it) : p.name + (it.length ? ": " + short(list(it, 3), 90) : ""), pass: opts && opts.chain && i ? [[ps[i - 1].el, p.el]] : null}; }), final: final}; }
  function tableOf(root) { return [].filter.call(root.querySelectorAll("table"), function (t) { return !t.closest(".hub-evidence"); })[0] || null; }
  function rowPlan(root, opt) { var tb = tableOf(root); if (!tb) return null; var rows = rowsOf(tb); if (rows.length < 2) return null;
    var head = cellsOf(rows[0]), body = rows.slice(1), hn = head.map(T);
    var steps = [{els: head, cap: opt.headCap ? opt.headCap(hn) : "Columns: " + short(hn.filter(Boolean).join(", "), 100)}];
    body.forEach(function (r, i) { var c = cellsOf(r); if (!c.length) return; var st = {els: c, seq: opt.cellByCell ? c.slice(1) : null, cap: opt.rowCap ? opt.rowCap(c, i, hn) : short(T(c[0]), 50) + (c.length > 1 ? ": " + short(c.slice(1).map(T).filter(Boolean).join(" | "), 80) : "")};
      if (opt.markCells) { var mk = opt.markCells(c, hn); if (mk && mk.length) st.mark = mk; } steps.push(st); });
    if (opt.end) { var e = opt.end(tb, rows, hn); if (e) steps.push(e); }
    return {steps: steps, final: opt.final}; }
  function num(s) { var m = String(s).replace(/,/g, "").match(/-?\d+(\.\d+)?/); return m ? +m[0] : NaN; }
  var MORE = {
    decision_questions_wheel: function (root) { var svg = root.querySelector("svg.qw-svg"); if (!svg) return null; var ks = kids(svg), sl = [], cur = null, rest = [];
      ks.forEach(function (c) { if (c.classList && c.classList.contains("qw-slice")) { cur = {el: c, els: [c]}; sl.push(cur); } else if (cur && sl.length < 20 && !(c.classList && /qw-(quad|core|hub)/.test(c.getAttribute("class") || ""))) cur.els.push(c); else rest.push(c); });
      if (!sl.length) return null; var hub = rest.filter(function (c) { return c.tagName !== "defs" && c.tagName !== "style"; });
      var steps = sl.map(function (x, i) { return {els: x.els, cap: "Q" + (i + 1) + ". " + short(x.el.getAttribute("aria-label") || T(x.el.querySelector("title")), 100)}; });
      if (hub.length) steps.push({els: hub, cap: "The four quadrants and the verdict at the centre"});
      return {steps: steps, final: "Twenty questions clockwise from 9 o'clock: the colours show which are answered clearly"}; },
    hub_chart: function (root) { return chartPlan(root, "Read it against the axes: the notes under the chart give the figures the app computed"); },
    pareto: function (root) { return chartPlan(root, "Fix the vital few on the left first: they cause most of the problem", {barCap: "Causes from the biggest to the smallest", refCap: "The 80% line: where the vital few end"}); },
    histogram: function (root) { return chartPlan(root, "Where most results fall, and how widely they spread", {barCap: "How many results fall in each range"}); },
    control_chart: function (root) { return chartPlan(root, "Points outside the limits are special causes: investigate those, not the normal variation", {
      mark: function (svg, pts) { var red = pts.filter(function (c) { return /#c0392b/i.test(attr(c, "fill")) || /#c0392b/i.test(attr(c, "stroke")) && /#c0392b/i.test(attr(c, "fill")); });
        return {els: red, cap: red.length ? red.length + " point" + (red.length > 1 ? "s" : "") + " out of control: look for a special cause" : "Every point is inside the limits: the process is stable"}; }}); },
    normal_distribution: function (root) { return chartPlan(root, "Most results sit near the mean; the further out, the rarer they are"); },
    scatter_plot: function (root) { return chartPlan(root, "The trend shows how one measure moves with the other", {pointCap: "Each point is one observation"}); },
    process_capability: function (root) { return chartPlan(root, "The process is capable only if its spread fits inside the specification limits", {refCap: "The specification limits and the target"}); },
    product_lifecycle: function (root) { return chartPlan(root, "Introduction, growth, maturity, decline: the strategy changes at each stage"); },
    technology_adoption_lifecycle: function (root) { return chartPlan(root, "Innovators and early adopters first; the chasm must be crossed to reach the majority"); },
    trend_to_commoditization: function (root) { return chartPlan(root, "Over time, differentiation fades and prices converge: commoditisation"); },
    value_curve: function (root) { return chartPlan(root, "Where the curves part is where the offer stands out"); },
    kano_model: function (root) { return chartPlan(root, "Basics only prevent dissatisfaction; performance pays in line; delighters lift satisfaction most"); },
    disruptive_innovation: function (root) { return chartPlan(root, "The entrant starts below what customers need, then improves faster and overtakes the incumbent"); },
    economic_profit_mobility: function (root) { return chartPlan(root, "Few companies move up the profit curve: it takes big moves, not small steps"); },
    gage_rr: function (root) { return chartPlan(root, "If measurement variation is large next to part variation, fix the gauge before the process"); },
    dmaic_process: function (root) { return phasePlan(root, "Define, Measure, Analyse, Improve, Control: each phase hands its result to the next"); },
    dmadv_process: function (root) { return phasePlan(root, "Define, Measure, Analyse, Design, Verify: a new process designed right first time"); },
    five_lean_principles: function (root) { return phasePlan(root, "Value, value stream, flow, pull, perfection - then start again"); },
    fishbone: function (root) { var svg = mainSvg(root); if (!svg) return null; var ks = kids(svg), steps = [], head = [], i = 0;
      for (; i < ks.length; i++) { if (ks[i].tagName === "line" && head.length > 2) break; head.push(ks[i]); }
      var spine = head.filter(function (e) { return e.tagName === "line"; });
      steps.push({els: head, lines: spine, lineMs: 900, cap: "The effect: " + short(head.filter(function (e) { return e.tagName === "text"; }).map(T).filter(function (x) { return !/^effect$/i.test(x); }).join(" "), 90)});
      var bone = null, bones = [];
      for (; i < ks.length; i++) { var e = ks[i]; if (e.tagName === "line") { bone = {line: e, els: [e]}; bones.push(bone); } else if (bone) bone.els.push(e); }
      bones.forEach(function (b) { var tx = b.els.filter(function (e) { return e.tagName !== "line" && e.tagName !== "rect"; }).map(T).filter(Boolean);
        var causes = tx.slice(1).join(" ").split("\u2022").map(function (x) { return x.replace(/\s*\d+\s*$/, "").trim(); }).filter(Boolean);
        steps.push({els: b.els, lines: [b.line], lineMs: 700, cap: short(tx[0] || "Cause", 40) + (causes.length ? ": " + short(causes.join(", "), 80) : "")}); });
      return {steps: steps, final: "Every bone feeds the effect: test the likeliest causes first"}; },
    mckinsey_7s: function (root) { var svg = mainSvg(root); if (!svg) return null; var ks = kids(svg);
      var grey = ks.filter(function (e) { return e.tagName === "line" && /#b0bec5/i.test(attr(e, "stroke")); }), spokes = ks.filter(function (e) { return e.tagName === "line" && !/#b0bec5/i.test(attr(e, "stroke")); });
      var gs = ks.filter(function (e) { return e.tagName === "g"; }), first = gs.length ? ks.indexOf(gs[0]) : ks.length;
      var centre = ks.slice(0, first).filter(function (e) { return grey.indexOf(e) < 0 && spokes.indexOf(e) < 0 && e.tagName !== "defs"; });
      var cards = gs.map(function (g) { var j = ks.indexOf(g), els = [g]; for (var n = j + 1; n < ks.length && ks[n].tagName !== "g"; n++) els.push(ks[n]); return els; });
      var steps = [{els: centre, cap: "Shared values at the centre: " + short(centre.map(T).filter(Boolean).join(" "), 80)}];
      cards.forEach(function (els, i) { var nm = els.filter(function (e) { return e.tagName === "text"; }).map(T).filter(Boolean); if (!nm.length) nm = [T(els[0].querySelector("title"))]; steps.push({els: els.concat(spokes[i] ? [spokes[i]] : []), lines: spokes[i] ? [spokes[i]] : [], lineMs: 500, cap: short(nm.join(" - "), 100)}); });
      if (grey.length) steps.push({els: grey, lines: grey, lineMs: 1200, cap: "Every element connects to every other: change one and the rest must follow"});
      return {steps: steps, final: "The seven elements must stay aligned around the shared values"}; },
    swot: function (root) { return panelPlan(root, [/strength/i, /weak/i, /opportun/i, /threat/i], function (p, i, it) { return ["Inside, helpful", "Inside, harmful", "Outside, helpful", "Outside, harmful"][i] + " - " + p.name + ": " + short(list(it, 3), 80); },
      "Build on strengths, fix weaknesses, seize opportunities, guard against threats"); },
    pestel: function (root) { return panelPlan(root, [/politic/i, /econom/i, /social/i, /tech/i, /environ/i, /legal/i], null, "Six outside forces the business does not control but must plan for"); },
    seven_wastes: function (root) { return panelPlan(root, null, function (p, i, it) { return "Waste " + (i + 1) + " - " + p.name + ": " + short(list(it, 2), 80); }, "Remove these seven and the work that is left is the value the customer pays for"); },
    porters_generic_strategies: function (root) { return panelPlan(root, [/^cost leader/i, /^differentiation$/i, /cost focus/i, /differentiation focus/i], function (p, i, it) { return ["Broad market, lowest cost", "Broad market, unique offer", "Narrow market, lowest cost", "Narrow market, unique offer"][i] + " - " + p.name + ": " + short(list(it, 2), 70); },
      "Choose one: trying to be everything ends 'stuck in the middle'"); },
    ge_mckinsey_matrix: function (root) { var ps = panels(root); if (!ps.length) return null;
      var rank = function (p) { return /invest|grow/i.test(p.name) ? 0 : /selective/i.test(p.name) ? 1 : 2; }; ps = ps.slice().sort(function (a, b) { return rank(a) - rank(b); });
      return {steps: ps.map(function (p) { return {els: [p.el], cap: p.name + ": " + short(list(itemsOf(p.el), 2), 80)}; }), final: "Invest where the market is attractive and the business strong; harvest where both are weak"}; },
    stakeholder_analysis: function (root) {
      var names = [/^manage closely$/i, /^keep satisfied$/i, /^keep informed$/i, /^monitor$/i], quads = [];
      names.forEach(function (rx) { var lab = [].filter.call(root.querySelectorAll("div,span"), function (e) { return rx.test(T(e)) && ![].some.call(e.children, function (c) { return T(c); }) && !e.closest(".hub-evidence"); });
        lab.some(function (l) { for (var q = l.parentElement; q && q !== root; q = q.parentElement) if (/Action:/.test(T(q))) { if ((T(q).match(/Action:/g) || []).length > 1) return false; quads.push({el: q, name: T(l)}); return true; } return false; }); });
      if (!quads.length) return null;
      var steps = quads.map(function (q) { var act = (T(q.el).match(/Action:\s*([^.]*)/) || [])[1] || "";
        var people = [].filter.call(q.el.querySelectorAll("div"), function (d) { if (!/border-left/.test(d.getAttribute("style") || "")) return false; for (var u = d.parentElement; u && u !== q.el; u = u.parentElement) if (/border-left/.test(u.getAttribute("style") || "")) return false; return true; });
        return {els: [q.el].concat(people), seq: people, cap: q.name + ": " + (people.length ? short(people.map(function (d) { return T(d.querySelector("div[style*='font-weight:700']") || d).replace(/^\d+\s*/, "").replace(/\s*\d+$/, ""); }).join(", "), 60) + " - " : "nobody here - ") + short(act, 60)}; });
      return {steps: steps, final: "Spend the most effort where power and interest are both high"}; },
    andon_board: function (root) { return panelPlan(root, null, function (p, i, it) { var col = (p.head.getAttribute("style") || "").match(/background:\s*(#[0-9a-f]{6})/i), c = col ? col[1].toLowerCase() : "";
        var st = /c0392b|e74c3c/.test(c) ? "RED - stopped" : /e67e22|f39c12|f1c40f/.test(c) ? "AMBER - help needed" : /27ae60|2ecc71/.test(c) ? "GREEN - running" : "status"; return p.name + ": " + st + (it.length ? " (" + short(list(it, 2), 60) + ")" : ""); },
      "Red stops the line until the problem is fixed; amber calls for help; green runs"); },
    check_sheet: function (root) { return rowPlan(root, {cellByCell: true, headCap: function (h) { return "Tally by " + short(h.slice(1).join(", "), 80); },
      rowCap: function (c) { var tot = c.slice(1).reduce(function (a, x) { var n = num(T(x)); return a + (isNaN(n) ? 0 : n); }, 0); return T(c[0]) + ": " + tot + " in total"; },
      final: "The tallies show which problem happens most, and when"}); },
    doe_table: function (root) {   // 1.4.38: works with or without a "Run" column; says highest and lowest, never "best" (lower can be better)
      var tb0 = tableOf(root), h0 = tb0 ? T(cellsOf(rowsOf(tb0)[0])[0]) : "", hasRun = /^(run|trial|test|exp|#|no\.?$)/i.test(h0), nm = function (x) { return short(x.replace(/\s*\(.*$/, ""), 26); };
      return rowPlan(root, {cellByCell: true, headCap: function (h) { return "Factors: " + short(h.slice(hasRun ? 1 : 0, -1).map(nm).join(", "), 90) + " - tested against " + short(h[h.length - 1], 50); },
      rowCap: function (c, i, h) { return "Run " + (hasRun ? T(c[0]) : i + 1) + ": " + short(c.slice(hasRun ? 1 : 0, -1).map(function (x, k) { return nm(h[k + (hasRun ? 1 : 0)]) + " " + T(x); }).join(", "), 120) + " \u2192 " + T(c[c.length - 1]); },
      end: function (tb, rows, h) { var hi = null, lo = null, hv = -Infinity, lv = Infinity, hn = 0, ln = 0; rows.slice(1).forEach(function (r, i) { var n = num(T(r.lastElementChild)); if (isNaN(n)) return; if (n > hv) { hv = n; hi = r; hn = hasRun ? T(r.children[0]) : i + 1; } if (n < lv) { lv = n; lo = r; ln = hasRun ? T(r.children[0]) : i + 1; } });
        return hi && hi !== lo ? {els: [], mark: cellsOf(hi).concat(cellsOf(lo)), cap: "Highest " + nm(h[h.length - 1]) + ": run " + hn + " (" + hv + "). Lowest: run " + ln + " (" + lv + ")"} : null; },
      final: "Compare runs that differ in one factor to see what really moves the result"}); },
    fmea_table: function (root) { return rowPlan(root, {headCap: function () { return "Each failure: severity x occurrence x detection = risk priority (RPN)"; },
      rowCap: function (c, i, h) { return short(T(c[0]), 50) + " \u2192 " + short(T(c[1]), 40) + " - RPN " + T(c[c.length - 1]); },
      end: function (tb, rows) { var best = null, bv = -Infinity; rows.slice(1).forEach(function (r) { var n = num(T(r.lastElementChild)); if (n > bv) { bv = n; best = r; } });
        return best ? {els: [], mark: cellsOf(best), cap: "Highest risk first: " + short(T(best.children[0]), 60) + " (RPN " + bv + ")"} : null; },
      final: "Act on the highest RPN first, then score again"}); },
    poka_yoke_devices: function (root) { var tb = tableOf(root); if (!tb) return null; var rows = rowsOf(tb), head = cellsOf(rows[0]); var steps = [{els: head, cap: "Prevention stops the mistake; detection catches it at once"}];
      for (var k = 0; k < head.length; k++) { var col = rows.slice(1).map(function (r) { return r.children[k]; }).filter(Boolean);
        steps.push({els: col, seq: col, cap: T(head[k]) + ": " + short(col.map(T).filter(Boolean).slice(0, 2).join(", "), 80)}); }
      return {steps: steps, final: "Prevent where you can; detect where you cannot"}; },
    pugh_matrix: function (root) { return rowPlan(root, {cellByCell: true, headCap: function (h) { return "Every option is compared with the baseline (datum)"; },
      rowCap: function (c) { return short(T(c[0]), 50) + ": " + c.slice(2).map(T).join("  "); },
      end: function (tb, rows) { var sc = panels(root).filter(function (p) { return /^[+\u2212-]?\d+$/.test(p.name); }), best = null, bv = -Infinity;
        sc.forEach(function (p) { var n = num(p.name.replace("\u2212", "-")); if (n > bv) { bv = n; best = p; } });
        return best ? {els: sc.map(function (p) { return p.el; }), mark: [best.el], cap: "Net scores: the best option scores " + best.name} : null; },
      final: "Keep the strongest option; borrow the best points of the others"}); },
    raci_matrix: function (root) { return rowPlan(root, {headCap: function (h) { return "Roles: " + short(h.slice(1).join(", "), 90); },
      rowCap: function (c, i, h) { var who = function (L) { return c.slice(1).map(function (x, k) { return /\b/.test(T(x)) && new RegExp("(^|\\b)" + L + "(\\b|$)").test(T(x)) ? h[k + 1] : null; }).filter(Boolean).join(", "); };
        var r = who("R"), a = who("A"); return short(T(c[0]), 40) + ": " + (r && r !== a ? r + " does it, " + (a || "nobody") + " is accountable" : (a || "nobody") + " is accountable and does it"); },
      markCells: function (c) { return c.slice(1).filter(function (x) { return /(^|\b)A(\b|$)/.test(T(x)); }); },
      final: "One person accountable per task; everyone else knows if they do, advise or are told"}); },
    rules_table: function (root) { return rowPlan(root, {headCap: function () { return "The rules, in the order to apply them"; },
      rowCap: function (c) { return short(T(c[0]), 110); }, final: "Apply them in order; each rule has its reason and an example"}); },
    weighted_decision_matrix: function (root) { return rowPlan(root, {cellByCell: true, headCap: function (h) { return short(h.slice(2).map(function (x) { return x.replace(/\u2605.*$/, "").trim(); }).join(" vs "), 80) + ": scored on weighted criteria"; },
      rowCap: function (c) { return short(T(c[0]), 40) + " (weight " + T(c[1]).replace(/[a-z ].*$/i, "") + ")"; },
      end: function () { var sc = panels(root).filter(function (p) { return /^\d+(\.\d+)?$/.test(p.name); }), best = null, bv = -Infinity;
        sc.forEach(function (p) { if (+p.name > bv) { bv = +p.name; best = p; } });
        return best ? {els: sc.map(function (p) { return p.el; }), mark: [best.el], cap: "Weighted totals: the highest is " + best.name} : null; },
      final: "The highest weighted total wins - check it still feels right"}); }
  };
  // 1.4.38: Strategy Canvases, funding SVGs, comparison tables, book cards and any other drawing without its own recipe
  MORE.canvas_sheet = function (root) {
    var road = [].slice.call(root.querySelectorAll("[data-step]")).sort(function (a, b) { return a.getAttribute("data-step") - b.getAttribute("data-step"); });
    if (road.length) return {steps: road.map(function (e, i) { return {els: [e], cap: short(T(e), 110), pass: i ? [[road[i - 1], e]] : null}; }), final: "Twenty-four steps, from the first market to a scaled product"};
    var bs = [].filter.call(root.querySelectorAll(".x-cat[data-cat]"), function (e) { return !e.closest(".rm-legend") && T(e); });
    if (!bs.length) return null;
    if (root.querySelector(".customer-segments")) { var ord = ["customer-segments", "value-propositions", "channels", "customer-relationships", "revenue-streams", "key-resources", "key-activities", "key-partners", "cost-structure"];
      bs.sort(function (a, b) { var f = function (e) { for (var i = 0; i < ord.length; i++) if (e.classList.contains(ord[i])) return i; return 99; }; return f(a) - f(b); }); }
    return {steps: bs.map(function (b) { var t = T(b.querySelector(".section-title,h3,h4,.de-box-title") || b); return {els: [b], cap: short(t.replace(/^[^A-Za-z0-9]+/, ""), 40) + ": " + short(T(b).replace(t, ""), 80)}; }), final: "The whole canvas: each block must fit the others"}; };
  MORE.comparison_table = function (root) { return rowPlan(root, {final: "Compare the rows column by column"}); };
  MORE.generic_svg = function (root) {
    var svg = mainSvg(root) || root.querySelector("svg"); if (!svg) return null; var v = vb(svg), A = v[2] * v[3], m0 = svg.getBoundingClientRect(), k = m0.width / v[2] || 1;
    function bx(e) { var r = e.getBoundingClientRect(); return {x: (r.left - m0.left) / k, y: (r.top - m0.top) / k, w: r.width / k, h: r.height / k}; }
    var skip = "defs,marker,clipPath,mask,pattern,symbol,.ha-fx", boxes = [], lines = [], texts = [];
    svg.querySelectorAll("rect,circle,ellipse,polygon,path,line,polyline,text,image").forEach(function (e) { if (e.closest(skip)) return; var t = e.tagName.toLowerCase(), b = bx(e), f = (attr(e, "fill") || getComputedStyle(e).fill || "").toLowerCase();
      if (t === "text") { if (T(e)) texts.push({e: e, b: b}); return; }
      if (b.w * b.h > A * .55) return;                                             // background
      if (t === "line" || t === "polyline" || ((t === "path") && (f === "none" || f === "transparent"))) { lines.push(e); return; }
      if (b.w < 3 && b.h < 3) return; boxes.push({e: e, b: b, els: [e], tx: []}); });
    boxes.sort(function (p, q) { return q.b.w * q.b.h - p.b.w * p.b.h; });
    var tops = []; boxes.forEach(function (p) { var h = tops.filter(function (q) { return p.b.x >= q.b.x - 2 && p.b.y >= q.b.y - 2 && p.b.x + p.b.w <= q.b.x + q.b.w + 2 && p.b.y + p.b.h <= q.b.y + q.b.h + 2 && q.b.w * q.b.h < A * .25; })[0]; if (h) h.els.push(p.e); else tops.push(p); });
    var free = []; texts.forEach(function (t) { var cx = t.b.x + t.b.w / 2, cy = t.b.y + t.b.h / 2, h = tops.filter(function (q) { return cx >= q.b.x && cx <= q.b.x + q.b.w && cy >= q.b.y && cy <= q.b.y + q.b.h; }).sort(function (p, q) { return p.b.w * p.b.h - q.b.w * q.b.h; })[0]; if (h) { h.els.push(t.e); h.tx.push(T(t.e)); } else free.push(t.e); });
    if (tops.length + lines.length < 2) return null;
    var row = Math.max(12, v[3] / 14); tops.sort(function (p, q) { var a = Math.round(p.b.y / row), b = Math.round(q.b.y / row); return a - b || p.b.x - q.b.x; });
    var per = Math.max(1, Math.ceil(tops.length / 14)), steps = []; if (free.length) steps.push({els: free, cap: short(T(free[0]), 90)});
    for (var i = 0; i < tops.length; i += per) { var g = tops.slice(i, i + per); steps.push({els: g.reduce(function (a, q) { return a.concat(q.els); }, []), cap: short(g.map(function (q) { return q.tx.join(" "); }).filter(Boolean).join(" | "), 110) || "The next part"}); }
    if (lines.length) steps.push({els: lines, lines: lines, lineMs: 1500, cap: "How the parts connect"});
    return {steps: steps, final: "The whole picture"}; };
  MORE.blocks = function (root) {      // cards or sections marked data-anim-block, in page order
    var bs = [].slice.call(root.querySelectorAll("[data-anim-block]")).slice(0, 40); if (bs.length < 2) return null;
    return {steps: bs.map(function (b) { return {els: [b], cap: short(b.getAttribute("data-anim-block") || T(b), 110)}; }), final: "All parts together"}; };
  for (var mk in MORE) RECIPES[mk] = MORE[mk];
  // 1.4.59: the redrawn diagrams (data-v4) mark their own parts in story order (data-anim-step) with one caption each
  // (data-anim-caps): Play shows those parts in that order, whatever the type's older recipe expected.
  RECIPES.own_steps = function (root) {
    var els = [].slice.call(root.querySelectorAll("[data-anim-step]")).filter(function (e) { return !e.parentNode.closest("[data-anim-step]") && !e.closest(".ha-bar"); });
    var by = {}; els.forEach(function (e) { var k = parseInt(e.getAttribute("data-anim-step"), 10) || 1; (by[k] = by[k] || []).push(e); });
    var ks = Object.keys(by).map(Number).sort(function (a, b) { return a - b; });
    return {steps: ks.map(function (k, i) { var c = by[k][0].closest("[data-anim-caps]"), cap = ""; try { cap = (JSON.parse(c.getAttribute("data-anim-caps")) || [])[k - 1] || ""; } catch (x) {}
      return {els: by[k], cap: cap}; }), final: ""};
  };
  function canvas(root, order, final) { var bs = [].slice.call(root.querySelectorAll(".diagram-bmc-block"));
    var named = bs.map(function (b) { return {el: b, name: T(b.querySelector(".section-tag"))}; }), done = [], steps = [];
    order.forEach(function (rx) { var m = named.filter(function (n) { return rx.test(n.name) && done.indexOf(n) < 0; })[0];
      if (m) { done.push(m); steps.push({els: [m.el], cap: m.name + ": " + short(list(itemsOf(m.el), 2), 70)}); } });
    named.forEach(function (n) { if (done.indexOf(n) < 0) steps.push({els: [n.el], cap: n.name}); });
    return {steps: steps, final: final};
  }
  // packets for page blocks travel in an overlay over the card (straight line, centre to centre, one screen speed)
  function overlay(S) { if (S.ov) return S.ov; var r = S.root; if (getComputedStyle(r).position === "static") { S.posFix = true; r.style.position = "relative"; }
    var o = document.createElement("div"); o.className = "ha-fx"; o.setAttribute("data-html2canvas-ignore", "true");
    o.style.cssText = "position:absolute;left:0;top:0;width:0;height:0;pointer-events:none;z-index:5;"; r.appendChild(o); S.ov = o; return o; }
  function centre(S, e) { var a = S.root.getBoundingClientRect(), b = e.getBoundingClientRect(); return {x: b.left - a.left + b.width / 2 + S.root.scrollLeft, y: b.top - a.top + b.height / 2 + S.root.scrollTop}; }
  function hpass(S, from, to, st) { st = st || {}; var o = overlay(S), p0 = centre(S, from), p1 = centre(S, to), d = Math.hypot(p1.x - p0.x, p1.y - p0.y), r = st.r || 7;
    var dot = document.createElement("div"); dot.style.cssText = "position:absolute;width:" + 2 * r + "px;height:" + 2 * r + "px;margin:-" + r + "px 0 0 -" + r + "px;border-radius:50%;border:2px solid #fff;box-shadow:0 0 0 1px rgba(0,44,60,.25);background:" + (st.col || "#008A82");
    o.appendChild(dot);
    return tween(S, Math.max(250, d / 150 * 1000), function (k) { dot.style.left = (p0.x + (p1.x - p0.x) * k).toFixed(1) + "px"; dot.style.top = (p0.y + (p1.y - p0.y) * k).toFixed(1) + "px"; })
      .then(function () { dot.remove(); return tween(S, 300, function (k) { to.style.boxShadow = k < 1 ? "0 0 0 " + (3 * Math.sin(Math.PI * k)).toFixed(1) + "px rgba(0,138,130,.55)" : ""; }); }); }
  function sSave(S, e) { if (!S.hsaved.has(e)) S.hsaved.set(e, {op: e.style.opacity, bs: e.style.boxShadow, bg: e.style.outline, tf: e.style.transform, tb: e.style.transformBox, to: e.style.transformOrigin, fl: e.style.filter}); }
  function sOp(S, e, o) { sSave(S, e); e.style.opacity = o; }
  function isSvgEl(e) { return e instanceof SVGElement; }
  function runRecipe(S, my) {
    var R = RECIPES[S.type], plan = null; try { plan = R && R(S.root); } catch (x) { plan = null; }
    if (!plan || !plan.steps || !plan.steps.length) { caption(S, "", "This diagram has nothing to animate."); finish(S); return Promise.resolve(); }
    var steps = plan.steps, all = []; steps.forEach(function (st) { st.els.concat(st.dimEls || []).forEach(function (e) { if (all.indexOf(e) < 0) all.push(e); }); });
    all.forEach(function (e) { sOp(S, e, 0); });
    var chain = Promise.resolve();
    steps.forEach(function (st, idx) {
      chain = chain.then(function () {
        if (my !== S.run) throw "stop";
        caption(S, "STEP " + (idx + 1) + " / " + steps.length, st.cap || "");
        var before = []; steps.slice(0, idx).forEach(function (p) { p.els.forEach(function (e) { if (st.els.indexOf(e) < 0 && before.indexOf(e) < 0) before.push(e); }); });
        var seq = (st.seq || []).concat(st.grow || [], st.lines || [], st.pop || [], st.after || []), first = st.els.filter(function (e) { return seq.indexOf(e) < 0; });
        var fade = tween(S, 450, function (t) { first.forEach(function (e) { e.style.opacity = t.toFixed(3); }); before.forEach(function (e) { e.style.opacity = Math.max(.45, 1 - .55 * t).toFixed(3); }); });
        var go = fade;
        if (st.seq && st.seq.length) go = go.then(function () { var c = Promise.resolve(); st.seq.forEach(function (e) { c = c.then(function () { return tween(S, 260, function (t) { e.style.opacity = t.toFixed(3); }); }); }); return c; });
        if (st.dimEls && st.dimEls.length) go = go.then(function () { st.dimEls.forEach(function (e) { sOp(S, e, ".22"); if (all.indexOf(e) < 0) all.push(e); }); });
        if (st.draw) go = go.then(function () { return Promise.all(st.draw.map(function (dr) { var g = geom(dr.path); if (!g) return null;
          var xs = dr.dots.map(function (c) { return +c.getAttribute("cx"); }), x0 = Math.min.apply(null, xs), x1 = Math.max.apply(null, xs);
          dr.dots.forEach(function (c) { sOp(S, c, 0); });
          return Promise.all([drawIn(S, g, 1800), tween(S, 1800, function (k) { var x = x0 + (x1 - x0) * k; dr.dots.forEach(function (c) { if (+c.getAttribute("cx") <= x + .5) c.style.opacity = 1; }); })]); })); });
        if (st.pass) go = go.then(function () { var ps = st.pass.filter(function (p) { return p[0] && p[1]; });
          if (st.par) return Promise.all(ps.map(function (p) { return hpass(S, p[0], p[1], st.pstyle); }));
          var c = Promise.resolve(); ps.forEach(function (p) { c = c.then(function () { return hpass(S, p[0], p[1], st.pstyle); }); }); return c; });
        if (st.grow && st.grow.length) go = go.then(function () { var n = st.grow.length, each = Math.max(140, Math.min(600, 2200 / n)), c = Promise.resolve();
          st.grow.forEach(function (e) { sSave(S, e); e.style.transformBox = "fill-box"; e.style.transformOrigin = st.growFrom === "left" ? "0% 50%" : "50% 100%"; e.style.transform = st.growFrom === "left" ? "scaleX(0)" : "scaleY(0)"; e.style.opacity = 1; });
          (st.after || []).forEach(function (e) { sOp(S, e, 0); });
          st.grow.forEach(function (e, gi) { c = c.then(function () { return tween(S, each, function (t) { e.style.transform = (st.growFrom === "left" ? "scaleX(" : "scaleY(") + t.toFixed(3) + ")"; }, io); })
            .then(function () { var lab = (st.labs && st.labs[gi]) || []; lab.forEach(function (x) { x.style.opacity = 1; }); }); });
          return c; });
        if (st.lines && st.lines.length) go = go.then(function () { return Promise.all(st.lines.map(function (e) { var g = geom(e); if (!g) { e.style.opacity = 1; return null; } g.rev = false; var d = drawIn(S, g, st.lineMs || 1400); e.style.opacity = 1; return d; })); });
        if (st.pop && st.pop.length) go = go.then(function () { var each = Math.max(60, Math.min(260, 1800 / st.pop.length)), c = Promise.resolve();
          st.pop.forEach(function (e) { sOp(S, e, 0); }); st.pop.forEach(function (e) { c = c.then(function () { return tween(S, each, function (t) { e.style.opacity = t.toFixed(3); }); }); }); return c; });
        if (st.mark && st.mark.length) go = go.then(function () { return tween(S, 600, function (t) { st.mark.forEach(function (r) { sOp(S, r, 1);
          if (isSvgEl(r)) r.style.filter = t > .05 ? "drop-shadow(0 0 " + (4 * t).toFixed(1) + "px rgba(192,57,43,.95))" : ""; else r.style.outline = t > .05 ? "3px solid rgba(39,174,96," + t.toFixed(2) + ")" : ""; }); }); });
        return go.then(function () { return wait(S, 900 + 55 * words(st.cap)); });
      });
    });
    return chain.then(function () { if (my !== S.run) return;
      return tween(S, 500, function (t) { all.forEach(function (e) { e.style.opacity = Math.max(+(e.style.opacity || 0), t).toFixed(3); }); }); })
      .then(function () { if (my !== S.run) return; caption(S, "", plan.final || ""); S.running = false; S.loop = null; S.bar.classList.remove("run"); S.go.innerHTML = "&#9654; Replay"; S.keepCap = true; });
  }
  function hrestore(S) { if (!S.hsaved) return; S.hsaved.forEach(function (v, e) { e.style.opacity = v.op || ""; e.style.boxShadow = v.bs || ""; e.style.outline = v.bg || ""; e.style.transform = v.tf || ""; e.style.transformBox = v.tb || ""; e.style.transformOrigin = v.to || ""; e.style.filter = v.fl || ""; });
    S.hsaved = new Map(); if (S.ov) { S.ov.remove(); S.ov = null; } if (S.posFix) { S.root.style.position = ""; S.posFix = false; } }
  function attachRecipe(root) {
    if (root.getAttribute("data-v4") === "1" && root.querySelector("[data-anim-step]")) root.setAttribute("data-anim-type", "own_steps");   // 1.4.59
    if (root.__ha || !root.isConnected || !RECIPES[root.getAttribute("data-anim-type")] || root.closest("[data-anim-off]")) return;
    if (root.getAttribute("data-anim-type") === "generic_svg") { var gs = root.querySelector("svg"); if (!gs) return; if (kind(gs)) { root.removeAttribute("data-anim-type"); attach(gs); return; } }
    var bar = fixed([].filter.call(root.children, function (c) { return c.classList.contains("ha-static"); })[0]);
    if (!bar) { bar = makeBar(); var title = root.querySelector(".chapter-title") || root.firstElementChild;
      if (title && title.parentNode === root) root.insertBefore(bar, title.nextSibling); else root.insertBefore(bar, root.firstChild); }
    var S = state(root, bar, "recipe"); S.type = root.getAttribute("data-anim-type"); S.hsaved = new Map();
    root.querySelectorAll("svg").forEach(function (s) { s.__ha = {skip: true}; });   // the recipe owns this diagram
  }
  // 1.4.46 (owner, 25 Dec 2026): no text may run outside its drawing - it was cut off and the block below overlapped it.
  // Where a label goes past the drawing's frame, the frame grows to hold it (same scale, nothing moves).
  function fitText(svg) {
    if (svg.__haFit || svg.closest(".ha-bar,marker,defs,text") || !svg.viewBox || !svg.viewBox.baseVal || !svg.viewBox.baseVal.width) return;
    var rr = svg.getBoundingClientRect(); if (!rr.width || !rr.height) return;   // not on screen yet (a hidden tab): fitted when shown
    var v = svg.viewBox.baseVal, x0 = v.x, y0 = v.y, x1 = v.x + v.width, y1 = v.y + v.height, sm = svg.getCTM && svg.getCTM(); if (!sm) return;
    var inv = sm.inverse(), grow = false;
    [].forEach.call(svg.querySelectorAll("text"), function (t) {
      if (!t.textContent.trim() || t.closest("defs,marker,clipPath,mask,pattern,symbol") || t.closest("svg") !== svg) return;
      var b; try { b = t.getBBox(); } catch (e) { return; } var m = t.getCTM && t.getCTM(); if (!m || !(b.width || b.height)) return;
      var k = inv.multiply(m);
      [[b.x, b.y], [b.x + b.width, b.y], [b.x, b.y + b.height], [b.x + b.width, b.y + b.height]].forEach(function (p) {
        var px = k.a * p[0] + k.c * p[1] + k.e, py = k.b * p[0] + k.d * p[1] + k.f;
        if (px < x0 - 3) { x0 = px - 6; grow = true; } if (px > x1 + 3) { x1 = px + 6; grow = true; }
        if (py < y0 - 3) { y0 = py - 6; grow = true; } if (py > y1 + 3) { y1 = py + 6; grow = true; } }); });
    svg.__haFit = true; if (!grow) return;
    var fw = (x1 - x0) / v.width, fh = (y1 - y0) / v.height;
    svg.setAttribute("viewBox", [x0, y0, x1 - x0, y1 - y0].map(function (n) { return +n.toFixed(1); }).join(" "));
    ["width", "height"].forEach(function (a, i) { var n = parseFloat(svg.getAttribute(a)); if (n > 0 && !/%/.test(svg.getAttribute(a))) svg.setAttribute(a, Math.round(n * (i ? fh : fw))); });
  }
  function scan(root) { css(); (root || document).querySelectorAll("svg").forEach(function (s) { try { fitText(s); } catch (x) {} });
    (root || document).querySelectorAll("[data-anim-type]").forEach(function (r) { try { attachRecipe(r); } catch (x) {} });
    (root || document).querySelectorAll("svg").forEach(function (s) { try { attach(s); } catch (x) {} }); }
  function stopAll() { document.querySelectorAll("svg,[data-anim-type]").forEach(function (s) { if (s.__ha && s.__ha.bar) stop(s.__ha); }); }
  var pending = 0, queue = [];
  function watch() { if (!window.MutationObserver || !document.body) return;
    document.addEventListener("shown.bs.tab", function () { setTimeout(function () { document.querySelectorAll("svg").forEach(function (s) { try { fitText(s); } catch (x) {} }); }, 120); });   // 1.4.46: drawings in a tab that was hidden
    new MutationObserver(function (recs) {
      for (var i = 0; i < recs.length; i++) { var a = recs[i].addedNodes; for (var j = 0; j < a.length; j++) { var n = a[j];
        if (n.nodeType !== 1 || n.closest(".ha-fx,.ha-bar")) continue;
        if (n.matches("svg,[data-anim-type]") || n.querySelector("svg,[data-anim-type]")) queue.push(n); } }
      if (!queue.length || pending) return;
      pending = setTimeout(function () { pending = 0; var q = queue; queue = []; css();
        q.forEach(function (n) { if (!n.isConnected) return;
          (n.matches("svg") ? [n] : [].slice.call(n.querySelectorAll("svg"))).forEach(function (sv) { try { fitText(sv); } catch (x) {} });
          if (n.matches("[data-anim-type]")) { try { attachRecipe(n); } catch (x) {} }
          n.querySelectorAll("[data-anim-type]").forEach(function (r) { try { attachRecipe(r); } catch (x) {} });
          (n.matches("svg") ? [n] : [].slice.call(n.querySelectorAll("svg"))).forEach(function (sv) { try { fitText(sv); } catch (x) {} try { attach(sv); } catch (x) {} }); }); }, 300);
    }).observe(document.body, {childList: true, subtree: true}); }
  // test hook: play to a fixed clock time (used by the app's own frame tests)
  function seek(svg, ms) { var S = svg.__ha; if (S && S.skip) S = null; if (!S) return Promise.resolve(-1); S.seeking = true; start(S); S.paused = true; var t = 0;
    return (function step() { if (t >= ms) return Promise.resolve(S.clock); tick(S, 20); t += 20; return new Promise(function (r) { setTimeout(r, 0); }).then(step); })(); }
  function staticBar(lab) {   // 1.4.46: the bar as plain HTML for a saved page (Play + Speed only)
    return '<div class="ha-bar ha-static"><span class="ha-lab">' + String(lab || "").replace(/[<&]/g, "") + '</span><button type="button" class="ha-go">&#9654; Play</button>' +
      '<label>Speed <input type="range" min="0" max="3" step="1" value="2"></label><span class="ha-sp">1x</span>' +
      '<noscript><span style="font-size:11.5px;color:#5E6E73">The animation needs JavaScript: open this file in a browser (not a preview window).</span></noscript></div>';
  }
  return {css: CSS, staticBar: staticBar, scan: scan, stopAll: stopAll, watch: watch, seek: seek, _stats: function () { return {live: live.length, running: live.filter(function (S) { return S.running; }).length}; }};
};
(function () {
  if (window.HubAnim) return; window.HubAnim = window.HubAnimFactory();
  function go() { window.HubAnim.scan(document); window.HubAnim.watch(); }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", go); else go();
})();
