# R/utils_quest.R
# Meta Quest 3: the console's 3D picture for the headset.
#
# The console writes three files to data/quest and a small HTTPS server (python_backend/quest_server.py, started
# from the Quest 3D tab) serves them with the WebXR viewer (www/quest) to the Quest Browser on the site Wi-Fi:
#   scene.json   the prison and its maps as 3D layers: walls, wings, yards, sensors and their fields of view, the
#                restricted zone, LiDAR terrain, camera coverage and detection heatmaps, the test drone's geofence,
#                no-fly volumes, planned path and flown path, the detection check (rewritten when they change)
#   live.json    what moves: system tracks and trails, detection bearings, alerts, the test drone (every second)
#   panels.json  the dashboards that float round the table, chosen from across the console (every 2 s)
# The same viewer is shown in the tab as a preview (mouse instead of controllers), from the same data.
#
# Lessons kept from the earlier Quest pages (robot AR page, AV Suite tabletop viewer):
#  - three.js is bundled (www/quest/vendor), so the headset needs only the LAN, not the internet
#  - the table and panels are placed from a fixed world origin in 'local-floor' space, never from the head
#    position (head-position placement put the grid in random places in the robot project)
#  - the page's data address is the host that served it (no IP written into the page)
#  - controller trigger selects, grip turns the table; text inside the scene, not DOM text (not shown in XR)
#  - WebXR needs HTTPS: a self-signed certificate made on this computer, fingerprint shown, accepted once

QUEST_SCRIPT <- normalizePath(file.path("python_backend", "quest_server.py"), mustWork = FALSE)
QUEST_WEB <- normalizePath(file.path("www", "quest"), mustWork = FALSE)
QUEST <- new.env()
QUEST$proc <- NULL
QUEST$cache <- list()
QUEST$opts <- NULL

QUEST_LAYERS <- data.frame(
  id = c("site", "labels", "sensors", "fov", "zone", "terrain", "coverage", "heat_detected", "heat_missed", "heat_false",
         "tracks", "trails", "bearings", "alerts", "geofence", "nofly", "plan", "flown", "drone", "detection"),
  label = c("Prison (walls, wings, yards)", "Names", "Sensors", "Camera fields of view", "Restricted zone", "Terrain (LiDAR)",
            "Camera coverage (model)", "Heatmap: detections", "Heatmap: missed truth", "Heatmap: false tracks",
            "System tracks", "Track trails", "Detection bearings", "Alerts (wall crossings)", "Drone geofence and ceiling",
            "No-fly volumes", "Planned drone path", "Flown drone path", "Test drone", "Detection check (seen / missed)"),
  group = c(rep("Maps", 10), rep("Live", 4), rep("Test drone", 6)),
  default = c(TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE),
  stringsAsFactors = FALSE)

QUEST_PANELS <- data.frame(
  id = c("live", "alerts", "objectives", "drone", "plan", "detection", "metrics", "coverage", "sensors", "milestones",
         "timing", "health"),
  title = c("Live picture", "Staff alerts", "Project objectives", "Test drone", "Flight plan", "Detection check",
            "M3 metrics", "Coverage", "Sensors", "Milestones", "Link timing", "Jetson node"),
  from = c("M2 > Live picture", "M2 > Alerts", "Jetson · Live > Objectives", "Test flights > Drone control", "Test flights > Drone control",
           "Test flights > Detection check", "M3 > Metrics", "M2 > Siting planner", "M1 > Sensor nodes", "Overview",
           "Jetson · Live > Node health", "Jetson · Live > Node health"),
  default = c(TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE),
  stringsAsFactors = FALSE)
QUEST_MAX_PANELS <- 8

quest_default_opts <- function() list(layers = QUEST_LAYERS$id[QUEST_LAYERS$default], panels = QUEST_PANELS$id[QUEST_PANELS$default],
                                      exaggeration = 2, table_m = 1.1, replay_speed = 4, trail_s = 60, mode = "ar", wing_h = 12, cell_m = 10)

quest_opts <- function() utils::modifyList(quest_default_opts(), QUEST$opts %||% list())

# ---- the scene (maps as 3D layers) -------------------------------------------------------------------------

.rnd <- function(v, d = 2) round(as.numeric(v), d)
.pts <- function(m) lapply(seq_len(nrow(m)), function(i) .rnd(m[i, 1:2], 1))

