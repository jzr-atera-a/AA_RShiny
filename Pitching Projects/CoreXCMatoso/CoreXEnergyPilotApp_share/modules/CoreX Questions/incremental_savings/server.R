# modules/CoreX Questions/incremental_savings/server.R

incremental_savings_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    output$rules <- DT::renderDT({
      d <- ATTRIB_RULES
      names(d) <- c("Source of change", "How it is treated", "Evidence", "Provided by")
      dt_dark(d, page = 10)
    })

    seed <- reactiveVal(11)
    observeEvent(input$reseed, seed(sample.int(1e5, 1)))

    sim <- reactive({
      mv_simulate(rec = input$rec / 100, apc = input$apc / 100, retrofit = input$retro / 100,
                  internal = input$internal / 100, moisture_shift = input$moist, days = input$days,
                  seed = seed(), switchback = isTRUE(input$switchback))
    })

    output$kpis <- renderUI({
      s <- sim()
      ci <- if (s$switchback) paste0("95% CI ", fmt_pct(s$rec_ci[1], 1), " to ", fmt_pct(s$rec_ci[2], 1)) else "no confidence interval without off periods"
      usd <- s$rec_est * CONTEXT$fuel_need * CONTEXT$gas_price * 365
      fluidRow(
        stat_block(fmt_pct(s$raw_change), "Raw change vs baseline-period average (misleading)"),
        stat_block(fmt_pct(s$total), "Saving vs adjusted baseline (all causes)"),
        stat_block(fmt_pct(s$rec_est), paste0("Attributable to advice when on (true ", fmt_pct(s$rec_true), "); ", ci)),
        stat_block(fmt_usd_m(usd), "Annual value of the attributable saving, one line"))
    })

    output$waterfall <- plotly::renderPlotly({
      s <- sim()
      lab <- c("Saving vs adjusted baseline", "Retrofit (NRA)", "APC retune (NRA)", "Internal initiatives (NRA)",
               "Attributable to advice (period avg)", "Unexplained residual")
      val <- 100 * c(s$total, -s$nra[["retrofit"]], -s$nra[["apc"]], -s$nra[["internal"]], NA, NA)
      val[5] <- 100 * s$rec_period; val[6] <- 100 * s$residual
      meas <- c("absolute", "relative", "relative", "relative", "absolute", "absolute")
      plotly::plot_ly(type = "waterfall", x = factor(lab, levels = lab), y = val, measure = meas,
                      text = paste0(formatC(val, format = "f", digits = 2), "%"), textposition = "outside",
                      connector = list(line = list(color = "rgba(255,255,255,0.3)")),
                      increasing = list(marker = list(color = COL$green)), decreasing = list(marker = list(color = COL$red)),
                      totals = list(marker = list(color = COL$bright))) %>%
        apply_plotly_theme(y_title = "% of baseline fuel", legend = FALSE,
                           y_range = c(min(0, val, na.rm = TRUE) - 0.6, max(val, na.rm = TRUE) + 0.8)) %>%
        plotly::layout(xaxis = list(categoryorder = "array", categoryarray = lab, tickfont = list(size = 10, color = "#e0e7ff")),
                       margin = list(b = 90))
    })

    output$onoff <- plotly::renderPlotly({
      s <- sim(); rp <- s$rp
      adj <- 100 * (rp$resid_pct - (s$nra[["apc"]] + s$nra[["internal"]]) - (input$retro / 100) * rp$retro_on)
      grp <- ifelse(rp$advice_on, "Advice on", "Advice off")
      plotly::plot_ly(x = grp, y = adj, type = "box", boxpoints = "all", jitter = 0.4, pointpos = 0,
                      color = grp, colors = c("Advice off" = COL$grey, "Advice on" = COL$green)) %>%
        apply_plotly_theme(y_title = "Daily saving after NRAs, %", legend = FALSE,
                           title = if (s$switchback) paste0("Difference ", fmt_pct(s$rec_est), " (p = ", formatC(s$p, format = "g", digits = 2), ")") else "No off periods \u2013 no comparison")
    })

    output$bva <- plotly::renderPlotly({
      s <- sim(); rp <- s$rp
      se <- summary(BASE$full)$sigma
      on <- rp$advice_on
      shapes <- lapply(which(on), function(i) list(type = "rect", x0 = rp$date[i] - 0.5, x1 = rp$date[i] + 0.5,
        y0 = 0, y1 = 1, yref = "paper", fillcolor = "rgba(39,174,96,0.12)", line = list(width = 0)))
      plotly::plot_ly(x = rp$date) %>%
        plotly::add_ribbons(ymin = rp$pred - 1.96 * se, ymax = rp$pred + 1.96 * se, name = "Baseline 95% band",
                            fillcolor = "rgba(126,200,227,0.18)", line = list(color = "transparent")) %>%
        plotly::add_lines(y = rp$pred, name = "Adjusted baseline", line = list(color = COL$light, dash = "dash")) %>%
        plotly::add_markers(y = rp$actual, name = "Actual", marker = list(color = ifelse(on, COL$green, COL$amber), size = 7)) %>%
        apply_plotly_theme(y_title = "Fuel, MMBTU per dry tonne", hovermode = "x unified") %>%
        plotly::layout(shapes = shapes)
    })
  })
}
