# modules/audit_log_view.R
# Every publish, delete and Quest send the suite made (R/utils_audit.R), newest first.

audit_log_view_ui <- function(id) {
  ns <- NS(id)
  tagList(div(class = "suite-note", "Kept as data/_audit.log (one JSON line per change: uploads, saved records, acknowledgements, sign-offs, jobs, saved files)."),
          downloadButton(ns("csv"), "Download CSV", class = "btn-sm"), br(), br(),
          DT::DTOutput(ns("table")))
}

audit_log_view_server <- function(id, api_manager = NULL) {
  moduleServer(id, function(input, output, session) {
    data <- reactive({ invalidateLater(5000); audit_read() })
    output$table <- DT::renderDT(DT::datatable(data(), rownames = FALSE, options = list(pageLength = 15, order = list())))
    output$csv <- downloadHandler(filename = function() "aeraguard_audit.csv",
                                  content = function(file) utils::write.csv(audit_read(5000), file, row.names = FALSE))
  })
}
