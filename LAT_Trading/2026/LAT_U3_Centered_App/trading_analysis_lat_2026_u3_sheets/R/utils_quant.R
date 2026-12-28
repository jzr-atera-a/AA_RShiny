# R/utils_quant.R - 26 Dec 2026 (1.19.0): Quant Research engines, part 1.
# Shared data layer (Yahoo daily prices cached on disk once a day, or simulated markets), the shared testing harness
# (H2's walk-forward, bootstrap, PBO and no-skill Sharpe bar, plus a Bayesian Sharpe), and the engines of four pages:
# FX Factors, Pairs & Spreads, Factor Lab and Forecasts. Base R and the packages the app already has; nothing new.
# Sources of the methods are listed in QR_REFS (shown in the Learning Library and under each page).

`%||%` <- function(a, b) if (is.null(a)) b else a

# ---- 1. data layer ---------------------------------------------------------------------------------------------------
qr_cache_dir <- function() { d <- Sys.getenv("LAT_U3_QUANT_CACHE", file.path(path.expand("~"), ".lat_u3_cache", "quant")); dir.create(d, FALSE, TRUE); d }
qr_cache_file <- function(sym, range) file.path(qr_cache_dir(), sprintf("%s_%s_%s.rds", gsub("[^A-Za-z0-9]", "_", sym), range, format(Sys.Date())))
# daily bars for many Yahoo symbols; each symbol is read from Yahoo at most once a day (the file is kept for the day)
qr_load <- function(symbols, range = "10y", fetch = hf_fetch_many, cache = TRUE, progress = NULL) {
  symbols <- unique(toupper(trimws(symbols))); symbols <- symbols[nzchar(symbols)]; out <- list(); err <- character(0)
  if (cache) for (s in symbols) { f <- qr_cache_file(s, range); if (file.exists(f)) { x <- tryCatch(readRDS(f), error = function(e) NULL); if (!is.null(x)) out[[s]] <- x } }
  need <- setdiff(symbols, names(out))
  if (length(need)) { r <- tryCatch(fetch(need, range, progress = progress), error = function(e) list(data = list(), failed = stats::setNames(rep(conditionMessage(e), length(need)), need)))
    for (s in names(r$data)) { out[[s]] <- r$data[[s]]; if (cache) tryCatch(saveRDS(r$data[[s]], qr_cache_file(s, range)), error = function(e) NULL) }
    err <- r$failed %||% character(0) }
  old <- list.files(qr_cache_dir(), "\\.rds$", full.names = TRUE); old <- old[!grepl(format(Sys.Date()), old, fixed = TRUE)]; if (length(old)) unlink(old)
  list(data = out[intersect(symbols, names(out))], failed = err) }
# one matrix of adjusted closes on the weekdays of all markets; a market's holiday keeps its last price (at most 5 days)
qr_align <- function(data, col = "adj") {
  if (!length(data)) stop("No prices.")
  cal <- sort(unique(do.call(c, lapply(data, function(d) d$date[as.integer(format(d$date, "%u")) < 6]))))
  m <- vapply(data, function(d) { i <- findInterval(as.numeric(cal), as.numeric(d$date)); v <- ifelse(i > 0, d[[col]][pmax(1, i)], NA_real_)
    v[i > 0 & as.numeric(cal) - as.numeric(d$date[pmax(1, i)]) > 5] <- NA_real_; v }, numeric(length(cal)))
  if (!is.matrix(m)) m <- matrix(m, ncol = length(data), dimnames = list(NULL, names(data)))
  list(date = cal, m = m) }
# simulated daily OHLCV bars for one market (H2's simulator, plus a volume series)
qr_sim_bars <- function(n = 2500L, kind = "mixed", seed = 1L, vol = 0.01, start = 100) {
  b <- rl_simulate(n, kind, vol, seed, start); set.seed(seed + 99L)
  r <- c(0, diff(log(b$close))); b$volume <- round(1e6 * exp(stats::rnorm(nrow(b), 0, 0.3)) * (1 + 40 * abs(r)))
  d <- seq(as.Date("2016-01-04"), by = "day", length.out = ceiling(nrow(b) * 1.45) + 10); b$date <- d[as.integer(format(d, "%u")) < 6][seq_len(nrow(b))]
  b$adj <- b$close; b }
# a simulated panel of several markets with a common factor; pairs = list(c(i, j)) makes column j cointegrated with column i
qr_sim_panel <- function(names = paste0("SIM", 1:6), n = 2500L, seed = 1L, vol = 0.01, rho = 0.4, pairs = list(), half_life = 15, drift = 0) {
  set.seed(seed); k <- length(names); f <- stats::rnorm(n, 0, vol); e <- matrix(stats::rnorm(n * k, 0, vol), n)
  r <- sqrt(rho) * f + sqrt(1 - rho) * e + drift / 252; lp <- apply(r, 2, cumsum) + log(100)
  phi <- exp(-log(2) / half_life)
  for (p in pairs) { u <- numeric(n); z <- stats::rnorm(n, 0, vol * 1.2); for (t in 2:n) u[t] <- phi * u[t - 1] + z[t]; lp[, p[2]] <- lp[, p[1]] * 0.8 + log(100) * 0.2 + u }
  d <- seq(as.Date("2016-01-04"), by = "day", length.out = ceiling(n * 1.45) + 10); d <- d[as.integer(format(d, "%u")) < 6][seq_len(n)]
  m <- exp(lp); colnames(m) <- names
  data <- lapply(stats::setNames(seq_len(k), names), function(i) { cl <- m[, i]; op <- c(cl[1], cl[-n]); hi <- pmax(op, cl) * (1 + abs(stats::rnorm(n, 0, vol / 3))); lo <- pmin(op, cl) * (1 - abs(stats::rnorm(n, 0, vol / 3)))
    data.frame(date = d, open = op, high = hi, low = lo, close = cl, adj = cl, volume = round(1e6 * exp(stats::rnorm(n, 0, .3)))) })
  list(data = data, failed = character(0)) }

# ---- 2. shared testing harness -----------------------------------------------------------------------------------------
# Bayesian Sharpe: with a normal prior on the annual Sharpe (mean 0, sd prior_sd: most strategies have none) and the
# estimate's sampling error (1 + SR^2/2)/n (Lo 2002), the posterior is normal. Returns P(true Sharpe > 0) and a 90% interval.
qr_bayes_sharpe <- function(ret, per_year = 252, prior_sd = 1) {
  ret <- ret[is.finite(ret)]; n <- length(ret); if (n < 10 || stats::sd(ret) == 0) return(list(sr = NA_real_, post_mean = NA_real_, post_sd = NA_real_, p_pos = NA_real_, lo = NA_real_, hi = NA_real_, n = n))
  s <- mean(ret) / stats::sd(ret); sr <- s * sqrt(per_year); se <- sqrt((1 + s^2 / 2) / n) * sqrt(per_year)
  v <- 1 / (1 / prior_sd^2 + 1 / se^2); m <- v * sr / se^2
  list(sr = sr, post_mean = m, post_sd = sqrt(v), p_pos = stats::pnorm(m / sqrt(v)), lo = m - 1.645 * sqrt(v), hi = m + 1.645 * sqrt(v), n = n) }
# the evaluation every Quant Research strategy gets: metrics, block-bootstrap p-value, Bayesian Sharpe and the no-skill bar
qr_eval <- function(ret, pos = NULL, per_year = 252, n_trials = 1, block = NULL) {
  ret <- as.numeric(ret); if (is.null(pos)) pos <- rep(1, length(ret)); ok <- is.finite(ret); ret <- ret[ok]; pos <- pos[ok]
  m <- rl_metrics(ret, pos, per_year); if (is.null(m)) return(NULL)
  block <- block %||% max(3L, round(per_year / 12)); p <- rl_boot_p(ret, 1000L, block)
  b <- qr_bayes_sharpe(ret, per_year); bar <- rl_sr_bar(max(1, n_trials), length(ret), per_year)
  cbind(m, p_value = p, p_sharpe_pos = b$p_pos, bayes_lo = b$lo, bayes_hi = b$hi, sr_bar = bar,
        verdict = if (!is.finite(p)) "Not enough data" else if (p < 0.05 && m$sharpe > bar) "Supported" else "Not supported") }
