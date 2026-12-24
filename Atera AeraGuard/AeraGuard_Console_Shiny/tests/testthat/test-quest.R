# Meta Quest · 3D: the scene, live and dashboard files, and the headset server (HTTPS, token, static files only).

demo_hub_running <- function() {
  h <- HubState$new(list(demo_mode = TRUE, site_id = "hurn_test_range", fixed_level = NULL)); h$site <- site_hurn; h$start()
  w0 <- as.numeric(Sys.time()); for (k in 1:90) { h$demo$pump(w0 + k); h$pump() }
  h
}

test_that("the scene carries every map layer, in site metres", {
  h <- demo_hub_running()
  ctx <- quest_context(h, NULL, slow = TRUE)
  sc <- quest_scene(h$site, quest_opts(), list(launch_x = 0, launch_y = -125, radius_m = 150, ceiling_m = 30,
                                              no_fly = list(list(name = "wing", top_m = 17, points = list(c(0, 0), c(10, 0), c(10, 10))))),
                    list(ok = TRUE, pattern = "figure8", summary = list(length_m = 200),
                         samples = lapply(0:50, function(i) list(t = i, x = i, y = -125 + i, alt = 10))),
                    NULL, NULL, ctx$metrics, NULL, ctx$coverage)
  expect_equal(sc$schema, "aeraguard.quest_scene.v1")
  expect_equal(length(sc$walls), length(site_hurn$walls))
  expect_equal(length(sc$sensors), nrow(site_hurn$sensors))
  expect_setequal(vapply(sc$layers, `[[`, "", "id"), QUEST_LAYERS$id)
  expect_true(all(c("coverage", "detected", "missed", "false") %in% names(sc$heat)))
  expect_gt(length(sc$heat$coverage$cells), 50)
  expect_equal(sc$drone$geofence_m, 150); expect_equal(sc$drone$no_fly[[1]]$top, 17)
  expect_equal(length(sc$plan$samples), 51); expect_equal(sc$plan$samples[[51]], c(50, 50, -75, 10))
  expect_gte(sc$site$radius_m, 150)
  # same input, same version; a change gives a new version
  sc2 <- quest_scene(h$site, quest_opts(), NULL, NULL, NULL, NULL, NULL, NULL, NULL)
  sc3 <- quest_scene(h$site, quest_opts(), NULL, NULL, NULL, NULL, NULL, NULL, NULL)
  expect_identical(sc2$version, sc3$version); expect_false(identical(sc$version, sc2$version))
  # terrain is thinned for the headset
  g <- list(x0 = -200, y0 = -200, cell = 2, surface = matrix(runif(200 * 200, 10, 20), 200, 200), attribution = "test")
  st <- quest_scene(h$site, quest_opts(), terrain = g)$terrain
  expect_lte(st$nx, 91); expect_equal(length(st$z), st$nx * st$ny); expect_gte(min(st$z), 0)
})

test_that("live file: tracks, trails, bearings, alerts and the test drone", {
  h <- demo_hub_running()
  lv <- quest_live(h, now = as.POSIXct(as.numeric(Sys.time()) + 90, origin = "1970-01-01"))
  expect_equal(lv$schema, "aeraguard.quest_live.v1")
  expect_true(lv$hub$demo)
  expect_gt(length(lv$tracks) + length(lv$trails), 0)
  st <- list(mode = "mission", kind = "sim", position = list(x = 5, y = -100, alt = 12, heading = 90, speed = 2, sigma_m = 1.2),
             state = list(bat = 80), mission = list(progress = 40))
  tr <- data.frame(x = 1:5, y = -100, alt = 12)
  lv <- quest_live(h, st, tr)
  expect_equal(lv$drone$alt, 12); expect_true(lv$drone$sim); expect_true(lv$drone$flying); expect_equal(length(lv$drone$trail), 5)
  expect_null(quest_live(h, list(.error = "down"))$drone)
})

