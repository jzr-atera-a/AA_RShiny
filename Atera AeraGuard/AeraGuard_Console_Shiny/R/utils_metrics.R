# R/utils_metrics.R
# Self-verification metrics (M3), as in the Flutter app's lib/core/metrics.dart:
# detection probability by range band, false tracks per hour, crossing-to-
# alert time and track continuity, by matching fused track points to ground
# truth within 30 m and 0.75 s. Also the heatmap binning.

DRONE_CLASSES <- c("multirotor", "fixed_wing", "hybrid_vtol", "drone")

compute_metrics <- function(site, tracks, truth, alerts, max_dist_m = 30, max_dt_s = 0.75,
                            band_edges = c(0, 50, 100, 150, 200, 250)) {
  drones <- tracks[tracks$cls %in% DRONE_CLASSES, , drop = FALSE]
  drones <- drones[order(drones$time), , drop = FALSE]
  truth <- truth[order(truth$time), , drop = FALSE]
  sx <- site$sensors$x; sy <- site$sensors$y
  band_of <- function(x, y) {
    d <- if (length(sx)) min(sqrt((sx - x)^2 + (sy - y)^2)) else Inf
    max(which(band_edges <= d), 1)
  }
  bands <- data.frame(from_m = band_edges, to_m = c(band_edges[-1], Inf), samples = 0L, detected = 0L)
  sensor_hits <- setNames(rep(0, length(site$sensors$id)), site$sensors$id)
  obj_samples <- list(); obj_hits <- list(); obj_tracks <- list()
  matched <- character()
  missed <- list(); detected <- list()
  hits <- 0
  for (i in seq_len(nrow(truth))) {
    s <- truth[i, ]
    b <- band_of(s$x, s$y)
    bands$samples[b] <- bands$samples[b] + 1L
    obj_samples[[s$object_id]] <- (obj_samples[[s$object_id]] %||% 0) + 1
    w <- which(drones$time >= s$time - max_dt_s & drones$time <= s$time + max_dt_s)
    best <- NA_integer_
    if (length(w)) {
      d <- sqrt((drones$x[w] - s$x)^2 + (drones$y[w] - s$y)^2)
      if (min(d) <= max_dist_m) best <- w[which.min(d)]
    }
    if (!is.na(best)) {
      bands$detected[b] <- bands$detected[b] + 1L
      hits <- hits + 1
      detected[[length(detected) + 1]] <- c(s$x, s$y)
      tid <- drones$track_id[best]
      matched <- union(matched, tid)
      obj_hits[[s$object_id]] <- (obj_hits[[s$object_id]] %||% 0) + 1
      obj_tracks[[s$object_id]] <- union(obj_tracks[[s$object_id]], tid)
      for (src in strsplit(drones$sources[best], ",", fixed = TRUE)[[1]]) if (src %in% names(sensor_hits)) sensor_hits[[src]] <- sensor_hits[[src]] + 1
    } else {
      missed[[length(missed) + 1]] <- c(s$x, s$y)
    }
  }
  false_pts <- list(); false_tracks <- 0
  if (nrow(truth) > 0) {
    seen <- character()
    for (i in seq_len(nrow(drones))) {
      tid <- drones$track_id[i]
      if (tid %in% matched || tid %in% seen) next
      seen <- c(seen, tid); false_tracks <- false_tracks + 1
      false_pts[[length(false_pts) + 1]] <- c(drones$x[i], drones$y[i])
    }
  }
  times <- c(tracks$time, truth$time)
  hours <- if (length(times) > 1) (max(times) - min(times)) / 3600 else 0

  crossings <- list()
  if (nrow(truth) > 1) for (i in 2:nrow(truth)) {
    a <- truth[i - 1, ]; b <- truth[i, ]
    if (a$object_id != b$object_id) next
    side <- wall_crossed(site, p2(a$x, a$y), p2(b$x, b$y))
    if (!is.null(side) && inside_perimeter(site, p2(b$x, b$y))) crossings[[length(crossings) + 1]] <- list(time = b$time, side = side)
  }
  lat <- data.frame(alert_id = character(), side = character(), seconds = numeric(), matched_truth = logical(), stringsAsFactors = FALSE)
  false_alerts <- 0
  for (i in seq_len(nrow(alerts))) {
    al <- alerts[i, ]
    side <- side_from_text(al$text)
    sent <- as.numeric(al$sent_at); crossed <- as.numeric(al$crossed_at)
    if (length(crossings) == 0) {
      lat[nrow(lat) + 1, ] <- list(al$id, side, sent - crossed, FALSE); next
    }
    best <- NULL; best_dt <- 5
    for (c0 in crossings) {
      dt <- sent - c0$time
      if (dt >= -0.5 && dt < best_dt) { best_dt <- dt; best <- c0 }
    }
    if (is.null(best)) false_alerts <- false_alerts + 1 else lat[nrow(lat) + 1, ] <- list(al$id, best$side, max(0, best_dt), TRUE)
  }
  total <- nrow(truth)
  cont <- 0; nobj <- 0; breaks <- 0
  for (o in names(obj_samples)) {
    cont <- cont + (obj_hits[[o]] %||% 0) / obj_samples[[o]]; nobj <- nobj + 1
    breaks <- breaks + max(0, length(obj_tracks[[o]] %||% "x") - 1)
  }
  bands$pd <- ifelse(bands$samples == 0, NA, bands$detected / bands$samples)
  bands$label <- ifelse(is.infinite(bands$to_m), sprintf("%.0f+ m", bands$from_m), sprintf("%.0f-%.0f m", bands$from_m, bands$to_m))
  pts <- function(l) if (length(l)) as.data.frame(do.call(rbind, l)) |> setNames(c("x", "y")) else data.frame(x = numeric(), y = numeric())
  list(
    bands = bands, pd_overall = if (total == 0) NA else hits / total,
    pd_by_sensor = if (total == 0) sensor_hits * NA else sensor_hits / total,
    observed_hours = hours, false_tracks = false_tracks, false_alerts = false_alerts,
    false_per_hour = if (hours <= 0) NA else false_tracks / hours,
    latencies = lat, median_latency = if (nrow(lat)) stats::median(lat$seconds) else NA,
    share_under_2s = if (nrow(lat)) mean(lat$seconds < 2) else NA,
    continuity = if (nobj == 0) NA else cont / nobj, track_breaks = breaks,
    missed = pts(missed), false_points = pts(false_pts), detected = pts(detected),
    has_truth = sum(bands$samples) > 0
  )
}

side_from_text <- function(text) {
  m <- regmatches(text, regexec("^(\\w+) wall", text, ignore.case = TRUE))[[1]]
  if (length(m) < 2) "unknown" else tolower(m[2])
}

# Counts points per square cell; value scaled to 0..1 by the busiest cell
# unless normalise_by is given (e.g. hours, for "per hour").
bin_points <- function(pts, cell_m = 10, normalise_by = NULL) {
  if (is.null(pts) || nrow(pts) == 0) return(data.frame(x = numeric(), y = numeric(), cell_m = numeric(), value = numeric(), count = integer()))
  kx <- floor(pts$x / cell_m); ky <- floor(pts$y / cell_m)
  tab <- stats::aggregate(list(count = rep(1L, length(kx))), by = list(kx = kx, ky = ky), FUN = sum)
  data.frame(x = (tab$kx + 0.5) * cell_m, y = (tab$ky + 0.5) * cell_m, cell_m = cell_m,
             value = if (is.null(normalise_by)) tab$count / max(tab$count) else tab$count / normalise_by, count = tab$count)
}
