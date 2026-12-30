# global.R
# ── Debug console capture ───────────────────────────────────────────────
# Mirrors stdout (every cat()/print() call) into an in-memory buffer, while
# still printing to the real console (split = TRUE). Backs the Debug
# Console tab (API Settings group) so long log output can be
# copied from a mobile browser. Must run before any other code in this
# file so it captures startup logging too (module discovery, package
# loading messages, etc).
#
# IMPORTANT: textConnection()'s `local` argument must be TRUE/FALSE, never
# an environment - some R installations' implementation does
# `if (local) parent.frame() else .GlobalEnv` internally, which throws on
# an environment value. Using local = FALSE and .GlobalEnv explicitly
# avoids this across R versions.
#
# Reentrancy: re-running the app in the same R session reuses the existing
# capture (the guard below) instead of stacking a second sink on top of it.
.debug_log_max_lines <- 5000

# 1.4.39: R locks debug_log_buffer while a capture is open. If the record of that capture was lost (workspace cleared or
# another app in the same R session), the app stopped at start with "cannot change value of locked binding". The open
# capture is now found and used again; if there is none, the variable is unlocked first. The log can never stop the app.
.debug_log_unlock <- function() if (exists("debug_log_buffer", envir = .GlobalEnv, inherits = FALSE) && bindingIsLocked("debug_log_buffer", .GlobalEnv)) unlockBinding("debug_log_buffer", .GlobalEnv)
.debug_log_find <- function() tryCatch({
  k <- showConnections(all = TRUE); i <- as.integer(rownames(k)[k[, "description"] == "debug_log_buffer" & k[, "class"] == "textConnection" & k[, "isopen"] == "opened"])
  if (length(i) && sink.number() > 0) getConnection(max(i)) else NULL }, error = function(e) NULL)
if (!isTRUE(tryCatch(isOpen(get(".debug_log_conn", envir = .GlobalEnv)), error = function(e) FALSE))) {
  .debug_log_old <- .debug_log_find(); if (!is.null(.debug_log_old)) assign(".debug_log_conn", .debug_log_old, envir = .GlobalEnv)
}

if (!exists(".debug_log_conn", envir = .GlobalEnv) ||
    !isTRUE(tryCatch(isOpen(get(".debug_log_conn", envir = .GlobalEnv)), error = function(e) FALSE))) {

  tryCatch({
    .debug_log_unlock()
    assign("debug_log_buffer", character(0), envir = .GlobalEnv)
    .debug_log_conn <- textConnection("debug_log_buffer", open = "w", local = FALSE)
    sink(.debug_log_conn, type = "output", split = TRUE)
    assign(".debug_log_conn", .debug_log_conn, envir = .GlobalEnv)
    cat("\u2713 [Debug Console] Log capture initialized\n")
  }, error = function(e) cat("[Debug Console] Log capture is off in this session:", conditionMessage(e), "\n"))
} else {
  # 1.4.78: reused only if it is still receiving R's output. Stopping a run in RStudio can remove the sink while the
  # connection stays open: the Debug Console then stayed empty for the next run (owner, 29 Dec 2026). Attach it again.
  .dl_n0 <- length(tryCatch(get("debug_log_buffer", envir = .GlobalEnv), error = function(e) character(0)))
  cat("\u2713 [Debug Console] checking the log capture ...\n")   # lands in the buffer only if the capture is attached
  .dl_attached <- length(tryCatch(get("debug_log_buffer", envir = .GlobalEnv), error = function(e) character(0))) > .dl_n0
  if (!isTRUE(.dl_attached)) {
    tryCatch({ sink(get(".debug_log_conn", envir = .GlobalEnv), type = "output", split = TRUE)
               cat("\u2713 [Debug Console] Log capture re-attached (the previous run had left it detached)\n") },
             error = function(e) cat("[Debug Console] could not re-attach the log capture:", conditionMessage(e), "\n"))
  } else cat("\u2713 [Debug Console] Reusing existing log capture (already active this R session)\n")
}

get_debug_log_lines <- function() {
  raw <- tryCatch(get("debug_log_buffer", envir = .GlobalEnv), error = function(e) character(0))
  if (length(raw) > .debug_log_max_lines) raw <- tail(raw, .debug_log_max_lines)
  raw
}

