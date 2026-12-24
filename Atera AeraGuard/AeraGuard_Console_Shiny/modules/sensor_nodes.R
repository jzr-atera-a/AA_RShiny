# modules/sensor_nodes.R -- M1 > Sensor nodes
# Each camera node: health from the hub feed, placement and recent detections.

sensor_nodes_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("hwnote")), data_note("Each camera node: daylight and thermal network cameras, detector on an NVIDIA Jetson Orin, IP66 enclosure with tamper switch, wired PoE (no radio). Health comes from the hub live feed."),
          uiOutput(ns("nodes")),
          section_box("Detections in the last 60 s by camera", icon_name = "chart-bar", plotlyOutput(ns("rate"), height = 240)))
}

sensor_nodes_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    output$hwnote <- renderUI({ hub_tick(api_manager); hw_note("hw_nodes", live = identical(api_manager$hub$mode, "live")) })
    am <- api_manager; hub <- am$hub
    nodes_ui <- changes({
      hub_tick(am); s <- hub$site; req(s)
      cams <- s$sensors[s$sensors$type == "camera", ]
      h <- hub$snapshot$health
      fluidRow(lapply(seq_len(nrow(cams)), function(i) {
        n <- cams[i, ]; hh <- h[[n$id]]
        recent <- hub$detections[hub$detections$sensor == n$id & as.numeric(hub$detections$time) > as.numeric(Sys.time()) - 60, ]
        g <- site_geo(s, n$x, n$y)
        column(6, section_box(n$name, icon_name = "video",
          div(demo_pill(hub$mode == "demo"), status_pill(if (is.null(hh)) "no report" else if (isTRUE(hh$tamper)) "TAMPER" else hh$status,
                                                          if (!is.null(hh) && identical(hh$status, "ok") && !isTRUE(hh$tamper)) "ok" else "error")),
          kpi_row(kpi_card("Temperature", if (is.null(hh$temp_c)) "-" else sprintf("%.1f C", hh$temp_c), NULL, "thermometer-half"),
                  kpi_card("Frame rate", if (is.null(hh$fps)) "-" else sprintf("%.0f fps", hh$fps), NULL, "film"),
                  kpi_card("Detections", nrow(recent), "last 60 s", "crosshairs")),
          kv_table(list(Position = sprintf("%.0f E, %.0f N (site metres); %.6f, %.6f", n$x, n$y, g$lat, g$lon), Height = sprintf("%.1f m", n$height_m),
                        Facing = sprintf("%.0f deg, field of view %.0f deg", n$heading_deg, n$fov_deg),
                        `Planning range` = sprintf("%.0f m (small drone; measure in M3)", n$range_m), Note = n$note)),
          if (!is.null(hh$snapshot_url)) tags$img(src = hh$snapshot_url, style = "width:100%;border-radius:8px;margin-top:8px;")
          else div(class = "ag-item-sub", "No snapshot in the feed (demo nodes send none).")))
      }))
    })
    output$nodes <- renderUI(nodes_ui())
    output$rate <- renderPlotly({
      invalidateLater(5000); isolate(hub_tick(am)); d <- hub$detections; s <- hub$site; req(s)
      d <- d[as.numeric(d$time) > as.numeric(Sys.time()) - 60 & d$sensor %in% s$sensors$id[s$sensors$type == "camera"], ]
      req(nrow(d) > 0)
      agg <- as.data.frame(table(sensor = d$sensor, cls = d$cls))
      plot_ly(agg, x = ~sensor, y = ~Freq, color = ~cls, colors = c(bird = TONES$bird, multirotor = TONES$error), type = "bar") |>
        layout(barmode = "group", yaxis = list(title = "Detections"), xaxis = list(title = ""), margin = list(t = 10))
    })
  })
}
