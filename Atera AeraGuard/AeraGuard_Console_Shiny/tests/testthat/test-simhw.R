# 1.9.0: simulated hardware data, the hardware legend, store encryption, tasking, harness emulation, motion lab.

test_that("every HW item has text, a tab and a replacement; the legend renders both states", {
  library(shiny)
  d <- hw_items_df()
  expect_equal(nrow(d), length(HW_ITEMS)); expect_gte(nrow(d), 15)
  expect_false(anyDuplicated(d$id) > 0); expect_true(all(nzchar(d$`Simulated now`)) && all(nzchar(d$`Replace with`)) && all(nzchar(d$Tab)))
  expect_false(any(d$id %in% revision_items_df()$id))
  h <- as.character(hw_note("hw_radar")); expect_match(h, "SIMULATED"); expect_match(h, "REPLACE WITH HARDWARE DATA"); expect_match(h, "Replace with:")
  expect_match(as.character(hw_note("hw_radar", live = TRUE)), "ag-hw-live"); expect_match(as.character(hw_note("hw_radar", live = TRUE)), "HARDWARE DATA")
})

test_that("every hw_note id used in the modules exists, and every HW item is shown somewhere", {
  src <- unlist(lapply(list.files(file.path(root, "modules"), "\\.R$", full.names = TRUE), readLines))
  used <- unique(regmatches(src, regexpr('hw_note\\("hw_[a-z_]+"', src)))
  used <- gsub('hw_note\\("|"', "", used)
  expect_true(all(used %in% hw_items_df()$id), info = paste(setdiff(used, hw_items_df()$id), collapse = ", "))
  expect_true(all(hw_items_df()$id %in% used), info = paste(setdiff(hw_items_df()$id, used), collapse = ", "))
})

test_that("simulated records are marked and plausible", {
  p <- sim_precompliance(); expect_true(all(p$Source == SIM_SOURCE)); expect_setequal(unique(p$Area), c("EMC pre-scan", "IP66", "Electrical safety"))
  i <- sim_install(); expect_equal(nrow(i), length(SIM_INSTALL_STEPS)); expect_true(tail(i$`Cumulative (h)`, 1) > 5 && tail(i$`Cumulative (h)`, 1) < 12)
  t <- sim_test_days(); expect_true(all(vapply(t, function(x) identical(x$by, SIM_SOURCE), TRUE))); expect_gte(length(t), 15)
  r <- sim_independent_results(); expect_true(all(names(TRIAL_RESULT_FIELDS) %in% names(r))); expect_identical(r$source, SIM_SOURCE)
  e <- jetson_speed_estimates("fasterrcnn_mobilenet_v3_large_320_fpn")
  expect_equal(nrow(e), 4); expect_true(all(e$Source == "ESTIMATE")); expect_true(all(diff(e$`Estimated fps`) >= 0))
  expect_true(all(e$`Estimated fps` <= 120))
})

test_that("records are encrypted at rest with AERAGUARD_DATA_KEY, refused if changed, plain records still read", {
  skip_if_not_installed("openssl")
  old <- DATA_DIR; d <- tempfile("store"); dir.create(d); assign("DATA_DIR", d, envir = .GlobalEnv)
  on.exit({ assign("DATA_DIR", old, envir = .GlobalEnv); Sys.unsetenv("AERAGUARD_DATA_KEY") })
  Sys.unsetenv("AERAGUARD_DATA_KEY"); store_write("plain", list(a = 1))
  Sys.setenv(AERAGUARD_DATA_KEY = paste(rep("ab", 32), collapse = ""))
  expect_true(store_encrypted())
  expect_equal(store_read("plain")$a, 1)                                   # written before the key: still read
  store_write("secret", list(name = "Gate sign-off", n = 3, accent = "caf\u00e9"))
  raw <- readLines(file.path(d, "secret.json"))
  expect_true(startsWith(raw[1], STORE_MAGIC)); expect_false(any(grepl("Gate sign-off", raw)))
  v <- store_read("secret"); expect_equal(v$name, "Gate sign-off"); expect_equal(v$n, 3)
  b <- openssl::base64_decode(substring(raw[1], nchar(STORE_MAGIC) + 1)); b[length(b)] <- xor(b[length(b)], as.raw(1))
  writeLines(paste0(STORE_MAGIC, openssl::base64_encode(b)), file.path(d, "secret.json"))
  expect_warning(x <- store_read("secret", default = "D"), "integrity"); expect_identical(x, "D")
  Sys.setenv(AERAGUARD_DATA_KEY = "short"); expect_error(store_key(), "64 hex")
})

