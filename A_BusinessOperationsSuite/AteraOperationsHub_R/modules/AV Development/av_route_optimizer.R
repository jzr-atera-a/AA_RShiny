# modules/AV Development/av_route_optimizer.R
# AV Development > Route Planning > Route Optimizer: road route (OSRM) + charging stops from the BigQuery charge-point
# table (as the Android app).

av_route_optimizer_ui <- function(id) {
  ns <- NS(id)
  place <- function(label, name, lat, lon) tagList(
    textInput(ns(paste0(label, "_name")), tools::toTitleCase(label), value = name, width = "100%"),
    fluidRow(column(6, numericInput(ns(paste0(label, "_lat")), paste(tools::toTitleCase(label), "Latitude"), value = lat, step = 0.0001, width = "100%")),
             column(6, numericInput(ns(paste0(label, "_lon")), paste(tools::toTitleCase(label), "Longitude"), value = lon, step = 0.0001, width = "100%"))),
    actionButton(ns(paste0(label, "_find")), "Find coordinates", icon = icon("magnifying-glass-location"), class = "btn-default btn-sm"), tags$hr())
  tagList(
    fluidRow(
      box(title = "Route Configuration", status = "primary", solidHeader = TRUE, width = 6,
        place("origin", "Cambridge", 52.2053, 0.1218),
        place("destination", "London", 51.5074, -0.1278),
        sliderInput(ns("range"), "Maximum Battery Range (km)", min = 50, max = 500, value = 200, step = 10, width = "100%"),
        selectInput(ns("method"), "Route method", width = "100%",
                    choices = c("Road route (real roads, needs internet)" = "road", "Straight line (as the desktop suite)" = "straight")),
        uiOutput(ns("cp_hint")),
        actionButton(ns("calculate"), "Calculate Route", icon = icon("bolt"), class = "btn-success")),
      box(title = "Route Results", status = "info", solidHeader = TRUE, width = 6, uiOutput(ns("status")), uiOutput(ns("results")))
    ),
    fluidRow(box(title = "Route Information", status = "primary", solidHeader = TRUE, width = 12, uiOutput(ns("info")))),
    fluidRow(
      box(title = "Integration Actions", status = "warning", solidHeader = TRUE, width = 12,
        p("Send this route to Omniverse Simulation for virtual testing:"),
        actionButton(ns("send"), "Send to Simulator", icon = icon("rocket"), class = "btn-warning"),
        actionButton(ns("view_map"), "View on map", icon = icon("map")))
    )
  )
}

