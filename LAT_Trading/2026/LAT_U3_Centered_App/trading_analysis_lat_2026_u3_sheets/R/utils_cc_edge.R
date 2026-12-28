# R/utils_cc_edge.R - 22 Dec 2026: does a set-up make money AFTER costs, with the stop and target really used?
# Pure functions (no Shiny). Used by the scenarios, the plan check, the one-click trade, I. Edge Lab and the trade manager.
#
# Why this file exists: until 1.10.0 a set-up's win rate was measured at the pattern's OWN target and then compared with the
# break-even of the scenario's (further) target. On price series with no edge at all, two thirds of the best scenarios came
# out "PROVEN". Here every past case is replayed with the scenario's stop (in ATR), its reward:risk and the spread, and a
# scenario passes only when the expected result is above zero beyond chance, on enough separate cases, and also on the
# newest part of the history, which plays no role in choosing anything.

cc_edge_min_n <- 100L          # separate past cases needed before a verdict can be PROVEN
cc_edge_alpha <- 0.05          # accepted false-alarm rate for one whole search (shared between everything tested in it)

# BigQuery: every long test and no-edge test, one row per set-up tested
if (exists("cc_tables")) cc_tables$edge_tests <- list(table = "cc_edge_tests", key = "test_id",
  cols = c(test_id = "STRING", saved_at = "TIMESTAMP", kind = "STRING", epic = "STRING", resolution = "STRING", source = "STRING", setup = "STRING", k_atr = "FLOAT64", rr = "FLOAT64", manage = "STRING", horizon = "INT64", spread = "FLOAT64",
           candles = "INT64", tested_from = "TIMESTAMP", tested_to = "TIMESTAMP", check_from = "TIMESTAMP", cases = "INT64", exp_r = "FLOAT64", win_pct = "FLOAT64", lo_r = "FLOAT64", check_n = "INT64", check_r = "FLOAT64", passed = "BOOL", why = "STRING",
           false_now = "FLOAT64", false_before = "FLOAT64", detail_json = "STRING"))

# ---- replay: one row per separate case, result in R after the spread ------------------------------------------------
# i1 = signal candles (entry at their close); k_atr = stop distance in ATR of that candle; rr = target / stop;
# spread in price units; manage: "none", "be" (stop to entry once +1 R was reached), "trail" (stop 1 R behind the best
# close-to-now once +1 R was reached). Candles are mid prices: a BUY is filled half a spread higher and closed half a
# spread lower, so the stop is one spread nearer and the target one spread further. A candle that touches both counts as
# the stop. A gap through the stop is filled at the open. A case still open at the end of the horizon is closed at that
# close: cases that go nowhere are results too, they are not left out. Cases that overlap an open one are skipped.
# 24 Dec 2026: one function walks a trade's candles for every exit rule. fav / adv = best / worst price of each candle as
# profit in R (spread included), cl / op = close / open as profit. Half rules: half the size closes at +at R (its own target,
# filled inside the candle); the other half keeps the full target with its stop moved to the entry ("half_be") or trailed
# 1 R behind the best price ("half_trail") from the next candle. A candle that reaches both the stop and a target counts as
# the stop (the cautious reading). Returns the result in R of the WHOLE initial size, the candle of the exit, how, and the
# best R reached before the exit.
cc_manage_rules <- c("none", "be", "trail", "half_be", "half_trail")
cc_path <- function(fav, adv, cl, op, rr, manage = "none", at = 1) {
  n <- length(fav); half <- manage %in% c("half_be", "half_trail"); mode <- if (manage %in% c("trail", "half_trail")) "trail" else if (manage %in% c("be", "half_be")) "be" else "none"
  lev <- -1; banked <- 0; w <- 1; best <- -Inf
  for (z in seq_len(n)) {
    if (adv[z] <= lev) { ex <- min(lev, op[z]); return(list(r = banked + w * ex, x = z, how = if (lev > -1) (if (banked > 0) "half, then moved stop" else "moved stop") else "stop", best = max(best, fav[z]))) }
    best <- max(best, fav[z])
    if (half && w == 1 && fav[z] >= at && at < rr) { banked <- 0.5 * at; w <- 0.5 }
    if (fav[z] >= rr) return(list(r = banked + w * rr, x = z, how = if (banked > 0) "half, then target" else "target", best = best))
    if (mode != "none" && fav[z] >= at) lev <- max(lev, if (mode == "trail") fav[z] - 1 else 0) }                     # acts from the next candle
  list(r = banked + w * cl[n], x = n, how = if (banked > 0) "half, then time" else "time", best = best) }
