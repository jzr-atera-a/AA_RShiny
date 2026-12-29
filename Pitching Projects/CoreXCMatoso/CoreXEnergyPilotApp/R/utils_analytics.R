# R/utils_analytics.R
# ===============================================================================
# Analytics behind the insight and CoreX-question pages:
#   - daily aggregation of the simulated shift data
#   - baseline regression (IPMVP Option B style) with ASHRAE G14 fit statistics
#   - an M&V attribution simulation (baseline -> non-routine adjustments ->
#     switchback-verified savings) for the Incremental savings page
#   - minimum detectable effect (MDE) for net-effect metrics over a pilot window
#   - the net-value ledger for the Net operational effect page
# ===============================================================================

# SHIFTS (line level, normal operation, Jan 2025 - Oct 2026) comes from R/utils_sim.R

daily_from_shifts <- function(d) {
  agg <- aggregate(cbind(dry_t, dryer_mmbtu, kiln_mmbtu, furnace_kwh, ni_t, fuel_mmbtu) ~ date, data = d, FUN = sum)
  m <- aggregate(cbind(moisture_pct, ni_grade_pct, recovery, kiln_o2_pct, tph) ~ date, data = d, FUN = mean)
  out <- merge(agg, m, by = "date")
  out$fuel_int <- out$fuel_mmbtu / out$dry_t
  out$dryer_int <- out$dryer_mmbtu / out$dry_t
  out$kiln_int <- out$kiln_mmbtu / out$dry_t
  out$kwh_t <- out$furnace_kwh / out$dry_t
  out$lpg <- as.integer(out$date >= LPG_START)
  n_sh <- table(d$date)
  out[as.character(out$date) %in% names(n_sh)[n_sh == 3], ]
}
DAILY <- daily_from_shifts(SHIFTS)

# -- Baseline model + ASHRAE G14 statistics on held-out days ---------------------
fit_stats <- function(y, yhat, p = 1) {
  n <- length(y)
  list(cvrmse = sqrt(sum((y - yhat)^2) / max(n - p, 1)) / mean(y),
       nmbe = sum(y - yhat) / (max(n - p, 1) * mean(y)))
}

baseline_model <- function(daily, holdout = 0.2) {
  n <- nrow(daily); k <- floor(n * (1 - holdout))
  # hold out every 5th day rather than the tail, so the LPG step is in both sets
  test <- seq_len(n) %% 5 == 0
  fit <- lm(fuel_int ~ moisture_pct + tph + lpg, data = daily[!test, ])
  pred <- predict(fit, daily[test, ])
  st <- fit_stats(daily$fuel_int[test], pred, p = length(coef(fit)))
  list(fit = fit, test = test, pred_test = pred, cvrmse = st$cvrmse, nmbe = st$nmbe,
       r2 = summary(fit)$r.squared, sigma = summary(fit)$sigma,
       full = lm(fuel_int ~ moisture_pct + tph + lpg, data = daily))
}
BASE <- baseline_model(DAILY)

