# R/utils_contract.R
# ===============================================================================
# Contract objectives from the Analytics Delivery Agreement, Draft 2
# (23 Dec 2026, under negotiation): results (1% committed, 5% target),
# Schedule 1 deliverables, Schedule 3 data exchanges, Schedule 4 acceptance,
# Schedule 5 measurement rules and savings path, Final Report countdown.
# Fee and payment content lives only in the Atera Internal pages (clause 11.6).
# ===============================================================================

CONTRACT_NOTE <- "Per the Analytics Delivery Agreement, Draft 2 (23 Dec 2026) \u2013 still under negotiation; Atera has asked to treat 1% as a committed milestone, not a guarantee."
contract_badge <- function() tags$span(class = "risk-badge", style = "background:#667eea;", "DRAFT 2 CONTRACT")

# -- Schedule 1: what Atera delivers ---------------------------------------------
DELIVERABLES <- data.frame(
  id = sprintf("J%d", 1:14),
  phase = c(rep("Phase 1", 7), rep("Phase 2", 7)),
  name = c("Unit map and gap log", "Measure definitions", "Quick-savings shortlist", "Baseline for Unchanged Units",
           "Working sessions (Spanish)", "Measurement plan", "Fuel-transition data pack", "Verified data",
           "Baseline for Changed Units", "Twin accuracy test", "Fuel cost per tonne", "Choice of changes",
           "Weekly savings report", "Final savings report"),
  what = c("Changed and Unchanged Units, reviewed ranges, gaps in tags or data",
           "Fuel, electricity and fuel cost per tonne of nickel, each with tags and formula",
           "Each saving with fuel and cost value, confidence range and steps to apply",
           "Energy and fuel per t Ni by Unit, from 12-24 months of history",
           "Sessions with Site engineers and operators",
           "Schedule 5 applied to each Unit: Changed-Unit baseline plan, accuracy limits, smallest provable saving",
           "Hourly fuel demand and other data for a future change of fuel",
           "Real data checked with Site engineers, with a quality log",
           "Baseline from stable post-Retrofit data, agreed with Site engineers",
           "Accuracy limits, shifts to replay, pass/fail per Unit",
           "The daily calculation behind Digital2win's view",
           "Changes to recommend each week, ranked by net effect, inside quality limits",
           "Net Savings to date, progress to 1% and 5%, uncertainty, net value",
           "Verified Net Savings vs 1% and 5%, first-year value, evidence for every figure"),
  start = as.Date(c("2027-01-18", "2027-02-08", "2027-02-08", "2027-02-08", "2027-02-08", "2027-03-08", "2027-03-22",
                    "2027-04-05", "2027-04-12", "2027-04-09", "2027-04-12", "2027-04-16", "2027-04-23", "2027-05-17")),
  due = as.Date(c("2027-02-05", "2027-02-26", "2027-03-05", "2027-03-05", "2027-03-05", "2027-04-01", "2027-05-28",
                  "2027-04-09", "2027-04-16", "2027-04-16", "2027-04-15", "2027-05-26", "2027-05-28", "2027-05-28")),
  due_text = c("27 Jan; gap log 5 Feb", "26 Feb", "5 Mar", "5 Mar", "8 Feb \u2013 5 Mar", "Draft 17 Mar; final 1 Apr",
               "1 Apr; completed 28 May", "9 Apr", "16 Apr", "16 Apr", "15 Apr", "16 Apr, then every Wednesday",
               "Every Friday from 23 Apr", "Draft 26 May; final 28 May"),
  criterion = c("1.1", "1.2", "1.3", "1.3", "\u2013", "1.4, 1.5", "\u2013", "2.3", "2.1", "2.2", "2.3", "2.4", "2.4", "2.5"),
  stringsAsFactors = FALSE)