cc_replay <- function(o, h, l, c, a, i1, dir, k_atr, rr, spread = 0, horizon = 40L, manage = "none", separate = TRUE) {
  n <- length(c); i1 <- as.integer(i1); dir <- rep_len(as.numeric(dir), length(i1)); od <- order(i1); i1 <- i1[od]; dir <- dir[od]
  spread <- if (is.finite(spread) && spread > 0) spread else 0
  R <- numeric(0); I <- integer(0); X <- integer(0); W <- character(0); D <- numeric(0); B <- numeric(0); busy <- 0L
  if (!is.finite(k_atr) || !is.finite(rr) || k_atr <= 0 || rr <= 0) return(data.frame(i1 = I, exit = X, dir = D, r = R, how = W, best = B, stringsAsFactors = FALSE))
  for (q in seq_along(i1)) { i <- i1[q]; if (!is.finite(dir[q]) || dir[q] == 0 || i >= n) next
    if (separate && i <= busy) next
    risk <- k_atr * a[i]; if (!is.finite(risk) || risk <= spread) next
    if (i + horizon > n) next                                   # not enough candles after it: unknown, not counted
    j <- (i + 1L):(i + horizon); d <- dir[q]; e <- c[i] + d * spread / 2
    # prices at which the position could be closed, as profit in R
    fav <- (if (d > 0) h[j] - spread / 2 - e else e - l[j] - spread / 2) / risk
    adv <- (if (d > 0) l[j] - spread / 2 - e else e - h[j] - spread / 2) / risk
    cl <- (d * (c[j] - e) - spread / 2) / risk; op <- (d * (o[j] - e) - spread / 2) / risk
    if (manage == "none") { s <- which(adv <= -1)[1]; t <- which(fav >= rr)[1]; bst <- max(fav[seq_len(if (!is.na(s)) s else length(j))])
      if (!is.na(s) && (is.na(t) || s <= t)) { x <- s; res <- min(-1, op[s]); how <- "stop" } else if (!is.na(t)) { x <- t; res <- rr; how <- "target" } else { x <- length(j); res <- cl[x]; how <- "time" }
    } else { pth <- cc_path(fav, adv, cl, op, rr, manage); x <- pth$x; res <- pth$r; how <- pth$how; bst <- pth$best }
    busy <- i + x; R <- c(R, res); I <- c(I, i); X <- c(X, i + x); W <- c(W, how); D <- c(D, d); B <- c(B, bst) }
  data.frame(i1 = I, exit = X, dir = D, r = R, how = W, best = B, stringsAsFactors = FALSE)
}

# ---- verdict on a set of separate results --------------------------------------------------------------------------
# m = how many things were tested in the same search (scenarios, markets, set-ups): the accepted false-alarm rate is shared
# between them, so looking at more scenarios does not make a lucky one pass. new_share = newest part checked on its own.
cc_edge <- function(r, m = 1L, new_share = 0.3, min_n = cc_edge_min_n, alpha = cc_edge_alpha) {
  r <- r[is.finite(r)]; n <- length(r); m <- max(1L, as.integer(m))
  out <- list(n = n, mean = NA_real_, lo = NA_real_, hi = NA_real_, win_pct = NA_real_, old_mean = NA_real_, new_mean = NA_real_, new_n = 0L, ok = FALSE, code = "NONE", verdict = "NO RECORD: no finished past case of this set-up")
  if (!n) return(out)
  out$mean <- mean(r); out$win_pct <- 100 * mean(r > 0); k <- max(1L, floor(n * (1 - new_share))); old <- r[seq_len(k)]; new <- if (k < n) r[(k + 1L):n] else numeric(0)
  out$old_mean <- mean(old); out$new_mean <- if (length(new)) mean(new) else NA_real_; out$new_n <- length(new)
  if (n >= 5 && stats::sd(r) > 0) { se <- stats::sd(r) / sqrt(n); out$lo <- out$mean - stats::qt(1 - alpha / m, n - 1) * se; out$hi <- out$mean + stats::qt(1 - alpha, n - 1) * se }
  f <- function(x) sprintf("%+.2f R", x)
  if (n < min_n) { out$code <- "FEW"; out$verdict <- sprintf("NOT PROVEN: too few cases (%d of the %d needed); so far %s per trade after the spread", n, min_n, f(out$mean)) }
  if (is.finite(out$hi) && out$hi < 0) { out$code <- "AGAINST"; out$verdict <- sprintf("AGAINST: loses %s per trade after the spread over %d separate cases", f(out$mean), n) }
  else if (n >= min_n) {
    if (is.finite(out$lo) && out$lo > 0 && out$old_mean > 0 && isTRUE(out$new_mean > 0)) { out$ok <- TRUE; out$code <- "PROVEN"
      out$verdict <- sprintf("PROVEN: %s per trade after the spread over %d separate cases, at least %s allowing for chance, and still positive on the newest %d (%s)", f(out$mean), n, f(out$lo), out$new_n, f(out$new_mean)) }
    else if (out$mean > 0 && !isTRUE(out$new_mean > 0)) { out$code <- "FADED"; out$verdict <- sprintf("NOT PROVEN: %s per trade over %d cases, but the newest %d lost (%s)", f(out$mean), n, out$new_n, f(out$new_mean)) }
    else { out$code <- "CHANCE"; out$verdict <- sprintf("NOT PROVEN: %s per trade over %d cases, which chance alone can give", f(out$mean), n) } }
  out }

