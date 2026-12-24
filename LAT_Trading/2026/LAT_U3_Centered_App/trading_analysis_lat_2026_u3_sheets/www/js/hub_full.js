/* www/js/hub_full.js - full screen, taken from the Atera Operations Hub (20 Dec 2026): the expand button in the top bar
   hides the top bar and the menu (and asks the browser for full screen); the thin bar at the top, or Esc, brings them back. */
window.hubFull = function(on) {
  document.body.classList.toggle('hub-full', !!on);
  try {
    if (on && !document.fullscreenElement && document.documentElement.requestFullscreen) document.documentElement.requestFullscreen().catch(function(){});
    if (!on && document.fullscreenElement && document.exitFullscreen) document.exitFullscreen().catch(function(){});
  } catch (e) {}
  setTimeout(function(){ window.dispatchEvent(new Event('resize')); }, 250);
};
document.addEventListener('fullscreenchange', function(){ if (!document.fullscreenElement) document.body.classList.remove('hub-full'); });
document.addEventListener('keydown', function(e){ if (e.key === 'Escape') hubFull(false); });
$(function(){
  $('body').append('<div id="hub_full_bar" onclick="hubFull(false)" title="Show the top bar and the menu">&#x21E9;&nbsp; <span></span> &nbsp;&middot;&nbsp; tap to show the bars</div>');
  var upd = function(){ var t = $('.sidebar-menu li.active > a').last().text(); $('#hub_full_bar span').text($.trim(t)); };
  $(document).on('shown.bs.tab click', upd); setInterval(upd, 1500);
});
