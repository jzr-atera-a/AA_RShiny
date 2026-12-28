# global.R - LAT Unit 3 Trading Records (the Unit 3 subset of Trading Analysis F1)
# Constructs the shared managers. No IG API package: IG data comes from your screenshots (the IG API needs a live account).
# (No dynamic module loader/registry — app.R sources modules/*.R directly and
# wires up the sidebar/tabs/server calls explicitly, matching the simpler
# reference pattern.)

# ── Debug console capture ───────────────────────────────────────────────
# Mirrors everything written to stdout (every cat()/print() call — which
# covers all of this app's extensive [BigQuery]/[Claude]/[Trend Summary]/
# [Export]/etc. logging) into a growing in-memory buffer, WHILE STILL
# printing to the real R console exactly as before (split = TRUE, so
# nothing about normal Posit console debugging changes). The buffer backs
# the API Configuration -> Debug Console tab, so that log text can be
# selected and copied from a phone browser — which is painful to do from
# Posit Cloud's own console on mobile — instead of only being visible in
# the R console. Set up first, before any other source()/cat() calls, so
# it captures app startup too. Only stdout (type="output") is captured;
# warnings/messages go through a separate R stream (type="message") whose
# sink does not support split=TRUE reliably across R versions, and
# breaking that would hide real errors from the normal console, so it is
# deliberately left alone — this only mirrors cat()/print() output.
#
# NOTE: textConnection()'s `local` argument must be TRUE/FALSE here, not an
# environment object — this R installation's textConnection() implementation
# does `if (local) parent.frame() else .GlobalEnv` internally, which errors
# ("argument is not interpretable as logical") if given an environment
# directly, even though some R documentation describes environment support.
# Binding straight to .GlobalEnv (local = FALSE) sidesteps this entirely and
# works the same regardless of R version.
.debug_log_max_lines <- 5000  # cap to bound memory over a long-running session

# Guard against re-initializing on every runApp() call within the same
# persistent R session (global.R re-sources each time runApp() runs, and
# this app is routinely restarted this way during development without
# restarting R — an unguarded sink() would stack a new diversion on top of
# the previous one every time, degrading output over a long session).
# A log connection left open by an earlier run (for example after rm(list = ls()) or another app in the same R session)
# keeps 'debug_log_buffer' locked: find it and reuse it instead of failing with "cannot change value of locked binding".
.u3_find_log_conn <- function() {
  cs <- tryCatch(showConnections(all = TRUE), error = function(e) NULL); if (is.null(cs) || !nrow(cs)) return(NULL)
  hit <- which(cs[, "description"] == "debug_log_buffer" & cs[, "class"] == "textConnection" & cs[, "isopen"] == "opened")
  if (!length(hit)) return(NULL)
  tryCatch(getConnection(as.integer(rownames(cs)[hit[length(hit)]])), error = function(e) NULL)
}
if (!exists(".debug_log_conn", envir = .GlobalEnv) ||
    !isTRUE(tryCatch(isOpen(get(".debug_log_conn", envir = .GlobalEnv)), error = function(e) FALSE))) {
  old <- .u3_find_log_conn()
  if (!is.null(old)) {
    assign(".debug_log_conn", old, envir = .GlobalEnv)
    if (sink.number() == 0) sink(old, type = "output", split = TRUE)
    cat("\u2713 [Debug Console] Reusing the log capture left open by an earlier run\n")
  } else {
    if (exists("debug_log_buffer", envir = .GlobalEnv) && bindingIsLocked("debug_log_buffer", .GlobalEnv)) unlockBinding("debug_log_buffer", .GlobalEnv)
    assign("debug_log_buffer", character(0), envir = .GlobalEnv)
    assign(".debug_log_conn", textConnection("debug_log_buffer", open = "w", local = FALSE), envir = .GlobalEnv)
    sink(get(".debug_log_conn", envir = .GlobalEnv), type = "output", split = TRUE)
    cat("\u2713 [Debug Console] Log capture initialized\n")
  }
  rm(old)
} else {
  # Existing debug_log_buffer / .debug_log_conn in .GlobalEnv are still
  # valid and already wired to the active sink — leave them untouched.
  cat("\u2713 [Debug Console] Reusing existing log capture (already active this R session)\n")
}

# The log buffer belongs to the whole R session (other apps run in the same RStudio session write to it too):
# remember where THIS app started, and show only what came after.
assign(".u3_log_start", max(0L, length(tryCatch(get("debug_log_buffer", envir = .GlobalEnv), error = function(e) character(0))) - 2L), envir = .GlobalEnv)
get_debug_log_lines <- function() {
  raw <- tryCatch(get("debug_log_buffer", envir = .GlobalEnv), error = function(e) character(0))
  st <- tryCatch(get(".u3_log_start", envir = .GlobalEnv), error = function(e) 0L); if (st > length(raw)) st <- 0L
  raw <- raw[seq_len(length(raw)) > st]
  raw <- raw[!grepl("^\\s*[-/|\\\\]?\\s*$", raw)]   # progress spinners ("-", "/", "|", "\\") and blank lines
  if (length(raw) > .debug_log_max_lines) raw <- tail(raw, .debug_log_max_lines)
  raw
}
clear_debug_log <- function() {
  # textConnection's bound variable can't be reset in place without closing
  # and reopening the connection, so swap in a fresh one.
  if (sink.number() > 0) sink(type = "output")
  tryCatch(close(get(".debug_log_conn", envir = .GlobalEnv)), error = function(e) NULL)
  if (bindingIsLocked("debug_log_buffer", .GlobalEnv)) unlockBinding("debug_log_buffer", .GlobalEnv)
  assign("debug_log_buffer", character(0), envir = .GlobalEnv); assign(".u3_log_start", 0L, envir = .GlobalEnv)
  assign(".debug_log_conn", textConnection("debug_log_buffer", open = "w", local = FALSE), envir = .GlobalEnv)
  sink(get(".debug_log_conn", envir = .GlobalEnv), type = "output", split = TRUE)
  invisible(TRUE)
}

