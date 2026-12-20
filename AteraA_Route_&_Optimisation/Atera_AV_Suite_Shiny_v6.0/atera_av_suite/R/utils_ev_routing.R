# R/utils_ev_routing.R
# Battery-aware EV route planning.
#
# Replaces Atera v4's EV chain, which could not produce a route as shipped:
# BigQuery returned three hard-coded mock chargers as a plain data frame,
# the optimizer then called sf::st_transform() on it (which rejects a data
# frame), and it called five api_manager functions that were never defined.
# It also had no battery model: it picked the single charger that minimised
# total distance, whether or not the car needed (or could reach) it.
#
# This file is pure functions (no Shiny), so it is unit-tested directly.
#   * charger sources: OpenStreetMap (Overpass), CSV, BigQuery
#   * road geometry: OSRM, a dodgr graph from the Road Network tab, or a
#     straight-line estimate (offline / tests only, always labelled as such)
#   * planner: state-of-charge simulation with automatic multi-stop charging

if (!exists("%||%")) `%||%` <- function(x, y) if (is.null(x) || length(x) == 0) y else x

# Time spent at each stop on top of charging (parking, plugging in,
# payment). Also stops the planner preferring many short stops.
EV_STOP_OVERHEAD_MIN <- 10

# ---------------------------------------------------------------------------
# Vehicles. Battery capacities match the Isaac Sim server's vehicle configs;
# consumption and peak DC charge power are nominal planning figures and can
# be overridden on the planner tab.
# ---------------------------------------------------------------------------
EV_VEHICLES <- list(
  kia_niro = list(id = "kia_niro", isaac_id = "kia_niro_ev", name = "Kia Niro EV",
                  battery_kwh = 64.8, consumption_kwh_per_km = 0.165, max_charge_kw = 80),
  renault_hgv = list(id = "renault_hgv", isaac_id = "renault_etech_t", name = "Renault E-Tech T (42 t)",
                     battery_kwh = 540, consumption_kwh_per_km = 1.25, max_charge_kw = 250)
)

ev_vehicle <- function(id, battery_kwh = NULL, consumption_kwh_per_km = NULL, max_charge_kw = NULL) {
  v <- EV_VEHICLES[[id]]
  if (is.null(v)) stop("Unknown vehicle: ", id)
  if (!is.null(battery_kwh)) v$battery_kwh <- battery_kwh
  if (!is.null(consumption_kwh_per_km)) v$consumption_kwh_per_km <- consumption_kwh_per_km
  if (!is.null(max_charge_kw)) v$max_charge_kw <- max_charge_kw
  stopifnot(v$battery_kwh > 0, v$consumption_kwh_per_km > 0, v$max_charge_kw > 0)
  v
}

haversine_km <- function(lat1, lon1, lat2, lon2) {
  r <- pi / 180
  dlat <- (lat2 - lat1) * r
  dlon <- (lon2 - lon1) * r
  a <- sin(dlat / 2)^2 + cos(lat1 * r) * cos(lat2 * r) * sin(dlon / 2)^2
  2 * 6371.0088 * asin(pmin(1, sqrt(a)))
}

# ---------------------------------------------------------------------------
# Geocoding
# ---------------------------------------------------------------------------
geocode_place <- function(address, cfg) {
  r <- httr::GET(paste0(cfg$nominatim_url, "/search"),
                 query = list(q = address, format = "json", limit = 1),
                 httr::user_agent(cfg$http_user_agent), httr::timeout(15))
  httr::stop_for_status(r)
  d <- jsonlite::fromJSON(httr::content(r, "text", encoding = "UTF-8"))
  if (length(d) == 0 || NROW(d) == 0) stop("Address not found: ", address)
  list(lat = as.numeric(d$lat[1]), lon = as.numeric(d$lon[1]),
       label = address, display_name = d$display_name[1])
}

