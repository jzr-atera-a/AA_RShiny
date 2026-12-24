# R/utils_drone.R
# The test drone from the console: a Tello / Tello EDU / RoboMaster TT (or the built-in simulator) flown by the
# Python controller python_backend/aeraguard_drone.py, which runs as one background process per console on
# 127.0.0.1 (random port and token for each start). The console sends commands and plans over its local HTTP API
# and reads the status at 2 Hz. One drone per console, shared by every browser, like the hub.
#
# While the drone flies, its position is
#  - drawn on the console's maps and in the 3D prison,
#  - passed to the demo hub (and, when the Jetson runs in simulate mode, to the Jetson) as a simulated target, so the
#    detection chain sees it as it would see the real drone,
#  - kept as ground truth: each saved flight becomes test-drone truth for M3 Metrics and the Detection check.

DRONE_SCRIPT <- normalizePath(file.path("python_backend", "aeraguard_drone.py"), mustWork = FALSE)
DRONE <- new.env()
DRONE$proc <- NULL

# Tello SDK facts shown in the tab
DRONE_MODELS <- data.frame(
  model = c("Ryze Tello EDU", "DJI RoboMaster TT", "Ryze Tello"),
  sdk = c("2.0", "3.0", "1.3"),
  wifi = c("Own, or site Wi-Fi", "Own, or site Wi-Fi", "Own only"),
  pads = c("Yes", "Yes", "No"),
  weight = c("87 g", "87 g + module", "80 g"),
  stringsAsFactors = FALSE)

drone_site_json <- function(site, path) {
  ring <- function(m) lapply(seq_len(nrow(m)), function(i) c(m[i, 1], m[i, 2]))
  area <- function(a) list(id = a$id, name = a$name, points = ring(a$pts))
  s <- site$sensors
  j <- list(id = site$id, origin = site$origin, restricted_zone_m = site$zone_m,
            walls = lapply(site$walls, function(w) list(id = w$id, height_m = w$height_m, points = ring(w$pts), sides = as.list(w$sides))),
            wings = lapply(site$wings, area), yards = lapply(site$yards, area),
            sensors = lapply(seq_len(nrow(s)), function(i) as.list(s[i, c("id", "type", "x", "y", "height_m", "heading_deg", "fov_deg", "range_m")])))
  writeLines(jsonlite::toJSON(j, auto_unbox = TRUE, digits = NA), path)
  path
}

drone_running <- function() !is.null(DRONE$proc) && isTRUE(tryCatch(DRONE$proc$is_alive(), error = function(e) FALSE))

drone_start <- function(cfg, site) {
  if (drone_running()) return(list(ok = TRUE, port = DRONE$port))
  if (!requireNamespace("processx", quietly = TRUE)) return(list(ok = FALSE, error = "The 'processx' R package is needed to run the drone controller"))
  py <- tryCatch(ai_python(cfg), error = function(e) "")
  if (!nzchar(py)) { py <- unname(Sys.which("python3")); if (.is_store_alias(py)) py <- "" }
  if (!nzchar(py)) return(list(ok = FALSE, error = "Python not found: set ai.python_path or AERAGUARD_PYTHON"))
  dir <- file.path(DATA_DIR, "drone"); dir.create(file.path(dir, "flights"), recursive = TRUE, showWarnings = FALSE)
  sitef <- drone_site_json(site, file.path(dir, "site.json"))
  token <- paste(sample(c(letters, LETTERS, 0:9), 32, TRUE), collapse = "")
  port <- if (requireNamespace("httpuv", quietly = TRUE)) httpuv::randomPort(20000, 40000) else 8770L
  env <- c(Sys.getenv(), AERAGUARD_DRONE_TOKEN = token)
  p <- tryCatch(processx::process$new(py, c(DRONE_SCRIPT, "serve", "--port", port, "--site", sitef, "--data", dir),
                                      env = env, stdout = "|", stderr = file.path(dir, "controller_stderr.log"), cleanup = TRUE),
                error = function(e) e)
  if (inherits(p, "error")) return(list(ok = FALSE, error = conditionMessage(p)))
  t0 <- Sys.time(); line <- ""
  while (as.numeric(difftime(Sys.time(), t0, units = "secs")) < 15) {
    p$poll_io(300)
    l <- p$read_output_lines()
    if (length(l)) { line <- l[1]; break }
    if (!p$is_alive()) break
  }
  j <- tryCatch(jsonlite::fromJSON(line), error = function(e) NULL)
  if (is.null(j) || !isTRUE(j$ok)) {
    try(p$kill(), silent = TRUE)
    err <- tryCatch(paste(utils::tail(readLines(file.path(dir, "controller_stderr.log")), 3), collapse = " "), error = function(e) "")
    return(list(ok = FALSE, error = paste("The drone controller did not start.", err)))
  }
  DRONE$proc <- p; DRONE$port <- j$port; DRONE$token <- token; DRONE$dir <- dir; DRONE$site_id <- site$id
  DRONE$truth_added <- character()
  if (exists("app_log")) app_log("Drone", sprintf("Controller started on 127.0.0.1:%s (pid %s)", j$port, j$pid))
  list(ok = TRUE, port = j$port)
}

