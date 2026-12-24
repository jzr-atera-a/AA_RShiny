# modules/ai_labelling.R -- AI · Detector > Labelling
# Supervised learning needs boxes: browse a dataset's images, drag a box on
# the image, choose drone or bird, add it, and record the conditions
# (modality, lighting, view angle, elevation, distance, position) used by the
# per-condition evaluation. Saves YOLO .txt labels next to the images.

ai_labelling_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      column(8, section_box("Image", icon_name = "vector-square",
        fluidRow(column(5, selectInput(ns("ds"), "Dataset", NULL, width = "100%")),
                 column(4, selectInput(ns("show"), "Show", c("Unlabelled first" = "unlabelled", "All" = "all", "Multirotor" = "multirotor", "Fixed-wing" = "fixed_wing", "Hybrid VTOL" = "hybrid_vtol",
                                                                               "With payload" = "payload", "Birds" = "bird", "Drones (pre-1.8 datasets)" = "drone", "No object" = "none"))),
                 column(3, br(), actionButton(ns("prev"), NULL, icon = icon("chevron-left")), actionButton(ns("nxt"), NULL, icon = icon("chevron-right")))),
        uiOutput(ns("where")),
        plotOutput(ns("img"), height = 520, brush = brushOpts(ns("brush"), resetOnNew = TRUE, fill = "#C0392B", stroke = "#C0392B")),
        div(style = "margin-top:6px;", uiOutput(ns("cls_ui")),
            actionButton(ns("add"), "Add box", icon = icon("plus"), class = "btn-primary"), actionButton(ns("undo"), "Remove last box", icon = icon("undo")),
            actionButton(ns("clear"), "No object in this image"), actionButton(ns("save"), "Save and next", icon = icon("save"), class = "btn-success")))),
      column(4, section_box("Conditions", icon_name = "tags",
        selectInput(ns("c_modality"), "Camera", c("rgb", "thermal")),
        selectInput(ns("c_lighting"), "Lighting", c("day", "overcast", "dusk", "backlit", "night")),
        numericInput(ns("c_angle"), "Heading of the drone to the camera (deg, 0 = facing)", NA, 0, 359),
        numericInput(ns("c_elev"), "Camera elevation to the drone (deg)", NA, -90, 90),
        numericInput(ns("c_dist"), "Distance (m), from the flight log if known", NA, 0),
        selectInput(ns("c_pos"), "Position in frame", c("", "centre", "edge", "corner", "low"))),
        section_box("Boxes on this image", icon_name = "list", tableOutput(ns("boxes"))),
        section_box("Progress", icon_name = "tasks", uiOutput(ns("progress")))))
  )
}

