# Atera Operations Hub (R Shiny) – code review

Version reviewed: **1.4.60** (`APP_VERSION` in `R/app_extras.R`), 556 files.
Focus: the diagram pipeline (generation, parsing, rendering, Story mode, saving and video), plus a security and robustness sweep of the whole app.
Date: 26 December 2026.

## How it was checked

| Check | Result |
|---|---|
| Your own tests (`tests/hub/test_*.R`, 18 scripts) | **18 / 18 pass.** `test_1446.R` needs shinyWidgets; it passed once a stand-in package was installed. |
| Full app start (`shiny::runApp`) | Starts cleanly: 219 modules loaded, no errors or warnings in the log. Stand-ins were used for shinyWidgets, bigrquery and readtext, because CRAN is blocked from the review machine. |
| Story validator (`td_story_plan`) on all 12 seeds, plus a story with deliberate mistakes (guide §8.1) | Runs on all seeds; gaps listed in finding 4. |
| Round trips: text → parse → text, and BigQuery row (`extras_json`) → design (guide §8.2) | Scenes unchanged, including commas, pipes and quotes. |
| Frames in headless Chromium, clock stepped to fixed times (guide §8.3) | 14 frames looked at, covering every move; drawing quality is good. |
| Determinism: two fresh page loads, same clock times (guide §8.4) | Identical at all 14 frames. |
| Recording (guide §8.6) | Correct on an idle machine (24.2 s story → 25.6 s H.264 MP4, 1920×1080, 30 fps). **Wrong on a busy machine**: see finding 2. |
| HTML injection: a payload put into every text field of all 98 diagram fixtures, plus a Technical Design | 97 of 98 escape correctly; Technical Designs escape correctly. **4 places leak**: finding 3. |
| SQL building, shell calls, committed secrets, file and folder names | Mostly sound; findings 5–6 and 11. |

Not checked: real Claude, BigQuery, Google Drive or LinkedIn calls; Windows; the Android app.

---

## Findings, most important first

### 1. Story mode leaks an animation loop every time a design is drawn — *important*
`R/bns/utils_techdesign_story.R`, lines 244–245:

```js
function loop(ts) { if (playing && !recording) tick(...); last = ts; requestAnimationFrame(loop); }
requestAnimationFrame(loop);
```

The loop starts as soon as the design is drawn, whether or not anyone presses Play, and nothing stops it, not even when the drawing is replaced. In the running app, animation-frame requests per second went from **5** before drawing, to **59** after one Re-Parse & Draw, to **336** after six. Each loop also keeps its old drawing alive in memory. Over a working session the browser gets steadily slower, and battery use on laptops rises.

The main engine (`www/js/hub_anim.js`, line 58) already handles this properly: it drops roots that are no longer on the page and stops when idle.

**Fix:** start the loop only on Play and stop it when the story ends or is paused. In each frame, check `root.isConnected` and exit for good if it is false. Or move the Story player onto the HubAnim clock, so there is one engine.

### 2. A recorded video's speed depends on how busy the computer is — *important*
Both recorders (Story mode, `record()` in the same file, and `www/js/hub_anim.js` `record()`) advance the story by a fixed 1/30 s per frame, then sleep until the next frame is due. When drawing a frame takes longer than 33 ms, frames arrive late, but each still holds only 1/30 s of story. Measured here: the same 24.2 s story gave a **25.6 s** video on an idle page and a **48.5 s** video on a busy page, which plays at half speed. The guide's check "the file length roughly equals the story length" fails on slower PCs and on large designs; HubAnim's foreignObject frames are slower still.

**Fix (recommended):** make the video from frames, not in real time. Step the clock 1/30 s, draw, and take a PNG. Send the frames to R and encode them with the `av` package, which the app already loads (`av::av_encode_video(frames, framerate = 30)`). The video is then always the right length and identical every time. An alternative in the browser is WebCodecs `VideoEncoder` with explicit timestamps, plus an MP4 muxer.

### 3. Four drawings put Claude's text into the page without escaping — *important*
A payload put into every text field of every fixture came through unescaped in four places, all in `R/bns/utils_render_v4s.R`:

| Diagram | Field | Where |
|---|---|---|
| Check Sheet (v4) | period names (`items_packed` / header cells) | `rv4s_check`: `paste(vapply(per, th, ""))` — `per` is not escaped, although the footnote escapes it |
| SMED (v4) | `unit_label` | table headers `c("#", "Activity", "Before", unit, ...)` |
| Chaku-Chaku (v4) | `unit_label` | the "Operator loop … " line (around line 336) and the table headers (around line 338) |
| Spaghetti diagram | `unit_label` | same pattern |

