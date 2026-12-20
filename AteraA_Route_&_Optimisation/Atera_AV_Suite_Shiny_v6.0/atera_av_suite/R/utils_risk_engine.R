# R/utils_risk_engine.R
# Risk Engine v2 + Vehicle Profiles
#
# Produces the 3-factor weighted risk model (Perception / Control / Environmental)
# consumed by the CAV Risk Pathfinder mobile app, from data this app already has
# (OSM feature types, curve geometry, YOLO detection confidence) rather than from
# a vehicle-dynamics simulator. Every "sensor"/"dynamics" figure here is a MODELLED
# ESTIMATE derived from feature type + vehicle profile, not a measurement from real
# hardware or a physics simulation. route_metadata.json carries a `risk_model` tag
# saying so, and the mobile app surfaces that tag to the user — see the project's
# Flutter guide, section "Porting features between the two apps": "label modelled
# values (speed, risk, incidents) as models, never as measurements."

# ----------------------------------------------------------------------------
# Vehicle profiles (single source of truth — mirrored into vehicles.json on
# export so the Flutter app's vehicle labels/weights never drift from this file)
# ----------------------------------------------------------------------------
VEHICLE_PROFILES <- list(
  kia_niro = list(
    id = "kia_niro",
    label = "Kia Niro EV",
    type = "passenger_ev",
    mass_kg = 1812,
    max_decel_ms2 = 8.5,
    control_multiplier = 1.0,     # baseline handling/braking
    perception_multiplier = 1.0,  # baseline sensor mounting height / blind spots
    efficiency_kwh_per_km = 0.17
  ),
  renault_hgv = list(
    id = "renault_hgv",
    label = "Renault E-Tech HGV",
    type = "electric_hgv",
    mass_kg = 12000,
    max_decel_ms2 = 5.2,
    control_multiplier = 1.35,    # longer stopping distance, slower steering response
    perception_multiplier = 1.2,  # larger blind spots, higher-mounted cameras
    efficiency_kwh_per_km = 0.9
  )
)

get_vehicle_profile <- function(vehicle_id) {
  profile <- VEHICLE_PROFILES[[vehicle_id]]
  if (is.null(profile)) stop("Unknown vehicle profile: ", vehicle_id)
  profile
}

# ----------------------------------------------------------------------------
# Feature-type baselines (0-10 scale, pre-vehicle-weighting)
# ----------------------------------------------------------------------------
.FEATURE_BASELINES <- list(
  roundabout          = list(perception = 5.0, control = 6.0, environmental = 5.0),
  tunnel              = list(perception = 8.0, control = 3.0, environmental = 6.0),
  junction            = list(perception = 4.5, control = 5.0, environmental = 4.5),
  motorway_junction   = list(perception = 4.0, control = 6.5, environmental = 5.5),
  pedestrian_crossing = list(perception = 6.0, control = 7.0, environmental = 7.0),
  lane_merge          = list(perception = 4.0, control = 5.5, environmental = 4.0),
  construction_zone   = list(perception = 6.0, control = 6.0, environmental = 7.0),
  obscured_signage    = list(perception = 7.0, control = 3.5, environmental = 6.0),
  traffic_signals     = list(perception = 3.5, control = 4.0, environmental = 3.0),
  curve               = list(perception = 3.0, control = 4.0, environmental = 3.5),
  bus_stop            = list(perception = 3.0, control = 2.0, environmental = 3.0),
  default             = list(perception = 2.0, control = 2.0, environmental = 2.0)
)

.feature_baseline <- function(feature_type) {
  key <- tolower(as.character(feature_type))
  if (!key %in% names(.FEATURE_BASELINES)) key <- "default"
  .FEATURE_BASELINES[[key]]
}

