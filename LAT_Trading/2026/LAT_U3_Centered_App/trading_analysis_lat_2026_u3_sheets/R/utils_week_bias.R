# R/utils_week_bias.R - Improvement #3 (Improvements Proposed, column 1, High): the weekly trend summary.
# The platform (Claude + web search) writes last week's and this week's trend per asset class and a bias per market
# (UP / DOWN / NEUTRAL with its drivers, the week's key events and what would cancel it). The bias is the higher-time-frame
# view above the daily / 4-hour trend: it goes into the Claude scenario prompt, every scenario is marked with / against it,
# and a deal against it is a plan rule (Setup: Block / Warn / Off, Warn by default) that asks for the counter-trend extra
# R:R or half size, as the daily / 4-hour rule does. Saved as a cc_events row (event_type WEEK_BIAS) so both apps read it.
# Pure R (no Shiny): tests/test_week_bias.R.

`%||%` <- function(a, b) if (is.null(a)) b else a

# the Monday (UK date) of the week of `now`; the bias is "this week's" until the next Monday
wb_week_start <- function(now = Sys.time()) { d <- as.Date(format(now, "%Y-%m-%d", tz = "Europe/London")); d - (as.integer(format(d, "%u")) - 1L) }

wb_prompt <- function(markets, now = Sys.time()) {
  ws <- wb_week_start(now); mk <- unique(trimws(markets[nzchar(trimws(markets %||% character(0)))]))
  paste0(
    "You are a markets analyst writing the weekly trend summary for a trainee trader (LAT Level 5, CFD demo account).\n",
    "Today is ", format(now, "%A %d %B %Y %H:%M", tz = "Europe/London"), " UK. This week starts on Monday ", format(ws, "%d %B %Y"), ".\n",
    "Search the web for what moved markets LAST week and what is expected THIS week (central banks, data releases, OPEC, inventories, geopolitics, earnings).\n",
    "Then give the higher-time-frame bias for this week for each of these markets: ", paste(mk, collapse = ", "), ".\n",
    "Rules: base the bias on last week's price action and this week's known drivers, not on a guess; say NEUTRAL when the drivers conflict; ",
    "confidence 1 (weak) to 3 (strong); name what would cancel the bias (a price level or an event). Use only facts you found, with their sources.\n",
    "Reply with JSON only, no text around it:\n",
    "{\"week_of\": \"", format(ws, "%Y-%m-%d"), "\", \"last_week\": \"3-5 sentences across asset classes\", \"this_week\": \"3-5 sentences: what to watch\",\n",
    " \"classes\": [{\"class\": \"commodities|fx|indices|crypto|rates\", \"summary\": \"1-2 sentences\"}],\n",
    " \"markets\": [{\"market\": \"one of the names above, as written\", \"bias\": \"UP|DOWN|NEUTRAL\", \"confidence\": 1, \"drivers\": \"why, 1-2 sentences\",",
    " \"key_events\": [{\"day\": \"Mon..Fri\", \"event\": \"...\"}], \"cancel_if\": \"what would cancel the bias\"}],\n",
    " \"sources\": [{\"title\": \"...\", \"url\": \"https://...\"}]}") }

# Claude's reply -> list(week_of, last_week, this_week, classes df, markets df, sources df); NULL when no JSON is found
wb_parse <- function(txt, sources = NULL) {
  if (is.null(txt) || !nzchar(txt)) return(NULL); s <- regexpr("\\{", txt); e <- tail(gregexpr("\\}", txt)[[1]], 1); if (s < 0 || e < s) return(NULL)
  j <- tryCatch(jsonlite::fromJSON(substr(txt, s, e), simplifyVector = FALSE), error = function(err) NULL); if (is.null(j)) return(NULL)
  g <- function(x, k, d = "") { v <- x[[k]]; if (is.null(v) || !length(v)) d else as.character(v[[1]]) }
  mk <- do.call(rbind, lapply(j$markets %||% list(), function(m) { b <- toupper(g(m, "bias", "NEUTRAL")); if (!b %in% c("UP", "DOWN", "NEUTRAL")) b <- if (grepl("BULL|RISE|HIGHER|LONG|^BUY", b)) "UP" else if (grepl("BEAR|FALL|LOWER|SHORT|^SELL", b)) "DOWN" else "NEUTRAL"
    cf <- suppressWarnings(as.integer(g(m, "confidence", "1"))); ev <- m$key_events %||% list()
    data.frame(market = g(m, "market"), bias = b, confidence = if (is.na(cf)) 1L else max(1L, min(3L, cf)), drivers = g(m, "drivers"),
               key_events = paste(vapply(ev, function(x) trimws(paste(g(x, "day"), g(x, "event"))), ""), collapse = "; "), cancel_if = g(m, "cancel_if"), stringsAsFactors = FALSE) }))
  if (is.null(mk)) mk <- data.frame(market = character(0), bias = character(0), confidence = integer(0), drivers = character(0), key_events = character(0), cancel_if = character(0), stringsAsFactors = FALSE)
  cl <- do.call(rbind, lapply(j$classes %||% list(), function(x) data.frame(class = g(x, "class"), summary = g(x, "summary"), stringsAsFactors = FALSE)))
  src <- do.call(rbind, lapply(j$sources %||% list(), function(x) data.frame(title = g(x, "title"), url = g(x, "url"), stringsAsFactors = FALSE)))
  if (!is.null(sources) && NROW(sources)) src <- unique(rbind(src, data.frame(title = as.character(sources$title %||% ""), url = as.character(sources$url), stringsAsFactors = FALSE)))
  list(week_of = g(j, "week_of"), last_week = g(j, "last_week"), this_week = g(j, "this_week"), classes = cl, markets = mk, sources = src) }

