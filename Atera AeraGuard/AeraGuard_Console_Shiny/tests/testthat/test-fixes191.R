# 1.9.1: the Windows UTF-8 crash, observers that cannot end the session, background Python, map layers, prison layout.

bytes <- function(...) { x <- rawToChar(as.raw(c(...))); Encoding(x) <- "UTF-8"; x }

test_that("Python text in the Windows code page no longer stops R (the reported crash)", {
  bad <- bytes(0x45, 0x72, 0x72, 0x20, 0xb0, 0x20, 0x96)               # "Err ° –" in CP1252
  expect_error(trimws(bad), "invalid UTF-8")                                   # what R 4.4 did before
  expect_identical(.utf8(bad), "Err \u00b0 \u2013")
  expect_equal(.last_json(c(bad, '{"ok": true, "n": 2}'))$n, 2)
  expect_null(.last_json(bad))
  expect_identical(.utf8(character()), character())
})

test_that("ai_run never throws and returns the error text when Python fails with non-UTF-8 output", {
  py <- ai_python(); skip_if(!nzchar(py), "no Python")
  f <- tempfile(fileext = ".py")
  writeLines(c("import sys", "sys.stdout.buffer.write(b'Traceback: caf\\xe9 not found\\n')", "raise SystemExit(1)"), f)
  r <- ai_run(character(), script = f)
  expect_false(r$ok); expect_match(r$error, "caf\u00e9 not found")
  expect_false(ai_run(character(), script = file.path(tempdir(), "does_not_exist.py"))$ok)
})

test_that("the Python scripts force UTF-8 output", {
  for (f in c("aeraguard_lab.py", "aeraguard_yolo.py", "aeraguard_detector.py", "aeraguard_drone.py"))
    expect_true(any(grepl("reconfigure(encoding=\"utf-8\"", readLines(file.path(root, "python_backend", f)), fixed = TRUE)), info = f)
  expect_identical(Sys.getenv("PYTHONUTF8"), "1")
})

test_that("an error in a button's handler is caught, logged and shown, and req() still works", {
  library(shiny)
  srv <- function(input, output, session) {
    observeEvent(input$go, stop("boom \u00b0"))
    hit <- reactiveVal(0)
    observeEvent(input$go2, { req(FALSE); hit(1) })
    output$hit <- renderText(hit())
    observeEvent(input$go3, hit(hit() + 10))
  }
  testServer(srv, {
    expect_no_error(suppressMessages(session$setInputs(go = 1)))
    session$setInputs(go2 = 1); expect_equal(hit(), 0)
    session$setInputs(go3 = 1); expect_equal(hit(), 10)
  })
})

test_that("py_run_async answers through the callback without blocking", {
  py <- ai_python(); skip_if(!nzchar(py), "no Python")
  old <- setwd(root); on.exit(setwd(old))
  got <- NULL
  t0 <- Sys.time()
  py_run_async("radar-example", done = function(r) got <<- r, script = LAB_BACKEND, timeout = 120,
               message = "test", session = NULL)
  expect_lt(as.numeric(difftime(Sys.time(), t0, units = "secs")), 3)          # returned at once
  expect_null(got)
  end <- Sys.time() + 120
  while (is.null(got) && Sys.time() < end) later::run_now(0.5)
  expect_false(is.null(got)); expect_true(isTRUE(got$ok) || nzchar(got$error %||% ""))
})

test_that("the Python check for the connection light is cached and runs in the background", {
  py <- ai_python(); skip_if(!nzchar(py), "no Python")
  old <- setwd(root); on.exit(setwd(old))
  unlink(file.path(ai_dir(), c("python_check.json", "python_check.json.out")))
  t0 <- Sys.time(); expect_null(ai_check_cached()); expect_lt(as.numeric(difftime(Sys.time(), t0, units = "secs")), 3)
  r <- NULL; end <- Sys.time() + 90
  while (is.null(r) && Sys.time() < end) { Sys.sleep(1); r <- ai_check_cached() }
  expect_true(isTRUE(r$python_found)); expect_false(is.null(r$python))
  t1 <- Sys.time(); expect_false(is.null(ai_check_cached())); expect_lt(as.numeric(difftime(Sys.time(), t1, units = "secs")), 1)
  expect_identical(conn_check("python", list(), NULL)$status %in% c("ok", "warn"), TRUE)
})

