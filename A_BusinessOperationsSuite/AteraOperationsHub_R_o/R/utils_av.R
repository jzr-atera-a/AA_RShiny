# R/utils_av.R
# AV Development group (same as the Android app's AV Development tabs, lib/core/av.dart + av_export.dart): routes,
# charging points, scenarios, quality scoring, the modelled trajectory and the export files. Real services are used where
# the original desktop suite showed random demo numbers: OpenStreetMap (place search, road counts), OSRM (road routes)
# and the BigQuery charge-point table. Values that are modelled (speed, sensors, risk, incidents) are labelled as such.
# Scenario files use the same JSON as the Android app, so they can be moved between the two.
#
# Shapes used everywhere:
#   point     c(lat, lon)
#   line      matrix with columns lat, lon
#   stops     data.frame(name, lat, lon, along_km, off_route_km, real)
#   route     list(route_id, origin, destination, from, to, distance_km, straight_km, duration_min, geometry, stops,
#                  battery_range_km, source, created_at, required_stops, max_gap_km, status)
#   scenario  list(scenario_id, route_id, origin_city, destination_city, from, to, traffic, weather, distance_km,
#                  charging_points, created_at, road_type, geometry, stops)

AV_TRAFFIC <- c(free_flow = "Free Flow", light = "Light", moderate = "Moderate", heavy = "Heavy", rush_hour = "Rush Hour")
AV_WEATHER <- c(clear = "Clear", rain = "Rain", fog = "Fog", snow = "Snow", night = "Night", dusk = "Dusk")
AV_TRAFFIC_PEN <- c(free_flow = 0, light = 5, moderate = 10, heavy = 20, rush_hour = 30)
AV_WEATHER_PEN <- c(clear = 0, rain = 5, fog = 15, snow = 20, night = 8, dusk = 5)
AV_ROAD_TYPES <- c(all = "All Roads", motorway = "Motorways", primary = "Primary", secondary = "Secondary", residential = "Residential")
AV_ROAD_FILTERS <- c(
  all = "^(motorway|trunk|primary|secondary|tertiary|unclassified|residential|living_street|motorway_link|trunk_link|primary_link|secondary_link|tertiary_link)$",
  motorway = "^(motorway|motorway_link)$", primary = "^(primary|primary_link|trunk|trunk_link)$",
  secondary = "^(secondary|secondary_link)$", residential = "^(residential|living_street)$")
AV_VIS_MODES <- c("3d" = "3D Trajectory", heatmap = "Heatmap", birds_eye = "Bird's Eye View", first_person = "First Person View")
AV_OVERLAYS <- c(speed = "Speed Profile", accel = "Acceleration", sensors = "Sensor Data", traffic = "Traffic Density", risk = "Risk Zones")
AV_EXPORT_FORMATS <- c(webxr = "WebXR", unity = "Unity", unreal = "Unreal Engine", openxr = "OpenXR")
AV_RULE <- strrep("═", 40)
AV_UA <- "AteraOperationsHub/1.0 (desktop app; AV Development tools)"

av_now <- function() format(Sys.time(), "%Y-%m-%d %H:%M:%S")
av_km <- function(v) sprintf("%.2f km", v)
av_n <- function(v) format(v, big.mark = ",", scientific = FALSE, trim = TRUE)
av_pen <- function(tab, k, def) { v <- unname(tab[k]); if (length(v) != 1 || is.na(v)) def else v }

# ---------------------------------------------------------------- geometry
av_haversine <- function(a, b) {
  r <- 6371.0088; d2r <- pi / 180
  dlat <- (b[1] - a[1]) * d2r; dlon <- (b[2] - a[2]) * d2r
  h <- sin(dlat / 2)^2 + cos(a[1] * d2r) * cos(b[1] * d2r) * sin(dlon / 2)^2
  2 * r * asin(min(1, sqrt(h)))
}
av_line <- function(lat, lon) cbind(lat = as.numeric(lat), lon = as.numeric(lon))
av_cum_km <- function(line) {
  n <- nrow(line); if (n < 2) return(0)
  d2r <- pi / 180
  dlat <- diff(line[, 1]) * d2r; dlon <- diff(line[, 2]) * d2r
  h <- sin(dlat / 2)^2 + cos(line[-n, 1] * d2r) * cos(line[-1, 1] * d2r) * sin(dlon / 2)^2
  c(0, cumsum(2 * 6371.0088 * asin(pmin(1, sqrt(h)))))
}
av_point_at <- function(line, cum, km) {
  n <- nrow(line)
  if (n == 1 || km <= 0) return(line[1, ])
  if (km >= cum[n]) return(line[n, ])
  i <- max(2, which(cum >= km)[1])
  seg <- cum[i] - cum[i - 1]; t <- if (seg <= 0) 0 else (km - cum[i - 1]) / seg
  line[i - 1, ] + (line[i, ] - line[i - 1, ]) * t
}
av_resample <- function(line, n) {
  if (nrow(line) <= 2 && n <= 2) return(line)
  cum <- av_cum_km(line)
  pts <- t(vapply(seq_len(n) - 1, function(i) av_point_at(line, cum, cum[length(cum)] * i / (n - 1)), numeric(2)))
  colnames(pts) <- c("lat", "lon"); pts
}
# metres on a flat local grid centred on the first point (x = east, y = north)
av_local_m <- function(line) {
  if (!nrow(line)) return(cbind(x = numeric(0), y = numeric(0)))
  o <- line[1, ]; c0 <- cos(o[1] * pi / 180)
  cbind(x = (line[, 2] - o[2]) * 111194.9 * c0, y = (line[, 1] - o[1]) * 111194.9)
}

# ---------------------------------------------------------------- quality score (same rules as the desktop suite)
av_quality_points <- function(traffic = "moderate", weather = "clear", distance_km = 100, charging_points = 3) {
  s <- 100 - av_pen(AV_TRAFFIC_PEN, traffic, 10) - av_pen(AV_WEATHER_PEN, weather, 5)
  if (distance_km > 200) s <- s - 10
  s <- s + min(charging_points * 5, 20)
  as.integer(max(0, min(100, s)))
}
av_readiness <- function(points) if (points >= 70) "GREEN" else if (points >= 50) "AMBER" else "RED"
av_readiness_colour <- function(r) switch(r, GREEN = "#00B842", AMBER = "#FF9500", "#E5391C")
av_chip <- function(r, points = NULL) tags$span(
  style = sprintf("display:inline-block; padding:3px 10px; border-radius:12px; color:#fff; font-weight:700; font-size:12.5px; background:%s;", av_readiness_colour(r)),
  if (is.null(points)) r else sprintf("%s  %d/100", r, points))
