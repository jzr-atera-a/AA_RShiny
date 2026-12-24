# AeraGuard Console (R Shiny, v1.9.2)

Hub console for **AeraGuard**, Atera Analytics' counter-drone project (CfI: Counter UAS Demonstrations in Prison
Environments, 1 February to 31 March 2027). It is the R Shiny counterpart of the **AeraGuard Perimeter** phone app
(v1.0.5): the same tab groups, the same hub live feed, the same records. It is also the separate **staff-alert hub
console** in the plan: alerts show on every page and can be acknowledged here or on any phone.

Structure follows the **Atera AV Suite Shiny v6.0** app: `modules/_module_registry.yml` + R6 `ModuleLoader`, one file
per module (`<id>_ui` / `<id>_server`), a shared `api_manager`, shinydashboard, the Atera theme, testthat. Since 1.2.0
it also has the **v6.1 platform layer**: sections with tabs across the page, the Save bar, connection lights, Today,
header search, What's new, session logs with a Debug Console, an audit trail and offline answers.

## Run

```r
shiny::runApp(".")            # from this folder; opens on http://localhost:3838
```

On Windows, double-click `START_CONSOLE.bat`. Packages: see SETUP_GUIDE.md.

The console starts on the **demo hub** (simulated drones and birds on the Hurn layout, labelled DEMO everywhere), so
every tab works with no hardware. Switch to the real hub in Connections > Hub.

## Tab groups (60 modules + Overview home)

| Group | Modules |
|---|---|
| Overview | Home (milestones, group cards), Live status |
| Jetson · Live | Connect; Live view: 3D prison, Cameras; Node and objectives: Node health, Objectives; Test flights: Drone control, Detection check |
| Meta Quest · 3D | Quest 3D (WebXR viewer for the Meta Quest 3, with a preview) |
| Plan · Hurn | Test site, Equipment, Drones, QinetiQ answers, Brief check |
| M1 · 12 Feb | Sensor nodes, Acoustic sensor, Detector, SAPIENT, SAPIENT check, Gate |
| AI · Detector | Python and models, Datasets, Synthetic data, Labelling, Training, Evaluation, Inference |
| Lab · Open tools | Sensing labs: Acoustic lab, Radar and RF; Fusion and terrain: Fusion lab, Terrain (LiDAR), Flights; Licences |
| M2 · 26 Feb | Live picture, Alerts, Evidence log, Digital twin, Siting planner, Track replay |
| M3 · 12 Mar | Flight plan, Test drones, Metrics, Heatmaps, Pre-compliance, Documents |
| M4 · 31 Mar | Install, Test days, Results, Final report, Showcase |
| Connections | Links: Hub, Google, Drones, Quest server; System: Connections, Debug Console, Audit, Hub events, What's new |

Each group is split into sections in the sidebar (for example M2 has Live and Twin and siting); a section's tabs run
across the top of the page. The sections are listed under `sections:` in the registry.

Add a module: write `modules/<id>.R` with `<id>_ui(id)` and `<id>_server(id, api_manager)`, add one line to the registry.
Move to another module from code with `api_manager$navigate("<id>")` (it opens the section and the tab). Add the
module to a section in the registry, or it gets a section of its own.

## New in 1.9.0: hardware data simulated, with a legend

Anything that needs hardware, a test lab or the trial days is simulated so every tab, check and report can be tried
end to end, and carries the purple **SIMULATED · REPLACE WITH HARDWARE DATA** legend. Project > Needs revision lists
all 15 items and what replaces each; tick one when the real data is in. New: SAPIENT tasking from Fusion hub, the
harness emulation (Lab > SAPIENT check), a simulated commercial radar, Lab > Motion classifier, the recorded footage
check (AI > Detector), simulated Isaac output, pre-compliance sheets, install rehearsal, trial days and independent
results, Jetson speed estimates, thermal cameras and a tamper rehearsal.

Records are encrypted at rest when `AERAGUARD_DATA_KEY` is set to 64 hex characters (keep a copy of the key; without
it the records cannot be read). Make one with: `Rscript -e "cat(paste(openssl::rand_bytes(32), collapse=''))"`.