quest_scene <- function(site, opts = quest_opts(), drone_cfg = NULL, plan = NULL, flight = NULL, detection = NULL,
                        metrics = NULL, terrain = NULL, coverage = NULL) {
  ring <- site_perimeter(site)
  c0 <- unlist(site$centre)
  R <- max(150, max(sqrt((ring[, 1] - c0[1])^2 + (ring[, 2] - c0[2])^2)) + 70)
  if (!is.null(drone_cfg$launch_x)) R <- max(R, sqrt((drone_cfg$launch_x - c0[1])^2 + (drone_cfg$launch_y - c0[2])^2) + 30)
  R <- min(R, site$zone_m + 30)
  s <- site$sensors
  heat <- list()
  if (!is.null(coverage)) heat$coverage <- list(cell = coverage$cell_m[1] %||% opts$cell_m, cells = lapply(seq_len(nrow(coverage)), function(i) .rnd(c(coverage$x[i], coverage$y[i], coverage$value[i]), 2)))
  if (!is.null(metrics) && isTRUE(metrics$has_truth)) {
    for (k in c("detected", "missed", "false_points")) {
      b <- bin_points(metrics[[k]], opts$cell_m)
      nm <- c(detected = "detected", missed = "missed", false_points = "false")[[k]]
      heat[[nm]] <- list(cell = opts$cell_m, cells = lapply(seq_len(nrow(b)), function(i) .rnd(c(b$x[i], b$y[i], b$value[i]), 2)))
    }
  }
  ter <- NULL
  if (!is.null(terrain)) {
    m <- terrain$surface
    st <- max(1, ceiling(max(dim(m)) / 90))           # at most ~90 x 90 vertices on the headset
    ri <- seq(1, nrow(m), by = st); ci <- seq(1, ncol(m), by = st)
    mm <- m[ri, ci, drop = FALSE]
    base <- min(mm, na.rm = TRUE)
    mm[is.na(mm)] <- base
    ter <- list(x0 = terrain$x0, y0 = terrain$y0, cell = terrain$cell * st, nx = length(ci), ny = length(ri),
                z = .rnd(as.vector(t(mm - base)), 1), attribution = terrain$attribution %||% "Environment Agency LiDAR (OGL)")
  }
  drone <- NULL
  if (!is.null(drone_cfg)) {
    drone <- list(launch = .rnd(c(drone_cfg$launch_x %||% 0, drone_cfg$launch_y %||% 0), 1), heading = drone_cfg$launch_heading_deg %||% drone_cfg$heading %||% 0,
                  geofence_m = drone_cfg$radius_m %||% 120, ceiling_m = drone_cfg$ceiling_m %||% 30,
                  no_fly = lapply(drone_cfg$no_fly %||% list(), function(z) list(name = z$name %||% "", top = min(z$top_m %||% 30, (drone_cfg$ceiling_m %||% 30) + 5),
                                                                                    pts = lapply(z$points, function(p) .rnd(unlist(p)[1:2], 1)))))
  }
  pl <- NULL
  if (!is.null(plan) && length(plan$samples)) {
    sm <- plan$samples
    k <- unique(round(seq(1, length(sm), length.out = min(length(sm), 600))))
    pl <- list(ok = isTRUE(plan$ok), pattern = plan$pattern %||% "", summary = plan$summary,
               samples = lapply(sm[k], function(p) .rnd(c(p$t, p$x, p$y, p$alt), 2)))
  }
  fl <- NULL
  if (!is.null(flight) && nrow(flight)) {
    k <- unique(round(seq(1, nrow(flight), length.out = min(nrow(flight), 800))))
    fl <- list(id = attr(flight, "id") %||% "", pts = lapply(k, function(i) .rnd(c(flight$x[i], flight$y[i], flight$alt[i]), 2)))
  }
  det <- NULL
  if (!is.null(detection)) {
    p <- detection$points
    k <- unique(round(seq(1, nrow(p), length.out = min(nrow(p), 600))))
    det <- list(pd = detection$summary$pd, pts = lapply(k, function(i) c(.rnd(c(p$x[i], p$y[i], p$alt[i]), 1), as.integer(p$detected[i]))))
  }
  sc <- list(
    schema = "aeraguard.quest_scene.v1", generated_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
    site = list(id = site$id, name = site$name %||% site$id, demo = isTRUE(site$demo), centre = .rnd(c0, 1), radius_m = round(R),
                zone_m = site$zone_m, note = if (isTRUE(site$demo)) "DEMO site layout" else ""),
    walls = lapply(site$walls, function(w) list(id = w$id, h = w$height_m, pts = .pts(w$pts))),
    wings = lapply(site$wings, function(a) list(name = a$name, h = opts$wing_h, centre = .rnd(unlist(a$centre), 1), pts = .pts(a$pts))),
    yards = lapply(site$yards, function(a) list(name = a$name, centre = .rnd(unlist(a$centre), 1), pts = .pts(a$pts))),
    sensors = lapply(seq_len(nrow(s)), function(i) list(id = s$id[i], name = s$name[i], type = s$type[i], x = .rnd(s$x[i], 1), y = .rnd(s$y[i], 1),
                                                        h = .rnd(s$height_m[i], 1), heading = .rnd(s$heading_deg[i], 0), fov = .rnd(s$fov_deg[i], 0),
                                                        range = .rnd(s$range_m[i], 0))),
    terrain = ter, heat = heat, drone = drone, plan = pl, flight = fl, detection = det,
    layers = lapply(seq_len(nrow(QUEST_LAYERS)), function(i) list(id = QUEST_LAYERS$id[i], label = QUEST_LAYERS$label[i], group = QUEST_LAYERS$group[i])),
    options = list(layers = as.list(opts$layers), exaggeration = opts$exaggeration, table_m = opts$table_m, replay_speed = opts$replay_speed,
                   mode = opts$mode, trail_s = opts$trail_s))
  sc$version <- substr(digest_str(jsonlite::toJSON(sc[setdiff(names(sc), "generated_at")], auto_unbox = TRUE, digits = NA, null = "null")), 1, 12)
  sc
}

