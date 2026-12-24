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
    if (svg.closest(".tds-stage,[data-anim-off],.ha-skip") || svg.classList.contains("td-svg") || svg.classList.contains("main-svg")) return null;
    var v = vb(svg); if (v[2] < 260 && (svg.clientWidth || 0) < 260) { if ((svg.clientWidth || 0) > 0 || v[2] > 0) svg.__haNo = true; return null; }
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
    live.forEach(function (S) { if (S.running && !S.paused) tick(S, dt * S.speed); }); raf = live.some(function (S) { return S.running; }) ? requestAnimationFrame(frame) : 0; if (!raf) lastTs = 0; }
  function kick() { if (!raf) { lastTs = 0; raf = requestAnimationFrame(frame); } }
  // ---- geometry of an arrow: from its source to its target ----
  function geom(e) {
    var L = 0; try { L = e.getTotalLength(); } catch (x) {} if (!(L > 4)) return null;
    var rev = !e.hasAttribute("marker-end") && e.hasAttribute("marker-start");
    var col = e.getAttribute("stroke"); if (!col || col === "none" || /^url/.test(col)) { try { col = getComputedStyle(e).stroke; } catch (x) {} }
    if (!col || col === "none" || /^url/.test(col)) col = "#008A82";
    var p0 = e.getPointAtLength(rev ? L : 0);
    return {e: e, L: L, rev: rev, col: col, x0: p0.x, y0: p0.y, at: function (k) { return e.getPointAtLength(rev ? L * (1 - k) : L * k); }};
  }
  function order(gs, v) { var wide = v[2] >= v[3]; return gs.sort(function (a, b) { return wide ? (a.x0 - b.x0) || (a.y0 - b.y0) : (a.y0 - b.y0) || (a.x0 - b.x0); }); }
  // ---- remembering and restoring what the animation touches ----
  function setOp(S, e, o) { if (!S.saved.has(e)) S.saved.set(e, {o: e.getAttribute("opacity")}); e.setAttribute("opacity", o); }
  function restore(S) {
    if (S.drawSaved) S.drawSaved = null;
    S.saved.forEach(function (v, e) { if (v.o == null) e.removeAttribute("opacity"); else e.setAttribute("opacity", v.o);
      if ("dash" in v) { if (v.dash == null) e.removeAttribute("stroke-dasharray"); else e.setAttribute("stroke-dasharray", v.dash); e.removeAttribute("stroke-dashoffset");
        if (v.me) e.setAttribute("marker-end", v.me); if (v.ms) e.setAttribute("marker-start", v.ms); } });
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
  function dot(S, g) { return el("circle", {r: S.r, fill: g.col, stroke: "#fff", "stroke-width": Math.max(1.2, S.r / 3.2), "pointer-events": "none"}, S.fx); }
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
        return fade.then(function () { return Promise.all(gs.map(function (g) { return drawIn(S, g, 550); })); })
          .then(function () { return Promise.all(gs.map(function (g) { return Promise.all([0, 1, 2].map(function (d) { return wait(S, d * 320).then(function () { return send(S, g); }); })); })); })
          .then(function () { return wait(S, 900 + 55 * words(caps[idx])); });
      });
    });
    return chain.then(function () { if (my !== S.run) throw "stop";
      return tween(S, 500, function (t) { els.forEach(function (e) { e.setAttribute("opacity", Math.max(+e.getAttribute("opacity"), .5 + .5 * t).toFixed(3)); }); }); })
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
  function runReveal(S, my) { var v = vb(S.svg); caption(S, "", "Built in reading order");
    return wipe(S, v, 1800).then(function () { if (my === S.run) finish(S); }); }
  function finish(S) { S.running = false; S.loop = null; S.bar.classList.remove("run"); S.go.innerHTML = "&#9654; Replay"; restore(S); if (S.kind === "recipe") hrestore(S); }
  function start(S) {
    stop(S); S.run = (S.run || 0) + 1; var my = S.run, v = S.svg ? vb(S.svg) : [0, 0, 1, 1];
    if (S.kind !== "recipe") {
      S.fx = el("g", {"class": "ha-fx", "pointer-events": "none", "data-html2canvas-ignore": "true"}, S.svg);
      S.r = Math.max(3.5, Math.min(9, v[2] / 170));
      S.spd = 130 * v[2] / Math.max(1, S.svg.getBoundingClientRect().width || v[2]);   // svg units per second for 130 screen px/s
    }
    S.clock = 0; S.tw = []; S.loop = null; S.running = true; S.paused = false; S.pause.textContent = "Pause";
    S.bar.classList.add("run"); if (live.indexOf(S) < 0) live.push(S); kick();
    (S.kind === "recipe" ? runRecipe : S.kind === "steps" ? runSteps : S.kind === "flow" ? runFlow : runReveal)(S, my).catch(function () {});
  }
  function stop(S) { S.run = (S.run || 0) + 1; S.running = false; S.loop = null; S.tw = []; S.bar.classList.remove("run"); S.go.innerHTML = "&#9654; Play"; restore(S); if (S.kind === "recipe") hrestore(S); }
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
    var lab = bar.querySelector(".ha-lab"); if (lab) lab.textContent = k === "flow" ? "Animation available: arrow flow" : "Animation available: step by step";
    S.go.addEventListener("click", function () { start(S); });
    bar.querySelector(".ha-stop").addEventListener("click", function () { stop(S); caption(S, "", ""); });
    S.pause.addEventListener("click", function () { S.paused = !S.paused; S.pause.textContent = S.paused ? "Continue" : "Pause"; kick(); });
    var sl = bar.querySelector(".ha-speed"), lab = bar.querySelector(".ha-sp");
    sl.addEventListener("input", function () { S.speed = SPEEDS[+sl.value] || 1; lab.textContent = S.speed + "x"; });
    return S;
  }
  function attach(svg) {
    if (svg.__ha || svg.__haNo || !svg.isConnected) return; if (svg.closest("[data-anim-type]")) return; var k = kind(svg); if (!k) return;
    var bar = makeBar(); svg.parentNode.insertBefore(bar, svg); state(svg, bar, k);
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
  function sOp(S, e, o) { if (!S.hsaved.has(e)) S.hsaved.set(e, {op: e.style.opacity, bs: e.style.boxShadow, bg: e.style.outline}); e.style.opacity = o; }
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
        var seq = st.seq || [], first = st.els.filter(function (e) { return seq.indexOf(e) < 0; });
        var fade = tween(S, 450, function (t) { first.forEach(function (e) { e.style.opacity = t.toFixed(3); }); before.forEach(function (e) { e.style.opacity = Math.max(.45, 1 - .55 * t).toFixed(3); }); });
        var go = fade;
        if (seq.length) go = go.then(function () { var c = Promise.resolve(); seq.forEach(function (e) { c = c.then(function () { return tween(S, 260, function (t) { e.style.opacity = t.toFixed(3); }); }); }); return c; });
        if (st.dimEls && st.dimEls.length) go = go.then(function () { st.dimEls.forEach(function (e) { sOp(S, e, ".22"); if (all.indexOf(e) < 0) all.push(e); }); });
        if (st.draw) go = go.then(function () { return Promise.all(st.draw.map(function (dr) { var g = geom(dr.path); if (!g) return null;
          var xs = dr.dots.map(function (c) { return +c.getAttribute("cx"); }), x0 = Math.min.apply(null, xs), x1 = Math.max.apply(null, xs);
          dr.dots.forEach(function (c) { sOp(S, c, 0); });
          return Promise.all([drawIn(S, g, 1800), tween(S, 1800, function (k) { var x = x0 + (x1 - x0) * k; dr.dots.forEach(function (c) { if (+c.getAttribute("cx") <= x + .5) c.style.opacity = 1; }); })]); })); });
        if (st.pass) go = go.then(function () { var ps = st.pass.filter(function (p) { return p[0] && p[1]; });
          if (st.par) return Promise.all(ps.map(function (p) { return hpass(S, p[0], p[1], st.pstyle); }));
          var c = Promise.resolve(); ps.forEach(function (p) { c = c.then(function () { return hpass(S, p[0], p[1], st.pstyle); }); }); return c; });
        if (st.mark && st.mark.length) go = go.then(function () { return tween(S, 600, function (t) { st.mark.forEach(function (r) { sOp(S, r, 1); r.style.outline = t > .05 ? "3px solid rgba(39,174,96," + t.toFixed(2) + ")" : ""; }); }); });
        return go.then(function () { return wait(S, 900 + 55 * words(st.cap)); });
      });
    });
    return chain.then(function () { if (my !== S.run) return;
      return tween(S, 500, function (t) { all.forEach(function (e) { e.style.opacity = Math.max(+(e.style.opacity || 0), t).toFixed(3); }); }); })
      .then(function () { if (my !== S.run) return; caption(S, "", plan.final || ""); S.running = false; S.loop = null; S.bar.classList.remove("run"); S.go.innerHTML = "&#9654; Replay"; S.keepCap = true; });
  }
  function hrestore(S) { if (!S.hsaved) return; S.hsaved.forEach(function (v, e) { e.style.opacity = v.op || ""; e.style.boxShadow = v.bs || ""; e.style.outline = v.bg || ""; });
    S.hsaved = new Map(); if (S.ov) { S.ov.remove(); S.ov = null; } if (S.posFix) { S.root.style.position = ""; S.posFix = false; } }
  function attachRecipe(root) {
    if (root.__ha || !root.isConnected || !RECIPES[root.getAttribute("data-anim-type")]) return;
    var bar = makeBar(); var title = root.querySelector(".chapter-title") || root.firstElementChild;
    if (title && title.parentNode === root) root.insertBefore(bar, title.nextSibling); else root.insertBefore(bar, root.firstChild);
    var S = state(root, bar, "recipe"); S.type = root.getAttribute("data-anim-type"); S.hsaved = new Map();
    root.querySelectorAll("svg").forEach(function (s) { s.__ha = {skip: true}; });   // the recipe owns this diagram
  }
  function scan(root) { css(); (root || document).querySelectorAll("[data-anim-type]").forEach(function (r) { try { attachRecipe(r); } catch (x) {} });
    (root || document).querySelectorAll("svg").forEach(function (s) { try { attach(s); } catch (x) {} }); }
  function stopAll() { document.querySelectorAll("svg,[data-anim-type]").forEach(function (s) { if (s.__ha && s.__ha.bar) stop(s.__ha); }); }
  var pending = 0, queue = [];
  function watch() { if (!window.MutationObserver || !document.body) return;
    new MutationObserver(function (recs) {
      for (var i = 0; i < recs.length; i++) { var a = recs[i].addedNodes; for (var j = 0; j < a.length; j++) { var n = a[j];
        if (n.nodeType !== 1 || n.closest(".ha-fx,.ha-bar")) continue;
        if (n.matches("svg,[data-anim-type]") || n.querySelector("svg,[data-anim-type]")) queue.push(n); } }
      if (!queue.length || pending) return;
      pending = setTimeout(function () { pending = 0; var q = queue; queue = []; css();
        q.forEach(function (n) { if (!n.isConnected) return;
          if (n.matches("[data-anim-type]")) { try { attachRecipe(n); } catch (x) {} }
          n.querySelectorAll("[data-anim-type]").forEach(function (r) { try { attachRecipe(r); } catch (x) {} });
          (n.matches("svg") ? [n] : [].slice.call(n.querySelectorAll("svg"))).forEach(function (sv) { try { attach(sv); } catch (x) {} }); }); }, 300);
    }).observe(document.body, {childList: true, subtree: true}); }
  // test hook: play to a fixed clock time (used by the app's own frame tests)
  function seek(svg, ms) { var S = svg.__ha; if (S && S.skip) S = null; if (!S) return Promise.resolve(-1); start(S); S.paused = true; var t = 0;
    return (function step() { if (t >= ms) return Promise.resolve(S.clock); tick(S, 20); t += 20; return new Promise(function (r) { setTimeout(r, 0); }).then(step); })(); }
  return {scan: scan, stopAll: stopAll, watch: watch, seek: seek, _stats: function () { return {live: live.length, running: live.filter(function (S) { return S.running; }).length}; }};
};
(function () {
  if (window.HubAnim) return; window.HubAnim = window.HubAnimFactory();
  function go() { window.HubAnim.scan(document); window.HubAnim.watch(); }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", go); else go();
})();
