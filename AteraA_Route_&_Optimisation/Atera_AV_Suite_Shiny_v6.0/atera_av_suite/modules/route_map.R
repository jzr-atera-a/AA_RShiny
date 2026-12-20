# modules/route_map.R
# EV Route Map: the planned route coloured by state of charge, charging
# stops, and other chargers along the way. Replaces Atera v4's map, which
# drew the route as one Leaflet polyline per graph edge (one draw call per
# edge, recomputed with dodgr_flows_aggregate on every render).

soc_palette <- function() leaflet::colorNumeric(c("#C0392B", "#E67E22", "#F1C40F", "#2E9E5B", "#00A39A"),
                                                domain = c(0, 100))

# Split a polyline into runs of similar charge so it can be drawn as a few
# coloured lines rather than thousands of segments.
soc_runs <- function(poly, bin = 5) {
  b <- floor(poly[, "soc"] * 100 / bin)
  starts <- c(1, which(diff(b) != 0) + 1)
  ends <- c(starts[-1], nrow(poly))
  lapply(seq_along(starts), function(i) {
    idx <- starts[i]:ends[i]
    list(lat = poly[idx, "lat"], lon = poly[idx, "lon"], soc = mean(poly[idx, "soc"]) * 100)
  })
}

route_map_ui <- function(id) {
  ns <- NS(id)
  fluidRow(
    column(width = 9,
      box(width = NULL, status = "primary", solidHeader = FALSE,
          leaflet::leafletOutput(ns("routeMap"), height = "640px"))),
    column(width = 3,
      box(title = "Layers", status = "primary", solidHeader = TRUE, width = NULL,
          checkboxInput(ns("show_nearby"), "Chargers within 5 km of the route", TRUE),
          checkboxInput(ns("show_all"), "All loaded chargers", FALSE)),
      box(title = "Trip", status = "primary", solidHeader = TRUE, width = NULL, uiOutput(ns("legend"))))
  )
}

route_map_server <- function(id, api_manager = NULL) {
  moduleServer(id, function(input, output, session) {

    output$routeMap <- leaflet::renderLeaflet({
      m <- leaflet::leaflet() %>% leaflet::addProviderTiles("CartoDB.Positron")
      p <- api_manager$ev_plan
      if (is.null(p)) {
        return(m %>% leaflet::setView(lng = -1.5, lat = 52.5, zoom = 6) %>%
                 leaflet::addControl("<b>No route planned yet.</b><br>Use the EV Route Planner tab.", position = "topright"))
      }
      pal <- soc_palette()
      for (r in soc_runs(p$polyline)) {
        m <- m %>% leaflet::addPolylines(lng = r$lon, lat = r$lat, color = pal(r$soc), weight = 6, opacity = 0.95)
      }
      if (isTRUE(input$show_all) && !is.null(api_manager$charging_points)) {
        cp <- api_manager$charging_points
        m <- m %>% leaflet::addCircleMarkers(lng = cp$lon, lat = cp$lat, radius = 3, stroke = FALSE,
                                             fillColor = "#7F8C8D", fillOpacity = 0.5,
                                             label = sprintf("%s (%s kW)", cp$name, ifelse(is.na(cp$power_kw), "?", cp$power_kw)))
      }
      if (isTRUE(input$show_nearby) && length(p$chargers_nearby)) {
        nb <- p$chargers_nearby
        m <- m %>% leaflet::addCircleMarkers(
          lng = vapply(nb, `[[`, 0, "lon"), lat = vapply(nb, `[[`, 0, "lat"), radius = 6,
          color = "#3D7EA6", weight = 2, fillColor = "white", fillOpacity = 1,
          label = vapply(nb, function(s) sprintf("%s | %s kW | %.1f km off route", s$name,
                                                 if (is.na(s$power_kw)) "?" else s$power_kw, s$distance_from_route_km), ""))
      }
      for (i in seq_along(p$stops)) {
        s <- p$stops[[i]]
        m <- m %>% leaflet::addAwesomeMarkers(
          lng = s$lon, lat = s$lat,
          icon = leaflet::awesomeIcons(icon = "bolt", library = "fa", markerColor = "green", iconColor = "white"),
          popup = sprintf("<b>Stop %d: %s</b><br>%.0f%% &rarr; %.0f%% in %s", i, htmltools::htmlEscape(s$name),
                          100 * s$soc_arrive, 100 * s$soc_depart, format_minutes(s$charge_min)))
      }
      m %>%
        leaflet::addAwesomeMarkers(lng = p$origin$lon, lat = p$origin$lat, popup = htmltools::htmlEscape(p$origin$label),
                                   icon = leaflet::awesomeIcons(icon = "play", library = "fa", markerColor = "blue", iconColor = "white")) %>%
        leaflet::addAwesomeMarkers(lng = p$destination$lon, lat = p$destination$lat, popup = htmltools::htmlEscape(p$destination$label),
                                   icon = leaflet::awesomeIcons(icon = "flag-checkered", library = "fa", markerColor = "red", iconColor = "white")) %>%
        leaflet::addLegend("bottomright", pal = pal, values = c(0, 100), title = "Charge (%)") %>%
        leaflet::fitBounds(min(p$polyline[, "lon"]), min(p$polyline[, "lat"]), max(p$polyline[, "lon"]), max(p$polyline[, "lat"]))
    })

    output$legend <- renderUI({
      p <- api_manager$ev_plan
      if (is.null(p)) return(p("No route."))
      s <- p$summary
      tagList(
        p(strong(p$origin$label), br(), "to ", strong(p$destination$label)),
        p(sprintf("%.1f km | %s | %d stop(s)", s$distance_km, format_minutes(s$total_min), s$stops)),
        p(sprintf("Arrives with %.0f%%", 100 * s$arrival_soc)),
        p(class = "text-muted", "Geometry: ", p$geometry_source))
    })
  })
}