# ---- every scenario replayed with its own stop, target and the spread ------------------------------------------------
# adds: sim_n, sim_win (% of cases that made money), sim_exp_r, sim_lo, edge_ok, edge_code, evidence.
# tested = passed or failed rules from I. Edge Lab for this market and candle size: when a scenario uses one of them (same
# set-up, stop within 25%, reward:risk within 25%) the long test's verdict replaces the short chart history.
cc_edge_scenarios <- function(sc, scan, spread = 0, m = NULL, tested = NULL, manage = "none") {
  if (is.null(sc) || !NROW(sc)) return(sc); nr <- nrow(sc)
  sc$sim_n <- 0L; for (k in c("sim_win", "sim_tgt", "sim_exp_r", "sim_lo")) sc[[k]] <- NA_real_; sc$edge_ok <- FALSE; sc$edge_code <- "NONE"; sc$evidence <- "NO RECORD: no finished past case of this set-up"; sc$edge_from <- "this chart"
  ctx <- if (is.null(scan)) NULL else scan$ctx; if (is.null(ctx)) return(sc)
  h <- scan$hist; a1 <- ctx$a[ctx$n]; if (is.null(m)) m <- nr
  k1 <- vapply(strsplit(ifelse(is.na(sc$keys %||% rep("", nr)), "", as.character(sc$keys %||% rep("", nr))), ","), function(x) if (length(x)) x[1] else "", "")
  for (i in seq_len(nr)) { d <- if (identical(sc$side[i], "BUY")) 1 else -1; sd <- abs(sc$entry[i] - sc$stop[i]); td <- abs(sc$target[i] - sc$entry[i])
    if (!nzchar(k1[i]) || !is.finite(sd) || sd <= 0 || !is.finite(td)) { if (!nzchar(k1[i])) sc$evidence[i] <- "NO RECORD: no pattern behind this scenario, so nothing to measure"; next }
    x <- if (is.null(h) || !nrow(h)) integer(0) else h$i1[h$key == k1[i] & !is.na(h$dir) & h$dir == d]
    r <- cc_replay(ctx$o, ctx$h, ctx$l, ctx$c, ctx$a, unique(x), d, sd / a1, td / sd, spread, ctx$horizon, manage); e <- cc_edge(r$r, m); e$tgt <- if (nrow(r)) 100 * mean(r$how == "target") else NA_real_
    if (!is.null(tested) && NROW(tested)) { fam <- sub("_(long|short)$", "", k1[i])
      t <- tested[tested$setup == fam & abs(tested$k_atr / (sd / a1) - 1) <= 0.25 & abs(tested$rr / (td / sd) - 1) <= 0.25, , drop = FALSE]
      if (nrow(t)) { t <- t[order(t$saved_at, decreasing = TRUE), , drop = FALSE][1, ]; ps <- isTRUE(as.logical(t$passed))
        e <- list(n = t$cases, win_pct = t$win_pct, tgt = t$win_pct, mean = t$exp_r, lo = t$lo_r, ok = ps, code = if (ps) "PROVEN" else "FAILED",
                  verdict = sprintf("%s: long test of %s, %s per trade after the spread over %d cases, newest part %+.2f R over %d", if (ps) "PROVEN" else "NOT PROVEN", format(as.Date(t$tested_from), "%d/%m/%Y"), sprintf("%+.2f R", t$exp_r), as.integer(t$cases), t$check_r, as.integer(t$check_n)))
        sc$edge_from[i] <- "I. Edge Lab" } }
    sc$sim_n[i] <- as.integer(e$n); sc$sim_win[i] <- e$win_pct; sc$sim_tgt[i] <- e$tgt; sc$sim_exp_r[i] <- e$mean; sc$sim_lo[i] <- e$lo; sc$edge_ok[i] <- isTRUE(e$ok); sc$edge_code[i] <- e$code; sc$evidence[i] <- e$verdict }
  sc }

# ---- the no-edge test: the market's own candles with their direction decided by a coin ---------------------------------
# Same sizes of candle, gaps and wicks; no pattern can predict anything in it. Whatever passes here is a false alarm.
cc_noedge_series <- function(b, seed = 1L) {
  set.seed(seed); n <- nrow(b); pc <- c(b$open[1], utils::head(b$close, -1)); q <- cbind(b$open, b$high, b$low, b$close) / pc - 1
  k <- c(1L, sample(2:n, n - 1L, TRUE)); q <- q[k, , drop = FALSE]; s <- sample(c(1, -1), n, TRUE)
  hi <- ifelse(s > 0, q[, 2], -q[, 3]); lo <- ifelse(s > 0, q[, 3], -q[, 2]); cl <- b$open[1] * cumprod(1 + s * q[, 4]); p0 <- c(b$open[1], utils::head(cl, -1))
  data.frame(time = b$time, open = p0 * (1 + s * q[, 1]), high = p0 * (1 + hi), low = p0 * (1 + lo), close = cl, volume = if (is.null(b$volume)) NA_real_ else b$volume[k]) }

# scan each no-edge copy exactly as the desk does and count the copies on which the platform would have said "trade"
cc_noedge_test <- function(b, minutes = 15, settings = list(), spread = 0, copies = 20L, min_rrr = 1.5, scan_fn = cc_scan, scen_fn = cc_scenarios, progress = NULL, seed0 = 100L) {
  out <- lapply(seq_len(copies), function(s) { if (!is.null(progress)) progress(s / copies)
    x <- cc_noedge_series(b, seed0 + s); tryCatch({ sc <- scan_fn(x, minutes, settings); p <- utils::tail(x$close, 1); z <- scen_fn(sc, p - spread / 2, p + spread / 2, NA, min_rrr, 4)
      nw <- cc_edge_scenarios(z, sc, spread); cd <- sc$current_df; j <- match(vapply(strsplit(nw$keys, ","), function(v) if (length(v)) v[1] else "", ""), cd$key)
      old <- cc_evidence(abs(z$target - z$entry) / abs(z$entry - z$stop), cd$hist_win[j], cd$hist_n[j])
      data.frame(copy = s, scenarios = nrow(z), passed_now = sum(nw$edge_ok), passed_before = sum(old$proven %in% TRUE), stringsAsFactors = FALSE) }, error = function(e) NULL) })
  d <- do.call(rbind, out); if (is.null(d)) return(NULL)
  k <- sum(d$passed_now > 0); k0 <- sum(d$passed_before > 0); n <- nrow(d); w <- cc_wilson(100 * k / n, n)
  list(runs = d, copies = n, false_now = 100 * k / n, false_before = 100 * k0 / n, hi = w$hi, ok = 100 * k / n <= 5) }

