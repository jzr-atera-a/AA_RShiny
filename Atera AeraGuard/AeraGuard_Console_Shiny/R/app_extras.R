# R/app_extras.R
# Version, What's new, the Today rules and tab search (Atera AV Suite 6.1 /
# Atera Operations Hub pattern), with AeraGuard's own rules and keywords.

APP_VERSION <- "1.9.2"

WHATS_NEW <- list(
  list(version = "1.9.2", date = "23 Dec 2026", items = c(
    "Fixed: Digital twin and other maps stopped with \"Unknown tile provider 'Esri.WorldBoundariesAndPlaces'\" (that name is not in every leaflet version). Map layers now use the tile addresses directly.",
    "Fixed: Python not found on Windows. 'python' on the PATH was Windows' Microsoft Store shortcut (exit 9009); it is skipped, and Python is looked for in the usual install folders and the py launcher. Connections > Settings > Python: Find Python, check the lab packages, and the commands to set them up in this app's folder. Errors say which package is missing.",
    "Simulated alerts, the beep and browser notifications are off when the console starts; switch them on in Connections > Settings.",
    "Fixed: the first item at the top of the sidebar was hidden under the header (the header grew to two lines). The header stays one line and the sidebar always starts below it. The first item is now 'Home'.",
    "The Quest server check is optional: no address set by default, and an unreachable one is shown as Attention, not logged as a failure.",
    "Fixed: 'cannot open file ... logs ... Permission denied' warnings while a lab job ran on Windows (the log is locked while Python writes it).")),
  list(version = "1.9.1", date = "23 Dec 2026", items = c(
    "Fixed: Acoustic lab, Flights (simulate a drone's path) and other lab buttons ended the session on Windows with \"input string is invalid UTF-8\". Python now always writes UTF-8, the console repairs any text that is not, and a failing button shows its error instead of closing the app.",
    "Lab, AI and SAPIENT commands run in the background with a 'working' note: the other tabs and other browsers keep drawing meanwhile (before, the whole console froze until Python finished, up to 15 minutes for training).",
    "Faster: browser sessions open in about a third of the time (R's byte-compiler was recompiling every tab for each session); the Python check behind the connection light runs in the background.",
    "Smoother: tabs redraw at most once a second, the header and alert banner only when they change, charts keep your zoom and 3D camera angle between redraws, and the 3D prison redraws every 3 s by default.",
    "Maps: base layers Satellite, Satellite with labels, Street map, OpenStreetMap and Topographic, plus Google map, satellite, hybrid and terrain with a Map Tiles key. A refused Google key no longer delays every map.",
    "The prison's layout is drawn on every map and in the 3D prison: inner fence and sterile zone, gatehouse, houseblocks, visits, healthcare, workshops, education, kitchen, chapel, roads, car park and pitch, with names. For the test site the layout is simulated (layer 'Prison layout').",
    "Fixed: Acknowledge on the red alert banner did nothing after the first click (the button was redrawn every second). It now acknowledges the alert shown, and 'Acknowledge all' clears every open one. Alerts > Acknowledge selected kept losing the selection for the same reason: fixed.",
    "New Connections > Settings: simulated alerts on or off (off also clears the open simulated alerts), alert banner, sound and notifications, redraw speed, the first map layer and the name on acknowledgements. Kept after a restart.",
    "Fixed: tables that blanked and refilled every second (Test site > Proposed layout, Live status, Alerts, Hub events, drop zones, sensor nodes) now redraw only when their content changes. Test site shows the site the hub has really loaded.",
    "Meta Quest · 3D is now the last group in the sidebar.")),
  list(version = "1.9.0", date = "23 Dec 2026", items = c(
    "Hardware not yet bought or tested is simulated, and every tab that shows simulated data carries a purple SIMULATED · REPLACE WITH HARDWARE DATA legend (green once real data replaces it). All 15 items are listed with what replaces them in Project > Needs revision and in the Monitoring Officer pack.",
    "SAPIENT tasking: nodes answer BSI Flex 335 Tasks (start, stop, pause, Get Status, detection threshold, report rate, mode) with TaskAcks, and reject what a fixed camera cannot do with a reason. Task a node from Fusion hub.",
    "Harness emulation (Lab > SAPIENT check): grades a node like the Dstl harness, tasking included, against a simulated node or a real Jetson that connects.",
    "Simulated commercial radar on the fusion hub (own id scheme, range-bearing detections, a drone and a bird).",
    "Motion classifier (Lab > Motion classifier): drone or bird from how a track moves, used by the node only when two sensors or a radar fix the position; trained on simulated tracks, retrained on real labelled tracks from a CSV.",
    "Recorded footage check (AI > Detector): day, dusk, night and thermal clips with truth, detection rate day and night; the Gate tab shows it with the harness result.",
    "Simulated Isaac Sim output to try the import; simulated EMC, IP66 and electrical safety sheets; a simulated install rehearsal; simulated trial days and independent results, each removable in one click.",
    "Jetson speed: estimates per board from the model's GFLOPs until 'aeraguard_node benchmark' has run on the board; the node reports the measured figure in Node health.",
    "Thermal cameras (Y16 radiometric) on the node, with the hottest point per frame; tamper rehearsal from Node health on a node in simulate mode.",
    "Console records encrypted at rest when AERAGUARD_DATA_KEY is set (AES-256-CBC with HMAC-SHA256; a changed file is refused).",
    "Fusion hub fetches evidence images from the camera nodes over HTTPS with the node token, pinning each node's certificate on first use.")),
  list(version = "1.8.0", date = "23 Dec 2026", items = c(
    "Fusion hub (Jetson · Live > Connect > Fusion hub): the hub computer runs the node software in fusion mode, takes SAPIENT from both camera nodes, the acoustic node and any commercial SAPIENT sensor, and fuses them into one picture. The tab shows every node, its registration, detections, invalid messages, clock and where it is, and the M2 checks.",
    "Two drones at once (Drone control > Two drones at once): add a second Tello, plan a two-drone pattern (inner and outer ring over the wall, two yards at once, trail, opposite directions), checked for separation before take-off; a separation monitor holds both drones if they come too close; take off, start, land and emergency-stop both.",
    "The operator's DJI logs as ground truth: AirData, Litchi and DatCon / CsvView exports, feet converted, no-fix rows dropped.",
    "Detector classes: multirotor, fixed-wing, hybrid VTOL, bird and payload. Synthetic data draws hybrid VTOLs and packages hanging on a line; the node marks a drone carrying a payload and the alert says so; datasets made before migrate in one click.",
    "The detector we deliver is torchvision (BSD-3-Clause), trained, evaluated per class and exported to ONNX from AI · Detector; Ultralytics (AGPL-3.0) stays for research comparison only.",
    "Isaac Sim prison scenes: download the scene made from the site twin and the script, render on an RTX PC, import the frames with their conditions.",
    "Evidence encrypted at rest on the nodes (AES-256-GCM), the housing's tamper switch raises an alert, and privacy masks drawn on each camera's still are blacked out before the detector, in evidence and in stills.",
    "Cost per site (M4): whole-life cost from the siting planner and across the 125-prison estate, every input marked assumption, quote or agreed.",
    "Project · Records: RAID log seeded with the Q10 risks and the 12 February gate, timesheets and costs against the plan and budget, milestones and payments, and the Monitoring Officer's monthly evidence pack.",
    "NEEDS REVISION labels on everything that needs a person, data, hardware or a change of wording, all listed in Project > Needs revision.",
    "Fixed: the drone controller ignored the simulator wind sent by the console (sim_opts); the tracker started a duplicate track when two sensors saw the same drone in one update.")),
  list(version = "1.7.1", date = "23 Dec 2026", items = c(
    "Test drone in wind: the simulator now reports the drone's speed over the ground, wind included, as a real Tello does, so the position estimate no longer drifts tens of metres in a breeze.",
    "The estimator learns the wind from the difference between what was commanded and what was measured, and the path follower and go-to aim into it, so return to launch no longer stalls short of the pad in wind.",
    "Fixed: the automated wind test never applied the wind; it now does and also checks the position estimate.")),
  list(version = "1.7.0", date = "22 Dec 2026", items = c(
    "Animated architecture diagrams: ten 'How it works' diagrams, each a still design you can Animate: blocks build in the order data reaches them, messages travel along the real links in their link colour, blocks open to show their parts, a problem and its fix, then the whole system working.",
    "Speed slider 0.25x, 0.5x, 1x, 2x; Play, Pause, Restart; jump to any scene; the app's notes on what it changed in a story.",
    "Record a video of the story in Wide 16:9 or LinkedIn 4:5 (title band, large captions, legend).",
    "Overview > How it works shows them all: system end to end, detection to staff alert, SAPIENT, evidence chain, inside the Jetson node, detector training, flying the test drone, the Quest view, the fusion lab, M3 self-verification. Each also sits under the tab it explains.")),
  list(version = "1.6.0", date = "22 Dec 2026", items = c(
    "New group Meta Quest · 3D: the console in 3D on the Meta Quest 3 (WebXR, AR passthrough or VR), with a preview of the same page on the tab.",
    "Every map as a 3D layer on a table in the room: walls, wings and yards, sensors with camera fields of view, the restricted zone, LiDAR terrain, camera coverage and the detection, missed-truth and false-track heatmaps.",
    "Live: system tracks with trails and labels, detection bearings, pulsing alerts at wall crossings.",
    "Test drone: geofence and ceiling, no-fly volumes, the planned path as a tube with a replay drone, the flown path, the live drone with its position uncertainty, seen / missed points from the Detection check.",
    "Dashboards float round the table: live picture, alerts, objectives, test drone, flight plan, detection check, M3 metrics, coverage, sensors, milestones, link timing, Jetson node. Choose up to 8 here or from the menu panel in the headset.",
    "Headset server on this computer (HTTPS with its own certificate, token in the address). Trigger or pinch selects, grip turns the table, thumbstick turns and zooms.")),
  list(version = "1.5.0", date = "22 Dec 2026", items = c(
    "New section Jetson · Live > Test flights: fly our own low-cost programmable drone (Ryze Tello EDU / DJI RoboMaster TT, or a plain Tello) from the console, or the built-in simulator with wind and gusts when no drone is to hand.",
    "Drone control: launch point and heading (click the map), geofence, ceiling, battery limits and no-fly zones over the wings; path patterns (perimeter orbit, wall crossing, approach and retreat, lawnmower, ladder, figure of eight, your own waypoints).",
    "Path planning from our earlier apps: A* round no-fly zones inside the geofence, string pulling and rounded corners, a speed profile with corner limits, and a battery budget with reserve and a turn-back point (as in the AV Suite range planner).",
    "Path following at 20 Hz: pure pursuit with cross-track correction, height control, yaw along the path; the command watchdog and acceptance radius from the robot project.",
    "Safety: geofence and ceiling return to launch, low battery returns then lands, link loss holds then the drone's own 15 s auto-land, manual sticks stop 0.5 s after the last key, an emergency stop with confirmation.",
    "Manual control from the keyboard (W/A/S/D, R/F, Q/E) or the on-screen pad, and single steps.",
    "The system sees the test drone: in demo mode the demo hub senses it like its own drones; a Jetson in simulate mode adds it to its simulated world (Jetson node 1.0.2). Every flight is saved as a CSV log and added as ground truth for M3 Metrics.",
    "Detection check: the drone's own position against the system's tracks: share of time seen, by range from the nearest camera, time to first detection, position error, how often classed as a drone, and the staff alert when it crossed the wall.")),
  list(version = "1.4.0", date = "22 Dec 2026", items = c(
    "New group Jetson · Live: the console connects over the Wi-Fi to the AeraGuard Jetson node (Nano now, Orin later) and takes its live feed.",
    "Connect: finds the Jetson on the network (its beacon and a scan of port 8444, no token sent), shows its certificate fingerprint to compare, pins it and connects. Compares the Jetson's site file with the console's.",
    "3D prison: perimeter wall, wings, yards, camera masts with fields of view, acoustic range, detection rays, live drones and birds at their height with trails, next 3 s of flight and drop zones.",
    "Cameras: the newest frame of each Jetson camera with the detector's boxes, its health and detections, and the evidence crops.",
    "Node health: temperatures, GPU / CPU / RAM / disk, frame and detector rates, SAPIENT links, warnings and trends.",
    "Objectives: the application's success criteria measured live (2+ drones at once, crossing to alert under 2 s, telemetry under 200 ms, evidence with images, SAPIENT, secure link, two-sensor confirmation, availability), downloadable as JSON.",
    "The hub link now pings the Jetson every 5 s: round trip, clock offset, snapshot lag and detection age on arrival.",
    "Fixed: the SAPIENT status call refused the Jetson's self-signed certificate; HTTPS calls to the hub now pin its public key with the same pin as the live feed.")),
  list(version = "1.3.0", date = "22 Dec 2026", items = c(
    "New group Lab · Open tools, built only from tools and data whose licences allow commercial use (see Lab > Licences).",
    "M1 > SAPIENT check: builds BSI Flex 335 v2.0 messages with Dstl's own proto files, checks them against the test harness's rules, sends them to the Dstl test harness or a local test node, and checks captures from real nodes.",
    "Acoustic lab: the UMA-16 array simulated with Acoular at physical sound levels, bearing finding with pyroomacoustics, a drone / no-drone classifier, real recordings can be added.",
    "Fusion lab: Dstl's Stone Soup tracker on simulated cameras, acoustic array and optional radar; drone time tracked, time to first track, false tracks, GOSPA, Pd by range; what-if layouts.",
    "Terrain: Environment Agency LiDAR (OGL) makes trees and buildings block line of sight in the twin, siting planner and heatmaps; viewsheds per sensor.",
    "Flights: simulated M3 flight patterns and PX4 flight logs (.ulg) as ground truth.",
    "Radar and RF: micro-Doppler and 2.4 GHz simulations with classifiers, and importers for the CC BY 4.0 KTH and DroneRF datasets.")),
  list(version = "1.2.0", date = "22 Dec 2026", items = c(
    "Sidebar sections: each group is split into sections, and a section's tabs run across the page, which starts with \"Group > Section\" and what it is for (as in the Atera AV Suite 6.1).",
    "Today on the Overview: what needs attention now (unacknowledged alerts, a broken evidence chain, the next milestone, over-budget kit, services down, failed uploads, errors this session).",
    "Connection lights under the menu: hub, BigQuery, Drive, Google maps, Python detector lab, Quest server, records folder. Each is checked when its group first opens; hover for the reason.",
    "Save bar on every page: the page as PNG or PDF, every chart as PNG or SVG, the data behind charts and tables as CSV; download or save to the console folder (Saved/<Group>/<Section>/).",
    "Search (header) finds any tab by name or purpose; recent tabs first. Header buttons: read aloud, text size, dark mode, full screen.",
    "System section: Connections, Debug Console (session log files, Diagnostics zip with no secrets), Audit (every upload, sign-off, acknowledgement and plan change) and these notes.",
    "Offline answers: BigQuery reads, the Google map session and the hub's SAPIENT status are saved; when unreachable the last answer is used and labelled.",
    "Hub link: certificate fingerprint pinning (as the phone) and a watchdog that reconnects a silent link."
  )),
  list(version = "1.1.0", date = "22 Dec 2026", items = c(
    "AI · Detector group: datasets, synthetic daylight and thermal data, labelling, YOLO training, per-condition evaluation, inference.",
    "Optional sign-in; automatic BigQuery uploads with retry; daily log files.")),
  list(version = "1.0.0", date = "20 Dec 2026", items = c("First console: the phone app's tab groups, the Hurn plan, staff alerts on every page."))
)