av_route_quality <- function(r) av_readiness(av_quality_points(distance_km = r$distance_km, charging_points = nrow(r$stops)))
av_sc_points <- function(s) av_quality_points(s$traffic, s$weather, s$distance_km, s$charging_points)
av_sc_line <- function(s) if (!is.null(s$geometry) && nrow(s$geometry) >= 2) s$geometry else rbind(s$from, s$to)

# ---------------------------------------------------------------- charge points
av_detect_columns <- function(cols) {
  low <- tolower(cols)
  find <- function(exact, contains) {
    for (e in exact) { i <- which(low == e); if (length(i)) return(cols[i[1]]) }
    for (e in contains) { i <- which(grepl(e, low, fixed = TRUE)); if (length(i)) return(cols[i[1]]) }
    NULL
  }
  lat <- find(c("latitude", "lat"), c("latitude", "_lat", "lat_"))
  lon <- find(c("longitude", "lon", "lng", "long"), c("longitude", "_lon", "lon_", "_lng", "lng_"))
  labels <- unique(unlist(lapply(c("name", "title", "operator", "address", "street", "town", "city", "postcode"), function(k)
    cols[grepl(k, low, fixed = TRUE) & !(cols %in% c(lat, lon))])))
  list(lat = lat, lon = lon, labels = labels %||% character(0))
}
av_charge_points <- function(rows, lat_col, lon_col, labels) {
  empty <- data.frame(name = character(0), lat = numeric(0), lon = numeric(0), row = integer(0), stringsAsFactors = FALSE)
  if (is.null(rows) || !nrow(rows) || is.null(lat_col) || is.null(lon_col) || !(lat_col %in% names(rows)) || !(lon_col %in% names(rows))) return(empty)
  lat <- suppressWarnings(as.numeric(as.character(rows[[lat_col]]))); lon <- suppressWarnings(as.numeric(as.character(rows[[lon_col]])))
  ok <- !is.na(lat) & !is.na(lon) & abs(lat) <= 90 & abs(lon) <= 180 & !(lat == 0 & lon == 0)
  if (!any(ok)) return(empty)
  labels <- intersect(labels, names(rows))
  nm <- if (length(labels)) apply(rows[ok, labels, drop = FALSE], 1, function(v) {
    v <- trimws(as.character(v)); v <- v[!is.na(v) & nzchar(v) & v != "NA"]; paste(head(v, 2), collapse = ", ") }) else rep("", sum(ok))
  idx <- which(ok)
  nm[!nzchar(nm)] <- paste("Charge point", seq_along(idx))[!nzchar(nm)]
  data.frame(name = unname(nm), lat = lat[ok], lon = lon[ok], row = idx, stringsAsFactors = FALSE)
}

# Chooses charging stops along a route: real charge points within corridor_km of the road near the ideal positions,
# otherwise an estimated position on the route. Returns list(stops, required, max_gap, near).
av_plan_charging <- function(geometry, distance_km, range_km, candidates, corridor_km = 5) {
  line <- if (nrow(geometry) > 400) av_resample(geometry, 400) else geometry
  cum <- av_cum_km(line); total <- cum[length(cum)]
  scale <- if (total <= 0) 1 else distance_km / total
  required <- max(0, ceiling(distance_km / (0.8 * range_km)) - 1)
  n <- min(max(required, 1), 25)
  near <- data.frame(name = character(0), lat = numeric(0), lon = numeric(0), along_km = numeric(0), off_route_km = numeric(0), real = logical(0), stringsAsFactors = FALSE)
  if (!is.null(candidates) && nrow(candidates) && nrow(line) >= 2) {
    pad <- corridor_km / 111 * 1.6
    box <- candidates$lat >= min(line[, 1]) - pad & candidates$lat <= max(line[, 1]) + pad &
           candidates$lon >= min(line[, 2]) - pad * 1.7 & candidates$lon <= max(line[, 2]) + pad * 1.7
    cand <- candidates[box, , drop = FALSE]
    for (k in seq_len(nrow(cand))) {
      c0 <- cos(cand$lat[k] * pi / 180)
      d2 <- ((line[, 1] - cand$lat[k]) * 111.19)^2 + ((line[, 2] - cand$lon[k]) * 111.19 * c0)^2
      i <- which.min(d2); off <- sqrt(d2[i])
      if (off <= corridor_km) near[nrow(near) + 1, ] <- list(cand$name[k], cand$lat[k], cand$lon[k], cum[i] * scale, off, TRUE)
    }
  }
  stops <- near[0, ]; used <- logical(nrow(near))
  spacing <- distance_km / (n + 1)
  for (k in seq_len(n)) {
    target <- spacing * k
    miss <- abs(near$along_km - target)
    cost <- ifelse(used | miss > spacing / 2, Inf, miss + 2 * near$off_route_km)
    if (length(cost) && is.finite(min(cost))) {
      j <- which.min(cost); used[j] <- TRUE; stops[nrow(stops) + 1, ] <- near[j, ]
    } else {
      p <- av_point_at(line, cum, target / scale)
      stops[nrow(stops) + 1, ] <- list(paste("Estimated stop", k), p[1], p[2], target, 0, FALSE)
    }
  }
  stops <- stops[order(stops$along_km), , drop = FALSE]; rownames(stops) <- NULL
  gap <- max(diff(c(0, stops$along_km, distance_km)))
  list(stops = stops, required = required, max_gap = gap, near = nrow(near))
}

# ---------------------------------------------------------------- online services
av_get_json <- function(url, query = NULL, timeout = 30) {
  r <- httr::GET(url, query = query, httr::user_agent(AV_UA), httr::accept_json(), httr::timeout(timeout))
  list(status = httr::status_code(r), text = httr::content(r, as = "text", encoding = "UTF-8"))
}
av_clip <- function(x, n = 160) { x <- gsub("\\s+", " ", x %||% ""); if (nchar(x) > n) paste0(substr(x, 1, n), "...") else x }

