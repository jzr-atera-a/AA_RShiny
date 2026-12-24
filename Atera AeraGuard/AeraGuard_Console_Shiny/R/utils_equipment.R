# R/utils_equipment.R
# Trial planning model, shared with the Flutter app (lib/core/equipment.dart):
# editable equipment items and drones, the test configuration, totals against
# the Q12 budget lines, the 16 answers for QinetiQ's test plan and the
# competition-brief checks. Defaults come from config/equipment_defaults.json,
# generated from the Flutter model, so phone and console start identical; the
# plan JSON exported by either (schema aeraguard.equipment_plan.v1) loads in
# the other. tests/testthat checks the answers word for word against the phone.

EQUIP_DEFAULTS <- NULL

equipment_defaults <- function(path = file.path("config", "equipment_defaults.json")) {
  if (is.null(EQUIP_DEFAULTS)) EQUIP_DEFAULTS <<- jsonlite::fromJSON(path, simplifyVector = FALSE)
  EQUIP_DEFAULTS
}

EQUIP_CATEGORIES <- c(thermalCamera = "Thermal camera", daylightCamera = "Daylight camera", edgeCompute = "Edge computer",
  acoustic = "Acoustic sensor", radar = "Radar", rfDetector = "RF detector", enclosure = "Enclosure and mounts", mast = "Mast",
  network = "Network", power = "Power", hub = "Fusion hub", other = "Other")
EQUIP_STATUS <- c(option = "Option", chosen = "Chosen", ordered = "Ordered", received = "Received", notNeeded = "Not needed")
LICENCE_LABELS <- c(none = "None", ofcom = "Ofcom licence", tbc = "To be confirmed")
SENSOR_CATS <- c("thermalCamera", "daylightCamera", "acoustic", "radar", "rfDetector")
NO_BUDGET_LINE <- "none"

budget_lines <- function() equipment_defaults()$budget_lines
materials_budget <- function() sum(vapply(budget_lines(), function(b) b$gbp, 0))
budget_label <- function(id) {
  for (b in budget_lines()) if (identical(b$id, id)) return(b$label)
  if (identical(id, "subcontract")) "Drone operator subcontract" else "Not charged to materials"
}

is_sensor <- function(cat) cat %in% SENSOR_CATS
is_non_rf_sensor <- function(cat) is_sensor(cat) && cat != "rfDetector"

gbp <- function(v) paste0("GBP ", formatC(round(v), format = "d", big.mark = ","))

# Number as the Dart model writes it in answers: whole -> "5", else one decimal.
fmt_n <- function(v) if (v == round(v)) sprintf("%.0f", v) else sprintf("%.1f", v)

# ---- plan ----------------------------------------------------------------

default_plan <- function() {
  d <- equipment_defaults()
  list(schema = "aeraguard.equipment_plan.v1", items = d$items, drones = d$drones, config = d$config,
       answer_overrides = list(), brief = list())
}

# Fills missing fields from the defaults so plans from older versions load.
normalise_plan <- function(p) {
  d <- default_plan()
  item_template <- d$items[[1]]
  fill <- function(x, tmpl) { for (k in names(tmpl)) if (is.null(x[[k]])) x[[k]] <- tmpl[[k]]; x }
  p$items <- lapply(p$items %||% d$items, fill, tmpl = item_template)
  p$drones <- lapply(p$drones %||% d$drones, fill, tmpl = d$drones[[1]])
  p$config <- fill(p$config %||% list(), d$config)
  p$answer_overrides <- p$answer_overrides %||% list()
  p$brief <- p$brief %||% list()
  p$schema <- "aeraguard.equipment_plan.v1"
  p
}