whats_new_ui_notes <- function(notes = WHATS_NEW) {
  tagList(lapply(notes, function(n) tags$div(class = "suite-whatsnew",
    tags$h4(paste("Version", n$version), tags$small(n$date)),
    tags$ul(lapply(n$items, tags$li)))))
}

# ---- Today ---------------------------------------------------------------------------------------------------------
# Plain inputs, so the rules are unit-tested (tests/testthat/test-platform.R).
today_items <- function(conn = list(), unacked = 0L, chain_ok = TRUE, hub_mode = "demo", hub_link = "up",
                        milestones = NULL, gate_open = 0L, over_budget = FALSE, licence_tbc = FALSE,
                        evaluations = 0L, upload_error = "", pending_uploads = 0L, auto_upload = FALSE,
                        log_counts = c(ERROR = 0L, WARN = 0L), cache_served = 0L, today = Sys.Date()) {
  out <- list()
  add <- function(level, title, detail, goto = NULL) out[[length(out) + 1]] <<- list(level = level, title = title, detail = detail, goto = goto)
  if (unacked > 0) add("error", sprintf("%d staff alert(s) not acknowledged", as.integer(unacked)), "Acknowledge them here or on a phone.", "alerts")
  if (!isTRUE(chain_ok)) add("error", "Evidence chain broken", "An item was changed, removed or reordered: export the log and investigate.", "evidence_log")
  if (identical(hub_link, "error") || (identical(hub_mode, "live") && !identical(hub_link, "up")))
    add("error", "Hub link down", "Live tracks and alerts are not arriving.", "hub_connection")
  if (identical(hub_mode, "demo")) add("info", "Running on the demo hub", "Simulated drones and birds; switch to the real hub in Connections > Hub.", "hub_connection")
  if (!is.null(milestones) && nrow(milestones)) {
    nx <- milestones[milestones$due >= today, , drop = FALSE]
    if (nrow(nx)) {
      d <- as.integer(nx$due[1] - today)
      if (d <= 14) add(if (d <= 7) "warn" else "info", sprintf("%s due in %d day(s): %s", nx$id[1], d, nx$title[1]), paste("Payment", nx$payment[1]), nx$module[1])
      if (identical(nx$id[1], "M1") && d <= 7 && gate_open > 0)
        add("warn", sprintf("%d gate check(s) still open", as.integer(gate_open)), "The 12 February gate needs every check passed.", "gate")
    }
  }
  if (isTRUE(over_budget)) add("warn", "Trial kit is over the GBP 7,200 materials budget", "Change items or move budget with the Monitoring Officer's agreement.", "equipment")
  if (isTRUE(licence_tbc)) add("warn", "A transmitter in the kit has its licence to confirm", "Agree it with QinetiQ before the test plan answers go.", "qinetiq_answers")
  if (evaluations == 0) add("info", "No detector evaluation yet", "Train and evaluate the drone / bird model in AI · Detector.", "ai_training")
  if (nzchar(upload_error %||% "")) add("warn", "BigQuery upload failing", upload_error, "google_cloud")
  else if (isTRUE(auto_upload) && pending_uploads > 50) add("info", sprintf("%d row(s) waiting for BigQuery", as.integer(pending_uploads)), "They go with the next upload.", "google_cloud")
  for (id in names(conn)) {
    r <- conn[[id]]
    if (identical(r$status, "fail")) add("warn", paste(CONN_SERVICES[[id]]$label, "not reachable"), r$detail, "system_connections")
  }
  if ((log_counts[["ERROR"]] %||% 0) > 0)
    add("warn", sprintf("%d error(s) logged this session", log_counts[["ERROR"]]), "See the Debug Console; download a Diagnostics zip from there.", "debug_console")
  if (cache_served > 0) add("info", sprintf("%d answer(s) served from the offline cache", cache_served), "A Google or hub service was unreachable; saved answers were used.", "debug_console")
  lv <- c(error = 1, warn = 2, info = 3)
  if (length(out)) out[order(vapply(out, function(i) lv[[i$level]], 0))] else out
}

