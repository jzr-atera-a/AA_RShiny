# modules/acoustic_lab.R -- Lab · Open tools > Sensing labs > Acoustic lab
# The non-RF sensor, before hardware: Acoular (BSD) simulates the miniDSP UMA-16 v2 (16 MEMS microphones, 4 x 4,
# 42 mm pitch) hearing a moving drone over wind, traffic, birds or a propeller aircraft at physical levels (dB SPL);
# pyroomacoustics (MIT) finds the bearing; scikit-learn (BSD) learns drone / no drone. Real recordings (for example
# the CC BY 4.0 audio of the Svanström multi-sensor dataset, or our own UMA-16 recordings) can be added.

acoustic_lab_ui <- function(id) {
  ns <- NS(id)
  tagList(
    data_note("Simulation shows trends (range, background, SNR), not trial performance. Add real recordings as soon as the array arrives, and keep a real-only test set."),
    fluidRow(
      column(6, section_box("What the array hears", icon_name = "wave-square",
        actionButton(ns("example"), "Simulate a pass at 150 m", icon = icon("play")),
        plotOutput(ns("spec"), height = 300), uiOutput(ns("ex_note")))),
      column(6, section_box("Bearing from the 16 microphones", icon_name = "compass",
        plotOutput(ns("bearing_ex"), height = 300),
        p(class = "suite-note", "One simulated pass at 100 m, 30 m up: true bearing (line) and the NormMUSIC estimate every 0.25 s (points)."))),
    ),
    fluidRow(
      column(6, section_box("Bearing accuracy by range and SNR", icon_name = "crosshairs",
        fluidRow(column(6, sliderInput(ns("bn"), "Simulated passes", 6, 36, 12, step = 3)),
                 column(6, selectInput(ns("method"), "Method", c("NormMUSIC", "MUSIC", "SRP")))),
        actionButton(ns("bearing"), "Run", icon = icon("play")), uiOutput(ns("bearing_status")),
        plotOutput(ns("bearing_plot"), height = 260), tableOutput(ns("bearing_table")))),
      column(6, section_box("Drone / no-drone classifier", icon_name = "brain",
        sliderInput(ns("n"), "Simulated clips (2 s each, about 0.5 s per clip to make)", 100, 2000, 400, step = 100),
        actionButton(ns("make"), "Make simulated clips", icon = icon("magic")), uiOutput(ns("make_status")),
        textInput(ns("src"), "Add real recordings: folder of WAV files on this PC (labels from folder or file names: drone / DRONE_ ... else no drone)", ""),
        actionButton(ns("import"), "Add the folder", icon = icon("folder-plus")),
        tags$hr(),
        actionButton(ns("train"), "Train and evaluate", class = "btn-primary", icon = icon("graduation-cap")), uiOutput(ns("train_status")),
        uiOutput(ns("eval")),
        fileInput(ns("wav"), "Try a recording (.wav)", accept = ".wav"), uiOutput(ns("classify"))))
    ),
    section_box("Results by condition", icon_name = "table", DT::DTOutput(ns("cond")))
  )
}

