# Matresa Maternal Health Intelligence — v3.4.0

An R Shiny prototype for the perinatal mental health prediction work. It does
two jobs: it shows where the programme actually stands, and it proves the
analysis pipeline end to end on simulated data so that the first week with real
records is spent reading results rather than debugging.

**Every cohort figure in this app is simulated.** The only non-simulated numbers
are the extract findings on the Data Readiness tab and the published prevalence
figures on the Continuity Gap tab, and both say so where they appear.

---

## What changed in v3.4.0

### Flat colour, and the gradients that were tearing the app in half

The v3.3.0 build still looked wrong on screen, and the reason was gradients.
The old theme used dark-on-dark gradients; the palette sweep mapped one stop to
cream and the other to deep teal, so panels ran **cream at the top left to deep
teal at the bottom right** and the text dissolved halfway across. `.slide-panel`
— the main reading surface on every tab — was one of them.

All gradients are now gone. Every surface is flat colour:

| Surface | Was | Now |
|---|---|---|
| `.slide-panel` (reading surface) | cream → deep teal | flat `#FFFFFF`, ink text |
| `.sidebar`, `.book-header`, `.logo` | cream → deep teal | flat `#224B4D` |
| `.box` | deep teal with a 2px coral outline | white card, quiet `#E3DACB` rule |
| Cards, fields, buttons, pills | two-stop fades | one colour each |

51 gradients flattened. A test now fails the build if `linear-gradient` or
`radial-gradient` appears anywhere in the app.

### The audit that was missing

v3.3.0 checked colour pairs that were set **together** in one rule. That never
looks at a heading inside a panel, which is exactly where the damage was. The
audit is now **descendant-aware**: every rule that sets a colour is scored
against the nearest ancestor that sets a background. It found 17 more failures:

- sidebar links in **ink on deep teal** (1.09:1)
- `.book-header .author` muted grey **on the teal band** (1.86:1)
- `table.dataTable thead th` **white on a white table** (1.00:1)
- white on coral in the active submenu and the scene chips (2.94:1)
- the amber, green and red semantic tones, all tuned for a dark ground and
  landing at 3.4–4.3:1 on cream. Each is used as text *and* as a badge ground,
  so each moved to a single darker value that clears 4.5:1 both ways:
  `#B5721A→#9A5F12`, `#2E7D64→#276B55`, `#D15B40→#B23B22`.

That audit now runs as a test, so a panel can no longer fade its own text away.

### Seen, not assumed

The previous two rounds were signed off on hex values alone, and both were
wrong on screen. This one was rendered: the stylesheet was run over
representative markup through WeasyPrint and looked at, and the diagrams were
rasterised and looked at. The remaining stale token names were cleaned up too
(`--ds-navy: #FDFAF4` and `--ds-purple` no longer describe what they hold;
they are now `--ds-cream`, `--ds-action` and friends).

---

## What changed in v3.3.0

### 1. A light theme on the reference palette

The previous build was dark, and dark is the wrong register for a maternity and
early-motherhood service: it read as sombre however warm the accents were. The
reference board you sent is a **light** scheme, so the app is now light.

The colours are sampled from the image rather than eyeballed — the board was
quantised and the swatch band read directly:

| Role | Hex | From the board |
|---|---|---|
| Page ground | `#FDFAF4` | the cream card |
| Structure (header, sidebar, bands) | `#224B4D` | the hero block |
| Deepest (code, footers) | `#1B3A3C` | the dark swatch |
| Accent | `#EE7159` | the coral swatch |
| Highlight | `#FF8849` | the orange swatch |
| Soft | `#B0D4CC` | the mint swatch |
| Ink | `#22403E` | — |

Cards are white on cream, structure is deep teal, coral carries emphasis and is
no longer sprayed on every border. 613 colour substitutions across the app.

### 2. The contrast audit, and what it caught

Inverting a dark theme is the exact change that leaves white text on white
cards, so this was checked rather than assumed. Every place that sets a
background and a colour together was scored against WCAG, and so was every
band/child pair in the video frame. It found:

