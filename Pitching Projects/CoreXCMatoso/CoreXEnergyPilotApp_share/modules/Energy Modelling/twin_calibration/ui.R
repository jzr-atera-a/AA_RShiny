# modules/Energy Modelling/twin_calibration/ui.R
# Phase 2 weeks 1-2: replay recorded shifts through the twin and test it against the meters.

twin_calibration_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("sliders-h", "Twin calibration",
      "Phase 2, weeks 1\u20132: Michael's NVIDIA twin replays recorded post-retrofit shifts; Joseph sets the tolerance, runs the test and signs off each unit before the twin can rank changes."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", sim_badge(), " ", SOURCE_NOTE),
      div(class = "slide-panel",
        span(class = "slide-pill", "TOLERANCE: NMBE \u00b15%, CV(RMSE) \u2264 15% [CONFIRM IN WEEK 1]"),
        tags$h3("Before calibration two units miss the tolerance; after it all six pass"),
        uiOutput(ns("kpis")),
        fluidRow(column(6, plotly::plotlyOutput(ns("bias_plot"), height = "340px")),
                 column(6, selectInput(ns("unit"), "Unit", choices = setNames(UNITS$unit, UNITS$name), selected = "KLN2"),
                        plotly::plotlyOutput(ns("scatter"), height = "280px"))),
        DT::DTOutput(ns("table")),
        concept_note(tags$strong("If a unit will not calibrate: "), "measure it on metered savings only (IPMVP Option B) and stop relying on the twin there, as the acceptance criteria propose. Final limits are set in week 1, once meter accuracy is known.")
      ),
      reference_panel_ui(c("ashrae2014", "grieves2017", "evo2022")),
      story_panel("story_calib", STORIES$calib, "Animated: replay, compare, correct, sign off")
    ))
  )
}