# n_trials: one number for all, or a named vector (each strategy is held to the bar for the number of settings tried for it)
qr_eval_table <- function(L, per_year = 252, n_trials = length(L)) {
  nt <- function(k) { if (length(n_trials) > 1 || !is.null(names(n_trials))) { v <- n_trials[k]; if (is.na(v)) 1 else v } else n_trials }
  rows <- lapply(names(L), function(k) { e <- qr_eval(L[[k]], per_year = per_year, n_trials = nt(k)); if (is.null(e)) NULL else cbind(strategy = k, e) })
  d <- do.call(rbind, Filter(Negate(is.null), rows)); rownames(d) <- NULL; d }
# the plain-language verdict line under each page
qr_verdict_text <- function(e) { if (is.null(e) || !nrow(e)) return("Nothing could be tested.")
  s <- e[e$verdict == "Supported", , drop = FALSE]
  if (!nrow(s)) return(sprintf("None of the %d strategies passed: none had a p-value below 0.05 together with a Sharpe above its no-skill bar (%s). On these prices there is no edge that survives costs and testing.", nrow(e), paste(sprintf("%.2f", unique(round(e$sr_bar, 2))), collapse = " / ")))
  sprintf("%d of %d passed (%s). The others did not. A pass is evidence, not a promise: check it on other markets and periods.", nrow(s), nrow(e), paste(s$strategy, collapse = ", ")) }
# monthly sampling (last weekday of each month)
qr_month_ends <- function(dates) { k <- format(dates, "%Y-%m"); which(!duplicated(k, fromLast = TRUE)) }
# Newey-West standard errors for an OLS fit (lag L)
qr_ols_nw <- function(y, X, L = NULL) { X <- as.matrix(X); ok <- stats::complete.cases(y, X); if (sum(ok) < ncol(X) + 6) return(NULL); y <- y[ok]; X <- cbind(1, X[ok, , drop = FALSE]); n <- length(y); if (stats::sd(X[, 2]) == 0) return(NULL)
  L <- L %||% floor(4 * (n / 100)^(2 / 9)); XtXi <- solve(crossprod(X)); b <- drop(XtXi %*% crossprod(X, y)); u <- drop(y - X %*% b)
  S <- crossprod(X * u); for (l in seq_len(L)) { w <- 1 - l / (L + 1); G <- crossprod(X[(l + 1):n, , drop = FALSE] * u[(l + 1):n], X[1:(n - l), , drop = FALSE] * u[1:(n - l)]); S <- S + w * (G + t(G)) }
  V <- XtXi %*% S %*% XtXi; list(coef = b, se = sqrt(diag(V)), n = n, r2 = 1 - sum(u^2) / sum((y - mean(y))^2), resid = u) }

# ---- 3. FX Factors ---------------------------------------------------------------------------------------------------
# currencies against the US dollar; inv = TRUE when Yahoo quotes units of the currency per dollar
QR_FX <- data.frame(ccy = c("EUR", "GBP", "JPY", "CHF", "AUD", "NZD", "CAD", "NOK", "SEK", "MXN", "ZAR", "BRL", "TRY", "INR", "COP"),
  yahoo = c("EURUSD=X", "GBPUSD=X", "JPY=X", "CHF=X", "AUDUSD=X", "NZDUSD=X", "CAD=X", "NOK=X", "SEK=X", "MXN=X", "ZAR=X", "BRL=X", "TRY=X", "INR=X", "COP=X"),
  inv = c(FALSE, FALSE, TRUE, TRUE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE),
  group = c(rep("Developed", 9), rep("Emerging", 6)), stringsAsFactors = FALSE)
# Year-end policy rates (%), 2015-2026, for the G10 and six emerging currencies. Source: BIS central bank policy rates
# (WS_CBPOL, via datahub.io/core/central-bank-policy-rates, updated 18 Dec 2026): end-of-December levels; the Fed as the
# midpoint of its target range (BIS convention); the ECB as the deposit facility rate (the rate that binds since 2015).
# 2026: the BIS levels of mid-December, plus the moves of 17-18 Dec reported by Reuters (BoJ to 1.50, ECB to 2.75).
# Checked 26 Dec 2026. Edit or replace them in the page.
QR_RATES_YE <- local({ y <- 2015:2026
  v <- list(USD = c(.375, .625, 1.375, 2.375, 1.625, .125, .125, 4.375, 5.375, 4.375, 3.625, 4.125), EUR = c(-.30, -.40, -.40, -.40, -.50, -.50, -.50, 2.00, 4.00, 3.00, 2.00, 2.75),
            GBP = c(.50, .25, .50, .75, .75, .10, .25, 3.50, 5.25, 4.75, 3.75, 4.00), JPY = c(.10, -.10, -.10, -.10, -.10, -.10, -.10, -.10, -.10, .25, .75, 1.50),
            CHF = c(-.75, -.75, -.75, -.75, -.75, -.75, -.75, 1.00, 1.75, .50, 0, 0), AUD = c(2.00, 1.50, 1.50, 1.50, .75, .10, .10, 3.10, 4.35, 4.35, 3.60, 4.85),
            NZD = c(2.50, 1.75, 1.75, 1.75, 1.00, .25, .75, 4.25, 5.50, 4.25, 2.25, 3.00), CAD = c(.50, .50, 1.00, 1.75, 1.75, .25, .25, 4.25, 5.00, 3.25, 2.25, 2.75),
            NOK = c(.75, .50, .50, .75, 1.50, 0, .50, 2.75, 4.50, 4.50, 4.00, 4.50), SEK = c(-.35, -.50, -.50, -.50, -.25, 0, 0, 2.50, 4.00, 2.75, 1.75, 2.00),
            MXN = c(3.25, 5.75, 7.25, 8.25, 7.25, 4.25, 5.50, 10.50, 11.25, 10.00, 7.00, 6.25), ZAR = c(6.25, 7.00, 6.75, 6.75, 6.50, 3.50, 3.75, 7.00, 8.25, 7.75, 6.75, 7.25),
            BRL = c(14.25, 13.75, 7.00, 6.50, 4.50, 2.00, 9.25, 13.75, 11.75, 12.25, 15.00, 13.75), TRY = c(7.50, 8.00, 8.00, 24.00, 12.00, 17.00, 14.00, 9.00, 42.50, 47.50, 38.00, 36.00),
            INR = c(6.75, 6.25, 6.00, 6.50, 5.15, 4.00, 4.00, 6.25, 6.50, 6.50, 5.25, 5.50), COP = c(5.75, 7.50, 4.75, 4.25, 4.25, 1.75, 3.00, 12.00, 13.00, 9.50, 9.25, 12.25))
  do.call(rbind, lapply(names(v), function(k) data.frame(date = as.Date(sprintf("%d-12-31", y)), ccy = k, rate = v[[k]], stringsAsFactors = FALSE))) })
