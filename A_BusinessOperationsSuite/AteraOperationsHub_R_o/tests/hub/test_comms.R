Sys.setenv(ATERA_SAVE_ROOT = tempfile()); suppressPackageStartupMessages({ library(testthat); library(shiny) }); `%||%` <- function(a, b) if (is.null(a) || !length(a)) b else a
source("R/hub_content.R"); source("R/hub_comms.R")
good <- "Most trading losses come from one habit: moving the stop-loss.\n\nIn our review of 60 trades, 14 of 22 losing trades had the stop moved.\n\nA locked stop cut the average loss by 38%.\n\nBook a free review of your rules this month.\n\n#Trading #RiskManagement #BehaviouralFinance"
lv <- function(R) vapply(R, `[[`, "", "level")
test_that("a clean post passes", { R <- hub_post_checks(good, link_check = FALSE, history = list()); expect_true(hub_post_ok(R)) })
test_that("markdown, claims and length block", {
  expect_false(hub_post_ok(hub_post_checks(paste("**Big news**", good), link_check = FALSE, history = list())))
  expect_false(hub_post_ok(hub_post_checks(paste(good, "Guaranteed returns of 20%."), link_check = FALSE, history = list())))
  expect_false(hub_post_ok(hub_post_checks(strrep("a ", 1600), link_check = FALSE, history = list())))
})
test_that("US spelling and hashtags warn", { R <- hub_post_checks(sub("#BehaviouralFinance", "", paste(good, "We analyze color.")), link_check = FALSE, history = list())
  expect_true(any(lv(R) == "warn")); expect_true(hub_post_ok(R)) })
test_that("alt text required on pictures", { expect_false(hub_post_ok(hub_post_checks(good, n_images = 2, alt = c("chart.png", ""), link_check = FALSE, history = list())))
  expect_true(hub_post_ok(hub_post_checks(good, n_images = 1, alt = "Bar chart of losing trades by cause", link_check = FALSE, history = list()))) })
test_that("near-duplicates within 90 days block, and the log feeds history", {
  hub_post_log("linkedin_post", good); h <- hub_post_history(); expect_length(h, 1)
  expect_false(hub_post_ok(hub_post_checks(sub("this month", "this week", good), link_check = FALSE, history = h))) })
test_that("connection note limit is 300", expect_false(hub_post_ok(hub_post_checks(strrep("word ", 70), "linkedin_connection", link_check = FALSE, history = list()))))
test_that("variants parse and are scored", { v <- hub_post_parse('```json\n{"variants":[{"angle":"a","text":"**x** y","scores":{"hook":8,"clarity":6}},{"angle":"b","text":"z","scores":{"hook":5}}]}\n```')
  expect_length(v, 2); expect_equal(v[[1]]$overall, 7); expect_equal(v[[1]]$text, "x y") })
test_that("e-mail checks", {
  expect_false(hub_post_ok(hub_email_checks("bob@", subject = "Hi", body = "Hello", link_check = FALSE)))
  expect_false(hub_post_ok(hub_email_checks("a@b.co", subject = "Report", body = "Please find attached the report.", link_check = FALSE)))
  expect_false(hub_post_ok(hub_email_checks("a@b.co", subject = "Hi", body = "Dear [Name], thanks.", link_check = FALSE)))
  expect_true(hub_post_ok(hub_email_checks("a@b.co", subject = "Report", body = "Please find attached the report.", n_attachments = 1, link_check = FALSE)))
})