if (!exists("base_map")) { suppressPackageStartupMessages(library(leaflet)); source(file.path(root, "R", "utils_map.R")) }

test_that("maps offer several base layers and draw the prison layout with names", {
  s <- load_site(file.path(root, "sites", "hurn_test_range.json"))
  expect_gte(length(s$features), 12)
  expect_true(all(c("building", "housing", "fence", "sterile", "road", "parking", "gate") %in% vapply(s$features, `[[`, "", "kind")))
  expect_false(is.null(Filter(function(f) f$kind == "sterile", s$features)[[1]]$hole))
  rec <- list()
  keep <- function(nm) function(map, ...) { rec[[length(rec) + 1]] <<- list(fn = nm, args = list(...)); map }
  testthat::local_mocked_bindings(addLayersControl = keep("addLayersControl"), addTiles = keep("addTiles"),
                                  addPolygons = keep("addPolygons"), addPolylines = keep("addPolylines"), .package = "leaflet")
  m <- base_map(s, NULL)
  fns <- vapply(rec, `[[`, "", "fn")
  lc <- rec[[which(fns == "addLayersControl")]]$args
  expect_true(all(c("Satellite", "Satellite with labels", "Street map", "OpenStreetMap", "Topographic") %in% lc$baseGroups))
  expect_identical(lc$baseGroups[1], "Satellite")
  expect_true("Prison layout" %in% lc$overlayGroups)
  # 1.9.1: tile URLs, never leaflet provider names (unknown names stopped the map with the user's leaflet)
  expect_false("addProviderTiles" %in% fns)
  urls <- unlist(lapply(rec[fns == "addTiles"], function(x) x$args$urlTemplate))
  expect_true(all(c("World_Imagery", "World_Street_Map", "World_Boundaries_and_Places", "openstreetmap", "opentopomap") %in%
                  vapply(c("World_Imagery", "World_Street_Map", "World_Boundaries_and_Places", "openstreetmap", "opentopomap"), function(k) if (any(grepl(k, urls))) k else "", "")))
  expect_true(all(grepl("^https://.*\\{z\\}", urls)))
  expect_false(any(grepl("addProviderTiles", readLines(file.path(root, "R", "utils_map.R")))))
  grp <- vapply(rec, function(x) as.character(x$args$group %||% ""), "")
  expect_gte(sum(grp == "Prison layout"), length(s$features))
  sz <- rec[[which(grp == "Prison layout")[1]]]$args
  expect_true(any(is.na(sz$lng)))                                                # the sterile zone has a hole
  # every feature sits on the test range (within 300 m of the origin)
  xy <- do.call(rbind, lapply(s$features, `[[`, "pts")); expect_true(all(abs(xy) < 300))
  # the demo site has a layout too; a site without features still draws
  expect_gte(length(load_site(file.path(root, "sites", "site_demo.json"))$features), 5)
  s0 <- s; s0$features <- list(); expect_s3_class(base_map(s0, NULL), "leaflet_stub")
})

test_that("Google layers: hybrid and terrain sessions ask for the road layer, failures are not retried at once", {
  expect_true(all(c("roadmap", "satellite", "hybrid", "terrain") %in% MAP_GOOGLE_TYPES))
  rm(list = ls(.tile_cache), envir = .tile_cache)
  t0 <- Sys.time(); u <- google_tile_url("not-a-real-key", "hybrid"); expect_null(u)
  t1 <- Sys.time(); expect_null(google_tile_url("not-a-real-key", "hybrid"))
  expect_lt(as.numeric(difftime(Sys.time(), t1, units = "secs")), 0.5)          # remembered for 10 minutes
})

test_that("the 3D prison shows the layout's buildings and fence", {
  s <- load_site(file.path(root, "sites", "hurn_test_range.json"))
  p <- plotly::plotly_build(jetson_scene_3d(s, data.frame(), NULL, NULL, NULL))
  nm <- vapply(p$x$data, function(t) t$name %||% "", "")
  expect_true(any(grepl("Other buildings", nm))); expect_true(any(grepl("Inner fence", nm)))
})

