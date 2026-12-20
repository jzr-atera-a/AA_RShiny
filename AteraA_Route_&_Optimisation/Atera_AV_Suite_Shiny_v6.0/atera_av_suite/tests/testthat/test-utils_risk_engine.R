# Tests for R/utils_risk_engine.R

test_that("get_vehicle_profile returns the right profile and errors on unknown ids", {
  p <- get_vehicle_profile("kia_niro")
  expect_equal(p$id, "kia_niro")
  expect_equal(p$type, "passenger_ev")

  expect_error(get_vehicle_profile("tesla_cybertruck"), "Unknown vehicle profile")
})

test_that("compute_risk_assessment weights perception/control/environmental 35/35/30", {
  a <- compute_risk_assessment("default", "kia_niro")
  expected <- a$perception_risk_raw * 0.35 + a$control_risk_raw * 0.35 + a$environmental_risk_raw * 0.30
  expect_equal(a$final_risk_raw, expected, tolerance = 1e-9)
})

test_that("a heavier/less maneuverable vehicle (renault_hgv) scores higher control risk than kia_niro for the same feature", {
  a_car <- compute_risk_assessment("roundabout", "kia_niro")
  a_hgv <- compute_risk_assessment("roundabout", "renault_hgv")
  expect_gt(a_hgv$control_risk_raw, a_car$control_risk_raw)
  expect_gt(a_hgv$perception_risk_raw, a_car$perception_risk_raw)
})

test_that("lower YOLO detection confidence increases perception risk", {
  low_conf  <- compute_risk_assessment("junction", "kia_niro", detection_confidence = 0.2)
  high_conf <- compute_risk_assessment("junction", "kia_niro", detection_confidence = 0.95)
  expect_gt(low_conf$perception_risk_raw, high_conf$perception_risk_raw)
})

test_that("a sharper curve (larger angle_change) increases control risk", {
  gentle <- compute_risk_assessment("curve", "kia_niro", angle_change = 10)
  sharp  <- compute_risk_assessment("curve", "kia_niro", angle_change = 80)
  expect_gte(sharp$control_risk_raw, gentle$control_risk_raw)
})

test_that("risk_category_for_score matches the documented 0-10 thresholds", {
  expect_equal(risk_category_for_score(0), "LOW")
  expect_equal(risk_category_for_score(3.99), "LOW")
  expect_equal(risk_category_for_score(4.0), "MEDIUM")
  expect_equal(risk_category_for_score(6.49), "MEDIUM")
  expect_equal(risk_category_for_score(6.5), "HIGH")
  expect_equal(risk_category_for_score(8.49), "HIGH")
  expect_equal(risk_category_for_score(8.5), "CRITICAL")
  expect_equal(risk_category_for_score(10), "CRITICAL")
})

test_that("minmax_normalize_0_10 spans 0-10 and handles a flat input without dividing by zero", {
  normed <- minmax_normalize_0_10(c(2, 4, 6, 8))
  expect_equal(min(normed), 0)
  expect_equal(max(normed), 10)

  flat <- minmax_normalize_0_10(c(5, 5, 5))
  expect_true(all(is.finite(flat)))
  expect_equal(flat, rep(5, 3))
})

test_that("build_vehicle_dynamics and build_sensor_block never error and stay within sane bounds", {
  a <- compute_risk_assessment("tunnel", "renault_hgv", detection_confidence = 0.6)
  dyn <- build_vehicle_dynamics(a, "renault_hgv")
  expect_true(dyn$speed_kmh > 0)
  expect_true(dyn$brake_force_n > 0)

  sensors <- build_sensor_block(a, 0.6)
  expect_true(sensors$camera$object_detection_confidence >= 0 && sensors$camera$object_detection_confidence <= 1)
  expect_equal(sensors$imu$acceleration_z_ms2, -9.81)
})
