# modules/AV Development/av_advanced.R
# AV Development > Simulation Testing > Advanced Visualization: modelled trajectory views of a scenario (3D, heatmap,
# bird's eye, first person), performance metrics and the VR export files (WebXR, Unity, Unreal, OpenXR/glTF).

av_advanced_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Trajectory Visualization", status = "primary", solidHeader = TRUE, width = 8,
        selectInput(ns("scenario"), "Scenario", choices = NULL, width = "100%"),
        uiOutput(ns("hint")),
        plotly::plotlyOutput(ns("vis"), height = "460px"),
        diagram_save_ui(ns("save_vis"), formats = c("html", "pdf", "png", "jpg", "csv"), title = "Save visualization")),
      box(title = "AR Display Settings", status = "info", solidHeader = TRUE, width = 4,
        selectInput(ns("mode"), "Visualization Mode", choices = setNames(names(AV_VIS_MODES), AV_VIS_MODES), width = "100%"),
        checkboxGroupInput(ns("overlays"), "Data Overlay", choices = setNames(names(AV_OVERLAYS), AV_OVERLAYS), selected = c("speed", "sensors")),
        p(class = "text-muted", "3D: the first overlay colours the path, the second sets its height. Heatmap / Bird's Eye: coloured by the first overlay. First Person: every overlay as a line along the drive."),
        actionButton(ns("render"), "Render Visualization", icon = icon("film"), class = "btn-success"),
        tags$hr(),
        tags$b("VR Export"), p("Export scenario for VR headset viewing:"),
        selectInput(ns("format"), "Export Format", choices = setNames(names(AV_EXPORT_FORMATS), AV_EXPORT_FORMATS), width = "100%"),
        uiOutput(ns("format_hint")),
        downloadButton(ns("vr"), "Export to VR", class = "btn-primary"))
    ),
    fluidRow(
      box(title = "Performance Analysis", status = "primary", solidHeader = TRUE, width = 12,
        uiOutput(ns("metrics_empty")),
        plotly::plotlyOutput(ns("metrics"), height = "300px"),
        tableOutput(ns("metrics_table")),
        diagram_save_ui(ns("save_metrics"), formats = c("html", "pdf", "png", "csv"), title = "Save metrics chart"))
    ),
    fluidRow(box(title = "Advanced Visualization Details", status = "primary", solidHeader = TRUE, width = 12, collapsible = TRUE, collapsed = TRUE, uiOutput(ns("details"))))
  )
}

