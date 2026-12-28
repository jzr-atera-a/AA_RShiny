// 1.4.54 (owner 26 Dec 2026): next to every Generate button: "API calls this request: N" and a Stop button.
// The count is for the request started by that button (it starts again at 0 on the next press).
(function () {
  if (window.__hubCalls) return; window.__hubCalls = true;
  var active = null;   // the widget of the Generate button pressed last
  var stopAt = null;   // the app's Stop listener (port + token), sent with each request
  var css = ".hub-btns-gen{margin-bottom:10px}.hub-btns .hub-calls{margin:0;justify-content:center}.bos-action-gen{margin-bottom:6px}.bos-action-bar .hub-calls{margin:0;justify-content:center;min-height:46px}" +
    ".hub-calls{display:inline-flex;align-items:center;gap:8px;margin:6px 0 0 0;padding:4px 8px;border:1px solid #bfe3df;border-radius:8px;background:#EEF8F7;color:#002C3C;font-size:12.5px;white-space:nowrap}" +
    ".hub-calls .hc-n{font-weight:700}.hub-calls .hc-n.hc-warn{color:#B03A2E}.hub-calls .hc-st{color:#4A5A63}" +
    ".hub-calls .hc-stop{padding:3px 10px;font-size:12.5px;font-weight:600;color:#fff;background:#C0392B;border:1px solid #A93226;border-radius:6px;cursor:pointer}" +
    ".hub-calls .hc-stop[disabled]{background:#c9d1d3;border-color:#c9d1d3;cursor:default}";
  var st = document.createElement("style"); st.textContent = css; (document.head || document.documentElement).appendChild(st);
  window.hubIsGenButton = function (b) { return isGen(b); };
  function isGen(b) {
    if (!b || !b.classList || !b.classList.contains("action-button") || b.closest(".modal")) return false;
    var t = (b.textContent || "").trim();
    // every button that sends a request to Claude or ChatGPT (all main tab groups)
    return /^(Generate|Regenerate|Recommend|Write the story|Write story with|Write 3 variants|Write the briefing|Run a pre-mortem|Create|Apply with|Ask|Request Edit|Tailor with|Refine Plan|Plan |Process with|Read invite|Discover Places|Find Programmes|Get Recommendations|Scan Events|Make deck|Compare\b)/i.test(t)
      && !/Generated|Copy|Load|Import|Re-?Parse|to Flex|Clipboard/i.test(t);
  }
  function widget(b) {
    var w = document.querySelector(".hub-calls[data-for='" + b.id + "']");
    if (w) { if (b.nextElementSibling !== w) b.insertAdjacentElement("afterend", w); return w; }   // follows its button (the button rows are rebuilt once)
    w = document.createElement("div"); w.className = "hub-calls"; w.setAttribute("data-for", b.id); w.setAttribute("data-html2canvas-ignore", "true");
    w.innerHTML = '<span>API calls this request: <span class="hc-n">0</span></span><span class="hc-st">ready</span><button type="button" class="hc-stop" disabled>&#9632; Stop</button>';
    w.querySelector(".hc-stop").onclick = function () {
      if (stopAt && stopAt.port) { try { fetch("http://127.0.0.1:" + stopAt.port + "/stop?t=" + stopAt.tok, { mode: "no-cors", cache: "no-store" }); } catch (e) {} }
      this.disabled = true; w.querySelector(".hc-st").textContent = "stopping..."; };
    b.insertAdjacentElement("afterend", w);
    return w;
  }
  // 1.4.55 (owner 26 Dec 2026): in the standard layout the Generate button and its count / Stop get their own row; the
  // other buttons (Re-Parse & Draw, Preview & Save to BigQuery, Save, draw & export ...) form the row below it
  function split() {
    document.querySelectorAll(".hub-btns:not(.hub-btns-gen)").forEach(function (g) {
      var kids = [].slice.call(g.children), gens = kids.filter(function (c) { return c.matches && c.matches("button.action-button") && isGen(c); });
      if (!gens.length || gens.length === kids.filter(function (c) { return c.matches && c.matches("button"); }).length) return;
      var top = g.previousElementSibling && g.previousElementSibling.classList.contains("hub-btns-gen") ? g.previousElementSibling : null;
      if (!top) { top = document.createElement("div"); top.className = "hub-btns hub-btns-gen"; g.parentNode.insertBefore(top, g); }
      gens.forEach(function (b) { top.appendChild(b); var w = document.querySelector(".hub-calls[data-for='" + b.id + "']"); if (w) top.appendChild(w); });
    });
  }
  function place() { document.querySelectorAll("button.action-button").forEach(function (b) { if (b.id && isGen(b) && b.offsetParent !== null) widget(b); }); split(); }
  document.addEventListener("click", function (ev) {
    var b = ev.target.closest && ev.target.closest("button.action-button"); if (!b || !isGen(b)) return;
    active = widget(b); active.querySelector(".hc-n").textContent = "0"; active.querySelector(".hc-n").classList.remove("hc-warn");
    active.querySelector(".hc-st").textContent = "starting..."; active.querySelector(".hc-stop").disabled = false;
  }, true);
  function onMsg(m) {
    if (m.port) stopAt = { port: m.port, tok: m.tok };
    if (!active) return;
    var n = active.querySelector(".hc-n"); n.textContent = m.n; n.classList.toggle("hc-warn", m.n > 1);
    var s = active.querySelector(".hc-st"), stop = active.querySelector(".hc-stop");
    if (m.state === "running") { s.textContent = "running (" + (m.api || "API") + ")"; stop.disabled = false; }
    else { s.textContent = m.state === "stopped" ? "stopped by you" : m.state === "error" ? "ended with an error" : "finished"; stop.disabled = true; }
  }
  function reg() { Shiny.addCustomMessageHandler("hub-calls", onMsg); }
  if (window.Shiny && Shiny.addCustomMessageHandler) reg(); else if (window.jQuery) window.jQuery(document).one("shiny:connected", reg);
  setInterval(place, 1500);
})();
