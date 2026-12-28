(function () {
  'use strict';
  function setDefault() {
    var $ = window.jQuery;
    if (!$ || !$.fn || !$.fn.selectize || !$.fn.selectize.defaults) return false;
    $.fn.selectize.defaults.dropdownParent = 'body';
    return true;
  }
  if (!setDefault()) {
    var t = setInterval(function () { if (setDefault()) clearInterval(t); }, 20);
    setTimeout(function () { clearInterval(t); }, 15000);
  }
  function adopt() {
    var $ = window.jQuery; if (!$) return;
    $('select').each(function () {
      var inst = this.selectize;
      if (!inst || inst._bosFixed) return;
      inst._bosFixed = true;
      try {
        inst.settings.dropdownParent = 'body';
        if (inst.$dropdown && inst.$dropdown[0] && inst.$dropdown[0].parentElement !== document.body) {
          document.body.appendChild(inst.$dropdown[0]);
        }
        inst.on('dropdown_open', function () {
          document.body.classList.add('bos-menu-open');
          if (inst.positionDropdown) inst.positionDropdown();
        });
        inst.on('dropdown_close', function () { document.body.classList.remove('bos-menu-open'); });
      } catch (e) { /* never let this stop the page */ }
    });
  }
  if (document.readyState !== 'loading') adopt();
  document.addEventListener('DOMContentLoaded', adopt);
  document.addEventListener('shiny:bound', adopt);
  document.addEventListener('shiny:value', function () { setTimeout(adopt, 0); });
  setTimeout(adopt, 400); setTimeout(adopt, 1500);
})();
