/* tec_learn.js - study tools in the browser (adapted from AgentForge Academy): quiz with explanations, exit check with
   key points and self-assessment, R code labs in the Ace editor (run by the server), copy buttons for references. */
(function () {
  'use strict';
  function esc(s) { return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]; }); }
  function md(s) { return esc(s).replace(/\*\*(.+?)\*\*/g, '<b>$1</b>').replace(/`(.+?)`/g, '<code>$1</code>'); }
  function send(name, v) { if (window.Shiny && Shiny.setInputValue) Shiny.setInputValue(name, Object.assign({ nonce: Math.random() }, v), { priority: 'event' }); }

  // ---- quiz ----
  function initQuiz(box) {
    box.setAttribute('data-ready', '1');
    var Q = JSON.parse(box.getAttribute('data-quiz')), cid = box.getAttribute('data-course'), body = box.querySelector('.lq-body');
    var html = Q.map(function (q, i) {
      return '<div class="lq-q" data-i="' + i + '"><div class="lq-n">P' + (i + 1) + '</div><div class="lq-t">' + md(q.q) + '</div>' +
        q.options.map(function (o, j) { return '<label class="lq-o"><input type="radio" name="' + cid + '-q' + i + '" value="' + j + '"> <span>' + md(o) + '</span></label>'; }).join('') +
        '<div class="lq-fb"></div></div>';
    }).join('');
    body.innerHTML = html + '<div class="lq-btns"><button type="button" class="btn btn-gold lq-check"><i class="fa fa-check"></i> Comprobar</button>' +
      '<button type="button" class="btn btn-default lq-reset">Borrar respuestas</button><span class="lq-score"></span></div>';
    body.querySelector('.lq-check').addEventListener('click', function () {
      var ans = Q.map(function (q, i) { var r = body.querySelector('input[name="' + cid + '-q' + i + '"]:checked'); return r ? +r.value : -1; });
      var left = ans.filter(function (a) { return a < 0; }).length;
      if (left) { body.querySelector('.lq-score').textContent = 'Faltan ' + left + ' respuestas.'; return; }
      var ok = 0;
      Q.forEach(function (q, i) {
        var good = ans[i] === q.answer, el = body.querySelector('.lq-q[data-i="' + i + '"]');
        if (good) ok++;
        el.classList.toggle('ok', good); el.classList.toggle('bad', !good);
        el.querySelectorAll('.lq-o').forEach(function (lab, j) { lab.classList.toggle('right', j === q.answer); lab.classList.toggle('wrong', j === ans[i] && !good); });
        el.querySelector('.lq-fb').innerHTML = (good ? '<b>\u2713 Correcto.</b> ' : '<b>\u2717 La respuesta es: ' + md(q.options[q.answer]) + '.</b> ') + md(q.why || '');
      });
      var pct = Math.round(100 * ok / Q.length);
      body.querySelector('.lq-score').innerHTML = '<b>' + ok + ' / ' + Q.length + '</b> (' + pct + ' %) \u00b7 ' + (pct >= 85 ? 'excelente' : pct >= 60 ? 'bien; repasa las falladas' : 'vuelve a los temas y repite');
      send('tec_prog', { course: cid, kind: 'quiz', item: 'quiz', score: ok, max: Q.length });
    });
    body.querySelector('.lq-reset').addEventListener('click', function () {
      body.querySelectorAll('input').forEach(function (r) { r.checked = false; });
      body.querySelectorAll('.lq-q').forEach(function (e) { e.classList.remove('ok', 'bad'); e.querySelector('.lq-fb').innerHTML = ''; });
      body.querySelectorAll('.lq-o').forEach(function (e) { e.classList.remove('right', 'wrong'); });
      body.querySelector('.lq-score').textContent = '';
    });
  }

  // ---- exit check ----
  function initExit(box) {
    box.setAttribute('data-ready', '1');
    var X = JSON.parse(box.getAttribute('data-exit')), cid = box.getAttribute('data-course'), body = box.querySelector('.lq-body');
    body.innerHTML = X.map(function (x, i) {
      return '<div class="lx" data-i="' + i + '"><div class="lx-q"><b>S' + (i + 1) + '.</b> ' + md(x.q) + '</div>' +
        '<textarea class="form-control lx-a" rows="4" placeholder="Tu respuesta, con tus palabras\u2026"></textarea>' +
        '<div class="lq-btns"><button type="button" class="btn btn-default lx-show"><i class="fa fa-eye"></i> Mostrar puntos clave</button></div>' +
        '<div class="lx-keys" style="display:none"><b>Puntos que cubre una buena respuesta. Marca los que la tuya s\u00ed cubre:</b>' +
        x.points.map(function (p, j) { return '<label class="lq-o"><input type="checkbox" value="' + j + '"> <span>' + md(p) + '</span></label>'; }).join('') +
        '<div class="lq-btns"><button type="button" class="btn btn-gold lx-save"><i class="fa fa-save"></i> Guardar mi autoevaluaci\u00f3n</button><span class="lq-score"></span></div></div></div>';
    }).join('');
    body.querySelectorAll('.lx').forEach(function (el) {
      var i = +el.getAttribute('data-i');
      el.querySelector('.lx-show').addEventListener('click', function () {
        if ((el.querySelector('.lx-a').value || '').trim().length < 15) { el.querySelector('.lx-show').textContent = 'Escribe primero tu respuesta (una o dos oraciones)'; return; }
        el.querySelector('.lx-keys').style.display = '';
      });
      el.querySelector('.lx-save').addEventListener('click', function () {
        var got = el.querySelectorAll('.lx-keys input:checked').length, n = X[i].points.length;
        el.querySelector('.lq-score').innerHTML = 'Guardado: <b>' + got + ' de ' + n + '</b> puntos clave.';
        send('tec_prog', { course: cid, kind: 'exit', item: 'S' + (i + 1), score: got, max: n });
      });
    });
  }

  // ---- code labs ----
  var editors = {};
  function initAce(host) {
    if (host.getAttribute('data-ready') || !window.ace || host.offsetParent === null) return;
    host.setAttribute('data-ready', '1');
    var id = host.getAttribute('data-lab'), ed = ace.edit(host);
    ed.setTheme('ace/theme/one_dark'); try { ed.session.setMode('ace/mode/r'); } catch (e) {}
    ed.session.setTabSize(2); ed.session.setUseSoftTabs(true);
    ed.setOptions({ fontSize: '14px', showPrintMargin: false, minLines: 14, maxLines: 30, wrap: true });
    ed.setValue(host.getAttribute('data-code') || '', -1);
    ed.commands.addCommand({ name: 'run', bindKey: { win: 'Ctrl-Enter', mac: 'Command-Enter' }, exec: function () { run(id); } });
    editors[id] = ed;
  }
  function run(id) {
    var ed = editors[id], res = document.getElementById('labres-' + id); if (!ed) return;
    if (res) res.innerHTML = '<div class="muted"><i class="fa fa-spinner fa-spin"></i> Ejecutando las pruebas en R\u2026</div>';
    send('tec_lab_run', { id: id, code: ed.getValue() });
  }
  document.addEventListener('click', function (e) {
    var b = e.target.closest && e.target.closest('.cl-run, .cl-reset, .cl-sol, .cite-copy'); if (!b) return;
    if (b.classList.contains('cite-copy')) {
      var t = document.getElementById(b.getAttribute('data-target')); if (!t) return;
      var txt = Array.prototype.map.call(t.querySelectorAll('li'), function (li) { return li.textContent.trim(); }).join('\n');
      (navigator.clipboard ? navigator.clipboard.writeText(txt) : Promise.reject()).then(function () { b.innerHTML = '<i class="fa fa-check"></i> Copiado'; }, function () { b.textContent = 'Selecciona y copia'; });
      return;
    }
    var id = b.getAttribute('data-lab'), ed = editors[id], box = document.getElementById('lab-' + id);
    if (b.classList.contains('cl-run')) run(id);
    else if (b.classList.contains('cl-reset') && ed) ed.setValue(document.getElementById('ace-' + id).getAttribute('data-code') || '', -1);
    else if (b.classList.contains('cl-sol') && box) { var s = box.querySelector('.cl-solution'); s.style.display = s.style.display === 'none' ? '' : 'none'; b.innerHTML = s.style.display === 'none' ? '<i class="fa fa-eye"></i> Ver soluci\u00f3n' : '<i class="fa fa-eye-slash"></i> Ocultar soluci\u00f3n'; }
  });
  $(document).on('shiny:connected', function () {
    Shiny.addCustomMessageHandler('tec_lab_res', function (m) { var r = document.getElementById('labres-' + m.id); if (r) r.innerHTML = m.html; });
  });

  function scan() {
    document.querySelectorAll('.tec-quiz:not([data-ready])').forEach(function (b) { try { initQuiz(b); } catch (e) { console.error(e); } });
    document.querySelectorAll('.tec-exit:not([data-ready])').forEach(function (b) { try { initExit(b); } catch (e) { console.error(e); } });
    document.querySelectorAll('.ace-host:not([data-ready])').forEach(initAce);
  }
  document.addEventListener('DOMContentLoaded', function () { scan(); setInterval(scan, 800); $(document).on('shown.bs.tab', function () { setTimeout(scan, 60); Object.keys(editors).forEach(function (k) { editors[k].resize(); }); }); });
})();

