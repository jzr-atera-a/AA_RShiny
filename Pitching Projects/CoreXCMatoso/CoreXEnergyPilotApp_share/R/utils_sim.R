# R/utils_sim.R
# ===============================================================================
# SIMULATED PLANT AND DATA SOURCES (stand-in until the site's data arrives)
#
# Everything generated here is SIMULATED and labelled as such on every page.
# It is shaped to public figures for one RKEF line at Cerro Matoso:
#   - ~9,500 million BTU/day drying + calcining fuel per line (Forbes Colombia, 2026)
#   - drying ~520 MJ/dry t, calcining ~4,000 MJ/dry t, furnace ~460 kWh/dry t
#     (Kashani-Nejad et al., n.d.)
#   - LPG bridge fuel from 1 Oct 2026; gas curtailment in December 2026
#   - retrofit of Kiln 2 and Furnace 2 (assumed for the simulation) Nov 2026-Mar 2027
#
# Simulated sources (mirroring the input data checklist):
#   PI historian (shift x unit), PI tag list + hourly tag sample, LIMS lab results,
#   Schneider electricity by area, APC advisor log, change register, fuel
#   deliveries and prices, monthly metallurgical balance, maintenance/consumables,
#   Phase 2 "real" post-retrofit data with the Atelier decision log.
# ===============================================================================

MJ_PER_MMBTU <- 1055.06
LPG_START <- as.Date("2026-10-01")
CURTAIL_START <- as.Date("2026-12-01")
HIST_START <- as.Date("2025-01-01")
HIST_END <- as.Date("2026-12-31")
P2_START <- as.Date("2027-04-05")
P2_END <- as.Date("2027-05-28")
ADVICE_START <- as.Date("2027-04-19")

UNITS <- data.frame(
  unit = c("DRY1", "DRY2", "KLN1", "KLN2", "EF1", "EF2"),
  name = c("Dryer 1", "Dryer 2", "Kiln 1", "Kiln 2", "Furnace 1", "Furnace 2"),
  type = c("Dryer", "Dryer", "Kiln", "Kiln", "Furnace", "Furnace"),
  energy = c("Fuel", "Fuel", "Fuel", "Fuel", "Power", "Power"),
  retrofit = c(FALSE, FALSE, FALSE, TRUE, FALSE, TRUE),
  metric = c("MMBTU/dry t", "MMBTU/dry t", "MMBTU/dry t", "MMBTU/dry t", "kWh/dry t", "kWh/dry t"),
  stringsAsFactors = FALSE)
UNITS$status <- ifelse(UNITS$retrofit, "Changed by retrofit", "Unchanged")

PI_REQUIRED_COLS <- c("date", "shift", "crew", "unit", "feed_t", "moisture_pct", "tph", "kiln_o2_pct",
                      "calcine_c", "energy", "apc_on", "state")

# ---- 1. Line-level shift conditions ------------------------------------------
sim_conditions <- function(dates, seed) {
  set.seed(seed)
  grid <- expand.grid(shift = c("Day", "Swing", "Night"), date = dates, stringsAsFactors = FALSE)
  n <- nrow(grid)
  grid$crew <- c("A", "B", "C", "D")[((seq_len(n) - 1) %/% 6 + seq_len(n)) %% 4 + 1]
  doy <- as.numeric(format(grid$date, "%j"))
  # two rainy seasons (Apr-Jun, Sep-Nov) push ore moisture up
  season <- 2.6 * pmax(0, sin(2 * pi * (doy - 80) / 183))
  grid$moisture_pct <- pmin(pmax(23.5 + season + rnorm(n, 0, 2.0), 17), 38)
  grid$tph <- pmin(pmax(rnorm(n, 133, 8), 100), 158)
  grid$ni_grade_pct <- rnorm(n, 1.35, 0.06)
  grid$recovery <- pmin(pmax(rnorm(n, 0.88, 0.015), 0.82), 0.93)
  lpg <- grid$date >= LPG_START
  grid$kiln_o2_pct <- ifelse(lpg, rnorm(n, 4.4, 0.5), rnorm(n, 3.0, 0.4))
  grid$calcine_c <- rnorm(n, 850, 18)
  grid$state <- "Normal"
  # December 2026 gas curtailment: reduced rate, full stop 3-5 Dec
  cur <- grid$date >= CURTAIL_START & grid$date <= HIST_END
  grid$state[cur] <- "Reduced rate (gas)"
  grid$tph[cur] <- grid$tph[cur] * 0.68
  grid$state[grid$date >= as.Date("2026-12-03") & grid$date <= as.Date("2026-12-05")] <- "Stop (gas cut-off)"
  # random equipment stops (1-3 shifts)
  hist <- which(grid$date < CURTAIL_START)
  if (length(hist) > 50) for (s in sample(hist[hist < max(hist) - 5], 12)) grid$state[s:(s + sample(0:2, 1))] <- "Stop (equipment)"
  stop <- grepl("^Stop", grid$state)
  grid$tph[stop] <- 0
  grid
}

