# Tests for the pure-function helpers at the bottom of
# modules/scenario_exporter.R (combine_pois, score_pois_for_vehicle,
# risk_color_hex, generate_circle_polygon, build_road_heatmap,
# build_combined_heatmap). These are plain data-frame/list functions with no
# Shiny reactivity, by design, specifically so they can be unit tested.

test_that("combine_pois merges OSM features and YOLO detections with sequential ids", {
  features <- data.frame(
    feature_type = c("roundabout", "junction"),
    lat = c(52.1, 52.2), lon = c(0.1, 0.2),
    angle_change = c(NA, 15),
    stringsAsFactors = FALSE
  )
  detections <- data.frame(
    feature_type = c("obscured_signage"),
    lat = c(52.3), lon = c(0.3),
    confidence = c(0.82),
    stringsAsFactors = FALSE
  )

  pois <- combine_pois(features, detections)
  expect_equal(nrow(pois), 3)
  expect_equal(pois$poi_id, c(0, 1, 2))
  expect_equal(pois$poi_type, c("roundabout", "junction", "obscured_signage"))
  expect_true(is.na(pois$detection_confidence[1]))
  expect_equal(pois$detection_confidence[3], 0.82)
})

test_that("combine_pois handles both inputs being NULL/empty without erroring", {
  pois <- combine_pois(NULL, NULL)
  expect_equal(nrow(pois), 0)
})

test_that("score_pois_for_vehicle is vehicle-aware: same POIs, different vehicle, different final_risk", {
  pois <- combine_pois(
    data.frame(feature_type = c("roundabout", "tunnel", "junction"),
               lat = c(52.1, 52.2, 52.3), lon = c(0.1, 0.2, 0.3),
               angle_change = NA, stringsAsFactors = FALSE),
    NULL
  )
  waypoints <- data.frame(lat = c(52.1, 52.3), lng = c(0.1, 0.3))

  car <- score_pois_for_vehicle(pois, "kia_niro", waypoints)
  hgv <- score_pois_for_vehicle(pois, "renault_hgv", waypoints)

  car_scores <- sapply(car$enhanced, function(p) p$risk_assessment$final_risk_raw)
  hgv_scores <- sapply(hgv$enhanced, function(p) p$risk_assessment$final_risk_raw)

  expect_false(isTRUE(all.equal(car_scores, hgv_scores)))
  expect_true(all(hgv_scores >= car_scores - 1e-9)) # HGV's multipliers only ever raise raw risk
})

test_that("score_pois_for_vehicle produces the exact enhanced/only POI shape Flutter expects", {
  pois <- combine_pois(
    data.frame(feature_type = "junction", lat = 52.1, lon = 0.1, angle_change = NA, stringsAsFactors = FALSE),
    NULL
  )
  waypoints <- data.frame(lat = 52.1, lng = 0.1)
  scored <- score_pois_for_vehicle(pois, "kia_niro", waypoints)

  enhanced <- scored$enhanced[[1]]
  expect_true(all(c("poi_id", "poi_type", "lat", "lng", "vehicle_dynamics", "sensors", "risk_assessment") %in% names(enhanced)))
  expect_true(all(c("perception_risk", "control_risk", "environmental_risk", "final_risk", "category") %in% names(enhanced$risk_assessment)))

  only <- scored$only[[1]]
  expect_true(all(c("poi_id", "poi_type", "lat", "lng", "risk_score", "risk_category") %in% names(only)))
})

test_that("score_pois_for_vehicle on zero POIs returns empty lists, not an error", {
  waypoints <- data.frame(lat = 52.1, lng = 0.1)
  scored <- score_pois_for_vehicle(combine_pois(NULL, NULL), "kia_niro", waypoints)
  expect_equal(length(scored$enhanced), 0)
  expect_equal(length(scored$only), 0)
})

test_that("risk_color_hex returns valid hex at the scale's endpoints and midpoint", {
  expect_match(risk_color_hex(0), "^#[0-9a-f]{6}$")
  expect_match(risk_color_hex(10), "^#[0-9a-f]{6}$")
  expect_match(risk_color_hex(5), "^#[0-9a-f]{6}$")
  # Green at 0, red at 10 (per the documented stops).
  expect_equal(risk_color_hex(0), "#1a9850")
  expect_equal(risk_color_hex(10), "#d73027")
})

test_that("generate_circle_polygon returns the requested number of points, all near the center", {
  pts <- generate_circle_polygon(52.2, 0.12, radius_m = 50, n_points = 16)
  expect_equal(length(pts), 16)
  for (p in pts) {
    expect_lt(abs(p$lat - 52.2), 0.01)
    expect_lt(abs(p$lng - 0.12), 0.01)
  }
})

test_that("build_road_heatmap and build_combined_heatmap sample a bounded number of points and stay within 0-10", {
  waypoints <- data.frame(lat = seq(52.0, 52.5, length.out = 1200), lng = seq(0.0, 0.5, length.out = 1200))
  road <- build_road_heatmap(waypoints)
  expect_lte(length(road), 310)
  expect_true(all(sapply(road, function(c) c$risk_score >= 0 && c$risk_score <= 10)))

  pois <- combine_pois(data.frame(feature_type = "junction", lat = 52.25, lon = 0.25, angle_change = NA,
                                   stringsAsFactors = FALSE), NULL)
  combined <- build_combined_heatmap(waypoints, pois, "kia_niro")
  expect_true(all(sapply(combined, function(c) c$risk_score >= 0 && c$risk_score <= 10)))
})
