# Jetson · Live: helpers, 3D scene, scorecard; and, when a Jetson node is running (AERAGUARD_TEST_JETSON_URL,
# AERAGUARD_TEST_JETSON_TOKEN), the real link: pinned HTTPS, live feed, ping timing, discovery, every Jetson tab.

test_that("addresses, fingerprints and the pong message", {
  expect_equal(jetson_base_url("wss://192.168.1.5:8444/live"), "https://192.168.1.5:8444")
  expect_equal(jetson_base_url("ws://10.0.0.2:8444/live"), "http://10.0.0.2:8444")
  expect_equal(jetson_live_url("10.0.0.2"), "wss://10.0.0.2:8444/live")
  expect_match(fp_short(strrep("ab", 32)), "^abab:abab:abab:abab")
  m <- parse_live_message('{"type":"pong","id":"p1","t":1767225600.25,"hub_time":"2026-01-01T00:00:00.500Z"}')
  expect_equal(m$type, "pong"); expect_equal(m$t, 1767225600.25); expect_equal(as.numeric(m$hub_time), 1767225600.5)
})

test_that("ping timing: round trip, clock offset and snapshot lag", {
  h <- HubState$new(list(hub_url = "wss://x/live", hub_token = "", site_id = "hurn_test_range", demo_mode = FALSE))
  h$mode <- "live"
  t0 <- as.numeric(Sys.time()) - 0.1                          # ping sent 100 ms ago
  h$handle(list(type = "pong", id = "p1", t = t0, hub_time = as.POSIXct(t0 + 0.05 + 2, origin = "1970-01-01", tz = "UTC")))   # hub clock 2 s ahead
  expect_equal(length(h$timing$rtt_ms), 1); expect_gt(h$timing$rtt_ms, 90)
  expect_lt(abs(h$timing$offset_s - 2), 0.05)
  snap <- parse_snapshot(list(seq = 1, level = 8, hub_time = iso_ms(Sys.time() + 2 - 0.03)))
  h$handle(snap)
  expect_equal(length(h$timing$snap_lag_ms), 1); expect_lt(abs(h$timing$snap_lag_ms - 30), 500)   # not ~2000: the offset was applied
})

test_that("site comparison finds moved sensors", {
  j <- jsonlite::fromJSON(file.path(root, "sites", "hurn_test_range.json"), simplifyVector = FALSE)
  same <- jetson_site_diff(site_hurn, j)
  expect_true(same$ok)
  j$sensors[[1]]$x <- j$sensors[[1]]$x + 5; j$sensors[[2]]$heading_deg <- 45
  d <- jetson_site_diff(site_hurn, j)
  expect_false(d$ok); expect_equal(sum(d$rows$Match == "NO"), 2)
})

test_that("the 3D scene draws the prison and the tracks", {
  skip_if_not_installed("plotly")
  hub <- HubState$new(list(site_id = "hurn_test_range", demo_mode = TRUE)); hub$site <- site_hurn; hub$start()
  for (i in 1:40) { hub$demo$t0 <- hub$demo$t0 - 5; hub$pump() }
  f <- jetson_scene_3d(site_hurn, hub$tracks(), hub$history, hub$detections, hub$snapshot$drop_zones, opts = list(camera = "top", extent = "zone"))
  b <- plotly::plotly_build(f)
  names <- vapply(b$x$data, function(t) t$name %||% "", "")
  expect_true(any(grepl("Perimeter wall", names))); expect_true(any(grepl("Wings", names))); expect_true(any(names == "Fields of view"))
  expect_true(any(names == "Sensors"))
  if (nrow(hub$tracks())) expect_true(any(names == "Live tracks"))
  wall <- b$x$data[[which(grepl("Perimeter wall", names))]]
  expect_equal(max(unlist(wall$z)), site_hurn$walls[[1]]$height_m)
  expect_equal(b$x$layout$scene$camera$eye$z, 1.6)
})

