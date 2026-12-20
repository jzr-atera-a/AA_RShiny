# R/utils_sim_scenarios.R
# Isaac Sim scenario helpers: ids, summaries, publishing to the scenario
# store, and the payload format sent to the Quest 3 scenario viewer.

SIM_DATA_NOTE <- paste(
  "Vehicle motion comes from the Isaac Sim PhysX step. Camera, LiDAR and IMU",
  "values are modelled by the server from weather and time-of-day tables plus",
  "random noise; road type and speed limit are assigned by position along the",
  "route. None of these are measured sensor output.")

.num <- function(x, default = NA_real_) {
  if (is.null(x) || length(x) == 0) return(default)
  v <- suppressWarnings(as.numeric(x[[1]]))
  if (is.na(v)) default else v
}

sim_scenario_id <- function(s) store_safe_id(s$scenario_id %||% paste(s$route %||% "scenario", s$vehicle %||% ""))

sim_scenario_summary <- function(s) {
  traj <- s$trajectories %||% list()
  speeds <- vapply(traj, function(p) .num(p$speed_kmh), 0)
  first <- if (length(traj)) traj[[1]] else list()
  list(
    id = sim_scenario_id(s),
    route = s$route %||% "",
    vehicle = s$vehicle %||% "",
    weather = s$weather_condition %||% "",
    time_of_day = s$time_of_day %||% "",
    av_readiness = s$av_readiness %||% "",
    av_score_mean = .num(s$av_score_mean),
    quality_score = .num(s$quality_score),
    distance_km = .num(s$metadata$distance_km),
    duration_min = .num(s$metadata$duration_min),
    points = length(traj),
    mean_speed_kmh = if (length(speeds)) round(mean(speeds, na.rm = TRUE), 1) else NA_real_,
    sensors = as.list(c(if (!is.null(first$camera)) "camera", if (!is.null(first$lidar)) "lidar",
                if (!is.null(first$imu)) "imu", if (!is.null(first$physics)) "physics"))
  )
}

publish_sim_scenario <- function(s) {
  summary <- sim_scenario_summary(s)
  doc <- list(schema = "atera.sim_scenario.v1",
              id = summary$id,
              published_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
              data_note = SIM_DATA_NOTE,
              summary = summary,
              scenario = s)
  store_write_doc("sim", summary$id, doc)
  invisible(summary$id)
}

list_sim_scenarios <- function() {
  lapply(store_list_docs("sim"), function(d) c(d$summary, list(published_at = d$published_at)))
}

load_published_sim_scenarios <- function() {
  lapply(store_list_docs("sim"), function(d) d$scenario)
}

list_ev_routes <- function() {
  lapply(store_list_docs("ev"), function(d) {
    list(id = d$route_id, title = paste(d$origin$label, "to", d$destination$label),
         vehicle = d$vehicle$name, distance_km = d$summary$distance_km,
         stops = d$summary$stops, total_min = d$summary$total_min,
         arrival_soc = d$summary$arrival_soc, feasible = d$summary$feasible,
         published_at = d$published_at)
  })
}

# ---------------------------------------------------------------------------
# Quest 3 hand-off
# The Atera mobile app's Quest server (Robot & Quest group) accepts
# POST /set_scenario with this payload and shows it at https://<host>:8443/ar.
# One normalised shape covers both simulation scenarios and EV routes, so the
# headset page doesn't need to know either source schema.
# ---------------------------------------------------------------------------

