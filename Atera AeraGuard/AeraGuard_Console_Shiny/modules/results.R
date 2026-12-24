# modules/results.R -- M4 > Results
# The test partner's independent results, entered from their report, beside
# our own self-verification numbers (M3).

results_ui <- function(id) {
  ns <- NS(id)
  tagList(data_note("Enter the figures from the independent test report as they come. Our M3 numbers come from Metrics (computed now, on this console's records)."),
    uiOutput(ns("rnote")),
    fluidRow(column(5, section_box("Independent results", icon_name = "edit", uiOutput(ns("inputs")), actionButton(ns("save"), "Save", class = "btn-primary"),
                                   actionButton(ns("rsim"), "Fill with simulated results", icon = icon("magic")))),
             column(7, section_box("Side by side", icon_name = "balance-scale", DTOutput(ns("compare"))))))
}

results_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub; ns <- session$ns
    output$inputs <- renderUI(tagList(lapply(names(TRIAL_RESULT_FIELDS), function(k)
      numericInput(ns(paste0("r_", k)), TRIAL_RESULT_FIELDS[[k]], value = as.numeric(isolate(am$trial_results[[k]]) %||% NA)))))
    observeEvent(input$rsim, { r <- sim_independent_results(); am$save_trial_results(r)
      for (k in names(TRIAL_RESULT_FIELDS)) updateNumericInput(session, paste0("r_", k), value = r[[k]]); audit_log("results_sim", "independent results", "simulated") })
    output$rnote <- renderUI({ r <- am$trial_results; if (!length(r) || identical(r$source, SIM_SOURCE)) hw_note("hw_trials") else hw_note("hw_trials", live = TRUE) })
    observeEvent(input$save, {
      r <- list(); for (k in names(TRIAL_RESULT_FIELDS)) { v <- input[[paste0("r_", k)]]; if (!is.null(v) && !is.na(v)) r[[k]] <- v }
      am$save_trial_results(r); showNotification("Results saved")
    })
    output$compare <- renderDT({
      m <- compute_metrics(hub$site, hub$history, hub$truth(), hub$alerts); r <- am$trial_results
      ours <- c(pd_overall = if (is.na(m$pd_overall)) NA else round(100 * m$pd_overall), false_alarms_h = round(m$false_per_hour, 1),
                median_alert_s = round(m$median_latency, 2), two_drone = NA, install_h = NA, uptime = NA)
      datatable(data.frame(Measure = unname(TRIAL_RESULT_FIELDS), `Self-verification (M3)` = unname(ours[names(TRIAL_RESULT_FIELDS)]),
                           `Independent (M4)` = vapply(names(TRIAL_RESULT_FIELDS), function(k) as.numeric(r[[k]] %||% NA), 0), check.names = FALSE),
                rownames = FALSE, options = list(dom = "t"))
    })
  })
}
