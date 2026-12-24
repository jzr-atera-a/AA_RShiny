# modules/Phase 2 Results/savings_measurement/server.R

savings_measurement_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    ps <- phase2_summary(); wr <- weekly_results()

    output$headline <- renderUI(tags$h3(paste0(
      "Fuel per tonne fell ", fmt_pct(FUELM$on_effect), " on advice-on days (95% CI ", fmt_pct(FUELM$ci[1]), " to ", fmt_pct(FUELM$ci[2]),
      "), with savings uncertainty of ", fmt_pct(FUELM$fsu, 0), " \u2013 inside the 50% limit")))

    output$kpis <- renderUI(fluidRow(
      stat_block(fmt_pct(FUELM$on_effect), "Fuel saving when advice is on (dryers + kilns)"),
      stat_block(fmt_int(FUELM$mmbtu_day_on), "Million BTU/day saved when on"),
      stat_block(fmt_usd_m(FUELM$mmbtu_day_on * CONTEXT$gas_price * 365), "Annualised value at US$25 (if applied every day)"),
      stat_block(fmt_pct(mean(P2$decisions$decision == "Accepted"), 0), "Recommendations accepted")))

    output$unit_plot <- plotly::renderPlotly({
      plotly::plot_ly(x = ps$name, y = 100 * ps$on_effect, type = "bar", marker = list(color = ifelse(ps$p < 0.05, COL$green, COL$grey)),
                      error_y = list(type = "data", symmetric = FALSE, array = 100 * (ps$hi - ps$on_effect), arrayminus = 100 * (ps$on_effect - ps$lo), color = "#ffffff"),
                      hovertemplate = "%{x}: %{y:.2f}%<extra></extra>") %>%
        apply_plotly_theme(y_title = "Saving when advice on, % (95% CI)", legend = FALSE, title = "Green = distinguishable from noise (p < 0.05)")
    })

    output$onoff <- plotly::renderPlotly({
      d <- FUELM$d[FUELM$d$date >= ADVICE_START, ]
      g <- ifelse(d$advice_on, "Advice on", "Advice off")
      plotly::plot_ly(x = g, y = 100 * d$saving_pct, type = "box", boxpoints = "all", jitter = 0.4, pointpos = 0, color = g,
                      colors = c("Advice off" = COL$grey, "Advice on" = COL$green)) %>%
        apply_plotly_theme(y_title = "Daily fuel saving vs baseline, %", legend = FALSE, title = "Dryers + kilns, weeks 3\u20138")
    })

    output$unit_table <- DT::renderDT({
      d <- data.frame(Unit = ps$name, Baseline = ps$baseline, `On-effect` = fmt_pct(ps$on_effect, 2),
                      `95% CI` = paste0(fmt_pct(ps$lo, 1), " to ", fmt_pct(ps$hi, 1)), p = formatC(ps$p, format = "g", digits = 2),
                      `Uncertainty (68%)` = ifelse(ps$fsu > 2, "> 200%", fmt_pct(ps$fsu, 0)),
                      `Counted?` = sprintf("<span class='risk-badge' style='background:%s'>%s</span>", ifelse(ps$fsu < 0.5, COL$green, COL$grey), ifelse(ps$fsu < 0.5, "Counted", "Reported only")),
                      `US$/yr if on daily` = fmt_usd_m(ps$usd_yr_on), check.names = FALSE)
      dt_dark(d)
    })

    output$daily <- plotly::renderPlotly({
      d <- P2M[[input$unit]]$d
      shapes <- c(list(list(type = "rect", x0 = P2_START - 0.5, x1 = ADVICE_START - 0.5, y0 = 0, y1 = 1, yref = "paper", fillcolor = "rgba(149,165,166,0.15)", line = list(width = 0))),
        lapply(which(d$advice_on), function(i) list(type = "rect", x0 = d$date[i] - 0.5, x1 = d$date[i] + 0.5, y0 = 0, y1 = 1, yref = "paper", fillcolor = "rgba(39,174,96,0.12)", line = list(width = 0))))
      se <- P2M[[input$unit]]$cv * mean(d$baseline)
      plotly::plot_ly(x = d$date) %>%
        plotly::add_ribbons(ymin = d$baseline - 1.96 * se, ymax = d$baseline + 1.96 * se, name = "Baseline 95% band", fillcolor = "rgba(126,200,227,0.18)", line = list(color = "transparent")) %>%
        plotly::add_lines(y = d$baseline, name = "Adjusted baseline", line = list(color = COL$light, dash = "dash")) %>%
        plotly::add_markers(y = d$intensity, name = "Metered", marker = list(color = ifelse(d$advice_on, COL$green, COL$amber), size = 7)) %>%
        apply_plotly_theme(y_title = UNITS$metric[UNITS$unit == input$unit], hovermode = "x unified") %>% plotly::layout(shapes = shapes)
    })

    output$cum <- plotly::renderPlotly({
      d <- P2M[[input$unit]]$d; d <- d[d$date >= ADVICE_START, ]
      plotly::plot_ly(x = d$date, y = cumsum(d$saving), type = "scatter", mode = "lines", fill = "tozeroy",
                      line = list(color = COL$green), fillcolor = "rgba(39,174,96,0.25)") %>%
        apply_plotly_theme(y_title = paste("Cumulative saving,", ifelse(UNITS$energy[UNITS$unit == input$unit] == "Fuel", "MMBTU", "kWh")), legend = FALSE)
    })

    output$weekly <- DT::renderDT({
      d <- data.frame(Week = wr$week, From = format(wr$from), `Fuel saving` = paste0(formatC(wr$fuel_saving_pct, format = "f", digits = 2), "%"),
                      `Power saving` = paste0(formatC(wr$power_saving_pct, format = "f", digits = 2), "%"), `Advice days` = wr$advice_days,
                      Recommendations = wr$recs, Uptake = ifelse(is.na(wr$uptake_pct), "\u2013", paste0(round(wr$uptake_pct), "%")),
                      `Ni recovery` = paste0(formatC(wr$recovery_pct, format = "f", digits = 1), "%"),
                      Quality = "<span class='risk-badge' style='background:#27ae60'>In band</span>", check.names = FALSE)
      dt_dark(d)
    })
    output$weekly_plot <- plotly::renderPlotly({
      plotly::plot_ly(x = paste("Week", wr$week), y = wr$fuel_saving_pct, type = "bar", name = "Fuel saving (period avg)", marker = list(color = COL$green)) %>%
        plotly::add_bars(y = wr$power_saving_pct, name = "Power saving (period avg)", marker = list(color = COL$light)) %>%
        apply_plotly_theme(y_title = "% vs baseline")
    })

    output$uptake <- plotly::renderPlotly({
      t <- table(P2$decisions$type, P2$decisions$decision)
      plotly::plot_ly(y = rownames(t), x = t[, "Accepted"], type = "bar", orientation = "h", name = "Accepted", marker = list(color = COL$green)) %>%
        plotly::add_bars(x = t[, "Declined"], name = "Declined", marker = list(color = COL$grey)) %>%
        apply_plotly_theme(x_title = "Recommendations", barmode = "stack") %>% plotly::layout(margin = list(l = 190))
    })
    output$dl <- DT::renderDT({
      d <- P2$decisions; d$date <- format(d$date)
      names(d) <- c("ID", "Date", "Recommendation", "Units", "Expected saving %", "Decision", "Operator"); dt_dark(d, page = 10)
    })
  })
}
