# R/utils_rl.R - 25 Dec 2026 (1.17.0): Trading Desk H2. Reinforcement Learning - agents, simulator and hypothesis tests.
# Base R only (no new packages), sized for a laptop. What it follows, and where from:
#  - Moody & Saffell, "Reinforcement Learning for Trading" (NeurIPS 1998) and Moody & Wu (1997): Recurrent Reinforcement
#    Learning (RRL), a position F_t = tanh(w . x_t) trained directly on the differential Sharpe ratio, with a cost on every
#    change of position; compared there with Q-learning.
#  - Zhang, Zohren & Roberts, "Deep Reinforcement Learning for Trading" (Oxford-Man, arXiv:1911.10107): actions
#    short / flat / long, state = returns over several horizons normalised by volatility + MACD + RSI, a volatility-scaled
#    reward with a transaction-cost term, baselines long-only, Sign(R) and MACD, periodic retraining (walk-forward).
#  - Theate & Ernst, "An Application of Deep RL to Algorithmic Trading" (Expert Systems with Applications 173, 2021): the
#    agent does not move the market, so every action can be scored on the same path (counterfactual updates); data
#    augmentation (noise, shifting, filtering); benchmarks buy & hold, sell & hold, trend following, mean reversion; many
#    seeds, because one run is not representative.
#  - Gort, Liu et al., "Deep RL for Cryptocurrency Trading: Practical Approach to Address Backtest Overfitting"
#    (arXiv:2209.05559): backtest overfitting as a hypothesis test, the probability of backtest overfitting (PBO) by
#    combinatorially symmetric cross-validation, agents with PBO above 10% rejected.
# Nothing here places a deal: the agents only trade on past or simulated prices. Pure R: tests/test_rl.R.

`%||%` <- function(a, b) if (is.null(a)) b else a

# ---- market data: simulated (known truth, for checking the method) -----------------------------------------------------
# regimes: "random" (no edge: the null), "trend" (momentum regimes), "revert" (mean reversion), "mixed" (switches between them)
rl_simulate <- function(n = 2500L, kind = c("mixed", "random", "trend", "revert"), vol = 0.01, seed = 1L, start = 100, p_stay = 0.985) {
  kind <- match.arg(kind); set.seed(seed); r <- numeric(n); reg <- character(n); s <- if (kind == "mixed") "trend" else kind; drift <- 0; lvl <- 0
  sig <- vol * exp(cumsum(stats::rnorm(n, 0, 0.02)) - 0)   # slowly changing volatility
  for (t in seq_len(n)) {
    if (kind == "mixed" && stats::runif(1) > p_stay) s <- sample(setdiff(c("trend", "revert", "random"), s), 1)
    reg[t] <- s; e <- stats::rnorm(1, 0, sig[t])
    r[t] <- switch(s,
      random = e,
      trend = { if (stats::runif(1) > 0.99 || drift == 0) drift <- sample(c(-1, 1), 1) * 0.12 * sig[t]; drift + 0.25 * (if (t > 1) r[t - 1] else 0) + e },
      revert = { lvl <- lvl + (if (t > 1) r[t - 1] else 0); -0.08 * lvl + e }) }
  cl <- start * exp(cumsum(r)); op <- c(start, utils::head(cl, -1)); sp <- abs(stats::rnorm(n, 0, 0.6)) * sig * cl
  data.frame(time = as.POSIXct("2015-01-01", tz = "UTC") + (seq_len(n) - 1) * 86400, open = op, high = pmax(op, cl) + sp, low = pmin(op, cl) - sp, close = cl, regime = reg, stringsAsFactors = FALSE) }

# ---- features and state (causal: only what was known at the close of bar t) --------------------------------------------
rl_ewvol <- function(r, span = 60L) { a <- 2 / (span + 1); v <- numeric(length(r)); r[!is.finite(r)] <- 0; v[1] <- r[1]^2
  for (t in 2:length(r)) v[t] <- (1 - a) * v[t - 1] + a * r[t]^2; s <- sqrt(v); s[seq_len(min(length(s), span %/% 3))] <- NA; s }
rl_ema <- function(x, n) { a <- 2 / (n + 1); e <- x; for (t in 2:length(x)) e[t] <- a * x[t] + (1 - a) * e[t - 1]; e }
rl_rsi <- function(cl, n = 14L) { d <- c(0, diff(cl)); u <- rl_ema(pmax(d, 0), 2 * n - 1); w <- rl_ema(pmax(-d, 0), 2 * n - 1); 100 - 100 / (1 + u / pmax(w, 1e-12)) }
rl_adx <- function(h, l, cl, n = 14L) { k <- length(cl); up <- c(0, diff(h)); dn <- c(0, -diff(l)); pdm <- ifelse(up > dn & up > 0, up, 0); ndm <- ifelse(dn > up & dn > 0, dn, 0)
  tr <- pmax(h - l, abs(h - c(cl[1], cl[-k])), abs(l - c(cl[1], cl[-k]))); atr <- rl_ema(tr, 2 * n - 1); pdi <- 100 * rl_ema(pdm, 2 * n - 1) / atr; ndi <- 100 * rl_ema(ndm, 2 * n - 1) / atr
  dx <- 100 * abs(pdi - ndi) / pmax(pdi + ndi, 1e-12); list(adx = rl_ema(dx, 2 * n - 1), pdi = pdi, ndi = ndi, atr = atr) }
