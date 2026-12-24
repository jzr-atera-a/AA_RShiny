# Guide: building animated "story" architecture diagrams

These are animated architecture diagrams: packets flow along the links, and blocks build, split, zoom and swap. Captions tell a story. They are made for LinkedIn-style videos and for the Atera Operations Hub (R Shiny first, then the Flutter app).

Read this before building or changing any animated diagram in this project. The aim is motion that **means something**, never decoration.

## 1. The core idea

The diagram stays a correct technical design (components + connections). On top of it sits a **storyboard**: an ordered list of **scenes**.

- Each scene is **one move** from a fixed vocabulary.
- It has **one caption** that says *why* it matters.
- Claude (the model) writes the storyboard as data.
- The **app checks it and plays it**. The model never decides positions, timings or numbers.

Three layers, always in this order of importance:
1. **Truth:** the design's components and links (already validated by the parser).
2. **Story:** scenes that reference those ids and links only.
3. **Motion:** a fixed engine that turns each move into the same consistent animation.

## 2. Meaning rules (non-negotiable)

1. **Packets only travel along links that exist, in their real direction.**
   - A hop with no link is re-routed along the shortest existing path (max 4 hops) or dropped.
   - The notes say which.
   - Reverse travel is only allowed on two-way links (sync / data / uses), shown as a reply.
2. **One constant packet speed** (about 160 px/s at 1×). A longer link takes longer. Never speed up a hop to "look good".
3. **Colour = link type, everywhere.** A dot takes the colour of the link it is on, so a request turning into an event changes colour at that block. Use the same colours as the static diagram (`TD_EDGE_STYLE`):

   | Link type | Colour |
   |---|---|
   | data / sync | #2C3E50 |
   | control | #8E44AD |
   | event / async | #E67E22 |
   | feedback | #C0392B |
   | creates | #1E8449 |

   Always show a small legend of the types that appear.
4. **Build order = the order data reaches the blocks.**
   - Sources (no incoming link) first, then breadth-first along links, ignoring feedback links.
   - A link is drawn only after both of its ends are visible.
5. **Fan-out is real fan-out.** When a packet reaches a block with several outgoing hops in the scene, it splits along all of them. A block already visited in the scene does not emit again, which stops loops.
6. **Arrival is visible.** When a packet reaches a block, the block pulses once (scale 1 → 1.08 → 1, 300 ms). The block is "receiving".
7. **One thing moves at a time.** Each move finishes, then the scene holds so people can read: hold = 900 ms + 55 ms per caption word.
8. **The problem → fix pairing is enforced:**
   - `scale` must follow an `overload` on the same block;
   - `swap` needs the new technology;
   - `drill` needs 2–5 inner parts.
   - If something is missing, the scene falls back to `spotlight`, with a note.
9. **No invented numbers.** Result captions describe the improvement in words unless the user supplied figures. Any figure shown is computed by the app (owner rule for all diagrams).
10. **Same story = same video.** The engine is deterministic: no random positions, no random timing.

## 3. The move vocabulary

| Move | What the viewer sees | Data it needs | Default timing (1×) |
|---|---|---|---|
| build | Blocks drop in (from −24 px, opacity 0 → 1, overshoot ease) in data order, staggered 280 ms; then the links draw themselves (dash-offset) | optional ids (default: all) | 650 ms per block |
| flow | A stream of 3 packets, 350 ms apart, travels the hops; the first carries a label chip (e.g. "order #42"); blocks not involved dim to 35% | path `C1>C3>C5` or ids (all inner links) | length / speed |
| spotlight | Everything else dims to 22%; links between the named blocks stay at full strength | ids | 300 ms fade + hold |
| overload | The block gets a red outline and shakes 3×; packets stream in and **queue** in a small stack beside it; a red tag shows the symptom | one id, flow into it, symptom | about 2.5 s |
| scale | 2–4 copies of the block slide out behind it (stacked cards, +10 px each), with a ×N badge; red fades to normal; the queue drains into the block | same id as the overload, copies | about 1.8 s |
| drill | The camera (viewBox) zooms to the block, others dim; a panel grows from the block and shows its inner parts as chips with arrows, one by one; then it zooms out | one id, 2–5 parts | about 4 s |
| swap | The block flips like a card (scaleX 1 → 0 → 1); its technology line changes; a small "new" tag appears | one id, new technology | 600 ms |
| result | Back to the full view; every link carries one packet in build order (120 ms stagger); the outcome shows as a highlighted second caption line | outcome in words | all packets done + hold |

