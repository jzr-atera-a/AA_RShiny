# modules/jetson_scene.R -- Jetson · Live > 3D prison
# The prison in 3D, live from the Jetson (or the demo hub): perimeter wall at its height, wings as blocks, yards,
# camera masts with their fields of view, the acoustic array's range, detection rays from each sensor, live drone
# and bird tracks at their height with trails, the next 3 s of flight and the predicted drop zones. The view keeps
# its angle between updates; the side panel lists what the Jetson sees now and the latest alert.

jetson_scene_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("kpis")),
    fluidRow(
      column(9, section_box("Prison, live", icon_name = "cube", plotlyOutput(ns("scene"), height = 640), uiOutput(ns("note")))),
      column(3,
        section_box("View", icon_name = "eye",
          radioButtons(ns("camera"), NULL, c("3D" = "3d", "From above" = "top", "From the south wall" = "south"), inline = TRUE),
          radioButtons(ns("extent"), NULL, c("Prison" = "prison", "Restricted zone" = "zone"), inline = TRUE),
          checkboxInput(ns("fov"), "Camera fields of view and acoustic range", TRUE),
          checkboxInput(ns("rays"), "Detection rays (last 3 s)", TRUE),
          checkboxInput(ns("trails"), "Track trails", TRUE),
          sliderInput(ns("trail_s"), "Trail length (s)", 10, 300, 60, step = 10),
          checkboxInput(ns("birds"), "Show birds", TRUE),
          checkboxInput(ns("labels"), "Labels", TRUE),
          sliderInput(ns("wing_h"), "Wing height (m, until surveyed)", 4, 30, 12),
          selectInput(ns("refresh"), "Redraw every", c("1 s" = 1000, "2 s" = 2000, "3 s" = 3000, "5 s" = 5000, "Paused" = 0), selected = as.character(1000 * (CONSOLE_CONFIG$scene_refresh_s %||% 3)))),
        section_box("Now", icon_name = "crosshairs", uiOutput(ns("now"))),
        section_box("Latest alert", icon_name = "bell", uiOutput(ns("alert"))))))
}

jetson_scene_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    tick <- reactive({
      r <- as.numeric(input$refresh %||% 3000)
      if (r > 0) invalidateLater(r)
      list(t = Sys.time())
    })
    data <- reactive({
      tick(); s <- hub$site; req(s)
      tr <- isolate(hub$tracks())
      if (!isTRUE(input$birds)) tr <- tr[tr$cls != "bird", , drop = FALSE]
      h <- isolate(hub$history); if (!isTRUE(input$birds) && !is.null(h)) h <- h[h$cls != "bird", , drop = FALSE]
      list(site = s, tracks = tr, history = h, detections = isolate(hub$detections),
           zones = isolate(if (is.null(hub$snapshot)) NULL else hub$snapshot$drop_zones), now = Sys.time())
    })
    output$scene <- renderPlotly({
      d <- data()
      jetson_scene_3d(d$site, d$tracks, d$history, d$detections, d$zones,
                      opts = list(extent = input$extent, fov = input$fov, rays = input$rays, trails = input$trails, trail_s = input$trail_s,
                                  wing_h = input$wing_h, camera = input$camera, labels = input$labels),
                      now = d$now) |> plotly::config(displaylogo = FALSE)
    })
    output$kpis <- renderUI({
      d <- data(); t <- d$tracks
      drones <- sum(t$cls %in% DRONE_CLASSES)
      inside <- if (nrow(t)) sum(vapply(seq_len(nrow(t)), function(i) inside_perimeter(d$site, to_local(d$site$origin, t$lat[i], t$lon[i])), TRUE) & t$cls %in% DRONE_CLASSES) else 0
      src <- if (identical(hub$mode, "live")) "Jetson" else "Demo hub"
      kpi_row(kpi_card("Source", src, if (identical(hub$mode, "live")) hub$link else "simulated, no Jetson", "microchip", if (identical(hub$mode, "live") && hub$link == "up") "ok" else "warn"),
              kpi_card("Drones", drones, "tracked now", "paper-plane", if (drones > 0) "error" else "ok"),
              kpi_card("Inside the wall", inside, "drones", "dungeon", if (inside > 0) "error" else "ok"),
              kpi_card("Birds", sum(t$cls == "bird"), "tracked, not alerted", "dove"),
              kpi_card("Feed", sprintf("level %d", hub$level), sprintf("every %.1f s", interval_for_level(hub$level)), "stream", "brand"))
    })
    output$note <- renderUI({
      tagList(if (!identical(hub$mode, "live")) data_note("Demo hub: simulated drones and birds. Connect a Jetson in Jetson · Live > Connect to see its tracks here."),
              data_note("Positions come from the Jetson's tracker (local metres from the site origin). One camera estimates range from the drone's apparent size, so single-camera positions are approximate along the line of sight. Wing heights are assumed until the site is surveyed."))
    })
    output$now <- renderUI({
      d <- data(); t <- d$tracks
      if (!nrow(t)) return(tags$p("No tracks."))
      t <- t[order(!t$cls %in% DRONE_CLASSES, -t$confidence), , drop = FALSE]
      tags$table(class = "ag-kv", lapply(seq_len(min(8, nrow(t))), function(i) {
        p <- to_local(d$site$origin, t$lat[i], t$lon[i])
        tags$tr(tags$th(span(style = paste0("color:", class_tone(t$cls[i])), t$id[i])),
                tags$td(sprintf("%s %.0f%%, %.0f m high, %.0f m from centre, %.0f m/s%s", t$cls[i], 100 * t$confidence[i], t$alt_m[i],
                                dist2(p, d$site$centre), t$speed_ms[i], if (is.na(t$heading_to[i])) "" else paste(",", t$heading_to[i]))))
      }))
    })
    output$alert <- renderUI({
      am$alert_version; a <- hub$alerts
      if (is.null(a) || !nrow(a)) return(tags$p("None this session."))
      a <- a[1, ]
      tagList(tags$p(tags$b(a$text)), kv_table(list(Track = a$track, Crossed = fmt_time(a$crossed_at), Sent = fmt_time(a$sent_at),
                                                    Acknowledged = if (is.na(a$ack_at)) status_pill("not yet", "error") else paste(a$ack_by, fmt_time(a$ack_at)))))
    })
  })
}
