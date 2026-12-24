# modules/jetson_cameras.R -- Jetson · Live > Cameras
# The newest frame of each camera on the Jetson with the detector's boxes (GET /api/camera/<id>.jpg, token and
# pinned certificate), each camera's health and its latest detections, and the evidence crops the Jetson saved
# for confirmed drones and alerts (GET /evidence/<name>.jpg).

jetson_cameras_ui <- function(id) {
  ns <- NS(id)
  tagList(fluidRow(column(3, selectInput(ns("refresh"), "Refresh camera views every", c("1 s" = 1000, "2 s" = 2000, "5 s" = 5000, "Paused" = 0), selected = 2000)),
                   column(9, uiOutput(ns("note")))),
          uiOutput(ns("cams")),
          section_box("Evidence crops (newest first)", icon_name = "images", uiOutput(ns("crops"))),
          section_box("Thermal cameras", icon_name = "thermometer-half", collapsible = TRUE, uiOutput(ns("thermal"))),
          section_box("Privacy masks", icon_name = "user-secret", collapsible = TRUE,
            p(class = "help-block", "Black out what a camera must not record (cell windows, staff areas, neighbours' gardens). The node blacks these areas out before the detector, in evidence crops and in these stills. Click round an area on the camera's still, Close the polygon, then copy the lines into that camera's entry in the node's config/node.yaml and restart the node."),
            fluidRow(column(3, uiOutput(ns("mask_cam_ui")),
                              actionButton(ns("mask_close"), "Close polygon", icon = icon("draw-polygon")),
                              actionButton(ns("mask_undo"), "Undo point", icon = icon("undo")),
                              actionButton(ns("mask_clear"), "Clear all", icon = icon("eraser")), br(), br(),
                              downloadButton(ns("mask_dl"), "Download masks (YAML)")),
                     column(5, uiOutput(ns("mask_canvas"))),
                     column(4, tags$label("Lines for config/node.yaml"), verbatimTextOutput(ns("mask_yaml")))),
            revision_note("privacy_masks")))
}

# Privacy masks as the node config wants them (0..1 frame coordinates), one camera.
privacy_mask_yaml <- function(cam_id, polys) {
  if (!length(polys)) return(sprintf("  - id: %s\n    privacy_masks: []", cam_id))
  paste0(sprintf("  - id: %s\n    privacy_masks:\n", cam_id),
         paste(vapply(polys, function(pg) sprintf("      - [%s]", paste(sprintf("[%.3f, %.3f]", pg[, 1], pg[, 2]), collapse = ", ")), ""), collapse = "\n"))
}

