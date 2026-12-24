# modules/jetson_health.R -- Jetson · Live > Node health
# The Jetson itself: board, JetPack, power mode, temperatures, GPU / CPU / RAM / disk, per sensor frame rate,
# detector speed and faults, SAPIENT links, warnings, with trends over this session (polled every 3 s).

jetson_health_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("kpis")), uiOutput(ns("warnings")),
    fluidRow(column(7, section_box("Sensors on the Jetson", icon_name = "video", DTOutput(ns("sensors"))),
                       section_box("SAPIENT links", icon_name = "network-wired", DTOutput(ns("sapient")))),
             column(5, section_box("Trends this session", icon_name = "chart-line", plotlyOutput(ns("trend"), height = 260),
                                   plotlyOutput(ns("fps"), height = 220)),
                       section_box("Board", icon_name = "microchip", uiOutput(ns("board")), uiOutput(ns("security_notes"))),
                       section_box("Tamper rehearsal", icon_name = "door-open", hw_note("hw_tamper"),
                         p(class = "help-block", "Node in simulate mode only: opens or closes the simulated housing, so the tamper alert can be rehearsed before the switch is wired."),
                         actionButton(ns("topen"), "Simulate housing opened", class = "btn-warning", icon = icon("door-open")),
                         actionButton(ns("tclose"), "Close it", icon = icon("door-closed")), uiOutput(ns("tout"))),
                       section_box("Detector speed", icon_name = "tachometer-alt", uiOutput(ns("speed_note")), uiOutput(ns("speed_meas")),
                         p(class = "help-block", "Measure on the board: ", tags$code("python3 -m aeraguard_node benchmark --frames 100"), ". Until then, estimates:"),
                         tableOutput(ns("speed_est"))))))
}