# place name -> list(at = c(lat, lon), name) (OpenStreetMap Nominatim)
av_geocode <- function(query) {
  q <- trimws(query %||% "")
  if (!nzchar(q)) stop("Enter a place name first")
  r <- av_get_json("https://nominatim.openstreetmap.org/search", list(q = q, format = "json", limit = 1))
  if (r$status >= 300) stop(sprintf("Place search failed (%d): %s", r$status, av_clip(r$text)))
  j <- jsonlite::fromJSON(r$text, simplifyVector = FALSE)
  if (!length(j)) stop(sprintf('No place found for "%s" - try adding the country, e.g. "Cambridge, UK"', q))
  lat <- suppressWarnings(as.numeric(j[[1]]$lat)); lon <- suppressWarnings(as.numeric(j[[1]]$lon))
  if (is.na(lat) || is.na(lon)) stop(sprintf('The place search returned no coordinates for "%s"', q))
  list(at = c(lat, lon), name = j[[1]]$display_name %||% q)
}

# real road network around a place (OpenStreetMap Overpass): counts of roads (ways) and their nodes
av_road_network <- function(location, radius_km, road_type) {
  place <- av_geocode(location)
  filter <- AV_ROAD_FILTERS[[road_type]] %||% AV_ROAD_FILTERS[["all"]]
  around <- sprintf("(around:%d,%.6f,%.6f)", round(radius_km * 1000), place$at[1], place$at[2])
  q <- sprintf('[out:json][timeout:120];way["highway"~"%s"]%s->.w;node(w.w)->.n;(.w;.n;);out count;', filter, around)
  r <- httr::POST("https://overpass-api.de/api/interpreter", body = list(data = q), encode = "form",
                  httr::user_agent(AV_UA), httr::accept_json(), httr::timeout(150))
  st <- httr::status_code(r); txt <- httr::content(r, as = "text", encoding = "UTF-8")
  if (st %in% c(429, 504)) stop(sprintf("The OpenStreetMap server is busy or the area is too large (HTTP %d). Try a smaller radius or one road type, or try again in a minute.", st))
  if (st >= 300) stop(sprintf("Road network request failed (%d): %s", st, av_clip(txt)))
  j <- tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE), error = function(e) stop("The OpenStreetMap server returned an unreadable answer: ", av_clip(txt)))
  cnt <- Filter(function(e) identical(e$type, "count"), j$elements %||% list())
  if (!length(cnt)) stop(if (nzchar(j$remark %||% "")) paste("OpenStreetMap could not finish the count:", av_clip(j$remark, 200)) else "OpenStreetMap returned no road count for this area")
  tg <- cnt[[1]]$tags
  list(location = trimws(location), place = place$name, centre = place$at, road_type = road_type, radius_km = radius_km,
       nodes = as.integer(tg$nodes %||% 0), ways = as.integer(tg$ways %||% 0), loaded_at = av_now())
}

# driving route on real roads (OSRM): list(distance_km, duration_min, geometry)
av_osrm_route <- function(a, b) {
  url <- sprintf("https://router.project-osrm.org/route/v1/driving/%.6f,%.6f;%.6f,%.6f", a[2], a[1], b[2], b[1])
  r <- av_get_json(url, list(overview = "full", geometries = "geojson", steps = "false"), timeout = 45)
  j <- tryCatch(jsonlite::fromJSON(r$text, simplifyVector = FALSE), error = function(e) NULL)
  if (is.null(j) || !identical(j$code, "Ok")) stop(sprintf("No road route found (%d%s)", r$status,
    if (!is.null(j)) paste0(": ", j$message %||% j$code %||% "") else paste0(": ", av_clip(r$text))))
  rt <- j$routes[[1]]
  co <- rt$geometry$coordinates
  line <- av_line(vapply(co, function(p) as.numeric(p[[2]]), 0), vapply(co, function(p) as.numeric(p[[1]]), 0))
  if (nrow(line) < 2) stop("The routing server returned an empty route")
  list(distance_km = rt$distance / 1000, duration_min = rt$duration / 60, geometry = line)
}

# ---------------------------------------------------------------- scenarios
av_new_scenario <- function(r, traffic = "moderate", weather = "clear") {
  now <- Sys.time()
  id <- sprintf("route_%s_%04d", format(now, "%Y%m%d_%H%M%S"), sample(1000:9999, 1))
  list(scenario_id = id, route_id = r$route_id, origin_city = r$origin, destination_city = r$destination, from = r$from, to = r$to,
       traffic = traffic, weather = weather, distance_km = r$distance_km, charging_points = nrow(r$stops), created_at = av_now(),
       road_type = "auto", geometry = if (nrow(r$geometry) > 200) av_resample(r$geometry, 200) else r$geometry, stops = r$stops)
}
av_sc_row <- function(s) { p <- av_sc_points(s); data.frame(
  scenario_id = s$scenario_id, route_id = s$route_id, route = paste(s$origin_city, "->", s$destination_city),
  traffic = s$traffic, weather = s$weather, av_readiness = av_readiness(p), score = p, distance_km = round(s$distance_km, 2),
  charging_points = s$charging_points, created_at = s$created_at, stringsAsFactors = FALSE) }
av_sc_table <- function(scs) if (!length(scs)) NULL else do.call(rbind, lapply(scs, av_sc_row))

av_sc_to_list <- function(s) {
  p <- av_sc_points(s)
  list(scenario_id = s$scenario_id, route_id = s$route_id,
       origin = list(city = s$origin_city, lat = s$from[1], lon = s$from[2]),
       destination = list(city = s$destination_city, lat = s$to[1], lon = s$to[2]),
       road_type = s$road_type %||% "auto", traffic = s$traffic, weather = s$weather, distance_km = round(s$distance_km, 2),
       charging_points = s$charging_points, av_readiness = av_readiness(p), quality_points = p, created_at = s$created_at,
       geometry = if (is.null(s$geometry)) list() else lapply(seq_len(nrow(s$geometry)), function(i) unname(s$geometry[i, ])),
       charge_stops = if (is.null(s$stops) || !nrow(s$stops)) list() else lapply(seq_len(nrow(s$stops)), function(i) {
         x <- s$stops[i, ]; list(name = x$name, lat = x$lat, lon = x$lon, along_km = round(x$along_km, 2), off_route_km = round(x$off_route_km, 2), real = isTRUE(x$real)) }))
}
av_scenarios_json <- function(scs) jsonlite::toJSON(list(scenarios = unname(lapply(scs, av_sc_to_list))), auto_unbox = TRUE, pretty = TRUE, digits = NA)