items_df <- function(items) {
  if (length(items) == 0) return(data.frame())
  data.frame(
    id = vapply(items, function(e) e$id, ""), rank = vapply(items, function(e) as.integer(e$rank), 0L),
    category = vapply(items, function(e) e$category, ""), name = vapply(items, function(e) e$name, ""),
    included = vapply(items, function(e) isTRUE(e$included), TRUE), status = vapply(items, function(e) e$status, ""),
    qty = vapply(items, function(e) as.numeric(e$qty), 0), unit_cost_gbp = vapply(items, function(e) as.numeric(e$unit_cost_gbp), 0),
    power_w = vapply(items, function(e) as.numeric(e$power_w), 0), emits_rf = vapply(items, function(e) isTRUE(e$emits_rf), TRUE),
    rf_band = vapply(items, function(e) e$rf_band %||% "", ""), licence = vapply(items, function(e) e$licence, ""),
    range_m = vapply(items, function(e) as.numeric(e$range_m), 0), mount_height_m = vapply(items, function(e) as.numeric(e$mount_height_m), 0),
    budget_line = vapply(items, function(e) e$budget_line, ""), supplier = vapply(items, function(e) e$supplier %||% "", ""),
    origin = vapply(items, function(e) e$origin %||% "", ""), stringsAsFactors = FALSE)
}

kit_summary <- function(items) {
  inc <- Filter(function(e) isTRUE(e$included) && e$status != "notNeeded", items)
  if (length(inc)) inc <- inc[order(vapply(inc, function(e) as.integer(e$rank), 0L))]
  qty <- function(e) as.numeric(e$qty)
  power <- sum(vapply(inc, function(e) qty(e) * as.numeric(e$power_w), 0))
  by_line <- list()
  for (e in inc) by_line[[e$budget_line]] <- (by_line[[e$budget_line]] %||% 0) + qty(e) * as.numeric(e$unit_cost_gbp)
  materials <- sum(unlist(by_line[setdiff(names(by_line), c(NO_BUDGET_LINE, "subcontract"))]) %||% 0)
  counts <- list()
  for (e in Filter(function(e) is_sensor(e$category), inc)) counts[[e$category]] <- (counts[[e$category]] %||% 0) + qty(e)
  cnt <- function(k) counts[[k]] %||% 0
  masts <- sum(vapply(Filter(function(e) e$category == "mast", inc), qty, 0))
  cams <- max(cnt("thermalCamera"), cnt("daylightCamera"))
  list(
    included = inc, typical_power_w = power, peak_power_w = power * 1.5, materials_gbp = materials, spent_by_line = by_line,
    rf_emitters = Filter(function(e) isTRUE(e$emits_rf), inc),
    licence_needed = any(vapply(inc, function(e) identical(e$licence, "ofcom"), TRUE)),
    licence_tbc = any(vapply(inc, function(e) identical(e$licence, "tbc"), TRUE)),
    masts = masts, sensor_positions = cams + cnt("acoustic") + cnt("radar") + cnt("rfDetector"),
    sensor_counts = counts, has_non_rf_sensor = any(vapply(inc, function(e) is_non_rf_sensor(e$category), TRUE)),
    budget_left = materials_budget() - materials,
    over_budget = materials > materials_budget() + 0.01,
    lines_over = Filter(function(b) (by_line[[b$id]] %||% 0) > b$gbp + 0.01, budget_lines())
  )
}

choose_non_rf_sensor <- function(items, radar) {
  lapply(items, function(e) {
    if (e$category == "radar") { e$included <- radar; e$status <- if (radar) "chosen" else "option" }
    if (startsWith(e$id, "acoustic_")) { e$included <- !radar; e$status <- if (radar) "option" else "chosen" }
    e
  })
}

# ---- drones --------------------------------------------------------------

drone_is_subcontract <- function(d) grepl("nexus|subcontract", tolower(d$source %||% ""))

drone_check <- function(req_id, d) {
  switch(req_id,
    prog = isTRUE(d$programmable),
    telem = isTRUE(d$telemetry),
    weight = if (as.numeric(d$weight_g) <= 0) NA else as.numeric(d$weight_g) < 250,
    hover = isTRUE(d$vision_hover),
    radio = grepl("2.4", d$radio %||% "", fixed = TRUE) || grepl("5.8", d$radio %||% "", fixed = TRUE),
    app = identical(d$sdk, "tello_udp"),
    station = isTRUE(d$station_mode),
    endurance = if (as.numeric(d$flight_min) <= 0) NA else as.numeric(d$flight_min) >= 10,
    NA)
}

# ---- QinetiQ answers -----------------------------------------------------

HURN_TEST_POINT <- c(lat = 50.79972568363214, lon = -1.831941627669585)
BOURNEMOUTH_AIRPORT <- c(lat = 50.78, lon = -1.8425) # approximate ARP; context only

test_questions <- function() equipment_defaults()$questions

