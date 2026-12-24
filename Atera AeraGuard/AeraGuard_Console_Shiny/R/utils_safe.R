# R/utils_safe.R -- 1.9.1: one failing button must not end the browser session.
# In Shiny an error inside an observer closes the session ("the app broke"). These versions of observeEvent and
# observe catch the error, write it to the session log (Debug Console) and show it as a notification, and the
# console keeps running. req() / validate() still work: Shiny's silent errors are passed through unchanged.

# Also set in global.R before the packages load; here too so the tests and any other entry point get them.
invisible(compiler::enableJIT(0))
Sys.setenv(PYTHONUTF8 = "1", PYTHONIOENCODING = "utf-8")

.ag_observer_error <- function(e, where = "") {
  msg <- tryCatch(.utf8(conditionMessage(e)), error = function(x) "unknown error")
  try(app_log("Shiny", sprintf("%s%s", if (nzchar(where)) paste0(where, ": ") else "", msg), level = "ERROR"), silent = TRUE)
  try(shiny::showNotification(paste("That action failed:", msg), type = "error", duration = 12), silent = TRUE)
  invisible(NULL)
}

.ag_guard <- function(expr_q) bquote(withCallingHandlers(
  tryCatch(.(expr_q), error = function(e) {
    if (inherits(e, c("shiny.silent.error", "shiny.custom.error", "validation"))) stop(e)
    .ag_observer_error(e)
  }),
  warning = function(w) if (grepl("invalid UTF-8|invalid multibyte", conditionMessage(w))) invokeRestart("muffleWarning")))

observeEvent <- function(eventExpr, handlerExpr, event.env = parent.frame(), event.quoted = FALSE,
                         handler.env = parent.frame(), handler.quoted = FALSE, ...) {
  ev <- if (event.quoted) eventExpr else substitute(eventExpr)
  h <- if (handler.quoted) handlerExpr else substitute(handlerExpr)
  shiny::observeEvent(ev, .ag_guard(h), event.env = event.env, event.quoted = TRUE,
                      handler.env = handler.env, handler.quoted = TRUE, ...)
}

observe <- function(x, env = parent.frame(), quoted = FALSE, ...) {
  e <- if (quoted) x else substitute(x)
  shiny::observe(.ag_guard(e), env = env, quoted = TRUE, ...)
}

# 1.9.1: every plotly chart keeps the user's zoom, pan and 3D camera between redraws (uirevision), and has no plotly
# logo. Before, each live redraw reset the view, so a rotated 3D scene jumped back every second.
.ag_plotly_keep <- function(p) {
  if (!inherits(p, "plotly")) return(p)
  p <- plotly::layout(p, uirevision = "ag-keep")
  plotly::config(p, displaylogo = FALSE)
}
renderPlotly <- function(expr, env = parent.frame(), quoted = FALSE) {
  e <- if (quoted) expr else substitute(expr)
  plotly::renderPlotly(bquote(.ag_plotly_keep(.(e))), env = env, quoted = TRUE)
}

# 1.9.1: a reactive that only fires when its value really changes. A table redrawn on every hub tick blanks and refills
# (the "content appearing and disappearing" in Test site > Proposed layout); outputs that use this redraw only
# when their data changes. A req() that fails gives NULL.
changes <- function(expr, env = parent.frame(), quoted = FALSE) {
  f <- shiny::exprToFunction(expr, env, quoted)
  rv <- shiny::reactiveVal(NULL)
  shiny::observe({
    v <- tryCatch(f(), shiny.silent.error = function(e) NULL, error = function(e) { .ag_observer_error(e); shiny::isolate(rv()) })
    if (!identical(v, shiny::isolate(rv()))) rv(v)
  })
  rv
}

# 1.9.1: with the JIT off, the shared number-crunching code (geometry, twin coverage, siting, metrics, the demo hub) is
# byte-compiled once when the console starts (about 1 s): it is shared by every session, so compiling it once is cheap,
# and the siting planner runs in 1.9 s instead of 3.2 s.
compile_shared_code <- function(files = c("utils_geo", "utils_twin", "utils_metrics", "utils_site", "utils_live_feed", "utils_evidence",
                                          "utils_demo_hub", "utils_hub", "utils_jetson", "utils_cost", "utils_map", "utils_fusion"),
                                envir = .GlobalEnv, root = ".") {
  n <- 0L
  for (f in files) {
    p <- file.path(root, "R", paste0(f, ".R")); if (!file.exists(p)) next
    e <- new.env(); tryCatch(sys.source(p, envir = e, keep.source = FALSE), error = function(x) NULL)
    for (nm in ls(e, all.names = TRUE)) {
      if (!exists(nm, envir = envir, inherits = FALSE)) next
      obj <- get(nm, envir = envir)
      if (is.function(obj)) { assign(nm, compiler::cmpfun(obj), envir = envir); n <- n + 1L }
      else if (inherits(obj, "R6ClassGenerator")) {
        for (k in names(obj$public_methods)) if (is.function(obj$public_methods[[k]])) { obj$public_methods[[k]] <- compiler::cmpfun(obj$public_methods[[k]]); n <- n + 1L }
        for (k in names(obj$private_methods)) if (is.function(obj$private_methods[[k]])) { obj$private_methods[[k]] <- compiler::cmpfun(obj$private_methods[[k]]); n <- n + 1L }
      }
    }
  }
  invisible(n)
}

# The siting planner's answer for a site, kept for the whole console (Cost per site ran it on every visit).
.siting_cache <- new.env()
plan_siting_cached <- function(site, target, max_sensors = 10, key = NULL) {
  k <- paste(key %||% digest::digest(list(site$walls, site$wings, site$yards, site$sensors, site$origin)), target, max_sensors)
  if (!is.null(.siting_cache[[k]])) return(.siting_cache[[k]])
  v <- plan_siting(site, target = target, max_sensors = max_sensors); assign(k, v, envir = .siting_cache); v
}