# Zhang et al.: returns over several horizons normalised by volatility, MACD, RSI; plus ADX (the plan's regime filter)
rl_features <- function(b, horizons = c(1L, 5L, 20L, 60L)) {
  cl <- b$close; n <- length(cl); r <- c(0, diff(log(cl))); sg <- rl_ewvol(r); x <- data.frame(row.names = seq_len(n))
  for (h in horizons) { v <- c(rep(NA, h), log(cl[(h + 1):n] / cl[1:(n - h)])); x[[paste0("r", h)]] <- pmax(-4, pmin(4, v / (sg * sqrt(h)))) }
  m <- rl_ema(cl, 12) - rl_ema(cl, 26); mu <- as.numeric(stats::filter(cl, rep(1 / 63, 63), sides = 1)); sdp <- sqrt(pmax(as.numeric(stats::filter(cl^2, rep(1 / 63, 63), sides = 1)) - mu^2, 1e-12))
  q <- m / sdp; x$macd <- pmax(-4, pmin(4, q / stats::sd(q, na.rm = TRUE)))
  x$rsi <- (rl_rsi(cl) - 50) / 25; a <- rl_adx(b$high, b$low, cl); x$adx <- a$adx / 25; x$di <- pmax(-2, pmin(2, (a$pdi - a$ndi) / 25))
  vr <- sg / stats::runmed(ifelse(is.finite(sg), sg, stats::median(sg, na.rm = TRUE)), 2 * (min(125L, (n - 1) %/% 2)) + 1); x$volr <- pmax(0, pmin(3, vr))
  attr(x, "ret") <- r; attr(x, "sigma") <- sg; attr(x, "atr") <- a$atr; x }
# Q-learning state: trend x ADX regime x volatility regime x RSI zone (x position, added by the agent)
RL_STATE_LABELS <- list(trend = c("down", "flat", "up"), adx = c("ADX<20", "ADX 20-25", "ADX>=25"), vol = c("calm", "volatile"), rsi = c("RSI<35", "RSI 35-65", "RSI>65"))
rl_state <- function(x) { z <- function(v, br) findInterval(v, br) + 1L
  t <- z(x$r20, c(-0.5, 0.5)); a <- z(x$adx * 25, c(20, 25)); v <- z(x$volr, 1.15); s <- z(x$rsi * 25 + 50, c(35, 65))
  st <- (t - 1L) * 18L + (a - 1L) * 6L + (v - 1L) * 3L + s; st[!is.finite(st)] <- NA_integer_; st }
rl_state_name <- function(s) { s <- s - 1L; r <- s %% 3L; s <- s %/% 3L; v <- s %% 2L; s <- s %/% 2L; a <- s %% 3L; t <- s %/% 3L
  sprintf("%s, %s, %s, %s", RL_STATE_LABELS$trend[t + 1], RL_STATE_LABELS$adx[a + 1], RL_STATE_LABELS$vol[v + 1], RL_STATE_LABELS$rsi[r + 1]) }

# ---- the environment's reward (Zhang et al. eq. 4): volatility-scaled position return minus the cost of changing position
# pos[t] is decided at the close of bar t and earns bar t+1's return. cost = cost per unit of position changed (fraction).
rl_reward <- function(pos, r, sigma, cost, vol_target = NULL, scale = TRUE, lev_max = 3) {
  n <- length(r); lev <- if (scale) pmin(lev_max, (vol_target %||% stats::median(sigma, na.rm = TRUE)) / sigma) else rep(1, n); lev[!is.finite(lev)] <- 1
  p <- pos * lev; held <- c(0, p[-n]); chg <- abs(p - c(0, p[-n]))
  out <- held * r - cost * chg; out[!is.finite(out)] <- 0; attr(out, "turnover") <- sum(chg); out }

# ---- agent 1: tabular Q-learning with counterfactual updates (Theate & Ernst) and data augmentation ---------------------
rl_q_train <- function(st, r, sigma, idx, cost, epochs = 25L, alpha = 0.08, gamma = 0.9, seed = 1L, noise = 0.15, scale = TRUE, vol_target = NULL, lev_max = 3) {
  set.seed(seed); Q <- array(0, c(54L, 3L, 3L)); vt <- vol_target %||% stats::median(sigma[idx], na.rm = TRUE)
  lev <- if (scale) pmin(lev_max, vt / sigma) else rep(1, length(r)); lev[!is.finite(lev)] <- 1; acts <- c(-1, 0, 1); curve <- numeric(epochs)
  idx <- idx[is.finite(st[idx]) & idx < length(r)]; if (length(idx) < 50) stop("Too few bars to train on.", call. = FALSE)
  for (ep in seq_len(epochs)) {
    a_ <- alpha * (1 - 0.7 * (ep - 1) / max(1, epochs - 1)); w0 <- sample.int(max(1, length(idx) %/% 4), 1); ii <- idx[w0:length(idx)]   # random start (shifting)
    rr <- r[ii + 1] * (1 + stats::rnorm(length(ii), 0, noise)); tot <- 0; p <- 2L   # noise addition on the path; start flat
    for (k in seq_along(ii)) { s <- st[ii[k]]; s2 <- if (k < length(ii)) st[ii[k + 1]] else s; if (!is.finite(s2)) s2 <- s
      for (a in 1:3) { rew <- acts[a] * lev[ii[k]] * rr[k] - cost * abs(acts[a] * lev[ii[k]] - acts[p] * lev[ii[k]])
        Q[s, p, a] <- Q[s, p, a] + a_ * (rew / vt + gamma * max(Q[s2, a, ]) - Q[s, p, a]) }   # every action scored on the same path
      a <- which.max(Q[s, p, ]); tot <- tot + acts[a] * lev[ii[k]] * r[ii[k] + 1] - cost * abs(acts[a] - acts[p]) * lev[ii[k]]; p <- a }
    curve[ep] <- tot }
  list(Q = Q, curve = curve, vol_target = vt) }
rl_q_act <- function(m, st, idx) { pos <- numeric(length(st)); p <- 2L
  for (t in idx) { s <- st[t]; if (is.finite(s)) { a <- which.max(m$Q[s, p, ]); if (all(m$Q[s, p, ] == 0)) a <- 2L; p <- a }; pos[t] <- c(-1, 0, 1)[p] }
  pos }