# ---- I. Edge Lab: the long test of the two set-ups -------------------------------------------------------------------
# Settings (stop, reward:risk, stop management) are chosen on the OLDER prices only; the newest part is used once, to check.
cc_lab_setups <- c("Pivot Point Bounce" = "pivot_bounce", "Holy Grail" = "holy_grail")
cc_lab_grid <- expand.grid(k_atr = c(1, 1.5, 2), rr = c(1.5, 2, 3), manage = cc_manage_rules, stringsAsFactors = FALSE)
cc_lab_signals <- function(ctx) { occ <- c(tryCatch(cc_det_strategies(ctx), error = function(e) list()), tryCatch(cc_det_indicators(ctx), error = function(e) list()))
  if (!length(occ)) return(data.frame(key = character(0), i1 = integer(0), dir = numeric(0)))
  d <- data.frame(key = vapply(occ, function(o) o$key, ""), i1 = vapply(occ, function(o) as.integer(o$i1), 1L), dir = vapply(occ, function(o) as.numeric(o$dir %||% NA), 0), stringsAsFactors = FALSE)
  d$setup <- sub("_(long|short)$", "", d$key); d[d$setup %in% cc_lab_setups & !is.na(d$dir), , drop = FALSE] }
cc_lab_test <- function(b, minutes = 60, settings = list(), daily = NULL, spread = 0, check_days = 182, setups = cc_lab_setups, grid = cc_lab_grid, from_hm = NA, to_hm = NA, progress = NULL) {
  ctx <- cc_ctx(b, minutes, settings, daily); sig <- cc_lab_signals(ctx); cut <- max(b$time) - check_days * 86400; ic <- sum(b$time < cut)
  a <- cc_hm(from_hm); z <- cc_hm(to_hm); if (is.finite(a) && is.finite(z) && nrow(sig)) { t <- ctx$uk$hour[sig$i1] * 60 + ctx$uk$min[sig$i1]; sig <- sig[t >= a & t <= z, , drop = FALSE] }
  run <- function(g, s, lo, hi) { x <- s[s$i1 >= lo & s$i1 <= hi, , drop = FALSE]; cc_replay(ctx$o, ctx$h, ctx$l, ctx$c, ctx$a, x$i1, x$dir, g$k_atr, g$rr, spread, ctx$horizon, g$manage) }
  rows <- list(); cases <- list(); tried <- list()
  for (q in seq_along(setups)) { s <- sig[sig$setup == setups[[q]], , drop = FALSE]
    old <- lapply(seq_len(nrow(grid)), function(i) { if (!is.null(progress)) progress((q - 1 + i / nrow(grid)) / length(setups)); run(grid[i, ], s, 1, ic - ctx$horizon) })
    st <- data.frame(setup = setups[[q]], grid, n = vapply(old, nrow, 1L), exp_r = vapply(old, function(x) if (nrow(x)) mean(x$r) else NA_real_, 0), win_pct = vapply(old, function(x) if (nrow(x)) 100 * mean(x$r > 0) else NA_real_, 0), stringsAsFactors = FALSE)
    tried[[q]] <- st; ok <- which(st$n >= 30); if (!length(ok)) { rows[[q]] <- data.frame(setup = setups[[q]], k_atr = NA, rr = NA, manage = "", cases = nrow(s), exp_r = NA, win_pct = NA, lo_r = NA, check_n = 0L, check_r = NA, check_lo = NA, passed = FALSE, why = sprintf("Only %d signals before the check period: use a longer history.", nrow(s)), stringsAsFactors = FALSE); next }
    b1 <- ok[which.max(st$exp_r[ok] - 0.5 / sqrt(st$n[ok]))]; g <- grid[b1, ]; nw <- run(g, s, ic + 1L, ctx$n); al <- rbind(cbind(old[[b1]], part = rep("older prices (settings chosen here)", nrow(old[[b1]]))), cbind(nw, part = rep("newest prices (checked once)", nrow(nw))))
    al$time <- b$time[al$i1]; al$setup <- rep(setups[[q]], nrow(al)); cases[[q]] <- al
    e <- cc_edge(nw$r, m = length(setups), new_share = 0.3, min_n = 30L)       # the check part alone decides, shared between the set-ups tested
    n_all <- nrow(al); pass <- isTRUE(e$lo > 0) && n_all >= cc_edge_min_n && nrow(nw) >= 30
    why <- if (pass) "Positive on prices that played no part in choosing the settings, beyond what chance gives." else if (nrow(nw) < 30) sprintf("Only %d trades in the check period (30 needed).", nrow(nw)) else if (n_all < cc_edge_min_n) sprintf("Only %d trades in all (%d needed).", n_all, cc_edge_min_n) else if (isTRUE(e$mean <= 0)) "It lost money in the check period." else "Positive in the check period, but chance alone can give that."
    rows[[q]] <- data.frame(setup = setups[[q]], k_atr = g$k_atr, rr = g$rr, manage = g$manage, cases = n_all, exp_r = mean(al$r), win_pct = 100 * mean(al$r > 0), lo_r = if (is.finite(e$lo)) e$lo else NA_real_, check_n = nrow(nw), check_r = if (nrow(nw)) mean(nw$r) else NA_real_, check_lo = if (is.finite(e$lo)) e$lo else NA_real_, passed = pass, why = why, stringsAsFactors = FALSE) }
  ex <- list(); res <- do.call(rbind, rows)
  for (q in seq_len(nrow(res))) { if (!is.finite(res$k_atr[q])) next; s <- sig[sig$setup == res$setup[q], , drop = FALSE]
    for (m in cc_manage_rules) for (pt in c("older", "newest")) { g <- data.frame(k_atr = res$k_atr[q], rr = res$rr[q], manage = m, stringsAsFactors = FALSE)
      x <- if (pt == "older") run(g, s, 1, ic - ctx$horizon) else run(g, s, ic + 1L, ctx$n)
      ex[[length(ex) + 1]] <- cc_exit_row(x$r, x$best, res$setup[q], m, pt, res$rr[q]) } }
  list(result = res, cases = do.call(rbind, cases), tried = do.call(rbind, tried), exits = if (length(ex)) do.call(rbind, ex) else NULL, from = min(b$time), to = max(b$time), cut = cut, candles = nrow(b), spread = spread, minutes = minutes) }
