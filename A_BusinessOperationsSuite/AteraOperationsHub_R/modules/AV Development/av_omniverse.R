# modules/AV Development/av_omniverse.R
# AV Development > Simulation Testing > Omniverse Connection: server check, scenarios from the current route, USD export
# (as the Android app).

av_omniverse_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Connection Settings", status = "primary", solidHeader = TRUE, width = 6,
        textInput(ns("url"), "Omniverse Server URL", width = "100%", placeholder = "Omniverse server address"),
        passwordInput(ns("key"), "API Key", width = "100%", placeholder = "Enter API key"),
        p(class = "text-muted", "The app calls the server address with the key to check that it answers. Scenarios are created here and can be exported as USD files, which Omniverse opens directly."),
        actionButton(ns("connect"), "Connect to Omniverse", icon = icon("link"), class = "btn-primary")),
      box(title = "Connection Status", status = "info", solidHeader = TRUE, width = 6, uiOutput(ns("conn")))
    ),
    fluidRow(
      box(title = "Scenario Configuration", status = "primary", solidHeader = TRUE, width = 6,
        selectInput(ns("traffic"), "Traffic Condition", choices = setNames(names(AV_TRAFFIC), AV_TRAFFIC), selected = "moderate", width = "100%"),
        selectInput(ns("weather"), "Weather Condition", choices = setNames(names(AV_WEATHER), AV_WEATHER), selected = "clear", width = "100%"),
        uiOutput(ns("route_hint")),
        actionButton(ns("create"), "Create Scenario", icon = icon("plus"), class = "btn-success"),
        actionButton(ns("create_all"), "Create All Traffic Variations", icon = icon("layer-group"))),
      box(title = "Last Created Scenario", status = "success", solidHeader = TRUE, width = 6,
        uiOutput(ns("last")),
        downloadButton(ns("usd"), "Export USD for Omniverse", class = "btn-default"),
        actionButton(ns("goto_sc"), "Scenario Manager", icon = icon("list")))
    ),
    fluidRow(box(title = "Omniverse Status", status = "primary", solidHeader = TRUE, width = 12, uiOutput(ns("status_text"))))
  )
}

av_omniverse_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    st <- av_state(session)
    updateTextInput(session, "url", value = isolate(st$omni_url)); updateTextInput(session, "key", value = isolate(st$omni_key))

    observeEvent(input$connect, {
      url <- trimws(input$url); key <- trimws(input$key)
      done <- function(ok, m) { st$omni_connected <- ok; st$omni_message <- m; st$omni_url <- url; st$omni_at <- if (ok) av_now() else ""; cat("[AV] Omniverse:", m, "\n") }
      if (!nzchar(url) || !nzchar(key)) return(done(FALSE, "❌ Missing server URL or API key"))
      if (!grepl("^https?://[^/]+", url)) return(done(FALSE, "❌ The server URL is not valid (example: http://omniverse.local:8000)"))
      r <- tryCatch(httr::GET(url, httr::add_headers(Authorization = paste("Bearer", key), `X-API-Key` = key), httr::timeout(15)), error = function(e) e)
      if (inherits(r, "error")) return(done(FALSE, paste("Connection error:", conditionMessage(r))))
      av_save_setting("av_omni_url", url); av_save_setting("av_omni_key", key); st$omni_key <- key
      s <- httr::status_code(r)
      if (s %in% c(401, 403)) return(done(FALSE, sprintf("❌ The server answered but rejected the API key (HTTP %d)", s)))
      done(TRUE, sprintf("✓ Connected to Omniverse (server answered HTTP %d)", s))
    })
    output$conn <- renderUI({
      if (isTRUE(st$omni_connected)) tagList(av_status("ok", st$omni_message, "\nReady to create scenarios"),
                                             av_kv(list(URL = st$omni_url, Status = "Online", "Connected At" = st$omni_at)))
      else if (identical(st$omni_message, "Not connected")) av_status("info", "Not connected\nEnter server details and click Connect")
      else av_status("error", st$omni_message)
    })
    output$route_hint <- renderUI(p(class = "text-muted", if (is.null(st$route)) "No route yet - calculate one in Route Optimizer."
                                     else sprintf("Route: %s -> %s (%s)", st$route$origin, st$route$destination, av_km(st$route$distance_km))))
    create <- function(traffic, weather) {
      r <- st$route
      if (is.null(r)) { showNotification("Please calculate a route in Route Optimizer first", type = "error"); return(NULL) }
      av_add_scenario(st, r, traffic, weather)
    }
    observeEvent(input$create, { s <- create(input$traffic, input$weather); if (!is.null(s)) showNotification(paste("Scenario created:", s$scenario_id), type = "message") })
    observeEvent(input$create_all, {
      n <- 0; for (t in names(AV_TRAFFIC)) { if (is.null(create(t, input$weather))) return(); n <- n + 1 }
      showNotification(sprintf("%d scenarios created for %s weather", n, AV_WEATHER[[input$weather]]), type = "message")
    })
    last <- reactive(st$scenarios[[st$last %||% ""]])
    output$last <- renderUI({
      s <- last()
      if (is.null(s)) return(p("No scenario created yet"))
      p0 <- av_sc_points(s)
      tagList(av_kv(list("Scenario ID" = s$scenario_id, Route = paste(s$origin_city, "→", s$destination_city), Traffic = s$traffic,
                         Weather = s$weather, Distance = av_km(s$distance_km), Created = s$created_at)),
              p(tags$b("AV Readiness: "), av_chip(av_readiness(p0), p0)))
    })
    output$usd <- downloadHandler(
      filename = function() paste0(last()$scenario_id %||% "scenario", ".usda"),
      content = function(file) { s <- last(); if (is.null(s)) stop("No scenario yet"); writeLines(av_usda(s), file, useBytes = TRUE) },
      contentType = "text/plain")
    observeEvent(input$goto_sc, nav_goto(session, "av_scenarios"))
    output$status_text <- renderUI(av_mono(paste0(
      "OMNIVERSE CONNECTION STATUS\n", AV_RULE, "\n\nConnection: ", if (isTRUE(st$omni_connected)) "✓ CONNECTED" else "✗ DISCONNECTED",
      "\nServer: ", trimws(input$url %||% ""), "\nStatus Message: ", st$omni_message, "\n\n",
      if (isTRUE(st$omni_connected)) "Available Features:\n  • Create AV Scenarios\n  • Configure Traffic Conditions\n  • Configure Weather Conditions\n  • Generate Quality Scores\n  • Export scenarios as USD (.usda) for Omniverse\n\n"
      else "Not connected. Scenarios can still be created and exported; connect to confirm the server is reachable.\n\n",
      "Scenario Conditions:\n  • Traffic: ", input$traffic, "\n  • Weather: ", input$weather, "\n  • Scenarios created: ", length(st$scenarios), "\n")))
  })
}
