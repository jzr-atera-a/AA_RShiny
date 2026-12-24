# modules/documents.R -- M3 > Documents
# Operating instructions and specifications (drafted from the plan), and the
# project's shared Drive folders.

documents_ui <- function(id) {
  ns <- NS(id)
  tagList(fluidRow(
    column(6, section_box("Drafts from the plan", icon_name = "file-alt",
      p("Starting points for the M3 documents, written from the current kit and test set-up. Edit them in your document tool."),
      downloadButton(ns("instructions"), "Operating instructions (draft)"), br(), br(),
      downloadButton(ns("spec"), "Specifications (draft)"))),
    column(6, section_box("Drive folders", icon_name = "folder-open",
      selectInput(ns("folder"), "Folder", DRIVE_FOLDERS), actionButton(ns("list"), "List files", icon = icon("sync")),
      DTOutput(ns("files")), uiOutput(ns("drive_note"))))))
}

documents_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    output$instructions <- downloadHandler(filename = function() "AeraGuard_operating_instructions_DRAFT.md", content = function(f) {
      p <- am$plan; k <- kit_summary(p$items); c0 <- p$config
      writeLines(c("# AeraGuard operating instructions (draft)", "", "## What it is",
        "AeraGuard detects and tracks drones approaching or crossing a perimeter and alerts staff in plain words. It uses no jamming and transmits nothing.",
        "", "## Kit", paste0("- ", vapply(k$included, function(e) paste0(e$qty, " x ", e$name), "")),
        "", "## Set up (one working day)", sprintf("1. Place %d masts as in the site layout; keep the acoustic array %s m from generators.", as.integer(k$masts), fmt_n(as.numeric(c0$acoustic_standoff_m))),
        "2. Run Cat6 from each mast to the PoE switch at the operator station.", "3. Power the hub computer from the 230 V supply.",
        "4. Check every node is green in the console (Live status) and passes SAPIENT.", "5. Survey each node's position and heading; update the Siting planner.",
        "6. Fly a test crossing and confirm the alert on the console and the phones.",
        "", "## Alerts", "An alert says which wall was crossed, where the drone is heading and the likely drop. Acknowledge it on a phone or the console.",
        "", "## Evidence", "Every detection is logged with date, time, track and position in a hash-chained log. Export the evidence pack after each day.",
        "", "## Pack down", sprintf("About %s hours.", fmt_n(as.numeric(c0$packdown_hours)))), f)
    })
    output$spec <- downloadHandler(filename = function() "AeraGuard_specifications_DRAFT.csv", content = function(f) {
      inc <- kit_summary(am$plan$items)$included
      utils::write.csv(data.frame(item = vapply(inc, `[[`, "", "name"), qty = vapply(inc, function(e) e$qty, 0), power_w = vapply(inc, function(e) e$power_w, 0),
        range_m = vapply(inc, function(e) e$range_m, 0), mount_height_m = vapply(inc, function(e) e$mount_height_m, 0), ip = vapply(inc, function(e) e$ip_rating %||% "", ""),
        transmits = vapply(inc, function(e) isTRUE(e$emits_rf), TRUE), rf_band = vapply(inc, function(e) e$rf_band %||% "", "")), f, row.names = FALSE)
    })
    files <- eventReactive(input$list, tryCatch(drive_list(am$cfg$google$drive_root_id, input$folder), error = function(e) { showNotification(conditionMessage(e), type = "error"); data.frame() }))
    output$files <- renderDT({ f <- files(); req(nrow(f) > 0); datatable(f[, "name", drop = FALSE], rownames = FALSE, options = list(dom = "tp")) })
    output$drive_note <- renderUI(if (!has_drive()) data_note("Install the 'googledrive' package and set the shared folder in Connections > Google.", warn = TRUE))
  })
}
