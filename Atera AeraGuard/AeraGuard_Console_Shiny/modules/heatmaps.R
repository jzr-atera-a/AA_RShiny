# modules/heatmaps.R -- M3 > Heatmaps
# Detections, missed truth points, false alarms and model coverage as grid
# cells on the map, with a per-wall summary of alert time.

heatmaps_ui <- function(id) {
  ns <- NS(id)
  tagList(fluidRow(column(8, section_box("Heatmap", icon_name = "th", leafletOutput(ns("map"), height = 560))),
    column(4, section_box("Layer", icon_name = "layer-group",
      radioButtons(ns("layer"), NULL, c("Detected truth points" = "detected", "Missed truth points" = "missed", "False alarms" = "false", "Model coverage" = "coverage")),
      sliderInput(ns("cell"), "Cell size (m)", 5, 40, 10, step = 5), actionButton(ns("refresh"), "Refresh", icon = icon("sync")),
      uiOutput(ns("legend"))),
      section_box("Alert time by wall", icon_name = "stopwatch", DTOutput(ns("walls"))))))
}

heatmaps_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    metrics <- eventReactive(input$refresh, { s <- hub$site; req(s); compute_metrics(s, hub$history, hub$truth(), hub$alerts) }, ignoreNULL = FALSE)
    output$map <- renderLeaflet({ am$site_key; s <- hub$site; req(s); base_map(s, am$cfg, 16) })
    observe({
      s <- hub$site; req(s, input$layer, input$cell); m <- metrics()
      cells <- switch(input$layer,
        detected = bin_points(m$detected, input$cell), missed = bin_points(m$missed, input$cell), false = bin_points(m$false_points, input$cell),
        coverage = score_layout(s, s$sensors, crossing_band_cells(s, cell_m = input$cell))$cells)
      pal <- if (input$layer == "coverage") coverage_palette else heat_palette
      leafletProxy("map") |> leaflet::clearGroup("Heat") |> add_heat_cells(s, cells, pal)
    })
    output$legend <- renderUI({
      req(input$layer)
      if (input$layer == "coverage") data_note("Green = high model detection probability, red = low.") else data_note("Darker = more points in the cell (scaled to the busiest cell).")
    })
    output$walls <- renderDT({
      l <- metrics()$latencies; req(nrow(l) > 0)
      agg <- stats::aggregate(seconds ~ side, l, stats::median)
      datatable(data.frame(Wall = agg$side, `Median alert time` = sprintf("%.2f s", agg$seconds), check.names = FALSE), rownames = FALSE, options = list(dom = "t"))
    })
  })
}
