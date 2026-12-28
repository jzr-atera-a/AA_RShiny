# modules/AV Development/av_scenarios.R
# AV Development > Simulation Testing > Scenario Manager: browse, load, save and delete simulation scenarios. Scenarios
# are kept between runs in <home>/AteraHub/av_scenarios.json (same JSON as the Android app).

av_scenarios_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Active Scenarios", status = "primary", solidHeader = TRUE, width = 12,
        p("Browse and manage all created simulation scenarios (click a row to select it):"),
        DT::DTOutput(ns("table")), text_save_ui(ns("save_table"), "Save table"))
    ),
    fluidRow(
      box(title = "Scenario Details", status = "info", solidHeader = TRUE, width = 6, uiOutput(ns("details"))),
      box(title = "Actions", status = "success", solidHeader = TRUE, width = 6,
        actionButton(ns("demo"), "Load Demo Scenarios", icon = icon("folder-open"), class = "btn-primary"),
        actionButton(ns("refresh"), "Refresh List", icon = icon("rotate")),
        actionButton(ns("delete"), "Delete Selected", icon = icon("trash"), class = "btn-danger"),
        tags$hr(),
        fileInput(ns("load"), "Load Scenarios (JSON)", accept = ".json", width = "100%"),
        downloadButton(ns("save_all"), "Save All (JSON)"),
        downloadButton(ns("usd"), "Export Selected as USD"),
        p(class = "text-muted", style = "margin-top:8px;", "Scenarios are kept between sessions in ", tags$code(av_scenarios_file()), "."))
    ),
    fluidRow(box(title = "Scenario Summary", status = "primary", solidHeader = TRUE, width = 12, collapsible = TRUE, collapsed = TRUE, uiOutput(ns("summary"))))
  )
}

