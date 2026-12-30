# R/debug_capture.R - live copy of the R console for Herramientas > Depuracion (same approach as the Debug Console of
# the Atera Operations Hub app).
#   cat()/print() (stdout)  -> sink(split = TRUE): shown in the R console AND kept in a buffer the tab reads
#   messages, warnings and  -> R cannot copy stderr to two places, so it is written to a temporary file and every
#   errors (stderr)            2 seconds its new lines are printed to stdout with a "[stderr]" mark (console + tab)
# Sourced first by global.R so it also catches the start-up. Running the app twice in one R session reuses the capture.
# Set TEC_LOG_STDERR=0 to leave stderr alone.

DEBUG_MAX_LINES <- 5000

# stdout is copied to a temporary FILE (sink split = TRUE). An earlier version sank into a textConnection bound to a
# variable; if anything left that sink in a broken state, every cat() in the R session failed with "SET_STRING_ELT() can
# only be applied to a 'character vector', not a 'raw'" and Shiny closed the browser session. A file connection cannot
# fail that way, and every start removes stale output sinks first, so a previous run in the same R session cannot break this one.
.tec_dbg_env <- if (exists(".tec_dbg_env", envir = .GlobalEnv) && is.environment(get(".tec_dbg_env", envir = .GlobalEnv)))
  get(".tec_dbg_env", envir = .GlobalEnv) else new.env()
assign(".tec_dbg_env", .tec_dbg_env, envir = .GlobalEnv)
debug_open_out <- function() {
  e <- .tec_dbg_env
  while (sink.number() > 0) { r <- try(sink(type = "output"), silent = TRUE); if (inherits(r, "try-error")) break }   # stale or broken sinks
  if (!is.null(e$out_con)) { try(close(e$out_con), silent = TRUE); e$out_con <- NULL }
  if (!is.null(e$out_file) && file.exists(e$out_file)) {
    old <- tryCatch(readLines(e$out_file, warn = FALSE, encoding = "UTF-8"), error = function(x) character(0))
    e$archive <- tail(c(e$archive, old), DEBUG_MAX_LINES); unlink(e$out_file)
  }
  ok <- tryCatch({
    e$out_file <- tempfile("tec_console_", fileext = ".txt")
    e$out_con <- file(e$out_file, open = "wt", encoding = "UTF-8")
    sink(e$out_con, type = "output", split = TRUE)
    cat("")                                   # a write that must succeed, or the capture is switched off
    TRUE
  }, error = function(x) FALSE)
  if (!ok) { while (sink.number() > 0) try(sink(type = "output"), silent = TRUE); e$out_con <- NULL; e$out_file <- NULL; e$off <- TRUE }
  invisible(ok)
}
if (is.null(.tec_dbg_env$archive)) .tec_dbg_env$archive <- character(0)
# remove the objects of the old textConnection-based capture, if a previous version left them in this R session
for (v in c(".tec_dbg_conn", "tec_dbg_buffer", "tec_dbg_archive")) if (exists(v, envir = .GlobalEnv, inherits = FALSE)) {
  if (v == ".tec_dbg_conn") { while (sink.number() > 0) try(sink(type = "output"), silent = TRUE); try(close(get(v, envir = .GlobalEnv)), silent = TRUE) }
  rm(list = v, envir = .GlobalEnv)
}
debug_open_out()
cat(format(Sys.time(), "%H:%M:%S"), "[Depuracion] copia de la consola iniciada\n")