# one line of the exit comparison: trades, average R, win %, and how often a trade that was +1 R ended at a loss
cc_exit_row <- function(r, best, setup, manage, part, rr = NA) { k <- is.finite(r); r <- r[k]; best <- best[k]; n <- length(r); up <- best >= 1
  data.frame(setup = setup, manage = manage, part = part, rr = rr, n = n, exp_r = if (n) mean(r) else NA_real_, win_pct = if (n) 100 * mean(r > 0) else NA_real_,
             total_r = sum(r), worst_run = if (n) cc_worst_run(r) else NA_real_, gave_back = if (any(up)) 100 * mean(r[up] <= 0) else NA_real_, stringsAsFactors = FALSE) }
cc_worst_run <- function(r) { cs <- cumsum(r); min(0, min(cs - cummax(c(0, cs))[-1], cs - cummax(cs))) }
# the rule to recommend: better than leaving the stop on BOTH parts, else keep it simple
cc_exit_pick <- function(ex, setup) { e <- ex[ex$setup == setup, , drop = FALSE]; if (!nrow(e)) return(NULL)
  w <- reshape(e[, c("manage", "part", "exp_r", "n")], idvar = "manage", timevar = "part", direction = "wide"); base <- w[w$manage == "none", , drop = FALSE]; if (!nrow(base)) return(NULL)
  w$better <- w$exp_r.older > base$exp_r.older & is.finite(w$exp_r.newest) & w$exp_r.newest > base$exp_r.newest & w$manage != "none"
  if (!any(w$better, na.rm = TRUE)) return(list(manage = "none", why = "No exit rule beat leaving the stop on both the older and the newest prices: keep it simple."))
  b <- w[which(w$better), , drop = FALSE]; b <- b[which.max(b$exp_r.older), , drop = FALSE]
  list(manage = b$manage, why = sprintf("'%s' beat leaving the stop on the older prices (%+.2f R against %+.2f) and on the newest (%+.2f against %+.2f).", cc_manage_label[[b$manage]], b$exp_r.older, base$exp_r.older, b$exp_r.newest, base$exp_r.newest)) }

# ---- your own closed trades, replayed with each exit rule ---------------------------------------------------------------
# bars after the real entry (time, open, high, low, close in the trade's prices); the entry, the INITIAL stop and the target
# are the trade's own. spread is taken from the bars' prices being mid (half on each side), as in the long test.
cc_replay_trade <- function(bars, entry_ts, entry, stop, target, direction, manage = "none", spread = 0, max_bars = 400L) {
  d <- if (toupper(direction) %in% c("BUY", "B")) 1 else -1; risk <- d * (entry - stop); if (!isTRUE(is.finite(risk) && risk > 0) || is.null(bars) || !nrow(bars)) return(NULL)
  rr <- d * (target - entry) / risk; if (!isTRUE(is.finite(rr) && rr > 0)) rr <- 99
  b <- bars[bars$time > entry_ts, , drop = FALSE]; b <- utils::head(b[order(b$time), , drop = FALSE], max_bars); if (nrow(b) < 2) return(NULL)
  sp <- if (is.finite(spread) && spread > 0) spread / 2 else 0
  fav <- (if (d > 0) b$high - sp - entry else entry - b$low - sp) / risk; adv <- (if (d > 0) b$low - sp - entry else entry - b$high - sp) / risk
  cl <- (d * (b$close - entry) - sp) / risk; op <- (d * (b$open - entry) - sp) / risk
  p <- cc_path(fav, adv, cl, op, rr, manage); p$exit_ts <- b$time[p$x]; p$rr <- rr; p }

# ---- open as two half deals when the exit rule takes half at +1 R (Capital.com cannot close part of a position) ----------
cc_split_parts <- function(direction, size, entry, stop, target, step = NA, min_size = NA, d = 4, at = 1) {
  one <- list(list(size = size, target = target, label = "")); if (!is.finite(size) || !is.finite(entry) || !is.finite(stop)) return(one)
  s <- if (toupper(direction) %in% c("BUY", "B")) 1 else -1; risk <- s * (entry - stop); if (!isTRUE(risk > 0)) return(one)
  t1 <- round(entry + s * at * risk, d); if (is.finite(target) && s * (target - t1) <= 0) return(one)
  h1 <- cc_size_step(size / 2, step, min_size); if (!is.finite(h1)) return(one); h2 <- round(size - h1, 8); if (!is.finite(h2) || h2 <= 0 || (isTRUE(is.finite(min_size)) && h2 < min_size)) return(one)
  list(list(size = h1, target = t1, label = sprintf("half 1 of 2 (target at +%g R)", at)), list(size = h2, target = target, label = "half 2 of 2 (full target)")) }
cc_manage_label <- c(none = "leave the stop where it is", be = "stop to the entry at +1 R", trail = "stop 1 R behind the best price after +1 R",
  half_be = "take half at +1 R, stop to the entry on the rest", half_trail = "take half at +1 R, the rest trails 1 R behind the best price")