# -- Schedule 4: acceptance criteria ------------------------------------------------
ACCEPT_D2 <- data.frame(
  no = c("1.1", "1.2", "1.3", "1.4", "1.5", "2.1", "2.2", "2.3", "2.4", "2.5"),
  phase = c(rep("Phase 1", 5), rep("Phase 2", 5)),
  criterion = c("Unit map covers every dryer, kiln and furnace; each gap logged with its effect",
                "Every measure has a formula, its tags and an owner at the Site",
                "Quick-savings shortlist and Unchanged-Unit Baseline complete (where history arrived on time)",
                "Savings method run end to end on simulated shifts, giving the known answer",
                "Measurement plan states accuracy limits, smallest provable saving, how 1% is proved and 5% tracked",
                "Baselines reproduce recorded energy and fuel within the agreed accuracy limits",
                "Twin tested on the selected shifts, with a clear result for each Unit",
                "Every savings figure traces to its Historian tag or Site record and can be recalculated",
                "Ranked changes and weekly results delivered by the Schedule 3 dates",
                "Final savings report complete; results signed off by Site engineers or an independent professional"),
  evidence = c("Unit map, gap log", "Measure definitions", "Both documents", "Dry-run record", "Measurement plan",
               "Accuracy test", "Test record", "Recalculation", "Exchange record", "Signed results"),
  confirms = c("Site engineers", "Site engineers", "Site engineers", "Modelling lead", "Supplier",
               "Site engineers", "Digital2win", "Modelling lead", "Supplier", "Site engineers / independent"),
  stringsAsFactors = FALSE)

# -- Schedule 3: the 20 data exchanges ---------------------------------------------
EXCHANGES <- data.frame(
  id = sprintf("X%d", 1:20),
  what = c("Tag list, units, ranges, Retrofit information", "Unit map and reviewed ranges", "Simulated data set (labelled)",
           "History for Unchanged Units (connection or file export)", "Fuel-demand and process inputs for the Twin",
           "Scenario results on simulated shifts", "Measure definitions: formula, tags, units", "Decision Log structure and sample",
           "Ranked scenarios and gas-curtailment operating points", "Tags needed, then the fixed list of read calls",
           "Draft accuracy limits and shift rules", "Real data feed and completeness report", "Data quality log with fixes",
           "Shifts to replay and proposed limits", "Twin replay results, then the test result", "Fuel cost per tonne calculation",
           "Scenario results on real data", "Ranked changes, expected saving and limits", "Decision Log export, uptake, availability",
           "Weekly savings result, progress to 1% and 5%"),
  from = c("Supplier", "Atera", "Digital2win", "Digital2win", "Atera", "Digital2win", "Atera", "Digital2win", "Atera", "Atera",
           "Atera", "Digital2win", "Atera", "Atera", "Digital2win", "Atera", "Digital2win", "Atera", "Digital2win", "Atera"),
  to = c("Both partners", "Digital2win", "Atera", "Atera", "Digital2win", "Atera + modelling lead", "Digital2win", "Atera",
         "Digital2win", "Digital2win", "Digital2win", "Atera", "Digital2win", "Digital2win", "Atera", "Digital2win",
         "Atera + modelling lead", "Digital2win", "Atera + Supplier", "Digital2win + Supplier"),
  date = as.Date(c("2027-01-15", "2027-01-27", "2027-02-05", "2027-02-05", "2027-02-12", "2027-02-19", "2027-02-26", "2027-02-26",
                   "2027-03-03", "2027-03-10", "2027-03-17", "2027-04-07", "2027-04-09", "2027-04-09", "2027-04-13", "2027-04-15",
                   "2027-04-14", "2027-04-16", "2027-04-22", "2027-04-23")),
  when = c("15 Jan", "27 Jan", "5 Feb", "\u2264 3 WD after connection; by 5 Feb", "12 Feb", "19 Feb; full set 26 Feb", "26 Feb",
           "26 Feb", "3 Mar", "Tags 10 Mar; list 17 Mar", "17 Mar", "7 Apr, then daily", "9 Apr; fixes by 13 Apr", "9 Apr",
           "13 Apr; test 14 Apr; retest 16 Apr", "15 Apr; displayed 20 Apr", "14 Apr; then Tue 12:00", "16 Apr; then Wed 17:00",
           "Daily; reconciled Thu from 22 Apr", "Fri 12:00 from 23 Apr"),
  recurring = c(rep(FALSE, 11), TRUE, FALSE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE),
  check = c("Every dryer, kiln and furnace covered", "Names match the Historian tags", "Tags, units, time steps complete",
            "12-24 months, hourly or finer", "Values inside reviewed ranges", "Energy and mass balances close",
            "Each formula runs on the simulated plant", "Unit, change, time applied/ended, approver", "Each can be shown as a Recommendation",
            "Every tag needed is on the list", "Can be tested on the Twin", "No unexplained gaps; sample matches Historian",
            "Each issue has an owner and a date", "Data for each shift complete", "Bias and CV(RMSE) per Unit",
            "Screen matches Atera's figure", "Run on the current calibration", "Shown to operators within 1 WD",
            "Each change has start and end time", "Changes and dates match the Decision Log"),
  stringsAsFactors = FALSE)