QR_RATES_SOURCE <- "Rates: BIS central bank policy rates, end of December 2015-2026 (Fed = midpoint of the range, ECB = deposit rate), checked 26 Dec 2026; December 2026 moves of the BoJ and ECB from Reuters (18 Dec 2026). Levels hold until the next line; before 2015 the 2015 level is used."
qr_rates_text <- function(r = QR_RATES_YE) paste(sprintf("%s, %s, %.2f", format(r$date), r$ccy, r$rate), collapse = "\n")
qr_rates_parse <- function(txt) { l <- trimws(strsplit(txt %||% "", "\n")[[1]]); l <- l[nzchar(l) & !grepl("^#", l)]; if (!length(l)) return(NULL)
  p <- strsplit(l, "[,;\t]+"); ok <- lengths(p) >= 3; p <- p[ok]
  d <- data.frame(date = suppressWarnings(as.Date(trimws(vapply(p, `[`, "", 1)))), ccy = toupper(trimws(vapply(p, `[`, "", 2))), rate = suppressWarnings(as.numeric(trimws(vapply(p, `[`, "", 3)))), stringsAsFactors = FALSE)
  d[stats::complete.cases(d), , drop = FALSE] }
# a step function: the last rate set on or before each date (the first level is used before it)
qr_rate_at <- function(dates, rates, ccy) { r <- rates[rates$ccy == ccy, , drop = FALSE]; if (!nrow(r)) return(rep(NA_real_, length(dates))); r <- r[order(r$date), ]
  i <- findInterval(as.numeric(dates), as.numeric(r$date)); r$rate[pmax(1, i)] }
# monthly FX panel: S = dollars per unit of each currency at month ends, and the rate differential against the dollar
qr_fx_monthly <- function(data, rates = QR_RATES_YE) {
  have <- QR_FX[QR_FX$yahoo %in% names(data), , drop = FALSE]; if (nrow(have) < 3) stop("At least three currencies are needed.")
  A <- qr_align(data[have$yahoo], "close"); S <- A$m; for (j in seq_len(nrow(have))) if (have$inv[j]) S[, j] <- 1 / S[, j]; colnames(S) <- have$ccy
  me <- qr_month_ends(A$date); d <- A$date[me]; Sm <- S[me, , drop = FALSE]
  usd <- qr_rate_at(d, rates, "USD"); I <- vapply(have$ccy, function(c) qr_rate_at(d, rates, c), numeric(length(d))); if (!is.matrix(I)) I <- matrix(I, nrow = length(d))
  colnames(I) <- have$ccy; dif <- I - usd
  ds <- rbind(NA, diff(log(Sm)))                       # appreciation of each currency against the dollar over the month just ended
  xr <- ds + rbind(NA, dif[-nrow(dif), , drop = FALSE]) / 1200   # excess return of a long position held over that month
  no_rate <- colSums(is.finite(dif)) == 0; if (any(no_rate)) xr[, no_rate] <- ds[, no_rate]   # no rate typed in: spot move only (momentum and value), left out of carry and UIP
  dv <- c(NA, diff(log(A$m[, 1]))); dvol <- vapply(seq_along(me), function(i) { a <- if (i == 1) 1 else me[i - 1] + 1; r <- diff(log(S[a:me[i], , drop = FALSE])); if (!length(r)) NA_real_ else mean(abs(r), na.rm = TRUE) * sqrt(252) * sqrt(pi / 2) }, 0)
  list(date = d, S = Sm, I = I, usd = usd, dif = dif, ds = ds, xr = xr, fx_vol = dvol, ccy = have$ccy, group = have$group, daily = list(date = A$date, S = S)) }
# simulated FX world for the method check. edge = TRUE: spot is a random walk, so the rate gap is a real carry premium
# (UIP fails). edge = FALSE: the high-rate currency falls by its rate gap on average (UIP holds): carry must find nothing.
qr_sim_fx <- function(n_months = 240, k = 9, edge = TRUE, seed = 1L, vol = 0.025, crash = TRUE) {
  set.seed(seed); cc <- QR_FX$ccy[1:k]; d <- seq(as.Date("2014-01-31"), by = "month", length.out = n_months + 1); d <- as.Date(format(d + 1, "%Y-%m-01")) - 1
  I <- matrix(0, n_months + 1, k, dimnames = list(NULL, cc)); lvl <- stats::runif(k, -0.5, 9); lvl0 <- lvl; usd <- numeric(n_months + 1); u <- 2
  for (t in seq_len(n_months + 1)) { lvl <- pmax(-0.75, lvl + stats::rnorm(k, 0, 0.12) - 0.03 * (lvl - lvl0)); u <- max(0, u + stats::rnorm(1, 0, 0.12) - 0.03 * (u - 2)); I[t, ] <- lvl; usd[t] <- u }
  dif <- I - usd; ds <- matrix(NA_real_, n_months + 1, k, dimnames = list(NULL, cc))
  for (t in 2:(n_months + 1)) { m <- if (edge) 0 else -dif[t - 1, ] / 1200; z <- stats::rnorm(k, 0, vol); if (crash && edge && stats::runif(1) < 0.03) z <- z - 0.04 * scale(dif[t - 1, ])[, 1]; ds[t, ] <- m + z }
  S <- exp(apply(rbind(0, ds[-1, , drop = FALSE]), 2, cumsum)); xr <- ds + rbind(NA, dif[-(n_months + 1), , drop = FALSE]) / 1200
  list(date = d, S = S, I = I, usd = usd, dif = dif, ds = ds, xr = xr, fx_vol = c(NA, apply(abs(ds[-1, , drop = FALSE]), 1, mean) * sqrt(12)), ccy = cc, group = QR_FX$group[1:k], daily = NULL) }
# cross-sectional long-short: each month long the k highest signals and short the k lowest (equal weights, 1 unit each side)
qr_xs_weights <- function(sig, k = 3) { w <- matrix(0, nrow(sig), ncol(sig), dimnames = dimnames(sig))
  for (t in seq_len(nrow(sig))) { s <- sig[t, ]; ok <- which(is.finite(s)); if (length(ok) < 2 * k) next; o <- ok[order(s[ok])]; w[t, utils::tail(o, k)] <- 1 / k; w[t, utils::head(o, k)] <- -1 / k }; w }
# weights decided at the end of month t earn the excess returns of month t+1; costs on the change in weights
qr_xs_returns <- function(W, xr, cost_bp = 10, hold = NULL) {
  n <- nrow(W); if (!is.null(hold)) W[!hold, ] <- 0
  g <- c(NA, vapply(2:n, function(t) sum(W[t - 1, ] * xr[t, ], na.rm = TRUE), 0)); to <- c(NA, rowSums(abs(W[-1, , drop = FALSE] - W[-n, , drop = FALSE])))
  r <- g - to * cost_bp / 1e4; r[1] <- NA; list(ret = r, gross = g, turnover = to, w = W) }
qr_carry <- function(P, k = 3, cost_bp = 10, vol_filter = FALSE, vol_q = 0.8, stop_pct = NA) {
  W <- qr_xs_weights(P$dif, k); hold <- rep(TRUE, nrow(W))
  if (vol_filter) { v <- P$fx_vol; th <- vapply(seq_along(v), function(t) if (t < 24) Inf else stats::quantile(v[1:t], vol_q, na.rm = TRUE), 0); hold <- !(is.finite(v) & v > th) }
  x <- qr_xs_returns(W, P$xr, cost_bp, hold)
  if (is.finite(stop_pct)) { r <- x$ret; for (t in 3:length(r)) if (is.finite(r[t - 1]) && r[t - 1] < -stop_pct / 100) { hold[t - 1] <- FALSE }; x <- qr_xs_returns(W, P$xr, cost_bp, hold) }
  x$hold <- hold; x }
