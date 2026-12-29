# modules/Data Architecture/recommendation_lifecycle/ui.R
# A recommendation's life from scenario to measured result, the simulated Phase 2 decisions, and change control.

recommendation_lifecycle_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("recycle", "Recommendation lifecycle",
      "Every recommendation is proposed, checked, shown, decided, recorded and measured, and every change to how savings are measured is a new version with an approver."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", contract_badge(), " ", ARCH_NOTE),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("recycle"), " Lifecycle"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "X17 \u2192 X18 \u2192 X19 \u2192 X20"),
            tags$h3("Advice only becomes a saving after a human accepts it and the Decision Log records when it was in use"),
            arch_block(ARCH_LIFE))),
        tabPanel(title = tagList(icon("random"), " Phase 2 decisions"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "SIMULATED DECISION LOG"),
            tags$h3(textOutput(ns("head"), inline = TRUE)),
            uiOutput(ns("kpis")),
            plotly::plotlyOutput(ns("sankey"), height = "360px"),
            fluidRow(column(6, plotly::plotlyOutput(ns("by_type"), height = "300px")),
                     column(6, plotly::plotlyOutput(ns("weekly"), height = "300px"))),
            plotly::plotlyOutput(ns("expected"), height = "260px"),
            concept_note(sim_badge(), " From the simulated Phase 2 Decision Log (64 recommendations from 21 April). Declines are information, not failure: they show which changes operators trust."))),
        tabPanel(title = tagList(icon("history"), " Change control and audit trail"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "NOTHING CHANGES SILENTLY"),
            tags$h3("Every event leaves a record that someone other than its author can check"),
            cx_table(AUDIT_TRAIL),
            design_cards(list(
              dcard("New version, never an edit", "Baselines, measure definitions and limits are files with a version number; the old version stays readable.", "#4F46E5"),
              dcard("An approver for every change", "A change to how savings are measured needs the Site's approval before it applies to any day.", "#E11D48"),
              dcard("Applies forward only", "A new version applies from its approval date; past weeks are not recalculated unless all parties agree.", "#D97706"),
              dcard("Same figure everywhere", "The weekly result in Digital2win's screen, the report and the app comes from one calculation (X16, X20).", "#16A34A"))))),
        tabPanel(title = tagList(icon("book"), " Sources"), br(),
          reference_panel_ui(c("agreement_d2", "d2w2026", "bojinov2023", "evo2020", "evo2022")))
      )))
  )
}
