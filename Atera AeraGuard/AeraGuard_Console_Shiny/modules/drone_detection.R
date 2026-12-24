# modules/drone_detection.R -- Jetson · Live > Test flights > Detection check
# Did the system see the test drone? The drone's own logged position (live, or a saved flight) is compared with the
# system's tracks: probability of detection overall and by range from the nearest camera, time to first detection,
# position error, how often it was classed as a drone, and whether the staff alert came when it crossed the wall.

drone_detection_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("kpis")),
    fluidRow(
      column(4, section_box("Which flight", icon_name = "plane",
        selectInput(ns("flight"), "Flight", c("This flight (live)" = "live")),
        actionButton(ns("refresh"), "Refresh list", icon = icon("sync")),
        sliderInput(ns("dist"), "Counts as seen within (m)", 5, 60, 25, step = 5),
        sliderInput(ns("dt"), "Time window (s)", 0.5, 5, 1.5, step = 0.5),
        checkboxInput(ns("sigma"), "Add the drone's own position uncertainty to the distance", TRUE),
        p(class = "help-block", "A Tello has no GPS: its position is dead reckoning from the launch point (and mission pads). Allow for that error before blaming the cameras."),
        downloadButton(ns("dl"), "Download the comparison (CSV)"))),
      column(8, section_box("Seen and missed", icon_name = "map", leafletOutput(ns("map"), height = 420),
        data_note("Green: points where a system track was within the distance. Red: missed. Grey line: the perimeter wall.")))),
    fluidRow(
      column(6, section_box("Detection by range from the nearest camera", icon_name = "chart-bar", plotlyOutput(ns("bands"), height = 280))),
      column(6, section_box("Error and range over the flight", icon_name = "chart-line", plotlyOutput(ns("timeline"), height = 280)))),
    section_box("Alerts during the flight", icon_name = "bell", DTOutput(ns("alerts")))
  )
}

