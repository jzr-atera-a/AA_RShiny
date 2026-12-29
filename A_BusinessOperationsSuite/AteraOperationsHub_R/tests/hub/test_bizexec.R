# tests/hub/test_bizexec.R - 1.4.72 Business Execution engine (R/hub_bizexec.R) with the BigQuery tables kept in memory.
# Run: HUB_ROOT=<app> Rscript tests/hub/test_bizexec.R
suppressPackageStartupMessages({ library(testthat); library(jsonlite) })
root <- Sys.getenv("HUB_ROOT", getwd()); setwd(root)
`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.na(a))) b else a
take <- function(file, names) { for (e in parse(file, keep.source = FALSE)) if (is.call(e) && identical(e[[1]], as.name("<-")) && is.name(e[[2]]) && as.character(e[[2]]) %in% names) eval(e, globalenv()) }
take("R/hub_outreach.R", c("hub_campaign_default", "hub_campaign_clean"))
tmp <- tempfile("bx"); dir.create(tmp); content_root <- function() tmp
source("R/hub_bizexec.R")
STORE <- new.env()
BX_IO <- list(ready = function(m) TRUE, read = function(m, k) STORE[[k]],
              append = function(m, k, df) { STORE[[k]] <- rbind(bx_shape(STORE[[k]], k), bx_shape(df, k)); invisible(TRUE) })
m <- list(bq_authenticated = TRUE)
at <- function(s) options(atera.bx_now = function() as.POSIXct(s, tz = ""))
hub_post_history <- function(days) list(); hub_comms_history <- function(days) list()
groups <- 0L; ok <- function() groups <<- groups + 1L

test_that("periods, pacing and business hours", {
  at("2027-03-10 11:00")
  expect_equal(bx_period_key("month"), "2027-03"); expect_equal(bx_period_key("quarter"), "2027-Q1"); expect_equal(bx_period_key("year"), "2027")
  expect_equal(unname(bx_period_range("2027-Q1")), as.Date(c("2027-01-01", "2027-03-31")))
  expect_equal(unname(bx_period_range("2028-02")[2]), as.Date("2028-02-29"))
  expect_equal(bx_elapsed("2027-03", as.Date("2027-03-31")), 1); expect_equal(round(bx_elapsed("2027-03", as.Date("2027-03-10")), 3), round(10 / 31, 3))
  expect_equal(bx_rag(50, 100, 0.5)$state, "green"); expect_equal(bx_rag(42, 100, 0.5)$state, "amber"); expect_equal(bx_rag(30, 100, 0.5)$state, "red")
  expect_equal(bx_rag(100, 100, 0.1)$state, "green"); expect_equal(bx_rag(NA, 100, 0.5)$state, "none")
  expect_equal(bx_rag(90, 100, 1, "down")$state, "green"); expect_equal(bx_rag(120, 100, 1, "down")$state, "red")
  s <- list(days = 1:5, start = "09:00", end = "18:00")
  expect_true(bx_in_hours(as.POSIXct("2027-03-10 11:00"), s)); expect_false(bx_in_hours(as.POSIXct("2027-03-10 18:00"), s))
  expect_false(bx_in_hours(as.POSIXct("2027-03-13 11:00"), s))   # Saturday
  expect_equal(format(bx_next_open(as.POSIXct("2027-03-12 19:30"), s), "%Y-%m-%d %H:%M"), "2027-03-15 09:00")   # Fri evening -> Mon 09:00
  expect_equal(format(bx_next_open(as.POSIXct("2027-03-10 07:00"), s), "%H:%M"), "09:00"); expect_equal(format(bx_next_open(as.POSIXct("2027-03-10 12:00"), s), "%H:%M"), "12:00"); ok()
})

test_that("targets: by hand, validated, versioned; actuals from every source", {
  at("2027-03-10 11:00")
  expect_error(bx_save_target(m, list(name = "", target_value = 5, source = "manual", period = "month")), "name")
  expect_error(bx_save_target(m, list(name = "x", target_value = 0, source = "manual", period = "month")), "above 0")
  expect_error(bx_save_target(m, list(name = "x", target_value = 5, source = "nope", period = "month")), "comes from")
  t1 <- bx_save_target(m, list(name = "Revenue", area = "Revenue", source = "manual", period = "month", target_value = 20000, unit = "GBP", year = 2027))
  t2 <- bx_save_target(m, list(name = "Grants won", area = "Grants", source = "grants:won_amount", period = "year", target_value = 300000, unit = "GBP", year = 2027, goal_id = "AG-2027-01"))
  t3 <- bx_save_target(m, list(name = "Posts", area = "LinkedIn", source = "linkedin:posts", period = "month", target_value = 8, year = 2027))
  t4 <- bx_save_target(m, list(name = "Enquiries", area = "Website", source = "ga4ev:generate_lead", period = "month", target_value = 10, year = 2027))
  expect_equal(c(t1, t2, t3, t4), sprintf("BT-%03d", 1:4))
  bx_save_target(m, list(name = "Revenue (net)", source = "manual", period = "month", target_value = 18000, unit = "GBP", year = 2027), t1)
  expect_equal(bx_load(m, "targets")$name[1], "Revenue (net)"); expect_equal(bx_load(m, "targets")$version[1], 2L)
  expect_error(bx_set_actual(m, t1, "2027-03", "abc"), "number")
  bx_set_actual(m, t1, "2027-03", 5000); bx_set_actual(m, t1, "2027-03", 6000, "corrected")
  g <- bx_save_grant(m, list(programme = "Smart Grants", stage = "Successful", amount_requested = 250000, amount_won = 240000, decided_on = "2027-02-01", submitted_on = "2026-11-01"))
  ga <- function(met, s, e, event = NULL) { expect_equal(event, "generate_lead"); expect_equal(s, as.Date("2027-03-01")); 4 }
  sc <- bx_scorecard(m, ga)
  expect_equal(sc$actual[sc$target_id == t1], 6000)   # the latest value of the period
  expect_equal(sc$actual[sc$target_id == t2], 240000); expect_equal(sc$actual[sc$target_id == t4], 4)
  expect_equal(sc$actual[sc$target_id == t3], 0)
  expect_equal(sc$state[sc$target_id == t1], "green")   # 6000 of 18000 on day 10/31 (expected 5806)
  expect_true(is.na(bx_scorecard(m, NULL)$actual[4]))   # no GA4: no number, not zero
  bx_save(m, "targets", list(active = FALSE), t4); expect_equal(nrow(bx_scorecard(m, ga)), 3L); ok()
})

test_that("queue: checks, modes, business hours, one send per item, failures", {
  at("2027-03-10 11:00"); sent <- character(0)
  sd <- list(linkedin = function(text) { sent <<- c(sent, paste("li", text)); "urn:li:share:1" },
             email = function(to, subject, body, campaign, contact_id) { if (any(grepl("fail", to))) stop("SMTP said no"); sent <<- c(sent, paste("em", to[1])); "Titan" })
  expect_error(bx_queue_save(m, list(channel = "email", body = "x", recipients = "bad", subject = "s", scheduled_at = "2027-03-10 10:00", mode = "auto")), "Not valid")
  expect_error(bx_queue_save(m, list(channel = "email", body = "x", recipients = "a@b.co", subject = "", scheduled_at = "2027-03-10 10:00", mode = "auto")), "subject")
  expect_error(bx_queue_save(m, list(channel = "linkedin", body = strrep("a", 3001), scheduled_at = "2027-03-10 10:00", mode = "auto")), "3,000")
  expect_error(bx_queue_save(m, list(channel = "linkedin", body = "x", scheduled_at = "tomorrow", mode = "auto")), "date and time")
  a <- bx_queue_save(m, list(channel = "linkedin", body = "Post A", scheduled_at = "2027-03-10 10:00", mode = "auto", status = "approved"))
  b <- bx_queue_save(m, list(channel = "linkedin", body = "Post B", scheduled_at = "2027-03-10 10:00", mode = "confirm", status = "approved"))
  c1 <- bx_queue_save(m, list(channel = "email", body = "Hi", subject = "S", recipients = "x@y.co", scheduled_at = "2027-03-10 12:00", mode = "auto", status = "approved"))
  d <- bx_queue_save(m, list(channel = "email", body = "Hi", subject = "S", recipients = "fail@y.co", scheduled_at = "2027-03-10 10:30", mode = "auto", status = "approved"))
  e <- bx_queue_save(m, list(channel = "linkedin", body = "Draft", scheduled_at = "2027-03-10 09:00", mode = "auto"))   # draft: never sent
  at("2027-03-13 11:00"); expect_equal(bx_run_due(m, sd, "job")$note, "outside business hours"); expect_length(sent, 0)
  at("2027-03-10 11:00"); r <- bx_run_due(m, sd, "job")
  expect_equal(r$sent, 1L); expect_equal(r$failed, 1L); expect_equal(sent, "li Post A")   # c1 not due yet; b is confirm; e is a draft
  q <- bx_load(m, "queue", all = TRUE)
  expect_equal(q$status[q$item_id == a], "sent"); expect_equal(q$status[q$item_id == b], "approved"); expect_equal(q$status[q$item_id == d], "failed")
  expect_match(q$result[q$item_id == d], "SMTP said no")
  expect_equal(nrow(bx_queue_summary(q)$waiting), 1L); expect_equal(bx_queue_summary(q)$linkedin$sent, 1L)
  expect_equal(bx_run_due(m, sd, "app")$sent, 0L); expect_equal(sent, "li Post A")   # a second run sends nothing twice
  expect_error(bx_queue_save(m, list(channel = "linkedin", body = "edit", scheduled_at = "2027-03-10 10:00", mode = "auto"), a), "Already sent")
  expect_true(bx_send_item(m, b, sd, "app")$ok); expect_equal(sent, c("li Post A", "li Post B"))   # confirm: by a click
  # the other runner holds the claim: no send
  bx_queue_set(m, c1, "sending", claim = "CLj-other"); bx_save(m, "queue", list(status = "approved", claim = "CLj-other"), c1)
  real <- BX_IO$append; n <- 0L
  BX_IO$append <<- function(m, k, df) { real(m, k, df); n <<- n + 1L; if (n == 1L) real(m, k, bx_row("queue", list(item_id = df$item_id, version = df$version + 1L, status = "sending", claim = "CLj-other", channel = "email", body = "Hi", subject = "S", recipients = "x@y.co", scheduled_at = "2027-03-10 12:00", mode = "auto"))) }
  r2 <- bx_send_item(m, c1, sd, "app"); BX_IO$append <<- real
  expect_false(r2$ok); expect_match(r2$msg, "other runner"); expect_false(any(grepl("x@y.co", sent))); ok()
})

test_that("sequences: steps in order, business-hours times, placeholders, no double enrolment, stop", {
  at("2027-03-12 16:00")   # a Friday
  expect_error(bx_save_sequence(m, "", list(list(day = 0, subject = "a", body = "b"))), "name")
  expect_error(bx_save_sequence(m, "S", list(list(day = 3, subject = "a", body = "b"), list(day = 1, subject = "c", body = "d"))), "in order")
  expect_error(bx_save_sequence(m, "S", list(list(day = 0, subject = "", body = "b"))), "Step 1")
  s <- bx_save_sequence(m, "Partner outreach", list(list(day = 0, subject = "Hello {first_name}", body = "Dear {first_name}, about {company}"), list(day = 1, subject = "Re: {company}", body = "Following up")))
  ct <- data.frame(contact_id = c("C1", "C2", "C3"), full_name = c("Ana Lopez", "Ben Ray", "No Mail"), company = c("Acme", "Beta", "Z"), job_title = "", email = c("ana@acme.co", "ben@beta.co", ""), stringsAsFactors = FALSE)
  ids <- bx_enrol(m, s, ct, as.POSIXct("2027-03-12 09:00"), "confirm")
  expect_length(ids, 4L)   # 2 contacts with an e-mail x 2 steps
  q <- bx_load(m, "queue", all = TRUE); q <- q[q$item_id %in% ids, ]
  expect_equal(q$subject[q$recipients == "ana@acme.co" & q$step == 1], "Hello Ana"); expect_equal(q$body[q$recipients == "ana@acme.co" & q$step == 1], "Dear Ana, about Acme")
  expect_equal(q$scheduled_at[q$recipients == "ben@beta.co" & q$step == 2], "2027-03-15 09:00")   # day 1 = Saturday -> Monday 09:00
  expect_true(all(q$mode == "confirm" & q$status == "approved")); expect_equal(unique(q$campaign), "partner-outreach")
  expect_length(bx_enrol(m, s, ct, as.POSIXct("2027-03-12 09:00"), "confirm"), 0L)   # already enrolled
  expect_equal(bx_stop(m, s, "ANA@acme.co"), 2L)
  q <- bx_load(m, "queue", all = TRUE); expect_true(all(q$status[q$recipients == "ana@acme.co" & q$sequence_id == s] == "cancelled")); ok()
})

test_that("grants: stages and dates, readiness against word limits, pipeline, answer library", {
  at("2027-03-10 11:00")
  expect_error(bx_save_grant(m, list(programme = "")), "programme"); expect_error(bx_save_grant(m, list(programme = "X", deadline = "soon")), "Deadline")
  qs <- list(list(q = "Need", limit = 10, answer = "one two three"), list(q = "Team", limit = 5, answer = "a b c d e f g"), list(q = "Risks", limit = 100, answer = ""))
  g <- bx_save_grant(m, list(programme = "Smart Grants", competition = "Round 2", deadline = "2027-04-01", stage = "Drafting", amount_requested = "GBP 150,000", questions_json = as.character(jsonlite::toJSON(qs, auto_unbox = TRUE))))
  r <- bx_readiness(bx_questions(bx_load(m, "grants")$questions_json[bx_load(m, "grants")$app_id == g]))
  expect_equal(c(r$n, r$done, r$over, r$pct), c(3, 1, 1, 33))
  expect_equal(bx_load(m, "grants")$amount_requested[bx_load(m, "grants")$app_id == g], 150000)
  pl <- bx_pipeline(bx_load(m, "grants")); expect_equal(nrow(pl$due60), 1L); expect_equal(pl$by_stage[["Drafting"]], 1L)
  bx_save_grant(m, list(programme = "Smart Grants", stage = "Submitted", deadline = "2027-04-01", amount_requested = 150000), g)
  x <- bx_load(m, "grants"); expect_equal(x$submitted_on[x$app_id == g], "2027-03-10"); expect_match(x$questions_json[x$app_id == g], "Team")   # questions kept
  bx_save_grant(m, list(programme = "Old", stage = "Found", deadline = "2027-01-01"))
  expect_equal(nrow(bx_pipeline(bx_load(m, "grants"))$overdue), 1L)
  expect_error(bx_save_answer(m, list(text = " ")), "empty")
  a <- bx_save_answer(m, list(topic = "Team", question = "Team", text = "Our team ...", tags = "Smart Grants")); expect_equal(a, "AL-001")
  expect_match(bx_assess_prompt(list(programme = "Smart Grants", competition = "", brief = "Scope: AI"), qs[[1]]), "WORD LIMIT: 10"); ok()
})

cat(sprintf("test_bizexec: all %d groups passed\n", groups))
