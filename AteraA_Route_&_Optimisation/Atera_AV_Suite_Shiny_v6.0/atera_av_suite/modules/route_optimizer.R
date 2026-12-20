# modules/route_optimizer.R
# EV Route Planner. Keeps Atera v4's free-text origin/destination and
# road-network region check, and replaces its routing core (which could not
# run: undefined api_manager functions, mock chargers, no battery model)
# with the planner in R/utils_ev_routing.R.

route_optimizer_ui <- function(id) {
  ns <- NS(id)
  vehicles <- setNames(names(EV_VEHICLES), vapply(EV_VEHICLES, `[[`, "", "name"))
  fluidRow(
    box(title = "Trip", status = "primary", solidHeader = TRUE, width = 4,
      uiOutput(ns("regionBanner")),
      textInput(ns("originAddress"), "Origin", "Judge Business School, Cambridge, UK"),
      textInput(ns("destinationAddress"), "Destination", "King's Cross, London, UK"),
      selectInput(ns("vehicle"), "Vehicle", vehicles),
      sliderInput(ns("soc_start"), "Charge at departure (%)", 10, 100, 90, step = 5),
      sliderInput(ns("reserve"), "Never drop below (%)", 5, 40, 15, step = 5),
      sliderInput(ns("charge_to"), "Charge to at each stop (%)", 50, 100, 80, step = 5),
      tags$details(class = "suite-details",
        tags$summary("Vehicle and routing options"),
        uiOutput(ns("vehicle_fields")),
        numericInput(ns("default_kw"), "Power assumed when a charger has no kW tag", 22, min = 3, max = 350),
        radioButtons(ns("provider"), "Road geometry",
                     c("OSRM road routing" = "osrm", "Downloaded road network (dodgr)" = "dodgr",
                       "Straight-line estimate (offline)" = "straight")),
        checkboxInput(ns("auto_chargers"), "If no chargers are loaded, fetch them from OpenStreetMap along the route", TRUE)),
      actionButton(ns("calculateRoute"), "Plan route", icon = icon("route"), class = "btn-primary btn-block")
    ),
    column(width = 8,
      uiOutput(ns("summary")),
      box(title = "State of charge along the route", status = "primary", solidHeader = TRUE, width = NULL,
          plotly::plotlyOutput(ns("soc_plot"), height = "280px")),
      fluidRow(
        box(title = "Charging stops", status = "primary", solidHeader = TRUE, width = 6, uiOutput(ns("stops"))),
        box(title = "Actions", status = "primary", solidHeader = TRUE, width = 6,
            actionButton(ns("viewMap"), "View on map", icon = icon("map"), class = "btn-block"),
            actionButton(ns("sendToSimulator"), "Simulate this route in Isaac Sim", icon = icon("cube"), class = "btn-block"),
            actionButton(ns("publish"), "Publish for mobile and Quest", icon = icon("paper-plane"), class = "btn-success btn-block"),
            uiOutput(ns("source_note")))))
  )
}

