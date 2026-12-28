# R/utils_news_context.R - 24 Dec 2026 (1.15.0): the News & Context tab (Trading Desk, A2).
# The last two weeks of news around markets, asset classes and themes, set against today's opportunities. Presented as
# the Atera Hub's flex (comparison) tables: one row per market / asset class / theme, any number of columns packed in
# columns_data with the Hub's |||COL||| and |||KV||| tokens. Every number is computed by the app from daily prices
# (Yahoo, else Capital.com candles), the weekly trend summary, today's Morning Sheet and the Forex Factory calendar;
# the web research summary (Claude API + web search) writes only the words and their sources.
# Saved twice: a cc_events row NEWS_CONTEXT (the app reloads today's from it) and the Hub's flex_comparison_tables
# (Category "LAT Trading", Topic "News - <date>"). Pure R: tests/test_news_context.R.

`%||%` <- function(a, b) if (is.null(a)) b else a

NC_DEFAULT <- c("BRENT", "WTI", "NATGAS", "GOLD", "SILVER", "EURUSD", "GBPUSD", "USDJPY", "SP500", "NASDAQ", "FTSE100", "GER40", "BTCUSD")
NC_EXTRA <- list(BTCUSD = list(label = "Bitcoin", asset_class = "Crypto", yahoo = "BTC-USD", epic = "BTCUSD"),
                 ETHUSD = list(label = "Ether", asset_class = "Crypto", yahoo = "ETH-USD", epic = "ETHUSD"))
NC_CLASS <- c(Commodity = "Commodities", Forex = "Forex", `Equity index` = "Equity indices", Crypto = "Crypto", Other = "Other")
nc_label <- function(code) { if (!is.null(NC_EXTRA[[code]])) return(NC_EXTRA[[code]]$label); i <- if (exists("tr_instrument", mode = "function")) tr_instrument(code) else NULL; i$label %||% code }
nc_class <- function(code) { if (!is.null(NC_EXTRA[[code]])) return("Crypto"); i <- if (exists("tr_instrument", mode = "function")) tr_instrument(code) else NULL
  a <- i$asset_class %||% "Other"; if (grepl("crypto", paste(a, i$market %||% ""), ignore.case = TRUE)) return("Crypto"); unname(NC_CLASS[a] %||% a) }
nc_yahoo <- function(code) { if (!is.null(NC_EXTRA[[code]])) return(NC_EXTRA[[code]]$yahoo); if (exists("tr_yahoo_sym", mode = "function")) tr_yahoo_sym(code) else NA_character_ }
# currencies whose releases move a market (for the event count of the next five days)
nc_ccys <- function(code) { cd <- toupper(code); if (grepl("^[A-Z]{6}$", cd) && !cd %in% c("BTCUSD", "ETHUSD")) return(c(substr(cd, 1, 3), substr(cd, 4, 6)))
  m <- c(FTSE100 = "GBP", GER40 = "EUR", JP225 = "JPY", NATGAS_UK = "GBP"); if (cd %in% names(m)) return(m[[cd]]); "USD" }

# decimals shown for a price (Yahoo quotes: FX 5, yen 3, gas 3, oil and metals 2, indices 1, crypto 0)
nc_digits <- function(code) { cd <- toupper(code); if (cd %in% names(NC_EXTRA)) return(0L); if (grepl("JPY", cd)) return(3L); if (grepl("^[A-Z]{6}$", cd)) return(5L)
  if (grepl("NATGAS", cd)) return(3L); c_ <- nc_class(cd); if (c_ == "Equity indices") 1L else 2L }
