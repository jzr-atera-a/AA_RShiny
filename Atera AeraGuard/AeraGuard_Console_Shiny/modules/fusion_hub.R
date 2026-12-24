# modules/fusion_hub.R -- Jetson · Live > Connect > Fusion hub (1.8.0)
# Every SAPIENT node the fusion hub hears from: registration, health, detections, invalid messages, clock skew and
# where it is; the fused tracks and which sensors feed each; the checks behind M2's "two simultaneous tracks fused".

fusion_hub_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("head")), uiOutput(ns("kpis")),
    fluidRow(column(8, section_box("SAPIENT nodes at the hub", icon_name = "network-wired", DTOutput(ns("nodes"))),
                       section_box("Fused tracks and their sensors", icon_name = "project-diagram", DTOutput(ns("tracks")))),
             column(4, section_box("M2 checks", icon_name = "clipboard-check", tableOutput(ns("checks"))),
                       section_box("Set up", icon_name = "tools", collapsible = TRUE,
                         tags$ol(
                           tags$li("On the hub computer: copy ", tags$code("config/fusion_hub.example.yaml"), " to ", tags$code("config/node.yaml"), " and start the node (mode ", tags$code("fusion"), ")."),
                           tags$li("On each camera node: ", tags$code("sapient: {enabled: true, host: <hub IP>, port: 14000}"), "."),
                           tags$li("A commercial SAPIENT sensor: point it at the hub IP, port 14000 (it must send BSI Flex 335 v2.0)."),
                           tags$li("Here: Jetson · Live > Connect, choose the hub computer (not a camera node)."))),
                       section_box("Task a node (SAPIENT Task)", icon_name = "tasks",
                         p(class = "help-block", "The hub sends a BSI Flex 335 v2.0 Task; the node answers with a TaskAck (accepted, rejected with a reason, or completed)."),
                         uiOutput(ns("tsensor_ui")), selectInput(ns("ttask"), "Task", FUSION_TASKS),
                         actionButton(ns("tsend"), "Send task", icon = icon("paper-plane")), uiOutput(ns("tout"))),
                       section_box("Simulated commercial radar", icon_name = "broadcast-tower", collapsible = TRUE,
                         hw_note("hw_radar"),
                         p(class = "help-block", "Connects a simulated FMCW radar to the hub's SAPIENT port for 60 s (range-bearing detections of a drone crossing and a bird). It needs a live hub; in demo the radar row is already shown."),
                         textInput(ns("rhost"), "Hub address", ""), numericInput(ns("rport"), "SAPIENT port", FUSION_PORT),
                         actionButton(ns("rstart"), "Start simulated radar (60 s)", icon = icon("play")), uiOutput(ns("rout"))),
                       uiOutput(ns("notes")))))
}