- **27 white headings and labels** in the R modules now sitting on light cards,
  including `tags$h4(style = "color:#fff")` on the staged-delivery panel.
- `.st-cap` and `.st-title` — the story caption and title — **white on white**.
- A **white field with white text**: `.form-control` set both.
- `pre` and `.logic-block` kept their dark ground, so their text had to stay
  light; the sweep had darkened it to near-invisible.
- The muted-text ramp was tuned for a dark ground and came out at **3.1–4.1:1**
  on cream. It was darkened to a single tone that clears 4.5:1 everywhere.
- A **white veil inside the deep-teal sidebar**, where submenus needed to go
  darker, not lighter.

The audit is now part of the suite: `Text on the frame bands stays readable`
fails the build if any of those pairs drops below 4.5:1.

### 3. The earlier sweep had missed every colour written as rgba()

The v3.2.0 note claimed no old colours remained. That test only matched hex, and
the old corporate blue, navy, purple and greens were still present written as
`rgba(74,144,226,…)`, `rgba(10,17,40,…)`, `rgba(118,75,162,…)` and others — 137
of them, including the plot gridlines. They are gone, and the test is now a
**whitelist**: any rgba() colour outside the approved palette fails the build,
which is the check that would have caught this the first time.

### 4. The play button over the video is gone

A translucent disc sat in the middle of every diagram, covered the picture and
never faded — and once the theme went light its background had become fully
opaque, so it would have hidden the diagram completely. It is removed from all
three layers (markup, engine, stylesheet). Playback is driven only by the
controls under the stage: Play / Pause / Replay, Restart, the speed slider, the
frame selector and Record. The scene count and running time moved into the line
under the title. A test asserts no overlay returns and that playback is still
reachable from the controls alone.

### 5. Edge labels sat off their curves and overprinted each other

Labels were placed at the midpoint of the *straight line* between two nodes. For
a back edge or a same-layer bow that is nowhere near the curve, so "re-run" and
"spans" floated in empty space, and on the prediction pipeline "scores" and
"correct" printed on top of each other as `scoorreesct`. Labels are now placed
at the midpoint of the cubic actually drawn, then lifted clear of any node box
they land on and off each other.

---

## What changed in v3.2.0

### 1. The LinkedIn frame now actually changes the frame

Choosing **LinkedIn 4:5** previously did nothing visible, and the fix was not in
the recorder. A wide diagram letterboxed into a portrait canvas is still a wide
diagram: a thin strip across the middle with empty space above and below.

Three changes, following the approach in the CoreX app:

- **Two layouts per diagram.** `story_layout(design, dir)` now builds `"h"`
  (left to right, for App view and 16:9) and `"v"` (top to bottom, wrapping at
  two across, for 4:5). Both are rendered and travel with the payload, so
  changing frame **swaps the diagram for the one that suits the shape** rather
  than cropping it.
- **The frame reshapes the live preview.** The stage sits inside a `.st-frame`
  wrapper carrying a title band, the diagram, a caption band and a footer, given
  a real `aspect-ratio`. Type inside it is sized in `cqw`, so it scales with the
  frame, and the 4:5 frame gets proportionally larger text — it has to read on a
  phone with the sound off.
- **What you see is what gets recorded.** The recorder paints the same bands,
  from the same colours, at the same proportions. The selector now offers
  App view / Wide 16:9 / LinkedIn 4:5, and recording from App view switches to
  Wide rather than exporting a bare stage.

| | Before | After |
|---|---|---|
| redaction route | 1344×338 either way | 1344×338 wide, **516×710** portrait |
| intelligence layer | 792×518 | 792×518 wide, **516×614** portrait |
| prediction pipeline | 1344×230 | 1344×230 wide, **516×518** portrait |
| programme flow | 1344×242 | 1344×242 wide, **240×614** portrait |

### 2. A warmer palette

The app was cold corporate navy, which is wrong for a maternity and
early-motherhood service. The base is now a **warm plum-charcoal** with
**sage-teal**, **honey** and **dusty-mauve** accents — charming and warm without
resorting to pink.