crew_k <- c(A = -0.07, B = -0.01, C = 0.02, D = 0.08)
crew_d <- c(A = -0.02, B = 0.00, C = 0.01, D = 0.03)

# ---- 2. Unit-level energy (true process model) --------------------------------
unit_energy <- function(cond, unit, post_retrofit = FALSE, eff = 0) {
  n <- nrow(cond); feed <- cond$tph * 8 / 2
  ck <- crew_k[cond$crew]; cd <- crew_d[cond$crew]
  red <- cond$state == "Reduced rate (gas)"
  e <- switch(unit,
    DRY1 = 0.30 + 0.022 * (cond$moisture_pct - 20) + cd + rnorm(n, 0, 0.025),
    DRY2 = 0.32 + 0.022 * (cond$moisture_pct - 20) + cd + rnorm(n, 0, 0.025),
    KLN1 = 2.33 + ck + 0.004 * (133 - cond$tph) + 0.045 * (cond$kiln_o2_pct - 3) + rnorm(n, 0, 0.055),
    KLN2 = 2.40 + ck + 0.004 * (133 - cond$tph) + 0.045 * (cond$kiln_o2_pct - 3) - ifelse(post_retrofit, 0.13, 0) + rnorm(n, 0, 0.055),
    EF1 = 455 - 0.35 * (cond$calcine_c - 850) + 50 * ck + rnorm(n, 0, 10),
    EF2 = 468 - 0.35 * (cond$calcine_c - 850) + 50 * ck - ifelse(post_retrofit, 16, 0) + rnorm(n, 0, 10))
  e <- e * (1 + 0.06 * red) * (1 - eff)
  data.frame(date = cond$date, shift = cond$shift, crew = cond$crew, unit = unit, feed_t = round(feed, 1),
             moisture_pct = round(cond$moisture_pct, 2), tph = round(cond$tph, 1),
             kiln_o2_pct = round(cond$kiln_o2_pct, 2), calcine_c = round(cond$calcine_c, 1),
             intensity = ifelse(feed > 0, e, NA), energy = round(ifelse(feed > 0, e * feed, 0), 1),
             state = cond$state, stringsAsFactors = FALSE)
}

# ---- 3. History (PI export, Jan 2025 - Dec 2026) ------------------------------
sim_history <- function(seed = 2026) {
  cond <- sim_conditions(seq(HIST_START, HIST_END, by = "day"), seed)
  set.seed(seed + 1)
  # APC retune on 15 Jun 2025 (-1% furnace power): a non-routine event, in the change register
  apc_eff <- ifelse(cond$date >= as.Date("2025-06-15"), 0.01, 0)
  # internal improvement: Dryer 1 burner maintenance 10 Mar 2026 (-2%)
  dry1_eff <- ifelse(cond$date >= as.Date("2026-03-10"), 0.02, 0)
  out <- do.call(rbind, lapply(UNITS$unit, function(u) {
    eff <- if (u %in% c("EF1", "EF2")) apc_eff else if (u == "DRY1") dry1_eff else 0
    unit_energy(cond, u, eff = eff)
  }))
  out$apc_on <- as.integer(!(out$unit %in% c("EF1", "EF2") & runif(nrow(out)) < 0.06))
  # retrofit works on KLN2 / EF2 from Nov 2026: data flagged, not usable for baseline
  rw <- out$unit %in% c("KLN2", "EF2") & out$date >= as.Date("2026-11-01")
  out$state[rw & out$state == "Normal"] <- "Retrofit works"
  list(cond = cond, units = out)
}

