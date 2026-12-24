# R/utils_map.R
# Leaflet maps for every tab that shows the site: Google tiles (Map Tiles API
# key in Connections > Google) or Esri imagery / OpenStreetMap; the twin's
# walls, wings, yards and 400 m zone; sensor fields of view; points of
# interest (test location, operator station, airport); tracks, drop zones and
# heatmap cells. Same layers and colours as the phone's site_map.dart.

TONES <- list(teal = "#00A39A", navy = "#002C3C", m1 = "#3D7EA6", m2 = "#00A39A", m3 = "#6C5CE7", m4 = "#2E9E5B",
              connections = "#E2862B", plan = "#B0457B", overview = "#01495A", ok = "#1E9E62", warn = "#D68910",
              error = "#C0392B", muted = "#5B6B7A", bird = "#8E9AA6")

POI_COLOURS <- c(test_point = "#B0457B", airport = "#C0392B", operator = "#002C3C", launch = "#5B6B7A", other = "#5B6B7A")

# Rings in local metres -> lng/lat vectors with NA between shapes.
.rings_lnglat <- function(site, rings) {
  lng <- numeric(); lat <- numeric()
  for (r in rings) {
    g <- to_geo(site$origin, r[, 1], r[, 2])
    lng <- c(lng, g$lon, NA); lat <- c(lat, g$lat, NA)
  }
  list(lng = lng, lat = lat)
}

sensor_wedge <- function(s) {
  if (s$fov_deg >= 359) {
    a <- seq(0, 360, by = 15)
    return(cbind(s$x + s$range_m * sin(deg2rad(a)), s$y + s$range_m * cos(deg2rad(a))))
  }
  steps <- max(4, round(s$fov_deg / 10))
  a <- s$heading_deg - s$fov_deg / 2 + s$fov_deg * (0:steps) / steps
  rbind(c(s$x, s$y), cbind(s$x + s$range_m * sin(deg2rad(a)), s$y + s$range_m * cos(deg2rad(a))), c(s$x, s$y))
}

# 1.9.1: base layers to choose from in every map (layers button, top right). With a Google Map Tiles key: Google map
# (the usual road map), Google satellite, Google hybrid and Google terrain. Always: Satellite and Satellite with labels
# (Esri), Street map (Esri, close to the usual Google map), OpenStreetMap and Topographic (OpenTopoMap).
# The first in the list is shown first: the type chosen in Connections > Google, else Satellite.
# 1.9.1: given as tile URLs, not leaflet provider names: the provider list differs between leaflet versions
# ("Unknown tile provider 'Esri.WorldBoundariesAndPlaces'" with the user's leaflet on Windows).
.ESRI <- "https://server.arcgisonline.com/ArcGIS/rest/services/%s/MapServer/tile/{z}/{y}/{x}"
.ESRI_ATTR <- "Tiles &copy; Esri &mdash; Esri, Maxar, Earthstar Geographics, and the GIS User Community"
MAP_BASES_FREE <- list(
  "Satellite"             = list(tiles = list(list(url = sprintf(.ESRI, "World_Imagery"), attr = .ESRI_ATTR))),
  "Satellite with labels" = list(tiles = list(list(url = sprintf(.ESRI, "World_Imagery"), attr = .ESRI_ATTR),
                                              list(url = sprintf(.ESRI, "Reference/World_Boundaries_and_Places"), attr = .ESRI_ATTR),
                                              list(url = sprintf(.ESRI, "Reference/World_Transportation"), attr = .ESRI_ATTR))),
  "Street map"            = list(tiles = list(list(url = sprintf(.ESRI, "World_Street_Map"), attr = .ESRI_ATTR))),
  "OpenStreetMap"         = list(tiles = list(list(url = "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
                                                   attr = "&copy; <a href=\"https://www.openstreetmap.org/copyright\">OpenStreetMap</a> contributors"))),
  "Topographic"           = list(tiles = list(list(url = "https://{s}.tile.opentopomap.org/{z}/{x}/{y}.png",
                                                   attr = "Map data &copy; OpenStreetMap contributors, SRTM; style &copy; OpenTopoMap (CC-BY-SA)")), max_native = 17))
MAP_GOOGLE_TYPES <- c("Google map" = "roadmap", "Google satellite" = "satellite", "Google hybrid" = "hybrid", "Google terrain" = "terrain")