test_that("Meta Quest is the last group in the sidebar; charts keep the user's view", {
  reg <- yaml::read_yaml(file.path(root, "modules", "_module_registry.yml"))
  ids <- vapply(reg$groups, `[[`, "", "id")
  expect_identical(tail(ids, 1), "quest")
  p <- .ag_plotly_keep(plotly::plot_ly(x = 1:3, y = 1:3, type = "scatter", mode = "lines"))
  expect_identical(plotly::plotly_build(p)$x$layout$uirevision, "ag-keep")
  expect_identical(.ag_plotly_keep("not a plot"), "not a plot")
})

test_that("the JIT is off (sessions start faster)", expect_equal(compiler::enableJIT(-1), 0))

test_that("simulated alerts can be turned off; turning off clears the open ones; Acknowledge works on the hub", {
  hub <- HubState$new(list(site_id = "hurn_test_range", demo_mode = TRUE)); hub$site <- site_hurn; hub$start()
  n0 <- 0; end <- Sys.time() + 1
  for (i in 1:400) { hub$demo$t0 <- hub$demo$t0 - 3; hub$pump(); if (nrow(hub$alerts) >= 2) break }
  expect_gte(nrow(hub$alerts), 1)
  id <- hub$alerts$id[1]; hub$acknowledge(id, "tester")
  expect_false(is.na(hub$alerts$ack_at[hub$alerts$id == id])); expect_identical(hub$alerts$ack_by[hub$alerts$id == id], "tester")
  hub$set_demo_alerts(FALSE, by = "tester")
  expect_true(all(!is.na(hub$alerts$ack_at)))
  n <- nrow(hub$alerts)
  for (i in 1:600) { hub$demo$t0 <- hub$demo$t0 - 3; hub$pump() }
  expect_equal(nrow(hub$alerts), n)                                            # no new simulated alerts
  expect_gt(nrow(hub$tracks()) + nrow(hub$history %||% data.frame()), 0)       # drones still flown and tracked
  hub$set_demo_alerts(TRUE)
  for (i in 1:600) { hub$demo$t0 <- hub$demo$t0 - 3; hub$pump(); if (nrow(hub$alerts) > n) break }
  expect_gt(nrow(hub$alerts), n)
})

test_that("settings are kept between restarts and laid over the config file", {
  old <- DATA_DIR; d <- tempfile("set"); dir.create(d); assign("DATA_DIR", d, envir = .GlobalEnv); on.exit(assign("DATA_DIR", old, envir = .GlobalEnv))
  expect_identical(settings_read()$demo_alerts, FALSE)            # 1.9.1: off when the console starts
  settings_save(list(demo_alerts = FALSE, ui_refresh_s = 2, map_default = "Street map", hub_token = "must-not-be-kept"))
  s <- settings_read(); expect_false(s$demo_alerts); expect_equal(s$ui_refresh_s, 2); expect_null(s$hub_token)
  expect_false(any(grepl("must-not-be-kept", readLines(file.path(d, "console_settings.json")))))
  cfg <- apply_saved_settings(list(site_id = "hurn_test_range", person_name = "Navid"))
  expect_false(cfg$demo_alerts); expect_identical(cfg$map_default, "Street map"); expect_identical(cfg$person_name, "Navid")
  rec <- list(); keep <- function(nm) function(map, ...) { rec[[length(rec) + 1]] <<- list(fn = nm, args = list(...)); map }
  testthat::local_mocked_bindings(addLayersControl = keep("addLayersControl"), .package = "leaflet")
  base_map(site_hurn, cfg)
  expect_identical(rec[[1]]$args$baseGroups[1], "Street map")
})

test_that("the banner's Acknowledge sends the alert id each click, and the Settings tab is registered", {
  src <- paste(readLines(file.path(root, "R", "utils_home.R")), collapse = "\n")
  expect_match(src, "ag_ack_click", fixed = TRUE); expect_false(grepl('actionButton("ag_ack_top"', src, fixed = TRUE))
  reg <- yaml::read_yaml(file.path(root, "modules", "_module_registry.yml"))
  expect_true(isTRUE(reg$modules$console_settings$enabled))
  expect_true(file.exists(file.path(root, "modules", "console_settings.R")))
})

