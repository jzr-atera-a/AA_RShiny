# R/utils_revision.R -- the "Needs revision" label (1.8.0)
# Anything that cannot be finished in software alone -- it needs a person's decision, real data, hardware, a
# supplier quote or a change of wording in the application -- carries this label where it shows, and is listed in
# REVISION_ITEMS so the Project > Needs revision tab can show them all in one place.

REVISION_ITEMS <- list(
  list(id = "fusion_ntp", gap = 1, area = "Fusion hub", owner = "Edge Platform Engineer",
       text = "Run NTP (chrony) on every node and the hub computer; the hub times a node by arrival when its clock is more than 2 s off, which adds the network delay to crossing-to-alert.",
       done_when = "Every node shows a clock skew under 0.1 s in Fusion hub."),
  list(id = "fusion_commercial", gap = 1, area = "Fusion hub", owner = "Project Lead",
       text = "The commercial radar or acoustic sensor is not chosen yet. The hub accepts any BSI Flex 335 v2.0 node, but its classes, error fields and status interval must be checked against the real sensor's registration.",
       done_when = "The chosen sensor registers and its detections are fused at the hub on the bench."),
  list(id = "fusion_images", gap = 1, area = "Fusion hub", owner = "Edge Platform Engineer",
       text = "Evidence images stay on the camera node that took them; the hub's evidence item holds the URL. The console fetches them with the node's token, so each camera node's token must be entered in Connections.",
       done_when = "An evidence item at the hub opens its image in the Evidence log."),
  list(id = "two_drones_kit", gap = 2, area = "Test flights", owner = "Project Lead / Nexus Nine",
       text = "Two-drone flights need two Tello EDU or RoboMaster TT drones in station mode on the site router, each with its own fixed IP (DHCP reservation). The operator's own drones are logged by importing their DJI / AirData CSV.",
       done_when = "Two drones fly the two-drone pattern in the simulator and on site with the operator present."),
  list(id = "airframe_data", gap = 3, area = "Detector", owner = "Data Scientist",
       text = "Fixed-wing, hybrid VTOL and payload classes are trained on synthetic images only until real labelled footage exists. Open datasets labelled only 'drone' are mapped to multirotor and must be relabelled where they show fixed-wing drones.",
       done_when = "The evaluation shows per-class results on real footage from the February data flights."),
  list(id = "evidence_key", gap = 4, area = "Evidence", owner = "Edge Platform Engineer",
       text = "Encryption at rest needs a 32-byte key per site, created on the device (aeraguard_node make-key) and kept off the zip and the repository. Decide who holds the key copy for the police (sealed envelope or password manager).",
       done_when = "Each node shows 'encrypted' in Node health and the key holder is written in the RAID log."),
  list(id = "tamper_wiring", gap = 5, area = "Tamper alarm", owner = "Edge Platform Engineer",
       text = "The housing's tamper switch must be wired to the Jetson's 40-pin header (default pin 7, normally closed to GND). Pin and polarity depend on the housing bought.",
       done_when = "Opening the housing raises a tamper alert in Node health and an alert in the console."),
  list(id = "privacy_masks", gap = 6, area = "Privacy masks", owner = "GIS Engineer",
       text = "No camera has a mask until one is drawn on that camera's own still on site (Jetson · Live > Cameras > Privacy masks). Masking everything below the horizon is not used: a drone low over the wall would be hidden.",
       done_when = "Each camera's masks are drawn on its own still and saved to the node."),
  list(id = "detector_licence", gap = 7, area = "Detector licence", owner = "Project Lead",
       text = "Ultralytics YOLO is AGPL-3.0: use it only for research comparisons. The delivered detector must be the torchvision (BSD-3-Clause) model unless an Ultralytics Enterprise licence is bought. Check the pretrained COCO weights' terms before release.",
       done_when = "The model on the nodes is trained with the permissive pipeline and the Licences tab shows no AGPL item in use."),
  list(id = "isaac_wording", gap = 8, area = "Synthetic data", owner = "Project Lead",
       text = "The application says 'Synthetic NVIDIA Isaac Sim prison scenes'. The Isaac Sim scene script is ready but has not run here (it needs an RTX GPU and Isaac Sim 4.5 or later). Until it has run, say 'synthetic prison scenes (OpenCV generator; Isaac Sim scenes in preparation)' in reports.",
       done_when = "An Isaac Sim dataset is imported and evaluated in AI · Detector."),
  list(id = "cost_assumptions", gap = 9, area = "Whole-life cost", owner = "Project Lead",
       text = "Subscription price, support days, install days, power and replacement cycles are planning assumptions, not quotes or agreed prices. Replace them with supplier quotes and the pricing decision before the MoJ showcase.",
       done_when = "Every cost input is marked 'quote' or 'agreed' instead of 'assumption'."),
  list(id = "mo_pack", gap = 10, area = "Project records", owner = "Project Lead",
       text = "Timesheets and invoices are entered here by hand; the Monitoring Officer's template and the Innovate UK claim form may ask for a different layout. Check the first pack with the Monitoring Officer in February.",
       done_when = "The Monitoring Officer accepts the February evidence pack.")
)

