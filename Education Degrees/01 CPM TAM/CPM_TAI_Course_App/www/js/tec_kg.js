// www/js/tec_kg.js - interactive knowledge graph, adapted from bos_kg_live.js of the Atera Operations Hub app
// (layout without overlaps, drag, pan, zoom, "Desenredar" and "Ajustar"), in the Neural colours of this app.
// TecKG.mount(el, {nodes:[{id,label,color,r}], links:[{source,target,w}], directed:false, height}).
// Elements <div class="tec-kg" data-kg='{...}'> are mounted automatically when they become visible.
// www/js/bos_kg_live.js  (20 Dec 2026, R app 1.4.19)
// Knowledge graphs: "Untangle" layout without overlaps, and a self-contained interactive graph for the saved HTML.
//   BosKG.untangle(nodes, links, W, H, opts) -> sets n.x / n.y so circles AND their labels do not overlap and links
//       are spread out (force layout with label-box collision, then an overlap-removal pass). No libraries.
//   BosKG.mount(el, data)   -> draws an interactive SVG graph (drag nodes, drag background to pan, wheel / pinch zoom,
//       "Untangle" and "Fit" buttons) from {nodes:[{id,label,type,color,r,x,y}], links:[{source,target,predicate}],
//       showLabels}. Used by the saved HTML of the D3 and Cytoscape tabs, so the saved file keeps the layout the user
//       arranged in the app and can still be rearranged.
// The whole factory is also written into each saved HTML page (BosKGFactory.toString()), so the page works offline.
window.TecKGFactory = function () {
  var NS = "http://www.w3.org/2000/svg";
  function textW(s, fs) { return Math.max(8, String(s || "").length * fs * 0.56); }
  function box(n) {   // circle plus the label to its right, as a rectangle around the node centre
    var r = n.r || 10, lw = textW(n.label, 11);
    return { l: r + 4 + lw, r0: r };
  }
  function untangle(nodes, links, W, H, o) {
    o = o || {};
    var N = nodes.length; if (!N) return;
    var byId = {}; nodes.forEach(function (n, i) { byId[n.id] = n; n._i = i; });
    var L = links.filter(function (l) { return byId[sid(l.source)] && byId[sid(l.target)]; });
    var k = (o.spread || 1) * Math.max(85, Math.min(150, Math.sqrt(W * H / N) * 0.55));
    // start: keep the current positions when there are some, else a circle
    var cx = W / 2, cy = H / 2;
    nodes.forEach(function (n, i) {
      if (!(isFinite(n.x) && isFinite(n.y)) || o.fresh) { var a = 2 * Math.PI * i / N; n.x = cx + Math.cos(a) * k * 1.6; n.y = cy + Math.sin(a) * k * 1.6; }
    });
    var t = k * 2, iters = o.iters || 420;
    for (var it = 0; it < iters; it++) {
      var dx = new Float64Array(N), dy = new Float64Array(N);
      for (var i = 0; i < N; i++) for (var j = i + 1; j < N; j++) {
        var a = nodes[i], b = nodes[j], ex = a.x - b.x, ey = a.y - b.y, d2 = ex * ex + ey * ey + 0.01, d = Math.sqrt(d2);
        if (d > 5 * k) continue; var f = k * k / d * 1.4;
        dx[i] += ex / d * f; dy[i] += ey / d * f; dx[j] -= ex / d * f; dy[j] -= ey / d * f;
      }
      L.forEach(function (l) {
        var a = byId[sid(l.source)], b = byId[sid(l.target)]; if (a === b) return;
        var ex = a.x - b.x, ey = a.y - b.y, d = Math.sqrt(ex * ex + ey * ey) + 0.01, f = d * d / k * 0.9;
        dx[a._i] -= ex / d * f; dy[a._i] -= ey / d * f; dx[b._i] += ex / d * f; dy[b._i] += ey / d * f;
      });
      for (i = 0; i < N; i++) {   // gentle pull to the centre keeps separate pieces together
        dx[i] += (cx - nodes[i].x) * 0.07 * k / 50; dy[i] += (cy - nodes[i].y) * 0.07 * k / 50;
        var m = Math.sqrt(dx[i] * dx[i] + dy[i] * dy[i]) + 0.01, s = Math.min(m, t) / m;
        nodes[i].x += dx[i] * s; nodes[i].y += dy[i] * s;
      }
      t = Math.max(1, t * 0.985);
    }
    // overlap removal: circle + label boxes (label sits to the right of the circle)
    for (var pass = 0; pass < 160; pass++) {
      var moved = false;
      for (i = 0; i < N; i++) for (j = i + 1; j < N; j++) {
        var A = nodes[i], B = nodes[j], ba = box(A), bb = box(B);
        var ax0 = A.x - ba.r0 - 6, ax1 = A.x + ba.l + 6, ay0 = A.y - ba.r0 - 8, ay1 = A.y + ba.r0 + 8;
        var bx0 = B.x - bb.r0 - 6, bx1 = B.x + bb.l + 6, by0 = B.y - bb.r0 - 8, by1 = B.y + bb.r0 + 8;
        var ox = Math.min(ax1, bx1) - Math.max(ax0, bx0), oy = Math.min(ay1, by1) - Math.max(ay0, by0);
        if (ox > 0 && oy > 0) {
          moved = true;
          if (oy < ox) { var sy = (A.y < B.y ? -1 : 1) * (oy / 2 + 1); A.y += sy; B.y -= sy; }
          else { var sx = (A.x < B.x ? -1 : 1) * (ox / 2 + 1); A.x += sx; B.x -= sx; }
        }
      }
      if (!moved) break;
    }
    nodes.forEach(function (n) { delete n._i; });
  }
  function sid(v) { return (v && typeof v === "object") ? v.id : v; }
  function bounds(nodes) {
    var x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    nodes.forEach(function (n) { var b = box(n); x0 = Math.min(x0, n.x - b.r0); x1 = Math.max(x1, n.x + b.l); y0 = Math.min(y0, n.y - b.r0 - 4); y1 = Math.max(y1, n.y + b.r0 + 4); });
    return { x0: x0, y0: y0, x1: x1, y1: y1 };
  }
  function el(tag, attrs, parent) { var e = document.createElementNS(NS, tag); for (var k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; }
  function mount(host, data) {
    host.innerHTML = "";
    var nodes = data.nodes.map(function (n) { return { id: n.id, label: n.label, type: n.type, color: n.color || "#3E93EF", r: n.r || 10, x: +n.x, y: +n.y, desc: n.desc || "" }; });
    var byId = {}; nodes.forEach(function (n) { byId[n.id] = n; });
    var links = data.links.filter(function (l) { return byId[sid(l.source)] && byId[sid(l.target)]; }).map(function (l) { return { s: byId[sid(l.source)], t: byId[sid(l.target)], p: l.predicate || "", w: l.w || 1 }; });
    var H = data.height || 640;
    var bar = document.createElement("div"); bar.style.cssText = "display:flex;gap:8px;align-items:center;margin:0 0 6px;flex-wrap:wrap;font:13px Segoe UI,Helvetica,Arial,sans-serif;";
    function btn(txt, fn, bg) { var b = document.createElement("button"); b.type = "button"; b.textContent = txt; b.style.cssText = "border:0;border-radius:6px;padding:6px 12px;color:#fff;cursor:pointer;font-weight:600;background:" + (bg || "#3E93EF"); b.onclick = fn; bar.appendChild(b); return b; }
    var hint = document.createElement("span"); hint.style.color = "#5d6d75"; hint.textContent = "Arrastra un t\u00e9rmino para moverlo, arrastra el fondo para desplazarte y usa la rueda para acercar.";
    var svg = el("svg", { width: "100%", height: H, style: "background:#F7F9FC;border:1px solid #E2E6EC;border-radius:8px;touch-action:none;cursor:grab;font-family:Segoe UI,Helvetica,Arial,sans-serif" });
    var defs = el("defs", {}, svg), mk = el("marker", { id: "bkgArrow" + Math.random().toString(36).slice(2, 7), viewBox: "0 -5 10 10", refX: 10, refY: 0, markerWidth: 7, markerHeight: 7, orient: "auto" }, defs);
    el("path", { d: "M0,-5L10,0L0,5", fill: "#8a9aa0" }, mk);
    var g = el("g", {}, svg), gl = el("g", {}, g), gp = el("g", {}, g), gn = el("g", {}, g);
    var view = { k: 1, x: 0, y: 0 };
    function applyView() { g.setAttribute("transform", "translate(" + view.x + "," + view.y + ") scale(" + view.k + ")"); }
    links.forEach(function (l) { var la = { stroke: "#A9B4C4", "stroke-width": Math.min(6, 1 + Math.log(1 + (l.w || 1))), "stroke-opacity": 0.75 }; if (data.directed !== false) la["marker-end"] = "url(#" + mk.id + ")"; l.line = el("line", la, gl);
      if (data.showLabels !== false && l.p) { l.txt = el("text", { "font-size": 10, fill: "#55656b", "text-anchor": "middle", "paint-order": "stroke", stroke: "#fff", "stroke-width": 3 }, gp); l.txt.textContent = l.p; } });
    nodes.forEach(function (n) {
      n.g = el("g", { style: "cursor:pointer" }, gn);
      el("circle", { r: n.r, fill: n.color, stroke: "#fff", "stroke-width": 1.5 }, n.g);
      var t = el("text", { x: n.r + 4, y: 4, "font-size": 11, fill: "#0F4C81", "paint-order": "stroke", stroke: "#fff", "stroke-width": 3 }, n.g); t.textContent = n.label;
      var ti = el("title", {}, n.g); ti.textContent = n.label + (n.type ? " (" + n.type + ")" : "") + (n.desc ? "\n" + n.desc : "");
    });
    function draw() {
      nodes.forEach(function (n) { n.g.setAttribute("transform", "translate(" + n.x + "," + n.y + ")"); });
      links.forEach(function (l) {
        var dx = l.t.x - l.s.x, dy = l.t.y - l.s.y, d = Math.sqrt(dx * dx + dy * dy) || 1;
        var x2 = l.t.x - dx / d * (l.t.r + 2), y2 = l.t.y - dy / d * (l.t.r + 2);
        l.line.setAttribute("x1", l.s.x + dx / d * l.s.r); l.line.setAttribute("y1", l.s.y + dy / d * l.s.r); l.line.setAttribute("x2", x2); l.line.setAttribute("y2", y2);
        if (l.txt) { l.txt.setAttribute("x", (l.s.x + l.t.x) / 2); l.txt.setAttribute("y", (l.s.y + l.t.y) / 2 - 3); }
      });
    }
    function fit() {
      var W = host.clientWidth || 900, b = bounds(nodes), bw = b.x1 - b.x0 + 40, bh = b.y1 - b.y0 + 40;
      view.k = Math.min(2, W / bw, H / bh); view.x = (W - (b.x0 + b.x1) * view.k) / 2; view.y = (H - (b.y0 + b.y1) * view.k) / 2; applyView();
    }
    btn("Desenredar (sin traslapes)", function () { untangle(nodes, links.map(function (l) { return { source: l.s.id, target: l.t.id }; }), host.clientWidth || 900, H, { fresh: true }); draw(); fit(); });
    btn("Ajustar a la vista", fit, "#0F4C81");
    bar.appendChild(hint); host.appendChild(bar); host.appendChild(svg);
    // dragging: a node moves itself; the background pans
    var drag = null;
    function pt(ev) { var r = svg.getBoundingClientRect(), p = ev.touches ? ev.touches[0] : ev; return { x: (p.clientX - r.left - view.x) / view.k, y: (p.clientY - r.top - view.y) / view.k, sx: p.clientX, sy: p.clientY }; }
    svg.addEventListener("pointerdown", function (ev) {
      var hit = null; nodes.forEach(function (n) { if (n.g.contains(ev.target)) hit = n; });
      var p = pt(ev); drag = hit ? { n: hit, ox: p.x - hit.x, oy: p.y - hit.y } : { pan: true, sx: p.sx, sy: p.sy, vx: view.x, vy: view.y };
      svg.setPointerCapture && svg.setPointerCapture(ev.pointerId); svg.style.cursor = "grabbing";
    });
    svg.addEventListener("pointermove", function (ev) {
      if (!drag) return; var p = pt(ev);
      if (drag.n) { drag.n.x = p.x - drag.ox; drag.n.y = p.y - drag.oy; draw(); }
      else { view.x = drag.vx + (p.sx - drag.sx); view.y = drag.vy + (p.sy - drag.sy); applyView(); }
    });
    svg.addEventListener("pointerup", function () { drag = null; svg.style.cursor = "grab"; });
    svg.addEventListener("wheel", function (ev) {
      ev.preventDefault(); var r = svg.getBoundingClientRect(), mx = ev.clientX - r.left, my = ev.clientY - r.top, f = ev.deltaY < 0 ? 1.12 : 1 / 1.12;
      var k2 = Math.max(0.2, Math.min(4, view.k * f)); view.x = mx - (mx - view.x) * k2 / view.k; view.y = my - (my - view.y) * k2 / view.k; view.k = k2; applyView();
    }, { passive: false });
    if (!nodes.every(function (n) { return isFinite(n.x) && isFinite(n.y); })) untangle(nodes, links.map(function (l) { return { source: l.s.id, target: l.t.id }; }), host.clientWidth || 900, H, { fresh: true });
    draw(); setTimeout(fit, 0);
    return { nodes: nodes };
  }
  return { untangle: untangle, mount: mount };
};
window.TecKG = window.TecKG || window.TecKGFactory();

// auto-mount: any visible .tec-kg that has not been drawn yet
(function () {
  function mountAll() {
    document.querySelectorAll(".tec-kg:not([data-mounted])").forEach(function (host) {
      if (!host.offsetParent || host.clientWidth < 50) return;
      try { var d = JSON.parse(host.getAttribute("data-kg")); host.setAttribute("data-mounted", "1"); window.TecKG.mount(host, d); } catch (e) { console.log("TecKG", e); }
    });
  }
  setInterval(mountAll, 700);
  document.addEventListener("shown.bs.tab", function () { setTimeout(mountAll, 60); });
})();
