# global.R - Matresa Health Monitoring (unified app, v4.0)
# =============================================================================
# One app from three lines of work: the v2.0 animated-architecture build (base:
# loader extension, AgentForge flow engine, content-group pages), the v3.5 build
# (Data Science D1-D4, Redaction Programme and Lab, Model Lab, Readiness,
# PHQ-9 monitor) and Caroline Tamen's final deliverables, plus a Data
# Processing Lab that ports her D1 profiling pipeline to R.
#
# EVERY COHORT FIGURE IN THIS APP IS SIMULATED. The only non-simulated numbers
# are the extract findings on the Data Readiness tab and the published
# prevalence figures on the Continuity Gap tab, and both say so where they
# appear. See R/utils_theme.R for the labelling rule this app follows.
# =============================================================================

cat("\n+----------------------------------------------------------+\n")
cat("|  MATRESA HEALTH MONITORING - INITIALISING                 |\n")
cat("|  Home + D1-D4 + Data + Redaction + Prediction + Monitor   |\n")
cat("|  deliverables are real; all cohort data is simulated      |\n")
cat("+----------------------------------------------------------+\n\n")

suppressPackageStartupMessages({
  library(shiny)
  library(shinydashboard)
  library(R6)
  library(yaml)
  library(purrr)
  library(shinyjs)
  library(httr)
  library(curl)
  library(jsonlite)
  if (requireNamespace("bigrquery", quietly = TRUE)) library(bigrquery)
  library(DT)
  library(plotly)
  library(dplyr)
  library(stringr)
  library(tidyr)
})

# Order matters: theme helpers refer to REFERENCES and STATUS_COLOURS, and the
# cohort generator refers to the measure definitions.
source("R/module_loader.R")
source("R/utils_common.R")
source("R/utils_api.R")
source("R/utils_readiness.R")   # content, references, status vocabulary
source("R/utils_redaction.R")   # the PII redaction programme (not simulated)
source("R/utils_datascience.R") # D1-D4 deliverables and our reading (not simulated)
source("R/utils_theme.R")       # palette, plotly theme, UI helpers
source("R/utils_measures.R")    # PHQ-9, GAD-7, EPDS, schedule, safeguarding
source("R/utils_power.R")       # sample size, retention, power
source("R/utils_cohort.R")      # the simulated cohort and cleaning rules
source("R/utils_gantt.R")       # Gantt, risk matrix, RACI and workload plots
source("R/utils_redaction_lab.R")  # the route, actually run and scored
source("R/utils_model_lab.R")      # the prediction claims, actually tested
# Animated architecture diagrams and content-group pages (AgentForge pattern)
source("R/flow.R")                 # N(), E(), S(), flow(), flow_check(), flow_ui()
source("R/mx_kit.R")               # cards, heroes, call-outs, KPIs, plotly theme
source("R/mx_refs.R")              # Harvard references for the content groups
source("R/mx_engine.R")            # topic and introduction pages
source("R/flows_app.R")            # every module diagram as a flow spec
source("R/hm_flows.R")             # monitor diagrams
source("R/utils_dataproc.R")       # Data Processing Lab: synthetic extract + profiling pipeline
for (f in sort(list.files("R", pattern = "^viz_mx_.*\\.R$", full.names = TRUE))) source(f)
for (f in sort(list.files("content", pattern = "\\.R$", full.names = TRUE))) source(f)

api_manager <- APIManager$new()

DEFAULT_GROUP_ICON <- "folder"

`%||%` <- function(x, y) if (is.null(x)) y else x