# the row of a market: by epic, by name, or by words they share (e.g. "OIL_CRUDE" ~ "Brent crude oil")
wb_norm <- function(x) gsub("[^a-z0-9]+", " ", tolower(x %||% ""))
wb_alias <- list(oil = c("oil", "brent", "crude", "wti", "oil_crude", "oil crude", "ukoil", "usoil"), gold = c("gold", "xau"), silver = c("silver", "xag"), gas = c("natural gas", "natgas", "gas"),
                 eurusd = c("eurusd", "eur usd", "euro"), gbpusd = c("gbpusd", "gbp usd", "sterling", "cable"), usdjpy = c("usdjpy", "usd jpy", "yen"), us500 = c("us500", "s p 500", "sp500", "spx"),
                 us30 = c("us30", "dow"), uk100 = c("uk100", "ftse"), de40 = c("de40", "dax"), btc = c("bitcoin", "btc"))
wb_market_row <- function(wb, epic, name = "") {
  m <- wb$markets; if (is.null(m) || !nrow(m)) return(NULL); k <- wb_norm(c(epic, name)); mm <- wb_norm(m$market)
  i <- which(mm %in% k | vapply(mm, function(x) any(nzchar(x) & (grepl(x, k[1], fixed = TRUE) | grepl(x, k[2], fixed = TRUE))), TRUE)); if (length(i)) return(m[i[1], , drop = FALSE])
  for (a in wb_alias) { hit <- function(x) any(vapply(a, function(w) grepl(paste0("\\b", w, "\\b"), x), TRUE)); if (hit(paste(k, collapse = " "))) { j <- which(vapply(mm, hit, TRUE)); if (length(j)) return(m[j[1], , drop = FALSE]) } }
  NULL }
# a side against the week's bias: "with", "against" or "neutral" ("no bias" when the market is not in the summary)
wb_fit <- function(side, row) { if (is.null(row) || !nrow(row)) return("no bias"); b <- row$bias[1]; if (b == "NEUTRAL") return("neutral")
  if ((identical(toupper(side), "BUY") && b == "UP") || (identical(toupper(side), "SELL") && b == "DOWN")) "with" else "against" }
wb_line <- function(row) if (is.null(row) || !nrow(row)) "not in this week's summary" else sprintf("%s (confidence %d/3): %s%s", row$bias[1], row$confidence[1], row$drivers[1], if (nzchar(row$cancel_if[1])) paste0(" Cancels if: ", row$cancel_if[1]) else "")
# the text for Claude's scenario prompt and for the Morning Sheet
wb_prompt_text <- function(wb, epic, name = "") { if (is.null(wb)) return(""); r <- wb_market_row(wb, epic, name)
  paste0("WEEKLY TREND SUMMARY (week of ", wb$week_of, ", Claude + web search): ", wb$this_week, "\nThis market's weekly bias: ", wb_line(r),
         "\nRule: a scenario AGAINST the weekly bias is counter-trend: it needs the plan's extra R:R or half size, and you must say why it is still worth taking.") }
# the newest WEEK_BIAS event of this week from cc_events (response_json holds the parsed summary)
wb_from_events <- function(ev, now = Sys.time()) {
  if (is.null(ev) || !nrow(ev) || is.null(ev$event_type)) return(NULL); e <- ev[ev$event_type %in% "WEEK_BIAS" & !is.na(ev$response_json), , drop = FALSE]; if (!nrow(e)) return(NULL)
  e <- e[order(as.character(e$saved_at), decreasing = TRUE), , drop = FALSE]; ws <- format(wb_week_start(now))
  for (i in seq_len(nrow(e))) { j <- tryCatch(jsonlite::fromJSON(e$response_json[i], simplifyVector = TRUE), error = function(err) NULL); if (is.null(j) || !identical(as.character(j$week_of), ws)) next
    j$markets <- as.data.frame(j$markets %||% list(), stringsAsFactors = FALSE); j$classes <- as.data.frame(j$classes %||% list(), stringsAsFactors = FALSE); j$sources <- as.data.frame(j$sources %||% list(), stringsAsFactors = FALSE)
    j$saved_at <- e$saved_at[i]; return(j) }
  NULL }
wb_event_row <- function(wb, id) data.frame(event_id = id, trade_id = NA_character_, event_type = "WEEK_BIAS",
  note = substr(sprintf("Weekly trend summary, week of %s: %s", wb$week_of, paste(sprintf("%s %s", wb$markets$market, wb$markets$bias), collapse = ", ")), 1, 1000),
  response_json = as.character(jsonlite::toJSON(wb[c("week_of", "last_week", "this_week", "classes", "markets", "sources")], auto_unbox = TRUE, dataframe = "rows", null = "null", na = "null")), stringsAsFactors = FALSE)
