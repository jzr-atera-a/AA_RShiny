# Lab · Open tools: R helpers always; the real Python lab (SAPIENT, acoustic, Stone Soup fusion, terrain, flights,
# radar / RF) when Python with the lab packages is available.

grid_with_block <- function() {
  # 200 m x 200 m at 2 m, flat ground 10 m, a 15 m block at x 45..75, y -15..15
  n <- 101; g <- list(x0 = -100, y0 = -100, cell = 2, nx = n, ny = n)
  x <- g$x0 + (0:(n - 1)) * 2
  S <- matrix(10, n, n)
  S[abs(x) <= 15, x >= 45 & x <= 75] <- 25  # rows = y, cols = x
  g$surface <- S; g$ground <- NULL; g
}

test_that("terrain line of sight: blocked behind a building, clear above it and elsewhere", {
  g <- grid_with_block()
  expect_equal(terrain_interp(g, g$surface, 60, 0), 25)
  expect_equal(terrain_interp(g, g$surface, 0, 50), 10)
  expect_false(terrain_visible(g, 0, 0, 6, 95, 0, 10))
  expect_true(terrain_visible(g, 0, 0, 6, 95, 0, 60))
  expect_true(terrain_visible(g, 0, 0, 6, 0, 95, 10))
})

test_that("the twin's line of sight uses the LiDAR grid when one is saved, and stops when switched off", {
  old_dd <- DATA_DIR; DATA_DIR <<- tempfile("lab"); on.exit(DATA_DIR <<- old_dd)
  site <- site_demo; site$id <- "terrain_test"; site$walls <- list(); site$wings <- list()
  s <- list(x = 0, y = 0, height_m = 6)
  expect_true(line_of_sight(site, s, p2(95, 0), 10))
  g <- grid_with_block()
  j <- list(site_id = "terrain_test", x0 = g$x0, y0 = g$y0, cell_m = g$cell, nx = g$nx, ny = g$ny, surface = g$surface, ground = NULL, coverage = 1, attribution = "test")
  dir.create(dirname(terrain_path("terrain_test")), recursive = TRUE, showWarnings = FALSE)
  writeLines(jsonlite::toJSON(j, auto_unbox = TRUE, null = "null", digits = NA), terrain_path("terrain_test"))
  expect_false(line_of_sight(site, s, p2(95, 0), 10))
  expect_true(line_of_sight(site, s, p2(95, 0), 60))
  j$enabled <- FALSE; Sys.sleep(1.1)
  writeLines(jsonlite::toJSON(j, auto_unbox = TRUE, null = "null", digits = NA), terrain_path("terrain_test"))
  expect_true(line_of_sight(site, s, p2(95, 0), 10))
})

test_that("SAPIENT input from the demo hub has sensors with lat / lon, detections and alerts", {
  h <- HubState$new(list(demo_mode = TRUE, site_id = "demo_range_a", fixed_level = NULL)); h$site <- site_demo; h$start()
  for (i in 1:6) { h$demo$t0 <- h$demo$t0 - 30; h$pump() }
  inp <- sapient_input(h, 20)
  expect_equal(length(inp$sensors), nrow(site_demo$sensors))
  expect_true(all(vapply(inp$sensors, function(s) is.numeric(s$lat) && abs(s$lat - site_demo$origin$lat) < 0.01, TRUE)))
  expect_gt(length(inp$detections), 0)
  ac <- Filter(function(d) !is.null(d$azimuth_deg), inp$detections)
  for (d in ac) expect_true(d$azimuth_deg >= 0 && d$azimuth_deg < 360)
  expect_true(all(vapply(inp$detections, function(d) d$class %in% c("multirotor", "bird", "fixed_wing", "unknown"), TRUE)))
})