# daily bars -> the two-week figures (10 trading days); NULL when there are too few bars
nc_stats <- function(b, now = Sys.time()) {
  if (is.null(b) || NROW(b) < 12) return(NULL); b <- b[order(b$time), , drop = FALSE]; b <- b[is.finite(b$close), , drop = FALSE]; n <- nrow(b); if (n < 12) return(NULL)
  w <- b[(n - 9):n, , drop = FALSE]; ref <- b$close[n - 10]; last <- b$close[n]
  tr <- pmax(b$high - b$low, abs(b$high - c(NA, b$close[-n])), abs(b$low - c(NA, b$close[-n])), na.rm = TRUE)
  atr_now <- mean(utils::tail(tr, 5), na.rm = TRUE); atr_prev <- mean(tr[(n - 9):(n - 5)], na.rm = TRUE); atr10 <- mean(utils::tail(tr, 10), na.rm = TRUE)
  hi <- max(w$high, na.rm = TRUE); lo <- min(w$low, na.rm = TRUE); chg <- 100 * (last / ref - 1); move_atr <- if (atr10 > 0) (last - ref) / atr10 else NA_real_
  adx <- if (n >= 30) tryCatch({ a <- stats::na.omit(as.data.frame(TTR::ADX(cbind(b$high, b$low, b$close), n = 14))); round(utils::tail(a$ADX, 1), 1) }, error = function(e) NA_real_) else NA_real_
  slope <- tryCatch(stats::coef(stats::lm(close ~ seq_along(close), data = w))[[2]], error = function(e) NA_real_)
  trend <- if (!is.finite(move_atr)) "Sideways" else if (move_atr >= 1.5 && slope > 0) "Up" else if (move_atr <= -1.5 && slope < 0) "Down" else "Sideways"
  list(last = last, last_day = format(as.Date(b$time[n]), "%d %b"), chg_pct = round(chg, 2), high = hi, low = lo, range_pos = round(if (hi > lo) 100 * (last - lo) / (hi - lo) else 50, 0),
       atr_pct = round(100 * atr10 / last, 2), vol_chg = round(if (atr_prev > 0) 100 * (atr_now / atr_prev - 1) else NA_real_, 0), adx = adx, move_atr = round(move_atr, 2), trend = trend,
       closes = round(utils::tail(b$close, 15), 6), days = format(as.Date(utils::tail(b$time, 15)), "%Y-%m-%d")) }

# daily bars of a market: Yahoo first, then Capital.com candles (fetchers injectable for tests)
nc_bars <- function(code, yahoo = function(s) tr_yahoo_fetch(s, "3mo", "1d")$bars, cc = NULL) {
  s <- nc_yahoo(code); b <- if (!is.na(s)) tryCatch(yahoo(s), error = function(e) NULL) else NULL; src <- "Yahoo daily"
  if ((is.null(b) || NROW(b) < 12) && !is.null(cc)) { b <- tryCatch(cc(code), error = function(e) NULL); src <- "Capital.com daily" }
  if (is.null(b) || NROW(b) < 12) return(NULL); attr(b, "source") <- src; b }

# releases of the next five days per market from the Forex Factory feed (High impact, plus oil events for oil markets)
nc_events <- function(ff, code, now = Sys.time(), days = 5) {
  if (is.null(ff) || !NROW(ff)) return(list(n = NA_integer_, text = "calendar not loaded"))
  d0 <- as.Date(format(now, "%Y-%m-%d", tz = "Europe/London")); oil <- grepl("BRENT|WTI|OIL|HEATOIL|GASOLINE", code)
  k <- ff[ff$date_uk >= d0 & ff$date_uk < d0 + days & ((ff$ccy %in% nc_ccys(code) & ff$importance %in% "High") | (oil & ff$oil)), , drop = FALSE]
  k <- k[order(k$ts), , drop = FALSE]; if (!nrow(k)) return(list(n = 0L, text = "no high-impact releases in the next 5 days"))
  list(n = nrow(k), text = paste(utils::head(sprintf("%s %s %s %s", format(k$date_uk, "%a"), k$time, k$ccy, k$event), 6), collapse = "; ")) }

