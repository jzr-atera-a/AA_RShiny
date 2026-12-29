# tests/hub/test_goals.R (1.4.69) - the goals rules and storage, with an in-memory store in place of BigQuery.
# Run: HUB_ROOT=<app folder> Rscript tests/hub/test_goals.R
suppressPackageStartupMessages({ library(shiny); library(testthat) })
`%||%` <- function(a, b) if (is.null(a) || length(a) == 0 || (length(a) == 1 && is.na(a))) b else a
setwd(Sys.getenv("HUB_ROOT", ".")); E <- new.env(); sys.source("R/dpet/utils_goals.R", envir = E)
STORE <- new.env()
E$GOALS_IO <- list(ready = function(m) TRUE,
  read = function(m, k, year) { d <- STORE[[k]]; if (is.null(d)) NULL else d[d$year == year, , drop = FALSE] },
  append = function(m, k, df) { STORE[[k]] <- rbind(E$goals_shape(STORE[[k]], k), E$goals_shape(df, k)); invisible(TRUE) })
m <- list(bq_project_id = "p", bq_dataset_id = "business_strategy", bq_authenticated = TRUE)
day <- function(d) options(atera.goals_today = as.Date(d))
n_ok <- 0; ok <- function(...) { n_ok <<- n_ok + 1; invisible() }