drone_stop <- function() {
  if (drone_running()) {
    st <- tryCatch(drone_api("/status"), error = function(e) NULL)
    if (!is.null(st) && st$mode %in% c("taking_off", "hover", "mission", "manual", "rtl", "landing")) stop("The drone is flying: land it first")
    try(DRONE$proc$kill(), silent = TRUE)
  }
  DRONE$proc <- NULL
  invisible(TRUE)
}

# Calls the controller. body = NULL -> GET. Errors carry the controller's own message.
drone_api <- function(path, body = NULL, timeout = 8) {
  if (!drone_running()) stop("The drone controller is not running")
  url <- sprintf("http://127.0.0.1:%s%s", DRONE$port, path)
  h <- httr::add_headers(`X-Drone-Token` = DRONE$token)
  r <- if (is.null(body)) httr::GET(url, h, httr::timeout(timeout)) else
    httr::POST(url, h, body = if (length(body)) jsonlite::toJSON(body, auto_unbox = TRUE, null = "null", digits = NA) else "{}",
               httr::content_type_json(), httr::timeout(timeout))
  j <- jsonlite::fromJSON(httr::content(r, as = "text", encoding = "UTF-8"), simplifyVector = FALSE)
  if (httr::status_code(r) >= 400) stop(j$error %||% sprintf("HTTP %d", httr::status_code(r)))
  j
}

# One drone of the fleet: GET gets ?drone=, POST gets "drone" in the body (d1 when NULL, as before 1.8.0).
drone_path_for <- function(path, drone) if (is.null(drone) || identical(drone, "d1")) path else paste0(path, if (grepl("\\?", path)) "&" else "?", "drone=", drone)

drone_try <- function(path, body = NULL, timeout = 8) tryCatch(list(ok = TRUE, value = drone_api(path, body, timeout)),
                                                                error = function(e) list(ok = FALSE, error = conditionMessage(e)))

drone_flying <- function(st) !is.null(st) && isTRUE(st$mode %in% c("taking_off", "hover", "mission", "manual", "rtl", "landing"))

drone_rows_df <- function(rows) {
  if (!length(rows)) return(data.frame(time = as.POSIXct(character(), tz = "UTC"), x = numeric(), y = numeric(), alt = numeric(),
                                       heading = numeric(), speed = numeric(), battery = numeric(), mode = character(), lat = numeric(), lon = numeric()))
  num <- function(k) vapply(rows, function(r) as.numeric(r[[k]] %||% NA), 0)
  data.frame(time = parse_time_vec(vapply(rows, function(r) r$time %||% NA_character_, "")), x = num("x"), y = num("y"), alt = num("alt"),
             heading = num("heading"), speed = num("speed"), battery = num("battery"),
             mode = vapply(rows, function(r) r$mode %||% "", ""), lat = num("lat"), lon = num("lon"), stringsAsFactors = FALSE)
}

parse_time_vec <- function(s) {
  t <- as.POSIXct(sub("Z$", "", s), format = "%Y-%m-%dT%H:%M:%OS", tz = "UTC")
  t
}

# The drone, as a target for the hub that is watching: the demo hub senses it like its own drones; a Jetson in
# simulate mode adds it to its simulated world. A Jetson in live mode ignores this (its cameras see the real drone).
# 1.8.0: each drone keeps its own id (d1 = TESTDRONE as before, d2 = TESTDRONE-D2) so two test drones are two targets.
drone_target_id <- function(st) { d <- st$drone %||% "d1"; if (identical(d, "d1")) "TESTDRONE" else paste0("TESTDRONE-", toupper(d)) }

drone_relay <- function(hub, st) {
  p <- st$position
  if (is.null(p) || !drone_flying(st) || is.null(p$x)) return(invisible(FALSE))
  id <- drone_target_id(st)
  if (identical(hub$mode, "demo") && !is.null(hub$demo) && is.function(hub$demo$set_external)) {
    hub$demo$set_external(id, p2(p$x, p$y), p$alt, p$heading, p$speed)
    return(invisible(TRUE))
  }
  if (identical(hub$mode, "live") && identical(hub$link, "up") && is.function(hub$send)) {
    hub$send(list(type = "sim_truth", id = tolower(id), x = p$x, y = p$y, alt = p$alt, heading = p$heading, speed = p$speed))
    return(invisible(TRUE))
  }
  invisible(FALSE)
}

