# modules/detector.R -- M1 > Detector
# Drone and bird model evaluations by condition (BigQuery model_evaluations,
# or DEMO rows until there are real ones), and the live class mix.

DEMO_MODEL_EVALUATIONS <- data.frame(
  model_version = "demo-v0", dataset = c("held-out drone + bird", "held-out drone + bird", "Isaac Sim prison scenes"),
  condition = c("day", "night (thermal)", "rain / fog"), precision = c(0.90, 0.84, 0.80), recall = c(0.83, 0.74, 0.69),
  map50 = c(0.86, 0.78, 0.73), images = c(1200L, 640L, 900L), stringsAsFactors = FALSE)

detector_ui <- function(id) {
  ns <- NS(id)
  tagList(data_note("Baseline from the application: YOLO detector mAP 0.87, precision 0.91, recall 0.84 (CAM Pathfinder 1). M1 retrains it on drone, bird and synthetic prison scenes; record each evaluation in BigQuery model_evaluations."),
    div(style = "margin-bottom:8px;", actionButton(ns("load"), "Load from BigQuery", icon = icon("database")), uiOutput(ns("source"), inline = TRUE)),
    fluidRow(column(7, section_box("Evaluations", icon_name = "table", DTOutput(ns("table")))),
             column(5, section_box("Precision and recall by condition", icon_name = "chart-bar", plotlyOutput(ns("chart"), height = 300)))),
    section_box("Live class mix (last 5 minutes)", icon_name = "dove", plotlyOutput(ns("mix"), height = 220)),
    section_box("Recorded footage check (M1: drones detected in recorded day and night footage)", icon_name = "film",
      uiOutput(ns("fnote")),
      p(class = "help-block", "Makes day, dusk, night and thermal clips with frame-by-frame truth, then reports the share of drone frames detected, day and night. Give a detections CSV (source, frame, class) from the trained model to grade the model; without one a SIMULATED detector is used."),
      actionButton(ns("fmake"), "Make simulated clips", icon = icon("video")),
      textInput(ns("fdet"), "Model detections CSV (optional)", ""),
      actionButton(ns("fcheck"), "Check the clips", class = "btn-primary", icon = icon("check")),
      uiOutput(ns("fsum")), DTOutput(ns("ftbl"))))
}

detector_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    local_ev <- ai_evaluations()
    evals <- reactiveVal(if (nrow(local_ev)) local_ev[local_ev$evaluated_at == max(local_ev$evaluated_at), c("model_version", "dataset", "condition_label", "precision", "recall", "map50", "images")] |> setNames(c("model_version", "dataset", "condition", "precision", "recall", "map50", "images")) else DEMO_MODEL_EVALUATIONS)
    src <- reactiveVal(if (nrow(local_ev)) "lab" else "demo")
    observeEvent(input$load, {
      g <- am$cfg$google
      r <- tryCatch(bq_query(g$project, g$dataset, bq_schema()$sql_model_evaluations), error = function(e) { showNotification(conditionMessage(e), type = "error"); NULL })
      if (!is.null(r) && nrow(r) > 0) { evals(as.data.frame(r)); src("bigquery") } else if (!is.null(r)) showNotification("No rows yet in model_evaluations")
    })
    output$source <- renderUI(switch(src(), demo = tagList(demo_pill(), " until the first evaluation in AI · Detector > Evaluation"), lab = status_pill("Latest evaluation from the detector lab", "ok"), status_pill("BigQuery", "ok")))
    output$table <- renderDT(datatable(evals(), rownames = FALSE, options = list(dom = "t")) |> formatRound(c("precision", "recall", "map50"), 2))
    output$chart <- renderPlotly({
      e <- evals()
      e <- utils::head(e, 12)
      plot_ly(e, x = ~condition, y = ~precision, name = "Precision", type = "bar", marker = list(color = TONES$m1)) |>
        add_trace(y = ~recall, name = "Recall", marker = list(color = TONES$m3)) |>
        layout(barmode = "group", yaxis = list(range = c(0, 1), title = ""), xaxis = list(title = ""), margin = list(t = 10))
    })
    fres <- reactiveVal(store_read("footage_check_last", NULL, simplify = TRUE))
    fdir <- function() lab_dir("footage")
    observeEvent(input$fmake, lab_run_async(c("footage", "--out", shQuote(fdir()), "--seconds", 6), cfg = am$cfg, timeout = 240,
      message = "Drawing day, night and thermal clips", done = function(r)
        if (!isTRUE(r$ok)) showNotification(r$error %||% "Failed", type = "error", duration = 15) else showNotification(sprintf("%d clips in %s", length(r$clips), fdir()))))
    observeEvent(input$fcheck, {
      a <- c("footage-check", "--folder", shQuote(fdir()), if (nzchar(input$fdet)) c("--detections", shQuote(input$fdet)))
      lab_run_async(a, cfg = am$cfg, timeout = 120, message = "Checking the clips", done = function(r) {
        if (!isTRUE(r$ok)) { showNotification(r$error %||% "Make the clips first", type = "error", duration = 15); return() }
        r$checked_at <- format(Sys.time(), "%Y-%m-%d %H:%M"); fres(r); store_write("footage_check_last", r)
        audit_log("footage_check", sprintf("day %.0f%%, night %.0f%%", 100 * r$day_rate, 100 * r$night_rate), r$detector) }) })
    output$fnote <- renderUI(hw_note("hw_footage"))
    output$fsum <- renderUI({ r <- fres(); req(r)
      kpi_row(kpi_card("Day and dusk", sprintf("%.0f%%", 100 * r$day_rate), "drone frames detected", "sun", if (r$day_rate >= 0.8) "ok" else "warn"),
              kpi_card("Night", sprintf("%.0f%%", 100 * r$night_rate), "RGB and thermal", "moon", if (r$night_rate >= 0.8) "ok" else "warn"),
              kpi_card("Detector", if (isTRUE(r$simulated)) "simulated" else "model", r$checked_at %||% "", "brain", if (isTRUE(r$simulated)) "warn" else "ok")) })
    output$ftbl <- renderDT({ r <- fres(); req(r); datatable(as.data.frame(r$clips), rownames = FALSE, options = list(dom = "t")) })
    output$mix <- renderPlotly({
      invalidateLater(5000); isolate(hub_tick(am)); d <- hub$detections; d <- d[as.numeric(d$time) > as.numeric(Sys.time()) - 300, ]; req(nrow(d) > 0)
      t <- as.data.frame(table(cls = d$cls))
      plot_ly(t, x = ~Freq, y = ~cls, type = "bar", orientation = "h", marker = list(color = ifelse(t$cls == "bird", TONES$bird, TONES$error))) |>
        layout(xaxis = list(title = "Detections"), yaxis = list(title = ""), margin = list(t = 10))
    })
  })
}
