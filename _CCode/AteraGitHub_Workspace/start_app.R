# ============================================================================
# ATERA GITHUB WORKSPACE - desktop start (used by the Windows icon, see launcher/open_app.ps1)
#
# - Takes the app folder from APP_DIR (or from this script's own path)
# - Writes everything R prints to data/launcher.log (R runs hidden)
# - Listens on 127.0.0.1 only (never reachable from the network), fixed port,
#   WITHOUT opening a browser: the launcher opens its own Edge/Chrome app window
#
# By hand (for testing):  Rscript start_app.R
# ============================================================================
app_dir <- Sys.getenv("APP_DIR")
if (!nzchar(app_dir)) {
  f <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
  app_dir <- if (length(f)) dirname(normalizePath(f[1])) else getwd()
}
app_dir <- normalizePath(app_dir, winslash = "/")
setwd(app_dir)
dir.create("data", showWarnings = FALSE)

log_con <- file("data/launcher.log", open = "wt", encoding = "UTF-8")
sink(log_con); sink(log_con, type = "message")

port <- as.integer(Sys.getenv("APP_PORT", "7731"))
Sys.setenv(APP_STANDALONE = "1")
cat(format(Sys.time()), "- Starting Atera GitHub | folder:", app_dir, "| R:", R.version.string, "| port:", port, "\n")

tryCatch(shiny::runApp(app_dir, port = port, host = "127.0.0.1", launch.browser = FALSE),
         error = function(e) cat("\nERROR:", conditionMessage(e), "\n"))

cat(format(Sys.time()), "- The app closed.\n")
sink(type = "message"); sink(); close(log_con)