# ----------------------------------------------------------------------------
# Core scorer: one POI/detection -> full risk_assessment + vehicle_dynamics +
# sensors block, vehicle-aware. `detection_confidence` is the real YOLO
# confidence when a street-view detection exists at this point; NULL otherwise.
# `angle_change` is the real curve-geometry bearing delta when feature_type
# == "curve" (from detect_curves()); NULL otherwise.
# ----------------------------------------------------------------------------
compute_risk_assessment <- function(feature_type, vehicle_id,
                                     detection_confidence = NULL,
                                     angle_change = NULL) {

  vp <- get_vehicle_profile(vehicle_id)
  base <- .feature_baseline(feature_type)

  # --- Perception (35%) ---
  perception_raw <- base$perception
  if (!is.null(detection_confidence)) {
    # Lower ML detection confidence => higher perception risk
    perception_raw <- (perception_raw + (1 - detection_confidence) * 10) / 2
  }
  perception_raw <- perception_raw * vp$perception_multiplier

  # --- Control (35%) ---
  control_raw <- base$control
  if (!is.null(angle_change)) {
    control_raw <- max(control_raw, min(10, angle_change / 60 * 10))
  }
  control_raw <- control_raw * vp$control_multiplier

  # --- Environmental (30%) ---
  environmental_raw <- base$environmental

  perception_raw    <- min(perception_raw, 10)
  control_raw       <- min(control_raw, 10)
  environmental_raw <- min(environmental_raw, 10)

  final_raw <- perception_raw * 0.35 + control_raw * 0.35 + environmental_raw * 0.30

  list(
    feature_type = feature_type,
    perception_risk_raw = perception_raw,
    control_risk_raw = control_raw,
    environmental_risk_raw = environmental_raw,
    final_risk_raw = final_raw
  )
}

risk_category_for_score <- function(score) {
  if (score < 4.0) return("LOW")
  if (score < 6.5) return("MEDIUM")
  if (score < 8.5) return("HIGH")
  return("CRITICAL")
}

# Min-max normalize a numeric vector of raw scores onto 0-10, matching the
# "poi_minmax_road_minmax" normalization scheme already used by exported data.
minmax_normalize_0_10 <- function(x) {
  rng <- range(x, na.rm = TRUE)
  if (!is.finite(rng[1]) || !is.finite(rng[2]) || diff(rng) == 0) {
    return(rep(5, length(x)))  # flat input -> mid-scale, avoid div/0
  }
  (x - rng[1]) / diff(rng) * 10
}

# ----------------------------------------------------------------------------
# Modelled vehicle_dynamics + sensors block for one scored feature. Clearly
# estimates, not simulator/hardware output (see file header).
# ----------------------------------------------------------------------------
.feature_speed_kmh <- function(feature_type) {
  key <- tolower(as.character(feature_type))
  switch(key,
    roundabout = 20, tunnel = 60, junction = 25, motorway_junction = 70,
    pedestrian_crossing = 20, lane_merge = 50, construction_zone = 25,
    obscured_signage = 40, traffic_signals = 25, curve = 35, bus_stop = 30,
    40
  )
}

build_vehicle_dynamics <- function(assessment, vehicle_id) {
  vp <- get_vehicle_profile(vehicle_id)
  speed <- .feature_speed_kmh(assessment$feature_type) / (1 + 0.15 * (vp$control_multiplier - 1))
  decel_demand <- (assessment$control_risk_raw / 10) * vp$max_decel_ms2

  list(
    speed_kmh = round(speed, 1),
    acceleration_ms2 = round(-decel_demand * 0.4, 4),
    brake_force_n = round(vp$mass_kg * decel_demand, 1),
    steering_angle_deg = round(min(assessment$control_risk_raw, 10) * 2.5 *
                                  sign(stats::rnorm(1)), 3),
    tire_slip_ratio = round(min(0.15, (assessment$control_risk_raw / 10) * 0.08), 4),
    energy_consumption_kwh = round(vp$efficiency_kwh_per_km * (speed / 3600) * 50, 6)
  )
}

build_sensor_block <- function(assessment, detection_confidence = NULL) {
  conf <- if (is.null(detection_confidence)) 0.75 else detection_confidence
  visibility_m <- round(max(10, 150 - assessment$perception_risk_raw * 14), 1)

  list(
    camera = list(
      visibility_m = visibility_m,
      object_detection_confidence = round(conf, 3)
    ),
    lidar = list(
      range_m = 120,
      detection_confidence = round(min(1, conf + 0.1), 3),
      nearest_obstacle_m = round(max(2, 100 - assessment$control_risk_raw * 9), 1),
      points_detected = round(conf * 2000)
    ),
    imu = list(
      acceleration_x_ms2 = round((assessment$control_risk_raw / 10) * 1.2, 3),
      acceleration_y_ms2 = round((assessment$control_risk_raw / 10) * 0.6, 3),
      acceleration_z_ms2 = -9.81
    )
  )
}

cat("✓ Risk Engine v2 (vehicle-aware) loaded\n")
