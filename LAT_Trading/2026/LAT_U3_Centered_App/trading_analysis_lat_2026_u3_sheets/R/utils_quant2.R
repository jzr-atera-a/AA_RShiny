# R/utils_quant2.R - 26 Dec 2026 (1.19.0): Quant Research engines, part 2.
# Macro & News Lab (release reactions, news sentiment), your own trades (Monte Carlo, attribution, hours), portfolio
# construction (hierarchical risk parity, Black-Litterman, frontier, risk factors), Market Tools additions (four hedge
# methods, drawdown episodes, distributions, moving averages, futures at expiry, sessions, EIA stocks, supply events) and
# the H tab's validation checks (purged cross-validation, shuffled importance, accuracy against training time, retraining).

`%||%` <- function(a, b) if (is.null(a)) b else a

# ---- one BigQuery table for every Quant Research run (append-only) ---------------------------------------------------
if (exists("cc_tables")) cc_tables$quant_runs <- list(table = "cc_quant_runs", key = "run_id",
  cols = c(run_id = "STRING", saved_at = "TIMESTAMP", page = "STRING", analysis = "STRING", source = "STRING", markets = "STRING", period_from = "DATE", period_to = "DATE",
           settings_json = "STRING", summary_json = "STRING", best = "STRING", best_sharpe = "FLOAT64", p_value = "FLOAT64", verdict = "STRING", note = "STRING"))
qr_run_row <- function(page, analysis, source, markets, from = NA, to = NA, settings = list(), summary = NULL, best = NA, sharpe = NA, p = NA, verdict = NA, note = "") {
  j <- function(x) as.character(jsonlite::toJSON(x, auto_unbox = TRUE, digits = 6, null = "null", na = "null", force = TRUE))
  data.frame(run_id = cc_id("QR"), page = page, analysis = analysis, source = source, markets = paste(markets, collapse = ", "), period_from = as.Date(from), period_to = as.Date(to),
             settings_json = j(settings), summary_json = substr(j(summary), 1, 90000), best = as.character(best), best_sharpe = as.numeric(sharpe), p_value = as.numeric(p),
             verdict = as.character(verdict), note = note, stringsAsFactors = FALSE) }
qr_best_row <- function(e) { if (is.null(e) || !nrow(e)) return(list(best = NA, sharpe = NA, p = NA, verdict = "Nothing tested")); i <- which.max(e$sharpe)
  list(best = e$strategy[i], sharpe = e$sharpe[i], p = e$p_value[i], verdict = if (any(e$verdict == "Supported")) "Supported" else "Not supported") }

# ---- 1. macro release reactions -------------------------------------------------------------------------------------
# FRED (free key, the app already reads FRED_API_KEY): release dates, the value released, and a naive expectation (the
# average of the last 12 releases) because FRED keeps no consensus forecasts. A CSV with real forecasts can replace it.
QR_FRED <- list(NFP = list(release = 50, series = "PAYEMS", tf = "diff", label = "US jobs (non-farm payrolls, change, thousands)"),
                CPI = list(release = 10, series = "CPIAUCSL", tf = "pct", label = "US CPI (month on month, %)"),
                RETAIL = list(release = 9, series = "RSAFS", tf = "pct", label = "US retail sales (month on month, %)"),
                FED = list(release = NA, series = "DFEDTARU", tf = "change", label = "Fed rate decision (changes only, %)"))
qr_fred_json <- function(path, params, key, fetch_text = tr_http_text) { if (!nzchar(key %||% "")) stop("No FRED key: add FRED_API_KEY (free at fred.stlouisfed.org).")
  q <- paste(sprintf("%s=%s", names(params), vapply(params, function(v) utils::URLencode(as.character(v), reserved = TRUE), "")), collapse = "&")
  jsonlite::fromJSON(fetch_text(sprintf("https://api.stlouisfed.org/fred/%s?%s&api_key=%s&file_type=json", path, q, key))) }
qr_fred_events <- function(which = c("NFP", "CPI"), key = Sys.getenv("FRED_API_KEY"), from = "2015-01-01", fetch_text = tr_http_text) {
  out <- lapply(which, function(w) { s <- QR_FRED[[w]]; o <- qr_fred_json("series/observations", list(series_id = s$series, observation_start = "2012-01-01"), key, fetch_text)$observations
    v <- suppressWarnings(as.numeric(o$value)); d <- as.Date(o$date); ok <- is.finite(v); v <- v[ok]; d <- d[ok]
    if (s$tf == "change") { ch <- c(0, diff(v)); k <- which(ch != 0); return(data.frame(date = d[k], event = w, actual = ch[k], forecast = 0, stringsAsFactors = FALSE)) }
    val <- if (s$tf == "diff") c(NA, diff(v)) else c(NA, 100 * diff(v) / utils::head(v, -1))
    rd <- as.Date(qr_fred_json("release/dates", list(release_id = s$release, include_release_dates_with_no_data = "false", sort_order = "asc", limit = 10000), key, fetch_text)$release_dates$date)
    rd <- rd[rd >= as.Date(from) & rd <= Sys.Date()]
    ref <- as.Date(format(as.Date(format(rd, "%Y-%m-01")) - 1, "%Y-%m-01"))   # these monthly figures describe the month before the release
    data.frame(date = rd, event = w, actual = val[match(ref, d)], forecast = NA_real_, stringsAsFactors = FALSE) })
  e <- do.call(rbind, out); e <- e[is.finite(e$actual) & e$date >= as.Date(from), , drop = FALSE]; qr_expect(e) }
# without a key: the US jobs report is usually the first Friday of the month (no values, so only the size of the move)
qr_first_fridays <- function(from = as.Date("2015-01-01"), to = Sys.Date()) { m <- seq(as.Date(format(as.Date(from), "%Y-%m-01")), as.Date(to), by = "month")
  d <- vapply(m, function(x) { z <- x + 0:6; as.numeric(z[format(z, "%u") == "5"][1]) }, 0); data.frame(date = as.Date(d, origin = "1970-01-01"), event = "NFP (first Friday)", actual = NA_real_, forecast = NA_real_, stringsAsFactors = FALSE) }