# the web research prompt: the app's figures are given, Claude adds the news, drivers, risks and context (JSON only)
nc_prompt <- function(mk, now = Sys.time(), wb = NULL, ms = NULL) {
  d <- format(now, "%A %d %B %Y", tz = "Europe/London"); from <- format(as.Date(format(now, "%Y-%m-%d", tz = "Europe/London")) - 14, "%d %B %Y")
  fig <- paste(sprintf("- %s (%s, %s): last close %s on %s, 2-week change %s%%, 2-week trend %s, ADX %s, weekly bias %s", mk$label, mk$code, mk$class, signif(mk$last, 6), mk$last_day,
                       mk$chg_pct, mk$trend, ifelse(is.na(mk$adx), "n/a", mk$adx), ifelse(nzchar(mk$bias), mk$bias, "none")), collapse = "\n")
  msl <- if (is.null(ms)) "No Morning Sheet saved today." else paste0("Today's Morning Sheet: regime ", ms$regime_summary %||% "", "; planned set-ups ", ms$planned_setups %||% "",
                                                                       if (isTRUE(ms$stand_aside)) paste0("; STAND ASIDE: ", ms$stand_aside_reason %||% "") else "")
  paste0("You are a markets analyst writing a two-week news context for a trainee trader (LAT Level 5, CFD demo account).\n",
    "Today is ", d, " UK. Search the web for the news of the last two weeks (", from, " to today) that moved these markets, and what is scheduled for the next five days.\n",
    "The trader's app has already computed these figures (use them as they are; do NOT give other prices or percentages):\n", fig, "\n", msl, "\n",
    "Rules: facts you found only, each with a source; say 'no clear driver' when you find none; no advice to buy or sell; plain English, short sentences.\n",
    "For each market: 'news' = the 2-3 most important stories of the two weeks (with dates); 'drivers' = why the price moved; 'next' = what is scheduled in the next 5 days; ",
    "'risks' = what could move it sharply today; 'context' = 1-2 sentences on how the news fits today's trading opportunity given the app's trend and bias above.\n",
    "Reply with JSON only, no text around it:\n",
    "{\"summary\": \"3-4 sentences across all markets\",\n",
    " \"markets\": [{\"code\": \"one of the codes above\", \"news\": \"...\", \"drivers\": \"...\", \"next\": \"...\", \"risks\": \"...\", \"context\": \"...\"}],\n",
    " \"classes\": [{\"class\": \"Commodities|Forex|Equity indices|Crypto\", \"what_moved\": \"...\", \"why\": \"...\", \"watch\": \"...\"}],\n",
    " \"themes\": [{\"theme\": \"e.g. Central banks, OPEC+, China, conflict\", \"what_happened\": \"...\", \"markets\": \"codes or names\", \"direction\": \"how it pushed those markets\", \"live\": \"Yes|Fading|No, and why\"}],\n",
    " \"sources\": [{\"title\": \"...\", \"url\": \"https://...\"}]}") }

nc_parse <- function(txt, sources = NULL) {
  if (is.null(txt) || !nzchar(txt)) return(NULL); s <- regexpr("\\{", txt); e <- utils::tail(gregexpr("\\}", txt)[[1]], 1); if (s < 0 || e < s) return(NULL)
  j <- tryCatch(jsonlite::fromJSON(substr(txt, s, e), simplifyVector = FALSE), error = function(err) NULL); if (is.null(j)) return(NULL)
  g <- function(x, k) { v <- x[[k]]; if (is.null(v) || !length(v)) "" else paste(as.character(unlist(v)), collapse = " ") }
  df <- function(l, ks) { if (!length(l)) return(as.data.frame(stats::setNames(replicate(length(ks), character(0), simplify = FALSE), ks), stringsAsFactors = FALSE, check.names = FALSE))
    as.data.frame(stats::setNames(lapply(ks, function(k) vapply(l, g, "", k = k)), ks), stringsAsFactors = FALSE, check.names = FALSE) }
  src <- df(j$sources %||% list(), c("title", "url"))
  if (!is.null(sources) && NROW(sources)) src <- unique(rbind(src, data.frame(title = as.character(sources$title %||% ""), url = as.character(sources$url), stringsAsFactors = FALSE)))
  list(summary = g(j, "summary"), markets = df(j$markets %||% list(), c("code", "news", "drivers", "next", "risks", "context")),
       classes = df(j$classes %||% list(), c("class", "what_moved", "why", "watch")), themes = df(j$themes %||% list(), c("theme", "what_happened", "markets", "direction", "live")), sources = src) }

