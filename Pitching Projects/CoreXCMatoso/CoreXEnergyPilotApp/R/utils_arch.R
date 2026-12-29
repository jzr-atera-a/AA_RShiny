# R/utils_arch.R - content for the "Data & Compute Architecture" pages and the data lineage page.
# Every diagram is a flow_spec() (R/utils_flow.R) and is checked by tests/validate.R.
# Components come from the Digital2win proposal (Atelier, i3X, twin), the Draft 2 agreement (Schedules 3-5)
# and the app's own calculations. Figures quoted in step text are computed from the app's SIMULATED data.

ARCH_NOTE <- paste("Architecture as proposed by Digital2win (Atelier platform, i3X read layer, digital twin) and set out in",
                   "Draft 2 of the Analytics Delivery Agreement (still under negotiation). Components on the Digital2win side are to be",
                   "confirmed by Digital2win; figures are from the app's simulated data.")

# ------------------------------------------------------------------------------------------------
# 1. Reference architecture: from site data to a signed-off result
# ------------------------------------------------------------------------------------------------
ARCH_REF <- flow_spec(
  "From site data to a signed-off result",
  c(site = "Site sources", ingest = "Data layer (Digital2win)", qual = "Checks and stores", calc = "Analytics and models", out = "Decisions and reporting"),
  list(
    fnode("pi", "PI historian", "fuel, power, feed, O2 and temperatures by unit", "store", "site", 1),
    fnode("lims", "Laboratory (LIMS)", "ore moisture, Ni grade, calcine C, slag Ni", "store", "site", 2),
    fnode("elec", "Electricity by area", "furnaces, kiln drives, fans; tariff", "store", "site", 3),
    fnode("recs", "Site records", "fuel deliveries, change register, maintenance", "store", "site", 4),
    fnode("ops", "Shift operators", "accept or decline each change", "actor", "site", 5),
    fnode("i3x", "i3X read layer", "open, vendor-neutral read calls (X10)", "gateway", "ingest", 1),
    fnode("atl", "Atelier platform", "data path, screens, Decision Log", "service", "ingest", 2),
    fnode("twin", "Digital twin", "scenario runs on simulated and real data", "model", "ingest", 4),
    fnode("dq", "Data quality checks", "gaps, stuck values, range, steps (X12, X13)", "guard", "qual", 2),
    fnode("ws", "Project workspace", "client environment, versioned files", "store", "qual", 3),
    fnode("dlog", "Decision Log", "change, unit, time applied and ended (X19)", "store", "qual", 5),
    fnode("base", "Unit baselines", "expected energy per unit and day", "model", "calc", 3),
    fnode("opt", "Optimisation and checks", "modelling lead ranks the options", "model", "calc", 4),
    fnode("meas", "Measurement engine", "Schedule 5: counted days, prices, uncertainty", "process", "calc", 5),
    fnode("scr", "Recommendation screen", "ranked changes shown to operators (X18)", "service", "out", 4),
    fnode("rep", "Weekly report", "Net Savings, progress to 1% and 5% (X20)", "service", "out", 5),
    fnode("sign", "Check and sign-off", "Site engineers or an independent professional", "guard", "out", 6)),
  list(
    fedge("pi", "i3x", "hourly tags"), fedge("i3x", "atl", "real data feed (X12)"), fedge("lims", "atl", "lab results"),
    fedge("elec", "atl", "power by area"), fedge("atl", "dq", "completeness report"), fedge("dq", "ws", "verified data (J8)"),
    fedge("recs", "ws", "files and registers"), fedge("ws", "base", "history and new days"),
    fedge("base", "twin", "process inputs (X5)", "control"), fedge("twin", "opt", "scenario results (X17)", "event"),
    fedge("opt", "scr", "ranked changes", "control"), fedge("scr", "ops", "shown within 1 WD", "control"),
    fedge("ops", "dlog", "decision", "event"), fedge("dlog", "meas", "daily export"), fedge("base", "meas", "expected energy"),
    fedge("meas", "opt", "what worked", "feedback"), fedge("meas", "rep", "weekly result"), fedge("rep", "sign", "evidence")),
  list(
    fstep("Data stays at its source", "The PI historian, the laboratory, electricity meters and site records remain the systems of record; nothing is re-keyed by hand.",
          c("pi", "lims", "elec", "recs")),
    fstep("Read through an open layer", "Tags are read through i3X on a fixed list of read calls, so the analytics do not depend on one vendor's connector; lab and power data join in Atelier.",
          c("pi", "i3x", "atl", "lims", "elec"), c("pi>i3x", "i3x>atl", "lims>atl", "elec>atl")),
    fstep("Check before use", "Every daily feed is checked for gaps, stuck values, range and step changes; only verified data and site registers reach the project workspace.",
          c("atl", "dq", "ws", "recs"), c("atl>dq", "dq>ws", "recs>ws")),
    fstep("Baselines per unit", "Expected energy for each of the six units comes from 12 to 24 months of history, tested on held-out days before it is frozen.",
          c("ws", "base"), c("ws>base")),
    fstep("Scenarios and optimisation", "The twin runs scenarios on the current calibration; the modelling lead ranks options and checks them independently.",
          c("base", "twin", "opt"), c("base>twin", "twin>opt")),
    fstep("Advice, then a human decision", "Ranked changes go to the operators' screen; each accept or decline is written to the Decision Log with its start and end time.",
          c("opt", "scr", "ops", "dlog"), c("opt>scr", "scr>ops", "ops>dlog")),
    fstep("Measure what was accepted", "Only Accepted Recommendations on counted days are measured, against the baseline of the unit affected; results feed back into the next ranking.",
          c("dlog", "meas", "base", "opt"), c("dlog>meas", "base>meas", "meas>opt")),
    fstep("Report and sign off", "Atera calculates, the modelling lead checks and Site engineers or an independent professional sign off; nobody paid by the result signs off.",
          c("meas", "rep", "sign"), c("meas>rep", "rep>sign"))),
  caption = "Lanes are layers; boxes are coloured by kind. Dashed links are control, event or feedback. Press Play or click the diagram.")