digest_str <- function(s) {
  if (requireNamespace("digest", quietly = TRUE)) return(digest::digest(s, algo = "sha256", serialize = FALSE))
  if (requireNamespace("openssl", quietly = TRUE)) return(as.character(openssl::sha256(s)))
  sprintf("%08x", sum(utf8ToInt(substr(s, 1, 20000)) * seq_len(min(nchar(s), 20000))) %% 2^31)
}

# ---- what moves (every second) -----------------------------------------------------------------------------

quest_live <- function(hub, drone_status = NULL, drone_trail = NULL, trail_s = 60, now = Sys.time()) {
  site <- hub$site
  tr <- hub$tracks()
  tracks <- if (nrow(tr)) lapply(seq_len(nrow(tr)), function(i) {
    p <- to_local(site$origin, tr$lat[i], tr$lon[i])
    list(id = tr$id[i], x = .rnd(p[[1]], 1), y = .rnd(p[[2]], 1), alt = .rnd(tr$alt_m[i] %||% 0, 1), heading = .rnd(tr$heading_deg[i] %||% 0, 0),
         speed = .rnd(tr$speed_ms[i] %||% 0, 1), cls = tr$cls[i], conf = .rnd(tr$confidence[i], 2), sources = tr$sources[i] %||% "",
         drone = tr$cls[i] %in% DRONE_CLASSES)
  }) else list()
  h <- hub$history
  trails <- list()
  if (!is.null(h) && nrow(h)) {
    t0 <- as.numeric(now) - trail_s
    h <- h[h$time >= t0, , drop = FALSE]
    for (id in unique(h$track_id)) {
      d <- h[h$track_id == id, , drop = FALSE]
      if (nrow(d) < 2) next
      k <- unique(round(seq(1, nrow(d), length.out = min(nrow(d), 60))))
      trails[[length(trails) + 1]] <- list(id = id, drone = d$cls[nrow(d)] %in% DRONE_CLASSES, pts = lapply(k, function(i) .rnd(c(d$x[i], d$y[i], d$alt_m[i]), 1)))
    }
  }
  dets <- hub$detections
  bearings <- list()
  if (!is.null(dets) && nrow(dets)) {
    recent <- dets[as.numeric(dets$time) >= as.numeric(now) - 3, , drop = FALSE]
    if (nrow(recent)) for (i in utils::tail(seq_len(nrow(recent)), 24)) {
      k <- match(recent$sensor[i], site$sensors$id)
      if (is.na(k)) next
      bearings[[length(bearings) + 1]] <- list(sensor = recent$sensor[i], x = .rnd(site$sensors$x[k], 1), y = .rnd(site$sensors$y[k], 1),
                                               h = .rnd(site$sensors$height_m[k], 1), bearing = .rnd(recent$bearing_deg[i], 1),
                                               elev = .rnd(recent$elevation_deg[i] %||% 10, 1), range = .rnd(site$sensors$range_m[k], 0))
    }
  }
  a <- hub$alerts
  alerts <- list()
  if (!is.null(a) && nrow(a)) {
    k <- utils::tail(order(as.numeric(a$sent_at)), 6)
    for (i in rev(k)) {
      hit <- tracks[vapply(tracks, function(t) identical(t$id, a$track[i]), TRUE)]
      alerts[[length(alerts) + 1]] <- list(id = a$id[i], track = a$track[i], text = a$text[i], age_s = round(as.numeric(now) - as.numeric(a$sent_at[i])),
                                           ack = !is.na(a$ack_at[i]), x = if (length(hit)) hit[[1]]$x else NULL, y = if (length(hit)) hit[[1]]$y else NULL)
    }
  }
  dr <- NULL
  st <- drone_status
  if (!is.null(st) && is.null(st$.error) && !is.null(st$position$x)) {
    p <- st$position
    dr <- list(mode = st$mode, sim = identical(st$kind, "sim"), x = .rnd(p$x, 2), y = .rnd(p$y, 2), alt = .rnd(p$alt, 2), heading = .rnd(p$heading %||% 0, 0),
               speed = .rnd(p$speed %||% 0, 1), sigma = .rnd(p$sigma_m %||% 0, 1), battery = st$state$bat, progress = st$mission$progress,
               flying = drone_flying(st),
               trail = if (!is.null(drone_trail) && nrow(drone_trail)) lapply(utils::tail(seq_len(nrow(drone_trail)), 300), function(i)
                 .rnd(c(drone_trail$x[i], drone_trail$y[i], drone_trail$alt[i]), 2)) else list())
  }
  list(schema = "aeraguard.quest_live.v1", t = round(as.numeric(now), 2), hub = list(mode = hub$mode, link = hub$link %||% "", demo = identical(hub$mode, "demo")),
       tracks = tracks, trails = trails, bearings = bearings, alerts = alerts, drone = dr)
}

