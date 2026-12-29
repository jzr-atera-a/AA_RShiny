// www/js/bos_visualbox.js - two ways to move the PAGE while a big visual box fills a touch screen (same as the phone
// app's lib/ui/visual_box.dart, 14 Dec 2026):
//  * three fingers on a box, dragged up or down, scroll the whole page (the content inside stays still);
//  * the small button in the box's corner narrows every box to 90 % of the width, pushed to the right, leaving a free
//    strip on the left to scroll the page with one finger. Tap it again for the full width. Remembered in this browser.
// Boxes: the Knowledge / Technical Design / Six Sigma visuals (.export-capture-target), the canvases (.canvas-sheet) and
// any visual of a Save bar (its look bar's target), when 240 px or taller. Saved files are not affected.
(function () {
  var SEL = ".export-capture-target, .canvas-sheet";
  function narrowOn() { try { return localStorage.getItem("bos_narrow") === "1"; } catch (e) { return false; } }
  function setNarrow(v) { try { localStorage.setItem("bos_narrow", v ? "1" : "0"); } catch (e) {} document.body.classList.toggle("bos-narrow", v); refreshButtons(); }
  function refreshButtons() {
    var on = document.body.classList.contains("bos-narrow");
    document.querySelectorAll(".bos-vbox-btn").forEach(function (b) { b.innerHTML = on ? "&#x2922;" : "&#x00BB;"; b.title = on ? "Full width" : "Narrow the box (90 %): leaves a strip on the left to scroll the page with one finger"; });
  }
  function targets() {
    var list = Array.prototype.slice.call(document.querySelectorAll(SEL));
    document.querySelectorAll(".bos-look-bar").forEach(function (lb) {   // a Save bar's visual: its look bar is "<target>_look"
      var t = lb.id && lb.id.slice(-5) === "_look" ? document.getElementById(lb.id.slice(0, -5)) : null;
      if (t && list.indexOf(t) < 0 && !t.classList.contains("bos-look-bar")) list.push(t);
    });
    return list;
  }
  function wire(el) {
    if (el.__vbox) return;
    if (el.getBoundingClientRect().height < 240) return;
    el.__vbox = true;
    el.classList.add("bos-vbox");
    if (getComputedStyle(el).position === "static") el.style.position = "relative";
    var b = document.createElement("button");
    b.type = "button"; b.className = "bos-vbox-btn"; b.setAttribute("data-html2canvas-ignore", "true");
    b.addEventListener("click", function (e) { e.preventDefault(); e.stopPropagation(); setNarrow(!document.body.classList.contains("bos-narrow")); });
    el.appendChild(b);
    // three fingers: scroll the page
    var last = null;
    el.addEventListener("touchstart", function (e) { if (e.touches.length >= 3) last = avg(e.touches); }, { passive: true });
    el.addEventListener("touchmove", function (e) {
      if (e.touches.length < 3) { last = null; return; }
      var a = avg(e.touches);
      if (last !== null) window.scrollBy(0, last - a);
      last = a; e.preventDefault(); e.stopPropagation();
    }, { passive: false, capture: true });
    el.addEventListener("touchend", function (e) { if (e.touches.length < 3) last = null; }, { passive: true });
    refreshButtons();
  }
  function avg(ts) { var s = 0; for (var i = 0; i < ts.length; i++) s += ts[i].clientY; return s / ts.length; }
  var pend = null;
  function scan() { clearTimeout(pend); pend = setTimeout(function () { targets().forEach(wire); }, 250); }
  function init() {
    document.body.classList.toggle("bos-narrow", narrowOn());
    scan();
    if (window.MutationObserver) new MutationObserver(scan).observe(document.body, { childList: true, subtree: true });
    window.addEventListener("resize", scan);
    // a box in a hidden tab has no height yet: look again when a tab is shown, and every 2 seconds (cheap)
    if (window.jQuery) window.jQuery(document).on("shown.bs.tab shiny:visualchange shiny:value", scan);
    setInterval(function () { targets().forEach(wire); }, 2000);
  }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", init); else init();
})();