# scenario built from a rule that passed the long test, when that set-up is alive now: its exact stop and target
cc_tested_scenarios <- function(scan, tested, bid, offer, d = 5, max_ago = 3, min_stop_distance = NA) {
  if (is.null(tested) || !NROW(tested) || is.null(scan)) return(NULL); cd <- scan$current_df; if (is.null(cd) || !NROW(cd)) return(NULL)
  t <- tested[order(tested$saved_at, decreasing = TRUE), , drop = FALSE]; t <- t[!duplicated(t$setup), , drop = FALSE]; t <- t[as.logical(t$passed) %in% TRUE, , drop = FALSE]; if (!nrow(t)) return(NULL)
  a <- scan$ctx$a[scan$n]; out <- list()
  for (i in seq_len(nrow(t))) for (dir in c(1, -1)) { key <- paste0(t$setup[i], if (dir > 0) "_long" else "_short"); j <- match(key, cd$key); if (is.na(j) || cd$candles_ago[j] > max_ago) next
    px <- if (dir > 0) offer else bid; rk <- t$k_atr[i] * a; if (is.finite(min_stop_distance) && rk < min_stop_distance) next
    out[[length(out) + 1]] <- data.frame(id = paste(if (dir > 0) "BUY" else "SELL", "TESTED", names(cc_lab_setups)[match(t$setup[i], cc_lab_setups)]), side = if (dir > 0) "BUY" else "SELL", type = "MARKET", entry = px,
      stop = px - dir * rk, target = px + dir * rk * t$rr[i] * (1 + 1e-6), note = sprintf("Rule that passed the long test: stop %.1f ATR, reward:risk %.1f, %s", t$k_atr[i], t$rr[i], cc_manage_label[[t$manage[i]]]), basis = cd$label[j], keys = key, stringsAsFactors = FALSE) }
  if (length(out)) do.call(rbind, out) else NULL }

# ---- size from risk ---------------------------------------------------------------------------------------------------
# rounded DOWN to the market's step, so rounding never adds risk; NA when the smallest deal already risks more than allowed
cc_size_step <- function(x, step = NA, min_size = NA) { if (!is.finite(x) || x <= 0) return(NA_real_)
  st <- if (isTRUE(is.finite(step) && step > 0)) step else if (x >= 10) 1 else if (x >= 1) 0.1 else 0.01
  v <- round(floor(x / st + 1e-9) * st, 8); if (isTRUE(is.finite(min_size)) && v < min_size) NA_real_ else if (v <= 0) NA_real_ else v }

# ---- a normal day? ------------------------------------------------------------------------------------------------------
# today's range so far against the usual full-day range, and the last candle against the ATR
cc_day_shock <- function(ctx, day_x = 1.6, bar_x = 3) { n <- ctx$n; dy <- format(ctx$b$time, "%Y-%m-%d", tz = "Europe/London")
  hi <- tapply(ctx$h, dy, max); lo <- tapply(ctx$l, dy, min); cnt <- table(dy); r <- hi - lo; nm <- names(r); today <- dy[n]; pr <- r[nm != today & cnt[nm] >= 0.5 * stats::median(cnt)]; pr <- utils::tail(pr, 20)
  if (length(pr) < 5) return(list(ok = NA, x = NA_real_, bar = NA_real_, text = "fewer than 5 earlier days on the chart"))
  x <- as.numeric(r[today] / stats::median(pr)); w <- max(1, n - 3):n; bar <- max((ctx$h[w] - ctx$l[w]) / ctx$a[pmax(1, w - 1)]); ok <- x <= day_x && bar <= bar_x
  list(ok = ok, x = x, bar = bar, text = sprintf("today's range is %.1f times the usual day; largest of the last 4 candles %.1f ATR%s", x, bar, if (ok) "" else ": a shock day, levels and stops do not hold, stand aside")) }

# ---- trade manager --------------------------------------------------------------------------------------------------------
# open trade now, in R of the INITIAL risk, and what the rule chosen in Setup asks for
cc_manage_now <- function(direction, entry, stop_initial, stop_now, target, price, rule = "be", best = NA_real_, hours = NA_real_, plan_hours = NA_real_, spread = 0, d = 4) {
  s <- if (toupper(direction) %in% c("BUY", "B")) 1 else -1; risk <- s * (entry - stop_initial); if (!isTRUE(is.finite(risk) && risk > 0) || !is.finite(price)) return(list(r = NA_real_, level = "unknown", text = "The initial stop is not recorded: the result in R cannot be worked out.", new_stop = NA_real_))
  r <- s * (price - entry) / risk; if (abs(r) < 0.05) r <- 0; best_r <- max(r, if (is.finite(best)) s * (best - entry) / risk else r); want <- NA_real_
  lab_rule <- rule; rule <- sub("^half_", "", rule)
  if (best_r >= 1 && rule %in% c("be", "trail")) want <- entry + s * risk * (if (rule == "trail") max(0, best_r - 1) else 0)
  if (is.finite(want)) { want <- round(want, d); if (is.finite(stop_now) && s * (want - stop_now) <= 10^-d / 2) want <- NA_real_                # already there or better
    else if (s * (price - want) <= 0) want <- NA_real_ }                                                                                          # price is back beyond it: cannot be placed
  late <- isTRUE(is.finite(hours) && is.finite(plan_hours) && hours > plan_hours)
  lv <- if (is.finite(want)) "act" else if (late) "late" else if (r >= 1) "good" else if (r <= -0.7) "near stop" else "hold"
  list(r = r, best_r = best_r, level = lv, new_stop = want, late = late, text = switch(lv,
    act = sprintf("%+.1f R now (best %+.1f R). Your rule: %s. Move the stop to %s.", r, best_r, cc_manage_label[[lab_rule]], format(want)),
    late = sprintf("%+.1f R now. Open %.1f h, your plan was %.1f h: decide whether the reason for the trade still holds.", r, hours, plan_hours),
    good = sprintf("%+.1f R now. %s", r, if (rule == "none") "Your rule is to leave the stop." else "The stop is already where your rule wants it."),
    `near stop` = sprintf("%+.1f R now: close to the stop. Do not widen it.", r), sprintf("%+.1f R now: nothing to do.", r))) }