The story always starts with `build` (the app inserts one if it's missing) and ends with `result`.

Recommended arc (5–8 scenes):
1. **build:** what the parts are.
2. **flow:** a typical request.
3. **spotlight / drill:** the clever part.
4. **overload:** a realistic problem.
5. **scale / swap:** the fix.
6. **result:** the outcome.

## 4. Storyboard data format (what Claude writes)

Plain text blocks, appended after the design's @component / @connection / @step blocks. Every value goes on one line.

```
@scene
order: 3
move: overload
caption: Reranking every chunk slows the answers down
components: C6
flow: C3>C4>C5>C6
packet: user question
detail: p95 latency climbs
```

Field rules:
- `caption`: 12 words or fewer, plain words, says why it matters.
- `components`: the ids the scene is about, comma separated, or N/A.
- `flow`: ids joined with `>`, and only along listed connections.
- `packet`: what one packet carries, or N/A.
- `detail` depends on the move:
  - overload: the symptom;
  - scale: 2, 3 or 4;
  - drill: parts separated by semicolons;
  - swap: the new technology;
  - result: the outcome in words.

If a design has **no scenes**, the app builds a default story:
- build;
- one `flow` per @step, following all the links among that step's components (or a `spotlight` if they aren't linked);
- result.

Prompt text for the model is in `TD_STORY_RULES` / `td_story_block_format()`. To write a story for an existing design, use `generate_td_story_prompt(d, angle)`, which outputs @scene blocks only.

## 5. Validation (app side, before playing)

`td_story_plan(d)` in `R/bns/utils_techdesign_story.R`:
- Unknown move → spotlight (note).
- Unknown ids dropped (note).
- At most 14 scenes.
- Each flow becomes **hops** `{from, to, rev}`, using the rules in section 2.
- The overload target is where the packets arrive.
- Scale copies are clamped to 2–4.
- Drill parts come from `detail`, otherwise from the block's technologies; with fewer than 2, the scene becomes a spotlight.
- Captions are cut to 16 words, with a default caption per move.
- It returns the scenes, notes (shown under the player), the build order and labels.

**Always show the notes.** They tell the user what the app changed and why.

## 6. Engine design (JavaScript, self-contained, no CDN)

It must work offline in saved HTML, in the PDF/PNG export pipeline and in the Flutter WebView. So use plain SVG + JS, with no libraries.

**Stage.** Play on a **clone** of the diagram's SVG inside a story stage. That way hover and the step player on the original are untouched. Restart = re-clone (a clean state every time).

**One clock for everything.**
- Pause, speed (0.125× to 2×) and video recording all drive the same clock.
- Never use setTimeout or CSS animations for story motion. They can't be paused, sped up or recorded frame by frame.

```js
var clock = 0, tw = [];
function tween(ms, fn, ease) { return new Promise(function (res) { tw.push({t0: clock, d: Math.max(1, ms), fn: fn, e: ease || lin, res: res}); }); }
function wait(ms) { return tween(ms, null); }
function tick(dt) { clock += dt; for (var i = tw.length - 1; i >= 0; i--) { var x = tw[i], k = Math.min(1, (clock - x.t0) / x.d);
  if (x.fn) x.fn(x.e(k)); if (k >= 1) { tw.splice(i, 1); x.res(); } } }
// live: requestAnimationFrame -> tick(wallDelta * speed) while playing
// recording: tick(1000 / 30) per frame, then draw the frame (deterministic)
```

**Scenes run as an async loop:** `for (scene) { caption(); await MOVES[move](scene); await wait(hold); }`. A run token cancels an old run on restart.

**State lives in SVG attributes, never CSS classes.**
- Recording serialises the SVG to an image, so only inline attributes survive.
- Wrap each node's children in an inner `<g>` once. The outer `<g>` keeps its `translate(x,y)`.
- Animate the inner `<g>` with a transform *attribute* around the node centre:
  `translate(cx,cy) scale(s) translate(-cx,-cy) translate(dx,dy)`.
- Opacity is an attribute too.

**Packets follow the drawn path exactly.**
- `path.getPointAtLength(k * len)` on the link's own `<path>`; for a reply, use `len * (1 − k)`.
- Duration = len / speed.
- Packets, chips, queues, copies and panels live in an `fx` layer appended last, on top.

**Drawing a link.**
- Set `stroke-dasharray = len` and tween `stroke-dashoffset` from len to 0.
- Remove `marker-end` while drawing, then restore it and the original dash pattern.
- Keep link labels at opacity 0 until the link has been drawn.

