# modules/Model Lab/model_lab/server.R

model_lab_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    pw <- reactive(as.numeric(input$pred_week %||% -12))

    cohort <- reactive({
      clean_rules(simulate_cohort(
        n = input$n_cohort %||% 80,
        seed = 2026,
        retention_to_outcome = input$retention %||% 0.75))
    })

    analysis <- reactive(build_analysis_table(cohort(), pw()))
    model <- reactive(fit_risk_model(analysis(), n_boot = input$n_boot %||% 120))

    # ── Headline ───────────────────────────────────────────────────────────
    output$headline <- renderUI({
      m <- model()
      if (is.null(m)) {
        return(div(style = "text-align:center; color:#9A5F12; font-size:13px;",
                   icon("triangle-exclamation"),
                   " Too few women reached the outcome window at these settings to fit ",
                   "anything. That is itself the point: raise the cohort or the retention."))
      }
      fluidRow(
        column(3, div(style = "text-align:center;",
          div(class = "stat-number", style = "color:#2E6F66;", m$n),
          div(class = "stat-label", "Women in the analysis"))),
        column(3, div(style = "text-align:center;",
          div(class = "stat-number",
              style = paste0("color:", if (m$events >= 100) "#276B55" else "#B23B22", ";"),
              m$events),
          div(class = "stat-label", "Outcome events, floor is 100"))),
        column(3, div(style = "text-align:center;",
          div(class = "stat-number", style = "color:#9A5F12;",
              sprintf("%.3f", m$auc_apparent)),
          div(class = "stat-label", "Apparent AUC, optimistic"))),
        column(3, div(style = "text-align:center;",
          div(class = "stat-number", style = "color:#276B55;",
              sprintf("%.3f", m$auc_corrected)),
          div(class = "stat-label", "Bootstrap-corrected AUC")))
      )
    })

    output$model_verdict <- renderUI({
      m <- model()
      if (is.null(m)) return(NULL)
      gap <- m$auc_apparent - m$auc_corrected
      bad_epv <- m$epv < 10
      col <- if (m$events >= 100 && !bad_epv) "#276B55" else "#C4452C"
      div(class = "verdict-panel", style = paste0("border-left-color:", col, ";"),
        fluidRow(
          column(3, kpi_tile(sprintf("%.3f", gap), "Optimism",
                             if (gap > 0.05) "#B23B22" else "#276B55",
                             "apparent minus corrected")),
          column(3, kpi_tile(sprintf("%.1f", m$epv), "Events per variable",
                             if (bad_epv) "#B23B22" else "#276B55", "needs about 10")),
          column(3, kpi_tile(length(m$predictors), "Predictors in the model")),
          column(3, kpi_tile(m$n_boot_used, "Bootstraps that converged"))
        ),
        p(style = "font-size:13px; color:#22403E; margin:10px 4px 0 4px;",
          sprintf(paste0("At %d women analysed with %d outcome events, the model scores %.3f ",
                         "on its own data and %.3f once its optimism is removed, a gap of %.3f. "),
                  m$n, m$events, m$auc_apparent, m$auc_corrected, gap),
          if (bad_epv)
            sprintf(paste0("Events per variable is %.1f against a rule of thumb of ten, so the ",
                           "coefficients are unstable and the corrected figure is itself ",
                           "uncertain. Nothing from a fit this size should be reported as a ",
                           "performance estimate."), m$epv)
          else
            "Events per variable is in a workable range, so the corrected figure is worth reading."))
    })

    # ── ROC and calibration ────────────────────────────────────────────────
    output$roc_plot <- plotly::renderPlotly({
      m <- model()
      if (is.null(m)) return(empty_plot("Not enough data to fit"))
      plotly::plot_ly() %>%
        plotly::add_trace(x = m$roc$fpr, y = m$roc$tpr, type = "scatter",
                          mode = "lines", fill = "tozeroy",
                          fillcolor = "rgba(238,113,89,0.14)",
                          line = list(color = "#EE7159", width = 3, shape = "hv"),
                          name = sprintf("Apparent, AUC %.3f", m$auc_apparent),
                          hovertemplate = "FPR %{x:.2f}<br>TPR %{y:.2f}<extra></extra>") %>%
        plotly::add_segments(x = 0, xend = 1, y = 0, yend = 1,
                             line = list(color = "#B23B22", width = 1.5, dash = "dash"),
                             name = "Chance") %>%
        plotly::add_annotations(x = 0.97, y = 0.08, xref = "x", yref = "y",
                                text = sprintf("corrected %.3f", m$auc_corrected),
                                showarrow = FALSE, xanchor = "right",
                                font = list(color = "#276B55", size = 12)) %>%
        apply_plotly_theme(x_title = "False positive rate", y_title = "True positive rate",
                           x_range = c(0, 1), y_range = c(0, 1.02))
    })

    output$calib_plot <- plotly::renderPlotly({
      m <- model()
      if (is.null(m) || is.null(m$calibration)) return(empty_plot("Too few groups to calibrate"))
      cal <- m$calibration
      plotly::plot_ly() %>%
        plotly::add_trace(x = cal$predicted, y = cal$observed, type = "scatter",
                          mode = "markers+lines",
                          marker = list(size = 11, color = "#9A5F12",
                                        line = list(color = "#fff", width = 1)),
                          line = list(color = "rgba(181,114,26,0.5)", width = 2),
                          name = "Observed",
                          hovertext = paste0("n = ", cal$n,
                                             "<br>predicted ", sprintf("%.3f", cal$predicted),
                                             "<br>observed ", sprintf("%.3f", cal$observed)),
                          hoverinfo = "text") %>%
        plotly::add_segments(x = 0, xend = 1, y = 0, yend = 1,
                             line = list(color = "#276B55", width = 1.5, dash = "dash"),
                             name = "Perfect calibration") %>%
        apply_plotly_theme(x_title = "Mean predicted risk", y_title = "Observed proportion",
                           x_range = c(0, 1), y_range = c(0, 1))
    })

    output$calib_note <- renderUI({
      m <- model()
      if (is.null(m) || is.null(m$calibration)) return(NULL)
      cal <- m$calibration
      empty <- sum(cal$observed == 0)
      spread <- range(m$pred)
      div(class = "mint-card", style = "margin-top:8px;",
        p(style = "font-size:12px; margin-bottom:0;",
          sprintf("Predictions run from %.2g to %.2g, and %d of %d groups contain no events ",
                  spread[1], spread[2], empty, nrow(cal)),
          "at all. ",
          if (empty >= nrow(cal) - 1)
            tags$span(style = "color:#B23B22;",
              "That is separation, not calibration: the model has effectively memorised which ",
              "women had the outcome.")
          else "Groups with no events cannot inform the calibration slope."))
    })

    output$coef_table <- DT::renderDT({
      m <- model()
      if (is.null(m)) return(NULL)
      s <- summary(m$fit)$coefficients
      df <- data.frame(
        Term = rownames(s),
        Estimate = round(s[, 1], 3),
        `Std. error` = round(s[, 2], 3),
        `z value` = round(s[, 3], 2),
        `p value` = signif(s[, 4], 3),
        check.names = FALSE, stringsAsFactors = FALSE)
      df$Flag <- ifelse(abs(df$Estimate) > 10 | df[["Std. error"]] > 10,
                        "unstable", "")
      DT::datatable(df, rownames = FALSE, class = "compact stripe",
                    options = list(pageLength = 10, dom = "tip", scrollX = TRUE)) %>%
        DT::formatStyle(columns = names(df), color = "#22403E",
                        backgroundColor = "transparent") %>%
        DT::formatStyle("Flag", color = DT::styleEqual("unstable", "#B23B22"))
    })

    # ── Leakage ────────────────────────────────────────────────────────────
    leak <- reactive(leakage_demo(cohort(), pw(), n_boot = min(120, input$n_boot %||% 120)))

    output$leak_panel <- renderUI({
      l <- leak()
      if (is.null(l)) return(div(style = "color:#9A5F12;",
                                 "Not enough data at these settings to run the comparison."))
      div(class = "verdict-panel", style = "border-left-color:#C4452C;",
        fluidRow(
          column(3, kpi_tile(sprintf("%.3f", l$clean$auc_apparent), "Clean, apparent", "#276B55")),
          column(3, kpi_tile(sprintf("%.3f", l$leaky$auc_apparent), "Leaky, apparent", "#B23B22")),
          column(3, kpi_tile(sprintf("%+.3f", l$inflation), "Inflation", "#9A5F12")),
          column(3, kpi_tile(sprintf("%+.3f", l$inflation_corrected), "Inflation, corrected",
                             "#9A5F12"))
        ))
    })

    output$leak_plot <- plotly::renderPlotly({
      l <- leak()
      if (is.null(l)) return(empty_plot())
      plotly::plot_ly() %>%
        plotly::add_trace(x = l$clean$roc$fpr, y = l$clean$roc$tpr, type = "scatter",
                          mode = "lines", line = list(color = "#276B55", width = 3, shape = "hv"),
                          name = sprintf("Clean  %.3f", l$clean$auc_apparent)) %>%
        plotly::add_trace(x = l$leaky$roc$fpr, y = l$leaky$roc$tpr, type = "scatter",
                          mode = "lines", line = list(color = "#C4452C", width = 3, shape = "hv"),
                          name = sprintf("Leaky  %.3f", l$leaky$auc_apparent)) %>%
        plotly::add_segments(x = 0, xend = 1, y = 0, yend = 1,
                             line = list(color = "rgba(34,64,62,0.3)", width = 1.2,
                                         dash = "dash"), showlegend = FALSE) %>%
        apply_plotly_theme(x_title = "False positive rate", y_title = "True positive rate",
                           x_range = c(0, 1), y_range = c(0, 1.02))
    })

    output$leak_explain <- renderUI({
      l <- leak()
      if (is.null(l)) return(NULL)
      modest <- abs(l$inflation) < 0.05
      tagList(
        div(class = "blocker-note",
          tags$strong("Both models look fine from the inside. "),
          "Nothing in the leaky model's own output says it is wrong. It has a plausible ROC ",
          "curve, sensible coefficients and a better AUC than the clean one. The error is ",
          "invisible until the model meets women whose later score has not been taken yet, ",
          "and by then it is in use."),
        if (modest)
          div(class = "mint-card",
            tags$h5(style = "color:#22403E; margin-top:0;", "Why the gap here is small"),
            p(style = "font-size:12px; margin-bottom:0;",
              sprintf("The inflation is only %+.3f, because the relationship written into this ",
                      l$inflation),
              "simulation is already strong and the apparent AUC is near its ceiling. On real ",
              "data, where the true signal is weaker, the same leak produces a larger gap. The ",
              "size of the number here is a property of the simulation; the fact that the leak ",
              "is undetectable from the model's output is not."))
        else
          div(class = "mint-card",
            tags$h5(style = "color:#22403E; margin-top:0;", "What this would cost"),
            p(style = "font-size:12px; margin-bottom:0;",
              sprintf("An inflation of %+.3f is the difference between a model that looks ",
                      l$inflation),
              "publishable and one that does not. It would survive internal review and fail in ",
              "deployment.")),
        div(class = "mint-card",
          tags$h5(style = "color:#22403E; margin-top:0;", "The guard"),
          p(style = "font-size:12px; margin-bottom:0;",
            "Fix the prediction time in writing before any model is fitted, and record which ",
            "measurements were admitted. The Measurement Spine screen lists the exclusions for ",
            "each candidate prediction time."))
      )
    })

    # ── Sample-size sweep ──────────────────────────────────────────────────
    sweep <- eventReactive(input$run_sweep, {
      sample_size_sweep(sizes = c(80, 150, 300, 600, 1000),
                        retention = input$sweep_ret %||% 0.75,
                        prediction_week = pw(),
                        n_boot = input$sweep_boot %||% 60)
    }, ignoreNULL = FALSE)

    output$sweep_plot <- plotly::renderPlotly({
      sw <- sweep()
      if (is.null(sw) || all(is.na(sw$auc_apparent))) return(empty_plot("Press Run the sweep"))
      plotly::plot_ly() %>%
        plotly::add_trace(x = sw$n_recruited, y = sw$auc_apparent, type = "scatter",
                          mode = "lines+markers",
                          line = list(color = "#9A5F12", width = 3),
                          marker = list(size = 9, color = "#9A5F12"),
                          name = "Apparent",
                          hovertemplate = "%{x} recruited<br>Apparent %{y:.3f}<extra></extra>") %>%
        plotly::add_trace(x = sw$n_recruited, y = sw$auc_corrected, type = "scatter",
                          mode = "lines+markers",
                          line = list(color = "#276B55", width = 3),
                          marker = list(size = 9, color = "#276B55"),
                          name = "Corrected",
                          hovertemplate = "%{x} recruited<br>Corrected %{y:.3f}<extra></extra>") %>%
        plotly::add_trace(x = ProgrammeFacts_confirmed(), y = max(sw$auc_apparent, na.rm = TRUE),
                          type = "scatter", mode = "markers+text",
                          marker = list(size = 1, color = "rgba(0,0,0,0)"),
                          text = "confirmed cohort", textposition = "top center",
                          textfont = list(color = "#2E6F66", size = 10),
                          showlegend = FALSE, hoverinfo = "skip") %>%
        apply_plotly_theme(x_title = "Women recruited", y_title = "AUC",
                           y_range = c(0.5, 1.02)) %>%
        plotly::layout(shapes = list(list(type = "line", x0 = ProgrammeFacts_confirmed(),
                                          x1 = ProgrammeFacts_confirmed(),
                                          y0 = 0.5, y1 = 1.02,
                                          line = list(color = "#2E6F66", width = 1.5,
                                                      dash = "dot"))))
    })

    output$epv_plot <- plotly::renderPlotly({
      sw <- sweep()
      if (is.null(sw) || all(is.na(sw$epv))) return(empty_plot("Press Run the sweep"))
      plotly::plot_ly(x = sw$n_recruited, y = sw$epv, type = "bar",
                      marker = list(color = ifelse(sw$epv >= 10, "#276B55", "#C4452C")),
                      text = sprintf("%.1f", sw$epv), textposition = "outside",
                      textfont = list(color = "#22403E", size = 10),
                      hovertemplate = "%{x} recruited<br>EPV %{y:.1f}<extra></extra>") %>%
        plotly::add_segments(x = min(sw$n_recruited), xend = max(sw$n_recruited),
                             y = 10, yend = 10,
                             line = list(color = "#9A5F12", width = 1.5, dash = "dash"),
                             name = "Rule of thumb") %>%
        apply_plotly_theme(x_title = "Women recruited", y_title = "Events per variable",
                           legend = FALSE)
    })

    output$sweep_table <- renderUI({
      sw <- sweep()
      if (is.null(sw)) return(NULL)
      df <- data.frame(
        Recruited = sw$n_recruited,
        Analysed = sw$n_analysed,
        Events = sw$events,
        EPV = sprintf("%.1f", sw$epv),
        Apparent = sprintf("%.3f", sw$auc_apparent),
        Corrected = sprintf("%.3f", sw$auc_corrected),
        Optimism = sprintf("%.3f", sw$optimism),
        Floor = ifelse(sw$meets_validation_floor, "have", "missing"),
        stringsAsFactors = FALSE)
      simple_table(df, headers = c("Recruited", "Analysed", "Events", "EPV",
                                   "Apparent AUC", "Corrected AUC", "Optimism",
                                   "100-event floor"),
                   status_col = "Floor")
    })

    # ── Trajectory recovery ────────────────────────────────────────────────
    ari_sweep <- reactive(class_recovery_sweep(c(80, 200, 400, 800),
                                               retention = input$retention %||% 0.75))

    output$ari_plot <- plotly::renderPlotly({
      cr <- ari_sweep()
      plotly::plot_ly(x = cr$n_recruited, y = cr$ari, type = "scatter",
                      mode = "lines+markers",
                      line = list(color = "#D96A28", width = 3),
                      marker = list(size = 10, color = "#D96A28"),
                      name = "Adjusted Rand index",
                      hovertext = paste0(cr$n_recruited, " recruited<br>",
                                         cr$n_with_shape, " with a usable series<br>ARI ",
                                         sprintf("%.3f", cr$ari), "<br>",
                                         vapply(cr$ari, ari_verdict, character(1))),
                      hoverinfo = "text") %>%
        plotly::add_segments(x = min(cr$n_recruited), xend = max(cr$n_recruited),
                             y = 0.5, yend = 0.5,
                             line = list(color = "#9A5F12", width = 1.5, dash = "dash"),
                             name = "Usable for description") %>%
        apply_plotly_theme(x_title = "Women recruited", y_title = "Adjusted Rand index",
                           y_range = c(0, 1))
    })

    output$ari_table <- renderUI({
      cr <- ari_sweep()
      df <- data.frame(
        Recruited = cr$n_recruited,
        Series = cr$n_with_shape,
        ARI = sprintf("%.3f", cr$ari),
        Verdict = vapply(cr$ari, ari_verdict, character(1)),
        stringsAsFactors = FALSE)
      simple_table(df, headers = c("Recruited", "With a usable series", "ARI",
                                   "How to read it"))
    })

    output$centres_plot <- plotly::renderPlotly({
      r <- recover_classes(cohort())
      if (is.null(r)) return(empty_plot("Too few series to cluster"))
      p <- plotly::plot_ly()
      cols <- grDevices::colorRampPalette(c("#276B55", "#EE7159", "#9A5F12", "#C4452C"))(nrow(r$centres))
      for (i in seq_len(nrow(r$centres))) {
        p <- p %>% plotly::add_trace(
          x = r$weeks, y = as.numeric(r$centres[i, ]), type = "scatter",
          mode = "lines+markers", line = list(color = cols[i], width = 3),
          marker = list(size = 6, color = cols[i]),
          name = paste0("Cluster ", i),
          hovertemplate = paste0("Cluster ", i, "<br>Week %{x}: %{y:.1f}<extra></extra>"))
      }
      p %>% apply_plotly_theme(x_title = "Weeks relative to birth",
                               y_title = "Mean PHQ-9 total")
    })

    # ── Exports ────────────────────────────────────────────────────────────
    # A header row on every simulated file, because a CSV separated from this
    # app has no banner to warn whoever opens it.
    sim_header <- paste0("# SIMULATED DATA - fabricated for pipeline testing. ",
                         "No figure here describes Matresa users. Generated ",
                         format(Sys.time(), "%Y-%m-%d %H:%M"), ".")

    # write.csv has no append argument, so a simulated file is written through a
    # connection in two steps: the warning line, then the data.
    dl_csv <- function(obj_fn, fname, simulated) {
      downloadHandler(
        filename = function() fname,
        content = function(file) {
          con <- file(file, open = "wt")
          on.exit(close(con), add = TRUE)
          if (simulated) writeLines(sim_header, con)
          utils::write.csv(obj_fn(), con, row.names = FALSE)
        })
    }

    output$dl_issues  <- dl_csv(function() REDACTION_ISSUES, "matresa_redaction_issues.csv", FALSE)
    output$dl_risks   <- dl_csv(function() REDACTION_RISKS, "matresa_redaction_risks.csv", FALSE)
    output$dl_plan    <- dl_csv(function() REDACTION_SCHEDULE, "matresa_route_plan.csv", FALSE)
    output$dl_gantt   <- dl_csv(function() REDACTION_GANTT, "matresa_gantt.csv", FALSE)
    output$dl_raci    <- dl_csv(function() {
      m <- as.data.frame(RACI_MATRIX, stringsAsFactors = FALSE)
      cbind(Task = rownames(RACI_MATRIX), m)
    }, "matresa_raci.csv", FALSE)
    output$dl_workstreams <- dl_csv(function() WORKSTREAMS, "matresa_workstreams.csv", FALSE)
    output$dl_framework <- dl_csv(function() FRAMEWORK_ASSESSMENT,
                                  "matresa_framework_assessment.csv", FALSE)
    output$dl_findings <- dl_csv(function() EXTRACT02_FINDINGS,
                                 "matresa_extract_findings.csv", FALSE)

    output$dl_women   <- dl_csv(function() cohort()$women, "simulated_women.csv", TRUE)
    output$dl_visits  <- dl_csv(function() cohort()$visits, "simulated_visits.csv", TRUE)
    output$dl_analysis <- dl_csv(function() analysis(), "simulated_analysis_table.csv", TRUE)
    output$dl_sweep   <- dl_csv(function() sweep(), "simulated_sample_size_sweep.csv", TRUE)

    output$export_content <- renderUI({
      items <- list(
        c("dl_issues", "Issue log (I1-I12)"),
        c("dl_risks", "Risk matrix (R1-R10)"),
        c("dl_plan", "Route plan, step by step"),
        c("dl_gantt", "Gantt rows with dates"),
        c("dl_raci", "RACI grid"),
        c("dl_workstreams", "Programme workstreams"),
        c("dl_framework", "Framework assessment"),
        c("dl_findings", "Extract findings")
      )
      div(lapply(items, function(it)
        div(style = "margin-bottom:7px;",
            downloadButton(ns(it[1]), it[2], class = "btn-ghost", style = "width:100%;"))))
    })

    output$export_sim <- renderUI({
      items <- list(
        c("dl_women", "Simulated women, one row each"),
        c("dl_visits", "Simulated visits, one row per measurement"),
        c("dl_analysis", "Analysis table at the current prediction time"),
        c("dl_sweep", "Sample-size sweep results")
      )
      div(lapply(items, function(it)
        div(style = "margin-bottom:7px;",
            downloadButton(ns(it[1]), it[2], class = "btn-ghost", style = "width:100%;"))))
    })

    run_record_text <- reactive({
      m <- model()
      paste(c(
        "MATRESA MATERNAL HEALTH INTELLIGENCE - RUN RECORD",
        paste("generated:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
        "",
        "SIMULATED COHORT",
        paste("  n recruited      :", input$n_cohort %||% 80),
        paste("  cohort seed      :", 2026),
        paste("  retention assumed:", input$retention %||% 0.75),
        paste("  prediction week  :", pw()),
        "",
        "MODEL",
        if (is.null(m)) "  not fitted at these settings" else
          paste(c(
            paste("  women analysed   :", m$n),
            paste("  outcome events   :", m$events),
            paste("  predictors       :", paste(m$predictors, collapse = ", ")),
            paste("  events/variable  :", sprintf("%.2f", m$epv)),
            paste("  apparent AUC     :", sprintf("%.4f", m$auc_apparent)),
            paste("  optimism         :", sprintf("%.4f", m$optimism)),
            paste("  corrected AUC    :", sprintf("%.4f", m$auc_corrected)),
            paste("  bootstraps used  :", m$n_boot_used)), collapse = "\n"),
        "",
        "ENVIRONMENT",
        paste("  R                :", R.version.string),
        paste("  shiny            :", as.character(utils::packageVersion("shiny"))),
        paste("  plotly           :", as.character(utils::packageVersion("plotly"))),
        "",
        "NOTE",
        "  Every cohort figure above is simulated. No value describes Matresa users.",
        "  Non-simulated content in this app: the extract findings, the published",
        "  prevalence figures, and the whole Redaction Programme module."
      ), collapse = "\n")
    })

    output$run_record <- renderText(run_record_text())

    output$dl_record <- downloadHandler(
      filename = function() paste0("matresa_run_record_",
                                   format(Sys.time(), "%Y%m%d_%H%M"), ".txt"),
      content = function(file) writeLines(run_record_text(), file))
  })
}

# Small helper so the sweep plot does not need the readiness module loaded.
ProgrammeFacts_confirmed <- function() PROGRAMME_FACTS$confirmed_cohort
