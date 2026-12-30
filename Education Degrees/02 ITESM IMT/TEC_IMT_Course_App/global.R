# global.R - packages, data and the UI / server factories of the TEC IMT Course App.

source("R/debug_capture.R")          # first: copy of the R console for Herramientas > Depuracion (also catches the start-up)
Sys.setenv(NO_COLOR = "1"); options(crayon.enabled = FALSE, cli.num_colors = 1L)
# never stop in the R debugger (RStudio "Break in code", options(error = browser)): a paused R session freezes every page of the app
options(error = NULL, shiny.error = NULL, warn = 0)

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
if (dir.exists("data/material/full")) shiny::addResourcePath("matfull", normalizePath("data/material/full"))
LEARN_SEM <- if (file.exists("data/learn_sem.json")) jsonlite::read_json("data/learn_sem.json", simplifyVector = FALSE) else list()
build_learn_index(); build_lab_index()                # study tools (R/learn.R)
app_log("INFO", "Data loaded: ", length(PLAN$courses), " courses, ", length(UNITS), " courses with study tabs, ",
        sum(vapply(UNITS, function(u) length(u$tabs), 0L)), " tabs")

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
      tags$link(rel = "stylesheet", href = "css/fonts.css"),
      tags$link(rel = "stylesheet", href = "css/global.css"),
      tags$link(rel = "stylesheet", href = "css/theme.css"),
      tags$script(src = "js/app.js"),
      tags$script(src = "js/tec_kg.js"),
      tags$script(src = "ace/ace.js"), tags$script(src = "ace/mode-r.js"), tags$script(src = "ace/theme-one_dark.js"),
      tags$script(src = "js/tec_flow.js"), tags$script(src = "js/tec_learn.js"),
      tags$link(rel = "stylesheet", href = "katex/katex.min.css"), tags$script(src = "katex/katex.min.js"), tags$script(src = "katex/auto-render.min.js"),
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
    register_unit_charts(output)
    register_home_charts(output)
    register_lazy_tabs(output)
    plan_server(output)
    material_server(output)
    learn_server(input, output, session)
    # external links (SAMP, programa sintetico...): inside the RStudio window they would open a blank RStudio window,
    # so the app asks R to open them in the computer's default browser
    observeEvent(input$tec_open_url, { u <- input$tec_open_url$url %||% ""
      if (grepl("^https?://", u)) { app_log("INFO", "Opening in the default browser: ", u); tryCatch(utils::browseURL(u), error = function(e) app_log("WARN", "Could not open ", u, ": ", conditionMessage(e))) } })
    home_server("home")
    debug_capture_stderr()                   # R messages, warnings and errors -> console copy, marked [stderr]
    debug_server("dbg")                      # Herramientas > Depuracion
    admin_server("adm")                      # Extraer material: one text file per semester (modules/admin.R)
    search_server(input, output, session)
    observeEvent(input$nav_go, nav_goto(session, input$nav_go))
  }
}
