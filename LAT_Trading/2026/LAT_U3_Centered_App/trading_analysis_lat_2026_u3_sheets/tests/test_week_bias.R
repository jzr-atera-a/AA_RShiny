# tests/test_week_bias.R - Improvement #3, this week's trend summary (R/utils_week_bias.R) and its plan rule
# (R/utils_cc_plan.R cc_plan_check). No Shiny needed. Run: Rscript tests/test_week_bias.R
suppressMessages(library(jsonlite)); `%||%` <- function(a, b) if (is.null(a)) b else a
source("R/utils_week_bias.R"); source("R/utils_vol_rules.R"); source("R/utils_cc_plan.R")
pass <- 0L; fail <- 0L; ok <- function(c, m) { if (isTRUE(c)) { pass <<- pass + 1L; cat("  ok  ", m, "\n") } else { fail <<- fail + 1L; cat("  FAIL", m, "\n") } }
now <- as.POSIXct("2026-12-16 09:30", tz = "Europe/London")   # a Wednesday
ok(format(wb_week_start(now)) == "2026-12-14" && format(wb_week_start(as.POSIXct("2026-12-14 00:30", tz = "Europe/London"))) == "2026-12-14", "the week starts on the UK Monday")
p <- wb_prompt(c("Brent crude oil", "Gold", " ", "EUR/USD"), now)
ok(grepl("Brent crude oil, Gold, EUR/USD", p) && grepl("\"week_of\": \"2026-12-14\"", p) && grepl("LAST week", p) && grepl("cancel", p) && grepl("JSON only", p), "prompt: markets, week, last / this week, cancel level, JSON")
reply <- paste0("Here you are:\n```json\n", toJSON(list(week_of = "2026-12-14", last_week = "Oil fell on OPEC supply.", this_week = "Fed on Wednesday.",
  classes = list(list(class = "commodities", summary = "Oil weak.")),
  markets = list(list(market = "Brent crude oil", bias = "bearish", confidence = 3, drivers = "OPEC+ output up, inventories rising.", key_events = list(list(day = "Wed", event = "EIA inventories")), cancel_if = "a daily close above 66.00"),
                 list(market = "Gold", bias = "UP", confidence = 5, drivers = "Rate cut hopes.", key_events = list(), cancel_if = ""),
                 list(market = "EUR/USD", bias = "sideways", confidence = 1, drivers = "Mixed.", key_events = list(), cancel_if = "")),
  sources = list(list(title = "Reuters oil", url = "https://www.reuters.com/oil"))), auto_unbox = TRUE), "\n```\nDone.")