ARCH_LAYERS <- layer_df(
  "Site sources", "PI historian, LIMS, electricity meters, site records", "Hourly tags, shift lab results, power by area, deliveries and change dates", "Systems of record stay where they are; the pilot reads, it never writes back",
  "Data layer", "i3X read layer", "Fixed list of read calls agreed in X10", "Open, vendor-neutral access; the list makes the data scope auditable",
  "Data layer", "Atelier platform", "Real data feed (X12), screens, Decision Log", "One place where operators see advice and record decisions",
  "Data layer", "Digital twin", "Scenario runs; calibration factors per unit", "Tests changes before the plant sees them; can act as baseline (IPMVP Option D)",
  "Checks and stores", "Data quality checks", "Completeness report, quality log with owners (X13)", "A saving computed on bad data is not a saving",
  "Checks and stores", "Project workspace", "Verified data, baselines, measure definitions, versioned files", "Work happens in the client environment, with a named account (clause 11.2)",
  "Checks and stores", "Decision Log", "Change, unit, time applied and ended, approver (X8, X19)", "Single source of truth for what counts under Schedule 5",
  "Analytics and models", "Unit baselines", "Expected energy per unit and day, model version", "Savings are actual minus expected, unit by unit (IPMVP Option B)",
  "Analytics and models", "Optimisation and checks", "Ranked options, expected saving and limits", "Independent ranking and checks by the modelling lead",
  "Analytics and models", "Measurement engine", "Counted days, Net Savings, uncertainty", "Applies Schedule 5 the same way every week",
  "Decisions and reporting", "Recommendation screen, weekly report, sign-off", "Ranked changes (X18), weekly result (X20), evidence pack", "Operators decide; the Site signs off the result")

ARCH_DECISIONS <- list(
  dcard("Open read layer", "Reading through i3X on a fixed list of calls keeps the data scope explicit and avoids lock-in to one connector.", "#0891B2"),
  dcard("Checks before baselines", "Gaps, stuck values and unit errors are logged with an owner before any model sees the data, so problems are fixed at source.", "#E11D48"),
  dcard("Unit by unit", "Savings are measured on site meters for each unit (IPMVP Option B); moving energy between units is not a saving.", "#16A34A"),
  dcard("The Decision Log decides what counts", "Only Accepted Recommendations recorded with start and end times are measured. Advice nobody applied cannot be claimed.", "#D97706"),
  dcard("Three different people", "Atera calculates, the modelling lead checks, the Site signs off: the separation in Schedule 5 is built into the architecture.", "#7C3AED"),
  dcard("Versioned, in the client workspace", "Baselines, definitions and limits are files with versions in the client environment; a change needs a new version and a note.", "#4F46E5"))

ARCH_RISKS <- data.frame(
  Risk = c("Feed gaps or late data", "Tag mapping or unit errors", "Lab results arrive late", "Overlap with APC or site initiatives", "Twin bias on real data", "Low uptake by operators"),
  `Where it bites` = c("Data layer", "Checks and stores", "Analytics and models", "Measurement engine", "Digital twin", "Recommendation screen"),
  `Design response` = c("Completeness report every day (X12); unresolved hours are excluded, not filled",
                        "Unit map and reviewed ranges (X2); step-change test on flows",
                        "Shift-level joins; quality deductions applied when results arrive",
                        "Change register and APC log; overlapping days are not counted",
                        "Replay test with limits per unit before use (J10)",
                        "Weekly uptake in the report; ranking favours changes operators keep"),
  check.names = FALSE, stringsAsFactors = FALSE)

# Who does what for each component: P = provides, R = runs, C = checks, S = signs off
ARCH_RACI <- local({
  comp <- c("PI historian and LIMS", "i3X read layer", "Atelier platform", "Digital twin", "Data quality checks", "Project workspace",
            "Unit baselines", "Optimisation", "Decision Log", "Measurement engine", "Weekly report", "Sign-off")
  parties <- c("Site", "Digital2win", "Atera", "Modelling lead", "Supplier")
  m <- matrix("", length(comp), length(parties), dimnames = list(comp, parties))
  set <- function(r, p, v) m[r, p] <<- v
  set(1, "Site", "P"); set(2, "Digital2win", "R"); set(2, "Atera", "C"); set(3, "Digital2win", "R"); set(4, "Digital2win", "R"); set(4, "Atera", "C"); set(4, "Modelling lead", "C")
  set(5, "Atera", "R"); set(5, "Digital2win", "C"); set(5, "Site", "C"); set(6, "Site", "P"); set(6, "Atera", "R")
  set(7, "Atera", "R"); set(7, "Site", "C"); set(8, "Modelling lead", "R"); set(8, "Atera", "C")
  set(9, "Site", "P"); set(9, "Digital2win", "R"); set(9, "Atera", "C"); set(9, "Supplier", "C")
  set(10, "Atera", "R"); set(10, "Modelling lead", "C"); set(11, "Atera", "R"); set(11, "Supplier", "C"); set(12, "Site", "S"); set(12, "Modelling lead", "C")
  m
})

# Which architecture layer each Schedule 3 exchange feeds
EXCH_LAYER <- c(X1 = "Site sources", X2 = "Checks and stores", X3 = "Data layer", X4 = "Data layer", X5 = "Analytics and models",
                X6 = "Analytics and models", X7 = "Analytics and models", X8 = "Checks and stores", X9 = "Analytics and models",
                X10 = "Data layer", X11 = "Analytics and models", X12 = "Data layer", X13 = "Checks and stores", X14 = "Analytics and models",
                X15 = "Analytics and models", X16 = "Decisions and reporting", X17 = "Analytics and models", X18 = "Decisions and reporting",
                X19 = "Checks and stores", X20 = "Decisions and reporting")

# ------------------------------------------------------------------------------------------------
# 2. Calculation pipelines: six computations, the same seven stages
# ------------------------------------------------------------------------------------------------
PIPE_STAGES <- c("Question and rule", "Data in", "Checks and features", "Model or calculation", "Test", "Output and hand-off", "Monitor")
PIPE_LANES <- c(inp = "Inputs", prep = "Preparation", calc = "Computation", test = "Tests", out = "Output")

mk_pipe <- function(title, nodes, edges, stage_nodes, stage_edges, why) {
  steps <- lapply(seq_along(PIPE_STAGES), function(i) fstep(sprintf("%d. %s", i, PIPE_STAGES[i]), why[i], stage_nodes[[i]], stage_edges[[i]]))
  flow_spec(title, PIPE_LANES, nodes, edges, steps,
            caption = "Each Play step is one of the seven stages. Figures in the steps come from the app's simulated data.")
}

