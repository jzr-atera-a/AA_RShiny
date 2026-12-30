# R/shims.R - small helpers expected by the Extract material tool (modules/admin.R), which comes from the MBA app.
jbs_box <- function(title, ..., icon_name = NULL, width = 12, cls = "", status = "primary")
  column(width, pbox(title, ..., icon_name = icon_name, status = status, cls = cls))
TERM_COL <- c(modules = "#324CA0", thesis = "#3E8CCA", publications = "#5570B5", other = "#EE243C")
all_courses <- function() lapply(unname(PLAN$courses), function(c0) list(code = c0$id, title = c0$nombre, aliases = paste(c0$clave, c0$aliases %||% "", sep = ";")))
if (!exists("app_try")) app_try <- function(step, expr, fallback = NULL) {
  t0 <- Sys.time(); app_log("INFO", step, " ...")
  out <- withCallingHandlers(
    tryCatch(expr, error = function(e) { app_log("ERROR", step, " failed: ", conditionMessage(e)); fallback }),
    warning = function(w) { app_log("WARN", step, ": ", conditionMessage(w)); invokeRestart("muffleWarning") })
  app_log("INFO", step, " done in ", format(round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 2)), " s")
  out
}
