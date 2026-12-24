# modules/google_cloud.R -- Connections > Google
# Atera Analytics' Google Cloud project (same as the phones): BigQuery
# dataset and tables, sending this console's alerts and evidence, the shared
# Drive folders, and the Map Tiles API key for Google base maps.

google_cloud_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("pkgs")),
    fluidRow(
      column(6, section_box("BigQuery", icon_name = "database",
        textInput(ns("project"), "Project"), textInput(ns("dataset"), "Dataset"), textInput(ns("location"), "Location"),
        actionButton(ns("save"), "Save", class = "btn-primary"), actionButton(ns("auth"), "Sign in", icon = icon("sign-in-alt")),
        actionButton(ns("create"), "Create tables", icon = icon("table")), actionButton(ns("send"), "Send alerts and evidence", icon = icon("upload")),
        hr(), checkboxInput(ns("auto"), "Send new alerts, evidence and evaluations automatically (retries if offline)"),
        numericInput(ns("interval"), "Every (s)", 60, 15, 3600), actionButton(ns("upload_now"), "Upload pending now", icon = icon("cloud-upload-alt")),
        uiOutput(ns("queue")),
        uiOutput(ns("bq_status")))),
      column(6, section_box("Drive and maps", icon_name = "cloud",
        textInput(ns("drive"), "Shared AeraGuard folder id"), actionButton(ns("folders"), "Create the six project folders", icon = icon("folder-plus")),
        passwordInput(ns("maps"), "Map Tiles API key (Google base maps)"), selectInput(ns("map_type"), "Map type", c("Satellite" = "satellite", "Google map (roads)" = "roadmap", "Hybrid" = "hybrid", "Terrain" = "terrain")),
        actionButton(ns("save2"), "Save", class = "btn-primary")))),
    section_box("Table definitions", icon_name = "code", verbatimTextOutput(ns("ddl"))))
}

google_cloud_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    msg <- reactiveVal("")
    observe({ g <- am$cfg$google
      updateTextInput(session, "project", value = g$project); updateTextInput(session, "dataset", value = g$dataset)
      updateTextInput(session, "location", value = g$location); updateTextInput(session, "drive", value = g$drive_root_id)
      updateTextInput(session, "maps", value = g$maps_api_key); updateSelectInput(session, "map_type", selected = g$map_type) })
    output$pkgs <- renderUI(data_note(sprintf("Optional packages: bigrquery %s, googledrive %s. Sign-in is per person (browser), so no keys sit in the console.",
      if (has_bigquery()) "installed" else "missing", if (has_drive()) "installed" else "missing"), warn = !(has_bigquery() && has_drive())))
    save <- function() { c0 <- am$cfg; c0$google$project <- trimws(input$project); c0$google$dataset <- trimws(input$dataset); c0$google$location <- trimws(input$location)
      c0$google$drive_root_id <- trimws(input$drive); c0$google$maps_api_key <- trimws(input$maps); c0$google$map_type <- input$map_type; am$cfg <- c0; showNotification("Saved for this console session") }
    observeEvent(input$save, save()); observeEvent(input$save2, save())
    run <- function(label, f) { r <- tryCatch(f(), error = function(e) paste("Failed:", conditionMessage(e))); msg(paste(label, r)) }
    observeEvent(input$auth, run("Sign-in:", function() { bq_auth(); "done" }))
    observeEvent(input$create, run("Tables:", function() sprintf("%d statements run", bq_create_tables(am$cfg$google$project, am$cfg$google$dataset, am$cfg$google$location))))
    observeEvent(input$send, run("Sent:", function() {
      g <- am$cfg$google; demo <- hub$mode == "demo"
      a <- bq_insert(g$project, g$dataset, "alerts", bq_rows_alerts(hub$alerts, hub$site$id, demo))
      e <- bq_insert(g$project, g$dataset, "evidence_items", bq_rows_evidence(hub$evidence, hub$site$id, demo))
      sprintf("%d alerts, %d evidence items%s", a, e, if (demo) " (flagged demo)" else "") }))
    observeEvent(input$folders, run("Drive:", function() sprintf("%d folders created", drive_ensure_folders(am$cfg$google$drive_root_id))))
    observe({ updateCheckboxInput(session, "auto", value = isTRUE(am$cfg$uploads$auto_bigquery)); updateNumericInput(session, "interval", value = am$cfg$uploads$interval_s %||% 60) })
    observeEvent(list(input$auto, input$interval), { c0 <- am$cfg; c0$uploads$auto_bigquery <- isTRUE(input$auto); c0$uploads$interval_s <- input$interval %||% 60; am$cfg <- c0 }, ignoreInit = TRUE)
    observeEvent(input$upload_now, msg(paste("Upload:", upload_now(hub, am$cfg))))
    output$queue <- renderUI({
      hub_tick(am); invalidateLater(10000)
      p0 <- upload_pending(hub); s0 <- upload_state()
      kv_table(list(Pending = sprintf("%d alerts, %d evidence items, %d evaluation rows", nrow(p0$alerts), length(p0$evidence), nrow(p0$evaluations)),
                    `Last attempt` = if (nzchar(s0$last %||% "")) s0$last else "never", `Sent in total` = s0$sent_total %||% 0,
                    `Last error` = if (nzchar(s0$last_error %||% "")) s0$last_error else "none"))
    })
    output$bq_status <- renderUI(if (nzchar(msg())) data_note(msg()))
    output$ddl <- renderText(paste(bq_ddl(am$cfg$google$project %||% "project", am$cfg$google$dataset %||% "aeraguard"), collapse = ";\n\n"))
  })
}