# ---- loss limits over the week and since the test started ---------------------------------------------------------------
cc_period_pnl <- function(t, now = Sys.time(), test_from = NULL) { if (is.null(t) || !NROW(t)) return(list(week = 0, test = 0, n_test = 0L))
  t <- t[t$status %in% "CLOSED" & !is.na(t$exit_ts), , drop = FALSE]; pl <- ifelse(is.finite(t$pnl_account_booked), t$pnl_account_booked, t$pnl_account_est)
  d <- as.Date(format(t$exit_ts, "%Y-%m-%d", tz = "Europe/London")); td <- as.Date(format(now, "%Y-%m-%d", tz = "Europe/London")); mon <- td - (as.integer(format(td, "%u")) - 1L)
  k <- if (is.null(test_from) || is.na(test_from)) rep(FALSE, nrow(t)) else !is.na(t$placed_ts) & t$placed_ts >= test_from
  list(week = sum(pl[d >= mon], na.rm = TRUE), test = sum(pl[k], na.rm = TRUE), n_test = sum(k)) }

# rules of the performance review, in force until the user saves a choice in Setup (setting key -> value)
cc_warn_default <- c("wkbias", "volreg", "volconf", "frozen")
cc_strict_rules <- c(rec_s_risk = "0.25", rec_s_cap = "1", rec_s_pl_anyhours = "FALSE", rec_s_pl_from = "07:00", rec_s_pl_to = "20:00", rec_s_pl_maxloss = "0.75", rec_s_pl_maxweek = "1.5", rec_s_pl_maxtot = "5", rec_s_pl_stopatr = "1", rec_s_pl_spread = "10", rec_s_pl_shock = "1.6", rec_s_mgr = "be",
                     rec_s_pm_edge = "block", rec_s_pm_spread = "block", rec_s_pm_shock = "block", rec_s_pm_frozen = "warn", rec_s_pm_ms = "block", rec_s_pm_sizecons = "block", rec_s_pm_stopatr = "block", rec_s_pm_session = "block", rec_s_pm_news = "block")
cc_strict_text <- c(rec_s_risk = "Risk per trade", rec_s_cap = "Open-risk cap", rec_s_pl_anyhours = "Trade at any hour", rec_s_pl_from = "Session from", rec_s_pl_to = "Session to", rec_s_pl_maxloss = "Daily loss limit", rec_s_pl_maxweek = "Weekly loss limit", rec_s_pl_maxtot = "Total loss limit of the test", rec_s_pl_stopatr = "Stop at least (x ATR)",
                    rec_s_pl_spread = "Spread at most (% of the stop)", rec_s_pl_shock = "Shock day above (x usual)", rec_s_mgr = "Trade manager", rec_s_pm_edge = "Rule: expected result proven", rec_s_pm_spread = "Rule: spread", rec_s_pm_shock = "Rule: shock day", rec_s_pm_frozen = "Rule: frozen rules", rec_s_pm_ms = "Rule: Morning Sheet says no trade",
                    rec_s_pm_sizecons = "Rule: risk in line with the plan", rec_s_pm_stopatr = "Rule: stop far enough", rec_s_pm_session = "Rule: session hours", rec_s_pm_news = "Rule: high-impact news")

# ---- frozen rules: a short code of every setting that changes which trades are taken ---------------------------------------
cc_rules_ids <- c("s_risk", "s_cap", "s_minrrr", "s_adx_t", "s_adx_r", "s_hold", "s_hist_days", "s_pl_markets", "s_pl_from", "s_pl_to", "s_pl_anyhours", "s_pl_maxday", "s_pl_maxloss", "s_pl_maxweek", "s_pl_maxtot", "s_pl_ctr", "s_pl_news", "s_pl_setups", "s_pl_lossrow",
                  "s_pl_filt_atr", "s_pl_filt_n", "s_pl_stopatr", "s_pl_stopatr_max", "s_pl_spread", "s_pl_shock", "s_mgr")
cc_rules_version <- function(x) { x <- x[order(names(x))]; s <- paste(names(x), vapply(x, function(v) if (is.null(v) || !length(v)) "" else paste(format(v, trim = TRUE), collapse = ","), ""), sep = "=", collapse = "|"); paste0("R", toupper(substr(digest::digest(s, algo = "md5", serialize = FALSE), 1, 6))) }
cc_rules_diff <- function(a, b) { k <- union(names(a), names(b)); f <- function(v) if (is.null(v) || !length(v)) "" else paste(format(v, trim = TRUE), collapse = ","); k[vapply(k, function(i) !identical(f(a[[i]]), f(b[[i]])), TRUE)] }

