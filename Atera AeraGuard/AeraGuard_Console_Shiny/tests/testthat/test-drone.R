# Test flights: the detection check, the demo hub sensing an external target, flight logs as ground truth; and the
# real controller (python_backend/aeraguard_drone.py) started from R and flown in its simulator.

test_that("detection check: seen, missed, range bands, error, wall crossing", {
  site <- site_demo
  w <- site$walls[[1]]$pts; c <- colMeans(w)
  tt <- 1767225600 + 0:59
  truth <- data.frame(time = tt, x = seq(c[1] - 200, c[1], length.out = 60), y = rep(c[2], 60), alt = 15)
  # tracks only in the second half, 3 m off
  k <- 31:60
  hist <- data.frame(time = tt[k] + 0.2, track_id = "T1", x = truth$x[k] + 3, y = truth$y[k], alt_m = 15, cls = "multirotor", confidence = 0.9,
                     sources = "cam1", stringsAsFactors = FALSE)
  e <- drone_detection_eval(site, truth, hist, max_dist_m = 10, max_dt_s = 1)
  expect_equal(e$summary$samples, 60)
  expect_equal(sum(e$points$detected), 30)
  expect_equal(e$summary$pd, 0.5)
  expect_equal(e$summary$error_median_m, 3, tolerance = 1e-6)
  expect_equal(e$summary$drone_class_share, 1)
  expect_equal(e$summary$tracks, 1)
  expect_equal(e$summary$first_detection_s, 30)
  expect_true(e$summary$crossed_wall)
  expect_equal(sum(e$by_band$samples), 60)
  # nothing seen
  e0 <- drone_detection_eval(site, truth, hist[0, ], 10, 1)
  expect_equal(e0$summary$pd, 0); expect_true(is.na(e0$summary$error_median_m))
  # the drone's own uncertainty widens the gate
  far <- hist; far$x <- far$x + 12
  expect_equal(drone_detection_eval(site, truth, far, 10, 1)$summary$pd, 0)
  expect_equal(drone_detection_eval(site, truth, far, 10, 1, sigma_m = 6)$summary$pd, 0.5)
})

test_that("the demo hub senses an external target and drops it when it stops", {
  msgs <- list()
  d <- DemoHub$new(site_demo, seed = 5, on_message = function(m) msgs[[length(msgs) + 1]] <<- m)
  d$sorties_on <- FALSE
  w <- site_demo$walls[[1]]$pts; c <- colMeans(w)
  for (i in 1:600) {                    # 60 s flying straight in over the wall
    pos <- p2(c[1] - 150 + i * 0.25, c[2])
    d$set_external("TESTDRONE", pos, 20, 90, 2.5)
    d$tick(0.1)
  }
  types <- vapply(msgs, `[[`, "", "type")
  snaps <- msgs[types == "snapshot"]
  seen <- vapply(snaps, function(m) nrow(m$tracks) > 0, TRUE)
  expect_true(any(seen))
  expect_gt(length(msgs[types == "alert"]), 0)
  for (i in 1:60) d$tick(0.1)           # 6 s with no update: gone
  expect_false(any(vapply(d$.__enclos_env__$private$objs, function(o) identical(o$id, "TESTDRONE"), TRUE)))
})

test_that("a saved flight becomes ground truth", {
  f <- tempfile(fileext = ".csv")
  utils::write.csv(data.frame(time = c("2027-02-03T10:00:00.0Z", "2027-02-03T10:00:00.2Z", "2027-02-03T10:00:00.4Z"), lat = 50.8, lon = -1.83,
                              alt = c(0.2, 5, 6), x = c(0, 1, 2), y = c(-120, -119, -118), heading = 0, speed = 1, battery = 90,
                              mode = c("taking_off", "mission", "mission"), cross_track = 0, sigma_m = 0.5, rc = "0 0 0 0"), f, row.names = FALSE)
  t <- drone_flight_truth(f, site_hurn)
  expect_equal(nrow(t), 2); expect_equal(names(t), c("object_id", "time", "x", "y", "alt_m"))
  h <- HubState$new(list(demo_mode = TRUE, site_id = "hurn_test_range", fixed_level = NULL))
  DRONE$truth_added <- character()
  expect_true(drone_add_truth(h, f)); expect_false(drone_add_truth(h, f))
  expect_equal(nrow(h$extra_truth), 2)
})