av_num <- function(v) { x <- suppressWarnings(as.numeric(v %||% 0)); if (length(x) != 1 || is.na(x)) 0 else x }
av_sc_from_list <- function(j) {
  id <- trimws(as.character(j$scenario_id %||% ""))
  if (!nzchar(id)) stop("A scenario has no scenario_id")
  o <- j$origin %||% list(); d <- j$destination %||% list()
  geo <- Filter(function(p) length(p) >= 2, j$geometry %||% list())
  st <- j$charge_stops %||% list()
  list(scenario_id = id, route_id = as.character(j$route_id %||% "UNKNOWN"),
       origin_city = as.character(o$city %||% ""), destination_city = as.character(d$city %||% ""),
       from = c(av_num(o$lat), av_num(o$lon)), to = c(av_num(d$lat), av_num(d$lon)),
       traffic = if (!is.null(j$traffic) && j$traffic %in% names(AV_TRAFFIC_PEN)) j$traffic else "moderate",
       weather = if (!is.null(j$weather) && j$weather %in% names(AV_WEATHER_PEN)) j$weather else "clear",
       distance_km = av_num(j$distance_km), charging_points = round(av_num(j$charging_points)),
       created_at = as.character(j$created_at %||% ""), road_type = as.character(j$road_type %||% "auto"),
       geometry = if (length(geo)) av_line(vapply(geo, function(p) av_num(p[[1]]), 0), vapply(geo, function(p) av_num(p[[2]]), 0)) else NULL,
       stops = data.frame(name = vapply(st, function(x) as.character(x$name %||% ""), ""), lat = vapply(st, function(x) av_num(x$lat), 0),
                          lon = vapply(st, function(x) av_num(x$lon), 0), along_km = vapply(st, function(x) av_num(x$along_km), 0),
                          off_route_km = vapply(st, function(x) av_num(x$off_route_km), 0), real = vapply(st, function(x) isTRUE(x$real), TRUE),
                          stringsAsFactors = FALSE))
}
# a list, {"scenarios": [...]} or a single scenario object
av_scenarios_from_json <- function(text) {
  j <- tryCatch(jsonlite::fromJSON(text, simplifyVector = FALSE), error = function(e) stop("Not valid JSON: ", conditionMessage(e)))
  lst <- if (!is.null(j$scenarios)) j$scenarios else if (!is.null(j$scenario_id)) list(j) else j
  out <- lapply(Filter(is.list, lst), av_sc_from_list)
  if (!length(out)) stop("No scenarios found in the file")
  setNames(out, vapply(out, `[[`, "", "scenario_id"))
}

# saved between runs, like the Android app (work folder)
av_home <- function() file.path(path.expand("~"), "AteraHub")
av_scenarios_file <- function() file.path(av_home(), "av_scenarios.json")
av_settings_file <- function() file.path(av_home(), "av_settings.json")
av_load_settings <- function() tryCatch(jsonlite::fromJSON(av_settings_file(), simplifyVector = TRUE), error = function(e) list())
av_save_setting <- function(key, value) {
  s <- av_load_settings(); s[[key]] <- value
  dir.create(av_home(), recursive = TRUE, showWarnings = FALSE)
  try(writeLines(jsonlite::toJSON(s, auto_unbox = TRUE, pretty = TRUE), av_settings_file()), silent = TRUE)
}

# ---------------------------------------------------------------- modelled trajectory, incidents, metrics
AV_TRAFFIC_SPEED <- c(free_flow = 100, light = 90, moderate = 70, heavy = 45, rush_hour = 30)
AV_WEATHER_FACTOR <- c(clear = 1, rain = 0.9, fog = 0.75, snow = 0.65, night = 0.92, dusk = 0.95)
AV_TRAFFIC_DENSITY <- c(free_flow = 8, light = 15, moderate = 28, heavy = 50, rush_hour = 75)

# A deterministic model of how the trip would run under the scenario's traffic and weather (not measured data).
av_trajectory <- function(s, samples = 120) {
  src <- av_sc_line(s)
  line <- av_resample(src, max(2, min(samples, max(nrow(src), 40))))
  cum <- av_cum_km(line); total <- cum[length(cum)]
  scale <- if (total <= 0) 1 else if (s$distance_km > 0) s$distance_km / total else 1
  tp <- av_pen(AV_TRAFFIC_PEN, s$traffic, 10); wp <- av_pen(AV_WEATHER_PEN, s$weather, 5)
  base <- av_pen(AV_TRAFFIC_SPEED, s$traffic, 70) * av_pen(AV_WEATHER_FACTOR, s$weather, 1)
  amp <- 0.05 + tp / 100
  n <- nrow(line); f <- if (n == 1) 0 else (seq_len(n) - 1) / (n - 1)
  ramp <- pmin(1, pmin(f / 0.08, (1 - f) / 0.08))
  speed <- pmax(8, base * (0.45 + 0.55 * ramp) * (1 + amp * sin(f * 40)))
  km <- cum * scale
  time <- numeric(n); accel <- numeric(n)
  for (i in seq_len(n)[-1]) {
    dt <- (km[i] - km[i - 1]) / ((speed[i] + speed[i - 1]) / 2) * 3600
    time[i] <- time[i - 1] + dt
    accel[i] <- if (dt <= 0) 0 else (speed[i] - speed[i - 1]) / 3.6 / dt
  }
  sensors <- pmin(100, pmax(0, 100 - wp * 2.2 - 3 * abs(sin(f * 23))))
  density <- av_pen(AV_TRAFFIC_DENSITY, s$traffic, 28) * (1.4 - 0.4 * ramp)
  risk <- pmin(100, pmax(0, tp * 1.5 + wp * 2 + abs(accel) * 10 + (1 - ramp) * 10))
  data.frame(lat = line[, 1], lon = line[, 2], km = km, time_s = time, speed = speed, accel = accel, sensors = sensors, density = density, risk = risk)
}

# Expected incident counts (an estimate for planning - not detections from a drive).
av_incidents <- function(scs) {
  b <- l <- se <- st <- sp <- 0
  for (s in scs) {
    per <- (if (s$distance_km <= 0) 100 else s$distance_km) / 100
    tp <- av_pen(AV_TRAFFIC_PEN, s$traffic, 10); wp <- av_pen(AV_WEATHER_PEN, s$weather, 5)
    b <- b + per * (0.2 + tp / 5); l <- l + per * (0.1 + wp / 10); se <- se + per * (if (wp >= 8) wp / 15 else 0)
    st <- st + per * (tp + wp) / 30; sp <- sp + per * (if (tp <= 5) 1 else 0.2)
  }
  status <- function(n, sev) if (n == 0) "Cleared" else if (sev == "Critical") "Critical" else if (sev == "High") "Investigating" else "Review"
  mk <- function(type, sev, v) data.frame(Type = type, Severity = sev, Count = round(v), Status = status(round(v), sev), stringsAsFactors = FALSE)
  rbind(mk("Hard Braking", "Medium", b), mk("Lane Departure", "High", l), mk("Sensor Failure", "Critical", se), mk("Emergency Stop", "High", st), mk("Speed Violation", "Low", sp))
}

