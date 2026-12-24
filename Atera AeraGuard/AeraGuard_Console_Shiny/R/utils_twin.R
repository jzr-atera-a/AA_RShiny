# R/utils_twin.R
# Prison intelligence on the site twin: wall crossed, wing a track is heading
# for, likely drop point, line of sight, detection model and the greedy
# sensor-siting planner. Port of lib/core/twin.dart (same numbers).

WING_HEIGHT_M <- 12
CAMERA_NODE_COST_GBP <- 2350
ACOUSTIC_NODE_COST_GBP <- 1700

# Wall side crossed by the move from -> to, or NULL.
wall_crossed <- function(site, from, to) {
  for (w in site$walls) {
    for (i in seq_len(nrow(w$pts) - 1)) {
      if (!is.null(segment_intersection(from, to, w$pts[i, ], w$pts[i + 1, ]))) return(wall_side_name(w, i))
    }
  }
  NULL
}

# Nearest wing or yard whose centre lies within 35 degrees of the heading.
heading_towards <- function(site, pos, heading_deg) {
  best <- NULL; best_d <- Inf
  for (a in site_areas(site)) {
    off <- abs(wrap_deg(bearing_to(pos, a$centre) - heading_deg))
    if (off > 35) next
    d <- dist2(pos, a$centre)
    if (d < best_d) { best_d <- d; best <- a }
  }
  best
}

# First wing or yard the projected path enters within 150 m, else 60 m ahead.
predict_drop <- function(site, pos, heading_deg) {
  areas <- c(site$yards, site$wings)
  for (d in seq(5, 150, by = 5)) {
    p <- move_pt(pos, heading_deg, d)
    for (a in areas) {
      if (point_in_polygon(p, a$pts)) {
        target <- p2((p[[1]] + a$centre[[1]]) / 2, (p[[2]] + a$centre[[2]]) / 2)
        return(list(point = target, radius_m = 10 + d * 0.1, area = a))
      }
    }
  }
  list(point = move_pt(pos, heading_deg, 60), radius_m = 25, area = NULL)
}

alert_text <- function(side, heading, drop) {
  s <- if (!nzchar(side %||% "")) "Perimeter" else paste0(toupper(substr(side, 1, 1)), substring(side, 2), " wall")
  h <- if (is.null(heading)) "" else paste0(", heading ", heading$name)
  a <- drop$area
  d <- if (is.null(a)) "" else if (startsWith(a$id, "yard")) ", likely yard drop" else paste0(", likely window drop at ", a$name)
  paste0(s, " crossed", h, d)
}

line_of_sight <- function(site, s, target, target_alt) {
  sp <- p2(s$x, s$y)
  blocked <- function(a, b, height) {
    t <- segment_intersection(sp, target, a, b)
    if (is.null(t) || t < 0.02 || t > 0.98) return(FALSE)
    h <- s$height_m + (target_alt - s$height_m) * t
    h < height
  }
  for (w in site$walls) {
    for (i in seq_len(nrow(w$pts) - 1)) if (blocked(w$pts[i, ], w$pts[i + 1, ], w$height_m)) return(FALSE)
  }
  for (wing in site$wings) {
    r <- wing$pts; n <- nrow(r)
    for (i in seq_len(n)) if (blocked(r[i, ], r[(i %% n) + 1, ], WING_HEIGHT_M)) return(FALSE)
  }
  # Trees, buildings and ground from Environment Agency LiDAR, when loaded for this site (Lab > Terrain).
  g <- if (exists("terrain_for")) terrain_for(site$id) else NULL
  if (!is.null(g) && !terrain_visible(g, s$x, s$y, s$height_m, target[[1]], target[[2]], target_alt)) return(FALSE)
  TRUE
}

# Planning model, not a measurement: falls with range squared, zero outside
# the field of view or behind a wall.
detection_probability <- function(site, s, p, alt_m) {
  if (!sensor_covers(s, p)) return(0)
  if (!line_of_sight(site, s, p, alt_m)) return(0)
  p_max <- if (identical(s$type, "camera")) 0.92 else 0.7
  f <- 1 - (dist2(p2(s$x, s$y), p) / s$range_m)^2
  max(0, min(1, p_max * f))
}

combined_probability <- function(ps) 1 - prod(1 - ps)

