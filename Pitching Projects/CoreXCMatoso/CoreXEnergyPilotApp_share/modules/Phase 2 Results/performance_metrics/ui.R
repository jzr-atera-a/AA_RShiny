# modules/Phase 2 Results/performance_metrics/ui.R
# Scorecard for Joseph's analytics and M&V scope.

performance_metrics_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("tachometer-alt", "Performance metrics \u2013 analytics & M&V",
      "The measures Joseph's work is judged on, stage by stage, with targets from v17 and the acceptance criteria. Results are from the simulated data and plan."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", sim_badge(), " ", SOURCE_NOTE),
      div(class = "slide-panel",
        span(class = "slide-pill", "SCORECARD"),
        uiOutput(ns("kpis")),
        fluidRow(column(5, plotly::plotlyOutput(ns("status_plot"), height = "300px")),
                 column(7, plotly::plotlyOutput(ns("unit_plot"), height = "300px"))),
        DT::DTOutput(ns("table")),
        concept_note(tags$strong("Committed vs reported: "), "Joseph commits to the data, model, method and reporting metrics. Savings, uptake and recovery are measured and reported honestly, never guaranteed: they depend on data, operators and the plant.")
      ),
      reference_panel_ui(c("ashrae2014", "evo2022"))
    ))
  )
}
