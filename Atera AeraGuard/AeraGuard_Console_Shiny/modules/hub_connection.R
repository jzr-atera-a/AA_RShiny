# modules/hub_connection.R -- Connections > Hub
# Demo hub or the real hub's live feed (WSS, X-Atera-Token, same as the
# phones), the site, the feed level (auto or fixed 1..8) and the person name
# recorded on acknowledgements. Changes apply to the running console.

hub_connection_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("status")),
    fluidRow(
      column(6, section_box("Link", icon_name = "server",
        checkboxInput(ns("demo"), "Demo hub (simulated drones and birds, no hardware)"),
        textInput(ns("url"), "Hub live feed URL", width = "100%"), passwordInput(ns("token"), "Hub token (X-Atera-Token)", width = "100%"),
        selectInput(ns("site"), "Site", setNames(vapply(SITES, `[[`, "", "id"), vapply(SITES, `[[`, "", "label"))),
        textInput(ns("person"), "Your name (recorded on acknowledgements and ticks)"),
        actionButton(ns("apply"), "Apply and reconnect", class = "btn-primary", icon = icon("plug")),
        uiOutput(ns("ws_note")))),
      column(6, section_box("Feed level", icon_name = "tachometer-alt",
        p("Auto picks the interval from activity: 0.2 s with a track at the wall, up to 5 s when idle. Alerts and acknowledgements are always sent at once."),
        selectInput(ns("level"), NULL, c("Auto" = "auto", setNames(as.character(1:8), sprintf("Level %d: every %.1f s", 1:8, LIVE_INTERVALS)))),
        actionButton(ns("set_level"), "Set level"),
        DTOutput(ns("levels"))))))
}

hub_connection_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    observe({
      c0 <- am$cfg
      updateCheckboxInput(session, "demo", value = isTRUE(c0$demo_mode)); updateTextInput(session, "url", value = c0$hub_url)
      updateTextInput(session, "token", value = c0$hub_token); updateSelectInput(session, "site", selected = c0$site_id)
      updateTextInput(session, "person", value = c0$person_name)
    })
    output$status <- renderUI({ hub_tick(am); kpi_row(kpi_card("Mode", if (hub$mode == "demo") "Demo" else "Live", hub$link_message, "server", if (hub$link == "up") "ok" else "error"),
      kpi_card("Link", hub$link, NULL, "plug", if (hub$link == "up") "ok" else "warn"), kpi_card("Level", hub$level, sprintf("every %.1f s", interval_for_level(hub$level)), "tachometer-alt", "brand")) })
    output$ws_note <- renderUI(if (!requireNamespace("websocket", quietly = TRUE)) data_note("The 'websocket' package is not installed, so the console can only run the demo hub: install.packages('websocket').", warn = TRUE))
    observeEvent(input$apply, {
      c0 <- am$cfg
      c0$demo_mode <- isTRUE(input$demo); c0$hub_url <- trimws(input$url); c0$hub_token <- trimws(input$token)
      c0$site_id <- input$site; c0$person_name <- trimws(input$person)
      am$cfg <- c0
      for (k in c("demo_mode", "hub_url", "hub_token", "site_id", "person_name")) hub$settings[[k]] <- c0[[k]]
      am$reload_site(c0$site_id); showNotification("Hub settings applied")
    })
    observeEvent(input$set_level, hub$set_fixed_level(if (input$level == "auto") NULL else as.integer(input$level)))
    output$levels <- renderDT(datatable(data.frame(Level = 1:8, Interval = sprintf("%.1f s", LIVE_INTERVALS), When = LEVEL_REASONS), rownames = FALSE, options = list(dom = "t")))
  })
}