# Starts a new console file (the old lines move to the archive): keeps reads fast in long runs.
debug_roll <- function(keep_all = TRUE) {
  if (!keep_all) { .tec_dbg_env$archive <- character(0); if (!is.null(.tec_dbg_env$out_file)) unlink(.tec_dbg_env$out_file); .tec_dbg_env$out_file <- NULL }
  debug_open_out()
}
debug_cur_lines <- function() {
  f <- .tec_dbg_env$out_file; if (is.null(f) || !file.exists(f)) return(character(0))
  try(flush(.tec_dbg_env$out_con), silent = TRUE)
  tryCatch(readLines(f, warn = FALSE, encoding = "UTF-8"), error = function(e) character(0))
}
get_debug_log_lines <- function() tail(c(.tec_dbg_env$archive, debug_cur_lines()), DEBUG_MAX_LINES)
clear_debug_log <- function() debug_roll(keep_all = FALSE)
# cat() that can never stop the app: if stdout is broken, the capture is reset and the line written again
tec_cat <- function(...) {
  r <- tryCatch({ cat(...); TRUE }, error = function(e) FALSE)
  if (!r) { debug_open_out(); try(cat(...), silent = TRUE) }
  invisible()
}

# Strips colour codes R/cli put in warnings (they arrive as "G2;H2;Warning..." otherwise).
debug_unstyle <- function(x) {
  x <- gsub("\033\\[[0-9;?]*[ -/]*[@-~]", "", x, perl = TRUE); x <- gsub("\\[[0-9;]{1,8}m", "", x, perl = TRUE)
  gsub("[\001-\010\013\014\016-\037]", "", x, perl = TRUE)
}
# stderr -> temporary file (called when the first browser window connects; only the first call acts)
debug_capture_stderr <- function() {
  if (identical(Sys.getenv("TEC_LOG_STDERR", "1"), "0") || !is.null(.tec_dbg_env$msg_con)) return(invisible())
  tryCatch({
    .tec_dbg_env$msg_file <- tempfile("tec_stderr_", fileext = ".txt")
    .tec_dbg_env$msg_con <- file(.tec_dbg_env$msg_file, open = "wt"); .tec_dbg_env$msg_pos <- 0
    sink(.tec_dbg_env$msg_con, type = "message")
    tick <- function() { debug_pump(); if (!isTRUE(.tec_dbg_env$stopped)) later::later(tick, 2) }
    later::later(tick, 2)
    tryCatch(shiny::onStop(debug_stop), error = function(e) NULL)
    tec_cat(format(Sys.time(), "%H:%M:%S"), "[Depuracion] mensajes, avisos y errores de R se copian aqui cada 2 s con la marca [stderr]\n")
  }, error = function(e) tec_cat("[Depuracion] no se pudo copiar stderr:", conditionMessage(e), "\n"))
  invisible()
}
debug_pump <- function() {
  tryCatch({
    if (isTRUE(file.size(if (is.null(.tec_dbg_env$out_file)) "" else .tec_dbg_env$out_file) > 5e5)) debug_roll()
    con <- .tec_dbg_env$msg_con; if (is.null(con)) return(invisible())
    flush(con); sz <- file.size(.tec_dbg_env$msg_file)
    if (!is.na(sz) && sz > .tec_dbg_env$msg_pos) {
      rc <- file(.tec_dbg_env$msg_file, open = "rb"); on.exit(close(rc)); seek(rc, .tec_dbg_env$msg_pos)
      txt <- rawToChar(readBin(rc, "raw", sz - .tec_dbg_env$msg_pos)); .tec_dbg_env$msg_pos <- sz
      Encoding(txt) <- "UTF-8"; lines <- debug_unstyle(strsplit(sub("\n$", "", txt), "\n")[[1]]); lines <- lines[nzchar(trimws(lines))]
      if (length(lines)) tec_cat(paste0(format(Sys.time(), "%H:%M:%S"), " [stderr] ", lines), sep = "\n")
    }
  }, error = function(e) NULL)
  invisible()
}
debug_stop <- function() {
  debug_pump(); con <- .tec_dbg_env$msg_con
  if (!is.null(con)) { try(sink(type = "message"), silent = TRUE); try(close(con), silent = TRUE); .tec_dbg_env$msg_con <- NULL }
  .tec_dbg_env$stopped <- TRUE; invisible()
}