test_that("tables are in the planning dataset, with the expected columns", {
  expect_equal(E$goals_full(m, "annual"), "p.business_strategy.goals_annual")
  expect_match(E$goals_ddl(m, "links"), "CREATE TABLE IF NOT EXISTS `p.business_strategy.goal_links` \\(link_id STRING, created_at TIMESTAMP, year INTEGER")
  expect_match(E$goals_ddl(m, "links"), "active BOOL"); ok()
  expect_equal(E$goals_default_year(as.Date("2026-12-28")), 2027L); expect_equal(E$goals_default_year(as.Date("2027-03-01")), 2027L); ok()
})
test_that("official goals: changed freely until 31 January, then only through annexes", {
  day("2026-12-30")
  g1 <- E$goals_save_annual(m, 2027, list(goal_type = "official", title = "Win 3 funded projects", area = "Funding", success_measure = "signed grants", target = "3", areas = "professional,economic"))
  g2 <- E$goals_save_annual(m, 2027, list(goal_type = "official", title = "Launch AteraHub v2", areas = c("professional", "creativity")))
  expect_equal(c(g1, g2), c("AG-2027-01", "AG-2027-02"))
  day("2027-01-31")
  E$goals_save_annual(m, 2027, list(goal_type = "official", title = "Win 4 funded projects", target = "4", change_note = "raised", areas = "professional,economic"), goal_id = g1)
  a <- E$goals_load(m, "annual", 2027); expect_equal(a$title[a$goal_id == g1], "Win 4 funded projects"); expect_equal(a$version[a$goal_id == g1], 2L)
  expect_equal(nrow(STORE$annual), 3L); ok()   # history kept: 3 rows, 2 goals
  day("2027-02-01")
  expect_error(E$goals_save_annual(m, 2027, list(goal_type = "official", title = "x"), goal_id = g1), "annex")
  expect_error(E$goals_save_annual(m, 2027, list(goal_type = "official", title = "New official")), "unofficial")
  u <- E$goals_save_annual(m, 2027, list(goal_type = "unofficial", title = "Run a half marathon", area = "Health"))
  E$goals_save_annual(m, 2027, list(goal_type = "unofficial", title = "Run a half marathon in under 2 h"), goal_id = u)   # unofficial: any time
  expect_error(E$goals_save_annual(m, 2027, list(goal_type = "official", title = "Run"), goal_id = u), "cannot become official")
  ax <- E$goals_add_annex(m, 2027, g1, "Count EU co-funded projects too", reason = "new call", new_status = "On track")
  expect_equal(ax, "AG-2027-01-A01")
  a <- E$goals_load(m, "annual", 2027)
  expect_equal(a$status[a$goal_id == g1], "On track"); expect_equal(a$title[a$goal_id == g1], "Win 4 funded projects")   # words unchanged
  expect_equal(E$goals_add_annex(m, 2027, g1, "Second annex"), "AG-2027-01-A02")
  expect_error(E$goals_add_annex(m, 2027, g1, "  "), "Write"); ok()
})
test_that("monthly plans must serve annual goals; weekly plans must serve monthly plans of their month", {
  day("2027-02-01")
  expect_error(E$goals_save_monthly(m, 2027, list(title = "Feb", month = "2027-02")), "at least one annual goal")
  expect_error(E$goals_save_monthly(m, 2027, list(title = "Feb", month = "2027-02", annual_goal_ids = "AG-2027-99")), "Not an active")
  expect_error(E$goals_save_monthly(m, 2027, list(title = "Feb", month = "2026-02", annual_goal_ids = "AG-2027-01")), "Pick a month")
  p1 <- E$goals_save_monthly(m, 2027, list(title = "Submit 2 Horizon bids", month = "2027-02", annual_goal_ids = c("AG-2027-01")))
  p2 <- E$goals_save_monthly(m, 2027, list(title = "Beta of v2 + 10k runs", month = "2027-02", annual_goal_ids = "AG-2027-02,AG-2027-03"))
  p3 <- E$goals_save_monthly(m, 2027, list(title = "March bids", month = "2027-03", annual_goal_ids = "AG-2027-01"))
  expect_equal(c(p1, p2, p3), c("MP-2027-02-01", "MP-2027-02-02", "MP-2027-03-01"))
  expect_error(E$goals_save_weekly(m, list(title = "w", week_start = "2027-02-10")), "at least one monthly plan")
  expect_error(E$goals_save_weekly(m, list(title = "w", week_start = "2027-02-10", monthly_plan_ids = p3)), "month this week touches")
  w1 <- E$goals_save_weekly(m, list(title = "Draft bid 1", week_start = "2027-02-10", monthly_plan_ids = p1))   # a Wednesday -> its Monday
  w <- E$goals_load(m, "weekly", 2027); expect_equal(w$week_start, "2027-02-08"); expect_equal(w$week_label, "2027-W06"); expect_equal(w1, "WP-2027-W06-01")
  expect_error(E$goals_save_weekly(m, list(title = "x", week_start = "2027-03-01", monthly_plan_ids = c(p1, p3))), "MP-2027-02-01")   # 1-7 Mar: March only
  w2 <- E$goals_save_weekly(m, list(title = "March prep", week_start = "2027-03-01", monthly_plan_ids = p3))
  expect_error(E$goals_save_weekly(m, list(title = "x", week_start = "2027-03-08", monthly_plan_ids = p1)), "touches")
  expect_error(E$goals_save_weekly(m, list(title = "x", week_start = "2027-02-22", monthly_plan_ids = c(p1, p3))), "MP-2027-03-01")   # 22-28 Feb: Feb only
  E$goals_save_weekly(m, list(title = "Bid 2", week_start = "2027-02-22", monthly_plan_ids = p1))
  E$goals_save_weekly(m, list(title = "Bid 2 (edited)", week_start = "2027-02-22", monthly_plan_ids = p1), plan_id = "WP-2027-W08-01")
  w <- E$goals_load(m, "weekly", 2027); expect_equal(w$title[w$plan_id == "WP-2027-W08-01"], "Bid 2 (edited)"); expect_equal(nrow(w), 3L); ok()
})
test_that("planner links are optional, fill upward, and can be removed", {
  day("2027-02-09")
  r <- E$goals_link_save(m, "day_scheduler", "2027-02-09", "Workday plan", "2027-02-09", weekly = "WP-2027-W06-01")
  expect_equal(r$monthly, "MP-2027-02-01"); expect_equal(r$annual, "AG-2027-01")
  r2 <- E$goals_link_save(m, "exercise_log", "2027-02-09|Run", "Run 8 km", "2027-02-09", monthly = "MP-2027-02-02")
  expect_equal(sort(r2$annual), c("AG-2027-02", "AG-2027-03"))
  E$goals_link_save(m, "plan_items", "trip-7", "Brussels info day", "2027-02-11", annual = "AG-2027-01")
  E$goals_link_save(m, "city_events", "Info day|2027-02-11", "Info day", "2027-02-11", weekly = "WP-2027-W06-01")
  E$goals_link_save(m, "monthly_commitments", "12", "Send budget", "2027-02-20", monthly = "MP-2027-02-01")
  expect_null(E$goals_link_save(m, "day_scheduler", "2027-02-10", "no link", "2027-02-10"))   # nothing picked, nothing written
  expect_error(E$goals_link_save(m, "diet_log", "x"), "Unknown")
  L <- E$goals_load(m, "links", 2027); expect_equal(nrow(L), 5L)
  E$goals_link_save(m, "plan_items", "trip-7", "Brussels info day", "2027-02-11")   # unlink
  L <- E$goals_load(m, "links", 2027); expect_equal(nrow(L), 4L); expect_false("trip-7" %in% L$source_key); ok()
})
test_that("the tree shows annual -> monthly -> weekly with link and annex counts", {
  t <- E$goals_tree(m, 2027)
  expect_equal(nrow(t$annual), 3L); expect_equal(nrow(t$monthly), 3L); expect_equal(nrow(t$weekly), 3L)
  expect_equal(t$n_links$annual[["AG-2027-01"]], 3L)    # day plan (via weekly), event (via weekly), commitment (via monthly)
  expect_equal(t$n_links$weekly[["WP-2027-W06-01"]], 2L)
  h <- E$goals_tree_html(t)
  expect_match(h, "AG-2027-01"); expect_match(h, "2 annexes"); expect_match(h, "2027-W06"); expect_match(h, "February"); expect_match(h, "gl-unofficial")
  expect_match(E$goals_tree_html(list(annual = E$goals_empty("annual"))), "No annual goals yet")
  # a week numbered in the previous ISO year (28 Dec 2026 = 2026-W53) still sits under its January plan
  day("2026-12-28"); E$goals_save_monthly(m, 2027, list(title = "Jan", month = "2027-01", annual_goal_ids = "AG-2027-02"))
  E$goals_save_weekly(m, list(title = "Kick-off week", week_start = "2026-12-28", monthly_plan_ids = "MP-2027-01-01"))
  t <- E$goals_tree(m, 2027); expect_true("WP-2026-W53-01" %in% t$weekly$plan_id); expect_match(E$goals_tree_html(t), "2026-W53"); ok()
})
test_that("the planners' link box: off = nothing saved; on = saved with the picked plans", {
  day("2027-02-09"); saved <- NULL
  srv <- function(id) moduleServer(id, function(input, output, session) { s <- E$goal_link_server(input, session, m, function() as.Date("2027-02-09")); session$userData$s <- s })
  environment(srv) <- E
  shiny::testServer(srv, args = list(id = "x"), {
    session$setInputs(gl_on = FALSE)
    expect_null(session$userData$s("day_scheduler", "2027-02-12", "Day", "2027-02-12"))
    session$setInputs(gl_on = TRUE, gl_weekly = "WP-2027-W06-01", gl_monthly = NULL, gl_annual = NULL)
    r <- session$userData$s("day_scheduler", "2027-02-12", "Day plan 2027-02-12", "2027-02-12")
    expect_equal(r$annual, "AG-2027-01")
    n <- E$goals_link_events(session$userData$s, data.frame(event_name = c("Info day", "Expo"), event_date = c("2027-02-11", "2027-02-12")))
    expect_equal(n, 2L)
  })
  L <- E$goals_load(m, "links", 2027); expect_true(all(c("2027-02-12", "Info day|2027-02-11", "Expo|2027-02-12") %in% L$source_key)); ok()
})
test_that("1.4.70 personal development areas: required for official goals, 12 at most, coverage, lock, annex", {
  STORE2 <- new.env(); old_io <- E$GOALS_IO
  E$GOALS_IO <- list(ready = function(m) TRUE,
    read = function(m, k, year) { d <- STORE2[[k]]; if (is.null(d)) NULL else d[d$year == year, , drop = FALSE] },
    append = function(m, k, df) { STORE2[[k]] <- rbind(E$goals_shape(STORE2[[k]], k), E$goals_shape(df, k)); invisible(TRUE) })
  on.exit(E$GOALS_IO <- old_io)
  ar <- E$goals_dev_areas(); expect_equal(length(ar), 20L)
  expect_true(all(c("physical", "economic", "spirituality", "creativity", "influence", "love", "selfworth", "family", "meditation", "travel", "character", "focus", "rest_nutrition") %in% names(ar)))
  expect_false(any(c("intellectual", "mental") %in% names(ar)))
  expect_equal(ar[["intelligence"]], "Intelligence & Judgement")   # 1.4.73: renamed, same id (saved links unchanged)
  day("2027-01-05")
  expect_error(E$goals_save_annual(m, 2028, list(goal_type = "official", title = "No area")), "at least one personal development area")
  expect_error(E$goals_save_annual(m, 2028, list(goal_type = "official", title = "Bad", areas = "wealth")), "Unknown")
  E$goals_save_annual(m, 2028, list(goal_type = "unofficial", title = "Unofficial, no area"))   # optional for unofficial
  ids <- names(ar)
  for (i in 1:12) E$goals_save_annual(m, 2028, list(goal_type = "official", title = paste("Goal", i), areas = ids[c(i, if (i <= 8) i + 12)]))
  expect_error(E$goals_save_annual(m, 2028, list(goal_type = "official", title = "13th", areas = "love")), "already 12 official")
  t <- E$goals_tree(m, 2028); cv <- E$goals_coverage(t)
  expect_equal(cv$n_official, 12L); expect_equal(length(cv$missing), 0L); expect_true(cv$complete)
  expect_match(E$goals_coverage_html(cv), "All 20 personal development areas")
  expect_match(E$goals_status_html(E$goals_tree(m, 2028)), "Fully covered")
  expect_match(E$goals_tree_html(t), "Spirituality")
  # dropping one official goal frees a place and opens a gap
  g12 <- "AG-2028-13"; E$goals_save_annual(m, 2028, list(goal_type = "official", title = "Goal 12", areas = "selfworth", status = "Dropped"), goal_id = "AG-2028-13")
  cv <- E$goals_coverage(E$goals_tree(m, 2028)); expect_false(cv$complete); expect_equal(cv$n_official, 11L)
  E$goals_set_areas(m, 2028, "AG-2028-02", c("physical", "learning"))   # from Personal Development, before the lock
  expect_equal(E$goals_tree(m, 2028)$areas[["AG-2028-02"]], c("physical", "learning"))
  expect_error(E$goals_set_areas(m, 2028, "AG-2028-02", character(0)), "at least one")
  day("2028-02-02")
  expect_error(E$goals_set_areas(m, 2028, "AG-2028-02", "love"), "annex")
  E$goals_set_areas(m, 2028, "AG-2028-01", "love")   # unofficial: any time
  expect_error(E$goals_add_annex(m, 2028, "AG-2028-02", "areas", new_areas = "nope"), "Unknown")
  expect_equal(nrow(STORE2$annex %||% data.frame()), 0L)   # refused before anything was written
  E$goals_add_annex(m, 2028, "AG-2028-02", "Also serves Love", new_areas = c("physical", "learning", "love"))
  expect_equal(E$goals_tree(m, 2028)$areas[["AG-2028-02"]], c("physical", "learning", "love")); ok()
})
test_that("1.4.70 subcategories: yours under each area, mapped to monthly and weekly plans only", {
  STORE3 <- new.env(); old_io <- E$GOALS_IO
  E$GOALS_IO <- list(ready = function(m) TRUE,
    read = function(m, k, year) { d <- STORE3[[k]]; if (is.null(d)) NULL else d[d$year == year, , drop = FALSE] },
    append = function(m, k, df) { STORE3[[k]] <- rbind(E$goals_shape(STORE3[[k]], k), E$goals_shape(df, k)); invisible(TRUE) })
  on.exit(E$GOALS_IO <- old_io); day("2029-01-10")
  s1 <- E$goals_save_sub(m, "physical", "Strength", "2 gym sessions a week"); s2 <- E$goals_save_sub(m, "physical", "Running")
  s3 <- E$goals_save_sub(m, "love", "Partner time"); expect_equal(s1, "SC-physical-01"); expect_equal(s3, "SC-love-01")
  expect_error(E$goals_save_sub(m, "physical", "strength"), "already has")
  expect_error(E$goals_save_sub(m, "wealth", "x"), "Unknown")
  expect_error(E$goals_save_sub(m, "physical", " "), "name")
  E$goals_save_sub(m, "physical", "Strength training", sub_id = s1)   # rename keeps the id
  expect_equal(E$goals_subs(m)$name[E$goals_subs(m)$sub_id == s1], "Strength training")
  g <- E$goals_save_annual(m, 2029, list(goal_type = "official", title = "Fit", areas = "physical"))
  mp <- E$goals_save_monthly(m, 2029, list(month = "2029-03", title = "Base", annual_goal_ids = g, sub_ids = c(s1, s2)))
  expect_error(E$goals_save_monthly(m, 2029, list(month = "2029-03", title = "x", annual_goal_ids = g, sub_ids = "SC-nope-01")), "Not an active")
  wp <- E$goals_save_weekly(m, list(week_start = "2029-03-05", title = "Wk", monthly_plan_ids = mp, sub_ids = s3))
  t <- E$goals_tree(m, 2029)
  expect_equal(t$plan_subs[[paste0("monthly|", mp)]], c(s1, s2)); expect_equal(t$plan_subs[[paste0("weekly|", wp)]], s3)
  expect_match(E$goals_tree_html(t), "Partner time")
  expect_match(E$goals_sub_hint(t, s3, g), "Love is not among"); expect_equal(E$goals_sub_hint(t, s1, g), "")
  n0 <- nrow(STORE3$plan_subs); E$goals_save_monthly(m, 2029, list(month = "2029-03", title = "Base 2", annual_goal_ids = g, sub_ids = c(s2, s1)), plan_id = mp)
  expect_equal(nrow(STORE3$plan_subs), n0)   # same set: nothing written
  E$goals_save_sub(m, "physical", "Running", sub_id = s2, active = FALSE)   # removed: drops out of pickers and plans
  t <- E$goals_tree(m, 2029); expect_equal(t$plan_subs[[paste0("monthly|", mp)]], s1); expect_false(s2 %in% names(E$goals_sub_choices(t$subs)))
  E$goals_save_monthly(m, 2029, list(month = "2029-03", title = "Base 3", annual_goal_ids = g), plan_id = mp)   # none picked: cleared
  expect_equal(E$goals_tree(m, 2029)$plan_subs[[paste0("monthly|", mp)]], character(0)); ok()
})
test_that("1.4.71: 5 categories of 4, removed areas move, the status panel says what is missing", {
  STORE4 <- new.env(); old_io <- E$GOALS_IO
  E$GOALS_IO <- list(ready = function(m) TRUE,
    read = function(m, k, year) { d <- STORE4[[k]]; if (is.null(d)) NULL else d[d$year == year, , drop = FALSE] },
    append = function(m, k, df) { STORE4[[k]] <- rbind(E$goals_shape(STORE4[[k]], k), E$goals_shape(df, k)); invisible(TRUE) })
  on.exit(E$GOALS_IO <- old_io); day("2030-01-05")
  cs <- E$goals_dev_categories(); expect_equal(length(cs), 5L); expect_true(all(vapply(cs, function(c) length(c$areas), 0L) == 4L))
  expect_setequal(unlist(lapply(cs, function(c) unlist(c$areas))), names(E$goals_dev_areas()))
  expect_equal(unname(E$goals_area_category()[c("rest_nutrition", "character", "travel", "family", "focus")]), c("body", "mind", "intellect", "relationships", "work"))
  # a 1.4.70 row with removed areas: mental -> meditation, intellectual -> learning; an old subcategory moves too
  g <- E$goals_save_annual(m, 2030, list(goal_type = "official", title = "Old", areas = "physical"))
  STORE4$dev <- rbind(STORE4$dev, E$goals_shape(data.frame(link_id = "GD-999999999999999", created_at = Sys.time(), year = 2030L, goal_id = g, areas = "mental,intellectual,physical"), "dev"))
  expect_equal(E$goals_tree(m, 2030)$areas[[g]], c("meditation", "learning", "physical"))
  E$GOALS_IO$append(m, "subs", E$goals_row("subs", list(sub_id = "SC-mental-01", version = 1L, year = 0L, area_id = "mental", name = "Calm", description = "", active = TRUE, change_note = "created")))
  expect_equal(E$goals_subs(m)$area_id[E$goals_subs(m)$sub_id == "SC-mental-01"], "meditation")
  expect_equal(E$goals_check_areas("intellectual", "official"), "learning")
  h <- E$goals_status_html(E$goals_tree(m, 2030))
  expect_match(h, "Not fully covered yet"); expect_match(h, "Define 11 more official objectives"); expect_match(h, "Objective 12 &mdash; not defined yet")
  expect_match(h, "Missing areas: Health"); expect_match(h, "Body &amp; Health <span class=\"gd-cat-n\">1/4")
  cv <- E$goals_coverage(E$goals_tree(m, 2030)); expect_equal(cv$by_cat$body$served, 1L); expect_equal(cv$by_cat$mind$served, 1L); expect_equal(length(cv$missing), 17L); ok()
})
test_that("1.4.74: matrix usage, balance, month and week calendars Monday to Sunday, period statistics", {
  STORE5 <- new.env(); old_io <- E$GOALS_IO
  E$GOALS_IO <- list(ready = function(m) TRUE,
    read = function(m, k, year) { d <- STORE5[[k]]; if (is.null(d)) NULL else d[d$year == year, , drop = FALSE] },
    append = function(m, k, df) { STORE5[[k]] <- rbind(E$goals_shape(STORE5[[k]], k), E$goals_shape(df, k)); invisible(TRUE) })
  on.exit(E$GOALS_IO <- old_io); day("2031-01-05")
  g1 <- E$goals_save_annual(m, 2031, list(goal_type = "official", title = "A", areas = "physical,economic"))
  g2 <- E$goals_save_annual(m, 2031, list(goal_type = "official", title = "B", areas = "physical,love"))
  g3 <- E$goals_save_annual(m, 2031, list(goal_type = "official", title = "C", areas = "physical"))
  t <- E$goals_tree(m, 2031); U <- E$goals_usage(t)
  expect_equal(U$usage[["physical"]], 3L); expect_equal(U$links, 5L); expect_equal(U$over_at, 3L)
  expect_equal(U$state[["physical"]], "over"); expect_equal(U$state[["love"]], "ok"); expect_equal(U$state[["health"]], "none")
  h <- E$goals_matrix_html(t); expect_match(h, "Objective 4|4</span> <i>not defined yet"); expect_match(h, "gx-u gx-over")
  expect_match(E$goals_stats_html(t), "Over-used areas")
  mp <- E$goals_save_monthly(m, 2031, list(month = "2031-01", title = "M", annual_goal_ids = g2))
  wp <- E$goals_save_weekly(m, list(week_start = "2031-01-13", title = "W", monthly_plan_ids = mp))
  E$goals_link_save(m, "exercise_log", "x1", "Run 5 km", "2031-01-15", weekly = wp)
  E$goals_link_save(m, "city_events", "x2", "Talk", "2031-01-19", annual = g1)
  t <- E$goals_tree(m, 2031); col <- E$goals_goal_colors(t$annual)
  it <- E$goals_cal_items(t, as.Date("2031-01-13"), as.Date("2031-01-19")); expect_equal(nrow(it), 2L); expect_equal(it$goals[[1]], g2)   # via the weekly -> monthly plan
  mh <- E$goals_month_cal_html(t, 2031, 1)
  expect_match(mh, "January 2031"); expect_match(mh, "<div>Mon</div><div>Tue</div>"); expect_match(mh, "<div class=\"gc-dn\">29</div>")   # starts Mon 29 Dec 2030
  expect_match(mh, "Workout</span> Run 5 km"); expect_match(mh, col[[g2]], fixed = TRUE)
  wh <- E$goals_week_cal_html(t, as.Date("2031-01-13"))
  expect_match(wh, "13 Jan &ndash; 19 Jan 2031"); expect_match(wh, "<b>Mon</b> 13 Jan"); expect_match(wh, "<b>Sun</b> 19 Jan"); expect_match(wh, "Talk")
  st <- E$goals_period_stats_html(t, as.Date("2031-01-13"), as.Date("2031-01-19"), "week"); expect_match(st, "2 / 3"); expect_match(st, "on 2 of 7 days")
  expect_match(E$goals_period_stats_html(t, as.Date("2031-01-01"), as.Date("2031-01-31"), "month"), "Monthly plans"); ok()
})
cat(sprintf("test_goals: all %d groups passed\n", n_ok))
