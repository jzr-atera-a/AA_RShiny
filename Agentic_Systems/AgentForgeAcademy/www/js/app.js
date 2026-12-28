/* app.js — AgentForge Academy browser glue: code editors, copy buttons, keyboard shortcuts, chart resizing. */
(function () {
  'use strict';
  var editors = {};
  function initAce(host) {
    if (host.getAttribute('data-ready') || !window.ace) return;
    host.setAttribute('data-ready', '1');
    var inputId = host.getAttribute('data-input'), lang = host.getAttribute('data-lang'), code = host.getAttribute('data-code') || '';
    var ed = ace.edit(host);
    ed.setTheme('ace/theme/one_dark');
    if (lang === 'python') ed.session.setMode('ace/mode/python');
    ed.session.setTabSize(4); ed.session.setUseSoftTabs(true);
    ed.setOptions({ fontSize: '14px', showPrintMargin: false, minLines: 18, maxLines: 34, wrap: true });
    ed.setValue(code, -1);
    var send = function () { if (window.Shiny && Shiny.setInputValue) Shiny.setInputValue(inputId, ed.getValue()); };
    ed.on('change', send); setTimeout(send, 50);
    var run = host.getAttribute('data-run');
    ed.commands.addCommand({ name: 'run', bindKey: { win: 'Ctrl-Enter', mac: 'Command-Enter' }, exec: function () { send(); var b = document.getElementById(run); if (b) setTimeout(function () { b.click(); }, 30); } });
    editors[inputId] = ed;
  }
  function scan() { document.querySelectorAll('.ace-host:not([data-ready])').forEach(initAce); }
  document.addEventListener('DOMContentLoaded', function () {
    scan();
    new MutationObserver(function () { scan(); }).observe(document.body, { childList: true, subtree: true });
  });
  $(document).on('shiny:connected', function () {
    Shiny.addCustomMessageHandler('af_ace_set', function (m) { var ed = editors[m.id]; if (ed) ed.setValue(m.code, -1); });
    Shiny.addCustomMessageHandler('af_flow_show', function (m) { var h = document.getElementById(m.id); if (h && h.__flow) { try { h.__flow.show(m.i); } catch (e) {} } });
    Shiny.addCustomMessageHandler('af_scroll_top', function (m) { window.scrollTo(0, 0); });
  });
  // copy buttons (reference lists, prompts, JSON)
  document.addEventListener('click', function (e) {
    var b = e.target.closest && e.target.closest('.af-copy'); if (!b) return;
    var t = document.getElementById(b.getAttribute('data-target')); if (!t) return;
    var txt = t.innerText;
    var done = function () { var o = b.textContent; b.textContent = 'Copied'; setTimeout(function () { b.textContent = o; }, 1400); };
    if (navigator.clipboard) navigator.clipboard.writeText(txt).then(done, function () { fallback(txt); done(); }); else { fallback(txt); done(); }
  });
  function fallback(txt) { var a = document.createElement('textarea'); a.value = txt; document.body.appendChild(a); a.select(); try { document.execCommand('copy'); } catch (e) {} a.remove(); }
  // charts inside tabs need a resize nudge when their tab becomes visible; editors too
  $(document).on('shown.bs.tab', function () { setTimeout(function () { $(window).trigger('resize'); Object.keys(editors).forEach(function (k) { editors[k].resize(); }); }, 60); });
  $(document).on('click', '.sidebar-menu a[data-value]', function () { setTimeout(function () { window.scrollTo(0, 0); $(window).trigger('resize'); }, 30); });
})();
