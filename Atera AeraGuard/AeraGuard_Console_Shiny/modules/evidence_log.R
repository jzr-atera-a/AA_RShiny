# modules/evidence_log.R -- M2 > Evidence log
# Hash-chained detections (date, time, track, sensor, class, position), the
# chain check, the evidence pack export in the phone's format, and a check
# of any pack uploaded (from a phone or another console).

evidence_log_ui <- function(id) {
  ns <- NS(id)
  tagList(data_note("Every detection is logged locally with date, time, track and image. Each item's SHA-256 hash covers its fields and the previous hash, so a removed, reordered or edited item breaks the chain. Packs verify on the phone and here."),
    uiOutput(ns("check")),
    section_box("Log", icon_name = "shield-alt", DTOutput(ns("table")),
      div(style = "margin-top:8px;", downloadButton(ns("pack"), "Download evidence pack (JSON)"), actionButton(ns("to_drive"), "Upload pack to Drive", icon = icon("cloud-upload-alt")))),
    section_box("Check a pack", icon_name = "search", fileInput(ns("upload"), "Evidence pack JSON (from a phone or a console)", accept = ".json"), uiOutput(ns("upload_result"))))
}

evidence_log_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    items <- reactive({ hub_tick(am); hub$evidence })
    output$check <- renderUI({
      it <- items(); chk <- verify_received_chain(it)
      kpi_row(kpi_card("Items", length(it), if (hub$mode == "demo") "DEMO" else NULL, "list"),
              kpi_card("Chain", if (chk$ok) "Verified" else "Broken", chk$message, if (chk$ok) "lock" else "unlock", if (chk$ok) "ok" else "error"),
              kpi_card("Last hash", if (length(it)) substr(it[[length(it)]]$hash, 1, 12) else "-", "SHA-256", "fingerprint"))
    })
    output$table <- renderDT({ df <- evidence_df(rev(items())); req(nrow(df) > 0); datatable(df, rownames = FALSE, options = list(dom = "tp", pageLength = 15)) })
    pack <- reactive(evidence_pack_json(hub$site$name %||% "", items(), hub$mode == "demo"))
    output$pack <- downloadHandler(filename = function() sprintf("AeraGuard_evidence_%s.json", format(Sys.time(), "%Y%m%d_%H%M")), content = function(f) writeLines(pack(), f))
    observeEvent(input$to_drive, {
      g <- am$cfg$google
      ok <- tryCatch({ drive_upload_text(g$drive_root_id, "06 Evidence exports", sprintf("AeraGuard_evidence_%s.json", format(Sys.time(), "%Y%m%d_%H%M")), pack()); TRUE },
                     error = function(e) { showNotification(conditionMessage(e), type = "error"); FALSE })
      if (ok) showNotification("Pack uploaded to 06 Evidence exports")
    })
    output$upload_result <- renderUI({
      req(input$upload)
      it <- tryCatch(read_evidence_pack(paste(readLines(input$upload$datapath, warn = FALSE), collapse = "\n")), error = function(e) NULL)
      if (is.null(it)) return(data_note("Not an evidence pack.", warn = TRUE))
      chk <- verify_chain(it)
      tagList(status_pill(chk$message, if (chk$ok) "ok" else "error"), DTOutput(session$ns("upload_table")))
    })
    output$upload_table <- renderDT({ req(input$upload); datatable(evidence_df(read_evidence_pack(paste(readLines(input$upload$datapath, warn = FALSE), collapse = "\n"))), rownames = FALSE, options = list(dom = "tp")) })
  })
}