# -- M&V attribution simulation --------------------------------------------------
# effects are fractions of baseline fuel intensity
mv_simulate <- function(rec = 0.02, apc = 0.005, retrofit = 0.01, internal = 0.005,
                        moisture_shift = 2, days = 56, block = 2, seed = 11, switchback = TRUE) {
  set.seed(seed)
  fit <- BASE$full; sig <- summary(fit)$sigma
  dates <- seq(as.Date("2027-04-05"), by = "day", length.out = days)
  rp <- data.frame(date = dates,
                   moisture_pct = mean(DAILY$moisture_pct) + moisture_shift + rnorm(days, 0, 1.5),
                   tph = rnorm(days, 131, 4), lpg = 1L)
  rp$pred <- predict(fit, rp)
  nb <- ceiling(days / block)
  on_blocks <- if (switchback) sample(rep(c(TRUE, FALSE), length.out = nb)) else rep(TRUE, nb)
  rp$advice_on <- rep(on_blocks, each = block)[seq_len(days)]
  rp$retro_on <- seq_len(days) >= 15
  eff <- apc + internal + retrofit * rp$retro_on + rec * rp$advice_on
  rp$actual <- rp$pred * (1 - eff) + rnorm(days, 0, sig)
  rp$resid_pct <- (rp$pred - rp$actual) / rp$pred   # saving vs adjusted baseline, per day

  base_mean <- mean(DAILY$fuel_int)
  total <- mean(rp$resid_pct)
  nra <- c(retrofit = retrofit * mean(rp$retro_on), apc = apc, internal = internal)
  if (switchback && any(!rp$advice_on)) {
    adj <- rp$resid_pct - (apc + internal + retrofit * rp$retro_on)
    tt <- t.test(adj[rp$advice_on], adj[!rp$advice_on])
    rec_est <- unname(diff(rev(tt$estimate)))
    rec_ci <- as.numeric(tt$conf.int)
    p_val <- tt$p.value
  } else {
    rec_est <- total - sum(nra); rec_ci <- c(NA, NA); p_val <- NA
  }
  share_on <- mean(rp$advice_on)
  list(rp = rp, base_mean = base_mean, raw_change = (base_mean - mean(rp$actual)) / base_mean,
       routine = (mean(rp$pred) - base_mean) / base_mean, total = total, nra = nra,
       rec_true = rec, rec_est = rec_est, rec_ci = rec_ci, p = p_val, share_on = share_on,
       rec_period = rec_est * share_on, residual = total - sum(nra) - rec_est * share_on,
       switchback = switchback)
}

# -- Minimum detectable effect (two-sample, 80% power, 5% two-sided) -----------
mde <- function(sd_daily, days_each) 2.8 * sd_daily * sqrt(2 / days_each)

MDE_INPUTS <- data.frame(
  metric = c("Fuel per dry tonne (MMBTU/t)", "Furnace power (kWh/dry t)", "Ni recovery (fraction)", "Production (dry t/day)"),
  col = c("fuel_int", "kwh_t", "recovery", "dry_t"),
  stringsAsFactors = FALSE)

mde_table <- function(days) {
  res <- lapply(seq_len(nrow(MDE_INPUTS)), function(i) {
    x <- DAILY[[MDE_INPUTS$col[i]]]
    # remove the LPG step so the sd reflects day-to-day noise, not the regime change
    x <- x - ave(x, DAILY$lpg)
    m <- mean(DAILY[[MDE_INPUTS$col[i]]])
    e <- mde(sd(x), days)
    data.frame(metric = MDE_INPUTS$metric[i], mean = m, sd = sd(x), mde_abs = e, mde_rel = e / m)
  })
  do.call(rbind, res)
}

# -- Net-value ledger (US$/year) -------------------------------------------------
net_ledger <- function(fuel_pct, power_pct, thru_pct, recov_pp, offspec_pct, other_k,
                       gas_price, power_price, ni_price, margin) {
  fuel_mmbtu_yr <- CONTEXT$fuel_need * 365
  power_mwh_yr <- mean(DAILY$furnace_kwh) * 365 / 1000
  ni_yr <- mean(DAILY$ni_t) * 365
  rec0 <- mean(DAILY$recovery)
  v <- c(
    "Fuel saving" = fuel_pct / 100 * fuel_mmbtu_yr * gas_price,
    "Power saving" = power_pct / 100 * power_mwh_yr * power_price,
    "Throughput change" = thru_pct / 100 * ni_yr * ni_price * margin,
    "Ni recovery change" = (recov_pp / 100) / rec0 * ni_yr * ni_price,
    "Off-spec / quality" = -offspec_pct / 100 * ni_yr * ni_price * 0.10,
    "Other operating costs" = -other_k * 1000)
  list(items = v, net = sum(v), ni_yr = ni_yr, power_mwh_yr = power_mwh_yr)
}

# ===============================================================================
# UNIT-LEVEL MODELLING (Joseph's scope: baselines, quick savings, calibration,
# measured savings, uncertainty) - all on SIMULATED data
# ===============================================================================

