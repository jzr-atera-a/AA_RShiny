# R/utils_fusion.R -- the SAPIENT fusion hub (1.8.0)
# The fusion hub is the Jetson node software in mode "fusion" on the hub computer (aeraguard_jetson 1.1.0,
# config/fusion_hub.example.yaml). It takes SAPIENT (BSI Flex 335 v2.0) from both camera nodes, the acoustic node and
# any commercial SAPIENT sensor, fuses them into one set of tracks and serves the same live feed as a Jetson, so the
# console connects to it in Jetson · Live > Connect. Its /api/fusion reports every node it hears from.

FUSION_PORT <- 14000L

fusion_status <- function(hub) {
  if (jetson_connected(hub)) {
    r <- jetson_try(hub$settings, "/api/fusion", cache_s = 2)
    if (!isTRUE(r$ok)) return(list(ok = FALSE, source = "live", error = r$error))
    v <- r$value
    if (!isTRUE(v$enabled)) return(list(ok = FALSE, source = "live", error = "The connected hub is a camera node, not the fusion hub (mode is not 'fusion'). Point the console at the hub computer."))
    return(list(ok = TRUE, source = "live", value = v))
  }
  list(ok = TRUE, source = "demo", value = fusion_demo_status(hub))
}

# What the fusion hub would report for the demo hub's sensors and tracks (labelled DEMO where shown).
fusion_demo_status <- function(hub) {
  s <- hub$site$sensors
  tr <- hub$tracks()
  now <- as.numeric(Sys.time())
  srcs <- if (nrow(tr)) strsplit(tr$sources, ",\\s*") else list()
  nodes <- lapply(seq_len(nrow(s)), function(i) {
    n_det <- sum(vapply(srcs, function(x) s$id[i] %in% x, TRUE))
    g <- to_geo(hub$site$origin, s$x[i], s$y[i])
    list(node_id = sprintf("demo-%s", s$id[i]), sensor = s$id[i], name = s$name[i], type = s$type[i], peer = "demo",
         registered = TRUE, connected = TRUE, status = "ok", system = "SYSTEM_OK",
         counts = list(registration = 1L, status_report = 12L, detection_report = as.integer(40 + 10 * n_det), alert = 0L,
                       other = 0L, invalid = 0L, no_location = 0L),
         problems = list(), last_seen_s = 0.4, location = list(lat = g[["lat"]], lon = g[["lon"]], alt_m = s$height_m[i]),
         clock_skew_s = 0.02)
  })
  # 1.9.0: a SIMULATED commercial radar (own id scheme, location from its StatusReport, not in the site file)
  rg <- to_geo(hub$site$origin, 140, -140)
  nodes[[length(nodes) + 1]] <- list(node_id = "6f1c2d0e-9a4b-4c7e-8f00-5a1d00c0ffee", sensor = "ext-RADAR-A1", name = "Simulated commercial radar",
       type = "radar", peer = "simulated", registered = TRUE, connected = TRUE, status = "ok", system = "SYSTEM_OK", simulated = TRUE,
       counts = list(registration = 1L, status_report = 300L, detection_report = 2400L + as.integer(now %% 60) * 4L, alert = 0L, other = 0L, invalid = 0L, no_location = 0L),
       problems = list(), last_seen_s = 0.3, location = list(lat = rg[["lat"]], lon = rg[["lon"]], alt_m = 4), clock_skew_s = 0.04,
       task_acks = list(list(task_id = "demo-task", status = "accepted", reasons = list("Accepted"))))
  tracks <- lapply(seq_len(nrow(tr)), function(i) list(id = tr$id[i], class = tr$cls[i], sources = as.list(c(srcs[[i]], if (i == 1) "ext-RADAR-A1")),
                                                        confidence = tr$confidence[i], payload = FALSE))
  list(enabled = TRUE, listening = FUSION_PORT, uptime_s = 600L, nodes = nodes, tracks = tracks,
       multi_sensor_tracks = sum(lengths(srcs) >= 2), rejected_connections = 0L)
}

