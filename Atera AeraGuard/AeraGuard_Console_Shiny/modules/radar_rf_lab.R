# modules/radar_rf_lab.R -- Lab · Open tools > Sensing labs > Radar and RF
# Only needed if the kit takes the radar or RF-detector option (Plan > Equipment). Radar: micro-Doppler of drones
# (spinning blades) and birds (flapping wings), drone / bird classifier; real data from the KTH 77 GHz dataset
# (CC BY 4.0) or a folder of labelled recordings. RF: 2.4 GHz energy patterns (frequency-hopping control, video
# downlink, Wi-Fi, Bluetooth), drone / no-drone classifier; real data from DroneRF (CC BY 4.0). Nothing is decoded.

radar_rf_lab_ui <- function(id) {
  ns <- NS(id)
  tagList(
    data_note("Simulated returns show what separates drones from birds; real recordings decide. Passive RF detection only measures energy patterns: it does not demodulate or read any transmission."),
    fluidRow(
      column(6, section_box("Radar micro-Doppler", icon_name = "satellite-dish",
        actionButton(ns("rex"), "Show a drone and a bird", icon = icon("eye")), plotOutput(ns("rspec"), height = 260),
        fluidRow(column(6, selectInput(ns("rsrc"), "Training data", c("Simulated" = "sim", "Folder of recordings" = "folder", "KTH 77 GHz .mat" = "kth"))),
                 column(6, selectInput(ns("fc"), "Radar band (simulation)", c("24 GHz" = "24e9", "77 GHz" = "77e9", "9.4 GHz (X band)" = "9.4e9")))),
        conditionalPanel(sprintf("input['%s'] != 'sim'", ns("rsrc")), textInput(ns("rpath"), "Path on this PC", "")),
        sliderInput(ns("rn"), "Simulated samples", 100, 3000, 400, step = 100),
        actionButton(ns("rtrain"), "Train and evaluate", class = "btn-primary", icon = icon("graduation-cap")), uiOutput(ns("rres")))),
      column(6, section_box("RF (2.4 GHz)", icon_name = "broadcast-tower",
        p("Scenes: drone control link (narrow hopping bursts), drone video downlink (wide, continuous), Wi-Fi, Bluetooth, idle."),
        selectInput(ns("fsrc"), "Training data", c("Simulated" = "sim", "DroneRF folder" = "dronerf")),
        conditionalPanel(sprintf("input['%s'] == 'dronerf'", ns("fsrc")), textInput(ns("fpath"), "DroneRF folder on this PC", "")),
        sliderInput(ns("fn"), "Simulated scenes", 100, 2000, 300, step = 100),
        actionButton(ns("ftrain"), "Train and evaluate", class = "btn-primary", icon = icon("graduation-cap")), uiOutput(ns("fres"))))
    )
  )
}

radar_rf_lab_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    ex <- reactiveVal(NULL)
    observeEvent(input$rex, {
      f <- file.path(lab_dir("radar"), "example.json")
      lab_run_async(c("radar-example", "--out", shQuote(f)), cfg = am$cfg, message = "Simulating a drone and a bird",
        done = function(r) if (isTRUE(r$ok)) ex(lab_read_json(f)) else showNotification(r$error %||% "Failed", type = "error", duration = 15))
    })
    output$rspec <- renderPlot({
      e <- ex(); shiny::validate(shiny::need(!is.null(e), "Press 'Show a drone and a bird'."))
      op <- par(mfrow = c(1, 2), mar = c(3.5, 3.5, 2, 0.5), mgp = c(2, 0.6, 0)); on.exit(par(op))
      for (k in c("drone", "bird")) image(unlist(e[[k]]$time_s), unlist(e[[k]]$doppler_hz), as.matrix(e[[k]]$db), zlim = c(-60, 0),
                                          col = hcl.colors(64, "inferno"), xlab = "Time (s)", ylab = "Doppler (Hz)", main = if (k == "drone") "Drone: blade flashes" else "Bird: wing beats")
    })
    show_eval <- function(r) {
      if (!isTRUE(r$ok)) return(status_pill(r$error %||% "Failed", "error"))
      d <- as.data.frame(r$by_condition)
      tagList(kv_table(list(Samples = r$samples, Precision = r$precision, Recall = r$recall, F1 = r$f1)),
              tags$table(class = "table table-condensed", tags$tr(tags$th("Group"), tags$th("Value"), tags$th("Samples"), tags$th("Accuracy")),
                         lapply(seq_len(nrow(d)), function(i) tags$tr(tags$td(d$group[i]), tags$td(d$value[i]), tags$td(d$samples[i]), tags$td(d$accuracy[i])))))
    }
    observeEvent(input$rtrain, {
      args <- c("radar-train", "--out", shQuote(file.path(lab_dir("radar"), "radar_model.joblib")), "--source", input$rsrc, "--n", input$rn, "--fc", input$fc,
                if (input$rsrc != "sim") c("--src", shQuote(input$rpath)))
      lab_run_async(args, cfg = am$cfg, timeout = 900, message = "Training the radar classifier", done = function(r) rres(r))
    })
    rres <- reactiveVal(NULL); fres <- reactiveVal(NULL)
    output$rres <- renderUI({ r <- rres(); req(r); show_eval(r) })
    output$fres <- renderUI({ r <- fres(); req(r); show_eval(r) })
    observeEvent(input$ftrain, {
      args <- c("rf-train", "--out", shQuote(file.path(lab_dir("rf"), "rf_model.joblib")), "--source", input$fsrc, "--n", input$fn,
                if (input$fsrc != "sim") c("--src", shQuote(input$fpath)))
      lab_run_async(args, cfg = am$cfg, timeout = 900, message = "Training the RF classifier (about 0.1 s a scene)", done = function(r) fres(r))
    })
  })
}
