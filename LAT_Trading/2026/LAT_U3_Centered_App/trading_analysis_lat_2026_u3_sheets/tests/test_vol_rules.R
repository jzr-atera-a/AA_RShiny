# tests/test_vol_rules.R - Improvements #4 volatility regime sizing and #8 volume confirmation for breakouts
# (R/utils_vol_rules.R) and their plan rows in cc_plan_check. No Shiny. Run: Rscript tests/test_vol_rules.R
`%||%` <- function(a, b) if (is.null(a)) b else a; source("R/utils_vol_rules.R"); source("R/utils_week_bias.R"); source("R/utils_cc_plan.R")
pass <- 0L; fail <- 0L; ok <- function(c, m) { if (isTRUE(c)) { pass <<- pass + 1L; cat("  ok  ", m, "\n") } else { fail <<- fail + 1L; cat("  FAIL", m, "\n") } }
mk <- function(rng, vol = NULL, drift = 0) { n <- length(rng); c <- 100 + cumsum(rep(drift, n)); data.frame(high = c + rng / 2, low = c - rng / 2, close = c, volume = if (is.null(vol)) rep(NA_real_, n) else vol) }
atr <- function(b, k = 14) { r <- b$high - b$low; as.numeric(stats::filter(r, rep(1 / k, k), sides = 1)) |> (\(x) ifelse(is.na(x), r, x))() }
b <- mk(rep(1, 120)); v <- cc_vol_regime(b, atr(b)); ok(v$regime == "NORMAL" || v$regime == "HIGH" || v$regime == "LOW", "a steady market gets a regime")
ok(!v$spike && v$factor == 1, "steady: no spike, no size cut")
b <- mk(c(rep(1, 100), seq(1.2, 2.4, length.out = 20))); v <- cc_vol_regime(b, atr(b)); ok(v$regime == "HIGH" && v$factor < 1 && v$factor >= 0.5 && grepl("size x", v$text), sprintf("rising ranges: HIGH, size x %.2f (never below 0.5)", v$factor))
b <- mk(c(rep(2, 100), rep(0.6, 20))); v <- cc_vol_regime(b, atr(b)); ok(v$regime == "LOW" && v$factor == 1, "quiet market: LOW, size unchanged")
b <- mk(c(rep(1, 118), 1, 4)); v <- cc_vol_regime(b, atr(b)); ok(v$spike && grepl("SPIKE", v$text), "a 4-ATR candle: spike, wait")
ok(cc_vol_regime(mk(rep(1, 10)), atr(mk(rep(1, 10))))$regime == "unknown", "too few candles: unknown")
# breakouts
ok(identical(cc_is_breakout(data.frame(id = c("BUY breakout of 66.20", "SELL pivot bounce", "BUY failed breakout fade", "SELL"), basis = "", strategy = c("", "", "", "STRADDLE"))), c(TRUE, FALSE, FALSE, TRUE)), "breakout scenarios recognised (not a failed-breakout fade)")
up <- mk(rep(1, 40), vol = c(rep(100, 39), 180), drift = 0.1); vc <- cc_vol_confirm(up, 1)
ok(isTRUE(vc$ok) && abs(vc$ratio - 1.8) < 1e-9 && vc$obv_ok, "buy breakout on 1.8x volume with OBV rising: confirmed")
ok(identical(cc_vol_confirm(up, -1)$ok, FALSE), "the same volume does not confirm a sell (OBV against it)")
ok(identical(cc_vol_confirm(mk(rep(1, 40), vol = rep(100, 40), drift = 0.1), 1)$ok, FALSE), "average volume: not confirmed")
ok(is.na(cc_vol_confirm(mk(rep(1, 40)), 1)$ok), "no volume from the broker: not checked")
# plan rows
row <- function(rule, ok, detail) data.frame(rule = rule, ok = ok, detail = detail, stringsAsFactors = FALSE)
base <- list(epic = "X", markets = "X", from = "00:00", to = "23:59", now = as.POSIXct("2026-12-16 10:00", tz = "Europe/London"), max_day = 9, n_today = 0, max_loss_pct = 2, balance = 10000, pnl_today = 0,
             side = "BUY", d = "UP", h4 = "UP", fit = "with", min_rrr = 1.5, ctr_extra = 0.5, rrr = 2, size = 4, plan_size = 4, news = NULL, rules = character(0), ticks = logical(0))
get <- function(p, k) { pc <- cc_plan_check(p); pc[startsWith(pc$rule, k), , drop = FALSE] }
x <- base; ok(!nrow(get(x, "Volatility")) && !nrow(get(x, "Volume")), "older callers: no new rows")
x$vol <- list(regime = "HIGH", factor = 0.6, spike = FALSE, text = "HIGH volatility"); x$modes <- list(volreg = "warn")
r <- get(x, "Volatility regime"); ok(identical(r$ok, FALSE) && r$mode == "warn" && grepl("Size 2.4 or less", r$detail), "HIGH regime, size 4 above 0.6 x 4 = 2.4: fails as a warning")
x$size <- 2; ok(isTRUE(get(x, "Volatility regime")$ok), "size 2.4 or less: passes")
x$vol$spike <- TRUE; ok(identical(get(x, "Volatility regime")$ok, FALSE) && grepl("Wait a few candles", get(x, "Volatility regime")$detail), "right after a spike: wait")
x <- base; x$vol <- list(regime = "NORMAL", factor = 1, spike = FALSE, text = "NORMAL"); ok(isTRUE(get(x, "Volatility regime")$ok), "normal regime passes")
x <- base; x$breakout <- TRUE; x$volc <- list(ok = FALSE, text = "last candle volume 0.9x"); x$modes <- list(volconf = "block"); r <- get(x, "Volume confirms"); ok(identical(r$ok, FALSE) && r$mode == "block", "unconfirmed breakout: fails (Block if set)")
x$breakout <- FALSE; ok(!nrow(get(x, "Volume confirms")), "not a breakout: no volume row")
ok(all(c("volreg", "volconf") %in% names(cc_plan_mode_rules)), "both rules have Block / Warn / Off in Setup")
cat(sprintf("\n%d passed, %d failed\n", pass, fail)); if (fail == 0) cat("ALL VOLATILITY / VOLUME CHECKS PASSED\n"); quit(status = if (fail == 0) 0 else 1)