# ---------------------------------------------------------------------------
# Road geometry providers. Each returns
#   list(coords = matrix(lat, lon), distance_km, duration_min, source)
# ---------------------------------------------------------------------------
route_geometry_osrm <- function(from, to, cfg) {
  url <- sprintf("%s/route/v1/driving/%.6f,%.6f;%.6f,%.6f", cfg$osrm_url, from$lon, from$lat, to$lon, to$lat)
  r <- httr::GET(url, query = list(overview = "full", geometries = "geojson"),
                 httr::user_agent(cfg$http_user_agent), httr::timeout(25))
  httr::stop_for_status(r)
  d <- jsonlite::fromJSON(httr::content(r, "text", encoding = "UTF-8"))
  if (!identical(d$code, "Ok") || length(d$routes) == 0) stop("OSRM found no route: ", d$code %||% "?")
  xy <- d$routes$geometry$coordinates[[1]]
  list(coords = cbind(lat = xy[, 2], lon = xy[, 1]),
       distance_km = d$routes$distance[1] / 1000,
       duration_min = d$routes$duration[1] / 60,
       source = "osrm")
}

route_geometry_dodgr <- function(from, to, graph, avg_speed_kmh = 45) {
  if (!requireNamespace("dodgr", quietly = TRUE)) stop("dodgr is not installed")
  verts <- dodgr::dodgr_vertices(graph)
  path <- dodgr::dodgr_paths(graph, from = c(from$lon, from$lat), to = c(to$lon, to$lat), vertices = TRUE)[[1]][[1]]
  if (length(path) < 2) stop("No path in the downloaded road network between these points")
  idx <- match(path, verts$id)
  coords <- cbind(lat = verts$y[idx], lon = verts$x[idx])
  d <- sum(haversine_km(coords[-nrow(coords), 1], coords[-nrow(coords), 2], coords[-1, 1], coords[-1, 2]))
  list(coords = coords, distance_km = d, duration_min = d / avg_speed_kmh * 60, source = "dodgr")
}

# Great-circle line with a road-detour factor. Never presented as a real
# route: the plan's geometry_source says "straight_line_estimate".
route_geometry_straight <- function(from, to, detour = 1.25, avg_speed_kmh = 60, n = 40) {
  t <- seq(0, 1, length.out = n)
  coords <- cbind(lat = from$lat + (to$lat - from$lat) * t, lon = from$lon + (to$lon - from$lon) * t)
  d <- haversine_km(from$lat, from$lon, to$lat, to$lon) * detour
  list(coords = coords, distance_km = d, duration_min = d / avg_speed_kmh * 60, source = "straight_line_estimate")
}

# Returns a memoised function(from, to) for the chosen provider.
make_geometry_fn <- function(provider = c("osrm", "dodgr", "straight"), cfg = NULL, graph = NULL) {
  provider <- match.arg(provider)
  cache <- new.env(parent = emptyenv())
  function(from, to) {
    key <- sprintf("%.5f,%.5f>%.5f,%.5f", from$lat, from$lon, to$lat, to$lon)
    if (!is.null(cache[[key]])) return(cache[[key]])
    g <- switch(provider,
                osrm = route_geometry_osrm(from, to, cfg),
                dodgr = route_geometry_dodgr(from, to, graph),
                straight = route_geometry_straight(from, to))
    assign(key, g, envir = cache)
    g
  }
}

# ---------------------------------------------------------------------------
# Charging point sources -> one data frame shape:
#   id, name, operator, lat, lon, power_kw (NA if unknown), source
# ---------------------------------------------------------------------------
normalise_chargers <- function(df, source) {
  if (is.null(df) || NROW(df) == 0) {
    return(data.frame(id = character(), name = character(), operator = character(),
                      lat = numeric(), lon = numeric(), power_kw = numeric(), source = character()))
  }
  nm <- tolower(names(df))
  pick <- function(cands) { i <- match(cands, nm); i <- i[!is.na(i)]; if (length(i)) df[[i[1]]] else NULL }
  lat <- pick(c("lat", "latitude", "y"))
  lon <- pick(c("lon", "lng", "long", "longitude", "x"))
  if (is.null(lat) || is.null(lon)) stop("Charging data needs latitude and longitude columns")
  out <- data.frame(
    id = as.character(pick(c("id", "charger_id", "chargedeviceid", "device_id")) %||% seq_len(NROW(df))),
    name = as.character(pick(c("name", "title", "location_name", "site_name")) %||% "Charging point"),
    operator = as.character(pick(c("operator", "network", "controller")) %||% NA_character_),
    lat = suppressWarnings(as.numeric(lat)),
    lon = suppressWarnings(as.numeric(lon)),
    power_kw = suppressWarnings(as.numeric(pick(c("power_kw", "max_power_kw", "ratedoutputkw", "kw", "power")) %||% NA_real_)),
    source = source,
    stringsAsFactors = FALSE
  )
  out$name[is.na(out$name) | !nzchar(out$name)] <- "Charging point"
  out <- out[is.finite(out$lat) & is.finite(out$lon) & abs(out$lat) <= 90 & abs(out$lon) <= 180, ]
  out[!duplicated(round(cbind(out$lat, out$lon), 5)), ]
}

