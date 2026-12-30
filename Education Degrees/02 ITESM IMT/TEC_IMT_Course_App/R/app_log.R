# R/app_log.R - a plain-text record of what the app did, for when something goes wrong.
# File: <home>/.tec_imt_app/app_log.txt (on Windows usually C:/Users/<you>/Documents/.tec_imt_app/app_log.txt).
# Every line is written straight to disk, so the last line shows the last step even if R stops or freezes.
# The same lines are printed in the R / RStudio console. The extraction run keeps its own log in <output>/_index/log.txt.

APP_LOG_FILE <- file.path(path.expand("~"), ".tec_imt_app", "app_log.txt")

app_log <- function(level = "INFO", ...) {
  msg <- paste0(format(Sys.time(), "%Y-%m-%d %H:%M:%S"), "  ", sprintf("%-5s", level), "  ", paste0(..., collapse = ""))
  tryCatch({
    dir.create(dirname(APP_LOG_FILE), showWarnings = FALSE, recursive = TRUE)
    if (isTRUE(file.size(APP_LOG_FILE) > 1e6)) file.rename(APP_LOG_FILE, paste0(APP_LOG_FILE, ".old"))   # keep it small
    cat(msg, "\n", file = APP_LOG_FILE, append = TRUE, sep = "")
  }, error = function(e) NULL)
  if (exists("tec_cat", mode = "function")) tec_cat("[TEC app] ", msg, "\n", sep = "") else try(cat("[TEC app] ", msg, "\n", sep = ""), silent = TRUE)                    # stdout: R console and Herramientas > Depuracion
  invisible(msg)
}

# Run a step, log how long it took, and log (not crash on) any error or warning. Returns `fallback` on error.
app_try <- function(step, expr, fallback = NULL) {
  t0 <- Sys.time(); app_log("INFO", step, " ...")
  out <- withCallingHandlers(
    tryCatch(expr, error = function(e) { app_log("ERROR", step, " failed: ", conditionMessage(e)); fallback }),
    warning = function(w) { app_log("WARN", step, ": ", conditionMessage(w)); invokeRestart("muffleWarning") })
  app_log("INFO", step, " done in ", format(round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)), " s")
  out
}

app_log_tail <- function(n = 30) if (file.exists(APP_LOG_FILE)) tail(readLines(APP_LOG_FILE, warn = FALSE), n) else "No app log yet."

app_log_start <- function(version = "") {
  app_log("INFO", "---- app start ", version, " | R ", R.version$major, ".", R.version$minor, " | ", Sys.info()[["sysname"]], " ", Sys.info()[["release"]],
          " | shiny ", as.character(utils::packageVersion("shiny")),
          " | shinyFiles ", if (requireNamespace("shinyFiles", quietly = TRUE)) as.character(utils::packageVersion("shinyFiles")) else "not installed",
          " | log file ", normalizePath(APP_LOG_FILE, winslash = "/", mustWork = FALSE))
  options(shiny.error = function() app_log("ERROR", "Shiny error: ", trimws(geterrmessage())))
}
