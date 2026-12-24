# modules/Energy Modelling/energy_baseline/server.R

energy_baseline_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    ft <- unit_fit_table()

    output$kpis <- renderUI(fluidRow(
      stat_block(paste0(sum(ft$pass), " / 6"), "Unit baselines within limits"),
      stat_block(fmt_pct(max(ft$cvrmse)), "Worst CV(RMSE) (limit 15%)"),
      stat_block(fmt_pct(max(abs(ft$nmbe)), 2), "Worst |NMBE| (limit 5%)"),
      stat_block(fmt_int(sum(ft$days)), "Unit-days of normal operation used")))

    output$acc_plot <- plotly::renderPlotly({
      plotly::plot_ly(x = ft$name, y = 100 * ft$cvrmse, type = "bar", name = "CV(RMSE)", marker = list(color = COL$bright)) %>%
        plotly::add_bars(y = 100 * abs(ft$nmbe), name = "|NMBE|", marker = list(color = COL$purple)) %>%
        apply_plotly_theme(y_title = "% of mean (held-out days)", y_range = c(0, 16)) %>%
        plotly::layout(shapes = list(
          list(type = "line", x0 = -0.5, x1 = 5.5, y0 = 15, y1 = 15, line = list(color = COL$red, dash = "dash")),
          list(type = "line", x0 = -0.5, x1 = 5.5, y0 = 5, y1 = 5, line = list(color = COL$amber, dash = "dot"))),
          annotations = list(list(x = 5.4, y = 15, text = "CV limit 15%", showarrow = FALSE, yshift = 8, font = list(color = "#ffb3a7")),
                             list(x = 5.4, y = 5, text = "NMBE limit 5%", showarrow = FALSE, yshift = 8, font = list(color = "#ffd28a"))))
    })

    output$fit_table <- DT::renderDT({
      d <- data.frame(Unit = ft$name, Status = ft$status, Metric = ft$metric, `Mean` = formatC(ft$mean, format = "f", digits = 3),
                      R2 = formatC(ft$r2, format = "f", digits = 2), `CV(RMSE)` = fmt_pct(ft$cvrmse), NMBE = fmt_pct(ft$nmbe, 2),
                      Test = sprintf("<span class='risk-badge' style='background:%s'>%s</span>", ifelse(ft$pass, COL$green, COL$red), ifelse(ft$pass, "Pass", "Fail")),
                      check.names = FALSE)
      dt_dark(d)
    })

    output$unit_title <- renderUI({
      u <- UNITS[UNITS$unit == input$unit, ]
      tags$h3(paste0(u$name, ": ", deparse(UNIT_FORMULA[[u$unit]][[3]])), style = "font-size:17px;")
    })

    output$pred_plot <- plotly::renderPlotly({
      f <- UNIT_FITS[[input$unit]]; y <- f$data$intensity[f$test]
      r <- range(c(y, f$pred_test))
      plotly::plot_ly(x = f$pred_test, y = y, type = "scatter", mode = "markers", marker = list(color = COL$light, size = 7, opacity = 0.8),
                      hovertemplate = "Predicted %{x:.3f}<br>Metered %{y:.3f}<extra></extra>") %>%
        plotly::add_lines(x = r, y = r, line = list(color = COL$amber, dash = "dash"), inherit = FALSE, showlegend = FALSE) %>%
        apply_plotly_theme(x_title = "Predicted", y_title = paste("Metered,", UNITS$metric[UNITS$unit == input$unit]), legend = FALSE,
                           title = paste0("Held-out days: CV(RMSE) ", fmt_pct(f$cvrmse), ", NMBE ", fmt_pct(f$nmbe, 2)))
    })

    output$drv_plot <- plotly::renderPlotly({
      d <- driver_effects(input$unit)
      plotly::plot_ly(y = d$driver, x = d$effect_pct, type = "bar", orientation = "h",
                      error_x = list(type = "data", array = d$ci, color = "#ffffff"),
                      marker = list(color = ifelse(d$effect_pct > 0, COL$red, COL$green))) %>%
        apply_plotly_theme(x_title = "Effect on energy per tonne, %", legend = FALSE) %>% plotly::layout(margin = list(l = 210))
    })

    output$drv_table <- DT::renderDT({
      d <- driver_effects(input$unit)
      d$effect_pct <- paste0(formatC(d$effect_pct, format = "f", digits = 2), "%"); d$ci <- paste0("\u00b1", formatC(d$ci, format = "f", digits = 2), "%")
      names(d) <- c("Driver", "Effect on intensity", "95% interval"); dt_dark(d)
    })

    output$cc <- plotly::renderPlotly({
      f <- UNIT_FITS[[input$unit_cc]]; d <- f$data
      r <- 100 * (d$intensity - d$pred) / d$pred; s <- sd(r)
      out <- abs(r) > 3 * s
      plotly::plot_ly(x = d$date, y = r, type = "scatter", mode = "lines+markers", line = list(color = "rgba(126,200,227,0.6)", width = 1),
                      marker = list(size = ifelse(out, 8, 3), color = ifelse(out, COL$red, COL$light))) %>%
        apply_plotly_theme(y_title = "Residual, % of baseline", legend = FALSE,
                           title = paste0(sum(out), " day(s) outside \u00b13\u03c3 for the data-quality log")) %>%
        plotly::layout(shapes = lapply(c(-3, 0, 3), function(k) list(type = "line", x0 = min(d$date), x1 = max(d$date), y0 = k * s, y1 = k * s,
          line = list(color = if (k == 0) "rgba(255,255,255,0.4)" else COL$red, dash = "dot"))))
    })

    output$states <- plotly::renderPlotly({
      x <- UNIT_HIST[UNIT_HIST$unit == input$unit_cc, ]
      tb <- table(x$state)
      plotly::plot_ly(x = as.numeric(tb), y = names(tb), type = "bar", orientation = "h",
                      marker = list(color = ifelse(names(tb) == "Normal", COL$green, COL$amber))) %>%
        apply_plotly_theme(x_title = "Shifts (Jan 2025 \u2013 Dec 2026)", legend = FALSE, title = "Operating states: only 'Normal' enters the baseline") %>%
        plotly::layout(margin = list(l = 150), xaxis = list(type = "log"))
    })
  })
}
