# R/utils_ig_import.R - 24 Dec 2026: IG trades next to the Capital.com ones.
# (1) ig_as_cc(): the IG rows the app keeps in trading_trades, shaped like cc_trades, so that the statistics and the
#     records check count every trade, not only the Capital.com half.
# (2) IG's own CSV export of closed trades (Transaction history, or the profit/loss breakdown): columns are found by
#     their names, the rows that are not deals (funding, interest, deposits) are left out, and only trades that are not
#     already recorded become new rows of trading_trades (entry_source "IG CSV"). Nothing is saved without the user's click.
# Pure functions, no Shiny. Tests: tests/test_ig_import.R.

ig_num <- function(x) { x <- gsub("[^0-9.,()+-]", "", as.character(x)); neg <- grepl("^\\(.*\\)$", x); x <- gsub("[()]", "", x)
  x <- ifelse(grepl(",[0-9]{1,2}$", x) & !grepl("\\.", x), sub(",", ".", x), gsub(",", "", x)); v <- suppressWarnings(as.numeric(x)); ifelse(neg, -abs(v), v) }
ig_time <- function(x, utc = FALSE) { x <- trimws(as.character(x)); tz <- if (utc) "UTC" else "Europe/London"; out <- as.POSIXct(rep(NA_real_, length(x)), origin = "1970-01-01", tz = "UTC")
  for (f in c("%Y-%m-%dT%H:%M:%OS", "%Y-%m-%d %H:%M:%OS", "%d/%m/%Y %H:%M:%OS", "%d/%m/%Y %H:%M", "%d/%m/%y %H:%M:%OS", "%d/%m/%y %H:%M", "%d-%m-%Y %H:%M:%OS", "%d-%m-%Y %H:%M", "%Y/%m/%d %H:%M:%OS", "%d/%m/%Y", "%Y-%m-%d")) {
    k <- is.na(out) & nzchar(x); if (!any(k)) break; v <- as.POSIXct(x[k], format = f, tz = tz); out[k] <- v }
  out }

# column names IG uses in its exports (lower case, spaces and punctuation removed)
ig_alias <- list(close_ts = c("dateutc", "closedateutc", "closedate", "closingdate", "dateclosed", "closed", "closetime", "date"), open_ts = c("opendateutc", "opendate", "openingdate", "dateopened", "opened", "opentime"),
  market = c("marketname", "market", "instrument", "epic", "name"), ref = c("reference", "openingref", "openingreference", "dealid", "dealreference", "ref", "closingref"),
  open_level = c("openlevel", "openingprice", "openinglevel", "openprice", "open"), close_level = c("closelevel", "closingprice", "closinglevel", "closeprice", "close"),
  size = c("size", "amount", "quantity", "stake", "units"), direction = c("direction", "buysell", "side", "dealtype"),
  pnl = c("plamount", "profitloss", "profitandloss", "pl", "netpl", "grosspl", "result", "pnl"), currency = c("currencyisocode", "currency", "ccy"), type = c("transactiontype", "type", "summary", "activity"))
ig_key <- function(x) gsub("[^a-z0-9]", "", tolower(x))

# reads the file; IG files can start with a few title lines: the header is the first line with 3 or more known names
ig_read_csv <- function(path) { l <- readLines(path, warn = FALSE, encoding = "UTF-8"); l <- sub("^\ufeff", "", l); if (!length(l)) stop("The file is empty.")
  known <- unique(unlist(ig_alias)); sep <- if (sum(grepl(";", l[1:min(5, length(l))])) > sum(grepl(",", l[1:min(5, length(l))]))) ";" else ","
  hit <- vapply(l[1:min(30, length(l))], function(z) sum(ig_key(strsplit(z, sep, fixed = TRUE)[[1]]) %in% known), 0L); h <- which(hit >= 3)[1]
  if (is.na(h)) stop("This does not look like an IG export: no line with the usual column names (date, market, opening and closing price, profit/loss).")
  utils::read.csv(text = paste(l[h:length(l)], collapse = "\n"), sep = sep, check.names = FALSE, stringsAsFactors = FALSE, colClasses = "character") }

