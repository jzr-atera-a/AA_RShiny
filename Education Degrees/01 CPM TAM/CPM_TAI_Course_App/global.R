# global.R - paquetes, datos y las fábricas de UI y servidor de la app CPM_TAI
# (Técnico en Automatización Industrial · CPM, con el proyecto integrador de la tesis CPM).

Sys.setenv(NO_COLOR = "1")
options(error = NULL, shiny.error = NULL, warn = 0, encoding = "UTF-8")

suppressPackageStartupMessages({
  library(shiny)
  library(shinydashboard)
  library(jsonlite)
  library(htmltools)
  library(plotly)       # la app de la tesis usa plot_ly(), layout() y %>% sin prefijo
  library(DT)
})

APP_VERSION <- "1.0.0"
APP_DIR <- normalizePath(".", winslash = "/")

for (f in sort(list.files("R", pattern = "[.]R$", full.names = TRUE), method = "radix")) source(f, local = FALSE, encoding = "UTF-8")
for (f in sort(list.files("modules", pattern = "[.]R$", full.names = TRUE), method = "radix")) source(f, local = FALSE, encoding = "UTF-8")

app_log_start(APP_VERSION)
# ---- datos -------------------------------------------------------------------------------------------------
PLAN  <- load_plan("data/plan.json")       # carrera, bloques y módulos
UNITS <- load_units("data/units")          # pestañas de estudio de cada módulo
for (id in names(PLAN$courses)) { PLAN$courses[[id]]$roman <- PLAN$courses[[id]]$roman %||% ""; PLAN$courses[[id]]$etapas <- unlist(PLAN$courses[[id]]$etapas) }
PLAN$etapas <- lapply(PLAN$etapas, function(e) { e$modulos <- unlist(e$modulos); e })
LEARN_SEM <- list()
build_learn_index(); build_lab_index()
app_log("INFO", "Datos cargados: ", length(PLAN$courses), " m\u00f3dulos, ", sum(vapply(UNITS, function(u) length(u$tabs), 0L)), " pesta\u00f1as")

# ---- UI ----------------------------------------------------------------------------------------------------
create_ui <- function() {
  header <- dashboardHeader(
    title = tags$span(class = "brand", tags$span(class = "brand-mark", "CPM"), " Automatizaci\u00f3n Industrial"),
    titleWidth = 290,
    tags$li(class = "dropdown hdr-tools",
            tags$a(href = "#", title = "Pantalla completa", onclick = "tecFull(); return false;", icon("expand")),
            tags$a(href = "#", title = "Buscar (Ctrl+K)", onclick = "tecSearchOpen(); return false;", icon("search"))))
  sidebar <- dashboardSidebar(width = 290,
    tags$div(class = "sidebar-logo", tags$img(src = "img/logo_cpm.svg", alt = "CPM \u00b7 Colegio y Proyectos en Microelectr\u00f3nica, S.C.")),
    do.call(sidebarMenu, c(list(id = "sidebar_menu"), nav_sidebar())),
    tags$div(class = "sidebar-foot", tags$div(class = "sf-mono", paste0("/ ", PLAN$program$clave, " \u00b7 v", APP_VERSION)), PLAN$program$institucion))
  body <- dashboardBody(
    tags$head(
      tags$link(rel = "stylesheet", href = "css/fonts.css"),
      tags$link(rel = "stylesheet", href = "css/global.css"),
      tags$link(rel = "stylesheet", href = "css/theme.css"),
      tags$link(rel = "stylesheet", href = "css/tesis.css"),
      tags$link(rel = "stylesheet", href = "css/cpm.css"),
      tags$link(rel = "icon", href = "img/logo_cpm.svg"),
      tags$script(src = "js/app.js"),
      tags$script(src = "js/tec_kg.js"),
      tags$script(src = "ace/ace.js"), tags$script(src = "ace/mode-r.js"), tags$script(src = "ace/theme-one_dark.js"),
      tags$script(src = "js/tec_flow.js"), tags$script(src = "js/tec_learn.js"),
      tags$link(rel = "stylesheet", href = "katex/katex.min.css"), tags$script(src = "katex/katex.min.js"), tags$script(src = "katex/auto-render.min.js"),
      tags$script(src = "js/dg_story.js"), tags$script(src = "js/cpm.js"),
      # resaltado de los listados de código de los apéndices de la tesis (si hay conexión; sin ella se ven sin color)
      tags$link(rel = "stylesheet", href = "https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/styles/atom-one-dark.min.css"),
      tags$script(src = "https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/highlight.min.js"),
      tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
      tags$title("CPM \u00b7 T\u00e9cnico en Automatizaci\u00f3n Industrial")),
    search_overlay(),
    nav_tab_items())
  dashboardPage(header, sidebar, body, skin = "blue", title = "CPM \u00b7 T\u00e9cnico en Automatizaci\u00f3n Industrial")
}

# ---- servidor ----------------------------------------------------------------------------------------------
create_server <- function() {
  function(input, output, session) {
    app_log("INFO", "Sesi\u00f3n abierta")
    register_unit_charts(output)
    register_home_charts(output)
    register_lazy_tabs(output)
    plan_server(output)
    learn_server(input, output, session)
    tesis_server(input, output, session)
    observeEvent(input$tec_open_url, { u <- input$tec_open_url$url %||% ""
      if (grepl("^https?://", u)) tryCatch(utils::browseURL(u), error = function(e) NULL) })
    home_server("home")
    search_server(input, output, session)
    observeEvent(input$nav_go, nav_goto(session, input$nav_go))
  }
}
