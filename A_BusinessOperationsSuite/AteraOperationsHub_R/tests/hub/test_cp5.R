# tests/hub/test_cp5.R - 1.4.76 CollaborationPlanning 0.5 tabs on the 0.8.0 tables (R/suite_cp5.R).
# Uses CollaborationPlanning's own testing mode (tables as CSV files in a temporary folder), so no BigQuery is needed.
# Run: HUB_ROOT=<app> Rscript tests/hub/test_cp5.R
suppressPackageStartupMessages({ library(testthat) })
setwd(Sys.getenv("HUB_ROOT", getwd())); suppressMessages(source("global.R"))
cp5_test_mode <- function() {
  d <- tempfile("cp5"); dir.create(d); cfg <- CP_ENV$cfg; cfg$data_dir <- d; assign("cfg", cfg, envir = CP_ENV)
  CP_ENV$.store$bq_ok <- FALSE; CP_ENV$.store$sheet_ok <- FALSE; CP_ENV$store_clear_cache()
  assign("cp5_ensure", function() invisible(TRUE), envir = globalenv()); d
}
d <- cp5_test_mode(); E <- CP5_ENV; groups <- 0L; ok <- function() groups <<- groups + 1L

test_that("all 30 screens load; their tables are known to the 0.8.0 store", {
  expect_equal(length(CP5_MODULES), 30L)
  for (m in CP5_MODULES) { expect_true(is.function(E[[paste0(m, "_ui")]]), info = m); expect_true(is.function(E[[paste0(m, "_server")]]), info = m) }
  for (t in c(CP5_ONLY_TABLES, "programme_extra")) expect_false(is.null(CP_ENV$SCHEMAS[[t]]), info = t)
  expect_identical(CP_ENV$SCHEMAS$raci[1], "project_id")   # 0.8.0 shape kept
  expect_true(all(c("opp_type", "trl_current", "expected_value_gbp") %in% CP5_PROG_EXTRA)); ok()
})

test_that("programmes: 0.8.0 columns in cp_programmes, 0.5 extras in cp_programme_extra; add_programmes is 0.8.0's", {
  p <- data.frame(programme_id = "prog_A", programme_name = "Smart Grants", funder = "Innovate UK", stage = "Discover", opp_type = "programme",
                  trl_current = "4", expected_value_gbp = "120000", stringsAsFactors = FALSE)
  E$store_append("programmes", p, user = "me@x.co")
  raw <- CP_ENV$store_read("programmes", fresh = TRUE); expect_equal(names(raw), CP_ENV$SCHEMAS$programmes)   # nothing extra in their table
  ex <- CP_ENV$store_read("programme_extra", fresh = TRUE); expect_equal(ex$trl_current, "4")
  r <- E$store_read("programmes"); expect_equal(r$trl_current[r$programme_id == "prog_A"], "4"); expect_equal(r$programme_name, "Smart Grants")
  E$update_opp("prog_A", list(stage = "Qualify", trl_current = "5"), "me@x.co")   # 0.5's edit = replace the table
  r <- E$store_read("programmes", fresh = TRUE); expect_equal(r$stage, "Qualify"); expect_equal(r$trl_current, "5")
  expect_identical(get("add_programmes", envir = E), CP_ENV$add_programmes)                       # Find & Add writes as their app does
  n <- CP_ENV$add_programmes(CP_ENV$map_programme_columns(data.frame(programme_name = "Frontier AI", funder = "UKRI", stringsAsFactors = FALSE), source = "Added by hand"), "me@x.co")
  expect_equal(n$added, 1L)
  expect_true(any(CP_ENV$store_read("programmes", fresh = TRUE)$programme_name == "Frontier AI")); ok()
})

