# modules/advanced_viz.R
# Analytics -- every chart is drawn from the selected scenario's trajectory.
#
# Rewritten: in Atera v3/v4 this tab drew invented data whenever a scenario
# existed -- a 3D "trajectory" on fixed London coordinates with sine-wave
# elevation and speed, physics as sin() + rnorm() noise, a Gaussian LiDAR
# "heatmap", 15 runif() "incidents", and sine-wave energy and friction
# curves. None of it came from the simulation. Charts now show only what
# the Isaac Sim result contains, and say so when a field is absent.

advanced_viz_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(width = 12, status = "primary",
          fluidRow(
            column(6, selectInput(ns("scenario"), "Scenario", choices = NULL, width = "100%")),
            column(6, uiOutput(ns("kpis")))),
          div(class = "suite-note", SIM_DATA_NOTE))),
    fluidRow(
      box(title = "Speed and speed limit", status = "primary", solidHeader = TRUE, width = 6,
          plotly::plotlyOutput(ns("speedChart"), height = "300px")),
      box(title = "AV readiness along the route", status = "primary", solidHeader = TRUE, width = 6,
          plotly::plotlyOutput(ns("avChart"), height = "300px"))),
    fluidRow(
      box(title = "Perception confidence", status = "primary", solidHeader = TRUE, width = 6,
          plotly::plotlyOutput(ns("sensorChart"), height = "300px")),
      box(title = "LiDAR density and range", status = "primary", solidHeader = TRUE, width = 6,
          plotly::plotlyOutput(ns("lidarChart"), height = "300px"))),
    fluidRow(
      box(title = "Physics channel", status = "primary", solidHeader = TRUE, width = 6,
          selectInput(ns("physicsMetric"), NULL, choices = NULL, width = "100%"),
          plotly::plotlyOutput(ns("physicsChart"), height = "260px")),
      box(title = "Energy (server power-demand model)", status = "primary", solidHeader = TRUE, width = 6,
          plotly::plotlyOutput(ns("energyChart"), height = "320px"))),
    fluidRow(
      box(title = "Tyre friction utilisation", status = "primary", solidHeader = TRUE, width = 6,
          plotly::plotlyOutput(ns("frictionChart"), height = "300px")),
      box(title = "3D route (height = speed)", status = "primary", solidHeader = TRUE, width = 6,
          plotly::plotlyOutput(ns("trajectory3D"), height = "300px"))),
    fluidRow(
      box(title = "Scenario comparison", status = "primary", solidHeader = TRUE, width = 12,
          plotly::plotlyOutput(ns("scenarioComparison"), height = "320px")))
  )
}