test_that("fusion hub: the demo lists a simulated commercial radar; tasks build the query and a simulated ack", {
  hub <- HubState$new(list(site_id = "hurn_test_range", demo_mode = TRUE)); hub$site <- site_hurn; hub$start()
  for (i in 1:20) { hub$demo$t0 <- hub$demo$t0 - 5; hub$pump() }
  st <- fusion_demo_status(hub)
  r <- Filter(function(n) identical(n$sensor, "ext-RADAR-A1"), st$nodes)[[1]]
  expect_true(isTRUE(r$simulated)); expect_identical(r$type, "radar"); expect_false(is.null(r$location$lat))
  expect_match(fusion_nodes_df(st, hub$site)$Where[vapply(st$nodes, function(n) n$sensor, "") == "ext-RADAR-A1"], "StatusReport")
  expect_identical(fusion_task_query("cam 1", "request:Get Status"), "/api/fusion/task?sensor=cam%201&request=Get%20Status")
  a <- fusion_send_task(hub, "cam1", "mode:Turbo"); expect_true(a$simulated); expect_match(a$status, "rejected")
  expect_match(fusion_send_task(hub, "cam1", "detection_threshold:high")$status, "accepted")
  expect_match(fusion_send_task(hub, "cam1", "request:Get Status")$status, "completed")
})

test_that("the MO pack lists the simulated data", {
  ts <- ts_df(list(list(date = "2027-02-03", person = "Dr. Navid Vatani", role = PROJECT_ROLES$role[2], task = WP_TASKS[6], days = 1)))
  cs <- costs_df(list(list(date = "2027-02-03", supplier = "FLIR", category = "Materials", amount_ex_vat = 1100, reference = "INV-1", milestone = "M1")))
  d <- tempfile("mo")
  f <- mo_pack_files(d, "2027-02", ts, cs, RAID_DEFAULT, list(), character(), list(hw_radar = TRUE))
  md <- readLines(grep("evidence_pack", f, value = TRUE))
  expect_true(any(grepl("still simulated", md))); expect_true(any(grepl("simulated FMCW", md))); expect_true(any(grepl("^- \\[x\\] Fusion hub: Commercial radar", md)))
})

test_that("python: harness emulation passes a simulated node with tasking; footage, Isaac output and motion train", {
  py <- ai_python(); skip_if(!nzchar(py), "no Python")
  old <- setwd(root); on.exit(setwd(old))
  r <- lab_run(c("harness-sim", "--seconds", 10), timeout = 60)
  expect_true(isTRUE(r$ok)); expect_true(isTRUE(r$pass)); expect_true(isTRUE(r$simulated))
  t <- r$nodes$tests[[1]]
  expect_true(all(t$pass)); expect_true(any(grepl("look at", t$name))); expect_true(any(grepl("bad mode", t$name)))
  d <- tempfile("fo")
  expect_true(isTRUE(lab_run(c("footage", "--out", shQuote(d), "--seconds", 2), timeout = 120)$ok))
  fc <- lab_run(c("footage-check", "--folder", shQuote(d)), timeout = 60)
  expect_true(isTRUE(fc$simulated)); expect_equal(nrow(fc$clips), 4); expect_true(fc$day_rate > 0 && fc$night_rate > 0)
  di <- tempfile("is"); ri <- lab_run(c("isaac-sim-output", "--out", shQuote(di), "--frames", 4), timeout = 120)
  expect_true(isTRUE(ri$ok)); expect_true(file.exists(file.path(di, "ISAAC_OUTPUT_IS_SIMULATED.txt")))
  imp <- ai_run(c("import-isaac", "--src", shQuote(di), "--out", shQuote(tempfile("ds")), "--prefix", "t"), timeout = 300)
  expect_true(isTRUE(imp$ok))
  w <- tempfile(fileext = ".json"); m <- lab_run(c("motion-train", "--out", shQuote(w), "--n", 150), timeout = 300)
  expect_true(isTRUE(m$ok)); expect_true(m$test_accuracy > 0.8); expect_true(m$single_camera_accuracy < 0.7); expect_true(isTRUE(m$simulated))
  mw <- jsonlite::fromJSON(w); expect_identical(mw$schema, "aeraguard.motion.v1"); expect_length(mw$w, 7)
})
