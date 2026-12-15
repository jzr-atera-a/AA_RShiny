// www/js/bos_save.js - the standard Save bars (same as the Android app's assets/web/export_snapshot.js).
//
//   bosWholePng(targetId)  a PNG (data URL) of the WHOLE visual, not only the part on the screen: a copy of it is put
//                          in a hidden box of this page (boxes that scroll or clip opened up, a Cytoscape graph as a
//                          picture of the whole graph, a zoomed / panned SVG shown whole, MathJax glyphs inside each
//                          formula), the box is widened until nothing sticks out, and html2canvas photographs it at a
//                          fixed scale. The page's own CSS applies, so it looks as on screen.
//   bosSnapshot(targetId)  the same copy as a self-contained HTML page (the page's CSS inlined), its text as Markdown,
//                          its title and its folder labels (data-drive-*, data-save-path).
//   bosStdSave(bar, target, dest)   the Knowledge pages' Save bar (R/utils_std_save.R std_bar_ui): takes the picture
//                          and the copy, then hands everything to the R server (input "bos_std_job"), which makes the
//                          files and saves them in the folder, to Google Drive, or as a zip download.
(function () {
  "use strict";

  function clips(el) {
    var cs = window.getComputedStyle(el);
    var cx = /^(auto|scroll|hidden|clip)$/.test(cs.overflowX), cy = /^(auto|scroll|hidden|clip)$/.test(cs.overflowY);
    return (cx && el.scrollWidth > el.clientWidth + 1) || (cy && el.scrollHeight > el.clientHeight + 1);
  }

  // The whole drawing of an SVG whose content reaches outside what it shows (pan, zoom, nodes pushed out).
  function fitSvg(svg, copy) {
    // charts that always show all of themselves keep their own layout (Plotly's stacked layers, MathJax formulas)
    if (svg.closest && (svg.closest(".js-plotly-plot") || svg.closest("mjx-container") || svg.closest(".leaflet-container") || svg.classList.contains("main-svg"))) return;
    var r = svg.getBoundingClientRect();
    if (r.width < 60 || r.height < 40) return; // icons
    var bb;
    try { bb = svg.getBBox(); } catch (e) { return; }
    if (!bb || bb.width <= 0 || bb.height <= 0) return;
    var vb = svg.viewBox && svg.viewBox.baseVal && svg.viewBox.baseVal.width > 0 ? svg.viewBox.baseVal : null;
    var vx = vb ? vb.x : 0, vy = vb ? vb.y : 0, vw = vb ? vb.width : r.width, vh = vb ? vb.height : r.height;
    var tol = Math.max(vw, vh) * 0.01 + 1;
    if (bb.x >= vx - tol && bb.y >= vy - tol && bb.x + bb.width <= vx + vw + tol && bb.y + bb.height <= vy + vh + tol) return;
    var pad = Math.max(bb.width, bb.height) * 0.02 + 6;
    var x = bb.x - pad, y = bb.y - pad, w = bb.width + 2 * pad, h = bb.height + 2 * pad;
    copy.setAttribute("viewBox", x + " " + y + " " + w + " " + h);
    copy.setAttribute("preserveAspectRatio", "xMidYMid meet");
    var outW = Math.max(r.width, 320);
    copy.setAttribute("width", String(Math.round(outW)));
    copy.setAttribute("height", String(Math.round(outW * h / w)));
    copy.style.width = Math.round(outW) + "px";
    copy.style.height = Math.round(outW * h / w) + "px";
    copy.style.maxHeight = "none";
    copy.style.maxWidth = "none";
    copy.setAttribute("data-xfit", "1");
  }

  function imgFor(src, rect, el) {
    var img = document.createElement("img");
    img.src = src;
    img.setAttribute("style", el.getAttribute("style") || "");
    img.className = el.className && typeof el.className === "string" ? el.className : "";
    img.style.width = Math.round(rect.width) + "px";
    img.style.height = Math.round(rect.height) + "px";
    return img;
  }

  // The visual's text as Markdown (headings, paragraphs, lists, tables, code), for Word / Markdown / Text / Excel.
  function toMd(root) {
    var out = [];
    function inline(n) {
      var t = "";
      n.childNodes.forEach(function (c) {
        if (c.nodeType === 3) { t += c.nodeValue; return; }
        if (c.nodeType !== 1 || hidden(c)) return;
        var tag = c.tagName.toLowerCase();
        if (tag === "br") t += "\n";
        else if (tag === "b" || tag === "strong") { var x = inline(c).trim(); t += x ? "**" + x + "**" : ""; }
        else if (tag === "i" || tag === "em") { var y = inline(c).trim(); t += y ? "*" + y + "*" : ""; }
        else if (tag === "code") t += "`" + c.textContent + "`";
        else if (tag === "script" || tag === "style" || tag === "svg" || tag === "canvas") return;
        else t += inline(c);
      });
      return t;
    }
    function hidden(e) { try { var cs = window.getComputedStyle(e); return cs.display === "none" || cs.visibility === "hidden"; } catch (x) { return false; } }
    function clean(t) { return t.replace(/[ \t\u00a0]+/g, " ").replace(/ *\n */g, "\n").trim(); }
    function cell(t) { return clean(t).replace(/\n+/g, " ").replace(/\|/g, "\\|"); }
    function walk(n, depth) {
      n.childNodes.forEach(function (c) {
        if (c.nodeType === 3) { var tx = clean(c.nodeValue); if (tx) out.push(tx); return; }
        if (c.nodeType !== 1 || hidden(c)) return;
        var tag = c.tagName.toLowerCase();
        if (/^h[1-6]$/.test(tag)) { var h = clean(inline(c)); if (h) out.push("\n" + "#".repeat(Math.min(3, +tag[1])) + " " + h + "\n"); }
        else if (tag === "p" || tag === "blockquote" || tag === "figcaption" || tag === "summary" || tag === "label") { var p = clean(inline(c)); if (p) out.push("\n" + p + "\n"); }
        else if (tag === "li") {
          var own = "", sub = [];
          c.childNodes.forEach(function (k) { if (k.nodeType === 1 && /^(ul|ol)$/i.test(k.tagName)) sub.push(k); else if (k.nodeType === 3) own += k.nodeValue; else if (k.nodeType === 1 && !hidden(k)) own += inline(k); });
          var ordered = c.parentNode && c.parentNode.tagName === "OL";
          var idx = Array.prototype.indexOf.call(c.parentNode.children, c) + 1;
          out.push("  ".repeat(depth) + (ordered ? idx + ". " : "- ") + clean(own).replace(/\n+/g, " "));
          sub.forEach(function (k) { walk(k, depth + 1); });
        }
        else if (tag === "ul" || tag === "ol") { out.push(""); walk(c, depth); out.push(""); }
        else if (tag === "pre") out.push("\n```\n" + c.textContent.replace(/\n$/, "") + "\n```\n");
        else if (tag === "table") {
          var rows = [];
          c.querySelectorAll("tr").forEach(function (tr) { var r = []; tr.querySelectorAll("th,td").forEach(function (td) { r.push(cell(inline(td))); }); if (r.length) rows.push(r); });
          if (rows.length) {
            var n2 = Math.max.apply(null, rows.map(function (r) { return r.length; }));
            rows = rows.map(function (r) { while (r.length < n2) r.push(""); return r; });
            out.push("\n| " + rows[0].join(" | ") + " |\n|" + rows[0].map(function () { return " --- "; }).join("|") + "|");
            for (var i = 1; i < rows.length; i++) out.push("| " + rows[i].join(" | ") + " |");
            out.push("");
          }
        }
        else if (tag === "script" || tag === "style" || tag === "svg" || tag === "canvas" || tag === "button" || tag === "select" || tag === "input" || tag === "textarea") return;
        else if (tag === "br") out.push("");
        else walk(c, depth);
      });
    }
    walk(root, 0);
    return out.join("\n").replace(/\n{3,}/g, "\n\n").trim();
  }

  // The whole copy of one visual (or of the page: "__body") and what goes with it.
  function buildCopy(targetId) {
    var el = targetId === "__body" ? document.body : document.getElementById(targetId);
    if (!el) throw new Error("Nothing to save yet - show the visual first.");
    var all = el.querySelectorAll("*");
    var marks = [];
    // 1. mark the original, so the copy can find the same elements (same order in the clone)
    for (var i = 0; i < all.length; i++) {
      var n = all[i];
      if (n.nodeType !== 1 || n.id === "__xhost") continue;
      if (n._cyreg && n._cyreg.cy) marks.push([n, "cy"]);
      else if (n.tagName === "CANVAS") marks.push([n, "canvas"]);
      else if (n.tagName && n.tagName.toLowerCase() === "svg" && !(n.parentNode && n.parentNode.closest && n.parentNode.closest("svg"))) marks.push([n, "svg"]);
      // maps and Plotly charts clip on purpose (tiles / layers outside the frame): they keep their frame
      var framed = n.closest && n.closest(".leaflet-container, .js-plotly-plot, .mapboxgl-map");
      if (!framed && !(n instanceof SVGElement) && clips(n)) marks.push([n, "full"]);
    }
    if (clips(el)) marks.push([el, "full"]);
    for (var k = 0; k < marks.length; k++) marks[k][0].setAttribute("data-xsnap", String(k));
    var copy = el.cloneNode(true);
    for (var k2 = 0; k2 < marks.length; k2++) marks[k2][0].removeAttribute("data-xsnap");
    function inCopy(k) { return copy.getAttribute("data-xsnap") === String(k) ? copy : copy.querySelector('[data-xsnap="' + k + '"]'); }
    // 2. make the copy whole
    for (var j = 0; j < marks.length; j++) {
      var orig = marks[j][0], kind = marks[j][1], c = inCopy(j);
      if (!c) continue;
      if (kind === "full") { c.setAttribute("data-xfull", "1"); continue; }
      var rect = orig.getBoundingClientRect();
      if (kind === "cy") {
        try {
          var uri = orig._cyreg.cy.png({ full: true, scale: 2, bg: "#ffffff", output: "base64uri", maxWidth: 4000, maxHeight: 4000 });
          var holder0 = document.createElement("div");
          holder0.setAttribute("style", "width:100%;background:#fff;border-radius:8px");
          var im = document.createElement("img");
          im.src = uri;
          im.setAttribute("style", "display:block;width:100%;height:auto");
          holder0.appendChild(im);
          c.parentNode.replaceChild(holder0, c);
        } catch (e) { /* keep the copy as it is */ }
      } else if (kind === "canvas") {
        try { c.parentNode.replaceChild(imgFor(orig.toDataURL("image/png"), rect, orig), c); } catch (e) { /* tainted canvas: leave it */ }
      } else if (kind === "svg") {
        fitSvg(orig, c);
      }
    }
    if (copy.tagName === "BODY") {
      var div = document.createElement("div");
      while (copy.firstChild) div.appendChild(copy.firstChild);
      copy = div;
    }
    var nodes = copy.querySelectorAll("[data-xsnap]");
    for (var q = 0; q < nodes.length; q++) nodes[q].removeAttribute("data-xsnap");
    copy.removeAttribute("data-xsnap");
    var hostIn = copy.querySelector("#__xhost");
    if (hostIn) hostIn.parentNode.removeChild(hostIn);
    // no scripts in the copy (it is a picture of what was drawn, not the program that drew it)
    var scripts = copy.querySelectorAll("script");
    for (var s = 0; s < scripts.length; s++) scripts[s].parentNode.removeChild(scripts[s]);
    // MathJax keeps the shapes of its glyphs in one hidden SVG outside the visual
    var mj = document.getElementById("MJX-SVG-global-cache");
    var extra = mj ? (mj.closest("svg") || mj).outerHTML : "";
    // every <style> of the page (inline styles of the visual, CSS variables such as the table's column width)
    var css = "";
    var st = document.querySelectorAll("style");
    for (var t = 0; t < st.length; t++) css += st[t].textContent + "\n";
    // the folder labels of the visual (data-drive-* and data-save-path on it or around it)
    var holder = el.closest ? (el.closest("[data-drive-group]") || el) : el;
    var meta = {};
    ["group", "tab", "category", "domain", "topic", "source"].forEach(function (k) { var v = holder.getAttribute && holder.getAttribute("data-drive-" + k); if (v) meta[k === "source" ? "source_id" : k] = v; });
    var path = (el.getAttribute && el.getAttribute("data-save-path")) || "";
    return { el: el, copy: copy, extra: extra, css: css, meta: meta, path: path };
  }

  function loadH2C(done) {
    if (window.html2canvas) { done(); return; }
    var sc = document.createElement("script");
    sc.src = "https://cdn.jsdelivr.net/npm/html2canvas@1.4.1/dist/html2canvas.min.js";
    sc.onload = function () { done(); };
    sc.onerror = function () { done(new Error("The picture library (html2canvas) could not be loaded - is the internet connection on?")); };
    document.head.appendChild(sc);
  }

  // MathJax draws glyphs as <use href="#glyph"> pointing at its hidden cache; html2canvas draws each SVG on its own,
  // so put the glyph shapes inside the formula's SVG.
  function inlineUses(root) {
    var uses = root.querySelectorAll("svg use");
    for (var i = 0; i < uses.length; i++) {
      var u = uses[i];
      var ref = u.getAttribute("href") || u.getAttribute("xlink:href") || (u.href && u.href.baseVal) || "";
      if (ref.charAt(0) !== "#") continue;
      var src = document.getElementById(ref.substring(1));
      if (!src) continue;
      var g = document.createElementNS("http://www.w3.org/2000/svg", "g");
      var tf = "";
      var x = parseFloat(u.getAttribute("x") || "0"), y = parseFloat(u.getAttribute("y") || "0");
      if (x || y) tf += "translate(" + x + " " + y + ") ";
      if (u.getAttribute("transform")) tf += u.getAttribute("transform");
      if (tf) g.setAttribute("transform", tf.trim());
      ["fill", "stroke", "stroke-width", "style", "class"].forEach(function (a) { if (u.getAttribute(a)) g.setAttribute(a, u.getAttribute(a)); });
      var cl = src.cloneNode(true);
      cl.removeAttribute("id");
      g.appendChild(cl);
      u.parentNode.replaceChild(g, u);
    }
  }

  function sendPng(send, id, url) {
    var size = 900000, n = Math.ceil(url.length / size) || 1;
    for (var i = 0; i < n; i++) send({ type: "capture", id: id, i: i, n: n, part: url.substring(i * size, (i + 1) * size) });
  }

  // Lays out `node` (already inside `host`) at its whole size; returns [width, height] in CSS pixels.
  function wholeSize(host, startW) {
    var w = Math.max(200, Math.ceil(startW));
    host.style.width = w + "px";
    for (var r = 0; r < 8; r++) {
      var sw = Math.ceil(host.scrollWidth);
      if (sw <= w + 1) break;
      w = sw;
      host.style.width = w + "px";
    }
    return [w, Math.ceil(host.scrollHeight)];
  }


  // html2canvas 1.4 quirks, fixed in the copy only:
  //  * text of block children inside an inline-block box (metric boxes, badges) is not drawn: make those children
  //    inline-block at 100% width (same look);
  //  * MathJax 2's hidden assistive MathML and previews are drawn on top of the formula: remove them.
  function fixForH2C(root) {
    root.querySelectorAll(".MJX_Assistive_MathML, .MathJax_Preview, script[type^='math/'], .MathJax_SVG_Hidden").forEach(function (n) { n.parentNode && n.parentNode.removeChild(n); });
    var all = root.querySelectorAll("*");
    for (var i = 0; i < all.length; i++) {
      var d = getComputedStyle(all[i]).display;
      if (d !== "inline-block" && d !== "inline-flex" && d !== "inline-grid") continue;
      var kids = all[i].children;
      for (var j = 0; j < kids.length; j++) {
        var kd = getComputedStyle(kids[j]).display;
        if (kd === "block" || kd === "flex" || kd === "grid" || kd === "table" || kd === "list-item" || kd === "flow-root") {
          kids[j].style.display = "inline-block"; kids[j].style.width = "100%"; kids[j].style.boxSizing = "border-box"; kids[j].style.verticalAlign = "top";
        }
      }
    }
  }

  // A PNG data URL of the whole visual `targetId`.
  window.bosWholePng = function (targetId, opts) {
    opts = opts || {};
    // Desktop browsers draw canvases up to 32,767 px a side and ~268 M px (Chrome); stay well inside that so long pages keep a sharp, full scale.
    // Quality (Look bar): Standard (default) 1.5 x and at most 30 M pixels - quick; High: 2.5 x, 120 M pixels
    var hi = (function () { try { return (JSON.parse(localStorage.getItem("bos_look") || "{}").quality || "standard") === "high"; } catch (e) { return false; } })();
    var maxPixels = opts.maxPixels || (hi ? 120000000 : 30000000), scale = opts.scale || (hi ? 2.5 : 1.5), maxSide = opts.maxSide || 32000;
    return new Promise(function (resolve, reject) {
      loadH2C(function (err) {
        if (err) { reject(err); return; }
        var host = null;
        function cleanup() { if (host && host.parentNode) host.parentNode.removeChild(host); }
        try {
          var b = buildCopy(targetId);
          host = document.createElement("div");
          host.id = "__xhost";
          host.setAttribute("style", "position:absolute;left:-200000px;top:0;background:#ffffff;padding:10px;box-sizing:border-box;overflow:visible;z-index:-1;");
          var st = document.createElement("style");
          st.textContent = "#__xhost [data-xfull]{overflow:visible!important;max-height:none!important;max-width:none!important;height:auto!important;}";
          host.appendChild(st);
          // keep the styles scoped to the visual's ancestors (e.g. ".bns-scope .metric-box"): nest the copy in
          // empty wrappers that carry the same classes
          var inner = host, anc = [], a = (document.getElementById(targetId) || {}).parentElement;
          while (a && a !== document.body && a.tagName !== "HTML") { if (a.className && typeof a.className === "string") anc.unshift(a.className); a = a.parentElement; }
          anc.forEach(function (c) { var d = document.createElement("div"); d.className = c; d.setAttribute("style", "all:unset;display:block;"); inner.appendChild(d); inner = d; });
          inner.appendChild(b.copy);
          document.body.appendChild(host);
          inlineUses(host);
          fixForH2C(host);
          setTimeout(function () {   // let pictures in the copy (Cytoscape, canvases) decode first
            try {
              var size = wholeSize(host, (document.getElementById(targetId) || document.body).getBoundingClientRect().width || window.innerWidth);
              var w = size[0], h = size[1];
              var run = function (sc, maxPx) {
                var s2 = Math.min(sc, Math.sqrt(maxPx / Math.max(1, w * h)), maxSide / w, maxSide / h);
                window.html2canvas(host, {
                  scale: s2, backgroundColor: (window.__xPaletteBg || "#ffffff"), useCORS: true, logging: false, width: w, height: h, x: 0, y: 0, scrollX: 0, scrollY: 0,
                  windowWidth: document.documentElement.clientWidth || window.innerWidth, windowHeight: window.innerHeight,
                  onclone: function (doc) { var c = doc.getElementById("__xhost"); if (c) { c.style.left = "0px"; c.style.top = "0px"; c.style.zIndex = "2147483647"; c.style.width = w + "px"; } }
                }).then(function (canvas) {
                  var url = canvas.toDataURL("image/png");
                  if (url.length < 200 && s2 > 0.6) { run(s2 * 0.7, maxPx * 0.5); return; }
                  cleanup(); resolve(url);
                }).catch(function (e) { cleanup(); reject(e); });
              };
              run(scale, maxPixels);
            } catch (e) { cleanup(); reject(e); }
          }, 150);
        } catch (e) { cleanup(); reject(e); }
      });
    });
  };

  function pageCss() {
    var css = "";
    for (var i = 0; i < document.styleSheets.length; i++) {
      try { var r = document.styleSheets[i].cssRules; if (r) for (var j = 0; j < r.length; j++) css += r[j].cssText + "\n"; } catch (e) { /* another site's sheet */ }
    }
    return css;
  }

  // The copied CSS is scoped to the visual's ancestors (e.g. ".bns-scope table.flex-comparison-table thead th"): the
  // saved page must nest the copy in wrappers with the same classes, or those rules never apply and a table comes out
  // plain (owner, 15 Dec 2026 - the PNG already did this, the HTML did not).
  function inAncestors(targetId, html) {
    var anc = [], a = (document.getElementById(targetId) || {}).parentElement;
    while (a && a !== document.body && a.tagName !== "HTML") { if (a.className && typeof a.className === "string") anc.unshift(a.className); a = a.parentElement; }
    var open = "", close = "";
    anc.forEach(function (c) { open += '<div class="' + c.replace(/"/g, "&quot;") + '" style="all:unset;display:block;">'; close += "</div>"; });
    return open + html + close;
  }
  // Settings the page keeps as CSS variables on <html> / <body> or on the visual's ancestors (e.g. the Table Viewer's
  // column-width slider, --flex-col-width), so the saved page looks as on the screen.
  function pageVars(targetId) {
    var v = {}, take = function (e) { if (!e || !e.style) return; for (var i = 0; i < e.style.length; i++) { var n = e.style[i]; if (n.indexOf("--") === 0) v[n] = e.style.getPropertyValue(n); } };
    take(document.documentElement); take(document.body);
    for (var a = (document.getElementById(targetId) || {}).parentElement; a && a !== document.body && a.tagName !== "HTML"; a = a.parentElement) take(a);
    var css = Object.keys(v).map(function (n) { return n + ":" + v[n]; }).join(";");
    return css ? ":root{" + css + "}" : "";
  }

  // The copy of the visual as a self-contained page, plus its text and labels.
  window.bosSnapshot = function (targetId) {
    var b = buildCopy(targetId), el = b.el;
    // a wide table: the card around it grows with the table (on screen it scrolls inside the card)
    if (b.copy.querySelector("table")) { b.copy.style.width = "max-content"; b.copy.style.minWidth = "100%"; }
    var title = el.getAttribute("data-export-title") || "Visualisation";
    var unclip = "[data-xfull]{overflow:visible!important;max-height:none!important;max-width:none!important;height:auto!important;}";
    var esc = function (s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;"); };
    var page = "<!DOCTYPE html><html><head><meta charset=\"UTF-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1.0\"><title>" + esc(title) +
      "</title><style>" + pageCss() + "</style><style>" + unclip + " body{padding:16px;background:#fff}" + pageVars(targetId) + "</style></head><body class=\"" + esc(document.body.className) + "\">" +
      b.extra + inAncestors(targetId, b.copy.outerHTML) + "</body></html>";   // no "Atera Operations Hub - <date>" line (owner, 14 Dec 2026)
    var md = ""; try { md = toMd(el); } catch (e) {}
    return { html: page, md: md, text: (el.innerText || "").replace(/\u00a0/g, " "), title: title, meta: b.meta, path: b.path };
  };

  // ------------------------------------------------------------------ the Knowledge pages' Save bar
  function barValues(barId) {
    var bar = document.getElementById(barId);
    var f = [];
    if (bar) bar.querySelectorAll("input.bos-std-fmt:checked").forEach(function (c) { var l = c.closest(".bos-std-tablefmt"); if (!l || l.style.display !== "none") f.push(c.value); });
    var page = bar && bar.querySelector("select.bos-std-page");
    return { formats: f, page: page ? page.value : "A4" };
  }
  function barStatus(barId, cls, text) {
    var s = document.querySelector("#" + barId + " .bos-std-status");
    if (s) { s.className = "bos-std-status " + cls; s.textContent = text; }
  }
  // ---------------------------------------------------------------- tables, cell by cell, with their on-screen look
  // (text, fill, text colour, bold, header) - the PDF / PowerPoint / Word / Excel files rebuild the table from this
  // instead of shrinking a picture of it. Colours are the ones on the screen, so the palette is kept.
  function hex(c) {
    var m = /rgba?\(\s*(\d+)[ ,]+(\d+)[ ,]+(\d+)(?:[ ,/]+([\d.]+))?/.exec(c || "");
    if (!m) return null;
    if (m[4] !== undefined && parseFloat(m[4]) < 0.08) return null;
    return "#" + [m[1], m[2], m[3]].map(function (x) { var h = (+x).toString(16); return h.length < 2 ? "0" + h : h; }).join("").toUpperCase();
  }
  function fillOf(el, stop) {   // the colour behind an element: its own, its gradient's first colour, or a parent's
    for (var e = el; e && e !== stop.parentNode; e = e.parentElement) {
      var cs = getComputedStyle(e), c = hex(cs.backgroundColor);
      if (c) return c;
      var g = /(rgba?\([^)]*\)|#[0-9a-fA-F]{6})/.exec(cs.backgroundImage || "");
      if (g) { var h = g[1].charAt(0) === "#" ? g[1].toUpperCase() : hex(g[1]); if (h) return h; }
    }
    return window.__xPaletteBg || "#FFFFFF";
  }
  window.bosTablesOf = function (root) {
    var out = [];
    Array.prototype.forEach.call(root.querySelectorAll("table"), function (t) {
      if (t.closest("svg") || t.parentElement.closest("table") || t.rows.length < 2) return;
      var rows = [];
      Array.prototype.forEach.call(t.rows, function (tr) {
        var r = [];
        Array.prototype.forEach.call(tr.cells, function (td) {
          var cs = getComputedStyle(td);
          r.push({ t: (td.innerText || td.textContent || "").replace(/\u00a0/g, " ").replace(/[ \t]+\n/g, "\n").trim(),
                   bg: fillOf(td, t), fg: hex(cs.color) || "#1F2937", b: (parseInt(cs.fontWeight, 10) || 400) >= 600,
                   h: td.tagName === "TH" || !!td.closest("thead"), al: cs.textAlign === "center" ? "c" : (cs.textAlign === "right" ? "r" : "l") });
          for (var k = 1; k < (td.colSpan || 1); k++) r.push({ t: "", bg: r[r.length - 1].bg, fg: r[r.length - 1].fg, b: false, h: r[r.length - 1].h, al: "l" });   // merged cells keep the columns in line
        });
        if (r.length) rows.push(r);
      });
      // a caption: the text just above the table inside the visual (e.g. "Components ... columns detected  8 columns")
      var cap = "";
      for (var e = t; e && e !== root && !cap; e = e.parentElement) {   // the table may sit in a scroll box: look above it too
        var p = e.previousElementSibling;
        if (p) { var tx = (p.innerText || "").replace(/\s+/g, " ").trim(); if (tx && tx.length < 200 && !p.querySelector("table")) cap = tx; break; }
      }
      var c1 = t.querySelector("td") || t.querySelector("th"), ln = c1 ? hex(getComputedStyle(c1).borderBottomColor) : null;
      if (rows.length >= 2) out.push({ caption: cap, rows: rows, line: ln || "#DCE7E6" });
    });
    return out;
  };

  // CSV data / Excel are offered only while the visual holds a table (as on the phone); a hidden choice is not saved
  function bosTableFormats() {
    document.querySelectorAll(".bos-std-bar").forEach(function (bar) {
      var t = document.getElementById(bar.id.replace(/_stdbar$/, "")), has = !!(t && t.querySelector("table"));
      bar.querySelectorAll(".bos-std-tablefmt").forEach(function (l) {
        l.style.display = has ? "" : "none";
        if (!has) { var c = l.querySelector("input"); if (c) c.checked = false; }
      });
    });
  }
  if (window.jQuery) jQuery(document).on("shiny:value shiny:connected", function () { setTimeout(bosTableFormats, 300); });

  window.bosStdSave = function (barId, targetId, dest) {
    if (!window.Shiny || !Shiny.setInputValue) { alert("The page is not connected to the app; reload it."); return; }
    var v = barValues(barId);
    if (!v.formats.length) { barStatus(barId, "bos-ds-err", "Choose at least one format."); return; }
    try { localStorage.setItem("bos_std_formats", JSON.stringify(v.formats)); localStorage.setItem("bos_std_page", v.page); } catch (e) {}
    var el = document.getElementById(targetId);
    if (!el || !el.children.length) { barStatus(barId, "bos-ds-err", "Nothing to save yet - show the visual first."); return; }
    var pics = v.formats.filter(function (f) { return ["pdf", "pptx", "png", "jpg", "gif", "tiff", "svg"].indexOf(f) >= 0; });
    barStatus(barId, "bos-ds-busy", pics.length ? "Taking the picture of the whole visual..." : "Preparing...");
    var snap;
    try { snap = window.bosSnapshot(targetId); } catch (e) { barStatus(barId, "bos-ds-err", "The visual could not be copied: " + (e.message || e)); return; }
    var brand = window.bosLookValues();
    var go = function (png) {
      barStatus(barId, "bos-ds-busy", dest === "drive" ? "Uploading to Google Drive..." : "Making the files...");
      window.bosFooterPng(brand).then(function (footer) { Shiny.setInputValue("bos_std_job", {
        brand: brand, footer: footer || "",
        nonce: Date.now() + "_" + Math.random().toString(36).slice(2), bar: barId, target: targetId, dest: dest,
        module: targetId.replace(/-.*$/, ""), formats: v.formats, page: v.page, png: png || "",
        html: v.formats.indexOf("html") >= 0 ? snap.html : "", md: snap.md, title: snap.title, meta: snap.meta, path: snap.path,
        tables: (function () { try { return JSON.stringify(window.bosTablesOf(el)); } catch (e) { return ""; } })()
      }, { priority: "event" }); });
    };
    if (pics.length) window.bosWholePng(targetId).then(go).catch(function (e) { barStatus(barId, "bos-ds-err", "The picture could not be taken: " + (e && e.message || e)); });
    else go("");
  };
  // ------------------------------------------------------------------ the look bar: palette + footer (above each Save bar)
  function lookGet() { try { return JSON.parse(localStorage.getItem("bos_look") || "{}"); } catch (e) { return {}; } }
  function lookSet(o) { try { localStorage.setItem("bos_look", JSON.stringify(o)); } catch (e) {} }
  // overwrite a file of the same name (default on): told to the server for every save of this session
  function sendOverwrite(o) { try { if (window.Shiny && Shiny.setInputValue) Shiny.setInputValue("bos_overwrite", o.overwrite !== false); } catch (e) {} }
  if (window.jQuery) jQuery(document).on("shiny:connected", function () { sendOverwrite(lookGet()); });
  window.bosLookValues = function () {
    var o = lookGet(), k = o.palette || "atera", p = (window.__xPalettes || {})[k] || {};
    return { palette: k, logo: !!o.logo, name: !!o.name, pages: o.pages !== false, nameText: o.nameText === "Joseph F. Zubizarreta" ? "Joseph F. Zubizarreta" : "Jose-F. Zubizarreta",
             bg: k === "atera" ? "#FFFFFF" : (p.bg || "#FFFFFF"), fg: k === "atera" ? "#555E6B" : (p.text || "#1D2B33") };
  };
  var logoImg = null;
  function loadLogo() { return new Promise(function (res) { if (logoImg) return res(logoImg); var i = new Image(); i.onload = function () { logoImg = i; res(i); }; i.onerror = function () { res(null); }; i.src = "brand_logo_atera.png"; }); }
  function loadFont() { try { var f = new FontFace("DancingScriptX", "url(fonts/DancingScript.ttf)"); return f.load().then(function (ff) { document.fonts.add(ff); return true; }).catch(function () { return false; }); } catch (e) { return Promise.resolve(false); } }
  // the footer strip of saved pages (logo / name) as a PNG data URL, 2000 px wide; "" when neither is chosen
  window.bosFooterPng = function (b) {
    if (!b || (!b.logo && !b.name)) return Promise.resolve("");
    return Promise.all([b.logo ? loadLogo() : null, b.name ? loadFont() : false]).then(function (r) {
      var w = 2000, h = 150, c = document.createElement("canvas"); c.width = w; c.height = h;
      var g = c.getContext("2d"); g.fillStyle = b.bg; g.fillRect(0, 0, w, h);
      g.globalAlpha = 0.28; g.fillStyle = b.fg; g.fillRect(50, 8, w - 100, 3); g.globalAlpha = 1;
      var x = 50;
      if (b.logo && r[0]) { var lh = 118, lw = lh * r[0].width / r[0].height; g.drawImage(r[0], x, (h - lh) / 2 + 6, lw, lh); x += lw + 50; }
      if (b.name) { g.fillStyle = b.fg; g.font = "italic 600 64px DancingScriptX, cursive"; g.textBaseline = "middle"; g.fillText(b.nameText, x, h / 2 + 6); }
      return c.toDataURL("image/png");
    });
  };
  function lookPreview(bar) {
    var b = window.bosLookValues(), box = bar.querySelector(".bos-look-preview"); if (!box) return;
    var on = b.logo || b.name || b.pages;
    box.style.display = on ? "flex" : "none";
    box.style.background = b.bg; box.style.color = b.fg;
    box.innerHTML = (b.logo ? '<img src="brand_logo_atera.png" style="height:34px;margin-right:12px">' : "") +
      (b.name ? '<span style="font-family:DancingScriptX,cursive;font-style:italic;font-weight:600;font-size:22px">' + b.nameText + "</span>" : "") +
      '<span style="flex:1"></span>' + (b.pages ? '<span style="font:11px sans-serif">Page 1 of 3</span>' : "");
  }
  window.bosLookRestore = function (lookId, targetId) {
    var bar = document.getElementById(lookId); if (!bar) return;
    loadFont();
    var o = lookGet(), sel = bar.querySelector("select.bos-look-palette");
    if (sel) {
      sel.value = o.palette || "atera";
      var src = bar.querySelector(".bos-look-source"), info = (window.__xPalettes || {})[sel.value];
      if (src && info) src.textContent = "Source: " + info.source + ". Text is kept at WCAG AA contrast against what is behind it.";
    }
    bar.querySelectorAll("input.bos-look-flag").forEach(function (c) { c.checked = c.value === "pages" ? o.pages !== false : !!o[c.value]; });
    bar.querySelectorAll("input.bos-look-quality").forEach(function (r) { r.checked = r.value === (o.quality || "standard"); });
    bar.querySelectorAll("input.bos-look-nametext").forEach(function (r) { r.checked = r.value === window.bosLookValues().nameText; });
    bar.querySelectorAll("input.bos-look-overwrite").forEach(function (c) { c.checked = o.overwrite !== false; });
    sendOverwrite(o);
    lookPreview(bar);
    if (o.palette && o.palette !== "atera" && window.__xPalette) setTimeout(function () { window.__xPalette(o.palette, targetId); }, 600);
  };
  window.bosLookChange = function (lookId, targetId) {
    var bar = document.getElementById(lookId); if (!bar) return;
    var o = lookGet(), sel = bar.querySelector("select.bos-look-palette");
    if (sel) o.palette = sel.value;
    bar.querySelectorAll("input.bos-look-flag").forEach(function (c) { o[c.value] = c.checked; });
    bar.querySelectorAll("input.bos-look-quality").forEach(function (r) { if (r.checked) o.quality = r.value; });
    var nm0 = o.nameText || "Jose-F. Zubizarreta";
    bar.querySelectorAll("input.bos-look-nametext").forEach(function (r) { if (r.checked) o.nameText = r.value; });
    if ((o.nameText || "Jose-F. Zubizarreta") !== nm0) o.name = true;   // picking a name also shows it (as on the phone)
    bar.querySelectorAll("input.bos-look-overwrite").forEach(function (c) { o.overwrite = c.checked; });
    lookSet(o);
    if (sel && window.__xPalette) window.__xPalette(o.palette, targetId);   // shown on the visual at once
    window.bosLookRestore(lookId, targetId);
    document.querySelectorAll(".bos-look-bar").forEach(function (b2) { if (b2.id !== lookId) { var s2 = b2.querySelector("select.bos-look-palette"); if (s2) s2.value = o.palette || "atera"; b2.querySelectorAll("input.bos-look-quality").forEach(function (r) { r.checked = r.value === (o.quality || "standard"); }); b2.querySelectorAll("input.bos-look-overwrite").forEach(function (c) { c.checked = o.overwrite !== false; }); b2.querySelectorAll("input.bos-look-nametext").forEach(function (r) { r.checked = r.value === (o.nameText || "Jose-F. Zubizarreta"); }); lookPreview(b2); } });
  };

  // remembered formats and page size for every Knowledge bar
  window.bosStdRestore = function (barId) {
    var bar = document.getElementById(barId); if (!bar) return;
    if (window.__bosFolder) bar.querySelectorAll(".bos-save-folder").forEach(function (s) { if (!s.textContent.trim()) s.textContent = window.__bosFolder; });
    try {
      var f = JSON.parse(localStorage.getItem("bos_std_formats") || "null"), p = localStorage.getItem("bos_std_page");
      if (f && f.length) bar.querySelectorAll("input.bos-std-fmt").forEach(function (c) { c.checked = f.indexOf(c.value) >= 0; });
      if (p) { var s = bar.querySelector("select.bos-std-page"); if (s) s.value = p; }
    } catch (e) {}
  };

  function register() {
    Shiny.addCustomMessageHandler("bos-std-status", function (m) { barStatus(m.bar, m.cls || "bos-ds-ok", m.text || ""); });
    Shiny.addCustomMessageHandler("bos-save-folder", function (m) {
      window.__bosFolder = m.path || "";
      document.querySelectorAll(".bos-save-folder").forEach(function (s) { s.textContent = m.path || "(not chosen yet)"; });
    });
    Shiny.addCustomMessageHandler("bos-choose-folder", function (m) { var b = document.getElementById("bos_save_dir"); if (b) b.click(); });
  }
  if (window.Shiny && Shiny.addCustomMessageHandler) register();
  else if (window.jQuery) window.jQuery(document).one("shiny:connected", register);
  window.bosChooseFolder = function () { var b = document.getElementById("bos_save_dir"); if (b) b.click(); };
})();

// ---------------------------------------------------------------- DE Roadmap: the dashed "go back" arrows of the book
// (4>2, 9>5, 17>15, 23>20, 19>2, 23>11), drawn over the snake from the boxes' positions; redrawn when the content or
// the size changes.
(function () {
  var LOOPS = [[4, 2], [9, 5], [17, 15], [23, 20], [19, 2], [23, 11]];
  function draw(sheet) {
    var svg = sheet.querySelector("svg.rm-loops"); if (!svg) return;
    var R = sheet.getBoundingClientRect(), W = sheet.scrollWidth, H = sheet.scrollHeight;
    svg.setAttribute("width", W); svg.setAttribute("height", H); svg.setAttribute("viewBox", "0 0 " + W + " " + H);
    function box(n) { var e = sheet.querySelector('[data-step="' + n + '"]'); if (!e) return null; var b = e.getBoundingClientRect();
      return { l: b.left - R.left, r: b.right - R.left, t: b.top - R.top, b: b.bottom - R.top, cx: (b.left + b.right) / 2 - R.left, cy: (b.top + b.bottom) / 2 - R.top }; }
    var out = '<defs><marker id="rmHead" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="#6b7280"/></marker></defs>';
    LOOPS.forEach(function (lp) {
      var a = box(lp[0]), b = box(lp[1]); if (!a || !b) return;
      var d;
      if (Math.abs(a.t - b.t) < 4) {   // same row: 17 > 15 above, 4 > 2 and 23 > 20 below
        var up = lp[0] === 17, y0 = up ? a.t : a.b, y1 = up ? b.t : b.b, k = up ? -18 : 18;
        d = "M" + a.cx + "," + y0 + " C" + a.cx + "," + (y0 + k) + " " + b.cx + "," + (y1 + k) + " " + b.cx + "," + y1;
      } else if (lp[0] === 19) {        // up the right margin, along the top margin, into 2
        var yt = b.t - 16;   // in the gap between the legend and the first row
        d = "M" + a.r + "," + a.cy + " H" + (W - 10) + " V" + yt + " H" + b.cx + " V" + b.t;
      } else if (lp[0] === 23 && lp[1] === 11) {   // down, along the left margin, into 11 from the left
        d = "M" + a.cx + "," + a.b + " V" + (H - 8) + " H10 V" + b.cy + " H" + b.l;
      } else {                          // to the row above
        d = "M" + a.cx + "," + a.t + " C" + a.cx + "," + (a.t - 14) + " " + b.cx + "," + (b.b + 14) + " " + b.cx + "," + b.b;
      }
      out += '<path d="' + d + '" fill="none" stroke="#6b7280" stroke-width="1.6" stroke-dasharray="5 4" marker-end="url(#rmHead)"/>';
    });
    svg.innerHTML = out;
  }
  window.bosRoadmapLoops = function (areaId) {
    var area = document.getElementById(areaId); if (!area) return;
    var sheet = area.querySelector(".rm-sheet"); if (!sheet) return;
    var t = null, again = function () { clearTimeout(t); t = setTimeout(function () { draw(sheet); }, 120); };
    draw(sheet);
    if (!sheet.__rmObs && window.MutationObserver) {
      sheet.__rmObs = new MutationObserver(function (ms) { if (ms.some(function (m) { return !(m.target.closest && m.target.closest("svg.rm-loops")); })) again(); });
      sheet.__rmObs.observe(sheet, { childList: true, subtree: true, characterData: true });
      window.addEventListener("resize", again);
    }
  };
})();
