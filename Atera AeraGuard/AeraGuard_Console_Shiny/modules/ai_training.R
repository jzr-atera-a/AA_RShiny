# modules/ai_training.R -- AI · Detector > Training
# Supervised training of the drone / bird detector with Ultralytics YOLO,
# from a pretrained base (transfer learning). Augmentation covers what the
# data may lack: colour and brightness (lighting), rotation and perspective
# (view angle), scale (distance), mosaic (position in frame). Runs in the
# background; the loss and mAP curves update each epoch.

ai_training_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      column(4, section_box("Run", icon_name = "cogs",
        selectInput(ns("ds"), "Dataset (splits built)", NULL, width = "100%"),
        radioButtons(ns("backend"), "Detector", c("torchvision, BSD-3-Clause: the one we deliver" = "torchvision",
                                                  "Ultralytics YOLO, AGPL-3.0: research comparison only" = "ultralytics")),
        conditionalPanel(sprintf("input['%s'] == 'torchvision'", ns("backend")),
          selectInput(ns("arch"), "Model", AI_TV_ARCHS),
          selectInput(ns("pretrained"), "Start from", c("ImageNet backbone (recommended)" = "backbone", "Nothing (slow to learn)" = "none", "COCO detector" = "coco"))),
        conditionalPanel(sprintf("input['%s'] == 'ultralytics'", ns("backend")),
          data_note("AGPL-3.0: a model trained here cannot be shipped on the nodes without an Ultralytics licence. Use it to compare.", warn = TRUE),
        selectInput(ns("base"), "Base model", c("YOLO11n (fastest, for the Jetson)" = "yolo11n.pt", "YOLO11s" = "yolo11s.pt", "YOLOv8n" = "yolov8n.pt", "YOLOv8s" = "yolov8s.pt"))),
        textInput(ns("name"), "Run name", paste0("aeraguard_", format(Sys.Date(), "%Y%m%d"))),
        fluidRow(column(6, numericInput(ns("epochs"), "Epochs", 50, 1, 500)), column(6, numericInput(ns("imgsz"), "Image size", 640, 160, 1536, 32))),
        fluidRow(column(6, numericInput(ns("batch"), "Batch", 16, 1, 128)), column(6, textInput(ns("device"), "Device (blank = auto, cpu, 0)", ""))),
        sliderInput(ns("degrees"), "Rotation augmentation (deg)", 0, 45, 10),
        checkboxInput(ns("mosaic"), "Mosaic augmentation (positions, scales)", TRUE),
        numericInput(ns("patience"), "Stop early after epochs without gain", 20, 1),
        actionButton(ns("go"), "Start training", class = "btn-primary", icon = icon("play")), actionButton(ns("stop"), "Stop", icon = icon("stop")),
        uiOutput(ns("status")), revision_note("detector_licence"))),
      column(8, section_box("Curves", icon_name = "chart-line", plotlyOutput(ns("loss"), height = 260), plotlyOutput(ns("map"), height = 260)),
        section_box("Guidance", icon_name = "lightbulb", tags$ul(
          tags$li("CPU: start with YOLO11n, image size 320 to 416, 20 to 50 epochs. A GPU allows 640 and 100+ epochs."),
          tags$li("Small, far drones: train at the size the camera sends (or tile), and keep enough images beyond 150 m."),
          tags$li("Thermal: keep thermal and daylight images in one model (shared classes) unless the evaluation shows one modality is held back; then train a thermal-only model too."),
          tags$li("Birds are the main false alarm: keep 20 to 30% bird images in training."))))))
}