av_advanced_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    st <- av_state(session)
    shown <- reactiveVal(NULL)   # list(scenario, mode, overlays) of the drawn chart

    observe({
      scs <- st$scenarios; f <- av_focus(st)
      ch <- if (length(scs)) setNames(names(scs), vapply(scs, function(x) sprintf("%s -> %s | %s / %s | %s", x$origin_city, x$destination_city,
        AV_TRAFFIC[[x$traffic]], AV_WEATHER[[x$weather]], av_readiness(av_sc_points(x))), "")) else character(0)
      updateSelectInput(session, "scenario", choices = ch, selected = f$scenario_id %||% character(0))
    })
    observeEvent(input$scenario, { if (nzchar(input$scenario %||% "") && !identical(input$scenario, st$selected)) st$selected <- input$scenario }, ignoreInit = TRUE)
    focus <- reactive(av_focus(st))
    overlays <- reactive(intersect(names(AV_OVERLAYS), input$overlays %||% character(0)))

    observeEvent(input$render, {
      s <- focus(); if (is.null(s)) return(showNotification("No scenario yet", type = "error"))
      cat(sprintf("[AV] Rendering %s visualization of %s | overlays: %s\n", input$mode, s$scenario_id, paste(overlays(), collapse = ",")))
      shown(list(s = s, mode = input$mode, overlays = overlays()))
    })
    vis <- reactive({ v <- shown(); req(v); av_trajectory_plot(v$s, v$mode, v$overlays) })
    output$vis <- plotly::renderPlotly(vis())
    output$hint <- renderUI({
      v <- shown()
      if (is.null(focus())) p(class = "text-muted", "No scenario yet. Send a route from Route Optimizer, or load the demo scenarios in Scenario Manager.")
      else if (is.null(v)) p(class = "text-muted", "Choose a mode and overlays, then press 'Render Visualization'.")
      else p(class = "text-muted", sprintf("Showing: %s - %s. Speeds, sensor confidence, traffic density and risk are modelled from the scenario conditions - they are not measurements.",
                                           v$s$scenario_id, AV_VIS_MODES[[v$mode]]))
    })
    diagram_save_server("save_vis", tab_id = "av_advanced", target = session$ns("vis"), kind = "plotly", spec = function() {
      v <- isolate(shown()); if (is.null(v)) return(list(ready = FALSE, why = "Press Render Visualization first."))
      list(title = sprintf("%s %s to %s", AV_VIS_MODES[[v$mode]], v$s$origin_city, v$s$destination_city),
           subtitle = sprintf("%s | overlays: %s | modelled values", v$s$scenario_id, paste(v$overlays, collapse = ", ")),
           plot = isolate(vis()), data = av_traj_points(v$s))
    })

    output$format_hint <- renderUI({ s <- focus(); p(class = "text-muted", if (is.null(s)) "No scenario to export yet." else av_vr_export(s, input$format)[[3]]) })
    output$vr <- downloadHandler(
      filename = function() { s <- focus(); sprintf("%s_%s.%s", s$scenario_id %||% "scenario", input$format, switch(input$format, webxr = "html", unity = "json", unreal = "csv", "gltf")) },
      content = function(file) { s <- focus(); if (is.null(s)) stop("No scenario yet"); x <- av_vr_export(s, input$format)
        writeLines(x[[2]], file, useBytes = TRUE); cat(sprintf("[AV] Exported %s as %s\n", s$scenario_id, input$format)) })

    metrics <- reactive(av_metrics(st$route, st$scenarios, focus()))
    output$metrics_empty <- renderUI(if (!nrow(metrics())) p(class = "text-muted", "Calculate a route and create scenarios to see performance metrics."))
    mplot <- reactive({ m <- metrics(); req(nrow(m) > 0); av_metrics_plot(m) })
    output$metrics <- plotly::renderPlotly(mplot())
    output$metrics_table <- renderTable({ m <- metrics(); req(nrow(m) > 0); data.frame(Metric = m$metric, Score = sprintf("%.0f%%", m$score), Target = "90%", Note = m$note) })
    diagram_save_server("save_metrics", tab_id = "av_advanced", target = session$ns("metrics"), kind = "plotly", spec = function() {
      m <- isolate(metrics()); if (!nrow(m)) return(list(ready = FALSE, why = "No metrics yet."))
      s <- isolate(focus())
      list(title = "Performance Metrics", subtitle = if (is.null(s)) "target 90" else paste("Scenario", s$scenario_id, "| target 90"),
           plot = isolate(mplot()), data = data.frame(metric = m$metric, score = round(m$score, 1), target = 90, note = m$note))
    })
    output$details <- renderUI({
      s <- focus(); m <- metrics()
      av_mono(paste0("ADVANCED VISUALIZATION SYSTEM\n", AV_RULE, "\n\nVISUALIZATION MODES:\n  \U0001F4FA 3D Trajectory - Route path with an overlay as height\n",
        "  \U0001F525 Heatmap - Risk and intensity mapping along route\n  \U0001F426 Bird's Eye View - Top-down aerial perspective\n",
        "  \U0001F441️  First Person View - Values met along the drive\n\nDATA OVERLAYS (modelled):\n  ⚡ Speed Profile - Speed variations\n",
        "  \U0001F4CA Acceleration - Acceleration patterns\n  \U0001F50D Sensor Data - Sensor confidence in the weather\n  \U0001F697 Traffic Density - Surrounding vehicles per km\n",
        "  ⚠️  Risk Zones - High-risk stretches\n\nCURRENT SETTINGS:\n  Scenario: ", s$scenario_id %||% "None", "\n  Visualization Mode: ", input$mode,
        "\n  Active Overlays: ", if (length(overlays())) paste(overlays(), collapse = ", ") else "None", "\n  Export Format: ", input$format,
        "\n\nVR EXPORT FILES:\n  • WebXR - A-Frame page for headset browsers (Meta Quest compatible)\n  • Unity - trajectory JSON\n",
        "  • Unreal Engine - DataTable CSV\n  • OpenXR - glTF 2.0 route model\n\nPERFORMANCE METRICS:\n",
        if (!nrow(m)) "  (none yet)\n" else paste0(paste(sprintf("  • %s: %.0f%% (Target: 90%%)", m$metric, m$score), collapse = "\n"), "\n")))
    })
  })
}
