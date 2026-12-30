// www/js/mphil.js - equations of the research apps (withMathJax pieces, rendered as <span class="ktx">) typeset with KaTeX.
(function () {
  var D = [{ left: '$$', right: '$$', display: true }, { left: '\\[', right: '\\]', display: true }, { left: '$', right: '$', display: false }, { left: '\\(', right: '\\)', display: false }];
  function render() {
    if (!window.renderMathInElement) return;
    document.querySelectorAll('.paper-scope .ktx:not([data-k])').forEach(function (el) {
      el.setAttribute('data-k', '1');
      try { renderMathInElement(el, { delimiters: D, throwOnError: false }); } catch (e) {}
    });
  }
  document.addEventListener('DOMContentLoaded', function () { render(); setInterval(render, 700); });
})();