qr_events_parse <- function(txt) { d <- tryCatch(utils::read.csv(text = txt, stringsAsFactors = FALSE, strip.white = TRUE), error = function(e) NULL); if (is.null(d) || !nrow(d)) stop("Paste lines of: date,event,actual,forecast")
  names(d) <- tolower(names(d)); if (!all(c("date", "event") %in% names(d))) stop("The first line must be: date,event,actual,forecast")
  e <- data.frame(date = as.Date(d$date), event = as.character(d$event), actual = suppressWarnings(as.numeric(d$actual %||% NA)), forecast = suppressWarnings(as.numeric(d$forecast %||% NA)), stringsAsFactors = FALSE)
  qr_expect(e[!is.na(e$date), , drop = FALSE]) }
qr_expect <- function(e) { e <- e[order(e$event, e$date), , drop = FALSE]; e$expected_from <- ifelse(is.finite(e$forecast), "forecast", NA)
  for (k in unique(e$event)) { i <- which(e$event == k); a <- e$actual[i]; nx <- vapply(seq_along(i), function(j) if (j < 4) NA_real_ else mean(a[max(1, j - 12):(j - 1)], na.rm = TRUE), 0)
    f <- e$forecast[i]; miss <- !is.finite(f) & is.finite(nx); f[miss] <- nx[miss]; e$forecast[i] <- f; e$expected_from[i][miss] <- "average of the last 12" }
  e$surprise <- e$actual - e$forecast; e$type <- ifelse(!is.finite(e$surprise), "No value", ifelse(e$surprise > 0, "Above expected", ifelse(e$surprise < 0, "Below expected", "As expected"))); rownames(e) <- NULL; e }
# each market's close-to-close move on the release day (US releases come before the close), against a normal day, and the
# drift over the next five days
qr_reaction <- function(events, A, drift = 5L) { if (is.null(events$type)) events <- qr_expect(events); R <- rbind(NA, diff(log(A$m))); dates <- A$date; ev_idx <- findInterval(as.numeric(events$date) - 0.5, as.numeric(dates)) + 1L
  ok <- ev_idx >= 2 & ev_idx <= length(dates) - drift; events <- events[ok, , drop = FALSE]; ev_idx <- ev_idx[ok]; if (!nrow(events)) return(NULL)
  rows <- list(); det <- list()
  for (s in colnames(R)) { r <- R[, s]; normal <- stats::median(abs(r[-unique(ev_idx)]), na.rm = TRUE)
    for (k in unique(events$event)) { j <- which(events$event == k); i <- ev_idx[j]; day <- r[i]; post <- vapply(i, function(t) sum(r[(t + 1):(t + drift)], na.rm = TRUE), 0); ty <- events$type[j]
      up <- ty == "Above expected"; dn <- ty == "Below expected"; tt <- if (sum(up) > 2 && sum(dn) > 2) tryCatch(stats::t.test(day[up], day[dn])$p.value, error = function(e) NA_real_) else NA_real_
      rows[[length(rows) + 1]] <- data.frame(market = s, event = k, releases = length(i), move_pct = 100 * mean(abs(day), na.rm = TRUE), normal_day_pct = 100 * normal, times_normal = mean(abs(day), na.rm = TRUE) / normal,
        above_mean_pct = if (any(up)) 100 * mean(day[up], na.rm = TRUE) else NA_real_, below_mean_pct = if (any(dn)) 100 * mean(day[dn], na.rm = TRUE) else NA_real_, p_above_vs_below = tt,
        drift5_above_pct = if (any(up)) 100 * mean(post[up], na.rm = TRUE) else NA_real_, drift5_below_pct = if (any(dn)) 100 * mean(post[dn], na.rm = TRUE) else NA_real_, stringsAsFactors = FALSE)
      det[[length(det) + 1]] <- data.frame(market = s, event = k, date = dates[i], surprise = events$surprise[j], type = ty, day_pct = 100 * day, next5_pct = 100 * post, stringsAsFactors = FALSE) } }
  list(summary = do.call(rbind, rows), detail = do.call(rbind, det)) }
qr_reaction_line <- function(sm, market) { x <- sm[sm$market == market, , drop = FALSE]; if (!nrow(x)) return(NULL)
  paste(sprintf("%s: on %s days it moved %.2f%% on average (%.1fx a normal day)%s", market, x$event, x$move_pct, x$times_normal,
    ifelse(is.finite(x$above_mean_pct) & is.finite(x$below_mean_pct), sprintf("; above expected %+.2f%%, below %+.2f%%", x$above_mean_pct, x$below_mean_pct), "")), collapse = ". ") }

# ---- 2. news sentiment -----------------------------------------------------------------------------------------------
# A short finance word list written for this app (in the spirit of Loughran & McDonald 2011, not their list).
QR_POS <- c("beat", "beats", "surge", "surges", "rally", "rallies", "gain", "gains", "rise", "rises", "rising", "record", "strong", "stronger", "growth", "upgrade", "upgrades", "optimism", "optimistic",
  "recover", "recovery", "rebound", "boost", "boosts", "bullish", "higher", "jump", "jumps", "expand", "expands", "expansion", "profit", "profits", "improve", "improves", "improved", "solid", "robust",
  "outperform", "eases", "easing", "cut", "cuts", "stimulus", "deal", "agreement", "approve", "approved", "support", "supports", "tight", "deficit", "shortage", "outage")
QR_NEG <- c("miss", "misses", "fall", "falls", "falling", "drop", "drops", "plunge", "plunges", "slump", "slumps", "weak", "weaker", "decline", "declines", "downgrade", "downgrades", "fear", "fears",
  "concern", "concerns", "risk", "risks", "recession", "slowdown", "loss", "losses", "lower", "sell-off", "selloff", "crash", "crisis", "default", "bearish", "worse", "worst", "hike", "hikes",
  "tariff", "tariffs", "sanction", "sanctions", "war", "attack", "strike", "glut", "surplus", "oversupply", "inflation", "uncertainty", "volatile", "volatility", "warn", "warns", "warning")
