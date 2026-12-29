# modules/Atera Engagement/atera_engagement/ui.R
# INTERNAL: Atera Analytics' role, phase days and fees, and open points with
# Vidina. Disable this module in modules/_module_registry.yml before sharing.

atera_engagement_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("user-tie", "Atera Analytics \u2013 role & fees (internal)",
      "Not for CoreX or Vidina screens. Set atera_engagement: enabled: false in modules/_module_registry.yml before sharing the app."),

    fluidRow(
      box(title = "Role", status = "primary", solidHeader = TRUE, width = 5,
        p(tags$strong("Analytics lead and delivery partner:"), " data foundations, baseline model, M&V plan and attribution rules, net-value ledger, savings verification and results."),
        p("CoreX's four questions land almost entirely in Atera's scope: Q1 accuracy targets, Q2 baseline and attribution, Q3 net effect and detection limits, Q4 model support. That strengthens the case for being named as analytics lead in the proposal."),
        uiOutput(ns("fees"))),
      box(title = "Phase 1 \u2013 where the 8 days go", status = "info", solidHeader = TRUE, width = 7,
        plotly::plotlyOutput(ns("days"), height = "300px"),
        concept_note(tags$strong("Watch the scope: "),
          "the M&V plan, frozen initiative register and net-value ledger CoreX is now asking for add about 2 days of work inside the fixed 8. ",
          "If CoreX wants more than the outline here, it is a scope change."))
    ),

    fluidRow(
      box(title = "Fees and terms", status = "primary", solidHeader = TRUE, width = 6, DT::DTOutput(ns("terms"))),
      box(title = "Open points with Vidina", status = "warning", solidHeader = TRUE, width = 6, DT::DTOutput(ns("open")))
    )
  )
}