The root cause is that `rv3_table()` (`R/bns/utils_render_v3.R`, line 67) inserts header and cell text as raw HTML, so every caller must escape, and three don't. The text comes from Claude, and Claude's research reads web pages, so a crafted page can get markup into a diagram. Script then runs in the app's own page, which can press buttons, and in every saved HTML file.

**Fix:** escape once, at the point the value is read (`unit <- rv4_e(rv3_tf(df, "unit_label"))`, and `vapply(per, function(x) th(rv4_e(x)), "")`). Better still, make `rv3_table()` escape headers by default, with an explicit opt-out for the few headers that are meant to hold markup. Add the payload probe below to your tests.

### 4. Story validator: gaps against the guide's rules — *important as a group*
Found by running the validator on a story with deliberate mistakes (`R/bns/utils_techdesign_story.R`, `td_story_plan`):

| Guide rule | What the app does now |
|---|---|
| §2.8 `scale` must follow an `overload` on the same block | **Not checked.** A scale with no overload before it plays, and shows copies with no queue to drain. It should fall back to a spotlight, with a note. |
| §3 overload needs "one id, flow into it" | With one id and no `flow`, the overload plays with **no packets** and no note. Use the block's incoming links as the flow, or fall back to a spotlight with a note. |
| §5 "always show the notes" | A `flow` with nothing to animate plays as an empty scene with no note. Copies clamped from 9 to 4 get no note, and neither does the 14-scene cap. |
| §3 "the story always … ends with `result`" | A build scene is added at the start, but a result is never added at the end. |
| Notes refer to the right scene | When a build is added at the start, every note's scene number is one too low ("Scene 6: swap…" is played as scene 7). Number the notes after inserting. |
| §6 reduced motion | No `prefers-reduced-motion` handling in the Story player. |
| §7 length 20–45 s | Nothing limits the length. The default story built from steps gives 10 scenes and **61.6 s** for RAG, and the same for the other 8-step seeds; a 7-scene written story ran 50 s. Cap the default story at 6–8 scenes (merge steps), and warn when a plan's estimated length is over 45 s; the app can compute it from link lengths and hold times. |
| §2 / §3 small timings | Flow dims other blocks to 22% (guide: 35%). Overload shakes 6 times (guide: 3). The video legend and footer are 18–23 px (guide: at least 28 px in 1080-wide video). |

Seen in the frames:
- The "new: …" tag from a swap stays on screen until the end, including in the result scene.
- The red overload tag is drawn over the link label above the block.

### 5. The SMTP "Test connection" passes with a wrong password — *important*
`R/api_manager.R`, `smtp_test_connection` (around line 1060):

```r
ok <- any(grepl("250|220|AUTH", result, ignore.case = TRUE))
```

A mail server sends `220` and `250-AUTH …` in its greeting, before it checks the password. So the test reports success even when the sign-in is refused (`535`). It also always uses `smtps://`, so port 587 (STARTTLS) can never pass.

**Fix:** use curl's exit status (`attr(out, "status")` is 0 only after a successful login), or look for `235` (authentication successful). Pick the scheme from the port, as `send` already does.

### 6. Dead email code with an unsafe shell command — *medium (no caller today)*
In `R/dpet/utils_api.R`:
- `send_email_via_curl` (around lines 1748–1805) builds a shell command with `sprintf` and single quotes around the password and the recipients, and runs it with `system()`. A quote in any value breaks the command or injects into it. Its curl syntax (`--smtps://host:port`) is also invalid, so it could never have worked.
- `test_gantt_smtp_connection` and `test_contacts_smtp_connection` ignore curl's result and always report success.

Nothing calls any of these three (the app uses `R/api_manager.R`), but they are loaded into the DPET environment and are easy to wire up by mistake. **Delete them**, or route them through the `system2` sender in `R/api_manager.R`.

### 7. Saving, maths and some diagrams depend on CDNs, with no integrity check — *medium*
`html2canvas` (every PNG, PDF and PowerPoint save), `jspdf`, `pptxgenjs`, `MathJax`, `d3`, `d3-sankey`, `cytoscape` and `mermaid` are loaded from cdnjs or jsdelivr (`R/suite_bns.R`, `www/js/bos_save.js`, `R/utils_diagram_export.R`, `R/utils_std_save.R`). None has an `integrity=` attribute. Offline, or on a network that blocks the CDN, saving fails. On the review machine the CDNs were blocked and the save libraries did not load. A compromised CDN file would also run inside the app.