acoustic_lab_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    data_dir <- lab_dir("acoustic", "dataset"); model <- file.path(lab_dir("acoustic"), "acoustic_model.joblib")
    ex_file <- file.path(lab_dir("acoustic"), "example.json")
    ex <- reactiveVal(lab_read_json(ex_file))
    observeEvent(input$example, {
      lab_run_async(c("acoustic-example", "--out", shQuote(ex_file)), cfg = am$cfg, timeout = 180, message = "Simulating a pass (about 10 s)",
        done = function(r) if (!isTRUE(r$ok)) showNotification(r$error %||% "Failed", type = "error", duration = 15) else ex(lab_read_json(ex_file)))
    })
    output$spec <- renderPlot({
      e <- ex(); shiny::validate(shiny::need(!is.null(e), "Press 'Simulate a pass at 150 m'."))
      op <- par(mfrow = c(1, 2), mar = c(3.5, 3.5, 2, 0.5), mgp = c(2, 0.6, 0)); on.exit(par(op))
      for (k in c("drone_150m", "background_only")) {
        m <- as.matrix(e[[k]]$db); f <- unlist(e[[k]]$freq_hz)
        image(seq_len(nrow(m)) * 0.032, f, m, col = hcl.colors(64, "viridis"), zlim = c(-70, 0), xlab = "Time (s)", ylab = "Frequency (Hz)",
              main = if (k == "drone_150m") "Drone at 150 m + wind" else "Wind only")
      }
    })
    output$ex_note <- renderUI({
      e <- ex(); req(e)
      p(class = "suite-note", sprintf("Drone %.0f dB SPL at 1 m, wind %.0f dB SPL: in-band SNR %.1f dB at the array. The blade-pass harmonics are the stripes the classifier and the bearing finder use.",
                                      e$drone_150m$source_db, e$drone_150m$background_db, e$drone_150m$snr_db))
    })
    output$bearing_ex <- renderPlot({
      e <- ex(); shiny::validate(shiny::need(!is.null(e$bearing), "Press 'Simulate a pass at 150 m'."))
      tr <- unlist(e$bearing$true); es <- unlist(e$bearing$estimated); t <- (seq_along(tr) - 0.5) * 0.25
      par(mar = c(3.5, 3.5, 1, 0.5), mgp = c(2, 0.6, 0))
      plot(t, tr, type = "l", lwd = 2, col = "#00A39A", ylim = range(c(tr, es)) + c(-10, 10), xlab = "Time (s)", ylab = "Bearing (deg from north)")
      points(t, es, pch = 19, col = "#C0392B"); legend("topleft", c("True", "Estimated"), col = c("#00A39A", "#C0392B"), lwd = c(2, NA), pch = c(NA, 19), bty = "n")
    })
    # bearing study
    bjob <- reactiveVal(NULL); bst <- job_watcher(bjob)
    bfile <- reactiveVal(lab_latest("^bearing_[0-9A-Za-z_]+\\.json$"))
    observeEvent(input$bearing, {
      f <- file.path(lab_dir("results"), paste0("bearing_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".json")); prog <- lab_progress_file("bearing")
      r <- lab_start_job("acoustic_bearing", c("acoustic-bearing", "--out", shQuote(f), "--n", input$bn, "--method", input$method, "--progress", shQuote(prog)),
                         am$cfg, label = "Bearing study", progress_file = prog, meta = list(file = f))
      if (!isTRUE(r$ok)) showNotification(r$error, type = "error") else bjob(r$job)
    })
    observe({ s <- bst(); if (!is.null(s) && s$state == "done") bfile(bjob()$file) })
    output$bearing_status <- renderUI(job_status_ui(bst(), "Bearing study", show_answer = FALSE))
    bres <- reactive(lab_read_json(bfile()))
    output$bearing_plot <- renderPlot({
      b <- bres(); shiny::validate(shiny::need(!is.null(b), "Run the study (about 2 s per pass)."))
      s <- as.data.frame(b$summary); req(nrow(s) > 0)
      par(mar = c(3.5, 3.5, 1, 0.5), mgp = c(2, 0.6, 0))
      snrs <- sort(unique(s$snr_db)); cols <- c("#C0392B", "#D68910", "#1E9E62")[seq_along(snrs)]
      plot(NA, xlim = range(s$range_m), ylim = c(0, max(5, max(s$median_err_deg) * 1.1)), xlab = "Range (m)", ylab = "Median bearing error (deg)")
      for (i in seq_along(snrs)) { x <- s[s$snr_db == snrs[i], ]; lines(x$range_m, x$median_err_deg, col = cols[i], lwd = 2, type = "b", pch = 19) }
      legend("topleft", paste("SNR", snrs, "dB"), col = cols, lwd = 2, bty = "n")
    })
    output$bearing_table <- renderTable({ b <- bres(); req(b, length(b$summary)); s <- as.data.frame(b$summary); names(s) <- c("Range (m)", "SNR (dB)", "Frames", "Median error (deg)", "Within 10 deg"); s })
    # classifier
    mjob <- reactiveVal(NULL); mst <- job_watcher(mjob)
    observeEvent(input$make, {
      prog <- lab_progress_file("acoustic_dataset")
      r <- lab_start_job("acoustic_dataset", c("acoustic-dataset", "--out", shQuote(data_dir), "--n", input$n, "--seed", as.integer(Sys.time()) %% 10000, "--progress", shQuote(prog)),
                         am$cfg, label = "Simulated clips", progress_file = prog)
      if (!isTRUE(r$ok)) showNotification(r$error, type = "error") else mjob(r$job)
    })
    output$make_status <- renderUI({
      s <- mst(); lab <- file.path(data_dir, "labels.csv")
      n <- if (file.exists(lab)) nrow(utils::read.csv(lab)) else 0
      tagList(job_status_ui(s, "Clips"), p(class = "suite-note", sprintf("%d clips in the dataset.", n)))
    })
    observeEvent(input$import, {
      req(nzchar(input$src))
      if (!dir.exists(input$src)) { showNotification("Folder not found on this PC", type = "error"); return() }
      src <- input$src
      lab_run_async(c("acoustic-import", "--src", shQuote(src), "--out", shQuote(data_dir)), cfg = am$cfg, message = "Adding recordings",
        done = function(r) if (isTRUE(r$ok)) { showNotification(sprintf("%d recordings added (%d clips in all)", r$imported, r$total)); audit_log("acoustic_import", src, r$imported) }
                           else showNotification(r$error %||% "Failed", type = "error", duration = 15))
    })
    tjob <- reactiveVal(NULL); tst <- job_watcher(tjob)
    observeEvent(input$train, {
      if (!file.exists(file.path(data_dir, "labels.csv"))) { showNotification("Make simulated clips or add recordings first", type = "warning"); return() }
      r <- lab_start_job("acoustic_train", c("acoustic-train", "--data", shQuote(data_dir), "--model", shQuote(model)), am$cfg, label = "Training")
      if (!isTRUE(r$ok)) showNotification(r$error, type = "error") else tjob(r$job)
    })
    output$train_status <- renderUI(job_status_ui(tst(), "Training", show_answer = FALSE))
    ev <- reactive({ tst(); lab_read_json(paste0(model, ".eval.json")) })
    output$eval <- renderUI({
      e <- ev(); req(e)
      kv_table(list(Clips = sprintf("%d (%d test)", e$clips, e$test), Precision = e$precision, Recall = e$recall, F1 = e$f1,
                    `False alarms` = sprintf("%.0f%% of no-drone clips", 100 * (e$by_condition$false_alarm_rate[e$by_condition$group == "all"] %||% NA))))
    })
    output$cond <- DT::renderDT({
      e <- ev(); shiny::validate(shiny::need(!is.null(e) && length(e$by_condition), "Train a model to see results by background, range and SNR."))
      d <- as.data.frame(e$by_condition); names(d) <- c("Group", "Value", "Clips", "Recall", "False alarm rate", "Accuracy")
      DT::datatable(d, rownames = FALSE, options = list(pageLength = 20, dom = "tip"))
    })
    cls <- reactiveVal(NULL)
    observeEvent(input$wav, {
      if (!file.exists(model)) { showNotification("Train a model first", type = "warning"); return() }
      lab_run_async(c("acoustic-classify", "--model", shQuote(model), "--wav", shQuote(input$wav$datapath)), cfg = am$cfg,
                    message = "Classifying the recording", done = function(r) cls(r))
    })
    output$classify <- renderUI({
      r <- cls(); req(r)
      if (!isTRUE(r$ok)) status_pill(r$error, "error") else
        div(status_pill(sprintf("Highest drone probability %.0f%%", 100 * r$max_p_drone), if (r$max_p_drone >= 0.5) "warn" else "ok"),
            p(class = "suite-note", paste(sprintf("%.0f s: %.0f%%", r$windows$t_s, 100 * r$windows$p_drone), collapse = " · ")))
    })
  })
}
