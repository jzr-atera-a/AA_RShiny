# modules/CoreX Questions/acceptance_criteria/server.R

acceptance_criteria_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    filtered <- reactive({
      d <- ACCEPT
      if (input$phase != "Both") d <- d[d$phase == input$phase, ]
      d[d$stance %in% (input$stance %||% character(0)), ]
    })

    output$table <- DT::renderDT({
      d <- filtered()
      d$control <- sprintf("<span class='risk-badge' style='background:%s'>%s</span>", CONTROL_COL[d$control], d$control)
      d$stance <- sprintf("<span class='risk-badge' style='background:%s'>%s</span>", STANCE_COL[d$stance], d$stance)
      d <- d[, c("phase", "area", "criterion", "target", "owner", "control", "stance", "note")]
      names(d) <- c("Phase", "Area", "Criterion", "Proposed target", "Owner", "Control", "Stance", "Condition / note")
      dt_dark(d, page = 13)
    })

    output$control_plot <- plotly::renderPlotly({
      tab <- table(factor(ACCEPT$control, levels = names(CONTROL_COL)), ACCEPT$phase)
      p <- plotly::plot_ly()
      for (lv in rownames(tab)) {
        p <- p %>% plotly::add_bars(x = colnames(tab), y = as.numeric(tab[lv, ]), name = lv,
                                    marker = list(color = CONTROL_COL[[lv]]))
      }
      p %>% apply_plotly_theme(y_title = "Number of criteria", barmode = "stack")
    })

    output$evidence <- renderUI({
      ok1 <- BASE$cvrmse <= 0.15; ok2 <- abs(BASE$nmbe) <= 0.05
      tagList(
        tags$h4("Baseline model on simulated data"),
        tags$table(class = "table", style = "color:#e0e7ff;",
          tags$tr(tags$th("Statistic"), tags$th("Result"), tags$th("Target")),
          tags$tr(tags$td("CV(RMSE), held-out days"), tags$td(fmt_pct(BASE$cvrmse)), tags$td("\u2264 15%", if (ok1) icon("check"))),
          tags$tr(tags$td("NMBE, held-out days"), tags$td(fmt_pct(BASE$nmbe, 2)), tags$td("within \u00b15%", if (ok2) icon("check"))),
          tags$tr(tags$td("R\u00b2 (moisture, throughput, fuel mix)"), tags$td(formatC(BASE$r2, format = "f", digits = 2)), tags$td("reported"))),
        p(style = "font-size:12px;", "Model: daily fuel per dry tonne ~ ore moisture + throughput + LPG period, trained on 80% of days and tested on every fifth day."))
    })

    output$ladder <- renderUI({
      cols <- c(COL$light, COL$bright, COL$purple, COL$amber, COL$green)
      fluidRow(lapply(seq_len(nrow(FALLBACK)), function(i) {
        column(if (i <= 3) 4 else 6, div(class = "mint-card", style = paste0("border-top:4px solid ", cols[i], "; margin-bottom:12px; min-height:130px;"),
          tags$h5(tags$span(class = "step-num", i), " ", FALLBACK$action[i]),
          p(style = "font-size:12.5px;", FALLBACK$detail[i])))
      }))
    })
  })
}
