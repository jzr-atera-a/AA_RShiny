# modules/Contract Objectives/deliverables_plan/ui.R
# Schedule 1 deliverables (J1-J14), Schedule 4 acceptance, workload, acceptance story.

deliverables_plan_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("tasks", "Deliverables & acceptance",
      "Fourteen deliverables Joseph Zubizarreta (Atera Analytics) owns under the contract, each tested against a written criterion before it is accepted."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", contract_badge(), " ", CONTRACT_NOTE),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("stream"), " Deliverables timeline"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SCHEDULE 1"),
            tags$h3("Seven deliverables in Phase 1, seven in Phase 2; weekly rhythm from 16 April"),
            uiOutput(ns("kpis")),
            plotly::plotlyOutput(ns("gantt"), height = "520px"),
            DT::DTOutput(ns("table")),
            concept_note("If the history of Unchanged Units is not in by 5 February, J3 and J4 move to Phase 2 and the Phase 1 days go to the measurement plan, dry runs and the data pack. 22\u201326 March is a holiday week in Colombia, with no work planned.")
          )),
        tabPanel(title = tagList(icon("check-double"), " Acceptance criteria"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SCHEDULE 4"),
            tags$h3("Ten written tests; Site engineers confirm half of them"),
            fluidRow(column(5, plotly::plotlyOutput(ns("who_plot"), height = "320px")),
                     column(7, DT::DTOutput(ns("crit")))),
            concept_note(tags$strong("Accuracy limits: "), "ASHRAE Guideline 14 is the reference; limits are agreed by 16 April once meter accuracy is known. If not agreed, they default to a mean bias of \u00b110% and CV(RMSE) of 30% on hourly data. The simulated status column shows how the rehearsal would score today.")
          ),
          reference_panel_ui(c("ashrae2014"))),
        tabPanel(title = tagList(icon("clock"), " Workload"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "DAYS AND MEETINGS"),
            tags$h3("Meetings take about one day in seven of the analytics time"),
            plotly::plotlyOutput(ns("load"), height = "340px"),
            uiOutput(ns("load_text")),
            concept_note("Planned analyst days by week (from the delivery plan) against the contract's meeting cadence: a Tuesday technical call in Phase 1, Tuesday and Thursday calls in Phase 2, and a weekly call with the Supplier (assumed 30 minutes each).")
          )),
        tabPanel(title = tagList(icon("film"), " Acceptance story"), br(),
          story_panel("story_acceptance", STORIES$acceptance, "Animated: how a deliverable is tested, accepted or corrected"))
      )))
  )
}