# performance metrics (0-100, target 90) from the route, its charging plan and the scenarios
av_metrics <- function(route, scs, focus) {
  out <- data.frame(metric = character(0), score = numeric(0), note = character(0), stringsAsFactors = FALSE)
  if (length(scs)) {
    g <- sum(vapply(scs, function(s) av_readiness(av_sc_points(s)) == "GREEN", TRUE))
    out[nrow(out) + 1, ] <- list("AV Readiness", 100 * g / length(scs), sprintf("%d of %d scenarios GREEN", g, length(scs)))
  }
  if (!is.null(focus)) {
    t <- av_trajectory(focus)
    out[nrow(out) + 1, ] <- list("Path Safety", 100 - mean(t$risk), paste("modelled risk along", focus$scenario_id))
    out[nrow(out) + 1, ] <- list("Sensor Coverage", mean(t$sensors), paste("modelled sensor confidence in", AV_WEATHER[[focus$weather]] %||% focus$weather))
  }
  if (!is.null(route)) {
    out[nrow(out) + 1, ] <- list("Route Efficiency", if (route$distance_km <= 0) 0 else min(100, 100 * route$straight_km / route$distance_km),
                                 sprintf("straight line %.1f km / route %.1f km", route$straight_km, route$distance_km))
    out[nrow(out) + 1, ] <- list("Charging Coverage", if (route$max_gap_km <= 0) 100 else min(100, 100 * route$battery_range_km * 0.8 / route$max_gap_km),
                                 sprintf("longest gap %.1f km, range %.0f km", route$max_gap_km, route$battery_range_km))
  }
  out
}

# ---------------------------------------------------------------- map page (Leaflet, from the CDN; shown in an iframe)
av_esc <- function(x) htmltools::htmlEscape(as.character(x))
av_map_html <- function(r) {
  data <- if (is.null(r)) NULL else list(
    line = lapply(seq_len(nrow(r$geometry)), function(i) unname(r$geometry[i, ])),
    origin = list(at = r$from, label = paste0("<b>Origin:</b> ", av_esc(r$origin))),
    destination = list(at = r$to, label = paste0("<b>Destination:</b> ", av_esc(r$destination))),
    popup = sprintf("Route: %s - %.2f km", av_esc(r$route_id), r$distance_km),
    stops = lapply(seq_len(nrow(r$stops)), function(i) { c0 <- r$stops[i, ]; list(at = c(c0$lat, c0$lon), real = isTRUE(c0$real),
      label = sprintf("<b>%s %d</b><br>%s<br>%.1f km from start%s", if (c0$real) "Charging point" else "Estimated stop", i, av_esc(c0$name), c0$along_km,
                      if (c0$real) sprintf("<br>%.1f km off the route", c0$off_route_km) else "")) }))
  js <- gsub("</", "<\\/", jsonlite::toJSON(data, auto_unbox = TRUE, null = "null", digits = NA), fixed = TRUE)
  paste0('<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css">
<script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
<style>html,body,#map{height:100%;margin:0}.note{background:#fff;padding:6px 10px;border-radius:6px;font:13px sans-serif;box-shadow:0 1px 4px rgba(0,0,0,.3);max-width:220px}
#err{display:none;position:absolute;inset:0;padding:24px;font:14px sans-serif;color:#555;background:#fafafa}</style></head>
<body><div id="map"></div><div id="err">The map needs an internet connection (map tiles come from OpenStreetMap).</div>
<script>
if (typeof L === "undefined") { document.getElementById("err").style.display = "block"; } else {
var d = ', if (is.null(data)) "null" else js, ';
var map = L.map("map", {preferCanvas: true});
L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {maxZoom: 19, crossOrigin: true, attribution: "&copy; OpenStreetMap contributors"}).addTo(map);
if (!d) {
  map.setView([54, -2], 6);
  var c = L.control({position: "topright"});
  c.onAdd = function () { var e = L.DomUtil.create("div", "note"); e.innerHTML = "No route calculated. Calculate a route in Route Optimizer to view it here."; return e; };
  c.addTo(map);
} else {
  var line = L.polyline(d.line, {color: "#0084ff", weight: 4, opacity: 0.8}).addTo(map).bindPopup(d.popup);
  L.circleMarker(d.origin.at, {radius: 9, color: "#fff", weight: 2, fillColor: "#00b842", fillOpacity: 1}).addTo(map).bindPopup(d.origin.label);
  L.circleMarker(d.destination.at, {radius: 9, color: "#fff", weight: 2, fillColor: "#f05b2e", fillOpacity: 1}).addTo(map).bindPopup(d.destination.label);
  (d.stops || []).forEach(function (s) {
    L.circleMarker(s.at, {radius: 7, color: "#00a5c8", weight: 2, fillColor: "#00d4ff", fillOpacity: s.real ? 0.9 : 0.25, dashArray: s.real ? null : "3"}).addTo(map).bindPopup(s.label);
  });
  map.fitBounds(line.getBounds().pad(0.12));
}}
</script></body></html>')
}

# ---------------------------------------------------------------- trajectory charts (plotly)
av_overlay <- function(key, t) switch(key,
  speed = list("Speed (km/h)", t$speed), accel = list("Acceleration (m/s²)", t$accel), sensors = list("Sensor confidence (%)", t$sensors),
  traffic = list("Traffic density (veh/km)", t$density), list("Risk (0-100)", t$risk))