qr_tokens <- function(x) { x <- tolower(gsub("[^A-Za-z' -]", " ", x)); lapply(strsplit(x, "\\s+"), function(w) w[nzchar(w) & nchar(w) > 1]) }
qr_sent_score <- function(texts) { tk <- qr_tokens(texts); vapply(tk, function(w) { neg <- c(FALSE, utils::head(w, -1) %in% c("not", "no", "never", "without")); p <- w %in% QR_POS; n <- w %in% QR_NEG
  pp <- sum(p & !neg) + sum(n & neg); nn <- sum(n & !neg) + sum(p & neg); (pp - nn) / (pp + nn + 1) }, 0) }
qr_tfidf_top <- function(texts, n = 25L) { tk <- qr_tokens(texts); stop_w <- c("the", "and", "for", "with", "that", "this", "from", "are", "was", "its", "has", "have", "will", "but", "into", "after", "over", "as", "on", "of", "to", "in", "at", "by", "be", "is", "it", "an", "or")
  tk <- lapply(tk, function(w) w[!w %in% stop_w]); df <- table(unlist(lapply(tk, unique))); tf <- table(unlist(tk)); s <- as.numeric(tf[names(df)]) * log(length(tk) / as.numeric(df))
  d <- data.frame(word = names(df), count = as.integer(tf[names(df)]), docs = as.integer(df), tfidf = s, stringsAsFactors = FALSE); d$tone <- ifelse(d$word %in% QR_POS, "positive", ifelse(d$word %in% QR_NEG, "negative", "")); utils::head(d[order(-d$tfidf), ], n) }
qr_nb_train <- function(texts, y, alpha = 1) { tk <- qr_tokens(texts); voc <- unique(unlist(tk)); cl <- sort(unique(y))
  lp <- lapply(cl, function(k) { c <- table(factor(unlist(tk[y == k]), levels = voc)); log((as.numeric(c) + alpha) / (sum(c) + alpha * length(voc))) }); names(lp) <- cl
  list(voc = voc, lp = lp, prior = log(as.numeric(table(factor(y, levels = cl))) / length(y)), classes = cl) }
qr_nb_predict <- function(m, texts) { tk <- qr_tokens(texts); vapply(tk, function(w) { i <- match(w, m$voc); i <- i[!is.na(i)]; s <- vapply(seq_along(m$classes), function(k) m$prior[k] + sum(m$lp[[k]][i]), 0); m$classes[which.max(s)] }, m$classes[1]) }
qr_headlines_parse <- function(txt) { l <- trimws(strsplit(txt %||% "", "\n")[[1]]); l <- l[nzchar(l)]; if (!length(l)) return(NULL)
  p <- regmatches(l, regexec("^(\\d{4}-\\d{2}-\\d{2})(?:[ T](\\d{1,2}:\\d{2}))?\\s*[|;,]\\s*(.+)$", l, perl = TRUE)); ok <- lengths(p) == 4; if (!any(ok)) return(NULL)
  d <- data.frame(date = as.Date(vapply(p[ok], `[`, "", 2)), time = vapply(p[ok], `[`, "", 3), text = vapply(p[ok], `[`, "", 4), stringsAsFactors = FALSE)
  d$hour <- suppressWarnings(as.integer(sub(":.*", "", d$time))); d }
# headlines from the A2 research the app already holds (any table with a date and a text column)
qr_headlines_from <- function(x) { if (is.null(x)) return(NULL); L <- if (is.data.frame(x)) list(x) else Filter(is.data.frame, if (is.list(x)) x else list())
  if (!length(L) && is.list(x)) L <- Filter(is.data.frame, unlist(x, recursive = FALSE))
  rows <- lapply(L, function(d) { nm <- tolower(names(d)); di <- which(nm %in% c("date", "day", "event_date", "news_date"))[1]; ti <- which(nm %in% c("headline", "text", "news", "summary", "what_happened", "event", "story"))[1]
    if (is.na(di) || is.na(ti)) return(NULL); dd <- suppressWarnings(as.Date(as.character(d[[di]]))); data.frame(date = dd, time = "", text = as.character(d[[ti]]), hour = NA_integer_, stringsAsFactors = FALSE) })
  d <- do.call(rbind, Filter(Negate(is.null), rows)); if (is.null(d)) return(NULL); d[!is.na(d$date) & nzchar(d$text), , drop = FALSE] }
# does the tone (or a naive Bayes classifier trained on the first 70%) predict the market's next-day direction?
qr_sent_eval <- function(h, A, market) { R <- c(NA, diff(log(A$m[, market]))); i <- findInterval(as.numeric(h$date), as.numeric(A$date)) + 1L; i[i > length(R)] <- NA
  y <- ifelse(is.finite(R[i]), ifelse(R[i] > 0, "up", "down"), NA); h$next_day <- y; h$score <- qr_sent_score(h$text); ok <- !is.na(y); h <- h[ok, , drop = FALSE]; n <- nrow(h)
  if (n < 30) return(list(data = h, note = sprintf("%d headlines with a next-day price: at least 30 are needed.", n)))
  h <- h[order(h$date), ]; cut <- floor(0.7 * n); tr <- 1:cut; te <- (cut + 1):n; m <- qr_nb_train(h$text[tr], h$next_day[tr]); pr <- qr_nb_predict(m, h$text[te])
  base <- max(mean(h$next_day[te] == "up"), mean(h$next_day[te] == "down")); acc <- mean(pr == h$next_day[te]); dict <- mean(ifelse(h$score[te] >= 0, "up", "down") == h$next_day[te])
  p <- stats::binom.test(sum(pr == h$next_day[te]), length(te), base, alternative = "greater")$p.value
  list(data = h, accuracy_nb = acc, accuracy_dict = dict, base_rate = base, p_value = p, test_n = length(te), ic = suppressWarnings(stats::cor(h$score, R[i][ok], method = "spearman")), model = m) }
