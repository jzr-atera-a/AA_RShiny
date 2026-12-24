# global.R - packages, data and the UI / server factories of the TEC IMT Course App.

suppressPackageStartupMessages({
  library(shiny)
  library(shinydashboard)
  library(jsonlite)
  library(htmltools)
})
# plotly and DT are always called with their namespace (plotly::, DT::); no %>% is used anywhere.
stopifnot(requireNamespace("plotly", quietly = TRUE), requireNamespace("DT", quietly = TRUE))

APP_VERSION <- "1.0.0"
APP_DIR <- normalizePath(".", winslash = "/")

for (f in sort(list.files("R", pattern = "[.]R$", full.names = TRUE))) source(f, local = FALSE)
for (f in sort(list.files("modules", pattern = "[.]R$", full.names = TRUE))) source(f, local = FALSE)

app_log_start(APP_VERSION)
# ---- data ------------------------------------------------------------------------------------------------
PLAN     <- load_plan("data/plan.json")       # programme, semesters and courses (single source of truth)
UNITS    <- load_units("data/units")          # study tabs per course (R/units.R)
MATERIAL <- load_material("data/material")    # material imported from the user's drive (R/material.R)
app_log("INFO", "Data loaded: ", length(PLAN$courses), " courses, ", length(UNITS), " courses with study tabs, ",
        sum(vapply(UNITS, function(u) length(u$tabs), 0L)), " tabs, ", length(MATERIAL), " courses with material")

# ---- UI ----------------------------------------------------------------------------------------------------
create_ui <- function() {
  header <- dashboardHeader(
    title = tags$span(class = "brand", tags$span(class = "brand-mark", "IMT"), " Mecatr\u00f3nica"),
    titleWidth = 270,
    tags$li(class = "dropdown hdr-tools",
            tags$a(href = "#", title = "Pantalla completa", onclick = "tecFull(); return false;", icon("expand")),
            tags$a(href = "#", title = "Buscar (Ctrl+K)", onclick = "tecSearchOpen(); return false;", icon("search"))))
  sidebar <- dashboardSidebar(width = 270,
    do.call(sidebarMenu, c(list(id = "sidebar_menu"), nav_sidebar())),
    tags$div(class = "sidebar-foot", tags$div(class = "sf-mono", paste0("/ ", PLAN$program$clave, " \u00b7 v", APP_VERSION)), PLAN$program$institucion))
  body <- dashboardBody(
    tags$head(
      tags$link(rel = "preconnect", href = "https://fonts.googleapis.com"),
      tags$link(rel = "stylesheet", href = "https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700;800&family=JetBrains+Mono:wght@400;600;700&display=swap"),
      tags$link(rel = "stylesheet", href = "css/global.css"),
      tags$link(rel = "stylesheet", href = "css/theme.css"),
      tags$script(src = "js/app.js"),
      tags$script(src = "js/dg_story.js"),
      tags$title("IMT \u00b7 Ingeniero en Mecatr\u00f3nica")),
    search_overlay(),
    nav_tab_items())
  dashboardPage(header, sidebar, body, skin = "black", title = "IMT \u00b7 Ingeniero en Mecatr\u00f3nica")
}

# ---- server ------------------------------------------------------------------------------------------------
create_server <- function() {
  function(input, output, session) {
    app_log("INFO", "Browser session opened")
    session$onSessionEnded(function() app_log("INFO", "Browser session closed"))
    mat_rv <- reactiveVal(0)
    register_unit_charts(output)
    register_home_charts(output)
    register_lazy_tabs(output)
    register_material(output, mat_rv)
    plan_server(output)
    home_server("home")
    importer_server("imp", mat_rv)
    search_server(input, output, session, mat_rv)
    observeEvent(input$nav_go, nav_goto(session, input$nav_go))
  }
}
