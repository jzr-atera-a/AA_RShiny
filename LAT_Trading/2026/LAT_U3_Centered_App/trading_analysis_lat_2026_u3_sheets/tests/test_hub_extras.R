# tests/test_hub_extras.R - the improvements taken from the Atera Operations Hub (20 Dec 2026), without Shiny:
#   Claude answers continued when cut at max_tokens (against a stand-in stream), offline BigQuery copies, tables saved as
#   real tables (vector PDF + styled Excel through the save bar), the backup helpers, and the registry rows of the new tabs.
# Run: Rscript tests/test_hub_extras.R
suppressMessages({ library(jsonlite); library(R6) }); `%||%` <- function(a, b) if (is.null(a)) b else a
home <- tempfile("home"); Sys.setenv(LAT_U3_HOME = home)
source("R/app_registry.R"); source("R/utils_save_formats.R"); source("R/utils_app_rules.R"); source("R/utils_table_save.R")
source("R/utils_hub_extras.R"); source("R/utils_table_rich.R"); source("R/utils_bq_backup.R")
fails <- 0; check <- function(ok, m) { cat(if (isTRUE(ok)) "PASS " else "FAIL ", m, "\n"); if (!isTRUE(ok)) fails <<- fails + 1 }

# ---- continuation helpers
a <- "The first part of a long answer ends here with a line"; b <- "ends here with a line, and the rest follows."
check(identical(claude_join_continuation(a, b), "The first part of a long answer ends here with a line, and the rest follows."), "join: a repeated overlap is dropped")
check(identical(claude_join_continuation("Row 1\nRow 2 is long enough", "Row 2 is long enough\nRow 3"), "Row 1\nRow 2 is long enough\nRow 3"), "join: a re-written last line is not doubled")
check(identical(claude_join_continuation("abc", "def"), "abcdef") && identical(claude_join_continuation("abc", ""), "abc"), "join: no overlap -> plain join; empty part -> unchanged")
check(grepl("ends with:\n<<<\n", claude_continue_prompt(strrep("x", 900)), fixed = TRUE) && nchar(claude_continue_prompt(strrep("x", 900))) < 900, "continue prompt carries only the last 400 characters")

# ---- the Claude client continues a cut answer (stand-in for the Anthropic stream)
source("R/utils_trading_pipeline.R", local = TRUE)
src_lines <- readLines("R/utils_api_manager.R", warn = FALSE)
src_lines <- src_lines[!grepl("^library\\((bigrquery|httr|DBI)\\)", src_lines)]   # BigQuery is not installed here and is not used by this call
ok_src <- tryCatch({ eval(parse(text = src_lines), envir = environment()); TRUE }, error = function(e) { cat("  (api manager not loadable here:", conditionMessage(e), ")\n"); FALSE })
if (ok_src && exists("ApiManager")) {
  sse <- function(text, stop) paste0(
    "event: message_start\ndata: ", toJSON(list(type = "message_start", message = list(usage = list(input_tokens = 10))), auto_unbox = TRUE), "\n\n",
    "event: content_block_start\ndata: ", toJSON(list(type = "content_block_start", index = 0, content_block = list(type = "text", text = "")), auto_unbox = TRUE), "\n\n",
    "event: content_block_delta\ndata: ", toJSON(list(type = "content_block_delta", index = 0, delta = list(type = "text_delta", text = text)), auto_unbox = TRUE), "\n\n",
    "event: content_block_stop\ndata: ", toJSON(list(type = "content_block_stop", index = 0), auto_unbox = TRUE), "\n\n",
    "event: message_delta\ndata: ", toJSON(list(type = "message_delta", delta = list(stop_reason = stop), usage = list(output_tokens = 5)), auto_unbox = TRUE), "\n\n")
  replies <- list(list(400, '{"type":"error","error":{"type":"invalid_request_error","message":"max_tokens: 64000 > 32000, which is the maximum allowed"}}'),
                  list(200, sse("Part one of the weekly summary ends with the oil market note", "max_tokens")),
                  list(200, sse("ends with the oil market note. Part two: gold and FX.", "end_turn")))
  bodies <- list(); k <- 0
  fake_stream <- function(url, fun, handle) { k <<- k + 1; r <- replies[[k]]; fun(charToRaw(r[[2]])); list(status_code = r[[1]]) }
  old <- curl::curl_fetch_stream; old_opt <- curl::handle_setopt
  utils::assignInNamespace("handle_setopt", function(handle, ..., .list = list()) { a <- list(...); if (!is.null(a$postfields)) bodies[[length(bodies) + 1]] <<- fromJSON(a$postfields, simplifyVector = FALSE); old_opt(handle, ..., .list = .list) }, "curl")
  utils::assignInNamespace("curl_fetch_stream", fake_stream, "curl")
  am <- ApiManager$new(); am$claude_authenticated <- TRUE; am$claude_api_key <- "sk-test"
  r <- tryCatch(am$call_claude_web("Summarise this week", enable_web_search = TRUE), error = function(e) e)
  utils::assignInNamespace("curl_fetch_stream", old, "curl"); utils::assignInNamespace("handle_setopt", old_opt, "curl")
  check(!inherits(r, "error"), paste("call_claude_web returned", if (inherits(r, "error")) conditionMessage(r) else "an answer"))
  if (!inherits(r, "error")) {
    check(identical(r$text, "Part one of the weekly summary ends with the oil market note. Part two: gold and FX."), "the cut answer was continued and joined without repeating the overlap")
    check(r$continued == 1 && isTRUE(r$complete) && identical(r$stop_reason, "end_turn"), "result says: 1 continuation, complete")
    check(bodies[[1]]$max_tokens == 64000 && bodies[[2]]$max_tokens == 32000, "64,000 tokens asked first, lowered once when the model refused")
    check(!is.null(bodies[[2]]$tools) && is.null(bodies[[3]]$tools), "web search on the first request, not on the continuation")
    check(length(bodies[[3]]$messages) == 3 && bodies[[3]]$messages[[2]]$role == "assistant" && grepl("cut off", bodies[[3]]$messages[[3]]$content), "the continuation sends the answer so far and the continue prompt")
  }
} else check(FALSE, "ApiManager available for the continuation test")

