# modules/Phase 2 Results/performance_metrics/server.R

performance_metrics_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    pm <- performance_metrics(); ft <- unit_fit_table()
    scol <- c(Met = COL$green, "On track" = COL$bright, Reported = COL$purple, "At risk" = COL$red)

    output$kpis <- renderUI(fluidRow(
      stat_block(paste0(sum(pm$status == "Met"), " / ", nrow(pm)), "Metrics met"),
      stat_block(fmt_pct(FUELM$on_effect), "Fuel saving when advice on"),
      stat_block(fmt_pct(FUELM$fsu, 0), "Savings uncertainty (limit 50%)"),
      stat_block(paste0(sum(TWIN$stats$pass), " / 6"), "Twin units calibrated")))

    output$status_plot <- plotly::renderPlotly({
      t <- table(factor(pm$status, levels = names(scol)))
      plotly::plot_ly(labels = names(t), values = as.numeric(t), type = "pie", hole = 0.55,
                      marker = list(colors = unname(scol)), textinfo = "label+value") %>%
        plotly::layout(paper_bgcolor = "rgba(0,0,0,0)", font = list(color = "#e0e7ff"), showlegend = FALSE, margin = list(t = 10, b = 10)) %>%
        plotly::config(displaylogo = FALSE)
    })

    output$unit_plot <- plotly::renderPlotly({
      plotly::plot_ly(x = ft$name, y = 100 * ft$cvrmse, type = "scatter", mode = "markers", name = "Baseline CV(RMSE)", marker = list(size = 12, color = COL$bright)) %>%
        plotly::add_markers(x = UNITS$name[match(TWIN$stats$unit, UNITS$unit)], y = 100 * TWIN$stats$cv_after, name = "Twin CV after calibration", marker = list(size = 12, color = COL$green, symbol = "diamond")) %>%
        apply_plotly_theme(y_title = "CV(RMSE), %", y_range = c(0, 16), title = "Model accuracy by unit (limit 15%)") %>%
        plotly::layout(xaxis = list(categoryorder = "array", categoryarray = ft$name),
                       shapes = list(list(type = "line", x0 = -0.5, x1 = 5.5, y0 = 15, y1 = 15, line = list(color = COL$red, dash = "dash"))))
    })

    output$table <- DT::renderDT({
      d <- pm
      d$status <- sprintf("<span class='risk-badge' style='background:%s'>%s</span>", scol[d$status], d$status)
      names(d) <- c("Stage", "Metric", "Target", "Result (simulated)", "Status"); dt_dark(d, page = 15)
    })
  })
}