map_overlay_groups <- c("Prison layout", "Site", "Sensors", "Points")

base_map <- function(site, cfg = NULL, zoom = 16) {
  m <- leaflet::leaflet(options = leaflet::leafletOptions(maxZoom = 20))
  bases <- character()
  key <- if (is.null(cfg)) "" else cfg$google$maps_api_key %||% ""
  if (nzchar(key)) {
    pref <- cfg$google$map_type %||% "satellite"
    types <- MAP_GOOGLE_TYPES[order(MAP_GOOGLE_TYPES != pref)]
    for (nm in names(types)) {
      u <- google_tile_url(key, types[[nm]])
      if (is.null(u)) next
      m <- leaflet::addTiles(m, urlTemplate = u, attribution = "Map data &copy; Google", group = nm,
                             options = leaflet::tileOptions(maxNativeZoom = 20, maxZoom = 20))
      bases <- c(bases, nm)
    }
  }
  free <- names(MAP_BASES_FREE)
  for (nm in free) {
    b <- MAP_BASES_FREE[[nm]]
    for (t in b$tiles)
      m <- leaflet::addTiles(m, urlTemplate = t$url, attribution = t$attr, group = nm,
                             options = leaflet::tileOptions(maxNativeZoom = b$max_native %||% 19, maxZoom = 20))
    bases <- c(bases, nm)
  }
  # leaflet shows the first base group: the one chosen in Connections > Settings (or the Google type chosen in
  # Connections > Google when a key is set), then the others
  pref <- if (is.null(cfg)) "Satellite" else cfg$map_default %||% "Satellite"
  g_loaded <- intersect(bases, names(MAP_GOOGLE_TYPES))
  if (length(g_loaded) && identical(pref, "Satellite")) pref <- g_loaded[1]      # a Google key: its layer first
  bases <- c(intersect(pref, bases), setdiff(bases, pref))
  if (!is.null(site)) {
    c0 <- site_geo(site, site$centre[[1]], site$centre[[2]])
    m <- leaflet::setView(m, lng = c0$lon, lat = c0$lat, zoom = zoom)
    m <- add_site_layers(m, site)
  }
  m <- leaflet::addLayersControl(m, baseGroups = bases, overlayGroups = map_overlay_groups,
                                 options = leaflet::layersControlOptions(collapsed = TRUE))
  leaflet::addScaleBar(m, position = "bottomleft")
}

.ns_fun <- function(name) if (exists(name, envir = asNamespace("leaflet"), inherits = FALSE)) get(name, envir = asNamespace("leaflet")) else NULL

# Names written on the map (buildings, wings, yards), not only on hover.
.add_map_labels <- function(m, lng, lat, text, group, size = "11px", colour = "#002C3C") {
  lom <- .ns_fun("addLabelOnlyMarkers"); lo <- .ns_fun("labelOptions")
  if (is.null(lom) || is.null(lo) || !length(text)) return(m)
  lom(m, lng = lng, lat = lat, label = text, group = group,
      labelOptions = lo(noHide = TRUE, direction = "center", textOnly = TRUE, className = "ag-map-label",
                        style = list(`font-size` = size, `font-weight` = "700", color = colour,
                                     `text-shadow` = "0 0 3px #fff, 0 0 3px #fff, 0 0 3px #fff")))
}

# The prison's physical layout (site JSON "features"): buildings, the inner fence and sterile zone, roads, car parks,
# sports pitches. Simulated for the test site until QinetiQ gives the real layout (see the note on Test site).
FEATURE_STYLE <- list(
  building = list(color = "#5B6B7A", fill = "#9AA7B3", fo = 0.65, w = 1),
  housing  = list(color = "#3D7EA6", fill = "#3D7EA6", fo = 0.45, w = 1),
  fence    = list(color = "#E2862B", fill = NA, fo = 0, w = 2, dash = "6 4"),
  sterile  = list(color = "#E2862B", fill = "#E2862B", fo = 0.08, w = 0),
  road     = list(color = "#7F8C8D", fill = NA, fo = 0, w = 6),
  parking  = list(color = "#7F8C8D", fill = "#BDC3C7", fo = 0.5, w = 1),
  sports   = list(color = "#2E9E5B", fill = "#58D68D", fo = 0.35, w = 1),
  gate     = list(color = "#C0392B", fill = "#E74C3C", fo = 0.7, w = 1))

