/* www/js/hubd_loader.js (25 Dec 2026, 1.16.0) - loads the optional extras of the Atera Hub diagrams only when asked:
   the animation engine (js/hub_anim.js) when a diagram was generated with "Include animation", MathJax (the same
   version the Hub uses) when it was generated with "Include LaTeX expressions". Nothing is loaded at start. */
(function () {
  var loaded = {};
  function load(src, cb) {
    if (loaded[src] === true) return cb && cb();
    if (loaded[src]) { loaded[src].push(cb); return; }
    loaded[src] = [cb]; var s = document.createElement("script"); s.src = src; s.async = true;
    s.onload = function () { var q = loaded[src]; loaded[src] = true; q.forEach(function (f) { if (f) f(); }); };
    s.onerror = function () { var q = loaded[src]; loaded[src] = false; console.warn("hubd: could not load " + src); };
    document.head.appendChild(s);
  }
  function mathjax(cb) {
    if (window.MathJax && MathJax.Hub) return cb();
    window.MathJax = { tex2jax: { inlineMath: [["\\(", "\\)"]], displayMath: [["\\[", "\\]"]], processEscapes: true }, showMathMenu: false, messageStyle: "none",
                       "HTML-CSS": { linebreaks: { automatic: true } }, skipStartupTypeset: true };
    load(window.HUBD_MATHJAX_URL || "https://cdnjs.cloudflare.com/ajax/libs/mathjax/2.7.7/MathJax.js?config=TeX-AMS-MML_HTMLorMML", function () { var t = 0;
      (function wait() { if (window.MathJax && MathJax.Hub && MathJax.Hub.Queue) cb(); else if (t++ < 50) setTimeout(wait, 200); })(); });
  }
  function run(m, tries) {
    tries = tries || 0; var box = document.getElementById(m.id), el = box && (m.nonce ? box.querySelector('[data-hubd-nonce="' + m.nonce + '"]') : box);
    if (!el || !el.querySelector(".hub-caption,svg,table")) { if (tries < 40) setTimeout(function () { run(m, tries + 1); }, 250); return; }
    if (m.anim) load("js/hub_anim.js", function () { if (window.HubAnim) setTimeout(function () { HubAnim.scan(el); }, 150); });
    if (m.tex) mathjax(function () { MathJax.Hub.Queue(["Typeset", MathJax.Hub, el]); });
  }
  function reg() {
    if (!window.Shiny || !Shiny.addCustomMessageHandler) return setTimeout(reg, 200);
    Shiny.addCustomMessageHandler("hubd-extras", function (m) { run(m, 0); });
  }
  reg();
})();
