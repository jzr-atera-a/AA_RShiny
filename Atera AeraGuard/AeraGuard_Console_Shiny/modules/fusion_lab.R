# modules/fusion_lab.R -- Lab · Open tools > Fusion and terrain > Fusion lab
# Stone Soup (Dstl, MIT): simulated detections from the site's sensors (camera: bearing + coarse range; acoustic:
# bearing only; radar: range + bearing), drones flying inbound / loiter / fast-low / zigzag patterns and birds, an
# extended Kalman filter with global nearest-neighbour association, scored as a trial would be: share of drone time
# tracked, time to first track, false tracks per hour, position error, GOSPA; track Pd by range to the nearest sensor.

fusion_lab_ui <- function(id) {
  ns <- NS(id)
  tagList(
    data_note("Simulated sensors with assumed performance (editable below). Use it to compare layouts and settings before the trial; QinetiQ's measured results are the ones that count."),
    fluidRow(
      column(4, section_box("Scenario", icon_name = "sliders-h",
        sliderInput(ns("duration"), "Duration per run (s)", 60, 900, 300, step = 60),
        sliderInput(ns("runs"), "Runs (Monte Carlo)", 1, 20, 3),
        sliderInput(ns("drones"), "Drones per run", 1, 6, 3), sliderInput(ns("birds"), "Birds per run", 0, 12, 4),
        tags$b("What if"),
        checkboxInput(ns("no_acoustic"), "Without the acoustic node", FALSE),
        checkboxInput(ns("radar"), "Add a radar at the site centre (90 deg sector, facing south)", FALSE),
        checkboxInput(ns("inward"), "Turn the cameras to face the site centre", FALSE),
        tags$b("Sensor assumptions"),
        fluidRow(column(6, numericInput(ns("cam_r50"), "Camera: 50% detection range (m)", 220, 20, 2000)),
                 column(6, numericInput(ns("cam_sd"), "Camera bearing error (deg)", 0.3, 0.05, 5, step = 0.05))),
        fluidRow(column(6, numericInput(ns("ac_r50"), "Acoustic: 50% detection range (m)", 120, 10, 1000)),
                 column(6, numericInput(ns("ac_sd"), "Acoustic bearing error (deg)", 4, 0.5, 20, step = 0.5))),
        actionButton(ns("go"), "Run", class = "btn-primary", icon = icon("play")), uiOutput(ns("status")))),
      column(8,
        section_box("Results", icon_name = "chart-bar", uiOutput(ns("summary")),
          fluidRow(column(6, plotOutput(ns("pd"), height = 260)), column(6, plotOutput(ns("gospa"), height = 260)))),
        section_box("One run: truth (lines), tracks (points), sensors", icon_name = "map", plotOutput(ns("map"), height = 420))))
    ,
    section_box("Each object (first run)", icon_name = "table", DT::DTOutput(ns("truths")))
  )
}