test_that("licences register: every row says whether commercial use is allowed, and nothing excluded is used", {
  d <- open_sources()
  expect_true(all(nzchar(d$licence)))
  expect_true(all(!d$commercial_ok[!is.na(d$commercial_ok)] == grepl("^Not used", d$use[!is.na(d$commercial_ok)])))
  expect_true(any(grepl("AGPL", d$licence)))
  expect_false(any(grepl("ESC-50|DADS|OpenSky", d$item[d$commercial_ok %in% TRUE])))
})

# ---- the real Python lab -------------------------------------------------------------

lab_ready <- function() {
  if (nzchar(Sys.getenv("AERAGUARD_SKIP_PYTHON_TESTS"))) return(FALSE)
  r <- tryCatch(lab_run("check", NULL, timeout = 120), error = function(e) list(ok = FALSE))
  isTRUE(r$ok) && length(r$missing) == 0
}

test_that("SAPIENT: real messages pass the harness rules and a test node accepts every registration", {
  old <- setwd(root); on.exit(setwd(old))
  skip_if_not(lab_ready(), "lab Python packages not available")
  old_dd <- DATA_DIR; DATA_DIR <<- tempfile("lab"); on.exit(DATA_DIR <<- old_dd, add = TRUE)
  h <- HubState$new(list(demo_mode = TRUE, site_id = "demo_range_a", fixed_level = NULL)); h$site <- site_demo; h$start()
  for (i in 1:6) { h$demo$t0 <- h$demo$t0 - 30; h$pump() }
  d <- lab_dir("sapient"); inp <- file.path(d, "input.json")
  writeLines(jsonlite::toJSON(sapient_input(h, 20), auto_unbox = TRUE, digits = NA, null = "null"), inp)
  r <- lab_run(c("sapient-run", "--input", shQuote(inp), "--out", shQuote(d), "--selftest"))
  expect_true(isTRUE(r$ok), info = r$error)
  expect_equal(r$problems, 0)
  expect_gt(r$messages, nrow(site_demo$sensors) * 2)
  regs <- r$sent[!is.na(r$sent$registration_accepted), ]
  expect_true(all(regs$registration_accepted))
  expect_true(all(vapply(r$test_node_log$problems, length, 0L) == 0))
  v <- lab_run(c("sapient-validate", "--file", shQuote(file.path(d, "sapient_messages.bin"))))
  expect_equal(v$messages, r$messages); expect_equal(v$problems, 0); expect_equal(v$trailing_bytes, 0)
})

test_that("acoustic lab: simulated clips, training with results by condition, classifying a clip, bearings", {
  old <- setwd(root); on.exit(setwd(old))
  skip_if_not(lab_ready(), "lab Python packages not available")
  d <- tempfile("ac")
  r <- lab_run(c("acoustic-dataset", "--out", shQuote(d), "--n", 40, "--seed", 3), timeout = 600)
  expect_true(isTRUE(r$ok), info = r$error); expect_equal(r$clips, 40)
  lab <- utils::read.csv(file.path(d, "labels.csv"))
  expect_setequal(unique(lab$label), c("drone", "no_drone"))
  expect_true(all(lab$background_db > 20 & lab$background_db < 80))
  m <- file.path(d, "m.joblib")
  t <- lab_run(c("acoustic-train", "--data", shQuote(d), "--model", shQuote(m)), timeout = 300)
  expect_true(isTRUE(t$ok), info = t$error)
  expect_true(all(c("background", "range", "snr", "all") %in% t$by_condition$group))
  c1 <- lab_run(c("acoustic-classify", "--model", shQuote(m), "--wav", shQuote(file.path(d, lab$file[1]))))
  expect_true(c1$max_p_drone >= 0 && c1$max_p_drone <= 1)
  ex <- tempfile(fileext = ".json")
  e <- lab_run(c("acoustic-example", "--out", shQuote(ex)), timeout = 300)
  expect_true(isTRUE(e$ok), info = e$error)
  j <- jsonlite::fromJSON(ex)
  err <- abs(((j$bearing$estimated - j$bearing$true) + 180) %% 360 - 180)
  expect_lt(stats::median(err), 10)   # UMA-16 bearing within 10 deg at 100 m in simulation
  expect_gt(j$drone_150m$snr_db, -30)
})

