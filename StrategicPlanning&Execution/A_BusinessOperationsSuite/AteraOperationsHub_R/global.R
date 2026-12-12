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

if (!exists(".debug_log_conn", envir = .GlobalEnv) ||
    !isTRUE(tryCatch(isOpen(get(".debug_log_conn", envir = .GlobalEnv)), error = function(e) FALSE))) {

  assign("debug_log_buffer", character(0), envir = .GlobalEnv)
  .debug_log_conn <- textConnection("debug_log_buffer", open = "w", local = FALSE)
  sink(.debug_log_conn, type = "output", split = TRUE)
  assign(".debug_log_conn", .debug_log_conn, envir = .GlobalEnv)
  cat("\u2713 [Debug Console] Log capture initialized\n")
} else {
  cat("\u2713 [Debug Console] Reusing existing log capture (already active this R session)\n")
}

get_debug_log_lines <- function() {
  raw <- tryCatch(get("debug_log_buffer", envir = .GlobalEnv), error = function(e) character(0))
  if (length(raw) > .debug_log_max_lines) raw <- tail(raw, .debug_log_max_lines)
  raw
}

clear_debug_log <- function() {
  # The bound variable can't be reset in place without closing and
  # reopening the connection, so swap in a fresh one.
  sink(type = "output")
  close(get(".debug_log_conn", envir = .GlobalEnv))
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

# Async processing (Video Audio Extractor uses this to avoid blocking the
# UI/other tabs during long MP4 -> MP3 extraction jobs).
if (requireNamespace("future", quietly = TRUE) && requireNamespace("promises", quietly = TRUE)) {
  library(future)
  library(promises)
  future::plan(future::multisession, workers = 2)
} else {
  message("Package not installed: future and/or promises - Video Audio Extractor will run synchronously and may block the UI during extraction")
}

source("R/live_log.R")      # live progress logs + step-by-step job runner (audio tabs)
source("R/utils_timezone.R")          # time zone dropdown + prompt rules + "[time_zone]:" header (from DaysPlanningFundingTravel)
source("R/api_manager.R")
source("R/utils_export.R")            # generic HTML/PDF export (Funding Programmes > Visualizations)
source("R/utils_calendar_export.R")   # older .ics helpers (kept for compatibility)
source("R/utils_ics.R")               # .ics calendar engine: time zones, reminders, application-open dates (Funding)
source("R/utils_slack.R")             # Slack Web API layer (Online Collaboration group, from FundingGanttContactsCollaboration, unchanged)
source("R/module_loader.R")
source("R/utils_nav.R")               # sidebar = tab group > topic section; modules of a section = horizontal tabs
source("R/utils_local_creds.R")       # Windows key-folder auto-load + the API CONNECTIONS lights
source("R/utils_tables.R")            # on-demand table loading per tab group + the TABLES indicator
source("R/utils_gdrive.R")            # Google Drive REST client + folder scheme (API Settings > Google Drive)
source("R/utils_collab_sync.R")        # exchange with CollaborationPlanning through its Drive folder (Funding > Collaboration Sync)
source("R/utils_diagram_export.R")    # "Save diagram" bar: HTML/PDF/PNG/JPG/GIF/TIFF/SVG/CSV to Google Drive or a zip

# Source utility modules that don't appear in the sidebar but are used by other modules
source("modules/API Settings/openai_base.R")

source("R/suite_cp.R")                # CollaborationPlanning's own storage code: read/write its cp_ tables (see the file)
source("R/suite_dpet.R")              # DaysPlanningExerciseTravel helpers in their own environment (see the file)
source("R/suite_ga.R")                # Website Analytics: the Atera Analytics GA4 dashboard in its own environment (see the file)
source("R/suite_bns.R")               # Knowledge Suite: BooksNetworksStrategySixS in its own environment (see the file)

loader <- ModuleLoader$new(modules_dir = "modules", registry_file = "modules/_module_registry.yml")
loader$load_all()
ga_registry_init(loader$registry)    # Website Analytics: section/tab names for saved charts + the Period bar

app_css <- paste(readLines("www/css/global.css", warn = FALSE), collapse = "\n")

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
    dashboardHeader(title = "Atera Operations Hub"),
    dashboardSidebar(
      sidebarMenu(id = "sidebar_menu", do.call(tagList, menu_items)),
      tags$div(id = "sidebar_status_dock", keys_status_box("keys_status"), tables_status_box(), bns_sidebar_ui())
    ),
    dashboardBody(
      useShinyjs(),
      tags$head(tags$style(HTML(app_css)), diagram_export_head(), ga_head(), bns_head()),
      bns_body_ui(),                   # hidden upload input of the Knowledge Suite's "Save to Google Drive"
      ga_top_bar(),                    # Website Analytics pages only: demo/live banner + Period / Compare bar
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
    api_manager <- APIManager$new()

    # sidebar: connection lights + on-demand table checks (one tab group at a time, when it is opened)
    layout <- nav_register(nav_layout(loader$registry, loader$get_all_module_ids()))
    keys_status_wire("keys_status", api_manager)
    dpet_bridge_wire(api_manager, session, layout)   # Events / Day Planner / Travel / Exercise / Diet: same keys + table checks
    tables_wire(api_manager, session, layout, loader$registry)
    ga_wire(input, output, session)                  # Website Analytics: GA4 + Drive connections, Period bar, chart saving
    bns_wire(input, output, session, layout)         # Knowledge Suite: its Claude + BigQuery connection, Drive saving, tabs built on first open

    all_ids <- loader$get_all_module_ids()
    for (mod_id in all_ids) {
      server_fn <- loader$get_server_function(mod_id)
      server_fn(mod_id, api_manager)
    }

    # LAST, and after the page has been sent: connect Claude + BigQuery from the local key folder / environment
    # (on Windows: C:/111_SecA/_q_api). Connecting only AUTHENTICATES - the tables of each tab group are checked
    # and read later, when that group is opened. Otherwise the user connects by hand in API Settings.
    session$onFlushed(function() {
      shiny::withReactiveDomain(session, shiny::isolate(
        tryCatch(cred_startup(api_manager), error = function(e) {
          cat("[Keys] start-up check failed:", conditionMessage(e), "\n")
          api_manager$cred_status <- list(done = TRUE, dir = cred_dir())
        })))
    }, once = TRUE)
  }
}
