# ---- module ----------------------------------------------
# id:           experiment_library
# name:         Experiment library
# icon:         book
# description:  Kinds of test, what each shows, cost, time and evidence strength
# packages:     shiny, DT
# -----------------------------------------------------------

experiment_library_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Start cheap and fast (what people say), then move to stronger tests (what people do, then what they pay). ",
         "This list is based on common lean-startup practice; Strategyzer's Experiment Library has a fuller set."),
    card(NULL, DTOutput(ns("lib"))))
}

experiment_library_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    output$lib <- renderDT({
      d <- EXPERIMENT_LIBRARY
      names(d) <- c("Experiment", "What it shows", "Cost", "Set-up", "Runs for", "Evidence (1-5)")
      datatable(d, rownames = FALSE, options = list(pageLength = 20, dom = "ft"))
    })
  })
}
