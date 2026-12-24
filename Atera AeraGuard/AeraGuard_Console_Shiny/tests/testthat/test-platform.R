# Platform layer from the Atera AV Suite 6.1: Today rules, sections, search,
# offline cache, audit hooks, connection checks, hub certificate pinning.

test_that("Today lists what needs attention, most urgent first", {
  it <- today_items(unacked = 2, chain_ok = FALSE, hub_mode = "demo", milestones = MILESTONES, gate_open = 3,
                    over_budget = TRUE, evaluations = 0, log_counts = c(ERROR = 1L, WARN = 0L), today = as.Date("2027-02-08"))
  lv <- vapply(it, `[[`, "", "level")
  expect_equal(lv, sort(factor(lv, c("error", "warn", "info")), method = "radix") |> as.character())
  titles <- vapply(it, `[[`, "", "title")
  expect_true(any(grepl("2 staff alert", titles))); expect_true(any(grepl("Evidence chain broken", titles)))
  expect_true(any(grepl("^M1 due in 4 day", titles))); expect_true(any(grepl("3 gate check", titles)))
  expect_true(any(grepl("over the GBP 7,200", titles))); expect_true(any(grepl("No detector evaluation", titles)))
  expect_true(all(vapply(it, function(i) !is.null(i$goto), TRUE)))
  quiet <- today_items(unacked = 0, hub_mode = "live", hub_link = "up", milestones = MILESTONES, evaluations = 3, today = as.Date("2026-12-22"))
  expect_length(quiet, 0)
  down <- today_items(hub_mode = "live", hub_link = "error", evaluations = 1)
  expect_equal(down[[1]]$title, "Hub link down")
})

test_that("every module is reachable through the sections", {
  old <- setwd(root); on.exit(setwd(old))
  ml <- ModuleLoader$new("modules/_module_registry.yml")
  lay <- nav_layout(ml)
  ids <- vapply(ml$get_enabled_modules(), function(m) m$manifest$id, "")
  expect_setequal(names(lay$map), ids)
  multi <- unlist(lapply(lay$groups, function(g) Filter(function(s) length(s$modules) > 1, g$sections)), recursive = FALSE)
  expect_gte(length(lay$groups), 9)
  expect_equal(lay$map$alerts$section, "sec_m2_live"); expect_equal(lay$map$alerts$inner, "alerts")
  expect_equal(lay$map$ai_setup$section, "ai_setup") # single-module section keeps the module id
  expect_equal(nav_group_of(lay, "sec_ai_train"), "ai")
  expect_equal(nav_module_of(lay, "sec_m2_live", "evidence_log"), "evidence_log")
  for (g in lay$groups) expect_true(g$id %in% c(names(CONN_GROUP_NEEDS), "overview"), info = g$id)
})

test_that("search finds tabs by name and purpose", {
  old <- setwd(root); on.exit(setwd(old))
  ml <- ModuleLoader$new("modules/_module_registry.yml")
  expect_equal(search_score(ml, "ofcom")[1], "qinetiq_answers")
  expect_true("ai_synthetic" %in% search_score(ml, "thermal"))
  expect_equal(search_score(ml, "hash chain")[1], "evidence_log")
  ch <- search_choices(ml, recent = c("alerts"))
  expect_equal(names(ch)[1], "Recent"); expect_equal(length(ch$`All tabs`), 68)
  rows <- search_rows(ml, recent = c("metrics", "alerts"))
  expect_equal(rows$value[1:2], c("metrics", "alerts")); expect_equal(rows$optgroup[1:3], c("Recent", "Recent", "All tabs"))
  expect_true(grepl("ofcom", tolower(rows$kw[rows$value == "qinetiq_answers"])))
})

test_that("offline cache answers when the service fails", {
  Sys.setenv(ATERA_CACHE_DIR = tempfile("cache"))
  live <- function(fail) if (fail) stop("offline") else data.frame(a = 1)
  k <- cache_key("q")
  expect_equal(with_offline_cache("t", k, live(FALSE))$a, 1)
  hit <- with_offline_cache("t", k, live(TRUE))
  expect_true(isTRUE(attr(hit, "cached"))); expect_match(cache_note(hit), "Offline")
  expect_error(with_offline_cache("t", cache_key("other"), live(TRUE)), "offline")
})