w <- wb_parse(reply, data.frame(url = "https://www.ft.com/x", title = "FT", kind = "cited"))
ok(!is.null(w) && nrow(w$markets) == 3 && identical(w$markets$bias, c("DOWN", "UP", "NEUTRAL")), "bias words normalised: bearish -> DOWN, sideways -> NEUTRAL")
ok(w$markets$confidence[2] == 3L && w$markets$key_events[1] == "Wed EIA inventories" && nrow(w$sources) == 2, "confidence kept in 1-3, key events joined, the search's own sources added")
ok(is.null(wb_parse("no json here")) && is.null(wb_parse("")), "no JSON = no summary")
r <- wb_market_row(w, "OIL_CRUDE", "Oil - Brent Crude"); ok(!is.null(r) && r$market == "Brent crude oil", "OIL_CRUDE / 'Oil - Brent Crude' finds 'Brent crude oil'")
ok(wb_market_row(w, "GOLD", "Gold")$market == "Gold" && wb_market_row(w, "EURUSD", "EUR/USD")$market == "EUR/USD" && is.null(wb_market_row(w, "US500", "US 500")), "epics and names matched; a market not covered gives none")
ok(wb_fit("SELL", r) == "with" && wb_fit("BUY", r) == "against" && wb_fit("BUY", wb_market_row(w, "EURUSD", "EUR/USD")) == "neutral" && wb_fit("BUY", NULL) == "no bias", "with / against / neutral / no bias")
ok(grepl("DOWN \\(confidence 3/3\\).*Cancels if: a daily close above 66.00", wb_line(r)), "the line shown and sent: bias, confidence, drivers, cancel level")
pt <- wb_prompt_text(w, "OIL_CRUDE", "Brent"); ok(grepl("week of 2026-12-14", pt) && grepl("AGAINST the weekly bias is counter-trend", pt) && grepl("DOWN", pt), "the text for Claude's scenario prompt")
# saved and read back from cc_events
ev <- wb_event_row(w, "EV_1"); ev$saved_at <- "2026-12-14T08:00:00Z"
old <- ev; old$event_id <- "EV_0"; old$saved_at <- "2026-12-07T08:00:00Z"; old$response_json <- sub("2026-12-14", "2026-12-07", old$response_json)
other <- data.frame(event_id = "EV_9", trade_id = NA, event_type = "QUIZ", note = "x", response_json = "{}", saved_at = "2026-12-15T08:00:00Z")
evs <- rbind(old, ev[names(old)], other[names(old)]); w2 <- wb_from_events(evs, now)
ok(!is.null(w2) && w2$week_of == "2026-12-14" && nrow(w2$markets) == 3 && w2$markets$bias[1] == "DOWN", "this week's summary read back from the events (last week's ignored)")
ok(is.null(wb_from_events(evs, as.POSIXct("2026-12-22 09:00", tz = "Europe/London"))), "a new week: no summary until it is written again")
ok(nchar(ev$note) < 1000 && grepl("Brent crude oil DOWN", ev$note), "event note readable in the log")
# the plan rule
row <- function(rule, ok, detail) data.frame(rule = rule, ok = ok, detail = detail, stringsAsFactors = FALSE)
base <- list(epic = "OIL_CRUDE", markets = "OIL_CRUDE", from = "07:00", to = "20:00", now = now, max_day = 3, n_today = 0, max_loss_pct = 2, balance = 10000, pnl_today = 0,
             side = "BUY", d = "UP", h4 = "UP", fit = "with", min_rrr = 1.5, ctr_extra = 0.5, rrr = 1.6, size = 2, plan_size = 4, news = NULL, rules = character(0), ticks = logical(0))
wrow <- function(p) { pc <- cc_plan_check(p); pc[grepl("^This week's bias", pc$rule), , drop = FALSE] }
x <- base; ok(!nrow(wrow(x)), "no weekly data passed: no rule row (older callers unchanged)")
x <- base; x$size <- 4; x$wk_fit <- "against"; x$wk_text <- wb_line(r); x$modes <- list(wkbias = "warn"); a1 <- wrow(x)
ok(nrow(a1) == 1 && identical(a1$ok, FALSE) && a1$mode == "warn" && grepl("needs R:R 2.00 or more, or half size \\(2 or less\\)", a1$detail), "a BUY against a DOWN week: fails, as a warning, asks for R:R 2.00 or half size")
x$rrr <- 2.1; ok(isTRUE(wrow(x)$ok), "enough R:R: passes"); x$rrr <- 1.6; x$size <- 2; x$max_size <- 4; ok(isTRUE(wrow(x)$ok), "half the size you set: passes")
x <- base; x$wk_fit <- "against"; x$wk_text <- "DOWN"; x$modes <- list(wkbias = "block"); ok(wrow(x)$mode == "block", "Setup can make it block")
x$modes <- list(wkbias = "off"); ok(is.na(wrow(x)$ok) && grepl("switched off", wrow(x)$detail), "or switch it off")
x <- base; x$wk_fit <- "with"; x$wk_text <- "UP"; ok(isTRUE(wrow(x)$ok), "with the week's bias: passes")
x <- base; x$wk_fit <- "no summary"; ok(is.na(wrow(x)$ok) && grepl("no weekly summary yet", wrow(x)$detail), "no summary written yet: not checked, and says where to write it")
ok("wkbias" %in% names(cc_plan_mode_rules), "the rule has its Block / Warn / Off choice in Setup")
cat(sprintf("\n%d passed, %d failed\n", pass, fail)); if (fail == 0) cat("ALL WEEK BIAS CHECKS PASSED\n"); quit(status = if (fail == 0) 0 else 1)