# the app's own line on how the market fits today (trend x weekly bias x Morning Sheet x events)
nc_fit <- function(trend, bias, events, stand_aside = FALSE) {
  if (isTRUE(stand_aside)) return("Morning Sheet says stand aside today.")
  b <- toupper(bias %||% ""); t <- trend %||% "Sideways"; ev <- if (is.finite(events %||% NA) && events >= 2) sprintf(" %d high-impact releases in the next 5 days: check the news window.", events) else ""
  base <- if (!nzchar(b)) sprintf("2-week trend %s; no weekly bias saved.", tolower(t))
    else if ((t == "Up" && b == "UP") || (t == "Down" && b == "DOWN")) sprintf("2-week trend and weekly bias agree (%s): with-trend set-ups favoured.", tolower(t))
    else if (t == "Sideways" && b == "NEUTRAL") "No trend and a neutral bias: range set-ups only, or stand aside."
    else if (t == "Sideways") sprintf("No 2-week trend but the weekly bias is %s: wait for a break in the bias direction.", b)
    else if (b == "NEUTRAL") sprintf("2-week trend %s, neutral weekly bias: smaller size.", tolower(t))
    else sprintf("2-week trend %s against the weekly bias (%s): counter-trend, the plan's extra R:R or half size.", tolower(t), b)
  paste0(base, ev) }
nc_bias_fit <- function(trend, bias) { b <- toupper(bias %||% ""); if (!nzchar(b)) return(NA_character_); if (b == "NEUTRAL" || trend == "Sideways") return("neutral")
  if ((trend == "Up" && b == "UP") || (trend == "Down" && b == "DOWN")) "agrees" else "disagrees" }

# all the pieces -> the context (markets / classes / themes tables, sources, summary)
nc_build <- function(stats, codes, research = NULL, wb = NULL, ms = NULL, ff = NULL, now = Sys.time(), sources_label = NULL) {
  rows <- list()
  for (cd in codes) { s <- stats[[cd]]; if (is.null(s)) next
    r <- if (!is.null(wb) && exists("wb_market_row", mode = "function")) wb_market_row(wb, cd, nc_label(cd)) else NULL
    bias <- if (is.null(r)) "" else r$bias[1]; conf <- if (is.null(r)) NA_integer_ else r$confidence[1]; ev <- nc_events(ff, cd, now)
    rr <- if (!is.null(research)) research$markets[toupper(research$markets$code) == cd, , drop = FALSE] else NULL; w <- function(k) if (is.null(rr) || !nrow(rr)) "" else rr[[k]][1]
    rows[[cd]] <- data.frame(code = cd, label = nc_label(cd), class = nc_class(cd), last = s$last, last_day = s$last_day, chg_pct = s$chg_pct, high = s$high, low = s$low,
      range_pos = s$range_pos, atr_pct = s$atr_pct, vol_chg = s$vol_chg, adx = s$adx, move_atr = s$move_atr, trend = s$trend, bias = bias, bias_conf = conf,
      bias_fit = nc_bias_fit(s$trend, bias), bias_line = if (is.null(r)) "" else sprintf("%s (%d/3)", r$bias[1], r$confidence[1]), events = ev$n, events_text = ev$text,
      setups = if (is.null(ms)) "" else as.character(ms$planned_setups %||% ""), fit = nc_fit(s$trend, bias, ev$n, isTRUE(ms$stand_aside)),
      news = w("news"), drivers = w("drivers"), next5 = w("next"), risks = w("risks"), context = w("context"),
      closes = paste(s$closes, collapse = ","), days = paste(s$days, collapse = ","), price_source = s$source %||% "", stringsAsFactors = FALSE) }
  mk <- if (length(rows)) do.call(rbind, rows) else NULL; rownames(mk) <- NULL
  cls <- if (!is.null(mk)) { u <- unique(mk$class); data.frame(class = u, markets = vapply(u, function(k) paste(mk$label[mk$class == k], collapse = ", "), ""),
                             avg_chg = vapply(u, function(k) round(mean(mk$chg_pct[mk$class == k], na.rm = TRUE), 2), 0),
                             up = vapply(u, function(k) sum(mk$trend[mk$class == k] == "Up"), 0L), down = vapply(u, function(k) sum(mk$trend[mk$class == k] == "Down"), 0L), stringsAsFactors = FALSE) } else NULL
  if (!is.null(cls)) { rc <- research$classes; for (k in c("what_moved", "why", "watch")) cls[[k]] <- vapply(cls$class, function(x) { if (is.null(rc) || !nrow(rc)) return("")
    i <- which(tolower(rc$class) == tolower(x) | grepl(tolower(substr(x, 1, 5)), tolower(rc$class), fixed = TRUE)); if (length(i)) rc[[k]][i[1]] else "" }, "") ; rownames(cls) <- NULL }
  list(day = format(as.Date(format(now, "%Y-%m-%d", tz = "Europe/London"))), made_at = format(now, "%Y-%m-%d %H:%M", tz = "Europe/London"), summary = research$summary %||% "",
       markets = mk, classes = cls, themes = research$themes, sources = research$sources, stand_aside = isTRUE(ms$stand_aside), week_of = wb$week_of %||% "",
       morning_sheet = !is.null(ms), calendar = !is.null(ff), research = !is.null(research)) }

