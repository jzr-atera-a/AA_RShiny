# 1.8.0: the fusion hub tab (demo picture, checks, node table) and the "Needs revision" register.

test_that("demo fusion status lists every site sensor and the fused tracks", {
  hub <- HubState$new(list(site_id = "hurn_test_range", demo_mode = TRUE)); hub$site <- site_hurn; hub$start()
  for (i in 1:40) { hub$demo$t0 <- hub$demo$t0 - 5; hub$pump() }
  st <- fusion_status(hub)
  expect_true(st$ok); expect_equal(st$source, "demo")
  df <- fusion_nodes_df(st$value, site_hurn)
  expect_true("ext-RADAR-A1" %in% df$Sensor); df <- df[df$Sensor != "ext-RADAR-A1", ]          # 1.9.0: simulated commercial radar
  expect_setequal(df$Sensor, site_hurn$sensors$id)
  expect_true(all(df$Registered == "yes")); expect_true(all(df$Where == "site file"))
  ck <- fusion_checks(st$value, site_hurn)
  expect_true(ck$Pass[1]); expect_true(ck$Pass[2]); expect_true(ck$Pass[3])
  expect_equal(nrow(ck), 5)
})

test_that("checks name missing sensors, invalid messages and clock skew from a live /api/fusion", {
  v <- list(enabled = TRUE, listening = 14000, nodes = list(
      list(sensor = "cam1", type = "camera", registered = TRUE, status = "ok", counts = list(detection_report = 50, invalid = 0), clock_skew_s = 0.03),
      list(sensor = "ext-ACME", type = "acoustic", registered = TRUE, status = "ok", counts = list(detection_report = 9, invalid = 2),
           clock_skew_s = -0.8, location = list(lat = 50.8, lon = -1.83), problems = list("detection_report: bad class"))),
    tracks = list(list(id = "T1", class = "fixed_wing", sources = list("cam1", "ext-ACME"), confidence = 0.7, payload = TRUE),
                  list(id = "T2", class = "multirotor", sources = list("cam1"), confidence = 0.6, payload = FALSE)))
  ck <- fusion_checks(v, site_hurn)
  expect_match(ck$Result[1], "missing: cam2, acoustic1")
  expect_false(ck$Pass[2]); expect_false(ck$Pass[3]); expect_true(ck$Pass[4]); expect_true(ck$Pass[5])
  df <- fusion_nodes_df(v, site_hurn)
  expect_equal(df$Where[2], "50.80000, -1.83000 (its StatusReport)")
  expect_equal(df$`Clock skew`[2], "-0.80 s")
  expect_match(df$Problems[2], "bad class")
})

test_that("a camera node connected instead of the hub is called out", {
  hub <- HubState$new(list(hub_url = "wss://1.2.3.4:8444/live", site_id = "hurn_test_range")); hub$site <- site_hurn
  hub$mode <- "live"; hub$link <- "up"
  real <- jetson_try; on.exit(assign("jetson_try", real, envir = globalenv()))
  assign("jetson_try", function(...) list(ok = TRUE, value = list(enabled = FALSE)), envir = globalenv())
  st <- fusion_status(hub)
  expect_false(st$ok); expect_match(st$error, "camera node, not the fusion hub")
})

test_that("every revision item has an owner and a done-when, and the label renders", {
  df <- revision_items_df()
  expect_true(all(nzchar(df$Owner))); expect_true(all(nzchar(df$`Done when`)))
  expect_setequal(unique(df$Gap), 1:10)
  library(shiny)
  html <- as.character(revision_note("isaac_wording"))
  expect_match(html, "NEEDS REVISION"); expect_match(html, "Isaac Sim")
  expect_match(as.character(revision_note(text = "x", owner = "y")), "Owner: y")
})

fu_url <- Sys.getenv("AERAGUARD_TEST_FUSION_URL"); fu_tok <- Sys.getenv("AERAGUARD_TEST_FUSION_TOKEN")