pipe_numbers <- function() {
  ft <- do.call(rbind, lapply(UNIT_FITS, function(f) data.frame(cv = f$cvrmse, nmbe = f$nmbe, n = f$n)))
  qs <- quick_savings(); fc <- fuel_cost_daily(); cr <- contract_result(); cf <- change_families()
  fc <- fc[is.finite(fc$cost_tni), ]; last <- tail(fc, 30)
  list(cv_lo = min(ft$cv), cv_hi = max(ft$cv), nmbe_hi = max(abs(ft$nmbe)), n = ft$n[1],
       qs = qs, cost_tni = mean(last$cost_tni, na.rm = TRUE), cost_tni_contr = mean(last$cost_all_contracted, na.rm = TRUE),
       twin_before = mean(TWIN$stats$cv_before), twin_after = mean(TWIN$stats$cv_after), twin_pass = sum(TWIN$stats$pass),
       cr = cr, pot_in = sum(cf$potential[cf$in_pilot]), pot_all = sum(cf$potential), fc78 = 0.78 * sum(cf$potential[cf$in_pilot]))
}
PN <- pipe_numbers()

PIPES <- list(
  baseline = list(short = "Unit baselines", icon = "chart-line", deliv = "J4, J9", page = "Energy Modelling > Unit baselines",
    formula = "intensity(unit, day) = b0 + b1 x moisture + b2 x throughput + b3 x O2 + step terms\nsaving(day) = (expected - actual intensity) x dry tonnes",
    spec = mk_pipe("Unit baselines: expected energy for any operating day",
      list(fnode("hist", "PI history", "12 to 24 months, hourly or finer (X4)", "store", "inp", 1),
           fnode("lab", "Laboratory (LIMS)", "ore moisture, Ni grade, calcine C", "store", "inp", 2),
           fnode("chg", "Change register", "APC, retrofit and initiative dates", "store", "inp", 3),
           fnode("agg", "Shift aggregation", "energy per dry tonne, by unit and shift", "process", "prep", 1),
           fnode("filt", "Normal-operation filter", "stops, start-ups and upsets removed", "guard", "prep", 2),
           fnode("stepf", "Step flags", "LPG switch, maintenance, APC retune", "data", "prep", 3),
           fnode("reg", "Regression per unit", "intensity ~ moisture + throughput + O2", "model", "calc", 2),
           fnode("hold", "Hold-out test", "every fifth day kept back", "monitor", "test", 2),
           fnode("lim", "Accuracy limits", "CV(RMSE) 15%, |NMBE| 5%", "guard", "test", 3),
           fnode("base", "Baseline per unit", "expected energy, frozen and versioned", "store", "out", 2),
           fnode("watch", "Residual watch", "weekly bias check on new days", "monitor", "out", 3)),
      list(fedge("hist", "agg", "hourly tags"), fedge("lab", "agg", "shift lab values"), fedge("agg", "filt"), fedge("chg", "stepf", "dates"),
           fedge("filt", "reg", "normal days"), fedge("stepf", "reg", "step terms"), fedge("reg", "hold", "predictions"), fedge("hold", "lim", "CV, NMBE"),
           fedge("lim", "base", "pass", "control"), fedge("base", "watch", "new days", "event"), fedge("watch", "reg", "refit if biased", "feedback")),
      list(c("base", "lim"), c("hist", "lab", "chg", "agg"), c("agg", "filt", "chg", "stepf"), c("filt", "stepf", "reg"), c("reg", "hold", "lim"), c("lim", "base"), c("base", "watch", "reg")),
      list(character(0), c("hist>agg", "lab>agg"), c("agg>filt", "chg>stepf"), c("filt>reg", "stepf>reg"), c("reg>hold", "hold>lim"), "lim>base", c("base>watch", "watch>reg")),
      c("Expected energy per dry tonne for each of the six units, so a saving is actual minus expected on the same day. Limits CV(RMSE) 15% and NMBE 5%, to confirm in week 1.",
        "12 to 24 months of hourly PI tags and shift lab results, joined on date and shift; the change register gives the dates of APC, retrofit and site initiatives.",
        "Only normal-operation shifts are kept. Known step changes (LPG switch, maintenance, APC retune) become terms in the model, so they are not mistaken for savings.",
        sprintf("One linear model per unit; kilns use throughput, O2, moisture and LPG. Simulated fit on %s days per unit.", fmt_int(PN$n)),
        sprintf("Simulated hold-out: CV(RMSE) %s to %s across the six units, worst |NMBE| %s, all inside the limits.", fmt_pct(PN$cv_lo), fmt_pct(PN$cv_hi), fmt_pct(PN$nmbe_hi, 2)),
        "The baseline is frozen and versioned in the project workspace. Kiln 2 and Furnace 2 (changed by retrofit) get theirs from stable post-retrofit data (J9, 16 Apr).",
        "Each week the residual on new days is checked for bias; a refit needs a new version and a note in the quality log, never a silent change."))),

  quick = list(short = "Quick savings", icon = "bolt", deliv = "J3", page = "Energy Modelling > Quick savings",
    formula = "gap(crew) = mean residual(crew) - median residual(all crews)\nsaving % = gap x share of load brought to the median; range = bootstrap 5th to 95th percentile",
    spec = mk_pipe("Quick savings: practice gaps the plant can close now",
      list(fnode("sh", "Shift history by crew", "four crews, three shifts a day", "store", "inp", 1),
           fnode("pr", "Fuel and power prices", "contracted gas, imported gas, LPG, tariff", "store", "inp", 3),
           fnode("norm", "Condition normalising", "residual against the unit baseline", "process", "prep", 1),
           fnode("grp", "Crew and load groups", "median practice per unit", "process", "prep", 2),
           fnode("gap", "Practice gap", "weaker crews brought to the median", "model", "calc", 1),
           fnode("load", "Load balance", "share of dryer load to the better dryer", "model", "calc", 2),
           fnode("boot", "Bootstrap range", "400 resamples, 90% range", "monitor", "test", 1),
           fnode("conf", "Confidence rating", "high, medium or low", "guard", "test", 2),
           fnode("list", "Quick-savings shortlist", "saving, value, range, steps to apply", "store", "out", 2),
           fnode("chk", "Phase 2 check", "measured against the baseline", "monitor", "out", 3)),
      list(fedge("sh", "norm"), fedge("norm", "grp"), fedge("grp", "gap"), fedge("grp", "load"), fedge("gap", "boot", "saving %"),
           fedge("load", "boot", "saving %"), fedge("boot", "conf"), fedge("conf", "list", "ranked"), fedge("pr", "list", "value per year"),
           fedge("list", "chk", "applied changes", "event"), fedge("chk", "gap", "update the gaps", "feedback")),
      list(c("list", "conf"), c("sh", "pr"), c("sh", "norm", "grp"), c("grp", "gap", "load"), c("gap", "load", "boot", "conf"), c("conf", "pr", "list"), c("list", "chk", "gap")),
      list(character(0), character(0), c("sh>norm", "norm>grp"), c("grp>gap", "grp>load"), c("gap>boot", "load>boot", "boot>conf"), c("conf>list", "pr>list"), c("list>chk", "chk>gap")),
      c("Which savings can the plant take now, without new equipment or a twin test? Each must come with a value, a range and the steps to apply it.",
        "Shift-level history by crew and unit, plus the prices the site paid, so every saving has a value per year.",
        "Each shift is compared with what the baseline expected for its conditions, so a crew is not penalised for wet ore or low throughput.",
        "Weaker crews brought to median practice, and load moved to the more efficient dryer.",
        sprintf("Bootstrap ranges on the simulated data, e.g. %s: %s (range %s to %s), confidence %s.", PN$qs$opportunity[2], fmt_pct(PN$qs$saving_pct[2] / 100),
                fmt_pct(PN$qs$lo[2] / 100), fmt_pct(PN$qs$hi[2] / 100), tolower(PN$qs$confidence[2])),
        "A shortlist ranked by value and confidence, with the steps to apply each saving (J3, 5 Mar).",
        "Applied changes are measured in Phase 2 against the same baselines; the gaps are updated with what actually happened."))),

  fuelcost = list(short = "Fuel cost per tonne", icon = "gas-pump", deliv = "J7, J11", page = "Energy Modelling > Fuel cost & curtailment",
    formula = "cost(day) = contracted gas x price + imported gas x price + LPG x price\ncost per t Ni = cost(day) / Ni tonnes(day)",
    spec = mk_pipe("Fuel cost per tonne of nickel, and the curtailment case",
      list(fnode("del", "Fuel deliveries", "contracted gas, imported gas, LPG per day", "store", "inp", 1),
           fnode("price", "Prices paid", "per MMBTU, by fuel", "store", "inp", 2),
           fnode("prod", "Nickel produced", "tonnes Ni per day (metallurgical balance)", "store", "inp", 3),
           fnode("need", "Daily fuel need", "drying and calcining demand", "process", "prep", 1),
           fnode("mix", "Fuel mix", "contracted first, then imported, then LPG", "process", "prep", 2),
           fnode("cost", "Daily fuel cost", "volume x price, summed over fuels", "model", "calc", 1),
           fnode("tni", "Cost per tonne Ni", "daily cost / Ni tonnes", "model", "calc", 2),
           fnode("scen", "Curtailment scenario", "LPG cap and minimum line rate", "process", "calc", 3),
           fnode("match", "Screen check", "Digital2win screen equals Atera's figure", "guard", "test", 2),
           fnode("view", "Digital2win cost view", "displayed from 20 Apr (X16)", "service", "out", 2),
           fnode("alert", "Price and mix watch", "daily, against the plan", "monitor", "out", 3)),
      list(fedge("del", "mix"), fedge("need", "mix", "demand"), fedge("mix", "cost", "volumes"), fedge("price", "cost", "prices"),
           fedge("cost", "tni"), fedge("prod", "tni", "Ni tonnes"), fedge("tni", "match"), fedge("need", "scen", "demand under a cut"),
           fedge("match", "view", "same figure", "control"), fedge("view", "alert", "daily figure", "event"), fedge("alert", "scen", "re-run", "feedback")),
      list(c("view", "match"), c("del", "price", "prod"), c("del", "need", "mix"), c("mix", "price", "cost", "prod", "tni", "need", "scen"), c("tni", "match"), c("match", "view"), c("view", "alert", "scen")),
      list(character(0), character(0), c("del>mix", "need>mix"), c("mix>cost", "price>cost", "cost>tni", "prod>tni", "need>scen"), "tni>match", "match>view", c("view>alert", "alert>scen")),
      c("What does a tonne of nickel cost in fuel each day, and what happens to it under a gas cut? The figure Digital2win shows must be Atera's figure.",
        "Daily deliveries by fuel, the prices actually paid, and nickel tonnes from the metallurgical balance.",
        "The daily need is met in a fixed order: contracted gas, then imported gas, then LPG up to its cap.",
        sprintf("Simulated last 30 days: about US$%s per t Ni, against US$%s if all gas had been contracted.", fmt_int(PN$cost_tni), fmt_int(PN$cost_tni_contr)),
        "The screen in Atelier is checked against Atera's calculation before it is shown (X16, 15 Apr).",
        "The daily figure is displayed from 20 Apr; the hourly fuel-demand pack (J7) supports a future change of fuel.",
        "Prices and fuel mix are watched daily; a new cut or price triggers a re-run of the curtailment scenario."))),

  twin = list(short = "Twin calibration", icon = "sliders-h", deliv = "J10", page = "Energy Modelling > Twin calibration",
    formula = "bias = mean(twin - meter) / mean(meter)   CV(RMSE) = RMSE / mean(meter)\npass if |bias| and CV(RMSE) are inside the agreed limits for the unit",
    spec = mk_pipe("Twin calibration: replay real shifts, then pass or fail per unit",
      list(fnode("shifts", "Shifts to replay", "real shifts chosen by Atera (X14)", "store", "inp", 1),
           fnode("lims", "Proposed limits", "bias and CV(RMSE) per unit (X11)", "guard", "inp", 3),
           fnode("replay", "Twin replay", "Digital2win runs each shift (X15)", "model", "prep", 1),
           fnode("align", "Align to meters", "same units, time steps and tags", "process", "prep", 2),
           fnode("cmp", "Error per unit", "bias and CV(RMSE), before and after", "process", "calc", 2),
           fnode("tune", "Calibration factors", "heat losses and efficiencies adjusted", "model", "calc", 1),
           fnode("pass", "Pass or fail per unit", "test 14 Apr, retest 16 Apr", "guard", "test", 2),
           fnode("ok", "Calibrated twin version", "used for scenarios on real data", "store", "out", 2),
           fnode("watch", "Re-test trigger", "after big changes or drift", "monitor", "out", 3)),
      list(fedge("shifts", "replay"), fedge("replay", "align", "replayed shifts"), fedge("align", "cmp"), fedge("cmp", "tune", "errors"),
           fedge("tune", "replay", "factors", "feedback"), fedge("cmp", "pass", "after tuning"), fedge("lims", "pass", "limits"),
           fedge("pass", "ok", "pass", "control"), fedge("ok", "watch", "in use", "event"), fedge("watch", "shifts", "new replay set", "feedback")),
      list(c("ok", "lims"), c("shifts", "replay"), c("replay", "align"), c("align", "cmp", "tune", "replay"), c("cmp", "lims", "pass"), c("pass", "ok"), c("ok", "watch", "shifts")),
      list(character(0), "shifts>replay", "replay>align", c("align>cmp", "cmp>tune", "tune>replay"), c("cmp>pass", "lims>pass"), "pass>ok", c("ok>watch", "watch>shifts")),
      c("Is the twin accurate enough, unit by unit, to rank changes on real data? Limits are agreed before the test, not after.",
        "Atera picks real shifts covering normal and difficult conditions; Digital2win replays each one in the twin.",
        "Twin outputs are put on the same units, time steps and tags as the site meters before they are compared.",
        sprintf("Errors drive the calibration factors. Simulated: mean CV(RMSE) %s before and %s after calibration.", fmt_pct(PN$twin_before), fmt_pct(PN$twin_after)),
        sprintf("Each unit passes or fails against its limits; simulated result %d of 6 units pass.", PN$twin_pass),
        "A passed twin becomes a version used for scenarios on real data (X17) and, if needed, as the baseline for changed units (Option D).",
        "Big plant changes or drift in the residuals trigger a new replay set and a re-test."))),

  measure = list(short = "Schedule 5 result", icon = "balance-scale", deliv = "J6, J13, J14", page = "Contract Objectives > 1% committed, 5% target",
    formula = "Net Savings = sum over counted days and units of (expected - actual) x price - losses caused\nResult % = Net Savings / baseline cost of drying and calcining fuel x 100",
    spec = mk_pipe("Schedule 5: from the Decision Log to the weekly result",
      list(fnode("dlog", "Decision Log export", "accepted changes, start and end (X19)", "store", "inp", 1),
           fnode("basel", "Unit baselines", "expected energy per unit and day", "store", "inp", 2),
           fnode("meters", "Site meters", "actual fuel and power by unit", "store", "inp", 3),
           fnode("prices", "Prices paid", "average in the period", "store", "inp", 4),
           fnode("count", "Counted days", "an accepted change in use, quality in limits", "guard", "prep", 1),
           fnode("excl", "Exclusions", "APC, retrofit, initiatives, fuel changes", "guard", "prep", 2),
           fnode("save", "Net Savings", "expected minus actual, less losses caused", "model", "calc", 2),
           fnode("pct", "Result %", "Net Savings / baseline fuel cost x 100", "process", "calc", 4),
           fnode("unc", "Uncertainty test", "under 50% of the saving at 68%", "monitor", "test", 4),
           fnode("rep", "Weekly report (X20)", "Fri 12:00; progress to 1% and 5%", "service", "out", 3),
           fnode("sign", "Check and sign-off", "modelling lead checks; Site signs off", "guard", "out", 4)),
      list(fedge("dlog", "count", "accepted changes"), fedge("excl", "count", "remove"), fedge("count", "save", "counted days"),
           fedge("basel", "save", "expected"), fedge("meters", "save", "actual"), fedge("save", "pct"), fedge("prices", "pct", "prices"),
           fedge("pct", "unc"), fedge("unc", "rep", "pass", "control"), fedge("rep", "sign", "evidence"), fedge("sign", "dlog", "query a change", "feedback")),
      list(c("rep", "sign"), c("dlog", "basel", "meters", "prices"), c("dlog", "excl", "count"), c("count", "basel", "meters", "save", "prices", "pct"), c("pct", "unc"), c("unc", "rep", "sign"), c("sign", "dlog")),
      list(character(0), character(0), c("dlog>count", "excl>count"), c("count>save", "basel>save", "meters>save", "save>pct", "prices>pct"), "pct>unc", c("unc>rep", "rep>sign"), "sign>dlog"),
      c("What did the Accepted Recommendations save, net of any loss they caused, as a share of the baseline fuel cost? Committed 1%, target 5%.",
        "The Decision Log export, the frozen unit baselines, the site meters and the prices the site actually paid.",
        "A day counts only if an accepted change was in use and every quality indicator stayed in limits; APC, retrofit, initiatives and fuel changes are excluded.",
        sprintf("Simulated Phase 2: %d counted days, Net Savings about US$%s on a baseline fuel cost of US$%s.", PN$cr$n_days, fmt_int(PN$cr$net), fmt_int(PN$cr$base_cost)),
        sprintf("Simulated result %s with uncertainty %s of the saving, inside the 50%% limit (ASHRAE Guideline 14, on the total).", fmt_pct(PN$cr$result_pct / 100, 2), fmt_pct(PN$cr$fsu, 0)),
        "Every Friday at 12:00 the result goes to Digital2win and the Supplier with progress to 1% and 5% (X20); the final report is due 28 May (J14).",
        "The modelling lead checks and the Site signs off; any doubtful change goes back to the Decision Log to be confirmed or removed."))),

  route = list(short = "Route to 5%", icon = "route", deliv = "J12", page = "Contract Objectives > 1% committed, 5% target",
    formula = "forecast % = sum over families of potential % x uptake\ngap to target = 5% - forecast %; gap to commitment = 1% - measured %",
    spec = mk_pipe("Route to 5%: which changes to recommend each week",
      list(fnode("fam", "Change families", "eight families, line-level potential", "store", "inp", 1),
           fnode("up", "Uptake", "share of changes accepted and kept", "data", "inp", 2),
           fnode("scen", "Twin scenarios (X17)", "Tue 12:00, real data", "store", "inp", 3),
           fnode("qual", "Quality limits", "Ni recovery, FeNi grade, slag Ni", "guard", "prep", 2),
           fnode("rank", "Ranking by net effect", "inside the quality limits", "model", "prep", 3),
           fnode("fc", "Forecast at uptake", "potential x uptake", "model", "calc", 1),
           fnode("gap", "Gap to targets", "against 1% committed and 5% target", "process", "calc", 2),
           fnode("ms", "Milestone check", "dates in Schedule 5 Part B", "monitor", "test", 2),
           fnode("choice", "Choice of changes (J12)", "every Wednesday (X18)", "service", "out", 3),
           fnode("wk", "Weekly result", "measured, not forecast", "monitor", "out", 1)),
      list(fedge("fam", "fc", "potential"), fedge("up", "fc", "uptake"), fedge("scen", "rank", "scenarios"), fedge("qual", "rank", "limits"),
           fedge("fc", "gap"), fedge("gap", "ms"), fedge("ms", "choice", "focus", "control"), fedge("rank", "choice", "ranked changes", "control"),
           fedge("choice", "wk", "applied", "event"), fedge("wk", "up", "observed uptake", "feedback")),
      list(c("choice", "gap"), c("fam", "up", "scen"), c("scen", "qual", "rank"), c("fam", "up", "fc", "gap"), c("gap", "ms"), c("ms", "rank", "choice"), c("choice", "wk", "up")),
      list(character(0), character(0), c("scen>rank", "qual>rank"), c("fam>fc", "up>fc", "fc>gap"), "gap>ms", c("ms>choice", "rank>choice"), c("choice>wk", "wk>up")),
      c("Which changes give the most net effect each week, inside the quality limits, so the measured result moves from 1% towards 5%?",
        "Eight change families with their line-level potential, observed uptake and the latest twin scenarios on real data.",
        "Scenarios are ranked by net effect; any change that would push Ni recovery, FeNi grade or slag Ni outside limits is dropped.",
        sprintf("Simulated: the changes in the pilot add up to %s of potential; at 78%% uptake that forecasts %s.", fmt_pct(PN$pot_in / 100), fmt_pct(PN$fc78 / 100)),
        sprintf("Against the milestones: reaching 5%% needs changes not yet in the pilot (all families %s of potential).", fmt_pct(PN$pot_all / 100)),
        "The ranked choice goes to Digital2win every Wednesday at 17:00 and to the operators' screen within one working day.",
        "Only measured results count; observed uptake feeds the next forecast, so the plan follows what operators actually keep.")))
)

