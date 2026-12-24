# modules/ai_inference.R -- AI · Detector > Inference
# Runs a model on an image, a folder or a video (daylight or thermal) and
# shows the detections with boxes: quick checks on new footage, and the
# false-alarm review (birds, aircraft) before a test day.

ai_inference_ui <- function(id) {
  ns <- NS(id)
  tagList(fluidRow(
    column(4, section_box("Run", icon_name = "play-circle",
      selectInput(ns("model"), "Model", NULL, width = "100%"),
      fileInput(ns("upload"), "Upload images or a short video", multiple = TRUE, accept = c(".jpg", ".jpeg", ".png", ".mp4", ".avi", ".mov")),
      textInput(ns("path"), "Or a folder / video path on this PC", width = "100%"),
      sliderInput(ns("conf"), "Confidence threshold", 0.05, 0.95, 0.25, step = 0.05),
      numericInput(ns("imgsz"), "Image size", 640, 160, 1536, 32), numericInput(ns("every"), "Save every n-th annotated frame", 1, 1),
      actionButton(ns("go"), "Detect", class = "btn-primary", icon = icon("crosshairs")), uiOutput(ns("status")))),
    column(8, section_box("Results", icon_name = "images", uiOutput(ns("kpis")), selectInput(ns("pick"), "Annotated frame", NULL, width = "100%"),
      imageOutput(ns("frame"), height = "auto"), DTOutput(ns("table"))))))
}

ai_inference_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    observe(updateSelectInput(session, "model", choices = model_choices(am$cfg)))
    job <- reactiveVal(NULL); st <- job_watcher(job, 1500); out_dir <- reactiveVal(NULL)
    observeEvent(input$go, {
      req(nzchar(input$model %||% ""))
      src <- if (!is.null(input$upload)) {
        d <- file.path(ai_dir("uploads"), format(Sys.time(), "%Y%m%d_%H%M%S")); dir.create(d, recursive = TRUE)
        file.copy(input$upload$datapath, file.path(d, input$upload$name)); if (nrow(input$upload) == 1) file.path(d, input$upload$name) else d
      } else input$path
      if (!nzchar(src) || !file.exists(src)) { showNotification("Upload files or give a path that exists", type = "error"); return() }
      od <- file.path(ai_dir("predictions"), format(Sys.time(), "%Y%m%d_%H%M%S")); out_dir(od)
      tvm <- identical(ai_backend_of(input$model), "torchvision")
      args <- if (tvm) c("predict", "--model", shQuote(input$model), "--source", shQuote(src), "--out", shQuote(od), "--conf", input$conf)
              else c("predict", "--model", shQuote(input$model), "--source", shQuote(src), "--out", shQuote(od), "--conf", input$conf, "--imgsz", input$imgsz, "--save-every", input$every)
      r <- ai_start_job("predict", args, am$cfg, label = "Detection", script = ai_script_for(input$model))
      if (!isTRUE(r$ok)) showNotification(r$error, type = "error") else job(r$job)
    })
    output$status <- renderUI(job_status_ui(st(), "Detection"))
    dets <- reactive({ s <- st(); req(s, s$state == "done"); f <- file.path(out_dir(), "detections.csv"); req(file.exists(f)); utils::read.csv(f, stringsAsFactors = FALSE) })
    observe({ s <- st(); req(s, s$state == "done"); fr <- list.files(out_dir(), pattern = "\\.jpg$"); updateSelectInput(session, "pick", choices = fr) })
    output$kpis <- renderUI({ d <- dets(); kpi_row(kpi_card("Detections", nrow(d), NULL, "crosshairs"), kpi_card("Drone", sum(d$class %in% DRONE_CLASSES), sprintf("fixed-wing %d, hybrid %d", sum(d$class == "fixed_wing"), sum(d$class == "hybrid_vtol")), "paper-plane", "error"),
      kpi_card("Bird", sum(d$class == "bird"), NULL, "dove"), kpi_card("Payloads", sum(d$class == "payload"), NULL, "box"),
      kpi_card("Frames with a drone", length(unique(d$frame[d$class %in% DRONE_CLASSES])), NULL, "film")) })
    output$frame <- renderImage({ req(nzchar(input$pick %||% "")); list(src = file.path(out_dir(), input$pick), width = "100%", alt = input$pick) }, deleteFile = FALSE)
    output$table <- renderDT({ d <- dets(); req(nrow(d) > 0); datatable(d, rownames = FALSE, options = list(dom = "tp", pageLength = 10)) })
  })
}
