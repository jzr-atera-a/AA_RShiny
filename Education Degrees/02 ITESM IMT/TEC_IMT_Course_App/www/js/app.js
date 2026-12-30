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

// Herramientas > Depuracion: fill a log textarea; keep it at the bottom when the reader is already at the bottom
Shiny.addCustomMessageHandler("tecSetArea", function(m) {
  var el = document.getElementById(m.id); if (!el) return;
  if (el === document.activeElement && el.selectionEnd - el.selectionStart > 0) return;   // the user is selecting text
  var atBottom = el.scrollHeight - el.scrollTop - el.clientHeight < 40 || el.value.length === 0;
  el.value = m.value; if (atBottom) el.scrollTop = el.scrollHeight;
});

// ---- Tu material: filters, search and random question (document reader and question bank) ------------------------
(function () {
  function apply(box) {
    var q = (box.querySelector(".mat-q") || {}).value || ""; q = q.toLowerCase().trim();
    var f = {}; box.querySelectorAll(".mat-f").forEach(function (s) { if (s.value) f[s.getAttribute("data-k")] = s.value; });
    var n = 0, cards = box.querySelectorAll(".mat-list > .doc-card");
    cards.forEach(function (c) {
      var ok = (!f.cat || c.getAttribute("data-cat") === f.cat) && (!f.par || c.getAttribute("data-par") === f.par) && (!q || c.textContent.toLowerCase().indexOf(q) >= 0);
      c.style.display = ok ? "" : "none"; if (ok) n++;
    });
    var ct = box.querySelector(".mat-count"); if (ct) ct.textContent = n + " de " + cards.length;
  }
  document.addEventListener("input", function (e) { var b = e.target.closest && e.target.closest(".mat-box"); if (b && e.target.matches(".mat-q")) apply(b); });
  document.addEventListener("change", function (e) { var b = e.target.closest && e.target.closest(".mat-box"); if (b && e.target.matches(".mat-f")) apply(b); });
  document.addEventListener("click", function (e) {
    var bt = e.target.closest && e.target.closest(".mat-rand"); if (!bt) return;
    var box = bt.closest(".mat-box"), vis = [].filter.call(box.querySelectorAll(".q-item"), function (c) { return c.style.display !== "none"; });
    if (!vis.length) return; var c = vis[Math.floor(Math.random() * vis.length)], pk = box.querySelector(".mat-pick");
    pk.innerHTML = ""; var d = document.createElement("div"); d.className = "q-picked"; d.innerHTML = "<div class='qp-h'>Pregunta para practicar</div>" + c.innerHTML; pk.appendChild(d);
  });
  // Hub-style charts draw themselves when they scroll into view
  var io = ("IntersectionObserver" in window) ? new IntersectionObserver(function (es) { es.forEach(function (en) { if (en.isIntersecting) { en.target.classList.add("go"); io.unobserve(en.target); } }); }, { threshold: 0.2 }) : null;
  setInterval(function () {
    document.querySelectorAll(".tec-hc:not(.obs)").forEach(function (el) { el.classList.add("obs"); if (io) io.observe(el); else el.classList.add("go"); });
    document.querySelectorAll(".mat-box:not(.ini)").forEach(function (b) { b.classList.add("ini"); apply(b); });
  }, 600);
})();

// External links: inside RStudio's window (or its Viewer) a target=_blank link opens an empty RStudio window, so the
// app asks R to open the address in the default web browser. In a normal browser the link opens a new tab as usual.
(function () {
  var inRStudio = /RStudio|QtWebEngine|Electron/i.test(navigator.userAgent) || (window.parent !== window);
  document.addEventListener('click', function (e) {
    var a = e.target.closest && e.target.closest('a[href^="http"]'); if (!a) return;
    if (!inRStudio || !(window.Shiny && Shiny.setInputValue)) return;
    e.preventDefault();
    Shiny.setInputValue('tec_open_url', { url: a.href, nonce: Math.random() }, { priority: 'event' });
  }, true);
})();