jetson_cameras_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager; hub <- am$hub
    img_cache <- new.env()
    cams <- reactive({ s <- hub$site; req(s); s$sensors[s$sensors$type == "camera", , drop = FALSE] })
    # 1.9.1: with no Jetson connected nothing here changes, so nothing is redrawn every tick
    conn <- changes({ hub_tick(am); isTRUE(jetson_connected(hub)) })
    frames <- reactive({
      if (!isTRUE(conn())) return(NULL)
      r <- as.numeric(input$refresh %||% 2000)
      if (r > 0) invalidateLater(r)
      hub_tick(am)
      if (!jetson_connected(isolate(hub))) return(NULL)
      st <- isolate(hub$settings)
      health <- jetson_try(st, "/health", cache_s = 1)
      imgs <- lapply(cams()$id, function(cid) jetson_try(st, paste0("/api/camera/", utils::URLencode(cid, reserved = TRUE), ".jpg"), type = "raw", cache_s = 0))
      names(imgs) <- cams()$id
      list(health = if (isTRUE(health$ok)) health$value$health else list(), imgs = imgs, at = Sys.time())
    })
    output$note <- renderUI({
      if (!isTRUE(conn())) data_note("Camera views come from a connected Jetson (Jetson · Live > Connect). The demo hub has no cameras.")
      else data_note("Boxes are drawn by the Jetson's detector: red for drone classes, green for others. Frames are scaled to 640 px wide.")
    })
    output$thermal <- renderUI({
      if (isTRUE(conn())) invalidateLater(5000)
      hz <- if (isTRUE(conn())) jetson_try(isolate(hub$settings), "/health", cache_s = 2) else NULL
      v <- if (!is.null(hz) && isTRUE(hz$ok)) hz$value else NULL
      th <- if (is.null(v)) list() else Filter(function(x) !is.null(x$thermal_max_c), v$health %||% list())
      sim <- is.null(v) || identical(v$mode, "simulate")
      tagList(hw_note("hw_thermal", live = !sim && length(th) > 0),
        p(class = "help-block", "A radiometric thermal camera (Y16 over UVC) is read raw; the node stretches each frame between the 1st and 99th percentile (smoothed), so the detector sees a steady picture, and reports the hottest point in the frame."),
        if (!length(th)) p(if (is.null(v)) "Connect to a Jetson node (simulate mode draws a thermal camera)." else "No thermal camera on this node: set type: thermal, thermal_format: y16 for the camera in config/node.yaml.")
        else kv_table(setNames(lapply(th, function(x) sprintf("hottest %.1f C, %s fps", as.numeric(x$thermal_max_c), x$fps %||% "-")), names(th))))
    })
    output$cams <- renderUI({
      cs <- cams(); f <- frames()
      ns <- session$ns
      boxes <- lapply(seq_len(nrow(cs)), function(i) {
        cid <- cs$id[i]
        h <- if (is.null(f)) NULL else f$health[[cid]]
        im <- if (is.null(f)) NULL else f$imgs[[cid]]
        recent <- hub$detections
        recent <- if (is.null(recent) || !nrow(recent)) recent else utils::tail(recent[recent$sensor == cid, , drop = FALSE], 5)
        column(6, section_box(sprintf("%s (%s)", cs$name[i], cid), icon_name = "video",
          if (!is.null(im) && isTRUE(im$ok)) jpeg_img(im$value, alt = cid) else
            div(class = "ag-note", style = "height:200px;display:flex;align-items:center;justify-content:center;",
                if (is.null(f)) "No Jetson connected" else paste("No frame:", im$error %||% "-")),
          if (!is.null(h)) kv_table(list(Status = status_pill(h$status %||% "-", if (identical(h$status, "ok")) "ok" else "error"),
                                         `Frames / detector` = sprintf("%s fps / %s fps", h$fps %||% "-", h$det_fps %||% "-"),
                                         Detector = sprintf("%s, %s ms", h$detector %||% "-", h$detector_ms %||% "-"),
                                         `Last frame` = sprintf("%s s ago", h$frame_age_s %||% "-"),
                                         Tamper = if (isTRUE(h$tamper)) status_pill("TAMPER", "error") else "no",
                                         SAPIENT = h$sapient %||% "-")),
          if (!is.null(recent) && nrow(recent)) tags$small(paste(sprintf("%s %s %.0f%% at %.0f deg, %.0f deg up", fmt_time(recent$time), recent$cls,
                                                                         100 * recent$confidence, recent$bearing_deg, recent$elevation_deg), collapse = " | "))))
      })
      do.call(fluidRow, boxes)
    })
    # ---- privacy masks: click round an area on the still --------------------------------------------------------
    masks <- reactiveValues(polys = list(), open = matrix(numeric(), ncol = 2))
    output$mask_cam_ui <- renderUI(selectInput(session$ns("mask_cam"), "Camera", cams()$id))
    observeEvent(input$mask_cam, { masks$polys <- list(); masks$open <- matrix(numeric(), ncol = 2) })
    observeEvent(input$mask_click, { p <- input$mask_click; masks$open <- rbind(masks$open, c(round(p$x, 3), round(p$y, 3))) })
    observeEvent(input$mask_undo, if (nrow(masks$open)) masks$open <- masks$open[-nrow(masks$open), , drop = FALSE])
    observeEvent(input$mask_close, {
      if (nrow(masks$open) < 3) { showNotification("A mask needs at least three points", type = "warning"); return() }
      masks$polys <- c(masks$polys, list(masks$open)); masks$open <- matrix(numeric(), ncol = 2)
    })
    observeEvent(input$mask_clear, { masks$polys <- list(); masks$open <- matrix(numeric(), ncol = 2) })
    output$mask_canvas <- renderUI({
      cid <- input$mask_cam; req(cid); f <- frames()
      im <- if (is.null(f)) NULL else f$imgs[[cid]]
      src <- if (!is.null(im) && isTRUE(im$ok)) paste0("data:image/jpeg;base64,", jsonlite::base64_enc(im$value)) else NULL
      poly_svg <- function(pg, fill) if (nrow(pg) >= 2) sprintf('<polygon points="%s" fill="%s" stroke="#C0392B" stroke-width="0.004"/>',
                                                               paste(sprintf("%.3f,%.3f", pg[, 1], pg[, 2]), collapse = " "), fill) else ""
      dots <- if (nrow(masks$open)) paste(sprintf('<circle cx="%.3f" cy="%.3f" r="0.008" fill="#C0392B"/>', masks$open[, 1], masks$open[, 2]), collapse = "") else ""
      svg <- paste0('<svg viewBox="0 0 1 1" preserveAspectRatio="none" style="position:absolute;left:0;top:0;width:100%;height:100%;pointer-events:none;">',
                    paste(vapply(masks$polys, poly_svg, "", fill = "rgba(0,0,0,0.75)"), collapse = ""), poly_svg(masks$open, "rgba(192,57,43,0.25)"), dots, "</svg>")
      div(id = session$ns("mask_box"), style = "position:relative;width:100%;aspect-ratio:16/9;background:#3A4651;cursor:crosshair;border-radius:6px;overflow:hidden;",
          onclick = sprintf("var r=this.getBoundingClientRect();Shiny.setInputValue('%s',{x:(event.clientX-r.left)/r.width,y:(event.clientY-r.top)/r.height},{priority:'event'});", session$ns("mask_click")),
          if (!is.null(src)) tags$img(src = src, style = "width:100%;height:100%;object-fit:fill;display:block;")
          else div(style = "color:#C9D3DB;padding:12px;", "No still from this camera (connect its node). You can still draft masks on the blank frame."),
          HTML(svg))
    })
    output$mask_yaml <- renderText(privacy_mask_yaml(input$mask_cam %||% "cam1", masks$polys))
    output$mask_dl <- downloadHandler(filename = function() sprintf("privacy_masks_%s.yaml", input$mask_cam %||% "cam"),
                                      content = function(f) writeLines(c("cameras:", privacy_mask_yaml(input$mask_cam %||% "cam1", masks$polys)), f))

    ev_key <- changes({ hub_tick(am); c(length(hub$evidence), jetson_connected(hub)) })
    output$crops <- renderUI({
      ev_key()
      ev <- isolate(hub$evidence)
      if (!jetson_connected(hub) || !length(ev)) return(tags$p("No evidence items with images yet."))
      ev <- rev(Filter(function(x) !is.na(x$image_url %||% NA) && nzchar(x$image_url %||% ""), ev))
      ev <- utils::head(ev, 12)
      if (!length(ev)) return(tags$p("No evidence items with images yet."))
      st <- hub$settings
      div(style = "display:flex;flex-wrap:wrap;gap:10px;", lapply(ev, function(x) {
        if (grepl("^https?://", x$image_url)) return(div(style = "width:180px;", tags$small(sprintf("%s %s %s: image held on the camera node %s", substr(x$time, 12, 19), x$track, x$cls,
                                                                                          sub("^https?://([^/]+).*", "\\1", x$image_url)))))
        raw <- img_cache[[x$image_url]]
        if (is.null(raw)) {
          r <- jetson_try(st, x$image_url, type = "raw", cache_s = 0)
          if (isTRUE(r$ok)) { raw <- r$value; assign(x$image_url, raw, envir = img_cache) }
        }
        div(style = "width:180px;", jpeg_img(raw, alt = x$id, style = "width:180px;border-radius:6px;"),
            tags$small(sprintf("%s %s %s %.0f%%", substr(x$time, 12, 19), x$track, x$cls, 100 * x$confidence)), br(),
            tags$small(style = "color:#8A99A6;", paste("hash", substr(x$hash, 1, 12))))
      }))
    })
  })
}
