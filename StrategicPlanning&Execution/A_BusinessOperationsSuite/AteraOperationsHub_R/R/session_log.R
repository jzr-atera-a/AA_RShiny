# R/session_log.R
# Session log files (same as the Android app's API Settings > Debug Console > Session Logs): everything the app writes to
# the console (cat()/print()), plus R's messages, warnings and errors (Shiny prints an error in a tab as a message), is
# also written to ONE .txt file per run of the app, named session_YYYY-MM-DD_HH-MM-SS.txt, in:
#   the folder in ATERA_LOG_DIR, else <home>/AteraHub/Session Logs  (on Windows <home> is Documents)
# Only the newest N files are kept (N = 2..20, default 8, chosen in the Session Logs tab and saved in keep.txt there).
# The current run's file is never deleted.

session_log_env <- new.env(parent = emptyenv())
session_log_env$started <- Sys.time()
session_log_env$sent <- 0L          # console lines already written to the file
session_log_env$path <- ""

session_log_dir <- function() {
  d <- Sys.getenv("ATERA_LOG_DIR", "")
  if (nzchar(d)) d else file.path(path.expand("~"), "AteraHub", "Session Logs")
}
session_log_keep <- function() {
  f <- file.path(session_log_dir(), "keep.txt")
  n <- suppressWarnings(as.integer(tryCatch(readLines(f, n = 1, warn = FALSE), error = function(e) NA)))
  if (length(n) != 1 || is.na(n)) 8L else max(2L, min(20L, n))
}
session_log_set_keep <- function(n) {
  n <- max(2L, min(20L, as.integer(n)))
  try(writeLines(as.character(n), file.path(session_log_dir(), "keep.txt")), silent = TRUE)
  session_log_prune(n)
}

# Session files, newest first (the names sort by date and time).
session_log_files <- function() {
  d <- session_log_dir()
  if (!dir.exists(d)) return(character(0))
  f <- list.files(d, pattern = "^session_.*\\.txt$", full.names = TRUE)
  sort(f, decreasing = TRUE)
}
session_log_prune <- function(keep = session_log_keep()) {
  f <- session_log_files()
  old <- setdiff(f[-seq_len(min(length(f), keep))], session_log_env$path)
  n <- 0L
  for (x in old) if (isTRUE(tryCatch(file.remove(x), error = function(e) FALSE, warning = function(w) FALSE))) n <- n + 1L
  n
}

.session_log_write <- function(lines) {
  if (!nzchar(session_log_env$path) || !length(lines)) return(invisible())
  tryCatch(cat(lines, file = session_log_env$path, sep = "\n", append = TRUE), error = function(e) NULL)
  invisible()
}

# Copies the console lines that arrived since the last call (the Debug Console buffer) into the file.
session_log_sync <- function() {
  lines <- tryCatch(get("debug_log_buffer", envir = .GlobalEnv), error = function(e) character(0))
  if (length(lines) < session_log_env$sent) session_log_env$sent <- 0L   # the Debug Console was cleared
  if (length(lines) > session_log_env$sent) {
    .session_log_write(lines[(session_log_env$sent + 1L):length(lines)])
    session_log_env$sent <- length(lines)
  }
  invisible()
}

session_log_start <- function(app_name = "Atera Operations Hub") {
  if (nzchar(session_log_env$path)) return(invisible(session_log_env$path))
  d <- session_log_dir()
  ok <- tryCatch({ dir.create(d, recursive = TRUE, showWarnings = FALSE); dir.exists(d) }, error = function(e) FALSE)
  if (!ok) { cat("[SessionLog] could not create", d, "- session files are off for this run\n"); return(invisible("")) }
  session_log_env$path <- file.path(d, sprintf("session_%s.txt", format(session_log_env$started, "%Y-%m-%d_%H-%M-%S")))
  .session_log_write(sprintf("==== %s session started %s ====", app_name, format(session_log_env$started, "%Y-%m-%d %H:%M:%S")))
  session_log_sync()
  session_log_prune()
  # console lines: copied every 2 seconds
  tick <- function() { session_log_pump(); session_log_sync(); if (!isTRUE(session_log_env$stopped)) later::later(tick, 2) }
  later::later(tick, 2)
  tryCatch(shiny::onStop(session_log_stop), error = function(e) NULL)   # when the app stops: stderr back, last lines saved
  cat("[SessionLog] this run is logged to", session_log_env$path, "\n")
  invisible(session_log_env$path)
}

