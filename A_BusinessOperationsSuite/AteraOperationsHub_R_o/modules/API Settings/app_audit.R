# modules/API Settings/app_audit.R
# Subtab: Audit (API Settings > Keys Folder) - the Android app's "App Lock & Audit" without the lock (the lock uses the
# phone's own screen lock, so it is phone-only): every change the app wrote, from the kept session log files
# (lines tagged [Audit]: BigQuery writes, APIs switched off).

app_audit_ui <- function(id) {
  ns <- NS(id)
  tagList(box(title = "Audit: changes the app wrote", status = "primary", solidHeader = TRUE, width = 12,
    p("Every change the app writes to BigQuery (inserts, updates, deletes, new tables) and every Google API switched off, read from the kept session log files (API Settings > Debug Console > Session Logs)."),
    p(class = "text-muted", "The Android app also has an App Lock (the phone's fingerprint / PIN); that part is phone-only."),
    actionButton(ns("refresh"), "Refresh", icon = icon("rotate")),
    br(), br(), DT::DTOutput(ns("table")),
    text_save_ui(ns("save_list"), "Save list")))
}

app_audit_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    tick <- reactiveVal(0)
    observeEvent(input$refresh, tick(tick() + 1))
    rows <- reactive({ tick(); try(session_log_sync(), silent = TRUE); audit_rows() })
    output$table <- DT::renderDT(DT::datatable(rows(), rownames = FALSE, options = list(pageLength = 25, scrollX = TRUE, order = list(list(0, "desc")))))
    text_save_server("save_list", tab_id = id, spec = function() list(title = "Audit - changes the app wrote", data = rows()))
  })
}
