// Mi Tesis - small JS bridge between buttons rendered by the server and Shiny

// Any button with class js-evt sends {id, action} to the input named in data-input
$(document).on('click', '.js-evt', function (e) {
  e.preventDefault();
  var b = $(this);
  Shiny.setInputValue(b.data('input'), { id: String(b.data('id')), action: b.data('action'), n: Date.now() }, { priority: 'event' });
});

$(document).on('shiny:connected', function () {
  // Administrador → "Tamaño de toda la pantalla"
  Shiny.addCustomMessageHandler('set-zoom', function (m) {
    document.documentElement.style.setProperty('--app-zoom', m.zoom);
  });
  Shiny.addCustomMessageHandler('scroll-top', function (m) {
    window.scrollTo({ top: 0, behavior: 'smooth' });
  });
});

// Warn before closing the window while a text is still being typed (autosave runs ~2 s after typing stops)
var lastKey = 0;
$(document).on('input', 'textarea, input[type=text]', function () { lastKey = Date.now(); });
window.addEventListener('beforeunload', function (e) {
  if (Date.now() - lastKey < 2500) { e.preventDefault(); e.returnValue = ''; }
});

// Translate the shinyFiles folder dialog (it ships with English labels) to Spanish
(function () {
  var es = {
    'Create new folder': 'Crear carpeta nueva', 'Create': 'Crear', 'Sort content': 'Ordenar',
    'Directories': 'Carpetas', 'Content': 'Contenido', 'No folder selected': 'Ninguna carpeta seleccionada',
    'Cancel': 'Cancelar', 'Select': 'Seleccionar', 'Name': 'Nombre', 'Type': 'Tipo', 'Size': 'Tamaño',
    'Created': 'Creado', 'Modified': 'Modificado', 'Ascending': 'Ascendente', 'Descending': 'Descendente',
    'Go back': 'Atrás', 'Go forward': 'Adelante', 'Go up a level': 'Subir un nivel', 'Show hidden files': 'Mostrar archivos ocultos',
    'Show details': 'Ver detalles', 'Show icons': 'Ver íconos', 'Change directory': 'Cambiar carpeta',
    'Volume': 'Unidad', 'Selected folder:': 'Carpeta elegida:', 'Folder name': 'Nombre de la carpeta'
  };
  function tr(root) {
    var w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, null);
    var n;
    while ((n = w.nextNode())) {
      var t = n.nodeValue.trim();
      if (es[t]) n.nodeValue = n.nodeValue.replace(t, es[t]);
    }
    $(root).find('[title], [placeholder]').each(function () {
      if (es[this.title]) this.title = es[this.title];
      if (es[this.placeholder]) this.placeholder = es[this.placeholder];
    });
  }
  var busy = false;
  new MutationObserver(function () {
    if (busy) return;
    busy = true;
    $('.modal').filter(function () { return $(this).find('[class*="sF-"]').length > 0; }).each(function () { tr(this); });
    busy = false;
  }).observe(document.documentElement, { childList: true, subtree: true });
})();

// ===========================================================================
// 1.4.0 — dictado por voz, lectura en voz alta, minutos de trabajo, confeti, impresión
// ===========================================================================

// ---- Minutes of work: one "latido" per minute while she types, clicks or scrolls
var lastAct = Date.now();
['keydown', 'mousedown', 'touchstart', 'wheel'].forEach(function (ev) {
  document.addEventListener(ev, function () { lastAct = Date.now(); }, { passive: true, capture: true });
});
setInterval(function () {
  if (window.Shiny && Shiny.setInputValue && document.visibilityState === 'visible' && Date.now() - lastAct < 90000)
    Shiny.setInputValue('latido', Date.now(), { priority: 'event' });
}, 60000);

$(document).on('shiny:connected', function () {
  Shiny.addCustomMessageHandler('modo-sencillo', function (m) { document.body.classList.toggle('modo-sencillo', !!m.on); });
  Shiny.addCustomMessageHandler('confeti', function (m) { confeti(); });
});

// ---- Confetti for the logros (pure CSS pieces, removed after 4 s)
function confeti() {
  var colors = ['#667eea', '#764ba2', '#11998e', '#38ef7d', '#f39c12', '#e74c3c', '#f1c40f'];
  var box = document.createElement('div'); box.className = 'confeti-box';
  for (var i = 0; i < 90; i++) {
    var p = document.createElement('span'); p.className = 'confeti';
    p.style.left = Math.random() * 100 + 'vw';
    p.style.background = colors[i % colors.length];
    p.style.animationDelay = (Math.random() * 0.8) + 's';
    p.style.animationDuration = (2.2 + Math.random() * 1.5) + 's';
    p.style.transform = 'rotate(' + Math.random() * 360 + 'deg)';
    box.appendChild(p);
  }
  document.body.appendChild(box);
  setTimeout(function () { box.remove(); }, 4500);
}

// ---- Print only the diploma / report shown in the window
$(document).on('click', '.js-print', function () {
  document.body.classList.add('printing');
  setTimeout(function () { window.print(); document.body.classList.remove('printing'); }, 50);
});