qr_sent_by_hour <- function(h) { h <- h[is.finite(h$hour), , drop = FALSE]; if (!nrow(h)) return(NULL); h$score <- h$score %||% qr_sent_score(h$text)
  do.call(rbind, lapply(sort(unique(h$hour)), function(k) { x <- h$score[h$hour == k]; data.frame(hour = k, headlines = length(x), mean_tone = mean(x), share_negative = mean(x < 0)) })) }

# ---- 3. your own trades ---------------------------------------------------------------------------------------------
# reshuffle your trade results (in R, risk multiples) many times: what the next n trades could look like at your risk per trade
qr_trade_mc <- function(R, risk_pct = 1, n_trades = 100L, sims = 5000L, ruin_pct = 50, dd_levels = c(10, 20), streak = 5L, seed = 5L) {
  R <- R[is.finite(R)]; if (length(R) < 5) stop("At least 5 closed trades with a risk recorded are needed."); set.seed(seed); f <- risk_pct / 100
  M <- matrix(sample(R, n_trades * sims, TRUE), n_trades); eq <- apply(1 + f * M, 2, cumprod); eq <- rbind(1, eq)
  dd <- apply(eq, 2, function(e) max(1 - e / cummax(e))); ruin <- apply(eq, 2, function(e) any(e <= 1 - ruin_pct / 100))
  st <- apply(M, 2, function(r) { z <- rle(r < 0); if (any(z$values)) max(z$lengths[z$values]) else 0L }); fin <- eq[nrow(eq), ]
  list(fan = t(apply(eq, 1, stats::quantile, c(0.05, 0.25, 0.5, 0.75, 0.95))), final = fin, max_dd = dd, streak = st,
       stats = c(trades_in_sample = length(R), mean_R = mean(R), win_pct = 100 * mean(R > 0), median_final_pct = 100 * (stats::median(fin) - 1), p5_final_pct = 100 * (stats::quantile(fin, 0.05)[[1]] - 1), p95_final_pct = 100 * (stats::quantile(fin, 0.95)[[1]] - 1),
         stats::setNames(100 * vapply(dd_levels, function(l) mean(dd >= l / 100), 0), paste0("p_dd_", dd_levels, "pct")), p_streak = 100 * mean(st >= streak), p_ruin = 100 * mean(ruin), median_max_dd_pct = 100 * stats::median(dd))) }
qr_trade_R <- function(cl) { r <- cl$r; miss <- !is.finite(r) & is.finite(cl$pnl); if (any(miss)) { al <- mean(abs(cl$pnl[cl$pnl < 0]), na.rm = TRUE); if (is.finite(al) && al > 0) r[miss] <- cl$pnl[miss] / al }; r }
qr_trade_attrib <- function(cl, by) { x <- cl[is.finite(cl$pnl), , drop = FALSE]; if (!nrow(x)) return(NULL); g <- as.character(x[[by]]); g[is.na(g) | !nzchar(g)] <- "Not recorded"
  d <- do.call(rbind, lapply(unique(g), function(k) { p <- x$pnl[g == k]; r <- x$r[g == k]; data.frame(group = k, trades = length(p), pnl = sum(p), share_of_pnl_pct = NA_real_, avg_pnl = mean(p), win_pct = 100 * mean(p > 0), avg_R = mean(r, na.rm = TRUE), stringsAsFactors = FALSE) }))
  d$share_of_pnl_pct <- 100 * d$pnl / sum(abs(d$pnl)); d[order(-d$pnl), ] }
# which market adds most to the swings of your daily P&L: contribution = covariance with the total / variance of the total
qr_trade_risk <- function(cl) { x <- cl[is.finite(cl$pnl) & !is.na(cl$entry_ts), , drop = FALSE]; if (nrow(x) < 5) return(NULL); day <- as.Date(x$entry_ts)
  M <- tapply(x$pnl, list(day, x$market), sum); M[is.na(M)] <- 0; M <- as.matrix(M); tot <- rowSums(M); if (stats::var(tot) == 0) return(NULL)
  d <- data.frame(market = colnames(M), days_traded = colSums(M != 0), pnl = colSums(M), risk_share_pct = 100 * apply(M, 2, function(v) stats::cov(v, tot)) / stats::var(tot), stringsAsFactors = FALSE); d[order(-d$risk_share_pct), ] }
qr_trade_hours <- function(cl, spreads = NULL) { x <- cl[!is.na(cl$entry_ts), , drop = FALSE]; if (!nrow(x)) return(NULL)
  h <- as.integer(format(x$entry_ts, "%H", tz = "Europe/London")); wd <- factor(format(x$entry_ts, "%a", tz = "Europe/London"), c("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"))
  pnl <- tapply(x$pnl, list(wd, factor(h, 0:23)), mean); n <- tapply(x$pnl, list(wd, factor(h, 0:23)), length); win <- tapply(x$pnl > 0, list(wd, factor(h, 0:23)), mean)
  sp <- NULL; if (!is.null(spreads) && NROW(spreads)) { st <- suppressWarnings(as.POSIXct(spreads$ts, tz = "UTC")); v <- suppressWarnings(as.numeric(spreads$spread)); ok <- !is.na(st) & is.finite(v)
    if (any(ok)) sp <- tapply(v[ok], factor(as.integer(format(st[ok], "%H", tz = "Europe/London")), 0:23), stats::median) }
  list(pnl = pnl, n = n, win = win, spread = sp) }

