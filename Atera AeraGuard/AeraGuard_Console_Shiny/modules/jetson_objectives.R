# modules/jetson_objectives.R -- Jetson · Live > Objectives
# The project's main success criteria and design targets (Innovate UK application, Q7 / Q10 / Q12) measured live
# from the Jetson: drones tracked at once, crossing-to-alert time, sub-200 ms telemetry, evidence with images,
# SAPIENT, secure link, two-sensor confirmation, availability. Link timing (ping round trip, clock offset, feed lag)
# is measured by the console itself. A snapshot of the scorecard can be downloaded as evidence for the
# Monitoring Officer.

jetson_objectives_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("kpis")), uiOutput(ns("note")),
    fluidRow(column(8, section_box("Objectives, measured now", icon_name = "bullseye", DTOutput(ns("card")),
                                   downloadButton(ns("dl"), "Download scorecard and raw metrics (JSON)"))),
             column(4, section_box("Telemetry over the Wi-Fi", icon_name = "stopwatch", plotlyOutput(ns("lat"), height = 260), uiOutput(ns("timing"))),
                       section_box("Alerts from the Jetson", icon_name = "bell", DTOutput(ns("alerts"))))))
}

jetson_objectives_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    metrics <- reactive({
      invalidateLater(3000); hub_tick(am)
      if (!jetson_connected(isolate(hub))) return(NULL)
      list(m = jetson_try(isolate(hub$settings), "/api/metrics", cache_s = 1), s = jetson_try(isolate(hub$settings), "/api/sapient", cache_s = 2))
    })
    card <- reactive({
      x <- metrics()
      m <- if (!is.null(x) && isTRUE(x$m$ok)) x$m$value else NULL
      s <- if (!is.null(x) && isTRUE(x$s$ok)) x$s$value$sensors else NULL
      jetson_scorecard(m, s, hub, hub$settings)
    })
    output$kpis <- renderUI({
      c0 <- card()
      n <- table(factor(c0$status, levels = c("pass", "watch", "fail", "not yet")))
      kpi_row(kpi_card("Pass", n[["pass"]], "objectives met now", "check-circle", "ok"),
              kpi_card("Watch", n[["watch"]], "measured, below target", "eye", if (n[["watch"]] > 0) "warn" else "ok"),
              kpi_card("Fail", n[["fail"]], "objectives missed", "times-circle", if (n[["fail"]] > 0) "error" else "ok"),
              kpi_card("Not yet", n[["not yet"]], "need flights or the trial", "hourglass-half"))
    })
    output$note <- renderUI({
      x <- metrics()
      tagList(if (is.null(x)) data_note("No Jetson connected: only the link rows can be judged. Connect in Jetson · Live > Connect.", warn = TRUE),
              if (!is.null(x) && !isTRUE(x$m$ok)) data_note(paste("The Jetson's /api/metrics did not answer:", x$m$error), warn = TRUE),
              if (!is.null(x) && isTRUE(x$m$ok) && identical(x$m$value$mode, "simulate")) data_note("The Jetson is in SIMULATE mode: these numbers rehearse the measurement, they are not trial results.", warn = TRUE),
              data_note("Targets are the application's main success criteria and design targets. Detection rate and false alarms per hour need ground truth from the test drones: M3 > Metrics."))
    })
    output$card <- renderDT({
      c0 <- card()
      datatable(data.frame(Objective = c0$objective, Target = c0$target, Measured = c0$measured, Status = c0$status, `How measured` = c0$how, Source = c0$source,
                           check.names = FALSE), rownames = FALSE, options = list(dom = "t", pageLength = 20)) |>
        DT::formatStyle("Status", color = DT::styleEqual(c("pass", "watch", "fail", "not yet"), c("#1E9E62", "#D68910", "#C0392B", "#8A99A6")), fontWeight = "bold")
    })
    output$lat <- renderPlotly({
      metrics(); tm <- hub$timing
      req(length(tm$rtt_ms) > 0)
      d <- data.frame(n = seq_along(tm$rtt_ms), rtt = tm$rtt_ms)
      p <- plotly::plot_ly(d, x = ~n, y = ~rtt, type = "scatter", mode = "lines+markers", name = "Ping round trip (ms)")
      if (length(tm$snap_lag_ms)) p <- plotly::add_lines(p, data = data.frame(n = seq_along(tm$snap_lag_ms) * length(tm$rtt_ms) / length(tm$snap_lag_ms), lag = tm$snap_lag_ms),
                                                        x = ~n, y = ~lag, name = "Snapshot lag (ms)")
      plotly::layout(p, shapes = list(list(type = "line", x0 = 0, x1 = 1, xref = "paper", y0 = 200, y1 = 200, line = list(color = "#C0392B", dash = "dash"))),
                     yaxis = list(title = "ms"), xaxis = list(title = "sample"), legend = list(orientation = "h"), margin = list(t = 10)) |> plotly::config(displaylogo = FALSE)
    })
    output$timing <- renderUI({
      metrics(); tm <- hub$timing; x <- metrics()
      m <- if (!is.null(x) && isTRUE(x$m$ok)) x$m$value else NULL
      kv_table(list(`Ping round trip (median / 95%)` = if (length(tm$rtt_ms)) sprintf("%.0f / %.0f ms", .med(tm$rtt_ms), .p95(tm$rtt_ms)) else "-",
                    `Clock offset Jetson - console` = if (is.na(tm$offset_s)) "-" else sprintf("%+.3f s", tm$offset_s),
                    `Snapshot lag (median)` = if (length(tm$snap_lag_ms)) sprintf("%.0f ms", .med(tm$snap_lag_ms)) else "-",
                    `Detection age on arrival (median, includes the feed interval)` = if (length(tm$det_age_ms)) sprintf("%.0f ms", .med(tm$det_age_ms)) else "-",
                    `Capture to publish on the Jetson (p50 / p95)` = if (is.null(m)) "-" else sprintf("%s / %s ms", m$telemetry$capture_to_publish_ms_p50 %||% "-", m$telemetry$capture_to_publish_ms_p95 %||% "-"),
                    Pings = sprintf("%d sent, %d answered", tm$pings %||% 0L, tm$pongs %||% 0L)))
    })
    output$alerts <- renderDT({
      x <- metrics(); req(x, isTRUE(x$m$ok)); a <- x$m$value$alerts$recent; req(length(a))
      datatable(data.frame(Alert = vapply(a, `[[`, "", "id"), Track = vapply(a, `[[`, "", "track"), Class = vapply(a, `[[`, "", "class"),
                           Priority = vapply(a, `[[`, "", "priority"), Sensors = vapply(a, function(z) paste(unlist(z$sensors), collapse = ","), ""),
                           Predicted = vapply(a, function(z) if (isTRUE(z$predicted)) "yes" else "no", ""),
                           `Crossing to alert` = vapply(a, function(z) sprintf("%.2f s", z$crossing_to_alert_s %||% NA), ""),
                           `Coasting` = vapply(a, function(z) if (is.null(z$coasting_s)) "-" else sprintf("%.1f s", z$coasting_s), ""), check.names = FALSE),
                rownames = FALSE, options = list(dom = "t", pageLength = 10, order = list(list(0, "desc")), scrollX = TRUE))
    })
    output$dl <- downloadHandler(filename = function() sprintf("aeraguard_objectives_%s.json", format(Sys.time(), "%Y%m%d_%H%M%S")),
      content = function(f) {
        x <- isolate(metrics())
        tm <- isolate(hub$timing)
        out <- list(generated = format(Sys.time(), tz = "UTC", "%Y-%m-%dT%H:%M:%SZ"), console = APP_VERSION, hub_url = isolate(hub$settings$hub_url),
                    scorecard = isolate(card()), jetson_metrics = if (!is.null(x) && isTRUE(x$m$ok)) x$m$value else NULL,
                    link_timing = list(rtt_ms = tm$rtt_ms, offset_s = tm$offset_s, snapshot_lag_ms = tm$snap_lag_ms, detection_age_ms = tm$det_age_ms))
        writeLines(jsonlite::toJSON(out, auto_unbox = TRUE, pretty = TRUE, na = "null", null = "null"), f)
        audit_log("objectives_download", basename(f))
      })
  })
}