SIMH <- sim_history()
COND <- SIMH$cond
UNIT_HIST <- SIMH$units

# Line-level shift table (kept for the CoreX-question pages)
line_shifts <- function(cond, units) {
  ag <- function(u) { x <- units[units$unit %in% u, ]; tapply(x$energy, paste(x$date, x$shift), sum) }
  key <- paste(cond$date, cond$shift)
  dry_t <- cond$tph * 8
  df <- data.frame(date = cond$date, shift = cond$shift, crew = cond$crew, dry_t = round(dry_t, 1),
                   moisture_pct = cond$moisture_pct, ni_grade_pct = cond$ni_grade_pct, recovery = cond$recovery,
                   dryer_mmbtu = as.numeric(ag(c("DRY1", "DRY2"))[key]), kiln_mmbtu = as.numeric(ag(c("KLN1", "KLN2"))[key]),
                   furnace_kwh = as.numeric(ag(c("EF1", "EF2"))[key]), calcine_c = cond$calcine_c,
                   kiln_o2_pct = cond$kiln_o2_pct, state = cond$state, stringsAsFactors = FALSE)
  df$ni_t <- df$dry_t * df$ni_grade_pct / 100 * df$recovery
  df$fuel_mmbtu <- df$dryer_mmbtu + df$kiln_mmbtu
  df$kiln_mmbtu_t <- df$kiln_mmbtu / df$dry_t
  df$tph <- df$dry_t / 8
  df
}
LINE_ALL <- line_shifts(COND, UNIT_HIST)
# Normal operation before the retrofit works and curtailment: the analysis window
SHIFTS <- LINE_ALL[LINE_ALL$state == "Normal" & LINE_ALL$date < as.Date("2026-11-01"), ]

# ---- 4. PI tag list and hourly tag sample -------------------------------------
PI_TAGS <- data.frame(
  tag = c("CM.L1.DRY1.FG.FLOW", "CM.L1.DRY2.FG.FLOW", "CM.L1.DRY1.LPG.FLOW", "CM.L1.DRY1.OUT.TEMP",
          "CM.L1.KLN1.FG.FLOW", "CM.L1.KLN2.FG.FLOW", "CM.L1.KLN1.LPG.FLOW", "CM.L1.KLN1.FLUE.O2",
          "CM.L1.KLN2.FLUE.O2", "CM.L1.KLN1.CALC.TEMP", "CM.L1.KLN1.FEED.RATE", "CM.L1.KLN2.FEED.RATE",
          "CM.L1.EF1.POWER", "CM.L1.EF2.POWER", "CM.L1.EF1.TAP.TEMP", "CM.L1.ORE.MOIST.ONLINE",
          "CM.L1.EF1.ELEC.POS.A", "CM.L1.APC.EF1.STATUS"),
  description = c("Dryer 1 natural gas flow", "Dryer 2 natural gas flow", "Dryer 1 LPG flow", "Dryer 1 outlet temperature",
                  "Kiln 1 natural gas flow", "Kiln 2 natural gas flow", "Kiln 1 LPG flow", "Kiln 1 flue-gas oxygen",
                  "Kiln 2 flue-gas oxygen", "Kiln 1 calcine temperature", "Kiln 1 feed rate", "Kiln 2 feed rate",
                  "Furnace 1 active power", "Furnace 2 active power", "Furnace 1 metal tap temperature",
                  "Ore moisture, online analyser", "Furnace 1 electrode A position", "APC advisor status, Furnace 1"),
  units = c("MMBTU/h", "MMBTU/h", "MMBTU/h", "\u00b0C", "MMBTU/h", "MMBTU/h", "MMBTU/h", "%", "%", "\u00b0C",
            "t/h", "t/h", "MW", "MW", "\u00b0C", "%", "mm", "0/1"),
  low = c(0, 0, 0, 80, 0, 0, 0, 1, 1, 750, 0, 0, 0, 0, 1400, 15, 0, 0),
  high = c(25, 25, 15, 160, 220, 220, 120, 8, 8, 950, 90, 90, 45, 45, 1600, 40, 2000, 1),
  typical = c(10.5, 11.0, 3.0, 115, 155, 160, 45, 3.6, 3.9, 850, 66, 66, 28, 29, 1500, 25, 900, 1),
  stringsAsFactors = FALSE)