clear_debug_log <- function() {
  # The bound variable can't be reset in place without closing and
  # reopening the connection, so swap in a fresh one.
  if (sink.number() > 0) sink(type = "output")
  try(close(get(".debug_log_conn", envir = .GlobalEnv)), silent = TRUE)
  .debug_log_unlock()
  assign("debug_log_buffer", character(0), envir = .GlobalEnv)
  new_conn <- textConnection("debug_log_buffer", open = "w", local = FALSE)
  sink(new_conn, type = "output", split = TRUE)
  assign(".debug_log_conn", new_conn, envir = .GlobalEnv)
  invisible(TRUE)
}

# Note on scope: only type = "output" (stdout) is captured - i.e.
# cat()/print(). R's message()/warning()/errors go through a separate
# stream (type = "message") whose sink does not reliably support
# split = TRUE across R versions; sinking it risks silently hiding real
# errors from the normal console, so it's deliberately left alone.

# Loads packages, sources shared R/ code, discovers modules via the registry,
# and builds the grouped-sidebar UI + server.

# Audio Transcription and Visual Media (PDF Manager tools) need large uploads
# (raw MP4/audio files, big PDFs); Visual Media's source app removed the cap
# entirely, which is a superset of Audio Transcription's 500MB - so this app
# now has no upload size limit at all (Shiny's default is 5MB).
options(shiny.maxRequestSize = -1)

# R, rlang and cli colour their warnings and errors with ANSI escape codes. Those codes survive the trip through
# the Debug Console as rubbish ("G2;H2;Warningh in matrix(...)"), which made every warning unreadable
# (owner, 18 Dec 2026). The app has no use for colour codes, so they are turned off at the source.
Sys.setenv(NO_COLOR = "1")
options(crayon.enabled = FALSE, cli.num_colors = 1L, cli.unicode = FALSE, rlang_interactive = FALSE)
# BigQuery prints four lines ("Job complete", "Billed: ...", "Downloading first chunk", "First chunk includes
# all requested rows") for EVERY query. The Save bars and the table viewers make dozens, so the console filled
# with them. The timing and row count of each query are still logged by the app itself ([bq_query]).
options(bigrquery.quiet = TRUE)

source("R/app_log.R")       # one way of writing anything worth seeing -> Debug Console + session log

# The packages' own start-up notes and warnings are written to the console too, so they are in the Debug
# Console like everything else (the stderr capture only starts when the first browser window connects).
app_log_while({
library(shiny)
library(shinydashboard)
library(purrr)        # DaysPlanningExerciseTravel tabs (attached in the same place as in that app)
library(shinyjs)
library(shinyWidgets)
library(httr)
library(curl)
library(jsonlite)
library(DT)
library(plotly)
library(pdftools)
library(readtext)
library(uuid)
library(bigrquery)
library(DBI)
library(glue)
library(base64enc)
library(R6)
library(yaml)
library(openxlsx)
library(stringr)
library(readxl)
library(writexl)
library(openssl)
library(dplyr)
library(av)
library(fs)
library(shinyFiles)
library(magick)
library(qpdf)
# DaysPlanningExerciseTravel tabs (Events Scheduling, Day Planner, Travel, Exercise, Diet, Titan Calendar) - the same
# packages that app uses: tidyr; httr2 + xml2 (Titan calendar / CalDAV, Slack); gargle (Drive service-account tokens);
# png (Travel map snapshot)
library(tidyr)
library(httr2)
library(gargle)
library(xml2)
library(png)
}, tag = "Packages")

# Async processing (Video Audio Extractor uses this to avoid blocking the
# UI/other tabs during long MP4 -> MP3 extraction jobs).
app_log_while({
if (requireNamespace("future", quietly = TRUE) && requireNamespace("promises", quietly = TRUE)) {
  library(future)
  library(promises)
  future::plan(future::multisession, workers = 2)
} else {
  message("Package not installed: future and/or promises - Video Audio Extractor will run synchronously and may block the UI during extraction")
}
}, tag = "Packages")

