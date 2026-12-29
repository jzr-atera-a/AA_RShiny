/* app.js - browser glue for the studio: chart and editor resizing on tab change, scroll to top on page
   change, clickable header pills, Ctrl/Cmd+Enter to send in the Claude composer. */
(function () {
  'use strict';
  function nudge() { setTimeout(function () { $(window).trigger('resize'); }, 80); }
  $(document).on('shown.bs.tab', nudge);
  $(document).on('click', '.sidebar-menu a[data-value]', function () { setTimeout(function () { window.scrollTo(0, 0); }, 20); nudge(); });
  // header pills and pipeline steps navigate with data-goto
  $(document).on('click', '[data-goto]', function () {
    if (window.Shiny) Shiny.setInputValue('goto_tab', $(this).attr('data-goto'), { priority: 'event' });
  });
  // Ctrl/Cmd + Enter in any textarea with data-send clicks its send button
  $(document).on('keydown', 'textarea[data-send]', function (e) {
    if ((e.ctrlKey || e.metaKey) && e.key === 'Enter') { e.preventDefault(); var b = document.getElementById($(this).attr('data-send')); if (b) b.click(); }
  });
  $(document).on('shiny:connected', function () {
    Shiny.addCustomMessageHandler('tb_scroll', function (m) {
      var el = document.getElementById(m.id); if (el) el.scrollTop = el.scrollHeight;
    });
  });
  // keep chat scrolled to the newest message
  $(document).on('shiny:value', function (e) { if (e.name && /-transcript$/.test(e.name)) setTimeout(function () { var el = document.getElementById(e.name + '_box'); if (el) el.scrollTop = el.scrollHeight; }, 30); });
})();