# one row per closed deal: open / close time, market, reference, direction, size, levels, P/L
ig_map <- function(df) { k <- ig_key(names(df)); col <- function(a) { i <- match(ig_alias[[a]], k); i <- i[!is.na(i)][1]; if (is.na(i)) rep(NA_character_, nrow(df)) else df[[i]] }
  found <- vapply(names(ig_alias), function(a) any(ig_alias[[a]] %in% k), TRUE); need <- c("close_level", "pnl", "market")
  if (!all(found[need])) stop(sprintf("Columns not found: %s. Send the file so the importer can learn this layout.", paste(c(close_level = "closing price", pnl = "profit/loss", market = "market")[need[!found[need]]], collapse = ", ")))
  ty <- tolower(col("type")); deal <- is.na(ty) | !nzchar(ty) | !grepl("interest|funding|deposit|withdraw|transfer|fee|commission|dividend|cash|charge|adjust", ty)
  utc_c <- any(c("dateutc", "closedateutc") %in% k[match(ig_alias$close_ts, k, nomatch = 0)]); utc_o <- "opendateutc" %in% k
  sz <- ig_num(col("size")); dir_raw <- toupper(trimws(col("direction"))); o <- ig_num(col("open_level")); c1 <- ig_num(col("close_level")); pl <- ig_num(col("pnl"))
  dir <- ifelse(grepl("^(B|BUY|LONG)", dir_raw), "BUY", ifelse(grepl("^(S|SELL|SHORT)", dir_raw), "SELL", NA))
  dir <- ifelse(is.na(dir) & is.finite(sz) & sz < 0, "SELL", dir); dir <- ifelse(is.na(dir) & is.finite(sz) & sz > 0 & any(sz < 0, na.rm = TRUE), "BUY", dir)
  dir <- ifelse(is.na(dir) & is.finite(o) & is.finite(c1) & is.finite(pl) & c1 != o & pl != 0, ifelse(sign(c1 - o) == sign(pl), "BUY", "SELL"), dir)
  out <- data.frame(ref = trimws(col("ref")), open_ts = ig_time(col("open_ts"), utc_o), close_ts = ig_time(col("close_ts"), utc_c), market = trimws(col("market")), direction = dir, size = abs(sz),
                    open_level = o, close_level = c1, pnl = pl, currency = toupper(trimws(col("currency"))), stringsAsFactors = FALSE)
  out <- out[deal & is.finite(out$close_level) & is.finite(out$pnl) & nzchar(out$market %||% ""), , drop = FALSE]; rownames(out) <- NULL; out }

# which of them are new: same reference, or the same market closed within 10 minutes with the same result (to 5p)
ig_match <- function(m, existing) { if (is.null(existing) || !NROW(existing)) return(rep(NA_character_, nrow(m))); ex <- existing
  ref <- as.character(ex$deal_reference %||% rep(NA, nrow(ex))); mk <- tolower(paste(ex$market %||% "", ex$market_name_raw %||% "", ex$asset %||% "")); et <- as.numeric(ex$exit_ts); pl <- suppressWarnings(as.numeric(ex$net_pnl_gbp))
  vapply(seq_len(nrow(m)), function(i) { if (nzchar(m$ref[i] %||% "") && !is.na(m$ref[i])) { j <- which(ref %in% m$ref[i]); if (length(j)) return(ex$trade_id[j[1]]) }
    w <- strsplit(tolower(m$market[i]), "[^a-z0-9]+")[[1]]; w <- w[nchar(w) >= 4]
    j <- which(is.finite(et) & abs(et - as.numeric(m$close_ts[i])) <= 600 & is.finite(pl) & abs(pl - m$pnl[i]) <= 0.05 & (if (length(w)) vapply(mk, function(z) any(vapply(w, grepl, TRUE, x = z, fixed = TRUE)), TRUE) else TRUE))
    if (length(j)) ex$trade_id[j[1]] else NA_character_ }, "") }