av_scenarios_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    text_save_server("save_table", tab_id = id, spec = function() list(title = "Scenarios", data = tb()))
    st <- av_state(session)
    tb <- reactive(av_sc_table(st$scenarios))
    output$table <- DT::renderDT({
      d <- tb()
      shiny::validate(shiny::need(!is.null(d), "No scenarios. Click 'Load Demo Scenarios' to create test data, or send a route from Route Optimizer."))
      sel <- match(isolate(st$selected) %||% "", d$scenario_id)
      DT::datatable(d[, c("scenario_id", "route", "traffic", "weather", "av_readiness", "score", "distance_km", "charging_points", "created_at")],
                    selection = list(mode = "single", selected = if (is.na(sel)) NULL else sel), rownames = FALSE,
                    options = list(scrollX = TRUE, pageLength = 10)) |>
        DT::formatStyle("av_readiness", color = "white", fontWeight = "bold",
                        backgroundColor = DT::styleEqual(c("GREEN", "AMBER", "RED"), c("#00B842", "#FF9500", "#E5391C")))
    })
    observeEvent(input$table_rows_selected, {
      d <- tb(); i <- input$table_rows_selected
      st$selected <- if (length(i)) d$scenario_id[i] else NULL
    }, ignoreNULL = FALSE, ignoreInit = TRUE)
    sel <- reactive(st$scenarios[[st$selected %||% ""]])
    output$details <- renderUI({
      s <- sel(); if (is.null(s)) return(p("Select a scenario from the table"))
      p0 <- av_sc_points(s)
      tagList(av_kv(list("Scenario ID" = s$scenario_id, "Route ID" = s$route_id, Route = paste(s$origin_city, "→", s$destination_city), Traffic = s$traffic,
                         Weather = s$weather, Distance = av_km(s$distance_km), "Charging Points" = s$charging_points, Created = s$created_at)),
              p(tags$b("AV Readiness: "), av_chip(av_readiness(p0), p0)))
    })
    observeEvent(input$demo, {   # the desktop suite's demo set: London -> Manchester, 210 km, under three conditions
      from <- c(51.5074, -0.1278); to <- c(53.4808, -2.2426)
      geo <- rbind(from, to); colnames(geo) <- c("lat", "lon")
      plan <- av_plan_charging(geo, 210, 200, st$charge_points)
      r <- list(route_id = paste0("ROUTE_", format(Sys.time(), "%H%M%S")), origin = "London", destination = "Manchester", from = from, to = to,
                distance_km = 210, straight_km = av_haversine(from, to), duration_min = NULL, geometry = geo, stops = plan$stops, battery_range_km = 200,
                source = "Demo route (straight line)", created_at = av_now(), required_stops = plan$required, max_gap_km = plan$max_gap, status = "calculated")
      av_set_route(st, r)
      for (c0 in list(c("free_flow", "clear"), c("moderate", "rain"), c("heavy", "fog"))) av_add_scenario(st, r, c0[1], c0[2])
      showNotification("Demo scenarios loaded", type = "message")
    })
    observeEvent(input$refresh, { st$scenarios <- st$scenarios; showNotification("Scenarios refreshed", type = "message") })
    observeEvent(input$delete, {
      s <- sel(); if (is.null(s)) return(showNotification("Please select a scenario", type = "error"))
      scs <- st$scenarios; scs[[s$scenario_id]] <- NULL; st$scenarios <- scs
      if (identical(st$last, s$scenario_id)) st$last <- NULL
      st$selected <- NULL; av_persist(st)
      showNotification("Scenario deleted", type = "message")
    })
    observeEvent(input$load, {
      f <- input$load; req(f)
      lst <- tryCatch(av_scenarios_from_json(paste(readLines(f$datapath, warn = FALSE, encoding = "UTF-8"), collapse = "\n")), error = function(e) e)
      if (inherits(lst, "error")) return(showNotification(conditionMessage(lst), type = "error"))
      scs <- st$scenarios; for (s in lst) scs[[s$scenario_id]] <- s; st$scenarios <- scs; av_persist(st)
      showNotification(sprintf("%d scenario(s) loaded from %s", length(lst), f$name), type = "message")
    })
    output$save_all <- downloadHandler(filename = function() sprintf("av_scenarios_%s.json", format(Sys.time(), "%Y%m%d_%H%M%S")),
      content = function(file) writeLines(av_scenarios_json(st$scenarios), file, useBytes = TRUE), contentType = "application/json")
    output$usd <- downloadHandler(filename = function() paste0(sel()$scenario_id %||% "scenario", ".usda"),
      content = function(file) { s <- sel(); if (is.null(s)) stop("Select a scenario first"); writeLines(av_usda(s), file, useBytes = TRUE) }, contentType = "text/plain")
    output$summary <- renderUI({
      scs <- st$scenarios
      if (!length(scs)) return(av_mono("No scenarios created"))
      d <- tb(); c0 <- function(x) sum(x)
      av_mono(paste0("SCENARIO MANAGER SUMMARY\n", AV_RULE, "\n\nTotal Scenarios: ", nrow(d), "\n\nAV READINESS DISTRIBUTION:\n",
        "  \U0001F7E2 GREEN (Ready): ", c0(d$av_readiness == "GREEN"), "\n  \U0001F7E0 AMBER (Caution): ", c0(d$av_readiness == "AMBER"),
        "\n  \U0001F534 RED (Not Ready): ", c0(d$av_readiness == "RED"), "\n\nTRAFFIC CONDITIONS:\n",
        paste(sprintf("  • %s: %d", AV_TRAFFIC, vapply(names(AV_TRAFFIC), function(k) c0(d$traffic == k), 0L)), collapse = "\n"),
        "\n\nWEATHER CONDITIONS:\n", paste(sprintf("  • %s: %d", AV_WEATHER, vapply(names(AV_WEATHER), function(k) c0(d$weather == k), 0L)), collapse = "\n"),
        "\n\nNEXT STEPS:\n1. Review scenario details in the table\n2. Check AV readiness scores\n3. Go to Route Preview for detailed trajectory analysis\n"))
    })
  })
}
