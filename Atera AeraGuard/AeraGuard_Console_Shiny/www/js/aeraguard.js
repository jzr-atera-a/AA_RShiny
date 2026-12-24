// AeraGuard Console: beep and browser notification on a new staff alert.
(function () {
  var ctx = null;
  function beep() {
    try {
      ctx = ctx || new (window.AudioContext || window.webkitAudioContext)();
      [0, 0.25, 0.5].forEach(function (t) {
        var o = ctx.createOscillator(), g = ctx.createGain();
        o.type = "square"; o.frequency.value = 880;
        g.gain.setValueAtTime(0.12, ctx.currentTime + t);
        g.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + t + 0.18);
        o.connect(g); g.connect(ctx.destination);
        o.start(ctx.currentTime + t); o.stop(ctx.currentTime + t + 0.2);
      });
    } catch (e) {}
  }
  if (window.Shiny) {
    Shiny.addCustomMessageHandler("ag_alert", function (m) {
      if (m.sound) beep();
      if (m.notify && "Notification" in window) {
        var show = function () { try { new Notification("AeraGuard alert", { body: m.text, tag: m.id }); } catch (e) {} };
        if (Notification.permission === "granted") show();
        else if (Notification.permission !== "denied") Notification.requestPermission().then(function (p) { if (p === "granted") show(); });
      }
    });
    Shiny.addCustomMessageHandler("ag_copy", function (m) {
      if (navigator.clipboard) navigator.clipboard.writeText(m.text);
    });
  }
  // Unlock audio on first click (browsers block sound until the page is used).
  document.addEventListener("click", function () {
    try { ctx = ctx || new (window.AudioContext || window.webkitAudioContext)(); } catch (e) {}
  }, { once: true });
})();

// 1.9.1: the sidebar always starts under the header, even when the header is taller than AdminLTE's 50 px
(function () {
  function sync() {
    var h = document.querySelector('.main-header'), s = document.querySelector('.main-sidebar');
    if (!h || !s) return;
    var px = Math.ceil(h.getBoundingClientRect().height);
    if (window.innerWidth <= 767) px = Math.max(px, 100);   // AdminLTE stacks the header on phones
    s.style.paddingTop = px + 'px';
  }
  document.addEventListener('DOMContentLoaded', function () {
    sync();
    window.addEventListener('resize', sync);
    var h = document.querySelector('.main-header');
    if (h && window.ResizeObserver) new ResizeObserver(sync).observe(h);
    if (window.jQuery) jQuery(document).on('shiny:value shiny:connected', function () { setTimeout(sync, 50); });
  });
})();