| Role | Was | Now |
|---|---|---|
| Base surface | `#0A1128` navy | `#FDFAF4` warm plum-charcoal |
| Cards | `#16284D` / `#23386A` | `#FFFFFF` / `#F5EFE6` |
| Primary accent | `#4A90E2` corporate blue | `#EE7159` sage teal |
| Accent light | `#7EC8E3` | `#2E6F66` soft mint |
| Secondary | `#667EEA` indigo | `#D96A28` dusty mauve |
| Highlight | `#F39C12` | `#B5721A` honey |
| Body text | `#E0E7FF` cold white | `#22403E` warm off-white |
| Danger | `#C0392B` | `#C4452C` warm clay |
| Success | `#27AE60` | `#2E7D64` eucalyptus |

566 colour substitutions across 21 files, including the diagram link palette and
the recorder's band colours. Contrast was checked on the pairs that carry text:
`#22403E` and `#55736E` on `#FDFAF4` are both well clear, `#7D948F` is about
7:1, and `#94A8A3` about 5:1 — fine for captions, and never used for body copy.

### Three bugs found while building

- **A cycle flattened the layering.** Capping the longest-path relaxation stopped
  a cycle running away, but every node round the loop kept raising every other
  until they all pinned to the cap: `programme_flow` collapsed to a single
  column of six. Back edges are now removed by DFS before layering, so what
  remains is a DAG. That design went from 1 layer to 6.
- **A test was clobbering a global.** `names(STATUS_COLOURS <- c(...))` assigned
  inside `names()`, replacing the real palette with a vector of `1`s for every
  later check in the file. Found by the new palette test.
- A bad slice while editing the recorder inserted a block between every
  character of the file. Rebuilt from the previous archive and redone with
  anchor assertions, which is why the edits above are written as single-match
  substitutions.

---

## What changed in v3.1.0 — animated story diagrams

Every diagram in the app is now also a story: a correct static picture that
plays an animated sequence when you click it. Built to the project guide
*"building animated story architecture diagrams"*.

**The animation is optional, always.** Nothing autoplays. Each diagram renders
as a correct static picture and stays that way until the viewer clicks it —
both the accessibility position the guide asks for and the right default for a
page someone opened to read. Speed is a four-step slider: 0.25×, 0.5×, 1×, 2×.

### Where the players are

| Diagram | Story | Lives in |
|---|---|---|
| Redaction route | A diary entry crosses all seven layers; then every record queues on one model call | **Story Diagrams**, and Redaction Programme → Route & Objectives |
| Intelligence layer | Five signals converge on one record, then fan out; three of the five are not collected yet | **Story Diagrams**, and Monitor → Intelligence Layer |
| Prediction pipeline | One woman through the pipeline; the flow stops at the prediction time on purpose | **Story Diagrams**, and Model Lab → Risk Model |
| Programme flow | Where the loop stops today: the gap register never becomes a change request | **Story Diagrams**, and Readiness → Governance Gate |
| Data readiness | One account from extract to analysis table; orphan rows branch off and never arrive | **Story Diagrams**, and Readiness → Data Readiness |

The **Story Diagrams** module also carries a "How it works" tab documenting the
three layers, the eight-move vocabulary, the nine meaning rules and the eleven
validation repairs.

### The three layers

1. **Truth** — components and links, validated before anything animates.
2. **Story** — scenes referencing those ids and links only, written as data.
3. **Motion** — a fixed engine turning each move into the same animation.

No scene may choose a position, a duration or a number. That is the owner rule
applied to animation: every figure a viewer sees is one the app computed.

### What the engine enforces

- **Packets only travel links that exist, in their real direction.** A hop with
  no link is re-routed along the shortest path within four hops, or dropped —
  and the notes say which. Reverse travel only on two-way links, shown as a reply.
- **One constant speed** (160 px/s at 1×). A longer link takes longer.
- **Colour is link type**, with a legend of only the types that appear.
- **Build order is data order**; a link draws only once both ends are visible.
- **Problem and fix are paired**: `scale` must follow an `overload` on the same
  block, `swap` needs the new technology, `drill` needs 2–5 parts. Anything
  missing falls back to `spotlight`, with a note.