test_that("every dashboard builds, with and without data", {
  h <- demo_hub_running()
  empty <- quest_panels(quest_default_opts()$panels, h, NULL, list())
  expect_equal(length(empty$panels), nrow(QUEST_PANELS))
  expect_equal(unlist(empty$selected), quest_default_opts()$panels)
  for (p in empty$panels) {
    expect_true(!is.null(p$title) && nzchar(p$title), info = p$id)
    expect_true(any(c("kpis", "items", "rows", "bars", "series") %in% names(p)), info = p$id)
    expect_false(identical(p$items[[1]]$text, "Not available"), info = p$id)
  }
  ctx <- quest_context(h, NULL, slow = TRUE)
  e <- drone_detection_eval(site_hurn, data.frame(time = 1:20 + 1767225600, x = 1:20, y = -100, alt = 10), h$history[0, ], 10, 1)
  ctx$detection <- e
  ctx$drone_status <- list(mode = "hover", kind = "sim", position = list(alt = 10, speed = 0), state = list(bat = 22), mission = list())
  ctx$plan <- list(ok = FALSE, pattern = "orbit", problems = list("outside the geofence"), warnings = list(),
                   summary = list(length_m = 900, duration_s = 400, battery_used_pct = 60, battery_end_pct = 40, reserve_pct = 30, max_range_m = 200, max_alt_m = 20))
  full <- quest_panels(c("drone", "plan", "detection", "objectives", "milestones", "sensors", "nonsense"), h, NULL, ctx)
  byid <- setNames(full$panels, vapply(full$panels, `[[`, "", "id"))
  expect_equal(unlist(full$selected), c("drone", "plan", "detection", "objectives", "milestones", "sensors"))
  expect_equal(byid$drone$kpis[[2]]$tone, "error")                       # 22 % battery
  expect_equal(byid$plan$tone, "error"); expect_equal(byid$plan$items[[1]]$text, "outside the geofence")
  expect_equal(byid$detection$kpis[[1]]$value, "0 %")
  expect_equal(length(byid$objectives$rows), nrow(JETSON_OBJECTIVES))
  expect_equal(length(byid$milestones$rows), 4)
  expect_equal(length(byid$sensors$rows), nrow(site_hurn$sensors))
  expect_lte(length(quest_panels(QUEST_PANELS$id, h, NULL, ctx)$selected), QUEST_MAX_PANELS)
})

test_that("the headset server: HTTPS, token on data, static files only", {
  py <- Sys.getenv("AERAGUARD_PYTHON", Sys.which("python3"))
  skip_if(!nzchar(py), "no Python"); skip_if_not_installed("processx")
  old <- DATA_DIR; assign("DATA_DIR", tempfile("qd"), envir = globalenv())
  on.exit({ quest_stop(); assign("DATA_DIR", old, envir = globalenv()) })
  h <- demo_hub_running()
  QUEST$opts <- NULL
  quest_refresh(h, NULL, c("live", "panels", "scene"))
  expect_true(all(file.exists(file.path(DATA_DIR, "quest", c("scene.json", "live.json", "panels.json")))))
  port <- if (requireNamespace("httpuv", quietly = TRUE)) httpuv::randomPort(30000, 40000) else 18450L
  r <- quest_start(list(ai = list(python_path = py)), port)
  if (!isTRUE(r$ok) && grepl("certificate", r$error %||% "")) skip(r$error)
  expect_true(r$ok); expect_equal(nchar(r$fingerprint), 64)
  expect_true(file.exists(file.path(DATA_DIR, "quest", "certs", "quest_cert.pem")))
  u <- function(p) sprintf("https://127.0.0.1:%s%s", port, p)
  get <- function(p, tok = NULL) httr::GET(u(p), if (!is.null(tok)) httr::add_headers(`X-Quest-Token` = tok),
                                            httr::config(ssl_verifypeer = FALSE, ssl_verifyhost = FALSE), httr::timeout(5))
  expect_equal(httr::status_code(get("/health")), 200)
  expect_equal(httr::status_code(get("/api/scene")), 401)
  expect_equal(httr::status_code(get("/api/scene", "wrong-token-wrong-token")), 401)
  ok <- get("/api/scene", QUEST$token)
  expect_equal(httr::status_code(ok), 200)
  expect_equal(jsonlite::fromJSON(httr::content(ok, "text", encoding = "UTF-8"))$schema, "aeraguard.quest_scene.v1")
  expect_equal(httr::status_code(get("/api/panels", QUEST$token)), 200)
  pg <- get("/quest/")
  expect_equal(httr::status_code(pg), 200); expect_match(httr::content(pg, "text", encoding = "UTF-8"), "importmap")
  js <- get("/quest/vendor/three.module.min.js")
  expect_equal(httr::status_code(js), 200); expect_match(httr::headers(js)$`content-type`, "javascript")
  expect_equal(httr::status_code(get("/quest/../../python_backend/quest_server.py")), 404)
  expect_equal(httr::status_code(get("/quest/%2e%2e/%2e%2e/R/utils_quest.R")), 404)
  expect_equal(httr::status_code(get("/quest/../quest/../../data/quest/token")), 404)
  expect_equal(httr::status_code(httr::POST(u("/api/scene"), httr::config(ssl_verifypeer = FALSE, ssl_verifyhost = FALSE))), 405)
  st <- quest_stats(); expect_true(st$ok); expect_gte(st$requests$scene, 1)
  expect_match(quest_urls()[1], sprintf(":%s/quest/#k=%s$", port, QUEST$token))
  # the certificate names this computer's addresses
  expect_true(length(QUEST$addresses) >= 1)
})