EXCHANGES$phase <- ifelse(EXCHANGES$date < as.Date("2027-04-05"), "Phase 1", "Phase 2")

COUNTDOWN <- data.frame(
  date = as.Date(c("2027-05-21", "2027-05-24", "2027-05-26", "2027-05-27", "2027-05-28", "2027-06-11")),
  who = c("Atera", "Digital2win", "Atera", "Supplier", "Supplier", "All"),
  step = c("Outline and open questions shared", "Final data set and Decision Log frozen (12:00); Platform sections",
           "Full draft of savings results, checked by modelling lead", "Supplier comments; partners answer same day",
           "Final Report issued to the Client", "Latest planned date (reserve)"),
  stringsAsFactors = FALSE)

GATES <- data.frame(
  date = as.Date(c("2027-02-05", "2027-03-05", "2027-03-19", "2027-04-01", "2027-04-09", "2027-04-16", "2027-04-19", "2027-05-07", "2027-05-28")),
  label = c("Simulated plant running", "Savings path milestone 1", "Acceptance evidence complete", "Phase 1 accepted; milestone 2",
            "Real data verified", "Baseline agreed, Twin calibrated; milestone 3", "First Recommendations", "Savings path milestone 4", "Final Report"),
  stringsAsFactors = FALSE)

MILESTONES_D2 <- data.frame(
  no = 1:5,
  when = c("By 5 Mar", "By 1 Apr", "By 16 Apr", "On 7 May", "Weekly to 28 May"),
  date = as.Date(c("2027-03-05", "2027-04-01", "2027-04-16", "2027-05-07", "2027-05-28")),
  show = c("List of possible changes with combined estimated net saving of [5%] or more (or the gap and how to close it)",
           "A plan that can prove 1% in the time available, incl. on/off comparisons agreed with Operations",
           "First changes for launch with combined estimated net saving of at least [2%] on real data",
           "Net Savings to date of at least 1%, or a joint recovery plan; updated forecast against 5%",
           "Progress towards 1% and 5%, and the next changes to add"),
  d2w = c("Scenario results", "Decision Log records of on/off periods", "Calibrated Twin and scenarios", "Uptake, with reasons for refusals", "New scenarios"),
  atera = c("Ranking, values and confidence ranges", "Smallest provable saving, by Unit", "Baselines and ranked changes",
            "Result to date and its uncertainty", "New ranked changes and result"),
  stringsAsFactors = FALSE)

MEAS_RULES <- data.frame(
  rule = c("Method", "What counts", "Net Savings", "Period", "Prices", "Percentage", "Uncertainty test", "Checking"),
  text = c("Site meters, Unit by Unit, IPMVP Option B; calibrated Twin as Baseline (Option D) if post-Retrofit data is too short",
           "Only Accepted Recommendations in the Decision Log, on the Unit affected, with every quality indicator in limits; APC, Retrofit, Site initiatives, new equipment and fuel changes excluded",
           "Energy and fuel saved across the whole line, less any loss of production, Ni recovery, quality or rise in other costs caused; moving energy between Units is not a saving",
           "Every operating day with at least one Accepted Recommendation in use, to the final data freeze (or extension); full stops excluded",
           "Average prices the Site actually paid in the period",
           "Net Savings \u00f7 Baseline cost of drying and calcining fuel for the same days \u00d7 100",
           "Uncertainty of the total saving < 50% of that saving at 68% confidence (ASHRAE Guideline 14), on the total, not per Recommendation",
           "Atera calculates, the modelling lead checks, Site engineers or an independent professional sign off; nobody paid by the result signs off"),
  stringsAsFactors = FALSE)