- **The planner repairs rather than fails**, and the notes are always shown.

### Engine notes (`www/js/story_player.js`, no dependencies)

- **One clock** drives pause, speed and recording. No `setTimeout`, no CSS
  animation anywhere in the motion path — neither can be paused or stepped.
- **State lives in SVG attributes.** Recording serialises the SVG to an image
  and classes do not survive that.
- **The inner group moves.** Each node is centred on its own origin, so the
  inner transform is a plain `scale()` and the outer `translate(x,y)` is safe.
- **Restart re-clones** from a pristine template, which is what makes the same
  story produce the same frames.
- Recording awaits `img.decode()` per frame, uses inline system fonts, and
  fetches nothing — the three things that otherwise produce blank frames,
  wrong fonts or a tainted canvas.

### Four bugs found while building

- A design with a **cycle** made the longest-path relaxation run away:
  `programme_flow` came out 10,176 px wide. The layer value is now capped as
  well as the iteration count.
- **Long chains** rendered as unreadable strips (1,896 × 230). Layers past the
  fifth now wrap onto a second band; reading order is unchanged.
- `story_design()` **crashed on a design with no connections** — assigning a
  scalar default to a column of a zero-row frame throws.
- The build order put the **outcome before the predictors** in the prediction
  pipeline, because it had no incoming link. Added the link that was missing
  from the truth layer.

---

## What changed in v3.0.0

A review of v2.1.0 found three gaps, all of the same kind: **the app described
things it never did.**

| Gap found | What was added |
|---|---|
| The seven-step redaction route was drawn as a diagram and never run | **Redaction Lab** — layers 3, 4, 6 and 7 implemented as real code and run against ~326 labelled identifiers, scored against the I2 pass marks |
| The app asserted that 80 women cannot support a model, but never fitted one | **Model Lab** — a fitted logistic regression with bootstrap-corrected discrimination, a leakage demonstration, a sample-size sweep and trajectory class recovery |
| Nothing could leave the app: zero download handlers, DT declared but barely used | **Exports** — twelve CSV downloads and a reproducible run record; DT with search and sort on the long tables |

### Redaction Lab

**Four of the seven layers are production code already.** `known_value_layer()`,
`pattern_layer()`, the layer-6 recheck and the layer-7 fail-closed rule all run
here against labelled data and can be lifted into the pipeline unchanged. Only
layer 5 is simulated, because Bedrock access does not exist yet (issue I5): it
draws from a per-class recall assumption rather than calling a model.

The result that should change the plan: **the deterministic layers catch about
90% of identifiers before the model is called at all.** The rules can therefore
be written, tested and signed off in the first week of January without waiting
on Bedrock, and the model layer becomes a smaller, better-defined piece of work.

The lab also runs the model comparison the route plan schedules for 12–16
January. On the built-in assumptions, Opus 5.5 passes the pass marks and Sonnet
5.5 does not. **Those recall figures are assumptions, not measurements** — the
tab says so in a blocker note, and they should be replaced with measured values
once Bedrock access exists.

### Model Lab

Apparent performance is scored against bootstrap-corrected performance by
Harrell's method. At the confirmed cohort the two are far apart; by n = 1000 they
have converged. That is the app's central claim, now demonstrated rather than
asserted. Alongside it:

- **Calibration**, which usually collapses at pilot scale: predictions pile up
  near 0 and 1, and whole groups contain no events. The tab names that as
  separation rather than calibration.
- **Leakage**, run as the same cohort and model with one rule changed. The panel
  is honest that the inflation in this simulation is modest because the written-in
  signal is strong — the transferable point is that the leak is undetectable from
  the model's own output.
- **Trajectory recovery** by k-means against the true classes, scored with the
  adjusted Rand index, with a caution that the simulated classes are cleanly
  separated and real ones are not, so the figure is an upper bound.

