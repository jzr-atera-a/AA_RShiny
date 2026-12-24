# R/utils_app_rules.R - pure rules behind Today, Keys Folder, App Lock & Audit and Session Logs, the same as the phone's
# lib/core/app_rules.dart, lib/core/session_log.dart and lib/features/api/keys_folder_screen.dart. No Shiny here, so
# tests/test_app_rules.R runs them without a browser.

# ---- where the app keeps its own small files ------------------------------------------------------------------------------
app_home <- function() { d <- Sys.getenv("LAT_U3_HOME", ""); if (!nzchar(d)) d <- file.path(path.expand("~"), "LAT U3 Desk"); dir.create(d, recursive = TRUE, showWarnings = FALSE); d }
app_prefs_file <- function() file.path(app_home(), "prefs.json")
app_prefs <- function() { f <- app_prefs_file(); p <- if (file.exists(f)) tryCatch(jsonlite::fromJSON(f, simplifyVector = TRUE), error = function(e) list()) else list()
  utils::modifyList(list(recent = character(0), lock_on = FALSE, lock_minutes = 5L, keep_logs = 8L, save_formats = c("CSV", "Excel", "PDF", "HTML")), p) }
app_prefs_set <- function(...) { p <- utils::modifyList(app_prefs(), list(...)); writeLines(jsonlite::toJSON(p, auto_unbox = TRUE, null = "null"), app_prefs_file()); invisible(p) }
# the tabs opened lately, newest first, at most 8 (Today > Recent tabs)
app_add_recent <- function(id, recent = app_prefs()$recent, n = 8L) { r <- c(id, setdiff(as.character(recent), id)); utils::head(r[nzchar(r)], n) }

# ---- Today: what needs attention (title, detail, tab to open) --------------------------------------------------------------
app_is_error_line <- function(text) grepl("\\b(fail|failed|error|exception)\\b", text, ignore.case = TRUE, perl = TRUE)
app_today_attention <- function(pending = 0L, errors = character(0), keys_found = TRUE, missing_keys = character(0), weak_topics = character(0), wrong = 0L) {
  rows <- list()
  add <- function(t, d, tab) rows[[length(rows) + 1]] <<- data.frame(title = t, detail = d, tab = tab, stringsAsFactors = FALSE)
  if (!isTRUE(keys_found)) add("No keys folder found", "Choose it in API Settings > Keys Folder (or set LAT_CRED_DIR).", "keys_folder_tab")
  for (k in missing_keys) add(sprintf("%s key not found", k), "Add its file to the keys folder, then Read the keys again.", "keys_folder_tab")
  if (pending > 0) add(sprintf("%d record(s) waiting for BigQuery", as.integer(pending)), "They are sent automatically; or use Send now below.", "today")
  if (length(errors)) add(sprintf("%d error(s) in this run's log", length(errors)), errors[length(errors)], "session_logs")
  if (length(weak_topics)) add(sprintf("Quiz topics to revise: %d", length(weak_topics)), paste(utils::head(weak_topics, 3), collapse = ", "), "quiz_progress")
  if (wrong > 0) add(sprintf("%d quiz question(s) to review", as.integer(wrong)), "Practise them in Review mistakes.", "quiz_mistakes")
  if (!length(rows)) return(data.frame(title = character(0), detail = character(0), tab = character(0), stringsAsFactors = FALSE))
  do.call(rbind, rows) }
# the R menu item (sidebar tabName) that shows a registry tab id
app_tab_target <- function(tab_id, registry = app_registry) {
  special <- c(today = "app_today", keys_folder_tab = "keys_folder", app_lock = "keys_folder", session_logs = "session_logs", debug_console_tab = "debug_console",
               quiz_progress = "course_quiz", quiz_mistakes = "course_quiz", quiz_take = "course_quiz", quiz_bank = "course_quiz", u3_start = "u3_start", display = "u3_start")
  if (tab_id %in% names(special)) return(unname(special[[tab_id]]))
  h <- registry[registry$tab_id == tab_id, , drop = FALSE]; if (!nrow(h)) return("u3_start")
  switch(h$section_id[1], start = "u3_start", keys_folder = "keys_folder", debug_console = "debug_console", h$section_id[1]) }

# ---- Keys Folder: which key files are there, masked -------------------------------------------------------------------------
app_key_files <- list(
  BigQuery = list(pattern = "\\.json$", check = function(f) { j <- tryCatch(jsonlite::fromJSON(f), error = function(e) NULL); is.list(j) && identical(j$type, "service_account") }),
  Claude = list(pattern = "^ap_claude_1_line\\.txt$|claude.*\\.txt$", check = function(f) TRUE),
  `Capital.com` = list(pattern = "capital|^cc_.*\\.(json|txt)$", check = function(f) TRUE),
  Dropbox = list(pattern = "^dropbox", check = function(f) TRUE),
  `Google Drive` = list(pattern = "gdrive|google_drive", check = function(f) TRUE))
