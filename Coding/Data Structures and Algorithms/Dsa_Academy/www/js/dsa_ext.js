/* dsa_ext.js — DSA Academy 10.0 additions: Trace Drill diagram control and the interview timer. */
(function () {
  function onShiny() {
    Shiny.addCustomMessageHandler("dsa-drill-show", function (m) {
      var el = document.getElementById(m.id); if (!el || !window.LCViz) return;
      LCViz.render(el, m.spec);
      setTimeout(function () { LCViz.goto(el, m.i, true); }, 40);
    });
    Shiny.addCustomMessageHandler("dsa-drill-next", function (m) {
      var el = document.getElementById(m.id); if (!el || !window.LCViz) return;
      LCViz.goto(el, m.i, false);
    });
  }
  if (window.Shiny && Shiny.addCustomMessageHandler) onShiny(); else document.addEventListener("DOMContentLoaded", function () { if (window.Shiny) onShiny(); });
  window.dsaTimerStart = function (id, secs) {
    var el = document.getElementById(id); if (!el) return; if (window.dsaTimerT) clearInterval(window.dsaTimerT);
    var s = parseInt(secs, 10);
    var f = function () { var m = Math.floor(s / 60), r = s % 60; el.textContent = (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r; el.style.color = s <= 30 ? "#dc2626" : "";
      if (s <= 0) { clearInterval(window.dsaTimerT); el.textContent = "Time!"; } s--; };
    f(); window.dsaTimerT = setInterval(f, 1000);
  };
})();

// 11.0 Spot the Pattern speed round: count down in the clock span; at 0 tell the server the time ran out.
(function () {
  var timers = {};
  Shiny.addCustomMessageHandler("dsa-spot-timer", function (m) {
    if (timers[m.id]) { clearInterval(timers[m.id]); delete timers[m.id]; }
    if (!m.secs) return;
    var end = Date.now() + m.secs * 1000;
    timers[m.id] = setInterval(function () {
      var left = Math.max(0, Math.ceil((end - Date.now()) / 1000));
      var el = document.getElementById(m.id);
      if (el) { el.textContent = left + " s"; el.classList.toggle("low", left <= 5); }
      if (left <= 0) { clearInterval(timers[m.id]); delete timers[m.id]; Shiny.setInputValue(m.input, Date.now(), { priority: "event" }); }
    }, 250);
  });
})();
