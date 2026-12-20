# Tests for the v6 suite plumbing: registry loader, config, sim helpers, store.

root <- file.path("..", "..")
if (!exists("%||%")) `%||%` <- function(x, y) if (is.null(x) || length(x) == 0) y else x
source(file.path(root, "R/utils_config.R"))
source(file.path(root, "R/module_loader.R"))
source(file.path(root, "R/utils_scenario_store.R"))
source(file.path(root, "R/utils_ev_routing.R"))
source(file.path(root, "R/utils_sim_scenarios.R"))

test_that("registry groups modules in group order, then priority", {
  ml <- ModuleLoader$new(file.path(root, "modules/_module_registry.yml"))
  mods <- ml$get_enabled_modules()
  groups <- vapply(mods, function(m) m$manifest$group, "")
  expect_equal(unique(groups), c("data_network", "ev_routing", "cav_risk", "av_simulation", "system"))
  for (m in mods) expect_true(file.exists(file.path(root, "modules", paste0(m$manifest$id, ".R"))), info = m$manifest$id)
  expect_equal(ml$tabname_for("route_map"), "route_map")
  expect_null(ml$tabname_for("nope"))
})

test_that("loader also reads the Atera v4 list-format registry", {
  f <- tempfile(fileext = ".yml")
  yaml::write_yaml(list(modules = list(
    list(id = "b_mod", name = "B", enabled = TRUE, menu = list(label = "B tab", icon = "cube", tabname = "btab")),
    list(id = "a_mod", name = "A", enabled = FALSE, menu = list(label = "A", icon = "x", tabname = "a")))), f)
  ml <- ModuleLoader$new(f)
  mods <- ml$get_enabled_modules()
  expect_equal(length(mods), 1)
  expect_equal(mods[[1]]$manifest$menu$tabname, "btab")
  expect_equal(mods[[1]]$manifest$group, "other")
})

test_that("environment variables override the config file", {
  withr_set <- function(k, v) { old <- Sys.getenv(k, NA); do.call(Sys.setenv, setNames(list(v), k)); old }
  old <- withr_set("ATERA_ISAAC_URL", "http://isaac.example:5000/")
  on.exit(if (is.na(old)) Sys.unsetenv("ATERA_ISAAC_URL") else Sys.setenv(ATERA_ISAAC_URL = old))
  cfg <- load_suite_config(file.path(root, "config/suite_config.yml"))
  expect_equal(cfg$isaac_flask_url, "http://isaac.example:5000")   # trailing slash removed
  expect_match(cfg$quest_server_url, "^https://")
})

demo <- function() {
  # Smallest scenario in the Isaac server's result shape.
  list(scenario_id = "Milton Keynes_Bletchley_fog_day_kia_niro_ev", route = "Milton Keynes to Bletchley",
       vehicle = "Kia Niro EV (2023-2025)", weather_condition = "fog", time_of_day = "day",
       av_readiness = "AMBER", av_score_mean = 6.1, quality_score = 0.74,
       vehicle_config = list(name = "Kia Niro EV", mass_kg = 1739, length_m = 4.42, width_m = 1.82, height_m = 1.57,
                             tire_mu_dry = 1.05, tire_mu_wet = 0.72, spring_k = 28000, damper_c = 2800, power_kw = 150),
       metadata = list(distance_km = 4.2, duration_min = 7),
       trajectories = list(
         list(lat = 52.04, lon = -0.76, speed_kmh = 40, speed_limit_kmh = 50, av_readiness_score = 6.0,
              av_readiness_status = "AMBER", road_type = "urban", camera = list(lane_visibility = 5, sign_confidence = 0.8),
              physics = list(speed_kmh = 40, linear_velocity_ms = list(11, 0, 0))),
         list(lat = 52.01, lon = -0.73, speed_kmh = 60, speed_limit_kmh = 90, av_readiness_score = 6.2,
              av_readiness_status = "AMBER", road_type = "a_road", camera = list(lane_visibility = 6, sign_confidence = 0.82),
              physics = list(speed_kmh = 60, linear_velocity_ms = list(16, 0, 0)))))
}

test_that("sim summaries, ids and trajectory tables", {
  s <- demo()
  sm <- sim_scenario_summary(s)
  expect_equal(sm$id, "milton_keynes_bletchley_fog_day_kia_niro_ev")
  expect_equal(sm$points, 2)
  expect_equal(unlist(sm$sensors), c("camera", "physics"))
  d <- sim_trajectory_df(s)
  expect_equal(nrow(d), 2)
  expect_true(all(c("km", "cam_lane_visibility", "phys_speed_kmh") %in% names(d)))
  expect_false("phys_linear_velocity_ms" %in% names(d))   # vector fields skipped
  expect_gt(d$km[2], 3)
})

test_that("vehicle config adapter fills the nested Metrics schema", {
  v <- adapt_vehicle_config(demo()$vehicle_config)
  expect_equal(v$mass_properties$curb_weight_kg, 1739)
  expect_equal(v$tire_friction$dynamic_friction_wet, 0.72)
  expect_equal(v$inertia_tensor$Ixx, 1739 * (1.57^2 + 4.42^2) / 12)
  expect_equal(fmt_int(1739.4), "1,739")
  expect_equal(fmt_int(NULL), "n/a")
})

test_that("store round-trips sim and EV documents and keeps them out of the CAV listing", {
  store <- tempfile("store"); old <- Sys.getenv("CAV_SCENARIO_STORE")
  Sys.setenv(CAV_SCENARIO_STORE = store); on.exit(Sys.setenv(CAV_SCENARIO_STORE = old))
  id <- publish_sim_scenario(demo())
  expect_equal(length(list_sim_scenarios()), 1)
  back <- load_published_sim_scenarios()[[1]]
  expect_equal(length(back$trajectories), 2)
  expect_equal(back$trajectories[[2]]$physics$linear_velocity_ms[[1]], 16)
  expect_equal(length(list_published_scenarios()), 0)
  expect_null(store_read_doc("sim", "../etc"))
  expect_true(store_delete_doc("sim", id))
  expect_equal(length(list_sim_scenarios()), 0)
})

test_that("Quest payloads share one shape for both kinds", {
  q <- quest_payload_sim(demo())
  expect_equal(q$kind, "sim"); expect_equal(length(q$points), 2); expect_equal(q$value_max, 10)
  london <- list(lat = 51.5074, lon = -0.1278, label = "London")
  cam <- list(lat = 52.2053, lon = 0.1218, label = "Cambridge")
  p <- ev_plan_route(london, cam, NULL, ev_vehicle("kia_niro"), make_geometry_fn("straight"))
  qe <- quest_payload_ev(ev_plan_to_doc(p))
  expect_equal(qe$kind, "ev"); expect_equal(qe$value_max, 100)
  expect_equal(vapply(qe$markers, `[[`, "", "type"), c("start", "end"))
})