unit_daily <- function(u, d = UNIT_HIST, states = "Normal") {
  x <- d[d$unit == u & d$state %in% states, ]
  key <- x$date
  agg <- aggregate(cbind(energy, feed_t) ~ date, data = x, FUN = sum)
  m <- aggregate(cbind(moisture_pct, tph, kiln_o2_pct, calcine_c) ~ date, data = x, FUN = mean)
  n <- aggregate(feed_t ~ date, data = x, FUN = length); names(n)[2] <- "n_shift"
  out <- merge(merge(agg, m, by = "date"), n, by = "date")
  out <- out[out$n_shift == 3, ]
  out$intensity <- out$energy / out$feed_t
  out$lpg <- as.integer(out$date >= LPG_START)
  out$apc_step <- as.integer(out$date >= as.Date("2025-06-15"))
  out$maint_step <- as.integer(out$date >= as.Date("2026-03-10"))
  out
}

UNIT_FORMULA <- list(
  DRY1 = intensity ~ moisture_pct + tph + lpg + maint_step,
  DRY2 = intensity ~ moisture_pct + tph + lpg,
  KLN1 = intensity ~ tph + kiln_o2_pct + moisture_pct + lpg,
  KLN2 = intensity ~ tph + kiln_o2_pct + moisture_pct + lpg,
  EF1 = intensity ~ calcine_c + tph + apc_step,
  EF2 = intensity ~ calcine_c + tph + apc_step)

fit_unit <- function(u) {
  d <- unit_daily(u)
  d <- d[d$date < as.Date("2026-11-01"), ]
  test <- seq_len(nrow(d)) %% 5 == 0
  f <- UNIT_FORMULA[[u]]
  m_train <- lm(f, data = d[!test, ])
  pr <- predict(m_train, d[test, ])
  st <- fit_stats(d$intensity[test], pr, p = length(coef(m_train)))
  full <- lm(f, data = d)
  d$pred <- predict(full, d)
  list(unit = u, data = d, model = full, cvrmse = st$cvrmse, nmbe = st$nmbe, r2 = summary(full)$r.squared,
       n = nrow(d), sigma = summary(full)$sigma, test = test, pred_test = pr)
}
UNIT_FITS <- setNames(lapply(UNITS$unit, fit_unit), UNITS$unit)

unit_fit_table <- function() {
  do.call(rbind, lapply(UNIT_FITS, function(f) {
    data.frame(unit = f$unit, name = UNITS$name[UNITS$unit == f$unit], status = UNITS$status[UNITS$unit == f$unit],
               metric = UNITS$metric[UNITS$unit == f$unit], days = f$n, mean = mean(f$data$intensity),
               r2 = f$r2, cvrmse = f$cvrmse, nmbe = f$nmbe,
               pass = f$cvrmse <= 0.15 && abs(f$nmbe) <= 0.05, stringsAsFactors = FALSE)
  }))
}

driver_effects <- function(u) {
  f <- UNIT_FITS[[u]]; cf <- coef(f$model); m <- mean(f$data$intensity)
  lab <- c(moisture_pct = "+1 pp ore moisture", tph = "+10 t/h throughput", kiln_o2_pct = "+1 pp kiln flue-gas O2",
           calcine_c = "+10 \u00b0C calcine temperature", lpg = "LPG bridge period", maint_step = "After burner maintenance (CR-02)",
           apc_step = "After APC retune (CR-01)")
  sc <- c(moisture_pct = 1, tph = 10, kiln_o2_pct = 1, calcine_c = 10, lpg = 1, maint_step = 1, apc_step = 1)
  k <- intersect(names(cf), names(lab))
  se <- summary(f$model)$coefficients[k, 2]
  data.frame(driver = unname(lab[k]), effect_pct = 100 * cf[k] * sc[k] / m, ci = 100 * 1.96 * se * sc[k] / m, stringsAsFactors = FALSE)
}

# ASHRAE Guideline 14 fractional savings uncertainty (approximation with lag-1 autocorrelation)
fsu <- function(cv, n, m, F, rho = 0, t = 1) {
  np <- n * (1 - rho) / (1 + rho)
  t * 1.26 * cv * sqrt((n / np) * (1 + 2 / np) * (1 / m)) / F
}