quest_payload_sim <- function(s) {
  sm <- sim_scenario_summary(s)
  pts <- lapply(s$trajectories %||% list(), function(p) list(
    lat = .num(p$lat), lon = .num(p$lon),
    value = .num(p$av_readiness_score),
    speed_kmh = .num(p$speed_kmh),
    label = sprintf("%s | %.0f km/h | AV %.1f (%s)", p$road_type %||% "", .num(p$speed_kmh, 0),
                    .num(p$av_readiness_score, 0), p$av_readiness_status %||% "")))
  list(schema = "atera.quest_scenario.v1", kind = "sim", id = sm$id,
       title = sm$route, subtitle = sprintf("%s | %s | %s", sm$vehicle, sm$weather, sm$time_of_day),
       value_name = "AV readiness", value_min = 0, value_max = 10, value_higher_is_better = TRUE,
       points = pts, markers = list(),
       stats = list(distance_km = sm$distance_km, av_readiness = sm$av_readiness,
                    av_score_mean = sm$av_score_mean, mean_speed_kmh = sm$mean_speed_kmh),
       note = SIM_DATA_NOTE)
}

quest_payload_ev <- function(doc) {
  pts <- lapply(doc$polyline, function(p) list(lat = p[[1]], lon = p[[2]], value = 100 * p[[4]],
                                               label = sprintf("%.1f km | %.0f%% charge", p[[3]], 100 * p[[4]])))
  markers <- c(
    list(list(lat = doc$origin$lat, lon = doc$origin$lon, type = "start", label = doc$origin$label)),
    lapply(doc$stops, function(s) list(lat = s$lat, lon = s$lon, type = "charger",
                                       label = sprintf("%s (%s kW) %.0f%% -> %.0f%%", s$name, s$power_kw,
                                                       100 * s$soc_arrive, 100 * s$soc_depart))),
    list(list(lat = doc$destination$lat, lon = doc$destination$lon, type = "end", label = doc$destination$label)))
  list(schema = "atera.quest_scenario.v1", kind = "ev", id = doc$route_id,
       title = paste(doc$origin$label, "to", doc$destination$label),
       subtitle = doc$vehicle$name,
       value_name = "State of charge (%)", value_min = 0, value_max = 100, value_higher_is_better = TRUE,
       points = pts, markers = markers,
       stats = doc$summary, note = NULL)
}

send_to_quest <- function(quest_url, payload, timeout_s = 8) {
  tryCatch({
    r <- httr::POST(paste0(sub("/+$", "", quest_url), "/set_scenario"),
                    body = jsonlite::toJSON(payload, auto_unbox = TRUE, digits = NA, null = "null"),
                    httr::content_type_json(),
                    httr::config(ssl_verifypeer = FALSE, ssl_verifyhost = FALSE),
                    httr::timeout(timeout_s))
    code <- httr::status_code(r)
    if (code == 200) list(ok = TRUE, msg = paste0("Sent. On the Quest open ", sub("/+$", "", quest_url), "/ar"))
    else list(ok = FALSE, msg = paste("Quest server answered HTTP", code))
  }, error = function(e) list(ok = FALSE, msg = paste("Cannot reach the Quest server:", conditionMessage(e))))
}

# Integer with thousands separators, or "n/a". Replaces sprintf("%,d"),
# which R does not support (it errors), used across the Atera metrics tab.
fmt_int <- function(x) {
  v <- suppressWarnings(as.numeric(x %||% NA))
  if (length(v) == 0 || is.na(v[1])) "n/a" else format(round(v[1]), big.mark = ",", scientific = FALSE)
}