# ---- agent 2: Recurrent Reinforcement Learning on the differential Sharpe ratio (Moody & Saffell) -----------------------
rl_rrl_train <- function(X, r, idx, cost, epochs = 15L, rho = 0.05, eta = 0.02, seed = 1L, noise = 0.1, l2 = 1e-3) {
  set.seed(seed); k <- ncol(X); w <- stats::rnorm(k + 2, 0, 0.1); curve <- numeric(epochs); idx <- idx[stats::complete.cases(X[idx, , drop = FALSE]) & idx < length(r)]
  if (length(idx) < 50) stop("Too few bars to train on.", call. = FALSE)
  for (ep in seq_len(epochs)) {
    A <- 0; B <- 1e-6; Fp <- 0; dFp <- numeric(k + 2); tot <- 0; ri <- r[idx + 1] * (1 + stats::rnorm(length(idx), 0, noise))
    for (j in seq_along(idx)) { x <- c(1, as.numeric(X[idx[j], ]), Fp); Ft <- tanh(sum(w * x)); dF <- (1 - Ft^2) * (x + w[k + 2] * dFp)
      R <- Fp * ri[j] - cost * abs(Ft - Fp)   # the position decided at the previous close earns this bar; changing it costs
      dRdF <- -cost * sign(Ft - Fp); dRdFp <- ri[j] + cost * sign(Ft - Fp)
      den <- (B - A^2); dDdR <- if (den > 1e-12) (B - A * R) / den^1.5 else 0   # differential Sharpe ratio
      w <- w + rho * (dDdR * (dRdF * dF + dRdFp * dFp) - l2 * w)
      A <- A + eta * (R - A); B <- B + eta * (R^2 - B); Fp <- Ft; dFp <- dF; tot <- tot + R }
    curve[ep] <- tot }
  list(w = w, curve = curve) }
# trading: Moody & Saffell trade long / neutral / short of constant size; the tanh output is turned into -1 / 0 / +1
# (flat when |F| < band), which also stops the position being re-sized, at a cost, on every bar
rl_rrl_act <- function(m, X, idx, band = 0.3) { pos <- numeric(nrow(X)); Fp <- 0
  for (t in idx) { x <- as.numeric(X[t, ]); if (all(is.finite(x))) Fp <- tanh(sum(m$w * c(1, x, Fp))); pos[t] <- if (abs(Fp) < band) 0 else sign(Fp) }
  pos }

# ---- baselines (Zhang et al.; Theate & Ernst) -------------------------------------------------------------------------
rl_baselines <- function(b, x) { cl <- b$close; n <- length(cl); s20 <- rl_ema(cl, 20); s50 <- rl_ema(cl, 50); lr60 <- c(rep(NA, 60), log(cl[61:n] / cl[1:(n - 60)]))
  m <- rl_ema(cl, 12) - rl_ema(cl, 26); sig <- rl_ema(m, 9); z <- (cl - s20) / (attr(x, "sigma") * cl * sqrt(20))
  out <- list(`Buy & hold` = rep(1, n), `Sell & hold` = rep(-1, n), `Momentum Sign(R)` = sign(ifelse(is.finite(lr60), lr60, 0)), MACD = ifelse(m > sig, 1, -1),
              `Trend following (EMA 20/50)` = ifelse(s20 > s50, 1, -1), `Mean reversion` = ifelse(is.finite(z), ifelse(z > 1, -1, ifelse(z < -1, 1, 0)), 0),
              `Plan rule: ADX>=25 with the trend` = ifelse(x$adx * 25 >= 25 & is.finite(x$di), sign(x$di), 0))
  lapply(out, function(v) { v[!is.finite(v)] <- 0; v }) }

# ---- metrics ----------------------------------------------------------------------------------------------------------
rl_metrics <- function(ret, pos, per_year = 252) { ret <- ret[is.finite(ret)]; n <- length(ret); if (n < 5) return(NULL)
  eq <- cumsum(ret); dd <- eq - cummax(c(0, eq))[-1]; dn <- ret[ret < 0]; tr <- sum(abs(diff(c(0, sign(round(pos, 2))))) > 0)
  data.frame(total_pct = 100 * (exp(sum(ret)) - 1), ann_ret_pct = 100 * mean(ret) * per_year, ann_vol_pct = 100 * stats::sd(ret) * sqrt(per_year),
             sharpe = if (stats::sd(ret) > 0) mean(ret) / stats::sd(ret) * sqrt(per_year) else 0, sortino = if (length(dn) > 1 && stats::sd(dn) > 0) mean(ret) / sqrt(mean(pmin(ret, 0)^2)) * sqrt(per_year) else NA_real_,
             max_dd_pct = 100 * (1 - exp(min(dd))), hit_pct = 100 * mean(ret[ret != 0] > 0), trades = tr, time_in_market_pct = 100 * mean(abs(pos) > 1e-6)) }
# moving-block bootstrap p-value that the mean of d is <= 0 (one-sided), keeping the dependence between bars
rl_boot_p <- function(d, B = 1000L, block = 20L, seed = 7L) { d <- d[is.finite(d)]; n <- length(d); if (n < 2 * block) return(NA_real_); set.seed(seed)
  m0 <- mean(d); dc <- d - m0; k <- ceiling(n / block); st <- seq_len(n - block + 1)
  bm <- vapply(seq_len(B), function(i) { s <- sample(st, k, TRUE); mean(dc[as.vector(outer(0:(block - 1), s, "+"))[seq_len(n)]]) }, 0)
  (1 + sum(bm >= m0)) / (B + 1) }