No modelling package was added. `glm()`, `kmeans()` and the base distributions
are enough, and a dependency in a feasibility prototype is a cost with no return.

### Two bugs found while building

- A regex character class written `([.\\|()\[\]{}^$*+?])` fails to compile under
  TRE: the braces are read as an interval. Replaced with an `escape_regex()`
  helper using the POSIX-safe ordering, with a test.
- The first corpus produced 196 labelled identifiers where issue I10 asks for
  about 300. The default is now 200 records, giving 326, and a test asserts the
  floor.

---

## What changed in v2.1.0

Added the **Redaction Programme** module, from the advisory paper of 22 December
2026. It is the first group in the sidebar, because the redaction gate sits in
front of using free text as a predictor.

| Subtab | Contents |
|---|---|
| **Route & Objectives** | The four roles and who holds them; six feedback points on the work so far; six objectives each with how it is measured; the seven-step route; model, region and logging settings; how the redaction links to the prediction work |
| **Route Plan** | The January-to-March Gantt with the two governing milestones; the same plan as a step table with a "done when" test for each step; a second Gantt putting the ten programme workstreams on the same calendar |
| **Issues & Risks** | The twelve issues, with the four that block live text marked; a deadline chart; the risk matrix drawn cell-for-cell as the paper plots it; mitigation and owner for all ten risks |
| **Distribution of Work** | The RACI grid, nine tasks by five parties; workload by person split by kind of involvement; a concentration check; the three reporting commitments |

**None of this module is simulated.** Every date, owner, issue and risk comes
from the advisory paper as written. Where the paper calls a date a proposal, the
app records it as a proposal.

Also in this version:

- `R/utils_gantt.R` — Gantt, risk-matrix, RACI and workload plotting, drawn with
  thick plotly segments rather than bars, because a bar with a date axis needs a
  base offset that plotly handles inconsistently across versions.
- `WORKSTREAMS` gained `start`, `end`, `stream` and `people` columns, so the
  programme plan and the redaction plan share one calendar and name the same
  people.
- 29 further checks in `tests/run_checks.R`, including that the advisor never
  holds an R or A cell — if that ever becomes false, the advisory arrangement
  has been broken and the test says so.

---

## What changed from v1.0.0, and why

| # | Change | Reason |
|---|---|---|
| 1 | **PHQ-9 and GAD-7 replace EPDS as the measurement spine** | The proposed multimodal framework specifies both. v1 modelled depression alone, leaving anxiety unmeasured — and anxiety is the more commonly reported of the two in UK perinatal women. EPDS is retained only as a comparator. |
| 2 | **A measurement schedule exists** | v1 had no cadence. Without one there are no trajectories, no prediction time and no outcome label. `MEASUREMENT_SCHEDULE` proposes nine points from booking to 24 months. |
| 3 | **A leakage guard** | The commonest way a model like this fails: letting a measurement taken at or after the prediction time into the predictor set, so the model quietly reads the outcome. `leakage_check()` makes the exclusions explicit and visible. |
| 4 | **The composite weights are labelled illustrative, with a data-availability column** | v1 presented five weights in a table as though they were established. They are not. The new table shows that the signal carrying the heaviest weight (sleep fragmentation) is the one with the worst data: sleep hours read zero for every record in the extract. |
| 5 | **The three-arm efficacy comparison became a study-design simulation** | v1's headline KPIs read as results — "EPDS reduction, app-supported vs no support" — from fabricated data. The separation between arms was whatever the generator was set to. It is now a planning tool: you set the effect, and it reports the sample size and power required. |
| 6 | **A Programme Readiness module** | New. Extract findings, the framework assessed component by component, the cohort and retention arithmetic, the safeguarding workflow, and the governance gate. |
| 7 | **A visible SIMULATED marker on every figure** | Stamped inside the plot area, so it survives a screenshot or an exported image. A plausible trajectory plot built from fabricated records is otherwise indistinguishable from a real one. |
| 8 | **Baseline predictors from the framework's active groups** | Sociodemographic, psychological/social, obstetric. `BASELINE_PREDICTORS` records which of them Matresa actually holds. Most are not collected. |
| 9 | **Known data defects reproduced on purpose** | The simulation generates zero sleep hours, blood pressure zeros, `0001-01-01` placeholder dates and wearable readings concentrated in a few accounts, so `clean_rules()` is tested against the defects we have actually seen. |
| 10 | **Differential attrition** | Higher-risk women drop out faster, which is what happens in practice and what biases a naive analysis: the women who most need detecting are the ones most likely to be missing. |
| 11 | **An offline test suite** | `tests/run_checks.R`, 53 checks, no packages beyond base R. |
| 12 | **Duplicate app folder removed** | v1 shipped two near-identical copies (`mat_health_intelligence_poc` and `maternal_health_intelligence`), which will drift apart. |

