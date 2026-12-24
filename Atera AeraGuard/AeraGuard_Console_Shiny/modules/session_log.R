# modules/session_log.R -- Connections > Log
# The console's log: hub link events, alerts, site loads, errors.

session_log_ui <- function(id) {
  ns <- NS(id)
  tagList(data_note("Hub events for this console run. Everything the console logs, with the session files and a Diagnostics zip, is in the Debug Console."),
          section_box("Hub events", icon_name = "list", DTOutput(ns("log")), downloadButton(ns("csv"), "Download CSV")))
}

session_log_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    log_df <- changes({ hub_tick(am); req(nrow(hub$log) > 0); hub$log })
    output$log <- renderDT({ lg <- log_df(); req(lg)
      datatable(lg, rownames = FALSE, options = list(dom = "tp", pageLength = 25)) |>
        formatStyle("level", color = styleEqual(c("alert", "error", "warn"), c("#C0392B", "#C0392B", "#D68910"))) })
    output$csv <- downloadHandler(filename = function() "AeraGuard_console_log.csv", content = function(f) utils::write.csv(hub$log, f, row.names = FALSE))
  })
}
