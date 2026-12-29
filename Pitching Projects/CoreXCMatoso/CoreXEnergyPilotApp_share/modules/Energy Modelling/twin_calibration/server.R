# modules/Energy Modelling/twin_calibration/server.R

twin_calibration_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    st <- TWIN$stats
    st$name <- UNITS$name[match(st$unit, UNITS$unit)]
    pass_before <- abs(st$nmbe_before) <= 0.05 & st$cv_before <= 0.15

    output$kpis <- renderUI(fluidRow(
      stat_block(paste0(sum(pass_before), " / 6"), "Units within tolerance before"),
      stat_block(paste0(sum(st$pass), " / 6"), "Units within tolerance after"),
      stat_block(fmt_int(max(st$shifts)), "Replayed shifts per unit"),
      stat_block(fmt_pct(max(abs(st$nmbe_after)), 1), "Worst bias after calibration")))

    output$bias_plot <- plotly::renderPlotly({
      plotly::plot_ly(x = st$name, y = 100 * st$nmbe_before, type = "bar", name = "Bias before", marker = list(color = COL$red)) %>%
        plotly::add_bars(y = 100 * st$nmbe_after, name = "Bias after", marker = list(color = COL$green)) %>%
        apply_plotly_theme(y_title = "Modelled vs recorded bias, %") %>%
        plotly::layout(shapes = lapply(c(-5, 5), function(k) list(type = "line", x0 = -0.5, x1 = 5.5, y0 = k, y1 = k, line = list(color = COL$amber, dash = "dash"))))
    })

    output$scatter <- plotly::renderPlotly({
      x <- TWIN$data[TWIN$data$unit == input$unit, ]; r <- range(c(x$intensity, x$twin_before, x$twin_after))
      plotly::plot_ly(x = x$intensity, y = x$twin_before, type = "scatter", mode = "markers", name = "Before", marker = list(color = COL$red, size = 6, opacity = 0.7)) %>%
        plotly::add_markers(y = x$twin_after, name = "After", marker = list(color = COL$green, size = 6, opacity = 0.8)) %>%
        plotly::add_lines(x = r, y = r, name = "Perfect", line = list(color = "#ffffff", dash = "dot"), inherit = FALSE) %>%
        apply_plotly_theme(x_title = "Recorded (PI)", y_title = "Twin")
    })

    output$table <- DT::renderDT({
      d <- data.frame(Unit = st$name, Status = UNITS$status[match(st$unit, UNITS$unit)], `Replayed shifts` = st$shifts,
                      `Bias before` = fmt_pct(st$nmbe_before), `CV before` = fmt_pct(st$cv_before),
                      `Bias after` = fmt_pct(st$nmbe_after), `CV after` = fmt_pct(st$cv_after),
                      Result = sprintf("<span class='risk-badge' style='background:%s'>%s</span>", ifelse(st$pass, COL$green, COL$red), ifelse(st$pass, "Signed off", "Option B only")),
                      check.names = FALSE)
      dt_dark(d)
    })
  })
}