source("R/session_log.R")   # one .txt log file per run (API Settings > Debug Console > Session Logs)
session_log_start()
source("R/live_log.R")      # live progress logs + step-by-step job runner (audio tabs)
source("R/utils_timezone.R")          # time zone dropdown + prompt rules + "[time_zone]:" header (from DaysPlanningFundingTravel)
source("R/hub_content.R")           # one quality layer: tokens, Content options, sources, formulas, names, folders
source("R/hub_layout.R")
source("R/hub_progress.R")          # 1.4.52: the progress bar of every tab that makes visual content            # 1.4.47: one layout (six collapsible boxes) for every tab that makes visual content
source("R/hub_quality.R")           # 1.4.58: "-QN" quality index in the diagram drop-downs (display only)
source("R/hub_directory.R")         # 1.4.38: the internal directory of every diagram (Start Here > Diagram Directory)
source("R/hub_charts.R")             # WP2 chart layer (annotated SVG charts on the Hub tokens)
source("R/hub_comms.R")              # WP11 posts and messages: vision, variants, pre-publish gate
source("R/hub_outreach.R")           # 1.4.30 one backbone for sending: campaign tags, send, log, follow-ups, contact timeline
source("R/hub_plan_items.R")         # 1.4.30 keep travel itineraries, Zoom invites and calendar pushes (local log + BigQuery plan_items)
source("R/hub_bizexec.R")            # 1.4.72 Funding & Projects > Business Execution: targets, queue, sequences, grants, runners
source("R/hub_funding.R")            # WP10 funding diagrams: real context, reference file, checks, theme
source("R/api_manager.R")
source("R/utils_export.R")            # generic HTML/PDF export (Funding Programmes > Visualizations)
source("R/utils_calendar_export.R")   # older .ics helpers (kept for compatibility)
source("R/utils_ics.R")               # .ics calendar engine: time zones, reminders, application-open dates (Funding)
source("R/utils_slack.R")             # Slack Web API layer (Online Collaboration group, from FundingGanttContactsCollaboration, unchanged)
source("R/module_loader.R")
source("R/utils_nav.R")               # sidebar = tab group > topic section; modules of a section = horizontal tabs
source("R/utils_local_creds.R")       # Windows key-folder auto-load + the API CONNECTIONS lights
source("R/utils_auto_keys.R")         # the rest of the keys load by themselves too (Titan, OpenAI, Slack)
source("R/utils_math_safe.R")         # money is not turned into a formula by MathJax ($46,000 stays $46,000)
source("R/utils_tables.R")            # on-demand table loading per tab group + the TABLES indicator
source("R/utils_gdrive.R")            # Google Drive REST client + folder scheme (API Settings > Google Drive)
source("R/utils_collab_sync.R")        # exchange with CollaborationPlanning through its Drive folder (Funding > Collaboration Sync)
source("R/utils_save_formats.R")      # the Save bars' files: paged PDF (A4/Letter/A3/A5), PowerPoint, Word, Excel, Markdown, Text, CSV
source("R/utils_table_rich.R")         # tables saved as real tables (PDF / PowerPoint / Excel) in their on-screen colours
source("R/utils_diagram_export.R")    # "Save diagram" bar (the standard Save bar for the hub's own diagrams)
source("R/utils_std_save.R")          # standard Save bars: whole-visual pictures, folder / Google Drive / zip, text and table saves
source("R/utils_bq_backup.R")         # API Settings > Database Stats & Backup: BigQuery statistics + backups for PostgreSQL / MySQL
source("R/utils_gcp.R")               # Cloud & Data: Google Cloud REST (resources, costs, savings, security, APIs), Ask Your Data, offline answers, audit
source("R/utils_upload_gate.R")       # Parse & Preview before every BigQuery upload (rows exactly as stored, issues; upload only after a preview)
source("R/utils_linkedin.R")          # LinkedIn company page posts (Communications > LinkedIn Post); sign-in in linkedin_cred.txt
source("R/app_extras.R")              # version + What's new, Search over every tab, recent tabs, the Today summary
app_log_banner("Atera Operations Hub", APP_VERSION)   # where this app's output starts (another app in the same R session writes here too)
try(app_self_check(APP_VERSION), silent = TRUE)       # says plainly if the unzip left any file at its old contents
source("R/utils_av.R")                # AV Development: routes, charge points, scenarios, trajectory model, map + VR/USD exports

# Source utility modules that don't appear in the sidebar but are used by other modules
source("modules/API Settings/openai_base.R")