PI_TAGS$unit <- sub("^CM\\.L1\\.([A-Z0-9]+)\\..*$", "\\1", PI_TAGS$tag)

sim_tag_sample <- function(seed = 8) {
  set.seed(seed)
  ts <- seq(as.POSIXct("2026-12-08 00:00", tz = "America/Bogota"), by = "hour", length.out = 24 * 14)
  out <- do.call(rbind, lapply(seq_len(nrow(PI_TAGS)), function(i) {
    t <- PI_TAGS[i, ]
    v <- t$typical * (1 + rnorm(length(ts), 0, 0.04)) * (0.68 + 0.04 * sin(seq_along(ts) / 6))
    if (t$units == "0/1") v <- as.numeric(runif(length(ts)) > 0.05)
    if (t$units %in% c("\u00b0C", "%", "mm")) v <- t$typical + rnorm(length(ts), 0, if (t$units == "%") 0.3 else max(1, t$typical * 0.02))
    data.frame(time = ts, tag = t$tag, value = v, stringsAsFactors = FALSE)
  }))
  # inject the data problems the quality checks must find
  gap <- out$tag == "CM.L1.DRY2.FG.FLOW" & out$time >= as.POSIXct("2026-12-12 05:00", tz = "America/Bogota") &
    out$time < as.POSIXct("2026-12-13 17:00", tz = "America/Bogota")
  out$value[gap] <- NA
  stuck <- out$tag == "CM.L1.KLN2.FLUE.O2" & out$time >= as.POSIXct("2026-12-15 00:00", tz = "America/Bogota")
  out$value[stuck] <- 3.90
  oor <- out$tag == "CM.L1.EF1.TAP.TEMP"; k <- which(oor)[c(40, 41, 200)]
  out$value[k] <- c(1720, 1735, 1280)
  unitmix <- out$tag == "CM.L1.KLN1.LPG.FLOW" & out$time >= as.POSIXct("2026-12-18 00:00", tz = "America/Bogota")
  out$value[unitmix] <- out$value[unitmix] * 1.055  # GJ vs MMBTU mix-up
  stop <- out$time >= as.POSIXct("2026-12-10 02:00", tz = "America/Bogota") & out$time < as.POSIXct("2026-12-10 09:00", tz = "America/Bogota") &
    grepl("FLOW|POWER|FEED", out$tag)
  out$value[stop] <- out$value[stop] * 0.03
  out
}
TAG_SAMPLE <- sim_tag_sample()

tag_quality <- function(ts = TAG_SAMPLE) {
  do.call(rbind, lapply(split(ts, ts$tag), function(x) {
    t <- PI_TAGS[PI_TAGS$tag == x$tag[1], ]
    v <- x$value; ok <- !is.na(v)
    runs <- rle(round(v[ok], 4)); stuck <- sum(runs$lengths[runs$lengths >= 12])
    data.frame(tag = t$tag, unit = t$unit, units = t$units,
               completeness = mean(ok), stuck = stuck / length(v),
               out_of_range = mean(v[ok] < t$low | v[ok] > t$high),
               step = { vv <- v[ok]; k <- length(vv); if (k > 200) mean(tail(vv, 96)) / mean(vv[(k - 200):(k - 97)]) - 1 else 0 },
               issue = c(if (mean(ok) < 0.98) "Gap", if (stuck > 0 && t$units != "0/1") "Stuck value",
                         if (any(v[ok] < t$low | v[ok] > t$high)) "Out of range",
                         if (grepl("FLOW", t$tag) && { vv <- v[ok]; k <- length(vv); k > 200 && abs(mean(tail(vv, 96)) / mean(vv[(k - 200):(k - 97)]) - 1) > 0.04 }) "Step change (check units)")[1] %||% "OK",
               stringsAsFactors = FALSE)
  }))
}

