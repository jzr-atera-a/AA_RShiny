# 1.8.0: whole-life cost per site and estate; RAID log, timesheets, budget, Monitoring Officer pack.

test_that("whole-life cost adds up and follows the inputs", {
  inp <- cost_inputs()
  s <- site_whole_life(4, 2, inp)
  expect_equal(s$hardware, 4 * 2350 + 2 * 1700 + 800)
  expect_equal(s$upfront, s$hardware + s$survey + s$install)
  expect_equal(s$flows$total[1], s$upfront); expect_equal(nrow(s$flows), 8)
  expect_equal(s$flows$replacement[6], s$hardware + s$install)          # nodes replaced in year 5 of 7
  expect_lt(s$npv, s$total)                                               # discounting
  inp2 <- inp; inp2$reuse_share$value <- 0.5
  expect_equal(site_whole_life(4, 2, inp2)$hardware, (4 * 2350 + 2 * 1700) * 0.5 + 800)
  stored <- list(subscription_gbp = list(value = 9000, basis = "agreed"))
  i3 <- cost_inputs(stored); expect_equal(cost_v(i3, "subscription_gbp"), 9000); expect_false("subscription_gbp" %in% cost_assumptions(i3))
  expect_true("subscription_gbp" %in% cost_assumptions(inp))
  sp <- plan_siting(site_hurn, max_sensors = 6)
  w <- site_whole_life_from_layout(sp$layout, inp); expect_equal(w$n_camera + w$n_acoustic, nrow(sp$layout))
})

test_that("the estate covers 125 sites with a pilot first", {
  e <- estate_rollout(site_whole_life(4, 2), pilot = 3, per_year = 30, start_year = 2028)
  expect_equal(e$sites, 125); expect_equal(sum(e$schedule$new_sites), 125); expect_equal(e$schedule$new_sites[1], 3)
  expect_equal(utils::tail(e$schedule$live_sites, 1), 125); expect_equal(e$schedule$year[1], 2028)
  expect_true(all(diff(e$by_type$cameras) >= 0))
})

test_that("RAID log starts from the Q10 register; ids follow the type", {
  d <- raid_df(RAID_DEFAULT)
  expect_equal(sum(d$type == "Risk"), 8); expect_true(any(grepl("12 February", d$title)))
  expect_equal(d$likelihood[d$id == "R1"], "H"); expect_equal(raid_next_id(RAID_DEFAULT, "Risk"), "R9")
  expect_equal(raid_next_id(RAID_DEFAULT, "Action"), "A1"); expect_equal(raid_next_id(RAID_DEFAULT, "Decision"), "D2")
})

test_that("timesheets and costs against the plan and the Q12 budget", {
  expect_equal(sum(PROJECT_ROLES$plan_feb[PROJECT_ROLES$kind == "labour"]), 33); expect_equal(sum(PROJECT_ROLES$plan_mar[PROJECT_ROLES$kind == "labour"]), 33)
  expect_equal(sum((PROJECT_ROLES$plan_feb + PROJECT_ROLES$plan_mar)[PROJECT_ROLES$kind == "labour"] * PROJECT_ROLES$rate_gbp[PROJECT_ROLES$kind == "labour"]), 42820)
  expect_equal(sum(BUDGET_EX_VAT), 66000); expect_equal(sum(MILESTONES_PLAN$payment_inc_vat), 79200)
  ts <- ts_df(list(list(date = "2027-02-02", person = "Joseph Zubizarreta", role = PROJECT_ROLES$role[1], task = WP_TASKS[1], days = 1),
                   list(date = "2027-03-03", person = "Nexus Nine Ltd", role = PROJECT_ROLES$role[4], task = WP_TASKS[8], days = 1)))
  cs <- costs_df(list(list(date = "2027-02-03", supplier = "FLIR", category = "Materials", amount_ex_vat = 1100, reference = "INV-1", milestone = "M1")))
  s <- timesheet_summary(ts); expect_equal(s$`Actual Feb`[1], 1); expect_equal(s$`Actual Mar`[4], 1)
  b <- budget_vs_actual(ts, cs)
  expect_equal(b$Actual[b$Category == "Labour"], 800); expect_equal(b$Actual[b$Category == "Subcontracting"], 650); expect_equal(b$Actual[b$Category == "Materials"], 1100)
})

test_that("the Monitoring Officer pack has the month's files and a summary", {
  ts <- ts_df(list(list(date = "2027-02-02", person = "Joseph Zubizarreta", role = PROJECT_ROLES$role[1], task = WP_TASKS[1], days = 1),
                   list(date = "2027-03-03", person = "Dr. Navid Vatani", role = PROJECT_ROLES$role[2], task = WP_TASKS[6], days = 0.5)))
  cs <- costs_df(list(list(date = "2027-02-03", supplier = "FLIR", category = "Materials", amount_ex_vat = 1100, reference = "INV-1", milestone = "M1")))
  d <- tempfile("mo")
  f <- mo_pack_files(d, "2027-02", ts, cs, RAID_DEFAULT, list(M1 = list(status = "done")), c("Two camera nodes"), list(fusion_ntp = TRUE))
  expect_setequal(basename(f), c("timesheets_2027-02.csv", "costs_2027-02.csv", "raid_log.csv", "budget_vs_actual.csv", "evidence_pack_2027-02.md"))
  expect_equal(nrow(utils::read.csv(file.path(d, "timesheets_2027-02.csv"))), 1)
  md <- paste(readLines(file.path(d, "evidence_pack_2027-02.md")), collapse = "\n")
  expect_match(md, "February 2027"); expect_match(md, "M1 Sensor nodes built"); expect_match(md, "done"); expect_match(md, "\\[x\\] Fusion hub")
  expect_match(md, "Two camera nodes"); expect_match(md, "R1 Bird and clutter")
})

test_that("the siting planner always includes cameras (acoustic cannot start a track)", {
  sp <- plan_siting(site_hurn, target = 0.85, max_sensors = 10)
  expect_gte(sum(sp$layout$type == "camera"), 2)
  expect_equal(sum(plan_siting(site_hurn, target = 0.85, max_sensors = 10, min_cameras = 0)$layout$type == "camera"), 0)   # the old behaviour, on request
})