# ---- 4. portfolio construction ---------------------------------------------------------------------------------------
# hierarchical risk parity (Lopez de Prado 2016): cluster by correlation distance, order, then split the weight top-down by
# the inverse of each half's variance
qr_hrp <- function(S) hf_hrp(S)   # the code is in R/utils_hedge_fund.R (the portfolios use it too)
# Black & Litterman (1992): the market's implied returns (delta x S x w) blended with your views; long-only weights maximise
# return - delta/2 x variance on the blended returns: w = (delta S)^-1 mu, negatives set to 0 and the rest rescaled
qr_bl <- function(S, w_mkt, views = NULL, delta = 2.5, tau = 0.05) { n <- ncol(S); pi_ <- delta * drop(S %*% w_mkt); mu <- pi_
  if (!is.null(views) && nrow(views)) { P <- matrix(0, nrow(views), n, dimnames = list(NULL, colnames(S))); for (k in seq_len(nrow(views))) P[k, views$asset[k]] <- 1
    Q <- views$ret; conf <- pmin(0.99, pmax(0.01, views$conf)); Om <- diag(diag(tau * P %*% S %*% t(P)) * (1 - conf) / conf, nrow(views))
    A <- solve(tau * S); mu <- drop(solve(A + t(P) %*% solve(Om) %*% P, A %*% pi_ + t(P) %*% solve(Om) %*% Q)) }
  w <- drop(solve(delta * S, mu)); w <- pmax(w, 0); w <- if (sum(w) > 0) w / sum(w) else w_mkt   # the standard BL weights (market weights tilted by the views), kept long-only
  list(implied = stats::setNames(pi_, colnames(S)), posterior = stats::setNames(mu, colnames(S)), w = stats::setNames(w, colnames(S))) }
qr_bl_views_parse <- function(txt, assets) { l <- trimws(strsplit(txt %||% "", "\n")[[1]]); l <- l[nzchar(l)]; if (!length(l)) return(NULL)
  p <- regmatches(l, regexec("^([^:=]+)[:=]\\s*([-+0-9.]+)%?\\s*(?:[,;]\\s*([0-9.]+)%?)?", l)); ok <- lengths(p) == 4; p <- p[ok]; if (!length(p)) return(NULL)
  d <- data.frame(asset = trimws(vapply(p, `[`, "", 2)), ret = as.numeric(vapply(p, `[`, "", 3)) / 100, conf = suppressWarnings(as.numeric(vapply(p, `[`, "", 4))), stringsAsFactors = FALSE)
  d$conf[!is.finite(d$conf)] <- 50; d$conf <- ifelse(d$conf > 1, d$conf / 100, d$conf); d[toupper(d$asset) %in% toupper(assets), , drop = FALSE] |> (\(x) { x$asset <- assets[match(toupper(x$asset), toupper(assets))]; x })() }
# long-only efficient frontier: lowest volatility for each target return
qr_frontier <- function(S, mu, k = 15L) { n <- length(mu); tg <- seq(min(mu), max(mu), length.out = k)
  starts <- c(list(rep(0, n)), lapply(seq_len(n), function(i) { z <- rep(-2, n); z[i] <- 2; z }))
  pts <- lapply(tg, function(t) { f <- function(p) { w <- hf_softmax(p); as.numeric(t(w) %*% S %*% w) + 1e3 * (sum(w * mu) - t)^2 }; best <- NULL
    for (st in starts) { z <- tryCatch(stats::optim(st, f, method = "BFGS", control = list(maxit = 2000, reltol = 1e-12)), error = function(e) NULL); if (!is.null(z) && (is.null(best) || z$value < best$value)) best <- z }
    w <- hf_softmax(best$par); c(ret = sum(w * mu), vol = sqrt(as.numeric(t(w) %*% S %*% w))) })
  d <- as.data.frame(do.call(rbind, pts)); d <- d[order(d$vol), ]; keep <- d$ret >= cummax(d$ret) - 1e-9; d[keep, ] }   # the efficient (upper) part only
qr_port_weights <- function(Rw, method) { S <- hf_cov(Rw); n <- ncol(Rw)
  switch(method, hrp = qr_hrp(S), bl = { mu <- colMeans(Rw) * 252; v <- data.frame(asset = colnames(Rw), ret = mu, conf = 0.25); qr_bl(S, rep(1 / n, n), v)$w }, hf_weights(Rw, method, cap = 1)) }
QR_PORT_METHODS <- c("Equal weight" = "equal", "Inverse volatility" = "invvol", "Risk parity" = "rp", "Lowest volatility" = "minvar", "Hierarchical risk parity" = "hrp", "Black-Litterman (past-return views, 25% confidence)" = "bl")
# out-of-sample comparison: weights from the last `lookback` days, held for `step` days, then recomputed; costs on turnover
qr_port_compare <- function(R, methods = QR_PORT_METHODS, lookback = 252L, step = 63L, cost_bp = 10) { n <- nrow(R); st <- seq(lookback + 1, n, by = step); out <- list(); W <- list()
  for (m in methods) { r <- rep(NA_real_, n); wp <- rep(0, ncol(R)); ws <- NULL
    for (t in st) { w <- tryCatch(qr_port_weights(R[(t - lookback):(t - 1), , drop = FALSE], m), error = function(e) rep(1 / ncol(R), ncol(R))); te <- t:min(n, t + step - 1)
      g <- drop(R[te, , drop = FALSE] %*% w); g[1] <- g[1] - sum(abs(w - wp)) * cost_bp / 1e4; r[te] <- g; wp <- w; ws <- rbind(ws, w) }
    out[[names(methods)[methods == m]]] <- r; W[[m]] <- ws }
  list(ret = out, weights = W, start = st[1]) }
qr_pnl_attrib <- function(w, R) { g <- R %*% diag(w, length(w)); colnames(g) <- colnames(R); data.frame(asset = colnames(R), weight = w, return_pct = 100 * (exp(colSums(log1p(R))) - 1), contribution_pct = 100 * colSums(g), stringsAsFactors = FALSE) }
qr_risk_factors <- function(R, w) { p <- qr_pca(R); e <- drop(t(p$loadings[, 1:min(3, ncol(R)), drop = FALSE]) %*% w); list(explained = p$explained, loadings = p$loadings, exposure = e) }