test_that("fusion lab (Stone Soup): runs on the site's sensors and scores the tracks", {
  old <- setwd(root); on.exit(setwd(old))
  skip_if_not(lab_ready(), "lab Python packages not available")
  site <- site_demo
  sj <- site_json_for_lab(site, tempfile(fileext = ".json")); out <- tempfile(fileext = ".json")
  r <- lab_run(c("fusion", "--site", shQuote(sj), "--out", shQuote(out), "--duration", 120, "--runs", 2), timeout = 300)
  expect_true(isTRUE(r$ok), info = r$error)
  j <- jsonlite::fromJSON(out)
  expect_equal(j$runs, 2)
  expect_true(all(c("drone_track_share", "false_tracks_per_hour", "tracks_started") %in% names(j$summary)))
  expect_true(all(j$pd_by_range$track_pd >= 0 & j$pd_by_range$track_pd <= 1))
  expect_equal(length(j$gospa_example), 120)
  # A layout with only the acoustic node cannot start tracks: refused with a clear reason.
  site$sensors <- site$sensors[site$sensors$type == "acoustic", ]
  if (nrow(site$sensors)) {
    sj2 <- site_json_for_lab(site, tempfile(fileext = ".json"))
    r2 <- lab_run(c("fusion", "--site", shQuote(sj2), "--out", shQuote(tempfile()), "--duration", 60, "--runs", 1))
    expect_false(isTRUE(r2$ok)); expect_match(r2$error, "camera or radar")
  }
})

test_that("terrain: a GeoTIFF in British National Grid becomes the site's grid and blocks the twin's line of sight", {
  old <- setwd(root); on.exit(setwd(old))
  skip_if_not(lab_ready(), "lab Python packages not available")
  old_dd <- DATA_DIR; DATA_DIR <<- tempfile("lab"); on.exit(DATA_DIR <<- old_dd, add = TRUE)
  site <- site_demo; site$walls <- list(); site$wings <- list()
  tif <- file.path(lab_dir("terrain"), "t.tif")
  expect_true(isTRUE(lab_run(c("terrain-test-tile", "--out", shQuote(tif), "--lat", site$origin$lat, "--lon", site$origin$lon))$ok))
  r <- lab_run(c("terrain-grid", "--dsm", shQuote(tif), "--lat", site$origin$lat, "--lon", site$origin$lon, "--site", site$id,
                 "--out", shQuote(terrain_path(site$id)), "--extent", 200, "--cell", 2))
  expect_true(isTRUE(r$ok), info = r$error); expect_equal(r$coverage, 1); expect_equal(r$surface_max, 25)
  s <- list(x = 0, y = 0, height_m = 6)
  expect_false(line_of_sight(site, s, p2(150, 0), 10))   # behind the 15 m block at x 45..75
  expect_true(line_of_sight(site, s, p2(150, 0), 80))
  expect_true(line_of_sight(site, s, p2(0, -150), 10))
})

test_that("flights: a simulated pattern and a PX4 log both become ground truth the console reads", {
  old <- setwd(root); on.exit(setwd(old))
  skip_if_not(lab_ready(), "lab Python packages not available")
  csv <- tempfile(fileext = ".csv")
  r <- lab_run(c("flight-sim", "--pattern", "ladder", "--lat", site_demo$origin$lat, "--lon", site_demo$origin$lon, "--out", shQuote(csv), "--seed", 2))
  expect_true(isTRUE(r$ok), info = r$error)
  d <- read_flight_log(csv, site_demo, "SIM")
  expect_equal(nrow(d), r$points); expect_true(all(!is.na(d$time))); expect_gt(max(d$alt_m), 80)
  ulg <- tempfile(fileext = ".ulg"); csv2 <- tempfile(fileext = ".csv")
  py <- ai_python(NULL)
  system2(py, c("-c", shQuote(sprintf("import sys; sys.path.insert(0,'python_backend/lab'); import flightlogs as F; F.make_test_ulog(%s, %f, %f)",
                                      deparse(ulg), site_demo$origin$lat, site_demo$origin$lon))))
  u <- lab_run(c("flight-ulog", "--ulg", shQuote(ulg), "--out", shQuote(csv2)))
  expect_true(isTRUE(u$ok), info = u$error); expect_equal(u$topic, "vehicle_global_position")
  d2 <- read_flight_log(csv2, site_demo, "PX4")
  expect_gt(nrow(d2), 50); expect_lt(abs(d2$x[1]), 1)
})