# -- Quick savings shortlist (unchanged units; PI option) -----------------------
boot_ci <- function(x, f, B = 400, seed = 5) {
  set.seed(seed); v <- replicate(B, f(x[sample(nrow(x), replace = TRUE), ])); quantile(v, c(0.05, 0.95), na.rm = TRUE)
}

quick_savings <- function(gas_price = 25, power_price = 90) {
  h <- UNIT_HIST[UNIT_HIST$state == "Normal" & UNIT_HIST$date < as.Date("2026-11-01"), ]
  crew_gap <- function(x) {
    m <- tapply(x$intensity, x$crew, mean); w <- tapply(x$feed_t, x$crew, sum)
    sum(pmax(m - median(m), 0) * w) / sum(x$energy)
  }
  k <- h[h$unit == "KLN1", ]; dr <- h[h$unit == "DRY1", ]
  kiln_day <- mean(aggregate(energy ~ date, h[h$unit %in% c("KLN1", "KLN2"), ], sum)$energy)
  dry_day <- mean(aggregate(energy ~ date, h[h$unit %in% c("DRY1", "DRY2"), ], sum)$energy)
  ef_day <- mean(aggregate(energy ~ date, h[h$unit %in% c("EF1", "EF2"), ], sum)$energy)
  g1 <- crew_gap(k); c1 <- boot_ci(k, crew_gap)
  g2 <- crew_gap(dr); c2 <- boot_ci(dr, crew_gap)
  # kiln O2 retune after LPG: bring O2 from post-LPG mean to 3.6%
  b_o2 <- coef(UNIT_FITS$KLN1$model)[["kiln_o2_pct"]]; se_o2 <- summary(UNIT_FITS$KLN1$model)$coefficients["kiln_o2_pct", 2]
  o2_post <- mean(h$kiln_o2_pct[h$unit == "KLN1" & h$date >= LPG_START])
  kmean <- mean(UNIT_FITS$KLN1$data$intensity)
  g3 <- b_o2 * (o2_post - 3.6) / kmean; c3 <- c(b_o2 - 1.645 * se_o2, b_o2 + 1.645 * se_o2) * (o2_post - 3.6) / kmean
  # dryer load balance: shift 10% of feed from Dryer 2 to Dryer 1
  d12 <- mean(UNIT_FITS$DRY2$data$intensity) - mean(UNIT_FITS$DRY1$data$intensity)
  g4 <- 0.10 * 0.5 * d12 / mean(c(UNIT_FITS$DRY1$data$intensity, UNIT_FITS$DRY2$data$intensity)); c4 <- g4 * c(0.4, 1.4)
  # calcine +10 C: furnace power saved vs extra kiln fuel (assumption 0.012 MMBTU/t per 10 C)
  b_c <- -coef(UNIT_FITS$EF1$model)[["calcine_c"]] * 10
  feed_day <- 3192
  ef_save_usd <- b_c * feed_day / 1000 * power_price
  kiln_cost_usd <- 0.012 * feed_day * gas_price
  out <- data.frame(
    id = c("QS1", "QS2", "QS3", "QS4", "QS5"),
    opportunity = c("Kiln: bring weaker crews to median practice", "Dryer: bring weaker crews to median practice",
                    "Kiln: retune burners / O2 after the LPG switch", "Dryer: shift 10% of load to the more efficient Dryer 1",
                    "Calcine +10 \u00b0C: furnace power vs kiln fuel trade-off"),
    unit = c("Kiln 1-2", "Dryer 1-2", "Kiln 1-2", "Dryer 1-2", "Kiln + furnaces"),
    saving_pct = 100 * c(g1, g2, g3, g4, NA),
    lo = 100 * c(c1[1], c2[1], c3[1], c4[1], NA), hi = 100 * c(c1[2], c2[2], c3[2], c4[2], NA),
    mmbtu_day = c(g1 * kiln_day, g2 * dry_day, g3 * kiln_day, g4 * dry_day, -0.012 * feed_day),
    stringsAsFactors = FALSE)
  out$usd_yr <- out$mmbtu_day * gas_price * 365
  out$usd_yr[5] <- (ef_save_usd - kiln_cost_usd) * 365
  out$confidence <- c("High", "Medium", "Medium", "Low", "Low \u2013 test in twin")
  out$needs_sim <- c("No", "No", "No", "No", "Yes")
  out
}