read_chargers_csv <- function(path) normalise_chargers(utils::read.csv(path, stringsAsFactors = FALSE), "csv")

# Largest kW figure found in an OSM element's tags (socket:*:output,
# charging_station:output, output). "50 kW", "22kW", "150" all parse.
osm_power_kw <- function(tags) {
  keys <- names(tags)
  keys <- keys[grepl("output$", keys)]
  if (!length(keys)) return(NA_real_)
  vals <- unlist(lapply(tags[keys], function(v) {
    v <- tolower(as.character(v))
    num <- suppressWarnings(as.numeric(regmatches(v, regexpr("[0-9]+(\\.[0-9]+)?", v))))
    if (!length(num)) return(NA_real_)
    if (grepl("mw", v)) num * 1000 else if (grepl("kw", v)) num else if (num > 1000) num / 1000 else num
  }))
  if (all(is.na(vals))) NA_real_ else max(vals, na.rm = TRUE)
}

parse_overpass_chargers <- function(json_text) {
  d <- jsonlite::fromJSON(json_text, simplifyVector = FALSE)
  rows <- lapply(d$elements %||% list(), function(e) {
    lat <- e$lat %||% e$center$lat
    lon <- e$lon %||% e$center$lon
    if (is.null(lat) || is.null(lon)) return(NULL)
    tags <- e$tags %||% list()
    data.frame(id = paste0(e$type, "/", e$id),
               name = tags$name %||% tags$brand %||% tags$operator %||% "Charging point",
               operator = tags$operator %||% tags$network %||% NA_character_,
               lat = as.numeric(lat), lon = as.numeric(lon),
               power_kw = osm_power_kw(tags), stringsAsFactors = FALSE)
  })
  normalise_chargers(do.call(rbind, Filter(Negate(is.null), rows)), "osm")
}

# Overpass query covering a corridor between two points: small boxes every
# ~50 km rather than one huge box, which Overpass would time out on.
osm_corridor_query <- function(from, to, buffer_km = 15, step_km = 50) {
  d <- haversine_km(from$lat, from$lon, to$lat, to$lon)
  n <- max(2, ceiling(d / step_km) + 1)
  t <- seq(0, 1, length.out = n)
  lats <- from$lat + (to$lat - from$lat) * t
  lons <- from$lon + (to$lon - from$lon) * t
  dlat <- buffer_km / 111
  boxes <- vapply(seq_len(n), function(i) {
    dlon <- buffer_km / (111 * cos(lats[i] * pi / 180))
    sprintf("%.4f,%.4f,%.4f,%.4f", lats[i] - dlat, lons[i] - dlon, lats[i] + dlat, lons[i] + dlon)
  }, "")
  body <- paste0(sprintf('node["amenity"="charging_station"](%s);way["amenity"="charging_station"](%s);', boxes, boxes),
                 collapse = "")
  sprintf("[out:json][timeout:90];(%s);out center tags;", body)
}

osm_bbox_query <- function(south, west, north, east) {
  b <- sprintf("%.4f,%.4f,%.4f,%.4f", south, west, north, east)
  sprintf('[out:json][timeout:90];(node["amenity"="charging_station"](%s);way["amenity"="charging_station"](%s););out center tags;', b, b)
}

fetch_osm_chargers <- function(query, cfg) {
  r <- httr::POST(cfg$overpass_url, body = list(data = query), encode = "form",
                  httr::user_agent(cfg$http_user_agent), httr::timeout(120))
  httr::stop_for_status(r)
  parse_overpass_chargers(httr::content(r, "text", encoding = "UTF-8"))
}