test_that("live: the console on a real fusion hub fed by two simulated camera nodes over SAPIENT", {
  skip_if(!nzchar(fu_url) || !nzchar(fu_tok), "no fusion hub to test against (set AERAGUARD_TEST_FUSION_URL / _TOKEN)")
  skip_if_not_installed("websocket")
  u <- httr::parse_url(sub("^wss", "https", fu_url))
  p <- jetson_probe(u$hostname, as.integer(u$port)); expect_true(p$aeraguard)
  st <- list(hub_url = fu_url, hub_token = fu_tok, hub_cert_sha256 = p$cert$fingerprint, site_id = "hurn_test_range", demo_mode = FALSE)
  jetson_forget_pins()
  hub <- HubState$new(st); hub$site <- site_hurn; hub$start()
  end <- Sys.time() + 60
  ok <- FALSE
  while (Sys.time() < end && !ok) {
    later::run_now(0.3)
    if (identical(hub$link, "up")) {
      s <- fusion_status(hub)
      ok <- isTRUE(s$ok) && sum(vapply(s$value$nodes, function(n) isTRUE(n$registered), TRUE)) >= 2 && nrow(hub$tracks()) > 0
    }
  }
  s <- fusion_status(hub)
  expect_true(s$ok); expect_equal(s$source, "live")
  df <- fusion_nodes_df(s$value, site_hurn)
  expect_true(all(c("cam1", "cam2") %in% df$Sensor[df$Registered == "yes"]))
  expect_true(all(df$Invalid == 0))
  expect_gt(sum(df$Detections), 0)
  expect_gt(nrow(hub$tracks()), 0)                      # fused tracks reach the console through the live feed
  ck <- fusion_checks(s$value, site_hurn); expect_true(ck$Pass[2])
  h <- jetson_get(st, "/health"); expect_equal(h$mode, "fusion")
  # 1.9.0: a SAPIENT Task through the hub, answered by the camera node with a TaskAck
  hub$settings <- st
  a <- fusion_send_task(hub, "cam1", "detection_threshold:high"); expect_true(a$ok); expect_false(a$simulated)
  b <- fusion_send_task(hub, "cam1", "mode:Turbo"); expect_true(b$ok)
  got <- NULL; end <- Sys.time() + 15
  while (Sys.time() < end && length(got) < 2) {
    Sys.sleep(0.5); v <- jetson_get(st, "/api/fusion")
    n <- Filter(function(x) identical(x$sensor, "cam1"), v$nodes)[[1]]
    got <- Filter(function(k) k$task_id %in% c(a$task_id, b$task_id), n$task_acks %||% list())
  }
  stt <- setNames(vapply(got, function(k) k$status, ""), vapply(got, function(k) k$task_id, ""))
  expect_equal(unname(stt[a$task_id]), "accepted"); expect_equal(unname(stt[b$task_id]), "rejected")
  # 1.9.0: the simulated commercial radar registers at the hub with its own location
  py <- ai_python()
  if (nzchar(py)) {
    old <- setwd(root); on.exit(setwd(old), add = TRUE)
    system2(py, c(LAB_BACKEND, "radar-sim", "--host", u$hostname, "--port", Sys.getenv("AERAGUARD_TEST_FUSION_SAPIENT_PORT", "14000"), "--seconds", "12"),
            wait = FALSE, stdout = FALSE, stderr = FALSE)
    rn <- NULL; end <- Sys.time() + 20
    while (Sys.time() < end && is.null(rn)) { Sys.sleep(1); v <- jetson_get(st, "/api/fusion")
      r <- Filter(function(x) identical(x$sensor, "ext-RADAR-A1") && isTRUE(x$registered) && as.integer(x$counts$detection_report %||% 0) > 5, v$nodes)
      if (length(r)) rn <- r[[1]] }
    expect_false(is.null(rn)); if (!is.null(rn)) { expect_equal(rn$type, "radar"); expect_false(is.null(rn$location$lat)); expect_equal(as.integer(rn$counts$invalid), 0L) }
  }
  hub$mode <- "demo"; hub$stop(); for (i in 1:20) later::run_now(0.2)
})