app_mask <- function(x) { x <- as.character(x); ifelse(nchar(x) <= 8, strrep("*", nchar(x)), paste0(substr(x, 1, 4), strrep("*", 6), substr(x, nchar(x) - 3, nchar(x)))) }
app_keys_status <- function(dir) {
  if (!nzchar(dir %||% "") || !dir.exists(dir)) return(list(found = FALSE, dir = dir %||% "", table = data.frame(Service = names(app_key_files), File = "", Status = "folder not found", stringsAsFactors = FALSE), missing = names(app_key_files)[1:2]))
  fs <- list.files(dir, full.names = TRUE); bn <- basename(fs)
  tb <- do.call(rbind, lapply(names(app_key_files), function(s) { k <- app_key_files[[s]]; hit <- fs[grepl(k$pattern, bn, ignore.case = TRUE)]; hit <- hit[vapply(hit, k$check, TRUE)]
    if (s != "BigQuery") hit <- setdiff(hit, fs[grepl("\\.json$", bn, ignore.case = TRUE) & vapply(fs, app_key_files$BigQuery$check, TRUE)])
    if (!length(hit)) return(data.frame(Service = s, File = "", Status = "not found", stringsAsFactors = FALSE))
    data.frame(Service = s, File = paste(basename(hit), collapse = ", "), Status = sprintf("found (%s)", paste(app_mask(tools::file_path_sans_ext(basename(hit[1]))), collapse = "")), stringsAsFactors = FALSE) }))
  list(found = TRUE, dir = dir, table = tb, missing = tb$Service[tb$Status == "not found" & tb$Service %in% c("BigQuery", "Claude")]) }

# ---- App Lock: a password asked again after N minutes away (the web app has no phone screen lock) ---------------------------
app_lock_file <- function() file.path(app_home(), "lock.json")
app_hash <- function(pw, salt, rounds = 20000L) { h <- openssl::sha256(paste0(salt, ":", pw)); for (i in seq_len(rounds - 1L)) h <- openssl::sha256(paste0(salt, ":", h)); as.character(h) }
app_lock_set <- function(pw, minutes = 5L) { if (nchar(pw %||% "") < 4) stop("Use at least 4 characters.")
  salt <- as.character(openssl::rand_bytes(16) |> paste(collapse = "")); writeLines(jsonlite::toJSON(list(salt = salt, hash = app_hash(pw, salt)), auto_unbox = TRUE), app_lock_file())
  app_prefs_set(lock_on = TRUE, lock_minutes = as.integer(max(1, min(60, minutes)))); invisible(TRUE) }
app_lock_off <- function() { unlink(app_lock_file()); app_prefs_set(lock_on = FALSE); invisible(TRUE) }
app_lock_check <- function(pw) { f <- app_lock_file(); if (!file.exists(f)) return(TRUE); j <- jsonlite::fromJSON(f); identical(app_hash(pw %||% "", j$salt), j$hash) }
app_lock_active <- function() isTRUE(app_prefs()$lock_on) && file.exists(app_lock_file())
# the audit: log lines that record a write (the same rule as the phone)
app_audit <- function(lines) { lines <- as.character(lines)
  lines[grepl("(BigQuery|Store|Sync|Save|Drive|Quiz|Desk|Morning|Records|C\\.C)", lines, ignore.case = TRUE) & grepl("(saved|written|write|upload|insert|queued|sent|deleted|-> )", lines, ignore.case = TRUE)] }

# ---- Session Logs: one .txt per run in <home>/Session Logs, the oldest beyond `keep` deleted ---------------------------------
app_log_dir <- function() { d <- file.path(app_home(), "Session Logs"); dir.create(d, recursive = TRUE, showWarnings = FALSE); d }
app_log_stamp <- function(t = Sys.time()) format(t, "%Y-%m-%d_%H-%M-%S")
app_log_files <- function(dir = app_log_dir()) { f <- list.files(dir, pattern = "^session_.*\\.txt$", full.names = TRUE); f[order(basename(f), decreasing = TRUE)] }
app_log_prune <- function(keep = 8L, current = NULL, dir = app_log_dir()) { keep <- max(2L, min(20L, as.integer(keep))); f <- app_log_files(dir)
  old <- setdiff(f[seq_along(f) > keep], current); if (length(old)) unlink(old); invisible(old) }
# start this run's file; app_log_flush() appends the console lines not yet written (called every few seconds)
app_log_start <- function(keep = app_prefs()$keep_logs, t = Sys.time(), dir = app_log_dir()) {
  p <- file.path(dir, sprintf("session_%s.txt", app_log_stamp(t))); file.create(p); assign(".app_log_path", p, envir = .GlobalEnv); assign(".app_log_n", 0L, envir = .GlobalEnv)
  app_log_prune(keep, p, dir); p }
app_log_flush <- function(lines = tryCatch(get_debug_log_lines(), error = function(e) character(0))) {
  p <- tryCatch(get(".app_log_path", envir = .GlobalEnv), error = function(e) NULL); if (is.null(p)) return(invisible(0L))
  n <- tryCatch(get(".app_log_n", envir = .GlobalEnv), error = function(e) 0L); if (length(lines) < n) n <- 0L   # the console was cleared
  new <- lines[seq_along(lines) > n]; if (length(new)) tryCatch(cat(paste0(format(Sys.time(), "%H:%M:%S"), "  ", new, "\n"), file = p, append = TRUE, sep = ""), error = function(e) NULL)
  assign(".app_log_n", length(lines), envir = .GlobalEnv); invisible(length(new)) }
app_log_read <- function(f) { if (!file.exists(f)) return(character(0)); readLines(f, warn = FALSE, encoding = "UTF-8") }