# ---- 5. Other simulated sources -------------------------------------------------
sim_lab <- function() {
  set.seed(31)
  c2 <- COND[COND$date >= as.Date("2026-07-01") & !grepl("^Stop", COND$state), ]
  data.frame(sample_id = sprintf("LIMS-%05d", seq_len(nrow(c2))), date = c2$date, shift = c2$shift,
             ore_moisture_pct = round(c2$moisture_pct + rnorm(nrow(c2), 0, 0.6), 1),
             ore_ni_pct = round(c2$ni_grade_pct, 2), calcine_c_pct = round(rnorm(nrow(c2), 2.1, 0.15), 2),
             feni_ni_pct = round(rnorm(nrow(c2), 35, 1.2), 1), slag_ni_pct = round(0.17 + (0.88 - c2$recovery) * 1.6 + rnorm(nrow(c2), 0, 0.01), 3),
             stringsAsFactors = FALSE)
}
LAB <- sim_lab()

sim_electricity <- function() {
  set.seed(32)
  d <- aggregate(energy ~ date, data = UNIT_HIST[UNIT_HIST$unit %in% c("EF1", "EF2"), ], FUN = sum)
  d <- d[d$date >= as.Date("2026-01-01"), ]
  data.frame(date = d$date, furnaces_mwh = round(d$energy / 1000, 1),
             kiln_drives_mwh = round(rnorm(nrow(d), 58, 4) * (d$energy > 0), 1),
             dryer_fans_mwh = round(rnorm(nrow(d), 21, 2) * (d$energy > 0), 1),
             auxiliaries_mwh = round(rnorm(nrow(d), 64, 5), 1), tariff_usd_mwh = round(88 + 6 * sin(as.numeric(d$date) / 30), 1))
}
ELEC <- sim_electricity()

APC_LOG <- local({
  set.seed(33)
  n <- 160
  data.frame(rec_id = sprintf("APC-%04d", seq_len(n)),
             time = sort(as.POSIXct("2026-06-01", tz = "America/Bogota") + runif(n, 0, 210 * 86400)),
             unit = sample(c("EF1", "EF2"), n, TRUE),
             setpoint = sample(c("Electrode power", "Bath temperature", "Calcine feed rate"), n, TRUE, prob = c(0.5, 0.3, 0.2)),
             change = sprintf("%+.1f%%", rnorm(n, 0, 1.2)),
             applied = sample(c("Yes", "No"), n, TRUE, prob = c(0.72, 0.28)), stringsAsFactors = FALSE)
})

CHANGE_REGISTER <- data.frame(
  id = c("CR-01", "CR-02", "CR-03", "CR-04", "CR-05", "CR-06"),
  type = c("APC change", "Internal improvement", "Retrofit", "Retrofit", "Fuel change", "Planned initiative"),
  description = c("APC furnace power retune", "Dryer 1 burner maintenance", "Kiln 2 burner and seal upgrade",
                  "Furnace 2 electrode regulation upgrade", "LPG bridge fuel on dryers and kilns", "Furnace 1 refractory reline (planned)"),
  units = c("EF1, EF2", "DRY1", "KLN2", "EF2", "DRY1-2, KLN1-2", "EF1"),
  start = as.Date(c("2025-06-15", "2026-03-10", "2026-11-01", "2026-11-01", "2026-10-01", "2027-05-10")),
  end = as.Date(c(NA, NA, "2027-03-31", "2027-03-31", NA, "2027-05-14")),
  effect = c("-1% furnace power", "-2% dryer fuel", "~ -5% kiln fuel (design)", "~ -3% furnace power (design)",
             "Higher kiln O2, +2% kiln fuel", "Furnace 1 off for 5 days"),
  treatment = c("Inside the baseline period: modelled as a step", "Step in Dryer 1 baseline", "New post-retrofit baseline (Phase 2 wk 1-2)",
                "New post-retrofit baseline (Phase 2 wk 1-2)", "Fuel-mix term in the baseline", "Period excluded from savings"),
  stringsAsFactors = FALSE)