# probability of backtest overfitting (Bailey, Borwein, Lopez de Prado & Zhu; as used by Gort et al.): CSCV over S blocks
rl_pbo <- function(M, S = 8L) { M <- as.matrix(M); M <- M[stats::complete.cases(M), , drop = FALSE]; Tn <- nrow(M); N <- ncol(M); if (N < 2 || Tn < 4 * S) return(list(pbo = NA_real_, logits = numeric(0)))
  blk <- split(seq_len(Tn), cut(seq_len(Tn), S, labels = FALSE)); cmb <- utils::combn(S, S / 2); sh <- function(m) apply(m, 2, function(v) if (stats::sd(v) > 0) mean(v) / stats::sd(v) else 0)
  lg <- apply(cmb, 2, function(c) { is <- unlist(blk[c]); os <- unlist(blk[setdiff(seq_len(S), c)]); best <- which.max(sh(M[is, , drop = FALSE])); o <- sh(M[os, , drop = FALSE])
    w <- (rank(o)[best]) / (N + 1); log(w / (1 - w)) })
  list(pbo = mean(lg <= 0), logits = lg) }
# the expected maximum Sharpe of N tries with no skill (deflated Sharpe, Bailey & Lopez de Prado): the bar a winner must clear
rl_sr_bar <- function(n_trials, n_obs, per_year = 252) { g <- 0.5772156649; z <- function(p) stats::qnorm(p)
  e <- (1 - g) * z(1 - 1 / n_trials) + g * z(1 - 1 / (n_trials * exp(1))); if (n_trials < 2) e <- 0; e / sqrt(n_obs) * sqrt(per_year) }

# ---- agent 3: which exit rule, in which market state - a contextual bandit over the app's own exit rules ---------------
# Signals: the plan's trend set-up (ADX >= threshold, price crosses back over EMA 20 in the DI direction), stop 1.5 ATR,
# target at R:R. Every exit rule is replayed on the bars after the signal with the Edge Lab's cc_path().
rl_signals <- function(b, x, adx_min = 25, rrr = 1.5, stop_atr = 1.5, spread = 0, max_bars = 200L) {
  cl <- b$close; e20 <- rl_ema(cl, 20); n <- length(cl); a <- attr(x, "atr"); adx <- x$adx * 25
  up <- adx >= adx_min & x$di > 0 & cl > e20 & c(FALSE, cl[-n] <= e20[-n]); dn <- adx >= adx_min & x$di < 0 & cl < e20 & c(FALSE, cl[-n] >= e20[-n])
  ii <- which((up | dn) & is.finite(a)); ii <- ii[ii > 60 & ii < n - 5]; if (!length(ii)) return(NULL)
  rules <- if (exists("cc_manage_rules")) cc_manage_rules else c("none", "be", "trail", "half_be", "half_trail"); sp <- spread / 2
  out <- lapply(ii, function(t) { d <- if (up[t]) 1 else -1; risk <- stop_atr * a[t]; k <- (t + 1):min(n, t + max_bars); en <- cl[t]
    fav <- (if (d > 0) b$high[k] - sp - en else en - b$low[k] - sp) / risk; adv <- (if (d > 0) b$low[k] - sp - en else en - b$high[k] - sp) / risk
    cv <- (d * (cl[k] - en) - sp) / risk; ov <- (d * (b$open[k] - en) - sp) / risk
    rs <- vapply(rules, function(m) { p <- cc_path(fav, adv, cv, ov, rrr, m); p$r %||% NA_real_ }, 0)
    c(t = t, side = d, ctx = (findInterval(adx[t], c(30, 40))) * 2 + (if (isTRUE(x$volr[t] > 1.15)) 2 else 1), rs) })
  d <- as.data.frame(do.call(rbind, out)); names(d) <- c("t", "side", "ctx", rules); d }
RL_CTX_LABELS <- c("ADX 25-30, calm", "ADX 25-30, volatile", "ADX 30-40, calm", "ADX 30-40, volatile", "ADX 40+, calm", "ADX 40+, volatile")
rl_bandit <- function(sig, train, eps = 0.2, seed = 1L) { set.seed(seed); rules <- setdiff(names(sig), c("t", "side", "ctx")); K <- length(rules)
  S <- matrix(0, 6, K, dimnames = list(RL_CTX_LABELS, rules)); N <- S; tr <- which(train)
  for (j in seq_along(tr)) { i <- tr[j]; c_ <- sig$ctx[i]; e <- eps * (1 - j / (length(tr) + 1))
    a <- if (stats::runif(1) < e || all(N[c_, ] == 0)) sample.int(K, 1) else which.max(S[c_, ] / pmax(N[c_, ], 1)); r <- sig[[rules[a]]][i]; if (!is.finite(r)) next
    S[c_, a] <- S[c_, a] + r; N[c_, a] <- N[c_, a] + 1 }
  # learned policy: in each state the rule with the best average R in training (every arm's R is known on the path, so use it all)
  full <- vapply(rules, function(m) tapply(c(sig[[m]][tr], rep(NA, 6)), c(sig$ctx[tr], 1:6), mean, na.rm = TRUE), numeric(6))
  if (!is.matrix(full)) full <- matrix(full, nrow = 6); dimnames(full) <- list(RL_CTX_LABELS, rules); full[!is.finite(full)] <- NA
  glob <- rules[which.max(colMeans(sig[tr, rules, drop = FALSE], na.rm = TRUE))]
  pick <- apply(full, 1, function(v) if (all(is.na(v))) glob else rules[which.max(v)]); n_ctx <- tabulate(sig$ctx[tr], 6)
  pick[n_ctx < 5] <- glob   # too few cases in a state: keep the rule that is best overall
  list(policy = pick, avg = full, n = n_ctx, best_fixed = glob, explored = N) }
rl_bandit_eval <- function(sig, test, pol) { i <- which(test); if (!length(i)) return(NULL)
  r_pol <- vapply(i, function(k) sig[[pol$policy[sig$ctx[k]]]][k], 0); r_fix <- sig[[pol$best_fixed]][i]
  list(r_policy = r_pol, r_fixed = r_fix, all = vapply(setdiff(names(sig), c("t", "side", "ctx")), function(m) mean(sig[[m]][i], na.rm = TRUE), 0)) }