today_ui <- function(items) {
  if (!length(items)) return(tags$div(class = "suite-today-empty", icon("check-circle"), " Nothing needs attention."))
  tags$div(class = "suite-today", lapply(items, function(i) {
    ic <- switch(i$level, error = "times-circle", warn = "exclamation-triangle", "info-circle")
    tags$a(class = paste("suite-today-item", paste0("lvl-", i$level)), href = "#",
           onclick = if (!is.null(i$goto)) sprintf("Shiny.setInputValue('nav_goto','%s',{priority:'event'});return false;", i$goto) else "return false;",
           icon(ic), tags$div(tags$b(i$title), tags$div(class = "suite-today-detail", i$detail)))
  }))
}

# ---- search --------------------------------------------------------------------------------------------------------
SEARCH_KEYWORDS <- c(
  console_settings = "settings configuration options simulated alerts warnings off disable mute sound beep banner notification refresh map layer default name",
  motion_lab = "motion classifier signature drone bird trajectory features hover turn speed weights train real tracks csv",
  fusion_hub = "fusion hub sapient nodes registration bsi flex 335 commercial radar acoustic sensor fuse tracks clock",
  cost_model = "cost per site whole life estate roll-out subscription budget price npv prisons hmpps",
  raid_log = "raid risks actions issues decisions register gate weekly review",
  timesheets = "timesheets days effort costs invoices receipts budget spend labour operator",
  mo_pack = "monitoring officer evidence pack milestones payments claim innovate uk monthly",
  revision_register = "needs revision to do owner open items assumptions",
  jetson_link = "jetson nano orin nvidia wifi network discover connect ip certificate pin fingerprint token",
  jetson_scene = "3d prison scene walls wings drone location height trails field of view rays render simulated environment",
  jetson_cameras = "camera frames boxes detector images evidence crops usb webcam",
  jetson_health = "jetson temperature gpu cpu ram disk fps detector throttle sapient links",
  how_it_works = "diagram architecture animation story flow video linkedin how it works system design",
  quest_xr = "meta quest 3 vr ar xr headset 3d webxr dashboards floating maps layers table immersive",
  drone_control = "tello test drone programmable fly control path plan mission waypoints geofence return land emergency keyboard simulator",
  drone_detection = "detection check test drone ground truth seen probability range error classification alert",
  jetson_objectives = "objectives success criteria kpi latency 200 ms alert 2 s two drones evidence scorecard monitoring officer",
  sapient_check = "sapient bsi flex 335 harness protobuf validate registration dstl", acoustic_lab = "acoular uma-16 microphone bearing doa music classifier sound wind",
  radar_rf_lab = "radar micro-doppler rf 2.4 ghz dronerf kth bird blade", fusion_lab = "stone soup tracker fusion gospa pd range false tracks simulation",
  terrain_lab = "lidar environment agency dsm dtm trees buildings line of sight viewshed", flight_sim = "px4 ulog gazebo sitl simulated flight truth pattern",
  open_sources = "licence license commercial open source datasets agpl cc by",
  live_status = "health level feed nodes", test_site = "hurn qinetiq map airport bournemouth location", equipment = "kit budget amazon cameras thermal jetson radar acoustic",
  drones_plan = "tello robomaster nexus nine buy", qinetiq_answers = "test plan questions ofcom email", brief_check = "competition 2570 requirements exclusions deliverables",
  sensor_nodes = "camera health", acoustic_sensor = "microphone uma-16 bearings", detector = "yolo model evaluation", sapient = "dstl harness bsi flex 335",
  gate = "go no-go 12 february sign-off", ai_setup = "python ultralytics torch gpu export onnx jetson", ai_datasets = "anti-uav svanstrom import splits",
  ai_synthetic = "synthetic generator angles lighting thermal", ai_labelling = "boxes annotate supervised", ai_training = "train yolo epochs augmentation",
  ai_evaluation = "precision recall map conditions", ai_inference = "predict video detect", live_picture = "tracks map drop zones", alerts = "acknowledge staff latency",
  evidence_log = "hash chain verify pack", digital_twin = "walls wings line of sight", siting_planner = "coverage sensors cost", track_replay = "history playback",
  flight_plan = "patterns flights", test_drones = "ground truth flight logs csv", metrics = "pd false alarms latency continuity", heatmaps = "cells coverage misses",
  precompliance = "emc ingress safety", documents = "operating instructions specifications drive", install = "timer one day", test_days = "log runs weather",
  results = "independent qinetiq", final_report = "outline commercialisation", showcase = "quest april talking points", hub_connection = "hub url token level demo",
  google_cloud = "bigquery drive maps upload", drones_connection = "udp wifi", quest_server = "vr viewer", session_log = "hub events",
  system_connections = "status lights online", debug_console = "logs errors diagnostics zip", audit_log_view = "history changes uploads", whats_new = "version release notes")