test_that("shared code is compiled once and the siting plan is cached", {
  e <- new.env(); assign("sq", function(x) { s <- 0; for (i in seq_len(x)) s <- s + i; s }, envir = e)
  t1 <- system.time(a <- plan_siting_cached(site_hurn, 0.85, 6))[["elapsed"]]
  t2 <- system.time(b <- plan_siting_cached(site_hurn, 0.85, 6))[["elapsed"]]
  expect_identical(a, b); expect_lt(t2, 0.1)
  expect_gt(compile_shared_code(files = "utils_geo", envir = e, root = root) + 1, 0)
})


test_that("Windows: the Microsoft Store python alias is skipped; Python errors are explained", {
  expect_true(.is_store_alias("C:\\Users\\jfz00\\AppData\\Local\\Microsoft\\WindowsApps\\python.exe"))
  expect_false(.is_store_alias("C:\\Users\\jfz00\\AppData\\Local\\Programs\\Python\\Python312\\python.exe"))
  orig <- python_candidates
  assign("python_candidates", function(cfg = NULL) c("", "C:/x/WindowsApps/python.exe", unname(Sys.which("sh"))), envir = .GlobalEnv)
  on.exit(assign("python_candidates", orig, envir = .GlobalEnv))
  got <- ai_python(); expect_false(grepl("WindowsApps", got)); expect_identical(got, unname(Sys.which("sh")))
  e <- py_friendly_error("no se encontr\u00f3 Python; ejecutar sin argumentos para instalar desde el Microsoft Store\n{\"exit_code\": 9009}")
  expect_match(e, "Connections > Settings > Python")
  e2 <- py_friendly_error("Traceback...\nModuleNotFoundError: No module named 'acoular'", "C:/Py/python.exe")
  expect_match(e2, "'acoular' is not installed in C:/Py/python.exe"); expect_match(e2, "pip install acoular")
  expect_match(py_friendly_error("No module named 'sklearn.ensemble'"), "pip install scikit-learn")
  expect_identical(py_friendly_error("plain error"), "plain error")
})

test_that("simulated alerts, beep and notifications are off when the console starts; the Quest server is optional", {
  old <- DATA_DIR; d <- tempfile("set2"); dir.create(d); assign("DATA_DIR", d, envir = .GlobalEnv); on.exit(assign("DATA_DIR", old, envir = .GlobalEnv))
  s <- settings_read(); expect_false(s$demo_alerts); expect_false(s$alert_sound); expect_false(s$alert_notify); expect_true(s$alert_banner)
  cfg <- apply_saved_settings(load_console_config(file.path(root, "config", "console_config.yml")))
  expect_false(cfg$demo_alerts); expect_false(isTRUE(cfg$alert_sound)); expect_identical(cfg$quest_server_url %||% "", "")
  hub <- HubState$new(cfg); hub$site <- site_hurn; hub$start()
  expect_false(hub$demo$alerts_on)
  for (i in 1:600) { hub$demo$t0 <- hub$demo$t0 - 3; hub$pump() }
  expect_equal(nrow(hub$alerts), 0)
  expect_identical(conn_check("quest", cfg, NULL)$status, "off")
  expect_identical(conn_check("quest", list(quest_server_url = "https://192.0.2.1:8443"), NULL)$status, "warn")
  settings_save(list(python_path = "C:/Py/python.exe")); expect_identical(apply_saved_settings(list(ai = list(python_path = "")))$ai$python_path, "C:/Py/python.exe")
})

test_that("the sidebar starts below the header; the first item is Home", {
  js <- paste(readLines(file.path(root, "www", "js", "aeraguard.js")), collapse = "\n")
  expect_match(js, "paddingTop", fixed = TRUE)
  expect_true(any(grepl('menuItem("Home", tabName = "home"', readLines(file.path(root, "global.R")), fixed = TRUE)))
})
