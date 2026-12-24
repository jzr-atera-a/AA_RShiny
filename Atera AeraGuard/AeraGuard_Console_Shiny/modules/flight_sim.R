# modules/flight_sim.R -- Lab · Open tools > Fusion and terrain > Flights (simulated and PX4 logs)
# Ground truth before and during flight trials: simulated multirotor flights for the M3 patterns (with acceleration
# limits, wind and GPS noise), and PX4 flight logs (.ulg) from a real PX4 drone or from PX4 software-in-the-loop with
# Gazebo on your PC, read with pyulog (BSD-3). Both become truth for M3 > Test drones, Metrics and Heatmaps.

flight_sim_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      column(4,
        section_box("Simulate a flight", icon_name = "route",
          selectInput(ns("pattern"), "Pattern", c("Inbound crossing" = "inbound", "Orbit" = "orbit", "Lawnmower" = "lawnmower",
                                                  "Altitude ladder (10/30/60/90 m)" = "ladder", "High then low run" = "high_low")),
          sliderInput(ns("speed"), "Speed (m/s)", 2, 20, 8), sliderInput(ns("alt"), "Height (m)", 5, 120, 30),
          sliderInput(ns("wind"), "Wind (m/s, from the west)", 0, 12, 3), numericInput(ns("seed"), "Seed", 1),
          textInput(ns("name"), "Name", "SIM001"),
          actionButton(ns("sim"), "Simulate and add as truth", class = "btn-primary", icon = icon("play"))),
        section_box("PX4 flight log", icon_name = "file-upload",
          fileInput(ns("ulg"), "ULog file (.ulg)", accept = ".ulg"), textInput(ns("ulg_name"), "Name", "PX4_001"),
          uiOutput(ns("ulg_out"))),
        section_box("PX4 software in the loop (on your PC)", icon_name = "laptop-code",
          p("To fly the patterns in a full simulator first: install PX4 (px4.io, BSD-3) with Gazebo on Ubuntu or WSL2, run", tags$code("make px4_sitl gz_x500"),
            ", fly a mission (QGroundControl), then load the .ulg log from the PX4 log folder here. The same import works for logs from a real PX4 drone."))),
      column(8, section_box("Truth paths", icon_name = "map", plotOutput(ns("paths"), height = 460), tableOutput(ns("list"))))
    )
  )
}

flight_sim_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    add_csv <- function(csv, name) {
      d <- tryCatch(read_flight_log(csv, hub$site, name), error = function(e) { showNotification(conditionMessage(e), type = "error"); NULL })
      if (is.null(d)) return(FALSE)
      hub$extra_truth <- rbind(hub$extra_truth, d); hub$bump()
      file.copy(csv, file.path(lab_dir("flights"), paste0(gsub("[^A-Za-z0-9_-]", "_", name), ".csv")), overwrite = TRUE)
      audit_log("truth_added", name, paste(nrow(d), "points"))
      TRUE
    }
    observeEvent(input$sim, {
      s <- hub$site; csv <- tempfile(fileext = ".csv")
      nm <- input$name
      lab_run_async(c("flight-sim", "--pattern", input$pattern, "--lat", s$origin$lat, "--lon", s$origin$lon, "--out", shQuote(csv),
                      "--speed", input$speed, "--alt", input$alt, "--wind", input$wind, "--seed", input$seed), cfg = am$cfg,
                    message = "Simulating the drone's path", done = function(r) {
        if (!isTRUE(r$ok)) { showNotification(r$error %||% "Failed", type = "error", duration = 15); return() }
        if (add_csv(csv, nm)) showNotification(sprintf("%s: %d points over %.0f s added as truth", nm, r$points, r$duration_s)) })
    })
    ulg <- reactiveVal(NULL)
    observeEvent(input$ulg, {
      csv <- tempfile(fileext = ".csv")
      nm <- input$ulg_name
      lab_run_async(c("flight-ulog", "--ulg", shQuote(input$ulg$datapath), "--out", shQuote(csv)), cfg = am$cfg, message = "Reading the PX4 log",
                    done = function(r) { if (isTRUE(r$ok)) add_csv(csv, nm); ulg(r) })
    })
    output$ulg_out <- renderUI({
      r <- ulg(); req(r)
      if (!isTRUE(r$ok)) return(status_pill(r$error, "error"))
      kv_table(list(Points = r$points, Topic = r$topic, Duration = sprintf("%.0f s", r$duration_s), `Max height` = sprintf("%.0f m", r$max_alt_m),
                    Time = if (isTRUE(r$utc)) "UTC from GPS" else "No GPS time in the log: times start now"))
    })
    output$paths <- renderPlot({
      hub_tick(am); t <- hub$extra_truth
      shiny::validate(shiny::need(nrow(t) > 0, "Simulate a flight or load a PX4 log."))
      par(mar = c(3.5, 3.5, 1, 0.5), mgp = c(2, 0.6, 0))
      plot(NA, xlim = range(c(t$x, -300, 300)), ylim = range(c(t$y, -300, 300)), asp = 1, xlab = "East (m)", ylab = "North (m)")
      for (w in hub$site$walls) lines(w$pts[, 1], w$pts[, 2], col = "#002C3C", lwd = 2)
      ids <- unique(t$object_id); cols <- hcl.colors(max(3, length(ids)), "Dark 3")
      for (i in seq_along(ids)) { x <- t[t$object_id == ids[i], ]; lines(x$x, x$y, col = cols[i], lwd = 2) }
      legend("topright", ids, col = cols[seq_along(ids)], lwd = 2, bty = "n", cex = 0.8)
    })
    truth_now <- changes({ hub_tick(am); t <- hub$extra_truth; req(nrow(t) > 0); t })
    output$list <- renderTable({
      t <- truth_now(); req(t)
      do.call(rbind, lapply(split(t, t$object_id), function(x) data.frame(Flight = x$object_id[1], Points = nrow(x),
        `Duration (s)` = round(diff(range(x$time))), `Max height (m)` = round(max(x$alt_m)), check.names = FALSE)))
    })
  })
}