route_optimizer_server <- function(id, api_manager = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    output$vehicle_fields <- renderUI({
      v <- EV_VEHICLES[[input$vehicle %||% "kia_niro"]]
      tagList(
        numericInput(ns("battery"), "Usable battery (kWh)", v$battery_kwh, min = 5, step = 0.1),
        numericInput(ns("consumption"), "Consumption (kWh/km)", v$consumption_kwh_per_km, min = 0.05, step = 0.005),
        numericInput(ns("max_kw"), "Peak DC charging (kW)", v$max_charge_kw, min = 3, step = 1))
    })

    # Atera v4's region banner, kept: matters when routing on the downloaded graph.
    output$regionBanner <- renderUI({
      nd <- api_manager$network_data
      if (is.null(nd)) {
        if (identical(input$provider, "dodgr"))
          return(div(class = "suite-note warn", "Download a road network first to route on it."))
        return(NULL)
      }
      b <- nd$bbox
      div(class = "suite-note", icon("check-circle"), " Road network: ", strong(nd$location),
          sprintf(" (%.3f-%.3f N, %.3f-%.3f E)", b["y", "min"], b["y", "max"], b["x", "min"], b["x", "max"]))
    })

    observeEvent(input$calculateRoute, {
      cfg <- api_manager$settings
      withProgress(message = "Planning route", value = 0.1, {
        res <- tryCatch({
          incProgress(0.1, detail = "Finding addresses")
          from <- geocode_place(input$originAddress, cfg)
          to <- geocode_place(input$destinationAddress, cfg)

          chargers <- api_manager$charging_points
          if ((is.null(chargers) || NROW(chargers) == 0) && isTRUE(input$auto_chargers)) {
            incProgress(0.2, detail = "Loading chargers along the route")
            chargers <- fetch_osm_chargers(osm_corridor_query(from, to, buffer_km = 15), cfg)
            api_manager$charging_points <- chargers
            api_manager$charging_source <- "OpenStreetMap (route corridor)"
            api_manager$charging_ready <- NROW(chargers) > 0
            api_manager$bq_authenticated <- api_manager$charging_ready
          }

          geometry <- make_geometry_fn(input$provider, cfg = cfg,
                                       graph = if (identical(input$provider, "dodgr")) {
                                         if (is.null(api_manager$network_data)) stop("No road network downloaded")
                                         api_manager$network_data$graph
                                       })
          vehicle <- ev_vehicle(input$vehicle, battery_kwh = input$battery,
                                consumption_kwh_per_km = input$consumption, max_charge_kw = input$max_kw)
          incProgress(0.3, detail = "Simulating charge and choosing stops")
          ev_plan_route(from, to, chargers, vehicle, geometry,
                        soc_start = input$soc_start / 100, reserve_soc = input$reserve / 100,
                        charge_to_soc = input$charge_to / 100, default_kw = input$default_kw)
        }, error = function(e) e)

        if (inherits(res, "error")) {
          showNotification(conditionMessage(res), type = "error", duration = 12)
          return()
        }
        api_manager$ev_plan <- res
        api_manager$route_info <- ev_plan_route_info(res)
        api_manager$trigger_route_update()
        showNotification(sprintf("Route planned: %.0f km, %d stop(s)", res$summary$distance_km, res$summary$stops),
                         type = "message")
      })
    })

    output$summary <- renderUI({
      p <- api_manager$ev_plan
      if (is.null(p)) return(div(class = "suite-note", "Enter a trip and press Plan route."))
      s <- p$summary
      div(class = "ev-summary",
          kpi_card("Distance", sprintf("%.1f km", s$distance_km), paste(p$origin$label, "to", p$destination$label), "road", "brand"),
          kpi_card("Journey time", format_minutes(s$total_min),
                   sprintf("%s driving, %s charging", format_minutes(s$drive_min), format_minutes(s$charge_min)), "clock"),
          kpi_card("Charging stops", s$stops, if (s$stops) "added automatically" else "none needed", "charging-station",
                   if (s$stops) "warn" else "ok"),
          kpi_card("Arrival charge", sprintf("%.0f%%", 100 * s$arrival_soc), sprintf("lowest %.0f%%", 100 * s$min_soc),
                   "battery-three-quarters", "ok"),
          kpi_card("Energy used", sprintf("%.1f kWh", s$energy_kwh), p$vehicle$name, "bolt"))
    })

    output$soc_plot <- plotly::renderPlotly({
      p <- api_manager$ev_plan
      req(p)
      poly <- as.data.frame(p$polyline)
      stop_km <- if (length(p$stops)) vapply(seq_along(p$stops), function(i) sum(vapply(p$legs[seq_len(i)], `[[`, 0, "distance_km")), 0) else numeric()
      fig <- plotly::plot_ly(poly, x = ~km, y = ~ soc * 100, type = "scatter", mode = "lines",
                             line = list(color = "#00A39A", width = 3), name = "Charge",
                             hovertemplate = "%{x:.1f} km<br>%{y:.0f}%<extra></extra>") %>%
        plotly::add_segments(x = 0, xend = max(poly$km), y = p$params$reserve_soc * 100, yend = p$params$reserve_soc * 100,
                             line = list(color = "#C0392B", dash = "dash", width = 1.5), name = "Reserve", inherit = FALSE)
      if (length(stop_km)) {
        fig <- fig %>% plotly::add_markers(x = stop_km, y = vapply(p$stops, `[[`, 0, "soc_depart") * 100,
                                           marker = list(color = "#2E9E5B", size = 11, symbol = "triangle-up"),
                                           text = vapply(p$stops, `[[`, "", "name"), name = "Charging stop",
                                           hovertemplate = "%{text}<extra></extra>", inherit = FALSE)
      }
      fig %>% plotly::layout(xaxis = list(title = "Distance (km)"), yaxis = list(title = "Charge (%)", range = c(0, 100)),
                             legend = list(orientation = "h", y = -0.25), margin = list(t = 10))
    })

    output$stops <- renderUI({
      p <- api_manager$ev_plan
      if (is.null(p)) return(NULL)
      if (!length(p$stops)) return(div(class = "suite-note", "The battery covers this trip without charging."))
      lapply(seq_along(p$stops), function(i) {
        s <- p$stops[[i]]
        div(class = "ev-stop",
            div(class = "ev-stop-dot", icon("plug")),
            div(div(class = "ev-stop-title", sprintf("%d. %s", i, s$name)),
                div(class = "ev-stop-meta",
                    sprintf("%s | %s | %.0f%% to %.0f%% (+%.1f kWh) | %s charging",
                            s$operator %||% "operator unknown",
                            if (isTRUE(s$power_assumed)) sprintf("%s kW assumed", p$params$default_kw) else paste(s$power_kw, "kW"),
                            100 * s$soc_arrive, 100 * s$soc_depart, s$energy_added_kwh, format_minutes(s$charge_min)))))
      })
    })

    output$source_note <- renderUI({
      p <- api_manager$ev_plan
      req(p)
      if (grepl("straight", p$geometry_source))
        div(class = "suite-note warn", "Distances are a straight-line estimate (x1.25), not a road route.")
      else div(class = "suite-note", "Road geometry: ", p$geometry_source)
    })

    observeEvent(input$viewMap, api_manager$navigate("route_map"))

    observeEvent(input$sendToSimulator, {
      p <- api_manager$ev_plan
      if (is.null(p)) return(showNotification("Plan a route first", type = "warning"))
      api_manager$route_to_scenario(api_manager$route_info,
                                    conditions = list(weather = "clear", vehicle = p$vehicle$isaac_id))
      api_manager$navigate("omniverse_connection")
    })

    observeEvent(input$publish, {
      p <- api_manager$ev_plan
      if (is.null(p)) return(showNotification("Plan a route first", type = "warning"))
      doc <- publish_ev_plan(p)
      api_manager$ev_published <- doc$route_id
      showNotification(paste("Published as", doc$route_id), type = "message")
    })
  })
}