# ---- the whole experiment: walk-forward folds x seeds x agents, baselines, hypotheses ---------------------------------
RL_HYPOTHESES <- c(H1 = "The agent earns more than staying flat after costs (test period)",
                   H2 = "The agent beats buy & hold",
                   H3 = "The agent beats the best simple rule, after allowing for the number of strategies tried",
                   H4 = "The edge survives costs twice as high",
                   H5 = "The result is not backtest overfitting (PBO below 10%)",
                   H6 = "Choosing the exit rule by market state beats the best single exit rule",
                   H7 = "The agent beats the plan rule (ADX >= 25 with the trend)")
rl_run <- function(b, cost_bp = 5, folds = 3L, seeds = 3L, epochs = 20L, agents = c("q", "rrl"), scale = TRUE, per_year = 252, adx_min = 25, rrr = 1.5, stop_atr = 1.5,
                   spread = 0, progress = NULL, test_frac = 0.3) {
  t0 <- Sys.time(); pg <- function(v, m) if (is.function(progress)) progress(v, m)
  b <- b[order(b$time), , drop = FALSE]; n <- nrow(b); if (n < 400) stop(sprintf("%d bars: at least 400 are needed (more is better; Zhang et al. use 15 years of days).", n), call. = FALSE)
  x <- rl_features(b); r <- attr(x, "ret"); sg <- attr(x, "sigma"); st <- rl_state(x); X <- as.matrix(x[, c("r1", "r5", "r20", "r60", "macd", "rsi", "adx", "di", "volr")]); cost <- cost_bp / 1e4
  ok <- which(stats::complete.cases(X) & is.finite(st) & is.finite(sg)); first <- min(ok); test0 <- floor(n * (1 - test_frac))
  # walk-forward (Zhang et al. retrain periodically): the test period is cut into `folds` parts, each traded by agents trained on everything before it
  cuts <- unique(round(seq(test0, n, length.out = folds + 1))); pos <- list(); curves <- list(); models <- list()
  for (ag in agents) for (s in seq_len(seeds)) { nm <- sprintf("%s#%d", ag, s); p <- numeric(n)
    for (f in seq_len(length(cuts) - 1)) { tr <- ok[ok < cuts[f]]; te <- cuts[f]:(cuts[f + 1] - (f < length(cuts) - 1)); pg(NULL, sprintf("Training %s, seed %d, fold %d...", c(q = "Q-learning", rrl = "RRL")[[ag]], s, f))
      m <- if (ag == "q") rl_q_train(st, r, sg, tr, cost, epochs = epochs, seed = 100 * s + f, scale = scale) else rl_rrl_train(X, r, tr, cost, epochs = max(5L, epochs %/% 2), seed = 100 * s + f)
      a <- if (ag == "q") rl_q_act(m, st, c(tr, te)) else rl_rrl_act(m, X, c(tr, te)); p[te] <- a[te]
      if (f == length(cuts) - 1) { models[[nm]] <- m; curves[[nm]] <- m$curve; p_in <- a } }
    pos[[nm]] <- p; attr(pos[[nm]], "in_sample") <- p_in }
  te_all <- test0:n; vt <- stats::median(sg[ok[ok < test0]], na.rm = TRUE)
  R <- function(p, c = cost) rl_reward(p, r, sg, c, vt, scale)
  base <- rl_baselines(b, x); bret <- lapply(base, R)
  aret <- lapply(pos, R); aret2 <- lapply(pos, R, c = 2 * cost)
  # one line per agent: the average of its seeds (Theate & Ernst: a single run is not representative)
  agg <- function(L, ag) Reduce(`+`, L[grep(paste0("^", ag, "#"), names(L))]) / seeds
  lab <- c(q = "RL: Q-learning", rrl = "RL: Recurrent RL (Sharpe)")
  A <- stats::setNames(lapply(agents, function(a) agg(aret, a)), lab[agents]); A2 <- stats::setNames(lapply(agents, function(a) agg(aret2, a)), lab[agents])
  P <- stats::setNames(lapply(agents, function(a) agg(pos, a)), lab[agents])
  met <- do.call(rbind, c(lapply(names(A), function(k) cbind(strategy = k, kind = "RL agent", rl_metrics(A[[k]][te_all], P[[k]][te_all], per_year))),
                          lapply(names(bret), function(k) cbind(strategy = k, kind = "Baseline", rl_metrics(bret[[k]][te_all], base[[k]][te_all], per_year)))))
  seed_sh <- vapply(names(aret), function(k) rl_metrics(aret[[k]][te_all], pos[[k]][te_all], per_year)$sharpe, 0)
  # the agent put to the tests is chosen on the TRAINING bars only (choosing it on the test period would bias every test)
  tr_all <- ok[ok < test0]; ins <- vapply(agents, function(a) { v <- Reduce(`+`, lapply(names(pos)[startsWith(names(pos), paste0(a, "#"))], function(k) R(attr(pos[[k]], "in_sample"))[tr_all])) / seeds
    if (stats::sd(v) > 0) mean(v) / stats::sd(v) else -Inf }, 0)
  best_ag <- unname(lab[agents][which.max(ins)]); ba <- A[[best_ag]][te_all]
  simple <- setdiff(names(bret), "Plan rule: ADX>=25 with the trend"); best_base <- simple[which.max(met$sharpe[match(simple, met$strategy)])]
  n_tr <- length(aret) + length(bret); bar <- rl_sr_bar(n_tr, length(te_all), per_year); sh_best <- met$sharpe[met$strategy == best_ag]
  # PBO: every trial (agent x seed, and the baselines) over the whole history, cut into 8 blocks
  Mtr <- do.call(cbind, c(lapply(names(pos), function(k) R(ifelse(seq_len(n) < test0, attr(pos[[k]], "in_sample"), pos[[k]]))), bret))[first:n, , drop = FALSE]
  pb <- rl_pbo(Mtr, 8L)
  # the exit-rule bandit on the plan's trend set-ups
  sig <- tryCatch(rl_signals(b, x, adx_min, rrr, stop_atr, spread), error = function(e) NULL); band <- NULL; bev <- NULL
  if (!is.null(sig) && nrow(sig) >= 20) { trn <- sig$t < test0; if (sum(trn) >= 10 && sum(!trn) >= 5) { band <- rl_bandit(sig, trn); bev <- rl_bandit_eval(sig, !trn, band) } }
  hp <- function(id, test, stat, p = NA_real_, ok = NA, note = "") data.frame(id = id, hypothesis = RL_HYPOTHESES[[id]], test = test, result = stat, p_value = p,
                                                                              verdict = if (is.na(ok)) "Not enough data" else if (ok) "Supported" else "Not supported", note = note, stringsAsFactors = FALSE)
  p1 <- rl_boot_p(ba); p2 <- rl_boot_p(ba - bret[["Buy & hold"]][te_all]); p3 <- rl_boot_p(ba - bret[[best_base]][te_all]); p7 <- rl_boot_p(ba - bret[["Plan rule: ADX>=25 with the trend"]][te_all])
  sh2 <- rl_metrics(A2[[best_ag]][te_all], P[[best_ag]][te_all], per_year)$sharpe
  H <- rbind(
    hp("H1", "Block bootstrap of the test returns (1-sided)", sprintf("%s (chosen on the training bars): Sharpe %.2f on the test period; seeds %s", best_ag, sh_best, paste(sprintf("%.2f", seed_sh[startsWith(names(seed_sh), paste0(names(lab)[lab == best_ag], "#"))]), collapse = ", ")), p1, p1 < 0.05),
    hp("H2", "Block bootstrap of (agent - buy & hold)", sprintf("Sharpe %.2f vs %.2f", sh_best, met$sharpe[met$strategy == "Buy & hold"]), p2, p2 < 0.05),
    hp("H3", "Bootstrap vs the best simple rule + deflated-Sharpe bar", sprintf("Best simple rule: %s (Sharpe %.2f). Bar for %d strategies tried: %.2f", best_base, met$sharpe[met$strategy == best_base], n_tr, bar), p3, p3 < 0.05 && sh_best > bar),
    hp("H4", "Block bootstrap of the test returns with costs doubled", sprintf("Sharpe %.2f at %g bp vs %.2f at %g bp", sh2, 2 * cost_bp, sh_best, cost_bp), p4 <- rl_boot_p(A2[[best_ag]][te_all]), p4 < 0.05),
    hp("H5", "Probability of backtest overfitting (CSCV, 8 blocks, 70 splits)", sprintf("PBO %.0f%% over %d trials", 100 * pb$pbo, ncol(Mtr)), NA, if (is.finite(pb$pbo)) pb$pbo < 0.10 else NA),
    hp("H6", "Bootstrap of (state policy - best single rule chosen in training)", if (is.null(bev)) "Fewer than 20 set-ups (or 5 in the test period)" else sprintf("%.2f R vs %.2f R per trade (%s), %d test trades", mean(bev$r_policy, na.rm = TRUE), mean(bev$r_fixed, na.rm = TRUE), band$best_fixed, length(bev$r_policy)),
       if (is.null(bev)) NA else rl_boot_p(bev$r_policy - bev$r_fixed, block = 3L), if (is.null(bev)) NA else rl_boot_p(bev$r_policy - bev$r_fixed, block = 3L) < 0.05),
    hp("H7", "Block bootstrap of (agent - plan rule)", sprintf("Sharpe %.2f vs %.2f", sh_best, met$sharpe[met$strategy == "Plan rule: ADX>=25 with the trend"]), p7, p7 < 0.05))
  eq <- data.frame(time = b$time[te_all], lapply(c(A, bret), function(v) 100 * (exp(cumsum(v[te_all])) - 1)), check.names = FALSE)
  list(n = n, test_from = b$time[test0], test_n = length(te_all), cost_bp = cost_bp, folds = length(cuts) - 1, seeds = seeds, agents = agents, metrics = met, hyp = H, equity = eq,
       curves = curves, models = models, best = best_ag, best_base = best_base, pbo = pb, bar = bar, bandit = band, bandit_eval = bev, signals = if (is.null(sig)) 0L else nrow(sig),
       pos_test = lapply(P, function(p) p[te_all]), secs = as.numeric(difftime(Sys.time(), t0, units = "secs")), per_year = per_year,
       # 1.18.0: what the comparison charts need
       idx_test = te_all, r = r, sigma = sg, vt = vt, scale = scale, P_full = P, base = base, ret_test = lapply(c(A, bret), function(v) v[te_all]),
       seed_ret = lapply(aret, function(v) v[te_all]), seed_pos = lapply(pos, function(v) as.numeric(v[te_all])), close = b$close[te_all], time = b$time[te_all],
       cuts = cuts, boot_h1 = rl_boot_dist(ba), obs_h1 = mean(ba), market_regime = if (!is.null(b$regime)) b$regime[te_all] else NULL) }

