// www/js/cpm.js - ecuaciones de la app de la tesis (cajas .tesis-tex con $$ ... $$) compuestas con KaTeX.
(function () {
  function renderTesis() {
    if (!window.renderMathInElement) return;
    document.querySelectorAll('.tesis-tex:not([data-tex])').forEach(function (el) {
      el.setAttribute('data-tex', '1');
      try { renderMathInElement(el, { delimiters: [{ left: '$$', right: '$$', display: true }, { left: '\\[', right: '\\]', display: true }, { left: '\\(', right: '\\)', display: false }], throwOnError: false }); } catch (e) {}
    });
  }
  document.addEventListener('DOMContentLoaded', function () { renderTesis(); setInterval(renderTesis, 700); });
})();