---

## Structure

```
matresa_mhi/
  app.R                     entry point
  global.R                  UI shell, module wiring, app-wide labelling banner
  R/
    module_loader.R         manifest-driven module discovery (unchanged)
    utils_api.R             BigQuery + Claude API manager (unchanged)
    utils_common.R          small helpers, incl. NA-safe isTRUE_vec()
    utils_theme.R           palette, plotly theme, SIMULATED marker, UI helpers
    utils_measures.R        PHQ-9, GAD-7, EPDS, bands, schedule, safeguarding
    utils_cohort.R          simulate_cohort(), clean_rules(), leakage_check()
    utils_power.R           sample size, retention, power, cohort capability
    utils_readiness.R       extract findings, framework assessment, blockers,
                            workstreams, decisions, references
    utils_redaction.R       the redaction programme: roles, route, Gantt rows,
                            issues, risks, RACI (none of it simulated)
    utils_gantt.R           Gantt, risk matrix, RACI grid, workload plots
    utils_redaction_lab.R   the route as runnable code: layers 3/4/6/7 real,
                            layer 5 simulated; labelled corpus and scoring
    utils_model_lab.R       AUC, ROC, calibration, bootstrap optimism, leakage,
                            sample-size sweep, adjusted Rand index
    utils_story_core.R      truth + story layers: hops, fan-out, build order,
                            story_plan() validation and notes
    utils_story_svg.R       deterministic layout; links are always <path>
    utils_story_designs.R   the five diagrams, as components + storyboards
    utils_story_ui.R        the player fragment: stage, captions, controls
  www/js/story_player.js    the motion engine (no dependencies)
  modules/
    Story Diagrams/         5 animated diagrams + How it works
    Redaction Programme/    Route & Objectives | Route Plan | Issues & Risks |
                            Distribution of Work
    Redaction Lab/          Run the Route | Scoring & Pass Marks
    Model Lab/              Risk Model | Leakage | Sample Size | Trajectories |
                            Exports
    Programme Readiness/    Data Readiness | Cohort & Power | Safeguarding |
                            Governance Gate
    Maternal Health Monitor/Continuity Gap | Measurement Spine |
                            Intelligence Layer | Trajectories | Study Design
    API Configuration/      bigquery_auth, claude_api_config (unchanged)
  tests/run_checks.R        offline checks
  www/css/global.css        v1 styling plus readiness/safeguarding classes
```

### The three simulated tables

`simulate_cohort()` returns the shape the real extract will need:

| Table | Grain | Holds |
|---|---|---|
| `$women` | one row per woman | baseline predictors, trajectory class, retention |
| `$visits` | one row per scheduled measurement | PHQ-9 items and total, GAD-7, completion |
| `$weekly` | one row per woman-week | EMA, wearable and engagement signals, composite |

Join key is `woman_id` throughout. Nothing is pooled without an explicit group,
because the extract showed how badly pooling misleads when one account supplies
83% of the readings.

---

## Running it

```r
setwd("matresa_mhi")
shiny::runApp()
```

Requires: shiny, shinydashboard, R6, yaml, purrr, shinyjs, httr, curl,
jsonlite, bigrquery, DT, plotly, dplyr, stringr, tidyr.

BigQuery and Claude credentials are optional. Both analysis modules work fully
offline.

The offline checks need none of those packages:

