// www/js/app.js - full screen, search overlay, opening study pills inside lazily built course tabs.
function tecFull() {
  document.body.classList.toggle('tec-full');
  if (!document.querySelector('.tec-exit-full')) {
    var b = document.createElement('div'); b.className = 'tec-exit-full'; b.textContent = 'Salir de pantalla completa';
    b.onclick = function () { document.body.classList.remove('tec-full'); };
    document.body.appendChild(b);
  }
  setTimeout(function () { window.dispatchEvent(new Event('resize')); }, 150);
}
function tecSearchOpen() {
  var o = document.getElementById('tec-search'); if (!o) return;
  o.classList.add('open'); var q = document.getElementById('search_q'); if (q) { q.focus(); q.select(); }
}
function tecSearchClose() { var o = document.getElementById('tec-search'); if (o) o.classList.remove('open'); }
document.addEventListener('keydown', function (e) {
  if (e.key === 'Escape') { tecSearchClose(); document.body.classList.remove('tec-full'); }
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); tecSearchOpen(); }
});
document.addEventListener('click', function (e) { var o = document.getElementById('tec-search'); if (o && e.target === o) tecSearchClose(); });

// show a pill of a tabset that may not exist yet (course tabs are built when first opened): wait for it, then click it
function tecPill(tabset, value, tries) {
  tries = tries || 0;
  var a = document.querySelector('#' + tabset + ' a[data-value="' + value + '"]');
  if (a) { $(a).tab('show'); setTimeout(function () { a.scrollIntoView({ behavior: 'smooth', block: 'start' }); }, 120); return; }
  if (tries < 60) setTimeout(function () { tecPill(tabset, value, tries + 1); }, 150);
}
$(document).on('shiny:connected', function () {
  Shiny.addCustomMessageHandler('tecPill', function (m) { tecPill(m.tabset, m.value); });
});
// keep the Semestres group open, and redraw charts when a tab becomes visible
$(document).on('shown.bs.tab', function () { setTimeout(function () { window.dispatchEvent(new Event('resize')); }, 80); });
