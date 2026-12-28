/* Colour palettes for every visualisation (Book Summaries, Comparison Tables, Mind Maps, Knowledge Graphs, Sankey,
 * Strategic Analysis, Six Sigma, Technical Designs ...). The same file is used by the phone app (assets/web) and the
 * R app (www/js).
 *
 * window.__xPalette(key [, rootId]) re-colours what is on screen: page background, boxes, borders, links / lines,
 * wrapping (group) boxes, text colour and font. Every colour in the visual is mapped by its role: near-white ->
 * background / box fill, light grey -> wrapping box / border, dark -> text / lines, each distinct hue -> the next
 * colour of the palette (pale tints stay pale, dark shades stay dark). After the mapping every piece of text is
 * checked against the colour right behind it and made darker or lighter until it reaches WCAG 2.1 AA contrast
 * (4.5:1, 3:1 for large text). The saved files are photographed from the page, so they look exactly like the screen.
 * "atera" (the default) puts the original colours back.
 *
 * Palette sources: Okabe & Ito (2008) "Color Universal Design"; Paul Tol (2021) "Colour schemes" (SRON), Bright and
 * Muted; ColorBrewer 2.0 (C. Brewer, Penn State) Dark2 and Set2; IBM Design Language (Carbon) data-visualisation
 * palette; Tableau 10 (Tableau Software, M. Stone). */
