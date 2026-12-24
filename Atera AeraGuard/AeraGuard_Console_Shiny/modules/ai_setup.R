# modules/ai_setup.R -- AI · Detector > Python and models
# Checks the Python backend (Ultralytics, PyTorch, GPU), shows how to install
# it, lists trained models and exports one to ONNX for the Jetson.

ai_setup_ui <- function(id) {
  ns <- NS(id)
  tagList(
    data_note("The detector lab runs YOLO (Ultralytics) in Python on this PC. Install once: python -m venv python_backend/.venv, then python_backend/.venv/bin/pip install -r python_backend/requirements.txt (Windows: .venv\\Scripts\\pip). A GPU is optional: training runs on CPU, slower."),
    fluidRow(
      column(5, section_box("Python backend", icon_name = "python", actionButton(ns("check"), "Check", icon = icon("sync"), class = "btn-primary"), uiOutput(ns("check_out")))),
      column(7, section_box("Trained models", icon_name = "brain", DTOutput(ns("models")),
        div(style = "margin-top:8px;", selectInput(ns("export_fmt"), NULL, c("ONNX (for TensorRT on the Jetson)" = "onnx", "TorchScript" = "torchscript"), width = "300px"),
            actionButton(ns("export"), "Export selected", icon = icon("file-export")), uiOutput(ns("export_out")))))),
    section_box("Deploying to the camera nodes", icon_name = "microchip", tags$ol(
      tags$li("Export the best model to ONNX here."),
      tags$li("Copy it to each Jetson Orin Nano and build a TensorRT engine there: trtexec --onnx=best.onnx --saveEngine=best.engine --fp16."),
      tags$li("Point the node's detector at the engine; record the node's frame rate in M1 > Sensor nodes."),
      tags$li("Log the model version with each evaluation (AI · Detector > Evaluation), so results and evidence name the model that made them."))),
    section_box("Speed on the Jetson boards (estimates)", icon_name = "tachometer-alt", hw_note("hw_speed"),
      selectInput(ns("sp_model"), "Model", names(MODEL_GFLOPS), width = "380px"),
      p(class = "help-block", "Frames a second = peak compute x assumed share of peak / model GFLOPs, capped at 120. The share of peak is an assumption: the measured figure comes from 'aeraguard_node benchmark' on the board, shown in Jetson · Live > Node health."),
      tableOutput(ns("sp_tbl")))
  )
}

ai_setup_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    chk <- reactiveVal(NULL)
    observeEvent(input$check, py_run_async("check", cfg = am$cfg, timeout = 180, message = "Checking Python",
                                           done = function(r) { r$python_found <- nzchar(ai_python(am$cfg)); chk(r) }))
    output$check_out <- renderUI({
      r <- chk(); if (is.null(r)) return(p("Press Check."))
      if (!isTRUE(r$python_found)) return(data_note("Python not found. Set ai.python_path in config/console_config.yml or the AERAGUARD_PYTHON variable.", warn = TRUE))
      kv_table(list(Python = paste(r$python %||% "-", r$executable %||% ""), OpenCV = r$cv2 %||% "missing", Ultralytics = r$ultralytics %||% "missing",
                    PyTorch = r$torch %||% "missing", Device = if (isTRUE(r$cuda)) paste("GPU:", r$device) else "CPU",
                    `Can train` = if (isTRUE(r$can_train)) "Yes" else "No: install the requirements"))
    })
    models <- reactive({ input$check; input$export; ai_models() })
    output$models <- renderDT(datatable(models()[, c("name", "dataset", "base", "epochs", "map50", "created")], rownames = FALSE, selection = "single",
                                        options = list(dom = "t", pageLength = 20)) |> formatRound("map50", 3))
    output$sp_tbl <- renderTable(jetson_speed_estimates(input$sp_model %||% names(MODEL_GFLOPS)[1])[, c("Board", "Peak compute (TOPS)", "Precision", "Assumed share of peak", "Model GFLOPs", "Estimated fps", "Source")],
                                 striped = TRUE, spacing = "s")
    res <- reactiveVal(NULL)
    observeEvent(input$export, {
      i <- input$models_rows_selected; m <- models()
      if (length(i) == 0 || is.na(m$weights[i])) { showNotification("Select a trained model", type = "warning"); return() }
      tvm <- identical(ai_backend_of(m$weights[i]), "torchvision")
      args <- if (tvm) c("export", "--model", shQuote(m$weights[i]), "--out", shQuote(sub("\\.pt$", ".onnx", m$weights[i])), "--opset", "15")
              else c("export", "--model", shQuote(m$weights[i]), "--format", input$export_fmt)
      py_run_async(args, cfg = am$cfg, timeout = 900, script = ai_script_for(m$weights[i]), message = "Exporting the model", done = function(r) res(r))
    })
    output$export_out <- renderUI({ r <- res(); if (is.null(r)) return(NULL); if (isTRUE(r$ok)) data_note(paste("Exported:", r$exported, "-", r$`next`)) else data_note(r$error, warn = TRUE) })
  })
}