# Sends stderr to the session log too (called by the server function of every browser session; only the first call acts).
session_log_capture_stderr <- function() {
  if (!nzchar(session_log_env$path)) return(invisible())
  # messages, warnings and errors (stderr). R cannot copy that stream to two places at once (sink(split = TRUE) is not
  # supported for it) and calling handlers cannot be installed while Shiny runs, so stderr is sent to a temporary file
  # and every 2 seconds its new lines are printed to the console (stdout): they then show in the RStudio console, in the
  # Debug Console tab and in the session file. The normal stderr comes back when the app stops.
  # It starts when the first browser window connects, so an error while the app is starting still shows in the console.
  # Set ATERA_LOG_STDERR=0 to leave stderr alone (then only the console lines are saved).
  if (!identical(Sys.getenv("ATERA_LOG_STDERR", "1"), "0") && is.null(session_log_env$msg_con)) tryCatch({
    session_log_env$msg_file <- tempfile("atera_stderr_", fileext = ".txt")
    session_log_env$msg_con <- file(session_log_env$msg_file, open = "wt")
    session_log_env$msg_pos <- 0
    sink(session_log_env$msg_con, type = "message")
  }, error = function(e) cat("[SessionLog] messages and errors are not copied to the file:", conditionMessage(e), "\n"))
  invisible()
}

# Takes the colour codes out of a line, in all three states they arrive in: whole, escape byte lost, or escape
# byte and "[" both lost. The last rule needs at least one digit / ";" / "?" immediately before the keyword, which
# never happens in English, so ordinary text ("Warnings were produced", "see Fig. 2h", "5 mg") is left alone.
session_log_unstyle <- function(lines) {
  lines <- gsub("\033\\[[0-9;?]*[ -/]*[@-~]", "", lines, perl = TRUE)            # whole CSI sequence
  lines <- gsub("\033\\][^\007\033]*(\007|\033\\\\)", "", lines, perl = TRUE)   # whole OSC sequence
  lines <- gsub("\\[[0-9;]{1,8}m", "", lines, perl = TRUE)                        # escape byte gone, "[" left
  lines <- sub("^[A-Za-z]?(?:[0-9;?]+[A-Za-z])*[0-9;?]+(Warning|Error|Message)[a-z]?", "\\1", lines, perl = TRUE)
  lines <- sub("([\\)\\]:.])[ghlmKJH]$", "\\1", lines, perl = TRUE)                  # stray reset at line end
  gsub("[\001-\010\013\014\016-\037]", "", lines, perl = TRUE)                # any control byte left
}

# New stderr lines (messages, warnings, errors) -> console (stdout), from where they reach the Debug Console and the file.
session_log_pump <- function() {
  con <- session_log_env$msg_con
  if (is.null(con)) return(invisible())
  tryCatch({
    flush(con)
    sz <- file.size(session_log_env$msg_file)
    if (!is.na(sz) && sz > session_log_env$msg_pos) {
      rc <- file(session_log_env$msg_file, open = "rb"); on.exit(close(rc))
      seek(rc, session_log_env$msg_pos)
      txt <- rawToChar(readBin(rc, "raw", sz - session_log_env$msg_pos))
      session_log_env$msg_pos <- sz
      lines <- strsplit(sub("\n$", "", txt), "\n", fixed = FALSE)[[1]]
      # R colours its warnings and errors with ANSI escapes. Copied through this file they lose the escape byte
      # AND the "[", and arrive as rubbish - "G2;H2;Warningh in matrix(...)" - which made every warning in the
      # Debug Console unreadable (owner, 18 and 19 Dec 2026).
      #
      # The 1.4.10 attempt only stripped sequences that still had their escape byte or at least their "[", so it
      # did nothing at all to the lines the owner was actually looking at. Checked against his exact line this
      # time, not against a tidy example.
      lines <- session_log_unstyle(lines)
      lines <- lines[nzchar(trimws(lines))]
      if (length(lines)) cat(paste0(format(Sys.time(), "%H:%M:%S"), " [stderr] ", lines), sep = "\n")
    }
  }, error = function(e) NULL)
  invisible()
}

# Gives stderr back (called when the app stops).
session_log_stop <- function() {
  session_log_pump()
  con <- session_log_env$msg_con
  if (!is.null(con)) {
    try(sink(type = "message"), silent = TRUE)
    try(close(con), silent = TRUE)
    session_log_env$msg_con <- NULL
  }
  session_log_sync()
  session_log_env$stopped <- TRUE
  invisible()
}