FUEL_DELIV <- local({
  set.seed(34)
  d <- seq(as.Date("2026-08-01"), HIST_END, by = "day")
  frac <- pmin(1, as.numeric(d - as.Date("2026-08-01")) / 120)
  contracted <- pmax(1641, round(7200 - 5200 * frac + rnorm(length(d), 0, 400)))
  contracted[d == as.Date("2026-12-01")] <- 4500; contracted[d == as.Date("2026-12-03")] <- 1641
  need <- aggregate(energy ~ date, data = UNIT_HIST[UNIT_HIST$unit %in% c("DRY1", "DRY2", "KLN1", "KLN2"), ], FUN = sum)
  need <- need$energy[match(d, need$date)]
  lpg <- ifelse(d >= LPG_START, pmin(need * 0.32, 2600), 0)
  imported <- pmax(0, need - contracted - lpg)
  data.frame(date = d, need = round(need), contracted_gas = contracted, imported_gas = round(imported), lpg = round(lpg),
             price_contracted = 9, price_imported = 25, price_lpg = 32)
})

MET_BALANCE <- local({
  m <- format(LINE_ALL$date, "%Y-%m")
  x <- aggregate(cbind(dry_t, ni_t) ~ m, data = transform(LINE_ALL, m = m), FUN = sum)
  feed_ni <- aggregate(I(dry_t * ni_grade_pct / 100) ~ m, data = transform(LINE_ALL, m = m), FUN = sum)
  data.frame(month = x$m, ore_dry_t = round(x$dry_t), ni_in_feed_t = round(feed_ni[[2]], 1),
             ni_in_feni_t = round(x$ni_t, 1), recovery_pct = round(100 * x$ni_t / feed_ni[[2]], 2))
})

MAINT <- local({
  set.seed(35)
  n <- 40
  data.frame(date = sort(as.Date("2026-01-01") + sample(0:330, n)), unit = sample(UNITS$unit, n, TRUE),
             type = sample(c("Corrective", "Preventive", "Electrode paste addition", "Refractory repair"), n, TRUE),
             hours = round(rexp(n, 1 / 6), 1), cost_usd = round(rexp(n, 1 / 18000)), stringsAsFactors = FALSE)
})

SOURCES <- data.frame(
  source = c("PI historian (OSIsoft/AVEVA)", "PI tag list + tag sample", "Laboratory (LIMS)", "Schneider electricity by area",
             "APC advisor log", "Change register", "Fuel deliveries and prices", "Metallurgical balance",
             "Maintenance and consumables (CMMS)", "Atelier decision log (Phase 2)"),
  content = c("Fuel, power, feed, temperatures, O2 by unit", "18 priority tags, units, ranges; 14 days hourly",
              "Ore moisture and grade, calcine C, FeNi Ni, slag Ni", "Furnaces, kiln drives, dryer fans, auxiliaries; tariff",
              "Recommendations, setpoints, applied yes/no", "APC changes, retrofit, internal and planned initiatives",
              "Contracted and imported gas, LPG, prices", "Monthly Ni in feed, FeNi and recovery",
              "Work orders, hours, cost, electrode paste, refractory", "Recommendations, accept/decline, time applied"),
  records = c(nrow(UNIT_HIST), nrow(TAG_SAMPLE), nrow(LAB), nrow(ELEC), nrow(APC_LOG), nrow(CHANGE_REGISTER),
              nrow(FUEL_DELIV), nrow(MET_BALANCE), nrow(MAINT), NA),
  period = c("Jan 2025 \u2013 Dec 2026", "8 \u2013 21 Dec 2026", "Jul \u2013 Dec 2026", "Jan \u2013 Dec 2026", "Jun \u2013 Dec 2026",
             "2025 \u2013 2027", "Aug \u2013 Dec 2026", "Jan 2025 \u2013 Dec 2026", "Jan \u2013 Nov 2026", "Apr \u2013 May 2027"),
  used_for = c("Unit baselines, quick savings, savings measurement", "Data-quality checks, unit map",
               "Quality guardrails, recovery indicator", "Furnace kWh/t, net value", "APC overlap rule",
               "Attribution (non-routine adjustments)", "Fuel cost per t Ni, curtailment scenarios", "Recovery check",
               "Net-effect indicators", "Attribution, uptake, on/off analysis"),
  needed_by = c("5 Feb 2027", "15 / 22 Jan 2027", "5 Feb 2027", "5 Feb 2027 (history)", "5 Feb 2027 (history)",
                "15 Jan 2027", "5 Mar 2027", "5 Feb 2027", "5 Mar 2027", "Phase 2, daily"),
  stringsAsFactors = FALSE)