# ---- dashboards floating in space -----------------------------------------------------------------------------
# Each panel: id, title, from (the tab it comes from), tone, kpis [{label, value, sub, tone}], and one of
# bars {labels, values, max, unit}, rows [[...]] with header, series {values, label}, items [{text, sub, tone}].

.kpi <- function(label, value, sub = "", tone = "brand") list(label = label, value = as.character(value), sub = as.character(sub %||% ""), tone = tone)
.pct <- function(v) if (is.null(v) || length(v) == 0 || is.na(v)) "-" else sprintf("%.0f %%", 100 * v)

quest_panel <- function(id, hub, am = NULL, ctx = list()) {
  meta <- QUEST_PANELS[QUEST_PANELS$id == id, ]
  base <- list(id = id, title = meta$title, from = meta$from, tone = "brand")
  site <- hub$site
  out <- switch(id,
    live = {
      tr <- hub$tracks(); nd <- sum(tr$cls %in% DRONE_CLASSES)
      list(kpis = list(.kpi("Tracks now", nrow(tr), "all classes"), .kpi("Drones now", nd, "", if (nd > 0) "error" else "ok"),
                       .kpi("Alerts open", hub$unacknowledged(), "unacknowledged", if (hub$unacknowledged() > 0) "error" else "ok"),
                       .kpi("Hub", if (identical(hub$mode, "demo")) "DEMO" else hub$link %||% "-", hub$mode)),
           items = if (nrow(tr)) lapply(utils::head(seq_len(nrow(tr)), 6), function(i) list(text = sprintf("%s  %s", tr$id[i], tr$cls[i]),
                    sub = sprintf("%.0f m up, %.0f %%  %s", tr$alt_m[i] %||% 0, 100 * tr$confidence[i], tr$sources[i] %||% ""), tone = if (tr$cls[i] %in% DRONE_CLASSES) "error" else "ok")) else
             list(list(text = "No tracks", sub = "", tone = "idle")))
    },
    alerts = {
      a <- hub$alerts
      if (is.null(a) || !nrow(a)) list(items = list(list(text = "No alerts this session", sub = "", tone = "ok"))) else {
        k <- utils::tail(order(as.numeric(a$sent_at)), 6)
        list(tone = if (hub$unacknowledged() > 0) "error" else "brand",
             items = lapply(rev(k), function(i) list(text = a$text[i], sub = sprintf("%s  track %s  %s", format(as.POSIXct(as.numeric(a$sent_at[i]), origin = "1970-01-01"), "%H:%M:%S"), a$track[i], if (is.na(a$ack_at[i])) "OPEN" else "acknowledged"),
                                                     tone = if (is.na(a$ack_at[i])) "error" else "ok")))
      }
    },
    objectives = {
      sc <- ctx$scorecard
      if (is.null(sc)) list(items = list(list(text = "Connect the Jetson to score the objectives", sub = "Jetson · Live > Connect", tone = "idle"))) else
        list(rows = lapply(seq_len(nrow(sc)), function(i) list(sc$objective[i], sc$status[i], sc$measured[i])), header = list("Objective", "Status", "Measured"),
             kpis = list(.kpi("Pass", sum(sc$status == "pass"), sprintf("of %d", nrow(sc)), "ok"), .kpi("Watch", sum(sc$status == "watch"), "", "warn"),
                         .kpi("Fail", sum(sc$status == "fail"), "", if (any(sc$status == "fail")) "error" else "ok"), .kpi("Not yet", sum(sc$status == "not yet"), "", "idle")))
    },
    drone = {
      st <- ctx$drone_status
      if (is.null(st) || !is.null(st$.error)) list(items = list(list(text = "Drone controller not running", sub = "Test flights > Drone control > Connect", tone = "idle"))) else {
        p <- st$position %||% list(); bat <- st$state$bat
        tr <- ctx$drone_trail
        list(tone = switch(st$mode, emergency = "error", rtl = "warn", mission = "brand", "ok"),
             kpis = list(.kpi("Mode", st$mode, if (identical(st$kind, "sim")) "SIMULATOR" else "Tello"),
                         .kpi("Battery", if (is.null(bat)) "-" else sprintf("%d %%", bat), "", if (!is.null(bat) && bat <= 25) "error" else "ok"),
                         .kpi("Height", sprintf("%.1f m", p$alt %||% 0), sprintf("%.1f m/s", p$speed %||% 0)),
                         .kpi("Mission", if (is.null(st$mission$progress)) "-" else sprintf("%.0f %%", st$mission$progress),
                              if (is.null(st$mission$cross_track)) "" else sprintf("%.1f m off path", st$mission$cross_track))),
             series = if (!is.null(tr) && nrow(tr) > 2) list(label = "Height (m), last 5 min", values = .rnd(utils::tail(tr$alt, 120), 1)) else NULL)
      }
    },
    plan = {
      pl <- ctx$plan
      if (is.null(pl) || is.null(pl$summary$length_m)) list(items = list(list(text = "No flight plan yet", sub = "Drone control > Plan and check", tone = "idle"))) else {
        s <- pl$summary
        list(tone = if (isTRUE(pl$ok)) "ok" else "error",
             kpis = list(.kpi("Pattern", pl$pattern %||% "-", if (isTRUE(pl$ok)) "flyable" else "NOT flyable", if (isTRUE(pl$ok)) "ok" else "error"),
                         .kpi("Length", sprintf("%.0f m", s$length_m), sprintf("%.1f min", s$duration_s / 60)),
                         .kpi("Battery use", sprintf("%.0f %%", s$battery_used_pct), sprintf("lands with %.0f %%", s$battery_end_pct), if (s$battery_end_pct >= (s$reserve_pct %||% 30)) "ok" else "warn"),
                         .kpi("Furthest", sprintf("%.0f m", s$max_range_m), sprintf("highest %.0f m", s$max_alt_m))),
             items = lapply(utils::head(c(unlist(pl$problems), unlist(pl$warnings)), 3), function(t) list(text = t, sub = "", tone = "warn")))
      }
    },
    detection = {
      e <- ctx$detection
      if (is.null(e)) list(items = list(list(text = "No test flight yet", sub = "Fly the test drone, then Detection check", tone = "idle"))) else {
        s <- e$summary; b <- e$by_band[e$by_band$samples > 0, ]
        list(tone = if (s$pd >= 0.9) "ok" else if (s$pd >= 0.6) "warn" else "error",
             kpis = list(.kpi("Seen", .pct(s$pd), sprintf("%d points", s$samples), if (s$pd >= 0.9) "ok" else "warn"),
                         .kpi("First seen", if (is.na(s$first_detection_s)) "-" else sprintf("%.0f s", s$first_detection_s), "after takeoff"),
                         .kpi("Error", if (is.na(s$error_median_m)) "-" else sprintf("%.1f m", s$error_median_m), "median"),
                         .kpi("As drone", .pct(s$drone_class_share), "classification")),
             bars = list(labels = as.list(b$band), values = as.list(.rnd(100 * b$pd, 0)), max = 100, unit = "% seen by range (m)"))
      }
    },
    metrics = {
      m <- ctx$metrics
      if (is.null(m) || !isTRUE(m$has_truth)) list(items = list(list(text = "No ground truth yet", sub = "Fly the test drone or load flight logs (M3 > Test drones)", tone = "idle"))) else {
        b <- m$bands[m$bands$samples > 0, ]
        list(kpis = list(.kpi("Pd", .pct(m$pd_overall), "overall"), .kpi("False / h", if (is.na(m$false_per_hour)) "-" else sprintf("%.1f", m$false_per_hour), ""),
                         .kpi("Alert time", if (is.na(m$median_latency)) "-" else sprintf("%.1f s", m$median_latency), sprintf("%s under 2 s", .pct(m$share_under_2s))),
                         .kpi("Continuity", .pct(m$continuity), sprintf("%d breaks", m$track_breaks))),
             bars = list(labels = as.list(b$label), values = as.list(.rnd(100 * b$pd, 0)), max = 100, unit = "Pd % by range"))
      }
    },
    coverage = {
      cv <- ctx$coverage_score
      list(kpis = list(.kpi("Coverage", .pct(cv), "crossing band, model, 30 m up", if (!is.na(cv %||% NA) && cv >= 0.85) "ok" else "warn"),
                       .kpi("Cameras", sum(site$sensors$type == "camera"), ""), .kpi("Acoustic", sum(site$sensors$type == "acoustic"), ""),
                       .kpi("Other", sum(!site$sensors$type %in% c("camera", "acoustic")), "")),
           items = list(list(text = "Model detection probability, not a measurement", sub = "Move or add sensors in M2 > Siting planner", tone = "idle")))
    },
    sensors = {
      s <- site$sensors; pd <- ctx$metrics$pd_by_sensor
      list(rows = lapply(seq_len(nrow(s)), function(i) list(s$name[i], s$type[i], sprintf("%.0f m", s$range_m[i]),
                                                            if (is.null(pd) || is.na(pd[s$id[i]])) "-" else .pct(pd[s$id[i]]))),
           header = list("Sensor", "Type", "Range", "Share seen"))
    },
    milestones = {
      ms <- MILESTONES; d <- as.numeric(ms$due - Sys.Date())
      list(rows = lapply(seq_len(nrow(ms)), function(i) list(ms$id[i], ms$title[i], format(ms$due[i], "%d %b %Y"), if (d[i] >= 0) sprintf("%d days", d[i]) else "due date passed")),
           header = list("", "Milestone", "Due", "Left"),
           kpis = list(.kpi("Trials", "1 Feb - 31 Mar 2027", "Hurn test range"), .kpi("Next", ms$id[d >= 0][1] %||% "-", if (any(d >= 0)) sprintf("in %d days", min(d[d >= 0])) else "")))
    },
    timing = {
      tm <- hub$timing %||% list()
      rtt <- tm$rtt_ms
      list(kpis = list(.kpi("Round trip", if (length(rtt)) sprintf("%.0f ms", stats::median(rtt)) else "-", "median ping", if (length(rtt) && stats::median(rtt) < 200) "ok" else "idle"),
                       .kpi("Snapshot lag", if (length(tm$snap_lag_ms)) sprintf("%.0f ms", stats::median(tm$snap_lag_ms)) else "-", "hub to console"),
                       .kpi("Detection age", if (length(tm$det_age_ms)) sprintf("%.0f ms", stats::median(tm$det_age_ms)) else "-", "capture to console"),
                       .kpi("Pings", tm$pongs %||% 0, sprintf("of %d", tm$pings %||% 0))),
           series = if (length(rtt) > 2) list(label = "Round trip (ms)", values = .rnd(utils::tail(rtt, 60), 0)) else NULL)
    },
    health = {
      hj <- ctx$jetson_health
      if (is.null(hj)) list(items = list(list(text = "Jetson not connected", sub = "Jetson · Live > Connect", tone = "idle"))) else
        list(kpis = list(.kpi("Detector", sprintf("%.1f fps", hj$det_fps %||% 0), hj$detector %||% ""), .kpi("Inference", sprintf("%.0f ms", hj$detector_ms %||% 0), ""),
                         .kpi("CPU", sprintf("%.0f C", hj$system$cpu_temp_c %||% NA), sprintf("load %.1f", hj$system$load1 %||% NA)),
                         .kpi("Frame age", sprintf("%.1f s", hj$frame_age_s %||% NA), "")))
    },
    list(items = list(list(text = "Unknown panel", sub = id, tone = "idle"))))
  utils::modifyList(base, out)
}