# the learned Q policy as a table (state -> best action when flat), for the policy view
rl_q_policy <- function(m, min_abs = 1e-9) { s <- 1:54; v <- t(vapply(s, function(i) m$Q[i, 2, ], numeric(3)))
  seen <- rowSums(abs(v)) > min_abs; data.frame(state = rl_state_name(s), short = round(v[, 1], 3), flat = round(v[, 2], 3), long = round(v[, 3], 3),
                                                 action = ifelse(seen, c("SHORT", "FLAT", "LONG")[max.col(v, ties.method = "first")], "(never seen)"), stringsAsFactors = FALSE)[seen, , drop = FALSE] }

cc_tables$rl_runs <- list(table = "cc_rl_runs", key = "run_id",
  cols = c(run_id = "STRING", saved_at = "TIMESTAMP", source = "STRING", market = "STRING", resolution = "STRING", bars = "INT64", test_from = "TIMESTAMP", test_bars = "INT64",
           cost_bp = "FLOAT64", folds = "INT64", seeds = "INT64", agents = "STRING", best_agent = "STRING", best_sharpe = "FLOAT64", best_baseline = "STRING", baseline_sharpe = "FLOAT64",
           pbo = "FLOAT64", sharpe_bar = "FLOAT64", supported = "STRING", hypotheses_json = "STRING", metrics_json = "STRING", bandit_json = "STRING"))