// ---- LaTeX (KaTeX, bundled in www/katex) and the step-by-step derivation player of "Conceptos y formulas" ----
(function () {
  function renderTex() {
    if (!window.renderMathInElement) return;
    document.querySelectorAll('.tex:not([data-tex])').forEach(function (el) {
      el.setAttribute('data-tex', '1');
      try { renderMathInElement(el, { delimiters: [{ left: '$$', right: '$$', display: true }, { left: '\\[', right: '\\]', display: true }, { left: '$', right: '$', display: false }, { left: '\\(', right: '\\)', display: false }], throwOnError: false }); } catch (e) {}
    });
  }
  function initDeriv(box) {
    box.setAttribute('data-ready', '1');
    var steps = box.querySelectorAll('.cx-step'), i = 0, cnt = box.querySelector('.cx-dcount');
    function show(k) { i = Math.max(1, Math.min(steps.length, k)); steps.forEach(function (s, j) { s.classList.toggle('on', j < i); s.classList.toggle('cur', j === i - 1); });
      cnt.textContent = 'Paso ' + i + ' de ' + steps.length; }
    box.querySelector('.cx-next').addEventListener('click', function () { show(i + 1); });
    box.querySelector('.cx-prev').addEventListener('click', function () { show(i - 1); });
    box.querySelector('.cx-all').addEventListener('click', function () { show(steps.length); });
    show(1);
  }
  function scan() { renderTex(); document.querySelectorAll('.cx-deriv:not([data-ready])').forEach(initDeriv); }
  document.addEventListener('DOMContentLoaded', function () { scan(); setInterval(scan, 700); });
})();

/* Full text of long documents ("Tu material"): fetched on demand from data/material/full (served as /matfull). */
document.addEventListener('click', function (ev) {
  var b = ev.target.closest && ev.target.closest('.doc-loadfull'); if (!b) return;
  var box = b.closest('.doc-text'), f = box && box.getAttribute('data-full'); if (!f) return;
  b.disabled = true; b.textContent = ' Cargando texto completo\u2026';
  fetch('matfull/' + encodeURIComponent(f)).then(function (r) { if (!r.ok) throw new Error(r.status); return r.text(); })
    .then(function (t) { box.textContent = t; box.classList.add('doc-text-full'); })
    .catch(function () { b.disabled = false; b.textContent = ' No se pudo cargar; intenta de nuevo'; });
});
