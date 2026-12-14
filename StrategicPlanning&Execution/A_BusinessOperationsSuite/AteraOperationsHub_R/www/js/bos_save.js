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
    var maxPixels = opts.maxPixels || 120000000, scale = opts.scale || 2.5, maxSide = opts.maxSide || 32000;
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
                  scale: s2, backgroundColor: "#ffffff", useCORS: true, logging: false, width: w, height: h, x: 0, y: 0, scrollX: 0, scrollY: 0,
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

  // The copy of the visual as a self-contained page, plus its text and labels.
  window.bosSnapshot = function (targetId) {
    var b = buildCopy(targetId), el = b.el;
    var title = el.getAttribute("data-export-title") || "Visualisation";
    var unclip = "[data-xfull]{overflow:visible!important;max-height:none!important;max-width:none!important;height:auto!important;}";
    var esc = function (s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;"); };
    var page = "<!DOCTYPE html><html><head><meta charset=\"UTF-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1.0\"><title>" + esc(title) +
      "</title><style>" + pageCss() + "</style><style>" + unclip + " body{padding:16px;background:#fff}</style></head><body class=\"" + esc(document.body.className) + "\">" +
      b.extra + b.copy.outerHTML + "<p style=\"margin-top:18px;color:#8a93a5;font:12px sans-serif\">Atera Operations Hub - " + new Date().toLocaleString() + "</p></body></html>";
    var md = ""; try { md = toMd(el); } catch (e) {}
    return { html: page, md: md, text: (el.innerText || "").replace(/\u00a0/g, " "), title: title, meta: b.meta, path: b.path };
  };

  // ------------------------------------------------------------------ the Knowledge pages' Save bar
  function barValues(barId) {
    var bar = document.getElementById(barId);
    var f = [];
    if (bar) bar.querySelectorAll("input.bos-std-fmt:checked").forEach(function (c) { f.push(c.value); });
    var page = bar && bar.querySelector("select.bos-std-page");
    return { formats: f, page: page ? page.value : "A4" };
  }
  function barStatus(barId, cls, text) {
    var s = document.querySelector("#" + barId + " .bos-std-status");
    if (s) { s.className = "bos-std-status " + cls; s.textContent = text; }
  }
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
    var go = function (png) {
      barStatus(barId, "bos-ds-busy", dest === "drive" ? "Uploading to Google Drive..." : "Making the files...");
      Shiny.setInputValue("bos_std_job", {
        nonce: Date.now() + "_" + Math.random().toString(36).slice(2), bar: barId, target: targetId, dest: dest,
        module: targetId.replace(/-.*$/, ""), formats: v.formats, page: v.page, png: png || "",
        html: v.formats.indexOf("html") >= 0 ? snap.html : "", md: snap.md, title: snap.title, meta: snap.meta, path: snap.path
      }, { priority: "event" });
    };
    if (pics.length) window.bosWholePng(targetId).then(go).catch(function (e) { barStatus(barId, "bos-ds-err", "The picture could not be taken: " + (e && e.message || e)); });
    else go("");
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