# -- Twin calibration on replayed Phase 2 shifts (weeks 1-2) -------------------
twin_calibration <- function(seed = 91) {
  set.seed(seed)
  x <- P2$units[P2$units$date < ADVICE_START, ]
  pre <- c(DRY1 = 0.025, DRY2 = -0.032, KLN1 = 0.041, KLN2 = 0.072, EF1 = -0.021, EF2 = -0.058)
  post <- c(DRY1 = 0.006, DRY2 = -0.004, KLN1 = 0.009, KLN2 = 0.018, EF1 = -0.003, EF2 = -0.011)
  noise <- c(DRY1 = 0.045, DRY2 = 0.045, KLN1 = 0.03, KLN2 = 0.035, EF1 = 0.025, EF2 = 0.03)
  x$twin_before <- x$intensity * (1 + pre[x$unit] + rnorm(nrow(x), 0, noise[x$unit]))
  x$twin_after <- x$intensity * (1 + post[x$unit] + rnorm(nrow(x), 0, noise[x$unit] * 0.8))
  st <- do.call(rbind, lapply(split(x, x$unit), function(d) {
    b <- fit_stats(d$intensity, d$twin_before, 1); a <- fit_stats(d$intensity, d$twin_after, 1)
    data.frame(unit = d$unit[1], shifts = nrow(d), nmbe_before = -b$nmbe, cv_before = b$cvrmse,
               nmbe_after = -a$nmbe, cv_after = a$cvrmse,
               pass = abs(a$nmbe) <= 0.05 && a$cvrmse <= 0.15, stringsAsFactors = FALSE)
  }))
  list(data = x, stats = st)
}
TWIN <- twin_calibration()

# -- Phase 2 savings measurement --------------------------------------------------
phase2_measure <- function() {
  res <- lapply(UNITS$unit, function(u) {
    d <- unit_daily(u, P2$units, states = "Normal")
    d$lpg <- 1L; d$apc_step <- 1L; d$maint_step <- 1L
    m <- UNIT_FITS[[u]]$model
    d$base_hist <- predict(m, d)
    cal <- d$date < ADVICE_START
    if (UNITS$retrofit[UNITS$unit == u]) {
      # post-retrofit baseline: slopes from history, level re-set on calibration weeks 1-2
      d$baseline <- d$base_hist - mean(d$base_hist[cal] - d$intensity[cal])
      cv <- sd(d$intensity[cal] - d$baseline[cal]) / mean(d$intensity[cal])
      n_base <- sum(cal)
    } else {
      d$baseline <- d$base_hist
      cv <- UNIT_FITS[[u]]$cvrmse; n_base <- UNIT_FITS[[u]]$n
    }
    d$advice_on <- d$date %in% unique(P2$units$date[P2$units$advice_on])
    d$saving <- (d$baseline - d$intensity) * d$feed_t
    d$saving_pct <- (d$baseline - d$intensity) / d$baseline
    adv <- d[!cal, ]
    on <- adv$saving_pct[adv$advice_on]; off <- adv$saving_pct[!adv$advice_on]
    tt <- t.test(on, off)
    F_on <- mean(on) - mean(off)
    rho <- suppressWarnings(acf(d$intensity - d$baseline, plot = FALSE, lag.max = 1)$acf[2])
    list(unit = u, d = d, cv = cv, n_base = n_base, on_effect = F_on, ci = as.numeric(tt$conf.int), p = tt$p.value,
         period_saving = mean(adv$saving_pct), m = nrow(adv),
         fsu = fsu(cv, n_base, sum(adv$advice_on), max(F_on, 1e-4), rho = max(0, rho), t = 1))
  })
  setNames(res, UNITS$unit)
}
P2M <- phase2_measure()