# ---- the demo test: results so far under one frozen set of rules ------------------------------------------------------------
cc_r_multiple <- function(t) { pl <- ifelse(is.finite(t$pnl_account_booked), t$pnl_account_booked, t$pnl_account_est); ifelse(is.finite(pl) & is.finite(t$risk_account) & t$risk_account > 0, pl / t$risk_account, NA_real_) }
cc_test_progress <- function(r, need = 100L, reps = 2000L, seed = 7L) { r <- r[is.finite(r)]; n <- length(r); if (!n) return(list(n = 0L, need = need, mean = NA_real_, lo = NA_real_, hi = NA_real_, state = "START", text = "No finished trade under the frozen rules yet."))
  set.seed(seed); bs <- if (n >= 5) replicate(reps, mean(sample(r, n, TRUE))) else rep(NA_real_, 2); lo <- if (n >= 5) unname(stats::quantile(bs, 0.025)) else NA_real_; hi <- if (n >= 5) unname(stats::quantile(bs, 0.975)) else NA_real_
  st <- if (n < need) (if (isTRUE(hi < 0)) "STOP" else "CONTINUE") else if (isTRUE(lo > 0)) "PASS" else if (isTRUE(mean(r) <= 0)) "STOP" else "NOT YET"
  list(n = n, need = need, mean = mean(r), lo = lo, hi = hi, total = sum(r), win_pct = 100 * mean(r > 0), state = st,
    text = switch(st, CONTINUE = sprintf("%d of %d trades done. Keep the rules as they are; this is too early to judge.", n, need), STOP = "The rules lose money: stop the test, change one thing, start again from zero.",
      PASS = "Above zero beyond chance over the whole test. The next step is the same rules with small real risk, not a bigger size.", "Positive but chance can give this result: continue with the same rules.")) }

# ---- records: entries, exits and results must come from the broker and agree with each other --------------------------------
cc_record_audit <- function(t) { if (is.null(t) || !NROW(t)) return(NULL); t <- t[!(t$status %in% c("DUPLICATE", "REJECTED", "CANCELLED", "EXPIRED")), , drop = FALSE]; if (!nrow(t)) return(NULL)
  pl <- ifelse(is.finite(t$pnl_account_booked), t$pnl_account_booked, t$pnl_account_est); d <- ifelse(toupper(t$direction) %in% c("BUY", "B"), 1, -1); cl <- t$status %in% "CLOSED"; mv <- d * (t$exit_level - t$entry_level); out <- list()
  ig <- if (is.null(t$source)) rep(FALSE, nrow(t)) else t$source %in% "IG"
  add <- function(k, what, fix) if (any(k %in% TRUE)) out[[length(out) + 1]] <<- data.frame(Trade = t$trade_id[k %in% TRUE], Broker = ifelse(ig, "IG", "Capital.com")[k %in% TRUE], Market = t$epic[k %in% TRUE], Problem = what, `How to put it right` = if (length(fix) > 1) fix[k %in% TRUE] else fix, check.names = FALSE, stringsAsFactors = FALSE)
  syn <- ifelse(ig, "IG trade: import IG's CSV export (6. Statistics) or type it in the IG trade record from IG's statement.", "Press Sync in C. Review the trade: the broker's history fills it in.")
  add(!is.finite(t$entry_level), "Entry price missing", syn); add(cl & is.na(t$exit_ts), "Closing time missing", syn); add(cl & !(is.finite(t$exit_level) & t$exit_level > 0), "Exit price missing", syn)
  add(cl & !is.finite(pl), "Result missing", syn); add(cl & is.finite(t$pnl_account_est) & !is.finite(t$pnl_account_booked), "Result is an estimate, not the amount booked by the broker", syn)
  add(!is.finite(t$stop_initial), "Opening stop missing: the result in R cannot be worked out", ifelse(ig, "Type the opening stop in the IG trade record (from the IG deal ticket or your Trade Sheet).", "Write the opening stop from the deal ticket.")); add(!(is.finite(t$risk_account) & t$risk_account > 0), "Money at risk missing", "It is worked out from the entry, the opening stop and the size: check those three.")
  add(cl & is.finite(mv) & is.finite(pl) & sign(mv) * sign(pl) < 0 & abs(pl) > 0.5, "Price moved one way, the result says the other", "Check the direction, entry and exit against the broker's statement.")
  add(cl & !is.na(t$entry_ts) & !is.na(t$exit_ts) & t$exit_ts < t$entry_ts, "Closed before it was opened", "One of the two times is wrong: check the broker's statement.")
  add(is.finite(t$stop_initial) & is.finite(t$entry_level) & d * (t$entry_level - t$stop_initial) <= 0, "The opening stop is on the wrong side of the entry", "Check the direction and the stop.")
  if (length(out)) do.call(rbind, out) else NULL }

# ---- one-look verdict --------------------------------------------------------------------------------------------------------
# sc = the scenarios (after plan check). GO only when one passes everything; else NO TRADE with the reasons that block most
cc_verdict <- function(sc, age_min = 0, connected = TRUE, max_age = 5) {
  if (is.null(sc) || !NROW(sc)) return(list(state = "READY", title = "Press Analyse to get a verdict", k = NA_integer_, reasons = character(0)))
  bl <- as.logical(sc$blocked) %in% TRUE; s <- suppressWarnings(as.numeric(sc$score %||% rep(NA, nrow(sc)))); s[!is.finite(s)] <- -1; o <- order(bl, -s); k <- o[1]
  pl <- as.character(sc$plan %||% rep("", nrow(sc))); br <- lapply(pl, function(x) if (grepl("^BREAKS: ", x)) trimws(strsplit(sub(" \\| WARN.*$", "", sub("^BREAKS: ", "", x)), ";", fixed = TRUE)[[1]]) else character(0))
  chk <- as.character(sc$checks %||% rep("", nrow(sc))); if (all(bl)) { rs <- gsub("[ *]+$", "", unique(br[[k]])); if (!length(rs)) rs <- chk[k][nzchar(chk[k])]
    return(list(state = "NO TRADE", title = "No trade now", k = k, reasons = utils::head(rs, 5))) }
  if (isTRUE(age_min > max_age)) return(list(state = "OLD", title = sprintf("Prices are %d minutes old: refresh before deciding", as.integer(age_min)), k = k, reasons = character(0)))
  list(state = "GO", title = sprintf("%s: passes every rule", sc$id[k]), k = k, reasons = character(0)) }