**Camera.** Tween the SVG `viewBox` (ease in-out). Keep the aspect ratio of the frame.

**Eases:**
- `easeOutBack` (overshoot) for blocks arriving;
- `easeInOutQuad` for the camera;
- linear for packets (constant speed is the point).

**Captions.**
- Shown in an HTML bar above the stage: scene "3 / 7", the caption in large type, and a second highlighted line for the detail.
- A clickable scene list lets the viewer jump; jumping restarts from that scene, with the full picture visible.

**Reduced motion.** Never autoplay. If `prefers-reduced-motion` is set, show the final state of each scene when it is clicked.

## 7. LinkedIn output

**Frames:**
- "Wide" is 16:9, 1920×1080.
- "LinkedIn 4:5" is 1080×1350 (the usual advice for the feed):
  - a teal title band (#002C3C) at the top;
  - the diagram fitted in the middle;
  - the caption band at the bottom in large type (it must read on a phone, with no sound);
  - a small type legend and the footer "atera-analytics.co.uk".

**Recording.**
- Draw each frame into a canvas: the background, title band, SVG serialised to an `Image`, caption and legend.
- Use `canvas.captureStream(0)` with `requestFrame()` per frame and `MediaRecorder`.
- Pace the frames to wall time at 30 fps so the video length is right.
- Prefer `video/mp4` if `MediaRecorder.isTypeSupported` says yes; otherwise WebM. Tell the user to convert WebM to MP4 if LinkedIn refuses it.

**Length.**
- Aim for 20–45 s.
- Hook in the first 2 s: the first build or an early red overload.
- The last frame should match the first calm full view, so the video loops cleanly.

**Text.**
- At least 28 px in 1080-wide video.
- One caption at a time.
- Sentence case.
- No jargon without a reason.

## 8. Testing checklist (before handing over)

1. **Rules:** run `td_story_plan()` on every seed design (`seed/techdesign/*.txt`) and on a story with deliberate mistakes:
   - an unknown id;
   - a hop with no link;
   - an unknown move;
   - drill with no parts.

   Check the notes.
2. **Round trips:** text → parse → text, and BigQuery row (`extras_json` `{"scenes":[…]}`) → design. Scene count is unchanged.
3. **Frames:** in headless Chrome, step the clock to fixed times (e.g. the end of each scene) and screenshot. Look at every move: nothing overlaps or is clipped, and captions fit.
4. **Determinism:** the same story twice gives identical frames at the same clock time.
5. **Speed and pause:** at 0.125× and 2×, the scene order and the end states are the same.
6. **Recording:** the file length roughly equals the story length; frames show the captions and legend.
7. **Reporting:** be honest. Say what was rendered and looked at, and what was not run (live Claude call, real LinkedIn upload).

## 9. Pitfalls already met

- CSS transforms on the node `<g>` replace its `translate(x,y)`. Always animate an inner group.
- `setTimeout` choreography can't be paused, sped up or recorded. Use the one clock.
- Classes and external CSS are lost when the SVG is serialised to an image. Use inline attributes.
- Without per-step fan-out, a step like "written to the vector, keyword and document stores" shows only one store receiving data, which is wrong.
- Random jitter or a "random movement" style looks busy and tells nothing. Every motion must map to a move in section 3.
- Don't put titles or long prose inside the SVG. Captions belong in the caption band.

## 10. Where it lives (R app; status)

| File | Status |
|---|---|
| `R/bns/utils_techdesign_parse.R` | Done: `@scene` blocks (`TD_BLOCK_KEYS$scene`, `TD_COLS$scenes`), round trip through text and `extras_json`. |
| `R/bns/utils_techdesign_story.R` | Done: moves, rules, default story, plan/validation, prompts, `parse_td_story()`. Loaded via `BNS_FILES` in `R/suite_bns.R`. |
| `R/bns/utils_techdesign_catalog.R` | Done: new designs ask Claude for @scene blocks. |
| Fan-out in default flows | Pending: follow all inner links of a step. |
| Story player JS | Pending: section 6. |
| Story section in `render_techdesign()` | Pending: controls Play / Pause / Restart / Speed / Frame (Wide, LinkedIn 4:5) / Record video, the scene list and the notes. |
| "Write story with Claude" button | Pending: in Technical Designs actions; updates the editor text so Save keeps the scenes. |
| Tests in section 8; version 1.4.31 | Pending |
| Flutter port | Only when the owner asks: same JS in the WebView renderer, same @scene format in prompts.json. |