av_route_optimizer_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    st <- av_state(session)
    msg <- reactiveVal(NULL)

    observeEvent(st$pending_origin, {
      p <- st$pending_origin; req(p)
      updateTextInput(session, "origin_name", value = p$name)
      updateNumericInput(session, "origin_lat", value = round(p$at[1], 4)); updateNumericInput(session, "origin_lon", value = round(p$at[2], 4))
      st$pending_origin <- NULL
    })
    for (w in c("origin", "destination")) local({
      which <- w
      observeEvent(input[[paste0(which, "_find")]], {
        pl <- tryCatch(av_geocode(input[[paste0(which, "_name")]]), error = function(e) e)
        if (inherits(pl, "error")) return(showNotification(conditionMessage(pl), type = "error"))
        updateNumericInput(session, paste0(which, "_lat"), value = round(pl$at[1], 4))
        updateNumericInput(session, paste0(which, "_lon"), value = round(pl$at[2], 4))
        showNotification(paste("Found:", pl$name), type = "message")
      })
    })
    output$cp_hint <- renderUI(p(class = "text-muted", if (is.null(st$charge_points) || !nrow(st$charge_points))
      "No charge-point table loaded: stop positions will be estimated along the route. Load it in BigQuery Setup to use real charging points."
      else sprintf("%d charging points loaded - stops are chosen from those within 5 km of the route.", nrow(st$charge_points))))

    observeEvent(input$calculate, {
      from <- c(input$origin_lat, input$origin_lon); to <- c(input$destination_lat, input$destination_lon)
      bad <- function(p) any(is.na(p)) || abs(p[1]) > 90 || abs(p[2]) > 180
      if (!nzchar(trimws(input$origin_name)) || !nzchar(trimws(input$destination_name)) || bad(from) || bad(to))
        return(msg(av_status("error", 'Error: enter origin and destination names and valid coordinates (latitude -90..90, longitude -180..180). Use "Find coordinates" to look a place up.')))
      straight <- av_haversine(from, to)
      if (straight < 0.05) return(msg(av_status("error", "Error: origin and destination are the same point.")))
      geometry <- rbind(from, to); colnames(geometry) <- c("lat", "lon"); distance <- straight; minutes <- NULL; source <- "Straight line"
      if (input$method == "road") {
        rr <- tryCatch(withProgress(message = "Calculating the road route...", av_osrm_route(from, to)), error = function(e) e)
        if (inherits(rr, "error")) return(msg(av_status("error", "Error: ", conditionMessage(rr), '\nCheck the internet connection, or switch "Route method" to "Straight line".')))
        geometry <- rr$geometry; distance <- rr$distance_km; minutes <- rr$duration_min; source <- "Road route (OSRM / OpenStreetMap)"
      }
      plan <- av_plan_charging(geometry, distance, input$range, st$charge_points)
      av_set_route(st, list(route_id = paste0("ROUTE_", format(Sys.time(), "%H%M%S")), origin = trimws(input$origin_name), destination = trimws(input$destination_name),
        from = from, to = to, distance_km = distance, straight_km = straight, duration_min = minutes, geometry = geometry, stops = plan$stops,
        battery_range_km = input$range, source = source, created_at = av_now(), required_stops = plan$required, max_gap_km = plan$max_gap, status = "calculated"))
      msg(av_status("ok", "✓ Route calculated successfully"))
    })

    output$status <- renderUI(msg() %||% av_status("info", "No route calculated"))
    output$results <- renderUI({
      r <- st$route
      if (is.null(r)) return(p(class = "text-muted", "Configure origin and destination, then calculate route"))
      tagList(av_kv(list("Route ID" = r$route_id, Distance = av_km(r$distance_km), "Charging Points" = nrow(r$stops),
                         "Estimated Range Req" = sprintf("%d%%", round(r$distance_km / r$battery_range_km * 100)))),
              p(tags$b("Quality Score: "), av_chip(av_route_quality(r))),
              if (r$max_gap_km > r$battery_range_km) av_status("warn", sprintf("The longest stretch without a charging point (%s) is beyond the %d km battery range.", av_km(r$max_gap_km), round(r$battery_range_km))))
    })
    output$info <- renderUI({
      r <- st$route
      if (is.null(r)) return(av_mono("No route calculated. Enter origin and destination, then click Calculate Route."))
      real <- sum(r$stops$real)
      lines <- c("ROUTE OPTIMIZATION SUMMARY", AV_RULE, "", paste("Route ID:", r$route_id), paste("Status:", r$status), paste("Created:", r$created_at),
        paste("Method:", r$source), "", paste("ORIGIN:", r$origin), sprintf("  Coordinates: (%.4f, %.4f)", r$from[1], r$from[2]), "",
        paste("DESTINATION:", r$destination), sprintf("  Coordinates: (%.4f, %.4f)", r$to[1], r$to[2]), "", "ROUTE DETAILS:",
        sprintf("  • Total Distance: %s (straight line %s)", av_km(r$distance_km), av_km(r$straight_km)),
        if (!is.null(r$duration_min)) sprintf("  • Typical Driving Time: %d h %d min", floor(r$duration_min / 60), round(r$duration_min %% 60)),
        sprintf("  • Battery Range: %d km", round(r$battery_range_km)), sprintf("  • Charging Stops Needed: %d (keeping 20%% in reserve)", r$required_stops),
        sprintf("  • Charging Points on Route: %d (%d from the charge-point table, %d estimated)", nrow(r$stops), real, nrow(r$stops) - real),
        sprintf("  • Longest Stretch Without Charging: %s", av_km(r$max_gap_km)),
        sprintf("  • Route Efficiency: %s", if (r$max_gap_km <= r$battery_range_km) "Good" else "NOT FEASIBLE - longest stretch is beyond the battery range"), "",
        if (nrow(r$stops)) sprintf("  %d. %s - %.1f km%s", seq_len(nrow(r$stops)), r$stops$name, r$stops$along_km,
                                   ifelse(r$stops$real, sprintf(" (%.1f km off route)", r$stops$off_route_km), "")),
        "", "NEXT STEPS:", "1. Click 'Send to Simulator' to test route in Omniverse", "2. Generate scenarios with different traffic/weather conditions",
        "3. View quality-scored trajectories in Route Preview")
      av_mono(paste(lines, collapse = "\n"))
    })
    observeEvent(input$send, {
      r <- st$route
      if (is.null(r)) return(showNotification("Please calculate a route first", type = "error"))
      s <- av_add_scenario(st, r)
      showNotification(paste("Route sent to Omniverse! Scenario ID:", s$scenario_id), type = "message")
      nav_goto(session, "av_omniverse")
    })
    observeEvent(input$view_map, { if (is.null(st$route)) showNotification("Please calculate a route first", type = "error") else nav_goto(session, "av_route_map") })
  })
}
