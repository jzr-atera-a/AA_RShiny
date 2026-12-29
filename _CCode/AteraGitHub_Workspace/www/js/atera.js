// Atera GitHub Workspace - navigation, clipboard, links and the Ace code editor binding
(function () {
  // ---------- navigation: sidebar links select a section page
  window.ateraGo = function (id) {
    document.querySelectorAll('.at-link').forEach(function (a) { a.classList.toggle('active', a.dataset.sec === id); });
    var a = document.querySelector('.at-link[data-sec="' + id + '"]');
    if (a) { var d = a.closest('details'); if (d) d.open = true; }
    if (window.Shiny && Shiny.setInputValue) Shiny.setInputValue('nav_go', id, { priority: 'event' });
    try { localStorage.setItem('atera_last_section', id); } catch (e) {}
    return false;
  };
  $(document).on('shiny:connected', function () {
    var last = null; try { last = localStorage.getItem('atera_last_section'); } catch (e) {}
    if (last && document.querySelector('.at-link[data-sec="' + last + '"]')) ateraGo(last); else ateraGo('home');
  });

  Shiny.addCustomMessageHandler('copy', function (t) { navigator.clipboard.writeText(t); });
  Shiny.addCustomMessageHandler('open_url', function (m) { window.open(m.url, '_blank', 'noopener'); });
  Shiny.addCustomMessageHandler('go_section', function (id) { ateraGo(id); });

  // ---------- Ace editors
  window.AteraAce = { eds: {} };
  function aceInit(el) {
    if (!window.ace || el.dataset.ready) return;
    ace.config.set('basePath', 'ace');
    var ed = ace.edit(el);
    ed.setTheme('ace/theme/tomorrow');
    ed.session.setMode('ace/mode/' + (el.dataset.mode || 'text'));
    ed.setOptions({ fontSize: '13px', showPrintMargin: false, useSoftTabs: true, tabSize: 2, useWorker: false, wrap: false,
                    enableBasicAutocompletion: true, enableLiveAutocompletion: false });
    var id = el.id;
    ed.session.on('change', function () { if (!ed.__loading) Shiny.setInputValue(id + '_dirty', Date.now(), { priority: 'event' }); });
    ed.commands.addCommand({ name: 'atSave', bindKey: { win: 'Ctrl-S', mac: 'Command-S' },
      exec: function () { Shiny.setInputValue(id + '_save', { text: ed.getValue(), t: Date.now() }, { priority: 'event' }); } });
    ed.commands.addCommand({ name: 'atRun', bindKey: { win: 'Ctrl-Enter', mac: 'Command-Enter' },
      exec: function () { Shiny.setInputValue(id + '_run', { text: ed.getValue(), sel: ed.getSelectedText(), t: Date.now() }, { priority: 'event' }); } });
    el.dataset.ready = '1';
    AteraAce.eds[id] = ed;
  }
  function aceAll() { document.querySelectorAll('.atera-ace').forEach(aceInit); Object.values(AteraAce.eds).forEach(function (e) { e.resize(); }); }
  $(document).on('shiny:connected shown.bs.tab shiny:value', function () { setTimeout(aceAll, 30); });
  document.addEventListener('DOMContentLoaded', function () { setTimeout(aceAll, 50); });

  Shiny.addCustomMessageHandler('ace_set', function (m) {
    aceAll(); var ed = AteraAce.eds[m.id]; if (!ed) return;
    ed.__loading = true;
    ed.session.setMode('ace/mode/' + (m.mode || 'text'));
    ed.setValue(m.text || '', -1);
    ed.session.getUndoManager().reset();
    ed.setReadOnly(!!m.readonly);
    ed.__loading = false; ed.resize(); ed.focus();
  });
  Shiny.addCustomMessageHandler('ace_get', function (m) {
    var ed = AteraAce.eds[m.id]; if (!ed) return;
    Shiny.setInputValue(m.id + '_' + m.purpose, { text: ed.getValue(), sel: ed.getSelectedText(), t: Date.now() }, { priority: 'event' });
  });
  Shiny.addCustomMessageHandler('ace_insert', function (m) { var ed = AteraAce.eds[m.id]; if (ed) { ed.insert(m.text); ed.focus(); } });

  // file list clicks (delegated)
  $(document).on('click', '.at-file', function () {
    $('.at-file').removeClass('active'); $(this).addClass('active');
    Shiny.setInputValue($(this).data('input'), $(this).data('path'), { priority: 'event' });
  });
  // stream panel auto-scroll
  $(document).on('shiny:value', function (e) { if (/stream_txt$/.test(e.name)) setTimeout(function () { var s = document.getElementById(e.name); s = s && s.closest('.at-stream'); if (s) s.scrollTop = s.scrollHeight; }, 30); });
})();