rl_run_row <- function(run, id, source, market, resolution) { m <- run$metrics
  data.frame(run_id = id, saved_at = Sys.time(), source = source, market = market, resolution = resolution, bars = run$n, test_from = run$test_from, test_bars = run$test_n, cost_bp = run$cost_bp,
             folds = run$folds, seeds = run$seeds, agents = paste(run$agents, collapse = ","), best_agent = run$best, best_sharpe = m$sharpe[m$strategy == run$best], best_baseline = run$best_base,
             baseline_sharpe = m$sharpe[m$strategy == run$best_base], pbo = run$pbo$pbo, sharpe_bar = run$bar, supported = paste(run$hyp$id[run$hyp$verdict == "Supported"], collapse = ","),
             hypotheses_json = as.character(jsonlite::toJSON(run$hyp, dataframe = "rows", na = "null")), metrics_json = as.character(jsonlite::toJSON(m, dataframe = "rows", na = "null", digits = 4)),
             bandit_json = if (is.null(run$bandit)) NA_character_ else as.character(jsonlite::toJSON(list(policy = as.list(run$bandit$policy), best_fixed = run$bandit$best_fixed, n = run$bandit$n), auto_unbox = TRUE)),
             stringsAsFactors = FALSE) }


# ---- 1.18.0: comparison views and automated analysis ------------------------------------------------------------------
rl_boot_dist <- function(d, B = 1000L, block = 20L, seed = 7L) { d <- d[is.finite(d)]; n <- length(d); if (n < 2 * block) return(numeric(0)); set.seed(seed)
  dc <- d - mean(d); k <- ceiling(n / block); st <- seq_len(n - block + 1)
  vapply(seq_len(B), function(i) { s <- sample(st, k, TRUE); mean(dc[as.vector(outer(0:(block - 1), s, "+"))[seq_len(n)]]) }, 0) }
rl_drawdown <- function(ret) { eq <- cumsum(ifelse(is.finite(ret), ret, 0)); 100 * (exp(eq - cummax(eq)) - 1) }
rl_rolling_sharpe <- function(ret, w = 60L, per_year = 252) { n <- length(ret); out <- rep(NA_real_, n); if (n < w) return(out)
  cs <- cumsum(c(0, ret)); cs2 <- cumsum(c(0, ret^2)); i <- w:n; m <- (cs[i + 1] - cs[i - w + 1]) / w; v <- (cs2[i + 1] - cs2[i - w + 1]) / w - m^2
  out[i] <- ifelse(v > 0, m / sqrt(v) * sqrt(per_year), 0); out }
# Sharpe of every strategy re-priced at other costs (same positions: how much of the result the costs eat)
rl_cost_curve <- function(run, costs = c(0, 2.5, 5, 10, 20, 40)) { te <- run$idx_test; L <- c(run$P_full, run$base)
  do.call(rbind, lapply(costs, function(cb) data.frame(cost_bp = cb, strategy = names(L), sharpe = vapply(L, function(p) { v <- rl_reward(p, run$r, run$sigma, cb / 1e4, run$vt, run$scale)[te]
    if (stats::sd(v) > 0) mean(v) / stats::sd(v) * sqrt(run$per_year) else 0 }, 0), stringsAsFactors = FALSE))) }
# test Sharpe per agent, seed and walk-forward fold
rl_fold_table <- function(run) { te <- run$idx_test; f <- findInterval(te, run$cuts[-length(run$cuts)]); f[f < 1] <- 1
  do.call(rbind, lapply(names(run$seed_ret), function(k) { v <- run$seed_ret[[k]]; do.call(rbind, lapply(sort(unique(f)), function(j) { x <- v[f == j]
    data.frame(agent = c(q = "RL: Q-learning", rrl = "RL: Recurrent RL (Sharpe)")[[sub("#.*", "", k)]], seed = as.integer(sub(".*#", "", k)), fold = j,
               from = format(run$time[f == j][1], "%d %b %Y"), sharpe = if (stats::sd(x) > 0) mean(x) / stats::sd(x) * sqrt(run$per_year) else 0, stringsAsFactors = FALSE) })) })) }
# how often two strategies hold the same direction in the test period (contrast of policies)
rl_agreement <- function(run) { te <- run$idx_test; L <- c(run$P_full, run$base); S <- vapply(L, function(p) sign(round(p[te], 2)), numeric(length(te)))
  k <- ncol(S); M <- matrix(NA_real_, k, k, dimnames = list(names(L), names(L))); for (i in seq_len(k)) for (j in seq_len(k)) M[i, j] <- 100 * mean(S[, i] == S[, j]); M }