fetch_bigquery_chargers <- function(project, dataset, table, key_path = NULL, limit = 50000) {
  if (!requireNamespace("bigrquery", quietly = TRUE)) stop("The bigrquery package is not installed on this server")
  if (!is.null(key_path)) bigrquery::bq_auth(path = key_path)
  if (!all(grepl("^[A-Za-z0-9_.-]+$", c(project, dataset, table)))) stop("Invalid BigQuery identifier")
  sql <- sprintf("SELECT * FROM `%s.%s.%s` LIMIT %d", project, dataset, table, as.integer(limit))
  tb <- bigrquery::bq_project_query(project, sql)
  normalise_chargers(as.data.frame(bigrquery::bq_table_download(tb)), "bigquery")
}

# ---------------------------------------------------------------------------
# Planner
# ---------------------------------------------------------------------------
.effective_kw <- function(charger_kw, vehicle, default_kw) {
  kw <- if (is.na(charger_kw)) default_kw else charger_kw
  min(kw, vehicle$max_charge_kw) * 0.85   # average over a charge session, allowing for taper
}

#' Plan an EV route from origin to destination.
#'
#' @param origin,destination list(lat, lon, label)
#' @param chargers data frame from normalise_chargers()
#' @param vehicle  list from ev_vehicle()
#' @param soc_start, reserve_soc, charge_to_soc fractions 0..1
#' @param geometry_fn function(from, to) from make_geometry_fn()
#' @param default_kw power assumed for chargers with no kW tag
ev_plan_route <- function(origin, destination, chargers, vehicle, geometry_fn,
                          soc_start = 0.9, reserve_soc = 0.15, charge_to_soc = 0.8,
                          default_kw = 22, max_stops = 8, candidates = 12) {
  stopifnot(soc_start > 0, soc_start <= 1, reserve_soc >= 0, reserve_soc < charge_to_soc, charge_to_soc <= 1)
  if (soc_start <= reserve_soc) stop("Starting charge must be above the reserve")
  cap <- vehicle$battery_kwh
  cons <- vehicle$consumption_kwh_per_km
  chargers <- if (is.null(chargers)) normalise_chargers(NULL, "none") else chargers

  cur <- list(lat = origin$lat, lon = origin$lon, label = origin$label)
  soc <- soc_start
  legs <- list()
  stops <- list()
  used <- logical(NROW(chargers))
  # Future charging is estimated at the typical power of the loaded
  # chargers, not an optimistic fixed figure: otherwise the planner defers
  # charging to imaginary fast chargers and makes many short slow stops.
  known_kw <- chargers$power_kw[is.finite(chargers$power_kw)]
  typical_kw <- if (length(known_kw)) stats::median(known_kw) else default_kw

  repeat {
    g <- geometry_fn(cur, destination)
    arrive <- soc - g$distance_km * cons / cap
    if (arrive >= reserve_soc - 1e-9) {
      legs[[length(legs) + 1]] <- list(from = cur, to = destination, geometry = g,
                                       soc_depart = soc, soc_arrive = arrive)
      break
    }
    if (length(stops) >= max_stops) stop(sprintf("No plan within %d charging stops", max_stops))

    usable_km <- (soc - reserve_soc) * cap / cons
    remaining <- haversine_km(cur$lat, cur$lon, destination$lat, destination$lon)
    d_cur <- haversine_km(cur$lat, cur$lon, chargers$lat, chargers$lon)
    d_dest <- haversine_km(chargers$lat, chargers$lon, destination$lat, destination$lon)
    # Straight-line distance is a lower bound on road distance, so anything
    # failing this filter is certainly out of reach; chargers must also move
    # the car meaningfully closer to the destination.
    ok <- !used & d_cur <= usable_km & d_dest < remaining - 1
    if (!any(ok)) stop(sprintf("No charging point within range of %s (%.0f km of usable charge). Load chargers for this area or start with more charge.",
                               cur$label %||% "the current position", usable_km))
    pool <- which(ok)
    pool <- pool[order(d_cur[pool] + d_dest[pool])][seq_len(min(candidates, length(pool)))]

    best <- NULL
    for (i in pool) {
      ch <- list(lat = chargers$lat[i], lon = chargers$lon[i], label = chargers$name[i])
      g1 <- tryCatch(geometry_fn(cur, ch), error = function(e) NULL)
      if (is.null(g1)) next
      soc_arr <- soc - g1$distance_km * cons / cap
      if (soc_arr < reserve_soc - 1e-9) next
      # A stop where the car would barely charge is not a useful stop.
      if (soc_arr > charge_to_soc - 0.05) next
      kw <- .effective_kw(chargers$power_kw[i], vehicle, default_kw)
      soc_dep <- max(soc_arr, charge_to_soc)
      charge_min <- (soc_dep - soc_arr) * cap / kw * 60
      # Estimated rest of the trip from this charger: driving at the leg's
      # average speed over the detour-adjusted straight line, plus any further
      # charging that distance will need at a typical charger.
      speed <- g1$distance_km / max(g1$duration_min, 1e-6)
      rest_km <- d_dest[i] * 1.2
      rest_drive <- rest_km / speed
      rest_energy <- max(0, rest_km * cons - (soc_dep - reserve_soc) * cap)
      rest_charge <- rest_energy / .effective_kw(typical_kw, vehicle, default_kw) * 60
      rest_stops <- ceiling(rest_energy / ((charge_to_soc - reserve_soc) * cap))
      score <- g1$duration_min + charge_min + EV_STOP_OVERHEAD_MIN * (1 + rest_stops) + rest_drive + rest_charge
      if (is.null(best) || score < best$score) {
        best <- list(i = i, ch = ch, g1 = g1, soc_arr = soc_arr, soc_dep = soc_dep,
                     charge_min = charge_min, kw = kw, score = score)
      }
    }
    if (is.null(best)) stop("No charging point is reachable by road with the reserve kept (or every reachable one is too close to need a charge)")

    legs[[length(legs) + 1]] <- list(from = cur, to = best$ch, geometry = best$g1,
                                     soc_depart = soc, soc_arrive = best$soc_arr)
    stops[[length(stops) + 1]] <- list(
      id = chargers$id[best$i], name = chargers$name[best$i], operator = chargers$operator[best$i],
      lat = best$ch$lat, lon = best$ch$lon,
      power_kw = if (is.na(chargers$power_kw[best$i])) NA_real_ else chargers$power_kw[best$i],
      power_assumed = is.na(chargers$power_kw[best$i]),
      soc_arrive = best$soc_arr, soc_depart = best$soc_dep,
      energy_added_kwh = (best$soc_dep - best$soc_arr) * cap,
      charge_min = best$charge_min)
    used[best$i] <- TRUE
    cur <- best$ch
    soc <- best$soc_dep
  }

  .assemble_plan(origin, destination, vehicle, legs, stops, chargers,
                 list(soc_start = soc_start, reserve_soc = reserve_soc, charge_to_soc = charge_to_soc,
                      default_kw = default_kw))
}