av_trajectory_plot <- function(s, mode, overlays) {
  t <- av_trajectory(s)
  ck <- if (length(overlays)) overlays[1] else if (mode == "heatmap") "risk" else "speed"
  col <- av_overlay(ck, t)
  title <- sprintf("%s -> %s | %s / %s", s$origin_city, s$destination_city, AV_TRAFFIC[[s$traffic]], AV_WEATHER[[s$weather]])
  if (mode == "3d") {
    z <- av_overlay(if (length(overlays) > 1) overlays[2] else "speed", t)
    plotly::plot_ly(x = t$lon, y = t$lat, z = z[[2]], type = "scatter3d", mode = "lines+markers",
                    line = list(color = "rgba(0,132,255,0.8)", width = 4),
                    marker = list(size = 3, color = col[[2]], colorscale = "Viridis", showscale = TRUE, colorbar = list(title = col[[1]], thickness = 10)),
                    hovertemplate = paste0("<b>Trajectory point</b><br>Lon %{x:.4f}<br>Lat %{y:.4f}<br>", z[[1]], " %{z:.1f}<extra></extra>")) |>
      plotly::layout(title = list(text = paste("3D trajectory -", title), font = list(size = 13)),
                     scene = list(xaxis = list(title = "Longitude"), yaxis = list(title = "Latitude"), zaxis = list(title = z[[1]])),
                     margin = list(l = 0, r = 0, t = 36, b = 0))
  } else if (mode == "first_person") {
    keys <- if (length(overlays)) overlays else "speed"
    p <- plotly::plot_ly()
    for (i in seq_along(keys)) {
      o <- av_overlay(keys[i], t)
      p <- plotly::add_trace(p, x = t$km, y = o[[2]], type = "scatter", mode = "lines", name = o[[1]], yaxis = if (i > 1) "y2" else "y")
    }
    lay <- list(title = list(text = paste("Along the drive -", title), font = list(size = 13)), xaxis = list(title = "Distance from start (km)"),
                yaxis = list(title = av_overlay(keys[1], t)[[1]]), legend = list(orientation = "h", y = -0.25),
                margin = list(l = 50, r = 50, t = 40, b = 40), hovermode = "x unified")
    if (length(keys) > 1) lay$yaxis2 <- list(title = "Other overlays", overlaying = "y", side = "right")
    do.call(plotly::layout, c(list(p), lay))
  } else {
    hm <- mode == "heatmap"
    plotly::plot_ly(x = t$lon, y = t$lat, type = "scatter", mode = if (hm) "markers" else "lines+markers",
                    line = list(color = "rgba(0,132,255,0.6)", width = 3),
                    marker = list(size = if (hm) 14 else 6, opacity = if (hm) 0.75 else 1, color = col[[2]], colorscale = if (hm) "YlOrRd" else "Viridis",
                                  showscale = TRUE, colorbar = list(title = col[[1]], thickness = 10)),
                    hovertemplate = paste0("Lon %{x:.4f}<br>Lat %{y:.4f}<br>", col[[1]], " %{marker.color:.1f}<extra></extra>")) |>
      plotly::layout(title = list(text = paste(AV_VIS_MODES[[mode]], "-", title), font = list(size = 13)), xaxis = list(title = "Longitude"),
                     yaxis = list(title = "Latitude", scaleanchor = "x", scaleratio = 1 / max(0.2, cos(t$lat[1] * pi / 180))),
                     margin = list(l = 55, r = 10, t = 40, b = 40))
  }
}

# quality scoring chart: one dot per scenario by traffic condition and 0-100 score, readiness bands behind
av_quality_plot <- function(scs) {
  tb <- av_sc_table(scs)
  keys <- names(AV_TRAFFIC)
  x <- match(tb$traffic, keys) - 1
  x <- x + ave(x * 1000 + tb$score, x * 1000 + tb$score, FUN = function(v) (seq_along(v) - 1) * 0.08 * ifelse(seq_along(v) %% 2 == 0, 1, -1))
  band <- function(y0, y1, col) list(type = "rect", xref = "paper", x0 = 0, x1 = 1, y0 = y0, y1 = y1, fillcolor = col, opacity = 0.12, line = list(width = 0), layer = "below")
  plotly::plot_ly(x = x, y = tb$score, type = "scatter", mode = "markers",
                  marker = list(size = 13, color = vapply(tb$av_readiness, av_readiness_colour, ""), line = list(color = "#fff", width = 1.2)),
                  text = sprintf("Scenario: %s<br>Traffic: %s   Weather: %s<br>Status: %s (%d/100)<br>%s, %.1f km", tb$scenario_id,
                                 AV_TRAFFIC[tb$traffic], AV_WEATHER[tb$weather], tb$av_readiness, tb$score, tb$route, tb$distance_km),
                  hoverinfo = "text") |>
    plotly::layout(title = list(text = "Route Quality Scoring by Traffic & Weather", font = list(size = 14)),
                   xaxis = list(title = "Traffic condition", tickvals = seq_along(keys) - 1, ticktext = unname(AV_TRAFFIC), range = c(-0.5, length(keys) - 0.5)),
                   yaxis = list(title = "Quality score (0-100)", range = c(0, 102)),
                   shapes = list(band(70, 100, "#00B842"), band(50, 70, "#FF9500"), band(0, 50, "#E5391C")),
                   margin = list(l = 55, r = 15, t = 40, b = 50))
}

av_metrics_plot <- function(m) {
  plotly::plot_ly(x = m$score, y = factor(m$metric, levels = rev(m$metric)), type = "bar", orientation = "h", name = "Score",
                  marker = list(color = "#0084FF"), text = sprintf("%.0f%%", m$score), textposition = "auto",
                  hovertext = m$note, hoverinfo = "text") |>
    plotly::layout(title = list(text = "Performance Metrics vs Targets (target 90)", font = list(size = 14)),
                   xaxis = list(title = "Score (%)", range = c(0, 100)), yaxis = list(title = ""),
                   shapes = list(list(type = "line", x0 = 90, x1 = 90, yref = "paper", y0 = 0, y1 = 1, line = list(color = "#FF9500", width = 3, dash = "dot"))),
                   margin = list(l = 130, r = 15, t = 40, b = 40), showlegend = FALSE)
}

# ---------------------------------------------------------------- export files
av_f <- function(v, d = 2) formatC(v, format = "f", digits = d)
av_q <- function(v) paste0('"', gsub('"', '\\\\"', gsub("\\\\", "\\\\\\\\", v)), '"')