quest_panels <- function(ids, hub, am = NULL, ctx = list()) {
  sel <- utils::head(intersect(ids, QUEST_PANELS$id), QUEST_MAX_PANELS)
  # every dashboard is sent, so the headset can switch without asking the console; 'selected' is the console's choice
  list(schema = "aeraguard.quest_panels.v1", t = round(as.numeric(Sys.time()), 2), selected = as.list(sel), max = QUEST_MAX_PANELS,
       catalogue = lapply(seq_len(nrow(QUEST_PANELS)), function(i) list(id = QUEST_PANELS$id[i], title = QUEST_PANELS$title[i], from = QUEST_PANELS$from[i])),
       panels = lapply(QUEST_PANELS$id, function(id) tryCatch(quest_panel(id, hub, am, ctx), error = function(e) {
         if (exists("app_log")) app_log("Quest", sprintf("panel %s: %s", id, conditionMessage(e)), level = "WARN")
         list(id = id, title = QUEST_PANELS$title[QUEST_PANELS$id == id], from = "", tone = "idle", items = list(list(text = "Not available", sub = conditionMessage(e), tone = "warn")))
       })))
}

# ---- the context the panels and scene read (each piece optional) ------------------------------------------

quest_context <- function(hub, am = NULL, slow = FALSE) {
  ctx <- list()
  if (drone_running()) {
    r <- drone_try("/status", timeout = 2); if (isTRUE(r$ok)) ctx$drone_status <- r$value
    r <- drone_try("/track?seconds=300", timeout = 2); if (isTRUE(r$ok)) ctx$drone_trail <- drone_rows_df(r$value$rows)
    if (slow) {
      r <- drone_try("/plan", timeout = 3); if (isTRUE(r$ok) && length(r$value)) ctx$plan <- r$value
      r <- drone_try("/config", timeout = 2); if (isTRUE(r$ok)) ctx$drone_cfg <- r$value
    }
  }
  if (slow) {
    f <- sort(list.files(file.path(DATA_DIR, "drone", "flights"), pattern = "\\.csv$", full.names = TRUE), decreasing = TRUE)
    live_flight <- !is.null(ctx$drone_status) && drone_flying(ctx$drone_status) && !is.null(ctx$drone_trail) && nrow(ctx$drone_trail) > 5
    if (live_flight) {
      # the flight in progress: its own trail against the tracks so far
      d <- ctx$drone_trail[ctx$drone_trail$alt > 0.3, , drop = FALSE]
      attr(d, "id") <- "this flight"
      ctx$flight <- d
      ctx$detection <- tryCatch(drone_detection_eval(hub$site, d, hub$history, 25, 1.5, ctx$drone_status$position$sigma_m %||% 0), error = function(e) NULL)
    } else if (length(f)) {
      d <- tryCatch(utils::read.csv(f[1], stringsAsFactors = FALSE), error = function(e) NULL)
      if (!is.null(d) && nrow(d)) {
        d$time <- parse_time_vec(d$time)
        d <- d[d$alt > 0.3, , drop = FALSE]
        attr(d, "id") <- sub("\\.csv$", "", basename(f[1]))
        ctx$flight <- d
        ctx$detection <- tryCatch(drone_detection_eval(hub$site, d, hub$history, 25, 1.5, stats::median(d$sigma_m %||% 0, na.rm = TRUE)), error = function(e) NULL)
      }
    }
    ctx$metrics <- tryCatch(compute_metrics(hub$site, hub$history, hub$truth(), hub$alerts), error = function(e) NULL)
    cells <- tryCatch(score_layout(hub$site, hub$site$sensors, crossing_band_cells(hub$site, cell_m = quest_opts()$cell_m)), error = function(e) NULL)
    if (!is.null(cells)) { ctx$coverage <- cells$cells; ctx$coverage_score <- cells$coverage }
    ctx$terrain <- tryCatch(terrain_for(hub$site$id), error = function(e) NULL)
    if (jetson_connected(hub)) {
      st <- hub$settings %||% list()
      m <- jetson_try(st, "/api/metrics"); sp <- jetson_try(st, "/api/sapient"); hj <- jetson_try(st, "/health")
      ctx$jetson_health <- if (isTRUE(hj$ok)) hj$value else NULL
      ctx$scorecard <- tryCatch(jetson_scorecard(if (isTRUE(m$ok)) m$value else NULL, if (isTRUE(sp$ok)) sp$value$sensors %||% sp$value else NULL, hub, st), error = function(e) NULL)
    } else ctx$scorecard <- tryCatch(jetson_scorecard(NULL, NULL, hub, hub$settings %||% list()), error = function(e) NULL)
  }
  ctx
}