build_test_plan_answers <- function(items, drones, cfg) {
  k <- kit_summary(items)
  inc <- k$included
  names_of <- function(f) {
    l <- vapply(Filter(f, inc), function(e) paste0(as.integer(e$qty), " x ", e$name), "")
    if (length(l) == 0) "none" else paste(l, collapse = "; ")
  }
  sensors <- names_of(function(e) is_sensor(e$category))
  compute <- names_of(function(e) e$category == "edgeCompute")
  hubs <- names_of(function(e) e$category == "hub")
  net <- names_of(function(e) e$category %in% c("network", "power"))
  cnt <- function(c0) k$sensor_counts[[c0]] %||% 0
  has_acoustic <- cnt("acoustic") > 0; has_radar <- cnt("radar") > 0; has_rf <- cnt("rfDetector") > 0
  masts <- k$masts; positions <- k$sensor_positions
  hmax <- function(cats) { v <- vapply(Filter(function(e) e$category %in% cats, inc), function(e) as.numeric(e$mount_height_m), 0); if (length(v)) max(0, v) else 0 }
  cam_h <- hmax(c("thermalCamera", "daylightCamera")); ac_h <- hmax("acoustic")
  lat <- as.numeric(cfg$test_lat); lon <- as.numeric(cfg$test_lon)
  airport_m <- haversine_m(lat, lon, BOURNEMOUTH_AIRPORT[["lat"]], BOURNEMOUTH_AIRPORT[["lon"]])
  airport_brg <- compass_name(initial_bearing(lat, lon, BOURNEMOUTH_AIRPORT[["lat"]], BOURNEMOUTH_AIRPORT[["lon"]]))
  emitters <- k$rf_emitters
  own <- Filter(function(d) isTRUE(d$included) && !drone_is_subcontract(d), drones)
  fly_own <- isTRUE(cfg$own_drones_at_range) && length(own) > 0
  op_drones <- Filter(function(d) isTRUE(d$included) && drone_is_subcontract(d) && isTRUE(d$flown_at_range), drones)
  n <- function(v) fmt_n(as.numeric(v))
  provider <- cfg$provider; facility <- cfg$facility
  coord <- sprintf("%.5f, %.5f", lat, lon)

  a <- list()
  a[["1"]] <- paste0("Sensors: ", sensors, ". Edge computing: ", compute, ". Fusion hub: ", hubs,
    ", running the SAPIENT (BSI Flex 335 v2) fusion, digital twin, staff alerts and local evidence log. Network and power: ", net, ". ",
    if (positions == 0) "" else sprintf("Sensors are grouped into %d position%s. ", as.integer(positions), if (positions == 1) "" else "s"),
    "Final models will be confirmed after the 12 February 2027 integration gate.")

  station <- paste0(n(cfg$station_width_m), " m x ", n(cfg$station_depth_m), " m")
  mast_txt <- sprintf("%d x %s", as.integer(masts), if (masts == 1) "tripod or telescopic mast" else "tripod or telescopic masts")
  a[["2"]] <- paste0("Expected: ", mast_txt, " (each about ", n(cfg$mast_base_m), " m x ", n(cfg$mast_base_m), " m at the base) ",
    "and one operator station of about ", station, " (table, hub computer, screen, power unit, optional gazebo). ",
    if (has_radar) "The radar has its own antenna on its mast. " else "No separate antennas: the sensors are passive and cabled to the operator station. ",
    "Total ground area is small; the spread between positions is set by the test area (question 4).")

  a[["3"]] <- paste0("No concrete needed. Firm, reasonably level ground for tripods; guy lines or ballast on grass. ",
    "Vehicle access to within about ", n(cfg$vehicle_access_m), " m of each position helps unloading.")

  a[["4"]] <- paste0("Free-standing tripods or telescopic masts brought by Atera, no fixed infrastructure: ",
    if (cam_h > 0) paste0("camera nodes at about ", n(max(3, cam_h - 1)), " to ", n(cam_h + 1), " m") else "",
    if (ac_h > 0) paste0(if (cam_h > 0) ", " else "", "acoustic array at about ", n(max(1.5, ac_h - 1)), " to ", n(ac_h + 1), " m") else "",
    ". Spacing between positions about ", n(cfg$spacing_min_m), " to ", n(cfg$spacing_max_m),
    " m, set by our siting planner once ", "QinetiQ", " shares the test area, flight corridors and any simulated perimeter.")

  a[["5"]] <- paste0("Cameras need a clear view of the sky over the test corridor, facing away from low sun where possible. ",
    if (has_acoustic) paste0("The acoustic array works best at least about ", n(cfg$acoustic_standoff_m), " m from generators, vehicles and other noise sources. ") else "",
    if (has_radar) "The radar needs a clear field of view, with separation from other radars agreed with QinetiQ. " else "",
    "Each position and heading is surveyed on arrival; a layout drawing follows once the test area is known.")

  per_node <- length(Filter(function(e) e$category != "hub" && as.numeric(e$qty) * as.numeric(e$power_w) > 0, inc)) == 0
  a[["6"]] <- paste0("Expected total about ", n(ceiling(k$typical_power_w / 10) * 10), " W typical, under ", n(ceiling(k$peak_power_w / 50) * 50), " W peak, at 230 V AC. ",
    if (isTRUE(cfg$mains_from_range)) "One standard 230 V 13 A or 16 A supply at the operator station is enough; "
    else "Atera will bring its own supply (portable power station or a small inverter generator placed away from the sensors); ",
    if (per_node) "" else "sensors are fed by PoE or low-voltage cable from the operator station.")

  a[["7"]] <- paste0("None required to operate: the system runs on its own wired local network and keeps its logs on site. ",
    if (isTRUE(cfg$internet_needed)) "Internet access is requested for uploading logs. " else "Internet (for example a 4G router) is optional, only for uploading logs after a test day. ",
    if (isTRUE(cfg$gnss_used)) "GNSS is receive-only, used to survey positions and for time sync; the system also runs with time from the hub." else "No GNSS needed: time comes from the hub.")

  a[["8"]] <- paste0("Requested if possible, none essential: ",
    if (isTRUE(cfg$mains_from_range)) "a 230 V supply near the operator station; " else "",
    "vehicle access to the sensor positions; a site plan or coordinates of the test area and flight corridors; ",
    "secure overnight storage if testing runs over several days; ground-truth flight logs (timestamped GNSS tracks) of the target drones, for our detection metrics.")

  a[["9"]] <- paste0("Ready for testing within one working day: about ", n(cfg$install_hours), " hours for set-up, survey, camera ",
    if (has_acoustic) "and microphone " else "", "calibration and a functional check, then a short rehearsal flight if the range permits.")

  a[["10"]] <- paste0("About ", n(cfg$packdown_hours), " hours.")

  a[["11"]] <- paste0(as.integer(cfg$personnel), " Atera Analytics staff on site", if (isTRUE(cfg$extra_person_install_day)) ", a third possible on the install day" else "", ". ",
    if (fly_own) paste0("Atera intends to fly its own test drones (", paste(vapply(own, `[[`, "", "name"), collapse = ", "), ") only where QinetiQ allows. ")
    else paste0("Atera does not plan to fly its own drones at ", facility, " unless ", provider, " asks. "),
    if (length(op_drones)) "Our CAA-registered operator (Nexus Nine Ltd) would attend for agreed flights." else "")

  tx <- c(vapply(emitters, function(e) paste0(e$name, ": ", if (!nzchar(e$rf_band %||% "")) "band to be confirmed" else e$rf_band,
                                              if (as.numeric(e$rf_eirp_dbm) > 0) paste0(", about ", n(e$rf_eirp_dbm), " dBm EIRP") else ""), ""),
          if (fly_own) vapply(own, function(d) paste0(d$name, ": ", d$radio, ", licence-exempt, standard power limits"), "") else character())
  a[["12"]] <- if (length(tx) == 0) {
    paste0("None. The cameras", if (has_acoustic) " and acoustic array" else "", " are passive receivers and the sensor network is wired, so the system transmits no RF.")
  } else {
    paste0("The detection sensors are passive", if (has_radar) " apart from the radar" else "", ". Transmitters in this configuration: ", paste(tx, collapse = "; "), ".",
           if (any(vapply(emitters, function(e) e$category == "network", TRUE))) " The 4G router can be switched off during tests on request." else "")
  }

  lic_names <- function(l) paste(vapply(Filter(function(e) identical(e$licence, l), inc), `[[`, "", "name"), collapse = ", ")
  a[["13"]] <- if (k$licence_needed) {
    paste0("Yes: ", lic_names("ofcom"), " needs an Ofcom licence. A new application will be made for ", coord, " for ", cfg$test_window, ".")
  } else if (k$licence_tbc) {
    paste0("To be confirmed for ", lic_names("tbc"), "; the licence position will be agreed with ", provider, " before any application for ", coord, " (", cfg$test_window, ").")
  } else {
    paste0("Not required: no licensed transmitters in the proposed configuration, so no application is needed for ", coord, " in ", cfg$test_window, ".",
           if (has_radar) "" else paste0(" A radar is not proposed; if one were added later, its licence position would be agreed with ", provider, " first."))
  }

  a[["14"]] <- if (has_radar || length(emitters) > 0) {
    paste0("The passive sensors cannot interfere with other systems. ",
           if (has_radar) paste0("The radar's band and power will be shared with ", provider, " so coexistence with other radars and RF detectors can be planned. ") else "",
           "Other systems' radars do not affect our cameras", if (has_acoustic) " or acoustic array" else "", ".")
  } else {
    paste0("Yes. A passive system cannot interfere with radar or passive RF detectors, and other systems' radars do not affect our cameras",
           if (has_acoustic) " or acoustic array" else "", ". The only interaction is acoustic noise or physical obstruction of the cameras' view, so we ask for space from generators and other masts.")
  }

  a[["15"]] <- paste0("Bournemouth Airport is about ", sprintf("%.1f", airport_m / 1000), " km ", airport_brg, " of the test location. ",
    if (has_radar || has_rf) "Airport transmissions could affect the RF-based parts; this will be checked on the install day. " else "Not expected to affect the system, which does not use RF to detect. ",
    if (has_acoustic) "Aircraft noise may briefly reduce acoustic performance; the cameras keep detecting and the fusion records these periods." else "")

  a[["16"]] <- if (has_radar || length(emitters) > 0) {
    paste0("Separation from other radars and transmitters to be agreed with ", provider, " once bands are confirmed. ",
           if (has_acoustic) paste0("Keep generators and other noise sources about ", n(cfg$acoustic_standoff_m), " m or more from the acoustic array. ") else "",
           "Keep masts out of the cameras' view towards the test corridor.")
  } else {
    paste0("No RF separation needed. Practical requests only: ",
           if (has_acoustic) paste0("keep generators and other noise sources about ", n(cfg$acoustic_standoff_m), " m or more from the acoustic array, and ") else "",
           "keep masts out of the cameras' view towards the test corridor.")
  }

  lapply(a, function(v) trimws(gsub(" \\.", ".", gsub("\\s+", " ", v))))
}

