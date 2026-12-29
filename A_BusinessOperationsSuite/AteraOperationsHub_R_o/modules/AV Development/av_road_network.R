# modules/AV Development/av_road_network.R
# AV Development > Route Planning > Road Network: real OpenStreetMap road counts around a place (as the Android app).

av_road_network_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Network Selection", status = "primary", solidHeader = TRUE, width = 6,
        textInput(ns("location"), "Location", value = "Cambridge, UK", placeholder = "City, Country", width = "100%"),
        selectInput(ns("type"), "Road Type", choices = setNames(names(AV_ROAD_TYPES), AV_ROAD_TYPES), width = "100%"),
        sliderInput(ns("radius"), "Download Radius (km)", min = 5, max = 50, value = 15, step = 1, width = "100%"),
        actionButton(ns("download"), "Download Network", icon = icon("download"), class = "btn-success")),
      box(title = "Network Status", status = "info", solidHeader = TRUE, width = 6, uiOutput(ns("status")), uiOutput(ns("info")))
    ),
    fluidRow(
      box(title = "Network Summary", status = "primary", solidHeader = TRUE, width = 12,
        uiOutput(ns("summary")),
        actionButton(ns("use_origin"), "Use as route origin", icon = icon("location-crosshairs")))
    )
  )
}

av_road_network_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    st <- av_state(session)
    msg <- reactiveVal(NULL)
    observeEvent(input$download, {
      n <- tryCatch(withProgress(message = sprintf('Finding "%s" and counting its roads on OpenStreetMap (large areas can take a minute)...', trimws(input$location)),
                                 av_road_network(input$location, input$radius, input$type)), error = function(e) e)
      if (inherits(n, "error")) { cat("[AV] road network:", conditionMessage(n), "\n"); return(msg(av_status("error", conditionMessage(n)))) }
      st$network <- n
      cat(sprintf("[AV] road network %s (%s, %d km): %d roads, %d nodes\n", n$location, n$road_type, n$radius_km, n$ways, n$nodes))
      msg(av_status("ok", "Network successfully downloaded"))
    })
    output$status <- renderUI(msg() %||% if (is.null(st$network)) av_status("info", "Click 'Download Network' to start") else av_status("ok", "Network successfully downloaded"))
    output$info <- renderUI({
      n <- st$network; req(n)
      av_kv(list(Location = n$location, "Matched place" = n$place, Centre = sprintf("%.4f, %.4f", n$centre[1], n$centre[2]),
                 "Road Type" = AV_ROAD_TYPES[[n$road_type]], Radius = sprintf("%d km", round(n$radius_km)), Nodes = av_n(n$nodes),
                 "Roads (ways)" = av_n(n$ways), Loaded = n$loaded_at))
    })
    output$summary <- renderUI({
      n <- st$network
      av_mono(if (is.null(n)) "No network loaded. Select a location and click Download Network." else paste0(
        "ROAD NETWORK SUMMARY\n", AV_RULE, "\n\nLocation: ", n$location, "\nMatched place: ", n$place, "\nRoad Type Filter: ", n$road_type,
        "\nDownload Radius: ", round(n$radius_km), " km\n\nNetwork Statistics (OpenStreetMap):\n  • Total Nodes: ", av_n(n$nodes),
        "\n  • Total Roads (ways): ", av_n(n$ways), "\n  • Downloaded: ", n$loaded_at, "\n\nStatus: ",
        if (n$ways > 0) "READY FOR ROUTING" else "NO ROADS OF THIS TYPE IN THE AREA", "\nReady to use in Route Optimizer."))
    })
    observeEvent(input$use_origin, {
      n <- st$network
      if (is.null(n)) return(showNotification("Download a network first.", type = "warning"))
      st$pending_origin <- list(name = n$location, at = n$centre)
      showNotification(paste("Origin set to", n$location, "- open Route Optimizer"), type = "message")
    })
  })
}
