# modules/motion_lab.R -- Lab > Motion classifier (1.9.0)
# Drone or bird from how a track moves (application Challenge 2: motion signature and cross-sensor agreement).
# Trains the logistic model the Jetson node and the fusion hub use (models/motion_weights.json), on simulated
# trajectories now and on real labelled tracks from the February flights later.

motion_lab_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("note")),
    fluidRow(
      column(5, section_box("Train", icon_name = "brain",
        p(class = "help-block", "Seven features over a 6 s window of the filtered track: mean speed, speed variation, climb variation, turn-rate variation, share of time hovering, straightness and acceleration variation."),
        radioButtons(ns("src"), "Tracks", c("Simulated drones and birds" = "sim", "Real labelled tracks (CSV)" = "csv"), inline = TRUE),
        conditionalPanel(sprintf("input['%s'] == 'sim'", ns("src")), sliderInput(ns("n"), "Tracks of each kind", 100, 1500, 600, step = 100),
                         numericInput(ns("seed"), "Seed", 0)),
        conditionalPanel(sprintf("input['%s'] == 'csv'", ns("src")),
                         fileInput(ns("csv"), "CSV: track, label (drone|bird), t, x, y, alt, vx, vy", accept = ".csv")),
        actionButton(ns("train"), "Train", class = "btn-primary", icon = icon("play")),
        downloadButton(ns("dl"), "Weights for the node (motion_weights.json)"),
        tags$ol(class = "help-block",
          tags$li("Copy the file to each node and the fusion hub as models/motion_weights.json; restart the node."),
          tags$li("The node uses it only on tracks seen by two or more sensors or with radar range (position error under 10 m): from one camera, motion is no better than chance."),
          tags$li("A drone-class track that moves like a bird is sent as 'check: moves like a bird' rather than dropped.")))),
      column(7, section_box("Result", icon_name = "chart-bar", uiOutput(ns("kpis")), plotlyOutput(ns("imp"), height = 260)))))
}

motion_lab_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    wpath <- function() file.path(lab_dir("motion"), "motion_weights.json")
    res <- reactiveVal(store_read("motion_last", NULL, simplify = TRUE))
    observeEvent(input$train, {
      a <- c("motion-train", "--out", shQuote(wpath()))
      if (identical(input$src, "csv")) { if (is.null(input$csv)) { showNotification("Choose a CSV first", type = "warning"); return() }
        a <- c(a, "--csv", shQuote(input$csv$datapath)) } else a <- c(a, "--n", as.integer(input$n), "--seed", as.integer(input$seed))
      lab_run_async(a, cfg = am$cfg, timeout = 600, message = "Training the motion classifier", done = function(r) {
        if (!isTRUE(r$ok)) { showNotification(r$error %||% "Failed", type = "error", duration = 15); return() }
        r$at <- format(Sys.time(), "%Y-%m-%d %H:%M"); res(r); store_write("motion_last", r)
        audit_log("motion_train", sprintf("accuracy %s", r$test_accuracy), r$trained_on) })
    })
    output$note <- renderUI({ r <- res(); hw_note("hw_motion", live = !is.null(r) && identical(r$simulated, FALSE)) })
    output$kpis <- renderUI({ r <- res(); if (is.null(r)) return(p("Press Train."))
      pc <- function(x) if (is.null(x) || is.na(x)) "-" else sprintf("%.1f%%", 100 * as.numeric(x))
      tagList(kpi_row(kpi_card("Accuracy (held out)", pc(r$test_accuracy), sprintf("%s test windows", r$n_test), "check", "brand"),
                      kpi_card("Drones kept", pc(r$drone_recall), "drone recall", "crosshairs", if ((r$drone_recall %||% 0) >= 0.9) "ok" else "warn"),
                      kpi_card("Birds rejected", pc(r$bird_rejection), "bird tracks marked bird", "dove", "brand"),
                      kpi_card("Single camera", pc(r$single_camera_accuracy), "why the node gates it", "video", "warn")),
              p(class = "help-block", sprintf("Trained on %s, %s.", r$trained_on, r$at %||% ""))) })
    output$imp <- renderPlotly({ r <- res(); req(r, r$importance); im <- unlist(r$importance)
      plot_ly(x = unname(im), y = names(im), type = "bar", orientation = "h", marker = list(color = TONES$m2)) |>
        layout(xaxis = list(title = "Weight on standardised feature (absolute)"), yaxis = list(title = ""), margin = list(t = 10)) })
    output$dl <- downloadHandler(filename = function() "motion_weights.json",
                                 content = function(f) if (file.exists(wpath())) file.copy(wpath(), f) else writeLines("{}", f))
  })
}