search_choices <- function(module_loader, recent = character()) {
  mods <- module_loader$get_enabled_modules()
  groups <- module_loader$get_groups()
  glabel <- setNames(vapply(groups, `[[`, "", "label"), vapply(groups, `[[`, "", "id"))
  lab <- vapply(mods, function(m) sprintf("%s \u203a %s", glabel[[m$manifest$group]] %||% "", m$manifest$name), "")
  ids <- vapply(mods, function(m) m$manifest$id, "")
  all <- setNames(as.list(ids), lab)
  rec <- all[match(intersect(recent, ids), ids)]
  c(if (length(rec)) list(Recent = setNames(as.list(unlist(rec)), paste0(names(rec), " "))), list(`All tabs` = all))
}

# Header search rows: name, group, description and purpose keywords are all
# searchable (selectize searchField), recent tabs first.
search_rows <- function(module_loader, recent = character()) {
  mods <- module_loader$get_enabled_modules()
  groups <- module_loader$get_groups()
  glabel <- setNames(vapply(groups, `[[`, "", "label"), vapply(groups, `[[`, "", "id"))
  ids <- vapply(mods, function(m) m$manifest$id, "")
  lab <- vapply(mods, function(m) sprintf("%s \u203a %s", glabel[[m$manifest$group]] %||% "", m$manifest$name), "")
  kw <- vapply(mods, function(m) paste(m$manifest$description %||% "", SEARCH_KEYWORDS[[m$manifest$id]] %||% ""), "")
  rec <- intersect(recent, ids)
  df <- data.frame(value = ids, label = lab, kw = kw, optgroup = ifelse(ids %in% rec, "Recent", "All tabs"), stringsAsFactors = FALSE)
  df[order(match(df$value, rec, nomatch = 1e6), seq_len(nrow(df))), , drop = FALSE]
}

search_score <- function(module_loader, query) {
  q <- tolower(strsplit(trimws(query), "\\s+")[[1]])
  mods <- module_loader$get_enabled_modules()
  hits <- vapply(mods, function(m) {
    hay <- tolower(paste(m$manifest$name, m$manifest$description, SEARCH_KEYWORDS[m$manifest$id] %||% ""))
    if (!all(vapply(q, function(w) grepl(w, hay, fixed = TRUE), TRUE))) return(-1)
    sum(vapply(q, function(w) grepl(w, tolower(m$manifest$name), fixed = TRUE), TRUE)) * 3 +
      sum(vapply(q, function(w) grepl(w, tolower(SEARCH_KEYWORDS[m$manifest$id] %||% ""), fixed = TRUE), TRUE)) * 2
  }, 0)
  ids <- vapply(mods, function(m) m$manifest$id, "")
  ids[hits >= 0][order(-hits[hits >= 0])]
}