## New in 1.8.0: the application's gaps closed

| Gap | Where | Notes |
|---|---|---|
| 1. One fusion hub for every SAPIENT sensor | Jetson · Live > Connect > Fusion hub | Hub computer runs aeraguard_jetson in mode `fusion` |
| 2. Two drones tracked at once | Drone control > Two drones at once; M3 > Test drones (DJI logs) | Separation checked before and during flight |
| 3. Airframe class and visible payload | AI · Detector; tracks and alerts | multirotor, fixed_wing, hybrid_vtol, bird, payload |
| 4. Evidence encrypted on site | Jetson node; Node health | AES-256-GCM, key per site |
| 5. Tamper-alarmed housing | Jetson node; Node health; alerts | GPIO switch |
| 6. Privacy (collateral intrusion) | Jetson · Live > Cameras > Privacy masks | Drawn per camera |
| 7. Detector licence fit for delivery | AI · Detector > Training (torchvision) | Ultralytics for research only |
| 8. Isaac Sim synthetic scenes | AI · Detector > Synthetic data | Needs an RTX PC |
| 9. Whole-life cost per site | M4 > Report and showcase > Cost per site | Inputs marked assumption / quote / agreed |
| 10. RAID log, timesheets, MO evidence pack | Project · Records | Monthly zip for the Monitoring Officer |

Anything that needs a person, data, hardware or a change of wording carries a red **NEEDS REVISION** label and is
listed in Project > Needs revision.

To use the permissive detector, point the console at a Python with `torch` and `torchvision` (both BSD-3-Clause):
`ai.python_path` in config/console_config.yml or `AERAGUARD_PYTHON`.

## How it works: animated architecture diagrams (new in 1.7.0)

Ten diagrams, built to `docs/GUIDE_animated_story_diagrams.md`. Each is a still design by default; **Animate** opens
the player: Play / Pause / Restart, a speed slider (0.25x, 0.5x, 1x, 2x), the scene list (jump to any scene), the
legend, and the app's notes on anything it changed in the story. **Record video** makes a Wide 16:9 or LinkedIn 4:5
video (MP4 where the browser can, otherwise WebM).

| Diagram | Under the tab |
|---|---|
| AeraGuard end to end | Overview > Live status |
| From detection to staff alert | M2 > Alerts |
| SAPIENT messages to the Dstl ASM | M1 > SAPIENT check |
| The evidence chain | M2 > Evidence log |
| Inside the Jetson node | Jetson · Live > Node health |
| Training the drone detector | AI · Detector > Training |
| Flying the test drone | Test flights > Drone control |
| The console in the Meta Quest 3 | Meta Quest · 3D > Quest 3D |
| Fusion lab | Lab · Open tools > Fusion lab |
| Self-verification (M3) | M3 > Metrics |

All ten are also in Overview > How it works, with the design text each was made from.

- **Truth / story / motion.** `diagrams/<id>.txt` holds @component and @connection blocks (the design) and @scene
  blocks (the story). `R/utils_story.R` checks the design, lays it out from its columns and rows, draws the still SVG
  and turns the story into a plan (`story_plan`). The plan follows the guide's rules: packets only on links that exist;
  a missing hop is re-routed (up to 4 links) or dropped; replies only on two-way links; scale only after an overload
  on the same block; drill needs 2-5 parts; swap needs the new technology; captions are cut to 16 words. Every change
  is listed as a note under the player. `www/story/story.js` is the one engine (plain SVG + JS, no libraries).
- **Motion.** One clock drives pause, speed and recording. Packets move at 160 px/s along the drawn path, in the
  link's colour, and fan out at a block. Blocks build in the order data reaches them. One thing moves at a time; each
  scene holds 900 ms + 55 ms per caption word. No random positions or timings: the same story gives the same frames.
- **Video.** Each frame is drawn into a canvas at 30 fps, paced to wall time. LinkedIn 4:5 has the title band, large
  captions and the legend, and the frame follows the scene's blocks.