plan_answers <- function(plan) {
  g <- build_test_plan_answers(plan$items, plan$drones, plan$config)
  for (q in names(plan$answer_overrides)) if (nzchar(trimws(plan$answer_overrides[[q]] %||% ""))) g[[q]] <- plan$answer_overrides[[q]]
  g
}

test_plan_email_text <- function(answers, cfg) {
  out <- c(sprintf("AeraGuard (Atera Analytics Ltd): responses for the %s test plan, %s", cfg$provider, cfg$facility),
           "Planning values: no equipment has been bought yet. Final figures will be in the operating instructions issued at M3, before our test date.")
  section <- ""
  for (q in test_questions()) {
    if (!identical(q$section, section)) { section <- q$section; out <- c(out, "", section) }
    out <- c(out, "", paste0(q$number, ". ", q$text), answers[[as.character(q$number)]] %||% "")
  }
  paste(out, collapse = "\n")
}

# ---- competition brief ---------------------------------------------------

brief_requirements <- function() equipment_defaults()$brief

auto_brief_note <- function(req_id, k) {
  switch(req_id,
    x_rf_only = if (k$has_non_rf_sensor) "Met: the kit includes non-RF sensors" else "At risk: no non-RF sensor included",
    no_interference = if (length(k$rf_emitters) == 0) "Met: nothing in the kit transmits" else sprintf("Check: %d item(s) transmit", length(k$rf_emitters)),
    install = , x_complex = if (k$masts <= 4) sprintf("On track: %d mast(s)", as.integer(k$masts)) else sprintf("Check: %d masts is a lot for two people", as.integer(k$masts)),
    NULL)
}
