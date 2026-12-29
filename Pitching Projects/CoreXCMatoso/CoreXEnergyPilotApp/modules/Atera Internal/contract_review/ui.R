# modules/Atera Internal/contract_review/ui.R
# INTERNAL: Draft 2 payments, money at risk and the changes requested from Mila.

contract_review_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("file-contract", "Contract review (internal)",
      "Fee terms are confidential between Vidina and Atera (clause 11.6). Keep this page off before sharing the app."),
    fluidRow(
      box(title = "Payments as drafted (80% advance, 20% held)", status = "primary", solidHeader = TRUE, width = 6,
        plotly::plotlyOutput(ns("pay"), height = "320px")),
      box(title = "Money at risk: as drafted vs as requested", status = "danger", solidHeader = TRUE, width = 6,
        plotly::plotlyOutput(ns("risk"), height = "320px"))),
    fluidRow(box(title = "Changes requested from Mila (email, 23 Dec 2026)", status = "warning", solidHeader = TRUE, width = 12,
      DT::DTOutput(ns("issues"))))
  )
}
