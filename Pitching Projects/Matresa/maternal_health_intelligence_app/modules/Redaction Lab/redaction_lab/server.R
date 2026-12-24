# modules/Redaction Lab/redaction_lab/server.R

redaction_lab_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    corpus <- reactive({
      input$run
      isolate(generate_labelled_corpus(
        n_records = input$n_records %||% 200,
        seed = input$seed %||% 4242))
    })

    run <- reactive({
      co <- corpus()
      mn <- isolate(input$model %||% "Claude Opus 5.5")
      run_redaction_route(co, model_name = mn,
                          use_model = mn != "Pattern + known values only",
                          seed = 99)
    })

    sc <- reactive(score_redaction(run()))

    # ── Headline strip ─────────────────────────────────────────────────────
    output$headline <- renderUI({
      s <- sc(); o <- s$overall
      fluidRow(
        column(3, div(style = "text-align:center;",
          div(class = "stat-number", style = "color:#2E6F66;", o$n_labels),
          div(class = "stat-label", paste0("Labelled identifiers",
              if (s$enough_labels) " (I10 met)" else " (I10 needs 300)")))),
        column(3, div(style = "text-align:center;",
          div(class = "stat-number",
              style = paste0("color:", if (o$direct_missed == 0) "#276B55" else "#B23B22", ";"),
              o$direct_missed),
          div(class = "stat-label", "Direct identifiers missed"))),
        column(3, div(style = "text-align:center;",
          div(class = "stat-number", style = "color:#9A5F12;",
              paste0(round(100 * o$recall_indirect, 1), "%")),
          div(class = "stat-label", "Indirect recall, pass mark 95%"))),
        column(3, div(style = "text-align:center;",
          div(class = "stat-number",
              style = paste0("color:", if (s$passes) "#276B55" else "#B23B22", ";"),
              if (s$passes) "PASS" else "FAIL"),
          div(class = "stat-label", "Against the I2 pass marks")))
      )
    })

    # ── Run the route ──────────────────────────────────────────────────────
    output$layer_plot <- plotly::renderPlotly({
      lc <- layer_contribution(run())
      cols <- c("3 known values" = "#276B55", "4 pattern" = "#224B4D",
                "5 model (simulated)" = "#7A6099", "missed" = "#C4452C")
      lc$layer <- factor(lc$layer, levels = rev(lc$layer))
      plotly::plot_ly(lc, x = ~n, y = ~layer, type = "bar", orientation = "h",
                      marker = list(color = unname(cols[as.character(lc$layer)]),
                                    line = list(color = "#FDFAF4", width = 0.5)),
                      text = paste0(lc$n, "  (", sprintf("%.1f", lc$pct), "%)"),
                      textposition = "outside",
                      textfont = list(color = "#22403E", size = 11),
                      hovertemplate = "%{y}: %{x} identifiers<extra></extra>") %>%
        apply_plotly_theme(x_title = "Identifiers caught", y_title = "", legend = FALSE,
                           simulated = FALSE, x_range = c(0, max(lc$n) * 1.35)) %>%
        plotly::layout(yaxis = list(title = "", automargin = TRUE,
                                    gridcolor = "rgba(0,0,0,0)",
                                    tickfont = list(color = "#22403E", size = 11)),
                       margin = list(l = 10, t = 28, b = 40))
    })

    output$layer_verdict <- renderUI({
      lc <- layer_contribution(run())
      det <- sum(lc$pct[lc$layer %in% c("3 known values", "4 pattern")])
      mdl <- lc$pct[lc$layer == "5 model (simulated)"]
      div(class = "mint-card", style = "margin-top:8px;",
        p(style = "font-size:12.5px; margin-bottom:6px;",
          tags$strong(style = "color:#22403E;", sprintf("%.0f%%", det)),
          " of identifiers are caught by the deterministic layers, before the model is called ",
          "at all. The model layer accounts for ",
          tags$strong(style = "color:#22403E;", sprintf("%.0f%%", mdl)), "."),
        p(style = "font-size:12px; color:#55736E; margin-bottom:0;",
          "That matters for sequencing: the rules can be written, tested and signed off in the ",
          "first week of January without waiting on Bedrock, and the model layer becomes a ",
          "smaller, better-defined piece of work."))
    })

    output$example_panel <- renderUI({
      r <- run(); co <- corpus()
      # Prefer a record that carries several identifiers, so the example shows work.
      counts <- table(co$labels$record_id)
      pick <- as.integer(names(counts)[which.max(counts)])
      i <- match(pick, r$redacted$record_id)
      if (is.na(i)) i <- 1
      labs <- co$labels[co$labels$record_id == pick, , drop = FALSE]
      tagList(
        p(style = "font-size:11px; color:#5A726D; margin-bottom:3px;",
          "Record ", pick, " \u00B7 ", r$redacted$text_type[i], " \u00B7 ",
          nrow(labs), " labelled identifiers"),
        div(style = paste0("background:rgba(196,69,44,0.12); border-left:3px solid #C4452C;",
                           " border-radius:6px; padding:10px; margin-bottom:8px;",
                           " font-size:12px; color:#9E3421; line-height:1.55;"),
            tags$strong("Before: "), co$corpus$text[match(pick, co$corpus$record_id)]),
        div(style = paste0("background:rgba(46,125,100,0.14); border-left:3px solid #276B55;",
                           " border-radius:6px; padding:10px; font-size:12px;",
                           " color:#1E5B46; line-height:1.55;"),
            tags$strong("After: "), r$redacted$redacted_text[i]),
        p(style = "font-size:11px; color:#5A726D; margin-top:8px; margin-bottom:0;",
          icon("rotate"), " Layer 6 re-ran the deterministic rules on the output. This record ",
          if (r$redacted$held[i]) tags$span(style = "color:#B23B22;",
            "still matched, so it is HELD and does not go in the release.")
          else tags$span(style = "color:#276B55;", "came back clean."))
      )
    })

    output$hits_table <- DT::renderDT({
      h <- run()$hits
      if (nrow(h) == 0) return(NULL)
      h <- h[order(h$record_id, h$start), c("record_id", "text_type", "layer",
                                            "category", "surface", "start", "end")]
      names(h) <- c("Record", "Text type", "Layer", "Category", "Matched text", "Start", "End")
      DT::datatable(h, rownames = FALSE, class = "compact stripe",
                    options = list(pageLength = 8, scrollX = TRUE,
                                   dom = "ftip", searchHighlight = TRUE)) %>%
        DT::formatStyle(columns = names(h), color = "#22403E",
                        backgroundColor = "transparent")
    })

    # ── Scoring ────────────────────────────────────────────────────────────
    output$verdict_panel <- renderUI({
      s <- sc(); o <- s$overall; r <- run()
      col <- if (s$passes) "#276B55" else "#C4452C"
      div(class = "verdict-panel", style = paste0("border-left-color:", col, ";"),
        fluidRow(
          column(3, kpi_tile(sprintf("%.2f%%", 100 * o$miss_rate), "Overall miss rate",
                             if (o$miss_rate < 0.01) "#276B55" else "#B23B22",
                             "claim needs under 1%")),
          column(3, kpi_tile(sprintf("%.3f", o$precision), "Precision", "#9A5F12",
                             paste0(o$n_spurious, " spurious hits"))),
          column(3, kpi_tile(o$n_held, "Records held back", "#2E6F66", "layer 7 fails closed")),
          column(3, kpi_tile(sum(s$by_type$passes), "Text types passing",
                             if (all(s$by_type$passes)) "#276B55" else "#B23B22",
                             paste0("of ", nrow(s$by_type))))
        ),
        p(style = "font-size:13px; color:#22403E; margin:10px 4px 0 4px;",
          if (s$passes)
            paste0("With ", r$model, " as the model layer, the route meets both pass marks on ",
                   "every text type over ", o$n_labels, " labelled identifiers. That supports ",
                   "proceeding to the approved live sample in the week of 19 January, subject ",
                   "to the controller decisions.")
          else
            paste0("With ", r$model, " as the model layer, the route does not meet the pass ",
                   "marks: ", o$direct_missed, " direct identifier(s) missed and ",
                   sum(!s$by_type$passes_indirect), " text type(s) below 95% on indirect. ",
                   "On the fail-closed rule this cannot proceed to live text.")))
    })

    output$recall_plot <- plotly::renderPlotly({
      b <- sc()$by_type
      b$text_type <- factor(b$text_type, levels = rev(b$text_type))
      plotly::plot_ly() %>%
        plotly::add_trace(x = 100 * b$recall_direct, y = b$text_type, type = "bar",
                          orientation = "h", name = "Direct",
                          marker = list(color = ifelse(b$passes_direct, "#276B55", "#C4452C")),
                          hovertemplate = "%{y}<br>Direct recall %{x:.1f}%<extra></extra>") %>%
        plotly::add_trace(x = 100 * b$recall_indirect, y = b$text_type, type = "bar",
                          orientation = "h", name = "Indirect",
                          marker = list(color = ifelse(b$passes_indirect, "#224B4D", "#9A5F12")),
                          hovertemplate = "%{y}<br>Indirect recall %{x:.1f}%<extra></extra>") %>%
        apply_plotly_theme(x_title = "Recall (%)", y_title = "", barmode = "group",
                           simulated = FALSE, x_range = c(0, 105)) %>%
        plotly::layout(
          shapes = list(list(type = "line", x0 = 95, x1 = 95, y0 = -0.5,
                             y1 = nrow(b) - 0.5, yref = "y",
                             line = list(color = "#9A5F12", width = 1.5, dash = "dash"))),
          yaxis = list(title = "", automargin = TRUE, gridcolor = "rgba(0,0,0,0)",
                       tickfont = list(color = "#22403E", size = 10.5)),
          margin = list(l = 10, t = 28, b = 46))
    })

    output$score_table <- renderUI({
      b <- sc()$by_type
      df <- data.frame(
        Type = b$text_type,
        Direct = paste0(b$direct_missed, " missed of ", b$n_direct),
        Indirect = paste0(sprintf("%.1f%%", 100 * b$recall_indirect),
                          " (", b$indirect_missed, " missed of ", b$n_indirect, ")"),
        Verdict = ifelse(b$passes, "have", "missing"),
        stringsAsFactors = FALSE
      )
      simple_table(df, headers = c("Text type", "Direct identifiers", "Indirect identifiers",
                                   "Pass"), status_col = "Verdict")
    })

    output$missed_panel <- renderUI({
      m <- missed_detail(run())
      if (nrow(m) == 0) {
        return(div(class = "mint-card",
          p(style = "margin-bottom:0; color:#276B55; font-size:12.5px;",
            icon("check"), " Nothing was missed in this run. Re-run with a different corpus ",
            "seed before treating that as a stable result: a single clean run over ",
            nrow(run()$labels), " identifiers is encouraging, not conclusive.")))
      }
      df <- data.frame(
        Type = m$text_type, Category = m$category,
        Class = m$class, Text = m$surface, Expected = m$expected_layer,
        stringsAsFactors = FALSE)
      tagList(
        simple_table(utils::head(df, 12),
                     headers = c("Text type", "Category", "Class", "Missed text",
                                 "Expected layer")),
        if (nrow(df) > 12) p(style = "font-size:11px; color:#5A726D;",
                             "Showing 12 of ", nrow(df), ".")
      )
    })

    # ── Model comparison ───────────────────────────────────────────────────
    compare <- reactive({
      co <- corpus()
      do.call(rbind, lapply(MODEL_PROFILES$model, function(mn) {
        r <- run_redaction_route(co, mn, use_model = mn != "Pattern + known values only",
                                 seed = 99)
        s <- score_redaction(r)
        data.frame(model = mn,
                   recall_direct = s$overall$recall_direct,
                   recall_indirect = s$overall$recall_indirect,
                   direct_missed = s$overall$direct_missed,
                   precision = s$overall$precision,
                   passes = s$passes, stringsAsFactors = FALSE)
      }))
    })

    output$model_compare <- plotly::renderPlotly({
      cmp <- compare()
      cmp$model <- factor(cmp$model, levels = rev(cmp$model))
      plotly::plot_ly() %>%
        plotly::add_trace(x = 100 * cmp$recall_direct, y = cmp$model, type = "bar",
                          orientation = "h", name = "Direct recall",
                          marker = list(color = ifelse(cmp$direct_missed == 0,
                                                       "#276B55", "#C4452C")),
                          text = ifelse(cmp$direct_missed == 0, "no misses",
                                        paste0(cmp$direct_missed, " missed")),
                          textposition = "outside",
                          textfont = list(color = "#22403E", size = 10),
                          hovertemplate = "%{y}<br>Direct recall %{x:.1f}%<extra></extra>") %>%
        plotly::add_trace(x = 100 * cmp$recall_indirect, y = cmp$model, type = "bar",
                          orientation = "h", name = "Indirect recall",
                          marker = list(color = "#224B4D"),
                          hovertemplate = "%{y}<br>Indirect recall %{x:.1f}%<extra></extra>") %>%
        apply_plotly_theme(x_title = "Recall (%)", y_title = "", barmode = "group",
                           simulated = FALSE, x_range = c(0, 118)) %>%
        plotly::layout(
          shapes = list(list(type = "line", x0 = 95, x1 = 95, y0 = -0.5, y1 = nrow(cmp) - 0.5,
                             line = list(color = "#9A5F12", width = 1.5, dash = "dash"))),
          yaxis = list(title = "", automargin = TRUE, gridcolor = "rgba(0,0,0,0)",
                       tickfont = list(color = "#22403E", size = 10.5)),
          margin = list(l = 10, t = 28, b = 46))
    })

    output$compare_table <- renderUI({
      cmp <- compare()
      ids <- MODEL_PROFILES$model_id[match(cmp$model, MODEL_PROFILES$model)]
      df <- data.frame(
        Model = paste0(cmp$model, "<br><span style='font-size:10px;color:#5A726D;'>",
                       ids, "</span>"),
        Direct = paste0(sprintf("%.1f%%", 100 * cmp$recall_direct), " (",
                        cmp$direct_missed, " missed)"),
        Indirect = sprintf("%.1f%%", 100 * cmp$recall_indirect),
        Precision = sprintf("%.3f", cmp$precision),
        Verdict = ifelse(cmp$passes, "have", "missing"),
        stringsAsFactors = FALSE)
      simple_table(df, headers = c("Model layer", "Direct recall", "Indirect recall",
                                   "Precision", "Pass marks"), status_col = "Verdict")
    })
  })
}
