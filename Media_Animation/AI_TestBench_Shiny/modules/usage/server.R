# modules/usage/server.R - charts and ledger of every paid call in this session

usage_server <- function(id, st) {
  moduleServer(id, function(input, output, session) {

    output$kpis <- renderUI({
      l <- st$ledger
      ok <- l[l$status == "ok", , drop = FALSE]
      tb_kpi_row(
        tb_kpi(fmt_usd(spent_total(l)), "Estimated spend", sprintf("cap %s", fmt_usd(st$budget, 0)), "#2563EB", "wallet"),
        tb_kpi(nrow(l), "Calls", sprintf("%d ok \u00B7 %d failed", nrow(ok), sum(l$status != "ok")), "#4F46E5", "arrow-right-arrow-left"),
        tb_kpi(if (nrow(ok)) sprintf("%.1f s", stats::median(ok$latency_s)) else "\u2013", "Median latency", "successful calls", "#0D9488", "stopwatch"),
        tb_kpi(sum(l$cost_usd == 0 & l$status == "ok"), "Free calls", "planner, voice, ffmpeg", "#059669", "leaf"))
    })

    output$spend_time <- renderPlotly({
      df <- st$ledger
      if (nrow(df) == 0) return(tb_empty_plot("No calls yet"))
      df$cumulative <- cumsum(df$cost_usd)
      plot_ly(df, x = ~time, y = ~cumulative, type = "scatter", mode = "lines+markers", fill = "tozeroy",
              fillcolor = "rgba(37,99,235,.10)", line = list(color = "#2563EB", width = 2.5, shape = "hv"),
              marker = list(color = "#2563EB", size = 7), text = ~paste(provider, model, fmt_usd(cost_usd, 3)), hoverinfo = "text+y") |>
        tb_layout(yt = "USD", legend = FALSE)
    })

    output$spend_model <- renderPlotly({
      df <- st$ledger
      if (nrow(df) == 0 || sum(df$cost_usd) == 0) return(tb_empty_plot("No paid calls yet"))
      agg <- aggregate(cost_usd ~ model, data = df, FUN = sum)
      agg <- agg[order(agg$cost_usd), ]
      agg$model <- factor(agg$model, levels = agg$model)
      plot_ly(agg, x = ~cost_usd, y = ~model, type = "bar", orientation = "h", marker = list(color = "#4F46E5"),
              text = ~fmt_usd(cost_usd, 3), textposition = "outside", cliponaxis = FALSE) |>
        tb_layout(xt = "USD", legend = FALSE) |>
        plotly::layout(xaxis = list(range = c(0, max(agg$cost_usd) * 1.3)))
    })

    output$latency <- renderPlotly({
      df <- st$ledger
      if (nrow(df) == 0) return(tb_empty_plot("No calls yet"))
      df$call <- seq_len(nrow(df))
      plot_ly(df, x = ~call, y = ~latency_s, color = ~kind, colors = SERIES[seq_along(unique(df$kind))],
              type = "bar", hovertext = ~paste(model, status), hoverinfo = "text+y", textposition = "none") |>
        tb_layout(xt = "Call", yt = "Seconds")
    })

    output$calls_kind <- renderPlotly({
      df <- st$ledger
      if (nrow(df) == 0) return(tb_empty_plot("No calls yet"))
      counts <- as.data.frame(table(kind = df$kind, status = df$status))
      plot_ly(counts, x = ~kind, y = ~Freq, color = ~status, type = "bar",
              colors = c(ok = "#10B981", error = "#EF4444")[levels(counts$status)]) |>
        tb_layout(yt = "Calls", barmode = "stack")
    })

    output$table <- renderDT({
      df <- st$ledger
      if (nrow(df) > 0) {
        df$time <- format(df$time, "%H:%M:%S")
        df$cost_usd <- round(df$cost_usd, 4)
        df$latency_s <- round(df$latency_s, 1)
        df$status <- vapply(df$status, tb_status_chip, "")
      }
      names(df) <- c("Time", "Provider", "Model", "Kind", "Units", "USD", "Latency (s)", "Status", "Provider units", "Unit")[seq_along(names(df))]
      if (nrow(df) > 0) df <- df[rev(seq_len(nrow(df))), ]
      tb_dt(df, page = 10, escape = setdiff(seq_along(df), 8))
    })

    output$csv <- downloadHandler(
      filename = function() sprintf("studio_ledger_%s.csv", format(Sys.time(), "%Y%m%d_%H%M%S")),
      content = function(file) write.csv(st$ledger, file, row.names = FALSE))

    observeEvent(input$clear, {
      st$ledger <- ledger_empty()
      showNotification("Ledger cleared. The budget guard starts again from zero.", type = "message")
    })
  })
}