# Fuel units together (dryers + kilns): the headline measured saving
fuel_total_measure <- function() {
  fu <- c("DRY1", "DRY2", "KLN1", "KLN2")
  all <- do.call(rbind, lapply(P2M[fu], function(r) r$d[, c("date", "baseline", "intensity", "feed_t", "advice_on")]))
  d <- aggregate(cbind(b = baseline * feed_t, a = intensity * feed_t) ~ date + advice_on, data = all, FUN = sum)
  d <- d[order(d$date), ]
  d$saving_pct <- (d$b - d$a) / d$b
  cal <- d$date < ADVICE_START; adv <- d[!cal, ]
  tt <- t.test(adv$saving_pct[adv$advice_on], adv$saving_pct[!adv$advice_on])
  F_on <- unname(tt$estimate[1] - tt$estimate[2])
  cv <- sd(d$saving_pct[cal]) ; n <- sum(cal)
  rho <- max(0, acf(d$saving_pct, plot = FALSE, lag.max = 1)$acf[2])
  list(d = d, on_effect = F_on, ci = as.numeric(tt$conf.int), p = tt$p.value, cv = cv,
       fsu = fsu(cv, n, sum(adv$advice_on), F_on, rho), period = mean(adv$saving_pct),
       mmbtu_day_on = F_on * mean(adv$b[adv$advice_on]))
}
FUELM <- fuel_total_measure()

phase2_summary <- function(gas_price = 25, power_price = 90) {
  do.call(rbind, lapply(P2M, function(r) {
    u <- r$unit; fuel <- UNITS$energy[UNITS$unit == u] == "Fuel"
    adv <- r$d[r$d$date >= ADVICE_START, ]
    usd_day <- mean(adv$saving[adv$advice_on]) * if (fuel) gas_price else power_price / 1000
    data.frame(unit = u, name = UNITS$name[UNITS$unit == u], status = UNITS$status[UNITS$unit == u],
               baseline = if (UNITS$retrofit[UNITS$unit == u]) "Post-retrofit (wk 1-2)" else "History (2025-26)",
               on_effect = r$on_effect, lo = r$ci[1], hi = r$ci[2], p = r$p,
               period_saving = r$period_saving, fsu = r$fsu, usd_yr_on = usd_day * 365, stringsAsFactors = FALSE)
  }))
}

weekly_results <- function() {
  all <- do.call(rbind, lapply(P2M, function(r) transform(r$d, unit = r$unit)))
  all <- all[all$date >= ADVICE_START, ]
  all$week <- as.integer(as.numeric(all$date - P2_START) %/% 7) + 1
  fuel <- all$unit %in% c("DRY1", "DRY2", "KLN1", "KLN2")
  wk <- sort(unique(all$week))
  rec <- P2$cond
  do.call(rbind, lapply(wk, function(w) {
    f <- all[fuel & all$week == w, ]; e <- all[!fuel & all$week == w, ]
    dl <- P2$decisions[as.integer(as.numeric(P2$decisions$date - P2_START) %/% 7) + 1 == w, ]
    rr <- rec[as.integer(as.numeric(rec$date - P2_START) %/% 7) + 1 == w, ]
    data.frame(week = w, from = min(all$date[all$week == w]),
               fuel_saving_pct = 100 * sum(f$saving) / sum(f$baseline * f$feed_t),
               power_saving_pct = 100 * sum(e$saving) / sum(e$baseline * e$feed_t),
               advice_days = length(unique(all$date[all$week == w & all$advice_on])),
               recs = nrow(dl), uptake_pct = if (nrow(dl)) 100 * mean(dl$decision == "Accepted") else NA,
               recovery_pct = 100 * mean(rr$recovery), stringsAsFactors = FALSE)
  }))
}

# -- Fuel cost per tonne of nickel ------------------------------------------------
fuel_cost_daily <- function(p_con = 9, p_imp = 25, p_lpg = 32) {
  f <- FUEL_DELIV
  ni <- aggregate(ni_t ~ date, data = LINE_ALL, FUN = sum)
  f$ni_t <- ni$ni_t[match(f$date, ni$date)]
  f$cost <- f$contracted_gas * p_con + f$imported_gas * p_imp + f$lpg * p_lpg
  f$cost_tni <- ifelse(f$ni_t > 5, f$cost / f$ni_t, NA)
  f$cost_all_contracted <- ifelse(f$ni_t > 5, f$need * p_con / f$ni_t, NA)
  f
}