PIPE_SIDE <- data.frame(
  Stage = PIPE_STAGES,
  `Unit baselines` = c("Expected energy per unit and day", "PI history, LIMS, change register", "Normal days only; step terms", "Linear model per unit", "Hold-out CV(RMSE), NMBE", "Frozen, versioned baseline", "Weekly residual bias"),
  `Quick savings` = c("Savings to take now", "Shift history by crew; prices", "Residual vs baseline", "Crew gap to median; load balance", "Bootstrap 90% range", "Ranked shortlist with steps", "Measured in Phase 2"),
  `Fuel cost per t Ni` = c("Daily cost per t Ni", "Deliveries, prices, Ni tonnes", "Fixed fuel order", "Volume x price / Ni t", "Screen equals Atera figure", "Digital2win view (X16)", "Daily price and mix watch"),
  `Twin calibration` = c("Accurate enough to rank?", "Shifts to replay (X14)", "Align to meters", "Error drives factors", "Pass or fail per unit", "Calibrated twin version", "Re-test trigger"),
  `Schedule 5 result` = c("Net Savings % of fuel cost", "Decision Log, baselines, meters, prices", "Counted days; exclusions", "Expected minus actual, less losses", "Uncertainty under 50% at 68%", "Weekly report (X20)", "Check and sign-off"),
  `Route to 5%` = c("Which changes each week", "Families, uptake, scenarios", "Quality limits", "Potential x uptake", "Milestone check", "Choice of changes (X18)", "Observed uptake"),
  check.names = FALSE, stringsAsFactors = FALSE)