# Fama (1984): appreciation of the dollar price of the currency on the rate gap (dollar minus foreign). UIP says beta = 1.
qr_uip <- function(P, roll = 36L) {
  has <- which(colSums(is.finite(P$dif)) > 0)   # currencies with a rate
  per <- lapply(has, function(j) { y <- P$ds[-1, j]; x <- (P$usd - P$I[, j])[-nrow(P$I)] / 1200; f <- qr_ols_nw(y, x)
    if (is.null(f)) return(NULL); b <- f$coef[2]; se <- f$se[2]
    data.frame(currency = P$ccy[j], group = P$group[j], beta = b, se = se, t_beta_is_1 = (b - 1) / se, p_beta_is_1 = 2 * stats::pnorm(-abs((b - 1) / se)), r2 = f$r2, months = f$n, stringsAsFactors = FALSE) })
  tab <- do.call(rbind, Filter(Negate(is.null), per))
  y <- as.vector(P$ds[-1, has, drop = FALSE]); x <- as.vector((P$usd - P$I[, has, drop = FALSE])[-nrow(P$I), , drop = FALSE]) / 1200; pool <- qr_ols_nw(y, x)
  rb <- lapply(has, function(j) { y <- P$ds[-1, j]; x <- (P$usd - P$I[, j])[-nrow(P$I)] / 1200; n <- length(y)
    vapply(seq_len(n), function(t) if (t < roll) NA_real_ else { yy <- y[(t - roll + 1):t]; xx <- x[(t - roll + 1):t]; ok <- is.finite(yy) & is.finite(xx); if (sum(ok) < roll / 2 || stats::sd(xx[ok]) < 1e-9) NA_real_ else unname(stats::coef(stats::lm(yy[ok] ~ xx[ok]))[2]) }, 0) })
  names(rb) <- P$ccy[has]
  list(table = tab, pooled = if (is.null(pool)) NULL else c(beta = unname(pool$coef[2]), se = unname(pool$se[2]), p = 2 * stats::pnorm(-abs((pool$coef[2] - 1) / pool$se[2]))), rolling = rb, date = P$date[-1]) }
# cross-sectional momentum (Menkhoff, Sarno, Schmeling & Schrimpf 2012): rank on the excess return of the last f months,
# hold h months (overlapping portfolios: each month's weights are the average of the last h formations)
qr_momentum <- function(P, f = 3, h = 1, k = 3, cost_bp = 10) {
  xr <- P$xr; xr[is.na(xr)] <- 0; n <- nrow(xr); sig <- matrix(NA_real_, n, ncol(xr), dimnames = dimnames(xr))
  for (t in seq_len(n)) if (t > f) sig[t, ] <- colSums(xr[(t - f + 1):t, , drop = FALSE])
  W0 <- qr_xs_weights(sig, k); W <- W0; if (h > 1) for (t in seq_len(n)) W[t, ] <- colMeans(W0[max(1, t - h + 1):t, , drop = FALSE])
  qr_xs_returns(W, P$xr, cost_bp) }
qr_mom_grid <- function(P, fs = c(1, 3, 6, 9, 12), hs = c(1, 3, 6), k = 3, cost_bp = 10) {
  g <- expand.grid(f = fs, h = hs); L <- lapply(seq_len(nrow(g)), function(i) qr_momentum(P, g$f[i], g$h[i], k, cost_bp)$ret); names(L) <- sprintf("f%d-h%d", g$f, g$h); list(grid = g, ret = L) }
# value: method "reversal" = minus the 5-year change of the currency (a proxy); "real" = minus the 5-year deviation of the real
# exchange rate, using the yearly inflation figures typed in the page (the dollar's included)
qr_value <- function(P, k = 3, cost_bp = 10, method = c("reversal", "real"), infl = NULL, years = 5) {
  method <- match.arg(method); L <- years * 12; ls <- log(P$S)
  if (method == "real") { if (is.null(infl)) stop("Inflation figures are needed for the real exchange rate."); t <- seq_len(nrow(ls)) / 12
    for (j in seq_along(P$ccy)) { pi_c <- infl[[P$ccy[j]]] %||% NA; pi_u <- infl[["USD"]] %||% NA; if (!is.finite(pi_c) || !is.finite(pi_u)) ls[, j] <- NA else ls[, j] <- ls[, j] + (pi_c - pi_u) / 100 * t } }
  sig <- matrix(NA_real_, nrow(ls), ncol(ls), dimnames = dimnames(P$xr)); for (t in seq_len(nrow(ls))) if (t > L) sig[t, ] <- -(ls[t, ] - colMeans(ls[(t - L):t, , drop = FALSE]))
  qr_xs_returns(qr_xs_weights(sig, k), P$xr, cost_bp) }
qr_combine <- function(L, method = c("equal", "invvol", "custom"), w = NULL) {
  method <- match.arg(method); M <- do.call(cbind, L); colnames(M) <- names(L); ok <- stats::complete.cases(M); n <- ncol(M)
  wt <- switch(method, equal = rep(1 / n, n), invvol = { v <- 1 / apply(M[ok, , drop = FALSE], 2, stats::sd); v / sum(v) }, custom = { z <- w[names(L)]; z[!is.finite(z)] <- 0; if (sum(abs(z)) == 0) rep(1 / n, n) else z / sum(abs(z)) })
  r <- rep(NA_real_, nrow(M)); r[ok] <- M[ok, , drop = FALSE] %*% wt
  list(ret = r, weights = stats::setNames(wt, names(L)), corr = if (sum(ok) > 3) stats::cor(M[ok, , drop = FALSE]) else NULL) }
# carry by the market's volatility (terciles of the month's FX volatility) and its crash risk
qr_regime_table <- function(ret, state, per_year = 12) { ok <- is.finite(ret) & !is.na(state)
  do.call(rbind, lapply(sort(unique(state[ok])), function(s) { r <- ret[ok & state == s]
    data.frame(state = s, months = length(r), mean_pct = 100 * mean(r), vol_pct = 100 * stats::sd(r) * sqrt(per_year), sharpe = if (stats::sd(r) > 0) mean(r) / stats::sd(r) * sqrt(per_year) else NA_real_,
               hit_pct = 100 * mean(r > 0), worst_pct = 100 * min(r), stringsAsFactors = FALSE) })) }
qr_terciles <- function(v, labels = c("Calm", "Normal", "Wild")) { q <- stats::quantile(v, c(1 / 3, 2 / 3), na.rm = TRUE); out <- ifelse(v <= q[1], labels[1], ifelse(v <= q[2], labels[2], labels[3])); out[!is.finite(v)] <- NA; out }
qr_skew <- function(x) { x <- x[is.finite(x)]; n <- length(x); if (n < 3 || stats::sd(x) == 0) return(NA_real_); mean((x - mean(x))^3) / stats::sd(x)^3 }
qr_kurt <- function(x) { x <- x[is.finite(x)]; n <- length(x); if (n < 4 || stats::sd(x) == 0) return(NA_real_); mean((x - mean(x))^4) / stats::sd(x)^4 - 3 }
# market states for momentum: the dollar's trend over 12 months (up / down) and the FX volatility tercile
qr_states <- function(P) { dollar <- -rowMeans(P$ds, na.rm = TRUE); dollar[!is.finite(dollar)] <- 0; tr <- stats::filter(dollar, rep(1, 12), sides = 1)
  list(dollar = ifelse(is.na(tr), NA, ifelse(tr > 0, "Dollar rising (12m)", "Dollar falling (12m)")), vol = qr_terciles(P$fx_vol)) }
