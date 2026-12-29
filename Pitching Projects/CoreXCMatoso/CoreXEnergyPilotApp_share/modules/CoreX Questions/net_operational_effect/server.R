# modules/CoreX Questions/net_operational_effect/server.R

net_operational_effect_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    led <- reactive({
      net_ledger(input$fuel, input$power, input$thru, input$recov, input$offspec, input$other %||% 0,
                 CONTEXT$gas_price, input$power_price %||% 90, input$ni_price %||% 15000, input$margin %||% 0.35)
    })

    output$net_kpi <- renderUI({
      l <- led(); gross <- sum(l$items[l$items > 0]); pen <- sum(l$items[l$items < 0])
      verdict <- if (l$net > 0) "Counts as a net saving" else "Does NOT count \u2013 side effects exceed the energy saving"
      fluidRow(
        stat_block(fmt_usd_m(gross), "Gross energy value per year"),
        stat_block(fmt_usd_m(pen), "Side effects per year"),
        stat_block(fmt_usd_m(l$net), "Net value per year"),
        column(3, div(style = "text-align:center; padding-top:10px;",
          tags$span(class = "risk-badge", style = paste0("background:", if (l$net > 0) COL$green else COL$red, "; font-size:12px;"), verdict))))
    })

    output$ledger <- plotly::renderPlotly({
      l <- led(); v <- l$items / 1e6
      lab <- c(names(v), "Net value")
      plotly::plot_ly(type = "waterfall", x = factor(lab, levels = lab), y = c(v, NA),
                      measure = c(rep("relative", length(v)), "total"),
                      text = c(ifelse(abs(v) < 0.005, "", paste0(formatC(v, format = "f", digits = 2), "m")), paste0(formatC(l$net / 1e6, format = "f", digits = 2), "m")),
                      textposition = "outside",
                      connector = list(line = list(color = "rgba(255,255,255,0.3)")),
                      increasing = list(marker = list(color = COL$green)), decreasing = list(marker = list(color = COL$red)),
                      totals = list(marker = list(color = COL$bright))) %>%
        apply_plotly_theme(y_title = "US$m per year", legend = FALSE) %>%
        plotly::layout(xaxis = list(categoryorder = "array", categoryarray = lab))
    })

    mt <- reactive({
      d <- mde_table(input$mde_days)
      sig <- summary(BASE$full)$sigma
      extra <- data.frame(metric = "Fuel per dry tonne, model-adjusted", mean = mean(DAILY$fuel_int), sd = sig,
                          mde_abs = mde(sig, input$mde_days), mde_rel = mde(sig, input$mde_days) / mean(DAILY$fuel_int))
      rbind(d[1, ], extra, d[-1, ])
    })

    output$mde_plot <- plotly::renderPlotly({
      d <- mt()
      plotly::plot_ly(y = factor(d$metric, levels = rev(d$metric)), x = 100 * d$mde_rel, type = "bar", orientation = "h",
                      marker = list(color = c(COL$amber, COL$green, COL$bright, COL$red, COL$purple)),
                      text = paste0(formatC(100 * d$mde_rel, format = "f", digits = 2), "%"), textposition = "outside",
                      hovertemplate = "%{y}: %{x:.2f}% of mean<extra></extra>") %>%
        apply_plotly_theme(x_title = "Minimum detectable change, % of mean", legend = FALSE,
                           x_range = c(0, max(100 * d$mde_rel) * 1.35)) %>%
        plotly::layout(margin = list(l = 230))
    })

    output$mde_table <- DT::renderDT({
      d <- mt()
      out <- data.frame(Metric = d$metric,
        `Detectable change` = ifelse(grepl("recovery", d$metric),
                                     paste0(formatC(100 * d$mde_abs, format = "f", digits = 2), " pp"),
                                     paste0(formatC(d$mde_abs, format = "f", digits = 3), " (", formatC(100 * d$mde_rel, format = "f", digits = 2), "%)")),
        check.names = FALSE)
      dt_dark(out)
    })

    output$metrics <- DT::renderDT({
      d <- NET_METRICS
      rc <- c(High = COL$green, Medium = COL$amber, Low = COL$red)
      d$reliability <- sprintf("<span class='risk-badge' style='background:%s'>%s</span>", rc[d$reliability], d$reliability)
      names(d) <- c("Metric", "Source", "Frequency", "Reliability", "In the pilot", "Guardrail")
      dt_dark(d)
    })

    output$needs <- DT::renderDT({
      d <- DATA_NEEDS
      names(d) <- c("Data", "System", "Resolution", "History needed", "Priority")
      dt_dark(d, page = 10)
    })
  })
}