add_feature_layers <- function(m, site, group = "Prison layout", labels = TRUE) {
  fs <- site$features %||% list()
  if (!length(fs)) return(m)
  for (f in fs) {
    st <- FEATURE_STYLE[[f$kind]] %||% FEATURE_STYLE$building
    g <- to_geo(site$origin, f$pts[, 1], f$pts[, 2])
    if (!is.null(f$hole)) { h <- to_geo(site$origin, f$hole[, 1], f$hole[, 2]); g <- list(lon = c(g$lon, NA, h$lon), lat = c(g$lat, NA, h$lat)) }
    lab <- sprintf("%s%s", f$name, if (!is.na(f$height_m)) sprintf(" (%.0f m high)", f$height_m) else "")
    if (isTRUE(f$line) || is.na(st$fill)) {
      m <- leaflet::addPolylines(m, lng = g$lon, lat = g$lat, color = st$color, weight = st$w, opacity = 0.95,
                                 dashArray = st$dash, group = group, label = lab)
    } else {
      m <- leaflet::addPolygons(m, lng = g$lon, lat = g$lat, color = st$color, weight = st$w, opacity = 0.9,
                                fillColor = st$fill, fillOpacity = st$fo, group = group, label = lab)
    }
  }
  if (labels) {
    lf <- Filter(function(f) f$kind %in% c("building", "housing", "sports", "parking", "gate"), fs)
    if (length(lf)) {
      cc <- t(vapply(lf, function(f) f$centre, numeric(2)))
      g <- to_geo(site$origin, cc[, 1], cc[, 2])
      m <- .add_map_labels(m, g$lon, g$lat, vapply(lf, `[[`, "", "name"), group, size = "10px", colour = "#2C3E50")
    }
  }
  m
}

add_site_layers <- function(m, site, show_zone = TRUE, show_sensors = TRUE, sensors = site$sensors) {
  c0 <- site_geo(site, site$centre[[1]], site$centre[[2]])
  m <- add_feature_layers(m, site)
  if (show_zone) m <- leaflet::addCircles(m, lng = c0$lon, lat = c0$lat, radius = site$zone_m, color = TONES$warn, weight = 1.5,
                                          fillOpacity = 0.04, group = "Site", label = sprintf("%.0f m restricted zone", site$zone_m))
  if (length(site$wings)) {
    w <- .rings_lnglat(site, lapply(site$wings, `[[`, "pts"))
    m <- leaflet::addPolygons(m, lng = w$lng, lat = w$lat, color = "#3D7EA6", weight = 1, fillOpacity = 0.35, group = "Site",
                              label = paste(vapply(site$wings, `[[`, "", "name"), collapse = " / "))
  }
  if (length(site$yards)) {
    y <- .rings_lnglat(site, lapply(site$yards, `[[`, "pts"))
    m <- leaflet::addPolygons(m, lng = y$lng, lat = y$lat, color = TONES$ok, weight = 1, fillOpacity = 0.18, group = "Site",
                              label = paste(vapply(site$yards, `[[`, "", "name"), collapse = " / "))
  }
  for (wall in site$walls) {
    g <- to_geo(site$origin, wall$pts[, 1], wall$pts[, 2])
    m <- leaflet::addPolylines(m, lng = g$lon, lat = g$lat, color = "#FFFFFF", weight = 5, opacity = 1, group = "Site")
    m <- leaflet::addPolylines(m, lng = g$lon, lat = g$lat, color = TONES$navy, weight = 2.5, opacity = 1, group = "Site",
                               label = sprintf("Perimeter wall %s, %.1f m", wall$id, wall$height_m))
  }
  ar <- c(site$wings, site$yards)
  if (length(ar)) {
    cc <- t(vapply(ar, function(a) as.numeric(unlist(a$centre)), numeric(2))); g <- to_geo(site$origin, cc[, 1], cc[, 2])
    m <- .add_map_labels(m, g$lon, g$lat, vapply(ar, `[[`, "", "name"), "Site", size = "11px")
  }
  if (show_sensors && nrow(sensors) > 0) m <- add_sensor_layers(m, site, sensors)
  add_poi_layers(m, site)
}