# ---- writing the files (one writer per console) -------------------------------------------------------------

quest_dir <- function() { d <- file.path(DATA_DIR, "quest"); dir.create(d, recursive = TRUE, showWarnings = FALSE); d }

quest_write <- function(name, obj) {
  js <- jsonlite::toJSON(obj, auto_unbox = TRUE, digits = NA, null = "null", na = "null")
  QUEST$cache[[name]] <- js
  f <- file.path(quest_dir(), paste0(name, ".json")); tmp <- paste0(f, ".tmp")
  writeLines(js, tmp, useBytes = TRUE)
  file.rename(tmp, f)
  invisible(js)
}

# Refreshes what is due. kind: "live" (every second), "panels" (2 s), "scene" (10 s, or when the options change).
quest_refresh <- function(hub, am = NULL, kinds = c("live", "panels", "scene")) {
  if (is.null(hub$site)) return(invisible(NULL))
  o <- quest_opts()
  slow <- "scene" %in% kinds || is.null(QUEST$slow_at) || difftime(Sys.time(), QUEST$slow_at, units = "secs") > 10
  ctx <- quest_context(hub, am, slow = slow)
  if (slow) QUEST$slow_at <- Sys.time()
  if (slow) QUEST$ctx_slow <- ctx[setdiff(names(ctx), c("drone_status", "drone_trail"))]
  full <- utils::modifyList(QUEST$ctx_slow %||% list(), ctx)
  if ("live" %in% kinds) quest_write("live", quest_live(hub, full$drone_status, full$drone_trail, o$trail_s))
  if ("panels" %in% kinds) quest_write("panels", quest_panels(o$panels, hub, am, full))
  if ("scene" %in% kinds) {
    sc <- quest_scene(hub$site, o, full$drone_cfg, full$plan, full$flight, full$detection, full$metrics, full$terrain, full$coverage)
    if (!identical(sc$version, QUEST$scene_version)) { quest_write("scene", sc); QUEST$scene_version <- sc$version }
  }
  QUEST$last_write <- Sys.time()
  invisible(TRUE)
}