drone_detection_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    fl <- reactive(input$flight %||% "live")
    flights <- reactive({
      input$refresh; invalidateLater(10000)
      d <- file.path(DATA_DIR, "drone", "flights")
      f <- sort(list.files(d, pattern = "\\.csv$", full.names = TRUE), decreasing = TRUE)
      f
    })
    observe({
      f <- flights()
      ch <- c("This flight (live)" = "live", setNames(f, basename(f)))
      updateSelectInput(session, "flight", choices = ch, selected = if (isolate(fl()) %in% ch) isolate(fl()) else "live")
    })
    truth <- reactive({
      if (identical(fl(), "live")) {
        invalidateLater(2000)
        if (!drone_running()) return(NULL)
        r <- drone_try("/track?seconds=900", timeout = 3)
        if (!isTRUE(r$ok)) return(NULL)
        d <- drone_rows_df(r$value$rows)
        sg <- vapply(r$value$rows, function(x) as.numeric(x$sigma_m %||% 0), 0)
        d$sigma <- if (length(sg)) sg else numeric()
      } else {
        req(file.exists(fl()))
        d <- utils::read.csv(fl(), stringsAsFactors = FALSE)
        d$time <- parse_time_vec(d$time); d$sigma <- d$sigma_m %||% 0
      }
      d <- d[d$mode %in% c("hover", "mission", "manual", "rtl", "taking_off", "landing") & d$alt > 0.5, , drop = FALSE]
      if (!nrow(d)) NULL else d
    })
    history <- reactive({
      invalidateLater(3000)
      h <- hub$history
      if (is.null(h) || !nrow(h)) return(data.frame(time = numeric(), track_id = character(), x = numeric(), y = numeric(), cls = character(), sources = character()))
      h
    })
    ev <- reactive({
      t <- truth(); req(t)
      sig <- if (isTRUE(input$sigma %||% TRUE)) stats::median(t$sigma, na.rm = TRUE) else 0
      drone_detection_eval(hub$site, t, history(), input$dist %||% 25, input$dt %||% 1.5, if (length(sig) && is.finite(sig)) sig else 0)
    })

    output$kpis <- renderUI({
      e <- tryCatch(ev(), error = function(x) NULL)
      if (is.null(e)) return(kpi_row(kpi_card("Test drone", "No flight", "fly it from Drone control, or pick a saved flight", "plane", "idle")))
      s <- e$summary
      pct <- function(v) if (is.na(v)) "-" else sprintf("%.0f %%", 100 * v)
      kpi_row(kpi_card("Seen", pct(s$pd), sprintf("%d of %d points", sum(e$points$detected), s$samples), "eye", if (s$pd >= 0.9) "ok" else if (s$pd >= 0.6) "warn" else "error"),
              kpi_card("First seen", if (is.na(s$first_detection_s)) "-" else sprintf("%.0f s", s$first_detection_s), "after takeoff", "stopwatch", "brand"),
              kpi_card("Position error", if (is.na(s$error_median_m)) "-" else sprintf("%.1f m", s$error_median_m), "median, track to drone", "crosshairs", "brand"),
              kpi_card("Classed as drone", pct(s$drone_class_share), "of the points seen", "tag", if (!is.na(s$drone_class_share) && s$drone_class_share >= 0.8) "ok" else "warn"),
              kpi_card("Furthest seen", if (is.na(s$max_range_detected_m)) "-" else sprintf("%.0f m", s$max_range_detected_m), "from the nearest camera", "ruler", "brand"),
              kpi_card("Track IDs", s$tracks, "1 = one unbroken track", "fingerprint", if (s$tracks <= 2) "ok" else "warn"))
    })
    output$map <- renderLeaflet({ am$site_key; s <- hub$site; req(s); base_map(s, am$cfg, 17) })
    observe({
      e <- tryCatch(ev(), error = function(x) NULL); req(e)
      s <- hub$site; p <- e$points
      g <- site_geo(s, p$x, p$y)
      leafletProxy("map") |> leaflet::clearGroup("check") |>
        leaflet::addCircleMarkers(g$lon, g$lat, radius = 3, stroke = FALSE, fillOpacity = 0.8, fillColor = ifelse(p$detected, TONES$ok, TONES$error),
                                  group = "check", label = sprintf("%s  %.0f m from a camera, %s", fmt_time(p$time), p$range_m,
                                                                   ifelse(p$detected, sprintf("seen (%s, %.1f m)", p$cls, p$error_m), "missed")))
    })
    output$bands <- renderPlotly({
      e <- ev(); req(e); b <- e$by_band; b <- b[b$samples > 0, ]; req(nrow(b))
      plotly::plot_ly(b, x = ~band, y = ~pd * 100, type = "bar", marker = list(color = TONES$m3), text = ~sprintf("%d / %d", detected, samples), textposition = "outside") |>
        plotly::layout(yaxis = list(title = "Seen (%)", range = c(0, 110)), xaxis = list(title = "Range from the nearest camera (m)"), margin = list(t = 10)) |>
        plotly::config(displaylogo = FALSE)
    })
    output$timeline <- renderPlotly({
      e <- ev(); req(e); p <- e$points
      p$t <- p$time - min(p$time)
      plotly::plot_ly(p, x = ~t) |> plotly::add_lines(y = ~range_m, name = "Range (m)", line = list(color = TONES$muted)) |>
        plotly::add_markers(y = ~error_m, name = "Error (m)", marker = list(color = TONES$m1, size = 4), yaxis = "y2") |>
        plotly::layout(xaxis = list(title = "Seconds into the flight"), yaxis = list(title = "Range (m)"),
                       yaxis2 = list(overlaying = "y", side = "right", title = "Error (m)"), legend = list(orientation = "h"), margin = list(t = 10)) |>
        plotly::config(displaylogo = FALSE)
    })
    output$alerts <- renderDT({
      e <- ev(); req(e)
      a <- hub$alerts
      t0 <- min(e$points$time); t1 <- max(e$points$time)
      ta <- as.numeric(a$crossed_at); ts <- as.numeric(a$sent_at)
      k <- which(!is.na(ts) & ts >= t0 - 5 & ts <= t1 + 30)
      fi <- e$summary$first_inside
      expect <- if (isTRUE(e$summary$crossed_wall)) sprintf("The drone crossed the wall at %s: an alert was expected within 2 s.", fmt_time(fi)) else
        "The drone did not cross the wall: no alert expected."
      mine <- unique(stats::na.omit(e$points$track))
      d <- if (length(k)) data.frame(Sent = fmt_time(ts[k]), Track = a$track[k], `Test drone` = ifelse(a$track[k] %in% mine, "yes", "other target"), Alert = a$text[k],
                                     `Crossing to alert (s)` = round(ts[k] - ta[k], 1),
                                     `After the drone crossed (s)` = if (is.na(fi)) NA_real_ else round(ts[k] - fi, 1), check.names = FALSE)
           else data.frame(Sent = "-", Track = "-", `Test drone` = "-", Alert = "No alerts in this time", `Crossing to alert (s)` = NA, `After the drone crossed (s)` = NA, check.names = FALSE)
      datatable(d, rownames = FALSE, caption = expect, options = list(dom = "t", pageLength = 20))
    })
    output$dl <- downloadHandler(function() sprintf("detection_check_%s.csv", format(Sys.time(), "%Y%m%d_%H%M")),
                                 function(file) { e <- ev(); p <- e$points; p$time <- format(as.POSIXct(p$time, origin = "1970-01-01", tz = "UTC"), "%Y-%m-%dT%H:%M:%OS1Z"); utils::write.csv(p, file, row.names = FALSE) })
  })
}