# CFTC Traders in Financial Futures (the free weekly positioning report): leveraged funds' net position, % of open interest
QR_COT_MARKETS <- c(EUR = "EURO FX", GBP = "BRITISH POUND", JPY = "JAPANESE YEN", CHF = "SWISS FRANC", AUD = "AUSTRALIAN DOLLAR", NZD = "NZ DOLLAR", CAD = "CANADIAN DOLLAR", MXN = "MEXICAN PESO", ZAR = "SO AFRICAN RAND", BRL = "BRAZIL REAL")
qr_cot_parse <- function(txt) {
  d <- tryCatch(utils::read.csv(text = txt, check.names = FALSE, stringsAsFactors = FALSE), error = function(e) NULL)
  if (is.null(d) || !nrow(d)) stop("The file could not be read as the CFTC CSV.")
  nm <- names(d); f <- function(p) { i <- grep(p, nm, ignore.case = TRUE); if (length(i)) nm[i[1]] else NA_character_ }
  cm <- f("^Market_and_Exchange_Names$|Market and Exchange Names"); cd <- f("Report_Date_as_YYYY-MM-DD|As of Date in Form YYYY-MM-DD"); oi <- f("^Open_Interest_All$|^Open Interest \\(All\\)$")
  ll <- f("^Lev_Money_Positions_Long_All$|Leveraged Funds Long \\(All\\)|Lev_Money_Positions_Long_All"); lsh <- f("^Lev_Money_Positions_Short_All$|Leveraged Funds Short \\(All\\)|Lev_Money_Positions_Short_All")
  if (any(is.na(c(cm, cd, oi, ll, lsh)))) stop("This is not the Traders in Financial Futures file (columns for leveraged funds not found).")
  out <- do.call(rbind, lapply(names(QR_COT_MARKETS), function(c) { k <- grepl(paste0("^", QR_COT_MARKETS[[c]]), toupper(d[[cm]])); if (!any(k)) return(NULL); x <- d[k, ]
    x <- x[grepl("CHICAGO MERCANTILE", toupper(x[[cm]])) | TRUE, ]
    data.frame(date = as.Date(x[[cd]]), ccy = c, net_pct_oi = 100 * (as.numeric(x[[ll]]) - as.numeric(x[[lsh]])) / pmax(1, as.numeric(x[[oi]])), stringsAsFactors = FALSE) }))
  if (is.null(out)) stop("No currency futures found in the file."); out[order(out$ccy, out$date), ] }
# does the weekly change in positioning predict the currency's move over the next 1..8 weeks? (signal decay)
qr_cot_decay <- function(cot, daily, horizons = 1:8) {
  rows <- lapply(unique(cot$ccy), function(c) { if (!c %in% colnames(daily$S)) return(NULL); x <- cot[cot$ccy == c, ]; x$chg <- c(NA, diff(x$net_pct_oi))
    px <- daily$S[, c]; at <- function(d) { i <- findInterval(as.numeric(d), as.numeric(daily$date)); ifelse(i > 0, px[pmax(1, i)], NA) }
    p0 <- at(x$date + 3)   # the report is published on the Friday after the Tuesday it describes
    vapply(horizons, function(h) { p1 <- at(x$date + 3 + 7 * h); f <- log(p1 / p0); ok <- is.finite(f) & is.finite(x$chg); if (sum(ok) < 20) NA_real_ else stats::cor(x$chg[ok], f[ok], method = "spearman") }, 0) })
  names(rows) <- unique(cot$ccy); rows <- Filter(Negate(is.null), rows); if (!length(rows)) return(NULL)
  M <- do.call(rbind, rows); colnames(M) <- paste0(horizons, "w"); list(ic = M, mean = colMeans(M, na.rm = TRUE)) }
# emerging against developed: an equal-weight basket of each group against the dollar
qr_em_dm <- function(P, infl = NULL) { g <- P$group; out <- list()
  for (k in unique(g)) { j <- which(g == k); r <- rowMeans(P$xr[, j, drop = FALSE], na.rm = TRUE); r[1] <- NA; s <- rowMeans(P$ds[, j, drop = FALSE], na.rm = TRUE); s[1] <- NA; out[[k]] <- list(excess = r, spot = s) }
  real <- NULL; if (!is.null(infl)) { t <- seq_along(P$date) / 12; real <- vapply(P$ccy, function(c) { a <- infl[[c]] %||% NA; u <- infl[["USD"]] %||% NA; if (!is.finite(a) || !is.finite(u)) rep(NA_real_, length(t)) else 100 * exp(log(P$S[, c] / P$S[1, c]) + (a - u) / 100 * t) }, numeric(length(t))) }
  list(groups = out, real = real) }

# ---- 4. Pairs & Spreads ----------------------------------------------------------------------------------------------
# augmented Dickey-Fuller t-statistic (constant, lags chosen by AIC up to max_lag)
qr_adf <- function(e, max_lag = 5) { e <- e[is.finite(e)]; n <- length(e); if (n < 30) return(list(t = NA_real_, lag = NA)); de <- diff(e); best <- NULL
  for (L in 0:max_lag) { y <- de[(L + 1):length(de)]; X <- cbind(e[(L + 1):(n - 1)]); if (L) for (i in 1:L) X <- cbind(X, de[(L + 1 - i):(length(de) - i)])
    f <- stats::lm(y ~ X); a <- stats::AIC(f); if (is.null(best) || a < best$aic) best <- list(aic = a, t = summary(f)$coefficients[2, 3], lag = L) }
  best }
# Engle-Granger (1987): hedge ratio by OLS of log prices, ADF on the gap. 5% critical value for two series: -3.34 (MacKinnon 2010)
QR_EG_CRIT <- c(`1%` = -3.90, `5%` = -3.34, `10%` = -3.04)
qr_coint <- function(y, x) { ok <- is.finite(y) & is.finite(x) & y > 0 & x > 0; ly <- log(y[ok]); lx <- log(x[ok]); if (length(ly) < 60) return(NULL)
  f <- stats::lm(ly ~ lx); b <- unname(stats::coef(f)[2]); a <- unname(stats::coef(f)[1]); e <- ly - a - b * lx; adf <- qr_adf(e)
  g <- stats::lm(diff(e) ~ e[-length(e)]); phi <- unname(stats::coef(g)[2]); hl <- if (is.finite(phi) && phi < 0 && phi > -1) -log(2) / log(1 + phi) else Inf
  list(beta = b, alpha = a, spread = e, adf_t = adf$t, adf_lag = adf$lag, coint_5 = is.finite(adf$t) && adf$t < QR_EG_CRIT[["5%"]], half_life = hl, corr = stats::cor(diff(ly), diff(lx)), n = length(e)) }
qr_pair_scan <- function(A, train_frac = 0.7) { s <- colnames(A$m); if (length(s) < 2) return(NULL); n <- nrow(A$m); tr <- seq_len(floor(n * train_frac))
  cm <- utils::combn(length(s), 2); do.call(rbind, lapply(seq_len(ncol(cm)), function(k) { i <- cm[1, k]; j <- cm[2, k]; z <- qr_coint(A$m[tr, i], A$m[tr, j]); if (is.null(z)) return(NULL)
    data.frame(y = s[i], x = s[j], beta = z$beta, adf_t = z$adf_t, cointegrated_5pct = z$coint_5, half_life_days = z$half_life, corr_daily = z$corr, stringsAsFactors = FALSE) })) }