crossing_band_cells <- function(site, cell_m = 10, outside_m = 60, inside_m = 20) {
  ring <- site_perimeter(site)
  xs <- seq(min(ring[, 1]) - outside_m, max(ring[, 1]) + outside_m, by = cell_m)
  ys <- seq(min(ring[, 2]) - outside_m, max(ring[, 2]) + outside_m, by = cell_m)
  out <- list()
  for (x in xs) for (y in ys) {
    c0 <- p2(x + cell_m / 2, y + cell_m / 2)
    d <- min(vapply(seq_len(nrow(ring) - 1), function(i) dist_to_segment(c0, ring[i, ], ring[i + 1, ]), 0))
    inside <- point_in_polygon(c0, ring)
    if ((inside && d <= inside_m) || (!inside && d <= outside_m)) {
      out[[length(out) + 1]] <- c(x = c0[[1]], y = c0[[2]], weight = if (inside) 1 else 1 - 0.5 * d / outside_m)
    }
  }
  df <- as.data.frame(do.call(rbind, out))
  df$value <- 0
  df$cell_m <- cell_m
  df
}

# Fills each cell's value with the combined detection probability of the
# sensors and returns the weighted coverage.
score_layout <- function(site, sensors, cells, alt_m = 30) {
  sl <- lapply(seq_len(nrow(sensors)), function(i) as.list(sensors[i, ]))
  cells$value <- vapply(seq_len(nrow(cells)), function(i) {
    p <- p2(cells$x[i], cells$y[i])
    combined_probability(vapply(sl, function(s) detection_probability(site, s, p, alt_m), 0))
  }, 0)
  list(cells = cells, coverage = if (sum(cells$weight) == 0) 0 else sum(cells$value * cells$weight) / sum(cells$weight))
}

siting_candidates <- function(site, spacing_m = 30) {
  ring <- site_perimeter(site)
  c0 <- site$centre
  rows <- list(); n <- 0
  for (i in seq_len(nrow(ring) - 1)) {
    a <- ring[i, ]; b <- ring[i + 1, ]
    len <- dist2(a, b)
    for (d in seq(0, len - 1e-9, by = spacing_m)) {
      p <- a + (b - a) * (d / len)
      outward <- bearing_to(c0, p)
      n <- n + 1
      rows[[length(rows) + 1]] <- data.frame(id = paste0("cand_cam_", n), name = sprintf("Camera at %.0f, %.0f", p[[1]], p[[2]]),
        type = "camera", x = p[[1]], y = p[[2]], height_m = 8, heading_deg = outward, fov_deg = 110, range_m = 250, note = "",
        stringsAsFactors = FALSE)
      rows[[length(rows) + 1]] <- data.frame(id = paste0("cand_ac_", n), name = sprintf("Acoustic at %.0f, %.0f", p[[1]], p[[2]]),
        type = "acoustic", x = p[[1]], y = p[[2]], height_m = 6, heading_deg = 0, fov_deg = 360, range_m = 180, note = "",
        stringsAsFactors = FALSE)
    }
  }
  do.call(rbind, rows)
}

# Greedy planner: best coverage gain per pound until target or max sensors.
# min_cameras (1.8.0): acoustic and radar bearings strengthen tracks but never start one (the fusion design), so a
# layout needs cameras; the first min_cameras picks are the best cameras, then the greedy choice is free.
plan_siting <- function(site, target = 0.85, max_sensors = 8, cell_m = 10, alt_m = 30, min_cameras = 2) {
  cells <- crossing_band_cells(site, cell_m = cell_m)
  cands <- siting_candidates(site)
  cl <- lapply(seq_len(nrow(cands)), function(i) as.list(cands[i, ]))
  probs <- t(vapply(cl, function(s) vapply(seq_len(nrow(cells)), function(i)
    detection_probability(site, s, p2(cells$x[i], cells$y[i]), alt_m), 0), numeric(nrow(cells))))
  if (is.null(dim(probs))) probs <- matrix(probs, nrow = length(cl))
  miss <- rep(1, nrow(cells)); w <- cells$weight; wsum <- sum(w)
  cost <- ifelse(cands$type == "camera", CAMERA_NODE_COST_GBP, ACOUSTIC_NODE_COST_GBP)
  chosen <- integer(); curve <- numeric(); coverage <- 0
  while (length(chosen) < max_sensors && (coverage < target || sum(cands$type[chosen] == "camera") < min(min_cameras, sum(cands$type == "camera")))) {
    gain <- as.numeric(probs %*% (w * miss))
    score <- gain / cost
    score[chosen] <- -1
    if (sum(cands$type[chosen] == "camera") < min_cameras && any(cands$type == "camera")) score[cands$type != "camera"] <- -1
    best <- which.max(score)
    if (length(best) == 0 || score[best] <= 0) break
    chosen <- c(chosen, best)
    miss <- miss * (1 - probs[best, ])
    coverage <- if (wsum == 0) 0 else sum(w * (1 - miss)) / wsum
    curve <- c(curve, coverage)
  }
  cells$value <- 1 - miss
  layout <- cands[chosen, , drop = FALSE]
  list(layout = layout, cells = cells, coverage = coverage, cost_gbp = sum(cost[chosen]), curve = curve)
}
