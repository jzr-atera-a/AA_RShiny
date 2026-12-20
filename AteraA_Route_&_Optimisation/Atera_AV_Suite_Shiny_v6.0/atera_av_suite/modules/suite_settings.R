# modules/suite_settings.R
# Server addresses for this session, with live connection checks, plus the
# Python / optional-package status that used to sit on the v5.2 home page.

suite_settings_ui <- function(id) {
  ns <- NS(id)
  fluidRow(
    box(title = "Addresses", status = "primary", solidHeader = TRUE, width = 6,
        textInput(ns("isaac"), "Isaac Sim Flask API", ""),
        textInput(ns("quest"), "Quest server (Atera mobile app)", ""),
        textInput(ns("osrm"), "OSRM routing", ""),
        textInput(ns("nominatim"), "Nominatim geocoding", ""),
        textInput(ns("overpass"), "Overpass (OSM charging points)", ""),
        actionButton(ns("apply"), "Apply for this session", icon = icon("check"), class = "btn-primary"),
        actionButton(ns("check"), "Check connections", icon = icon("heartbeat")),
        div(class = "suite-note", "Defaults come from config/suite_config.yml and ATERA_* environment variables.")),
    column(width = 6,
      box(title = "Connections", status = "primary", solidHeader = TRUE, width = NULL, uiOutput(ns("checks"))),
      box(title = "Server environment", status = "primary", solidHeader = TRUE, width = NULL, uiOutput(ns("env"))))
  )
}

suite_settings_server <- function(id, api_manager = NULL) {
  moduleServer(id, function(input, output, session) {
    fields <- c(isaac = "isaac_flask_url", quest = "quest_server_url", osrm = "osrm_url",
                nominatim = "nominatim_url", overpass = "overpass_url")
    observe({
      cfg <- api_manager$settings
      for (f in names(fields)) updateTextInput(session, f, value = cfg[[fields[[f]]]])
    })

    observeEvent(input$apply, {
      cfg <- api_manager$settings
      for (f in names(fields)) {
        v <- sub("/+$", "", trimws(input[[f]]))
        if (nzchar(v)) cfg[[fields[[f]]]] <- v
      }
      api_manager$settings <- cfg
      showNotification("Settings applied for this session", type = "message")
    })

    check_one <- function(label, url, path, verify = TRUE) {
      t0 <- Sys.time()
      r <- tryCatch(httr::GET(paste0(url, path), httr::timeout(5),
                              if (!verify) httr::config(ssl_verifypeer = FALSE, ssl_verifyhost = FALSE)),
                    error = function(e) e)
      ms <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")) * 1000)
      if (inherits(r, "error")) return(list(label = label, ok = FALSE, msg = conditionMessage(r)))
      list(label = label, ok = httr::status_code(r) < 500, msg = sprintf("HTTP %d in %d ms", httr::status_code(r), ms))
    }

    results <- eventReactive(input$check, {
      cfg <- api_manager$settings
      withProgress(message = "Checking", {
        list(check_one("Isaac Sim Flask", cfg$isaac_flask_url, "/status"),
             check_one("Quest server", cfg$quest_server_url, "/scenario", verify = FALSE),
             check_one("OSRM", cfg$osrm_url, "/route/v1/driving/0.1218,52.2053;0.1300,52.2100?overview=false"),
             check_one("Nominatim", cfg$nominatim_url, "/status"))
      })
    })

    output$checks <- renderUI({
      r <- tryCatch(results(), error = function(e) NULL)
      if (is.null(r)) return(p(class = "text-muted", "Press Check connections."))
      tags$table(class = "table table-condensed",
                 lapply(r, function(x) tags$tr(tags$td(x$label),
                                               tags$td(status_pill(if (x$ok) "Reachable" else "Unreachable", if (x$ok) "ok" else "error")),
                                               tags$td(class = "text-muted", x$msg))))
    })

    output$env <- renderUI({
      pk <- optional_available
      tagList(
        tags$table(class = "table table-condensed",
                   lapply(names(pk), function(n) tags$tr(tags$td(code(n)),
                                                         tags$td(status_pill(if (pk[[n]]) "Installed" else "Missing", if (pk[[n]]) "ok" else "idle"))))),
        p(class = "text-muted", "Missing packages only disable the features that need them: dodgr/osmdata/sf for the Road Network tab, bigrquery for BigQuery charging data, reticulate for the Python CAV tools."),
        p("Scenario store: ", code(scenario_store_dir())))
    })
  })
}