test_that("radar and RF labs train and report by condition", {
  old <- setwd(root); on.exit(setwd(old))
  skip_if_not(lab_ready(), "lab Python packages not available")
  r <- lab_run(c("radar-train", "--out", shQuote(tempfile(fileext = ".joblib")), "--n", 160))
  expect_true(isTRUE(r$ok), info = r$error); expect_gt(r$f1, 0.6)
  expect_true("snr" %in% r$by_condition$group)
  f <- lab_run(c("rf-train", "--out", shQuote(tempfile(fileext = ".joblib")), "--n", 120), timeout = 300)
  expect_true(isTRUE(f$ok), info = f$error); expect_true("kind" %in% f$by_condition$group)
})

test_that("lab tabs draw real results (fusion run, LiDAR grid, acoustic bearing study)", {
  old <- setwd(root); on.exit(setwd(old))
  skip_if_not(lab_ready(), "lab Python packages not available")
  skip_if_not(have_ui, "UI packages not installed")
  old_dd <- DATA_DIR; DATA_DIR <<- tempfile("labui"); on.exit(DATA_DIR <<- old_dd, add = TRUE)
  if (!exists("HUB")) suppressMessages(source("global.R"))
  for (f in c("fusion_lab", "terrain_lab", "acoustic_lab")) source(file.path("modules", paste0(f, ".R")))
  site <- HUB$site
  sj <- site_json_for_lab(site, tempfile(fileext = ".json"))
  expect_true(isTRUE(lab_run(c("fusion", "--site", shQuote(sj), "--out", shQuote(file.path(lab_dir("results"), "fusion_20270101_000000.json")), "--duration", 90, "--runs", 1))$ok))
  expect_true(isTRUE(lab_run(c("acoustic-bearing", "--out", shQuote(file.path(lab_dir("results"), "bearing_t.json")), "--n", 3), timeout = 300)$ok))
  tif <- file.path(lab_dir("terrain"), "t.tif")
  lab_run(c("terrain-test-tile", "--out", shQuote(tif), "--lat", site$origin$lat, "--lon", site$origin$lon))
  expect_true(isTRUE(lab_run(c("terrain-grid", "--dsm", shQuote(tif), "--lat", site$origin$lat, "--lon", site$origin$lon, "--site", site$id,
                               "--out", shQuote(terrain_path(site$id)), "--extent", 200, "--cell", 4))$ok))
  am <- create_api_manager(HUB, CONSOLE_CONFIG)
  shiny::testServer(fusion_lab_server, args = list(api_manager = am), {
    session$flushReact()
    expect_gt(nchar(output$map$src), 1000); expect_gt(nchar(output$pd$src), 1000)
    expect_match(as.character(output$summary$html), "Drone time tracked")
    expect_true(nchar(output$truths) > 0)
  })
  shiny::testServer(terrain_lab_server, args = list(api_manager = am), {
    session$flushReact()
    expect_gt(nchar(output$hmap$src), 1000)
    expect_match(as.character(output$grid_info$html), "Used in line of sight")
  })
  shiny::testServer(acoustic_lab_server, args = list(api_manager = am), {
    session$flushReact()
    expect_gt(nchar(output$bearing_plot$src), 1000)
    expect_match(output$bearing_table, "Median error")
  })
})
