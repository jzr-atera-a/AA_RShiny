# ---- module ----------------------------------------------
# id:           decision_log
# name:         Decision log
# icon:         book-open
# description:  Every recorded decision with its rationale and when to revisit it
# packages:     shiny, DT
# -----------------------------------------------------------

decision_log_ui <- function(id) {
  ns <- NS(id)
  card(NULL, DTOutput(ns("log")), downloadButton(ns("dl"), "Download CSV", class = "btn-ghost sm"))
}

decision_log_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    log <- reactive({
      d <- latest_by(ctx$read("decisions"), "decision_id"); d <- d[d$status == "decided", , drop = FALSE]
      d <- d[!nzchar(d$programme_id) | d$programme_id %in% ctx$data$programmes()$programme_id, , drop = FALSE]
      o <- ctx$read("decision_options")
      data.frame(Decided = substr(d$decided_at, 1, 10), Decision = d$title, Outcome = o$label[match(d$outcome_option, o$option_id)],
                 Rationale = d$outcome_rationale, `Revisit if` = d$revisit_if, Driver = d$driver, `Recorded by` = d$decided_by,
                 check.names = FALSE)[order(d$decided_at, decreasing = TRUE), , drop = FALSE]
    })
    output$log <- renderDT(datatable(log(), rownames = FALSE, options = list(pageLength = 15, dom = "ftip", scrollX = TRUE)))
    output$dl <- downloadHandler(filename = function() paste0("decision_log_", Sys.Date(), ".csv"),
      content = function(f) { ctx$log_view("decision_log", "all", "download"); utils::write.csv(log(), f, row.names = FALSE) })
  })
}
