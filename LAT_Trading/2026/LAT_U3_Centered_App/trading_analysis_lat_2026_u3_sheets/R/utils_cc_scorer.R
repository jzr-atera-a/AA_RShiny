# R/utils_cc_scorer.R - set-up success forecast: the chance that a live set-up reaches its target before its stop.
# Built on the scan's own history (scan$hist: every past case of every pattern with target-first / stop-first), so
# the labels are exactly what is traded. Honest by construction:
#   * walk-forward only: cases in time order, 5 blocks; each block is predicted by a model trained on the earlier ones
#   * compared with the simple baseline (the set-up's win rate up to then); skill = 1 - Brier(model) / Brier(baseline)
#   * the model is trusted only as far as it beat the baseline on unseen data (shrunk to the baseline otherwise)
#   * break-even win rate counts the spread: (1 + cost in R) / (1 + reward:risk)
#   * calibration: predicted vs actual in three bands on the unseen cases
# Model: ridge logistic regression (lambda 1, 25 Newton steps) on 4 features; deterministic, ported to Dart exactly.
cc_scorer_min_n <- 40L

cc_scorer_features <- function(ctx, i, d, rr) {
  ind <- ctx$ind; a <- ctx$a[i]; z <- function(x) if (is.finite(x)) x else 0
  c(1, z(ind$adx[i] / 50), z(max(-3, min(3, d * (ctx$c[i] - ind$ema50[i]) / a)) / 3), z(d * (ind$rsi[i] - 50) / 50), z(min(rr, 5) / 5))
}

cc_scorer_fit <- function(X, y, lambda = 1, iters = 25L) {
  k <- ncol(X); w <- rep(0, k)
  for (it in seq_len(iters)) {
    p <- 1 / (1 + exp(-as.vector(X %*% w))); W <- p * (1 - p)
    g <- as.vector(t(X) %*% (y - p)) - lambda * c(0, w[-1])
    H <- t(X) %*% (X * W) + diag(c(1e-9, rep(lambda, k - 1)))
    w <- w + as.vector(cc_scorer_solve(H, g))
  }
  w
}
# Gaussian elimination with partial pivoting (the same steps as the Dart port, so both give identical numbers)
cc_scorer_solve <- function(A, b) {
  n <- length(b); A <- unname(as.matrix(A)); b <- as.numeric(b)
  for (c0 in seq_len(n)) { p <- c0 - 1L + which.max(abs(A[c0:n, c0]))
    if (p != c0) { t <- A[c0, ]; A[c0, ] <- A[p, ]; A[p, ] <- t; t <- b[c0]; b[c0] <- b[p]; b[p] <- t }
    if (c0 < n) for (r in (c0 + 1):n) { f <- A[r, c0] / A[c0, c0]; A[r, ] <- A[r, ] - f * A[c0, ]; b[r] <- b[r] - f * b[c0] } }
  x <- numeric(n); for (r in n:1) { s <- b[r]; if (r < n) for (j in (r + 1):n) s <- s - A[r, j] * x[j]; x[r] <- s / A[r, r] }
  x
}
cc_scorer_prob <- function(w, x) 1 / (1 + exp(-sum(w * x)))

# the cases used for one live set-up: same pattern; too few -> same family; still too few -> every pattern in that direction
cc_scorer_cases <- function(hist, key, family, dir) {
  h <- hist[hist$outcome %in% c("target", "stop") & !is.na(hist$dir), , drop = FALSE]
  fam <- cc_catalog$family[match(h$key, cc_catalog$key)]
  s <- h[h$key == key, , drop = FALSE]; pool <- "this pattern"
  if (nrow(s) < cc_scorer_min_n) { s <- h[!is.na(fam) & fam == family, , drop = FALSE]; pool <- "its family" }
  if (nrow(s) < cc_scorer_min_n && !is.na(dir)) { s <- h[h$dir == dir, , drop = FALSE]; pool <- if (dir > 0) "every buy pattern" else "every sell pattern" }
  s <- s[order(s$i1, seq_len(nrow(s))), , drop = FALSE]
  list(cases = s, pool = pool)
}

cc_scorer_walk <- function(X, y) {
  n <- length(y); pm <- pb <- yy <- numeric(0)
  for (k in 2:5) { a <- floor(n * (k - 1) / 5); b <- floor(n * k / 5); if (a < 20 || b <= a) next
    w <- cc_scorer_fit(X[1:a, , drop = FALSE], y[1:a]); base <- (sum(y[1:a]) + 1) / (a + 2)
    for (r in (a + 1):b) { pm <- c(pm, cc_scorer_prob(w, X[r, ])); pb <- c(pb, base); yy <- c(yy, y[r]) } }
  list(pm = pm, pb = pb, y = yy)
}

cc_scorer_calib <- function(p, y) {
  if (!length(p)) return("no unseen cases")
  br <- list(c(0, 0.4, "under 40%"), c(0.4, 0.6, "40-60%"), c(0.6, 1.01, "over 60%")); out <- character(0)
  for (q in br) { m <- p >= as.numeric(q[1]) & p < as.numeric(q[2]); if (!any(m)) next
    out <- c(out, sprintf("%s: said %.0f%%, happened %.0f%% (n=%d)", q[3], 100 * mean(p[m]), 100 * mean(y[m]), sum(m))) }
  paste(out, collapse = "; ")
}

