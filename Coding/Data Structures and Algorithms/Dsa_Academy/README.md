# DSA Interactive Academy

An R Shiny app for Meta / Google interview preparation: step-through visualisers for every core
data-structure and algorithm topic, a local Python judge with 63 LeetCode-style problems, mock
interviews, an AI-assisted coding round, code-reading drills, behavioural (STAR) and system-design
practice, saved progress, and diagram export (PNG / SVG / PDF / HTML / GIF / JSON) to a local
folder or Google Drive.

## Version 13.1.0: animated chapters in Algorithms to Live By

Each of the 11 chapter tabs keeps its interactive "Play with it" box and gains two animated boxes, each with ⏮ ◀ ▶ ▶| controls, a scrubber, a speed setting and step-by-step narration:

- **General principle, step by step:** a flow diagram of the chapter's idea, lit up one stage at a time, with a moving token, completed stages ticked and a key-idea banner.
- **The algorithm at work:** the chapter's own algorithm simulated and drawn frame by frame, with elements sliding between positions:
  - secretary problem (look 37%, then leap);
  - UCB on three slot machines (averages plus uncertainty bonuses);
  - merge sort (bars move into a merge lane and back);
  - LRU cache (items move between desk and cupboard; Belady comparison at the end);
  - Moore's algorithm (tasks join a timeline and the longest one is dropped when a deadline is missed);
  - Bayesian prediction (prior × likelihood → posterior median under power-law, normal and Erlang priors);
  - cross-validated polynomial fits (degree 0–8, error bars);
  - travelling-salesman relaxation (Prim's MST bound, tree walk, 2-opt swaps);
  - simulated annealing against hill climbing (with a thermometer);
  - AIMD congestion control (packets, router buffer, drops, acknowledgements and the sawtooth);
  - prisoner's dilemma (dominance arrows, Nash equilibrium, a repeated game with tit for tat).

Sources: `www/js/life_anim.js` (player and scenes) and `modules/life_flows.R` (flow diagrams).

## Version 13.0.0: LeetCode 150 solution sets and Algorithms to Live By

**LeetCode 150.** Each of the 150 problem pages has a new box, *Solutions: your idea, the standard approach and the optimal one*:

- a table comparing the solutions: time and memory complexity, tests passed, lines executed on example 1, peak memory, and time on the problem's large generated input ("over 4 s" means it would time out);
- two code players side by side. Each runs the chosen solution on example 1 line by line, highlighting the current line and showing the call stack and local variables (changed ones flash). ▶ plays both, so you can watch the standard and the optimal solution together.

There are 307 solutions: 150 standard, 150 optimal and 7 "your idea" versions (Trapping Rain Water, Text Justification, Minimum Window Substring, Basic Calculator, Letter Combinations, Merge k Sorted Lists, Bitwise AND of Numbers Range). Every one passes all of its problem's tests. The statements, examples, constraints, hints and step diagrams that the pages already had are unchanged.

Sources: `practice/lc150_solutions/*.py` (the solutions), `practice/build_solutions.py` (checks, times and traces them into `practice/lc150_solutions.json`), `practice/lc150_solutions.R`, `www/js/code_trace.js`. Re-run `python3 practice/build_solutions.py` after editing a solution.

The 26 problems solved in the 29 December session are now ticked done: new installs start at 150/150, and an existing BigQuery status table is updated once on the next connection.

**Algorithms to Live By** (Christian and Griffiths, 2016), under Beyond Code: an introduction tab plus one horizontal tab per chapter (optimal stopping, explore/exploit, sorting, caching, scheduling, Bayes's rule, overfitting, relaxation, randomness, networking, game theory). Each has the computer-science problem, what the authors take from it for life, rules of thumb, the maths, links to DSA Academy topics, and a playable animation (secretary problem, bandit regret, sorting, cache eviction, scheduling rules, Bayesian prediction rules, polynomial overfitting, TSP relaxation, simulated annealing and Monte Carlo, AIMD congestion control, iterated prisoner's dilemma with a tournament). The chapter summaries are paraphrased in my own words from general knowledge of the book; check details against the book itself. Source: `modules/mod_life.R`.

## Version 12.0.0: Maths & Theory on every topic

Every topic page (20 topics) has a new horizontal tab, **🧮 Maths & Theory**, after Understand. It is laid out in the same bands on every page:

1. **The idea in one line.**
2. **Key equations**, typeset with KaTeX (bundled offline in `www/vendor/katex`). Examples are the master theorem, the amortised doubling bound, the KMP failure function and the rolling-hash collision bound, AVL and red–black height bounds, the build-heap sum, Bellman–Ford rounds, the α(n) bound for union-find, Fenwick lowbit, the log₂ n! sorting bound, quicksort's expected comparisons, Bellman's equation, Huffman versus entropy, Chernoff bounds, Little's law and the potential method.
3. **From first principles**: step-by-step derivations, for example the recursion tree, why build-heap is O(n), quicksort by linearity of expectation, Floyd's cycle entry, and the optimal number of Bloom hashes.
4. **Cost: time and memory**: a table including bytes per item and cache effects.
5. **Convergence, bounds and guarantees**: lower bounds, contraction of value iteration, competitive analysis of LRU, and cell-probe bounds.
6. **Try the numbers**: an interactive calculator with a live chart. Examples are run time for growing n, dynamic-array growth factors, hash-table probes against load factor plus a Bloom filter, tree heights, top-k with a heap against sorting, graph representation costs, Fenwick against prefix sums, recursion search-tree size, DP table memory with γᵏ convergence, Huffman against entropy, Monte Carlo error, capacity estimation, and cache hit ratio under Zipf traffic.
7. **A worked example**.

**Files:** `practice/theory_kit.R` (shared with AgentForge Academy), `practice/theory_dsa1.R`, `practice/theory_dsa2.R`, `www/js/theory.js`, `www/css/theory.css`, `www/vendor/katex/`.

**Tested:**
- `theory_check()` reports no problems on all 20 specs.
- A headless browser opened all 20 tabs. Each one typeset with no KaTeX errors and no raw LaTeX left over, and drew its calculator results and chart.
- The full browser test (36 pages, Spot the Pattern, Trace Drill, Approach Coach, Complexity Lab, strings) still passes with no browser errors.

## Version 11.0.0 — strings, more judged problems, Spot the Pattern, and fixes

**New topic: Linear Structures › String Algorithms**
- Six animated step players: the KMP failure function (with the pseudocode line highlighted), KMP search with the pattern aligned under the text, Rabin–Karp with a choice of modulus so you can see a spurious hit (modulus 13, pattern DAB), the Z-algorithm with its Z-box, and Manacher's radii. A chart compares naive and KMP character comparisons on the worst-case input.
- Understand tab with an algorithm table and templates (KMP, Z-array, Rabin–Karp, Manacher); a 6-question quiz; 10 curated problems; a Decide flow, Mastery and Harvard references (Knuth, Morris and Pratt 1977; Karp and Rabin 1987; Manacher 1975; Aho and Corasick 1975; Gusfield 1997).

**28 new judged problems (91 in all, 20 Easy).** Each has a reference solution checked against an independent brute force on 200–300 random inputs, plus a large timing test where it matters (`python practice/build_bank.py`).
- Strings: #28, #459, #5, #187, #214. Greedy: #455, #55, #435, #134. Bits: #136, #338, #137. Big-O: #217, #69.
- Tries & Union-Find: #1971, #547, #720, #208. Linked lists: #206, #21, #876, #19. Range queries: #1480, #724, #315.
- Graphs: #210 (topological sort, Kahn) and #787 (Bellman–Ford with a round limit). System design: #362 (hit counter).

**Practice › Spot the Pattern:** 153 problem statements with the title hidden and give-away words masked; pick one of 4 techniques, where the wrong options are the techniques most often confused with the answer. Modes: all, only ones I missed, one technique, plus a 20-second speed round. Feedback gives the clue and the cost, and links straight to the Decide flow of the topic. Answers are stored in `spot_attempts`.

**Fixes**
- Trace Drill: "Only steps I got wrong last time" replays the exact steps you missed.
- Approach Coach: keywords only count inside real sentences (5+ words, not repeated), so a list of buzzwords is capped at half marks and told why.
- Complexity Lab: fast calls are timed in batches; each class is fitted as fixed cost + growth; when n and n log n cannot be told apart at these sizes it says "O(n) – O(n log n)" instead of guessing. Three presets now stop at n = 200,000 so memory effects matter less.
- The Randomised Algorithms page no longer loads MathJax from the internet (its formulas are plain HTML).
- The "GLOBAL is not defined" browser error (from plotly's bundled typedarray helper) is gone.

**Tested:** problem bank build (91 problems, all brute-force checks pass); all 36 sidebar pages in a headless browser with no output errors and no browser errors; every string stepper; 3 Spot the Pattern rounds, the missed mode, a speed-round timeout and the Decide link; Trace Drill missed mode; 500 random Spot questions (4 distinct options, answer always included); the coach on a keyword list (50%) against a real answer (100%); all 12 Complexity Lab presets.
**Not tested:** Windows; BigQuery sync of `spot_attempts` (tested in memory).

## Version 10.0.0 — decide, measure, drill and coach (ideas from AgentForge Academy)

Everything from 9.5 is kept, including every animated step player and all LeetCode 150 diagrams.

**Every topic (19) now has six tabs:** Visualise, Understand, **Decide**, Practise, **Mastery**, **Read & Cite**.
- **Decide**: an animated decision flow, playing by itself. It goes clue in the problem, then question, then technique, then cost. It has play, pause, step and speed controls and SVG/PNG export, plus a technique table. 5 branches per topic.
- **Mastery**: a score made of 40% best quiz, 40% problems solved (judge problems in the topic plus LeetCode 150 done in the matching groups) and 20% exit question. Tick the exit-question points you covered; the ticks are saved. It gives a "Solve next" button and next best actions.
- **Read & Cite**: Harvard-style references (CLRS, Sedgewick, Skiena, Knuth and the original papers: Dijkstra 1959, Tarjan 1975, Fenwick 1994, Bloom 1970 …), with links.

**New pages**
- **Foundations › Complexity Lab**: you time your own Python function on growing inputs. It fits 7 complexity classes and shows the log-log slope. You can compare A against B and extrapolate to n = 10⁷. 12 presets show hidden costs (list `in` vs set, `pop(0)` vs deque, `+=` on strings, naive vs memo Fibonacci). Runs `practice/complexity_lab.py` locally.
- **Practice › Trace Drill**: a LeetCode 150 animation stops part-way through; pick what the algorithm does next, then watch the real step play. Covers 150 algorithms, with streaks, all-time accuracy and accuracy by group.
- **Practice › Approach Coach**: a timed UMPIRE explanation (Understand, Match, Plan, Implement, Review, Evaluate). It scores each part, checks your Big-O against the reference and draws a radar chart. It keeps a history.

**Sidebar:** groups are under three track headers (PRACTISE, LEARN, CONNECT) and start collapsed.

**Storage:** two new tables are created automatically: `drill_attempts` and `coach_attempts` (BigQuery prefix as before).

**New files:** `www/js/flow.js`, `www/js/dsa_ext.js`, `practice/academy_ext.R`, `practice/complexity_lab.py`, `modules/mod_complexity.R`, `modules/mod_drill.R`, `modules/mod_coach.R`.

**Tested:** every sidebar page in a headless browser (34 pages, no output errors). Decide flows draw on all topics (0 flow problems found by `ext_check_flows()`). Mastery updates after ticks. 300 random drill questions were checked and none were malformed. Three drill rounds were played in the browser. A coach answer was scored. The Complexity Lab measured list membership as O(n²) (slope 1.99) against set membership.
**Not tested:** Windows, and BigQuery sync for the two new tables (tested in memory only).

## Version 9.5.0 — the 9.2.0 diagrams are back, with every step and the text outside

**Why.** 9.3.0 replaced the LeetCode 150 diagram player (`www/js/lc_viz.js`) with a uniform "story" player: a dark caption
box on top, scene labels (BUILD / WRITE / FLOW …), plain static edges and the same layout for every algorithm. It lost the
9.2.0 look — D3 trees, force-laid-out graphs, flowing dashed edges with travelling tokens, the ✓ / ✗ trees of choices.
That was a mistake.

**What 9.5.0 does.**
- `www/js/lc_viz.js` and its styles are the **9.2.0 player again**, with only these changes:
  - it plays the **full worked example**: every step until the algorithm finishes (the 1,316 recorded steps from
    `practice/lc150/traces`, each checked against the reference solution);
  - the **text sits outside the picture**, under it: what happens in bold, why on the second line, changing with each
    step; the step list shows both lines;
  - the speed is a slider with 0.25x, 0.5x, 1x, 2x; each step stays on screen long enough to read its text;
  - array rows can grow (`rows_after`) and trees of choices / tries can grow (`root_after`) as the example runs.
- The original shapes are kept for every algorithm. Text Justification and the two "Construct Binary Tree" problems are
  arrays again and Find Median is a tree again (9.4.0 had changed them). Trees of choices mark answers ✓ and pruned
  branches ✗, and turn them green / red at the end. Graph steps name the edges they travel, so the edges flow with a token.
- Removed: the 9.3.0 caption box, scene labels, Frame (Wide / LinkedIn) and Record video on the LeetCode page. Diagrams can
  still be exported as GIF / HTML with the 🎬 export button, as in 9.2.0.
- Unchanged: the optional ✨ Animate on the topic pages' step-by-step diagrams (9.3.0) — off unless pressed, and it leaves
  the original pictures as drawn.

Tested (headless Chromium, DuckDB stand-in for BigQuery): all 150 algorithms, all 1,316 steps — each step animates without
error, counter and step list follow, both lines of text are shown under the picture; elements are kept and moved between
steps; flowing tokens on active paths; Play at 2x, Reset, step-list jump, speed changes the flow; no page errors; pictures
checked by eye for graphs, trees, arrays, trees of choices, heaps and text justification. Not tested: Windows / RStudio
browser, phones.

## Version 9.4.0 — full worked examples in every LeetCode 150 animation

**What changed.** The 150 algorithm animations used 2–4 hand-written frames each, so most of the example was skipped. Each
one is now a **complete worked example**: a small Python tracer runs the algorithm on the example and records every
step — every pointer move, comparison, write, push / pop, visit, split, merge and DP cell — with a caption (≤ 12 words) and
an explanation line saying exactly what happened and why (e.g. "3 ≤ 6: take nums2[j]; j and w step left",
"'(0,1)': 1 + min(above, left)…", "Swap the children of 2 — left was 1, right was 3").
- 1,316 recorded steps in all (about 9 per algorithm), 5–34 scenes per story with the opening and the closing idea;
  stories run 13–95 s at 1x (median about 30 s). The speed slider (0.25x – 2x) and the scene list work as before.
- **Correct by construction:** the build (`practice/build_lc150.py`) runs every tracer and fails unless the tracer's
  answer equals the reference solution's answer on the same input. `practice/trace_check.py` runs just that check.
- New picture changes the viewer understands: `rows_after` (array rows that grow or shrink, e.g. heaps, Plus One),
  `root_after` (a tree of choices or a trie that grows as the search runs). Up to 64 scenes per story.
- **Text at every stage:** every scene — including the opening ("The input …") and the closing idea — has a caption and
  an explanation line. The LinkedIn 4:5 / Wide frames show both under the picture, and the **recorded video draws both**,
  wrapping each onto up to two lines instead of cutting them short.
- Files: `practice/lc150/traces/` (`_tr.py` helpers and one file per group), `practice/trace_check.py`.
  `practice/lc150/story.py` captions are kept only as a fallback for a diagram without a tracer (none today).

Tested: all 150 tracers agree with the reference solutions; story rules (node): 150 + 23 stories plan with no notes,
every caption ≤ 12 words, every played scene has a caption and an explanation; headless Chromium: all 150 stories play
start to end with every scene in order and nothing left on screen, same frames twice, same end at 0.125x and 2x,
Play / Pause / scene jump / Previous, and two real videos recorded (LinkedIn 4:5 36 s, Wide 41 s, MP4) whose frames were
extracted and checked for the caption and explanation text. Not tested: Windows / RStudio browser, phones.

## Version 9.3.0 — animated story diagrams (following the animated-story guide)

**All step-by-step diagrams on the topic pages (47 of them: arrays, lists, stacks, hashing, matrices, trees, heaps, graphs,
tries / union-find, range queries, sorting, recursion, DP, greedy, bits, randomised, design and system design)** get an
optional **✨ Animate** button next to the step player. Nothing moves until it is pressed. Then:
- A **speed slider** with four stops — **0.25x, 0.5x, 1x, 2x** — and a colour legend appear.
- A **caption bar** above the picture shows "Step i / n", the step's caption (≤ 12 words) and a narration line built from
  what actually changed, e.g. "R: 7 → 6 · 2 cells change state" or "follows edges to 1, 2".
- Each step is told as motion, one kind at a time: removed items fade → pointers glide to their new cell (purple) →
  values travel at a constant 160 px/s at 1x (dark = moved, green = copied/new; on graphs, packets only follow edges that
  exist, in their direction, orange) → cells written in place (old value lifts away) → state changes pulse (1 → 1.08 → 1,
  300 ms) → new items drop in from −24 px (easeOutBack, 650 ms, stagger 280 ms capped).
- ▶ Play in animation mode waits for each step's story, then holds 900 ms + 55 ms per caption word before the next.
  Pause stops it; any manual step pauses it. With Animate off, the original step player is unchanged.
- One clock per diagram (requestAnimationFrame × speed); when a step ends or is cut short every overlay is removed and the
  server's picture is left exactly as drawn. Reduced-motion users get the caption and narration without motion.
- How: `www/js/story_anim.js` compares the picture before and after each step (HTML cells, lanes and grids; Plotly
  nodes, edges and bars), so no topic module had to be rewritten. Charts of data (Big-O curves, progress, capacity) are
  not story diagrams and are not animated.

**LeetCode 150** — the 150 algorithm diagrams and 23 group-flow diagrams are rebuilt on a new story engine
(`www/js/lc_viz.js`, plain SVG + JS, no D3): each story is data (scenes with one move from a fixed vocabulary — build,
pointer, write, flow, rearrange, spotlight, mark, push, store, result — a caption ≤ 12 words and a detail line, from
`practice/lc150/story.py`), validated before it plays (unknown moves, ids and impossible hops become notes under the player;
hops with no link are re-routed along the shortest path ≤ 4 hops or dropped). Caption bar, clickable scene list, legend,
the same **0.25x–2x speed slider**, **Frame** (Fit / Wide 16:9 / LinkedIn 4:5 with title band and footer) and
**⏺ Record video** (MP4 where the browser supports it, else WebM). Never autoplays. D3 is no longer used by the diagrams
(still bundled, see LICENSES).

Tested (headless Chromium, DuckDB stand-in for BigQuery):
- Story rules (node): 150 algorithms + 23 flows plan with no notes; all captions ≤ 12 words; deliberate mistakes give the
  right notes (re-route, drop, unknown move, unknown id, caption cut, result appended, > 14 scenes cut).
- All 150 stories play start to end on the clock, every scene in order, no packets left over (8.4 s – 21.4 s at 1x,
  median 13.5 s). Same story twice gives an identical frame at 4.2 s; at 0.125x and 2x the scene order and end picture are
  identical (6 stories of different types). Play / Pause / resume, scene jump, Previous, LinkedIn frame, video recording
  (13.5 s for a 12.5 s story + 1 s end hold, MP4) and the speed slider's four stops.
- All 47 step diagrams: Animate on, Next tells the step with a caption and narration, overlays are removed and the picture
  is left as drawn; 45 / 47 showed motion on their first step (the other two only change text on that step). Play at 2x
  told every step to the end on Binary Search (4 steps), Monotonic Stack (16) and BFS (10 — 11 packets followed graph
  edges); Pause at 0.25x holds; with Animate off Play is the original player. No page errors.

Not tested: real Windows / RStudio browser, phones, very long inputs typed by the reader (the number of packets per step
is capped at 4 and of pulses at 14), screen readers.

## Version 9.2.0 — LeetCode 150: Overview tab and animated diagrams

**Overview tab** (first tab of LeetCode 150, opens by default). The study-plan list as in the PDF: one block per group
with its done count and bar, and per algorithm the tick, the name, 📄 Solution, the difficulty, plus the other columns of
BigQuery's `dsa_lc150_status`: last verdict, your time and memory, the reference's time and memory, attempts and 💻 your
code. Search, a status filter (done / to do / tried / accepted) and a difficulty filter work in the browser. **Clicking a
row opens its group tab with that algorithm selected in the dropdown**; Solution and Your code open in a window (with
"Open this algorithm").

**Animated diagrams** (all 150 algorithms and the 23 "steps" diagrams), like the Technical Designs animations of the
Atera Operations Hub: ▶ Play / ⏸ Pause, ↺ Reset, ◀ Previous / Next ▶, **Speed 0.125x – 2x** (1x = one step every 2.4 s;
changing the speed while playing carries on at the new pace) and a clickable list of the steps.
- Elements move between steps instead of being redrawn: pointers and windows slide, tree nodes travel to their new places
  (e.g. Invert Binary Tree, Flatten), list nodes re-order (reversals), stack items drop in and pop out, values fly into
  hash maps and stacks, changed cells and bits pulse.
- Flow: dashes run along the active connections at the chosen speed, and tokens travel along the active path — the
  recursion path in trees, the pointer walk in lists (round the cycle), frontier edges in BFS graphs, the grid path, the
  arrows between a group's steps.
- Focus mode: parts not involved in a step fade. Drop shadows, numbered path order, a legend per diagram type.
- Diagram export (⤓ Save → GIF / HTML) steps through these diagrams too.

Tested (headless Chromium, DuckDB stand-in for BigQuery): Overview shows 150 algorithms in 23 groups, 124 ticked, the
columns above; filters (26 to do; 'stock' finds the 4 stock problems); rows in 7 different groups open the right tab and
algorithm; Solution window and "Open this algorithm". All 150 diagrams stepped through every frame with animation, no
errors, counter and step list following; 9,000+ elements kept across steps (not redrawn); flow tokens present; Play at
2x, Reset, clicking a step, speed changes the dash speed; no page errors. Not tested: real BigQuery, Windows.

## Version 9.1.0 — LeetCode Top Interview 150

New sidebar item **LeetCode 150** (below Overview). It holds the 150 problems of LeetCode's *Top Interview 150* study
plan, grouped exactly as in the plan (23 groups), as horizontal tabs, in the same way the Atera Operations Hub shows a
section's tools as tabs.

- **📊 Progress & BigQuery** tab: done counts (total, Easy / Medium / Hard), a chart per group, a searchable table of all 150
  (same columns as the BigQuery status table; click a row to open that algorithm) and where everything is saved.
- **One tab per group** (Array / String … Multidimensional DP), each with four boxes:
  1. *How to solve these problems in general*: the idea, when to recognise it, common mistakes, typical complexity, the steps
     as a D3 flow diagram and a Python template.
  2. *Algorithm*: a dropdown of the group's problems (✓ = done), the **Done** tick, difficulty, pattern, LeetCode link,
     the problem statement with examples and constraints.
  3. *Guiding principles* for the chosen algorithm, illustrated by a D3 diagram you step through (◀ Previous / ▶ Play /
     Next ▶). Ten diagram types: arrays with pointers and windows, grids and paths, binary trees, tries / recursion trees,
     linked lists (cycles, random pointers), graphs, stacks, hash maps, intervals and bits.
  4. *Code and test it with Python*: editor, **Run examples** (plus custom input), **Submit** (examples, hidden edge cases and
     large inputs), **speed and memory** of your code next to the reference solution on the same inputs, Save code,
     My saved code, Starter code, Show the solution, and a chart of your runs. An accepted Submit ticks the algorithm.
- Diagrams have the usual **⤓ Save** button (PNG, SVG, PDF, HTML, GIF with every step, JSON), to a folder or Google Drive.
- D3 7.8.5 is bundled (`www/vendor/d3.min.js`, ISC licence) so the diagrams work offline.

**BigQuery** (dataset `atera-2.business_strategy`, created on first connection):

| Table | One row per | Columns |
|---|---|---|
| `dsa_lc150_status` | algorithm (150) | done (BOOL tick), family, algorithm, difficulty, solution_code (the reference solution), user_code (your last code), runtime_ms, memory_kb, ref_runtime_ms, ref_memory_kb, best_runtime_ms, best_memory_kb, last_verdict, passed, total, attempts, accepted, problem_id, leetcode_num, family_order, position, solved_at, updated |
| `dsa_lc150_runs` | Run or Submit | id, ts, day, problem_id, family, algorithm, difficulty, mode, verdict, passed, total, runtime_ms, memory_kb, ref_runtime_ms, ref_memory_kb, slowest_test, slowest_ms, code |

The status table is seeded once from the study-plan PDF (22 Dec 2026: 124 / 150 done; not done: Candy, Trapping Rain Water,
Text Justification, Substring with Concatenation of All Words, Minimum Window Substring, Basic Calculator, Reverse Nodes in
k-Group, Binary Tree Maximum Path Sum, Letter Combinations of a Phone Number, Combination Sum, N-Queens II, Word Search,
Merge k Sorted Lists, IPO, Find K Pairs with Smallest Sums, Find Median from Data Stream, Single Number II, Bitwise AND of
Numbers Range, Minimum Path Sum, Unique Paths II, Longest Palindromic Substring, Interleaving String, Edit Distance, Best
Time to Buy and Sell Stock III and IV, Maximal Square). After that the tick in the app is what counts. Rows are written only
once the app knows what BigQuery holds, so starting offline never duplicates them; offline changes are kept and written on
connection, like every other table.

**Speed and memory.** Speed = total time of the passing tests; memory = the peak memory your code allocated while running
(Python `tracemalloc`, measured in a second pass so it does not slow the timing). The reference solution is measured on
the same inputs. Submit includes large inputs for 64 of the 150 problems, which is where slow solutions show.

**Files:** `practice/lc150/` (the 150 problems by group, `families.py` with the general approaches, `plan.py` with the
PDF list), `practice/build_lc150.py` (checks everything and writes `practice/lc150.json`), `practice/lc150.R` (status,
seeding, saving), `modules/mod_leetcode.R` (the page), `www/js/lc_viz.js` (D3 diagrams). The judge
(`practice/runner.py`) gained memory measurement and the node types several problems need (copy with random pointer,
clone graph, next pointers, quad tree, list with a cycle).

Tested (R 4.3.3, Python 3.13, headless Chromium, DuckDB stand-in for BigQuery):
- `build_lc150.py`: every one of the 150 reference solutions reproduces its examples; hidden tests and 64 large inputs run.
  The diagram data of all 150 refer only to cells / nodes that exist.
- The real judge in Submit mode accepts all 150 reference solutions with speed and memory reported. It also gives the right
  verdict for wrong answers, timeouts, syntax and runtime errors, and rejects "copies" that return the original list or graph.
- BigQuery round trip (4 R processes): tables created with `done` as BOOL; 150 rows seeded with 124 done and the column
  order done, family, algorithm, difficulty, solution_code, user_code, …; a tick, saved code, an accepted submit and a failed
  run are stored with speed and memory; everything is read back after a restart; offline changes are written on connection
  without duplicates; seeding never repeats.
- Browser: all 23 group tabs (flow diagram, dropdown with the right number of algorithms, statement, principles, diagram,
  editor); all 150 diagrams drawn for every frame; Run and Submit on Candy (Accepted, performance shown, ticked, run chart);
  ticking by hand; Show solution; Save buttons; Progress numbers; clicking a table row opens the algorithm; all 31 sidebar
  pages still open without errors.

Not tested: real BigQuery and Windows. The study-plan PDF's page 6 is mostly blank; the list on the other pages adds up to
exactly 150 problems, so nothing is missing.

## Version 9.0.1 — fix: "input string 1 is invalid UTF-8" at start on Windows

What changed:
- At start the app runs Python to read its version. On Windows, Python (or the Microsoft Store
  "python" alias, or the `py` launcher) can print in the Windows code page; R read that as UTF-8 and
  `trimws()` stopped the app. Python is now asked for UTF-8 (`PYTHONIOENCODING`, `PYTHONUTF8`), and all
  text coming back from Python (version check, judge, AI-round runner) is cleaned with `fix_utf8()`
  (`practice/engine.R`): Windows code-page text is converted, anything unreadable is dropped. The
  version check can no longer stop the app; if no usable Python is found the usual banner is shown.
- The bug was already in v8; it shows up only with some Python installs.

Tested: reproduced the exact error with a stand-in "python" that prints a code-page character — v8
fails with `Error in sub(re, "", x, perl = TRUE) : input string 1 is invalid UTF-8`, 9.0.1 starts. The judge
still runs with real Python 3.13; the 9.0.0 browser checks pass again.
Not tested: on Windows itself.

## Version 9.0.0 — same features as the Android app

What changed:
- Google Drive sign-in for a free Google account through `gd_cred.txt` in the keys folder (device flow:
  *Sign in with Google*, *Create gd_cred.txt template*, *Read gd_cred.txt again*), exactly as in the
  Android app. The old browser sign-in with a cached token in `data/.gargle` is gone.
- Keys are read in place and never copied. The Drive key is a file name in the keys folder (a full path
  still works), a key picked for this session only, or the BigQuery key. Uploads are no longer stored in
  `data/secrets` — delete that folder if an older version created it.
- Keys folder: `LAT_CRED_DIR`, else `C:/111_SecA/_q_api`, else `C:/111_SecA`.
- Changes not yet written to BigQuery, and the last data seen, are copied to `data/offline_cache.rds`
  a few seconds after each change and restored at start, so they survive a restart. BigQuery stays the
  master copy; the pending changes are written as soon as it connects.
- Version and *What's new* in the sidebar (`APP_VERSION` in `global.R`).
- Fonts (Inter, JetBrains Mono) are bundled in `www/fonts` with their SIL OFL licences; no Google Fonts
  request.
- Mock interview: *Run examples* sends the code that is in the editor at the moment of the click.

Tested (R 4.3.3, headless Chromium, DuckDB stand-in for BigQuery, Python stand-in for Google's OAuth server):
- Every R file parses. The existing BigQuery store test passes (offline queue, connect, create tables,
  flush, reload, coalescing, bad-change isolation, reset).
- Offline copy: changes made with no connection are restored in a new R process, shown before
  connecting, written to BigQuery on connect and read back without duplicates. The timer save fires.
- `gd_cred.txt`: template (same text as the phone), clear message when client_id is empty, device code,
  pending → ok, refresh token written back with comment lines kept, token refreshed, googledrive accepts
  the token (`drive_has_token()` TRUE), service key by name from the keys folder, session-only key,
  missing-key message, nothing written to `data/secrets`.
- In the browser: sidebar shows *DSA Academy 9.0.0 · What's new*; Inter loads from `www/fonts`, no
  request to Google Fonts; Drive page status, template button and full *Sign in with Google* flow
  (code shown → approved → signed in, token in the file, app still running); interview *Run examples*
  judges code typed into the editor just before the click.
- A crash found in testing was fixed: the sign-in poll read a reactive value outside a reactive context.

Not tested:
- Real Google sign-in and real Drive uploads (no access to Google from the test machine); real BigQuery.
- Windows paths (`C:/111_SecA/...`) — only the `LAT_CRED_DIR` route was exercised.
- The 404 for `strftime-min.js` seen in the test browser also happens with v8; it comes from the plotly
  install on the test machine, not from this change.

## Run it

```r
install.packages(c("shiny", "shinydashboard", "plotly", "DT", "jsonlite", "later", "bigrquery", "httr"))
install.packages("googledrive")   # optional — only for saving diagrams straight to Google Drive
shiny::runApp("path/to/this/folder")
```

Python 3.8+ must be on the PATH (or set `Sys.setenv(DSA_PYTHON = "C:/Python312/python.exe")`
before launching) for the judge, the AI-assisted round and "Run it" in Code Reading.
Code runs **on your own computer** — run the app locally, not on a shared server.

### Where progress is saved: Google BigQuery

Every record (submissions, drafts, time on task, reviews, quizzes, mock interviews, AI-round, code-reading,
behavioural and design attempts, STAR stories, settings, export history) is stored in BigQuery, in 14 tables
named `dsa_*` in one dataset (default project `atera-2`, dataset `business_strategy`).

* **Connect automatically:** put the service-account `.json` key in `C:/111_SecA/_q_api` (Windows) or in the folder
  named by `LAT_CRED_DIR`, or point `DSA_BQ_KEY_FILE` / `ATERA_BQ_KEY_FILE` / `GOOGLE_APPLICATION_CREDENTIALS` at it.
* **Or connect by hand** in **APIs › BigQuery** (upload or paste the key, change project / dataset / prefix).
* Override defaults with `DSA_BQ_PROJECT`, `DSA_BQ_DATASET`, `DSA_BQ_PREFIX`, `DSA_BQ_LOCATION`.
* The service account needs *BigQuery Job User* on the project and *BigQuery Data Editor* on the dataset.
* Connecting creates the dataset if needed, runs `CREATE TABLE IF NOT EXISTS` for missing tables and
  `ALTER TABLE … ADD COLUMN IF NOT EXISTS` for missing columns. Nothing existing is dropped or rewritten.
* All tables are read in one query at connect; pages read from memory. Changes are written as one
  `BEGIN TRANSACTION … COMMIT` script a few seconds after you act (a minute for autosaved drafts and
  time on task), when a browser tab closes and when the app stops. The sidebar light shows the state.

`data/` next to the app (or `DSA_DATA_DIR`) only holds diagram exports and an optional Google Drive key — no database.

## Layout

| Path | What it is |
|---|---|
| `app.R` | Catalogue of pages, sidebar, server wiring |
| `global.R` | Palette, shared UI helpers, step player, quiz engine, topic problem lists |
| `modules/mod_*.R` | One module per page |
| `practice/runner.py`, `problems.json`, `build_bank.py`, `bank/` | Judge and problem bank (rebuild with `python build_bank.py`) |
| `practice/project_runner.py`, `projects/`, `build_projects.py` | AI-assisted round projects (rebuild / validate with `python build_projects.py`) |
| `practice/reading/` | Code-reading exercises (`python build_reading.py` re-validates answers by running them) |
| `practice/exporter.R`, `modules/mod_drive.R`, `www/js/export.js` | Diagram export and the Google Drive settings page (APIs › Google Drive) |
| `www/` | CSS, Ace editor, export libraries (all bundled for offline use) |

## Google Drive exports

Open **APIs › Google Drive**. Choose *Service account* (type the key's file name in the keys folder
`C:/111_SecA/_q_api`, or pick a key for this session only, or leave it empty to use the BigQuery key; share
the target folder or shared drive with the service-account e-mail — service accounts have no storage of
their own) or *My Google account*, which signs in through `gd_cred.txt` in the keys folder (OAuth client of
type "TVs and Limited Input devices", scope `drive.file`; the app writes the refresh token back into the
file). It is the same file the Android app uses. Keys are never copied into the app's data folder.
Files are saved as `{app}/{group}/{topic}/{diagram}/{yyyy}-{mm}/{stamp}_{diagram}.{ext}` (editable
template); missing folders are created and cached. Every export is listed in
`{app}/_index/manifest.csv` and `manifest.json`, which other Shiny apps can read — the settings page shows
ready-to-copy R snippets.
