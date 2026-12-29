# global.R - packages, data and the UI / server factories.

suppressPackageStartupMessages({
  library(shiny)
  library(shinydashboard)
  library(yaml)
  library(jsonlite)
  library(htmltools)
})
# plotly and DT are always called with their namespace (plotly::, DT::) because other packages
# (e.g. httr) mask functions such as config(); no %>% is used anywhere.
stopifnot(requireNamespace("plotly", quietly = TRUE), requireNamespace("DT", quietly = TRUE))

APP_VERSION <- "2.0.0"
# never stop in the R debugger: a Browse[1]> prompt in RStudio freezes the app (lesson from the TEC app)
options(error = NULL, shiny.error = NULL, warn = 0)
APP_DIR <- normalizePath(".", winslash = "/")

for (f in sort(list.files("R", pattern = "[.]R$", full.names = TRUE))) source(f, local = FALSE)
for (f in sort(list.files("modules", pattern = "[.]R$", full.names = TRUE, recursive = TRUE))) source(f, local = FALSE)

app_log_start(APP_VERSION)                         # record file: ~/.jbs_mba_app/app_log.txt (see R/app_log.R)
# ---- data ------------------------------------------------------------------------------------------------
REG      <- load_registry("data/courses.yml")      # terms -> courses (single source of truth)
WORKS    <- load_works("data/works.yml")
DIAGRAMS <- load_diagrams("data/diagrams.yml")
STORY    <- load_storyboards("data/storyboards.yml")   # deck content redrawn as diagrams (no slide images)
local({ a <- attach_stories(DIAGRAMS, STORY, load_stories("data/stories.yml")); DIAGRAMS <<- a$diagrams; STORY <<- a$storyboards })
TOOLS    <- yaml::read_yaml("modules/_module_registry.yml")
UNITS    <- load_units("data/units")                    # unit / assessment / exam tabs per course (R/units.R)
build_learn_index(); build_lab_index()                 # study tools (R/learn.R)
INS      <- setNames(lapply(names(WORKS), read_insights), names(WORKS))
ANA      <- setNames(lapply(names(WORKS), read_analysis), names(WORKS))
FULLTEXT <- load_fulltext("data/fulltext")                # full text of every work (R/fulltext.R)
LAYOUT   <- nav_layout(REG, TOOLS, WORKS)
nav_register(LAYOUT)
app_log("INFO", "Data loaded: ", length(WORKS), " works, ", length(DIAGRAMS), " diagrams, ", sum(vapply(UNITS, function(u) length(u$tabs), 0L)), " unit tabs, ", sum(vapply(REG$terms, function(t) length(t$courses), 0L)), " courses")

# ---- UI ----------------------------------------------------------------------------------------------------
create_ui <- function() {
  header <- dashboardHeader(
    title = tags$span(class = "brand", tags$span(class = "brand-mark", "JBS"), " MBA Course App"),
    titleWidth = 290,
    tags$li(class = "dropdown hdr-tools",
            tags$a(href = "#", id = "btn_full", title = "Full screen", onclick = "jbsFull(); return false;", icon("expand")),
            tags$a(href = "#", title = "Search", onclick = "jbsSearchOpen(); return false;", icon("search"))))
  sidebar <- dashboardSidebar(width = 290,
    do.call(sidebarMenu, c(list(id = "sidebar_menu"), nav_sidebar_items(LAYOUT))),
    tags$div(class = "sidebar-foot", paste0("v", APP_VERSION, " \u00b7 ", REG$programme$name)))
  body <- dashboardBody(
    tags$head(
      tags$link(rel = "stylesheet", href = "css/fonts.css"),          # fonts bundled: the app works offline
      tags$link(rel = "stylesheet", href = "katex/katex.min.css"),
      tags$script(src = "katex/katex.min.js"), tags$script(src = "katex/auto-render.min.js"),
      tags$link(rel = "stylesheet", href = "css/global.css"),
      tags$link(rel = "stylesheet", href = "css/theme.css"),
      tags$link(rel = "stylesheet", href = "css/learn.css"),
      tags$script(src = "js/app.js"),
      tags$script(src = "js/dg_story.js"),
      tags$script(src = "ace/ace.js"), tags$script(src = "ace/mode-r.js"), tags$script(src = "ace/theme-one_dark.js"),
      tags$script(src = "js/learn.js"),
      tags$title("JBS MBA Course App")),
    search_overlay(),
    do.call(tabItems, nav_tab_items(LAYOUT)))
  dashboardPage(header, sidebar, body, skin = "blue", title = "JBS MBA Course App")
}

# ---- server ------------------------------------------------------------------------------------------------
create_server <- function() {
  function(input, output, session) {
    app_log("INFO", "Browser session opened")
    session$onSessionEnded(function() app_log("INFO", "Browser session closed"))
    # external links: inside the RStudio window they open in the default browser (www/js/app.js)
    observeEvent(input$jbs_open_url, { u <- input$jbs_open_url$url %||% ""
      if (grepl("^https?://", u)) { app_log("INFO", "Opening in the default browser: ", u); tryCatch(utils::browseURL(u), error = function(e) app_log("WARN", "Could not open ", u, ": ", conditionMessage(e))) } })
    home_server("home")
    for (wid in names(WORKS)) register_charts(output, wid, INS[[wid]])
    for (wid in names(STORY)) register_story_charts(output, wid)
    register_unit_charts(output)
    register_lazy_tabs(output)
    learn_server(input, output, session)             # simulators, quizzes, code labs, progress (R/learn.R)
    analytics_server("analytics")
    programme_server("programme")
    app_try("Starting the Admin tab", admin_server("admin"))
    search_server(input, output, session)
    # links of the form Shiny.setInputValue('nav_go', '<course or tab id>')
    observeEvent(input$nav_go, nav_goto(session, input$nav_go))
  }
}
