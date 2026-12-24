# R/utils_live_feed.R
# Hub live feed protocol, shared with the Flutter app: eight update
# intervals, auto-level rules, message parsing and the subscribe/ack frames.
# Messages are lists with a `type`: snapshot, alert, ack, level, evidence.

LIVE_INTERVALS <- c(0.2, 0.3, 0.5, 1.0, 1.5, 2.0, 3.0, 5.0)
LEVEL_REASONS <- c(
  "Track inside the wall line or within 50 m of it",
  "Track in the 400 m zone heading for the wall",
  "Track inside the 400 m zone",
  "Track outside the zone",
  "Detections without a confirmed track",
  "Quiet, test drones powered on",
  "Quiet, client on mobile data or battery saver",
  "Idle: node health only"
)

interval_for_level <- function(level) LIVE_INTERVALS[max(1, min(8, as.integer(level)))]

auto_level <- function(site, positions, headings, has_detections, test_drones_on = FALSE, low_power = FALSE) {
  if (length(positions) > 0) {
    ring <- site_perimeter(site)
    c0 <- site$centre
    level <- 4
    for (i in seq_along(positions)) {
      p <- positions[[i]]
      d_wall <- min(vapply(seq_len(nrow(ring) - 1), function(k) dist_to_segment(p, ring[k, ], ring[k + 1, ]), 0))
      if (point_in_polygon(p, ring) || d_wall <= 50) return(1L)
      if (dist2(p, c0) <= site$zone_m) {
        towards <- abs(wrap_deg(bearing_to(p, c0) - headings[[i]])) <= 45
        level <- if (towards) min(level, 2) else min(level, 3)
      }
    }
    return(as.integer(level))
  }
  if (isTRUE(has_detections)) return(5L)
  if (isTRUE(test_drones_on)) return(6L)
  if (isTRUE(low_power)) return(7L)
  8L
}

# ---- time helpers (UTC, millisecond ISO 8601 as the Dart app writes) -------

utc_now <- function() as.POSIXct(Sys.time(), tz = "UTC")

iso_ms <- function(t) {
  if (is.null(t) || length(t) == 0 || is.na(t)) return(NA_character_)
  t <- as.POSIXct(t, tz = "UTC")
  secs <- as.numeric(t)
  ms <- round((secs - floor(secs)) * 1000)
  base <- floor(secs)
  if (ms == 1000) { base <- base + 1; ms <- 0 }
  paste0(format(as.POSIXct(base, origin = "1970-01-01", tz = "UTC"), "%Y-%m-%dT%H:%M:%S", tz = "UTC"), sprintf(".%03dZ", ms))
}

parse_time <- function(s) {
  if (is.null(s) || length(s) == 0 || is.na(s) || !nzchar(s)) return(as.POSIXct(NA, tz = "UTC"))
  s <- sub("Z$", "", as.character(s))
  t <- as.POSIXct(s, format = "%Y-%m-%dT%H:%M:%OS", tz = "UTC")
  if (is.na(t)) t <- as.POSIXct(s, tz = "UTC")
  t
}

# ---- parsing ---------------------------------------------------------------

empty_tracks <- function() data.frame(id = character(), lat = numeric(), lon = numeric(), alt_m = numeric(), speed_ms = numeric(),
  heading_deg = numeric(), cls = character(), confidence = numeric(), sources = character(), wall_crossed = character(),
  heading_to = character(), payload = logical(), stringsAsFactors = FALSE)

empty_detections <- function() data.frame(sensor = character(), time = as.POSIXct(character(), tz = "UTC"), bearing_deg = numeric(),
  elevation_deg = numeric(), cls = character(), confidence = numeric(), stringsAsFactors = FALSE)

.chr <- function(x, d = NA_character_) if (is.null(x)) d else as.character(x)
.num <- function(x, d = NA_real_) if (is.null(x)) d else suppressWarnings(as.numeric(x))

