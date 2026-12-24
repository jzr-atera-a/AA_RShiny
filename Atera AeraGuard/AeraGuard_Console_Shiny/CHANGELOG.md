# Changelog - AeraGuard Console (R Shiny)

## 1.9.2 (23 December 2026)

From the 1.9.1 session log on Windows.
- Maps: `Unknown tile provider 'Esri.WorldBoundariesAndPlaces'` stopped Digital twin (and any map). All base layers are now
  `addTiles()` with the services' tile URLs (Esri World Imagery, World Street Map, Boundaries and Places, Transportation;
  OpenStreetMap; OpenTopoMap), independent of leaflet's provider list.
- Python on Windows: `python` resolved to `...\WindowsApps\python.exe`, the Microsoft Store alias ("no se encontró
  Python ...", exit 9009). `ai_python()` skips WindowsApps, searches %LOCALAPPDATA%\Programs\Python\Python3*,
  Program Files and C:\, and asks the py launcher; the path set in Settings comes first, then python_backend\.venv.
  `py_friendly_error()` turns "No module named X" and the 9009 message into what to do. Settings has a Python section
  (Find Python, Check the lab packages, venv commands). requirements-lab.txt gains opencv-python-headless and pyyaml.
- Defaults: simulated alerts, beep and browser notifications off at start (Settings to turn on); the banner stays on
  for real alerts. `quest_server_url` empty by default; an unreachable Quest server is "Attention", not a logged failure.
- Header kept to one line (the hub status wrapped and the header grew to 77 px, hiding the first sidebar item); the
  sidebar's top padding follows the header's height (ResizeObserver). The first sidebar item is "Home".
- "Warning in file(con, 'r'): cannot open file ...\\data\\ai\\logs\\fusion_....log: Permission denied": Windows locks a
  job's log while Python writes it. `ai_job_status()` now treats a locked log as still running, quietly; JSON and
  progress reads are quiet too.
- The SAPIENT self-test's test node printed a thread traceback when closed, which could land on the answer's line;
  the thread now stops quietly, and `.last_json()` cuts trailing text after the answer.

## 1.9.1 (23 December 2026)

Review and fixes after running 1.9.0 on Windows (R 4.4). 68 modules.

**Crashes**
- *"input string 1 is invalid UTF-8"* (Acoustic lab > Simulate a pass, Flights > Simulate, every lab button): Python on
  Windows writes the ANSI code page to a pipe; R 4.4 stopped in `trimws()` and Shiny closed the session. Python scripts
  now reconfigure stdout/stderr to UTF-8, `PYTHONUTF8=1` is set for child processes, and the console repairs any
  non-UTF-8 text (`.utf8()`, CP1252 then latin1). `ai_run()` never throws.
- An error in any button handler no longer closes the session: `observeEvent` / `observe` (R/utils_safe.R) log it
  (Debug Console) and show it as a notification. `req()` / `validate()` behave as before.

**Speed**
- R's JIT byte-compiler recompiled every module's server closures for each new browser session (profiling: 6.3 s of
  CPU per session start, now 0.9 s): turned off.
- Python runs in the background (`py_run_async`, `lab_run_async`) for lab, AI and SAPIENT buttons, with a "working"
  note; the console keeps drawing for everyone meanwhile (it froze until Python finished, up to 15 min for training).
- The Python check behind the connection light runs in the background and is kept 30 min (opening the Jetson, AI,
  Lab or Quest group waited for `import torch`).
- Tabs redraw at most every `ui_refresh_s` (1 s, Settings); the hub is still pumped at 2 Hz. The header and banner
  redraw only when they change. One session kept R busy about 48 % of the time on live tabs, now 15-22 %.
- `changes()`: outputs that only redraw when their data changes. Test site > Proposed layout (blanked and refilled
  every tick), Live status health, drop zones, Hub events, Flights list, sensor node cards, evidence crops, Alerts.
- Charts keep the user's zoom and 3D camera between redraws (`uirevision`); the 3D prison redraws every 3 s.
- A refused Google Map Tiles key is not asked again for 10 minutes (each map waited up to 10 s).

**Fixes**
- Acknowledge on the red banner worked only on the first click: the button was redrawn with the banner and its count
  reset. It now sends the alert id on every click; "Acknowledge all N" added. Alerts > Acknowledge selected lost the
  selection every tick: fixed.
- Test site's selector showed this browser's setting, not the site the hub had loaded.

**New**
- Connections > Settings: simulated (demo hub) alerts on or off (off also acknowledges the open ones), banner, sound,
  notifications, redraw speed, 3D redraw, first map layer, name on acknowledgements. Kept in
  DATA_DIR/console_settings.json; no secrets.
- Maps: Satellite, Satellite with labels, Street map, OpenStreetMap, Topographic; with a Map Tiles key also Google map,
  satellite, hybrid and terrain. Licence rows for the tile services.
- Prison layout (site JSON `features`): sterile zone, inner fence, gatehouse, houseblocks, visits, healthcare,
  workshops, education, kitchen, chapel, roads, car park, pitch; drawn with names on every map (layer "Prison layout")
  and in the 3D prison. Simulated for the Hurn test site and the demo site.
- Meta Quest · 3D moved to the bottom of the sidebar.
- Tests: test-fixes191.R (69 checks), tests/e2e_fixes191.py (17 checks).

## 1.9.0 (23 December 2026)

Finishes the software side of the project. Everything that needs hardware, a test lab or the trial days is
simulated, and every tab that shows simulated data carries a purple **SIMULATED · REPLACE WITH HARDWARE DATA**
legend (`hw_note()`, R/utils_revision.R; green "HARDWARE DATA" once real data replaces it). The 15 items are listed
with what replaces them in Project > Needs revision (with a "replaced" tick) and in the Monitoring Officer pack.
67 modules. Works with the Jetson node 1.2.0.

- **SAPIENT tasking**: Fusion hub > Task a node sends a BSI Flex 335 Task through the hub (`/api/fusion/task`); the
  node's TaskAck shows in its row. In demo a simulated TaskAck answers.
- **Harness emulation** (Lab > SAPIENT check; python_backend/lab/sim_hardware.py, `harness-sim`): grades a node like
  the Dstl harness: registration first, field rules, status timing, four tasks (Get Status, threshold, a look-at a
  fixed camera must reject, an unknown mode) answered within 5 s, detections. Against a simulated node, or listening
  for a real Jetson.
- **Simulated commercial radar** (`radar-sim`): own node-id scheme, NODE_TYPE_RADAR, location from its StatusReport,
  range-bearing detections (2 m, 1 deg) of a drone crossing and a bird; shown in the demo, connectable to a live hub.
- **Motion classifier** (Lab > Motion classifier; lab/motion.py, `motion-train`): trains the node's
  models/motion_weights.json on simulated tracks (held-out accuracy 92.5 %, drones kept 94.5 %, single camera 50 %:
  why the node uses it only with two sensors or radar), or on real labelled tracks from a CSV.
- **Recorded footage check** (AI > Detector; `footage`, `footage-check`): day, dusk, night and thermal clips with
  frame truth; detection rate day and night from model detections or a simulated detector. The Gate tab shows it with
  the last harness result.
- **Simulated records**, each removable in one click: Isaac Sim output in Replicator format (AI > Synthetic data, to
  try the import); EMC pre-scan, IP66 and electrical safety sheets (Pre-compliance); an install rehearsal step by step
  (Install); trial days (Test days); independent results (Results).
- **Jetson speed**: estimates per board from the model's GFLOPs (AI > Python and models, Node health) until
  `aeraguard_node benchmark` has run on the board, then the measured figure.
- **Node health**: tamper rehearsal (simulate mode); **Cameras**: thermal cameras with the hottest point.
- **Records encrypted at rest** when `AERAGUARD_DATA_KEY` (64 hex characters) is set: AES-256-CBC + HMAC-SHA256,
  a changed file is refused; records written before the key are still read and encrypted on the next save.
- Tests: test-simhw.R (legend coverage, simulated records, encryption, tasking, harness, footage, Isaac, motion);
  the live fusion test now tasks a node and connects the simulated radar; tests/e2e_simhw.py (29 checks).

## 1.8.0 (23 December 2026)

Closes the ten gaps found when the app was checked against the application (Q7, Q10, Q12 appendices). Items that
cannot be finished in software carry a red NEEDS REVISION label (R/utils_revision.R) and are listed in
Project > Needs revision. 66 modules.

1. **Fusion hub** (Jetson · Live > Connect > Fusion hub, `fusion_hub`, R/utils_fusion.R). The hub computer runs the
   Jetson node software in mode `fusion` (aeraguard_jetson 1.1.0, config/fusion_hub.example.yaml): SAPIENT
   (BSI Flex 335 v2.0, TCP 14000) in from both camera nodes, the acoustic node and any commercial SAPIENT sensor;
   registrations acked; detections fused by the node's tracker; the same live feed as a Jetson. The tab reads
   `/api/fusion`: nodes, registration, detections, invalid messages, clock skew, location, fused tracks and their
   sensors, the M2 checks. Demo picture from the demo hub.
2. **Two drones** (Drone control: Controlling selector, Add drone, Two drones at once). python_backend/drone/fleet.py:
   several DroneServices, a 10 Hz separation monitor (hold under 8 m unless 4 m apart in height), two-drone patterns
   (pair_orbit, pair_crossing, pair_trail, pair_opposed) checked for closest approach before take-off, take off /
   start / resume / land / emergency all. link.StatePort shares UDP 8890 between drones by sender IP. Every API route
   takes `drone`; `/fleet` and `/fleet/*` routes. Each drone relays as its own target (TESTDRONE, TESTDRONE-D2).
   **Operator logs** (R/utils_flightlogs.R): AirData, Litchi, DatCon / CsvView and plain CSV.
3. **Airframe classes and payload** (python_backend/aeraguard_classes.py): multirotor, fixed_wing, hybrid_vtol, bird,
   payload. Synthetic generator draws hybrid VTOLs and payloads on a line; datasets carry classes.json;
   `migrate-classes` for pre-1.8.0 datasets (button in Datasets); labelling, summaries, inference and evaluation per
   class. Tracks carry `payload`; Live picture shows it.
4. **Evidence encrypted at rest** (node), shown in Node health.
5. **Tamper switch** (node), shown in Node health and as an alert.
6. **Privacy masks** (node; editor in Jetson · Live > Cameras: click round an area on the still, copy the YAML).
7. **Permissive detector** (python_backend/aeraguard_detector.py, torchvision BSD-3-Clause): train, per-condition and
   per-class evaluation, predict, ONNX export (opset 15 for the Nano's onnxruntime). Training tab: torchvision by
   default, Ultralytics marked research only. Licences register updated.
8. **Isaac Sim** (python_backend/isaac/aeraguard_isaac_scene.py, R/utils_isaac.R, `import-isaac`): scene from the site
   twin, Replicator script built from plain shapes, importer with conditions. Not run here (no GPU).
9. **Cost per site** (M4 > Report and showcase, `cost_model`, R/utils_cost.R): whole-life cost per site from the
   siting planner and the 125-site estate roll-out; inputs editable with basis assumption / quote / agreed. Final
   report uses it.
10. **Project · Records** (R/utils_project.R): RAID log (Q10 risks, 12 Feb gate), timesheets and cost register against
   the plan and Q12 budget, milestones and payments, the Monitoring Officer's monthly evidence pack (zip), and the
   Needs revision register.

Fixes:
- the drone API read the simulator options from `sim` while the console sends `sim_opts`, so the console's wind never
  reached the simulator (and the 1.7.1 wind test ran in calm air);
- the node's tracker started a second track when two sensors saw the same drone in one update (now one sensor at a time).

## 1.7.1 (23 December 2026)

Wind fixes in the test drone controller, found while porting it to the phone app (AeraGuard Perimeter 1.0.9):
- `python_backend/drone/sim.py`: the simulator reports ground velocity (`vgx`/`vgy`, wind included), as a real Tello
  does; before, it reported air velocity, so dead reckoning drifted (129 m p95 in the phone port's wind test).
- `python_backend/drone/frames.py`: the estimator learns `wind_e`/`wind_n` from measured minus commanded velocity
  (time constant 6 s, only when moving at 0.15 m/s or more), and the blend adds it.
- `python_backend/drone/control.py`: PathFollower and `go_to` command air velocity = wanted ground velocity minus the
  estimated wind (return to launch stalled short of the pad in wind before).
- `python_backend/drone/test_drone.py`: the wind test connected with `sim` instead of `sim_opts`, so the wind was never
  applied; fixed, plus a check that the estimate error stays under 6 m p95 in wind.
- `pytest python_backend/drone`: 7 passed.

## 1.7.0 (23 December 2026)

- Animated architecture diagrams (docs/GUIDE_animated_story_diagrams.md): ten designs with stories in `diagrams/`,
  `R/utils_story.R` (parse, round trip, checks, layout, still SVG, story plan with notes, `story_box`),
  `www/story/story.js` + `story.css` (one-clock engine, moves build / flow / spotlight / overload / scale / drill /
  swap / result, speed 0.25x-2x slider, scene list, reduced motion, Wide and LinkedIn 4:5 recording).
- New tab Overview > How it works (60 modules); diagrams under ten tabs (`STORY_FOR_MODULE`, `module_ui()`).
- `section_box(collapsed =)`.
- Tests: test-story.R; tests/e2e_story.py.

## 1.6.0 (22 December 2026)

- New group **Meta Quest · 3D** with the Quest 3D tab (59 modules): a WebXR viewer for the Meta Quest 3 and a preview.
- `R/utils_quest.R`: scene (maps as layers), live and dashboard builders; one writer per console; the server.
- `python_backend/quest_server.py`: HTTPS server, self-signed certificate made on first start (cryptography or
  openssl), X-Quest-Token on every data call, static files only, read only.
- `www/quest/`: index.html, quest.js, vendor/three.module.min.js r170 and OrbitControls (MIT).
- Drone controller: `GET /config` (read only) so the scene can draw the geofence and no-fly volumes.
- `api_manager$is_open(module_id)`.
- Tests: test-quest.R; tests/e2e_quest.py.

## 1.5.0 (22 December 2026)

- New section Jetson · Live > Test flights with two tabs, **Drone control** and **Detection check** (58 modules).
- Drone controller `python_backend/aeraguard_drone.py` + `python_backend/drone/` (Tello SDK link, simulator,
  frames and dead reckoning, planner, path follower, safety supervisor, local HTTP API with a token, flight logs).
  Commands: `serve`, `plan`, `selftest`.
- `R/utils_drone.R`: starts and stops the controller (processx), calls its API, relays the drone to the demo hub or a
  simulating Jetson, adds flights as ground truth, and the detection check.
- Demo hub: `set_external()` for targets flown from outside (dropped 3 s after the last update); `sorties_on`.
- HubState: `send()` on the live link.
- Every drone command is in the audit trail with who sent it.
- Tests: test-drone.R; tests/e2e_drone.py; module counts 58.
- Needs the Jetson node 1.0.2 for the drone to appear in a simulating Jetson's world.

## 1.4.0 (22 December 2026)

- New group **Jetson · Live** (5 tabs, 56 modules in all) for the AeraGuard Jetson node (`aeraguard_jetson` 1.0.1,
  Jetson Nano now, Orin later) on the same Wi-Fi:
  - **Connect**: finds the Jetson (its UDP beacon on 8445 and a scan of port 8444, `python_backend/jetson_discover.py`,
    standard library only, no token sent), shows its certificate fingerprint to compare, pins it, connects the live
    feed, remembers address and pin (never the token), compares the Jetson's site file with the console's.
  - **3D prison**: walls at their height, wings (assumed height), yards, camera masts with fields of view, acoustic
    range, detection rays, live tracks at their height with trails, next 3 s, drop zones; three viewpoints.
  - **Cameras**: newest frame of each camera with the detector's boxes, camera health, evidence crops.
  - **Node health**: board, JetPack, temperatures, GPU / CPU / RAM / disk, frame and detector rates, SAPIENT links,
    warnings, trends.
  - **Objectives**: the application's success criteria measured live, with a JSON download.
- The hub link pings every 5 s: round trip, clock offset, snapshot lag, detection age (`HubState$timing`).
- Fixed, found by connecting to the Jetson:
  - SAPIENT status refused the Jetson's self-signed certificate. HTTPS calls to the hub now pin its public key
    (curl `pinnedpublickey`) with the live feed's pin.
  - M1 SAPIENT read the hub address from the session, not the shared hub, so a second browser had no token. It now
    uses the hub's settings and refreshes every 10 s when a Jetson is connected.
  - The evidence chain showed "broken" when the console joined a running hub part-way.
    `verify_received_chain()` verifies from the first item received and says so; tampering is still caught.
- Tests:
  - 56 test files, 798+ expectations, all pass, including a live run against a Jetson node (`AERAGUARD_TEST_JETSON_URL` /
    `_TOKEN`).
  - Browser: `tests/e2e_jetson.py` 18/18; `tests/e2e_console.py` 20/20 on the demo hub and again while connected to the
    Jetson.

## 1.3.0 (22 December 2026)

- New group **Lab · Open tools** (6 tabs) and **M1 > SAPIENT check**: 51 modules. Only tools and data whose licences
  allow commercial use; register in Lab > Licences. Python backend `python_backend/aeraguard_lab.py` + `lab/`,
  requirements in `python_backend/requirements-lab.txt`; Dstl SAPIENT proto files (Apache-2.0) included.
- Line of sight (twin, siting, heatmaps, drop prediction) uses Environment Agency LiDAR when loaded for the site.
- Licences register flags Ultralytics YOLO as AGPL-3.0 (conditions for commercial use).
- Fixed while testing: the audit wrapper dropped extra arguments of the job starter (lab jobs failed in the running
  app only); lab downloads before any build; a fusion map parse error; result files mixed with input files.
- Tests: 50 tests, 695 expectations, all pass (real lab runs and lab tabs drawn from real results); browser test 20/20.

## 1.2.0 (22 December 2026)

- Platform layer from the Atera AV Suite Shiny 6.1: sidebar sections with tabs across the page, Save bar (PNG, PDF,
  SVG, CSV; download or console folder), connection lights, Today on the Overview, header search by name or purpose
  with recent tabs, read aloud / text size / dark mode / full screen, What's new.
- New System section in Connections: Connections, Debug Console (session files, Diagnostics zip with no secrets),
  Audit, Hub events (was Log), What's new. 44 modules.
- Offline answers for BigQuery reads, the Google map session and the hub's SAPIENT status.
- Hub link: certificate pinning (same pin as the phone) and a watchdog that reconnects a silent link.
- Sign-in shows a waiting message while the console opens.
- **Fixed: the console stopped when a browser session opened** (1.1.0 too): the session start read the shared state
  outside a reactive context. The 1.1.0 check only fetched the page; 1.2.0 is checked in a real browser session.
- Fixed: module boxes drew over their section card.
- Tests: 38 tests, 554 expectations, all pass; browser tests `tests/e2e_console.py` (15/15) and
  `tests/e2e_signin.py` (5/5).

## 1.1.0 (22 December 2026)

- New tab group **AI · Detector** (7 tabs): Python and models, Datasets, Synthetic data, Labelling, Training,
  Evaluation, Inference. Python backend `python_backend/aeraguard_yolo.py` (Ultralytics YOLO, OpenCV), R bridge
  `R/utils_yolo.R` with background jobs and progress; open dataset list `config/datasets_public.yml`.
- M1 > Detector shows the latest detector-lab evaluation (DEMO rows only until there is one).
- Optional sign-in (`R/utils_auth.R`): modules start only after a listed user signs in.
- Automatic BigQuery uploads with retry (`R/utils_queue.R`), status and "Upload pending now" in Connections > Google.
- Console log written to daily files (kept 30 days), downloadable from Connections > Log (from the phone's session log).
- Tests: 31 tests, 480 expectations, all pass (real YOLO pipeline included).
- Fixed: the Python finder resolved a venv's symlink to the system Python.

## 1.0.0 (20 December 2026)

First version: the R Shiny counterpart of the AeraGuard Perimeter phone app v1.0.5, built on the Atera AV Suite
Shiny v6.0 structure (module registry, R6 loader, shared `api_manager`, shinydashboard, testthat).
- 33 modules in the phone's tab groups: Overview, Plan · Hurn, M1 to M4, Connections.
- Shared hub for every browser session: built-in demo hub (port of `demo_hub.dart`) or the real hub's WSS live feed
  (optional `websocket` package), eight feed levels, alerts and acknowledgements in sync with the phones.
- Staff-alert console: red banner on every page, beep and browser notification, acknowledge from any page.
- Planning model shares its defaults with the phone (`config/equipment_defaults.json`, generated from
  `equipment.dart`); the 16 QinetiQ answers are identical word for word (tested against the phone's output).
- Evidence chain compatible with the phone: packs verify in both directions (tested with a phone-made pack).
- Hurn site centred on 50.79972568363214, -1.831941627669585 with Bournemouth Airport; the layout follows the test
  location; sensor positions can be edited and saved from the Siting planner.
- BigQuery (`bigrquery`), Drive (`googledrive`) and Google Map Tiles, all optional.