# the Q policy (when flat) as a grid: rows trend x ADX, columns volatility x RSI; -1 short, 0 flat, 1 long, NA never seen
# (flat first; where the agent was never flat in a state, the position it did hold there)
rl_q_grid <- function(m) { a <- vapply(1:54, function(s) { for (p in c(2L, 3L, 1L)) { v <- m$Q[s, p, ]; if (any(v != 0)) return(c(-1, 0, 1)[which.max(v)]) }; NA_real_ }, 0)
  rows <- as.vector(outer(RL_STATE_LABELS$adx, RL_STATE_LABELS$trend, function(a_, t_) paste0(t_, " | ", a_))); cols <- as.vector(outer(RL_STATE_LABELS$rsi, RL_STATE_LABELS$vol, function(r_, v_) paste0(v_, " | ", r_)))
  G <- matrix(NA_real_, 9, 6, dimnames = list(rows, cols)); for (s in 1:54) { z <- s - 1L; rs <- z %% 3L; z <- z %/% 3L; v <- z %% 2L; z <- z %/% 2L; ad <- z %% 3L; t <- z %/% 3L
    G[t * 3 + ad + 1, v * 3 + rs + 1] <- a[s] }; G }

# ---- automated analysis: the same experiment over many markets, then findings written from the numbers ----------------
rl_batch <- function(datasets, cost_bp = 5, folds = 3L, seeds = 3L, epochs = 20L, agents = c("q", "rrl"), progress = NULL, keep_runs = FALSE) {
  out <- list(); runs <- list()
  for (i in seq_along(datasets)) { d <- datasets[[i]]; nm <- names(datasets)[i]; if (is.function(progress)) progress(i / length(datasets), nm)
    r <- tryCatch(rl_run(d$b, cost_bp, folds, seeds, epochs, agents, per_year = d$per_year %||% 252), error = function(e) e)
    if (inherits(r, "error")) { out[[nm]] <- data.frame(market = nm, status = conditionMessage(r), stringsAsFactors = FALSE); next }
    m <- r$metrics; h <- r$hyp; ag <- m[m$kind == "RL agent", ]; bb <- m[m$kind == "Baseline", ]
    row <- data.frame(market = nm, status = "ok", bars = r$n, best_agent = r$best, best_agent_sharpe = max(ag$sharpe), best_baseline = bb$strategy[which.max(bb$sharpe)], best_baseline_sharpe = max(bb$sharpe),
                      buy_hold_sharpe = m$sharpe[m$strategy == "Buy & hold"], pbo = r$pbo$pbo, sharpe_bar = r$bar, stringsAsFactors = FALSE)
    for (a in ag$strategy) row[[paste0("sharpe: ", a)]] <- ag$sharpe[ag$strategy == a]
    for (id in h$id) row[[id]] <- h$verdict[h$id == id]
    row$supported <- paste(h$id[h$verdict == "Supported"], collapse = ", "); out[[nm]] <- row; if (keep_runs) runs[[nm]] <- r }
  df <- do.call(rbind, lapply(out, function(x) { for (k in setdiff(unique(unlist(lapply(out, names))), names(x))) x[[k]] <- NA; x }))
  rownames(df) <- NULL; attr(df, "runs") <- runs; df }
rl_batch_findings <- function(df) { ok <- df[df$status %in% "ok", , drop = FALSE]; if (!nrow(ok)) return("No market could be tested.")
  ids <- names(RL_HYPOTHESES); pass <- vapply(ids, function(i) sum(ok[[i]] %in% "Supported"), 0L); n <- nrow(ok)
  beat <- ok$best_agent_sharpe > ok$best_baseline_sharpe; edge <- ok$H1 %in% "Supported"; robust <- edge & ok$H4 %in% "Supported" & ok$H5 %in% "Supported" & ok$H3 %in% "Supported"
  agent_win <- table(ok$best_agent); top <- names(agent_win)[which.max(agent_win)]; f <- character(0)
  f <- c(f, sprintf("%d market%s tested. The best RL agent had a higher test Sharpe than the best simple rule on %d (%s).", n, if (n == 1) "" else "s", sum(beat), if (any(beat)) paste(ok$market[beat], collapse = ", ") else "none"))
  f <- c(f, sprintf("An edge over staying flat after costs (H1) passed its test on %d of %d: %s.", sum(edge), n, if (any(edge)) paste(ok$market[edge], collapse = ", ") else "none"))
  f <- c(f, sprintf("A robust edge (H1, H3, H4 and H5 together: beats the best simple rule after the many-tries bar, survives doubled costs, PBO under 10%%) on %d: %s.", sum(robust), if (any(robust)) paste(ok$market[robust], collapse = ", ") else "none"))
  f <- c(f, sprintf("%s was the stronger agent on %d of %d markets.", top, max(agent_win), n))
  f <- c(f, sprintf("Hypotheses supported across the markets: %s.", paste(sprintf("%s %d/%d", ids, pass, n), collapse = ", ")))
  hi <- ok$market[is.finite(ok$pbo) & ok$pbo > 0.5]; if (length(hi)) f <- c(f, sprintf("High risk of backtest overfitting (PBO above 50%%) on %s: the best in-sample choice there is more likely than not to disappoint.", paste(hi, collapse = ", ")))
  bh <- ok$market[ok$buy_hold_sharpe >= ok$best_baseline_sharpe - 1e-9]; if (length(bh)) f <- c(f, sprintf("Buy & hold was the best simple rule on %s (Zhang et al. saw the same on equity indices in a rising market): an agent must beat simply holding.", paste(bh, collapse = ", ")))
  rw <- grepl("random", ok$market, ignore.case = TRUE); if (any(rw)) f <- c(f, sprintf("Random walks (no edge exists): H1 passed on %d of %d. Every pass there is a false positive - the error rate to keep in mind for the real markets.", sum(edge & rw), sum(rw)))
  f <- c(f, if (!any(robust)) "Conclusion: no market shows an RL edge that survives every test. Keep the agents as a research tool, not a trading signal." else
              sprintf("Conclusion: only %s pass%s every test; check them again on a later period and on the demo account before relying on them.", paste(ok$market[robust], collapse = ", "), if (sum(robust) == 1) "es" else ""))
  f }
