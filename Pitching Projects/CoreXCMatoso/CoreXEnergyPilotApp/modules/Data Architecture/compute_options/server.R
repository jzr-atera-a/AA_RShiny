# modules/Data Architecture/compute_options/server.R

detect_days <- function(interval, noise, tau, effect, sp = 100 * BASE$cvrmse) {
  n <- 1440 / interval; rho <- exp(-interval / tau)
  n_eff <- n * (1 - rho) / (1 + rho)
  sd_day <- sqrt(sp^2 + (noise / sqrt(n_eff))^2)
  2 * (2.8 * sd_day / effect)^2
}

compute_options_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    output$gantt <- plotly::renderPlotly({
      J <- data.frame(job = c("Data feed and checks", "Baselines applied", "Scenario run (X17)", "Optimisation and checks", "Ranked changes (X18)",
                              "Decision Log reconcile (X19)", "Weekly measurement", "Weekly report (X20)"),
                      day = c(1, 1, 2, 2, 3, 4, 5, 5), start = c(6, 8, 12, 13, 14, 9, 8, 11), end = c(8, 9, 13, 17, 17, 12, 11, 12),
                      who = c("Digital2win", "Atera", "Digital2win", "Modelling lead", "Atera", "Atera", "Atera", "Atera"), stringsAsFactors = FALSE)
      dn <- c("Mon (and daily)", "Tue", "Wed", "Thu", "Fri")
      cols <- c(Digital2win = COL$bright, Atera = COL$green, `Modelling lead` = COL$purple)
      p <- plotly::plot_ly()
      for (w in names(cols)) { d <- J[J$who == w, ]
        p <- plotly::add_segments(p, x = (d$day - 1) * 24 + d$start, xend = (d$day - 1) * 24 + d$end, y = d$job, yend = d$job, name = w,
                                  line = list(color = cols[[w]], width = 14), hovertext = paste0(d$job, ": ", dn[d$day], " ", d$start, ":00\u2013", d$end, ":00"), hoverinfo = "text") }
      p %>% apply_plotly_theme(title = "Indicative timing of the weekly jobs (hours from Monday 00:00)") %>%
        plotly::layout(xaxis = list(tickvals = (0:4) * 24 + 12, ticktext = dn, range = c(0, 120)), yaxis = list(categoryorder = "array", categoryarray = rev(J$job)),
                       margin = list(l = 190, t = 40))
    })
    iv <- reactive(as.numeric(input$interval))
    output$kpis <- renderUI({
      rows <- input$tags * 1440 / iv(); gb <- rows * 365 * input$bytes / 1e9
      d_now <- detect_days(iv(), input$noise, input$tau, input$effect); d_min <- detect_days(1, input$noise, input$tau, input$effect)
      fluidRow(stat_block(fmt_int(rows), "Values per day"), stat_block(if (gb < 1) paste0(formatC(gb * 1000, format = "f", digits = 0), " MB") else paste0(formatC(gb, format = "f", digits = 1), " GB"), "Stored per year"),
               stat_block(ceiling(d_now), "Days per arm to prove it"), stat_block(paste0(fmt_pct(1 - d_min / d_now, 0)), "Days saved by 1-minute reads"))
    })
    output$days_plot <- plotly::renderPlotly({
      iv_all <- c(1, 2, 5, 10, 15, 30, 60, 120, 240)
      d <- vapply(iv_all, detect_days, 0, noise = input$noise, tau = input$tau, effect = input$effect)
      plotly::plot_ly(x = iv_all, y = d, type = "scatter", mode = "lines+markers", line = list(color = COL$amber, width = 3), marker = list(size = 8),
                      hovertemplate = "every %{x} min: %{y:.0f} days per arm<extra></extra>") %>%
        apply_plotly_theme(title = "Days needed in advice-on and in advice-off to prove the saving", x_title = "Sampling interval (minutes, log scale)", y_title = "Days per arm", legend = FALSE) %>%
        plotly::layout(xaxis = list(type = "log"), yaxis = list(rangemode = "tozero"), margin = list(t = 40),
                       shapes = list(list(type = "line", x0 = iv(), x1 = iv(), yref = "paper", y0 = 0, y1 = 1, line = list(color = "#fff", dash = "dot"))))
    })
    output$vol_plot <- plotly::renderPlotly({
      tg <- seq(18, 500, length.out = 40); p <- plotly::plot_ly()
      cols <- c(`1` = COL$red, `5` = COL$amber, `15` = COL$bright, `60` = COL$green)
      for (i in names(cols)) p <- plotly::add_lines(p, x = tg, y = tg * 1440 / as.numeric(i) * 365 * input$bytes / 1e9, name = paste("every", i, "min"),
                                                    line = list(color = cols[[i]], width = 2.5))
      p %>% apply_plotly_theme(title = "Storage per year by number of tags read", y_title = "GB per year") %>%
        plotly::layout(margin = list(t = 40))
    })
  })
}
