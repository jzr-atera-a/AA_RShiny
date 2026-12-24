# modules/acoustic_sensor.R -- M1 > Acoustic sensor
# The microphone array: sound level, bearings of recent detections (polar
# plot, newest at the rim) and the privacy rule (no raw audio kept).

acoustic_sensor_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("hwnote")), data_note("Acoustic node: miniDSP UMA-16 v2 16-microphone array on a Jetson, passive and licence-free. It keeps no raw audio, only detection features and bearings, to limit collateral intrusion outside the perimeter."),
          uiOutput(ns("kpis")),
          fluidRow(column(6, section_box("Bearings of recent detections", icon_name = "compass", plotlyOutput(ns("polar"), height = 360))),
                   column(6, section_box("Recent detections", icon_name = "list", DTOutput(ns("table"))))))
}

acoustic_sensor_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    output$hwnote <- renderUI({ hub_tick(api_manager); hw_note("hw_acoustic", live = identical(api_manager$hub$mode, "live")) })
    am <- api_manager; hub <- am$hub
    ac_ids <- reactive({ am$site_key; s <- hub$site; if (is.null(s)) character() else s$sensors$id[s$sensors$type == "acoustic"] })
    recent <- reactive({ hub_tick(am); d <- hub$detections; d[d$sensor %in% ac_ids() & as.numeric(d$time) > as.numeric(Sys.time()) - 120, ] })
    output$kpis <- renderUI({
      hub_tick(am); h <- hub$snapshot$health; ids <- ac_ids()
      if (length(ids) == 0) return(data_note("No acoustic node in this site's layout (radar chosen, or none placed).", warn = TRUE))
      hh <- h[[ids[1]]]
      kpi_row(kpi_card("Sound level", if (is.null(hh$sound_db)) "-" else sprintf("%.0f dB", hh$sound_db), "background", "volume-up"),
              kpi_card("Detections", nrow(recent()), "last 2 minutes", "wave-square"),
              kpi_card("Drone calls", sum(recent()$cls %in% DRONE_CLASSES), "classified as drone", "paper-plane", "warn"),
              kpi_card("Node", if (is.null(hh)) "no report" else hh$status, sprintf("%.1f C", as.numeric(hh$temp_c %||% NA)), "microchip", if (identical(hh$status, "ok")) "ok" else "error"))
    })
    output$polar <- renderPlotly({
      d <- recent(); req(nrow(d) > 0)
      age <- as.numeric(Sys.time()) - as.numeric(d$time)
      plot_ly(type = "scatterpolar", mode = "markers", r = 120 - age, theta = d$bearing_deg,
              marker = list(color = ifelse(d$cls == "bird", TONES$bird, TONES$error), size = 8 + 8 * d$confidence)) |>
        layout(polar = list(angularaxis = list(direction = "clockwise", rotation = 90), radialaxis = list(visible = FALSE)), showlegend = FALSE, margin = list(t = 20))
    })
    output$table <- renderDT({
      d <- recent(); req(nrow(d) > 0)
      datatable(data.frame(Time = fmt_time(d$time), Bearing = round(d$bearing_deg), Elevation = round(d$elevation_deg), Class = d$cls, Confidence = round(d$confidence, 2))[order(-as.numeric(d$time)), ],
                rownames = FALSE, options = list(dom = "tp", pageLength = 10))
    })
  })
}