# new trading_trades rows (entry_source "IG CSV"); the stop and target are not in IG's export, so the result in R stays empty
ig_new_rows <- function(m, matched) { k <- is.na(matched); m <- m[k, , drop = FALSE]; if (!nrow(m)) return(NULL)
  id <- ifelse(!is.na(m$ref) & nzchar(m$ref), paste0("IG_", gsub("[^A-Za-z0-9]", "", m$ref)), paste0("IG_", format(m$close_ts, "%Y%m%d%H%M%S", tz = "UTC"), "_", substr(ig_key(m$market), 1, 8)))
  dur <- as.numeric(difftime(m$close_ts, m$open_ts, units = "hours"))
  data.frame(trade_id = id, record_version = 1L, status = "CLOSED", asset = m$market, market = m$market, market_name_raw = m$market, direction = ifelse(m$direction %in% "BUY", "B", ifelse(m$direction %in% "SELL", "S", NA)),
    entry_ts = m$open_ts, entry_price = m$open_level, exit_ts = m$close_ts, exit_price = m$close_level, net_pnl_gbp = m$pnl, pnl_source = "IG CSV", duration_hours = ifelse(is.finite(dur) & dur >= 0, dur, NA_real_),
    entry_source = "IG CSV", deal_reference = ifelse(nzchar(m$ref %||% ""), m$ref, NA), stake_per_pip_gbp = m$size, verified_by_user = FALSE,
    notes = "Imported from IG's CSV export. IG's export has no stop or target: type the opening stop in the IG trade record to get the result in R.", stringsAsFactors = FALSE) }

# the IG rows of trading_trades shaped like cc_trades (only the columns the statistics and the records check use)
ig_as_cc <- function(tr) { if (is.null(tr) || !NROW(tr)) return(NULL); g <- function(k) if (is.null(tr[[k]])) rep(NA, nrow(tr)) else tr[[k]]; num <- function(k) suppressWarnings(as.numeric(g(k)))
  tr <- tr[is.na(g("parent_trade_id")) & toupper(as.character(g("status"))) %in% c("OPEN", "CLOSED"), , drop = FALSE]; if (!nrow(tr)) return(NULL)
  pl <- num("net_pnl_gbp"); src <- toupper(as.character(g("pnl_source"))); booked <- src %in% c("PLATFORM", "IG CSV")
  closed <- toupper(as.character(g("status"))) == "CLOSED"; mk <- ifelse(!is.na(g("market")) & nzchar(as.character(g("market"))), as.character(g("market")), as.character(g("asset")))
  data.frame(trade_id = as.character(g("trade_id")), source = "IG", environment = ifelse(g("is_demo") %in% TRUE, "DEMO", ifelse(g("is_demo") %in% FALSE, "LIVE", NA_character_)), account_currency = "GBP",
    epic = mk, market_name = mk, direction = ifelse(toupper(as.character(g("direction"))) %in% c("B", "BUY"), "BUY", ifelse(toupper(as.character(g("direction"))) %in% c("S", "SELL"), "SELL", NA_character_)),
    size = num("stake_per_pip_gbp"), status = ifelse(closed, "CLOSED", "OPEN"), placed_ts = g("entry_ts"), entry_ts = g("entry_ts"), entry_level = num("entry_price"), stop_initial = num("stop1"), stop_level = num("stop1"),
    target_level = num("target"), exit_ts = g("exit_ts"), exit_level = num("exit_price"), exit_code = as.character(g("exit_code")), pnl_account_booked = ifelse(booked, pl, NA_real_), pnl_account_est = ifelse(booked, NA_real_, pl),
    risk_account = num("initial_risk_gbp"), purpose = as.character(g("trade_purpose")), strategy = as.character(g("strategy")), mood_entry = num("mood_entry"), deal_reference = as.character(g("deal_reference")), group_id = NA_character_, stringsAsFactors = FALSE) }

# two trade tables with different columns stacked (missing columns filled with NA)
ig_bind <- function(a, b) { if (is.null(a) || !NROW(a)) return(b); if (is.null(b) || !NROW(b)) return(a); nm <- union(names(a), names(b))
  for (k in setdiff(nm, names(a))) a[[k]] <- NA; for (k in setdiff(nm, names(b))) b[[k]] <- NA
  for (k in nm) if (inherits(a[[k]], "POSIXct") || inherits(b[[k]], "POSIXct")) { a[[k]] <- as.POSIXct(a[[k]], origin = "1970-01-01", tz = "UTC"); b[[k]] <- as.POSIXct(b[[k]], origin = "1970-01-01", tz = "UTC") }
  rbind(a[, nm, drop = FALSE], b[, nm, drop = FALSE]) }
