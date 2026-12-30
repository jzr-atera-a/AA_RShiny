// www/js/hub_visual.js (21 Dec 2026) - every visual drawn in the hub gets its formulas typeset by MathJax,
// whichever tab drew it (captions under every diagram carry the |||FORMULAS||| of the Content options).
(function () {
  var pending = [], timer = null;
  function typeset() {
    timer = null;
    if (!window.MathJax || !MathJax.Hub) { timer = setTimeout(typeset, 800); return; }
    var nodes = pending.splice(0); nodes.forEach(function (n) { if (document.body.contains(n)) MathJax.Hub.Queue(["Typeset", MathJax.Hub, n]); });
  }
  function want(n) { pending.push(n); if (!timer) timer = setTimeout(typeset, 120); }
  var obs = new MutationObserver(function (muts) {
    muts.forEach(function (m) {
      for (var i = 0; i < m.addedNodes.length; i++) {
        var n = m.addedNodes[i]; if (n.nodeType !== 1) continue;
        if (n.matches && n.matches(".hub-visual, .hub-caption, .hub-formulas")) want(n);
        else if (n.querySelector) n.querySelectorAll(".hub-visual, .hub-formulas").forEach(want);
      }
    });
  });
  document.addEventListener("DOMContentLoaded", function () { obs.observe(document.body, { childList: true, subtree: true }); });
})();

/* Diagram Recommender: fill a Generate form in another tab (selects, text boxes) and optionally press Generate.
   Each step waits its delay, so a group select can refill the type select before the type is chosen. */
(function () {
  function setVal(id, v) {
    var el = document.getElementById(id); if (!el) return false;
    if (el.selectize) { el.selectize.setValue(v, false); return true; }
    if (window.jQuery) { jQuery(el).val(v).trigger("change").trigger("input"); } else { el.value = v; el.dispatchEvent(new Event("change", { bubbles: true })); }
    return true;
  }
  function step(m, tries) {
    var ok = m.click ? (function () { var b = document.getElementById(m.id); if (b) { b.click(); return true; } return false; })() : setVal(m.id, m.value);
    if (!ok && tries < 10) setTimeout(function () { step(m, tries + 1); }, 300);   // the tab may still be rendering
  }
  function register() {
    if (!window.Shiny || !Shiny.addCustomMessageHandler) return setTimeout(register, 200);
    Shiny.addCustomMessageHandler("hub-prefill", function (msgs) {
      (msgs || []).forEach(function (m) { setTimeout(function () { step(m, 0); }, m.delay || 0); });
    });
  }
  register();
})();

/* 1.4.38: "Find verified sources and explanation" under every visual. Sends the visual's own text; the answer replaces the footer. */
(function () {
  function textOf(root) {
    var c = root.cloneNode(true);
    c.querySelectorAll("script,style,.hub-foot,.ha-bar,.hub-enrich,.MathJax_Preview,.MJX_Assistive_MathML,[data-bos-skip]").forEach(function (n) { n.remove(); });
    c.querySelectorAll("text,td,th,p,li,div,h1,h2,h3,h4,tspan").forEach(function (n) { n.appendChild(document.createTextNode(" ")); });
    return (c.textContent || "").replace(/\s+/g, " ").trim().slice(0, 9000);
  }
  window.hubVisualText = textOf;
  window.hubEnrich = function (btn) {
    var foot = btn.closest(".hub-foot"), root = foot.closest(".hub-visual,.canvas-sheet") || foot.parentElement.closest(".shiny-html-output") || foot.parentElement;
    var id = "hf" + Date.now(); foot.setAttribute("data-foot-nonce", id); btn.disabled = true;
    var m = foot.querySelector(".hub-enrich-msg"); if (m) m.textContent = "Searching the web and checking every link. This can take a minute or two...";
    Shiny.setInputValue("hub_enrich", { nonce: id, text: textOf(root), title: foot.getAttribute("data-foot-title"), type: foot.getAttribute("data-foot-type"),
      key: foot.getAttribute("data-foot-key"), suite: foot.getAttribute("data-foot-suite") }, { priority: "event" });
  };
  // 1.4.85 (owner, 30 Dec 2026): "LaTeX formulas" ticked = every visual of that tab carries formulas, also a built-in
  // design or a reply that came without them. Such a visual gets them by itself (the same call as the button: formulas,
  // checked sources and the explanation), once per visual, and a Save waits for it so the saved files carry them.
  var asked = {};
  function latexOn(foot) {
    var pane = foot.closest(".tab-pane") || document;
    var cb = pane.querySelector('input[id^="hubopt_latex__"]');
    return !!(cb && cb.checked);
  }
  function autoEnrich() {
    if (!window.Shiny || !Shiny.setInputValue) return;
    document.querySelectorAll(".hub-foot").forEach(function (foot) {
      if (foot.offsetParent === null || foot.querySelector(".hub-formulas") || !latexOn(foot)) return;
      var btn = foot.querySelector(".hub-enrich button"); if (!btn || btn.disabled) return;
      var k = (foot.getAttribute("data-foot-type") || "") + "|" + (foot.getAttribute("data-foot-title") || "");
      if (asked[k]) return;
      asked[k] = 1;
      // 1.4.86: the formulas only, one quick call without web search (the full search took minutes and held up Save)
      var root = foot.closest(".hub-visual,.canvas-sheet") || foot.parentElement.closest(".shiny-html-output") || foot.parentElement;
      var id = "hf" + Date.now(); foot.setAttribute("data-foot-nonce", id); btn.disabled = true;
      var m = foot.querySelector(".hub-enrich-msg"); if (m) m.textContent = "LaTeX formulas are ticked: adding them (a few seconds)...";
      Shiny.setInputValue("hub_formulas", { nonce: id, text: textOf(root), title: foot.getAttribute("data-foot-title"), type: foot.getAttribute("data-foot-type"),
        key: foot.getAttribute("data-foot-key"), suite: foot.getAttribute("data-foot-suite") }, { priority: "event" });
    });
  }
  setInterval(autoEnrich, 2000);
  // A Save waits (up to 90 s) while a visual's formulas are being added
  window.hubEnrichWait = function (root, say) {
    var busy = function () { autoEnrich(); return Array.prototype.some.call((root || document).querySelectorAll(".hub-foot[data-foot-nonce] .hub-enrich button"), function (b) { return b.disabled; }); };
    return new Promise(function (resolve) {
      var t0 = Date.now(), was = false;
      (function tick() {
        if (!busy() || Date.now() - t0 > 90000) return was ? setTimeout(resolve, 2000) : resolve();   // MathJax typesets the new formulas
        was = true;
        if (say) say("Adding the LaTeX formulas first (ticked), then saving...");
        setTimeout(tick, 1000);
      })();
    });
  };
  function reg() {
    if (!window.Shiny || !Shiny.addCustomMessageHandler) return setTimeout(reg, 200);
    Shiny.addCustomMessageHandler("hub-enrich-done", function (r) {
      var foot = document.querySelector('.hub-foot[data-foot-nonce="' + r.nonce + '"]'); if (!foot) return;
      if (r.html) { var d = document.createElement("div"); d.innerHTML = r.html; var n = d.firstElementChild; foot.parentNode.replaceChild(n, foot); foot = n; }
      foot.querySelectorAll(".hub-enrich button").forEach(function (b) { b.disabled = false; });
      var m = foot.querySelector(".hub-enrich-msg"); if (m) { m.textContent = r.msg || ""; m.style.color = r.cls === "ok" ? "#1E7E34" : "#B23B00"; m.style.fontWeight = "700"; }
    });
  }
  reg();
})();