# ---- 5. Market Tools additions --------------------------------------------------------------------------------------
# four hedges of one market with another, tested on the second half: the ratio is estimated only on what was known
qr_hedge_compare <- function(v, b, dates, train_frac = 0.5, w = 60L, lambda = 0.94, cost_bp = 2) { r <- diff(log(v)); rb <- diff(log(b)); ok <- is.finite(r) & is.finite(rb); r[!ok] <- 0; rb[!ok] <- 0; n <- length(r); cut <- floor(n * train_frac)
  beta_static <- stats::cov(r[1:cut], rb[1:cut]) / stats::var(rb[1:cut])
  roll <- vapply(seq_len(n), function(t) if (t <= w) beta_static else stats::cov(r[(t - w):(t - 1)], rb[(t - w):(t - 1)]) / stats::var(rb[(t - w):(t - 1)]), 0)
  cv <- 0; vv <- stats::var(rb[1:cut]); cv <- stats::cov(r[1:cut], rb[1:cut]); ew <- numeric(n); for (t in seq_len(n)) { ew[t] <- if (t <= cut) beta_static else cv / vv; cv <- lambda * cv + (1 - lambda) * r[t] * rb[t]; vv <- lambda * vv + (1 - lambda) * rb[t]^2 }
  te <- (cut + 1):n; beta_mv <- stats::cov(r[te], rb[te]) / stats::var(rb[te])
  H <- list(`No hedge` = rep(0, n), `Static (first half)` = rep(beta_static, n), `Rolling 60-day beta` = roll, `EWMA beta (0.94)` = ew, `Minimum variance (hindsight)` = rep(beta_mv, n))
  rows <- lapply(names(H), function(k) { h <- H[[k]]; x <- r[te] - h[te] * rb[te] - c(0, abs(diff(h[te]))) * cost_bp / 1e4; eq <- cumsum(x)
    data.frame(method = k, avg_ratio = mean(h[te]), vol_pct = 100 * stats::sd(x) * sqrt(252), variance_cut_pct = 100 * (1 - stats::var(x) / stats::var(r[te])), max_dd_pct = 100 * (1 - exp(min(eq - cummax(c(0, eq))[-1]))), ret_pct = 100 * (exp(sum(x)) - 1), stringsAsFactors = FALSE) })
  tab <- do.call(rbind, rows); tab$max_dd_cut_pct <- 100 * (1 - tab$max_dd_pct / tab$max_dd_pct[1])
  list(table = tab, ratio = H, date = dates[-1], test_from = dates[-1][cut + 1], eq = lapply(H, function(h) exp(cumsum(r[te] - h[te] * rb[te]))), te_dates = dates[-1][te]) }
qr_dd_episodes <- function(v, dates, top = 10L) { v <- as.numeric(v); n <- length(v); pk <- cummax(v); dd <- v / pk - 1; out <- list(); i <- 1
  while (i <= n) { if (dd[i] < 0) { s <- i - 1; j <- i; while (j <= n && dd[j] < 0) j <- j + 1; seg <- i:(j - 1); tr <- seg[which.min(dd[seg])]
      out[[length(out) + 1]] <- data.frame(peak = dates[max(1, s)], trough = dates[tr], recovered = if (j <= n) dates[j] else as.Date(NA), depth_pct = 100 * dd[tr], days_to_trough = as.integer(dates[tr] - dates[max(1, s)]),
        days_to_recover = if (j <= n) as.integer(dates[j] - dates[tr]) else NA_integer_, stringsAsFactors = FALSE); i <- j } else i <- i + 1 }
  d <- do.call(rbind, out); if (is.null(d)) return(NULL); utils::head(d[order(d$depth_pct), ], top) }
qr_ret_dist <- function(v) { r <- diff(log(v)); r <- r[is.finite(r)]; s <- qr_skew(r); k <- qr_kurt(r); n <- length(r)
  list(r = 100 * r, stats = c(days = n, mean_pct = 100 * mean(r), sd_pct = 100 * stats::sd(r), skew = s, excess_kurtosis = k, jarque_bera = n / 6 * (s^2 + k^2 / 4), p_normal = stats::pchisq(n / 6 * (s^2 + k^2 / 4), 2, lower.tail = FALSE),
       worst_pct = 100 * min(r), best_pct = 100 * max(r), days_beyond_3sd = sum(abs(r - mean(r)) > 3 * stats::sd(r)), expected_beyond_3sd = round(n * 0.0027, 1))) }
qr_ma_compare <- function(cl, n = 50L, cost_bp = 5) { s <- qr_roll(cl, n, mean); e <- rl_ema(cl, n); e[seq_len(n - 1)] <- NA; w <- qr_wma(cl, n); r <- c(0, diff(log(cl)))
  L <- list(Simple = s, Exponential = e, Weighted = w); bt <- lapply(L, function(m) { pos <- ifelse(is.finite(m) & cl > m, 1, 0); p0 <- c(0, utils::head(pos, -1)); x <- p0 * r - c(0, abs(diff(p0))) * cost_bp / 1e4; x[!is.finite(m)] <- NA; list(ret = x, pos = p0) })
  tab <- do.call(rbind, lapply(names(bt), function(k) { m <- rl_metrics(bt[[k]]$ret, bt[[k]]$pos); m$lag_days <- c(Simple = (n - 1) / 2, Exponential = (n - 1) / 2, Weighted = (n - 1) / 3)[[k]]; cbind(average = k, m) }))
  bh <- rl_metrics(r[n:length(r)], rep(1, length(r) - n + 1)); tab <- rbind(tab, cbind(average = "Buy and hold", bh, lag_days = 0)); list(lines = L, table = tab) }
qr_futures_expiry <- function(F0, lo = 0.8, hi = 1.2, size = 1) { x <- seq(lo, hi, length.out = 81) * F0; data.frame(settle = x, long = (x - F0) * size, short = (F0 - x) * size) }
qr_convergence <- function(spot, rate, storage, yield, days) { t <- seq(days, 0, by = -max(1, round(days / 60))); f <- spot * exp((rate + storage - yield) * t / 365); data.frame(days_left = t, fair = f, basis = f - spot) }
qr_session_heat <- function(bars) { t <- as.POSIXct(bars$time, tz = "UTC"); r <- c(NA, diff(log(bars$close))); rg <- (bars$high - bars$low) / bars$close; ok <- is.finite(r)
  h <- factor(as.integer(format(t, "%H", tz = "UTC")), 0:23); wd <- factor(format(t, "%a", tz = "UTC"), c("Mon", "Tue", "Wed", "Thu", "Fri", "Sun"))
  list(move = 100 * tapply(abs(r[ok]), list(wd[ok], h[ok]), mean), range = 100 * tapply(rg[ok], list(wd[ok], h[ok]), mean), n = tapply(r[ok], list(wd[ok], h[ok]), length)) }
