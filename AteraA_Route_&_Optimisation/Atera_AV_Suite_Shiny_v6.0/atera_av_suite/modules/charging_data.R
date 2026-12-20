# modules/charging_data.R
# Charging Points -- replaces Atera v4's bigquery_connection module, whose
# "connect" button loaded three hard-coded mock chargers
# (`# Simulate loading (replace with real BigQuery call)`).
# Sources: OpenStreetMap via Overpass (no key), a CSV file, or a real
# BigQuery table (when bigrquery is installed and a service-account key is
# uploaded).

charging_data_ui <- function(id) {
  ns <- NS(id)
  fluidRow(
    box(title = "Source", status = "primary", solidHeader = TRUE, width = 5,
      radioButtons(ns("source"), NULL, inline = TRUE,
                   choices = c("OpenStreetMap" = "osm", "CSV file" = "csv", "BigQuery" = "bigquery")),
      conditionalPanel(sprintf("input['%s'] == 'osm'", ns("source")),
        radioButtons(ns("osm_mode"), "Area", inline = TRUE,
                     choices = c("Along a route" = "corridor", "Around a place" = "place")),
        conditionalPanel(sprintf("input['%s'] == 'corridor'", ns("osm_mode")),
          textInput(ns("osm_from"), "From", "London, UK"),
          textInput(ns("osm_to"), "To", "Cambridge, UK"),
          sliderInput(ns("osm_buffer"), "Corridor half-width (km)", 5, 40, 15, step = 5)),
        conditionalPanel(sprintf("input['%s'] == 'place'", ns("osm_mode")),
          textInput(ns("osm_place"), "Place", "Cambridge, UK"),
          sliderInput(ns("osm_radius"), "Radius (km)", 2, 60, 15))),
      conditionalPanel(sprintf("input['%s'] == 'csv'", ns("source")),
        fileInput(ns("csv"), "CSV with name, latitude, longitude and optional power_kw", accept = ".csv"),
        div(class = "suite-note", "Column names are matched loosely: lat/latitude, lon/lng/longitude, power_kw/kw.")),
      conditionalPanel(sprintf("input['%s'] == 'bigquery'", ns("source")),
        uiOutput(ns("bq_notice")),
        textInput(ns("bq_project"), "Project ID", ""),
        textInput(ns("bq_dataset"), "Dataset", ""),
        textInput(ns("bq_table"), "Table", ""),
        fileInput(ns("bq_key"), "Service account key (JSON)", accept = ".json")),
      actionButton(ns("load"), "Load charging points", icon = icon("download"), class = "btn-primary btn-block"),
      actionLink(ns("clear"), "Clear loaded data")
    ),
    column(width = 7,
      uiOutput(ns("summary")),
      box(title = "Charging points", status = "primary", solidHeader = TRUE, width = NULL,
          DT::DTOutput(ns("table"))))
  )
}

charging_data_server <- function(id, api_manager = NULL) {
  moduleServer(id, function(input, output, session) {
    cfg <- reactive(api_manager$settings)

    observe({
      bq <- cfg()$bigquery
      if (nzchar(bq$project %||% "")) updateTextInput(session, "bq_project", value = bq$project)
      if (nzchar(bq$dataset %||% "")) updateTextInput(session, "bq_dataset", value = bq$dataset)
      if (nzchar(bq$table %||% "")) updateTextInput(session, "bq_table", value = bq$table)
    })

    output$bq_notice <- renderUI({
      if (requireNamespace("bigrquery", quietly = TRUE)) return(NULL)
      div(class = "suite-note warn", "The bigrquery package is not installed on this server, so BigQuery loading is unavailable.")
    })

    observeEvent(input$load, {
      withProgress(message = "Loading charging points", value = 0.2, {
        res <- tryCatch({
          d <- switch(input$source,
            osm = {
              if (input$osm_mode == "corridor") {
                from <- geocode_place(input$osm_from, cfg())
                to <- geocode_place(input$osm_to, cfg())
                incProgress(0.3, detail = "Querying OpenStreetMap")
                fetch_osm_chargers(osm_corridor_query(from, to, buffer_km = input$osm_buffer), cfg())
              } else {
                c0 <- geocode_place(input$osm_place, cfg())
                dlat <- input$osm_radius / 111
                dlon <- input$osm_radius / (111 * cos(c0$lat * pi / 180))
                incProgress(0.3, detail = "Querying OpenStreetMap")
                fetch_osm_chargers(osm_bbox_query(c0$lat - dlat, c0$lon - dlon, c0$lat + dlat, c0$lon + dlon), cfg())
              }
            },
            csv = {
              req(input$csv)
              read_chargers_csv(input$csv$datapath)
            },
            bigquery = {
              fetch_bigquery_chargers(input$bq_project, input$bq_dataset, input$bq_table,
                                      key_path = input$bq_key$datapath)
            })
          if (NROW(d) == 0) stop("No charging points found for this selection")
          d
        }, error = function(e) e)

        if (inherits(res, "error")) {
          showNotification(conditionMessage(res), type = "error", duration = 10)
          return()
        }
        api_manager$charging_points <- res
        api_manager$charging_source <- c(osm = "OpenStreetMap", csv = "CSV", bigquery = "BigQuery")[[input$source]]
        api_manager$charging_ready <- TRUE
        api_manager$bq_authenticated <- TRUE
        if (input$source == "bigquery") {
          api_manager$bq_project_id <- input$bq_project
          api_manager$bq_dataset_id <- input$bq_dataset
          api_manager$bq_table_id <- input$bq_table
        }
        showNotification(sprintf("%s charging points loaded", format(nrow(res), big.mark = ",")), type = "message")
      })
    })

    observeEvent(input$clear, {
      api_manager$charging_points <- NULL
      api_manager$charging_source <- NULL
      api_manager$charging_ready <- FALSE
      api_manager$bq_authenticated <- FALSE
    })

    output$summary <- renderUI({
      d <- api_manager$charging_points
      if (is.null(d)) return(div(class = "suite-note", "No charging points loaded yet."))
      kw <- d$power_kw
      div(class = "ev-summary",
          kpi_card("Charging points", format(nrow(d), big.mark = ","), api_manager$charging_source, "plug", "ok"),
          kpi_card("Rapid (50 kW+)", sum(kw >= 50, na.rm = TRUE), NULL, "bolt", "brand"),
          kpi_card("Power unknown", sum(is.na(kw)), "planner assumes 22 kW", "question-circle",
                   if (mean(is.na(kw)) > 0.5) "warn" else "neutral"))
    })

    output$table <- DT::renderDT({
      d <- api_manager$charging_points
      req(d)
      DT::datatable(d[, c("name", "operator", "power_kw", "lat", "lon")], rownames = FALSE,
                    options = list(pageLength = 10, scrollX = TRUE),
                    colnames = c("Name", "Operator", "kW", "Lat", "Lon")) %>%
        DT::formatRound(c("lat", "lon"), 5)
    })
  })
}