# walk-forward pairs trading: the hedge ratio and the gap's mean and spread are estimated on the last `train` days and used for
# the next `step` days. Long the gap below -z_in, short above +z_in, out inside z_out, stop beyond z_stop. Returns daily.
qr_pairs_bt <- function(y, x, train = 250L, step = 63L, z_in = 2, z_out = 0.5, z_stop = 4, cost_bp = 5) {
  n <- length(y); ry <- c(0, diff(log(y))); rx <- c(0, diff(log(x))); pos <- rep(0, n); beta <- rep(NA_real_, n); z <- rep(NA_real_, n); t0 <- train + 1
  while (t0 <= n) { tr <- (t0 - train):(t0 - 1); f <- tryCatch(stats::lm(log(y[tr]) ~ log(x[tr])), error = function(e) NULL); if (is.null(f)) break
    a <- stats::coef(f)[1]; b <- stats::coef(f)[2]; e_tr <- log(y[tr]) - a - b * log(x[tr]); mu <- mean(e_tr); sg <- stats::sd(e_tr); te <- t0:min(n, t0 + step - 1)
    p <- if (t0 > 1) pos[t0 - 1] else 0
    for (t in te) { zt <- (log(y[t]) - a - b * log(x[t]) - mu) / sg; z[t] <- zt; beta[t] <- b
      if (p == 0) { if (zt > z_in && zt < z_stop) p <- -1 else if (zt < -z_in && zt > -z_stop) p <- 1 } else if (abs(zt) < z_out || abs(zt) > z_stop || (p == 1 && zt > 0) || (p == -1 && zt < 0)) p <- 0
      pos[t] <- p }
    t0 <- t0 + step }
  b <- beta; b[!is.finite(b)] <- 0; g <- c(0, pos[-n] * (ry[-1] - b[-n] * rx[-1]) / (1 + abs(b[-n])))
  ch <- c(0, abs(diff(pos))); ret <- g - ch * cost_bp / 1e4 * 2; ret[seq_len(train)] <- NA
  list(ret = ret, pos = pos, z = z, beta = beta, trades = sum(ch > 0 & pos != 0)) }
qr_pairs_grid <- function(y, x, z_ins = c(1, 1.5, 2, 2.5), z_outs = c(0, 0.5, 1), ...) { g <- expand.grid(z_in = z_ins, z_out = z_outs); g <- g[g$z_out < g$z_in, ]
  L <- lapply(seq_len(nrow(g)), function(i) qr_pairs_bt(y, x, z_in = g$z_in[i], z_out = g$z_out[i], ...)$ret); names(L) <- sprintf("in %.1f / out %.1f", g$z_in, g$z_out); list(grid = g, ret = L) }

# ---- 5. Factor Lab ---------------------------------------------------------------------------------------------------
qr_wma <- function(x, n) { w <- seq_len(n); out <- rep(NA_real_, length(x)); if (length(x) < n) return(out); for (t in n:length(x)) out[t] <- sum(x[(t - n + 1):t] * w) / sum(w); out }
qr_roll <- function(x, n, f) { out <- rep(NA_real_, length(x)); if (length(x) < n) return(out); for (t in n:length(x)) out[t] <- f(x[(t - n + 1):t]); out }
qr_roll_cor <- function(a, b, n) { out <- rep(NA_real_, length(a)); if (length(a) < n) return(out); for (t in n:length(a)) { x <- a[(t - n + 1):t]; y <- b[(t - n + 1):t]; if (stats::sd(x) > 0 && stats::sd(y) > 0) out[t] <- stats::cor(x, y) }; out }
# indicators the Morning Sheet uses, and time-series versions of some of Kakushadze's "101 Formulaic Alphas" (2016)
# (the cross-sectional rank() steps are dropped, so they work on one market at a time)
QR_FACTORS <- c(mom_5 = "Momentum 5 days", mom_20 = "Momentum 20 days", mom_60 = "Momentum 60 days", mom_120 = "Momentum 120 days", rev_1 = "Yesterday reversed",
  rsi_14 = "RSI 14", macd = "MACD histogram / price", adx_14 = "ADX 14", di = "DI+ minus DI-", dist_ema50 = "Distance from EMA 50", dist_ema200 = "Distance from EMA 200",
  vol_ratio = "Volatility 20 / 120 days", bb_z = "Bollinger z (20 days)", range = "Day's range / close", vol_chg = "Volume against its 20-day average",
  a001 = "Alpha 101: (close-open)/(high-low)", a012 = "Alpha 12: sign(volume change) x -(close change)", a033 = "Alpha 33: -(1 - open/close)",
  a041 = "Alpha 41: sqrt(high x low) - typical price", a053 = "Alpha 53: -9-day change of ((c-l)-(h-c))/(c-l)", a054 = "Alpha 54: -(l-c) o^5 / ((l-h) c^5)", a006 = "Alpha 6: -correlation(open, volume, 10)")
qr_factors <- function(b) {
  cl <- b$close; op <- b$open %||% cl; hi <- b$high %||% cl; lo <- b$low %||% cl; vo <- b$volume %||% rep(NA_real_, length(cl)); n <- length(cl); lr <- c(0, diff(log(cl)))
  lag <- function(v, k) c(rep(NA, k), utils::head(v, -k)); mom <- function(k) log(cl / lag(cl, k)); e12 <- rl_ema(cl, 12); e26 <- rl_ema(cl, 26); mc <- e12 - e26; sg <- rl_ema(mc, 9)
  adx <- rl_adx(hi, lo, cl, 14); sd20 <- qr_roll(lr, 20, stats::sd); sd120 <- qr_roll(lr, 120, stats::sd); m20 <- qr_roll(cl, 20, mean); s20 <- qr_roll(cl, 20, stats::sd)
  hv <- all(is.finite(vo)) && stats::sd(vo, na.rm = TRUE) > 0; v20 <- if (hv) qr_roll(vo, 20, mean) else rep(NA_real_, n)
  w <- (cl - lo) - (hi - cl); r0 <- w / pmax(cl - lo, 1e-12 * cl)
  data.frame(mom_5 = mom(5), mom_20 = mom(20), mom_60 = mom(60), mom_120 = mom(120), rev_1 = -lr, rsi_14 = rl_rsi(cl, 14), macd = (mc - sg) / cl, adx_14 = adx$adx, di = adx$pdi - adx$ndi,
    dist_ema50 = cl / rl_ema(cl, 50) - 1, dist_ema200 = cl / rl_ema(cl, 200) - 1, vol_ratio = sd20 / sd120, bb_z = (cl - m20) / s20, range = (hi - lo) / cl,
    vol_chg = if (hv) vo / v20 - 1 else NA_real_, a001 = (cl - op) / pmax(hi - lo, 1e-12 * cl), a012 = if (hv) sign(c(NA, diff(vo))) * -c(NA, diff(cl)) / cl else NA_real_,
    a033 = -(1 - op / cl), a041 = (sqrt(hi * lo) - (hi + lo + cl) / 3) / cl, a053 = -(r0 - lag(r0, 9)), a054 = -((lo - cl) * op^5) / pmin((lo - hi) * cl^5, -1e-12),
    a006 = if (hv) -qr_roll_cor(op, vo, 10) else NA_real_) }
# information coefficient: rank correlation of today's factor with the return over the next h bars
qr_fwd <- function(cl, h) { n <- length(cl); c(log(cl[(1 + h):n] / cl[1:(n - h)]), rep(NA, h)) }
qr_ic <- function(f, fwd, h = 1) { ok <- is.finite(f) & is.finite(fwd); n <- sum(ok); if (n < 60) return(c(ic = NA, t = NA, n = n))
  ic <- stats::cor(f[ok], fwd[ok], method = "spearman"); n_eff <- n / h; c(ic = ic, t = ic * sqrt((n_eff - 2) / max(1e-12, 1 - ic^2)), n = n) }
qr_ic_table <- function(F, cl, horizons = c(1, 5, 20)) {
  rows <- lapply(names(F), function(k) { v <- F[[k]]; if (!any(is.finite(v))) return(NULL); z <- lapply(horizons, function(h) qr_ic(v, qr_fwd(cl, h), h))
    d <- data.frame(factor = k, label = QR_FACTORS[[k]] %||% k, stringsAsFactors = FALSE); for (i in seq_along(horizons)) { d[[paste0("ic_", horizons[i])]] <- z[[i]][["ic"]]; d[[paste0("t_", horizons[i])]] <- z[[i]][["t"]] }; d })
  d <- do.call(rbind, Filter(Negate(is.null), rows)); rownames(d) <- NULL; d }