# ---- the server -------------------------------------------------------------------------------------------

quest_running <- function() !is.null(QUEST$proc) && isTRUE(tryCatch(QUEST$proc$is_alive(), error = function(e) FALSE))

quest_token <- function(new = FALSE) {
  f <- file.path(quest_dir(), "token")
  if (!new && file.exists(f)) { t <- trimws(readLines(f, warn = FALSE)[1]); if (nchar(t) >= 16) return(t) }
  t <- paste(sample(c(letters, LETTERS, 0:9), 24, TRUE), collapse = "")
  writeLines(t, f); try(Sys.chmod(f, "600"), silent = TRUE)
  t
}

quest_start <- function(cfg, port = 8450L) {
  if (quest_running()) return(list(ok = TRUE, port = QUEST$port))
  if (!requireNamespace("processx", quietly = TRUE)) return(list(ok = FALSE, error = "The 'processx' R package is needed to run the Quest server"))
  py <- tryCatch(ai_python(cfg), error = function(e) "")
  if (!nzchar(py)) { py <- unname(Sys.which("python3")); if (.is_store_alias(py)) py <- "" }
  if (!nzchar(py)) return(list(ok = FALSE, error = "Python not found: set ai.python_path or AERAGUARD_PYTHON"))
  d <- quest_dir(); tok <- quest_token()
  p <- tryCatch(processx::process$new(py, c(QUEST_SCRIPT, "serve", "--web", QUEST_WEB, "--data", d, "--port", as.integer(port)),
                                      env = c(Sys.getenv(), AERAGUARD_QUEST_TOKEN = tok), stdout = "|", stderr = file.path(d, "server_stderr.log"), cleanup = TRUE),
                error = function(e) e)
  if (inherits(p, "error")) return(list(ok = FALSE, error = conditionMessage(p)))
  t0 <- Sys.time(); line <- ""
  while (as.numeric(difftime(Sys.time(), t0, units = "secs")) < 20) {
    p$poll_io(300); l <- p$read_output_lines()
    if (length(l)) { line <- l[1]; break }
    if (!p$is_alive()) break
  }
  j <- tryCatch(jsonlite::fromJSON(line), error = function(e) NULL)
  if (is.null(j) || !isTRUE(j$ok)) {
    try(p$kill(), silent = TRUE)
    return(list(ok = FALSE, error = j$error %||% paste("The Quest server did not start.", paste(utils::tail(readLines(file.path(d, "server_stderr.log"), warn = FALSE), 2), collapse = " "))))
  }
  QUEST$proc <- p; QUEST$port <- j$port; QUEST$addresses <- j$addresses; QUEST$fingerprint <- j$fingerprint; QUEST$token <- tok
  if (exists("app_log")) app_log("Quest", sprintf("Quest server on port %s (%s), certificate %s", j$port, paste(j$addresses, collapse = ", "), substr(j$fingerprint, 1, 16)))
  list(ok = TRUE, port = j$port, addresses = j$addresses, fingerprint = j$fingerprint)
}

quest_stop <- function() { if (quest_running()) try(QUEST$proc$kill(), silent = TRUE); QUEST$proc <- NULL; invisible(TRUE) }

quest_urls <- function(with_token = TRUE) {
  if (!quest_running()) return(character())
  sprintf("https://%s:%s/quest/%s", QUEST$addresses, QUEST$port, if (with_token) paste0("#k=", QUEST$token) else "")
}

quest_stats <- function() {
  if (!quest_running()) return(NULL)
  tryCatch({
    r <- httr::GET(sprintf("https://127.0.0.1:%s/api/stats", QUEST$port), httr::add_headers(`X-Quest-Token` = QUEST$token),
                   httr::config(ssl_verifypeer = FALSE, ssl_verifyhost = FALSE), httr::timeout(2))   # our own server on this computer
    jsonlite::fromJSON(httr::content(r, as = "text", encoding = "UTF-8"), simplifyVector = FALSE)
  }, error = function(e) NULL)
}