// ---- Read aloud (speechSynthesis): her text or an answer of Claude
var speaking = null;
function spanishVoice() {
  var vs = window.speechSynthesis ? speechSynthesis.getVoices() : [];
  return vs.find(function (v) { return /es[-_]MX/i.test(v.lang); }) || vs.find(function (v) { return /^es/i.test(v.lang); }) || null;
}
function stopSpeaking() {
  if (window.speechSynthesis) speechSynthesis.cancel();
  if (speaking) { $(speaking).removeClass('speaking').find('.speak-label').text($(speaking).data('label')); speaking = null; }
}
$(document).on('click', '.js-speak', function () {
  var b = this;
  if (!window.speechSynthesis) { alertInline(b, 'Su navegador no puede leer en voz alta. Use Google Chrome o Microsoft Edge.'); return; }
  if (speaking === b) { stopSpeaking(); return; }
  stopSpeaking();
  var t = $(b).data('target');
  var text = t ? ($('#' + t).val() || '') : ($(b).closest('.fb-card').find('.fb-body').get(0) || {}).innerText || '';
  text = text.replace(/[#*_>`]/g, ' ').trim();
  if (!text) { alertInline(b, 'Todavía no hay texto para leer.'); return; }
  var u = new SpeechSynthesisUtterance(text);
  u.lang = 'es-MX'; u.rate = 0.92;
  var v = spanishVoice(); if (v) u.voice = v;
  u.onend = u.onerror = function () { if (speaking === b) stopSpeaking(); };
  if (!$(b).data('label')) $(b).data('label', $(b).find('.speak-label').text());
  $(b).addClass('speaking').find('.speak-label').text(' Detener lectura');
  speaking = b;
  speechSynthesis.speak(u);
});
function alertInline(el, msg) {
  var n = $('<div class="inline-alert"></div>').text(msg);
  $(el).after(n); setTimeout(function () { n.fadeOut(400, function () { n.remove(); }); }, 5000);
}

// ---- Dictation (Web Speech API, Chrome / Edge): a "Dictar" button under every text box
var SR = window.SpeechRecognition || window.webkitSpeechRecognition;
var rec = null, recTa = null, recBtn = null;
function fixDictation(t) {
  return t.replace(/\s*punto y aparte\s*/gi, '.\n\n').replace(/\s*nuevo p[aá]rrafo\s*/gi, '\n\n')
          .replace(/\s*punto y seguido\s*/gi, '. ').replace(/\s*punto y coma\s*/gi, '; ').replace(/\s*dos puntos\s*/gi, ': ')
          .replace(/\s+coma\b\s*/gi, ', ').replace(/\s*punto final\s*/gi, '.')
          .replace(/\s*abre comillas\s*/gi, ' «').replace(/\s*cierra comillas\s*/gi, '» ');
}
function insertAtCursor(ta, text) {
  var s = ta.selectionStart || ta.value.length, e = ta.selectionEnd || ta.value.length;
  var before = ta.value.substring(0, s), after = ta.value.substring(e);
  if (before && !/[\s\n]$/.test(before)) text = ' ' + text;
  if (/(^|[.!?]\s+|\n)$/.test(before) || !before) text = text.replace(/^(\s*)(\S)/, function (m, a, c) { return a + c.toUpperCase(); });
  ta.value = before + text + after;
  var pos = (before + text).length; ta.setSelectionRange(pos, pos);
  lastKey = Date.now(); lastAct = Date.now();
  $(ta).trigger('input').trigger('change');
}
function stopDictation() {
  if (rec) { try { rec.stop(); } catch (e) {} }
  if (recBtn) $(recBtn).removeClass('listening').html('<i class="fa fa-microphone"></i> Dictar');
  $('.dict-interim').remove();
  rec = null; recTa = null; recBtn = null;
}
$(document).on('click', '.mic-btn', function () {
  var b = this, ta = $(b).prev('textarea').get(0) || $(b).parent().find('textarea').get(0);
  if (!SR) { alertInline(b, 'El dictado por voz funciona en Google Chrome o Microsoft Edge.'); return; }
  if (recBtn === b) { stopDictation(); return; }
  stopDictation();
  rec = new SR(); rec.lang = 'es-MX'; rec.continuous = true; rec.interimResults = true;
  recTa = ta; recBtn = b;
  var interim = $('<div class="dict-interim"></div>'); $(b).after(interim);
  rec.onresult = function (ev) {
    var tmp = '';
    for (var i = ev.resultIndex; i < ev.results.length; i++) {
      if (ev.results[i].isFinal) insertAtCursor(recTa, fixDictation(ev.results[i][0].transcript.trim()));
      else tmp += ev.results[i][0].transcript;
    }
    interim.text(tmp ? '… ' + tmp : 'Escuchando… hable con calma.');
  };
  rec.onerror = function (ev) {
    if (ev.error === 'not-allowed') alertInline(b, 'Permita el uso del micrófono en el navegador (el candado junto a la dirección).');
    stopDictation();
  };
  rec.onend = function () { if (recBtn === b) { try { rec.start(); } catch (e) { stopDictation(); } } };   // keep listening until she stops
  $(b).addClass('listening').html('<i class="fa fa-stop"></i> Detener dictado');
  interim.text('Escuchando… hable con calma. Diga «coma», «punto y seguido» o «punto y aparte».');
  rec.start();
});
function addMics(root) {
  $(root).find('textarea').each(function () {
    var ta = this;
    if (ta.dataset.mic || ta.closest('.selectize-control') || ta.readOnly) return;
    ta.dataset.mic = '1';
    $('<button type="button" class="btn btn-default mic-btn" title="Hable y la computadora escribe por usted"><i class="fa fa-microphone"></i> Dictar</button>').insertAfter(ta);
  });
}
$(function () { addMics(document.body); });
new MutationObserver(function (muts) {
  muts.forEach(function (m) { m.addedNodes.forEach(function (n) { if (n.nodeType === 1) addMics(n); }); });
}).observe(document.documentElement, { childList: true, subtree: true });