jetson_health_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    trend <- reactiveVal(data.frame(t = as.POSIXct(character()), temp = numeric(), gpu = numeric(), cpu = numeric(), ram = numeric()))
    fps <- reactiveVal(data.frame(t = as.POSIXct(character()), sensor = character(), fps = numeric(), det_fps = numeric()))
    h <- reactive({
      invalidateLater(3000); hub_tick(am)
      if (!jetson_connected(isolate(hub))) return(NULL)
      jetson_try(isolate(hub$settings), "/health", cache_s = 1)
    })
    sap <- reactive({ invalidateLater(5000); if (!jetson_connected(isolate(hub))) return(NULL); jetson_try(isolate(hub$settings), "/api/sapient", cache_s = 2) })
    observe({
      r <- h(); req(r, isTRUE(r$ok)); v <- r$value; s <- v$system %||% list(); now <- Sys.time()
      num <- function(x) if (is.null(x)) NA_real_ else as.numeric(x)
      isolate({
        trend(utils::tail(rbind(trend(), data.frame(t = now, temp = num(s$temp_c), gpu = num(s$gpu_pct), cpu = num(s$cpu_pct), ram = num(s$memory$ram_used_pct))), 1200))
        cams <- Filter(function(x) !is.null(x$fps), v$health)
        if (length(cams)) fps(utils::tail(rbind(fps(), data.frame(t = now, sensor = names(cams), fps = vapply(cams, function(x) num(x$fps), 0),
                                                                det_fps = vapply(cams, function(x) num(x$det_fps), 0))), 4000))
      })
    })
    output$kpis <- renderUI({
      r <- h()
      if (is.null(r)) return(data_note("Connect a Jetson (Jetson · Live > Connect) to see its health. The demo hub has no board to report."))
      if (!isTRUE(r$ok)) return(data_note(paste("The Jetson's /health did not answer:", r$error), warn = TRUE))
      v <- r$value; s <- v$system %||% list()
      tone <- function(x, warn, bad) if (is.null(x)) "idle" else if (x >= bad) "error" else if (x >= warn) "warn" else "ok"
      kpi_row(kpi_card("Node", v$status, sprintf("%s, up %s", v$mode, fmt_duration(v$uptime_s)), "microchip", if (identical(v$status, "ok")) "ok" else "warn"),
              kpi_card("SoC temperature", if (is.null(s$temp_c)) "-" else sprintf("%.0f C", s$temp_c), "hottest zone", "thermometer-half", tone(s$temp_c, 70, 80)),
              kpi_card("GPU", if (is.null(s$gpu_pct)) "-" else sprintf("%.0f%%", s$gpu_pct), "load", "bolt", tone(s$gpu_pct, 85, 98)),
              kpi_card("CPU", if (is.null(s$cpu_pct)) "-" else sprintf("%.0f%%", s$cpu_pct), "load", "tachometer-alt", tone(s$cpu_pct, 85, 98)),
              kpi_card("RAM", if (is.null(s$memory$ram_used_pct)) "-" else sprintf("%.0f%%", s$memory$ram_used_pct), sprintf("of %s MB", s$memory$ram_mb %||% "-"), "memory", tone(s$memory$ram_used_pct, 85, 92)),
              kpi_card("Disk free", if (is.null(s$disk$free_gb)) "-" else sprintf("%.1f GB", s$disk$free_gb), "data folder", "hdd", if (!is.null(s$disk$free_gb) && s$disk$free_gb < 2) "error" else "ok"))
    })
    output$warnings <- renderUI({
      r <- h(); req(r, isTRUE(r$ok)); v <- r$value
      w <- c(unlist(v$system$warnings), unlist(lapply(names(v$health), function(n) { x <- v$health[[n]]; if (!identical(x$status, "ok")) sprintf("%s: %s%s", n, x$status, if (!is.null(x$error)) paste0(" (", x$error, ")") else "") })))
      tagList(if (identical(v$mode, "simulate")) data_note("SIMULATE mode on the Jetson: sensors report ok because they are simulated.", warn = TRUE),
              lapply(w, data_note, warn = TRUE),
              if (length(v$detector_notes)) data_note(paste("Detector:", paste(unlist(v$detector_notes), collapse = "; "))))
    })
    output$sensors <- renderDT({
      r <- h(); req(r, isTRUE(r$ok)); hs <- r$value$health; req(length(hs))
      g <- function(x, k) if (is.null(x[[k]])) "-" else as.character(x[[k]])
      datatable(data.frame(Sensor = names(hs), Status = vapply(hs, g, "", "status"), `Frames fps` = vapply(hs, g, "", "fps"),
                           `Detector fps` = vapply(hs, g, "", "det_fps"), Detector = vapply(hs, g, "", "detector"), `ms / frame` = vapply(hs, g, "", "detector_ms"),
                           `Frame age s` = vapply(hs, g, "", "frame_age_s"), Tamper = vapply(hs, function(x) if (isTRUE(x$tamper)) "YES" else "no", ""),
                           `Sound dB` = vapply(hs, g, "", "sound_db"), Reopens = vapply(hs, g, "", "reopens"), SAPIENT = vapply(hs, g, "", "sapient"),
                           check.names = FALSE), rownames = FALSE, options = list(dom = "t")) |>
        DT::formatStyle("Status", color = DT::styleEqual("ok", "#1E9E62", default = "#C0392B"))
    })
    output$sapient <- renderDT({
      r <- sap(); req(r, isTRUE(r$ok)); s <- r$value$sensors; req(length(s))
      datatable(data.frame(Sensor = vapply(s, `[[`, "", "id"), Registered = vapply(s, function(x) if (isTRUE(x$registered)) "Yes" else "No", ""),
                           Connected = vapply(s, function(x) if (isTRUE(x$connected)) "Yes" else "No", ""),
                           `Msg/s` = vapply(s, function(x) as.character(x$msg_rate_hz %||% "-"), ""), Queued = vapply(s, function(x) as.character(x$queued %||% 0), ""),
                           `Invalid (not sent)` = vapply(s, function(x) as.character(x$invalid_not_sent %||% 0), ""),
                           `Last message` = vapply(s, function(x) substr(x$last_message %||% "-", 12, 19), ""), Error = vapply(s, function(x) x$error %||% "", ""),
                           check.names = FALSE), rownames = FALSE, options = list(dom = "t"))
    })
    output$trend <- renderPlotly({
      d <- trend(); req(nrow(d) > 1)
      plotly::plot_ly(d, x = ~t) |> plotly::add_lines(y = ~temp, name = "SoC C") |> plotly::add_lines(y = ~gpu, name = "GPU %") |>
        plotly::add_lines(y = ~cpu, name = "CPU %") |> plotly::add_lines(y = ~ram, name = "RAM %") |>
        plotly::layout(yaxis = list(title = ""), xaxis = list(title = ""), legend = list(orientation = "h"), margin = list(t = 10)) |> plotly::config(displaylogo = FALSE)
    })
    output$fps <- renderPlotly({
      d <- fps(); req(nrow(d) > 1)
      plotly::plot_ly(d, x = ~t, y = ~det_fps, color = ~sensor, type = "scatter", mode = "lines") |>
        plotly::layout(yaxis = list(title = "detector fps"), xaxis = list(title = ""), legend = list(orientation = "h"), margin = list(t = 10)) |> plotly::config(displaylogo = FALSE)
    })
    output$board <- renderUI({
      r <- h(); req(r, isTRUE(r$ok)); v <- r$value; s <- v$system %||% list()
      kv_table(list(Board = v$jetson$model %||% "-", `L4T / JetPack` = v$jetson$l4t %||% "-", Profile = v$board, Node = sprintf("%s (%s) %s", v$name, v$node, v$version),
                    Temperatures = paste(sprintf("%s %.0f C", names(s$temps), unlist(s$temps)), collapse = ", "),
                    Swap = sprintf("%s MB, %s%% used", s$memory$swap_mb %||% "-", s$memory$swap_used_pct %||% "-"),
                    `Tracks now` = v$tracks, `Evidence items` = v$evidence_items,
                    `Evidence at rest` = if (isTRUE(v$evidence_encrypted)) status_pill("encrypted (AES-256-GCM)", "ok") else status_pill("NOT encrypted", "error"),
                    `Tamper switch` = if (is.null(v$tamper_switch)) "not configured" else if (isTRUE(v$tamper_switch$open)) status_pill("OPEN", "error") else
                      sprintf("closed (%s)%s", v$tamper_switch$backend %||% "?", if (!is.null(v$tamper_switch$error)) paste(" -", v$tamper_switch$error) else ""),
                    `Privacy masks` = if (length(v$privacy_masks)) paste(sprintf("%s: %d", names(v$privacy_masks), unlist(v$privacy_masks)), collapse = ", ") else "none"))
    })
    tres <- reactiveVal(NULL)
    tamper <- function(open) {
      r <- h(); v <- if (!is.null(r) && isTRUE(r$ok)) r$value else NULL
      if (is.null(v)) { tres(list(ok = FALSE, msg = "Connect to a Jetson node first.")); return() }
      if (!identical(v$mode, "simulate")) { tres(list(ok = FALSE, msg = "The node is not in simulate mode: open the real housing to test the switch.")); return() }
      ok <- hub$send(list(type = "sim_tamper", open = open))
      tres(list(ok = ok, msg = if (ok) sprintf("Sent: housing %s (simulated). The tamper alert shows in Alerts within 2 s.", if (open) "opened" else "closed") else "Could not send on the live link."))
      audit_log("sim_tamper", if (open) "open" else "close", v$node %||% "")
    }
    observeEvent(input$topen, tamper(TRUE)); observeEvent(input$tclose, tamper(FALSE))
    output$tout <- renderUI({ x <- tres(); req(x); status_pill(x$msg, if (isTRUE(x$ok)) "ok" else "warn") })
    bm <- reactive({ r <- h(); if (is.null(r) || !isTRUE(r$ok)) NULL else r$value$benchmark })
    output$speed_note <- renderUI({ b <- bm(); hw_note("hw_speed", live = isTRUE(b$measured_on_jetson)) })
    output$speed_meas <- renderUI({ b <- bm(); req(b)
      kv_table(list(Measured = sprintf("%s ms a frame, %s fps (%s, %s)", b$ms_per_frame, b$fps, b$backend %||% "?", b$model %||% "?"),
                    On = if (isTRUE(b$measured_on_jetson)) status_pill(b$board$model %||% "Jetson", "ok") else status_pill("not a Jetson: not the trial figure", "warn"),
                    At = b$at %||% "-")) })
    output$speed_est <- renderTable({ r <- h(); mdl <- if (!is.null(r) && isTRUE(r$ok)) basename(r$value$detector$model %||% "") else ""
      m <- sub("\\.(onnx|engine|pt)$", "", mdl); e <- jetson_speed_estimates(if (m %in% names(MODEL_GFLOPS)) m else "fasterrcnn_mobilenet_v3_large_320_fpn")
      e[, c("Board", "Peak compute (TOPS)", "Precision", "Estimated fps", "Source")] }, striped = TRUE, spacing = "s")
    output$security_notes <- renderUI({
      r <- h(); v <- if (!is.null(r) && isTRUE(r$ok)) r$value else list()
      tagList(if (!isTRUE(v$evidence_encrypted)) revision_note("evidence_key"),
              if (is.null(v$tamper_switch)) revision_note("tamper_wiring"))
    })
  })
}