- To add a diagram: write `diagrams/<id>.txt`, then add `<module> = "<id>"` to `STORY_FOR_MODULE` to show it under a tab.

## Meta Quest · 3D (new in 1.6.0): the console in the headset

The Quest 3D tab runs a small HTTPS server on this computer (`python_backend/quest_server.py`, standard library;
port 8450) for the Quest Browser on the site Wi-Fi. The headset opens `https://<this computer>:8450/quest/#k=<token>`
(the tab shows it), accepts this computer's own certificate once (fingerprint shown), and presses Enter AR or Enter VR.

- **On the table** (fixed in the room, local-floor, 0.85 m high, in front of where the session starts): the prison
  (walls, wings, yards), names, sensors with camera fields of view, the restricted zone, LiDAR terrain (when loaded
  in Lab > Terrain), camera coverage from the siting model, and heatmaps of detections, missed truth and false tracks.
- **Live:** system tracks with labels, trails, detection bearings, pulsing alerts at wall crossings.
- **Test drone:** geofence and ceiling, no-fly volumes, the planned path as a tube with a replay drone, the flown
  path, the live drone with its position uncertainty, seen / missed points.
- **Dashboards in the air** round the table (up to 8 of 12): live picture, staff alerts, project objectives, test
  drone, flight plan, detection check, M3 metrics, coverage, sensors, milestones, link timing, Jetson node.
- **Controls:** trigger or pinch selects (menu buttons, a dashboard to bring it closer); grip turns the table;
  thumbstick turns and zooms. The menu panel chooses layers and dashboards; heights can be exaggerated x1, x2, x4.
- **Data:** the console writes `data/quest/scene.json`, `live.json` (every second) and `panels.json` (every 3 s);
  only the console writes them. The page holds no data: every data call needs the token header; the token stays
  in the address after `#`, which browsers never send. New token cuts off a headset.
- **From the earlier Quest work:** bundled three.js (r170, MIT) so no internet is needed; placement from a fixed
  origin, never the head position; the page uses the host that served it; text drawn in the scene; trigger
  selects and grip turns, as on the AV Suite tabletop viewer.

The tab shows the same page as a preview, fed from the same data through the Shiny session.

## Test flights (new in 1.5.0): our own programmable drone, flown and detected

Jetson · Live > Test flights flies a low-cost **Tello** from the console and checks that the system sees it.

- **Drone:** Ryze Tello EDU or DJI RoboMaster TT (Tello SDK 2.0 / 3.0; 87 g; joins the site Wi-Fi in station mode;
  mission pads for position fixes). A plain Ryze Tello (SDK 1.3) works too but only on its own Wi-Fi, so this
  computer needs a second Wi-Fi adapter. With no drone, the **built-in simulator** (same SDK over UDP, wind and gusts,
  battery, the 15 s auto-land) stands in.
- **Controller:** `python_backend/aeraguard_drone.py` (Python standard library only), one per console, on
  127.0.0.1 with a random port and token for each start. Commands on UDP 8889, state on 8890 at 10 Hz.
- **Path planning (from our earlier apps):** patterns (perimeter orbit, wall crossing, approach and retreat, lawnmower,
  ladder, figure of eight, your own waypoints); A* on a 2 m grid round no-fly zones (wings to roof + 5 m, optionally
  the whole perimeter) inside the geofence; string pulling, rounded corners; a trapezoid speed profile with corner
  limits; a battery budget with reserve and turn-back point (the AV Suite range planner).
- **Following:** 20 Hz pure pursuit with cross-track correction, height PID, yaw along the path, waypoint acceptance
  radius and command watchdog (the robot project); dead reckoning from the drone's velocity and the sticks sent,
  with the position uncertainty shown; fixes from mission pads or over the launch point.
- **Safety:** geofence and ceiling return to launch (10 m beyond the fence: land), battery 25 % returns and 12 %
  lands, no state for 1.5 s holds, keyboard sticks stop 0.5 s after the last key, 90 C lands, off the path 15 s
  returns; an emergency stop (motors off) behind a confirmation. Preflight checklist before takeoff.
