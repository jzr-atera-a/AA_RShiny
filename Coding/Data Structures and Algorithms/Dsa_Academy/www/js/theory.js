// theory.js — typesets the Maths & Theory sub-tab with the bundled KaTeX (works offline).
// [data-tex] elements are display equations; .th-prose text may hold inline \( … \) and display \[ … \] maths.
(function () {
  function typeset(root) {
    if (!window.katex) return;
    (root.querySelectorAll ? root : document).querySelectorAll("[data-tex]:not([data-done])").forEach(function (el) {
      try { katex.render(el.getAttribute("data-tex"), el, { displayMode: true, throwOnError: false, strict: "ignore" }); } catch (e) {}
      el.setAttribute("data-done", "1");
      fit(el);
    });
    if (window.renderMathInElement) (root.querySelectorAll ? root : document).querySelectorAll(".th-prose:not([data-done])").forEach(function (el) {
      renderMathInElement(el, { delimiters: [{ left: "\\[", right: "\\]", display: true }, { left: "\\(", right: "\\)", display: false }], throwOnError: false, strict: "ignore" });
      el.setAttribute("data-done", "1");
    });
  }
  // shrink a wide display equation until it fits its card (down to 70%), instead of cutting it off
  function fit(el) {
    requestAnimationFrame(function () {
      if (!el.clientWidth) return;
      var f = 100; while (el.scrollWidth > el.clientWidth + 1 && f > 70) { f -= 5; el.style.fontSize = f + "%"; }
    });
  }
  document.addEventListener("shown.bs.tab", function () { document.querySelectorAll(".th-tex[data-done]").forEach(fit); });
  function start() {
    typeset(document);
    new MutationObserver(function (ms) { ms.forEach(function (m) { m.addedNodes.forEach(function (n) { if (n.nodeType === 1) typeset(n.parentNode || n); }); }); })
      .observe(document.body, { childList: true, subtree: true });
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", start); else start();
})();