source("R/suite_cp.R")                # CollaborationPlanning's own storage code: read/write its cp_ tables (see the file)
source("R/suite_cp5.R")               # 1.4.76: CollaborationPlanning 0.5 tabs on the shared cp_ tables (Funding & Projects)
hub_bq_trace()   # 1.4.77: every BigQuery read is recorded (sidebar light, console, Debug Console)
source("R/suite_dpet.R")              # DaysPlanningExerciseTravel helpers in their own environment (see the file)
source("R/suite_ga.R")                # Website Analytics: the Atera Analytics GA4 dashboard in its own environment (see the file)
source("R/suite_bns.R")               # Knowledge Suite: BooksNetworksStrategySixS in its own environment (see the file)

loader <- ModuleLoader$new(modules_dir = "modules", registry_file = "modules/_module_registry.yml")
loader$load_all()
ga_registry_init(loader$registry)    # Website Analytics: section/tab names for saved charts + the Period bar

app_css <- paste(readLines("www/css/global.css", warn = FALSE), collapse = "\n")

# Full screen (as in the Android app): the expand button in the top bar, or the up-arrows left of a page's tabs, hide the
# top bar, the menu, the section text and the tabs (and ask the browser for full screen); the thin bar at the top, or Esc,
# brings them back.
hub_full_js <- "
window.hubFull = function(on) {
  document.body.classList.toggle('hub-full', !!on);
  try {
    if (on && !document.fullscreenElement && document.documentElement.requestFullscreen) document.documentElement.requestFullscreen().catch(function(){});
    if (!on && document.fullscreenElement && document.exitFullscreen) document.exitFullscreen().catch(function(){});
  } catch (e) {}
  setTimeout(function(){ window.dispatchEvent(new Event('resize')); }, 250);
};
document.addEventListener('fullscreenchange', function(){ if (!document.fullscreenElement) document.body.classList.remove('hub-full'); });
document.addEventListener('keydown', function(e){ if (e.key === 'Escape') hubFull(false); });
$(function(){
  $('body').append('<div id=\"hub_full_bar\" onclick=\"hubFull(false)\" title=\"Show the top bar, the menu and the tabs\">&#x21E9;&nbsp; <span></span> &nbsp;&middot;&nbsp; tap to show the bars</div>');
  $('.section-tabs .nav-tabs').each(function(){
    $(this).prepend('<li class=\"hub-full-li\"><a href=\"#\" onclick=\"hubFull(true); return false;\" title=\"Full screen: hide the top bar, the menu and the tabs\">&#x21E7;</a></li>');
  });
  $(document).on('click', '.hub-full-li a', function(e){ e.preventDefault(); e.stopImmediatePropagation(); hubFull(true); return false; });
  var upd = function(){
    var t = $('.tab-pane.active .section-tabs .nav-tabs li.active a').first().text() || $('.sidebar-menu li.active > a').last().text();
    $('#hub_full_bar span').text($.trim(t));
  };
  $(document).on('shown.bs.tab click', upd); setInterval(upd, 1500);
});
"

# -----------------------------------------------------------------------
# UI factory - sidebar = tab group > topic section (R/utils_nav.R); the modules
# of a section are horizontal tabs in the page. The API CONNECTIONS lights and the
# TABLES indicator are docked at the bottom of the sidebar so they stay visible
# while the menu scrolls.
# -----------------------------------------------------------------------

