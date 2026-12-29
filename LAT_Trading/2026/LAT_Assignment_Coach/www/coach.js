// www/coach.js - the authorship log (time in each answer box, characters typed, pasted and deleted), focus mode with a timer.
(function () {
  var acc = {}, focusStart = {};
  function a(id) { return acc[id] || (acc[id] = { focus_ms: 0, typed: 0, pasted: 0, deleted: 0, pastes: 0 }); }
  function isBox(el) { return el && el.tagName === 'TEXTAREA' && el.id && (el.id.indexOf('txt_') === 0 || el.id.indexOf('ttxt_') === 0); }
  document.addEventListener('focusin', function (e) { if (isBox(e.target)) focusStart[e.target.id] = Date.now(); });
  document.addEventListener('focusout', function (e) { if (isBox(e.target) && focusStart[e.target.id]) { a(e.target.id).focus_ms += Date.now() - focusStart[e.target.id]; delete focusStart[e.target.id]; } });
  document.addEventListener('paste', function (e) { if (!isBox(e.target)) return; var t = (e.clipboardData || window.clipboardData).getData('text') || ''; var r = a(e.target.id); r.pasted += t.length; r.pastes += 1; });
  document.addEventListener('beforeinput', function (e) { if (!isBox(e.target)) return; var r = a(e.target.id);
    if (e.inputType === 'insertText' || e.inputType === 'insertLineBreak' || e.inputType === 'insertCompositionText') r.typed += (e.data || ' ').length;
    else if (e.inputType && e.inputType.indexOf('delete') === 0) r.deleted += 1; });
  function flush() { if (!window.Shiny || !Shiny.setInputValue) return; var now = Date.now();
    Object.keys(focusStart).forEach(function (id) { a(id).focus_ms += now - focusStart[id]; focusStart[id] = now; });
    Object.keys(acc).forEach(function (id) { var r = acc[id]; if (r.focus_ms + r.typed + r.pasted + r.deleted > 0) Shiny.setInputValue('auth_evt', { id: id.replace(/^t?txt_/, ''), focus_ms: r.focus_ms, typed: r.typed, pasted: r.pasted, deleted: r.deleted, pastes: r.pastes, t: now }, { priority: 'event' }); });
    acc = {}; }
  setInterval(flush, 20000); window.addEventListener('beforeunload', flush);

  // focus mode: the writing box fills the screen, with a countdown
  var timer = null;
  function stop() { document.body.classList.remove('focus-mode'); document.querySelectorAll('.focus-on').forEach(function (x) { x.classList.remove('focus-on'); }); if (timer) clearInterval(timer); timer = null; var c = document.getElementById('focus-clock'); if (c) c.remove(); }
  window.coachFocus = function (qid, minutes) { stop(); var card = document.getElementById('write_' + qid); if (!card) return; card.classList.add('focus-on'); document.body.classList.add('focus-mode');
    var end = Date.now() + minutes * 60000, c = document.createElement('div'); c.id = 'focus-clock'; c.innerHTML = '<span></span> <button type="button" class="btn btn-default btn-sm">Exit focus (Esc)</button>'; document.body.appendChild(c);
    c.querySelector('button').onclick = stop; var box = document.getElementById('txt_' + qid); if (box) box.focus();
    function tick() { var s = Math.max(0, Math.round((end - Date.now()) / 1000)); c.querySelector('span').textContent = 'Focus: ' + Math.floor(s / 60) + ':' + ('0' + (s % 60)).slice(-2); if (s <= 0) { c.querySelector('span').textContent = 'Time is up: well done.'; clearInterval(timer); } }
    tick(); timer = setInterval(tick, 1000); };
  document.addEventListener('keydown', function (e) { if (e.key === 'Escape') stop(); });
})();
