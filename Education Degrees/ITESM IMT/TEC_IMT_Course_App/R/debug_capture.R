# R/debug_capture.R - live copy of the R console for Herramientas > Depuracion (same approach as the Debug Console of
# the Atera Operations Hub app).
#   cat()/print() (stdout)  -> sink(split = TRUE): shown in the R console AND kept in a buffer the tab reads
#   messages, warnings and  -> R cannot copy stderr to two places, so it is written to a temporary file and every
#   errors (stderr)            2 seconds its new lines are printed to stdout with a "[stderr]" mark (console + tab)
# Sourced first by global.R so it also catches the start-up. Running the app twice in one R session reuses the capture.
# Set TEC_LOG_STDERR=0 to leave stderr alone.

DEBUG_MAX_LINES <- 5000

if (!exists(".tec_dbg_conn", envir = .GlobalEnv) ||
    !isTRUE(tryCatch(isOpen(get(".tec_dbg_conn", envir = .GlobalEnv)), error = function(e) FALSE))) {
  assign("tec_dbg_archive", character(0), envir = .GlobalEnv)
  assign("tec_dbg_buffer", character(0), envir = .GlobalEnv)
  assign(".tec_dbg_conn", textConnection("tec_dbg_buffer", open = "w", local = FALSE), envir = .GlobalEnv)
  sink(get(".tec_dbg_conn", envir = .GlobalEnv), type = "output", split = TRUE)
  cat(format(Sys.time(), "%H:%M:%S"), "[Depuracion] copia de la consola iniciada\n")
}
.tec_dbg_env <- if (exists(".tec_dbg_env", envir = .GlobalEnv)) get(".tec_dbg_env", envir = .GlobalEnv) else new.env()
assign(".tec_dbg_env", .tec_dbg_env, envir = .GlobalEnv)

# Re-binds the stdout capture to a fresh buffer (the old lines move to the archive): keeps writes fast in long runs.
debug_roll <- function(keep_all = TRUE) {
  old <- get0("tec_dbg_buffer", envir = .GlobalEnv, ifnotfound = character(0))
  try(sink(type = "output"), silent = TRUE); try(close(get(".tec_dbg_conn", envir = .GlobalEnv)), silent = TRUE)
  assign("tec_dbg_archive", if (keep_all) tail(c(get0("tec_dbg_archive", envir = .GlobalEnv, ifnotfound = character(0)), old), DEBUG_MAX_LINES) else character(0), envir = .GlobalEnv)
  assign("tec_dbg_buffer", character(0), envir = .GlobalEnv)
  assign(".tec_dbg_conn", textConnection("tec_dbg_buffer", open = "w", local = FALSE), envir = .GlobalEnv)
  sink(get(".tec_dbg_conn", envir = .GlobalEnv), type = "output", split = TRUE)
  invisible(TRUE)
}
get_debug_log_lines <- function() tail(c(get0("tec_dbg_archive", envir = .GlobalEnv, ifnotfound = character(0)),
                                         get0("tec_dbg_buffer", envir = .GlobalEnv, ifnotfound = character(0))), DEBUG_MAX_LINES)
clear_debug_log <- function() debug_roll(keep_all = FALSE)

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
    cat(format(Sys.time(), "%H:%M:%S"), "[Depuracion] mensajes, avisos y errores de R se copian aqui cada 2 s con la marca [stderr]\n")
  }, error = function(e) cat("[Depuracion] no se pudo copiar stderr:", conditionMessage(e), "\n"))
  invisible()
}
debug_pump <- function() {
  tryCatch({
    if (length(get0("tec_dbg_buffer", envir = .GlobalEnv, ifnotfound = character(0))) > 2000) debug_roll()
    con <- .tec_dbg_env$msg_con; if (is.null(con)) return(invisible())
    flush(con); sz <- file.size(.tec_dbg_env$msg_file)
    if (!is.na(sz) && sz > .tec_dbg_env$msg_pos) {
      rc <- file(.tec_dbg_env$msg_file, open = "rb"); on.exit(close(rc)); seek(rc, .tec_dbg_env$msg_pos)
      txt <- rawToChar(readBin(rc, "raw", sz - .tec_dbg_env$msg_pos)); .tec_dbg_env$msg_pos <- sz
      Encoding(txt) <- "UTF-8"; lines <- debug_unstyle(strsplit(sub("\n$", "", txt), "\n")[[1]]); lines <- lines[nzchar(trimws(lines))]
      if (length(lines)) cat(paste0(format(Sys.time(), "%H:%M:%S"), " [stderr] ", lines), sep = "\n")
    }
  }, error = function(e) NULL)
  invisible()
}
debug_stop <- function() {
  debug_pump(); con <- .tec_dbg_env$msg_con
  if (!is.null(con)) { try(sink(type = "message"), silent = TRUE); try(close(con), silent = TRUE); .tec_dbg_env$msg_con <- NULL }
  .tec_dbg_env$stopped <- TRUE; invisible()
}