MEETINGS <- data.frame(
  meeting = c("Technical call, Phase 1 (Tue)", "Technical calls, Phase 2 (Tue + Thu)", "Weekly call with the Supplier", "Joint review before each gate"),
  minutes_per_week_p1 = c(30, 0, 30, 0), minutes_per_week_p2 = c(0, 60, 30, 0), stringsAsFactors = FALSE)

# -- Simulated contract result (Schedule 5 applied to the Phase 2 rehearsal) --------
contract_result <- function(gas_price = 25, power_price = 90) {
  fu <- c("DRY1", "DRY2", "KLN1", "KLN2")
  acc <- unique(P2$decisions$date[P2$decisions$decision == "Accepted"])
  rows <- do.call(rbind, lapply(UNITS$unit, function(u) {
    d <- P2M[[u]]$d; d <- d[d$date >= ADVICE_START, ]
    data.frame(date = d$date, unit = u, fuel = u %in% fu, base = d$baseline * d$feed_t, saved = d$saving, stringsAsFactors = FALSE)
  }))
  rows$counted <- rows$date %in% acc
  rows$value <- ifelse(rows$fuel, rows$saved * gas_price, rows$saved / 1000 * power_price)
  rows$base_cost <- ifelse(rows$fuel, rows$base * gas_price, 0)
  # power savings count only if distinguishable from noise (Schedule 5 para 7 on the total)
  ps <- phase2_summary(gas_price, power_price)
  power_ok <- ps$p[ps$unit %in% c("EF1", "EF2")] < 0.05
  rows$value[!rows$fuel & !(rows$unit %in% c("EF1", "EF2")[power_ok])] <- 0
  c1 <- rows[rows$counted, ]
  day <- aggregate(cbind(value, base_cost) ~ date, data = c1, FUN = sum)
  day <- day[order(day$date), ]
  day$cum_pct <- 100 * cumsum(day$value) / cumsum(day$base_cost)
  deductions <- 0  # simulated recovery and quality stayed within band: no loss caused by an Accepted Recommendation
  net <- sum(day$value) - deductions
  list(days = day, n_days = nrow(day), energy_value = sum(day$value), deductions = deductions, net = net,
       base_cost = sum(day$base_cost), result_pct = 100 * net / sum(day$base_cost), fsu = FUELM$fsu,
       avg_base_day = mean(day$base_cost))
}

# -- Route from 1% to 5%: change families and their line-level potential ----------
change_families <- function() {
  qs <- quick_savings()
  kiln_share <- 0.86; dryer_share <- 0.14
  data.frame(
    family = c("Kiln burner / O2 retune", "Kiln crew practice to median", "Kiln feed-rate balance", "Dryer moisture target",
               "Dryer crew practice to median", "Dryer load shift to Dryer 1", "Calcine temperature trade-off (net)",
               "Further changes from new scenarios"),
    potential = c(2.8 * kiln_share, qs$saving_pct[1] * kiln_share, 0.8 * kiln_share, 2.0 * dryer_share,
                  qs$saving_pct[2] * dryer_share, qs$saving_pct[4] * dryer_share,
                  100 * qs$usd_yr[5] / (CONTEXT$fuel_need * 25 * 365), 1.0),
    source = c("Simulated Phase 2 effect", "Quick-savings analysis", "Simulated Phase 2 effect", "Simulated Phase 2 effect",
               "Quick-savings analysis", "Quick-savings analysis", "Quick-savings analysis (needs Twin test)", "Assumption: Digital2win scenarios"),
    in_pilot = c(TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE),
    stringsAsFactors = FALSE)
}