ai_training_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    observe(updateSelectInput(session, "ds", choices = dataset_choices()))
    job <- reactiveVal(NULL); st <- job_watcher(job, 3000)
    run_name <- reactiveVal(NULL)
    observeEvent(input$go, {
      ds <- input$ds; y <- file.path(ds, "data.yaml")
      if (!nzchar(ds %||% "") || !file.exists(y)) { showNotification("Build the dataset's splits first (Datasets tab)", type = "error"); return() }
      nm <- gsub("[^A-Za-z0-9_-]", "_", input$name); runs <- ai_dir("runs"); dir.create(file.path(runs, nm), showWarnings = FALSE)
      tv <- identical(input$backend %||% "torchvision", "torchvision")
      store_write_path(file.path(runs, nm, "aeraguard_run.json"), list(dataset = basename(ds), base = if (tv) input$arch else input$base, started = format(Sys.time()), by = am$who(),
                                                                     backend = if (tv) "torchvision" else "ultralytics",
                                                                     licence = if (tv) "BSD-3-Clause" else "AGPL-3.0"))
      if (tv) {
        args <- c("train", "--root", shQuote(ds), "--out", shQuote(file.path(runs, nm)), "--arch", input$arch, "--epochs", input$epochs, "--imgsz", input$imgsz,
                  "--batch", min(input$batch, 16), "--pretrained", input$pretrained, if (nzchar(input$device)) c("--device", if (input$device == "cpu") "cpu" else ""))
        r <- ai_start_job("train", args, am$cfg, label = paste("Training", nm, "(torchvision)"), progress_file = file.path(runs, nm, "progress.json"), script = AI_DETECTOR)
        if (!isTRUE(r$ok)) showNotification(r$error, type = "error") else { job(r$job); run_name(nm) }
        return()
      }
      args <- c("train", "--data", shQuote(y), "--model", input$base, "--epochs", input$epochs, "--imgsz", input$imgsz, "--batch", input$batch,
                "--project", shQuote(runs), "--name", nm, "--degrees", input$degrees, "--mosaic", as.integer(input$mosaic), "--patience", input$patience,
                if (nzchar(input$device)) c("--device", input$device))
      r <- ai_start_job("train", args, am$cfg, label = paste("Training", nm), progress_file = file.path(runs, nm, "progress.json"))
      if (!isTRUE(r$ok)) showNotification(r$error, type = "error") else { job(r$job); run_name(nm) }
    })
    observeEvent(input$stop, { j <- job(); if (!is.null(j) && ai_stop_job(j)) showNotification("Training stopped") })
    output$status <- renderUI(job_status_ui(st(), "Training"))
    curve <- reactive({ st(); n <- run_name(); req(n); d <- ai_results_curve(n); req(!is.null(d), nrow(d) > 0); d })
    output$loss <- renderPlotly({
      d <- curve()
      if ("loss" %in% names(d)) return(plot_ly(d, x = ~epoch) |> add_lines(y = ~loss, name = "loss (train)") |> layout(yaxis = list(title = "Loss"), margin = list(t = 10)))
      plot_ly(d, x = ~epoch) |> add_lines(y = ~`train/box_loss`, name = "box (train)") |> add_lines(y = ~`train/cls_loss`, name = "class (train)") |>
        add_lines(y = ~`val/box_loss`, name = "box (val)", line = list(dash = "dash")) |> layout(yaxis = list(title = "Loss"), margin = list(t = 10))
    })
    output$map <- renderPlotly({
      d <- curve()
      if ("map50" %in% names(d)) return(plot_ly(d, x = ~epoch) |> add_lines(y = ~map50, name = "mAP50 (val)") |> add_lines(y = ~precision, name = "precision") |>
                                          add_lines(y = ~recall, name = "recall") |> layout(yaxis = list(title = "", range = c(0, 1)), margin = list(t = 10)))
      plot_ly(d, x = ~epoch) |> add_lines(y = ~`metrics/mAP50(B)`, name = "mAP50") |> add_lines(y = ~`metrics/mAP50-95(B)`, name = "mAP50-95") |>
        add_lines(y = ~`metrics/precision(B)`, name = "precision") |> add_lines(y = ~`metrics/recall(B)`, name = "recall") |>
        layout(yaxis = list(title = "", range = c(0, 1)), margin = list(t = 10))
    })
  })
}
