// www/js/suite_extras.js -- Atera AV Suite 6.1 browser side
// * Save bar (Atera Operations Hub's bos_save.js idea): the WHOLE visible page as PNG (html2canvas) or PDF
//   (print), every plotly chart as PNG/SVG, and the data behind charts and tables as CSV. Each file either downloads
//   or is sent to the server, which writes it to Saved/<Group>/<Section>/ (input "suite_save").
// * Header buttons: read aloud, text size, dark mode, full screen (kept per browser in localStorage).
// * What's new once per version; nav_goto links.
(function () {
  'use strict';

  function store(k, v) { try { if (v === undefined) return localStorage.getItem(k); localStorage.setItem(k, v); } catch (e) { return null; } }

  // ---------- where am I --------------------------------------------------------------------------------------
  function activePage() {
    // shinydashboard: the visible tabItem; inside it, the visible inner tab if the section has tabs
    // The shinydashboard page (tabItem) that is showing. Inner tabsets of hidden sections also have
    // ".tab-pane.active" panes, so anchor on section.content's own tab-content.
    var item = document.querySelector('section.content > .tab-content > .tab-pane.active') || document.querySelector('section.content');
    var inner = item ? item.querySelector('.suite-section-tabs .tab-content > .tab-pane.active') : null;
    return { item: item, inner: inner || item };
  }
  function pageName() {
    var item = activePage().item;
    var s = item ? item.querySelector('.suite-strip') : null;
    var tab = item ? item.querySelector('.suite-section-tabs .nav-tabs > li.active > a') : null;
    var g = s ? s.getAttribute('data-group') : 'Suite', sec = s ? s.getAttribute('data-section') : 'Page';
    return { group: g, section: sec, tab: tab ? tab.textContent.trim() : sec };
  }
  function stamp() { return new Date().toISOString().slice(0, 19).replace(/[:T]/g, '-'); }
  function safe(s) { return (s || 'export').replace(/[^A-Za-z0-9 ._-]+/g, ' ').replace(/\s+/g, ' ').trim() || 'export'; }

  // ---------- deliver -----------------------------------------------------------------------------------------
  function deliver(name, ext, dataUrlOrText, isText) {
    var where = (document.querySelector('.suite-save-where') || {}).value || 'download';
    var p = pageName();
    var file = safe(name) + '_' + stamp() + '.' + ext;
    if (where === 'folder' && window.Shiny) {
      var b64 = isText ? btoa(unescape(encodeURIComponent(dataUrlOrText))) : dataUrlOrText.split(',')[1];
      Shiny.setInputValue('suite_save', { file: file, group: p.group, section: p.section, data: b64, nonce: Math.random() }, { priority: 'event' });
      return;
    }
    var a = document.createElement('a');
    a.download = file;
    a.href = isText ? URL.createObjectURL(new Blob([dataUrlOrText], { type: 'text/csv;charset=utf-8' })) : dataUrlOrText;
    document.body.appendChild(a); a.click(); a.remove();
  }

  function csvCell(v) {
    if (v === null || v === undefined) return '';
    var s = String(v);
    return /[",\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
  }

  function charts(root) { return Array.prototype.slice.call(root.querySelectorAll('.js-plotly-plot')).filter(function (g) { return g.offsetParent !== null; }); }
  function tables(root) {
    return Array.prototype.slice.call(root.querySelectorAll('table')).filter(function (t) {
      return t.offsetParent !== null && t.querySelector('tbody tr') && !t.closest('.dataTables_scrollHead');
    });
  }

  var actions = {
    page_png: function () {
      var pg = activePage(), p = pageName();
      if (!window.html2canvas) return note('Page capture library not loaded');
      note('Capturing the page...');
      html2canvas(pg.item, { useCORS: true, backgroundColor: getComputedStyle(document.body).backgroundColor, scale: 2,
        windowHeight: pg.item.scrollHeight }).then(function (c) { deliver(p.section + ' ' + p.tab, 'png', c.toDataURL('image/png')); note(''); })
        .catch(function (e) { note('Capture failed: ' + e); });
    },
    page_pdf: function () { window.print(); },
    charts_png: function () { exportCharts('png'); },
    charts_svg: function () { exportCharts('svg'); },
    data_csv: function () {
      var pg = activePage(), p = pageName(), n = 0;
      charts(pg.inner).forEach(function (gd, i) {
        var rows = ['chart,trace,x,y'];
        (gd.data || []).forEach(function (tr, k) {
          var xs = tr.x || [], ys = tr.y || [];
          for (var j = 0; j < Math.max(xs.length, ys.length); j++) rows.push([i + 1, csvCell(tr.name || ('trace ' + (k + 1))), csvCell(xs[j]), csvCell(ys[j])].join(','));
        });
        deliver(p.tab + ' chart ' + (i + 1) + ' data', 'csv', rows.join('\n'), true); n++;
      });
      tables(pg.inner).forEach(function (t, i) {
        var rows = Array.prototype.slice.call(t.querySelectorAll('tr')).map(function (tr) {
          return Array.prototype.slice.call(tr.querySelectorAll('th,td')).map(function (c) { return csvCell(c.innerText.trim()); }).join(',');
        });
        deliver(p.tab + ' table ' + (i + 1), 'csv', rows.join('\n'), true); n++;
      });
      note(n ? n + ' file(s)' : 'No charts or tables on this tab');
    }
  };

  function exportCharts(fmt) {
    var pg = activePage(), p = pageName(), list = charts(pg.inner);
    if (!list.length) return note('No charts on this tab');
    list.forEach(function (gd, i) {
      Plotly.toImage(gd, { format: fmt, width: gd.offsetWidth * 2 || 1600, height: gd.offsetHeight * 2 || 900 }).then(function (url) {
        if (fmt === 'svg') {
          var txt = decodeURIComponent(url.split(',')[1] || '');
          deliver(p.tab + ' chart ' + (i + 1), 'svg', url.indexOf('base64') > 0 ? atob(url.split(',')[1]) : txt, true);
        } else deliver(p.tab + ' chart ' + (i + 1), fmt, url);
      });
    });
    note(list.length + ' chart(s)');
  }

  var noteTimer = null;
  function note(msg) {
    document.querySelectorAll('.suite-save-note').forEach(function (n) { n.textContent = msg; });
    clearTimeout(noteTimer); if (msg) noteTimer = setTimeout(function () { note(''); }, 4000);
  }

  document.addEventListener('click', function (e) {
    var b = e.target.closest('[data-suite-save]');
    if (b) { e.preventDefault(); var f = actions[b.getAttribute('data-suite-save')]; if (f) f(); return; }
    var h = e.target.closest('[data-suite-ux]');
    if (h) { e.preventDefault(); ux[h.getAttribute('data-suite-ux')](); }
  });
  document.addEventListener('change', function (e) {
    if (e.target.classList && e.target.classList.contains('suite-save-where')) {
      store('atera_save_where', e.target.value);
      document.querySelectorAll('.suite-save-where').forEach(function (s) { s.value = e.target.value; });
    }
  });

  // ---------- header buttons ----------------------------------------------------------------------------------
  var ux = {
    speak: function () {
      if (!window.speechSynthesis) return;
      if (speechSynthesis.speaking) { speechSynthesis.cancel(); return; }
      var pg = activePage();
      speechSynthesis.speak(new SpeechSynthesisUtterance((pg.inner || document.body).innerText.slice(0, 6000)));
    },
    text: function () {
      var s = parseFloat(store('atera_text') || '1'); s = s >= 1.3 ? 1 : +(s + 0.15).toFixed(2);
      store('atera_text', s); applyText();
    },
    dark: function () { store('atera_dark', document.body.classList.toggle('suite-dark') ? '1' : '0'); },
    full: function () {
      if (document.fullscreenElement) document.exitFullscreen(); else document.documentElement.requestFullscreen().catch(function () {});
    }
  };
  function applyText() { document.documentElement.style.fontSize = (parseFloat(store('atera_text') || '1') * 100) + '%'; }

  function init() {
    applyText();
    if (store('atera_dark') === '1') document.body.classList.add('suite-dark');
    var w = store('atera_save_where');
    if (w) document.querySelectorAll('.suite-save-where').forEach(function (s) { s.value = w; });
  }
  document.addEventListener('DOMContentLoaded', init);

  // ---------- Shiny hooks -------------------------------------------------------------------------------------
  $(document).on('shiny:connected', function () {
    var ver = document.body.getAttribute('data-suite-version') || (document.querySelector('[data-suite-version]') || {}).getAttribute && document.querySelector('[data-suite-version]').getAttribute('data-suite-version');
    if (ver && store('atera_whats_new_seen') !== ver) Shiny.setInputValue('whats_new_show', ver, { priority: 'event' });
  });
  if (window.Shiny) {
    Shiny.addCustomMessageHandler('whats_new_seen', function (v) { store('atera_whats_new_seen', v); });
    Shiny.addCustomMessageHandler('suite_note', function (m) { note(m); });
    Shiny.addCustomMessageHandler('suite_hide', function (id) { var e = document.getElementById(id); if (e) e.style.display = 'none'; });
    // Open the inner tab of a section page (nav_goto on the server sends the tabset id and value).
    Shiny.addCustomMessageHandler('suite_inner_tab', function (m) {
      setTimeout(function () {
        var a = document.querySelector('#' + m.tabset + ' a[data-value="' + m.value + '"]');
        if (a) $(a).tab('show');
      }, 80);
    });
  }
  // Recent tabs: tell the server which module tab is showing.
  $(document).on('shown.bs.tab', '.suite-section-tabs a[data-toggle="tab"]', function (e) {
    if (window.Shiny) Shiny.setInputValue('suite_inner_shown', e.target.getAttribute('data-value'), { priority: 'event' });
  });
})();
