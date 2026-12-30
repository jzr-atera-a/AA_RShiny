# global.R - packages, data and the UI / server factories of the ACFR MPhil app
# (Master of Philosophy - Bayesian Learning applied in Robotics, School of Engineering and IT, The University of Sydney).

Sys.setenv(NO_COLOR = "1")
options(error = NULL, shiny.error = NULL, warn = 0, encoding = "UTF-8")

suppressPackageStartupMessages({
  library(shiny)
  library(shinydashboard)
  library(jsonlite)
  library(htmltools)
  library(plotly)       # the research apps call plot_ly(), layout() and %>% without a prefix
  library(DT)
  if (requireNamespace("ggplot2", quietly = TRUE)) library(ggplot2)
})

APP_VERSION <- "1.0.0"
APP_DIR <- normalizePath(".", winslash = "/")

for (f in sort(list.files("R", pattern = "[.]R$", full.names = TRUE), method = "radix")) source(f, local = FALSE, encoding = "UTF-8")
for (f in sort(list.files("modules", pattern = "[.]R$", full.names = TRUE), method = "radix")) source(f, local = FALSE, encoding = "UTF-8")

app_log_start(APP_VERSION)
# ---- data ----------------------------------------------------------------------------------------------------
PLAN  <- load_plan("data/plan.json")
UNITS <- load_units("data/units")
LEARN_SEM <- list()
build_learn_index(); build_lab_index()
papers_load_all()
app_log("INFO", "Data loaded: ", length(PLAN$courses), " module(s), ", sum(vapply(UNITS, function(u) length(u$tabs), 0L)), " study tabs, ",
        length(Filter(Negate(is.null), PAPER_DATA)), " research apps")

# ---- UI ------------------------------------------------------------------------------------------------------
create_ui <- function() {
  header <- dashboardHeader(
    title = tags$span(class = "brand", tags$span(class = "brand-mark", "ACFR"), " MPhil \u00b7 Bayesian Learning"),
    titleWidth = 300,
    tags$li(class = "dropdown hdr-tools",
            tags$a(href = "#", title = "Full screen", onclick = "tecFull(); return false;", icon("expand")),
            tags$a(href = "#", title = "Search (Ctrl+K)", onclick = "tecSearchOpen(); return false;", icon("search"))))
  sidebar <- dashboardSidebar(width = 300,
    tags$div(class = "sidebar-logo", tags$img(src = "img/acfr_logo.png", alt = "Australian Centre for Field Robotics")),
    do.call(sidebarMenu, c(list(id = "sidebar_menu"), nav_sidebar())),
    tags$div(class = "sidebar-foot", tags$div(class = "sf-mono", paste0("/ MPHIL \u00b7 v", APP_VERSION)), "School of Engineering and IT \u00b7 The University of Sydney"))
  body <- dashboardBody(
    tags$head(
      tags$link(rel = "stylesheet", href = "css/fonts.css"),
      tags$link(rel = "stylesheet", href = "css/global.css"),
      tags$link(rel = "stylesheet", href = "css/theme.css"),
      tags$link(rel = "stylesheet", href = "css/acfr.css"),
      tags$link(rel = "stylesheet", href = "css/mphil.css"),
      tags$link(rel = "icon", href = "img/acfr_logo.png"),
      tags$script(src = "js/app.js"), tags$script(src = "js/tec_kg.js"),
      tags$script(src = "ace/ace.js"), tags$script(src = "ace/mode-r.js"), tags$script(src = "ace/theme-one_dark.js"),
      tags$script(src = "js/tec_flow.js"), tags$script(src = "js/tec_learn.js"),
      tags$link(rel = "stylesheet", href = "katex/katex.min.css"), tags$script(src = "katex/katex.min.js"), tags$script(src = "katex/auto-render.min.js"),
      tags$script(src = "js/dg_story.js"), tags$script(src = "js/mphil.js"),
      tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
      tags$title("ACFR \u00b7 MPhil in Bayesian Learning applied in Robotics")),
    search_overlay(),
    nav_tab_items())
  dashboardPage(header, sidebar, body, skin = "blue", title = "ACFR \u00b7 MPhil in Bayesian Learning applied in Robotics")
}

# ---- server --------------------------------------------------------------------------------------------------
create_server <- function() {
  function(input, output, session) {
    app_log("INFO", "Browser session opened")
    register_unit_charts(output)
    register_home_charts(output)
    register_glance_charts(output)
    register_lazy_tabs(output)
    plan_server(output)
    learn_server(input, output, session)
    papers_server(input, output, session)
    admin_server("adm")
    observeEvent(input$tec_open_url, { u <- input$tec_open_url$url %||% ""
      if (grepl("^https?://", u)) tryCatch(utils::browseURL(u), error = function(e) NULL) })
    home_server("home")
    search_server(input, output, session)
    observeEvent(input$nav_go, nav_goto(session, input$nav_go))
  }
}
