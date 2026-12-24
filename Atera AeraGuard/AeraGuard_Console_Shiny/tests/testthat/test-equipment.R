# Planning model: totals, and the QinetiQ answers word for word as the phone writes them.

fixtures <- jsonlite::fromJSON("fixtures_phone_answers.json", simplifyVector = FALSE)

test_that("default kit fits the Q12 materials budget and transmits nothing", {
  k <- kit_summary(default_plan()$items)
  expect_equal(materials_budget(), 7200)
  expect_false(k$over_budget); expect_length(k$lines_over, 0); expect_length(k$rf_emitters, 0)
  expect_false(k$licence_needed); expect_false(k$licence_tbc); expect_true(k$has_non_rf_sensor)
  expect_equal(k$masts, 3); expect_equal(k$sensor_positions, 3)
  expect_gt(k$typical_power_w, 100); expect_lt(k$peak_power_w, 400)
})

test_that("answers match the phone: default kit", {
  p <- default_plan(); a <- build_test_plan_answers(p$items, p$drones, p$config)
  for (k in names(fixtures$default)) expect_identical(a[[k]], fixtures$default[[k]], info = k)
})

test_that("answers match the phone: radar kit", {
  p <- default_plan(); a <- build_test_plan_answers(choose_non_rf_sensor(p$items, TRUE), p$drones, p$config)
  for (k in names(fixtures$radar)) expect_identical(a[[k]], fixtures$radar[[k]], info = k)
})

test_that("answers match the phone: own drones, own power, internet, three people", {
  p <- default_plan(); cfg <- p$config
  cfg$own_drones_at_range <- TRUE; cfg$mains_from_range <- FALSE; cfg$internet_needed <- TRUE; cfg$personnel <- 3
  a <- build_test_plan_answers(p$items, p$drones, cfg)
  for (k in names(fixtures$own_drones)) expect_identical(a[[k]], fixtures$own_drones[[k]], info = k)
})

test_that("edited answers override and reset", {
  p <- default_plan(); p$answer_overrides[["10"]] <- "About 90 minutes."
  expect_equal(plan_answers(p)[["10"]], "About 90 minutes.")
  p$answer_overrides[["10"]] <- ""
  expect_equal(plan_answers(p)[["10"]], "About 2 hours.")
  expect_match(test_plan_email_text(plan_answers(p), p$config), "16. Are any minimum")
})

test_that("drone requirements and brief warnings", {
  ds <- default_plan()$drones
  tello <- Find(function(d) d$id == "tello_edu", ds)
  for (r in Filter(function(r) isTRUE(r$must), equipment_defaults()$drone_requirements)) expect_true(isTRUE(drone_check(r$id, tello)), info = r$id)
  cam <- Find(function(d) d$id == "sub250_camera", ds)
  expect_false(drone_check("prog", cam))
  items <- lapply(default_plan()$items, function(e) { e$included <- e$category == "rfDetector" || !is_sensor(e$category); e })
  expect_match(auto_brief_note("x_rf_only", kit_summary(items)), "^At risk")
})

test_that("Hurn to Bournemouth Airport is about 2 km south-west", {
  d <- haversine_m(HURN_TEST_POINT[["lat"]], HURN_TEST_POINT[["lon"]], BOURNEMOUTH_AIRPORT[["lat"]], BOURNEMOUTH_AIRPORT[["lon"]])
  expect_gt(d, 1500); expect_lt(d, 3000)
  expect_true(compass_name(initial_bearing(HURN_TEST_POINT[["lat"]], HURN_TEST_POINT[["lon"]], BOURNEMOUTH_AIRPORT[["lat"]], BOURNEMOUTH_AIRPORT[["lon"]])) %in% c("south-west", "south"))
})

test_that("a plan with missing fields is filled from the defaults", {
  p <- default_plan(); p$items[[1]]$why <- NULL; p$config$personnel <- NULL
  n <- normalise_plan(p)
  expect_equal(n$config$personnel, 2); expect_false(is.null(n$items[[1]]$why))
})
