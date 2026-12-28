/* www/js/app_ux.js - comfort and access features used on every tab
 *   - Dark mode and text size (header buttons; remembered in this browser)
 *   - Dictation: a microphone button appears on the text box you are typing in (Chrome / Edge speech recognition)
 *   - Read aloud: the header speaker reads the selected text, or the open tab's diagram / main box; any element with
 *     class "app-read-aloud" and data-target="<css selector>" reads that element
 *   - Tap-to-edit: with "Edit by tapping" on, a tap on the text of a drawn diagram is sent to R (R/utils_diagram_editor.R)
 */
(function () {
  'use strict';
  var store = {
    get: function (k, d) { try { var v = window.localStorage.getItem('bnss_' + k); return v === null ? d : v; } catch (e) { return d; } },
    set: function (k, v) { try { window.localStorage.setItem('bnss_' + k, v); } catch (e) { /* storage blocked */ } }
  };

  // ---------- dark mode + text size ----------
  var SIZES = [0.9, 1, 1.1, 1.25, 1.4];
  function applyPrefs() {
    document.documentElement.classList.toggle('app-dark', store.get('dark', '0') === '1');
    var i = parseInt(store.get('size', '1'), 10); if (isNaN(i) || i < 0 || i >= SIZES.length) i = 1;
    document.documentElement.style.setProperty('--app-text-scale', SIZES[i]);
    document.documentElement.classList.toggle('app-scaled', i !== 1);
    var b = document.getElementById('app_dark_btn');
    if (b) { b.setAttribute('aria-pressed', store.get('dark', '0') === '1' ? 'true' : 'false'); }
  }
  function bump(d) { var i = parseInt(store.get('size', '1'), 10) || 1; i = Math.max(0, Math.min(SIZES.length - 1, i + d)); store.set('size', String(i)); applyPrefs(); }

  // ---------- read aloud ----------
  function speak(text) {
    if (!('speechSynthesis' in window)) { alertSoft('Read aloud is not available in this browser.'); return; }
    window.speechSynthesis.cancel();
    text = (text || '').replace(/\s+/g, ' ').trim();
    if (!text) { alertSoft('Nothing to read on this tab yet.'); return; }
    // long text is read in chunks (some voices stop after about 200 words)
    var parts = text.match(/[^.!?]{1,220}[.!?]*|.{1,220}/g) || [text];
    parts.forEach(function (p) { var u = new SpeechSynthesisUtterance(p); u.rate = 1; window.speechSynthesis.speak(u); });
    setSpeaking(true);
    var last = new SpeechSynthesisUtterance(''); last.onend = function () { setSpeaking(false); }; window.speechSynthesis.speak(last);
  }
  function setSpeaking(on) { var b = document.getElementById('app_read_btn'); if (b) b.classList.toggle('app-on', !!on); }
  function activeText() {
    var sel = window.getSelection ? String(window.getSelection()) : '';
    if (sel && sel.trim().length > 3) return sel;
    var pane = document.querySelector('.tab-content > .tab-pane.active, .tab-pane.active');
    if (!pane) return '';
    var inner = pane.querySelector('.td-hub .tab-pane.active') || pane;
    var tgt = inner.querySelector('.export-capture-target');
    var node = tgt && tgt.innerText.trim().length > 20 ? tgt : (inner.querySelector('.box-body') || inner);
    return node.innerText;
  }
  function alertSoft(msg) {
    if (window.Shiny && Shiny.notifications) { Shiny.notifications.show({ html: msg, type: 'warning', duration: 4000 }); }
    else { console.log(msg); }
  }

  // ---------- dictation ----------
  var Rec = window.SpeechRecognition || window.webkitSpeechRecognition;
  var mic = null, field = null, rec = null, listening = false;
  function ensureMic() {
    if (mic || !Rec) return;
    mic = document.createElement('button');
    mic.type = 'button'; mic.className = 'app-mic'; mic.title = 'Dictate (speak to type)'; mic.setAttribute('aria-label', 'Dictate into this box');
    mic.innerHTML = '<i class="fa fa-microphone"></i>';
    mic.addEventListener('mousedown', function (e) { e.preventDefault(); });   // keep the focus in the text box
    mic.addEventListener('click', function () { if (listening) { rec && rec.stop(); } else { start(); } });
    document.body.appendChild(mic);
  }
  function place() {
    if (!mic || !field) return;
    var r = field.getBoundingClientRect();
    mic.style.top = (window.scrollY + r.top + 4) + 'px';
    mic.style.left = (window.scrollX + r.right - 30) + 'px';
    mic.style.display = 'block';
  }
  function insert(text) {
    if (!field) return;
    var s = field.selectionStart, e = field.selectionEnd, v = field.value;
    if (typeof s !== 'number') { s = e = v.length; }
    var pre = v.slice(0, s), add = (pre && !/\s$/.test(pre) ? ' ' : '') + text;
    field.value = pre + add + v.slice(e);
    var c = (pre + add).length; try { field.setSelectionRange(c, c); } catch (x) { /* not a text field */ }
    field.dispatchEvent(new Event('input', { bubbles: true }));
    if (window.jQuery) jQuery(field).trigger('change');
  }
  function start() {
    if (!Rec || !field) return;
    rec = new Rec(); rec.lang = document.documentElement.lang || navigator.language || 'en-GB'; rec.interimResults = false; rec.continuous = true;
    rec.onresult = function (ev) { for (var i = ev.resultIndex; i < ev.results.length; i++) if (ev.results[i].isFinal) insert(ev.results[i][0].transcript.trim()); };
    rec.onend = function () { listening = false; mic.classList.remove('app-on'); };
    rec.onerror = function (ev) { listening = false; mic.classList.remove('app-on'); if (ev.error === 'not-allowed') alertSoft('Allow the microphone for this site to dictate.'); };
    try { rec.start(); listening = true; mic.classList.add('app-on'); } catch (x) { /* already running */ }
  }
  document.addEventListener('focusin', function (e) {
    var t = e.target;
    if (t && (t.tagName === 'TEXTAREA' || (t.tagName === 'INPUT' && /^(text|search)$/i.test(t.type || 'text'))) && !t.readOnly && !t.closest('.selectize-control')) {
      ensureMic(); if (!mic) return; if (field !== t && listening && rec) rec.stop(); field = t; place();
    }
  });
  document.addEventListener('focusout', function () { setTimeout(function () { if (mic && !listening && document.activeElement !== field) mic.style.display = 'none'; }, 150); });
  window.addEventListener('scroll', function () { if (mic && mic.style.display === 'block') place(); }, true);
  window.addEventListener('resize', place);

  // ---------- tap-to-edit on drawn diagrams ----------
  document.addEventListener('click', function (e) {
    var wrap = e.target.closest && e.target.closest('.export-capture-target');
    if (!wrap || !wrap.id || !/export_target$/.test(wrap.id)) return;
    var prefix = wrap.id.replace(/export_target$/, '');
    var on = document.getElementById(prefix + 'de_on');
    if (!on || !on.checked || !window.Shiny) return;
    var el = e.target, txt = '';
    for (var k = 0; k < 6 && el && el !== wrap; k++) {
      var al = el.getAttribute && (el.getAttribute('aria-label') || el.getAttribute('data-label'));
      if (al && al.trim().length > 1 && al.length <= 400) { txt = al; break; }
      if (el.tagName && /^(text|tspan)$/i.test(el.tagName) && el.closest('text')) { var te = el.closest('text'), ts = te.querySelectorAll('tspan'); txt = ts.length ? Array.prototype.map.call(ts, function (t) { return t.textContent; }).join(' ') : te.textContent; break; }
      var own = (el.innerText !== undefined ? el.innerText : el.textContent || '').trim();
      if (own && own.length <= 400) { txt = own; break; }
      el = el.parentNode;
    }
    txt = (txt || '').replace(/\s+/g, ' ').trim();
    if (!txt) return;
    e.preventDefault(); e.stopPropagation();
    Shiny.setInputValue(prefix + 'de_click', { text: txt, n: Date.now() }, { priority: 'event' });
  }, true);

  // ---------- header buttons ----------
  function addHeader() {
    var nav = document.querySelector('.main-header .navbar');
    if (!nav || document.getElementById('app_ux_bar')) return;
    var bar = document.createElement('div'); bar.id = 'app_ux_bar'; bar.className = 'app-ux-bar';
    bar.innerHTML =
      '<button type="button" id="app_read_btn" title="Read aloud: the selected text, or this tab\'s diagram" aria-label="Read aloud"><i class="fa fa-volume-up"></i></button>' +
      '<button type="button" id="app_stop_btn" title="Stop reading" aria-label="Stop reading"><i class="fa fa-stop"></i></button>' +
      '<button type="button" id="app_smaller_btn" title="Smaller text" aria-label="Smaller text">A-</button>' +
      '<button type="button" id="app_bigger_btn" title="Larger text" aria-label="Larger text">A+</button>' +
      '<button type="button" id="app_dark_btn" title="Dark mode" aria-label="Dark mode" aria-pressed="false"><i class="fa fa-moon"></i></button>';
    nav.appendChild(bar);
    document.getElementById('app_read_btn').onclick = function () { speak(activeText()); };
    document.getElementById('app_stop_btn').onclick = function () { if ('speechSynthesis' in window) window.speechSynthesis.cancel(); setSpeaking(false); };
    document.getElementById('app_smaller_btn').onclick = function () { bump(-1); };
    document.getElementById('app_bigger_btn').onclick = function () { bump(1); };
    document.getElementById('app_dark_btn').onclick = function () { store.set('dark', store.get('dark', '0') === '1' ? '0' : '1'); applyPrefs(); };
    applyPrefs();
  }
  document.addEventListener('click', function (e) {
    var b = e.target.closest && e.target.closest('.app-read-aloud');
    if (!b) return;
    var t = document.querySelector(b.getAttribute('data-target') || '');
    speak(t ? t.innerText : '');
  });
  applyPrefs();
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', addHeader); else addHeader();
  window.appUx = { speak: speak, applyPrefs: applyPrefs };
})();