# Health per node: the hub may send "ok" or an object with status, temp_c, fps...
normalise_health <- function(h) {
  if (is.null(h)) return(list())
  lapply(h, function(v) if (is.list(v)) { v$status <- v$status %||% "ok"; v } else list(status = as.character(v)))
}

parse_snapshot <- function(j) {
  tr <- j$tracks %||% list()
  tracks <- if (length(tr) == 0) empty_tracks() else do.call(rbind, lapply(tr, function(t) data.frame(
    id = .chr(t$id), lat = .num(t$lat), lon = .num(t$lon), alt_m = .num(t$alt_m, 0), speed_ms = .num(t$speed_ms, 0),
    heading_deg = .num(t$heading_deg, 0), cls = .chr(t$class, "unknown"), confidence = .num(t$confidence, 0),
    sources = paste(unlist(t$sources %||% list()), collapse = ","), wall_crossed = .chr(t$wall_crossed),
    heading_to = .chr(t$heading_to), payload = isTRUE(t$payload), stringsAsFactors = FALSE)))
  dz <- j$drop_zones %||% list()
  zones <- if (length(dz) == 0) data.frame(track = character(), lat = numeric(), lon = numeric(), radius_m = numeric(), area = character())
    else do.call(rbind, lapply(dz, function(z) data.frame(track = .chr(z$track), lat = .num(z$lat), lon = .num(z$lon),
      radius_m = .num(z$radius_m, 15), area = .chr(z$area), stringsAsFactors = FALSE)))
  de <- j$detections %||% list()
  dets <- if (length(de) == 0) empty_detections() else do.call(rbind, lapply(de, function(d) data.frame(
    sensor = .chr(d$sensor), time = parse_time(d$time), bearing_deg = .num(d$bearing_deg, 0), elevation_deg = .num(d$elevation_deg, 0),
    cls = .chr(d$class, "unknown"), confidence = .num(d$confidence, 0), stringsAsFactors = FALSE)))
  list(type = "snapshot", seq = as.integer(.num(j$seq, 0)), hub_time = parse_time(j$hub_time), level = as.integer(.num(j$level, 8)),
       interval_s = .num(j$interval_s, 5), tracks = tracks, drop_zones = zones, health = normalise_health(j$health), detections = dets)
}

parse_live_message <- function(raw) {
  j <- tryCatch(jsonlite::fromJSON(raw, simplifyVector = FALSE), error = function(e) NULL)
  if (is.null(j) || is.null(j$type)) return(list(type = "unknown", raw = raw))
  switch(j$type,
    snapshot = parse_snapshot(j),
    alert = list(type = "alert", alert = list(id = .chr(j$id), track = .chr(j$track), text = .chr(j$text, ""),
      crossed_at = parse_time(j$crossed_at), sent_at = parse_time(j$sent_at), ack_by = .chr(j$ack_by), ack_at = parse_time(j$ack_at))),
    ack = list(type = "ack", alert = .chr(j$alert), by = .chr(j$by, ""), at = parse_time(j$at)),
    level = { lv <- as.integer(.num(j$level, 8)); list(type = "level", level = lv, interval_s = .num(j$interval_s, interval_for_level(lv)), reason = .chr(j$reason, "")) },
    evidence = list(type = "evidence", item = evidence_from_json(j)),
    pong = list(type = "pong", id = .chr(j$id), t = .num(j$t), hub_time = parse_time(j$hub_time)),
    list(type = "unknown", raw = raw))
}

subscribe_json <- function(site_id, fixed_level = NULL, layers = c("tracks", "alerts", "health", "detections")) {
  jsonlite::toJSON(list(type = "subscribe", site = site_id,
                        interval = if (is.null(fixed_level)) "auto" else interval_for_level(fixed_level),
                        layers = as.list(layers)), auto_unbox = TRUE)
}

ack_json <- function(alert_id, by) {
  jsonlite::toJSON(list(type = "ack", alert = alert_id, by = by, at = iso_ms(utc_now())), auto_unbox = TRUE)
}
