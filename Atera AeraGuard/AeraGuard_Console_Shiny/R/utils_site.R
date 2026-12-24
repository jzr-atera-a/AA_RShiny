# R/utils_site.R
# Site twin: walls, wings, yards, sensors and points of interest, read from
# the same JSON files the Flutter app ships (sites/*.json, schema
# aeraguard.site.v1). Sites are listed in SITES; add a file and a line.

SITES <- list(
  list(id = "hurn_test_range", label = "Hurn Proving Ground (QinetiQ trial, March 2027)", file = "sites/hurn_test_range.json",
       blurb = "Open-range test layout around the location QinetiQ gave; placeholders until the test area is shared."),
  list(id = "demo_range_a", label = "Demo site (fictional prison layout)", file = "sites/site_demo.json",
       blurb = "Fictional prison used for demonstrations.")
)

site_entry <- function(id) {
  for (s in SITES) if (identical(s$id, id)) return(s)
  SITES[[length(SITES)]]
}

.as_ring <- function(points) {
  m <- do.call(rbind, lapply(points, function(p) as.numeric(unlist(p))))
  colnames(m) <- c("x", "y")
  m
}

# Reads a site file. origin_override = list(lat, lon) re-centres a site
# marked origin_from_test_config (the Hurn layout follows the test location).
load_site <- function(path, origin_override = NULL) {
  j <- jsonlite::fromJSON(path, simplifyVector = FALSE)
  if (isTRUE(j$origin_from_test_config) && !is.null(origin_override)) j$origin <- origin_override
  parse_site(j)
}

parse_site <- function(j) {
  area <- function(a) {
    m <- .as_ring(a$points)
    list(id = a$id, name = a$name %||% a$id, pts = m, centre = centroid(m))
  }
  walls <- lapply(j$walls, function(w) list(id = w$id, height_m = as.numeric(w$height_m %||% 5.2),
                                            pts = .as_ring(w$points), sides = unlist(w$sides %||% list())))
  sensors <- if (length(j$sensors %||% list()) == 0) {
    data.frame(id = character(), name = character(), type = character(), x = numeric(), y = numeric(),
               height_m = numeric(), heading_deg = numeric(), fov_deg = numeric(), range_m = numeric(),
               note = character(), stringsAsFactors = FALSE)
  } else {
    do.call(rbind, lapply(j$sensors, function(s) data.frame(
      id = s$id, name = s$name %||% s$id, type = s$type %||% "other",
      x = as.numeric(s$x %||% 0), y = as.numeric(s$y %||% 0), height_m = as.numeric(s$height_m %||% 6),
      heading_deg = as.numeric(s$heading_deg %||% 0), fov_deg = as.numeric(s$fov_deg %||% 360),
      range_m = as.numeric(s$range_m %||% 200), note = s$note %||% "", stringsAsFactors = FALSE)))
  }
  pois <- lapply(j$points_of_interest %||% list(), function(p) list(
    id = p$id, name = p$name %||% p$id, kind = p$kind %||% "other",
    x = if (is.null(p$x)) NA_real_ else as.numeric(p$x), y = if (is.null(p$y)) NA_real_ else as.numeric(p$y),
    lat = if (is.null(p$lat)) NA_real_ else as.numeric(p$lat), lon = if (is.null(p$lon)) NA_real_ else as.numeric(p$lon),
    note = p$note %||% ""))
  # 1.9.1: the physical layout drawn on the maps and in the 3D scenes (buildings, fence, roads...). Map only: the
  # twin's coverage and alerts still use walls, wings and yards.
  feats <- lapply(j$features %||% list(), function(f) {
    m <- .as_ring(f$points); line <- isTRUE(f$line)
    list(id = f$id %||% f$name, name = f$name %||% f$id, kind = f$kind %||% "building", pts = m, line = line,
         hole = if (length(f$hole)) .as_ring(f$hole) else NULL,
         height_m = if (is.null(f$height_m)) NA_real_ else as.numeric(f$height_m),
         centre = as.numeric(if (line) colMeans(m) else unlist(centroid(m))))
  })
  s <- list(
    id = j$id, name = j$name %||% j$id, kind = j$kind %||% "prison", demo = isTRUE(j$demo), note = j$note %||% "",
    origin = list(lat = as.numeric(j$origin$lat), lon = as.numeric(j$origin$lon)),
    zone_m = as.numeric(j$restricted_zone_m %||% 400),
    walls = walls,
    wings = lapply(j$wings %||% list(), area),
    yards = lapply(j$yards %||% list(), area),
    sensors = sensors,
    pois = pois,
    features = feats
  )
  ring <- s$walls[[1]]$pts
  s$centre <- centroid(ring[-nrow(ring), , drop = FALSE])
  s
}

site_perimeter <- function(site) site$walls[[1]]$pts
inside_perimeter <- function(site, p) point_in_polygon(p, site_perimeter(site))
site_areas <- function(site) c(site$yards, site$wings)
wall_side_name <- function(wall, i) if (i <= length(wall$sides)) wall$sides[[i]] else paste("segment", i)

site_geo <- function(site, x, y) to_geo(site$origin, x, y)

poi_location <- function(site, p) {
  if (!is.na(p$lat)) return(list(lat = p$lat, lon = p$lon))
  site_geo(site, ifelse(is.na(p$x), 0, p$x), ifelse(is.na(p$y), 0, p$y))
}

# Sensor row as a list.
sensor_list <- function(site) lapply(seq_len(nrow(site$sensors)), function(i) as.list(site$sensors[i, ]))

sensor_covers <- function(s, p) {
  sp <- p2(s$x, s$y)
  if (dist2(sp, p) > s$range_m) return(FALSE)
  if (s$fov_deg >= 359) return(TRUE)
  abs(wrap_deg(bearing_to(sp, p) - s$heading_deg)) <= s$fov_deg / 2
}