# one row per live set-up of the scan. spread = the market's spread in price units (0 = not counted)
cc_score_setups <- function(scan, spread = 0) {
  cd <- scan$current_df; ctx <- scan$ctx
  empty <- data.frame(key = character(0), label = character(0), dir = integer(0), pool = character(0), n = integer(0), base = numeric(0), p = numeric(0), lo = numeric(0), hi = numeric(0),
                      be = numeric(0), edge = numeric(0), skill = numeric(0), n_oos = integer(0), trust = numeric(0), verdict = character(0), calib = character(0), stringsAsFactors = FALSE)
  if (is.null(cd) || !nrow(cd) || is.null(scan$hist)) return(empty)
  rows <- lapply(seq_len(nrow(cd)), function(j) { r <- cd[j, ]
    if (is.na(r$dir) || !is.finite(r$entry) || !is.finite(r$invalid) || !is.finite(r$target)) return(NULL)
    risk <- abs(r$entry - r$invalid); if (risk <= 0) return(NULL); rr <- abs(r$target - r$entry) / risk
    cs <- cc_scorer_cases(scan$hist, r$key, r$family, r$dir); h <- cs$cases; n <- nrow(h)
    be <- (1 + max(0, spread) / risk) / (1 + rr)
    if (n < 10) return(data.frame(key = r$key, label = r$label, dir = r$dir, pool = cs$pool, n = n, base = NA_real_, p = NA_real_, lo = NA_real_, hi = NA_real_, be = be, edge = NA_real_,
                                  skill = NA_real_, n_oos = 0L, trust = 0, verdict = "too few past cases", calib = "", stringsAsFactors = FALSE))
    X <- t(vapply(seq_len(n), function(k) cc_scorer_features(ctx, h$i1[k], h$dir[k], if (is.finite(h$rr[k])) h$rr[k] else 0), numeric(5)))
    y <- as.numeric(h$outcome == "target"); base <- (sum(y) + 1) / (n + 2)
    wf <- cc_scorer_walk(X, y); n_oos <- length(wf$y)
    skill <- if (n_oos) 1 - mean((wf$pm - wf$y)^2) / max(1e-12, mean((wf$pb - wf$y)^2)) else NA_real_
    trust <- if (is.finite(skill) && skill > 0 && n_oos >= 30) min(1, skill * 5) * n_oos / (n_oos + 50) else 0
    w <- cc_scorer_fit(X, y); p_raw <- cc_scorer_prob(w, cc_scorer_features(ctx, r$i1, r$dir, rr))
    p <- trust * p_raw + (1 - trust) * base; band <- 1.96 * sqrt(p * (1 - p) / n)
    edge <- p - be
    verdict <- if (p - band > be) "above break-even" else if (p > be) "above break-even, within the margin of error" else if (p + band > be) "below break-even, within the margin of error" else "below break-even"
    data.frame(key = r$key, label = r$label, dir = r$dir, pool = cs$pool, n = n, base = base, p = p, lo = max(0, p - band), hi = min(1, p + band), be = be, edge = edge,
               skill = skill, n_oos = n_oos, trust = trust, verdict = verdict, calib = cc_scorer_calib(wf$pm, wf$y), stringsAsFactors = FALSE) })
  rows <- Filter(Negate(is.null), rows); if (!length(rows)) return(empty)
  do.call(rbind, rows)
}

# one line for a scenario / the ticket
cc_score_line <- function(s) {
  if (is.null(s) || !nrow(s)) return("Set-up forecast: no live set-up to score.")
  if (!is.finite(s$p[1])) return(sprintf("Set-up forecast: %s (%d past cases of %s).", s$verdict[1], s$n[1], s$pool[1]))
  sprintf("Set-up forecast: %.0f%% target first (range %.0f-%.0f%%), past rate %.0f%%, break-even %.0f%%: %s. Model trusted %.0f%% (skill %s on %d unseen cases; %d cases of %s).",
          100 * s$p[1], 100 * s$lo[1], 100 * s$hi[1], 100 * s$base[1], 100 * s$be[1], s$verdict[1], 100 * s$trust[1], if (is.finite(s$skill[1])) sprintf("%+.2f", s$skill[1]) else "n/a", s$n_oos[1], s$n[1], s$pool[1])
}

# forecasts saved at deal time (events ML_SCORE) checked against the closed trades: Brier and calibration
cc_score_check <- function(trades, events) {
  if (is.null(events) || !nrow(events) || is.null(trades) || !nrow(trades)) return(NULL)
  ev <- events[events$event_type == "ML_SCORE" & !is.na(events$trade_id), , drop = FALSE]; if (!nrow(ev)) return(NULL)
  p <- vapply(ev$response_json, function(j) { x <- tryCatch(jsonlite::fromJSON(j), error = function(e) NULL); if (is.null(x$p)) NA_real_ else as.numeric(x$p) }, 0)
  t <- trades[trades$status == "CLOSED", , drop = FALSE]; m <- match(ev$trade_id, t$trade_id); ok <- !is.na(m) & is.finite(p); if (!any(ok)) return(NULL)
  pl <- suppressWarnings(as.numeric(ifelse(is.finite(suppressWarnings(as.numeric(t$pnl_account_booked))), t$pnl_account_booked, t$pnl_account_est)))
  y <- as.numeric(pl[m[ok]] > 0); p <- p[ok]
  list(n = length(y), brier = mean((p - y)^2), brier_base = mean((mean(y) - y)^2), said = mean(p), happened = mean(y), calib = cc_scorer_calib(p, y))
}