test_that("the scorecard judges the objectives from the Jetson's metrics", {
  hub <- HubState$new(list(hub_url = "wss://1.2.3.4:8444/live", hub_cert_sha256 = strrep("a", 64), site_id = "hurn_test_range"))
  hub$link <- "up"; hub$timing$rtt_ms <- c(20, 30, 40)
  m <- list(uptime_s = 3600, mode = "live",
            telemetry = list(capture_to_publish_ms_p95 = 120, capture_to_publish_ms_p50 = 80),
            tracking = list(max_drone_tracks_at_once = 2, drone_tracks_now = 1, multi_sensor_tracks = 1, short_drone_tracks_lt3s = 0),
            alerts = list(count = 2, high_priority = 1, predicted = 0, crossing_to_alert_s_max = 0.4),
            evidence = list(items = 5, recent = 5, recent_with_image = 5, alerts_with_evidence = 2),
            availability = list(all_sensors_ok_pct = 99.5))
  sc <- jetson_scorecard(m, list(list(id = "cam1", registered = TRUE, invalid_not_sent = 0)), hub, hub$settings)
  st <- setNames(sc$status, sc$id)
  expect_equal(unname(st[c("multi", "alert_time", "telemetry", "sapient", "secure", "uptime")]), rep("pass", 6))
  expect_equal(st[["two_sensor"]], "watch")                  # one of two alerts single-sensor
  expect_equal(st[["false_alarms"]], "not yet"); expect_equal(st[["install"]], "not yet")
  m$telemetry$capture_to_publish_ms_p95 <- 250
  expect_equal(jetson_scorecard(m, NULL, hub, hub$settings)$status[2:3], c("pass", "watch"))
  expect_equal(jetson_scorecard(NULL, NULL, hub, hub$settings)$status[1], "not yet")
})

# ---- live against a running Jetson node ----------------------------------------------------------

dt_text <- function(x) as.character(jsonlite::toJSON(x, auto_unbox = TRUE, force = TRUE))
jet_url <- Sys.getenv("AERAGUARD_TEST_JETSON_URL"); jet_tok <- Sys.getenv("AERAGUARD_TEST_JETSON_TOKEN")