source("R/utils_data.R")
source("R/utils_academic.R")
source("R/utils_api_manager.R")
source("R/utils_trading_records.R")
source("R/utils_trading_exports.R")
source("R/utils_trading_templates.R")
source("R/utils_trading_calendar.R")
source("R/utils_trading_pipeline.R")
source("R/utils_trading_decision.R")
source("R/utils_calendar_sources.R")
source("R/utils_local_creds.R")
source("R/utils_trade_scenarios.R")
source("R/utils_patterns.R")
source("R/utils_cc_api.R")         # Capital.com API client (T Records C.C tab, API Configuration > Capital.com)
source("R/utils_cc_catalog.R")     # the 141 patterns of the matrix with their coded rules
source("R/utils_cc_patterns.R")    # rule-based pattern engine on Capital.com prices
source("R/version.R")             # app version + What's new (same as the phone)
source("R/app_registry.R")        # the menu of both apps (generated from the phone registry)
source("R/utils_save_formats.R")  # standard save formats (same as the phone)
source("R/utils_app_rules.R")     # Today, Keys Folder, App Lock & Audit, Session Logs (same rules as the phone)
source("R/utils_table_save.R")    # the save bar on every table (save_DTOutput / save_renderDT ...)
source("R/utils_hub_extras.R")    # from the Atera Hub: Claude answers continued when cut, offline BigQuery answers, tables as real tables
source("R/utils_table_rich.R")    # from the Atera Hub: vector PDF / styled Excel tables for the save bar
source("R/utils_bq_backup.R")     # from the Atera Hub: Database Stats & Backup (BigQuery catalogue, PostgreSQL / MySQL zip)
source("R/utils_quiz.R")          # course questionnaire (same bank and rules as the phone)
source("R/utils_vol_rules.R")      # Improvements #4 volatility regime sizing, #8 volume confirmation for breakouts
source("R/utils_week_bias.R")      # Improvement #3: this week's trend summary and bias (Claude + web search)
source("R/utils_cc_scorer.R")      # set-up success forecast: walk-forward, baseline, calibration, break-even
source("R/utils_cc_chart.R")      # chart: patterns drawn on the price + indicator panel; saved scans
source("R/utils_cc_records.R")     # cc_ BigQuery tables, currency, budget, scenarios, sync
source("R/utils_cc_sheet.R")       # closed trade: full summary, static charts, LAT Individual Trade Sheet
source("R/utils_cc_markets.R")   # every Capital.com asset class: profiles, hours, navigation, watchlist, Yahoo symbols
source("R/utils_cc_advice.R"); source("R/utils_ml.R"); source("R/utils_synthetic.R"); source("R/utils_pm.R")      # prices rounded, order checks, measured chance, Morning Sheet text, Claude suggestions
source("R/utils_rl.R")  # 25 Dec 2026: H2. Reinforcement Learning (agents, simulator, hypothesis tests)
source("R/utils_gdrive.R")     # Google Drive: charts, diagrams and tables saved for other apps
source("R/utils_cc_plan.R")      # course study plan: plan rules on the ticket, backtest and blotter, higher time-frame trend, news window
options(bigrquery.quiet = TRUE)   # no "Job complete / Billed" line for every BigQuery read; errors still show
source("R/utils_cc_edge.R")      # 22 Dec 2026: set-ups replayed with the real stop, target and spread; long test, no-edge test, trade manager, records check
source("R/utils_hedge_fund.R")   # 22 Dec 2026: Hedge Fund group and Market Tools (portfolios, risk, weights, honest test, hedges, energy report clock)
source("R/utils_hf_metrics.R")   # 22 Dec 2026: every metric in four areas (technical, statistical, fundamental, other)
source("R/utils_ig_import.R")    # 24 Dec 2026: IG trades in the statistics and the records check; IG CSV import
source("R/utils_hub_diagrams.R")  # 24 Dec 2026: diagrams saved to the Atera Hub tables (drawing code in hub_lib/, loaded on first use)
source("R/utils_news_context.R")  # 24 Dec 2026: Trading Desk A2. News & Context (two weeks of news as flex tables)
source("R/utils_quant.R")          # 26 Dec 2026 (1.19.0): Quant Research engines 1 (data, harness, FX factors, pairs, factors, forecasts)
source("R/utils_quant2.R")         # 26 Dec 2026 (1.19.0): Quant Research engines 2 (macro, news, your trades, portfolios, Market Tools, ML checks)
source("R/utils_quant_library.R")
source("R/utils_ai_flow.R")      # 27 Dec 2026 (1.21.0): animated architecture diagrams (AI group)
source("R/utils_ai_diagrams.R")  # 26 Dec 2026 (1.19.0): Learning Library text
source("R/utils_story.R")        # 23 Dec 2026: animated diagrams (storyboards, checks, drawing)
source("R/utils_u3_report.R")
source("R/utils_unit3_rules.R")

data_manager <- DataManager$new()   # Yahoo prices for Live Signals (data_manager$ig stays NULL: no IG API)
api_manager <- ApiManager$new()
cc_client <- cc_new_client()        # Capital.com (keys in memory only)

`%||%` <- function(x, y) if (is.null(x)) y else x

tryCatch(cat("\u2713 [Session Logs] this run writes", app_log_start(), "\n"), error = function(e) cat("[Session Logs] not started:", conditionMessage(e), "\n"))
cat("\u2713 LAT Unit 3 app: global configuration complete\n")