# ---- offline copies
df <- data.frame(trade_id = c("t1", "t2"), pnl = c(12.5, -3), stringsAsFactors = FALSE)
check(isTRUE(hub_cache_put("cc_trades", df)) && file.exists(hub_cache_file("cc_trades")), "offline copy written after a read")
g <- hub_cache_get("cc_trades")
check(identical(as.data.frame(g)[, 1:2], df) && inherits(attr(g, "offline_at"), "POSIXct"), "offline copy read back, with the time it was made")
check(identical(hub_offline_tables()$table, "cc_trades"), "the table is listed as shown from its offline copy")
hub_offline_clear("cc_trades"); check(nrow(hub_offline_tables()) == 0 && nrow(hub_cache_list()) == 1, "a later good read clears the offline flag; the copy stays")
check(is.null(hub_cache_get("never_read")), "no copy -> NULL (the table stays empty, as before)")

# the store uses the copy when BigQuery fails (trading_ store, as wired in R/utils_trading_records.R)
source("R/utils_trading_records.R", local = TRUE)
calls <- 0; good <- TRUE
be <- list(connected = function() TRUE, ensure = function() TRUE, write = function(n, d) TRUE,
           read = function(n) { calls <<- calls + 1; if (good) tr_coerce(n, data.frame(setting_key = "k1", setting_value = "v1", stringsAsFactors = FALSE)) else stop("Could not resolve host: bigquery.googleapis.com") })
st <- tr_make_store(be); x1 <- st$read("settings")
st2 <- tr_make_store(be); good <- FALSE; x2 <- st2$read("settings")
check(nrow(x1) == 1 && nrow(x2) == 1 && identical(x2$setting_value, "v1"), "trading store: a failed read shows the last copy instead of an empty table")
check("trading_settings" %in% hub_offline_tables()$table, "trading store: the table is marked as offline")

# ---- tables saved as real tables
big <- data.frame(Date = sprintf("2026-11-%02d", rep(1:30, 3))[1:80], Market = rep(c("Brent", "Gold", "GBP/USD", "FTSE 100"), 20),
                  Direction = rep(c("BUY", "SELL"), 40), Entry = round(seq(70, 90, length.out = 80), 2), Stop = round(seq(69, 89, length.out = 80), 2),
                  Target = round(seq(72, 92, length.out = 80), 2), `P&L GBP` = round(sin(1:80) * 40, 2), Strategy = rep(c("Pivot bounce", "Holy Grail pullback", "News straddle", "Breakout"), 20),
                  Notes = rep("Entry on the retest of the pivot after the 08:00 open; stop under the swing low; https://www.example.org/research/notes/long-link", 80),
                  check.names = FALSE, stringsAsFactors = FALSE)