advanced_viz_server <- function(id, api_manager = NULL) {
  moduleServer(id, function(input, output, session) {
    teal <- "#00A39A"
    # Explicit red -> amber -> green (plotly's named "RdYlGn" runs the other way).
    av_scale <- list(c(0, "#C0392B"), c(0.5, "#F1C40F"), c(0.75, "#7DBE5A"), c(1, "#1E9E62"))

    scenarios <- reactive(api_manager$omniverse_scenarios %||% list())

    observe({
      sc <- scenarios()
      ch <- if (length(sc)) setNames(as.character(seq_along(sc)),
                                     vapply(sc, function(s) sprintf("%s | %s | %s", s$route %||% "?", s$vehicle %||% "?",
                                                                    s$weather_condition %||% "?"), "")) else character()
      sel <- if (!is.null(api_manager$selected_scenario)) {
        ids <- vapply(sc, function(s) as.character(s$scenario_id %||% ""), "")
        m <- match(as.character(api_manager$selected_scenario$scenario_id %||% ""), ids)
        if (is.na(m)) NULL else as.character(m)
      }
      updateSelectInput(session, "scenario", choices = ch, selected = sel %||% input$scenario)
    })

    scen <- reactive({
      sc <- scenarios(); i <- suppressWarnings(as.integer(input$scenario))
      if (!length(sc) || is.na(i) || i > length(sc)) return(NULL)
      sc[[i]]
    })
    df <- reactive({ s <- scen(); if (is.null(s)) data.frame() else sim_trajectory_df(s) })

    empty <- function(msg) plotly::plot_ly() %>%
      plotly::layout(xaxis = list(visible = FALSE), yaxis = list(visible = FALSE),
                     annotations = list(list(text = msg, showarrow = FALSE, font = list(size = 14, color = "#7F8C8D"))))
    has <- function(d, cols) nrow(d) > 0 && all(cols %in% names(d)) && any(is.finite(d[[cols[1]]]))
    km_axis <- list(title = "Distance (km)")

    observe({
      d <- df()
      phys <- grep("^phys_", names(d), value = TRUE)
      phys <- phys[vapply(phys, function(c) length(unique(stats::na.omit(d[[c]]))) > 1, TRUE)]
      updateSelectInput(session, "physicsMetric", choices = setNames(phys, gsub("_", " ", sub("^phys_", "", phys))))
    })

    output$kpis <- renderUI({
      s <- scen(); d <- df()
      if (is.null(s)) return(div(class = "suite-note", "No scenarios yet: run one on the Isaac Sim tab."))
      div(class = "ev-summary",
          kpi_card("AV readiness", s$av_readiness %||% "?", sprintf("mean %.2f / 10", .num(s$av_score_mean)), "robot",
                   switch(s$av_readiness %||% "", GREEN = "ok", AMBER = "warn", "neutral")),
          kpi_card("Points", nrow(d), sprintf("%.1f km", .num(s$metadata$distance_km)), "map-marker-alt"))
    })

    output$speedChart <- plotly::renderPlotly({
      d <- df(); if (!has(d, "speed_kmh")) return(empty("No speed data"))
      plotly::plot_ly(d, x = ~km) %>%
        plotly::add_lines(y = ~speed_kmh, name = "Speed", line = list(color = teal, width = 3)) %>%
        plotly::add_lines(y = ~speed_limit_kmh, name = "Limit", line = list(color = "#7F8C8D", dash = "dash", shape = "hv")) %>%
        plotly::layout(xaxis = km_axis, yaxis = list(title = "km/h"), legend = list(orientation = "h"))
    })

    output$avChart <- plotly::renderPlotly({
      d <- df(); if (!has(d, "av_score")) return(empty("No AV readiness data"))
      col <- c(GREEN = "#1E9E62", AMBER = "#D68910", RED = "#C0392B")[d$av_status]
      col[is.na(col)] <- "#7F8C8D"
      plotly::plot_ly(d, x = ~km, y = ~av_score, type = "scatter", mode = "lines+markers",
                      line = list(color = "#B0BEC5"), marker = list(color = col, size = 8),
                      text = ~paste(road_type, av_status), hovertemplate = "%{x:.1f} km: %{y:.2f} (%{text})<extra></extra>") %>%
        plotly::layout(xaxis = km_axis, yaxis = list(title = "Score (0-10)", range = c(0, 10)),
                       shapes = list(list(type = "line", x0 = 0, x1 = max(d$km), y0 = 7.5, y1 = 7.5, line = list(color = "#1E9E62", dash = "dot")),
                                     list(type = "line", x0 = 0, x1 = max(d$km), y0 = 5, y1 = 5, line = list(color = "#D68910", dash = "dot"))),
                       showlegend = FALSE)
    })

    output$sensorChart <- plotly::renderPlotly({
      d <- df()
      cols <- intersect(c("cam_sign_confidence", "cam_object_detection_conf", "lidar_detection_confidence"), names(d))
      if (!nrow(d) || !length(cols)) return(empty("This scenario has no camera or LiDAR data"))
      labels <- c(cam_sign_confidence = "Sign confidence", cam_object_detection_conf = "Object detection",
                  lidar_detection_confidence = "LiDAR detection")
      fig <- plotly::plot_ly(d, x = ~km)
      for (cl in cols) fig <- fig %>% plotly::add_lines(y = d[[cl]], name = labels[[cl]])
      if ("cam_lane_visibility" %in% names(d))
        fig <- fig %>% plotly::add_lines(y = d$cam_lane_visibility / 10, name = "Lane visibility (/10)", line = list(dash = "dot"))
      fig %>% plotly::layout(xaxis = km_axis, yaxis = list(title = "Confidence", range = c(0, 1.05)), legend = list(orientation = "h"))
    })

    output$lidarChart <- plotly::renderPlotly({
      d <- df(); if (!has(d, "lidar_point_density")) return(empty("This scenario has no LiDAR data"))
      plotly::plot_ly(d, x = ~km) %>%
        plotly::add_bars(y = ~lidar_point_density, name = "Point density", marker = list(color = "#6C5CE7")) %>%
        plotly::add_lines(y = ~lidar_effective_range_m, name = "Effective range (m)", yaxis = "y2", line = list(color = teal, width = 3)) %>%
        plotly::layout(xaxis = km_axis, yaxis = list(title = "Points"),
                       yaxis2 = list(title = "Range (m)", overlaying = "y", side = "right"),
                       legend = list(orientation = "h", y = -0.3), margin = list(r = 60))
    })

    output$physicsChart <- plotly::renderPlotly({
      d <- df(); m <- input$physicsMetric
      if (!nrow(d) || is.null(m) || !nzchar(m) || !m %in% names(d)) return(empty("This scenario has no varying physics channels"))
      plotly::plot_ly(d, x = ~km, y = d[[m]], type = "scatter", mode = "lines", line = list(color = "#3D7EA6", width = 2)) %>%
        plotly::layout(xaxis = km_axis, yaxis = list(title = gsub("_", " ", sub("^phys_", "", m))))
    })

    output$energyChart <- plotly::renderPlotly({
      d <- df(); s <- scen()
      if (!has(d, "phys_power_demand_kW") || !has(d, "timestamp_s"))
        return(empty("Enable the drivetrain physics feature to get power demand"))
      dt_h <- c(0, pmax(0, diff(d$timestamp_s))) / 3600
      used <- cumsum(d$phys_power_demand_kW * dt_h)
      cap <- .num(s$vehicle_config$battery_kwh)
      fig <- plotly::plot_ly(x = d$km) %>%
        plotly::add_lines(y = used, name = "Energy used (kWh)", line = list(color = "#C0392B", width = 3))
      if (is.finite(cap)) fig <- fig %>% plotly::add_lines(y = cap - used, name = "Battery remaining (kWh)", yaxis = "y2",
                                                            line = list(color = "#1E9E62", width = 3))
      fig %>% plotly::layout(xaxis = km_axis, yaxis = list(title = "Used (kWh)"),
                             yaxis2 = list(title = "Remaining (kWh)", overlaying = "y", side = "right"),
                             legend = list(orientation = "h", y = -0.3), margin = list(r = 60),
                             annotations = list(list(text = "Server model: power = rated power x speed / max speed",
                                                     x = 0, y = 1.12, xref = "paper", yref = "paper", showarrow = FALSE,
                                                     font = list(size = 11, color = "#7F8C8D"), xanchor = "left")))
    })

    output$frictionChart <- plotly::renderPlotly({
      d <- df()
      if (!has(d, "phys_acceleration_g") || !has(d, "phys_tire_friction_coeff"))
        return(empty("Enable acceleration and tyre friction physics features"))
      util <- 100 * d$phys_acceleration_g / d$phys_tire_friction_coeff
      plotly::plot_ly(x = d$km, y = util, type = "scatter", mode = "lines", fill = "tozeroy",
                      line = list(color = "#E67E22")) %>%
        plotly::layout(xaxis = km_axis, yaxis = list(title = "Grip used (% of available)"),
                       shapes = list(list(type = "line", x0 = 0, x1 = max(d$km), y0 = 100, y1 = 100, line = list(color = "#C0392B", dash = "dash"))))
    })

    output$trajectory3D <- plotly::renderPlotly({
      d <- df(); if (!has(d, "lat")) return(empty("No trajectory"))
      plotly::plot_ly(d, x = ~lon, y = ~lat, z = ~speed_kmh, type = "scatter3d", mode = "lines+markers",
                      line = list(width = 5, color = ~av_score, colorscale = av_scale, cmin = 0, cmax = 10),
                      marker = list(size = 3, color = ~av_score, colorscale = av_scale, cmin = 0, cmax = 10,
                                    colorbar = list(title = "AV")),
                      text = ~sprintf("%.1f km, %.0f km/h, AV %.1f", km, speed_kmh, av_score), hoverinfo = "text") %>%
        plotly::layout(scene = list(xaxis = list(title = "Lon"), yaxis = list(title = "Lat"), zaxis = list(title = "km/h")))
    })

    output$scenarioComparison <- plotly::renderPlotly({
      sc <- scenarios(); if (!length(sc)) return(empty("No scenarios"))
      lab <- vapply(sc, function(s) sprintf("%s<br>%s %s", s$vehicle %||% "?", s$weather_condition %||% "?", s$time_of_day %||% ""), "")
      av <- vapply(sc, function(s) .num(s$av_score_mean), 0)
      q <- vapply(sc, function(s) .num(s$quality_score) * 10, 0)
      sp <- vapply(sc, function(s) { d <- vapply(s$trajectories %||% list(), function(p) .num(p$speed_kmh), 0); if (length(d)) mean(d) else NA }, 0)
      plotly::plot_ly(x = lab) %>%
        plotly::add_bars(y = av, name = "Mean AV readiness (0-10)", marker = list(color = teal)) %>%
        plotly::add_bars(y = q, name = "Road quality (0-10)", marker = list(color = "#6C5CE7")) %>%
        plotly::add_lines(y = sp, name = "Mean speed (km/h)", yaxis = "y2", line = list(color = "#E67E22", width = 3)) %>%
        plotly::layout(barmode = "group", yaxis = list(title = "Score", range = c(0, 10)),
                       yaxis2 = list(title = "km/h", overlaying = "y", side = "right"),
                       legend = list(orientation = "h", y = -0.25), margin = list(r = 60))
    })
  })
}