# USD (ASCII) stage that opens in NVIDIA Omniverse: route as a curve, charging stops as spheres, conditions as attributes
av_usda <- function(s) {
  line <- av_sc_line(s); xy <- av_local_m(line)
  st <- s$stops %||% data.frame()
  sx <- if (nrow(st)) av_local_m(rbind(line[1, ], cbind(st$lat, st$lon)))[-1, , drop = FALSE] else NULL
  p <- av_sc_points(s)
  out <- c("#usda 1.0", "(", '    defaultPrim = "Scenario"', paste0("    doc = ", av_q(paste("AV scenario", s$scenario_id, "exported by Atera Operations Hub"))),
    "    metersPerUnit = 1", '    upAxis = "Z"', ")", "", 'def Xform "Scenario"', "{",
    paste0("    custom string av:scenario_id = ", av_q(s$scenario_id)), paste0("    custom string av:route_id = ", av_q(s$route_id)),
    paste0("    custom string av:origin = ", av_q(s$origin_city)), paste0("    custom string av:destination = ", av_q(s$destination_city)),
    sprintf("    custom double2 av:origin_lat_lon = (%s, %s)", s$from[1], s$from[2]),
    sprintf("    custom double2 av:destination_lat_lon = (%s, %s)", s$to[1], s$to[2]),
    paste0("    custom string av:traffic = ", av_q(s$traffic)), paste0("    custom string av:weather = ", av_q(s$weather)),
    paste0("    custom string av:road_type = ", av_q(s$road_type %||% "auto")), paste0("    custom double av:distance_km = ", av_f(s$distance_km)),
    paste0("    custom int av:charging_points = ", s$charging_points), paste0("    custom string av:readiness = ", av_q(av_readiness(p))),
    paste0("    custom int av:quality_points = ", p), "", '    def BasisCurves "Route"', "    {", '        uniform token type = "linear"',
    sprintf("        int[] curveVertexCounts = [%d]", nrow(xy)),
    paste0("        point3f[] points = [", paste(sprintf("(%s, %s, 0)", av_f(xy[, 1]), av_f(xy[, 2])), collapse = ", "), "]"),
    '        float[] widths = [6] (interpolation = "constant")', "        color3f[] primvars:displayColor = [(0, 0.52, 1)]", "    }")
  if (!is.null(sx)) for (i in seq_len(nrow(sx))) out <- c(out, "", sprintf('    def Sphere "ChargePoint_%d"', i), "    {",
    paste0("        custom string av:name = ", av_q(st$name[i])), "        double radius = 25", "        color3f[] primvars:displayColor = [(0, 0.83, 1)]",
    sprintf("        double3 xformOp:translate = (%s, %s, 0)", av_f(sx[i, 1]), av_f(sx[i, 2])), '        uniform token[] xformOpOrder = ["xformOp:translate"]', "    }")
  paste(c(out, "}"), collapse = "\n")
}

