# modules/Data Sources/data_lineage/ui.R
# Where each source goes: sources -> computations -> deliverables, one tag followed end to end, and the data contract.

data_lineage_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("stream", "Data lineage",
      "Which source feeds which computation and which deliverable, how one tag travels from the historian to the result, and what is agreed for each source."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      div(class = "concept-note", style = "margin-bottom:10px;", sim_badge(), " ", SOURCE_NOTE),
      tabsetPanel(id = ns("tabs"),
        tabPanel(title = tagList(icon("stream"), " Sources to results"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "10 SOURCES \u2192 6 COMPUTATIONS \u2192 DELIVERABLES"),
            tags$h3("The PI historian and the Decision Log carry the measurement; a late Decision Log stops the weekly result"),
            plotly::plotlyOutput(ns("sankey"), height = "520px"),
            plotly::plotlyOutput(ns("matrix"), height = "380px"),
            concept_note("Read the matrix across: a source used by many computations is a single point of failure, so it gets the earliest 'needed by' date and the strictest checks."))),
        tabPanel(title = tagList(icon("route"), " One tag end to end"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "CM.L1.KLN1.FG.FLOW"),
            tags$h3("From an hourly gas-flow reading to a line of the weekly result"),
            arch_block(ARCH_TAG))),
        tabPanel(title = tagList(icon("file-contract"), " Data contract"), br(),
          div(class = "slide-panel",
            span(class = "slide-pill", "WHAT IS AGREED FOR EACH SOURCE"),
            tags$h3("Owner, route, frequency, checks and the date each source is needed"),
            cx_table(SOURCE_CONTRACT),
            concept_note("Handling rules for every source: only in the shared project workspace in the Client's environment; Historian tag names, stated units and time stamps with time zone (Schedule 3)."))),
        tabPanel(title = tagList(icon("book"), " Sources"), br(),
          reference_panel_ui(c("agreement_d2", "d2w2026", "cesmii2026", "evo2022")))
      )))
  )
}