# EIA open data (free key): weekly US stocks. Read only when you press the button; the key is used for that call and not kept.
QR_EIA <- c(`US crude stocks (excl. SPR), thousand barrels` = "PET.WCESTUS1.W", `Cushing crude stocks, thousand barrels` = "PET.W_EPC0_SAX_YCUOK_MBBL.W",
            `US gasoline stocks, thousand barrels` = "PET.WGTSTUS1.W", `US distillate stocks, thousand barrels` = "PET.WDISTUS1.W", `US natural gas in storage (Lower 48), bcf` = "NG.NW2_EPG0_SWO_R48_BCF.W")
qr_eia_fetch <- function(series, key, fetch_text = tr_http_text) { if (!nzchar(key %||% "")) stop("Type your EIA key (free at eia.gov/opendata).")
  j <- jsonlite::fromJSON(fetch_text(sprintf("https://api.eia.gov/v2/seriesid/%s?api_key=%s", series, key))); d <- j$response$data; if (is.null(d) || !NROW(d)) stop("EIA returned no data for ", series)
  x <- data.frame(date = as.Date(d$period), value = as.numeric(d$value)); x <- x[order(x$date), ]; qr_eia_table(x) }
qr_eia_table <- function(x) { x$change <- c(NA, diff(x$value)); wk <- as.integer(format(x$date, "%V")); yr <- as.integer(format(x$date, "%Y"))
  x$avg5 <- vapply(seq_len(nrow(x)), function(i) { k <- wk == wk[i] & yr < yr[i] & yr >= yr[i] - 5; if (sum(k) < 3) NA_real_ else mean(x$value[k]) }, 0); x$vs_avg5_pct <- 100 * (x$value / x$avg5 - 1)
  x$change_avg5 <- vapply(seq_len(nrow(x)), function(i) { k <- wk == wk[i] & yr < yr[i] & yr >= yr[i] - 5; if (sum(k) < 3) NA_real_ else mean(x$change[k], na.rm = TRUE) }, 0); x }
# supply events from news text: each line or headline is put in a category by its words
QR_SUPPLY <- list(`OPEC / output policy` = c("opec", "output", "quota", "production cut", "saudi"), `Outage / disruption` = c("outage", "shutdown", "disruption", "fire", "explosion", "halt", "leak"),
  `Weather` = c("hurricane", "storm", "freeze", "cold", "heatwave", "heat wave", "drought"), `Sanctions / war` = c("sanction", "embargo", "war", "attack", "missile", "drone", "conflict"),
  `Stocks report` = c("inventory", "inventories", "stocks", "storage", "eia", "api "), `Strike / labour` = c("strike", "union", "walkout"), `Mine / metals supply` = c("mine", "smelter", "copper", "lithium", "nickel", "export ban"),
  `Pipeline / shipping` = c("pipeline", "tanker", "shipping", "strait", "red sea", "suez", "freight"))
qr_supply_events <- function(h) { if (is.null(h) || !nrow(h)) return(NULL); tx <- tolower(h$text)
  cat <- vapply(tx, function(t) { k <- names(QR_SUPPLY)[vapply(QR_SUPPLY, function(w) any(vapply(w, function(z) grepl(z, t, fixed = TRUE), TRUE)), TRUE)]; if (length(k)) k[1] else NA_character_ }, "")
  d <- h; d$category <- unname(cat); d[!is.na(d$category), , drop = FALSE] }

# ---- 6. H tab: validation and monitoring ---------------------------------------------------------------------------
# label: did the market rise over the next h bars? Features: the Factor Lab's list (known at the close of each bar)
qr_ml_data <- function(b, h = 5L) { F <- qr_factors(b); keep <- vapply(F, function(v) mean(is.finite(v)) > 0.9, TRUE); X <- as.matrix(F[, keep, drop = FALSE]); f <- qr_fwd(b$close, h)
  ok <- stats::complete.cases(X) & is.finite(f); list(X = X[ok, , drop = FALSE], y = as.integer(f[ok] > 0), t = which(ok), h = h, date = (b$date %||% b$time)[ok]) }
# plain k-fold (shuffled: leaks, because a label overlaps the next h bars), walk-forward, and purged k-fold with an embargo
# (Lopez de Prado 2018, ch. 7): training rows whose label window touches the test fold are dropped, plus a gap after it
qr_cv_splits <- function(n, k = 5L, scheme = c("shuffled", "walk", "purged"), h = 5L, embargo = 0.01, seed = 1L) { scheme <- match.arg(scheme)
  if (scheme == "shuffled") { set.seed(seed); f <- sample(rep(1:k, length.out = n)); return(lapply(1:k, function(i) list(train = which(f != i), test = which(f == i)))) }
  b <- split(seq_len(n), cut(seq_len(n), k, labels = FALSE)); e <- ceiling(embargo * n)
  if (scheme == "walk") return(lapply(2:k, function(i) list(train = unlist(b[1:(i - 1)]), test = b[[i]])))
  lapply(1:k, function(i) { te <- b[[i]]; lo <- min(te) - h; hi <- max(te) + h + e; list(train = setdiff(seq_len(n), lo:hi), test = te) }) }
qr_auc <- function(p, y) { ok <- is.finite(p) & !is.na(y); p <- p[ok]; y <- y[ok]; n1 <- sum(y == 1); n0 <- sum(y == 0); if (!n1 || !n0) return(NA_real_); (sum(rank(p)[y == 1]) - n1 * (n1 + 1) / 2) / (n1 * n0) }
QR_ML_MODELS <- c("Logistic regression" = "logit", "Ridge (linear)" = "ridge", "Decision tree" = "tree", "Neural net (5 units)" = "nnet")
qr_ml_fit <- function(model, X, y) { mu <- colMeans(X); s <- apply(X, 2, stats::sd); s[s == 0] <- 1; Z <- sweep(sweep(X, 2, mu), 2, s, "/"); d <- data.frame(y = y, Z)
  f <- switch(model, logit = suppressWarnings(stats::glm(y ~ ., data = d, family = stats::binomial())), ridge = qr_ridge_fit(Z, y, 10),
    tree = rpart::rpart(factor(y) ~ ., data = d, method = "class", control = rpart::rpart.control(maxdepth = 4, cp = 0.002, minbucket = 30)),
    nnet = { set.seed(1); nnet::nnet(Z, y, size = 5, decay = 0.05, maxit = 200, trace = FALSE, entropy = TRUE) })
  list(model = model, fit = f, mu = mu, s = s) }