curtailment_scenario <- function(gas, lpg_cap = 2600, need_full = 9000, min_rate = 0.55) {
  # line rate limited by available fuel; reduced rate costs +6% fuel per tonne
  avail <- gas + lpg_cap
  rate <- pmin(1, avail / need_full)
  rate_eff <- pmin(1, avail / (need_full * (1 + 0.06 * (rate < 1))))
  running <- rate_eff >= min_rate
  ni <- ifelse(running, 37.6 * rate_eff, 0)
  data.frame(gas = gas, rate = ifelse(running, rate_eff, 0), ni_t_day = ni,
             ni_per_k_mmbtu = ifelse(running, 1000 * ni / pmin(avail, need_full * (1 + 0.06 * (rate < 1))), 0))
}

# -- Joseph's performance metrics ---------------------------------------------------
performance_metrics <- function() {
  ft <- unit_fit_table(); tw <- TWIN$stats; ps <- phase2_summary(); wr <- weekly_results(); q <- tag_quality()
  qs <- quick_savings()
  fuel_units <- ps$unit %in% c("DRY1", "DRY2", "KLN1", "KLN2")
  data.frame(
    stage = c("Phase 1", "Phase 1", "Phase 1", "Phase 1", "Phase 1", "Phase 1",
              "Phase 2 wk 1-2", "Phase 2 wk 1-2", "Phase 2 wk 1-2", "Phase 2 wk 3-8", "Phase 2 wk 3-8",
              "Phase 2 wk 3-8", "Phase 2 wk 3-8", "Phase 2 wk 3-8", "End of Phase 2"),
    metric = c("Priority tags complete (tag sample)", "Data-quality findings issued", "Unchanged-unit baselines within ASHRAE G14 limits",
               "Quick-savings opportunities quantified with ranges", "Pilot measures defined for site review", "M&V plan ready for the gate",
               "Time to verified real data", "Twin units within calibration tolerance", "Post-retrofit baselines agreed",
               "Weekly results issued", "Fuel saving when advice is on (fuel units)", "Fractional savings uncertainty (fuel units, 68%)",
               "Recommendation uptake", "Ni recovery vs baseline band", "Final savings report"),
    target = c("\u2265 95%", "\u2264 10 working days", "CV(RMSE) \u2264 15%, NMBE \u00b15%", "\u2265 5", "By 5 Mar 2027", "By 2 Apr 2027",
               "\u2264 2 weeks", "6 of 6 (NMBE \u00b15%, CV \u2264 15%)", "KLN2, EF2 by 16 Apr", "6 of 6 weeks",
               "Measured, not guaranteed (plan 1\u20133%)", "< 50%", "Reported", "No detectable drop", "28 May (11 Jun latest)"),
    result = c(fmt_pct(mean(q$completeness)), "7 working days (simulated)",
               paste0(sum(ft$pass[ft$status == "Unchanged"]), " of ", sum(ft$status == "Unchanged"), " pass"),
               as.character(nrow(qs)), "On plan (simulated)", "On plan (simulated)", "8 working days (simulated)",
               paste0(sum(tw$pass), " of ", nrow(tw), " pass"), "2 of 2 (simulated)", paste0(nrow(wr), " of 6"),
               paste0(fmt_pct(FUELM$on_effect), " (95% CI ", fmt_pct(FUELM$ci[1]), " to ", fmt_pct(FUELM$ci[2]), ")"),
               fmt_pct(FUELM$fsu, 0),
               fmt_pct(mean(P2$decisions$decision == "Accepted"), 0),
               paste0(formatC(100 * mean(P2$cond$recovery), format = "f", digits = 1), "% vs 88.0% (within band)"),
               "On plan (simulated)"),
    status = c(if (mean(q$completeness) >= 0.95) "Met" else "At risk", "Met",
               if (all(ft$pass[ft$status == "Unchanged"])) "Met" else "At risk", "Met", "On track", "On track", "Met",
               if (all(tw$pass)) "Met" else "At risk", "Met", "Met", "Reported",
               if (FUELM$fsu < 0.5) "Met" else "At risk", "Reported", "Met", "On track"),
    stringsAsFactors = FALSE)
}
