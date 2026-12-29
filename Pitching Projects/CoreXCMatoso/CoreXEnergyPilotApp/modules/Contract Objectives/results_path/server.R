# modules/Contract Objectives/results_path/server.R

results_path_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    cr <- contract_result(); d <- cr$days
    at7 <- d$cum_pct[max(which(d$date <= as.Date("2027-05-07")))]

    output$headline <- renderUI(tags$h3(paste0(
      "Simulated result ", formatC(cr$result_pct, format = "f", digits = 2), "%: the 1% milestone is met with room to spare; ",
      formatC(5 - cr$result_pct, format = "f", digits = 1), " points short of the 5% target")))

    output$kpis <- renderUI(fluidRow(
      stat_block(paste0(formatC(cr$result_pct, format = "f", digits = 2), "%"), "Verified Net Savings (simulated)"),
      stat_block(cr$n_days, "Counted days (Accepted Recommendation in use)"),
      stat_block(fmt_pct(cr$fsu, 0), "Uncertainty of the total (limit 50%)"),
      stat_block(paste0(formatC(at7, format = "f", digits = 2), "%"), "Result to date on 7 May (milestone 4: \u2265 1%)")))

    output$path_plot <- plotly::renderPlotly({
      plotly::plot_ly(x = d$date, y = d$cum_pct, type = "scatter", mode = "lines+markers", name = "Cumulative result",
                      line = list(color = COL$green, width = 3), marker = list(size = 6)) %>%
        plotly::add_lines(x = range(d$date), y = c(1, 1), name = "1% committed", line = list(color = COL$amber, dash = "dash")) %>%
        plotly::add_lines(x = range(d$date), y = c(5, 5), name = "5% target", line = list(color = COL$purple, dash = "dash")) %>%
        plotly::add_markers(x = as.Date("2027-05-07"), y = at7, name = "Milestone 4 (7 May)", marker = list(size = 14, color = COL$amber, symbol = "star")) %>%
        apply_plotly_theme(y_title = "Verified Net Savings, % of fuel cost", y_range = c(0, 6), hovermode = "x unified")
    })

    output$daily_plot <- plotly::renderPlotly({
      plotly::plot_ly(x = d$date, y = 100 * d$value / d$base_cost, type = "bar", marker = list(color = COL$light),
                      hovertemplate = "%{x}: %{y:.2f}%<extra></extra>") %>%
        apply_plotly_theme(y_title = "Daily result, %", legend = FALSE, title = "Each counted day")
    })

    fam <- reactive({
      f <- change_families(); if (!isTRUE(input$new)) f <- f[f$in_pilot, ]
      f$expected <- f$potential * input$uptake / 100; f
    })
    output$route_kpi <- renderUI({
      f <- fam(); tot <- sum(f$expected); need <- 100 * 5 / sum(f$potential)
      div(style = "text-align:center;", div(class = "stat-number", paste0(formatC(tot, format = "f", digits = 2), "%")),
          div(class = "stat-label", "Expected Net Savings at this uptake"),
          div(class = "stat-label", if (need <= 100) paste0("5% needs ", round(need), "% uptake with these changes") else "5% is out of reach with these changes alone"))
    })
    output$route_plot <- plotly::renderPlotly({
      f <- fam(); f <- f[order(-f$expected), ]
      lab <- c(f$family, "Expected result")
      plotly::plot_ly(type = "waterfall", x = factor(lab, levels = lab), y = c(f$expected, 0),
                      measure = c(rep("relative", nrow(f)), "total"),
                      text = c(paste0("+", formatC(f$expected, format = "f", digits = 2), "%"), paste0(formatC(sum(f$expected), format = "f", digits = 2), "%")),
                      textposition = "outside", connector = list(line = list(color = "rgba(255,255,255,0.3)")),
                      increasing = list(marker = list(color = COL$green)), totals = list(marker = list(color = COL$bright))) %>%
        apply_plotly_theme(y_title = "% of drying and calcining fuel cost", legend = FALSE, y_range = c(0, 6.2)) %>%
        plotly::layout(xaxis = list(categoryorder = "array", categoryarray = lab, tickfont = list(size = 10, color = "#e0e7ff")),
                       shapes = list(list(type = "line", x0 = -0.5, x1 = length(lab) - 0.5, y0 = 1, y1 = 1, line = list(color = COL$amber, dash = "dash")),
                                     list(type = "line", x0 = -0.5, x1 = length(lab) - 0.5, y0 = 5, y1 = 5, line = list(color = COL$purple, dash = "dash"))),
                       annotations = list(list(x = length(lab) - 0.6, y = 1, text = "1% committed", showarrow = FALSE, yshift = 9, font = list(color = "#ffd28a")),
                                          list(x = length(lab) - 0.6, y = 5, text = "5% target", showarrow = FALSE, yshift = 9, font = list(color = "#c9b8ff"))),
                       margin = list(b = 120))
    })
    output$families <- DT::renderDT({
      f <- change_families()
      out <- data.frame(`Change family` = f$family, `Potential at full uptake` = paste0(formatC(f$potential, format = "f", digits = 2), "%"),
                        `In the pilot` = ifelse(f$in_pilot, "Yes", "Not yet"), Source = f$source, check.names = FALSE)
      dt_dark(out)
    })

    wf <- function(base, saved, ded, title) {
      lab <- c("Energy and fuel saved", "Less: losses caused", "Net Savings")
      v <- c(saved, -ded, 0)
      plotly::plot_ly(type = "waterfall", x = factor(lab, levels = lab), y = v, measure = c("relative", "relative", "total"),
                      text = c(paste0("US$", fmt_int(saved)), paste0("-US$", fmt_int(ded)), paste0("US$", fmt_int(saved - ded))),
                      textposition = "outside", increasing = list(marker = list(color = COL$green)), decreasing = list(marker = list(color = COL$red)),
                      totals = list(marker = list(color = COL$bright))) %>%
        apply_plotly_theme(y_title = "US$ per day", legend = FALSE, y_range = c(0, max(saved, 0.05 * base) * 1.35),
                           title = paste0(title, ": ", formatC(100 * (saved - ded) / base, format = "f", digits = 2), "% of US$", fmt_int(base))) %>%
        plotly::layout(shapes = list(
          list(type = "line", x0 = -0.5, x1 = 2.5, y0 = 0.01 * base, y1 = 0.01 * base, line = list(color = COL$amber, dash = "dash")),
          list(type = "line", x0 = -0.5, x1 = 2.5, y0 = 0.05 * base, y1 = 0.05 * base, line = list(color = COL$purple, dash = "dash"))))
    }
    output$example_plot <- plotly::renderPlotly(wf(237500, 2650, 175, "Contract worked example"))
    output$sim_plot <- plotly::renderPlotly(wf(cr$avg_base_day, cr$energy_value / cr$n_days, cr$deductions / cr$n_days, "Simulated average counted day"))
    output$rules <- DT::renderDT({ d <- MEAS_RULES; names(d) <- c("Rule", "Schedule 5, Part A"); dt_dark(d) })

    ms_status <- function() {
      f <- change_families(); m1 <- sum(f$potential)
      first <- sum(f$potential[f$family %in% c("Kiln burner / O2 retune", "Kiln feed-rate balance")])
      c(paste0("Estimated ", formatC(m1, format = "f", digits = 1), "% \u2013 met"),
        paste0("Uncertainty ", fmt_pct(cr$fsu, 0), " of the total \u2013 provable"),
        paste0("First changes ", formatC(first, format = "f", digits = 1), "% estimated \u2013 met"),
        paste0(formatC(at7, format = "f", digits = 2), "% to date \u2013 ", if (at7 >= 1) "met" else "recovery plan"),
        paste0(nrow(weekly_results()), " weekly results issued"))
    }
    output$ms_plot <- plotly::renderPlotly({
      m <- MILESTONES_D2
      plotly::plot_ly(x = m$date, y = rep(1, nrow(m)), type = "scatter", mode = "markers+text", text = paste0("M", m$no, "<br>", m$when),
                      textposition = "top center", marker = list(size = 22, color = c(COL$bright, COL$bright, COL$purple, COL$amber, COL$green)),
                      textfont = list(color = "#ffffff"), hovertext = m$show, hoverinfo = "text") %>%
        plotly::add_lines(x = range(m$date), y = c(1, 1), line = list(color = "rgba(255,255,255,0.3)"), inherit = FALSE) %>%
        apply_plotly_theme(legend = FALSE, y_range = c(0.6, 1.8)) %>%
        plotly::layout(yaxis = list(visible = FALSE), xaxis = list(type = "date", title = ""),
                       shapes = list(list(type = "line", x0 = as.Date("2027-04-03"), x1 = as.Date("2027-04-03"), y0 = 0, y1 = 1, yref = "paper", line = list(color = COL$amber, dash = "dot"))),
                       annotations = list(list(x = as.Date("2027-04-03"), y = 0.05, yref = "paper", text = "Phase 1 | Phase 2", showarrow = FALSE, font = list(color = "#ffd28a"))))
    })
    output$ms_table <- DT::renderDT({
      m <- MILESTONES_D2
      out <- data.frame(`#` = m$no, When = m$when, `What must be shown` = m$show, `Digital2win brings` = m$d2w, `Atera brings` = m$atera,
                        `Simulated status` = ms_status(), check.names = FALSE)
      dt_dark(out)
    })
  })
}