fusion_nodes_df <- function(st, site) {
  nodes <- st$nodes %||% list()
  if (!length(nodes)) return(data.frame(Sensor = character(), Type = character(), Status = character(), Registered = character(),
                                        Detections = integer(), Invalid = integer(), `Last heard` = character(), `Clock skew` = character(),
                                        Where = character(), Problems = character(), check.names = FALSE))
  g <- function(x, k, d = NA) if (is.null(x[[k]])) d else x[[k]]
  data.frame(
    Sensor = vapply(nodes, g, "", "sensor"),
    Type = vapply(nodes, function(n) as.character(g(n, "type", "")), ""),
    Status = vapply(nodes, function(n) as.character(g(n, "status", "")), ""),
    Registered = vapply(nodes, function(n) if (isTRUE(n$registered)) "yes" else "no", ""),
    Detections = vapply(nodes, function(n) as.integer(n$counts$detection_report %||% 0L), 0L),
    Invalid = vapply(nodes, function(n) as.integer(n$counts$invalid %||% 0L), 0L),
    `Last heard` = vapply(nodes, function(n) if (is.null(n$last_seen_s)) "-" else sprintf("%.1f s ago", as.numeric(n$last_seen_s)), ""),
    `Clock skew` = vapply(nodes, function(n) if (is.null(n$clock_skew_s)) "-" else sprintf("%+.2f s", as.numeric(n$clock_skew_s)), ""),
    Where = vapply(nodes, function(n) {
      if (!is.null(site) && n$sensor %in% site$sensors$id) "site file"
      else if (!is.null(n$location)) sprintf("%.5f, %.5f (its StatusReport)", as.numeric(n$location$lat), as.numeric(n$location$lon))
      else "unknown: bearings cannot be used"
    }, ""),
    Problems = vapply(nodes, function(n) paste(unlist(n$problems), collapse = "; "), ""),
    check.names = FALSE, stringsAsFactors = FALSE)
}

# Which sensors in the site file the hub has not heard from, and the checks behind the M2 criterion.
fusion_checks <- function(st, site) {
  nodes <- st$nodes %||% list()
  heard <- vapply(nodes, function(n) as.character(n$sensor), "")
  reg <- vapply(nodes, function(n) isTRUE(n$registered), TRUE)
  expected <- if (is.null(site)) character() else site$sensors$id
  missing <- setdiff(expected, heard[reg])
  skew <- suppressWarnings(max(abs(vapply(nodes, function(n) as.numeric(n$clock_skew_s %||% 0), 0)), 0))
  tracks <- st$tracks %||% list()
  multi <- sum(vapply(tracks, function(t) length(t$sources) >= 2, TRUE))
  data.frame(
    Check = c("Every sensor in the site file registered", "No invalid SAPIENT messages", "Node clocks within 0.1 s",
              "Two or more drones tracked at once", "Tracks confirmed by two or more sensors"),
    Result = c(if (length(missing)) paste("missing:", paste(missing, collapse = ", ")) else sprintf("%d of %d", sum(expected %in% heard[reg]), length(expected)),
               sprintf("%d invalid", sum(vapply(nodes, function(n) as.integer(n$counts$invalid %||% 0L), 0L))),
               sprintf("worst %.2f s", skew),
               sprintf("%d drone tracks now", sum(vapply(tracks, function(t) t$class %in% DRONE_CLASSES_ALL, TRUE))),
               sprintf("%d of %d tracks", multi, length(tracks))),
    Pass = c(!length(missing), all(vapply(nodes, function(n) as.integer(n$counts$invalid %||% 0L), 0L) == 0L), skew <= 0.1,
             sum(vapply(tracks, function(t) t$class %in% DRONE_CLASSES_ALL, TRUE)) >= 2, multi >= 1),
    stringsAsFactors = FALSE)
}

DRONE_CLASSES_ALL <- c("multirotor", "fixed_wing", "hybrid_vtol", "drone")

# 1.9.0: send a SAPIENT Task to one node through the hub. In demo, a SIMULATED TaskAck as a camera node answers.
FUSION_TASKS <- c("Get Status" = "request:Get Status", "Start" = "control:start", "Stop" = "control:stop", "Pause" = "control:pause",
                  "Detection threshold: low" = "detection_threshold:low", "Detection threshold: medium" = "detection_threshold:medium",
                  "Detection threshold: high" = "detection_threshold:high", "Report rate: low" = "report_rate:low",
                  "Report rate: high" = "report_rate:high", "Mode: Default" = "mode:Default")

fusion_task_query <- function(sensor, task) {
  kv <- strsplit(task, ":", fixed = TRUE)[[1]]
  sprintf("/api/fusion/task?sensor=%s&%s=%s", utils::URLencode(sensor, reserved = TRUE), kv[1], utils::URLencode(kv[2], reserved = TRUE))
}

fusion_send_task <- function(hub, sensor, task) {
  if (jetson_connected(hub)) {
    r <- jetson_try(hub$settings, fusion_task_query(sensor, task), cache_s = 0)
    if (!isTRUE(r$ok)) return(list(ok = FALSE, error = r$error))
    return(list(ok = TRUE, simulated = FALSE, task_id = r$value$task_id, status = "sent: the TaskAck shows in the node's row"))
  }
  kv <- strsplit(task, ":", fixed = TRUE)[[1]]
  st <- if (identical(kv[1], "mode") && !identical(kv[2], "Default")) "rejected" else if (identical(kv[1], "request")) "completed" else "accepted"
  list(ok = TRUE, simulated = TRUE, task_id = sprintf("sim-%x", as.integer((as.numeric(Sys.time()) * 1000) %% 1e9)),
       status = sprintf("%s (SIMULATED TaskAck)", st))
}