av_traj_points <- function(s) {
  t <- av_trajectory(s); xy <- av_local_m(cbind(t$lat, t$lon)); r <- function(v) round(v, 2)
  data.frame(x = r(xy[, 1]), y = r(xy[, 2]), lat = t$lat, lon = t$lon, distance_km = r(t$km), time_s = r(t$time_s), speed_kmh = r(t$speed),
             accel_ms2 = r(t$accel), sensor_confidence = r(t$sensors), traffic_density = r(t$density), risk = r(t$risk))
}
av_unity_json <- function(s) {
  sc <- av_sc_to_list(s); sc$geometry <- NULL
  jsonlite::toJSON(list(format = "bos-av-trajectory-1", engine_hint = "Unity: map x -> X, y -> Z (Y is up)", scenario = sc,
    units = "metres on a flat local grid; x = east, y = north, origin at the route start; values are modelled from the scenario conditions",
    points = av_traj_points(s)), auto_unbox = TRUE, pretty = TRUE, digits = NA, dataframe = "rows")
}
av_unreal_csv <- function(s) {
  t <- av_trajectory(s); xy <- av_local_m(cbind(t$lat, t$lon))
  paste(c("Name,X,Y,Z,TimeSeconds,SpeedKmh,AccelMs2,SensorConfidence,TrafficDensity,Risk",
    sprintf("P%04d,%s,%s,0,%s,%s,%s,%s,%s,%s", seq_len(nrow(t)) - 1, av_f(xy[, 2] * 100, 1), av_f(xy[, 1] * 100, 1), av_f(t$time_s), av_f(t$speed),
            av_f(t$accel, 3), av_f(t$sensors), av_f(t$density), av_f(t$risk))), collapse = "\n")
}
av_gltf <- function(s) {
  t <- av_trajectory(s); xy <- av_local_m(cbind(t$lat, t$lon))
  v <- as.vector(rbind(xy[, 1], 0, -xy[, 2]))                       # glTF: +Y up, -Z forward (north)
  con <- rawConnection(raw(0), "wb"); writeBin(v, con, size = 4, endian = "little"); bytes <- rawConnectionValue(con); close(con)
  f <- readBin(bytes, "numeric", n = length(v), size = 4, endian = "little"); m <- matrix(f, nrow = 3)
  sc <- av_sc_to_list(s); sc$geometry <- NULL
  jsonlite::toJSON(list(
    asset = list(version = "2.0", generator = "Atera Operations Hub - AV Development"), scene = 0, scenes = list(list(nodes = list(0))),
    nodes = list(list(name = paste0("Route_", gsub("[^A-Za-z0-9_]", "_", s$scenario_id)), mesh = 0, extras = sc)),
    meshes = list(list(primitives = list(list(attributes = list(POSITION = 0), mode = 3, material = 0)))),
    materials = list(list(name = "RouteBlue", pbrMetallicRoughness = list(baseColorFactor = c(0, 0.52, 1, 1)))),
    accessors = list(list(bufferView = 0, componentType = 5126, count = ncol(m), type = "VEC3",
                          min = c(min(m[1, ]), 0, min(m[3, ])), max = c(max(m[1, ]), 0, max(m[3, ])))),
    bufferViews = list(list(buffer = 0, byteOffset = 0, byteLength = length(bytes), target = 34962)),
    buffers = list(list(byteLength = length(bytes), uri = paste0("data:application/octet-stream;base64,", base64enc::base64encode(bytes))))),
    auto_unbox = TRUE, pretty = TRUE, digits = NA)
}
av_webxr <- function(s) {
  t <- av_trajectory(s, samples = 80); xy <- av_local_m(cbind(t$lat, t$lon))
  cx <- mean(range(xy[, 1])); cy <- mean(range(xy[, 2])); k <- 40 / max(1, diff(range(xy[, 1])), diff(range(xy[, 2])))
  pos <- function(i, y = 0.3) sprintf("%s %s %s", av_f((xy[i, 1] - cx) * k), y, av_f(-(xy[i, 2] - cy) * k))
  colour <- function(risk) { r <- max(0, min(1, risk / 100)); sprintf("#%02x%02x%02x", round(r * 255), round((1 - r * 0.8) * 255), round(0.25 * 255)) }
  body <- character(0)
  for (i in seq_len(nrow(t))) {
    body <- c(body, sprintf('<a-sphere position="%s" radius="0.22" color="%s"></a-sphere>', pos(i), colour(t$risk[i])))
    if (i > 1) body <- c(body, sprintf('<a-entity line="start: %s; end: %s; color: #0084ff"></a-entity>', pos(i - 1), pos(i)))
  }
  title <- av_esc(sprintf("%s -> %s | %s / %s | %s", s$origin_city, s$destination_city, AV_TRAFFIC[[s$traffic]], AV_WEATHER[[s$weather]], av_readiness(av_sc_points(s))))
  paste0('<!doctype html><html><head><meta charset="utf-8"><title>', av_esc(s$scenario_id), '</title>
<script src="https://aframe.io/releases/1.5.0/aframe.min.js"></script></head>
<body><a-scene background="color: #10151c">
<a-plane rotation="-90 0 0" width="60" height="60" color="#1d2733"></a-plane>
', paste(body, collapse = "\n"), '
<a-cylinder position="', pos(1, 0.6), '" radius="0.5" height="1.2" color="#00b842"></a-cylinder>
<a-cylinder position="', pos(nrow(t), 0.6), '" radius="0.5" height="1.2" color="#f05b2e"></a-cylinder>
<a-text value="', title, '" position="0 6 -22" align="center" width="40" color="#ffffff"></a-text>
<a-text value="Green = low modelled risk, red = high. ', av_f(s$distance_km, 1), ' km shown at 1:', round(1 / k), '" position="0 4.5 -22" align="center" width="26" color="#9fb3c8"></a-text>
<a-entity position="0 1.6 24"><a-camera></a-camera></a-entity>
</a-scene></body></html>')
}
# list(ext, content, what) for a VR export format
av_vr_export <- function(s, format) switch(format,
  webxr = list("html", av_webxr(s), "WebXR page (A-Frame) - open it in a headset browser"),
  unity = list("json", av_unity_json(s), "Unity trajectory JSON (metres, x east / y north)"),
  unreal = list("csv", av_unreal_csv(s), "Unreal Engine DataTable CSV (centimetres, X north / Y east)"),
  list("gltf", av_gltf(s), "glTF 2.0 route model for OpenXR viewers and engines"))

# ---------------------------------------------------------------- shared state of the eight tabs (one per browser session)
av_state <- function(session) {
  root <- tryCatch(session$rootScope(), error = function(e) session)
  st <- root$userData$av
  if (!is.null(st)) return(st)
  set <- av_load_settings()
  st <- reactiveValues(
    project = set$av_project %||% "atera-2", dataset = set$av_dataset %||% "EVs_Infrastructure", table = set$av_table %||% "Charge_Points_UK_EVs",
    charge_rows = NULL, lat_col = NULL, lon_col = NULL, labels = character(0), charge_points = NULL, charge_loaded_at = "",
    network = NULL, pending_origin = NULL, route = NULL, history = list(),
    scenarios = list(), selected = NULL, last = NULL,
    omni_url = set$av_omni_url %||% "http://omniverse.local:8000", omni_key = set$av_omni_key %||% "",
    omni_connected = FALSE, omni_message = "Not connected", omni_at = "")
  f <- av_scenarios_file()
  if (file.exists(f)) tryCatch({
    loaded <- av_scenarios_from_json(paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n"))
    st$scenarios <- loaded
    cat(sprintf("[AV] %d saved scenario(s) loaded from %s\n", length(loaded), f))
  }, error = function(e) cat("[AV] saved scenarios not loaded:", conditionMessage(e), "\n"))
  root$userData$av <- st
  st
}
av_persist <- function(st) {
  dir.create(av_home(), recursive = TRUE, showWarnings = FALSE)
  tryCatch(writeLines(av_scenarios_json(isolate(st$scenarios)), av_scenarios_file(), useBytes = TRUE),
           error = function(e) cat("[AV] scenarios not saved:", conditionMessage(e), "\n"))
}
av_set_route <- function(st, r) {
  st$route <- r; st$history <- c(isolate(st$history), list(r))
  cat(sprintf("[AV] Route %s: %s -> %s, %.1f km (%s), %d charging stop(s)\n", r$route_id, r$origin, r$destination, r$distance_km, r$source, nrow(r$stops)))
}
av_add_scenario <- function(st, r, traffic = "moderate", weather = "clear") {
  s <- av_new_scenario(r, traffic, weather)
  while (s$scenario_id %in% names(isolate(st$scenarios))) s$scenario_id <- paste0(s$scenario_id, "x")
  scs <- isolate(st$scenarios); scs[[s$scenario_id]] <- s; st$scenarios <- scs; st$last <- s$scenario_id
  cat(sprintf("[AV] Scenario %s created (%s / %s) -> %s\n", s$scenario_id, traffic, weather, av_readiness(av_sc_points(s))))
  av_persist(st)
  s
}
av_focus <- function(st) {
  scs <- st$scenarios
  if (!length(scs)) return(NULL)
  scs[[st$selected %||% ""]] %||% scs[[st$last %||% ""]] %||% scs[[length(scs)]]
}

# small UI helpers
av_mono <- function(text) tags$pre(style = "white-space:pre-wrap; font-size:12.5px; line-height:1.35; background:#f3f6f6; border:1px solid #d5e3e2; border-radius:8px; padding:10px;", text)
av_kv <- function(pairs) tags$table(class = "table table-condensed", style = "margin-bottom:8px;",
  tags$tbody(lapply(names(pairs), function(k) tags$tr(tags$th(style = "width:40%;", k), tags$td(as.character(pairs[[k]]))))))
av_status <- function(kind, ...) {
  col <- switch(kind, ok = c("#ecfdf5", "#065f46"), error = c("#fef2f2", "#991b1b"), warn = c("#fffbeb", "#92400e"), busy = c("#fffbeb", "#92400e"), c("#eff6ff", "#1e3a8a"))
  tags$div(style = sprintf("background:%s; color:%s; border-radius:8px; padding:8px 10px; margin:6px 0; white-space:pre-wrap;", col[1], col[2]), paste0(...))
}
av_frame <- function(id, html, height = 460) tags$iframe(id = id, srcdoc = html, style = sprintf("width:100%%; height:%dpx; border:1px solid #cfdede; border-radius:8px;", height))
