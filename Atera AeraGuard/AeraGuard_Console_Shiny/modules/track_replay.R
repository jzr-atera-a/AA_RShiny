# modules/track_replay.R -- M2 > Track replay
# Replays the recorded track points of this session (or a CSV of track
# points from BigQuery) with the alerts raised at the time.

track_replay_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(column(8, section_box("Replay", icon_name = "history", leafletOutput(ns("map"), height = 540), uiOutput(ns("slider")))),
             column(4, section_box("At this moment", icon_name = "clock", uiOutput(ns("now"))),
                       section_box("Source", icon_name = "file-upload", actionButton(ns("snap"), "Take this session's tracks", icon = icon("camera")),
                         fileInput(ns("csv"), "Or load track points CSV (time, track_id, lat, lon, alt_m, class)", accept = ".csv")))))
}

track_replay_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub; ns <- session$ns
    data <- reactiveVal(NULL)
    observeEvent(input$snap, { h <- hub$history; if (nrow(h) == 0) showNotification("No tracks recorded yet") else data(list(h = h, alerts = hub$alerts)) })
    observeEvent(input$csv, {
      d <- tryCatch(utils::read.csv(input$csv$datapath, stringsAsFactors = FALSE), error = function(e) NULL); req(d)
      s <- hub$site
      loc <- t(vapply(seq_len(nrow(d)), function(i) to_local(s$origin, d$lat[i], d$lon[i]), c(x = 0, y = 0)))
      data(list(h = data.frame(time = vapply(d$time, function(x) as.numeric(parse_time(x)), 0), track_id = d$track_id, x = loc[, 1], y = loc[, 2],
                               alt_m = d$alt_m %||% 30, cls = d$class %||% "multirotor", confidence = 1, sources = ""), alerts = hub$alerts[0, ]))
    })
    output$slider <- renderUI({
      d <- data(); if (is.null(d)) return(data_note("Take this session's tracks, or load a CSV."))
      r <- range(d$h$time)
      sliderInput(ns("t"), NULL, min = as.POSIXct(r[1], origin = "1970-01-01"), max = as.POSIXct(r[2], origin = "1970-01-01"),
                  value = as.POSIXct(r[1], origin = "1970-01-01"), step = 1, width = "100%", timeFormat = "%H:%M:%S",
                  animate = animationOptions(interval = 300))
    })
    output$map <- renderLeaflet({ am$site_key; s <- hub$site; req(s); base_map(s, am$cfg, 16) })
    observe({
      d <- data(); req(d, input$t); s <- hub$site
      t <- as.numeric(input$t)
      h <- d$h[d$h$time <= t & d$h$time >= t - 60, ]
      cur <- do.call(rbind, lapply(split(h, h$track_id), function(x) x[nrow(x), ]))
      tracks <- if (is.null(cur) || nrow(cur) == 0) empty_tracks() else {
        g <- to_geo(s$origin, cur$x, cur$y)
        data.frame(id = cur$track_id, lat = g$lat, lon = g$lon, alt_m = cur$alt_m, speed_ms = 0, heading_deg = 0, cls = cur$cls,
                   confidence = cur$confidence, sources = cur$sources, wall_crossed = NA, heading_to = NA, stringsAsFactors = FALSE)
      }
      leafletProxy("map") |> leaflet::clearGroup("Tracks") |> add_track_layers(s, h, tracks)
    })
    output$now <- renderUI({
      d <- data(); req(d, input$t); t <- as.numeric(input$t)
      a <- d$alerts[as.numeric(d$alerts$sent_at) <= t & as.numeric(d$alerts$sent_at) >= t - 30, ]
      n <- length(unique(d$h$track_id[d$h$time <= t & d$h$time >= t - 2]))
      tagList(kv_table(list(Time = fmt_time(t), `Tracks visible` = n)), if (nrow(a)) lapply(a$text, function(x) div(class = "ag-item", status_pill("ALERT", "error"), " ", x)))
    })
  })
}
