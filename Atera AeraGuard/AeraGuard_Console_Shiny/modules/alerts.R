# modules/alerts.R -- M2 > Alerts
# Staff alerts as the phones get them: plain-language text, track, time,
# crossing-to-alert time against the under-2-second target, acknowledgement.
# Acknowledging here acknowledges on every phone (through the hub).

alerts_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("kpis")),
    section_box("Alerts", icon_name = "bell", DTOutput(ns("table")),
      div(style = "margin-top:8px;", actionButton(ns("ack"), "Acknowledge selected", icon = icon("check"), class = "btn-primary"),
          actionButton(ns("ack_all"), "Acknowledge all"), checkboxInput(ns("sound"), "Beep and notify on new alerts", TRUE),
          downloadButton(ns("csv"), "Download CSV"))),
    section_box("Crossing-to-alert time", icon_name = "stopwatch", plotlyOutput(ns("latency"), height = 240)))
}

alerts_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    observe({ updateCheckboxInput(session, "sound", value = isTRUE(am$cfg$alert_sound)) })
    observeEvent(input$sound, { c0 <- am$cfg; c0$alert_sound <- isTRUE(input$sound); am$cfg <- c0; settings_save(list(alert_sound = isTRUE(input$sound))) }, ignoreInit = TRUE)
    # 1.9.1: only when the alerts change, so the table keeps the rows you selected (it redrew every tick and dropped them)
    alerts <- changes({ hub_tick(am); hub$alerts })
    output$kpis <- renderUI({
      a <- alerts(); req(!is.null(a)); lat <- as.numeric(a$sent_at) - as.numeric(a$crossed_at)
      kpi_row(kpi_card("Alerts", nrow(a), if (hub$mode == "demo") "DEMO" else "this session", "bell"),
              kpi_card("Unacknowledged", sum(is.na(a$ack_at)), NULL, "exclamation-circle", if (any(is.na(a$ack_at))) "error" else "ok"),
              kpi_card("Median alert time", if (length(lat)) sprintf("%.2f s", stats::median(lat)) else "-", "target under 2 s", "stopwatch",
                       if (length(lat) && stats::median(lat) < 2) "ok" else "neutral"),
              kpi_card("Under 2 s", if (length(lat)) sprintf("%.0f%%", 100 * mean(lat < 2)) else "-", "of alerts", "check"))
    })
    output$table <- renderDT({
      a <- alerts(); req(!is.null(a), nrow(a) > 0)
      df <- data.frame(Alert = a$id, Text = a$text, Track = a$track, Crossed = fmt_time(a$crossed_at), Sent = fmt_time(a$sent_at),
                       `Alert time` = sprintf("%.2f s", as.numeric(a$sent_at) - as.numeric(a$crossed_at)),
                       Acknowledged = ifelse(is.na(a$ack_at), "", paste(a$ack_by, fmt_time(a$ack_at))), check.names = FALSE)
      datatable(df, rownames = FALSE, selection = "multiple", options = list(dom = "tp", pageLength = 15)) |>
        formatStyle("Acknowledged", target = "row", backgroundColor = styleEqual("", "#FBE5E2"))
    })
    observeEvent(input$ack, { a <- alerts(); req(a); if (!length(input$table_rows_selected)) showNotification("Select one or more alerts first", type = "warning"); for (i in input$table_rows_selected) if (is.na(a$ack_at[i])) hub$acknowledge(a$id[i], am$who()) })
    observeEvent(input$ack_all, { a <- alerts(); req(a); for (i in which(is.na(a$ack_at))) hub$acknowledge(a$id[i], am$who()) })
    output$latency <- renderPlotly({
      a <- alerts(); req(!is.null(a), nrow(a) > 0)
      plot_ly(x = as.numeric(a$sent_at) - as.numeric(a$crossed_at), type = "histogram", nbinsx = 20, marker = list(color = TONES$m2)) |>
        layout(xaxis = list(title = "Seconds from crossing to alert"), yaxis = list(title = "Alerts"),
               shapes = list(list(type = "line", x0 = 2, x1 = 2, y0 = 0, y1 = 1, yref = "paper", line = list(color = TONES$error, dash = "dash"))), margin = list(t = 10))
    })
    output$csv <- downloadHandler(filename = function() "AeraGuard_alerts.csv", content = function(f) {
      a <- alerts(); a$crossed_at <- vapply(a$crossed_at, iso_ms, ""); a$sent_at <- vapply(a$sent_at, iso_ms, ""); a$ack_at <- vapply(a$ack_at, iso_ms, "")
      utils::write.csv(a, f, row.names = FALSE)
    })
  })
}