.assemble_plan <- function(origin, destination, vehicle, legs, stops, chargers, params) {
  # One polyline with cumulative road distance and state of charge per point.
  # Within a leg, distance between vertices is scaled so the leg sums to the
  # router's distance; charge falls linearly with distance.
  pieces <- list()
  offset <- 0
  for (k in seq_along(legs)) {
    L <- legs[[k]]
    cc <- L$geometry$coords
    seg <- if (nrow(cc) > 1) haversine_km(cc[-nrow(cc), 1], cc[-nrow(cc), 2], cc[-1, 1], cc[-1, 2]) else 0
    cum <- c(0, cumsum(seg))
    scale <- if (tail(cum, 1) > 0) L$geometry$distance_km / tail(cum, 1) else 0
    cum <- cum * scale
    frac <- if (L$geometry$distance_km > 0) cum / L$geometry$distance_km else rep(0, length(cum))
    soc <- L$soc_depart + (L$soc_arrive - L$soc_depart) * frac
    piece <- cbind(lat = cc[, 1], lon = cc[, 2], km = offset + cum, soc = soc)
    if (k > 1) piece <- piece[-1, , drop = FALSE]
    pieces[[k]] <- piece
    offset <- offset + L$geometry$distance_km
  }
  poly <- do.call(rbind, pieces)

  leg_tbl <- lapply(legs, function(L) list(
    from = L$from$label %||% "", to = L$to$label %||% "",
    distance_km = L$geometry$distance_km, drive_min = L$geometry$duration_min,
    energy_kwh = L$geometry$distance_km * vehicle$consumption_kwh_per_km,
    soc_depart = L$soc_depart, soc_arrive = L$soc_arrive))
  drive_min <- sum(vapply(leg_tbl, `[[`, 0, "drive_min"))
  charge_min <- sum(vapply(stops, `[[`, 0, "charge_min")) + EV_STOP_OVERHEAD_MIN * length(stops)
  sources <- unique(vapply(legs, function(L) L$geometry$source, ""))

  list(
    origin = origin, destination = destination, vehicle = vehicle, params = params,
    legs = leg_tbl, stops = stops, polyline = poly,
    chargers_nearby = chargers_near_route(chargers, poly),
    geometry_source = paste(sources, collapse = "+"),
    summary = list(
      distance_km = offset,
      drive_min = drive_min,
      charge_min = charge_min,
      total_min = drive_min + charge_min,
      energy_kwh = offset * vehicle$consumption_kwh_per_km,
      stops = length(stops),
      arrival_soc = tail(legs, 1)[[1]]$soc_arrive,
      min_soc = min(poly[, "soc"]),
      feasible = TRUE)
  )
}