# pooled across several markets: each market's factor and returns are standardised first
qr_ic_pooled <- function(list_bars, horizons = c(1, 5, 20)) {
  Fs <- lapply(list_bars, qr_factors); ks <- names(Fs[[1]])
  rows <- lapply(ks, function(k) { d <- data.frame(factor = k, label = QR_FACTORS[[k]] %||% k, stringsAsFactors = FALSE)
    for (h in horizons) { f <- unlist(lapply(seq_along(Fs), function(i) Fs[[i]][[k]])); r <- unlist(lapply(list_bars, function(b) qr_fwd(b$close, h))); z <- qr_ic(f, r, h); d[[paste0("ic_", h)]] <- z[["ic"]]; d[[paste0("t_", h)]] <- z[["t"]] }; d })
  do.call(rbind, rows) }
qr_rolling_ic <- function(f, fwd, w = 250L) { n <- length(f); out <- rep(NA_real_, n); for (t in seq(w, n, by = 5)) { i <- (t - w + 1):t; ok <- is.finite(f[i]) & is.finite(fwd[i]); if (sum(ok) > 50) out[t] <- stats::cor(f[i][ok], fwd[i][ok], method = "spearman") }; out }
# quintiles by each day's percentile against the last 250 days (no look-ahead): mean forward return per quintile
qr_quantile_returns <- function(f, fwd, w = 250L, q = 5L) { n <- length(f); b <- rep(NA_integer_, n)
  for (t in w:n) { h <- f[(t - w + 1):t]; if (is.finite(f[t]) && sum(is.finite(h)) > 50) b[t] <- min(q, 1L + floor(q * mean(h[is.finite(h)] < f[t]))) }
  vapply(seq_len(q), function(k) mean(fwd[b %in% k & is.finite(fwd)]), 0) }
# ridge regression of the next-day return on all factors, refitted every `step` days on an expanding window; the penalty is
# chosen on the last 20% of each training window. Positions: sign of the prediction.
qr_ridge_fit <- function(X, y, lambda) { mu <- colMeans(X); s <- apply(X, 2, stats::sd); s[s == 0] <- 1; Z <- sweep(sweep(X, 2, mu), 2, s, "/"); yc <- mean(y)
  b <- solve(crossprod(Z) + lambda * diag(ncol(Z)), crossprod(Z, y - yc)); list(b = drop(b), mu = mu, s = s, yc = yc) }
qr_ridge_pred <- function(m, X) drop(sweep(sweep(X, 2, m$mu), 2, m$s, "/") %*% m$b) + m$yc
qr_ridge_wf <- function(F, cl, start_frac = 0.5, step = 63L, lambdas = c(1, 10, 100, 1000), cost_bp = 5) {
  keep <- vapply(F, function(v) mean(is.finite(v)) > 0.8, TRUE); X <- as.matrix(F[, keep, drop = FALSE]); y <- qr_fwd(cl, 1); n <- length(y)
  ok <- stats::complete.cases(X) & is.finite(y); pred <- rep(NA_real_, n); t0 <- floor(n * start_frac); lam_used <- c(); coefs <- NULL
  while (t0 < n - 1) { tr <- which(ok[1:(t0 - 1)]); if (length(tr) < 200) { t0 <- t0 + step; next }
    cut <- tr[floor(0.8 * length(tr))]; a <- tr[tr <= cut]; v <- tr[tr > cut]
    sc <- vapply(lambdas, function(l) { m <- qr_ridge_fit(X[a, , drop = FALSE], y[a], l); mean((y[v] - qr_ridge_pred(m, X[v, , drop = FALSE]))^2) }, 0); l <- lambdas[which.min(sc)]; lam_used <- c(lam_used, l)
    m <- qr_ridge_fit(X[tr, , drop = FALSE], y[tr], l); coefs <- m$b; te <- t0:min(n - 1, t0 + step - 1); te <- te[ok[te]]; if (length(te)) pred[te] <- qr_ridge_pred(m, X[te, , drop = FALSE]); t0 <- t0 + step }
  pos <- ifelse(is.finite(pred), sign(pred), 0); ret <- pos * y - c(0, abs(diff(pos))) * cost_bp / 1e4; ret[!is.finite(pred)] <- NA
  te <- is.finite(pred) & is.finite(y); r2 <- 1 - sum((y[te] - pred[te])^2) / sum(y[te]^2)
  list(ret = ret, pos = pos, pred = pred, oos_r2 = r2, hit = mean(sign(pred[te]) == sign(y[te])), lambda = lam_used, coef = coefs) }
# principal components of daily returns, and market regimes by k-means on volatility, trend and how alike the markets move
qr_pca <- function(R) { R <- R[stats::complete.cases(R), , drop = FALSE]; p <- stats::prcomp(R, center = TRUE, scale. = TRUE); v <- p$sdev^2
  list(explained = v / sum(v), loadings = p$rotation, scores = p$x, n = nrow(R)) }
qr_regimes <- function(A, k = 3L, w = 60L, seed = 1L) { R <- diff(log(A$m)); n <- nrow(R); if (n < w + 50) return(NULL)
  vol <- qr_roll(rowMeans(abs(R), na.rm = TRUE), w, mean) * sqrt(252); tr <- qr_roll(rowMeans(R, na.rm = TRUE), w, function(z) abs(sum(z)))
  co <- if (ncol(R) > 1) vapply(seq_len(n), function(t) if (t < w) NA_real_ else { c <- stats::cor(R[(t - w + 1):t, , drop = FALSE], use = "pairwise.complete.obs"); mean(c[upper.tri(c)], na.rm = TRUE) }, 0) else rep(0, n)
  X <- cbind(vol, tr, co); ok <- stats::complete.cases(X); Z <- scale(X[ok, , drop = FALSE]); Z[!is.finite(Z)] <- 0; set.seed(seed); km <- stats::kmeans(Z, k, nstart = 10)
  o <- order(tapply(X[ok, 1], km$cluster, mean)); lab <- c("Calm", "Normal", "Stressed", "Extreme", "Crisis")[seq_len(k)]; cl <- rep(NA_character_, n); cl[ok] <- lab[match(km$cluster, o)]
  list(date = A$date[-1], regime = cl, vol = vol, trend = tr, corr = co) }
# unusual days: how badly the first principal components rebuild today's factor values (fitted on the first 70%)
qr_anomaly <- function(F, train_frac = 0.7, k = 3L, flag_q = 0.99) { X <- as.matrix(F[, vapply(F, function(v) mean(is.finite(v)) > 0.8, TRUE), drop = FALSE]); ok <- stats::complete.cases(X); n <- nrow(X)
  tr <- which(ok)[which(ok) <= floor(n * train_frac)]; mu <- colMeans(X[tr, , drop = FALSE]); s <- apply(X[tr, , drop = FALSE], 2, stats::sd); s[s == 0] <- 1
  Z <- sweep(sweep(X, 2, mu), 2, s, "/"); p <- stats::prcomp(Z[tr, , drop = FALSE], center = FALSE); V <- p$rotation[, seq_len(min(k, ncol(Z))), drop = FALSE]
  err <- rep(NA_real_, n); err[ok] <- rowSums((Z[ok, , drop = FALSE] - Z[ok, , drop = FALSE] %*% V %*% t(V))^2); th <- stats::quantile(err[tr], flag_q, na.rm = TRUE)
  list(error = err, threshold = th, flag = is.finite(err) & err > th) }
# volume and dollar bars from daily bars: a new bar each time the traded volume (or value) passes `days` average days' worth
qr_info_bars <- function(b, days = 3, type = c("volume", "dollar")) { type <- match.arg(type); v <- b$volume; if (is.null(v) || !any(is.finite(v) & v > 0)) return(NULL)
  q <- if (type == "volume") v else v * b$close; q[!is.finite(q)] <- 0; th <- mean(q[q > 0]) * days; cs <- cumsum(q); id <- floor(cs / th); last <- !duplicated(id, fromLast = TRUE)
  data.frame(date = b$date[last], close = b$close[last]) }