test_that("audit hooks record saves once, even when installed twice", {
  old_dd <- DATA_DIR; DATA_DIR <<- tempfile("audit"); on.exit(DATA_DIR <<- old_dd)
  install_audit_hooks(); install_audit_hooks()
  expect_true(isTRUE(attr(store_write, "atera_wrapped")))
  store_write("gate", list(by = "tester"))
  store_write("upload_state", list())   # bookkeeping is not audited
  a <- audit_read()
  expect_equal(nrow(a), 1); expect_equal(a$action, "save"); expect_equal(a$target, "gate")
})

test_that("audit wrappers keep every argument of the wrapped function (lab jobs pass script =)", {
  install_audit_hooks()
  expect_true(isTRUE(attr(ai_start_job, "atera_wrapped")))
  expect_true("..." %in% names(formals(ai_start_job)))
  old_dd <- DATA_DIR; DATA_DIR <<- tempfile("aw"); on.exit(DATA_DIR <<- old_dd)
  # A job with a script that does not exist still starts (and fails inside the job), and the call itself is accepted.
  r <- ai_start_job("x", c("--help"), NULL, label = "x", progress_file = NULL, meta = list(), script = "no_such_script.py")
  expect_true(is.list(r))
})

test_that("connection checks: records folder, demo hub, maps without a key", {
  old_dd <- DATA_DIR; DATA_DIR <<- tempfile("conn"); on.exit(DATA_DIR <<- old_dd)
  expect_equal(conn_check("records", list())$status, "ok")
  h <- HubState$new(list(demo_mode = TRUE, site_id = "demo_range_a", fixed_level = NULL)); h$site <- site_demo; h$start()
  expect_equal(conn_check("hub", list(), h)$status, "ok")
  expect_match(conn_check("maps", list(google = list(maps_api_key = "")))$detail, "OpenStreetMap")
  expect_equal(conn_check("nope", list())$status, "off")
})

test_that("hub certificate pinning accepts the right certificate and refuses another", {
  py <- Sys.which("python3"); ossl <- Sys.which("openssl")
  skip_if(!nzchar(py) || !nzchar(ossl), "python3 and openssl needed for a local TLS server")
  d <- tempfile("tls"); dir.create(d)
  key <- file.path(d, "key.pem"); crt <- file.path(d, "cert.pem")
  system2(ossl, c("req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", key, "-out", crt, "-days", "30", "-subj", "/CN=localhost"), stdout = FALSE, stderr = FALSE)
  port <- 18000 + sample.int(1000, 1)
  srv <- file.path(d, "srv.py")
  writeLines(c("import http.server, ssl, sys", sprintf("s=http.server.HTTPServer(('127.0.0.1',%d), http.server.SimpleHTTPRequestHandler)", port),
               "c=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(sys.argv[1], sys.argv[2])",
               "s.socket=c.wrap_socket(s.socket, server_side=True); s.serve_forever()"), srv)
  system2(py, c(srv, crt, key), wait = FALSE, stdout = FALSE, stderr = FALSE)
  on.exit(system(sprintf("pkill -f %s", shQuote(srv))), add = TRUE)
  Sys.sleep(1.5)
  url <- sprintf("wss://127.0.0.1:%d/live", port)
  pin <- hub_pin(list(hub_cert_pem = crt))
  expect_equal(nchar(pin), 64)
  ok <- hub_cert_check(url, pin)
  expect_true(ok$ok); expect_equal(ok$fingerprint, pin); expect_true(ok$days_left %in% 28:30)
  bad <- hub_cert_check(url, strrep("A", 64))
  expect_false(bad$ok); expect_match(bad$detail, "does NOT match")
  expect_equal(hub_pin(list(hub_cert_sha256 = tolower(paste(strsplit(pin, "")[[1]][1:64], collapse = "")))), pin)
  # The hub refuses a live link when the pin is wrong.
  h <- HubState$new(list(demo_mode = FALSE, site_id = "demo_range_a", hub_url = url, hub_token = "", hub_cert_sha256 = strrep("B", 64), fixed_level = NULL))
  h$site <- site_demo; h$mode <- "live"
  h$.__enclos_env__$private$connect()
  expect_equal(h$link, "error"); expect_match(h$link_message, "does NOT match")
})