# ------------------------------------------------------------------------------------------------
# 3. Data quality: the check chain
# ------------------------------------------------------------------------------------------------
ARCH_DQ <- flow_spec(
  "Every daily feed is checked before it is used",
  c(feed = "Feed", checks = "Checks", resolve = "Resolve", use = "Use"),
  list(fnode("pi", "PI historian", "hourly tags at the site", "store", "feed", 1),
       fnode("call", "Read calls (X10)", "fixed list of tags", "gateway", "feed", 2),
       fnode("feedd", "Daily feed (X12)", "with a completeness report", "data", "feed", 3),
       fnode("schema", "Schema and units", "tag names, units, time steps", "guard", "checks", 1),
       fnode("gaps", "Completeness", "under 98% of hours is a gap", "guard", "checks", 2),
       fnode("stuck", "Stuck and range", "12+ identical readings; outside low-high", "guard", "checks", 3),
       fnode("stepc", "Step change", "flows: over 4% jump between windows", "guard", "checks", 4),
       fnode("cross", "Cross-checks", "lab, mass balance, meter totals", "monitor", "checks", 5),
       fnode("qlog", "Quality log (X13)", "issue, owner and date; fixes by 13 Apr", "store", "resolve", 3),
       fnode("fix", "Site and Digital2win", "repair the tag or confirm the reading", "actor", "resolve", 4),
       fnode("ok", "Verified data (J8)", "used by baselines and measurement", "store", "use", 5),
       fnode("excl", "Excluded hours and days", "not counted under Schedule 5", "guard", "use", 3)),
  list(fedge("pi", "call"), fedge("call", "feedd"), fedge("feedd", "schema", "every morning"), fedge("schema", "gaps"), fedge("gaps", "stuck"),
       fedge("stuck", "stepc"), fedge("stepc", "cross"), fedge("cross", "ok", "pass"), fedge("gaps", "qlog", "gaps", "event"),
       fedge("cross", "qlog", "issues", "event"), fedge("qlog", "fix", "owner", "control"), fedge("fix", "feedd", "corrected data", "feedback"),
       fedge("qlog", "excl", "unresolved")),
  list(fstep("Read a fixed list", "Only the tags on the agreed list of read calls are read, so the data scope is auditable.", c("pi", "call", "feedd"), c("pi>call", "call>feedd")),
       fstep("Structure first", "Tag names, units and time steps are checked against the unit map before any value is looked at.", c("feedd", "schema"), "feedd>schema"),
       fstep("Values next", "Gaps, stuck readings, out-of-range values and step changes in flows are flagged hour by hour.", c("schema", "gaps", "stuck", "stepc"), c("schema>gaps", "gaps>stuck", "stuck>stepc")),
       fstep("Cross-check physics", "Unit totals are compared with lab results, the mass balance and meter totals, which catches readings that look plausible but are wrong.", c("stepc", "cross"), "stepc>cross"),
       fstep("Every issue has an owner", "Problems go to the quality log with an owner and a date; the Site or Digital2win fixes the tag or confirms the reading.", c("gaps", "cross", "qlog", "fix", "feedd"), c("gaps>qlog", "cross>qlog", "qlog>fix", "fix>feedd")),
       fstep("Use or exclude", "Verified data feeds baselines and measurement; unresolved hours and days are excluded, never filled in to make a saving.", c("cross", "ok", "qlog", "excl"), c("cross>ok", "qlog>excl"))),
  caption = "The same checks run on the simulated tag sample in Data Sources; the results are in the table below.")

