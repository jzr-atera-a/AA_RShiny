# tests/test_ig_import.R - IG trades in the statistics and records check; IG CSV import. Run from the app folder.
source("R/utils_ig_import.R"); `%||%` <- function(a, b) if (is.null(a)) b else a
fails <- 0L; n_ <- 0L; ck <- function(w, ok) { n_ <<- n_ + 1L; if (!isTRUE(ok)) { fails <<- fails + 1L; cat("  FAIL", w, "\n") } }
m <- ig_map(ig_read_csv("tests/fixtures/ig_transactions_sample.csv"))
ck("transaction history: 3 deals, funding left out", nrow(m) == 3)
ck("direction from the sign of the size", identical(m$direction, c("SELL", "BUY", "BUY")))
ck("P/L read, thousands separator handled", isTRUE(all.equal(m$pnl, c(-45.5, 62.1, 1020))))
ck("close time read as UTC", format(m$close_ts[1], "%Y-%m-%d %H:%M", tz = "UTC") == "2026-10-29 09:41")
ck("open time read", format(m$open_ts[2], "%H:%M", tz = "UTC") == "11:30")
ck("size made positive", all(m$size > 0))
p <- ig_map(ig_read_csv("tests/fixtures/ig_pl_breakdown_sample.csv"))
ck("profit/loss breakdown: title lines skipped, ';' and decimal commas", nrow(p) == 2 && isTRUE(all.equal(p$open_level, c(6620.5, 6600))) && isTRUE(all.equal(p$pnl, c(-41, 25))))
ck("direction column read", identical(p$direction, c("SELL", "BUY")))
ck("UK local time (BST in October)", format(p$close_ts[1], "%H:%M", tz = "UTC") == "07:15")
ck("reference from the opening ref", identical(p$ref, c("X1", "X2")))
bad <- tempfile(fileext = ".csv"); writeLines(c("a,b,c", "1,2,3"), bad); ck("not an IG file: clear message", grepl("does not look like an IG export", tryCatch(ig_read_csv(bad), error = function(e) conditionMessage(e))))
# already recorded: by reference, or the same market closed within 10 minutes with the same result
ex <- data.frame(trade_id = c("T_APP1", "T_APP2"), deal_reference = c("DIAAAAQ8XYZ1", NA), market = c("Brent", "Oil - Brent Crude"), market_name_raw = NA, asset = NA,
                 exit_ts = as.POSIXct(c("2026-10-29 09:41:00", "2026-10-29 14:09:00"), tz = "UTC"), net_pnl_gbp = c(-45.5, 62.1), stringsAsFactors = FALSE)
mt <- ig_match(m, ex); ck("matched by reference and by time + result", identical(mt, c("T_APP1", "T_APP2", NA)))
r <- ig_new_rows(m, mt); ck("only the new trade becomes a row", NROW(r) == 1 && r$trade_id == "IG_DIAAAAQ8XYZ3" && r$direction == "B" && r$pnl_source == "IG CSV")
ck("no invented stop: result in R left empty", is.null(r$stop1) && grepl("no stop or target", r$notes))
# the IG rows shaped like cc_trades
tr <- data.frame(trade_id = c("IG1", "IG2", "IG2c", "IG3"), parent_trade_id = c(NA, NA, "IG2", NA), status = c("CLOSED", "CLOSED", "CLOSED", "CONFIRMED"), direction = c("B", "S", "S", "B"), asset = "Brent", market = NA,
                 entry_ts = as.POSIXct("2026-10-20 08:00", tz = "UTC") + 0:3 * 86400, entry_price = c(6500, 6600, 6600, 6550), stop1 = c(6480, 6620, 6620, NA), target = c(6540, 6560, 6560, NA),
                 exit_ts = as.POSIXct("2026-10-20 10:00", tz = "UTC") + 0:3 * 86400, exit_price = c(6540, 6620, 6620, NA), net_pnl_gbp = c(40, -20, -20, NA), pnl_source = c("PLATFORM", "CALC", "CALC", NA), initial_risk_gbp = c(20, 20, 20, NA), stringsAsFactors = FALSE)
cc <- ig_as_cc(tr); ck("child rows and non-trades left out", identical(cc$trade_id, c("IG1", "IG2")))
ck("direction, prices and booked / estimated result mapped", identical(cc$direction, c("BUY", "SELL")) && cc$pnl_account_booked[1] == 40 && is.na(cc$pnl_account_booked[2]) && cc$pnl_account_est[2] == -20 && all(cc$source == "IG"))
r_ig <- (cc$exit_level - cc$entry_level) * ifelse(cc$direction == "BUY", 1, -1) / abs(cc$entry_level - cc$stop_initial); ck("result in R from IG points: +2 and -1", isTRUE(all.equal(r_ig, c(2, -1))))
a <- data.frame(trade_id = "CC1", source = "APP", status = "CLOSED", direction = "BUY", entry_level = 65, stop_initial = 64.8, exit_level = 65.4, entry_ts = as.POSIXct("2026-11-02 08:00", tz = "UTC"), exit_ts = as.POSIXct("2026-11-02 09:00", tz = "UTC"), pnl_account_booked = 30, stringsAsFactors = FALSE)
b <- ig_bind(a, cc); ck("Capital.com and IG stacked, missing columns empty", nrow(b) == 3 && all(c("purpose", "trade_id") %in% names(b)) && is.na(b$purpose[1]))
cat(sprintf("%d passed, %d failed\n", n_ - fails, fails)); if (fails) quit(status = 1)
