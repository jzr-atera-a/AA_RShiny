# modules/Home/app_home.R - Start Here: what is in the Atera Operations Hub and where to find it.
# Built from the registry (modules/_module_registry.yml): one card per main group with its line, and one row per section
# (its line + its tabs). Tapping a row opens that section.

app_home_ui <- function(id) {
  ns <- NS(id)
  layout <- nav_layout(loader$registry, loader$get_all_module_ids())
  meta <- loader$registry$modules
  cards <- lapply(Filter(function(g) g$id != "home", layout$groups), function(g) {
    rows <- lapply(g$sections, function(s) {
      tabs <- vapply(s$modules, function(m) s$tab_labels[[m]] %||% meta[[m]]$label %||% m, "")
      tags$a(class = paste("home-row", if (!is.null(s$tone)) paste0("home-tone-", s$tone)), href = "#",
             onclick = sprintf("Shiny.setInputValue('%s', '%s', {priority: 'event'}); return false;", ns("go"), s$modules[[1]]),
             tags$div(class = "home-row-title", icon(s$icon %||% "circle"), " ", s$label),
             if (!is.null(s$blurb)) tags$div(class = "home-row-blurb", s$blurb),
             if (length(tabs) > 1) tags$div(class = "home-row-tabs", paste(tabs, collapse = "  \u00b7  ")))
    })
    tags$div(class = "home-card",
             tags$div(class = "home-card-head", icon(g$icon), " ", g$label),
             if (!is.null(g$blurb)) tags$div(class = "home-card-blurb", g$blurb),
             tags$div(class = "home-rows", rows))
  })
  tagList(
    tags$div(class = "home-intro",
      tags$h2("Atera Operations Hub"),
      tags$p("Business operations, strategy, knowledge and technical design tools in one app. The menu on the left has nine",
             "main groups; each holds related sections, and each section shows its tools as tabs across the top of the page.",
             "Tap any line below to go there."),
      tags$p(class = "home-keys", icon("key"), " Keys load by themselves from the keys folder (", tags$code("C:/111_SecA/_q_api"),
             "). Check or change them in API Settings.")),
    tags$div(class = "home-grid", cards)
  )
}

app_home_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    observeEvent(input$go, nav_goto(session, input$go))
  })
}