# -- UI -----------------------------------------------------------------------
create_ui <- function(module_loader) {
  enabled_modules <- module_loader$get_enabled_modules()
  registry        <- module_loader$registry

  all_tabs <- list()
  for (module in enabled_modules) {
    module_id        <- module$module$id
    ui_function_name <- paste0(module_id, "_ui")
    tabname          <- module$module$menu$tabname %||% module_id

    cg <- module$module$content_group
    if (!is.null(cg) && !is.null(MX_GROUPS[[cg]])) {
      g <- MX_GROUPS[[cg]]
      all_tabs[[length(all_tabs) + 1]] <- tabItem(tabName = paste0(g$id, "_intro"), mx_intro_ui(g))
      for (t in g$topics) all_tabs[[length(all_tabs) + 1]] <- tabItem(tabName = t$id, mx_topic_ui(t, g))
    } else if (exists(ui_function_name, envir = .GlobalEnv)) {
      ui_fn <- get(ui_function_name, envir = .GlobalEnv)
      all_tabs[[length(all_tabs) + 1]] <- tabItem(tabName = tabname, ui_fn(module_id))
    } else {
      all_tabs[[length(all_tabs) + 1]] <- tabItem(
        tabName = tabname,
        fluidRow(box(title = paste("Module:", module$module$name), status = "warning",
                     solidHeader = TRUE, width = 12,
                     h4("Module enabled but UI not yet implemented"),
                     p("Module ID:", module_id)))
      )
    }
  }

  groups      <- registry$groups
  enabled_ids <- sapply(enabled_modules, function(m) m$module$id)

  if (!is.null(groups)) {
    menu_items <- lapply(groups, function(g) {
      group_mods <- g$modules[g$modules %in% enabled_ids]
      if (length(group_mods) == 0) return(NULL)

      sub_items <- unlist(lapply(group_mods, function(mid) {
        m <- enabled_modules[[which(enabled_ids == mid)]]
        cg <- m$module$content_group
        if (!is.null(cg) && !is.null(MX_GROUPS[[cg]])) {
          g <- MX_GROUPS[[cg]]
          c(list(menuSubItem(paste(g$short, "\u00B7 guide"), tabName = paste0(g$id, "_intro"), icon = icon("compass"))),
            lapply(g$topics, function(t) menuSubItem(t$short %||% t$title, tabName = t$id, icon = icon(t$fa %||% "circle"))))
        } else {
          list(menuSubItem(m$module$menu$label, tabName = m$module$menu$tabname, icon = icon(m$module$menu$icon)))
        }
      }), recursive = FALSE)

      do.call(menuItem, c(
        list(text          = g$label,
             icon          = icon(g$icon %||% DEFAULT_GROUP_ICON),
             startExpanded = isTRUE(g$expanded)),
        sub_items
      ))
    })
    menu_items <- menu_items[!sapply(menu_items, is.null)]
  } else {
    menu_items <- lapply(enabled_modules, function(m) {
      menuItem(m$module$menu$label,
               tabName = m$module$menu$tabname,
               icon = icon(m$module$menu$icon))
    })
  }

  dashboardPage(
    skin = "black",

    dashboardHeader(
      title = tags$span("Matresa Health Monitoring"),
      titleWidth = 320
    ),

    dashboardSidebar(
      width = 280,
      sidebarMenu(id = "sidebar_menu", do.call(tagList, menu_items)),
      tags$div(
        style = paste0("position:absolute; bottom:0; left:0; right:0; padding:14px 18px;",
                       " border-top:1px solid rgba(34,64,62,0.1); font-size:10px;",
                       " color:rgba(34,64,62,0.5);"),
        tags$strong("Matresa Health Monitoring"), tags$br(),
        "Deliverables real \u00B7 cohorts simulated", tags$br(),
        paste0("v", registry$app$version %||% "2.0.0")
      )
    ),

    dashboardBody(
      shinyjs::useShinyjs(),

      tags$head(
        tags$link(rel = "stylesheet", type = "text/css", href = "css/global.css"),
        tags$meta(charset = "UTF-8"),
        tags$meta(name = "viewport", content = "width=device-width, initial-scale=1.0"),
        tags$title("Matresa Health Monitoring"),
        # Diagram engine (AgentForge flow.js) and page helpers. Self-contained, no CDN.
        tags$link(rel = "stylesheet", type = "text/css", href = "css/mx.css"),
        tags$script(src = "js/flow.js"),
        tags$script(src = "js/mx.js")
      ),

      div(class = "disclaimer-banner",
        icon("flask"),
        tags$strong(" Cohort data in this app is simulated; deliverable figures are real. "),
        "Pages built from Caroline Tamen's D1-D4 and the advisory paper are marked as sourced. ",
        "It is a feasibility and readiness prototype, not a product and not a diagnosis. ",
        "No effect size, prevalence or model performance figure shown here may be quoted as a result. ",
        "A flagged score means a conversation with a clinician is recommended, not that a diagnosis ",
        "has been made."
      ),

      do.call(tabItems, all_tabs)
    )
  )
}

# -- Server -------------------------------------------------------------------
create_server <- function(module_loader, api_manager, session) {
  mx_groups_server(session)
  enabled_modules <- module_loader$get_enabled_modules()
  for (module in enabled_modules) {
    module_id            <- module$module$id
    server_function_name <- paste0(module_id, "_server")
    if (exists(server_function_name, envir = .GlobalEnv)) {
      server_fn <- get(server_function_name, envir = .GlobalEnv)
      server_fn(module_id, api_manager)
    }
  }
}

cat("Global configuration complete\n\n")
