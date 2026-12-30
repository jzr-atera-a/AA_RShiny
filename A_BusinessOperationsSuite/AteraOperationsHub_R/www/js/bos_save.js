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
  function buildCopy(targetId, forHtml) {   // forHtml: the copy is for the saved HTML page (Play bar kept), not a picture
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
    // knowledge graphs (1.4.19): their current layout goes into the saved HTML as a live, movable graph
    var kg = [];
    el.querySelectorAll("[data-kg-live]").forEach(function (g) { try { if (g._kgState) { g.setAttribute("data-kg-idx", String(kg.length)); kg.push(g._kgState()); } } catch (e) {} });
    var copy = el.cloneNode(true);
    el.querySelectorAll("[data-kg-idx]").forEach(function (g) { g.removeAttribute("data-kg-idx"); });
    // on-screen tools (Untangle / Fit buttons) are not part of the picture
    // 1.4.46: the Play + Speed bar is written into the saved page as plain HTML (it shows in every browser); its script wires it on load
    // 1.4.48 (owner, 25 Dec 2026): ONLY the HTML gets it; PDF, PNG, PowerPoint and every other picture never show Play / Speed
    if (forHtml) copy.querySelectorAll(".ha-bar").forEach(function (n) { if (!n.parentNode) return; var lab = n.querySelector(".ha-lab");
      if (window.HubAnim && window.HubAnim.staticBar) { var t = document.createElement("div"); t.innerHTML = window.HubAnim.staticBar(lab ? lab.textContent : ""); n.parentNode.replaceChild(t.firstChild, n); } });
    // Technical Designs: on screen the Animation section drives the design; that section is not saved, so the design gets the bar here
    if (forHtml && window.HubAnim && window.HubAnim.staticBar && copy.querySelector(".tds")) copy.querySelectorAll("svg.td-svg").forEach(function (sv) {
      if (sv.closest(".tds") || !sv.parentNode || (sv.previousElementSibling && sv.previousElementSibling.classList.contains("ha-bar"))) return;
      var t = document.createElement("div"); t.innerHTML = window.HubAnim.staticBar("Animation available: arrow flow"); sv.parentNode.insertBefore(t.firstChild, sv); });
    copy.querySelectorAll("[data-html2canvas-ignore]").forEach(function (n) { n.parentNode && n.parentNode.removeChild(n); });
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
          var uri = orig._cyreg.cy.png({ full: true, scale: 4, bg: "#ffffff", output: "base64uri", maxWidth: 9000, maxHeight: 9000 });   // 1.4.66: was 3 x, at most 4000 px
          var holder0 = document.createElement("div");
          holder0.setAttribute("style", "width:100%;background:#fff;border-radius:8px");
          var im = document.createElement("img");
          im.src = uri;
          im.setAttribute("style", "display:block;width:100%;height:auto");
          holder0.appendChild(im);
          if (c.getAttribute("data-kg-idx") !== null) holder0.setAttribute("data-kg-idx", c.getAttribute("data-kg-idx"));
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
    copy.querySelectorAll(".ha-fx").forEach(function (n) { n.parentNode && n.parentNode.removeChild(n); });

    var scripts = copy.querySelectorAll("script");
    for (var s = 0; s < scripts.length; s++) if (!scripts[s].hasAttribute("data-bos-keep")) scripts[s].parentNode.removeChild(scripts[s]);   // 1.4.32: Story mode keeps its player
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
    return { el: el, copy: copy, extra: extra, css: css, meta: meta, path: path, kg: kg };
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
    // 1.4.56 (owner 26 Dec 2026): the saved picture is as wide as the drawing itself, not as wide as the screen. When the
    // drawings, pictures and tables end well before the right edge (a fixed-size matrix on a wide screen), the copy is
    // laid out again at that width, so the diagram fills the page width and no empty right half is saved.
    try {
      var left = host.getBoundingClientRect().left, need = 0;
      host.querySelectorAll("svg, img, canvas, table, .cy-container, .vis-network").forEach(function (e) {
        if (e.closest("svg") && e.tagName.toLowerCase() !== "svg") return;
        var r = e.getBoundingClientRect(); if (r.width < 40 || r.height < 20) return;
        need = Math.max(need, r.right - left);
      });
      if (need > 300 && need < 0.85 * w) { w = Math.max(760, Math.ceil(need + 24)); host.style.width = w + "px"; }
    } catch (e) {}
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
  // 1.4.44: html2canvas draws a block SVG centred with auto margins shifted by the margin and then cuts it at its own box,
  // so the right side of the drawing was missing from every PNG / PDF / PowerPoint (7S, Current Reality Tree, charts).
  // Run on html2canvas's own copy, once it has its final width: each such drawing keeps its exact size and place, held by
  // a padded block instead of auto margins.
  function fixSvgMargins(root) {
    var view = root.ownerDocument.defaultView || window;
    root.querySelectorAll("svg").forEach(function (sv) {
      var cs = view.getComputedStyle(sv), ml = parseFloat(cs.marginLeft) || 0, mr = parseFloat(cs.marginRight) || 0;
      if (cs.display !== "block" || (ml < 0.5 && mr < 0.5) || !sv.parentNode || sv.parentNode.closest("svg")) return;
      var r = sv.getBoundingClientRect(); if (!(r.width > 0 && r.height > 0)) return;
      var w = root.ownerDocument.createElement("div");
      w.style.cssText = "display:block;box-sizing:border-box;width:100%;padding-left:" + ml.toFixed(2) + "px;margin-top:" + cs.marginTop + ";margin-bottom:" + cs.marginBottom + ";";
      sv.parentNode.insertBefore(w, sv); w.appendChild(sv);
      sv.style.margin = "0"; sv.style.width = r.width + "px"; sv.style.minWidth = "0"; sv.style.maxWidth = "none"; sv.style.height = r.height + "px";
    });
  }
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

  // 1.4.84: drawings whose own size counts for the layout and the scale. MathJax formulas are SVGs too, but their
  // viewBox is in 1/1000 em (a 250 px formula has a 12,000-unit viewBox): counted as a drawing, it widened a SIPOC page
  // to ~1,900 px, so its PDF printed at ~4 pt. Formulas and icons are left out.
  function bigDrawings(root) {
    return Array.prototype.filter.call(root.querySelectorAll("svg[viewBox]"), function (sv) {
      if (sv.parentElement && sv.parentElement.closest("svg")) return false;
      if (sv.closest(".MathJax_SVG, .MathJax_SVG_Display, .MathJax, .MathJax_Display, mjx-container, .katex, .fa, .fas, .far, .fab, i")) return false;
      var cls = (sv.getAttribute("class") || "") + " " + (sv.getAttribute("role") || "");
      if (/(^|\s)(svg-inline--fa|fa-|math)/.test(cls)) return false;
      return true;
    });
  }
  // The size of the small text (10th percentile of the text heights, so a few tiny labels do not decide it), in CSS px.
  function smallTextPx(root) {
    var hs = [];
    root.querySelectorAll("svg text").forEach(function (t) { var r = t.getBoundingClientRect(); if (r.height > 2 && r.width > 4) hs.push(r.height * 0.8); });
    root.querySelectorAll("p, li, td, th, span, div, label, h1, h2, h3, h4, b, strong, a").forEach(function (e) {
      if (e.closest(".MathJax_SVG, .MathJax, mjx-container, .katex")) return;
      if (!e.childNodes || !Array.prototype.some.call(e.childNodes, function (n) { return n.nodeType === 3 && n.textContent.trim().length > 2; })) return;
      var r = e.getBoundingClientRect(); if (r.width < 4 || r.height < 2) return; hs.push(parseFloat(getComputedStyle(e).fontSize) || 12); });
    hs.sort(function (a, b) { return a - b; });
    return hs.length ? hs[Math.floor(hs.length * 0.1)] : 12;
  }
  // 1.4.85 (owner, 30 Dec 2026): a PDF never cuts a drawing into parts or bands. The drawing (with the title and text
  // above it) goes on ONE page, shrunk to fit; what follows it (tables, explanation, formulas, sources) is laid out at a
  // readable A4 width on the next pages. These find the drawing and keep only one side of it in the picture's copy.
  function mainDrawing(root) {
    var best = null, area = 0;
    var cands = bigDrawings(root).concat(Array.prototype.slice.call(root.querySelectorAll("canvas, [data-graphic], .cy-container, .vis-network")));
    cands.forEach(function (n) {
      if (n.tagName === "CANVAS" && n.closest("svg, [data-graphic], .cy-container, .vis-network")) return;
      var r = n.getBoundingClientRect(); if (r.width < 240 || r.height < 120) return;
      if (r.width * r.height > area) { area = r.width * r.height; best = n; }
    });
    if (!best) return null;
    return best.closest(".td-svg-wrap, [data-graphic], .bos-drawing") || best;
  }
  window.bosHasDrawing = function (root) { try { return !!mainDrawing(root); } catch (e) { return false; } };
  function keepPart(root, part) {
    var block = mainDrawing(root); if (!block || !root.contains(block)) return false;
    var n = block;
    if (part === "top") { while (n && n !== root) { while (n.nextSibling) n.parentNode.removeChild(n.nextSibling); n = n.parentNode; } }
    else { while (n && n !== root) { while (n.previousSibling) n.parentNode.removeChild(n.previousSibling); n = n.parentNode; } if (block.parentNode) block.parentNode.removeChild(block); }
    return true;
  }
  // Points across the printable width of an A4 page (21 cm less two 28 pt margins), as R/utils_save_formats.R.
  var PDF_PAGE_PT = 539, PDF_MIN_PT = 8;

  // A PNG data URL of the whole visual `targetId`.
  window.bosWholePng = function (targetId, opts) {
    opts = opts || {};
    // Desktop browsers draw canvases up to 32,767 px a side and ~268 M px (Chrome); stay well inside that so long pages keep a sharp, full scale.
    // Quality (Look bar): Standard (default) 3 x and at most 90 M pixels - sharp PDFs; High: 4 x, 160 M pixels (20 Dec 2026: was 1.5 x / 2.5 x, blurry PDFs)
    var hi = (function () { try { return (JSON.parse(localStorage.getItem("bos_look") || "{}").quality || "standard") === "high"; } catch (e) { return false; } })();
    // 1.4.66: wide drawings get more pixels (below); the totals are kept to what the app can turn into PDF, PowerPoint,
    // JPG and TIFF files (the server makes a smaller copy if this computer still cannot)
    // 1.4.67: 120 million pixels (160 at High): 50 million let a tall page (drawing, worked example, tables) fall to
    // under 2 x. The server makes a smaller copy only if this computer cannot hold it.
    var maxPixels = opts.maxPixels || (hi ? 160000000 : 120000000), scale = opts.scale || (hi ? 5 : 4), maxSide = opts.maxSide || 32000;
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
          st.textContent = "#__xhost [data-xfull]{overflow:visible!important;max-height:none!important;max-width:none!important;height:auto!important;}" +
            "#__xhost td,#__xhost th{word-break:normal!important;overflow-wrap:normal!important;}";   // 1.4.85: no word split across lines ("proces / s") at A4 width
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
              var w0 = (document.getElementById(targetId) || document.body).getBoundingClientRect().width || window.innerWidth;
              if (opts.part) { host.style.width = Math.ceil(w0) + "px"; if (!keepPart(b.copy, opts.part) || (opts.part === "rest" && (b.copy.textContent || "").trim().length < 20 && !b.copy.querySelector("svg, canvas, img, table"))) { cleanup(); resolve(""); return; } }   // 1.4.85: one side of the drawing only
              // 1.4.67: a drawing shown smaller than its own size (a 1,120-unit design in an 800 px card) makes the copy
              // wider, up to 2,200 px, so the drawing is laid out at its own size and the page gets shorter, not taller
              try {
                host.style.width = Math.ceil(w0) + "px";
                var grow = 0;
                bigDrawings(host).forEach(function (sv) {
                  var vb = sv.viewBox && sv.viewBox.baseVal, bw = sv.getBoundingClientRect().width;
                  if (vb && bw >= 240 && vb.width > bw * 1.05) grow = Math.max(grow, Math.min(2000, vb.width) - bw);
                });
                if (grow > 0) w0 = Math.min(2200, w0 + grow + 8);
                // 1.4.79 (owner, 29 Dec 2026): saved pictures and PDFs are laid out at an A4 page width, not the screen
                // width. A 1,880 px wide page shrunk onto A4 printed its text at ~4 pt; at 860 px it prints at ~9 pt and
                // the PDF continues on the next page. Large drawings (their own viewBox wider than the card) keep their width.
                // 1.4.84: narrower still when the small text needs it: the page is laid out at the width where its small
                // text prints at 8 pt or more across one A4 page (11.5 px text -> 775 px), so the PDF needs no side-by-side parts
                // 1.4.86: a page with a main drawing keeps its width (the drawing is not squeezed; the PDF puts it whole on page 1)
                else if (!mainDrawing(host)) { var fit = Math.max(600, Math.floor(smallTextPx(host) * PDF_PAGE_PT / PDF_MIN_PT)); if (w0 > Math.min(860, fit)) w0 = Math.min(860, fit); }
              } catch (e) {}
              var size = wholeSize(host, w0);
              var w = size[0], h = size[1];
              // 1.4.86: where the main drawing ends (share of the picture's height): the PDF cuts page 1 from this picture
              window.__bosLastSplit = null;
              try { if (!opts.part) { var blk = mainDrawing(b.copy); if (blk) { var hb = host.getBoundingClientRect(), rb = blk.getBoundingClientRect();
                if (h > 0 && rb.bottom > hb.top) window.__bosLastSplit = Math.min(1, (rb.bottom - hb.top) / h); } } } catch (e) {}
              // 1.4.66: a wide drawing (a 1920-unit architecture, a long timeline) is shown shrunk inside a narrow card, so
              // 3 x the card gave its text only ~14 px. Raise the scale until every large drawing gets enough pixels
              // for each unit of its own size: 4 (5 at High quality), and the rest of the page 4 x (5 x), within the limits below.
              try {
                var per = hi ? 5 : 4;
                bigDrawings(host).forEach(function (sv) {
                  var vb = sv.viewBox && sv.viewBox.baseVal, bw = sv.getBoundingClientRect().width;
                  if (vb && vb.width > 0 && bw >= 240) scale = Math.max(scale, Math.min(10, per * vb.width / bw));
                });
                host.querySelectorAll("canvas").forEach(function (cv) {   // canvases (charts, maps) keep their own pixels
                  var bw = cv.getBoundingClientRect().width;
                  if (bw >= 240 && cv.width > 0) scale = Math.max(scale, Math.min(10, cv.width / bw));
                });
              } catch (e) {}
              var run = function (sc, maxPx) {
                var s2 = Math.min(sc, Math.sqrt(maxPx / Math.max(1, w * h)), maxSide / w, maxSide / h);
                window.html2canvas(host, {
                  scale: s2, backgroundColor: (window.__xPaletteBg || "#ffffff"), useCORS: true, logging: false, width: w, height: h, x: 0, y: 0, scrollX: 0, scrollY: 0,
                  windowWidth: document.documentElement.clientWidth || window.innerWidth, windowHeight: window.innerHeight,
                  onclone: function (doc) { var c = doc.getElementById("__xhost"); if (c) { c.style.left = "0px"; c.style.top = "0px"; c.style.zIndex = "2147483647"; c.style.width = w + "px"; try { fixSvgMargins(c); } catch (e) {} } }
                }).then(function (canvas) {
                  var url = canvas.toDataURL("image/png");
                  if (url.length < 200 && s2 > 0.6) { run(s2 * 0.7, maxPx * 0.5); return; }
                  // 1.4.80: what the PDF needs to keep text readable: the layout width and the size of the small text
                  // (10th percentile of the rendered text heights, so a few tiny labels do not decide it)
                  try { window.__bosLastMeasure = { css_w: w, font_px: smallTextPx(host) };
                  } catch (e) { window.__bosLastMeasure = null; }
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

  // Only the style rules the visual uses (21 Dec 2026): a saved Rules Table carried the whole app's 670 KB of CSS.
  // A rule is kept when its selector (pseudo parts removed) matches the visual or something inside it; :root rules
  // (CSS variables), @font-face and @keyframes are kept; @media blocks keep only their matching rules.
  function pageCss(targetId) {
    var root = targetId ? document.getElementById(targetId) : null;
    var used = function (sel) {
      if (!root) return true;
      return sel.split(",").some(function (s) {
        s = s.replace(/::?(before|after|hover|focus|active|visited|first-letter|first-line|placeholder|selection|marker|-webkit-[a-z-]+|-moz-[a-z-]+)(\([^)]*\))?/g, "").trim();
        if (!s || s === "*" || /^(html|body|:root)$/.test(s)) return true;
        try { return root.matches(s) || !!root.querySelector(s); } catch (e) { return false; }
      });
    };
    var take = function (rules) {
      var out = "";
      for (var j = 0; j < rules.length; j++) {
        var r = rules[j];
        if (r.type === 1) { if (used(r.selectorText || "")) out += r.cssText + "\n"; }
        else if (r.type === 4) { var inner = take(r.cssRules || []); if (inner) out += "@media " + r.media.mediaText + "{" + inner + "}\n"; }
        else if (r.type === 5 || r.type === 7) out += r.cssText + "\n";
      }
      return out;
    };
    var css = "";
    for (var i = 0; i < document.styleSheets.length; i++) {
      try { var r = document.styleSheets[i].cssRules; if (r) css += take(r); } catch (e) { /* another site's sheet */ }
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
  // MathJax 2 keeps three copies of every formula: the rendered one, a hidden preview and a MathML copy
  // in the data-mathml attribute (plus an assistive MathML block). Only the rendered one is wanted in a
  // saved page - the others are invisible there, are read twice by anything that copies the text, and made
  // one saved table about 700 kB (18 Dec 2026). The rendered formula and its source script both stay.
  function trimMathJax(root) {
    root.querySelectorAll(".MathJax_Preview, .MJX_Assistive_MathML, .MathJax_SVG_Hidden").forEach(function (n) { n.parentNode && n.parentNode.removeChild(n); });
    root.querySelectorAll("[data-mathml]").forEach(function (n) { n.removeAttribute("data-mathml"); });
  }

  // A saved table is as wide as its columns make it, and the saved page unclips every scroller so nothing is cut
  // off - which left the only way of seeing the right-hand columns as zooming the whole page out (owner,
  // 19 Dec 2026). The saved page now carries the same two controls the app has: column width, and a slider that
  // scrolls the table left and right. Both are plain HTML, so the file stays self-contained and still prints.
  // Every saved page (tables AND diagrams, all four main groups) carries a slider that scrolls the content left and
  // right; pages with columns (tables, matrices, grids, canvases) also get a Column width control (owner, 20 Dec 2026).
  function savedTableControls(colWidthCss, withWidth) {
    var n = parseInt(String(colWidthCss).replace(/[^0-9]/g, ""), 10);
    if (!(n > 0)) n = 30;
    var css =
      ".bos-ctl{position:sticky;top:0;z-index:50;display:flex;flex-wrap:wrap;gap:18px;align-items:center;" +
      "margin:0 0 12px;padding:10px 14px;background:#f2f8f8;border:1px solid #d7e5e5;border-radius:10px;" +
      "font:13px system-ui,-apple-system,Segoe UI,Roboto,sans-serif;color:#002C3C}" +
      ".bos-ctl label{display:flex;gap:8px;align-items:center;font-weight:600}" +
      ".bos-ctl input[type=range]{width:230px;accent-color:#008A82}" +
      ".bos-ctl output{min-width:52px;font-weight:400}" +
      "#bosScroll{overflow-x:auto;overflow-y:visible;max-width:100%}" +
      ".bos-cwon table:not([data-no-colwidth] table) td,.bos-cwon table:not([data-no-colwidth] table) th{min-width:var(--bos-cw)}" +
      "@media print{.bos-ctl{display:none}#bosScroll{overflow:visible}}";
    var bar =
      '<div class="bos-ctl" data-bos-skip="1">' +
      (withWidth ? '<label>Column width <input id="bosCw" type="range" min="5" max="400" step="5" value="' + n + '">' +
                   '<output id="bosCwV">' + n + 'ch</output></label>' : '') +
      '<label>Scroll left - right <input id="bosSx" type="range" min="0" max="100" step="1" value="0"></label>' +
      '<span id="bosHint" style="font-weight:400;color:#5b7577"></span></div>';
    var js =
      '<script>(function(){' +
      'var cw=document.getElementById("bosCw"),cv=document.getElementById("bosCwV"),' +
      'sx=document.getElementById("bosSx"),hint=document.getElementById("bosHint"),box=document.getElementById("bosScroll");' +
      'function canScroll(e){if(!e)return false;var o=getComputedStyle(e).overflowX;' +
      'return (o==="auto"||o==="scroll")&&e.scrollWidth-e.clientWidth>1;}' +
      'function scroller(){var c=[].slice.call(document.querySelectorAll(".flex-table-scroll,.dt-scroll,.ss-scroll"));c.push(box);' +
      'for(var i=0;i<c.length;i++){if(canScroll(c[i]))return c[i];}return box;}' +
      'var sc=box;' +
      'function sync(){sc=scroller();var m=Math.max(0,sc.scrollWidth-sc.clientWidth);' +
      'sx.max=m;sx.disabled=m<1;if(+sx.value>m)sx.value=m;sc.scrollLeft=+sx.value;' +
      'hint.textContent=m<1?"everything fits the width":"drag to see the rest";}' +
      'var grids=[].slice.call(document.querySelectorAll(".diagram-grid,[data-bos-grid]")).filter(function(g){return !g.closest("[data-no-colwidth]");}).map(function(g){' +
      'return {g:g,n:Math.max(1,getComputedStyle(g).gridTemplateColumns.split(" ").filter(Boolean).length)};});' +
      'var moved=false;' +
      'function setW(){if(!cw){setTimeout(sync,0);return;}var w=cw.value+"ch";' +
      'document.documentElement.style.setProperty("--flex-col-width",w);document.documentElement.style.setProperty("--bos-cw",w);' +
      'if(moved){document.body.classList.add("bos-cwon");grids.forEach(function(x){x.g.style.gridTemplateColumns="repeat("+x.n+",minmax("+w+",1fr))";});}' +
      'cv.textContent=w;setTimeout(sync,0);}' +
      'if(cw)cw.addEventListener("input",function(){moved=true;setW();});' +
      'sx.addEventListener("input",function(){sc.scrollLeft=+sx.value;});' +
      'document.addEventListener("scroll",function(e){if(e.target===sc)sx.value=sc.scrollLeft;},true);' +
      'window.addEventListener("resize",sync);window.addEventListener("load",sync);setW();sync();' +
      '})();<\/script>';
    return { css: css, bar: bar, js: js };
  }

  // The saved page's knowledge graphs: each picture of a graph is replaced by the live graph (drag, zoom, Untangle),
  // started from the layout the user had in the app. The graph code is written into the page, so it works offline.
  function kgLiveScript(kg) {
    if (!kg || !kg.length || !window.BosKGFactory) return "";
    var data = JSON.stringify(kg).replace(/</g, "\\u003c");
    return "<script>window.BosKGFactory=" + window.BosKGFactory.toString() + ";window.BosKG=window.BosKGFactory();" +
      "(function(){var D=" + data + ";document.querySelectorAll('[data-kg-idx]').forEach(function(e){var i=+e.getAttribute('data-kg-idx');" +
      "var h=document.createElement('div');h.style.width='100%';e.parentNode.replaceChild(h,e);try{window.BosKG.mount(h,D[i]);}catch(x){h.textContent='The live graph could not be drawn: '+x;}});})();<\/script>";
  }

  // 1.4.32: the saved page carries the Animate engine (www/js/hub_anim.js), so the button works offline too
  function animScript() {
    if (!window.HubAnimFactory) return "";
    return (window.HubAnim && window.HubAnim.css ? '<style id="ha-css">' + window.HubAnim.css + "</style>" : "") + "<script>window.HubAnimFactory=" + window.HubAnimFactory.toString() + ";window.HubAnim=window.HubAnimFactory();" +
      "(function(){function g(){window.HubAnim.scan(document);}if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',g);else g();})();<\/script>";
  }

  window.bosSnapshot = function (targetId) {
    if (window.HubAnim) try { window.HubAnim.stopAll(); } catch (e) {}   // never save a half-played animation
    var b = buildCopy(targetId, true), el = b.el;
    trimMathJax(b.copy);
    // a wide table: the card around it grows with the table (on screen it scrolls inside the card)
    // (designed diagrams with their own layout, [data-no-colwidth], keep their width: max-content broke them, 1.4.19)
    var freeTables = Array.prototype.some.call(b.copy.querySelectorAll("table"), function (t) { return !t.closest("[data-no-colwidth]"); });
    // 1.4.22: Technical Design pages (not the studios) never grow with their text (long cells made the page screens wide); other
    // free tables grow, but a cell wraps after 70 characters so one long cell cannot stretch the page
    var fitPage = (/^techdesign_/.test(targetId) && !/^techdesign_(matrix|infographic)/.test(targetId)) || !!b.copy.querySelector("[data-fit-page]");
    // 1.4.44: the card grows only as wide as its widest table needs. "max-content" made every grid and flex row of the
    // visual one long line (a 7S page became 2,700 px wide, the drawing sat off to the right and the cards ran off the page).
    if (freeTables && !fitPage) {
      var need = 0;
      Array.prototype.forEach.call(el.querySelectorAll("table"), function (t) { if (!t.closest("[data-no-colwidth]")) need = Math.max(need, t.scrollWidth); });
      if (need > el.clientWidth) b.copy.style.width = (need + 40) + "px";
      b.copy.style.minWidth = "100%";
    }
    if (fitPage) { b.copy.style.width = "100%"; b.copy.style.maxWidth = "1920px"; b.copy.style.minWidth = "0"; }
    var title = el.getAttribute("data-export-title") || "Visualisation";
    var unclip = "[data-xfull]{overflow:visible!important;max-height:none!important;max-width:none!important;height:auto!important;}" +
      " #bosScroll td,#bosScroll th{white-space:normal;overflow-wrap:anywhere;max-width:70ch}" +
      (fitPage ? " #bosScroll svg{max-width:100%!important;height:auto!important}" : "");
    var esc = function (s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;"); };
    var vars = pageVars(targetId);
    var hasCols = Array.prototype.some.call(b.copy.querySelectorAll("table, .diagram-grid, [data-bos-grid]"), function (t) { return !t.closest("[data-no-colwidth]"); });
    var ctl = savedTableControls((/--flex-col-width:\s*([^;}]+)/.exec(vars) || [, "30ch"])[1], hasCols);
    var body = b.extra + ctl.bar + '<div id="bosScroll">' + inAncestors(targetId, b.copy.outerHTML) + "</div>" + ctl.js + kgLiveScript(b.kg) + animScript();
    var page = "<!DOCTYPE html><html><head><meta charset=\"UTF-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1.0\"><title>" + esc(title) +
      "</title><style>" + pageCss(targetId) + "</style><style>" + unclip + " body{padding:16px;background:#fff}" + vars + ctl.css + "</style></head><body class=\"" + esc(document.body.className) + "\">" +
      body + "</body></html>";   // no "Atera Operations Hub - <date>" line (owner, 14 Dec 2026)
    var md = ""; try { md = toMd(el); } catch (e) {}
    var ftype = el.getAttribute("data-file-type") || "";
    return { html: page, md: md, text: cellText(el).replace(/\u00a0/g, " "), title: title, type: ftype, meta: b.meta, path: b.path };
  };

  // ------------------------------------------------------------------ the Knowledge pages' Save bar
  function barValues(barId) {
    var bar = document.getElementById(barId);
    var f = [];
    if (bar) bar.querySelectorAll("input.bos-std-fmt:checked").forEach(function (c) { var l = c.closest(".bos-std-tablefmt"); if (!l || l.style.display !== "none") f.push(c.value); });
    var page = bar && bar.querySelector("select.bos-std-page");
    return { formats: f, page: page ? page.value : "A4" };
  }
  var barTarget = {};   // 1.4.52: which drawing each Save bar saved last
  function barStatus(barId, cls, text, open) {
    var s = document.querySelector("#" + barId + " .bos-std-status");
    var el0 = barTarget[barId] && document.getElementById(barTarget[barId]);
    // 1.4.64 (owner 27 Dec 2026): one "Open the folder" only - the one in the "Files saved: <folder>" line above the drawing. The Save bar's message keeps it only when there is no drawing to put that line on.
    if (s) { s.className = "bos-std-status " + cls; s.textContent = text; if (open && !el0) s.insertAdjacentHTML("beforeend", open); }
    if (open && barTarget[barId]) window.bosOpenPersist(barTarget[barId], open, text);
  }
  // 1.4.52 (owner 26 Dec 2026): once the files are saved, "Open the folder" stays in the visual's box, just above the
  // drawing, until another item is drawn there. It is outside the drawing, so it is never in the saved files.
  window.bosOpenPersist = function (targetId, open, text) {
    var el = document.getElementById(targetId); if (!el || !open) return;
    var host = el.closest(".export-capture-target") || el; while (host.parentNode && host.parentNode.classList && host.parentNode.classList.contains("export-capture-target")) host = host.parentNode;
    var prev = host.previousElementSibling, box = (prev && prev.classList.contains("bos-open-persist")) ? prev : null;
    if (!box) { box = document.createElement("div"); box.className = "bos-open-persist ha-skip"; box.setAttribute("data-html2canvas-ignore", "true"); host.parentNode.insertBefore(box, host); }
    var lines = String(text || "").split("\n"), where = "";
    for (var i = 0; i < lines.length; i++) if (/^(G|[A-Z]):[\/]|^\/|Folder:/.test(lines[i].trim())) { where = lines[i].trim(); break; }
    box.innerHTML = '<span class="bos-op-txt"><i class="fa fa-check-circle"></i> Files saved' + (where ? ': ' + where.replace(/[<>&]/g, function (c) { return {"<": "&lt;", ">": "&gt;", "&": "&amp;"}[c]; }) : '') + '</span>' + open;
  };
  (function () { if (document.getElementById("bos-op-css")) return; var st = document.createElement("style"); st.id = "bos-op-css";
    st.textContent = ".bos-open-persist{display:flex;flex-wrap:wrap;align-items:center;gap:10px;margin:4px 0 8px;padding:6px 10px;border:1px solid #bfe3df;border-radius:8px;background:#EEF8F7;color:#002C3C;font-size:12.5px}" +
      ".bos-open-persist .bos-open-saved{margin:0}.bos-open-persist .bos-op-txt{flex:1 1 300px;word-break:break-all}.bos-open-persist .btn{color:#fff!important;background:#008A82;border-color:#008A82}";
    (document.head || document.documentElement).appendChild(st); })();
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
  // The text of one cell, as a person reads it (18 Dec 2026).
  // MathJax 2 replaces "$...$" with rendered spans whose text is unusable - in maths mode the spaces are
  // dropped and the letters are set in a maths italic, so "$46,000 - $47,000 around approval" came out of
  // innerText as "46,000-47,000aroundapproval". It also leaves two hidden copies of every formula
  // (MathJax_Preview and the assistive MathML), which innerText reads a second time. So: skip everything
  // MathJax drew and take its source back from the <script type="math/tex"> it keeps beside it.
  function cellText(td) {
    if (!td.querySelector(".MathJax, .MathJax_Preview, .MathJax_Display, script[type^='math/']")) {
      return td.innerText || td.textContent || "";
    }
    // No source script beside the formulas (an already-saved page, or SVG output): the source cannot be put
    // back, so keep what is on screen rather than dropping the formula altogether.
    if (!td.querySelector("script[type^='math/']")) return td.innerText || td.textContent || "";
    var out = "";
    (function walk(node) {
      for (var n = node.firstChild; n; n = n.nextSibling) {
        if (n.nodeType === 3) { out += n.nodeValue; continue; }
        if (n.nodeType !== 1) continue;
        if (n.tagName === "SCRIPT") {
          var ty = n.getAttribute("type") || "";
          if (ty.indexOf("math/") === 0) { var d = ty.indexOf("mode=display") >= 0 ? "$$" : "$"; out += d + (n.textContent || "") + d; }
          continue;
        }
        var cls = typeof n.className === "string" ? n.className : "";
        if (/(^|\s)(MathJax|MathJax_Preview|MathJax_Display|MathJax_SVG|MathJax_SVG_Display|MJX_Assistive_MathML)(\s|$)/.test(cls)) continue;
        if (n.tagName === "BR") { out += "\n"; continue; }
        walk(n);
      }
    })(td);
    return out;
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
          r.push({ t: cellText(td).replace(/\u00a0/g, " ").replace(/[ \t]+\n/g, "\n").replace(/\n{3,}/g, "\n\n").trim(),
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
        if (p && p.classList && p.classList.contains("ha-bar")) p = p.previousElementSibling;   // 1.4.44: never the Play bar
        if (p) { var tx = cellText(p).replace(/\s+/g, " ").trim(); if (tx && tx.length < 200 && !p.querySelector("table")) cap = tx; break; }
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

  window.bosStdSave = function (barId, targetId, dest, opt) {
    if (!window.Shiny || !Shiny.setInputValue) { alert("The page is not connected to the app; reload it."); return; }
    opt = opt || {};
    var v = barValues(barId);
    if (opt.formats) v.formats = opt.formats.slice();   // "Save, draw & export": HTML, PDF and PNG whatever is ticked
    var autoFail = function (msg) { if (opt.auto) Shiny.setInputValue("bos_auto_fail", { step: 3, msg: msg, nonce: Date.now() }, { priority: "event" }); };
    if (!v.formats.length) { barStatus(barId, "bos-ds-err", "Choose at least one format."); return; }
    try { localStorage.setItem("bos_std_formats", JSON.stringify(v.formats)); localStorage.setItem("bos_std_page", v.page); } catch (e) {}
    barTarget[barId] = targetId;
    var el = document.getElementById(targetId);
    if (!el || !el.children.length) { barStatus(barId, "bos-ds-err", "Nothing to save yet - show the visual first."); autoFail("Nothing to save - the drawing is empty."); return; }
    var pics = v.formats.filter(function (f) { return ["pdf", "pptx", "png", "jpg", "gif", "tiff", "svg"].indexOf(f) >= 0; });
    barStatus(barId, "bos-ds-busy", pics.length ? "Taking the picture of the whole visual..." : "Preparing...");
    var snap;
    try { snap = window.bosSnapshot(targetId); } catch (e) { barStatus(barId, "bos-ds-err", "The visual could not be copied: " + (e.message || e)); autoFail("The visual could not be copied: " + (e.message || e)); return; }
    var brand = window.bosLookValues();
    var go = function (png) {
      barStatus(barId, "bos-ds-busy", dest === "drive" ? "Uploading to Google Drive..." : "Making the files...");
      window.bosFooterPng(brand).then(function (footer) { Shiny.setInputValue("bos_std_job", {
        brand: brand, footer: footer || "",
        nonce: Date.now() + "_" + Math.random().toString(36).slice(2), bar: barId, target: targetId, dest: dest, auto: opt.auto || "",
        module: targetId.replace(/-.*$/, ""), formats: v.formats, page: v.page, png: png || "",
        pdf_top: pdfTop, pdf_rest: pdfRest, pdf_split: pdfSplit, rest_measure: restMeasure,   // 1.4.85: the drawing on one PDF page, the rest after it
        measure: mainMeasure || null,   // 1.4.80: layout width + small-text size, for a readable PDF (1.4.84: of the main picture, not the caption's)
        html: v.formats.indexOf("html") >= 0 || v.formats.indexOf("svg") >= 0 ? snap.html : "", md: snap.md, title: snap.title, type: snap.type || "", meta: snap.meta, path: snap.path,
        tables: (function () { try { return JSON.stringify(window.bosTablesOf(el)); } catch (e) { return ""; } })(),
        caption: capPng || "", has_caption: !!cap,   // 1.4.44: explanation, formulas and sources under a table, for the PDF
        graphics: (function () { try {   // a diagram, chart or picture besides the tables: PDF / PowerPoint must show it too
          if (el.querySelector("[data-graphic]")) return true;   // designed diagrams (matrices, grids...): the PDF is their picture, not a rebuilt table (1.4.19)
          return Array.prototype.some.call(el.querySelectorAll("svg, canvas, img"), function (g) {
            var r = g.getBoundingClientRect(); return r.width >= 160 && r.height >= 80; });
        } catch (e) { return false; } })()
      }, { priority: "event" }); });
    };
    var capPng = "", cap = el.querySelector(".hub-caption"), go0 = go, mainMeasure = null, pdfTop = "", pdfRest = "", restMeasure = null, pdfSplit = "";
    // 1.4.44: a table-only visual gets a real-table PDF; its caption (explanation, formulas, sources) is added as a picture
    if (cap && pics.indexOf("pdf") >= 0 && el.querySelector("table")) {
      go = function (png) {
        var had = cap.id; if (!had) cap.id = "__bosCap" + Date.now();
        window.bosWholePng(cap.id).then(function (c) { capPng = c || ""; }).catch(function () { capPng = ""; })
          .then(function () { if (!had) cap.removeAttribute("id"); go0(png); });
      };
    }
    var split = pics.indexOf("pdf") >= 0 && window.bosHasDrawing(el);
    var start = function () { return window.bosWholePng(targetId).then(function (png) {
      mainMeasure = window.__bosLastMeasure || null;
      if (!split) return go(png);
      barStatus(barId, "bos-ds-busy", "Laying out the text after the drawing at a readable size...");
      // 1.4.86: page 1 is cut from this picture (no second capture of the drawing); only the text after it is laid out
      // again at a readable A4 width, at 3 x (it is text: enough pixels, quicker)
      pdfSplit = window.__bosLastSplit;
      if (!pdfSplit || pdfSplit >= 0.995) { pdfSplit = pdfSplit || ""; return go(png); }
      return window.bosWholePng(targetId, { part: "rest", scale: 3, maxPixels: 50000000 })
        .then(function (r) { pdfRest = r || ""; restMeasure = window.__bosLastMeasure || null; go(png); })
        .catch(function () { pdfSplit = ""; pdfRest = ""; go(png); });
    }); };
    // 1.4.85: formulas that are still being added (LaTeX ticked) are waited for, so the saved files carry them
    if (pics.length) (window.hubEnrichWait ? window.hubEnrichWait(el, function (m) { barStatus(barId, "bos-ds-busy", m); }) : Promise.resolve()).then(start).catch(function (e) { barStatus(barId, "bos-ds-err", "The picture could not be taken: " + (e && e.message || e)); autoFail("The picture could not be taken: " + (e && e.message || e)); });
    else go("");
  };
  // 1.4.45: a recorded animation is saved like the other formats of this visual: same folder, same name, ".mp4"
  window.bosSaveVideo = function (targetId, blob, ext, say) {
    say = say || function () {};
    if (!window.Shiny || !Shiny.setInputValue) { say("The page is not connected to the app; reload it."); return; }
    var snap = null; try { snap = window.bosSnapshot(targetId); } catch (e) { snap = null; }
    var el = document.getElementById(targetId), barId = targetId + "_stdbar";
    window.__bosVideoSay = window.__bosVideoSay || {}; var key = Date.now() + "_" + Math.random().toString(36).slice(2); window.__bosVideoSay[key] = say;
    var r = new FileReader();
    r.onload = function () {
      Shiny.setInputValue("bos_std_job", { nonce: key, bar: barId, target: targetId, dest: "folder", auto: "", video_key: key,
        module: targetId.replace(/-.*$/, ""), formats: ["mp4"], page: "A4", png: "", html: "", md: snap ? snap.md : "",
        title: snap ? snap.title : ((el && el.getAttribute("data-export-title")) || "Visualisation"), type: snap ? (snap.type || "") : "",
        meta: snap ? snap.meta : {}, path: snap ? snap.path : "", brand: window.bosLookValues(), footer: "",
        video: String(r.result || ""), video_ext: ext }, { priority: "event" });
    };
    r.onerror = function () { say("The video could not be read for saving."); };
    r.readAsDataURL(blob);
  };
  // ------------------------------------------------------------------ the look bar: palette + footer (above each Save bar)
  // 1.4.55 (owner 26 Dec 2026): the footer (logo + stylised name + page numbers) is ON unless you untick it, and your
  // choice is kept by the app itself (_hub_data/look_settings.json), so another browser or window uses it too
  function lookGet() { var o = {}; try { o = JSON.parse(localStorage.getItem("bos_look") || "{}") || {}; } catch (e) { o = {}; }
    if (o.logo === undefined) o.logo = true; if (o.name === undefined) o.name = true; if (o.pages === undefined) o.pages = true; return o; }
  function lookSet(o) { try { localStorage.setItem("bos_look", JSON.stringify(o)); } catch (e) {}
    try { if (window.Shiny && Shiny.setInputValue) Shiny.setInputValue("bos_look_saved", JSON.stringify(o), { priority: "event" }); } catch (e) {} }
  function lookLoad(o) { if (!o || typeof o !== "object") return; try { localStorage.setItem("bos_look", JSON.stringify(o)); } catch (e) {}
    document.querySelectorAll(".bos-look-bar").forEach(function (b) { if (b.id && window.bosLookRestore) window.bosLookRestore(b.id, ""); }); }
  if (window.jQuery) jQuery(document).on("shiny:connected", function () { Shiny.addCustomMessageHandler("bos-look-load", function (m) { try { lookLoad(JSON.parse(m.look || "{}")); } catch (e) {} }); });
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
  // the footer strip of saved pages (logo / name) as a PNG data URL, 4000 px wide (1.4.66: was 2000, soft under the
  // larger pictures); "" when neither is chosen
  window.bosFooterPng = function (b) {
    if (!b || (!b.logo && !b.name)) return Promise.resolve("");
    return Promise.all([b.logo ? loadLogo() : null, b.name ? loadFont() : false]).then(function (r) {
      var k = 2, w = 2000 * k, h = 150 * k, c = document.createElement("canvas"); c.width = w; c.height = h;
      var g = c.getContext("2d"); g.fillStyle = b.bg; g.fillRect(0, 0, w, h);
      g.globalAlpha = 0.28; g.fillStyle = b.fg; g.fillRect(50 * k, 8 * k, w - 100 * k, 3 * k); g.globalAlpha = 1;
      var x = 50 * k;
      if (b.logo && r[0]) { var lh = 118 * k, lw = lh * r[0].width / r[0].height; g.drawImage(r[0], x, (h - lh) / 2 + 6 * k, lw, lh); x += lw + 50 * k; }
      if (b.name) { g.fillStyle = b.fg; g.font = "italic 600 " + (64 * k) + "px DancingScriptX, cursive"; g.textBaseline = "middle"; g.fillText(b.nameText, x, h / 2 + 6 * k); }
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
    if (targetId && o.palette && o.palette !== "atera" && window.__xPalette) setTimeout(function () { window.__xPalette(o.palette, targetId); }, 600);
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
    Shiny.addCustomMessageHandler("bos-open-persist", function (m) { window.bosOpenPersist(m.target, m.open, m.text); });
    Shiny.addCustomMessageHandler("bos-std-status", function (m) { barStatus(m.bar, m.cls || "bos-ds-ok", m.text || "", m.open || ""); });
    Shiny.addCustomMessageHandler("bos-video-done", function (m) { var f = window.__bosVideoSay && window.__bosVideoSay[m.key];   // 1.4.45: tell the visual that recorded it
      if (f) { f(m.text || "", m.open || ""); delete window.__bosVideoSay[m.key]; } });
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


// ===================================================================== "Save, draw & export" (20 Dec 2026)
// The server registers each tab's Save / Upload to BigQuery button (bos-auto-register); a second button is placed
// right after it. Its click is the "<id>_auto" input. After the save the server draws the item and sends
// bos-auto-save: wait until the drawing has appeared and stopped changing, then save it as HTML, PDF and PNG.
(function () {
  var reg = {};
  function place() {
    Object.keys(reg).forEach(function (btnId) {
      var b = document.getElementById(btnId);
      if (!b || document.getElementById(btnId + "_autobtn")) return;
      var a = document.createElement("button");
      a.type = "button"; a.id = btnId + "_autobtn"; a.className = "btn btn-warning bos-auto-btn";
            a.title = "Save to BigQuery, draw the visualisation, then save it as HTML, PDF and PNG in the save folder";
      a.innerHTML = '<i class="fa fa-wand-magic-sparkles fa-magic"></i> Save, draw &amp; export (HTML, PDF, PNG)';
      a.onclick = function () { Shiny.setInputValue(reg[btnId], Date.now(), { priority: "event" }); };
      b.insertAdjacentElement("afterend", a);
      tidy(b, a);
    });
  }
  // 20 Dec 2026: the tab's buttons in one even grid (the orange one last), the Save text box full width below them.
  // Only the row that holds the registered button changes; the buttons are moved, not copied, so their inputs keep working.
  function tidy(b, a) {
    var row = b.closest(".row");
    if (!row || row.querySelector(".bos-action-bar")) return;
    var btns = Array.prototype.filter.call(row.querySelectorAll("button.action-button, a.action-button"), function (x) {
      return !x.closest(".bos-diagram-save") && x.offsetParent !== null; });
    if (btns.indexOf(a) < 0) btns.push(a);
    btns = btns.filter(function (x) { return x !== a; }).concat([a]);
    var saves = Array.prototype.filter.call(row.querySelectorAll(".bos-diagram-save"), function (x) { return !x.closest(".bos-action-bar"); });
    var oldCols = [];
    btns.concat(saves).forEach(function (x) { var c = x.closest("[class*='col-']"); if (c && row.contains(c) && oldCols.indexOf(c) < 0) oldCols.push(c); });
    // 1.4.55 (owner 26 Dec 2026): row 1 = the Generate button (with its API-call count and Stop); row 2, below it = the
    // other buttons (Re-Parse & Draw, Preview & Save to BigQuery, Save, draw & export ...)
    var isGen = window.hubIsGenButton || function () { return false; };
    var genB = btns.filter(function (x) { return isGen(x); }), restB = btns.filter(function (x) { return !isGen(x); });
    var bar0 = null;
    if (genB.length && restB.length) {
      bar0 = document.createElement("div"); bar0.className = "bos-action-bar bos-action-gen";
      genB.forEach(function (x) { x.style.width = ""; x.style.marginTop = ""; x.style.marginLeft = ""; x.classList.add("bos-action-btn"); bar0.appendChild(x);
        var w = document.querySelector(".hub-calls[data-for='" + x.id + "']"); if (w) bar0.appendChild(w); });
      btns = restB;
    }
    var bar = document.createElement("div"); bar.className = "bos-action-bar";
    btns.forEach(function (x) { x.style.width = ""; x.style.marginTop = ""; x.style.marginLeft = ""; x.classList.add("bos-action-btn"); bar.appendChild(x); });
    var under = document.createElement("div"); under.className = "bos-action-save";
    saves.forEach(function (x) { under.appendChild(x); });
    var wrap = document.createElement("div"); wrap.className = "col-sm-12 bos-action-wrap";
    if (bar0) wrap.appendChild(bar0); wrap.appendChild(bar); if (saves.length) wrap.appendChild(under);
    row.insertBefore(wrap, row.firstChild);
    oldCols.forEach(function (c) { if (!c.querySelector("input, select, textarea, button, .shiny-html-output, .shiny-text-output")) c.style.display = "none"; });
  }
  (function css() {
    if (document.getElementById("bos-action-css")) return;
    var st = document.createElement("style"); st.id = "bos-action-css";
    st.textContent = ".bos-action-bar{display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:10px;margin:4px 0 12px}" +
      ".bos-action-bar .bos-action-btn{width:100%;min-height:46px;white-space:normal;line-height:1.25;margin:0!important;display:flex;align-items:center;justify-content:center;gap:6px}" +
      ".bos-action-bar .bos-auto-btn{background:linear-gradient(135deg,#f39c12,#e67e22);border-color:#e67e22;color:#fff;font-weight:600;font-size:16px}" +
      ".bos-action-save .bos-diagram-save{width:100%;max-width:none;margin:0 0 6px}";
    (document.head || document.documentElement).appendChild(st);
  })();
  setInterval(place, 1000);   // tabs that are drawn later get their button too
  function waitDrawn(targetId, done, fail) {
    var t0 = Date.now(), last = "", stable = 0;
    (function tick() {
      var el = document.getElementById(targetId);
      var busy = el && (el.closest(".recalculating") || el.querySelector(".recalculating") || el.querySelector('[data-kg-ready="0"]'));
      var sig = el ? (el.children.length + ":" + el.scrollWidth + "x" + el.scrollHeight + ":" + el.querySelectorAll("svg *, canvas, img, td").length) : "";
      if (el && el.children.length && !busy && el.scrollHeight > 40) { stable = (sig === last) ? stable + 1 : 0; last = sig; }
      if (stable >= 3) return done();
      if (Date.now() - t0 > 120000) {
        // 1.4.42: a drawing that is on screen but still changing is saved, not abandoned
        if (el && el.children.length && el.scrollHeight > 40) return done();
        return fail(el ? "The drawing did not appear within 2 minutes." : "The drawing did not appear (its box was not found).");
      }
      setTimeout(tick, 500);
    })();
  }
  function register() {
    Shiny.addCustomMessageHandler("bos-auto-register", function (m) { reg[m.btn] = m.input; place(); });
    Shiny.addCustomMessageHandler("bos-auto-save", function (m) {
      setTimeout(function () {
        waitDrawn(m.target, function () {
          var t = document.getElementById(m.target); if (t && t.scrollIntoView) t.scrollIntoView({ block: "nearest" });
          if (!document.getElementById(m.bar)) {
            Shiny.setInputValue("bos_auto_fail", { step: 3, msg: "The Save bar of the drawing was not found.", nonce: Date.now() }, { priority: "event" }); return; }
          window.bosStdSave(m.bar, m.target, m.dest || "folder", { formats: m.formats, auto: m.id });
        }, function (msg) { Shiny.setInputValue("bos_auto_fail", { step: 2, msg: msg, nonce: Date.now() }, { priority: "event" }); });
      }, 600);
    });
  }
  if (window.Shiny && Shiny.addCustomMessageHandler) register();
  else if (window.jQuery) window.jQuery(document).one("shiny:connected", register);
})();
