# tests/test_morning_week.R - this week's trend printed on the Morning Sheet (24 Dec 2026). Run from the app folder.
suppressMessages(source("global.R")); fails <- 0L; n_ <- 0L; ck <- function(w, ok) { n_ <<- n_ + 1L; if (!isTRUE(ok)) { fails <<- fails + 1L; cat("  FAIL", w, "\n") } }
txt <- function(f) { x <- officer::docx_summary(officer::read_docx(f)); paste(x$text, collapse = "\n") }
sheet <- data.frame(sheet_id = "MS1", sheet_date = as.Date("2026-12-22"), dow_price = 48210, dow_change_pct = 0.4, dow_change_pts = 190, nikkei_price = 39100, nikkei_change_pct = -0.2, nikkei_change_pts = -80,
                    overnight_news = "Oil steady after OPEC+ comments.", overnight_calendar = "", todays_releases = "15:30 EIA crude stocks", releases_in_window = "15:30 EIA crude stocks", stringsAsFactors = FALSE)
lv <- data.frame(sheet_id = character(0)); ev <- wb_event_row(list(week_of = "2026-12-21", last_week = "Brent fell 3%.", this_week = "Thin holiday trading; inventories on Tuesday.",
  classes = data.frame(class = "Commodities", summary = "Oil soft"), markets = data.frame(market = c("Brent crude", "Gold"), bias = c("DOWN", "UP"), confidence = c(2L, 1L), drivers = c("supply above demand", "lower yields"), cancel_if = c("a close above 64", ""), stringsAsFactors = FALSE),
  sources = data.frame(title = "x", url = "https://example.com")), "EV1"); ev$saved_at <- Sys.time()
wk <- wb_from_events(ev, now = as.POSIXct("2026-12-22 12:00", tz = "Europe/London"))
ck("the week's summary is found for a day of that week", !is.null(wk) && wk$week_of == "2026-12-21")
ck("not for a day of another week", is.null(wb_from_events(ev, now = as.POSIXct("2026-12-29 12:00", tz = "Europe/London"))))
l <- tr_week_lines(wk); ck("lines: heading, summary and one line per market", length(l) == 4 && grepl("DOWN \\(confidence 2/3\\) - supply above demand. Cancels if: a close above 64", l[3]))
ck("the sheet names no AI", !any(grepl("Claude|AI\\b", l)))
f1 <- tempfile(fileext = ".docx"); tr_morning_docx(sheet, lv, "Jose F Zubizarreta", f1, week = wk); t1 <- txt(f1)
ck(sprintf("course template (%s): trend printed after the news", if (tr_tpl_available("Morning_Sheet_Template.docx")) "found" else "NOT found"), grepl("This week's trend", t1) && grepl("Brent crude: DOWN", t1) && regexpr("Oil steady", t1) < regexpr("This week's trend", t1))
f2 <- tempfile(fileext = ".docx"); tr_morning_basic(sheet, lv, "Jose F Zubizarreta", f2, week = wk); t2 <- txt(f2)
ck("plain layout: own heading and the markets", grepl("This week's trend", t2) && grepl("Gold: UP", t2) && grepl("Source: \\(week of 21/12/2026", t2))
f3 <- tempfile(fileext = ".docx"); tr_morning_docx(sheet, lv, "Jose F Zubizarreta", f3); ck("without a summary: nothing added", !grepl("This week's trend", txt(f3)))
cat(sprintf("%d passed, %d failed\n", n_ - fails, fails)); if (fails) quit(status = 1)