```r
Rscript tests/run_checks.R      # 206 checks
```

---

## What this app says, in one page

-2. **Every diagram is also a story.** Click it. The motion is never
   decoration: each move maps to one of eight in the vocabulary and carries a
   caption saying why it matters.

-1. **Most of the redaction does not need a model.** About 90% of identifiers in
   the labelled corpus are caught by the known-value and pattern layers, which
   are deterministic, inspectable and already written.

0. **The redaction gate comes first.** The route is confirmed for set-up and
   testing, not for sharing the live extract. Four controller decisions are
   needed by 16 January; the earliest realistic release is the week of
   26 January. Free text cannot be a predictor before that gate is passed.

1. **The three plans are out of step on sequence, not on science.** The
   framework specifies a model the data cannot yet feed; the mid-point work
   measured a dataset the model has outgrown; the extract was scoped for a
   question that has since changed.
2. **Eighty women change what is testable, not what is provable.** Enough to
   describe trajectories, measure completion and prove the pipeline. Not enough
   to validate a model: roughly 100 outcome events are needed and 80 women at
   55% retention and a 13% outcome rate produce about 5.
3. **Retention is the number that matters most.** The recruitment range rests on
   a borrowed 10–20% assumption. At 40% the recruitment target falls from about
   5,700 to about 2,100.
4. **PHQ-9 item 9 is a hard stop.** Asking whether a woman has had thoughts of
   harming herself creates a duty to respond. No named clinician, no agreed
   timeframe and no written route exist. Enrolment should not proceed until they
   do. The simulation shows why the trigger must be independent of the total:
   positive item 9 answers appear at totals from 1 to 19.
5. **Three things cannot be back-filled** — the measurement schedule, the
   baseline predictor block, and the "none" option on condition reporting. Miss
   them at enrolment and the cohort is permanently weaker.

---

## Clinical and safety notes

- `phq9_risk_item_flag()` is deterministic. It is never blended into a weighted
  composite, never smoothed, never passed through a model or an LLM, and never
  suppressed by a low total score.
- The composite early-warning score is not a validated instrument and is never
  presented as one. It is interface scaffolding.
- Every screen sits under the app-wide banner: simulated data, decision support,
  not a diagnosis.
- Software that gives a clinician an individual risk estimate for use in
  treatment decisions is likely a regulated medical device. The prototype is
  labelled non-clinical and a classification opinion is listed as an open
  workstream.

## Verification status

- 206 offline checks pass (`tests/run_checks.R`).
- Every `.R` file parses (35 files); static scan over 107 functions finds no
  undefined functions or variables; all 9 YAML manifests parse.
- `story_player.js` passes `node --check`.
- Every generated SVG parses as XML, every link is a `<path>`, every node has
  exactly one inner group, every node centre sits inside the canvas, and every
  id the engine looks up resolves in the markup.
- Every story lands in the 20–45 s LinkedIn window (29–43 s).
- Both layout directions render a complete SVG, place every node inside their
  own canvas, and give every link real path geometry. The vertical layout is
  asserted to be portrait or square, and to differ from the horizontal one —
  the latter is the test that would have caught the original LinkedIn bug.
- No old brand colour survives in hex **or** inside `rgba()` (asserted as a
  whitelist, not a blacklist).
- Every background/colour pair that is set together clears 4.5:1, and so does
  every text band in the video frame (asserted).
- The play overlay is absent from markup, engine and stylesheet (asserted).
- The redaction layers are tested behaviourally, not just structurally: name
  matching on word boundaries, case-insensitivity, each pattern rule, nested-hit
  removal, and that dropping the model layer lowers recall.
- Sample-size output cross-checked against published tables: d = 0.2, 0.3, 0.5,
  0.8 give 394, 176, 64, 26 per group at 80% power and two-sided alpha 0.05.
- **The Shiny interface itself has not been run.** CRAN was unreachable from the
  build environment, so shiny, plotly and shinydashboard could not be installed.
  Everything above the interface layer is tested; the UI and server rendering
  need one local run before anyone sees it.
