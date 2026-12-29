// www/js/app.js - full-screen mode, search overlay, and opening the right term group when navigating.
function jbsFull() {
  document.body.classList.toggle('jbs-full');
  if (!document.querySelector('.jbs-exit-full')) {
    var b = document.createElement('div'); b.className = 'jbs-exit-full'; b.textContent = 'Exit full screen';
    b.onclick = function () { document.body.classList.remove('jbs-full'); };
    document.body.appendChild(b);
  }
  setTimeout(function () { window.dispatchEvent(new Event('resize')); }, 150);
}
function jbsSearchOpen() {
  var o = document.getElementById('jbs-search'); if (!o) return;
  o.classList.add('open'); var q = document.getElementById('search_q'); if (q) { q.focus(); q.select(); }
}
function jbsSearchClose() { var o = document.getElementById('jbs-search'); if (o) o.classList.remove('open'); }
document.addEventListener('keydown', function (e) {
  if (e.key === 'Escape') { jbsSearchClose(); document.body.classList.remove('jbs-full'); }
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); jbsSearchOpen(); }
});
document.addEventListener('click', function (e) {
  var o = document.getElementById('jbs-search');
  if (o && e.target === o) jbsSearchClose();
});
// keep the sidebar group of the active course open, and redraw charts when a tab becomes visible
$(document).on('shiny:inputchanged', function (ev) {
  if (ev.name !== 'sidebar_menu') return;
  setTimeout(function () {
    var a = document.querySelector('.sidebar-menu a[data-value="' + ev.value + '"]');
    if (!a) return;
    var tv = a.closest('.treeview');
    document.querySelectorAll('.sidebar-menu > li.treeview.menu-open').forEach(function (o) {
      if (o !== tv) { o.classList.remove('menu-open'); var u = o.querySelector('.treeview-menu'); if (u) u.style.display = 'none'; }
    });
    if (tv && !tv.classList.contains('menu-open')) {
      tv.classList.add('menu-open'); var ul = tv.querySelector('.treeview-menu'); if (ul) ul.style.display = 'block';
    }
  }, 60);
});
$(document).on('shown.bs.tab', function () { setTimeout(function () { window.dispatchEvent(new Event('resize')); }, 80); });

// External links: inside RStudio's window (or its Viewer) a target=_blank link opens an empty RStudio window, so the
// app asks R to open the address in the default web browser. In a normal browser the link opens a new tab as usual.
(function () {
  var inRStudio = /RStudio|QtWebEngine|Electron/i.test(navigator.userAgent) || (window.parent !== window);
  document.addEventListener('click', function (e) {
    var a = e.target.closest && e.target.closest('a[href^="http"]'); if (!a) return;
    if (!inRStudio || !(window.Shiny && Shiny.setInputValue)) return;
    e.preventDefault();
    Shiny.setInputValue('jbs_open_url', { url: a.href, nonce: Math.random() }, { priority: 'event' });
  }, true);
})();