test_that("planning rows: 0.5 writes by programme, 0.8.0 stores by project (created as 0.8.0 does), read back by programme", {
  E$store_append("tasks", data.frame(task_id = "t1", project_id = "prog_A", work_package = "WP1", task = "Spec", status = "todo", stringsAsFactors = FALSE), user = "me@x.co")
  pr <- CP_ENV$store_read("projects", fresh = TRUE); expect_equal(nrow(pr), 1L); expect_equal(pr$programme_id, "prog_A")
  pj <- pr$project_id
  raw <- CP_ENV$store_read("tasks", fresh = TRUE); expect_equal(raw$project_id, pj)                       # 0.8.0 sees its project
  expect_equal(E$store_read("tasks")$project_id, "prog_A")                                               # 0.5 sees its programme
  E$store_append("raci", data.frame(programme_id = "prog_A", task_id = "t1", email = "a@x.co", letter = "A", updated_at = "x", stringsAsFactors = FALSE), user = "me@x.co")
  E$store_append("risks", data.frame(risk_id = "r1", programme_id = "prog_A", risk = "Late partner", likelihood = "3", impact = "4", stringsAsFactors = FALSE), user = "me@x.co")
  E$store_append("milestones", data.frame(milestone_id = "m1", programme_id = "prog_A", title = "M1", due_date = "2027-03-01", stringsAsFactors = FALSE), user = "me@x.co")
  E$store_append("budget", data.frame(programme_id = "prog_A", partner = "Atera", category = "Labour", amount_gbp = "50000", stringsAsFactors = FALSE), user = "me@x.co")
  for (t in c("raci", "risks", "milestones", "budget")) {
    raw <- CP_ENV$store_read(t, fresh = TRUE); expect_equal(unique(raw$project_id), pj, info = t); expect_false("programme_id" %in% names(raw), info = t)
    expect_equal(unique(E$store_read(t)$programme_id), "prog_A", info = t) }
  expect_equal(nrow(CP_ENV$store_read("projects", fresh = TRUE)), 1L)                                    # one project, reused
  # a row their 0.8.0 app wrote (by project) shows under the programme here
  CP_ENV$store_append("tasks", data.frame(task_id = "t2", project_id = pj, task = "Written by 0.8.0", status = "todo", stringsAsFactors = FALSE), user = "team@x.co")
  expect_true("Written by 0.8.0" %in% E$store_read("tasks", fresh = TRUE)$task[E$store_read("tasks")$project_id == "prog_A"])
  b <- E$store_read("budget"); expect_true(all(nzchar(b$budget_id))); expect_false("budget_id" %in% names(CP_ENV$store_read("budget", fresh = TRUE)))
  expect_equal(b$budget_id, "bud|Atera|Labour")
  r <- b; r$category <- "deleted"; r$updated_at <- "2099-01-01 00:00:00"; E$store_append("budget", r, user = "me@x.co")   # 0.5's "Remove selected line"
  raw <- CP_ENV$store_read("budget", fresh = TRUE); expect_equal(raw$category, c("Labour", "Labour")); expect_equal(raw$note[2], "removed"); expect_equal(raw$amount_gbp[2], "0")
  expect_equal(nrow(E$store_read("budget", fresh = TRUE)), 0L)
  E$update_row("risks", "risk_id", "r1", list(status = "closed"), "me@x.co")
  raw <- CP_ENV$store_read("risks", fresh = TRUE); expect_equal(raw$status, "closed"); expect_equal(raw$project_id, pj); ok()
})

test_that("0.5-only tables are new cp_ tables; Bootstrap 3 layout; a failed save says so", {
  E$store_append("organisations", data.frame(org_id = "o1", name = "Acme", stringsAsFactors = FALSE), user = "me@x.co")
  expect_equal(E$store_read("organisations", fresh = TRUE)$name, "Acme")
  expect_true(file.exists(file.path(d, "organisations.csv")))
  h <- as.character(E$layout_columns(shiny::div("a"), shiny::div("b"), col_widths = c(4, 8)))
  expect_match(h, "col-sm-4"); expect_match(h, "col-sm-8")
  real <- CP_ENV$store_append; assign("store_append", function(...) FALSE, envir = CP_ENV)
  expect_error(E$store_append("agreements", data.frame(agreement_id = "a1", stringsAsFactors = FALSE)), "Could not save")
  assign("store_append", real, envir = CP_ENV); ok()
})

test_that("1.4.82: Go/no-go insights are saved; project screens list Decide or later", {
  E$store_append("insights", data.frame(insight_id = "i1", programme_id = "p1", text = "Go/no-go: x", weight = "0", stringsAsFactors = FALSE), user = "me@x.co")
  expect_equal(E$store_read("insights", fresh = TRUE)$text, "Go/no-go: x")
  for (t in c("insights", "learning_cards", "pocs")) expect_true(length(CP_ENV$SCHEMAS[[t]]) > 0)
  p <- data.frame(stage = c("Discover", "Decide", "Deliver", ""), programme_id = c("a", "b", "c", "d"), stringsAsFactors = FALSE)
  expect_equal(E$projects_only(p)$programme_id, c("b", "c")); ok()
})

test_that("1.4.83: a warning when saves would carry the default address; partner access note", {
  expect_match(as.character(htmltools::renderTags(cp5_ui("raci", "cp_raci"))$html), "cp_raci-cp5_who")
  src <- paste(deparse(CP5_ENV$collaborators_server), collapse = "\n"); expect_match(src, "partner access until")
  expect_equal(CP5_DEFAULT_OWNER, "owner@atera-analytics.co.uk")
  ok()
})

test_that("every screen builds its page", {
  for (m in CP5_MODULES) expect_no_error(suppressWarnings(htmltools::renderTags(cp5_ui(m, paste0("cp_", m)))))
  ok()
})
cat(sprintf("test_cp5: all %d groups passed\n", groups))
