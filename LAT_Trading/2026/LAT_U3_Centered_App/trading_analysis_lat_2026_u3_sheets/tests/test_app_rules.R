# tests/test_app_rules.R - Today, Keys Folder, App Lock & Audit, Session Logs (R/utils_app_rules.R) and the table save bar
# (R/utils_table_save.R) without Shiny: the same rules as the phone's tool/t_guide.dart. Run: Rscript tests/test_app_rules.R
suppressMessages(library(jsonlite)); `%||%` <- function(a, b) if (is.null(a)) b else a
home <- tempfile("home"); Sys.setenv(LAT_U3_HOME = home)
source("R/app_registry.R"); source("R/utils_save_formats.R"); source("R/utils_app_rules.R"); source("R/utils_table_save.R")
fails <- 0; check <- function(ok, m) { cat(if (isTRUE(ok)) "PASS " else "FAIL ", m, "\n"); if (!isTRUE(ok)) fails <<- fails + 1 }
# Today (same lines and order as lib/core/app_rules.dart todayAttention)
a <- app_today_attention(pending = 3, errors = c("[BigQuery] write failed: x"), keys_found = FALSE, missing_keys = "Claude", weak_topics = c("Fibonacci", "RSI", "MACD", "OBV"), wrong = 2)
check(identical(a$title, c("No keys folder found", "Claude key not found", "3 record(s) waiting for BigQuery", "1 error(s) in this run's log", "Quiz topics to revise: 4", "2 quiz question(s) to review")), "Today: the six attention lines in the phone's order")
check(identical(a$detail[5], "Fibonacci, RSI, MACD") && identical(a$tab, c("keys_folder_tab", "keys_folder_tab", "today", "session_logs", "quiz_progress", "quiz_mistakes")), "Today: details and the tabs they open")
check(nrow(app_today_attention()) == 0, "Today: nothing when all is well")
check(identical(app_is_error_line(c("Save failed", "an Error here", "errors are fine?", "terror", "all good")), c(TRUE, TRUE, FALSE, FALSE, FALSE)), "error lines: the phone's word rule")
check(app_tab_target("today") == "app_today" && app_tab_target("keys_folder_tab") == "keys_folder" && app_tab_target("session_logs") == "session_logs" && app_tab_target("desk_f") == "trading_records" && app_tab_target("weekly_tab") == "pattern_matrix" && app_tab_target("quiz_mistakes") == "course_quiz", "registry tabs open the right R menu item")
check(all(vapply(unique(app_registry$tab_id), function(t) nzchar(app_tab_target(t)), TRUE)), sprintf("every one of the %d registry tabs has a menu item", length(unique(app_registry$tab_id))))
# recent tabs and prefs
check(identical(app_add_recent("c", c("a", "c", "b")), c("c", "a", "b")) && length(app_add_recent("z", letters)) == 8, "recent tabs: newest first, no repeats, at most 8")
app_prefs_set(recent = list("x", "y")); check(identical(unlist(app_prefs()$recent), c("x", "y")) && app_prefs()$keep_logs == 8, "prefs saved and read back with defaults")
# Keys Folder
kd <- file.path(home, "keys"); dir.create(kd); writeLines(toJSON(list(type = "service_account", private_key = "k", project_id = "p"), auto_unbox = TRUE), file.path(kd, "atera-2-abcdef.json")); writeLines("sk-ant-123456789", file.path(kd, "ap_claude_1_line.txt"))
ks <- app_keys_status(kd); check(ks$found && ks$table$Status[ks$table$Service == "BigQuery"] != "not found" && ks$table$Status[ks$table$Service == "Claude"] != "not found" && !length(ks$missing), "keys folder: BigQuery and Claude found")
check(!any(grepl("sk-ant-123456789", unlist(ks$table)), fixed = FALSE) && app_mask("sk-ant-123456789") == "sk-a******6789", "keys are masked, never shown in full")
ks2 <- app_keys_status(file.path(home, "none")); check(!ks2$found && identical(ks2$missing, c("BigQuery", "Claude")), "no folder: BigQuery and Claude reported missing")
# App Lock
check(!app_lock_active(), "lock off by default"); check(inherits(try(app_lock_set("ab"), silent = TRUE), "try-error"), "a password under 4 characters is refused")
app_lock_set("s3cret!", 7); j <- fromJSON(app_lock_file())
check(app_lock_active() && app_prefs()$lock_minutes == 7 && !grepl("s3cret", paste(readLines(app_lock_file()), collapse = "")) && nchar(j$hash) == 64, "lock on: salted hash kept, never the password")
check(app_lock_check("s3cret!") && !app_lock_check("wrong") && !app_lock_check(""), "unlock: right password only")
app_lock_off(); check(!app_lock_active() && app_lock_check("anything"), "lock off")
# Audit
au <- app_audit(c("[BigQuery] 3 rows written to cc_trades", "[Claude] vision model x", "[Save] table 'x': 4 rows saved as CSV", "[Desk] sync: 1 updated", "[Quiz] saved QUIZ event"))
check(identical(au, c("[BigQuery] 3 rows written to cc_trades", "[Save] table 'x': 4 rows saved as CSV", "[Quiz] saved QUIZ event")), "audit: the writes only")
# Session Logs
ld <- app_log_dir(); for (i in 1:10) file.create(file.path(ld, sprintf("session_2026-12-%02d_10-00-00.txt", i)))
p <- app_log_start(keep = 4, t = as.POSIXct("2026-12-13 16:00:00")); fs <- app_log_files()
check(basename(p) == "session_2026-12-13_16-00-00.txt" && length(fs) == 4 && fs[1] == p, "a new log file per run, the oldest deleted beyond 'keep'")
app_log_flush(c("[A] one", "[B] two failed")); app_log_flush(c("[A] one", "[B] two failed", "[C] three"))
l <- app_log_read(p); check(length(l) == 3 && grepl("\\[C\\] three$", l[3]), "log lines appended once each")
app_log_flush(c("[D] after clear")); check(length(app_log_read(p)) == 4, "a cleared console starts again")
check(length(app_log_prune(2, p)) == 2 && p %in% app_log_files(), "prune keeps the current file")
# the table save bar
fake_dt <- structure(list(x = list(data = data.frame(Trade = c("T1", "T2"), Status = c("<span class='b'>OPEN</span>", "CLOSED"), When = as.POSIXct(c("2026-12-01 10:00:00", "2026-12-02 11:00:00")), stringsAsFactors = TRUE))), class = c("datatables", "htmlwidget"))
d <- tsv_data(fake_dt); check(is.data.frame(d) && identical(d$Status, c("OPEN", "CLOSED")) && is.character(d$Trade) && d$When[1] == "2026-12-01 10:00:00", "a DT widget gives its full data; HTML in cells saved as text")
check(is.null(tsv_data("text")) && nrow(tsv_data(matrix(1:6, 2))) == 2, "plain tables and matrices too")
check(tsv_title("cc_records-trades_tbl") == "Trades" && tsv_title("x-quiz_hist_table") == "Quiz hist", "titles from the output ids")
big <- data.frame(n = 1:250, text = paste("row", 1:250, strrep("long words ", 6)), stringsAsFactors = FALSE)
for (f in tsv_formats) { out <- tempfile(fileext = paste0(".", vis_ext[[f]])); tsv_write(big, "Big table", f, out, "Trading Desk"); check(file.exists(out) && file.size(out) > 200, sprintf("table saved as %s (%d bytes)", f, file.size(out))) }
z <- tempfile(fileext = ".zip"); tsv_write(big, "Big table", c("CSV", "Excel", "PDF"), z); check(length(zip::zip_list(z)$filename) == 3, "several formats: one zip")
csv <- tempfile(fileext = ".csv"); tsv_write(big, "Big table", "CSV", csv); check(nrow(read.csv(csv, skip = 0, check.names = FALSE)) == 250, "CSV holds every row (250), not only those shown")
check(tsv_filename("Big table", "PDF") == paste0(vis_file_base("Big table"), ".pdf") && grepl("\\.zip$", tsv_filename("Big table", c("CSV", "PDF"))), "file names")
# the render wrapper: the module's expression is evaluated as before, recorded, and returned unchanged
got <- NULL; tsv_register <- function(v) { got <<- v; invisible(v) }
stub_render <- function(expr, ...) { e <- substitute(expr); env <- parent.frame(); function() eval(e, env) }
mod <- function() { k <- 3; .tsv_render(stub_render, quote(data.frame(a = seq_len(k))), environment()) }
r <- mod()(); check(nrow(r) == 3 && identical(got, r), "save_renderDT: the module's own variables, the value recorded and returned")
cat(if (fails == 0) "ALL APP RULE CHECKS PASSED\n" else sprintf("%d CHECK(S) FAILED\n", fails)); quit(status = if (fails == 0) 0 else 1)