DQ_RULES <- data.frame(
  Check = c("Schema and units", "Completeness", "Stuck value", "Out of range", "Step change", "Cross-check", "Sensor drift (PSI)", "Residual shift (CUSUM)"),
  Rule = c("Tag on the read list; units and time step as in the unit map", "At least 98% of hours present per tag and day", "12 or more identical readings in a row (status tags excepted)",
           "Any reading outside the reviewed low-high range", "Flow tags: mean of the last 4 days differs by more than 4% from the 4 days before",
           "Unit totals within tolerance of lab, mass balance and meter totals", "Population stability index of an input above the alert level (default 0.25) against a reference month",
           "Cumulative sum of standardised baseline residuals beyond h (default 4)"),
  `What happens` = c("Feed rejected for that tag; issue logged", "Hours missing are excluded; logged if over the limit", "Hours flagged; owner confirms or repairs",
                     "Hours flagged; owner confirms or repairs", "Checked for a unit or scaling change", "Day held until explained",
                     "Calibration check requested before savings on that input are counted", "Candidate saving or problem: checked against the Decision Log"),
  check.names = FALSE, stringsAsFactors = FALSE)

# ------------------------------------------------------------------------------------------------
# 4. Recommendation lifecycle and change control
# ------------------------------------------------------------------------------------------------
ARCH_LIFE <- flow_spec(
  "A recommendation's life: proposed, checked, decided, recorded, measured",
  c(prop = "Propose", chk = "Check", dec = "Decide", rec = "Record", meas = "Measure"),
  list(fnode("twin", "Twin scenarios (X17)", "real data, current calibration", "model", "prop", 1),
       fnode("opt", "Optimisation", "modelling lead ranks the options", "model", "prop", 2),
       fnode("atc", "Atera checks", "quality limits, attribution, APC overlap", "guard", "chk", 2),
       fnode("rk", "Ranked changes (X18)", "expected saving and limits", "store", "chk", 3),
       fnode("scr", "Recommendation screen", "shown to operators within 1 WD", "service", "dec", 3),
       fnode("op", "Shift operators", "accept or decline, with a reason", "actor", "dec", 4),
       fnode("dlog", "Decision Log", "unit, change, time applied and ended", "store", "rec", 4),
       fnode("ver", "Versioned files", "definitions, limits, baselines", "store", "rec", 2),
       fnode("ms", "Measurement", "counted days, Net Savings", "process", "meas", 4),
       fnode("rep", "Weekly report (X20)", "Fri 12:00, with uptake", "service", "meas", 5)),
  list(fedge("twin", "opt", "scenarios"), fedge("opt", "atc", "options"), fedge("atc", "rk", "passed"), fedge("rk", "scr", "Wed 17:00", "control"),
       fedge("scr", "op", "advice", "control"), fedge("op", "dlog", "decision", "event"), fedge("dlog", "ms", "daily export (X19)"),
       fedge("atc", "ver", "change request", "control"), fedge("ver", "ms", "approved versions"), fedge("ms", "rep"), fedge("rep", "opt", "what worked", "feedback")),
  list(fstep("Propose", "The twin runs scenarios every Tuesday on the current calibration; the modelling lead ranks the options.", c("twin", "opt"), "twin>opt"),
       fstep("Check", "Atera removes options that break quality limits, overlap with APC or cannot be attributed; the rest become ranked changes.", c("opt", "atc", "rk"), c("opt>atc", "atc>rk")),
       fstep("Show", "Ranked changes go to Digital2win on Wednesday at 17:00 and appear on the operators' screen within one working day.", c("rk", "scr", "op"), c("rk>scr", "scr>op")),
       fstep("Decide and record", "Operators accept or decline each change; the Decision Log keeps the unit, the change and the time applied and ended.", c("op", "dlog"), "op>dlog"),
       fstep("Change control", "A change to a definition, limit or baseline is a change request: a new version with an approver, never an edit in place.", c("atc", "ver"), "atc>ver"),
       fstep("Measure", "The daily export and the approved versions feed the measurement; only Accepted Recommendations on counted days are measured.", c("dlog", "ver", "ms"), c("dlog>ms", "ver>ms")),
       fstep("Learn", "The weekly report shows the result and the uptake; what worked goes back into the next ranking.", c("ms", "rep", "opt"), c("ms>rep", "rep>opt"))))

