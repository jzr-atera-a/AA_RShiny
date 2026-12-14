# modules/AV Development/av_bigquery.R
# AV Development > Route Planning > BigQuery Setup: loads the EV charging-point table used by the Route Optimizer
# (same as the Android app's tab). Uses the hub's BigQuery connection; a different key file can be chosen here.

av_bigquery_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Connection Configuration", status = "primary", solidHeader = TRUE, width = 6,
        p(class = "text-muted", "EV charging infrastructure table. Uses the BigQuery key already loaded in the app; upload a key file only to connect with a different one."),
        textInput(ns("project"), "Project ID", width = "100%"),
        textInput(ns("dataset"), "Dataset Name", width = "100%"),
        textInput(ns("table"), "Table Name", width = "100%"),
        fileInput(ns("key"), "Service-account JSON key (optional)", accept = ".json", width = "100%"),
        actionButton(ns("load"), "Authenticate & Load", icon = icon("unlock"), class = "btn-success"),
        actionButton(ns("goto_bq"), "BigQuery Config", icon = icon("gear"))),
      box(title = "Connection Status", status = "info", solidHeader = TRUE, width = 6,
        uiOutput(ns("status")), uiOutput(ns("info")))
    ),
    fluidRow(
      box(title = "Coordinate Columns", status = "primary", solidHeader = TRUE, width = 12, collapsible = TRUE,
        p(class = "text-muted", "Found by name. Change them here if the table uses other column names; the choice is remembered."),
        fluidRow(column(6, selectInput(ns("lat_col"), "Latitude column", choices = NULL, width = "100%")),
                 column(6, selectInput(ns("lon_col"), "Longitude column", choices = NULL, width = "100%"))))
    ),
    fluidRow(
      box(title = "Preview Data", status = "primary", solidHeader = TRUE, width = 12, collapsible = TRUE, collapsed = TRUE,
        DT::DTOutput(ns("preview")))
    )
  )
}

av_bigquery_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    st <- av_state(session)
    msg <- reactiveVal(NULL)
    updateTextInput(session, "project", value = isolate(st$project)); updateTextInput(session, "dataset", value = isolate(st$dataset))
    updateTextInput(session, "table", value = isolate(st$table))
    observeEvent(input$goto_bq, nav_goto(session, "bq_config"))

    use_columns <- function(lat, lon, announce = TRUE) {
      rows <- st$charge_rows
      labels <- setdiff(av_detect_columns(names(rows))$labels, c(lat, lon))
      st$lat_col <- lat; st$lon_col <- lon; st$labels <- labels
      st$charge_points <- av_charge_points(rows, lat, lon, labels)
      if (announce) {
        av_save_setting("av_lat_col", lat %||% ""); av_save_setting("av_lon_col", lon %||% "")
        msg(if (!is.null(lat) && !is.null(lon)) av_status("ok", sprintf('%d of %d record(s) have usable coordinates in "%s" / "%s".', nrow(st$charge_points), nrow(rows), lat, lon))
            else av_status("warn", "Choose both the latitude and the longitude column."))
      }
    }

    observeEvent(input$load, {
      p <- trimws(input$project); d <- trimws(input$dataset); t <- trimws(input$table)
      if (!all(grepl("^[A-Za-z0-9_-]+$", c(p, d, t)))) return(msg(av_status("error", 'Project, dataset and table names may only contain letters, numbers, "_" and "-".')))
      if (!is.null(input$key) || !isTRUE(api_manager$bq_authenticated)) {
        ok <- tryCatch({
          key <- if (!is.null(input$key)) input$key$datapath else { lc <- cred_local(project = api_manager$bq_project_id); lc$json_path }
          if (is.null(key) || is.na(key)) stop("no BigQuery key is loaded. Upload the service-account .json file above, or put it in the keys folder")
          api_manager$authenticate_bigquery(json_path = key); TRUE
        }, error = function(e) { msg(av_status("error", "❌ Authentication failed: ", conditionMessage(e))); FALSE })
        if (!ok) return()
      }
      res <- tryCatch(withProgress(message = sprintf("Downloading charging points from %s.%s.%s ...", p, d, t), {
        job <- bigrquery::bq_project_query(p, sprintf("SELECT * FROM `%s.%s.%s` LIMIT 10000", p, d, t))
        as.data.frame(bigrquery::bq_table_download(job))
      }), error = function(e) e)
      if (inherits(res, "error")) return(msg(av_status("error", "Error: ", conditionMessage(res))))
      cat(sprintf("[AV] %d charging point record(s) downloaded from %s.%s.%s\n", nrow(res), p, d, t))
      st$project <- p; st$dataset <- d; st$table <- t; st$charge_rows <- res; st$charge_loaded_at <- av_now()
      av_save_setting("av_project", p); av_save_setting("av_dataset", d); av_save_setting("av_table", t)
      det <- av_detect_columns(names(res)); set <- av_load_settings()
      lat <- if (!is.null(set$av_lat_col) && set$av_lat_col %in% names(res)) set$av_lat_col else det$lat
      lon <- if (!is.null(set$av_lon_col) && set$av_lon_col %in% names(res)) set$av_lon_col else det$lon
      use_columns(lat, lon, announce = FALSE)
      updateSelectInput(session, "lat_col", choices = names(res), selected = lat %||% character(0))
      updateSelectInput(session, "lon_col", choices = names(res), selected = lon %||% character(0))
      msg(if (!is.null(lat) && !is.null(lon))
        av_status("ok", sprintf("✓ Connected to BigQuery - %d charging point record(s) downloaded, %d with usable coordinates.", nrow(res), nrow(st$charge_points)))
        else av_status("warn", sprintf("Downloaded %d record(s), but no latitude / longitude columns were recognised (columns: %s). The Route Optimizer will estimate stop positions instead of using real charge points.",
                                       nrow(res), paste(names(res), collapse = ", "))))
    })
    observeEvent(list(input$lat_col, input$lon_col), {
      req(st$charge_rows, nzchar(input$lat_col %||% ""), nzchar(input$lon_col %||% ""))
      if (identical(input$lat_col, st$lat_col) && identical(input$lon_col, st$lon_col)) return()
      use_columns(input$lat_col, input$lon_col)
    }, ignoreInit = TRUE)

    output$status <- renderUI(msg() %||% (if (isTRUE(api_manager$bq_authenticated))
      av_status("info", 'BigQuery is connected. Press "Authenticate & Load" to download the charging points.') else av_status("info", 'Not connected. Press "Authenticate & Load".')))
    output$info <- renderUI({
      rows <- st$charge_rows; req(rows)
      av_kv(list(Project = st$project, Dataset = st$dataset, Table = st$table, "Last Updated" = st$charge_loaded_at, Records = nrow(rows), Fields = ncol(rows),
                 Size = sprintf("%.2f MB", as.numeric(object.size(rows)) / 1048576), "Latitude column" = st$lat_col %||% "not found",
                 "Longitude column" = st$lon_col %||% "not found", "Label columns" = if (length(st$labels)) paste(head(st$labels, 3), collapse = ", ") else "none",
                 "Usable charge points" = nrow(st$charge_points %||% data.frame())))
    })
    output$preview <- DT::renderDT({
      rows <- st$charge_rows
      shiny::validate(shiny::need(!is.null(rows), "No data loaded yet."))
      DT::datatable(head(rows, 100), options = list(scrollX = TRUE, pageLength = 10), rownames = FALSE)
    })
  })
}