revision_item <- function(id) Filter(function(x) identical(x$id, id), REVISION_ITEMS)[[1]]

# The label. Give either an id from REVISION_ITEMS or your own text.
revision_note <- function(id = NULL, text = NULL, owner = NULL) {
  it <- if (!is.null(id)) revision_item(id) else list(text = text, owner = owner)
  div(class = "ag-revision", `data-revision` = id %||% "",
      span(class = "ag-rev-tag", "NEEDS REVISION"),
      span(it$text, if (!is.null(it$owner)) span(class = "ag-rev-who", paste("Owner:", it$owner, if (!is.null(it$done_when)) paste("· Done when:", it$done_when) else ""))))
}

revision_items_df <- function() data.frame(
  Gap = vapply(REVISION_ITEMS, function(x) as.integer(x$gap), 0L),
  Area = vapply(REVISION_ITEMS, `[[`, "", "area"),
  `What needs revising` = vapply(REVISION_ITEMS, `[[`, "", "text"),
  Owner = vapply(REVISION_ITEMS, `[[`, "", "owner"),
  `Done when` = vapply(REVISION_ITEMS, `[[`, "", "done_when"),
  id = vapply(REVISION_ITEMS, `[[`, "", "id"), check.names = FALSE, stringsAsFactors = FALSE)

# ---- 1.9.0: the hardware legend ----------------------------------------------------------------------------------
# Anything shown with data that a device, a sensor or a test lab should produce, but which is simulated in
# software until that hardware exists, carries this legend. HW_ITEMS lists them all (shown in Project > Needs
# revision with type "Hardware", and in the Monitoring Officer pack).