qr_ml_predict <- function(m, X) { Z <- sweep(sweep(X, 2, m$mu), 2, m$s, "/"); colnames(Z) <- colnames(X)
  switch(m$model, logit = suppressWarnings(stats::predict(m$fit, data.frame(Z), type = "response")), ridge = qr_ridge_pred(m$fit, Z),
    tree = stats::predict(m$fit, data.frame(Z), type = "prob")[, "1"], nnet = as.numeric(stats::predict(m$fit, Z))) }
qr_cv_compare <- function(D, models = QR_ML_MODELS, k = 5L, embargo = 0.01) { n <- nrow(D$X); out <- list()
  for (sc in c("shuffled", "walk", "purged")) { sp <- qr_cv_splits(n, k, sc, D$h, embargo)
    for (m in models) { t0 <- proc.time()[["elapsed"]]; a <- vapply(sp, function(z) { f <- tryCatch(qr_ml_fit(m, D$X[z$train, , drop = FALSE], D$y[z$train]), error = function(e) NULL); if (is.null(f)) NA_real_ else qr_auc(qr_ml_predict(f, D$X[z$test, , drop = FALSE]), D$y[z$test]) }, 0)
      out[[length(out) + 1]] <- data.frame(scheme = c(shuffled = "Shuffled k-fold (leaks)", walk = "Walk-forward", purged = "Purged k-fold + embargo")[[sc]], model = names(models)[models == m], auc = mean(a, na.rm = TRUE), auc_sd = stats::sd(a, na.rm = TRUE), seconds = proc.time()[["elapsed"]] - t0, folds = length(sp), stringsAsFactors = FALSE) } }
  do.call(rbind, out) }
# shuffled-feature importance on the last 30%: how much the AUC falls when one input is scrambled
qr_perm_importance <- function(D, model = "logit", B = 3L, seed = 2L) { n <- nrow(D$X); cut <- floor(0.7 * n); tr <- 1:(cut - D$h); te <- (cut + 1):n; f <- qr_ml_fit(model, D$X[tr, , drop = FALSE], D$y[tr]); base <- qr_auc(qr_ml_predict(f, D$X[te, , drop = FALSE]), D$y[te]); set.seed(seed)
  d <- data.frame(feature = colnames(D$X), label = vapply(colnames(D$X), function(k) QR_FACTORS[[k]] %||% k, ""), drop_auc = vapply(colnames(D$X), function(k) { mean(vapply(seq_len(B), function(i) { Xp <- D$X[te, , drop = FALSE]; Xp[, k] <- sample(Xp[, k]); base - qr_auc(qr_ml_predict(f, Xp), D$y[te]) }, 0)) }, 0), stringsAsFactors = FALSE)
  d <- d[order(-d$drop_auc), ]; attr(d, "base_auc") <- base; d }
# retraining schedule: fit once, or refit every 250 / 63 bars on the last `window` bars; accuracy in each quarter after
qr_retrain <- function(D, model = "logit", every = c(Inf, 250, 63), window = 750L, start_frac = 0.5) { n <- nrow(D$X); t0 <- floor(n * start_frac); qs <- seq(t0, n, by = 63)
  res <- lapply(every, function(ev) { p <- rep(NA_real_, n); last <- -Inf; f <- NULL
    for (t in t0:n) { if (is.null(f) || (is.finite(ev) && t - last >= ev)) { tr <- max(1, t - D$h - window):(t - D$h); f <- tryCatch(qr_ml_fit(model, D$X[tr, , drop = FALSE], D$y[tr]), error = function(e) f); last <- t }
      if (!is.null(f) && (t == t0 || (t - t0) %% 21 == 0)) { te <- t:min(n, t + 20); p[te] <- qr_ml_predict(f, D$X[te, , drop = FALSE]) } }
    vapply(seq_len(length(qs) - 1), function(i) { k <- qs[i]:(qs[i + 1] - 1); mean((p[k] > 0.5) == (D$y[k] == 1), na.rm = TRUE) }, 0) })
  names(res) <- ifelse(is.finite(every), paste("Refit every", every, "bars"), "Fit once"); list(acc = res, date = D$date[qs[-length(qs)]]) }
# population stability index of each input: recent 250 bars against the training period (above 0.2 = the inputs have changed)
qr_psi <- function(a, b, bins = 10L) { q <- unique(stats::quantile(a, seq(0, 1, length.out = bins + 1), na.rm = TRUE)); if (length(q) < 3) return(NA_real_); q[1] <- -Inf; q[length(q)] <- Inf
  pa <- as.numeric(table(cut(a, q))) / sum(is.finite(a)); pb <- as.numeric(table(cut(b, q))) / sum(is.finite(b)); pa <- pmax(pa, 1e-4); pb <- pmax(pb, 1e-4); sum((pb - pa) * log(pb / pa)) }
qr_drift <- function(D, train_frac = 0.7, recent = 250L) { n <- nrow(D$X); tr <- 1:floor(n * train_frac); rc <- max(1, n - recent + 1):n
  d <- data.frame(feature = colnames(D$X), label = vapply(colnames(D$X), function(k) QR_FACTORS[[k]] %||% k, ""), psi = vapply(colnames(D$X), function(k) qr_psi(D$X[tr, k], D$X[rc, k]), 0), stringsAsFactors = FALSE)
  d$status <- ifelse(d$psi > 0.25, "Changed: retrain", ifelse(d$psi > 0.1, "Watch", "Stable")); d[order(-d$psi), ] }