create_ui <- function() {
  layout <- nav_register(nav_layout(loader$registry, loader$get_all_module_ids()))
  menu_items <- nav_sidebar_items(layout)
  tab_item_list <- nav_tab_items(layout, loader$registry, function(mid) loader$get_ui_function(mid))

  dashboardPage(
    skin = "blue",
    dashboardHeader(title = "Atera Operations Hub",
      hub_search_button(),
      tags$li(class = "dropdown", tags$a(href = "#", id = "hub_full_btn", title = "Full screen: hide the top bar, the menu and the tabs",
                                         onclick = "hubFull(true); return false;", icon("expand")))),
    dashboardSidebar(
      sidebarMenu(id = "sidebar_menu", do.call(tagList, menu_items)),
      # the status dock: open by default, collapsed / opened from its header (remembered in this browser)
      tags$div(id = "sidebar_status_dock",
        tags$div(id = "status_dock_head", onclick = "hubDockToggle()", title = "Show or hide the connection lights and table status",
                 icon("tower-broadcast"), " Connections and tables", tags$span(id = "status_dock_chev", HTML("&#9662;"))),
        tags$div(id = "status_dock_body", keys_status_box("keys_status"), tables_status_box(), bns_sidebar_ui())),
      tags$script(HTML("function hubDockToggle(force){ var b=document.getElementById('status_dock_body'), c=document.getElementById('status_dock_chev'); if(!b) return;
        var open = (typeof force === 'boolean') ? force : b.style.display === 'none';
        b.style.display = open ? '' : 'none'; if (c) c.innerHTML = open ? '&#9662;' : '&#9652;';
        try { localStorage.setItem('hub_dock_open', open ? '1' : '0'); } catch(e) {} }
        document.addEventListener('DOMContentLoaded', function(){ var v = null; try { v = localStorage.getItem('hub_dock_open'); } catch(e) {} if (v === '0') hubDockToggle(false); });"))
    ),
    dashboardBody(
      useShinyjs(),
      tags$head(tags$style(HTML(app_css)), tags$script(HTML(hub_full_js)), tags$script(src = hub_v("js/dropdown_fix.js")), diagram_export_head(), std_save_head(), ga_head(), bns_head()),
      std_save_body(),                 # the save-folder chooser and the download link of the standard Save bars
      bns_body_ui(),                   # hidden upload input of the Knowledge Suite's "Save to Google Drive"
      ga_top_bar(),                    # Website Analytics pages only: demo/live banner + Period / Compare bar
      nav_page_head(),                 # 1.4.75: what the prepared screens need, and the script that shows them (R/utils_nav.R)
      do.call(tabItems, tab_item_list)
    )
  )
}

# -----------------------------------------------------------------------
# Server factory - one shared APIManager instance per session, passed into
# every module's server function.
# -----------------------------------------------------------------------

create_server <- function() {
  function(input, output, session) {
    session_log_capture_stderr()   # session log: messages, warnings and errors too (R/session_log.R)
    api_manager <- APIManager$new()
    api_manager$hub_session <- session              # Content options of the open tab (R/hub_content.R)

    # sidebar: connection lights + on-demand table checks (one tab group at a time, when it is opened)
    layout <- nav_register(nav_layout(loader$registry, loader$get_all_module_ids()))
    keys_status_wire("keys_status", api_manager)
    dpet_bridge_wire(api_manager, session, layout)   # Events / Day Planner / Travel / Exercise / Diet: same keys + table checks
    tables_wire(api_manager, session, layout, loader$registry)
    auto_keys_wire(api_manager, session, layout)   # Titan / OpenAI / Slack connect when their tab group is opened
    ga_wire(input, output, session)                  # Website Analytics: GA4 + Drive connections, Period bar, chart saving
    bns_wire(input, output, session, layout)         # Knowledge Suite: its Claude + BigQuery connection, Drive saving, tabs built on first open
    hub_enrich_wire(input, session)                  # "Find verified sources and explanation" under every visual
    std_save_wire(input, output, session)            # standard Save bars: the save folder, the Knowledge pages' bars, zip downloads
    app_extras_wire(input, output, session, layout, loader$registry)   # Search, recent tabs, What's new

    # 1.4.74: each section's tabs are built - screens and servers - the first time it is opened (R/utils_nav.R)
    nav_lazy_wire(input, output, session, layout, loader$registry, function(mid) loader$get_ui_function(mid),
                  function(mid) loader$get_server_function(mid), api_manager, loader$get_all_module_ids())

    # LAST, and after the page has been sent: connect Claude + BigQuery from the local key folder / environment
    # (on Windows: C:/111_SecA/_q_api). Connecting only AUTHENTICATES - the tables of each tab group are checked
    # and read later, when that group is opened. Otherwise the user connects by hand in API Settings.
    session$onFlushed(function() {
      shiny::withReactiveDomain(session, shiny::isolate(
        tryCatch(cred_startup(api_manager), error = function(e) {
          cat("[Keys] start-up check failed:", conditionMessage(e), "\n")
          api_manager$cred_status <- list(done = TRUE, dir = cred_dir())
        })))
      # ... then look at the other key files WITHOUT connecting: Titan, OpenAI and Slack sign in only when their
      # own tab group is opened (auto_keys_wire below), so opening the app stays fast and nothing the owner is not
      # using is contacted. Owner, 18 Dec 2026. (R/utils_auto_keys.R)
      shiny::withReactiveDomain(session, shiny::isolate(
        tryCatch(auto_keys_startup(api_manager),
                 error = function(e) app_log(paste("reading the keys folder failed:", conditionMessage(e)), tag = "Keys", level = "error"))))
    }, once = TRUE)
  }
}
