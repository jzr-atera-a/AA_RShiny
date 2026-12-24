# modules/live_picture.R -- M2 > Live picture
# Fused tracks with their last minute of history, drop zones and sensors on
# the site map, refreshed with the feed (0.2 s to 5 s by activity).

live_picture_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("kpis")),
    fluidRow(column(8, section_box("Site", icon_name = "map", leafletOutput(ns("map"), height = 600),
                                   checkboxInput(ns("birds"), "Show birds", TRUE))),
             column(4, section_box("Tracks", icon_name = "crosshairs", DTOutput(ns("tracks"))),
                       section_box("Drop zones", icon_name = "bullseye", DTOutput(ns("zones"))))))
}

live_picture_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    output$map <- renderLeaflet({ am$site_key; am$cfg$google$maps_api_key; s <- hub$site; req(s); base_map(s, am$cfg, 16) })
    tracks <- reactive({ hub_tick(am); t <- hub$tracks(); if (!isTRUE(input$birds)) t <- t[t$cls != "bird", ]; t })
    observe({
      t <- tracks(); s <- hub$site; req(s)
      h <- hub$history; h <- h[h$time > max(c(h$time, 0)) - 60 & h$track_id %in% t$id, ]
      z <- if (is.null(hub$snapshot)) NULL else hub$snapshot$drop_zones
      leafletProxy("map") |> leaflet::clearGroup("Tracks") |> add_track_layers(s, h, t) |> add_drop_zones(z)
    })
    output$kpis <- renderUI({
      t <- tracks()
      kpi_row(kpi_card("Drones", sum(t$cls %in% DRONE_CLASSES), "tracked now", "paper-plane", if (any(t$cls %in% DRONE_CLASSES)) "error" else "ok"),
              kpi_card("Birds", sum(t$cls == "bird"), "rejected as birds", "dove"),
              kpi_card("Feed", sprintf("level %d", hub$level), sprintf("every %.1f s", interval_for_level(hub$level)), "stream", "brand"),
              kpi_card("Unacknowledged", hub$unacknowledged(), "staff alerts", "bell", if (hub$unacknowledged() > 0) "error" else "ok"))
    })
    output$tracks <- renderDT({
      t <- tracks(); req(nrow(t) > 0)
      datatable(data.frame(Track = t$id, Class = t$cls, Conf = sprintf("%.0f%%", 100 * t$confidence), Alt = sprintf("%.0f m", t$alt_m),
                           Speed = sprintf("%.0f m/s", t$speed_ms), Heading = ifelse(is.na(t$heading_to), "", t$heading_to), Payload = ifelse(t$payload %in% TRUE, "visible", ""),
                           Crossed = ifelse(is.na(t$wall_crossed), "", t$wall_crossed), Sensors = t$sources),
                rownames = FALSE, options = list(dom = "t", pageLength = 50))
    })
    zones_df <- changes({ hub_tick(am); z <- hub$snapshot$drop_zones; req(!is.null(z), nrow(z) > 0)
      data.frame(Track = z$track, Area = ifelse(is.na(z$area), "", z$area), Radius = sprintf("%.0f m", z$radius_m)) })
    output$zones <- renderDT({ d <- zones_df(); req(d); datatable(d, rownames = FALSE, options = list(dom = "t")) })
  })
}