# Maps the Isaac Sim server's flat vehicle config (mass_kg, spring_k,
# tire_mu_dry, ...) onto the nested shape the Metrics tab was written for
# (mass_properties, suspension, tire_friction, ...). Nested fields already
# present are kept, so an older nested config still works unchanged.
adapt_vehicle_config <- function(vc) {
  if (is.null(vc)) return(NULL)
  fill <- function(name, value) if (is.null(vc[[name]])) vc[[name]] <<- Filter(Negate(is.null), value)
  gross <- vc$mass_used_kg %||% vc$mass_loaded_kg %||% vc$mass_kg
  fill("mass_properties", list(curb_weight_kg = vc$mass_kg, gvw_kg = gross, gcw_kg = vc$mass_loaded_kg,
                               payload_kg = if (!is.null(gross) && !is.null(vc$mass_kg)) gross - vc$mass_kg,
                               center_of_mass_height_m = vc$cog_height_m))
  # Same box-inertia formulas the Isaac server uses for its mass_inertia output.
  m <- as.numeric(gross %||% NA); L <- as.numeric(vc$length_m %||% NA); W <- as.numeric(vc$width_m %||% NA); H <- as.numeric(vc$height_m %||% NA)
  if (all(is.finite(c(m, L, W, H))))
    fill("inertia_tensor", list(Ixx = m * (H^2 + L^2) / 12, Iyy = m * (W^2 + H^2) / 12, Izz = m * (W^2 + L^2) / 12))
  fill("performance", list(max_speed_kmh = vc$max_speed_kmh))
  fill("battery", list(capacity_kwh = vc$battery_kwh))
  fill("wheels", list(wheel_radius_m = vc$wheel_radius_m))
  fill("tire_friction", list(static_friction_dry = vc$tire_mu_dry, dynamic_friction_dry = vc$tire_mu_dry,
                             static_friction_wet = vc$tire_mu_wet, dynamic_friction_wet = vc$tire_mu_wet))
  fill("suspension", list(front_spring_rate_nm = vc$spring_k, rear_spring_rate_nm = vc$spring_k,
                          front_damping_rate_nsm = vc$damper_c, rear_damping_rate_nsm = vc$damper_c))
  fill("powertrain", list(motor_power_kw = vc$power_kw, drive_type = vc$drive_type))
  fill("aerodynamics", list(drag_coefficient = vc$drag_coefficient, frontal_area_m2 = vc$frontal_area_m2))
  fill("dimensions", list(length = vc$length_m, width = vc$width_m, height = vc$height_m, wheelbase = vc$wheelbase_m))
  vc
}

# One row per trajectory point: position, cumulative distance, the top-level
# fields, and every numeric scalar from the camera / lidar / imu / physics
# blocks (prefixed cam_, lidar_, imu_, phys_). Vector fields such as
# linear_velocity_ms are skipped. Missing blocks just give no columns.
sim_trajectory_df <- function(s) {
  traj <- s$trajectories %||% list()
  if (!length(traj)) return(data.frame())
  num <- function(x) { v <- suppressWarnings(as.numeric(x)); if (length(v) == 1) v else NA_real_ }
  rows <- lapply(traj, function(p) {
    r <- list(lat = num(p$lat), lon = num(p$lon), speed_kmh = num(p$speed_kmh),
              speed_limit_kmh = num(p$speed_limit_kmh), timestamp_s = num(p$timestamp_s),
              av_score = num(p$av_readiness_score), av_status = p$av_readiness_status %||% NA_character_,
              road_type = p$road_type %||% NA_character_, quality = num(p$quality_score),
              sensor_confidence = num(p$sensor_confidence))
    for (blk in c("camera", "lidar", "imu", "physics")) {
      b <- p[[blk]]
      if (is.null(b)) next
      pre <- c(camera = "cam_", lidar = "lidar_", imu = "imu_", physics = "phys_")[[blk]]
      for (k in names(b)) if (length(b[[k]]) == 1 && !is.list(b[[k]]) && !is.character(b[[k]])) r[[paste0(pre, k)]] <- num(b[[k]])
    }
    r
  })
  cols <- unique(unlist(lapply(rows, names)))
  df <- as.data.frame(lapply(setNames(cols, cols), function(cn) {
    vals <- lapply(rows, function(r) r[[cn]] %||% NA)
    if (all(vapply(vals, is.character, TRUE) | vapply(vals, function(v) is.na(v)[1], TRUE)) &&
        any(vapply(vals, is.character, TRUE))) unlist(vals) else as.numeric(unlist(vals))
  }), stringsAsFactors = FALSE)
  n <- nrow(df)
  step <- if (n > 1) c(0, haversine_km(df$lat[-n], df$lon[-n], df$lat[-1], df$lon[-1])) else 0
  df$km <- cumsum(step)
  df
}
