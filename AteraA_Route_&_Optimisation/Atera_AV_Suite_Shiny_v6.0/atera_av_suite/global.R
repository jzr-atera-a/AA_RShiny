# global.R -- Atera AV Suite
# Libraries, shared utilities, and the UI/server factories.

suppressPackageStartupMessages({
  library(shiny)
  library(shinydashboard)
  library(R6)
  library(yaml)
  library(magrittr)
  library(dplyr)
  library(jsonlite)
  library(DT)
  library(leaflet)
  library(htmltools)
  library(httr)
  library(plotly)
})

# Optional packages. Each one only gates the features that need it, so a
# machine without e.g. bigrquery still starts the whole suite (Shiny
# auto-sources every R/*.R file, so an unconditional library() anywhere
# takes the whole app down -- see the round 2 notes on utils_bigquery.R).
.optional_pkgs <- c("sf", "dodgr", "osmdata", "bigrquery", "tmaptools", "reticulate")
optional_available <- vapply(.optional_pkgs, requireNamespace, logical(1), quietly = TRUE)
for (p in c("sf", "dodgr", "osmdata")) {
  if (optional_available[[p]]) suppressPackageStartupMessages(library(p, character.only = TRUE))
}
python_available <- optional_available[["reticulate"]]

source("R/utils_config.R")
source("R/module_loader.R")
source("R/utils_api_manager.R")
source("R/utils_common.R")
source("R/utils_cav.R")
source("R/utils_risk_engine.R")
source("R/utils_scenario_store.R")
source("R/utils_ev_routing.R")
source("R/utils_sim_scenarios.R")
source("R/utils_ui.R")
if (python_available) {
  suppressPackageStartupMessages(library(reticulate))
  source("R/utils_python.R")
  tryCatch(init_python_env(), error = function(e) message("Python init failed: ", e$message))
}

SUITE_CONFIG <- load_suite_config()

# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------
create_ui <- function(module_loader) {
  info <- module_loader$app_info()
  modules <- module_loader$get_enabled_modules()
  groups <- module_loader$get_groups()

  group_menus <- lapply(groups, function(g) {
    members <- Filter(function(m) identical(m$manifest$group, g$id), modules)
    if (length(members) == 0) return(NULL)
    subs <- lapply(members, function(m) {
      menuSubItem(m$manifest$menu$label, tabName = m$manifest$menu$tabname,
                  icon = icon(m$manifest$menu$icon))
    })
    do.call(menuItem, c(list(text = g$label, icon = icon(g$icon), startExpanded = FALSE), subs))
  })
  group_menus <- Filter(Negate(is.null), group_menus)

  module_tabs <- lapply(modules, function(m) {
    ui_fn <- get(paste0(m$manifest$id, "_ui"), envir = .GlobalEnv)
    g <- Filter(function(x) identical(x$id, m$manifest$group), groups)[[1]]
    tabItem(tabName = m$manifest$menu$tabname,
            suite_page_header(m$manifest$name, m$manifest$description, g$label, g$colour, m$manifest$menu$icon),
            ui_fn(m$manifest$id))
  })

  home_tab <- tabItem(tabName = "home", suite_home_ui(groups, modules, info))

  dashboardPage(
    title = info$name,
    dashboardHeader(
      title = tags$span(class = "suite-brand", tags$b("Atera"), " AV Suite"),
      tags$li(class = "dropdown suite-version",
              tags$span(paste0("v", info$version)))
    ),
    dashboardSidebar(
      do.call(sidebarMenu, c(list(id = "sidebar_menu",
                                  menuItem("Overview", tabName = "home", icon = icon("th-large"))),
                             group_menus))
    ),
    dashboardBody(
      tags$head(
        tags$link(rel = "stylesheet", type = "text/css", href = "css/atera_theme_v4.css"),
        tags$link(rel = "stylesheet", type = "text/css", href = "css/suite.css")
      ),
      do.call(tabItems, c(list(home_tab), module_tabs))
    )
  )
}

# ---------------------------------------------------------------------------
# Server
# ---------------------------------------------------------------------------
create_server <- function(module_loader, api_manager, input, output, session) {
  for (m in module_loader$get_enabled_modules()) {
    server_fn <- get(paste0(m$manifest$id, "_server"), envir = .GlobalEnv)
    server_fn(m$manifest$id, api_manager = api_manager)
  }
  suite_home_server(input, output, session, api_manager, module_loader)
}
