# modules/AV Development/av_route_map.R
# AV Development > Route Planning > Route Map: interactive map of the current route and its charging points (Leaflet
# from the CDN, in a frame), with the "Save diagram" bar (HTML page, PDF, PNG, ... and the stops as CSV).

av_route_map_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Map View", status = "primary", solidHeader = TRUE, width = 12,
        tags$div(id = ns("map_wrap"), uiOutput(ns("map"))),
        p(class = "text-muted", "GREEN = Origin | RED = Destination | BLUE = Charging points (faint = estimated position). Click a marker for details."),
        diagram_save_ui(ns("save_map"), formats = c("html", "pdf", "png", "jpg", "csv"), title = "Save map"))
    ),
    fluidRow(
      box(title = "Route Information", status = "info", solidHeader = TRUE, width = 6, uiOutput(ns("info"))),
      box(title = "Route Details", status = "primary", solidHeader = TRUE, width = 6, uiOutput(ns("details")))
    ),
    fluidRow(box(title = "Charging Points", status = "success", solidHeader = TRUE, width = 12, DT::DTOutput(ns("stops"))))
  )
}

av_route_map_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    st <- av_state(session)
    stops_df <- reactive({
      r <- st$route; if (is.null(r) || !nrow(r$stops)) return(NULL)
      data.frame(stop = seq_len(nrow(r$stops)), name = r$stops$name, type = ifelse(r$stops$real, "charge-point table", "estimated"),
                 distance_km = round(r$stops$along_km, 2), off_route_km = ifelse(r$stops$real, round(r$stops$off_route_km, 2), NA),
                 latitude = round(r$stops$lat, 5), longitude = round(r$stops$lon, 5), stringsAsFactors = FALSE)
    })
    output$map <- renderUI(av_frame(session$ns("map_frame"), av_map_html(st$route), 480))
    diagram_save_server("save_map", tab_id = "av_route_map", target = session$ns("map_wrap"), kind = "html", spec = function() {
      r <- isolate(st$route)
      if (is.null(r)) return(list(ready = FALSE, why = "No route yet: calculate one in Route Optimizer."))
      list(title = sprintf("Route Map %s to %s", r$origin, r$destination), folders = sprintf("%s to %s", r$origin, r$destination),
           subtitle = sprintf("%s | %s | %d charging stop(s) | %s", r$route_id, av_km(r$distance_km), nrow(r$stops), r$source),
           html = av_map_html(r), data = isolate(stops_df()))
    })
    output$info <- renderUI({
      r <- st$route
      if (is.null(r)) return(p("No route loaded"))
      tagList(av_kv(list("Route ID" = r$route_id, From = r$origin, To = r$destination, Distance = av_km(r$distance_km), "Charging Points" = nrow(r$stops), Method = r$source)),
              p(tags$b("Quality Score: "), av_chip(av_route_quality(r))))
    })
    output$details <- renderUI({
      r <- st$route
      av_mono(if (is.null(r)) "No route loaded. Calculate a route in Route Optimizer." else paste0(
        "ROUTE MAP SUMMARY\n", AV_RULE, "\n\nRoute ID: ", r$route_id, "\nStatus: ", r$status, "\nCreated: ", r$created_at, "\n\nWAYPOINTS:\n",
        sprintf("  Origin: %s (%.4f, %.4f)\n  Destination: %s (%.4f, %.4f)\n\n", r$origin, r$from[1], r$from[2], r$destination, r$to[1], r$to[2]),
        "ROUTE METRICS:\n  • Total Distance: ", av_km(r$distance_km), "\n  • Charging Points: ", nrow(r$stops),
        "\n  • Average Spacing: ", av_km(r$distance_km / (nrow(r$stops) + 1)), "\n  • Longest Stretch: ", av_km(r$max_gap_km),
        "\n  • Route Type: ", r$source, "\n\nGREEN MARKERS = Origin | RED MARKERS = Destination | BLUE MARKERS = Charging Points\n"))
    })
    output$stops <- DT::renderDT({
      d <- stops_df()
      shiny::validate(shiny::need(!is.null(d), "No route loaded"))
      DT::datatable(d, options = list(scrollX = TRUE, pageLength = 10, dom = "tip"), rownames = FALSE)
    })
  })
}