AUDIT_TRAIL <- data.frame(
  Event = c("Scenario run", "Ranked change", "Shown to operators", "Accepted or declined", "Applied and ended", "Definition, limit or baseline changed", "Weekly result", "Sign-off"),
  `Recorded in` = c("Twin run record (Digital2win)", "Ranked-changes file, versioned (X18)", "Atelier screen log", "Decision Log", "Decision Log", "Versioned file in the project workspace", "Weekly report (X20)", "Final report (J14)"),
  `Who` = c("Digital2win", "Atera, with the modelling lead", "Digital2win", "Shift operators", "Shift operators", "Atera, approved by the Site", "Atera; checked by the modelling lead", "Site engineers or an independent professional"),
  `Why it matters` = c("Shows which calibration the advice used", "Expected saving and limits are fixed before the decision", "Proves the advice reached the plant in time",
                       "Only accepted changes can be counted", "Defines the days and units measured", "Stops silent changes to how savings are measured",
                       "One figure, the same for everyone", "Nobody paid by the result signs off"),
  check.names = FALSE, stringsAsFactors = FALSE)

# ------------------------------------------------------------------------------------------------
# 5. Compute: the weekly calendar of jobs
# ------------------------------------------------------------------------------------------------
ARCH_CAL <- flow_spec(
  "The weekly compute calendar in Phase 2",
  c(daily = "Every day", tue = "Tuesday", wed = "Wednesday", thu = "Thursday", fri = "Friday"),
  list(fnode("feed", "Data feed (X12)", "previous day, with completeness", "data", "daily", 1),
       fnode("dq", "Quality checks", "gaps, stuck, range, steps", "guard", "daily", 2),
       fnode("base", "Baselines applied", "expected energy for yesterday", "model", "daily", 3),
       fnode("scen", "Scenario run (X17)", "12:00, Digital2win", "model", "tue", 1),
       fnode("opt", "Optimisation", "modelling lead ranks and checks", "model", "tue", 2),
       fnode("rank", "Ranked changes (X18)", "17:00, Atera", "process", "wed", 2),
       fnode("scr", "Operator screen", "within one working day", "service", "wed", 3),
       fnode("recon", "Decision Log reconcile", "X19, Atera and the Supplier", "process", "thu", 3),
       fnode("meas", "Weekly measurement", "Schedule 5 rules", "process", "fri", 3),
       fnode("rep", "Weekly report (X20)", "12:00, progress to 1% and 5%", "service", "fri", 4)),
  list(fedge("feed", "dq"), fedge("dq", "base"), fedge("base", "scen", "inputs"), fedge("scen", "opt"), fedge("opt", "rank", "options"),
       fedge("rank", "scr", "", "control"), fedge("scr", "recon", "decisions", "event"), fedge("recon", "meas", "counted changes"),
       fedge("base", "meas", "expected energy"), fedge("meas", "rep"), fedge("rep", "scen", "next week", "feedback")),
  list(fstep("Every morning", "Yesterday's data arrives with its completeness report, is checked and gets its expected energy from the baselines.", c("feed", "dq", "base"), c("feed>dq", "dq>base")),
       fstep("Tuesday", "Digital2win runs scenarios at 12:00 on the current calibration; the modelling lead ranks and checks them.", c("base", "scen", "opt"), c("base>scen", "scen>opt")),
       fstep("Wednesday", "Atera sends the ranked changes at 17:00; they reach the operators' screen within one working day.", c("opt", "rank", "scr"), c("opt>rank", "rank>scr")),
       fstep("Thursday", "Atera and the Supplier reconcile the Decision Log, so every change has a start and an end time.", c("scr", "recon"), "scr>recon"),
       fstep("Friday", "The week is measured under Schedule 5 and the report goes out at 12:00.", c("recon", "base", "meas", "rep"), c("recon>meas", "base>meas", "meas>rep")),
       fstep("Next week", "The result shapes the next scenario run, so the plan follows what was measured.", c("rep", "scen"), "rep>scen")))

