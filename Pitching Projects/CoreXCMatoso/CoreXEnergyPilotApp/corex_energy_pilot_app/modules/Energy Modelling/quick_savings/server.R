# modules/Energy Modelling/quick_savings/server.R

quick_savings_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    qs <- reactive(quick_savings(input$gas, input$power))

    output$total <- renderUI({
      d <- qs(); v <- sum(d$usd_yr[d$needs_sim == "No"])
      div(style = "text-align:center; padding-top:6px;", div(class = "stat-number", fmt_usd_m(v)),
          div(class = "stat-label", "per year, QS1\u2013QS4 (no simulation needed)"))
    })

    output$qs_plot <- plotly::renderPlotly({
      d <- qs(); d <- d[order(d$usd_yr), ]
      plotly::plot_ly(y = factor(d$opportunity, levels = d$opportunity), x = d$usd_yr / 1e6, type = "bar", orientation = "h",
                      marker = list(color = ifelse(d$usd_yr < 0, COL$red, ifelse(d$needs_sim == "Yes", COL$amber, COL$green))),
                      text = fmt_usd_m(d$usd_yr), textposition = "outside") %>%
        apply_plotly_theme(x_title = "US$m per year (one line)", legend = FALSE, x_range = c(min(0, d$usd_yr / 1e6) * 1.3, max(d$usd_yr / 1e6) * 1.25)) %>%
        plotly::layout(margin = list(l = 330))
    })

    output$qs_table <- DT::renderDT({
      d <- qs()
      out <- data.frame(ID = d$id, Opportunity = d$opportunity, Units = d$unit,
        `Saving` = ifelse(is.na(d$saving_pct), "trade-off", paste0(formatC(d$saving_pct, format = "f", digits = 2), "%")),
        `90% range` = ifelse(is.na(d$lo), "\u2013", paste0(formatC(d$lo, format = "f", digits = 2), "\u2013", formatC(d$hi, format = "f", digits = 2), "%")),
        `MMBTU/day` = formatC(d$mmbtu_day, format = "f", digits = 0), `US$/yr` = fmt_usd_m(d$usd_yr),
        Confidence = d$confidence, `Needs simulation` = d$needs_sim, check.names = FALSE)
      dt_dark(out)
    })

    output$crew_plot <- plotly::renderPlotly({
      x <- UNIT_HIST[UNIT_HIST$unit == input$unit & UNIT_HIST$state == "Normal" & UNIT_HIST$date < as.Date("2026-11-01"), ]
      x$band <- cut(x$tph, c(0, 125, 135, 145, 200), labels = c("< 125 t/h", "125\u2013135", "135\u2013145", "> 145"))
      plotly::plot_ly(x, x = ~band, y = ~intensity, color = ~crew, type = "box",
                      colors = c(COL$green, COL$bright, COL$purple, COL$red)) %>%
        apply_plotly_theme(x_title = "Throughput band", y_title = UNITS$metric[UNITS$unit == input$unit]) %>%
        plotly::layout(boxmode = "group") %>% suppressWarnings()
    })

    o2d <- reactive({
      x <- UNIT_HIST[UNIT_HIST$unit == "KLN1" & UNIT_HIST$state == "Normal" & UNIT_HIST$date >= as.Date("2026-06-01") & UNIT_HIST$date < as.Date("2026-11-01"), ]
      aggregate(cbind(kiln_o2_pct, intensity) ~ date, data = x, FUN = mean)
    })
    output$o2_plot <- plotly::renderPlotly({
      d <- o2d()
      plotly::plot_ly(x = d$date, y = d$kiln_o2_pct, type = "scatter", mode = "lines", name = "Kiln 1 O2 (%)", line = list(color = COL$amber)) %>%
        plotly::add_lines(y = d$intensity, name = "Kiln 1 fuel (MMBTU/t)", yaxis = "y2", line = list(color = COL$light)) %>%
        apply_plotly_theme(y_title = "Flue-gas O2, %", hovermode = "x unified") %>%
        plotly::layout(yaxis2 = list(overlaying = "y", side = "right", title = "MMBTU/t", tickfont = list(color = "#e0e7ff"), showgrid = FALSE),
                       shapes = list(list(type = "line", x0 = LPG_START, x1 = LPG_START, y0 = 0, y1 = 1, yref = "paper", line = list(color = COL$red, dash = "dot"))))
    })
    output$o2_scatter <- plotly::renderPlotly({
      x <- UNIT_HIST[UNIT_HIST$unit == "KLN1" & UNIT_HIST$state == "Normal" & UNIT_HIST$date < as.Date("2026-11-01"), ]
      x <- x[sample(nrow(x), min(1500, nrow(x))), ]
      plotly::plot_ly(x = x$kiln_o2_pct, y = x$intensity, type = "scatter", mode = "markers",
                      color = ifelse(x$date >= LPG_START, "LPG bridge", "Gas only"), colors = c(COL$light, COL$amber),
                      marker = list(size = 4, opacity = 0.5)) %>%
        apply_plotly_theme(x_title = "Flue-gas O2, %", y_title = "Kiln 1 fuel, MMBTU/dry t")
    })

    output$moist_plot <- plotly::renderPlotly({
      d <- UNIT_FITS$DRY2$data
      plotly::plot_ly(x = d$moisture_pct, y = d$intensity, type = "scatter", mode = "markers",
                      color = format(d$date, "%Y"), colors = c(COL$light, COL$purple), marker = list(size = 5, opacity = 0.6)) %>%
        plotly::add_lines(x = sort(d$moisture_pct), y = fitted(lm(intensity ~ moisture_pct, d))[order(d$moisture_pct)],
                          name = "Trend", line = list(color = COL$amber, width = 3), inherit = FALSE) %>%
        apply_plotly_theme(x_title = "Ore moisture, % (daily mean)", y_title = "Dryer 2 fuel, MMBTU/dry t")
    })
  })
}
