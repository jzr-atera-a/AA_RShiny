# modules/metrics.R -- M3 > Metrics
# Detection probability by range band, false tracks per hour, crossing-to-
# alert time and track continuity, matching fused track points to ground
# truth within 30 m and 0.75 s (same rules as the phone and the BigQuery views).

metrics_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("hwnote")), div(style = "margin-bottom:8px;", actionButton(ns("run"), "Compute now", icon = icon("calculator"), class = "btn-primary"),
              downloadButton(ns("report"), "Download metrics (text)"), uiOutput(ns("source"), inline = TRUE)),
    uiOutput(ns("kpis")),
    fluidRow(column(6, section_box("Detection probability by range", icon_name = "chart-bar", plotlyOutput(ns("pd"), height = 280))),
             column(6, section_box("Crossing-to-alert time", icon_name = "stopwatch", plotlyOutput(ns("lat"), height = 280)))),
    section_box("By sensor", icon_name = "video", DTOutput(ns("sensors"))))
}

metrics_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    output$hwnote <- renderUI({ hub_tick(api_manager); hw_note("hw_metrics", live = identical(api_manager$hub$mode, "live")) })
    am <- api_manager; hub <- am$hub
    res <- eventReactive(input$run, {
      s <- hub$site; req(s)
      compute_metrics(s, hub$history, hub$truth(), hub$alerts)
    }, ignoreNULL = FALSE)
    output$source <- renderUI(if (hub$mode == "demo") tagList(demo_pill(), span(style = "font-size:12px;", " simulated drones and birds")) else NULL)
    output$kpis <- renderUI({
      r <- res()
      kpi_row(kpi_card("Detection probability", fmt_pct(r$pd_overall), if (r$has_truth) "all ranges" else "no ground truth yet", "crosshairs", "brand"),
              kpi_card("False tracks per hour", if (is.na(r$false_per_hour)) "-" else sprintf("%.1f", r$false_per_hour), sprintf("%d false tracks, %.2f h", r$false_tracks, r$observed_hours), "dove"),
              kpi_card("Median alert time", if (is.na(r$median_latency)) "-" else sprintf("%.2f s", r$median_latency), sprintf("%s under 2 s", fmt_pct(r$share_under_2s)), "stopwatch",
                       if (!is.na(r$median_latency) && r$median_latency < 2) "ok" else "neutral"),
              kpi_card("Track continuity", fmt_pct(r$continuity), sprintf("%d track breaks", r$track_breaks), "link"))
    })
    output$pd <- renderPlotly({
      b <- res()$bands; req(sum(b$samples) > 0)
      plot_ly(b, x = ~label, y = ~pd, type = "bar", marker = list(color = TONES$m3), text = ~paste(detected, "/", samples), hoverinfo = "text+y") |>
        layout(yaxis = list(title = "Pd", range = c(0, 1)), xaxis = list(title = "Distance from nearest sensor", categoryorder = "array", categoryarray = b$label), margin = list(t = 10))
    })
    output$lat <- renderPlotly({
      l <- res()$latencies; req(nrow(l) > 0)
      plot_ly(l, y = ~seconds, x = ~side, type = "box", marker = list(color = TONES$m2), line = list(color = TONES$m2)) |>
        layout(yaxis = list(title = "Seconds"), xaxis = list(title = "Wall"),
               shapes = list(list(type = "line", y0 = 2, y1 = 2, x0 = 0, x1 = 1, xref = "paper", line = list(color = TONES$error, dash = "dash"))), margin = list(t = 10))
    })
    output$sensors <- renderDT({
      r <- res(); s <- hub$site
      datatable(data.frame(Sensor = s$sensors$name, `Share of truth seen` = vapply(s$sensors$id, function(i) fmt_pct(r$pd_by_sensor[[i]]), ""), check.names = FALSE),
                rownames = FALSE, options = list(dom = "t"))
    })
    output$report <- downloadHandler(filename = function() "AeraGuard_metrics.txt", content = function(f) {
      r <- res()
      writeLines(c(sprintf("AeraGuard self-verification metrics, %s%s", format(Sys.time(), "%Y-%m-%d %H:%M"), if (hub$mode == "demo") " (DEMO data)" else ""),
        sprintf("Detection probability, all ranges: %s", fmt_pct(r$pd_overall)),
        sprintf("False tracks: %d over %.2f h (%s per hour)", r$false_tracks, r$observed_hours, if (is.na(r$false_per_hour)) "-" else sprintf("%.1f", r$false_per_hour)),
        sprintf("Median crossing-to-alert time: %s s; %s under 2 s", if (is.na(r$median_latency)) "-" else sprintf("%.2f", r$median_latency), fmt_pct(r$share_under_2s)),
        sprintf("Track continuity: %s; breaks: %d", fmt_pct(r$continuity), r$track_breaks), "", "By range band:",
        sprintf("  %s: %s (%d of %d)", r$bands$label, vapply(r$bands$pd, fmt_pct, ""), r$bands$detected, r$bands$samples),
        "", "Matching: fused drone-class track point within 30 m and 0.75 s of a truth point."), f)
    })
  })
}
