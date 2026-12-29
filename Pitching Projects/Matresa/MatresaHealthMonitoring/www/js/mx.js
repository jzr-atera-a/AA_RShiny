// mx.js - small helpers for the v2 content pages
(function () {
  document.addEventListener('click', function (e) {
    var b = e.target.closest && e.target.closest('.mx-copy');
    if (!b) return;
    var t = document.getElementById(b.getAttribute('data-target'));
    if (!t) return;
    var txt = Array.prototype.map.call(t.querySelectorAll('li'), function (li) { return li.innerText.trim(); }).join('\n\n');
    var done = function () { var o = b.textContent; b.textContent = 'Copied'; setTimeout(function () { b.textContent = o; }, 1500); };
    if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(txt).then(done, done);
    else { var ta = document.createElement('textarea'); ta.value = txt; document.body.appendChild(ta); ta.select(); try { document.execCommand('copy'); } catch (x) {} ta.remove(); done(); }
  });
  // Diagrams inside hidden sidebar tabs are drawn when the tab is shown
  if (window.jQuery) jQuery(document).on('shown', '.tab-pane', function () { if (window.AFflow) window.AFflow.scan(); });
})();