nc_fmt <- function(x, d = 2) ifelse(is.finite(suppressWarnings(as.numeric(x))), format(round(as.numeric(x), d), big.mark = ",", nsmall = 0, trim = TRUE, scientific = FALSE), "n/a")
nc_dash <- function(x) { x <- as.character(x %||% ""); x[is.na(x) | !nzchar(trimws(x))] <- "-"; x }
# the three tables as (header, value) lists per row, in the order shown
nc_tables <- function(nc) {
  m <- nc$markets; out <- list(); dg <- function(cd) nc_digits(cd)
  if (!is.null(m) && nrow(m)) out$markets <- list(title = sprintf("Markets: two-week news context, %s", format(as.Date(nc$day), "%d %b %Y")), row_label = "Market", col_label = "Market news context",
    rows = m$label, notes = sprintf("%s; computed by the app from daily prices", m$price_source), cols = lapply(seq_len(nrow(m)), function(i) c(
      `Asset class` = m$class[i], `Last close` = paste0(nc_fmt(m$last[i], dg(m$code[i])), " (", m$last_day[i], ")"), `2-week change %` = nc_fmt(m$chg_pct[i]),
      `2-week high` = nc_fmt(m$high[i], dg(m$code[i])), `2-week low` = nc_fmt(m$low[i], dg(m$code[i])), `Position in 2-week range %` = nc_fmt(m$range_pos[i], 0), `Volatility change %` = nc_fmt(m$vol_chg[i], 0),
      `ADX (14, daily)` = nc_fmt(m$adx[i], 1), `2-week trend` = m$trend[i], `Weekly bias` = nc_dash(m$bias_line[i]), `Key news (2 weeks)` = nc_dash(m$news[i]), Drivers = nc_dash(m$drivers[i]),
      `Next 5 days` = nc_dash(if (nzchar(m$next5[i])) m$next5[i] else m$events_text[i]), `High-impact releases (5 days)` = nc_dash(m$events_text[i]), `Risk flags` = nc_dash(m$risks[i]),
      `Today's set-ups (Morning Sheet)` = nc_dash(m$setups[i]), `Fit with today (app)` = m$fit[i], `How the news fits today's opportunity` = nc_dash(m$context[i]))))
  cl <- nc$classes; if (!is.null(cl) && nrow(cl)) out$classes <- list(title = sprintf("Asset classes: two-week news context, %s", format(as.Date(nc$day), "%d %b %Y")), row_label = "Asset class",
    col_label = "Asset class news context", rows = cl$class, notes = rep("averages computed by the app", nrow(cl)), cols = lapply(seq_len(nrow(cl)), function(i) c(
      Markets = cl$markets[i], `Average 2-week change %` = nc_fmt(cl$avg_chg[i]), `Trending up / down` = sprintf("%d up, %d down", cl$up[i], cl$down[i]),
      `What moved` = nc_dash(cl$what_moved[i]), Why = nc_dash(cl$why[i]), `What to watch` = nc_dash(cl$watch[i]))))
  th <- nc$themes; if (!is.null(th) && NROW(th)) out$themes <- list(title = sprintf("Themes: two-week news context, %s", format(as.Date(nc$day), "%d %b %Y")), row_label = "Theme",
    col_label = "Theme news context", rows = th$theme, notes = rep("web research summary", nrow(th)), cols = lapply(seq_len(nrow(th)), function(i) c(
      `What happened` = nc_dash(th$what_happened[i]), `Markets affected` = nc_dash(th$markets[i]), Direction = nc_dash(th$direction[i]), `Still live?` = nc_dash(th$live[i]))))
  out }