# ---- 6. Phase 2 simulated "real" post-retrofit data + decision log --------------
REC_TYPES <- data.frame(
  type = c("Dryer moisture target", "Kiln O2 trim / burner retune", "Calcine temperature setpoint", "Feed rate balance"),
  units = c("DRY", "KLN", "EF", "KLN"),
  effect = c(0.020, 0.028, 0.010, 0.008), stringsAsFactors = FALSE)

sim_phase2 <- function(seed = 77, block = 2) {
  set.seed(seed)
  cond <- sim_conditions(seq(P2_START, P2_END, by = "day"), seed)
  cond$state <- "Normal"; cond$tph[cond$tph == 0] <- 133
  days <- sort(unique(cond$date))
  adv_days <- days[days >= ADVICE_START]
  nb <- ceiling(length(adv_days) / block)
  pairs <- unlist(lapply(seq_len(ceiling(nb / 2)), function(i) if (runif(1) < 0.5) c(TRUE, FALSE) else c(FALSE, TRUE)))
  on_days <- adv_days[rep(pairs[seq_len(nb)], each = block)[seq_along(adv_days)]]
  cond$advice_on <- cond$date %in% on_days
  uptake <- 0.78
  out <- do.call(rbind, lapply(UNITS$unit, function(u) {
    e <- switch(substr(u, 1, 3), DRY = 0.020, KLN = 0.030, EF1 = 0.010, EF2 = 0.010)
    eff <- ifelse(cond$advice_on, e * uptake, 0)
    x <- unit_energy(cond, u, post_retrofit = TRUE, eff = eff)
    if (u == "EF1") { r <- x$date >= as.Date("2027-05-10") & x$date <= as.Date("2027-05-14"); x$state[r] <- "Planned reline (excluded)" }
    x
  }))
  out$advice_on <- cond$advice_on[match(paste(out$date, out$shift), paste(cond$date, cond$shift))]
  out$week <- as.integer(as.numeric(out$date - P2_START) %/% 7) + 1
  # decision log: recommendations on advice-on days
  dl <- do.call(rbind, lapply(on_days, function(d) {
    k <- sample(2:4, 1); ty <- REC_TYPES[sample(nrow(REC_TYPES), k, TRUE), ]
    data.frame(date = d, type = ty$type, unit_group = ty$units, expected_saving_pct = round(100 * ty$effect * runif(k, 0.6, 1.3), 2),
               decision = sample(c("Accepted", "Declined"), k, TRUE, prob = c(uptake, 1 - uptake)), stringsAsFactors = FALSE)
  }))
  dl$rec_id <- sprintf("ATL-%03d", seq_len(nrow(dl)))
  dl$operator <- sample(c("Shift A", "Shift B", "Shift C", "Shift D"), nrow(dl), TRUE)
  list(cond = cond, units = out, decisions = dl[, c("rec_id", "date", "type", "unit_group", "expected_saving_pct", "decision", "operator")])
}
P2 <- sim_phase2()
