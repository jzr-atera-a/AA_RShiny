# modules/test_drones.R -- M3 > Test drones
# Ground truth for the metrics: the demo hub's own truth, and flight logs
# imported from the operator or the phone (CSV: time, lat, lon, alt).

test_drones_ui <- function(id) {
  ns <- NS(id)
  tagList(data_note("Drones are flown from the phone app (Tello SDK over Wi-Fi) or by the operator. The console takes their flight logs as ground truth for detection, false alarms and alert time."),
    revision_note("two_drones_kit"),
    fluidRow(column(5, section_box("Import a flight log", icon_name = "file-import",
               fileInput(ns("csv"), "Flight log CSV: AirData, Litchi, DatCon / CsvView, or time, lat, lon, alt", accept = ".csv"), textInput(ns("obj"), "Name for this flight", "F001"),
               actionButton(ns("clear"), "Clear imported logs"), uiOutput(ns("status")))),
             column(7, section_box("Ground truth on the map", icon_name = "map", leafletOutput(ns("map"), height = 420)))),
    section_box("Truth samples", icon_name = "table", DTOutput(ns("table"))))
}

test_drones_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    observeEvent(input$csv, {
      d <- tryCatch(read_flight_log(input$csv$datapath, hub$site, input$obj), error = function(e) { showNotification(conditionMessage(e), type = "error"); NULL })
      if (!is.null(d)) {
        fmt <- attr(d, "format"); nts <- attr(d, "notes"); attributes(d)[c("format", "notes")] <- NULL
        hub$extra_truth <- rbind(hub$extra_truth, d); hub$bump()
        showNotification(sprintf("%d truth points imported (%s log)%s", nrow(d), fmt, if (length(nts)) paste0(": ", paste(nts, collapse = " ")) else ""), duration = 10)
      }
    })
    observeEvent(input$clear, { hub$extra_truth <- hub$extra_truth[0, ]; hub$bump() })
    truth <- reactive({ hub_tick(am); hub$truth() })
    output$status <- renderUI({ t <- truth(); kv_table(list(`Truth points` = nrow(t), Objects = length(unique(t$object_id)),
      `From imported logs` = nrow(hub$extra_truth), Source = if (hub$mode == "demo") "Demo hub truth (DEMO) + imports" else "Imported logs")) })
    output$map <- renderLeaflet({ am$site_key; s <- hub$site; req(s); base_map(s, am$cfg, 16) })
    observe({
      t <- truth(); s <- hub$site; req(s)
      t <- utils::tail(t, 3000)
      px <- leafletProxy("map") |> leaflet::clearGroup("Truth")
      for (o in unique(t$object_id)) { x <- t[t$object_id == o, ]; g <- to_geo(s$origin, x$x, x$y); px <- leaflet::addPolylines(px, g$lon, g$lat, color = TONES$m3, weight = 2, group = "Truth", label = o) }
    })
    output$table <- renderDT({ t <- truth(); req(nrow(t) > 0); t <- utils::tail(t, 500)
      datatable(data.frame(Object = t$object_id, Time = fmt_time(t$time), X = round(t$x), Y = round(t$y), Alt = round(t$alt_m)), rownames = FALSE, options = list(dom = "tp")) })
  })
}