test_that("the controller runs from R: connect the simulator, plan, fly, return, land", {
  py <- Sys.getenv("AERAGUARD_PYTHON", Sys.which("python3"))
  skip_if(!nzchar(py), "no Python")
  skip_if_not_installed("processx")
  old <- DATA_DIR; assign("DATA_DIR", tempfile("dd"), envir = globalenv()); on.exit({ try(drone_stop(), silent = TRUE); assign("DATA_DIR", old, envir = globalenv()) })
  r <- drone_start(list(ai = list(python_path = py)), site_hurn)
  expect_true(r$ok)
  expect_error(httr::content(httr::GET(sprintf("http://127.0.0.1:%s/status", DRONE$port))), NA)
  expect_equal(httr::status_code(httr::GET(sprintf("http://127.0.0.1:%s/status", DRONE$port))), 401)   # no token, no answer
  cfg <- drone_api("/config", list(launch_x = 0, launch_y = -125, radius_m = 300, rc_full_ms = 2))
  expect_equal(cfg$radius_m, 300)
  st <- drone_api("/connect", list(kind = "sim"), timeout = 20)
  expect_equal(st$mode, "connected"); expect_equal(st$kind, "sim")
  bad <- drone_try("/plan", list(kind = "radial", alt = 8, far_m = 900, near_m = 10, bearing_deg = 180))
  expect_true(bad$ok); expect_false(isTRUE(bad$value$ok))                 # outside the geofence: refused
  p <- drone_api("/plan", list(kind = "figure8", alt = 8, speed_ms = 2, radius_m = 8), timeout = 30)
  expect_true(isTRUE(p$ok)); expect_gt(p$summary$length_m, 50); expect_gt(length(p$geo), 10)
  expect_true(drone_api("/preflight", list())$ok)
  drone_api("/takeoff", list(who = "test"), timeout = 30)
  t0 <- Sys.time()
  while (drone_api("/status")$mode != "hover" && difftime(Sys.time(), t0, units = "secs") < 20) Sys.sleep(0.3)
  expect_equal(drone_api("/status")$mode, "hover")
  expect_error(drone_api("/plan", list(kind = "figure8", alt = 8)), NA)
  expect_true(drone_try("/mission/start", list())$ok)
  Sys.sleep(8)
  st <- drone_api("/status")
  expect_equal(st$mode, "mission"); expect_gt(st$mission$progress, 0)
  expect_lt(abs(st$position$x - st$sim_truth$x) + abs(st$position$y - st$sim_truth$y), 6)
  # the demo hub sees it
  h <- HubState$new(list(demo_mode = TRUE, site_id = "hurn_test_range", fixed_level = NULL)); h$site <- site_hurn; h$start()
  expect_true(drone_relay(h, st))
  expect_error(drone_stop(), "land it first")
  drone_api("/rtl", list())
  t0 <- Sys.time()
  while (!(drone_api("/status")$mode %in% c("connected", "landed")) && difftime(Sys.time(), t0, units = "secs") < 90) Sys.sleep(0.5)
  st <- drone_api("/status")
  expect_true(st$mode %in% c("connected", "landed"))
  expect_gt(length(st$saved), 0)
  csv <- unlist(st$saved)[1]
  expect_true(file.exists(csv))
  expect_equal(names(utils::read.csv(csv))[1:4], c("time", "lat", "lon", "alt"))
  tr <- drone_rows_df(drone_api("/track?seconds=600")$rows)
  expect_gt(nrow(tr), 20)
})

test_that("1.8.0: two drones from R: add d2, both connect, a pair plan is checked, each relays as its own target", {
  py <- Sys.getenv("AERAGUARD_PYTHON", Sys.which("python3"))
  skip_if(!nzchar(py), "no Python"); skip_if_not_installed("processx")
  hub <- HubState$new(list(site_id = "hurn_test_range", demo_mode = TRUE)); hub$site <- site_hurn; hub$start()
  old <- DATA_DIR; assign("DATA_DIR", tempfile("dd2"), envir = globalenv()); on.exit({ try(drone_stop(), silent = TRUE); assign("DATA_DIR", old, envir = globalenv()) })
  r <- drone_start(list(ai = list(python_path = py)), site_hurn); expect_true(r$ok)
  expect_true(drone_try("/config", list(launch_x = 0, launch_y = -125, radius_m = 330))$ok)
  a <- drone_try("/fleet/add", list()); expect_true(a$ok); expect_setequal(names(a$value$drones), c("d1", "d2"))
  for (d in c("d1", "d2")) {
    c1 <- drone_try("/connect", c(list(kind = "sim"), if (d != "d1") list(drone = d)), timeout = 20)
    expect_true(c1$ok); expect_equal(c1$value$drone, d)
  }
  expect_equal(drone_try(drone_path_for("/status", "d2"))$value$drone, "d2")
  p <- drone_try("/fleet/pair_plan", list(kind = "pair_orbit", alt = 10, alt_step_m = 8, radius_m = 20), timeout = 30)
  expect_true(p$ok); expect_true(isTRUE(p$value$ok)); expect_gte(p$value$separation$min_3d_m, 8)
  bad <- drone_try("/fleet/pair_plan", list(kind = "pair_trail", alt = 10, alt_step_m = 0, delay_s = 0), timeout = 30)
  expect_false(isTRUE(bad$value$ok))
  expect_equal(drone_target_id(list(drone = "d2")), "TESTDRONE-D2"); expect_equal(drone_target_id(list()), "TESTDRONE")
  expect_true(drone_relay(hub, list(drone = "d2", mode = "mission", position = list(x = 0, y = -150, alt = 12, heading = 0, speed = 3))))
  expect_true(drone_relay(hub, list(drone = "d1", mode = "mission", position = list(x = 5, y = -160, alt = 20, heading = 0, speed = 3))))
  ids <- vapply(hub$demo$.__enclos_env__$private$objs, function(o) o$id, "")
  expect_true(all(c("TESTDRONE", "TESTDRONE-D2") %in% ids))
  for (d in c("d1", "d2")) drone_try("/disconnect", c(list(), if (d != "d1") list(drone = d)))
})
