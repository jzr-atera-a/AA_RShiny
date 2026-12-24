# R/utils_vol_rules.R - Improvements Proposed, column 1:
#  #4 Volatility regime sizing: the ATR now against its own last 100 candles gives the regime (LOW / NORMAL / HIGH) and
#     spots a volatility spike (a candle of 2.5 ATR or more, or the ATR up 50% in 5 candles). In a HIGH regime the size is
#     cut by (usual ATR / ATR now), never below half, so the money at risk stays near the plan's; right after a spike the
#     plan says wait (the first move after a shock is the least reliable).
#  #8 Volume confirmation for breakouts: a breakout scenario (straddle, opening-range, any "break" set-up) needs the
#     breakout candle's volume at 1.2x its 20-candle average or more and On-Balance Volume rising in the trade's direction
#     over 10 candles. Capital.com volume is tick volume, so it is used only relative to itself.
# Both are plan rules (Setup: Block / Warn / Off, Warn by default). Pure R: tests/test_vol_rules.R.
`%||%` <- function(a, b) if (is.null(a)) b else a

# b: data.frame(high, low, close[, volume]) oldest first; a: the ATR series for those candles (same length)
cc_vol_regime <- function(b, a, look = 100, hi_q = 0.7, lo_q = 0.3, spike_k = 2.5, jump = 1.5, recent = 3) {
  n <- NROW(b); if (n < 30 || length(a) != n || !is.finite(a[n])) return(list(regime = "unknown", pct = NA_real_, atr = NA_real_, usual = NA_real_, spike = FALSE, factor = 1, text = "not enough candles"))
  w <- max(1, n - look + 1):n; aa <- a[w][is.finite(a[w])]; usual <- stats::median(aa); pct <- 100 * mean(aa <= a[n])
  rg <- if (pct >= 100 * hi_q) "HIGH" else if (pct <= 100 * lo_q) "LOW" else "NORMAL"
  rng <- b$high - b$low; ks <- max(2, n - recent + 1):n
  big <- any(rng[ks] >= spike_k * a[ks - 1], na.rm = TRUE); jmp <- n > 6 && is.finite(a[n - 5]) && a[n] >= jump * a[n - 5]
  spike <- isTRUE(big || jmp); f <- if (rg == "HIGH") max(0.5, min(1, usual / a[n])) else 1
  list(regime = rg, pct = pct, atr = a[n], usual = usual, spike = spike, factor = f,
       text = sprintf("%s volatility: ATR %s is at the %.0fth percentile of the last %d candles (usual %s)%s%s", rg, format(signif(a[n], 4)), pct, length(aa), format(signif(usual, 4)),
                      if (rg == "HIGH") sprintf("; size x %.2f keeps the money at risk near your plan", f) else "",
                      if (spike) "; VOLATILITY SPIKE in the last candles: wait for it to settle" else "")) }

# a scenario (or the ticket) that trades a breakout
cc_is_breakout <- function(x) { t <- tolower(paste(x$id %||% "", x$basis %||% "", x$keys %||% "", x$setup4 %||% "", x$strategy %||% ""))
  grepl("break|straddle|opening.range|\\borb\\b|range expansion|squeeze", t) & !grepl("false break|failed break|fakeout", t) }

# volume behind a move in direction dir (+1 buy, -1 sell) on the last candle
cc_vol_confirm <- function(b, dir, look = 20, need = 1.2, obv_n = 10) {
  v <- b$volume; n <- NROW(b)
  if (is.null(v) || n < look + 2 || sum(v[is.finite(v)], na.rm = TRUE) <= 0) return(list(ok = NA, ratio = NA_real_, obv_ok = NA, text = "no volume from the broker for this market"))
  avg <- mean(v[(n - look):(n - 1)], na.rm = TRUE); ratio <- if (is.finite(avg) && avg > 0) v[n] / avg else NA_real_
  obv <- cumsum(sign(c(0, diff(b$close))) * ifelse(is.finite(v), v, 0)); obv_ok <- n > obv_n && dir * (obv[n] - obv[n - obv_n]) > 0
  ok <- is.finite(ratio) && ratio >= need && obv_ok
  list(ok = ok, ratio = ratio, obv_ok = obv_ok, text = sprintf("last candle volume %.1fx its %d-candle average (need %.1fx); OBV %s over %d candles%s", ratio, look, need,
       if (obv_ok) (if (dir > 0) "rising" else "falling") else "not confirming", obv_n, " (tick volume)")) }

# the two plan rows (added in cc_plan_check when the caller passes vol / volc)
cc_vol_rows <- function(p, row) { out <- list()
  v <- p[["vol"]]; if (!is.null(v)) {
    base <- if (is.finite(p[["max_size"]] %||% NA)) p[["max_size"]] else p[["plan_size"]] %||% NA; cap <- if (is.finite(base)) v$factor * base else NA
    ok <- if (v$regime == "unknown") NA else if (isTRUE(v$spike)) FALSE else if (v$regime == "HIGH") (!is.finite(cap) || !is.finite(p$size %||% NA) || p$size <= cap + 1e-9) else TRUE
    out[[1]] <- row("Volatility regime (ATR now vs usual)", ok, if (v$regime == "unknown") "not measured (not enough candles)" else if (isTRUE(v$spike)) paste0(v$text, ". Wait a few candles before a new deal.")
      else if (v$regime == "HIGH") sprintf("%s. Size %s or less (%s).", v$text, if (is.finite(cap)) format(round(cap, 2)) else "-", if (isTRUE(ok)) "yours is within it" else "yours is above it") else v$text) }
  vc <- p[["volc"]]; if (isTRUE(p[["breakout"]]) && !is.null(vc)) out[[length(out) + 1]] <- row("Volume confirms the breakout", vc$ok, vc$text)
  out }