- **Manual control:** keyboard W/A/S/D, R/F, Q/E or the on-screen pad, and single steps (20-500 cm).
- **Seen by the system:** the drone's position goes to the demo hub (sensed like its own drones) or, as
  `{"type":"sim_truth"}`, to a Jetson running in simulate mode (node 1.0.2). With a real Tello and a live Jetson the
  cameras see the real drone. Every flight is saved as CSV (time, lat, lon, alt first) under `data/drone/flights` and
  added as ground truth for M3 Metrics.
- **Detection check:** the flight against the system's tracks: share of points seen, by range from the nearest
  camera, time to first detection, position error, share classed as a drone, track IDs, and alerts against the
  wall crossing.

## Jetson · Live (new in 1.4.0): the console and the Jetson node on the same Wi-Fi

The AeraGuard Jetson node (`aeraguard_jetson`) is the site hub. Its live feed is the one the console already reads,
so Live picture, Alerts, Evidence log, Sensor nodes and Metrics work on it unchanged. The new tabs add:

- **Connect**:
  - finds the Jetson (beacon and port scan, no token sent)
  - shows its certificate fingerprint for you to compare, then pins it
  - connects the feed
  - compares site geometry between the two copies
- **3D prison**: the site twin in 3D with the Jetson's live tracks, the cameras' fields of view and detection rays.
- **Cameras**: the newest frames with detector boxes, and the evidence crops.
- **Node health**: the Jetson's board, temperatures, loads, frame and detector rates, and SAPIENT links.
- **Objectives**: the application's success criteria measured live:
  - 2+ drones tracked at once
  - perimeter crossing to alert under 2 s
  - telemetry under 200 ms
  - evidence logged with images
  - SAPIENT passing
  - a secure link
  - two-sensor confirmation
  - availability

Every HTTPS call to the Jetson pins its certificate's public key with the same pin as the live feed (`R/utils_jetson.R`).

## Lab · Open tools (new in 1.3.0): only tools and data whose licences allow commercial use

Install once: `pip install -r python_backend/requirements-lab.txt` (same Python as the detector lab). Backend:
`python_backend/aeraguard_lab.py` (one JSON answer per command; long commands run as background jobs).

