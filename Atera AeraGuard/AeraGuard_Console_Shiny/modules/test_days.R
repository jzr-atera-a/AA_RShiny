# modules/test_days.R -- M4 > Test days
# Log of the test partner's runs: time, run, weather, issue, action, who.

test_days_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("tnote")), section_box("New entry", icon_name = "pen",
      fluidRow(column(3, textInput(ns("run"), "Run")), column(3, textInput(ns("weather"), "Weather")),
               column(3, textInput(ns("issue"), "Issue")), column(3, textInput(ns("action"), "Action"))),
      actionButton(ns("add"), "Add entry", class = "btn-primary", icon = icon("plus"))),
    section_box("Log", icon_name = "calendar-day", DTOutput(ns("table")),
      downloadButton(ns("csv"), "Download CSV"), actionButton(ns("delete"), "Delete selected"),
      actionButton(ns("tsim"), "Add simulated trial days", icon = icon("magic")), actionButton(ns("tclear"), "Delete simulated entries")))
}

test_days_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    df <- reactive({ t <- am$test_days; if (length(t) == 0) return(data.frame())
      data.frame(Time = vapply(t, `[[`, "", "time"), Run = vapply(t, `[[`, "", "run"), Weather = vapply(t, `[[`, "", "weather"),
                 Issue = vapply(t, `[[`, "", "issue"), Action = vapply(t, `[[`, "", "action"), By = vapply(t, `[[`, "", "by"), stringsAsFactors = FALSE) })
    observeEvent(input$add, {
      t <- am$test_days
      t[[length(t) + 1]] <- list(id = paste0("TD", length(t) + 1), time = format(Sys.time(), "%Y-%m-%d %H:%M"), run = input$run, weather = input$weather,
                                 issue = input$issue, action = input$action, by = am$who())
      am$save_test_days(t); for (f in c("run", "issue", "action")) updateTextInput(session, f, value = "")
    })
    output$table <- renderDT({ d <- df(); req(nrow(d) > 0); datatable(d[rev(seq_len(nrow(d))), ], rownames = FALSE, selection = "multiple", options = list(dom = "tp", pageLength = 20)) })
    observeEvent(input$delete, { t <- am$test_days; sel <- rev(seq_along(t))[input$table_rows_selected]; if (length(sel)) am$save_test_days(t[-sel]) })
    observeEvent(input$tsim, { t <- am$test_days; t <- c(Filter(function(x) !identical(x$by, SIM_SOURCE), t), sim_test_days()); am$save_test_days(t)
      audit_log("test_days_sim", length(t), "simulated entries") })
    observeEvent(input$tclear, am$save_test_days(Filter(function(x) !identical(x$by, SIM_SOURCE), am$test_days)))
    output$tnote <- renderUI({ t <- am$test_days; sim <- any(vapply(t, function(x) identical(x$by, SIM_SOURCE), TRUE))
      if (sim || !length(t)) hw_note("hw_trials") else hw_note("hw_trials", live = TRUE) })
    output$csv <- downloadHandler(filename = function() "AeraGuard_test_days.csv", content = function(f) utils::write.csv(df(), f, row.names = FALSE))
  })
}