# packing exactly as the Hub's build_columns_data(): header |||KV||| value, joined by |||COL||| (the tokens are removed from the text first)
nc_pack <- function(cols) { v <- gsub("\\|\\|\\|(COL|KV)\\|\\|\\|", " ", as.character(cols)); h <- gsub("\\|\\|\\|(COL|KV)\\|\\|\\|", " ", names(cols))
  paste(paste0(trimws(h), "|||KV|||", trimws(gsub("[\r\n]+", " ", v))), collapse = "|||COL|||") }
nc_unpack <- function(x) { if (is.na(x) || !nzchar(x)) return(stats::setNames(character(0), character(0))); e <- strsplit(x, "|||COL|||", fixed = TRUE)[[1]]
  kv <- lapply(e, function(s) { p <- strsplit(s, "|||KV|||", fixed = TRUE)[[1]]; c(trimws(p[1]), if (length(p) > 1) trimws(paste(p[-1], collapse = "|||KV|||")) else "") })
  stats::setNames(vapply(kv, `[`, "", 2), vapply(kv, `[`, "", 1)) }
nc_topic <- function(nc, domain = "News") sprintf("%s - %s", domain, format(as.Date(nc$day), "%d %b %Y"))
# rows for the Hub's flex_comparison_tables (its columns only; Domain goes in Topic)
nc_flex_rows <- function(nc, domain = "News", category = "LAT Trading") { tb <- nc_tables(nc); out <- list()
  for (t in tb) out[[length(out) + 1]] <- data.frame(source = "claude", category = category, topic = nc_topic(nc, domain), table_title = t$title, row_dimension_label = t$row_label,
                                                     column_dimension_label = t$col_label, row_index = t$rows, columns_data = vapply(t$cols, nc_pack, ""), notes = t$notes, stringsAsFactors = FALSE)
  if (length(out)) do.call(rbind, out) else NULL }

# cc_events row (event_type NEWS_CONTEXT) and today's context back from the events
nc_event_row <- function(nc, id) data.frame(event_id = id, trade_id = NA_character_, event_type = "NEWS_CONTEXT",
  note = substr(sprintf("News & Context, %s: %s", nc$day, paste(sprintf("%s %s %s%%", nc$markets$code, nc$markets$trend, nc$markets$chg_pct), collapse = ", ")), 1, 1000),
  response_json = as.character(jsonlite::toJSON(nc, auto_unbox = TRUE, dataframe = "rows", null = "null", na = "null", digits = NA)), stringsAsFactors = FALSE)
nc_from_events <- function(ev, day = Sys.Date()) {
  if (is.null(ev) || !NROW(ev) || is.null(ev$event_type)) return(NULL); e <- ev[ev$event_type %in% "NEWS_CONTEXT" & !is.na(ev$response_json), , drop = FALSE]; if (!nrow(e)) return(NULL)
  e <- e[order(as.character(e$saved_at), decreasing = TRUE), , drop = FALSE]
  for (i in seq_len(nrow(e))) { j <- tryCatch(jsonlite::fromJSON(e$response_json[i], simplifyVector = TRUE), error = function(err) NULL); if (is.null(j) || !identical(as.character(j$day), format(as.Date(day)))) next
    for (k in c("markets", "classes", "themes", "sources")) if (!is.null(j[[k]])) j[[k]] <- as.data.frame(j[[k]], stringsAsFactors = FALSE)
    j$saved_at <- e$saved_at[i]; return(j) }
  NULL }