tb <- rt_from_df(big, "80 rows, 9 columns.")
check(tb$ncol == 9 && length(tb$rows) == 81 && tb$rows[[1]][[1]]$h && tb$rows[[1]][[1]]$bg == "#008A82", "rt_from_df: header row (teal) + every row")
check(tb$rows[[2]][[4]]$al == "r" && tb$rows[[2]][[2]]$al == "l" && tb$rows[[3]][[2]]$bg == "#EEF7F6", "rt_from_df: numbers right-aligned, banded rows")
out <- tempfile("save"); fs <- tsv_write(big, "Trade Blotter", c("PDF", "Excel", "CSV"), paste0(out, ".zip"))
ex <- tempfile("unz"); utils::unzip(paste0(out, ".zip"), exdir = ex); got <- list.files(ex, full.names = TRUE)
pdf <- grep("\\.pdf$", got, value = TRUE); xl <- grep("\\.xlsx$", got, value = TRUE)
check(length(pdf) == 1 && length(xl) == 1, "save bar: PDF + Excel + CSV in one zip")
if (length(pdf) && nzchar(Sys.which("pdftotext"))) {
  txt <- system2("pdftotext", c("-layout", shQuote(pdf), "-"), stdout = TRUE)
  info <- system2("pdfinfo", shQuote(pdf), stdout = TRUE)
  pages <- as.integer(sub("Pages:\\s+", "", grep("^Pages:", info, value = TRUE)))
  size <- grep("^Page size:", info, value = TRUE)
  check(pages >= 2 && any(grepl("Holy Grail", txt)) && sum(grepl("Pivot bounce", txt)) == 20, sprintf("PDF: selectable text, every row there (%d pages)", pages))
  check(grepl("(841|842)(\\.[0-9]+)? x 595", size), paste("PDF: landscape for a 9-column table:", sub("Page size:\\s+", "", size)))
  check(sum(grepl("^\\s*Date\\s", txt)) >= pages - 1 || sum(grepl("Date", txt)) >= pages, "PDF: header row repeated on the pages")
}
if (length(xl)) {
  w <- openxlsx::read.xlsx(xl, colNames = TRUE)
  check(nrow(w) == 80 && identical(names(w)[7], "P&L.GBP"), "Excel: every row, header kept")
  sx <- paste(readLines(unz(xl, "xl/styles.xml"), warn = FALSE), collapse = "")
  check(grepl("FF008A82", sx, ignore.case = TRUE) && grepl("FFEEF7F6", sx, ignore.case = TRUE), "Excel: teal header and banded rows")
}

# ---- backup helpers
check(bqb_size(0) == "0 B" && bqb_size(1536) == "1.5 KB" && bqb_size(5 * 1024^3) == "5.0 GB", "sizes")
f <- list(list(name = "trade_id", type = "STRING", mode = "NULLABLE"), list(name = "pnl", type = "FLOAT64", mode = "NULLABLE"), list(name = "won", type = "BOOL", mode = "NULLABLE"))
check(grepl('CREATE TABLE IF NOT EXISTS "business_strategy"."cc_trades"', bqb_ddl("pg", "business_strategy", "cc_trades", f), fixed = TRUE) &&
      grepl("`pnl` DOUBLE", bqb_ddl("my", "business_strategy", "cc_trades", f), fixed = TRUE), "DDL for PostgreSQL and MySQL")
cols <- list(bqb_text(c("it's", NA), f[[1]]), bqb_text(c(1.5, NA), f[[2]]), bqb_text(c(TRUE, FALSE), f[[3]]))
check(identical(bqb_tuples(cols, f, "pg"), c("('it''s', 1.5, TRUE)", "(NULL, NULL, FALSE)")) && identical(bqb_tuples(cols, f, "my")[1], "('it\\'s', 1.5, 1)"), "INSERT values quoted per dialect, NULLs kept")

# ---- the new tabs are in the menu registry (search finds them)
check(all(c("tables_check_tab", "db_backup_tab") %in% app_registry$tab_id) && app_tab_target("db_backup_tab") == "db_backup" && app_tab_target("tables_check_tab") == "tables_check", "registry: Tables Check and Database Stats & Backup open their menu items")

cat(if (fails == 0) "\nALL PASS\n" else sprintf("\n%d FAILED\n", fails)); quit(status = if (fails == 0) 0 else 1)