# A saved flight (CSV from the controller) as ground truth rows for M3 Metrics (hub$extra_truth).
drone_flight_truth <- function(csv, site) {
  d <- utils::read.csv(csv, stringsAsFactors = FALSE)
  if (!nrow(d)) return(NULL)
  d <- d[d$mode %in% c("hover", "mission", "manual", "rtl", "taking_off", "landing") & d$alt > 0.5, , drop = FALSE]
  if (!nrow(d)) return(NULL)
  data.frame(object_id = sub("\\.csv$", "", basename(csv)), time = as.numeric(parse_time_vec(d$time)), x = d$x, y = d$y, alt_m = d$alt)
}

drone_add_truth <- function(hub, csv) {
  if (csv %in% (DRONE$truth_added %||% character())) return(invisible(FALSE))
  t <- tryCatch(drone_flight_truth(csv, hub$site), error = function(e) NULL)
  if (is.null(t)) return(invisible(FALSE))
  hub$extra_truth <- rbind(hub$extra_truth, t)
  DRONE$truth_added <- c(DRONE$truth_added, csv)
  if (exists("audit_log")) audit_log("drone_truth", basename(csv), detail = sprintf("%d points", nrow(t)))
  invisible(TRUE)
}

# ---- detection check: did the system see the test drone? ----------------------------------------------------

DRONE_BANDS <- c(0, 25, 50, 100, 150, 200, 300)

# truth: data.frame time (POSIXct or numeric), x, y, alt; history: hub$history (time numeric, track_id, x, y, alt_m,
# cls, confidence, sources). A truth point counts as detected when a track point lies within max_dist_m (plus the
# drone's own position uncertainty) and max_dt_s of it. Returns per-point matches and a summary.
drone_detection_eval <- function(site, truth, history, max_dist_m = 25, max_dt_s = 1.5, sigma_m = 0) {
  if (is.null(truth) || !nrow(truth)) return(NULL)
  tt <- as.numeric(truth$time)
  h <- history %||% data.frame()
  sx <- site$sensors$x[site$sensors$type == "camera"]; sy <- site$sensors$y[site$sensors$type == "camera"]
  if (!length(sx)) { sx <- site$sensors$x; sy <- site$sensors$y }
  rng <- vapply(seq_len(nrow(truth)), function(i) if (length(sx)) min(sqrt((sx - truth$x[i])^2 + (sy - truth$y[i])^2)) else NA_real_, 0)
  det <- logical(nrow(truth)); err <- rep(NA_real_, nrow(truth)); cls <- rep(NA_character_, nrow(truth)); tid <- rep(NA_character_, nrow(truth))
  srcs <- rep(NA_character_, nrow(truth))
  if (nrow(h)) {
    for (i in seq_len(nrow(truth))) {
      k <- which(abs(h$time - tt[i]) <= max_dt_s)
      if (!length(k)) next
      # each track's point nearest in time, then the nearest track
      k <- unlist(lapply(split(k, h$track_id[k]), function(kk) kk[which.min(abs(h$time[kk] - tt[i]))]), use.names = FALSE)
      d <- sqrt((h$x[k] - truth$x[i])^2 + (h$y[k] - truth$y[i])^2)
      j <- which.min(d)
      if (d[j] <= max_dist_m + sigma_m) {
        det[i] <- TRUE; err[i] <- d[j]; cls[i] <- h$cls[k[j]]; tid[i] <- h$track_id[k[j]]; srcs[i] <- h$sources[k[j]]
      }
    }
  }
  band <- cut(rng, DRONE_BANDS, right = FALSE, include.lowest = TRUE)
  by_band <- do.call(rbind, lapply(levels(band), function(b) {
    k <- which(band == b)
    data.frame(band = b, samples = length(k), detected = sum(det[k]), pd = if (length(k)) mean(det[k]) else NA_real_, stringsAsFactors = FALSE)
  }))
  inside <- vapply(seq_len(nrow(truth)), function(i) inside_perimeter(site, p2(truth$x[i], truth$y[i])), TRUE)
  first_in <- if (any(inside)) min(tt[inside]) else NA_real_
  first_det <- if (any(det)) min(tt[det]) else NA_real_
  list(points = data.frame(time = tt, x = truth$x, y = truth$y, alt = truth$alt, range_m = rng, detected = det, error_m = err, cls = cls,
                           track = tid, sources = srcs, inside = inside),
       by_band = by_band,
       summary = list(samples = nrow(truth), pd = mean(det), error_median_m = if (any(det)) stats::median(err[det]) else NA_real_,
                      drone_class_share = if (any(det)) mean(cls[det] %in% DRONE_CLASSES) else NA_real_,
                      tracks = length(unique(stats::na.omit(tid))), first_detection_s = if (!is.na(first_det)) first_det - min(tt) else NA_real_,
                      crossed_wall = any(inside), first_inside = first_in,
                      max_range_detected_m = if (any(det)) max(rng[det]) else NA_real_))
}
