// code_trace.js — 13.0 line-by-line code walk-through for the LeetCode 150 solutions.
// Message "lc-trace" {id, group, code, trace, lines, out, example}. A trace event is
// [line, frameId, depth, functionName, {changed variables}, returnValue?]. Players in the same group share Play.
(function () {
  var players = {};
  function esc(s) { return String(s).replace(/[&<>]/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;" }[c]; }); }

  function build(m) {
    var el = document.getElementById(m.id); if (!el) return;
    var old = players[m.id]; if (old && old.timer) clearInterval(old.timer);
    var lines = m.code.replace(/\n$/, "").split("\n");
    var P = { m: m, el: el, i: 0, timer: null, n: (m.trace || []).length, group: m.group };
    players[m.id] = P;
    el.innerHTML =
      '<div class="ct-bar">' +
        '<button type="button" class="ct-btn" data-a="first" title="Start">⏮</button>' +
        '<button type="button" class="ct-btn" data-a="prev" title="Previous line">◀</button>' +
        '<button type="button" class="ct-btn ct-play" data-a="play" title="Play / pause (both players)">▶</button>' +
        '<button type="button" class="ct-btn" data-a="next" title="Next line">▶|</button>' +
        '<input type="range" class="ct-range" min="0" max="' + Math.max(0, P.n - 1) + '" value="0">' +
        '<select class="ct-speed" title="Speed"><option value="900">slow</option><option value="450" selected>normal</option><option value="160">fast</option></select>' +
        '<span class="ct-count"></span></div>' +
      '<div class="ct-body"><pre class="ct-code">' + lines.map(function (l, k) {
        return '<div class="ct-line" data-l="' + (k + 1) + '"><span class="ct-no">' + (k + 1) + '</span>' + (esc(l) || " ") + '</div>'; }).join("") + '</pre>' +
      '<div class="ct-side"><div class="ct-h">Call stack</div><div class="ct-stack"></div>' +
      '<div class="ct-h">Variables in this call</div><table class="ct-vars"></table>' +
      '<div class="ct-h">Example 1</div><div class="ct-in"><code>' + esc(m.example || "") + '</code></div>' +
      '<div class="ct-h">Result</div><div class="ct-out"><code>' + esc(m.out || "") + '</code></div></div></div>' +
      '<div class="ct-note">' + (m.lines > P.n ? 'Executed ' + m.lines.toLocaleString() + ' lines; showing ' + P.n + ' evenly spaced steps (variable changes in between are folded in).' : 'Executed ' + (m.lines || P.n) + ' lines on example 1.') + '</div>';
    el.querySelector(".ct-range").addEventListener("input", function (e) { stop(P); go(P, +e.target.value); });
    el.querySelectorAll(".ct-btn").forEach(function (b) {
      b.addEventListener("click", function () {
        var a = b.getAttribute("data-a");
        if (a === "first") { stop(P); go(P, 0); }
        else if (a === "prev") { stop(P); go(P, P.i - 1); }
        else if (a === "next") { stop(P); go(P, P.i + 1); }
        else { var playing = !!P.timer; groupOf(P).forEach(function (q) { playing ? stop(q) : play(q); }); }
      });
    });
    el.querySelector(".ct-speed").addEventListener("change", function () { if (P.timer) { stop(P); play(P); } });
    go(P, 0);
  }

  function groupOf(P) { var out = []; for (var k in players) if (players[k].group === P.group && document.getElementById(k)) out.push(players[k]); return out; }
  function stop(P) { if (P.timer) clearInterval(P.timer); P.timer = null; var b = P.el.querySelector(".ct-play"); if (b) b.textContent = "▶"; }
  function play(P) {
    if (P.i >= P.n - 1) go(P, 0);
    var ms = +P.el.querySelector(".ct-speed").value;
    P.timer = setInterval(function () { if (P.i >= P.n - 1) { stop(P); return; } go(P, P.i + 1); }, ms);
    P.el.querySelector(".ct-play").textContent = "⏸";
  }

  function go(P, i) {
    var tr = P.m.trace || []; if (!tr.length) return;
    i = Math.max(0, Math.min(tr.length - 1, i)); P.i = i;
    // rebuild variables of every frame up to step i
    var vars = {}, fn = {}, depth = {}, changed = {};
    for (var k = 0; k <= i; k++) {
      var ev = tr[k], f = ev[1]; vars[f] = vars[f] || {}; fn[f] = ev[3]; depth[f] = ev[2];
      for (var v in ev[4]) { vars[f][v] = ev[4][v]; if (k === i) changed[v] = 1; }
    }
    var cur = tr[i], fid = cur[1];
    P.el.querySelectorAll(".ct-line.on").forEach(function (d) { d.classList.remove("on"); });
    var line = P.el.querySelector('.ct-line[data-l="' + cur[0] + '"]');
    if (line) { line.classList.add("on"); var box = P.el.querySelector(".ct-code"); var top = line.offsetTop - box.clientHeight / 2; if (top < 0) top = 0; box.scrollTop = top; }
    // call stack: frames seen so far whose depth chain leads to the current one (approximation: last frame per depth)
    var byDepth = {};
    for (var k2 = 0; k2 <= i; k2++) { var e2 = tr[k2]; byDepth[e2[2]] = e2[3]; for (var d in byDepth) if (+d > e2[2]) delete byDepth[d]; }
    var stack = Object.keys(byDepth).sort(function (a, b) { return a - b; }).map(function (d) { return '<span class="ct-frame' + (+d === cur[2] ? " cur" : "") + '">' + esc(byDepth[d]) + "()</span>"; });
    P.el.querySelector(".ct-stack").innerHTML = stack.join('<span class="ct-arrow">›</span>') + (cur.length > 5 ? ' <span class="ct-ret">returns ' + esc(cur[5]) + "</span>" : "");
    var rows = Object.keys(vars[fid] || {}).map(function (v) {
      return '<tr class="' + (changed[v] ? "chg" : "") + '"><td>' + esc(v) + "</td><td><code>" + esc(vars[fid][v]) + "</code></td></tr>"; });
    P.el.querySelector(".ct-vars").innerHTML = rows.join("") || '<tr><td colspan="2" class="ct-empty">no local variables yet</td></tr>';
    P.el.querySelector(".ct-range").value = i;
    P.el.querySelector(".ct-count").textContent = "step " + (i + 1) + " / " + tr.length + " · line " + cur[0];
  }

  Shiny.addCustomMessageHandler("lc-trace", function (m) { setTimeout(function () { build(m); }, 30); });
})();
