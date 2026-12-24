# modules/digital_twin.R -- M2 > Digital twin
# The site twin: walls, wings, yards and the restricted zone. Click the map to
# test a point: inside the wall, what each sensor sees (line of sight, model
# detection probability) and where a drone there would drop, by heading.

digital_twin_ui <- function(id) {
  ns <- NS(id)
  tagList(data_note("Click the map to test a point. The detection probability is a planning model (falls with range squared, zero outside the field of view or behind a wall), not a measurement."),
    fluidRow(column(8, section_box("Twin", icon_name = "building", leafletOutput(ns("map"), height = 560))),
             column(4, section_box("Point test", icon_name = "crosshairs",
               sliderInput(ns("alt"), "Drone height (m)", 5, 120, 30), sliderInput(ns("heading"), "Drone heading (deg)", 0, 359, 0),
               uiOutput(ns("result"))),
               section_box("Site", icon_name = "info", uiOutput(ns("site"))))))
}

digital_twin_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    pt <- reactiveVal(NULL)
    output$map <- renderLeaflet({ am$site_key; s <- hub$site; req(s); base_map(s, am$cfg, 17) })
    observeEvent(input$map_click, { s <- hub$site; pt(to_local(s$origin, input$map_click$lat, input$map_click$lng)) })
    observe({
      p <- pt(); s <- hub$site; req(p, s, input$heading)
      d <- predict_drop(s, p, input$heading); g <- site_geo(s, p[[1]], p[[2]]); dg <- site_geo(s, d$point[[1]], d$point[[2]])
      leafletProxy("map") |> leaflet::clearGroup("Test") |>
        leaflet::addCircleMarkers(g$lon, g$lat, radius = 8, color = TONES$plan, fillOpacity = 1, group = "Test") |>
        leaflet::addPolylines(c(g$lon, dg$lon), c(g$lat, dg$lat), color = TONES$error, dashArray = "6,4", group = "Test") |>
        leaflet::addCircles(dg$lon, dg$lat, radius = d$radius_m, color = TONES$error, fillOpacity = 0.25, group = "Test")
    })
    output$result <- renderUI({
      p <- pt(); s <- hub$site
      if (is.null(p)) return(tags$p("Click a point on the map."))
      req(input$alt, input$heading)
      ps <- vapply(sensor_list(s), function(x) detection_probability(s, x, p, input$alt), 0)
      los <- vapply(sensor_list(s), function(x) line_of_sight(s, x, p, input$alt), TRUE)
      h <- heading_towards(s, p, input$heading); d <- predict_drop(s, p, input$heading)
      tagList(kv_table(list(Position = sprintf("%.0f E, %.0f N", p[[1]], p[[2]]), `Inside the wall` = if (inside_perimeter(s, p)) "Yes" else "No",
                            `Distance to centre` = sprintf("%.0f m (zone %0.f m)", dist2(p, s$centre), s$zone_m),
                            `Heading for` = if (is.null(h)) "-" else h$name, `Likely drop` = if (is.null(d$area)) "open ground" else d$area$name,
                            `Combined detection` = fmt_pct(combined_probability(ps)))),
              tags$table(class = "ag-kv", lapply(seq_along(ps), function(i) tags$tr(tags$th(s$sensors$name[i]),
                tags$td(sprintf("%s, %s", fmt_pct(ps[i]), if (los[i]) "line of sight" else "blocked"))))))
    })
    output$site <- renderUI({ s <- hub$site; req(s); kv_table(list(Site = s$name, Walls = length(s$walls), Wings = length(s$wings), Yards = length(s$yards),
      Sensors = nrow(s$sensors), `Restricted zone` = sprintf("%.0f m", s$zone_m), Note = s$note)) })
  })
}