# Chargers within `corridor_km` of the route, nearest-first along the route.
chargers_near_route <- function(chargers, poly, corridor_km = 5, max_n = 40) {
  if (is.null(chargers) || NROW(chargers) == 0) return(list())
  step <- max(1, floor(nrow(poly) / 400))
  p <- poly[seq(1, nrow(poly), by = step), , drop = FALSE]
  res <- lapply(seq_len(NROW(chargers)), function(i) {
    d <- haversine_km(chargers$lat[i], chargers$lon[i], p[, "lat"], p[, "lon"])
    j <- which.min(d)
    c(dist = d[j], km = unname(p[j, "km"]))
  })
  m <- do.call(rbind, res)
  keep <- which(m[, "dist"] <= corridor_km)
  keep <- keep[order(m[keep, "km"])][seq_len(min(max_n, length(keep)))]
  lapply(keep, function(i) list(id = chargers$id[i], name = chargers$name[i], operator = chargers$operator[i],
                                lat = chargers$lat[i], lon = chargers$lon[i], power_kw = chargers$power_kw[i],
                                distance_from_route_km = round(m[i, "dist"], 2), route_km = round(m[i, "km"], 1)))
}

# Every-nth-point thinning that always keeps the first and last point.
.thin <- function(m, max_points) {
  if (nrow(m) <= max_points) return(m)
  idx <- unique(c(round(seq(1, nrow(m), length.out = max_points)), nrow(m)))
  m[idx, , drop = FALSE]
}

# Document published to the scenario store and served to the mobile app.
ev_plan_to_doc <- function(plan, route_id = NULL) {
  route_id <- store_safe_id(route_id %||% paste(plan$origin$label, plan$destination$label, plan$vehicle$id))
  poly <- .thin(plan$polyline, 1500)
  num_or_null <- function(x) if (is.null(x) || is.na(x)) NULL else x
  list(
    schema = "atera.ev_route.v1",
    route_id = route_id,
    published_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
    origin = plan$origin[c("label", "lat", "lon")],
    destination = plan$destination[c("label", "lat", "lon")],
    vehicle = plan$vehicle[c("id", "name", "battery_kwh", "consumption_kwh_per_km", "max_charge_kw")],
    params = plan$params,
    geometry_source = plan$geometry_source,
    summary = plan$summary,
    polyline = lapply(seq_len(nrow(poly)), function(i)
      c(round(poly[i, "lat"], 6), round(poly[i, "lon"], 6), round(poly[i, "km"], 3), round(poly[i, "soc"], 4))),
    legs = plan$legs,
    stops = lapply(plan$stops, function(s) { s$power_kw <- num_or_null(s$power_kw); s$operator <- num_or_null(s$operator); s }),
    chargers_nearby = lapply(plan$chargers_nearby, function(s) { s$power_kw <- num_or_null(s$power_kw); s$operator <- num_or_null(s$operator); s })
  )
}

publish_ev_plan <- function(plan, route_id = NULL) {
  doc <- ev_plan_to_doc(plan, route_id)
  store_write_doc("ev", doc$route_id, doc)
  invisible(doc)
}

# Atera v4's route_info shape, for any module still reading it.
ev_plan_route_info <- function(plan) {
  list(origin_address = plan$origin$label, destination_address = plan$destination$label,
       start_coords = c(plan$origin$lon, plan$origin$lat), end_coords = c(plan$destination$lon, plan$destination$lat),
       route_data = list(length = plan$summary$distance_km * 1000))
}
