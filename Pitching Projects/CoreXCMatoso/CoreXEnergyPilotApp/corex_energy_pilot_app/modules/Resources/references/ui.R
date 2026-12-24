# modules/Resources/references/ui.R

references_ui <- function(id) {
  ns <- NS(id)
  tagList(
    page_header("book", "References",
      "Harvard-style sources behind the public figures and methods in this app. Operating data are simulated and are not claims from these sources."),
    fluidRow(box(title = NULL, status = "primary", solidHeader = FALSE, width = 12,
      DT::DTOutput(ns("refs"))))
  )
}
