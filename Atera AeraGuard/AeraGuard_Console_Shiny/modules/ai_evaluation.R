# modules/ai_evaluation.R -- AI · Detector > Evaluation
# Precision, recall and mAP overall and per condition: camera (daylight vs
# thermal), lighting, distance band, view angle, elevation, position in the
# frame and data source. Shows where the model is weak; sends the rows to
# BigQuery model_evaluations; the M1 Detector tab reads the same rows.

ai_evaluation_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(column(4, section_box("Evaluate", icon_name = "vial",
        selectInput(ns("model"), "Model", NULL, width = "100%"), selectInput(ns("ds"), "Dataset", NULL, width = "100%"),
        selectInput(ns("split"), "Split", c("test", "val")), numericInput(ns("imgsz"), "Image size", 640, 160, 1536, 32),
        numericInput(ns("min"), "Smallest group to report", 5, 1),
        actionButton(ns("go"), "Run evaluation", class = "btn-primary", icon = icon("play")), uiOutput(ns("status")),
        hr(), actionButton(ns("bq"), "Send all evaluations to BigQuery", icon = icon("upload")), uiOutput(ns("bq_out")))),
      column(8, section_box("By condition", icon_name = "chart-bar", selectInput(ns("cond"), NULL, c("modality", "lighting", "distance", "angle", "elevation", "position", "source"), width = "200px"),
        plotlyOutput(ns("chart"), height = 300), uiOutput(ns("weakest"))))),
    section_box("All evaluations", icon_name = "table", DTOutput(ns("table")), downloadButton(ns("csv"), "Download CSV")))
}

ai_evaluation_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    tick <- reactiveVal(0)
    observe({ tick(); updateSelectInput(session, "model", choices = model_choices(am$cfg)); updateSelectInput(session, "ds", choices = dataset_choices()) })
    job <- reactiveVal(NULL); st <- job_watcher(job, 2000)
    observeEvent(input$go, {
      req(nzchar(input$model %||% ""), nzchar(input$ds %||% ""))
      model_name <- if (grepl("weights/best.pt$", input$model)) basename(dirname(dirname(input$model))) else if (identical(ai_backend_of(input$model), "torchvision")) basename(dirname(input$model)) else sub("\\.pt$", "", basename(input$model))
      out_csv <- file.path(ai_dir("evaluations"), sprintf("%s__%s__%s.csv", model_name, basename(input$ds), format(Sys.time(), "%Y%m%d_%H%M%S")))
      tvm <- identical(ai_backend_of(input$model), "torchvision")
      args <- if (tvm) c("evaluate", "--model", shQuote(input$model), "--root", shQuote(input$ds), "--split", input$split, "--min-images", input$min, "--out-csv", shQuote(out_csv))
              else c("evaluate", "--model", shQuote(input$model), "--root", shQuote(input$ds), "--split", input$split, "--imgsz", input$imgsz, "--min-images", input$min, "--out-csv", shQuote(out_csv))
      r <- ai_start_job("evaluate", args, am$cfg, label = "Evaluation", script = ai_script_for(input$model))
      if (!isTRUE(r$ok)) showNotification(r$error, type = "error") else job(r$job)
    })
    output$status <- renderUI({ s <- st(); if (!is.null(s) && s$state == "done") isolate(tick(tick() + 1)); job_status_ui(s, "Evaluation") })
    ev <- reactive({ tick(); st(); ai_evaluations() })
    latest <- reactive({ e <- ev(); req(nrow(e) > 0); last <- max(e$evaluated_at); e[e$evaluated_at == last, ] })
    output$chart <- renderPlotly({
      e <- latest(); e <- e[e$condition == input$cond, ]; req(nrow(e) > 0)
      plot_ly(e, x = ~value, y = ~precision, name = "Precision", type = "bar", marker = list(color = TONES$m1)) |>
        add_trace(y = ~recall, name = "Recall", marker = list(color = TONES$m3)) |> add_trace(y = ~map50, name = "mAP50", marker = list(color = TONES$m2)) |>
        layout(barmode = "group", yaxis = list(range = c(0, 1), title = ""), xaxis = list(title = ""), margin = list(t = 10))
    })
    output$weakest <- renderUI({
      e <- latest(); e <- e[e$condition != "all" & e$images >= input$min, ]; req(nrow(e) > 0)
      w <- utils::head(e[order(e$map50), ], 3)
      data_note(paste0("Weakest groups (", e$model_version[1], "): ", paste(sprintf("%s %s (mAP50 %.2f, %d images)", w$condition, w$value, w$map50, w$images), collapse = "; "),
                       ". Add real or synthetic images for these conditions, then retrain."), warn = TRUE)
    })
    output$table <- renderDT({ e <- ev(); req(nrow(e) > 0); datatable(e[order(e$evaluated_at, decreasing = TRUE), c("evaluated_at", "model_version", "dataset", "split", "condition_label", "images", "precision", "recall", "map50", "map50_95")],
      rownames = FALSE, options = list(pageLength = 15)) |> formatRound(c("precision", "recall", "map50", "map50_95"), 3) })
    output$csv <- downloadHandler(filename = function() "AeraGuard_model_evaluations.csv", content = function(f) utils::write.csv(ev(), f, row.names = FALSE))
    bq_msg <- reactiveVal(NULL)
    output$bq_out <- renderUI(if (!is.null(bq_msg())) data_note(bq_msg()))
    observeEvent(input$bq, {
      g <- am$cfg$google
      r <- tryCatch(sprintf("%d rows sent", bq_insert(g$project, g$dataset, "model_evaluations", bq_rows_model_evaluations(ev()))), error = function(e) paste("Failed:", conditionMessage(e)))
      bq_msg(r)
    })
  })
}