CADENCE <- data.frame(
  Option = c("15-minute stream", "Hourly read", "Shift summary", "Daily batch"),
  `Good for` = c("Alarms and live control (not in scope)", "Quality checks and twin inputs", "Baselines, crew comparisons, decisions", "Measurement and reporting"),
  `Cost and effort` = c("Highest: streaming jobs, more storage, more checks", "Moderate: the agreed read list", "Low: computed from hourly data", "Lowest"),
  `Used in the pilot` = c("No", "Yes: X10, X12", "Yes: unit of analysis", "Yes: X12 completeness, X19, X20"),
  check.names = FALSE, stringsAsFactors = FALSE)

# ------------------------------------------------------------------------------------------------
# 6. Data lineage: sources -> computations -> deliverables, and one tag end to end
# ------------------------------------------------------------------------------------------------
LINEAGE <- list(
  "PI historian (OSIsoft/AVEVA)" = c("baseline", "quick", "twin", "measure", "route"),
  "PI tag list + tag sample" = c("baseline", "twin"),
  "Laboratory (LIMS)" = c("baseline", "quick", "measure", "route"),
  "Schneider electricity by area" = c("baseline", "measure"),
  "APC advisor log" = c("baseline", "measure"),
  "Change register" = c("baseline", "measure"),
  "Fuel deliveries and prices" = c("quick", "fuelcost", "measure"),
  "Metallurgical balance" = c("fuelcost", "measure"),
  "Maintenance and consumables (CMMS)" = c("baseline", "measure"),
  "Atelier decision log (Phase 2)" = c("measure", "route"))
PIPE_DELIV <- list(baseline = c("J4", "J9"), quick = "J3", fuelcost = c("J7", "J11"), twin = "J10", measure = c("J6", "J13", "J14"), route = c("J12", "J14"))

SOURCE_CONTRACT <- data.frame(
  Source = SOURCES$source,
  Owner = c("Site", "Supplier (X1)", "Site", "Site", "Site", "Site", "Site", "Site", "Site", "Digital2win"),
  `How it arrives` = c("i3X read calls, then daily feed (X10, X12)", "File (X1)", "Export, joined in Atelier", "Export by area", "Export", "File, kept current", "File", "Monthly file", "Export", "Daily export (X19)"),
  Frequency = c("Hourly or finer", "Once, then on change", "Per shift", "15-minute or hourly", "Per event", "On change", "Per delivery", "Monthly", "Per work order", "Per decision"),
  `Checks applied` = c("Schema, completeness, stuck, range, step", "Every unit covered (X1 check)", "Range; join on date and shift", "Totals against meters", "Overlap with recommendations",
                       "Dates against the Decision Log", "Volumes against the fuel need", "Ni balance closes", "Dates against step flags", "Start and end time for each change"),
  `Needed by` = SOURCES$needed_by,
  check.names = FALSE, stringsAsFactors = FALSE)

ARCH_TAG <- flow_spec(
  "One tag end to end: Kiln 1 natural gas",
  c(src = "Source", read = "Read", chk = "Check", calc = "Compute", out = "Report"),
  list(fnode("tag", "CM.L1.KLN1.FG.FLOW", "Kiln 1 natural gas, MMBTU/h", "store", "src", 1),
       fnode("tag2", "CM.L1.KLN1.FEED.RATE", "Kiln 1 feed, t/h", "store", "src", 2),
       fnode("call", "i3X read call", "on the fixed list (X10)", "gateway", "read", 1),
       fnode("feed", "Hourly values in feed", "daily delivery (X12)", "data", "read", 2),
       fnode("dq", "Quality checks", "gap, stuck, range, step", "guard", "chk", 2),
       fnode("shift", "Shift energy per dry t", "gas / dry feed for the shift", "process", "calc", 1),
       fnode("base", "Kiln 1 baseline", "expected MMBTU per dry t", "model", "calc", 2),
       fnode("sav", "Kiln 1 saving per day", "expected minus actual x dry t", "process", "calc", 3),
       fnode("res", "Line result", "% of baseline fuel cost", "service", "out", 3)),
  list(fedge("tag", "call"), fedge("tag2", "call"), fedge("call", "feed"), fedge("feed", "dq"), fedge("dq", "shift", "verified hours"),
       fedge("shift", "sav", "actual"), fedge("base", "sav", "expected"), fedge("sav", "res", "with prices paid")),
  list(fstep("Two tags at the site", "Gas flow and feed rate for Kiln 1 are read hourly from the PI historian.", c("tag", "tag2")),
       fstep("Read and delivered", "Both are on the fixed list of read calls and arrive in the daily feed.", c("tag", "tag2", "call", "feed"), c("tag>call", "tag2>call", "call>feed")),
       fstep("Checked", "Hours with gaps, stuck values or out-of-range readings are removed and logged.", c("feed", "dq"), "feed>dq"),
       fstep("Computed", "Verified hours give the shift's gas per dry tonne; the baseline gives what was expected for the same conditions.", c("dq", "shift", "base", "sav"), c("dq>shift", "shift>sav", "base>sav")),
       fstep("Reported", "Valued at the prices paid, Kiln 1's saving joins the line result on counted days only.", c("sav", "res"), "sav>res")))

ALL_ARCH_SPECS <- c(list(reference = ARCH_REF, dq = ARCH_DQ, lifecycle = ARCH_LIFE, calendar = ARCH_CAL, tag = ARCH_TAG),
                    setNames(lapply(PIPES, `[[`, "spec"), paste0("pipe_", names(PIPES))))