The guide requires the Story engine to work offline, and it does; the save pipeline does not. **Fix:** put these files in `www/vendor/` (as `www/ga/vendor/` already does for jspdf), or at least add SRI `integrity` hashes with `crossorigin="anonymous"`.

### 8. The Stop button: a re-entrancy risk, and it works only on the same computer — *medium, partly unverified*
`R/hub_progress.R`, `hub_req_begin`: the curl progress callback calls `later::run_now(0)` so that the local Stop listener can answer. That runs any pending `later` callbacks, which can include Shiny's own work for other inputs, in the middle of an observer that is waiting on Claude. I did not reproduce a failure, but it is the kind of re-entrancy that produces rare, hard-to-trace errors.

Also, the browser sends Stop to `http://127.0.0.1:<port>`. If the app is ever run on a server or in a container, the browser's 127.0.0.1 is the user's own machine, and Stop silently does nothing.

**Fix:** run the Claude request in a `future` (the app already loads `future` and `promises`), and cancel it with a flag set by a normal Shiny input. That removes both the listener and `run_now`.

### 9. The README describes version 1.4.10; the code is 1.4.60 — *medium (documentation)*
Fifty versions are documented only in the in-app `WHATS_NEW` list, including:
- Story mode and Write story with Claude (1.4.31),
- Record video (1.4.45),
- the one-call rule and the Stop button (1.4.53–1.4.54),
- the quality index (1.4.58),
- the redrawn diagrams (1.4.59).

The README's first paragraph also states version 1.4.10. Generate a "Changes" section from `WHATS_NEW` so the two cannot drift apart.

### 10. Story mode has no tests — *medium*
The test hooks `__tdsSeek` and `__tdsFrame` exist, but nothing calls them, and none of the 12 seed designs carries a storyboard. Every item in guide §8 had to be done by hand for this review. Suggested additions:
- `tests/hub/test_story.R`: the broken-story cases in finding 4, the round trips, and the notes' numbering.
- A Playwright script, like the ones used for this review: frames at the end of each scene, two-run determinism, and recording length on a busy page.
- One written storyboard per seed design, so the examples show the problem → fix arc rather than eight flows in a row.

### 11. Smaller items — *nits*
- `content_safe_name()` (`R/hub_content.R`, line 643): a name made only of dots becomes empty, and Windows reserved names (`CON`, `AUX`, `NUL`, `COM1` …) are not handled, so a save under such a title fails on Windows. Traversal attempts such as `../../x` are made harmless.
- `R/api_manager.R`, line 32: `safe_sql_escape` does not turn line breaks into `\n`, unlike the two other copies, so a value with a line break breaks the query. Keep one shared helper.
- Write story with Claude calls Claude without the progress bar, the "API calls this request" count or the Stop button that every other Claude call has.
- When a numeric field holds text, `hub_chart` fails ("missing value where TRUE/FALSE needed", "invalid 'times' argument" for Economic Profit Mobility, Gage R&R, Histogram, Pareto, Process Capability, Product Lifecycle and Trend to Commoditization). The error is caught, but the chart silently disappears. Say which field was not a number.
- `run()` in the Story player swallows every error (`function() {}`). If a move throws, the button stays on "Pause" for ever. Log the error and reset the button.

---

## What is in good shape
- **The Story engine follows the guide closely:**
  - one clock drives pause, speed and recording;
  - state is kept in attributes and the stage is a fresh clone each play;
  - packets follow the real path at one constant speed, in the colour of their link type;
  - packets split where the design fans out, and replies travel only on two-way links;
  - blocks appear in data order and links are drawn only once both ends are visible;
  - the camera frames the blocks each scene is about;
  - recording produces H.264 MP4 at 1080p when nothing else is running.
- **Text is escaped** almost everywhere. Technical Designs escape in R and again in the hover panel, and data is passed to scripts as JSON with `</` escaped.
- **SQL values are escaped** consistently with BigQuery's backslash rules.
- **No real keys** are in the archive; the credential files are examples.
- **Path tricks in folder names are made harmless.**
- **The test suite is broad** (18 scripts and 98 diagram fixtures), and the app starts cleanly with 219 modules.

## The injection probe used (for your tests)
```r
PAY <- "<img src=x onerror=alert(1)>"
# for each fixture and each text field: prefix the value with PAY, parse, render,
# remove <script> blocks, then expect_false(grepl("<img src=x onerror", html, fixed = TRUE))
```
