# R/app_log.R
# One logger for the whole suite (Atera Operations Hub pattern, R/app_log.R + R/session_log.R):
#   * app_log("Tag", "message", level = "INFO") -> "2026-12-20 10:15:02 [INFO] [Tag] message"
#   * kept in memory for the Debug Console (newest 3000 lines)
#   * written to ONE file per run: session_YYYY-MM-DD_HH-MM-SS.txt in ATERA_LOG_DIR (default ./logs);
#     only the newest N files are kept (2..20, default 8, saved in keep.txt there)
#   * R warnings/messages from Shiny output errors are logged too (options(shiny.error)).
# Logging never throws.

.log_env <- new.env(parent = emptyenv())
.log_env$lines <- character()
.log_env$file <- NULL
.log_env$counts <- c(INFO = 0L, WARN = 0L, ERROR = 0L)

log_dir <- function() {
  d <- Sys.getenv("ATERA_LOG_DIR", file.path(Sys.getenv("AERAGUARD_DATA_DIR", "data"), "logs"))
  if (!dir.exists(d)) dir.create(d, recursive = TRUE, showWarnings = FALSE)
  normalizePath(d, mustWork = FALSE)
}

log_keep <- function() {
  f <- file.path(log_dir(), "keep.txt")
  n <- suppressWarnings(as.integer(if (file.exists(f)) readLines(f, n = 1, warn = FALSE) else NA))
  if (is.na(n)) 8L else max(2L, min(20L, n))
}

log_set_keep <- function(n) {
  n <- max(2L, min(20L, as.integer(n)))
  try(writeLines(as.character(n), file.path(log_dir(), "keep.txt")), silent = TRUE)
  log_prune()
  invisible(n)
}

log_files <- function() {
  f <- list.files(log_dir(), pattern = "^session_.*\\.txt$", full.names = TRUE)
  f[order(file.info(f)$mtime, decreasing = TRUE)]
}

log_prune <- function() {
  f <- log_files()
  cur <- .log_env$file
  old <- setdiff(f[-seq_len(min(length(f), log_keep()))], cur)
  if (length(old)) suppressWarnings(file.remove(old))
  invisible(length(old))
}

log_start <- function() {
  tryCatch({
    .log_env$file <- file.path(log_dir(), format(Sys.time(), "session_%Y-%m-%d_%H-%M-%S.txt"))
    file.create(.log_env$file)
    log_prune()
  }, error = function(e) .log_env$file <- NULL)
  app_log("Console", "Session log started: ", .log_env$file %||% "(no file)")
  options(shiny.error = function() {
    app_log("Shiny", geterrmessage(), level = "ERROR")
  })
  invisible(.log_env$file)
}

app_log <- function(tag, ..., level = c("INFO", "WARN", "ERROR")) {
  level <- match.arg(level)
  tryCatch({
    msg <- gsub("\\s+", " ", paste0(..., collapse = ""))
    msg <- gsub("\033\\[[0-9;]*m", "", msg)  # strip ANSI colours
    line <- sprintf("%s [%s] [%s] %s", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), level, tag, msg)
    .log_env$lines <- utils::tail(c(.log_env$lines, line), 3000)
    .log_env$counts[[level]] <- .log_env$counts[[level]] + 1L
    if (!is.null(.log_env$file)) cat(line, "\n", file = .log_env$file, append = TRUE, sep = "")
    if (level != "INFO" || isTRUE(getOption("atera.log.console", TRUE))) message(line)
  }, error = function(e) NULL)
  invisible(NULL)
}

log_lines <- function() .log_env$lines
log_counts <- function() .log_env$counts
log_current_file <- function() .log_env$file

if (!exists("%||%")) `%||%` <- function(x, y) if (is.null(x)) y else x