qr_bar_stats <- function(cl) { r <- diff(log(cl)); r <- r[is.finite(r)]; n <- length(r); if (n < 20) return(NULL); s <- qr_skew(r); k <- qr_kurt(r)
  ac <- function(z) stats::cor(z[-1], z[-length(z)]); data.frame(bars = n, skew = s, excess_kurtosis = k, jarque_bera = n / 6 * (s^2 + k^2 / 4), autocorr_returns = ac(r), autocorr_squared = ac(r^2)) }

# ---- 6. Forecasts ----------------------------------------------------------------------------------------------------
# ARIMA on the log price (order chosen by AIC, p and q up to 2, d from the ADF test), Holt-Winters (level and trend) and the
# naive "tomorrow = today" forecast, each with a 95% band. Forecasts are context, not a signal: the page scores them first.
qr_arima_order <- function(lx, max_pq = 2L) { d <- if (is.finite(qr_adf(lx)$t) && qr_adf(lx)$t < -2.86) 0L else 1L; best <- NULL
  for (p in 0:max_pq) for (q in 0:max_pq) { f <- tryCatch(suppressWarnings(stats::arima(lx, order = c(p, d, q), method = "CSS-ML", include.mean = d == 0)), error = function(e) NULL)
    if (!is.null(f) && (is.null(best) || f$aic < best$aic)) best <- list(aic = f$aic, order = c(p, d, q)) }
  best$order %||% c(0L, 1L, 0L) }
qr_forecast <- function(x, h = 20L, method = c("arima", "holt", "naive", "drift"), order = NULL, window = 750L) {
  method <- match.arg(method); lx <- log(utils::tail(x[is.finite(x) & x > 0], window)); n <- length(lx); sd1 <- stats::sd(diff(lx))
  out <- switch(method,
    naive = list(mean = rep(lx[n], h), se = sd1 * sqrt(seq_len(h))),
    drift = { dr <- (lx[n] - lx[1]) / (n - 1); list(mean = lx[n] + dr * seq_len(h), se = sd1 * sqrt(seq_len(h) * (1 + seq_len(h) / n))) },
    arima = { o <- order %||% qr_arima_order(lx); f <- tryCatch(suppressWarnings(stats::arima(lx, order = o, method = "CSS-ML", include.mean = o[2] == 0)), error = function(e) NULL)
      if (is.null(f)) list(mean = rep(lx[n], h), se = sd1 * sqrt(seq_len(h)), order = c(0, 1, 0)) else { p <- stats::predict(f, n.ahead = h); list(mean = as.numeric(p$pred), se = as.numeric(p$se), order = o) } },
    holt = { f <- tryCatch(suppressWarnings(stats::HoltWinters(stats::ts(lx), gamma = FALSE)), error = function(e) NULL)
      if (is.null(f)) list(mean = rep(lx[n], h), se = sd1 * sqrt(seq_len(h))) else { p <- stats::predict(f, n.ahead = h, prediction.interval = TRUE, level = 0.95); list(mean = as.numeric(p[, "fit"]), se = as.numeric(p[, "fit"] - p[, "lwr"]) / 1.96) } })
  list(method = method, mean = exp(out$mean), lo = exp(out$mean - 1.96 * out$se), hi = exp(out$mean + 1.96 * out$se), order = out$order) }
# rolling-origin test over the last year: each method forecasts h days ahead from `origins` past dates; scored on the log error
qr_forecast_score <- function(x, h = 20L, origins = 12L, methods = c("arima", "holt", "naive", "drift")) { x <- x[is.finite(x) & x > 0]; n <- length(x); if (n < 400 + h) return(NULL)
  at <- round(seq(n - h - 250, n - h, length.out = origins)); ord <- qr_arima_order(log(utils::tail(x[1:at[1]], 750)))
  res <- lapply(methods, function(m) { e <- vapply(at, function(t) { f <- qr_forecast(x[1:t], h, m, order = ord); c(err = log(x[t + h] / f$mean[h]), cov = x[t + h] >= f$lo[h] && x[t + h] <= f$hi[h]) }, numeric(2))
    data.frame(method = m, mae_pct = 100 * mean(abs(e[1, ])), rmse_pct = 100 * sqrt(mean(e[1, ]^2)), coverage_95 = 100 * mean(e[2, ]), origins = length(at), stringsAsFactors = FALSE) })
  d <- do.call(rbind, res); d$skill_vs_naive_pct <- 100 * (1 - d$mae_pct / d$mae_pct[d$method == "naive"]); d$arima_order <- paste(ord, collapse = ","); d }
# realised volatility now, for several look-back windows, and how unusual each is against the market's own history
qr_vol_surface <- function(A, windows = c(5, 10, 20, 60, 120, 250)) { R <- diff(log(A$m))
  now <- vapply(colnames(R), function(s) vapply(windows, function(w) { r <- utils::tail(R[, s][is.finite(R[, s])], w); stats::sd(r) * sqrt(252) }, 0), numeric(length(windows)))
  pct <- vapply(colnames(R), function(s) vapply(windows, function(w) { r <- R[, s]; v <- qr_roll(ifelse(is.finite(r), r, 0), w, stats::sd); mean(v <= utils::tail(v, 1), na.rm = TRUE) }, 0), numeric(length(windows)))
  if (!is.matrix(now)) { now <- matrix(now, ncol = 1); pct <- matrix(pct, ncol = 1) }; dimnames(now) <- dimnames(pct) <- list(paste0(windows, "d"), colnames(R)); list(vol = now, pct = pct) }
# stress: the worst historical windows of each market, a shock to one market passed to the others by their betas, and
# bootstrapped 20-day paths with volatility doubled
qr_stress_hist <- function(A, windows = c(1, 5, 20)) { do.call(rbind, lapply(colnames(A$m), function(s) { lx <- log(A$m[, s]); d <- data.frame(market = s, stringsAsFactors = FALSE)
  for (w in windows) { ch <- lx[(w + 1):length(lx)] - lx[1:(length(lx) - w)]; i <- which.min(ch); d[[paste0("worst_", w, "d_pct")]] <- 100 * (exp(ch[i]) - 1); d[[paste0("worst_", w, "d_ended")]] <- format(A$date[i + w]) }; d })) }
qr_stress_shock <- function(A, driver, shock_pct, window = 250L) { R <- utils::tail(diff(log(A$m)), window); x <- R[, driver]
  do.call(rbind, lapply(colnames(R), function(s) { y <- R[, s]; ok <- is.finite(x) & is.finite(y); b <- if (s == driver) 1 else stats::cov(x[ok], y[ok]) / stats::var(x[ok])
    data.frame(market = s, beta = b, corr = if (s == driver) 1 else stats::cor(x[ok], y[ok]), implied_move_pct = 100 * (exp(b * log(1 + shock_pct / 100)) - 1), stringsAsFactors = FALSE) })) }
qr_stress_paths <- function(x, h = 20L, sims = 2000L, vol_mult = 2, block = 5L, seed = 3L) { r <- diff(log(x[is.finite(x)])); r <- r - mean(r); n <- length(r); set.seed(seed)
  P <- vapply(seq_len(sims), function(i) { s <- sample(seq_len(n - block + 1), ceiling(h / block), TRUE); z <- r[as.vector(outer(0:(block - 1), s, "+"))][seq_len(h)]; cumsum(z * vol_mult) }, numeric(h))
  q <- apply(P, 1, stats::quantile, c(0.01, 0.05, 0.5, 0.95, 0.99)); list(q = 100 * (exp(t(q)) - 1), final = 100 * (exp(P[h, ]) - 1)) }