(function () {
  var P = {
    atera: { name: "Atera teal (current)", source: "The app's own colours", accents: ["#008A82", "#002C3C", "#00A39A", "#E08E45", "#8E44AD", "#4CAF50"],
             bg: "#FFFFFF", text: "#1D2B33", font: "" },
    okabe: { name: "Okabe-Ito (colour-blind safe)", source: "Okabe & Ito 2008, Color Universal Design",
             accents: ["#0072B2", "#E69F00", "#009E73", "#D55E00", "#CC79A7", "#56B4E9", "#F0E442", "#000000"],
             bg: "#FFFFFF", surface: "#F7F9FB", surface2: "#EAF1F7", border: "#9AA9B8", line: "#4A5A6A", text: "#1A1A1A", muted: "#4D5866", heading: "#0B3C5D",
             font: "Inter, Roboto, 'Helvetica Neue', Arial, sans-serif" },
    tolbright: { name: "Paul Tol Bright", source: "P. Tol, SRON colour schemes (Bright)",
             accents: ["#4477AA", "#EE6677", "#228833", "#CCBB44", "#66CCEE", "#AA3377", "#BBBBBB"],
             bg: "#FFFFFF", surface: "#F8F8FA", surface2: "#EEF1F6", border: "#A3ABB7", line: "#555E6B", text: "#1C1F26", muted: "#4F5663", heading: "#223355",
             font: "'Source Sans 3', 'Source Sans Pro', Roboto, Arial, sans-serif" },
    tolmuted: { name: "Paul Tol Muted (report)", source: "P. Tol, SRON colour schemes (Muted)",
             accents: ["#332288", "#117733", "#44AA99", "#88CCEE", "#DDCC77", "#CC6677", "#AA4499", "#882255", "#999933"],
             bg: "#FCFBF7", surface: "#F6F3EA", surface2: "#ECE7DA", border: "#A89F8A", line: "#5C5546", text: "#231F18", muted: "#575043", heading: "#332288",
             font: "Georgia, 'Noto Serif', 'Times New Roman', serif" },
    dark2: { name: "ColorBrewer Dark2", source: "ColorBrewer 2.0 (C. Brewer), qualitative Dark2",
             accents: ["#1B9E77", "#D95F02", "#7570B3", "#E7298A", "#66A61E", "#E6AB02", "#A6761D", "#666666"],
             bg: "#FFFFFF", surface: "#F6F8F7", surface2: "#E8EEEB", border: "#99A6A0", line: "#4E5A55", text: "#1B2420", muted: "#4C5853", heading: "#14523F",
             font: "Roboto, 'Segoe UI', Arial, sans-serif" },
    set2: { name: "ColorBrewer Set2 (soft)", source: "ColorBrewer 2.0 (C. Brewer), qualitative Set2",
             accents: ["#66C2A5", "#FC8D62", "#8DA0CB", "#E78AC3", "#A6D854", "#FFD92F", "#E5C494", "#B3B3B3"],
             bg: "#FFFFFF", surface: "#FAFAF8", surface2: "#EFF2F0", border: "#A9B3AE", line: "#5B6661", text: "#1F2623", muted: "#505955", heading: "#2F4858",
             font: "'Trebuchet MS', 'Segoe UI', Roboto, sans-serif" },
    carbon: { name: "IBM Carbon (dark)", source: "IBM Design Language, Carbon data-visualisation palette (dark theme)",
             accents: ["#8A3FFC", "#33B1FF", "#08BDBA", "#FF7EB6", "#FA4D56", "#6FDC8C", "#4589FF", "#D2A106"],
             bg: "#161616", surface: "#262626", surface2: "#393939", border: "#6F6F6F", line: "#A8A8A8", text: "#F4F4F4", muted: "#C6C6C6", heading: "#FFFFFF",
             font: "'IBM Plex Sans', 'Helvetica Neue', Arial, sans-serif", dark: true },
    tableau: { name: "Tableau 10", source: "Tableau 10 palette (Tableau Software, M. Stone)",
             accents: ["#4E79A7", "#F28E2B", "#E15759", "#76B7B2", "#59A14F", "#EDC948", "#B07AA1", "#FF9DA7", "#9C755F", "#BAB0AC"],
             bg: "#FFFFFF", surface: "#F7F8FA", surface2: "#ECEFF4", border: "#A0A8B4", line: "#56606C", text: "#1E2329", muted: "#4E5661", heading: "#2E4A6B",
             font: "'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif" }
  };
  var ORDER = ["atera", "okabe", "tolbright", "tolmuted", "dark2", "set2", "carbon", "tableau"];
  window.__xPalettes = P; window.__xPaletteOrder = ORDER;

  // ---------------------------------------------------------------- colour maths
  function parse(c) {
    if (!c || c === "none" || c === "transparent") return null;
    var m = /rgba?\(\s*([\d.]+)[ ,]+([\d.]+)[ ,]+([\d.]+)(?:[ ,/]+([\d.]+%?))?\s*\)/i.exec(c);
    if (m) { var a = m[4] == null ? 1 : (m[4].indexOf("%") > 0 ? parseFloat(m[4]) / 100 : parseFloat(m[4])); return [+m[1], +m[2], +m[3], a]; }
    m = /^#([0-9a-f]{3,8})$/i.exec(c.trim());
    if (m) { var h = m[1]; if (h.length <= 4) h = h.split("").map(function (x) { return x + x; }).join("");
      return [parseInt(h.substr(0, 2), 16), parseInt(h.substr(2, 2), 16), parseInt(h.substr(4, 2), 16), h.length === 8 ? parseInt(h.substr(6, 2), 16) / 255 : 1]; }
    return null;
  }
  function hex(r) { return "#" + r.slice(0, 3).map(function (v) { v = Math.max(0, Math.min(255, Math.round(v))); return (v < 16 ? "0" : "") + v.toString(16); }).join(""); }
  function hsl(r) {
    var R = r[0] / 255, G = r[1] / 255, B = r[2] / 255, mx = Math.max(R, G, B), mn = Math.min(R, G, B), l = (mx + mn) / 2, s = 0, h = 0, d = mx - mn;
    if (d > 0) { s = d / (1 - Math.abs(2 * l - 1)); h = mx === R ? ((G - B) / d) % 6 : mx === G ? (B - R) / d + 2 : (R - G) / d + 4; h = (h * 60 + 360) % 360; }
    return [h, s, l];
  }
  function mix(a, b, t) { var x = parse(a), y = parse(b); return hex([x[0] + (y[0] - x[0]) * t, x[1] + (y[1] - x[1]) * t, x[2] + (y[2] - x[2]) * t]); }
  function lum(c) { var r = parse(c); if (!r) return 1; return r.slice(0, 3).map(function (v) { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); })
      .reduce(function (s, v, i) { return s + v * [0.2126, 0.7152, 0.0722][i]; }, 0); }
  function contrast(a, b) { var x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); }
  window.__xContrast = contrast;
  // the most similar colour to `c` that reaches `need` against `bg` (darker on light backgrounds, lighter on dark ones)
  function readable(c, bg, need) {
    if (contrast(c, bg) >= need) return c;
    var towards = contrast("#000000", bg) >= contrast("#FFFFFF", bg) ? "#000000" : "#FFFFFF";
    for (var t = 0.1; t <= 1.0001; t += 0.1) { var m = mix(c, towards, t); if (contrast(m, bg) >= need) return m; }
    return towards;
  }

  function fill(p) {   // the derived colours of a palette
    if (p._done) return p;
    p.surface = p.surface || p.bg; p.surface2 = p.surface2 || mix(p.bg, p.text, 0.06); p.border = p.border || mix(p.bg, p.text, 0.35);
    p.line = p.line || mix(p.bg, p.text, 0.65); p.muted = p.muted || mix(p.bg, p.text, 0.75); p.heading = p.heading || p.text;
    p._done = true; return p;
  }

  // ---------------------------------------------------------------- mapping
  var state = { key: "atera", hue: {}, n: 0, obs: null, busy: false, root: null };
  function accentFor(rgb, p) {
    var h = hsl(rgb), k = Math.round(h[0] / 20) % 18;
    if (!(k in state.hue)) state.hue[k] = state.n++;
    return p.accents[state.hue[k] % p.accents.length];
  }
  function mapColour(c, role, p) {
    var r = parse(c); if (!r || r[3] === 0) return null;
    var h = hsl(r), L = h[2], S = h[1];
    var neutral = S < 0.14 || L > 0.96 || L < 0.06;
    var out;
    if (role === "text" && L < 0.32) return p.text;                 // dark body text stays the palette's text colour
    if (role === "line" && L < 0.32 && S < 0.4) return p.line;
    if (neutral) {
      if (role === "text") out = L > 0.6 ? (p.dark ? p.text : "#FFFFFF") : (L > 0.42 ? p.muted : p.text);
      else if (role === "line") out = L > 0.85 ? p.border : (L > 0.45 ? p.border : p.line);
      else if (role === "border") out = L > 0.7 ? p.border : p.line;
      else /* fill */ out = L > 0.985 ? p.bg : (L > 0.93 ? p.surface : (L > 0.8 ? p.surface2 : (L > 0.45 ? p.border : (p.dark ? p.surface2 : p.text))));
    } else {
      var a = accentFor(r, p);
      if (L > 0.86) out = mix(a, p.bg, p.dark ? 0.7 : 0.86);        // pale tint stays pale
      else if (L > 0.72) out = mix(a, p.bg, p.dark ? 0.5 : 0.62);
      else if (L < 0.22) out = mix(a, p.dark ? "#000000" : "#111111", 0.45); // dark shade stays dark
      else out = a;
    }
    if (r[3] < 1) { var o = parse(out); return "rgba(" + o[0] + "," + o[1] + "," + o[2] + "," + r[3] + ")"; }
    return out;
  }
  function firstColour(s) { var m = /(rgba?\([^)]*\)|#[0-9a-f]{3,8}\b)/i.exec(s || ""); return m ? m[1] : null; }

  function setI(el, prop, val) { el.style.setProperty(prop, val, "important"); }
  function save(el) { if (!el.hasAttribute("data-xpal")) el.setAttribute("data-xpal", el.getAttribute("style") || ""); }
  function restore(root) {
    var all = root.querySelectorAll("[data-xpal]");
    for (var i = 0; i < all.length; i++) { var o = all[i].getAttribute("data-xpal"); if (o) all[i].setAttribute("style", o); else all[i].removeAttribute("style"); all[i].removeAttribute("data-xpal"); }
    if (root.hasAttribute && root.hasAttribute("data-xpal")) { var r = root.getAttribute("data-xpal"); if (r) root.setAttribute("style", r); else root.removeAttribute("style"); root.removeAttribute("data-xpal"); }
  }
  var SKIP = { SCRIPT: 1, STYLE: 1, META: 1, LINK: 1, TITLE: 1, HEAD: 1, NOSCRIPT: 1, BR: 1, DEFS: 1, CLIPPATH: 1, MASK: 1, MARKER: 0 };

  function effBg(el, p) {   // the colour right behind an HTML element (after mapping)
    for (var e = el; e && e.nodeType === 1; e = e.parentElement) {
      var b = parse(getComputedStyle(e).backgroundColor); if (b && b[3] > 0.5) return hex(b);
    }
    return p.bg;
  }
  function svgBehind(t, p) {  // the shape right behind an SVG text
    try {
      var bb = t.getBoundingClientRect(); if (!bb.width) return null;
      var stack = document.elementsFromPoint(bb.left + bb.width / 2, bb.top + bb.height / 2), svg = t.ownerSVGElement;
      for (var i = 0; i < stack.length; i++) {
        var e = stack[i]; if (e === t || t.contains(e) || e.tagName === "text" || e.tagName === "tspan") continue;
        if (svg && svg.contains(e) && e !== svg) { var f = parse(getComputedStyle(e).fill); if (f && f[3] > 0.5 && getComputedStyle(e).fillOpacity > 0.5) return hex(f); continue; }
        return effBg(e, p);
      }
    } catch (x) {}
    return null;
  }
  function isLarge(cs) { var fs = parseFloat(cs.fontSize) || 14, fw = parseInt(cs.fontWeight, 10) || 400; return fs >= 24 || (fs >= 18.6 && fw >= 600); }
  function hasText(el) { for (var c = el.firstChild; c; c = c.nextSibling) if (c.nodeType === 3 && c.nodeValue.trim()) return true; return false; }

  function paint(list, p) {
    var i, el, cs, v;
    for (i = 0; i < list.length; i++) {
      el = list[i]; if (SKIP[el.tagName.toUpperCase()] === 1) continue;
      cs = getComputedStyle(el); save(el);
      var svg = el instanceof SVGElement;
      if (svg) {
        if (el.tagName === "svg") { v = mapColour(cs.backgroundColor, "fill", p); if (v) setI(el, "background-color", v); }
        else if (el.tagName !== "text" && el.tagName !== "tspan") {
          v = mapColour(cs.fill, el.tagName === "path" && cs.fill === "none" ? "line" : "fill", p); if (v) setI(el, "fill", v);
          v = mapColour(cs.stroke, "line", p); if (v) setI(el, "stroke", v);
          v = mapColour(cs.stopColor, "fill", p); if (el.tagName === "stop" && v) setI(el, "stop-color", v);
        }
      } else {
        v = mapColour(cs.backgroundColor, "fill", p); if (v) setI(el, "background-color", v);
        if (/gradient/i.test(cs.backgroundImage)) { var fc = firstColour(cs.backgroundImage); setI(el, "background-image", "none"); if (fc) setI(el, "background-color", mapColour(fc, "fill", p) || p.surface); }
        if (parseFloat(cs.borderTopWidth) > 0 || parseFloat(cs.borderLeftWidth) > 0 || parseFloat(cs.borderBottomWidth) > 0) {
          ["top", "right", "bottom", "left"].forEach(function (s) { var b = mapColour(cs.getPropertyValue("border-" + s + "-color"), "border", p); if (b) setI(el, "border-" + s + "-color", b); });
        }
        if (el.tagName === "HR") setI(el, "border-color", p.border);
      }
    }
    // text: palette colour first, then the contrast check against what is right behind it
    for (i = 0; i < list.length; i++) {
      el = list[i]; if (SKIP[el.tagName.toUpperCase()] === 1) continue;
      cs = getComputedStyle(el);
      if (el instanceof SVGElement) {
        if (el.tagName !== "text" && el.tagName !== "tspan") continue;
        var halo = el.hasAttribute("data-halo") || (el.parentNode && el.parentNode.hasAttribute && el.parentNode.hasAttribute("data-halo"));
        if (halo && el.tagName === "text") setI(el, "stroke", p.bg);   // labels with a halo: the halo takes the page colour
        var tf = mapColour(cs.fill, "text", p) || p.text, under = halo ? p.bg : (svgBehind(el, p) || p.bg);
        setI(el, "fill", readable(tf, under, isLarge(cs) ? 3 : 4.5));
        if (p.font) setI(el, "font-family", p.font);
      } else if (hasText(el) || /^(H[1-6]|TH|TD|LI|P|SPAN|A|LABEL|STRONG|B|EM|I|SMALL|CODE)$/.test(el.tagName)) {
        var heading = /^H[1-6]$/.test(el.tagName) || /title|heading/i.test(el.className && el.className.baseVal == null ? el.className : "");
        var col = mapColour(cs.color, "text", p) || p.text;
        if (heading && !(parse(cs.color) && hsl(parse(cs.color))[1] > 0.14)) col = p.heading;
        setI(el, "color", readable(col, effBg(el, p), isLarge(cs) ? 3 : 4.5));
      }
    }
  }

  function cyPaint(root, p, back) {   // Cytoscape graphs are drawn on a canvas: re-style their elements
    var els = root.querySelectorAll("*");
    for (var i = 0; i < els.length; i++) {
      var reg = els[i]._cyreg; if (!reg || !reg.cy) continue;
      var cy = reg.cy;
      cy.batch(function () {
        cy.elements().forEach(function (e) {
          var o = e.scratch("_xpal");
          if (!o) { o = {}; ["background-color", "border-color", "color", "line-color", "target-arrow-color", "source-arrow-color", "text-background-color"].forEach(function (k) { o[k] = e.style(k); }); e.scratch("_xpal", o); }
          if (back) { Object.keys(o).forEach(function (k) { e.style(k, o[k]); }); return; }
          if (e.isNode()) {
            var bg = mapColour(o["background-color"], "fill", p) || p.surface; e.style("background-color", bg);
            if (o["border-color"]) e.style("border-color", mapColour(o["border-color"], "border", p) || p.border);
            e.style("color", readable(mapColour(o.color, "text", p) || p.text, o["text-background-color"] ? (mapColour(o["text-background-color"], "fill", p) || p.bg) : p.bg, 4.5));
            if (o["text-background-color"]) e.style("text-background-color", mapColour(o["text-background-color"], "fill", p) || p.bg);
          } else {
            var lc = mapColour(o["line-color"], "line", p) || p.line; e.style({ "line-color": lc, "target-arrow-color": lc, "source-arrow-color": lc, color: p.text });
          }
        });
      });
      try { els[i].style.setProperty("background-color", back ? "" : p.bg, back ? "" : "important"); } catch (x) {}
    }
  }

  function apply(key, rootId) {
    var root = rootId && rootId !== "__body" ? document.getElementById(rootId) : document.body;
    if (!root) return;
    state.busy = true;
    try {
      restore(root); cyPaint(root, null, true);
      state.key = P[key] ? key : "atera"; state.hue = {}; state.n = 0; state.root = rootId || "__body";
      window.__xPaletteKey = state.key;
      if (state.key === "atera") { window.__xPaletteBg = "#ffffff"; return; }
      var p = fill(P[state.key]);
      window.__xPaletteBg = p.bg;
      save(root); setI(root, "background-color", p.bg); if (p.font) setI(root, "font-family", p.font); setI(root, "color", p.text);
      if (root === document.body) { save(document.documentElement); setI(document.documentElement, "background-color", p.bg); }
      paint(Array.prototype.slice.call(root.querySelectorAll("*")), p);
      cyPaint(root, p, false);
      catPaint(root, state.key);
    } finally { setTimeout(function () { state.busy = false; }, 0); }
  }

  // boxes marked class="x-cat" (data-cat = index, e.g. the canvases): each its own colour from the palette's
  // categorical set (same lists as lib/core/palettes.dart), with black or white text, whichever reads better
  var CAT = {
    okabe: ["#0072B2", "#E69F00", "#009E73", "#D55E00", "#CC79A7", "#56B4E9", "#F0E442", "#999999"],
    tolbright: ["#4477AA", "#EE6677", "#228833", "#CCBB44", "#66CCEE", "#AA3377", "#BBBBBB"],
    tolmuted: ["#332288", "#88CCEE", "#44AA99", "#117733", "#999933", "#DDCC77", "#CC6677", "#882255", "#AA4499"],
    dark2: ["#1B9E77", "#D95F02", "#7570B3", "#E7298A", "#66A61E", "#E6AB02", "#A6761D", "#666666"],
    set2: ["#66C2A5", "#FC8D62", "#8DA0CB", "#E78AC3", "#A6D854", "#FFD92F", "#E5C494", "#B3B3B3"],
    carbon: ["#8A3FFC", "#33B1FF", "#007D79", "#FF7EB6", "#FA4D56", "#6FDC8C", "#4589FF", "#D12771", "#D2A106", "#08BDBA"],
    tableau: ["#4E79A7", "#F28E2B", "#E15759", "#76B7B2", "#59A14F", "#EDC948", "#B07AA1", "#FF9DA7", "#9C755F", "#BAB0AC"]
  };
  function catPaint(root, key) {
    var list = CAT[key]; if (!list) return;
    var boxes = root.querySelectorAll(".x-cat");
    for (var i = 0; i < boxes.length; i++) {
      var b = boxes[i], di = parseInt(b.getAttribute("data-cat"), 10), c = list[(isNaN(di) ? i : di) % list.length];
      var fg = contrast(c, "#ffffff") >= contrast(c, "#111111") ? "#ffffff" : "#111111";
      save(b); setI(b, "background", c); setI(b, "border-color", c); setI(b, "color", fg);
      var inner = b.querySelectorAll("*");
      for (var k = 0; k < inner.length; k++) {
        var e = inner[k]; if (e.closest(".x-cat") !== b || e.classList.contains("x-cat-keep")) continue;
        save(e); setI(e, "color", fg);
        if (/number|badge/.test(e.className || "")) { setI(e, "background", fg); setI(e, "color", c); }
        else if (parse(getComputedStyle(e).backgroundColor) && parse(getComputedStyle(e).backgroundColor)[3] > 0.1) setI(e, "background", "transparent");
      }
    }
  }

  // new content (a graph drawn later, a re-render): painted with the same palette, a moment later
  var pend = null;
  function watch() {
    if (state.obs || !window.MutationObserver) return;
    state.obs = new MutationObserver(function (ms) {
      if (state.busy || state.key === "atera") return;
      var add = false;
      for (var i = 0; i < ms.length && !add; i++) if (ms[i].addedNodes && ms[i].addedNodes.length) add = true;
      if (!add) return;
      clearTimeout(pend);
      pend = setTimeout(function () { apply(state.key, state.root); }, 350);
    });
    state.obs.observe(document.body, { childList: true, subtree: true });
  }

  window.__xPalette = function (key, rootId) { apply(key, rootId); watch(); return state.key; };
  window.__xPaletteInfo = function () { return ORDER.map(function (k) { var p = fill(P[k]); return { key: k, name: p.name, source: p.source, bg: p.bg, text: p.text, accents: p.accents.slice(0, 6) }; }); };

  // the palette chosen in the app is applied when the page has drawn
  function init() {
    var k = window.__xPaletteInit; if (!k || k === "atera") return;
    [400, 1500, 4000].forEach(function (ms) { setTimeout(function () { if (window.__xPaletteKey !== k || ms > 400) apply(k, "__body"); watch(); }, ms); });
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", init); else init();
})();
