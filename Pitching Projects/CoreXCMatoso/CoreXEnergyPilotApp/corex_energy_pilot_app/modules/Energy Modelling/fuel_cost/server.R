# modules/Energy Modelling/fuel_cost/server.R

fuel_cost_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    fc <- reactive(fuel_cost_daily(input$p_con, input$p_imp, input$p_lpg))

    output$kpis <- renderUI({
      d <- fc(); a <- d[d$date < as.Date("2026-09-01"), ]; b <- d[d$date >= as.Date("2026-12-01"), ]
      fluidRow(
        stat_block(paste0("US$", fmt_int(mean(a$cost_tni, na.rm = TRUE))), "Fuel per t Ni, Aug 2026"),
        stat_block(paste0("US$", fmt_int(mean(b$cost_tni, na.rm = TRUE))), "Fuel per t Ni, Dec 2026"),
        stat_block(paste0("US$", fmt_int(mean(b$cost_tni - b$cost_all_contracted, na.rm = TRUE))), "Shortage premium per t Ni, Dec"),
        stat_block(fmt_usd_m(sum(d$cost)), "Drying + calcining fuel, Aug\u2013Dec"))
    })

    output$cost_plot <- plotly::renderPlotly({
      d <- fc()
      plotly::plot_ly(x = d$date) %>%
        plotly::add_lines(y = d$cost_tni, name = "Actual mix", line = list(color = COL$amber, width = 2)) %>%
        plotly::add_lines(y = d$cost_all_contracted, name = "All at contracted price", line = list(color = COL$light, dash = "dash")) %>%
        apply_plotly_theme(y_title = "US$ per t Ni", hovermode = "x unified")
    })

    output$mix_plot <- plotly::renderPlotly({
      d <- FUEL_DELIV
      plotly::plot_ly(x = d$date) %>%
        plotly::add_trace(y = d$contracted_gas, name = "Contracted gas", type = "scatter", mode = "none", stackgroup = "a", fillcolor = "rgba(74,144,226,0.7)") %>%
        plotly::add_trace(y = d$imported_gas, name = "Imported gas", type = "scatter", mode = "none", stackgroup = "a", fillcolor = "rgba(102,126,234,0.6)") %>%
        plotly::add_trace(y = d$lpg, name = "LPG", type = "scatter", mode = "none", stackgroup = "a", fillcolor = "rgba(243,156,18,0.7)") %>%
        plotly::add_lines(y = rep(16000, nrow(d)), name = "Contracted volume (16,000)", line = list(color = COL$grey, dash = "dot")) %>%
        apply_plotly_theme(y_title = "Million BTU/day", hovermode = "x unified")
    })

    output$measures <- plotly::renderPlotly({
      x <- LINE_ALL[LINE_ALL$state %in% c("Normal", "Reduced rate (gas)"), ]
      x$m <- as.Date(paste0(format(x$date, "%Y-%m"), "-01"))
      a <- aggregate(cbind(fuel_mmbtu, furnace_kwh, ni_t) ~ m, data = x, FUN = sum)
      plotly::plot_ly(x = a$m, y = a$fuel_mmbtu / a$ni_t, type = "scatter", mode = "lines+markers", name = "Fuel, MMBTU/t Ni",
                      line = list(color = COL$amber, width = 3)) %>%
        plotly::add_lines(y = a$furnace_kwh / a$ni_t / 1000, name = "Furnace power, MWh/t Ni", yaxis = "y2", line = list(color = COL$light, width = 3)) %>%
        apply_plotly_theme(y_title = "MMBTU per t Ni", hovermode = "x unified") %>%
        plotly::layout(yaxis2 = list(overlaying = "y", side = "right", title = "MWh per t Ni", showgrid = FALSE, tickfont = list(color = "#e0e7ff")))
    })

    curve <- reactive({
      g <- seq(0, 12000, by = 100)
      need <- 9000 * (1 - input$save / 100)
      a <- curtailment_scenario(g, input$lpg_cap, 9000, input$min_rate / 100)
      b <- curtailment_scenario(g, input$lpg_cap, need, input$min_rate / 100)
      list(a = a, b = b)
    })
    output$curt_plot <- plotly::renderPlotly({
      cc <- curve()
      plotly::plot_ly(x = cc$a$gas) %>%
        plotly::add_lines(y = cc$a$ni_t_day, name = "Current fuel per tonne", line = list(color = COL$light, width = 3)) %>%
        plotly::add_lines(y = cc$b$ni_t_day, name = paste0("With ", input$save, "% saving"), line = list(color = COL$green, width = 3, dash = "dash")) %>%
        apply_plotly_theme(x_title = "Gas available, million BTU/day (contracted + imported)", y_title = "Nickel, t/day", hovermode = "x unified") %>%
        plotly::layout(shapes = lapply(c(1641, 4500, 9500), function(v) list(type = "line", x0 = v, x1 = v, y0 = 0, y1 = 1, yref = "paper",
          line = list(color = COL$red, dash = "dot"))),
          annotations = list(list(x = 1641, y = 1, yref = "paper", text = "3 Dec", showarrow = FALSE, xanchor = "left", font = list(color = "#ffb3a7")),
                             list(x = 4500, y = 1, yref = "paper", text = "1 Dec", showarrow = FALSE, xanchor = "left", font = list(color = "#ffb3a7")),
                             list(x = 9500, y = 1, yref = "paper", text = "Need", showarrow = FALSE, xanchor = "left", font = list(color = "#ffb3a7"))))
    })
    output$curt_text <- renderUI({
      cc <- curve()
      f1 <- min(cc$a$gas[cc$a$ni_t_day > 0]); f2 <- min(cc$b$gas[cc$b$ni_t_day > 0])
      tags$p(style = "font-size:13px; margin-top:6px;",
        "With ", fmt_int(input$lpg_cap), " million BTU/day of LPG, the line needs at least ", tags$strong(fmt_int(f1)),
        " million BTU/day of gas to keep running; a ", input$save, "% saving lowers that to ", tags$strong(fmt_int(f2)),
        ". At 1,641 delivered on 3 December the line cannot run on contracted gas alone.")
    })
  })
}