test_that("live: pinned HTTPS, live feed, timing, discovery and every Jetson tab", {
  skip_if(!nzchar(jet_url) || !nzchar(jet_tok), "no Jetson node to test against (set AERAGUARD_TEST_JETSON_URL / _TOKEN)")
  skip_if_not_installed("websocket")
  u <- httr::parse_url(sub("^wss", "https", jet_url))
  p <- jetson_probe(u$hostname, as.integer(u$port))
  expect_true(p$aeraguard); expect_equal(nchar(p$cert$fingerprint), 64)
  st <- list(hub_url = jet_url, hub_token = jet_tok, hub_cert_sha256 = p$cert$fingerprint, site_id = "hurn_test_range", demo_mode = FALSE)
  jetson_forget_pins()
  h <- jetson_get(st, "/health"); expect_true(h$status %in% c("ok", "degraded")); expect_true("cam1" %in% names(h$health))
  m <- jetson_get(st, "/api/metrics"); expect_true(is.numeric(m$uptime_s))
  img <- jetson_get(st, "/api/camera/cam1.jpg", "raw"); expect_equal(as.integer(img[1:2]), c(0xFF, 0xD8))
  expect_true(jetson_site_diff(site_hurn, jetson_get(st, "/api/site"))$ok)
  expect_true(length(fetch_sapient_status(jet_url, jet_tok, settings = st)) >= 1)
  expect_error(jetson_get(utils::modifyList(st, list(hub_token = "wrong")), "/health"), "401")
  jetson_forget_pins()
  expect_error(jetson_get(utils::modifyList(st, list(hub_cert_sha256 = strrep("0", 64))), "/health"), "does not match")
  d <- jetson_discover(NULL, port = as.integer(u$port), seconds = 3, hosts = u$hostname)
  expect_true(d$ok); expect_true(any(vapply(d$nodes, function(n) isTRUE(n$aeraguard), TRUE)))

  hub <- HubState$new(st); hub$site <- site_hurn; hub$start()
  end <- Sys.time() + 35
  while (Sys.time() < end && (length(hub$timing$rtt_ms) < 2 || nrow(hub$tracks()) == 0)) later::run_now(0.2)
  expect_equal(hub$link, "up")
  expect_gte(length(hub$timing$rtt_ms), 1); expect_false(is.na(hub$timing$offset_s)); expect_gt(length(hub$timing$snap_lag_ms), 0)
  expect_gt(nrow(hub$history), 0)
  b <- plotly::plotly_build(jetson_scene_3d(site_hurn, hub$tracks(), hub$history, hub$detections, hub$snapshot$drop_zones))
  expect_true(any(vapply(b$x$data, function(t) identical(t$name, "Live tracks"), TRUE)) || nrow(hub$tracks()) == 0)
  sc <- jetson_scorecard(jetson_get(st, "/api/metrics"), jetson_get(st, "/api/sapient")$sensors, hub, st)
  expect_equal(sc$status[sc$id == "secure"], "pass"); expect_equal(sc$status[sc$id == "telemetry"], "pass")

  # testServer waits for pending later:: timers, and a live hub keeps a 5 s watchdog: stop it and hand the tabs a
  # timer-free copy of what the live link received.
  hub$mode <- "demo"; hub$stop(); for (i in 1:30) later::run_now(0.2)
  live <- HubState$new(st); live$site <- site_hurn
  for (k in c("snapshot", "history", "detections", "evidence", "alerts", "timing", "level")) live[[k]] <- hub[[k]]
  live$mode <- "live"; live$link <- "up"
  hub <- live
  skip_if_not(have_ui, "UI packages not installed")
  old <- setwd(root); on.exit(setwd(old))
  if (!exists("create_api_manager")) { Sys.setenv(AERAGUARD_DATA_DIR = tempfile("agtest")); suppressMessages(source("global.R")) }
  for (f in c("jetson_link", "jetson_scene", "jetson_cameras", "jetson_health", "jetson_objectives")) source(file.path("modules", paste0(f, ".R")))
  cfg <- utils::modifyList(CONSOLE_CONFIG, st)
  am <- create_api_manager(hub, cfg)
  shiny::testServer(jetson_cameras_server, args = list(api_manager = am), {
    session$setInputs(refresh = "0"); session$flushReact()
    html <- as.character(output$cams$html); expect_match(html, "data:image/jpeg;base64"); expect_match(html, "fps")
  })
  shiny::testServer(jetson_health_server, args = list(api_manager = am), {
    session$flushReact(); expect_match(as.character(output$kpis$html), "SoC temperature")
    expect_match(dt_text(output$sensors), "Detector fps")
  })
  shiny::testServer(jetson_objectives_server, args = list(api_manager = am), {
    session$flushReact(); expect_match(dt_text(output$card), "How measured"); expect_match(as.character(output$timing$html), "Clock offset")
  })
  shiny::testServer(jetson_link_server, args = list(api_manager = am), {
    session$flushReact(); expect_match(as.character(output$node$html), "Version"); expect_match(as.character(output$site_msg$html), "same site geometry")
  })
  shiny::testServer(jetson_scene_server, args = list(api_manager = am), {
    session$setInputs(refresh = "0", camera = "3d", extent = "prison", fov = TRUE, rays = TRUE, trails = TRUE, trail_s = 60, birds = TRUE,
                      labels = TRUE, wing_h = 12)
    expect_match(as.character(output$kpis$html), "Jetson"); expect_true(nchar(output$scene) > 1000)
  })
})

test_that("a console that joins the hub's chain part-way verifies what it received", {
  a <- chain_evidence(GENESIS_HASH, "E1", "2026-01-01T00:00:00.000Z", "T1", "cam1", "multirotor", 0.9, 50.8, -1.83)
  b <- chain_evidence(a$hash, "E2", "2026-01-01T00:00:01.000Z", "T1", "cam1", "multirotor", 0.9, 50.8, -1.83)
  c <- chain_evidence(b$hash, "E3", "2026-01-01T00:00:02.000Z", "T1", "cam1", "multirotor", 0.9, 50.8, -1.83)
  expect_false(verify_chain(list(b, c))$ok)                       # from genesis: looks broken
  r <- verify_received_chain(list(b, c)); expect_true(r$ok); expect_match(r$message, "started on the hub")
  c$confidence <- 0.1; expect_false(verify_received_chain(list(b, c))$ok)   # tampering still caught
  expect_true(verify_received_chain(list(a, b))$ok)
})