fusion_hub_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    st <- reactive({ invalidateLater(3000); hub_tick(am); fusion_status(isolate(hub)) })
    output$head <- renderUI({
      s <- st()
      tagList(if (identical(s$source, "demo")) data_note("DEMO: the demo hub's sensors shown as the fusion hub would report them. Connect to the hub computer for the real picture.", warn = TRUE),
              hw_note("hw_nodes", live = identical(s$source, "live")),
              if (!isTRUE(s$ok)) data_note(s$error, warn = TRUE))
    })
    output$kpis <- renderUI({
      s <- st(); req(isTRUE(s$ok)); v <- s$value; nodes <- v$nodes %||% list()
      reg <- sum(vapply(nodes, function(n) isTRUE(n$registered), TRUE))
      inv <- sum(vapply(nodes, function(n) as.integer(n$counts$invalid %||% 0L), 0L))
      dets <- sum(vapply(nodes, function(n) as.integer(n$counts$detection_report %||% 0L), 0L))
      tr <- v$tracks %||% list()
      kpi_row(kpi_card("Nodes registered", sprintf("%d / %d", reg, length(nodes)), sprintf("SAPIENT on port %s", v$listening %||% FUSION_PORT), "network-wired", if (reg == length(nodes) && reg > 0) "ok" else "warn"),
              kpi_card("Detections received", format(dets, big.mark = ","), sprintf("up %s", fmt_duration(v$uptime_s %||% 0)), "satellite-dish", "brand"),
              kpi_card("Invalid messages", inv, "counted, not fused", "exclamation-triangle", if (inv) "warn" else "ok"),
              kpi_card("Fused tracks", length(tr), sprintf("%d from two or more sensors", sum(vapply(tr, function(t) length(t$sources) >= 2, TRUE))), "project-diagram", "brand"),
              kpi_card("Multi-sensor tracks", v$multi_sensor_tracks %||% 0, "since the hub started", "layer-group", if ((v$multi_sensor_tracks %||% 0) > 0) "ok" else "idle"))
    })
    output$nodes <- renderDT({
      s <- st(); req(isTRUE(s$ok))
      datatable(fusion_nodes_df(s$value, hub$site), rownames = FALSE, options = list(dom = "t", pageLength = 20, scrollX = TRUE))
    })
    output$tracks <- renderDT({
      s <- st(); req(isTRUE(s$ok)); tr <- s$value$tracks %||% list()
      df <- if (!length(tr)) data.frame(Track = character(), Class = character(), Sensors = character(), Confidence = numeric(), Payload = character())
            else data.frame(Track = vapply(tr, function(t) as.character(t$id), ""), Class = vapply(tr, function(t) as.character(t$class), ""),
                            Sensors = vapply(tr, function(t) paste(unlist(t$sources), collapse = ", "), ""),
                            Confidence = vapply(tr, function(t) round(as.numeric(t$confidence %||% NA), 2), 0),
                            Payload = vapply(tr, function(t) if (isTRUE(t$payload)) "visible" else "-", ""), stringsAsFactors = FALSE)
      datatable(df, rownames = FALSE, options = list(dom = "t", pageLength = 20))
    })
    output$checks <- renderTable({
      s <- st(); req(isTRUE(s$ok)); ck <- fusion_checks(s$value, hub$site)
      data.frame(Check = ck$Check, Result = ck$Result, ` ` = ifelse(ck$Pass, "pass", "not yet"), check.names = FALSE)
    }, striped = TRUE, spacing = "s")
    node_ids <- reactive({ s <- st(); if (!isTRUE(s$ok)) character() else vapply(s$value$nodes %||% list(), function(n) as.character(n$sensor), "") })
    ids_now <- reactiveVal(character())
    observe({ x <- node_ids(); if (!identical(x, isolate(ids_now()))) ids_now(x) })
    output$tsensor_ui <- renderUI(selectInput(session$ns("tsensor"), "Node", choices = ids_now(), selected = isolate(input$tsensor)))
    tres <- reactiveVal(NULL)
    observeEvent(input$tsend, { req(nzchar(input$tsensor %||% ""))
      r <- fusion_send_task(hub, input$tsensor, input$ttask); tres(r)
      audit_log("fusion_task", input$tsensor, paste(input$ttask, if (isTRUE(r$simulated)) "(simulated)" else "")) })
    output$tout <- renderUI({ r <- tres(); req(r)
      if (!isTRUE(r$ok)) return(status_pill(r$error, "error"))
      tagList(br(), kv_table(list(Task = r$task_id, Answer = r$status)), if (isTRUE(r$simulated)) hw_note("hw_nodes")) })
    observe({ if (!nzchar(isolate(input$rhost) %||% "")) { h <- sub("^wss?://([^:/]+).*$", "\\1", hub$settings$hub_url %||% ""); if (nzchar(h) && !identical(h, hub$settings$hub_url)) updateTextInput(session, "rhost", value = h) } })
    rjob <- reactiveVal(NULL)
    observeEvent(input$rstart, {
      if (!jetson_connected(hub)) { showNotification("Connect to the fusion hub first (Jetson · Live > Connect). In demo the simulated radar is already listed.", type = "warning"); return() }
      j <- lab_start_job("radar_sim", c("radar-sim", "--host", shQuote(input$rhost), "--port", as.integer(input$rport), "--seconds", 60), am$cfg, label = "Simulated commercial radar")
      rjob(j); audit_log("radar_sim", input$rhost, "60 s, simulated") })
    output$rout <- renderUI({ j <- rjob(); req(j); invalidateLater(3000); s <- ai_job_status(j)
      status_pill(sprintf("Simulated radar: %s", s$state %||% "running"), if (identical(s$state, "failed")) "error" else "ok") })
    output$notes <- renderUI(tagList(revision_note("fusion_ntp"), revision_note("fusion_commercial"), revision_note("fusion_images")))
  })
}
