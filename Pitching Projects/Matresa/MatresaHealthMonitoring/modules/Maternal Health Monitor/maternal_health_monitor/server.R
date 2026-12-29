# modules/Maternal Health Monitor/maternal_health_monitor/server.R

maternal_health_monitor_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    # ══════════════════════════════════════════════════════════════════════
    # 1 — CONTINUITY GAP
    # ══════════════════════════════════════════════════════════════════════

    output$journey_track <- renderUI({
      stages <- c("Pregnancy", "Birth", "Postnatal", "Return to Work")
      stage_colours <- c("#FDFAF4", "#224B4D", "#224B4D", "#EE7159")

      dot <- function(active) {
        col <- if (active) "#276B55" else "rgba(34,64,62,0.18)"
        tags$span(style = paste0(
          "display:inline-block; width:14px; height:14px; border-radius:50%; background:", col,
          "; margin:2px; box-shadow:", if (active) "0 0 4px rgba(46,125,100,0.6);" else "none;"))
      }

      baby_dots <- list(rep(TRUE, 3), TRUE, rep(TRUE, 5), rep(TRUE, 4))
      mother_dots <- list(rep(TRUE, 3), TRUE,
                          c(TRUE, FALSE, FALSE, FALSE, FALSE),
                          c(FALSE, FALSE, FALSE, FALSE))

      fluidRow(lapply(seq_along(stages), function(i) {
        column(3,
          div(style = paste0("background:", stage_colours[i],
                             "; border-radius:6px; padding:8px; text-align:center; margin-bottom:6px;",
                             " box-shadow:0 2px 8px rgba(34,64,62,0.10);"),
              tags$strong(style = "color:#22403E; font-size:12px;", stages[i])),
          div(style = "text-align:center; margin-bottom:4px;",
              tags$small(style = "color:rgba(34,64,62,0.55);", "Baby"), tags$br(),
              lapply(baby_dots[[i]], dot)),
          div(style = "text-align:center;",
              tags$small(style = "color:rgba(34,64,62,0.55);", "Mother"), tags$br(),
              lapply(mother_dots[[i]], dot))
        )
      }))
    })

    output$touchpoint_plot <- plotly::renderPlotly({
      stages <- c("Pregnancy", "Birth", "Postnatal", "Return to Work")
      baby   <- c(3, 1, 5, 4)
      mother <- c(3, 1, 1, 0)

      plotly::plot_ly() %>%
        plotly::add_trace(x = stages, y = baby, type = "bar", name = "Baby touchpoints",
                          marker = list(color = "#EE7159", line = list(color = "#224B4D", width = 1)),
                          text = baby, textposition = "outside",
                          hovertemplate = "<b>%{x}</b><br>Baby: %{y}<extra></extra>") %>%
        plotly::add_trace(x = stages, y = mother, type = "bar", name = "Mother touchpoints",
                          marker = list(color = "#D96A28", line = list(color = "#7A6099", width = 1)),
                          text = mother, textposition = "outside",
                          hovertemplate = "<b>%{x}</b><br>Mother: %{y}<extra></extra>") %>%
        apply_plotly_theme(x_title = "", y_title = "Structured touchpoints",
                           barmode = "group", simulated = FALSE, y_range = c(0, 6.5)) %>%
        plotly::layout(bargap = 0.35)
    })

    # ══════════════════════════════════════════════════════════════════════
    # 2 — MEASUREMENT SPINE
    # ══════════════════════════════════════════════════════════════════════

    output$schedule_plot <- plotly::renderPlotly({
      s <- MEASUREMENT_SCHEDULE
      cols <- ifelse(s$phase == "Antenatal", "#D96A28", "#EE7159")
      outcome_hit <- s$week_rel >= OUTCOME_WINDOW_WEEKS[1] & s$week_rel <= OUTCOME_WINDOW_WEEKS[2]
      cols[outcome_hit] <- "#C4452C"

      plotly::plot_ly() %>%
        plotly::add_trace(x = s$week_rel, y = rep(1, nrow(s)), type = "scatter",
                          mode = "markers+text",
                          marker = list(size = 18, color = cols,
                                        line = list(color = "#ffffff", width = 1.5)),
                          text = s$point, textposition = "top center",
                          textfont = list(size = 9.5, color = "#22403E"),
                          hovertext = paste0(s$point, "<br>Week ", s$week_rel, "<br>", s$role),
                          hoverinfo = "text", showlegend = FALSE) %>%
        plotly::add_segments(x = min(s$week_rel), xend = max(s$week_rel), y = 1, yend = 1,
                             line = list(color = "rgba(34,64,62,0.25)", width = 2),
                             showlegend = FALSE, hoverinfo = "skip") %>%
        plotly::add_segments(x = 0, xend = 0, y = 0.6, yend = 1.45,
                             line = list(color = "#9A5F12", width = 2, dash = "dash"),
                             showlegend = FALSE, hoverinfo = "skip") %>%
        plotly::add_annotations(x = 0, y = 0.55, text = "Birth", showarrow = FALSE,
                                font = list(color = "#9A5F12", size = 11)) %>%
        apply_plotly_theme(x_title = "Weeks relative to birth", y_title = "",
                           legend = FALSE, simulated = FALSE, y_range = c(0.4, 1.8)) %>%
        plotly::layout(yaxis = list(visible = FALSE))
    })

    output$schedule_table <- renderUI({
      s <- MEASUREMENT_SCHEDULE
      df <- data.frame(
        Point = s$point,
        Week  = s$week_rel,
        Phase = s$phase,
        Measures = ifelse(s$phq9 & s$gad7, "PHQ-9 + GAD-7", "PHQ-9"),
        Role = s$role,
        stringsAsFactors = FALSE
      )
      div(style = "max-height:240px; overflow-y:auto;",
          simple_table(df, headers = c("Point", "Week", "Phase", "Measures", "Role")))
    })

    output$leakage_panel <- renderUI({
      req(input$pred_time)
      pw <- as.numeric(input$pred_time)
      ck <- leakage_check(cohort_tr(), pw)
      label <- names(PREDICTION_TIME_OPTIONS)[match(pw, unname(PREDICTION_TIME_OPTIONS))]

      tagList(
        fluidRow(
          column(6, kpi_tile(ck$n_predictor_visits, "Completed visits usable as predictors", "#276B55")),
          column(6, kpi_tile(ck$n_excluded_visits, "Completed visits excluded to prevent leakage", "#B23B22"))
        ),
        div(class = "mint-card", style = "margin-top:8px;",
            p(style = "font-size:12px; margin-bottom:6px;",
              tags$strong("Prediction time: "), label, " (week ", pw, ")."),
            p(style = "font-size:12px; margin-bottom:6px;",
              "Only measurements taken strictly before this point may be used as predictors. ",
              "The outcome window stays at ", OUTCOME_WINDOW_WEEKS[1], " to ",
              OUTCOME_WINDOW_WEEKS[2], " weeks postpartum."),
            if (length(ck$excluded_points) > 0)
              p(style = "font-size:11.5px; color:#9A5F12; margin-bottom:0;",
                icon("ban"), " Excluded from predictors: ",
                paste(ck$excluded_points, collapse = "; "))
            else
              p(style = "font-size:11.5px; color:#276B55; margin-bottom:0;",
                icon("check"), " No intermediate measurements to exclude at this prediction time.")
        )
      )
    })

    output$band_tables <- renderUI({
      p9 <- PHQ9_BANDS; p7 <- GAD7_BANDS
      band_row <- function(b) {
        lapply(seq_len(nrow(b)), function(i) {
          tags$div(style = "display:flex; align-items:center; gap:8px; margin-bottom:3px;",
            tags$span(style = paste0("display:inline-block; width:12px; height:12px; border-radius:3px;",
                                     " background:", b$colour[i], ";")),
            tags$span(style = "font-size:11.5px; color:#22403E;",
                      paste0(b$label[i], " (", b$lower[i], "-", b$upper[i], ")")))
        })
      }
      fluidRow(
        column(6, tags$p(style = "font-size:11.5px; color:#55736E; margin-bottom:4px;",
                         tags$strong("PHQ-9"), " \u00B7 cut-off ", PHQ9_CUTOFF),
               band_row(p9)),
        column(6, tags$p(style = "font-size:11.5px; color:#55736E; margin-bottom:4px;",
                         tags$strong("GAD-7"), " \u00B7 cut-off ", GAD7_CUTOFF),
               band_row(p7))
      )
    })

    rm_result <- reactive({
      req(input$rm_people, input$rm_measures, input$rm_icc)
      effective_sample_repeated(input$rm_people, input$rm_measures, input$rm_icc)
    })

    output$rm_panel <- renderUI({
      r <- rm_result()
      fluidRow(
        column(4, kpi_tile(format(r$n_observations, big.mark = ","),
                           "Total measurements", "#2E6F66")),
        column(4, kpi_tile(round(r$effective_n), "Effective sample size", "#276B55",
                           "after the within-woman correlation")),
        column(4, kpi_tile(round(r$design_effect, 2), "Design effect", "#9A5F12",
                           "how much repetition is discounted"))
      )
    })

    output$rm_plot <- plotly::renderPlotly({
      req(input$rm_people, input$rm_icc)
      ms <- 2:12
      eff <- vapply(ms, function(m)
        effective_sample_repeated(input$rm_people, m, input$rm_icc)$effective_n, numeric(1))

      plotly::plot_ly(x = ms, y = eff, type = "scatter", mode = "lines+markers",
                      line = list(color = "#EE7159", width = 3, shape = "spline"),
                      marker = list(size = 7, color = "#2E6F66"),
                      name = "Effective n",
                      hovertemplate = "%{x} measurements<br>Effective n: %{y:.0f}<extra></extra>") %>%
        plotly::add_segments(x = min(ms), xend = max(ms),
                             y = input$rm_people, yend = input$rm_people,
                             line = list(color = "#B23B22", width = 1.5, dash = "dash"),
                             name = "One measurement each") %>%
        apply_plotly_theme(x_title = "Measurements per woman",
                           y_title = "Effective sample size", simulated = FALSE)
    })

    # ══════════════════════════════════════════════════════════════════════
    # 3 — INTELLIGENCE LAYER
    # ══════════════════════════════════════════════════════════════════════

    output$signal_detail <- renderUI({
      req(input$signal_select)
      s <- SIGNAL_MAP[[input$signal_select]]
      div(class = "mint-card",
        div(style = "margin-bottom:8px;",
            status_badge(s$status), " ",
            tags$span(style = "font-size:11px; color:#5A726D;", s$stream)),
        tags$h5(style = "color:#22403E; margin-top:4px;", s$label),
        p(style = "font-size:12.5px; margin-bottom:8px;", s$desc),
        if (length(s$feeds) > 0) tagList(
          tags$strong(style = "font-size:11px; color:#22403E;", "Feeds: "),
          lapply(s$feeds, function(o)
            tags$span(class = "risk-badge",
                      style = "background:#224B4D; margin-right:4px;",
                      o))
        ) else p(style = "font-size:11.5px; color:#9A5F12; margin-bottom:0;",
                 icon("ban"), " Feeds nothing in this phase.")
      )
    })

    output$availability_plot <- plotly::renderPlotly({
      st <- vapply(SIGNAL_MAP, function(s) s$status, character(1))
      tab <- table(factor(st, levels = names(STATUS_COLOURS)))
      df <- data.frame(status = names(tab), n = as.integer(tab), stringsAsFactors = FALSE)
      df <- df[df$n > 0, , drop = FALSE]
      if (nrow(df) == 0) return(empty_plot())
      df$label <- STATUS_LABELS[df$status]

      plotly::plot_ly(df, x = ~n, y = ~label, type = "bar", orientation = "h",
                      marker = list(color = unname(STATUS_COLOURS[df$status]),
                                    line = list(color = "#FDFAF4", width = 0.5)),
                      text = ~n, textposition = "outside",
                      textfont = list(color = "#22403E"),
                      hovertemplate = "%{y}: %{x} signals<extra></extra>") %>%
        apply_plotly_theme(x_title = "Signals", y_title = "", legend = FALSE,
                           simulated = FALSE, x_range = c(0, max(df$n) + 1.2)) %>%
        plotly::layout(yaxis = list(title = "", automargin = TRUE,
                                    gridcolor = "rgba(0,0,0,0)",
                                    tickfont = list(color = "#22403E", size = 11)),
                       margin = list(l = 10, t = 28, b = 34))
    })

    output$twin_diagram <- renderUI({
      sig_keys <- names(SIGNAL_MAP)
      outs <- c("Monitoring", "Detection", "Future risk prediction", "Safeguarding")
      out_icons <- c("chart-line", "magnifying-glass", "arrow-trend-up", "shield-heart")

      fluidRow(
        column(5,
          lapply(sig_keys, function(k) {
            s <- SIGNAL_MAP[[k]]
            faded <- s$status %in% c("missing", "deferred", "gated")
            div(style = paste0(
                  "background:rgba(34,64,62,", if (faded) "0.04" else "0.08", ");",
                  " border-left:3px solid ", STATUS_COLOURS[[s$status]], ";",
                  " border-radius:6px; padding:6px 9px; margin-bottom:5px;",
                  " color:", if (faded) "rgba(34,64,62,0.45)" else "#22403E", "; font-size:11.5px;"),
                s$label)
          })
        ),
        column(3, style = "text-align:center;",
          div(style = paste0(
                "background:#2A5B5C;",
                " border-radius:50%; width:150px; height:150px; margin:30px auto 0 auto;",
                " display:flex; align-items:center; justify-content:center; color:#FFFFFF;",
                " font-weight:700; font-size:12px; padding:14px; text-align:center;",
                " box-shadow:0 6px 24px rgba(217,106,40,0.5);",
                " border:2px solid rgba(34,64,62,0.25);"),
              "INTEGRATED LONGITUDINAL RECORD"),
          p(style = "font-size:10.5px; color:#5A726D; margin-top:8px;",
            "Pregnancy to 24 months postpartum")
        ),
        column(4,
          lapply(seq_along(outs), function(i)
            div(style = paste0("background:rgba(34,64,62,0.08); border-right:3px solid #2E6F66;",
                               " border-radius:6px; padding:7px 10px; margin-bottom:6px;",
                               " color:#22403E; font-size:12px; text-align:right;"),
                outs[i], " ", icon(out_icons[i])))
        )
      )
    })

    # ══════════════════════════════════════════════════════════════════════
    # 4 — TRAJECTORIES
    # ══════════════════════════════════════════════════════════════════════

    tr_seed <- reactiveVal(101)
    observeEvent(input$tr_resample, { tr_seed(sample.int(99999, 1)) })

    cohort_tr <- reactive({
      ret <- if (is.null(input$tr_retention)) 0.55 else input$tr_retention
      clean_rules(simulate_cohort(n = PROGRAMME_FACTS$confirmed_cohort,
                                  seed = tr_seed(),
                                  retention_to_outcome = ret))
    })

    tr_women <- reactive({
      w <- cohort_tr()$women
      if (!is.null(input$tr_class_filter) && input$tr_class_filter != "all") {
        w <- w[w$traj_class == input$tr_class_filter, , drop = FALSE]
      }
      w
    })

    output$tr_woman_selector <- renderUI({
      w <- tr_women()
      if (nrow(w) == 0) {
        return(selectInput(ns("tr_woman_id"), "Woman (simulated ID):", choices = character(0)))
      }
      w <- w[order(-w$risk_index), ]
      ch <- setNames(w$woman_id, paste0(w$woman_id, " \u00B7 ", w$traj_label))
      selectInput(ns("tr_woman_id"), "Woman (simulated ID):", choices = ch, selected = ch[1])
    })

    tr_visits <- reactive({
      req(input$tr_woman_id)
      v <- cohort_tr()$visits
      v <- v[v$woman_id == input$tr_woman_id, , drop = FALSE]
      v[order(v$week_rel), , drop = FALSE]
    })

    tr_weekly <- reactive({
      req(input$tr_woman_id)
      w <- cohort_tr()$weekly
      w <- w[w$woman_id == input$tr_woman_id, , drop = FALSE]
      w[order(w$week_rel), , drop = FALSE]
    })

    tr_flag <- reactive({
      w <- tr_weekly()
      w <- w[isTRUE_vec(w$still_engaged), , drop = FALSE]
      if (nrow(w) == 0) return(list(flag_week = NA, cross_week = NA, lead_days = NA))
      above <- w$week_rel[w$composite_risk >= 40]
      cross <- w$week_rel[w$composite_risk >= 65]
      fw <- if (length(above) > 0) min(above) else NA
      cw <- if (length(cross) > 0) min(cross) else NA
      list(flag_week = fw, cross_week = cw,
           lead_days = if (!is.na(fw) && !is.na(cw)) (cw - fw) * 7 else NA)
    })

    output$traj_plot <- plotly::renderPlotly({
      v <- tr_visits(); wk <- tr_weekly()
      if (nrow(v) == 0) return(empty_plot("Select a woman"))
      done <- v[!is.na(v$phq9_total), , drop = FALSE]
      miss <- v[is.na(v$phq9_total), , drop = FALSE]

      p <- plotly::plot_ly()

      if (nrow(wk) > 0) {
        eng <- wk[isTRUE_vec(wk$still_engaged), , drop = FALSE]
        if (nrow(eng) > 0) {
          p <- p %>% plotly::add_trace(
            x = eng$week_rel, y = eng$composite_risk / 100 * PHQ9_MAX,
            type = "scatter", mode = "lines", fill = "tozeroy",
            fillcolor = "rgba(238,113,89,0.10)",
            line = list(color = "rgba(238,113,89,0.55)", width = 2, shape = "spline"),
            name = "Composite (rescaled)",
            hovertemplate = "Week %{x}<br>Composite rescaled: %{y:.1f}<extra></extra>")
        }
      }

      if (nrow(done) > 0) {
        p <- p %>%
          plotly::add_trace(x = done$week_rel, y = done$phq9_total,
                            type = "scatter", mode = "lines+markers",
                            line = list(color = "#C4452C", width = 3),
                            marker = list(size = 9, color = phq9_band_colour(done$phq9_total),
                                          line = list(color = "#ffffff", width = 1)),
                            name = "PHQ-9",
                            hovertext = paste0(done$point, "<br>PHQ-9: ", done$phq9_total,
                                               " (", done$phq9_band, ")"),
                            hoverinfo = "text") %>%
          plotly::add_trace(x = done$week_rel, y = done$gad7_total,
                            type = "scatter", mode = "lines+markers",
                            line = list(color = "#D96A28", width = 3, dash = "dot"),
                            marker = list(size = 8, color = "#D96A28",
                                          line = list(color = "#ffffff", width = 1)),
                            name = "GAD-7",
                            hovertext = paste0(done$point, "<br>GAD-7: ", done$gad7_total,
                                               " (", done$gad7_band, ")"),
                            hoverinfo = "text")
      }

      if (nrow(miss) > 0) {
        p <- p %>% plotly::add_trace(
          x = miss$week_rel, y = rep(1, nrow(miss)), type = "scatter", mode = "markers",
          marker = list(size = 11, color = "rgba(0,0,0,0)",
                        line = list(color = "#9A5F12", width = 2)),
          name = "Not completed",
          hovertext = paste0(miss$point, "<br>Measurement not completed"),
          hoverinfo = "text")
      }

      p %>%
        plotly::add_segments(x = min(v$week_rel), xend = max(v$week_rel),
                             y = PHQ9_CUTOFF, yend = PHQ9_CUTOFF,
                             line = list(color = "#B23B22", width = 1.2, dash = "dash"),
                             name = "Screening cut-off (10)") %>%
        plotly::add_segments(x = 0, xend = 0, y = 0, yend = PHQ9_MAX,
                             line = list(color = "rgba(181,114,26,0.6)", width = 1.5, dash = "dot"),
                             showlegend = FALSE, hoverinfo = "skip") %>%
        apply_plotly_theme(x_title = "Weeks relative to birth",
                           y_title = "Score", hovermode = "closest",
                           y_range = c(0, PHQ9_MAX + 1))
    })

    output$flag_tiles <- renderUI({
      f <- tr_flag()
      v <- tr_visits()
      n_done <- sum(!is.na(v$phq9_total))
      any_item9 <- any(isTRUE_vec(v$risk_item_flag))
      tagList(
        fluidRow(
          column(6, kpi_tile(if (is.na(f$flag_week)) "\u2013" else paste0("Wk ", f$flag_week),
                             "Composite first elevated", "#B23B22")),
          column(6, kpi_tile(if (is.na(f$lead_days)) "\u2013" else paste0(f$lead_days, "d"),
                             "Lead time to threshold", "#276B55"))
        ),
        fluidRow(
          column(6, kpi_tile(n_done, "Measurements completed", "#2E6F66")),
          column(6, kpi_tile(if (any_item9) "YES" else "No", "PHQ-9 item 9 ever positive",
                             if (any_item9) "#C4452C" else "#276B55"))
        )
      )
    })

    output$breakdown_plot <- plotly::renderPlotly({
      w <- tr_weekly(); f <- tr_flag()
      if (nrow(w) == 0) return(empty_plot())
      target <- if (!is.na(f$flag_week)) f$flag_week else max(w$week_rel)
      row <- w[w$week_rel == target, , drop = FALSE][1, ]
      contrib <- composite_breakdown(row)
      cols <- grDevices::colorRampPalette(c("#7A6099", "#EE7159"))(length(contrib))

      plotly::plot_ly(x = as.numeric(contrib),
                      y = factor(names(contrib), levels = rev(names(contrib))),
                      type = "bar", orientation = "h",
                      marker = list(color = cols, line = list(color = "#FDFAF4", width = 0.5)),
                      text = round(as.numeric(contrib), 2), textposition = "outside",
                      textfont = list(color = "#22403E"),
                      hovertemplate = "%{y}<br>Contribution: %{x:.2f}<extra></extra>") %>%
        apply_plotly_theme(x_title = "Weighted contribution", legend = FALSE,
                           x_range = c(0, max(0.1, max(as.numeric(contrib)) * 1.35))) %>%
        plotly::layout(yaxis = list(title = "", automargin = TRUE,
                                    gridcolor = "rgba(0,0,0,0)",
                                    tickfont = list(color = "#22403E", size = 10)),
                       margin = list(l = 10, t = 28, b = 34))
    })

    output$action_panel <- renderUI({
      v <- tr_visits()
      if (nrow(v) == 0) return(NULL)
      item9 <- any(isTRUE_vec(v$risk_item_flag))
      if (item9) {
        div(class = "blocker-note", style = "margin:0;",
          tags$strong(icon("shield-heart"), " Safeguarding trigger fired."),
          tags$br(),
          "PHQ-9 item 9 was answered positively. In the live product this must reach a named ",
          "clinician within an agreed timeframe. That person, timeframe and route are ",
          tags$strong("not yet agreed"), ", which is why enrolment cannot proceed.")
      } else {
        div(style = paste0("background:rgba(238,113,89,0.2); border:1px solid #EE7159;",
                           " border-radius:8px; padding:10px; font-size:12px; color:#22403E;"),
          tags$strong("Action at an elevated composite:"), tags$br(),
          "Targeted in-app support, and the elevation carried into the next scheduled PHQ-9 and ",
          "GAD-7 as context for the clinician. Sharing beyond the product happens only with consent.",
          tags$br(), tags$em("Decision support, not a diagnosis."))
      }
    })

    output$weights_table <- renderUI({
      e <- EARLY_WARNING_SIGNALS
      df <- data.frame(
        Signal = e$label,
        Weight = sprintf("%.2f", e$weight),
        Source = e$source,
        Availability = e$availability,
        Note = e$note,
        stringsAsFactors = FALSE
      )
      tagList(
        simple_table(df,
                     headers = c("Signal", "Illustrative weight", "Source",
                                 "Data availability", "What the extract showed"),
                     status_col = "Availability"),
        p(style = "font-size:11.5px; color:#9A5F12; margin-top:6px;",
          icon("triangle-exclamation"), " PHQ-9 item 9 is a separate deterministic trigger. It is ",
          "never blended into this composite, never smoothed, and never suppressed by a low total.")
      )
    })

    output$class_plot <- plotly::renderPlotly({
      v <- cohort_tr()$visits
      w <- cohort_tr()$women
      v <- merge(v, w[, c("woman_id", "traj_class", "traj_label")], by = "woman_id")
      v <- v[!is.na(v$phq9_total), , drop = FALSE]
      if (nrow(v) == 0) return(empty_plot())

      agg <- stats::aggregate(phq9_total ~ traj_class + week_rel, data = v, FUN = mean)
      p <- plotly::plot_ly()
      for (k in TRAJECTORY_CLASSES$key) {
        sub <- agg[agg$traj_class == k, , drop = FALSE]
        if (nrow(sub) == 0) next
        sub <- sub[order(sub$week_rel), ]
        lab <- TRAJECTORY_CLASSES$label[TRAJECTORY_CLASSES$key == k]
        p <- p %>% plotly::add_trace(
          x = sub$week_rel, y = sub$phq9_total, type = "scatter", mode = "lines+markers",
          line = list(color = TRAJECTORY_CLASSES$colour[TRAJECTORY_CLASSES$key == k],
                      width = 3, shape = "spline"),
          marker = list(size = 6), name = lab,
          hovertemplate = paste0(lab, "<br>Week %{x}: %{y:.1f}<extra></extra>"))
      }
      p %>%
        plotly::add_segments(x = min(agg$week_rel), xend = max(agg$week_rel),
                             y = PHQ9_CUTOFF, yend = PHQ9_CUTOFF,
                             line = list(color = "#B23B22", width = 1.2, dash = "dash"),
                             showlegend = FALSE, hoverinfo = "skip") %>%
        apply_plotly_theme(x_title = "Weeks relative to birth",
                           y_title = "Mean PHQ-9 total", hovermode = "x unified")
    })

    output$retention_plot <- plotly::renderPlotly({
      v <- cohort_tr()$visits
      s <- cohort_tr()$schedule
      agg <- stats::aggregate(completed ~ week_rel + point, data = v, FUN = sum)
      agg <- agg[order(agg$week_rel), ]
      n_total <- PROGRAMME_FACTS$confirmed_cohort
      agg$pct <- 100 * agg$completed / n_total

      plotly::plot_ly(x = agg$point, y = agg$completed, type = "bar",
                      marker = list(color = ifelse(agg$week_rel >= OUTCOME_WINDOW_WEEKS[1] &
                                                   agg$week_rel <= OUTCOME_WINDOW_WEEKS[2],
                                                   "#C4452C", "#EE7159"),
                                    line = list(color = "#FDFAF4", width = 0.5)),
                      text = paste0(round(agg$pct), "%"), textposition = "outside",
                      textfont = list(color = "#22403E", size = 10),
                      hovertemplate = "%{x}<br>%{y} of 80 completed<extra></extra>") %>%
        apply_plotly_theme(x_title = "", y_title = "Women completing", legend = FALSE,
                           y_range = c(0, n_total * 1.15)) %>%
        plotly::layout(xaxis = list(tickangle = -35, automargin = TRUE,
                                    tickfont = list(color = "#22403E", size = 9.5)),
                       margin = list(b = 90))
    })

    # ══════════════════════════════════════════════════════════════════════
    # 5 — STUDY DESIGN SIMULATION
    # ══════════════════════════════════════════════════════════════════════

    sd_required <- reactive({
      req(input$sd_effect, input$sd_power, input$sd_alpha)
      d <- max(0.05, input$sd_effect)
      list(
        d = input$sd_effect,
        phq9 = sample_size_two_means(d, input$sd_alpha, input$sd_power),
        gad7 = sample_size_two_means(d, input$sd_alpha, input$sd_power),
        comp = sample_size_two_means(d, input$sd_alpha, input$sd_power),
        pos  = sample_size_two_proportions(0.22, max(0.02, 0.22 - 0.09 * d / 0.5),
                                           input$sd_alpha, input$sd_power),
        item9 = sample_size_two_proportions(0.07, max(0.01, 0.07 - 0.03 * d / 0.5),
                                            input$sd_alpha, input$sd_power)
      )
    })

    sd_power_at <- function(n_per_arm, d, alpha) {
      if (d <= 0 || n_per_arm < 2) return(alpha)
      z_alpha <- stats::qnorm(1 - alpha / 2)
      ncp <- d * sqrt(n_per_arm / 2)
      stats::pnorm(ncp - z_alpha) + stats::pnorm(-ncp - z_alpha)
    }

    output$sd_verdict <- renderUI({
      r <- sd_required()
      req(input$sd_n)
      achieved <- sd_power_at(input$sd_n, input$sd_effect, input$sd_alpha)
      ok <- achieved >= input$sd_power
      col <- if (ok) "#276B55" else "#C4452C"
      verdict <- if (ok) {
        paste0("At ", input$sd_n, " women per arm this design would detect a true effect of d = ",
               sprintf("%.2f", input$sd_effect), " with ", round(100 * achieved),
               "% power. That is at or above your target.")
      } else {
        paste0("At ", input$sd_n, " women per arm this design reaches only ",
               round(100 * achieved), "% power against a true effect of d = ",
               sprintf("%.2f", input$sd_effect), ". It would need ", r$phq9,
               " per arm to hit your target, and would most likely miss a real effect of this size.")
      }
      div(class = "verdict-panel", style = paste0("border-left-color:", col, ";"),
        fluidRow(
          column(3, kpi_tile(paste0(round(100 * achieved), "%"), "Achieved power", col)),
          column(3, kpi_tile(r$phq9, "Needed per arm, PHQ-9", "#2E6F66")),
          column(3, kpi_tile(r$phq9 * 2, "Needed in total, two arms", "#2E6F66")),
          column(3, kpi_tile(PROGRAMME_FACTS$confirmed_cohort, "Confirmed cohort", "#9A5F12"))
        ),
        p(style = "font-size:13px; color:#22403E; margin:10px 4px 0 4px;", verdict)
      )
    })

    output$sd_density <- plotly::renderPlotly({
      req(input$sd_effect, input$sd_n)
      set.seed(7)
      sd_units <- 5.2
      a <- stats::rnorm(input$sd_n, 8.4, sd_units)
      b <- stats::rnorm(input$sd_n, 8.4 - input$sd_effect * sd_units, sd_units)
      a <- pmin(PHQ9_MAX, pmax(0, a)); b <- pmin(PHQ9_MAX, pmax(0, b))

      p <- plotly::plot_ly()
      for (arm in list(list(v = a, nm = "Comparison arm", col = "#B23B22"),
                       list(v = b, nm = "Supported arm",  col = "#D96A28"))) {
        if (length(arm$v) < 2 || stats::sd(arm$v) == 0) next
        dn <- stats::density(arm$v, from = 0, to = PHQ9_MAX, n = 256)
        p <- p %>% plotly::add_trace(
          x = dn$x, y = dn$y, type = "scatter", mode = "lines", fill = "tozeroy",
          line = list(color = arm$col, width = 2.5, shape = "spline"),
          fillcolor = paste0(arm$col, "40"), name = arm$nm,
          hovertemplate = paste0(arm$nm, "<br>PHQ-9 %{x:.0f}<extra></extra>"))
      }
      p %>%
        plotly::add_segments(x = PHQ9_CUTOFF, xend = PHQ9_CUTOFF, y = 0, yend = 0.1,
                             line = list(color = "#9A5F12", width = 1.5, dash = "dash"),
                             name = "Cut-off (10)") %>%
        apply_plotly_theme(x_title = "PHQ-9 total at the outcome window",
                           y_title = "Density", x_range = c(0, PHQ9_MAX))
    })

    output$sd_table <- renderUI({
      r <- sd_required()
      po <- POWER_OUTCOMES
      ns_ <- c(r$phq9, r$gad7, r$comp, r$pos, r$item9)
      df <- data.frame(
        Outcome = po$outcome,
        Type = po$type,
        Test = po$test,
        PerArm = ns_,
        Total = ns_ * 2,
        Note = po$note,
        stringsAsFactors = FALSE
      )
      div(style = "max-height:360px; overflow-y:auto;",
          simple_table(df, headers = c("Outcome", "Type", "Test",
                                       "n per arm", "Total", "Why")))
    })

    output$sd_power_curve <- plotly::renderPlotly({
      req(input$sd_effect, input$sd_alpha, input$sd_power, input$sd_n)
      ns_ <- seq(20, 800, by = 20)
      pw <- vapply(ns_, function(n) sd_power_at(n, input$sd_effect, input$sd_alpha), numeric(1))
      here <- sd_power_at(PROGRAMME_FACTS$confirmed_cohort, input$sd_effect, input$sd_alpha)

      plotly::plot_ly(x = ns_, y = 100 * pw, type = "scatter", mode = "lines",
                      line = list(color = "#EE7159", width = 3, shape = "spline"),
                      name = "Achieved power",
                      hovertemplate = "%{x} per arm<br>Power %{y:.0f}%<extra></extra>") %>%
        plotly::add_segments(x = min(ns_), xend = max(ns_),
                             y = 100 * input$sd_power, yend = 100 * input$sd_power,
                             line = list(color = "#B23B22", width = 1.5, dash = "dash"),
                             name = "Target power") %>%
        plotly::add_trace(x = PROGRAMME_FACTS$confirmed_cohort, y = 100 * here,
                          type = "scatter", mode = "markers+text",
                          marker = list(size = 13, color = "#9A5F12",
                                        line = list(color = "#fff", width = 1.5)),
                          text = paste0("Confirmed cohort: ", round(100 * here), "%"),
                          textposition = "top right",
                          textfont = list(color = "#9A5F12", size = 11),
                          name = "Confirmed cohort",
                          hovertemplate = "Confirmed cohort<br>Power %{y:.0f}%<extra></extra>") %>%
        apply_plotly_theme(x_title = "Women per arm", y_title = "Power (%)",
                           y_range = c(0, 105))
    })
  })
}