ai_labelling_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    observe(updateSelectInput(session, "ds", choices = dataset_choices()))
    tick <- reactiveVal(0); idx <- reactiveVal(1)
    names_ <- reactive({ req(input$ds); ai_dataset_classes(input$ds) })
    output$cls_ui <- renderUI({
      nm <- names_()
      tagList(radioButtons(session$ns("cls"), NULL, setNames(seq_along(nm) - 1, AI_CLASS_LABELS[nm]), inline = TRUE),
              if (ai_dataset_is_legacy(input$ds)) data_note("This dataset uses the pre-1.8.0 classes (drone, bird). Migrate it in AI · Detector > Datasets to label fixed-wing, hybrid VTOL and payloads.", warn = TRUE),
              if ("payload" %in% nm) tags$p(class = "help-block", "Payload: box only the package hanging under (or held by) a drone, as its own box. The drone gets its own airframe box."))
    })
    rows <- reactive({
      tick(); req(nzchar(input$ds %||% "")); m <- ai_manifest(input$ds); req(nrow(m) > 0)
      switch(input$show, unlabelled = m[order(m$object != "unlabelled"), ], all = m, drone = m[grepl("drone", m$object), ], bird = m[grepl("bird", m$object), ], none = m[m$object == "none", ])
    })
    observeEvent(list(input$ds, input$show), idx(1))
    cur <- reactive({ r <- rows(); req(nrow(r) > 0); r[min(idx(), nrow(r)), ] })
    dims <- reactive({ f <- file.path(input$ds, cur()$image); img <- if (grepl("png$", f, ignore.case = TRUE)) png::readPNG(f) else jpeg::readJPEG(f); list(img = img, h = dim(img)[1], w = dim(img)[2]) })
    boxes <- reactiveVal(NULL)
    observeEvent(cur(), {
      r <- cur(); d <- dims(); boxes(read_labels(input$ds, r$id, d$w, d$h))
      updateSelectInput(session, "c_modality", selected = r$modality); updateSelectInput(session, "c_lighting", selected = r$lighting)
      updateNumericInput(session, "c_angle", value = suppressWarnings(as.numeric(r$angle_deg))); updateNumericInput(session, "c_elev", value = suppressWarnings(as.numeric(r$elevation_deg)))
      updateNumericInput(session, "c_dist", value = suppressWarnings(as.numeric(r$distance_m))); updateSelectInput(session, "c_pos", selected = r$position)
    })
    output$where <- renderUI({ r <- rows(); div(class = "ag-item-sub", sprintf("Image %d of %d: %s (%s)", min(idx(), nrow(r)), nrow(r), cur()$id, cur()$source)) })
    output$img <- renderPlot({
      d <- dims(); b <- boxes()
      par(mar = c(0, 0, 0, 0)); plot(NA, xlim = c(0, d$w), ylim = c(d$h, 0), asp = 1, axes = FALSE, xlab = "", ylab = "", xaxs = "i", yaxs = "i")
      rasterImage(d$img, 0, d$h, d$w, 0)
      if (!is.null(b) && nrow(b)) { nm <- names_()[b$cls + 1]
        rect(b$x0, b$y1, b$x1, b$y0, border = AI_CLASS_COLOURS[nm], lwd = 2)
        text(b$x0, b$y0, nm, pos = 3, col = AI_CLASS_COLOURS[nm], cex = 0.9) }
    })
    observeEvent(input$add, {
      br <- input$brush; if (is.null(br)) { showNotification("Drag a box on the image first", type = "warning"); return() }
      b <- boxes(); boxes(rbind(b, data.frame(cls = as.integer(input$cls), x0 = br$xmin, y0 = br$ymin, x1 = br$xmax, y1 = br$ymax)))
      session$resetBrush(session$ns("brush"))
    })
    observeEvent(input$undo, { b <- boxes(); if (nrow(b)) boxes(b[-nrow(b), ]) })
    observeEvent(input$clear, boxes(boxes()[0, ]))
    output$boxes <- renderTable({ b <- boxes(); req(nrow(b) > 0); data.frame(Class = names_()[b$cls + 1], Width = round(b$x1 - b$x0), Height = round(b$y1 - b$y0)) })
    observeEvent(input$save, {
      r <- cur(); d <- dims(); b <- boxes()
      write_labels(input$ds, r$id, b, d$w, d$h)
      obj <- if (nrow(b) == 0) "none" else paste(sort(unique(names_()[b$cls + 1])), collapse = "+")
      update_manifest_row(input$ds, r$id, list(object = obj, modality = input$c_modality, lighting = input$c_lighting,
        angle_deg = if (is.na(input$c_angle)) "" else input$c_angle, elevation_deg = if (is.na(input$c_elev)) "" else input$c_elev,
        distance_m = if (is.na(input$c_dist)) "" else input$c_dist, position = input$c_pos))
      if (input$show != "unlabelled") idx(min(idx() + 1, nrow(rows())))
      tick(tick() + 1)
    })
    observeEvent(input$nxt, idx(min(idx() + 1, nrow(rows()))))
    observeEvent(input$prev, idx(max(1, idx() - 1)))
    output$progress <- renderUI({ tick(); req(nzchar(input$ds %||% "")); s <- ai_dataset_summary(input$ds)
      kv_table(list(Images = s$images, Labelled = sprintf("%d (%s)", s$labelled, fmt_pct(s$labelled / max(1, s$images))), `With drones` = s$drone, `With birds` = s$bird)) })
  })
}