- **M1 > SAPIENT check**: builds BSI Flex 335 v2.0 Registration, StatusReport, DetectionReport and Alert messages
  from the site's sensors and the hub's detections with Dstl's own proto files (Apache-2.0, in
  `python_backend/sapient/proto`); checks them with the rules of the Dstl test harness (mandatory fields read from the
  schema, ULID / UUID ids, ICD version, confidences, the SAPIENT taxonomy, location or range-bearing, a region in each
  mode's task); frames them as the harness does (4-byte little-endian length + protobuf); sends them to a local test
  node, to the Dstl BSI Flex 335 v2 Test Harness (Windows; sensor port 14000 by default) or to any fusion node, one
  connection per sensor, registration first, and shows each RegistrationAck; checks captures from real nodes.
- **Acoustic lab**: Acoular (BSD) simulates the UMA-16 v2 (4 x 4, 42 mm) hearing a moving drone at physical levels
  (source dB SPL at 1 m, background dB SPL, spreading and air absorption: the SNR follows from the range) over wind,
  traffic, birds, a propeller aircraft or quiet; pyroomacoustics (MIT) finds the bearing (NormMUSIC / MUSIC / SRP);
  scikit-learn trains drone / no drone on the 16-channel sum; real WAV recordings can be added (Svanström audio,
  CC BY 4.0, or our own). Results by background, range and SNR.
- **Fusion lab**: Stone Soup (Dstl, MIT) tracker (EKF + global nearest neighbour; tracks start from camera or radar,
  acoustic bearings update them) on simulated detections from the site's sensors; drones inbound / loiter / fast-low /
  zigzag and birds; drone time tracked, time to first track, false tracks per hour, position error, GOSPA, track Pd by
  range; what-if: without the acoustic node, with a radar, cameras turned inward.
- **Terrain (LiDAR)**: Environment Agency 1 m DSM (and DTM) GeoTIFF tiles (OGL v3) -> a height grid in the site frame;
  when switched on, the twin, siting planner, heatmaps and drop prediction use it in line of sight; viewsheds per
  sensor at a chosen drone height.
- **Flights**: simulated M3 patterns (inbound, orbit, lawnmower, altitude ladder, high-low) with acceleration limits,
  wind and GPS noise, and PX4 logs (.ulg, pyulog) from a real PX4 drone or PX4 + Gazebo on your PC, as ground truth.
- **Radar and RF** (only for those kit options): micro-Doppler and 2.4 GHz energy-pattern simulations, classifiers,
  importers for the KTH 77 GHz (CC BY 4.0) and DroneRF (CC BY 4.0) datasets. Nothing is demodulated.
- **Licences**: every tool and dataset with its licence and whether commercial use is allowed. Not used, because
  non-commercial or research-only: ESC-50, the DADS audio collection, OpenSky data, Anti-UAV, Drone-vs-Bird.
  Note: Ultralytics YOLO (detector lab) is AGPL-3.0: commercial use needs the source of what is built on it published,
  or Ultralytics' Enterprise licence.

## Platform (new in 1.2.0, from the Atera AV Suite 6.1)

- **Today** on the Overview: unacknowledged alerts, a broken evidence chain, the hub link, the next milestone, open
  gate checks, kit over budget or licence to confirm, no detector evaluation, failed uploads, services down, errors
  logged this session, offline answers in use. Each item opens the tab that fixes it.
- **Connection lights** under the menu (hub, BigQuery, Drive, Google maps, Python, Quest server, records folder),
  checked when a group that needs the service is first opened; Connections > System > Connections has the reasons.
- **Save bar** on every page: page PNG or PDF, every chart as PNG or SVG, the data as CSV; download, or save to the
  console folder `data/Saved/<Group>/<Section>/` (`ATERA_SAVE_DIR`).
- **Header**: search by tab name or purpose (recent tabs first), read the page aloud, text size, dark mode, full screen.
- **Debug Console**: this run's log and older session files (`data/logs/`, newest kept), level filter, and a
  Diagnostics zip that leaves out tokens, keys, password hashes and user names.
- **Audit**: one JSON line per record save, upload, acknowledgement, job and saved file (`data/_audit.log`).
- **Offline answers**: BigQuery reads, the Google map session and the hub's SAPIENT status are cached; when a service
  is unreachable the last answer is used and labelled.
- **Hub link**: pin the hub's certificate (`hub_cert_sha256` or `hub_cert_pem`, the same pin as the phone); a wrong
  certificate refuses the link. A watchdog reconnects a link that goes silent.

## AI · Detector (new in 1.1.0): supervised learning of the drone detector

The M1 detector (drone vs bird, daylight and thermal) is trained and evaluated here with Ultralytics YOLO in Python
(`python_backend/aeraguard_yolo.py`, called by `R/utils_yolo.R`; long steps run in the background with live progress).

1. **Datasets**: open datasets with licence and how close each is to our kit (the Svanström multi-sensor set uses a
   FLIR Boson 320 x 256 thermal core plus visible video and audio, the closest to our cameras and acoustic node;
   Anti-UAV gives paired RGB-thermal, day and night). Importers: Anti-UAV folders, any YOLO folder (with a class map),
   frames from a video. Splits are stratified by camera and lighting.
2. **Synthetic data**: labelled images of three quadcopter sizes and a fixed-wing, plus birds as hard negatives, at
   any heading, camera elevation, distance (log-uniform), frame position, lighting (day, overcast, dusk, backlit,
   night with navigation LEDs) and background (trees, buildings, a prison wall, sky). Thermal images imitate a
   256 x 192 LWIR core: hot motors and battery, blur, fixed-pattern noise, white-hot, occasional thermal crossover.
3. **Labelling**: drag boxes on real footage (Tello EDU, operator flights), choose drone or bird, record the conditions.
4. **Training**: transfer learning from YOLO11n/s or YOLOv8n/s with augmentation for lighting, angle, scale and
   position; loss and mAP curves per epoch; stop at any time.
5. **Evaluation**: precision, recall, mAP50 and mAP50-95 overall and by camera, lighting, distance band, view angle,
   elevation, position and source; the weakest groups are named; rows go to BigQuery `model_evaluations` and to M1 > Detector.
6. **Inference**: run a model on images, a folder or a video; boxes, counts and a detections CSV.
7. **Python and models**: backend check (Ultralytics, PyTorch, GPU), trained models, ONNX export for TensorRT on the Jetson.

Synthetic images start the work in week 1; real footage must make up the test set before any number is reported.

## Sign-in and automatic uploads (new in 1.1.0)

- Optional sign-in (`auth` in the config or `AERAGUARD_AUTH` / `AERAGUARD_USERS`): no module starts, so no data reaches
  the browser, until a listed user signs in; passwords are kept only as SHA-256 hashes; the name is recorded on acks.
- Automatic BigQuery uploads (`uploads.auto_bigquery`, Connections > Google): new alerts, evidence items and model
  evaluations every minute; what was sent is remembered, so failures are retried, like the phone's offline queue.
- Console log also written to `data/logs/console_YYYYMMDD.log` (kept 30 days), like the phone's session log.

## How it lines up with the phone app

| Phone (Dart) | Console (R) | Notes |
|---|---|---|
| `core/geo.dart`, `twin.dart` | `R/utils_geo.R`, `R/utils_twin.R` | Same constants and rules (wall crossed, heading, drop, line of sight, planner) |
| `core/live_feed.dart`, `hub_client.dart` | `R/utils_live_feed.R`, `R/utils_hub.R` | Same messages, eight levels, `X-Atera-Token`; acks go through the hub to every client |
| `core/demo_hub.dart` | `R/utils_demo_hub.R` | One demo hub per console, shared by every browser |
| `core/evidence.dart` | `R/utils_evidence.R` | Same SHA-256 chain; packs verify in both directions |
| `core/metrics.dart`, `heatmap.dart` | `R/utils_metrics.R` | Matching within 30 m and 0.75 s |
| `core/equipment.dart` | `R/utils_equipment.R` + `config/equipment_defaults.json` | Defaults generated from the Dart model; answers identical word for word |
| `core/bq_schema.dart` | `config/bigquery_schema.json` + `R/utils_google.R` | Same 15 tables and 2 views |
| `assets/sites/*.json` | `sites/*.json` | Same files |
| Plan JSON (`aeraguard.equipment_plan.v1`) | Equipment > Download / Load | A plan copied on the phone loads here, and the reverse |

What stays on the phone: flying the test drones (it must be next to them on their Wi-Fi, with the emergency stop) and
the Quest 3 server (token and certificate stay on the phone). The console imports flight logs as ground truth and
prepares the showcase scenario.

## Records

Kept as JSON in `data/` (or `$AERAGUARD_DATA_DIR`): equipment plan, checklists, test-day log, report status, trial
results, flights, gate sign-off, SAPIENT harness runs, saved sensor positions. `data/` is not in git.

## Checked (22 December 2026, R 4.3.3, shiny 1.8; Python 3.13, Ultralytics 8.4, PyTorch 2.16 CPU; Chrome)

1.7.0: `Rscript tests/testthat.R`: 70 tests, 1315 expectations, 0 failed (new test-story.R: all ten designs and
stories pass with no changes; text round trips; a story with deliberate mistakes is repaired with notes: no build
first, unknown move, unknown id, hop with no link (re-routed), reply on a two-way link, hop that cannot be routed,
drill with no parts, scale without an overload, copies clamped, swap with no technology, long caption, too many
scenes, no scenes). Browser `tests/e2e_story.py` 30/30 in headless Chrome: every scene of all ten diagrams played in
order, with a screenshot at the end of each scene (and in the middle of drills, flows, overloads, scales and swaps),
looked at; the same frame at the same time on a repeat run; the speed slider gives 0.25x, 0.5x, 1x and 2x on the
clock; pause stops it; the same end state at 0.25x and 2x; the scene list jumps; a LinkedIn 4:5 MP4 recorded at 2x
(18 s for an 18 s story). Not done here: a real LinkedIn upload.

1.6.0: `Rscript tests/testthat.R`: 65 tests, 949 expectations, 0 failed (new test-quest.R: scene layers, live and
dashboard files with and without data, and the HTTPS server: token needed, wrong token refused, path traversal
refused, read only). Browser `tests/e2e_quest.py` 19/19 in headless Chrome with WebGL: simulated drone flying, the
preview draws the prison, maps, tracks, drone and planned path and 7 dashboards; the menu switches layers and
dashboards; the headset page over HTTPS refuses data without the token and draws the scene with it; the console
counts the viewer. Not tested: a real Meta Quest 3 (immersive AR / VR, controllers, hands).

1.5.0: `Rscript tests/testthat.R`: 61 tests, all pass (new test-drone.R: detection check, demo hub sensing an
external target, flight logs as truth, and the real controller started from R and flown in its simulator);
`pytest python_backend/drone/test_drone.py`: 7 pass (SDK, frames, estimator, planner round no-fly zones, safety,
link against the simulator, a figure of eight in wind under 6 m cross-track p95); `aeraguard_drone.py selftest`
passes; browser test `tests/e2e_drone.py` 13/13 (connect simulator in wind, plan, preflight, takeoff, mission,
keyboard take-over, return and land, flight saved, Detection check 87 % seen, 3 m median error, one track, alert
1.7 s after the wall crossing). Maps were not drawn in that run (a stub leaflet package in the test install). Not
tested: a real Tello (no drone here).

1.3.0: 50 tests, 695 expectations, all pass, with the real lab run (SAPIENT messages checked and accepted by a test node, acoustic
simulation / training / bearings, Stone Soup fusion, a British National Grid GeoTIFF turned into the line-of-sight
grid, simulated and PX4 flights, radar and RF training) and the lab tabs drawn from real results; browser test 20/20
including the SAPIENT self-test, a fusion run, a LiDAR grid and the Python check. Not checked here: the Dstl harness
itself (Windows only), real Environment Agency tiles, real recordings, PX4 SITL.

1.2.0: 38 tests, 554 expectations, all pass, plus two browser tests in headless Chrome against the running console:
`tests/e2e_console.py` (15/15: What's new, Today, all 44 tabs open with no Shiny error, lights, evidence chain,
search by purpose, Save bar download and console folder, dark mode, Debug Console, Diagnostics zip has no secrets,
audit, no browser errors) and `tests/e2e_signin.py` (5/5: wrong password refused, console opens after sign-in).
Certificate pinning was tested against a local TLS server (right pin accepted, wrong pin refused, link refused).

Earlier checks (1.1.0):

- `Rscript tests/testthat.R` (see the count in CHANGELOG.md), including, as before, the phone's core cases, the 16
  QinetiQ answers word for word, a phone-made evidence pack, the demo hub on both sites, the whole UI and every module
  server and output, and interactions; new: label round trip and manifest updates, the open dataset list, sign-in,
  the upload queue, and the **real detector pipeline run through the console's own job mechanism**: 60 synthetic
  daylight and thermal images, stratified splits, one YOLO11n training epoch in the background, per-condition
  evaluation, model registry, BigQuery evaluation rows and inference.
- A longer manual run: 240 synthetic images, 3 CPU epochs (88 s) gave mAP50 0.41 on the test split, daylight 0.60 and
  thermal 0.31: the per-condition view already shows thermal and long range as the weak groups (synthetic data only;
  not a performance claim).
- `shiny::runApp(".")` serves the page with its CSS and JS.

Not checked here: training on a GPU, the open datasets themselves (not downloaded here), the real `leaflet` package (not installable in the build workspace; a call-recording stand-in
was used to exercise the map code, so map rendering itself needs a first look on your PC), a browser session,
`websocket` to a real hub, BigQuery, Drive and the Map Tiles API. (1.2.0: a browser session is now checked, see above;
the maps in that run used the stand-in, so they still need a first look on your PC.)