fusion_lab_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    job <- reactiveVal(NULL); st <- job_watcher(job, 1000)
    file <- reactiveVal(lab_latest("^fusion_[0-9]{8}_[0-9]{6}\\.json$"))
    observeEvent(input$go, {
      site <- am$hub$site
      s <- site$sensors
      if (input$no_acoustic) s <- s[s$type != "acoustic", ]
      if (input$inward) for (i in which(s$type == "camera")) s$heading_deg[i] <- (atan2(-s$x[i], -s$y[i]) * 180 / pi) %% 360
      if (input$radar) s <- rbind(s, data.frame(id = "radar_whatif", name = "Radar (what if)", type = "radar", x = 0, y = 0, height_m = 6,
                                                heading_deg = 180, fov_deg = 90, range_m = 750, note = "", stringsAsFactors = FALSE))
      if (!any(s$type %in% c("camera", "radar"))) { showNotification("Tracks need a camera or a radar", type = "error"); return() }
      site$sensors <- s
      d <- lab_dir("results"); di <- lab_dir("results", "inputs"); stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
      sj <- site_json_for_lab(site, file.path(di, paste0("fusion_site_", stamp, ".json")))
      ov <- file.path(di, paste0("fusion_overrides_", stamp, ".json"))
      writeLines(jsonlite::toJSON(list(camera = list(r50_m = input$cam_r50, bearing_sd_deg = input$cam_sd),
                                       acoustic = list(r50_m = input$ac_r50, bearing_sd_deg = input$ac_sd)), auto_unbox = TRUE), ov)
      out <- file.path(d, paste0("fusion_", stamp, ".json")); prog <- lab_progress_file("fusion")
      r <- lab_start_job("fusion", c("fusion", "--site", shQuote(sj), "--out", shQuote(out), "--duration", input$duration, "--runs", input$runs,
                                     "--drones", input$drones, "--birds", input$birds, "--overrides", shQuote(ov), "--progress", shQuote(prog)),
                         am$cfg, label = "Fusion lab", progress_file = prog, meta = list(file = out))
      if (!isTRUE(r$ok)) showNotification(r$error, type = "error") else job(r$job)
    })
    observe({ s <- st(); if (!is.null(s) && s$state == "done") file(job()$file) })
    output$status <- renderUI(job_status_ui(st(), "Fusion lab", show_answer = FALSE))
    res <- reactive(lab_read_json(file()))
    output$summary <- renderUI({
      r <- res(); shiny::validate(shiny::need(!is.null(r), "Set the scenario and press Run (a few seconds per run)."))
      s <- r$summary
      fmt <- function(v, f = "%.0f%%", k = 100) if (is.null(v) || is.na(v)) "-" else sprintf(f, v * k)
      tagList(div(class = "ag-kpis", style = "display:flex;gap:10px;flex-wrap:wrap;",
        kpi_card("Drone time tracked", fmt(s$drone_track_share), "share of time each drone had a track", "crosshairs"),
        kpi_card("Time to first track", if (is.null(s$median_time_to_track_s)) "-" else sprintf("%.0f s", s$median_time_to_track_s), "median, from first appearance", "stopwatch"),
        kpi_card("False tracks / hour", sprintf("%.1f", s$false_tracks_per_hour), "tracks on clutter (birds count as objects)", "ghost"),
        kpi_card("Position error", if (is.null(s$position_rmse_m)) "-" else sprintf("%.0f m", s$position_rmse_m), "RMS, when tracked", "bullseye")),
        p(class = "suite-note", sprintf("%d run(s) of %.0f s; sensors: %s. Mean GOSPA %.1f.", r$runs, r$duration_s,
                                        paste(sprintf("%s (%s)", r$sensors$id, r$sensors$type), collapse = ", "), r$gospa_mean)))
    })
    output$pd <- renderPlot({
      r <- res(); req(r); p <- as.data.frame(r$pd_by_range)
      par(mar = c(4.5, 3.5, 2, 0.5), mgp = c(2, 0.6, 0))
      barplot(p$track_pd, names.arg = p$range_m, ylim = c(0, 1), col = "#00A39A", las = 2, ylab = "Drone tracked (share)", main = "By range to the nearest sensor (m)", cex.names = 0.8)
    })
    output$gospa <- renderPlot({
      r <- res(); req(r); g <- unlist(r$gospa_example)
      par(mar = c(3.5, 3.5, 2, 0.5), mgp = c(2, 0.6, 0))
      plot(seq_along(g), g, type = "l", col = "#6C5CE7", lwd = 1.5, xlab = "Time (s)", ylab = "GOSPA (m)", main = "GOSPA, first run (lower is better)")
    })
    # The example run is read unsimplified: tracks are [id, x, y] triples per step, truths have null gaps.
    ex_raw <- reactive({ f <- file(); req(nzchar(f %||% ""), file.exists(f)); jsonlite::fromJSON(f, simplifyVector = FALSE)$example })
    output$map <- renderPlot({
      r <- res(); req(r); site <- am$hub$site; ex <- ex_raw()
      par(mar = c(3.5, 3.5, 1, 0.5), mgp = c(2, 0.6, 0))
      plot(NA, xlim = c(-500, 500), ylim = c(-500, 500), asp = 1, xlab = "East (m)", ylab = "North (m)")
      for (w in site$walls) lines(w$pts[, 1], w$pts[, 2], col = "#002C3C", lwd = 2)
      for (tr in ex$truths) {
        m <- t(vapply(tr$xy, function(p) if (is.null(p) || length(p) < 2) c(NA_real_, NA_real_) else as.numeric(unlist(p)), c(0, 0)))
        drone <- identical(tr$cls, "drone")
        lines(m[, 1], m[, 2], col = if (drone) "#C0392B" else "#8E9AA6", lwd = if (drone) 2 else 1)
      }
      pts <- unlist(lapply(ex$tracks, function(row) lapply(row, function(t) as.numeric(unlist(t)[2:3]))), recursive = FALSE)
      if (length(pts)) { m <- do.call(rbind, pts); points(m[, 1], m[, 2], pch = 20, cex = 0.5, col = "#00A39A") }
      s <- r$sensors
      points(s$x, s$y, pch = ifelse(s$type == "acoustic", 17, ifelse(s$type == "radar", 15, 19)), cex = 1.8, col = "#E2862B")
      text(s$x, s$y, s$id, pos = 3, cex = 0.8)
      legend("bottomleft", c("Drone truth", "Bird truth", "Track", "Camera", "Acoustic", "Radar"), col = c("#C0392B", "#8E9AA6", "#00A39A", "#E2862B", "#E2862B", "#E2862B"),
             lwd = c(2, 1, NA, NA, NA, NA), pch = c(NA, NA, 20, 19, 17, 15), bty = "n", cex = 0.8)
    })
    output$truths <- DT::renderDT({
      r <- res(); req(r); t <- as.data.frame(r$truths)
      names(t) <- c("Object", "Class", "Pattern", "Seconds present", "Share tracked", "Time to track (s)", "First track range (m)")
      DT::datatable(t, rownames = FALSE, options = list(dom = "t", pageLength = 50))
    })
  })
}