add_sensor_layers <- function(m, site, sensors, tone = NULL, group = "Sensors") {
  for (i in seq_len(nrow(sensors))) {
    s <- as.list(sensors[i, ])
    col <- tone %||% (if (identical(s$type, "camera")) TONES$m1 else TONES$m3)
    w <- sensor_wedge(s)
    g <- to_geo(site$origin, w[, 1], w[, 2])
    m <- leaflet::addPolygons(m, lng = g$lon, lat = g$lat, color = col, weight = 1, opacity = 0.5, fillOpacity = 0.08, group = group)
    p <- site_geo(site, s$x, s$y)
    m <- leaflet::addCircleMarkers(m, lng = p$lon, lat = p$lat, radius = 7, color = "#FFFFFF", weight = 2, fillColor = col,
                                   fillOpacity = 1, group = group,
                                   label = sprintf("%s: %.0f m mast, facing %.0f deg, range %.0f m", s$name, s$height_m, s$heading_deg, s$range_m))
  }
  m
}

add_poi_layers <- function(m, site) {
  for (p in site$pois) {
    g <- poi_location(site, p)
    col <- POI_COLOURS[[p$kind]] %||% POI_COLOURS[["other"]]
    m <- leaflet::addCircleMarkers(m, lng = g$lon, lat = g$lat, radius = 8, color = col, weight = 3, fillColor = "#FFFFFF",
                                   fillOpacity = 1, group = "Points",
                                   label = if (nzchar(p$note)) paste0(p$name, ": ", p$note) else p$name)
  }
  m
}

track_colour <- function(cls, conf) {
  if (identical(cls, "bird")) return(TONES$bird)
  if (conf >= 0.8) "#C0392B" else if (conf >= 0.5) "#E67E22" else "#F1C40F"
}

add_track_layers <- function(m, site, history, tracks, group = "Tracks") {
  if (!is.null(history) && nrow(history) > 0) {
    for (tid in unique(history$track_id)) {
      h <- history[history$track_id == tid, ]
      if (nrow(h) < 2) next
      g <- to_geo(site$origin, h$x, h$y)
      last <- h[nrow(h), ]
      m <- leaflet::addPolylines(m, lng = g$lon, lat = g$lat, color = track_colour(last$cls, last$confidence), weight = 3, opacity = 0.8, group = group)
    }
  }
  if (!is.null(tracks) && nrow(tracks) > 0) {
    m <- leaflet::addCircleMarkers(m, lng = tracks$lon, lat = tracks$lat, radius = 9, stroke = TRUE, color = "#FFFFFF", weight = 2,
      fillColor = vapply(seq_len(nrow(tracks)), function(i) track_colour(tracks$cls[i], tracks$confidence[i]), ""), fillOpacity = 1, group = group,
      label = sprintf("%s %s, %.0f%%, %.0f m up, %.0f m/s%s", tracks$id, tracks$cls, 100 * tracks$confidence, tracks$alt_m, tracks$speed_ms,
                      ifelse(is.na(tracks$heading_to), "", paste0(", heading ", tracks$heading_to))))
  }
  m
}

add_drop_zones <- function(m, zones, group = "Tracks") {
  if (is.null(zones) || nrow(zones) == 0) return(m)
  leaflet::addCircles(m, lng = zones$lon, lat = zones$lat, radius = zones$radius_m, color = TONES$error, weight = 1.5,
                      fillOpacity = 0.25, group = group, label = paste("Likely drop", ifelse(is.na(zones$area), "", zones$area)))
}

heat_palette <- function(v) grDevices::rgb(grDevices::colorRamp(c("#FFF3B0", "#C0392B"))(pmin(1, pmax(0, v))), maxColorValue = 255)
coverage_palette <- function(v) grDevices::rgb(grDevices::colorRamp(c("#C0392B", "#F1C40F", "#1E9E62"))(pmin(1, pmax(0, v))), maxColorValue = 255)

add_heat_cells <- function(m, site, cells, palette = heat_palette, opacity = 0.55, group = "Heat") {
  if (is.null(cells) || nrow(cells) == 0) return(m)
  h <- cells$cell_m / 2
  g1 <- to_geo(site$origin, cells$x - h, cells$y - h)
  g2 <- to_geo(site$origin, cells$x + h, cells$y + h)
  leaflet::addRectangles(m, lng1 = g1$lon, lat1 = g1$lat, lng2 = g2$lon, lat2 = g2$lat, stroke = FALSE,
                         fillColor = palette(cells$value), fillOpacity = opacity, group = group,
                         label = sprintf("%.2f", cells$value))
}