HW_ITEMS <- list(
  list(id = "hw_harness", area = "SAPIENT conformance", tab = "Lab > SAPIENT check",
       simulated = "Harness run: an AeraGuard emulation of the Dstl BSI Flex 335 v2.0 test harness grades a simulated node (registration, status timing, tasking with TaskAcks, detections).",
       replace_with = "The log of the real Dstl test harness run against each Jetson node."),
  list(id = "hw_radar", area = "Fusion hub", tab = "Sensors > Fusion hub",
       simulated = "Commercial radar: a simulated FMCW radar node (own id scheme, range-bearing detections with 2 m / 1 deg errors, drone and bird targets).",
       replace_with = "The chosen commercial radar or acoustic sensor connected to the hub."),
  list(id = "hw_nodes", area = "Fusion hub / Sensor nodes", tab = "Sensors > Fusion hub, Sensor nodes",
       simulated = "Demo hub nodes and their detections are made by the demo hub or by Jetson nodes in simulate mode.",
       replace_with = "Jetson Orin / Nano nodes with real cameras on the test range."),
  list(id = "hw_footage", area = "Detector", tab = "AI > Detector, Trials > Gate",
       simulated = "Day, dusk, night and thermal clips drawn by the generator, with a simulated detector when no model detections are given.",
       replace_with = "Recordings from the February data flights, run through the trained model (milestone M1)."),
  list(id = "hw_isaac", area = "Synthetic data", tab = "AI > Synthetic data",
       simulated = "Isaac Sim output: files in Replicator BasicWriter format drawn by the OpenCV generator.",
       replace_with = "A dataset rendered by Isaac Sim 4.5+ on an RTX GPU with the AeraGuard scene script."),
  list(id = "hw_thermal", area = "Cameras", tab = "Jetson > Cameras",
       simulated = "Thermal frames and temperatures come from the simulated Y16 camera in the node's simulate mode.",
       replace_with = "A radiometric thermal camera (Y16 over UVC, e.g. a Lepton 3.5 board) plugged into the node."),
  list(id = "hw_tamper", area = "Tamper alarm", tab = "Jetson > Node health",
       simulated = "Opening the housing is simulated with the 'Simulate tamper' button (node in simulate mode).",
       replace_with = "The housing's tamper switch wired to the Jetson 40-pin header."),
  list(id = "hw_speed", area = "Jetson speed", tab = "Jetson > Node health, AI > Setup",
       simulated = "Inference speed is measured on this computer's CPU; Jetson figures are estimates scaled from published TOPS.",
       replace_with = "'aeraguard_node benchmark' run on each Jetson (marked measured_on_jetson)."),
  list(id = "hw_motion", area = "Motion classifier", tab = "Lab > Motion classifier",
       simulated = "The drone-or-bird motion model is trained on simulated trajectories.",
       replace_with = "Retrain on real fused tracks of drones and birds from the trials."),
  list(id = "hw_acoustic", area = "Acoustic", tab = "Sensors > Acoustic sensor, Lab > Acoustic",
       simulated = "Microphone array signals are simulated (Acoular) or taken from open recordings.",
       replace_with = "The acoustic array on site, recorded during the data flights."),
  list(id = "hw_precompliance", area = "Pre-compliance", tab = "Trials > Pre-compliance",
       simulated = "EMC, IP66 and electrical safety records are simulated test sheets.",
       replace_with = "Reports from the test lab or the bench tests with the real enclosure."),
  list(id = "hw_install", area = "Install", tab = "Trials > Install",
       simulated = "The install rehearsal times are simulated.",
       replace_with = "The stopwatch times from the rehearsal on the Hurn range."),
  list(id = "hw_trials", area = "Trials results", tab = "Trials > Test days, Results",
       simulated = "Test-day runs and the independent results are simulated from the planned flights and the detector model.",
       replace_with = "The trial days' logged runs and the independent assessor's results."),
  list(id = "hw_drones", area = "Test flights", tab = "Test flights > Drone control",
       simulated = "Drones fly in the simulator when no Tello EDU / RoboMaster TT is connected.",
       replace_with = "Tello EDU or RoboMaster TT drones in station mode on the site router."),
  list(id = "hw_metrics", area = "Metrics", tab = "Trials > Metrics",
       simulated = "Metrics are worked out from the demo hub or simulated runs.",
       replace_with = "Metrics from the trial days' logged detections and drone truth.")
)

hw_item <- function(id) Filter(function(x) identical(x$id, id), HW_ITEMS)[[1]]

# The legend. Give an id from HW_ITEMS or your own text. live=TRUE draws it greyed (the data is real now).
hw_note <- function(id = NULL, text = NULL, replace_with = NULL, live = FALSE) {
  it <- if (!is.null(id)) hw_item(id) else list(simulated = text, replace_with = replace_with)
  div(class = paste("ag-hw", if (live) "ag-hw-live"), `data-hw` = id %||% "",
      span(class = "ag-hw-tag", if (live) "HARDWARE DATA" else "SIMULATED \u00b7 REPLACE WITH HARDWARE DATA"),
      span(it$simulated, if (!is.null(it$replace_with)) span(class = "ag-hw-who", paste("Replace with:", it$replace_with))))
}

hw_items_df <- function() data.frame(
  Area = vapply(HW_ITEMS, `[[`, "", "area"), Tab = vapply(HW_ITEMS, `[[`, "", "tab"),
  `Simulated now` = vapply(HW_ITEMS, `[[`, "", "simulated"), `Replace with` = vapply(HW_ITEMS, `[[`, "", "replace_with"),
  id = vapply(HW_ITEMS, `[[`, "", "id"), check.names = FALSE, stringsAsFactors = FALSE)
