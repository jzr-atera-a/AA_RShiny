# modules/Programme Readiness/programme_readiness/server.R

programme_readiness_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # Shared simulated cohort for this module. Fixed seed: the readiness view
    # should not move under the reader between visits.
    cohort <- reactive({
      clean_rules(simulate_cohort(n = PROGRAMME_FACTS$confirmed_cohort,
                                  seed = 2026,
                                  retention_to_outcome = 0.55))
    })

    # ══════════════════════════════════════════════════════════════════════
    # 1 — DATA READINESS
    # ══════════════════════════════════════════════════════════════════════

    output$findings_table <- renderUI({
      f <- EXTRACT02_FINDINGS
      df <- data.frame(
        N = f$n,
        Finding = f$finding,
        Severity = f$severity,
        Consequence = f$consequence,
        Action = f$action,
        stringsAsFactors = FALSE
      )
      simple_table(df,
                   headers = c("#", "Finding", "Severity", "What it does to the model", "Action"),
                   status_col = "Severity")
    })

    output$framework_table <- renderUI({
      a <- FRAMEWORK_ASSESSMENT
      df <- data.frame(
        Component = a$component,
        Today = a$today,
        Status = a$status,
        Recommendation = a$recommendation,
        stringsAsFactors = FALSE
      )
      div(style = "max-height:520px; overflow-y:auto;",
          simple_table(df,
                       headers = c("Component", "What we hold today", "Status", "Recommendation"),
                       status_col = "Status"))
    })

    output$framework_donut <- plotly::renderPlotly({
      st <- table(factor(FRAMEWORK_ASSESSMENT$status, levels = names(STATUS_COLOURS)))
      df <- data.frame(status = names(st), n = as.integer(st), stringsAsFactors = FALSE)
      df <- df[df$n > 0, , drop = FALSE]
      if (nrow(df) == 0) return(empty_plot())

      plotly::plot_ly(df, labels = ~STATUS_LABELS[status], values = ~n, type = "pie",
                      hole = 0.58, sort = FALSE,
                      marker = list(colors = unname(STATUS_COLOURS[df$status]),
                                    line = list(color = "#FDFAF4", width = 2)),
                      textinfo = "value", insidetextfont = list(color = "#ffffff", size = 13),
                      hovertemplate = "%{label}: %{value} components<extra></extra>") %>%
        plotly::layout(paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)",
                       showlegend = TRUE,
                       legend = list(orientation = "h", y = -0.12,
                                     font = list(size = 10, color = "#22403E")),
                       margin = list(t = 10, b = 10, l = 10, r = 10),
                       font = list(color = "#22403E")) %>%
        plotly::config(displaylogo = FALSE)
    })

    output$framework_summary <- renderUI({
      a <- FRAMEWORK_ASSESSMENT
      ready <- sum(a$status == "have")
      total <- nrow(a)
      div(class = "mint-card", style = "margin-top:6px;",
        p(style = "font-size:12.5px; margin-bottom:6px;",
          tags$strong(paste0(ready, " of ", total)),
          " components are collected and usable today."),
        p(style = "font-size:12px; margin-bottom:0; color:#55736E;",
          "The single highest-value change is replacing PHQ-4 with PHQ-9 and GAD-7 on a fixed ",
          "cadence. Everything else in the model depends on it."))
    })

    output$cleaning_log <- renderUI({
      cl <- cohort()$clean_log
      if (length(cl) == 0) return(p(style = "color:#55736E;", "No cleaning rules ran."))
      rows <- lapply(names(cl), function(nm) {
        val <- cl[[nm]]
        tags$tr(
          tags$td(nm),
          tags$td(if (is.na(val)) tags$em(style = "color:#5A726D;", "rule applies; no count")
                  else tags$strong(format(val, big.mark = ","))),
          tags$td(if (is.na(val)) status_badge("partial", "Pending app change")
                  else status_badge("have", "Applied"))
        )
      })
      tags$table(class = "table table-condensed",
        tags$thead(tags$tr(tags$th("Rule"), tags$th("Records affected"), tags$th("Status"))),
        do.call(tags$tbody, rows))
    })

    # ══════════════════════════════════════════════════════════════════════
    # 2 — COHORT & POWER
    # ══════════════════════════════════════════════════════════════════════

    output$scale_plot <- plotly::renderPlotly({
      pf <- PROGRAMME_FACTS
      df <- data.frame(
        label = c("Extract profiled", "Confirmed cohort", "Minimum to validate",
                  "Needed to build", "Recruitment at 10-20% retention"),
        value = c(pf$extract_accounts, pf$confirmed_cohort, pf$validate_min_cases,
                  pf$build_target, round((pf$recruit_low + pf$recruit_high) / 2)),
        colour = c("#5A726D", "#276B55", "#8F6E12", "#9A5F12", "#C4452C"),
        note = c("accounts, real data", "women, arriving", "outcome cases",
                 "women with an outcome", "women to recruit"),
        stringsAsFactors = FALSE
      )
      df$logv <- log10(df$value)
      df$label <- factor(df$label, levels = rev(df$label))

      plotly::plot_ly(df, x = ~logv, y = ~label, type = "bar", orientation = "h",
                      marker = list(color = ~colour, line = list(color = "#FDFAF4", width = 0.5)),
                      text = paste0("  ", format(df$value, big.mark = ","), " ", df$note),
                      textposition = "outside",
                      textfont = list(color = "#22403E", size = 11),
                      hovertemplate = paste0("%{y}<br>", format(df$value, big.mark = ","),
                                             "<extra></extra>")) %>%
        apply_plotly_theme(x_title = "Logarithmic scale", y_title = "", legend = FALSE,
                           simulated = FALSE, x_range = c(0, 5.6)) %>%
        plotly::layout(yaxis = list(title = "", automargin = TRUE,
                                    gridcolor = "rgba(0,0,0,0)",
                                    tickfont = list(color = "#22403E", size = 11)),
                       xaxis = list(showticklabels = FALSE,
                                    gridcolor = "rgba(34,64,62,0.08)"),
                       margin = list(l = 10, t = 28, b = 34))
    })

    output$retention_tiles <- renderUI({
      req(input$ret_slider)
      pf <- PROGRAMME_FACTS
      need <- recruitment_needed(pf$build_target, input$ret_slider)
      base <- recruitment_needed(pf$build_target, pf$retention_lit_low)
      saved <- max(0, base - need)
      fluidRow(
        column(6, kpi_tile(num_fmt(need), "Women to recruit", "#2E6F66",
                           paste0("at ", pct(input$ret_slider), " retention"))),
        column(6, kpi_tile(num_fmt(saved), "Fewer than the worst case", "#276B55",
                           paste0("against ", pct(pf$retention_lit_low), " retention")))
      )
    })

    output$retention_curve_plot <- plotly::renderPlotly({
      pf <- PROGRAMME_FACTS
      cur <- retention_curve(pf$build_target)
      here <- recruitment_needed(pf$build_target,
                                 if (is.null(input$ret_slider)) 0.15 else input$ret_slider)

      plotly::plot_ly(x = 100 * cur$retention, y = cur$recruit, type = "scatter",
                      mode = "lines", fill = "tozeroy",
                      fillcolor = "rgba(238,113,89,0.12)",
                      line = list(color = "#EE7159", width = 3, shape = "spline"),
                      name = "Recruitment needed",
                      hovertemplate = "%{x:.0f}% retention<br>%{y:,.0f} to recruit<extra></extra>") %>%
        plotly::add_trace(x = 100 * (if (is.null(input$ret_slider)) 0.15 else input$ret_slider),
                          y = here, type = "scatter", mode = "markers",
                          marker = list(size = 12, color = "#9A5F12",
                                        line = list(color = "#fff", width = 1.5)),
                          name = "Your assumption",
                          hovertemplate = "%{y:,.0f} to recruit<extra></extra>") %>%
        apply_plotly_theme(x_title = "Retention to outcome (%)",
                           y_title = "Women to recruit", simulated = FALSE)
    })

    capability <- reactive({
      req(input$cap_n, input$cap_ret, input$cap_prev)
      cohort_capability(input$cap_n, input$cap_ret, input$cap_prev)
    })

    output$capability_panel <- renderUI({
      cap <- capability()
      req(input$cap_preds)
      dev <- sample_size_development(input$cap_preds, 10, input$cap_prev)

      verdict_row <- function(ok, title, body) {
        div(class = "verdict-row",
            style = paste0("border-left-color:", if (ok) "#276B55" else "#C4452C", ";"),
            tags$span(class = "risk-badge",
                      style = paste0("background:", if (ok) "#276B55" else "#C4452C", ";"),
                      if (ok) "YES" else "NO"),
            tags$strong(style = "margin-left:8px; color:#fff;", title),
            tags$div(style = "font-size:12.5px; color:#55736E; margin-top:4px;", body))
      }

      tagList(
        fluidRow(
          column(3, kpi_tile(num_fmt(cap$retained), "Retained to the outcome", "#2E6F66")),
          column(3, kpi_tile(num_fmt(cap$outcome_events), "Outcome events", "#9A5F12")),
          column(3, kpi_tile(num_fmt(cap$events_needed_validate), "Events needed to validate", "#B23B22")),
          column(3, kpi_tile(if (is.na(cap$detectable_d)) "\u2013" else sprintf("d = %.2f", cap$detectable_d),
                             "Smallest effect detectable", "#D96A28", "two arms, 80% power"))
        ),
        br(),
        verdict_row(cap$can_describe, "Describe the cohort and its trajectories",
          paste0("With ", cap$retained, " women retained, distributions, completion rates, trajectory ",
                 "shapes and our own retention figure can all be reported. This is the Stage 1 work, ",
                 "and it has real clinical value on its own.")),
        verdict_row(cap$can_validate, "Validate a prediction model",
          if (cap$can_validate)
            paste0("There would be ", cap$outcome_events, " outcome events, at or above the ",
                   "conventional floor of ", cap$events_needed_validate, ".")
          else
            paste0("There would be ", cap$outcome_events, " outcome events against a floor of ",
                   cap$events_needed_validate, ", a shortfall of ", cap$shortfall_validate,
                   ". Any discrimination figure produced at this size would be optimistic and would ",
                   "not replicate.")),
        verdict_row(FALSE, "Develop a new prediction model",
          paste0("With ", input$cap_preds, " candidate predictors, a rule-of-thumb ten events per ",
                 "variable needs ", dev$events_needed, " events, which at an outcome rate of ",
                 pct(input$cap_prev), " means roughly ", num_fmt(dev$n_needed), " women retained. ",
                 "This is out of reach at pilot scale, and reporting a model fitted here would be ",
                 "misleading however it was captioned.")),
        div(class = "mint-card", style = "margin-top:10px;",
          tags$strong(style = "color:#22403E;", "The honest summary: "),
          tags$span(style = "font-size:12.5px;",
            "the confirmed cohort proves the pipeline, measures our retention, and describes ",
            "trajectories. It does not produce a model. Saying so plainly in the deliverable is worth ",
            "more than an optimistic number that falls over at the next sample size."))
      )
    })

    # ══════════════════════════════════════════════════════════════════════
    # 3 — SAFEGUARDING
    # ══════════════════════════════════════════════════════════════════════

    output$sg_status_panel <- renderUI({
      div(class = "blocker-note", style = "font-size:13.5px;",
        tags$strong("Current status: no named responder, no agreed timeframe, no written route."),
        tags$br(),
        "Until all three exist, the recommendation is that enrolment does not proceed. Every other ",
        "item in the programme can be worked around or sequenced. This one cannot.")
    })

    output$sg_logic <- renderUI({
      tagList(
        tags$pre(class = "logic-block",
"if (phq9_item9 > 0) {
    flag        <- TRUE          # deterministic, never modelled
    route_to    <- named_clinician
    within      <- agreed_timeframe
    log_contact <- TRUE          # auditable, with outcome recorded
}
# The flag is independent of phq9_total.
# A total of 4 with item 9 scored 1 still fires."),
        p(style = "font-size:12px; color:#55736E;",
          "The flag is raised on the answer alone. It is not weighted, not averaged into the ",
          "composite score, and not suppressed by anything else the woman reported that day.")
      )
    })

    output$sg_sla_table <- renderUI({
      s <- SAFEGUARDING_SLA
      df <- data.frame(
        Severity = s$severity,
        Target = s$target,
        Route = s$route,
        Status = rep("missing", nrow(s)),
        stringsAsFactors = FALSE
      )
      simple_table(df,
                   headers = c("Trigger", "Proposed response time", "Proposed route", "Agreed?"),
                   status_col = "Status")
    })

    sg_events <- reactive({
      v <- cohort()$visits
      v[isTRUE_vec(v$risk_item_flag), , drop = FALSE]
    })

    output$sg_volume_tiles <- renderUI({
      ev <- sg_events()
      n_women <- length(unique(ev$woman_id))
      n_total <- PROGRAMME_FACTS$confirmed_cohort
      fluidRow(
        column(4, kpi_tile(nrow(ev), "Positive item 9 answers", "#C4452C")),
        column(4, kpi_tile(n_women, "Distinct women affected", "#9A5F12")),
        column(4, kpi_tile(pct(n_women / n_total), "Of the cohort", "#9A5F12"))
      )
    })

    output$sg_queue_plot <- plotly::renderPlotly({
      ev <- sg_events()
      if (nrow(ev) == 0) return(empty_plot("No positive item 9 answers in this simulation"))
      agg <- as.data.frame(table(ev$point), stringsAsFactors = FALSE)
      names(agg) <- c("point", "n")
      ord <- MEASUREMENT_SCHEDULE$point[MEASUREMENT_SCHEDULE$point %in% agg$point]
      agg <- agg[match(ord, agg$point), , drop = FALSE]

      plotly::plot_ly(x = agg$point, y = agg$n, type = "bar",
                      marker = list(color = "#C4452C", line = list(color = "#FDFAF4", width = 0.5)),
                      text = agg$n, textposition = "outside",
                      textfont = list(color = "#22403E"),
                      hovertemplate = "%{x}<br>%{y} to review<extra></extra>") %>%
        apply_plotly_theme(x_title = "", y_title = "Answers needing review", legend = FALSE,
                           y_range = c(0, max(agg$n) * 1.3)) %>%
        plotly::layout(xaxis = list(tickangle = -35, automargin = TRUE,
                                    tickfont = list(color = "#22403E", size = 9.5)),
                       margin = list(b = 90))
    })

    output$sg_queue_table <- renderUI({
      ev <- sg_events()
      if (nrow(ev) == 0) return(NULL)
      ev <- ev[order(ev$week_rel, -ev$phq9_item9), , drop = FALSE]
      ev <- utils::head(ev, 8)
      df <- data.frame(
        Woman = ev$woman_id,
        Point = ev$point,
        Item9 = ev$phq9_item9,
        PHQ9 = ev$phq9_total,
        Band = ev$phq9_band,
        stringsAsFactors = FALSE
      )
      tagList(
        p(style = "font-size:11.5px; color:#5A726D; margin-bottom:4px;",
          "First eight in the queue. Note the PHQ-9 totals: a positive item 9 does not require a ",
          "high total, which is exactly why the trigger is independent of it."),
        simple_table(df, headers = c("Woman", "Point", "Item 9 score", "PHQ-9 total", "Band"))
      )
    })

    # ══════════════════════════════════════════════════════════════════════
    # 4 — GOVERNANCE GATE
    # ══════════════════════════════════════════════════════════════════════

    output$gate_progress <- renderUI({
      b <- ENROLMENT_BLOCKERS
      hard <- sum(b$kind == "Hard stop")
      fluidRow(
        column(3, div(style = "text-align:center;",
          div(class = "stat-number", style = "color:#B23B22;", hard),
          div(class = "stat-label", "Hard stops open"))),
        column(3, div(style = "text-align:center;",
          div(class = "stat-number", style = "color:#9A5F12;", nrow(b) - hard),
          div(class = "stat-label", "Items that degrade the cohort if missed"))),
        column(3, div(style = "text-align:center;",
          div(class = "stat-number", style = "color:#2E6F66;", sum(WORKSTREAMS$critical)),
          div(class = "stat-label", "Workstreams on the critical path"))),
        column(3, div(style = "text-align:center;",
          div(class = "stat-number", style = "color:#D96A28;", nrow(OPEN_DECISIONS)),
          div(class = "stat-label", "Decisions awaiting an owner")))
      )
    })

    output$blockers_table <- renderUI({
      b <- ENROLMENT_BLOCKERS
      rows <- lapply(seq_len(nrow(b)), function(i) {
        hard <- b$kind[i] == "Hard stop"
        tags$tr(
          tags$td(tags$strong(b$n[i])),
          tags$td(tags$strong(style = "color:#22403E;", b$item[i]),
                  tags$div(style = "font-size:11.5px; color:#55736E; margin-top:3px;", b$detail[i])),
          tags$td(tags$span(class = "risk-badge",
                            style = paste0("background:", if (hard) "#C4452C" else "#8F6E12",
                                           if (hard) ";" else "; color:#F7E7CC;"),
                            b$kind[i])),
          tags$td(style = "font-size:12px;", b$owner[i])
        )
      })
      tags$table(class = "table table-condensed",
        tags$thead(tags$tr(tags$th("#"), tags$th("Item"), tags$th("Kind"), tags$th("Owner"))),
        do.call(tags$tbody, rows))
    })

    output$workstream_table <- renderUI({
      w <- WORKSTREAMS
      rows <- lapply(seq_len(nrow(w)), function(i) {
        tags$tr(
          tags$td(tags$strong(style = if (w$critical[i]) "color:#B23B22;" else "color:#2E6F66;",
                              w$id[i])),
          tags$td(tags$strong(style = "color:#22403E; font-size:12.5px;", w$workstream[i]),
                  tags$div(style = "font-size:11px; color:#5A726D; margin-top:2px;", w$output[i])),
          tags$td(style = "font-size:11.5px;", w$owner[i]),
          tags$td(tags$span(class = "risk-badge",
                            style = paste0("background:",
                                           if (w$critical[i]) "#C4452C" else "#224B4D", ";"),
                            w$when[i]))
        )
      })
      div(style = "max-height:460px; overflow-y:auto;",
        tags$table(class = "table table-condensed",
          tags$thead(tags$tr(tags$th("#"), tags$th("Workstream and output"),
                             tags$th("Owner"), tags$th("When"))),
          do.call(tags$tbody, rows)))
    })

    output$decisions_list <- renderUI({
      d <- OPEN_DECISIONS
      div(style = "max-height:460px; overflow-y:auto;",
        lapply(seq_len(nrow(d)), function(i) {
          div(class = "decision-card",
            tags$strong(style = "color:#22403E; font-size:13px;", d$decision[i]),
            tags$div(style = "font-size:12px; color:#55736E; margin:4px 0 6px 0;", d$detail[i]),
            tags$span(class = "risk-badge",
                      style = "background:#224B4D;",
                      d$owner[i]))
        }))
    })

    output$labelling_rule <- renderUI({
      tagList(
        tags$ol(style = "font-size:13px; color:#22403E; padding-left:20px;",
                lapply(LABELLING_RULE, function(r) tags$li(style = "margin-bottom:6px;", r))),
        div(class = "mint-card",
          tags$strong(style = "color:#22403E;", "How this app applies it: "),
          tags$span(style = "font-size:12.5px;",
            "every chart built from the simulated cohort carries a SIMULATED stamp inside the figure, ",
            "so the marker survives a screenshot or an exported image. The only non-simulated figures ",
            "in the whole app are the extract findings on the Data Readiness tab and the published ",
            "prevalence figures on the Continuity Gap tab, and both say so where they appear."))
      )
    })
  })
}
