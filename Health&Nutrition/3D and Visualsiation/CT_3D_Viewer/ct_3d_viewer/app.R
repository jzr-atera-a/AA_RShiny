# CT 3D Viewer
# Loads a folder of CT slices (DICOM), shows every layer, and rebuilds the anatomy in 3D.
# Look and layout follow the Bambulab A1 dashboard.

library(shiny)
library(shinydashboard)
library(plotly)
library(DT)

if (!exists("build_volume")) source(file.path("R", "ct_core.R"), local = FALSE)
options(shiny.maxRequestSize = Inf)   # several hundred slices are 200 MB or more

PLANES  <- c("Axial (from above)" = 3, "Coronal (from the front)" = 2, "Sagittal (from the side)" = 1)
AXIS_NAME <- c("Sagittal", "Coronal", "Axial")
WINDOWS <- list("Bone" = c(600, 4000), "Bone, high contrast" = c(500, 1500),
                "Soft tissue" = c(40, 400), "Sinus / air" = c(-200, 2000), "Lung" = c(-600, 1500))
COLOURS <- c(skin = "#D9A58B", bone = "#EFE6CF", custom = "#00C2B5")

card <- function(label, id, unit) div(class = "dimension-card",
  div(class = "dimension-label", label),
  div(class = "dimension-value", textOutput(id, inline = TRUE), span(class = "dimension-unit", unit)))
stat <- function(label, id) div(class = "stat-item",
  div(class = "stat-label", label), div(class = "stat-value", textOutput(id, inline = TRUE)))
panel <- function(title, ..., width = 12) box(title = title, width = width, status = "primary", solidHeader = TRUE, ...)
when_loaded <- function(...) tagList(
  conditionalPanel("output.loaded", ...),
  conditionalPanel("!output.loaded", panel("No scan loaded",
    div(class = "empty", icon("folder-open"), h4("Load a folder of CT slices first"),
        actionButton("go_load", "Go to Load Scan", class = "btn-primary")))))

ui <- dashboardPage(
  skin = "blue", title = "CT 3D Viewer",
  dashboardHeader(title = "CT 3D Viewer"),
  dashboardSidebar(sidebarMenu(id = "tabs",
    menuItem("Load Scan", tabName = "load", icon = icon("folder-open")),
    menuItem("Layer Explorer", tabName = "layers", icon = icon("layer-group")),
    menuItem("All Layers", tabName = "sheet", icon = icon("table-cells")),
    menuItem("3D View", tabName = "view3d", icon = icon("cube")),
    menuItem("Scan Details", tabName = "details", icon = icon("circle-info")),
    menuItem("Log", tabName = "log", icon = icon("list")))),
  dashboardBody(
    tags$head(tags$link(rel = "stylesheet", href = "style.css")),
    tabItems(
      tabItem("load",
        fluidRow(
          panel("Option 1: a folder on this computer", width = 6,
            p("Best for several hundred slices. Subfolders are included."),
            textInput("folder", "Folder path", Sys.getenv("CT_FOLDER"), width = "100%",
                      placeholder = "C:/Scans/Study1"),
            actionButton("browse", "Browse...", icon = icon("folder-open"), class = "btn-info"),
            actionButton("read_folder", "Load Folder", icon = icon("play"), class = "btn-primary")),
          panel("Option 2: pick files or a ZIP", width = 6,
            p("In the file window, press Ctrl+A (Cmd+A on a Mac) to select every slice."),
            fileInput("files", "DICOM files or a .zip", multiple = TRUE, width = "100%"))),
        conditionalPanel("output.loaded", fluidRow(
          panel("Loaded scan",
            selectInput("series", "Series to view", NULL, width = "100%"),
            p(class = "hint", "A study usually contains the same body part cut in several directions. ",
              "Each is a separate series. For the best 3D, choose the one with the most layers."),
            uiOutput("summary"))))),

      tabItem("layers", when_loaded(
        fluidRow(
          panel("Layer", width = 8,
            fluidRow(
              column(5, selectInput("plane", "Direction", PLANES)),
              column(7, sliderInput("layer", "Layer", 1, 2, 1, 1, width = "100%",
                                    animate = animationOptions(250, loop = TRUE)))),
            div(class = "scan-image", plotOutput("main_slice", height = "560px",
              click = "main_click", hover = hoverOpts("main_hover", delay = 80, delayType = "throttle"))),
            p(class = "hint", textOutput("readout", inline = TRUE))),
          box(title = "Display", width = 4, status = "primary", solidHeader = TRUE,
            selectInput("window", "Contrast", c(names(WINDOWS), "Custom")),
            conditionalPanel("input.window == 'Custom'",
              sliderInput("wc", "Brightness centre (HU)", -1000, 2000, 600, 10),
              sliderInput("ww", "Contrast range (HU)", 50, 5000, 4000, 50)),
            sliderInput("zoom", "Zoom", 1, 12, 1, 0.5),
            checkboxInput("cross", "Show position lines", TRUE),
            downloadButton("save_png", "Save this layer (PNG)", class = "btn-info"),
            p(class = "hint", "Click anywhere on an image to move all three views to that point. ",
              "Press the small play button under the slider to run through the layers."))),
        fluidRow(
          panel(textOutput("side1_title", inline = TRUE), width = 6,
                div(class = "scan-image", plotOutput("side1", height = "380px", click = "side1_click"))),
          panel(textOutput("side2_title", inline = TRUE), width = 6,
                div(class = "scan-image", plotOutput("side2", height = "380px", click = "side2_click")))))),

      tabItem("sheet", when_loaded(fluidRow(panel("All layers, as scanned",
        sliderInput("page", "Page", 1, 2, 1, 1, width = "100%"),
        div(class = "scan-image", plotOutput("sheet", height = "720px", click = "sheet_click")),
        p(class = "hint", "Click a layer to open it in the Layer Explorer."))))),

      tabItem("view3d", when_loaded(fluidRow(
        panel("3D reconstruction", width = 8,
          uiOutput("note3d"),
          plotlyOutput("scene", height = "640px"),
          p(class = "hint", "Drag to turn, scroll to zoom, right-drag to move.")),
        column(4,
          box(title = "What to show", width = NULL, status = "primary", solidHeader = TRUE,
            checkboxGroupInput("parts", NULL, c("Skin" = "skin", "Bone" = "bone", "Custom density" = "custom"),
                               c("skin", "bone"), inline = TRUE),
            conditionalPanel("input.parts.indexOf('skin') > -1",
              sliderInput("skin_alpha", "Skin opacity", 0.05, 1, 0.3, 0.05)),
            conditionalPanel("input.parts.indexOf('bone') > -1",
              sliderInput("bone_level", "Bone starts at (HU)", 100, 1000, 300, 25)),
            conditionalPanel("input.parts.indexOf('custom') > -1",
              sliderInput("custom_range", "Density range (HU)", -900, 3000, c(0, 100), 10)),
            selectInput("detail", "Detail", c("Fast" = 110, "Standard" = 160, "High (slower)" = 256), 160),
            checkboxInput("clean", "Remove small loose specks", TRUE)),
          box(title = "Layer inside the 3D view", width = NULL, status = "primary", solidHeader = TRUE,
            checkboxInput("show_plane", "Show the layer", TRUE),
            selectInput("plane3", "Direction", PLANES),
            sliderInput("layer3", "Layer", 1, 2, 1, 1, animate = animationOptions(500, loop = TRUE)),
            radioButtons("cut", "Cut the model open at this layer",
                         c("No" = "no", "Keep one side" = "lo", "Keep the other" = "hi"), inline = TRUE)),
          box(title = "Size and export", width = NULL, status = "primary", solidHeader = TRUE,
            uiOutput("target_ui"),
            card("Width (side to side)", "dim_x", "cm"),
            card("Depth (front to back)", "dim_y", "cm"),
            card("Height (feet to head)", "dim_z", "cm"),
            div(class = "stats-grid", stat(HTML("Volume (cm&sup3;)"), "vol_txt"), stat("Triangles", "tri_txt")),
            uiOutput("bed"),
            downloadButton("save_stl", "Save as STL for 3D printing", class = "btn-warning")))))),

      tabItem("details", when_loaded(fluidRow(panel("Scan details",
        checkboxInput("private", "Show patient details (name, date of birth, ID, clinic)", FALSE),
        DTOutput("details"))))),

      tabItem("log", fluidRow(panel("Log", verbatimTextOutput("log", placeholder = TRUE),
        downloadButton("save_log", "Download Log", class = "btn-info"))))
    ),
    div(class = "footnote", "For viewing and 3D printing only. Not a medical device, not for diagnosis.")
  )
)

server <- function(input, output, session) {
  rv <- reactiveValues(series = NULL, skipped = character(), V = NULL, log = character())
  cur <- reactiveVal(NULL)                       # current point: x, y, z layer numbers
  add_log <- function(...) rv$log <- tail(c(isolate(rv$log), paste0(format(Sys.time(), "[%H:%M:%S] "), ...)), 1000)

  output$loaded <- reactive(!is.null(rv$V))
  outputOptions(output, "loaded", suspendWhenHidden = FALSE)
  observeEvent(input$go_load, updateTabItems(session, "tabs", "load"))

  # ---------------------------------------------------------------- Loading
  fail <- function(msg) { add_log("ERROR: ", msg); showNotification(msg, type = "error", duration = 12) }

  read_all <- function(paths, labels) {
    if (!length(paths)) return(fail("That folder has no files."))
    r <- withProgress(message = "Reading slices", value = 0, load_files(paths, labels, function(i, n)
      if (i %% 10 == 0 || i == n) setProgress(i / n, detail = paste(i, "of", n))))
    if (length(r$skipped)) {
      why <- table(r$skipped)
      add_log("Skipped files: ", paste0(why, " x ", names(why), collapse = "; "))
    }
    if (!length(r$series)) return(fail(paste0("No usable CT slices found. ",
      if (length(r$skipped)) paste0("First problem: ", r$skipped[[1]], ".") else "")))
    rv$series <- r$series; rv$skipped <- r$skipped
    add_log("Read ", sum(lengths(r$series)), " slices in ", length(r$series), " series")
    labels <- vapply(r$series, series_label, "")
    open_series(1)
    updateSelectInput(session, "series", choices = setNames(seq_along(labels), make.unique(labels, " #")), selected = 1)
  }

  opened <- NULL
  open_series <- function(i) {
    V <- tryCatch(withProgress(message = "Stacking layers", value = 0.5, build_volume(rv$series[[i]])),
                  error = function(e) { fail(paste("Could not stack this series:", conditionMessage(e))); NULL })
    if (is.null(V)) return()
    p <- starting_point(V)
    # start zoomed in when the anatomy fills only a small part of the image
    w <- which(take_slice(V, V$native, p[V$native]) > -300L, arr.ind = TRUE)
    z <- if (nrow(w)) 0.5 / max(apply(w, 2, function(q) diff(range(q)) + 1) / V$dims[-V$native]) else 1
    opened <<- i; rv$V <- V; cur(p)
    updateSliderInput(session, "zoom", value = max(1, min(12, floor(z * 2) / 2)))
    updateSelectInput(session, "plane",  selected = V$native)
    updateSelectInput(session, "plane3", selected = V$native)
    for (id in c("layer", "layer3")) updateSliderInput(session, id, max = max(2, V$dims[V$native]), value = p[V$native])
    updateSliderInput(session, "page", max = max(1, ceiling(V$dims[V$native] / 24)), value = 1)
    updateRadioButtons(session, "cut", selected = "no")
    add_log("Opened series ", i, ": ", paste(V$dims, collapse = " x "), " points")
    for (n in V$notes) add_log("Note: ", n)
  }
  observeEvent(input$series, {
    i <- as.integer(input$series)
    if (!is.na(i) && !identical(i, as.integer(opened))) open_series(i)
  }, ignoreInit = TRUE)

  observeEvent(input$browse, {
    f <- tryCatch({
      if (requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable()) rstudioapi::selectDirectory()
      else if (.Platform$OS.type == "windows") utils::choose.dir()
      else stop("none")
    }, error = function(e) { showNotification("No folder window here: type or paste the path.", type = "warning"); NULL })
    if (length(f) && !is.na(f)) updateTextInput(session, "folder", value = gsub("\\\\", "/", f))
  })
  observeEvent(input$read_folder, {
    f <- gsub("^[\"' ]+|[\"' ]+$", "", input$folder)
    if (!nzchar(f) || !dir.exists(f)) return(fail("Folder not found. Check the path."))
    p <- list.files(f, recursive = TRUE, full.names = TRUE)
    read_all(p, basename(p))
  })
  observeEvent(input$files, {
    up <- input$files; zip <- grepl("\\.zip$", up$name, ignore.case = TRUE)
    paths <- up$datapath[!zip]; dirs <- character()
    for (z in up$datapath[zip]) {
      d <- tempfile("zip"); dir.create(d); dirs <- c(dirs, d)
      ok <- tryCatch({
        inside <- utils::unzip(z, list = TRUE)$Name
        inside <- inside[!grepl("(^|[/\\\\])\\.\\.([/\\\\]|$)|^[/\\\\]|^[A-Za-z]:|/$", inside)]
        utils::unzip(z, files = inside, exdir = d); TRUE
      }, error = function(e) FALSE)
      if (!ok) fail("A ZIP file could not be opened.")
      paths <- c(paths, list.files(d, recursive = TRUE, full.names = TRUE))
    }
    read_all(paths, basename(paths))
    unlink(dirs, recursive = TRUE)               # do not leave scans in the temp folder
    unlink(up$datapath)
  })

  output$summary <- renderUI({
    V <- req(rv$V)
    size <- vapply(1:3, function(a) diff(range(V$pos[[a]])) + if (a == V$native) V$step else min(V$pixel), 0) / 10
    tagList(
      div(class = "stats-grid",
        lapply(list(c("Layers", V$dims[V$native]), c("Direction", AXIS_NAME[V$native]),
                    c("Image size", paste(V$dims[-V$native], collapse = " x ")),
                    c("Between layers", sprintf("%.2f mm", V$step)),
                    c("Scanned area", sprintf("%.1f x %.1f x %.1f cm", size[1], size[2], size[3]))),
          function(x) div(class = "stat-item", div(class = "stat-label", x[1]), div(class = "stat-value", x[2])))),
      lapply(V$notes, function(n) div(class = "status-warning", icon("triangle-exclamation"), n)),
      if (length(rv$skipped)) div(class = "status-info", icon("circle-info"),
        sprintf("%d file(s) were skipped. The Log says why.", length(rv$skipped))),
      actionButton("go_layers", "Explore layers", icon = icon("layer-group"), class = "btn-primary"),
      actionButton("go_3d", "Open 3D view", icon = icon("cube"), class = "btn-primary"))
  })
  observeEvent(input$go_layers, updateTabItems(session, "tabs", "layers"))
  observeEvent(input$go_3d, updateTabItems(session, "tabs", "view3d"))

  # ------------------------------------------------- Current point and sliders
  # Only the visible tab's slider drives the current point; the other catches up when opened.
  set_layer <- function(axis, k) {
    V <- rv$V; p <- cur(); if (is.null(V) || is.null(k)) return()
    k <- max(1L, min(as.integer(k), V$dims[axis]))
    if (p[axis] != k) { p[axis] <- k; cur(p) }
  }
  sync <- function(id, plane) {
    V <- rv$V; if (is.null(V)) return()
    a <- as.integer(plane)
    updateSliderInput(session, id, max = max(2, V$dims[a]), value = cur()[a])
  }
  observeEvent(input$plane,  sync("layer",  input$plane))
  observeEvent(input$plane3, sync("layer3", input$plane3))
  observeEvent(input$tabs, {
    if (input$tabs == "layers") sync("layer", input$plane)
    if (input$tabs == "view3d") sync("layer3", input$plane3)
  })
  observeEvent(input$layer,  if (input$tabs == "layers") set_layer(as.integer(input$plane), input$layer))
  observeEvent(input$layer3, if (input$tabs == "view3d") set_layer(as.integer(input$plane3), input$layer3))

  # -------------------------------------------------------------- 2D images
  win <- reactive(if (input$window == "Custom") c(input$wc, input$ww) else WINDOWS[[input$window]])

  # In the axial view the front of the body is at the top, so its vertical axis is reversed
  draw <- function(V, axis, p, window, zoom = 1, cross = TRUE) {
    s <- display_slice(V, axis, p[axis]); g <- to_gray(s$z, window[1], window[2])
    o <- setdiff(1:3, axis); at <- c(V$pos[[o[1]]][p[o[1]]], V$pos[[o[2]]][p[o[2]]])
    x <- s$x; y <- s$y; img <- t(g)
    if (axis == 3) { y <- -rev(y); at[2] <- -at[2] } else img <- img[rev(seq_len(nrow(img))), , drop = FALSE]
    lim <- function(r, c) { h <- diff(r) / zoom / 2; c <- max(r[1] + h, min(r[2] - h, c)); c(c - h, c + h) }
    xl <- lim(x, at[1]); yl <- lim(y, at[2])
    par(mar = c(0, 0, 0, 0), bg = "black", xaxs = "i", yaxs = "i")
    plot.new(); plot.window(xl, yl, asp = 1)
    rasterImage(img, x[1], y[1], x[2], y[2], interpolate = TRUE)
    if (cross) abline(v = at[1], h = at[2], col = "#00C2B580")
    u <- par("usr"); mx <- mean(u[1:2]); my <- mean(u[3:4])
    side <- if (axis == 1) c("Front", "Back") else c("Right", "Left")
    ends <- if (axis == 3) c("Front", "Back") else c("Head", "Feet")
    text(c(u[1], u[2], mx, mx), c(my, my, u[4], u[3]), c(side, ends), adj = NULL,
         pos = c(4, 2, 1, 3), col = "#FFD166", cex = 1.1, offset = 0.4)
    # 1, 2, 5 or 10... cm scale bar
    bar <- max(c(1, 2, 5, 10, 20, 50, 100)[c(1, 2, 5, 10, 20, 50, 100) <= diff(u[1:2]) / 4], 1)
    bx <- u[1] + diff(u[1:2]) * 0.03; by <- u[3] + diff(u[3:4]) * 0.05
    segments(bx, by, bx + bar, by, col = "white", lwd = 3)
    text(bx, by, if (bar >= 10) paste(bar / 10, "cm") else paste(bar, "mm"), adj = c(0, -0.6), col = "white")
  }
  plane <- reactive(as.integer(input$plane))
  sides <- reactive(setdiff(3:1, plane()))
  output$main_slice <- renderPlot(draw(req(rv$V), plane(), cur(), win(), input$zoom, input$cross))
  output$side1 <- renderPlot(draw(req(rv$V), sides()[1], cur(), win(), input$zoom, input$cross))
  output$side2 <- renderPlot(draw(req(rv$V), sides()[2], cur(), win(), input$zoom, input$cross))
  title_of <- function(a) sprintf("%s, layer %d of %d", AXIS_NAME[a], cur()[a], rv$V$dims[a])
  output$side1_title <- renderText({ req(rv$V); title_of(sides()[1]) })
  output$side2_title <- renderText({ req(rv$V); title_of(sides()[2]) })

  locate <- function(e, axis) {                  # picture position -> layer numbers
    V <- rv$V; o <- setdiff(1:3, axis); p <- cur()
    y <- if (axis == 3) -e$y else e$y
    p[o[1]] <- which.min(abs(V$pos[[o[1]]] - e$x)); p[o[2]] <- which.min(abs(V$pos[[o[2]]] - y)); p
  }
  observeEvent(input$main_click,  cur(locate(input$main_click, plane())))
  move_side <- function(e, a) { cur(locate(e, a)); sync("layer", input$plane) }
  observeEvent(input$side1_click, move_side(input$side1_click, sides()[1]))
  observeEvent(input$side2_click, move_side(input$side2_click, sides()[2]))

  output$readout <- renderText({
    V <- req(rv$V); p <- if (is.null(input$main_hover)) cur() else locate(input$main_hover, plane())
    p[plane()] <- cur()[plane()]
    hu <- V$vol[p[1], p[2], p[3]]
    kind <- if (hu < -300) "air" else if (hu < -20) "fat" else if (hu < 200) "soft tissue or fluid" else "bone or other dense material"
    img <- V$instance[p[V$native]]
    paste0(title_of(plane()), if (plane() == V$native && !is.na(img)) paste0(" (image no. ", img, ")"),
           ". Density at ", if (is.null(input$main_hover)) "the marked point: " else "the pointer: ", hu, " HU, ", kind, ".")
  })
  output$save_png <- downloadHandler(
    function() sprintf("layer_%s_%03d.png", tolower(AXIS_NAME[plane()]), cur()[plane()]),
    function(file) { png(file, 1200, 1200, res = 130); draw(rv$V, plane(), cur(), win(), input$zoom, FALSE); dev.off() })

  # ------------------------------------------------------------- Contact sheet
  output$sheet <- renderPlot({
    V <- req(rv$V); a <- V$native; first <- (input$page - 1) * 24
    ks <- first + seq_len(24); ks <- ks[ks <= V$dims[a]]
    par(mar = c(0, 0, 0, 0), bg = "black", xaxs = "i", yaxs = "i")
    plot.new(); plot.window(c(0, 6), c(4, 0))
    f <- par("pin"); cw <- f[1] / 6; ch <- f[2] / 4             # cell size in inches
    for (i in seq_along(ks)) {
      m <- take_slice(V, a, ks[i]); st <- max(1, max(dim(m)) %/% 220)
      m <- to_gray(m[seq(1, nrow(m), st), seq(1, ncol(m), st), drop = FALSE], win()[1], win()[2])
      img <- t(m); if (a != 3) img <- img[rev(seq_len(nrow(img))), , drop = FALSE]
      r <- diff(range(V$pos[[setdiff(1:3, a)[1]]])) / diff(range(V$pos[[setdiff(1:3, a)[2]]]))
      h <- min(ch, cw / r); w <- h * r; cx <- (i - 1) %% 6 + 0.5; cy <- (i - 1) %/% 6 + 0.5
      rasterImage(img, cx - w / cw / 2.06, cy + h / ch / 2.06, cx + w / cw / 2.06, cy - h / ch / 2.06)
      text(cx - 0.46, cy - 0.42, ks[i], col = "#FFD166", adj = 0)
    }
  })
  observeEvent(input$sheet_click, {
    e <- input$sheet_click; V <- rv$V
    k <- (input$page - 1) * 24 + floor(e$y) * 6 + floor(e$x) + 1
    if (k > V$dims[V$native]) return()
    set_layer(V$native, k)
    updateSelectInput(session, "plane", selected = V$native)
    updateSliderInput(session, "layer", max = max(2, V$dims[V$native]), value = k)
    updateTabItems(session, "tabs", "layers")
  })

  # --------------------------------------------------------------- 3D surfaces
  surface <- function(name, level, upper = Inf) {
    V <- rv$V
    tryCatch(withProgress(message = paste("Building", name), value = 0.5,
      build_surface(V, level, as.integer(input$detail), min_part = if (input$clean) 0.01 else 0, upper = upper)),
      error = function(e) { fail(paste("3D error:", conditionMessage(e))); NULL })
  }
  bone_level   <- debounce(reactive(input$bone_level), 500)
  custom_range <- debounce(reactive(input$custom_range), 500)
  skin   <- reactive({ req(rv$V); surface("skin", -300) })
  bone   <- reactive({ req(rv$V); surface("bone", bone_level()) })
  custom <- reactive({ req(rv$V); r <- custom_range(); if (diff(r) < 10) r[2] <- r[1] + 10; surface("custom density", r[1], r[2]) })
  meshes <- reactive({
    m <- list()
    if ("skin"   %in% input$parts) m$skin   <- skin()
    if ("bone"   %in% input$parts) m$bone   <- bone()
    if ("custom" %in% input$parts) m$custom <- custom()
    m
  })

  # Where the current layer sits, in patient mm
  layer3 <- debounce(reactive(if (is.null(cur())) NULL else cur()[as.integer(input$plane3)]), 120)
  plane_trace <- function(V, a, k) {
    o <- setdiff(1:3, a); k <- min(k, V$dims[a])
    pick <- function(n) unique(round(seq(1, n, length.out = min(n, 180))))
    i <- pick(V$dims[o[1]]); j <- pick(V$dims[o[2]])
    idx <- matrix(k, length(i) * length(j), 3)
    idx[, o[1]] <- rep(i, length(j)); idx[, o[2]] <- rep(j, each = length(i))
    P <- V$to_patient(idx); mat <- function(x) matrix(x, length(i), length(j))
    list(x = mat(P[, 1]), y = mat(P[, 2]), z = mat(P[, 3]),
         col = to_gray(take_slice(V, a, k)[i, j, drop = FALSE], win()[1], win()[2]))
  }
  cut_at <- reactive({
    if (input$cut == "no") return(NULL)
    V <- rv$V; a <- as.integer(input$plane3); p <- (V$dims + 1) / 2; p[a] <- min(layer3(), V$dims[a])
    list(axis = a, at = V$to_patient(matrix(p, 1))[a], above = input$cut == "hi")
  })
  shown <- reactive({
    m <- meshes(); ct <- cut_at()
    if (!is.null(ct)) m <- lapply(m, cut_mesh, ct$axis, ct$at, ct$above)
    Filter(function(x) nrow(x$f) > 0, m)
  })

  output$scene <- renderPlotly({
    V <- req(rv$V); m <- shown()
    fig <- plot_ly(source = "scene")
    alpha <- c(skin = input$skin_alpha, bone = 1, custom = 0.9)
    for (n in c("bone", "custom", "skin")) if (!is.null(m[[n]])) {
      s <- m[[n]]; v <- round(s$v, 2)
      fig <- add_trace(fig, type = "mesh3d", x = v[, 1], y = v[, 2], z = v[, 3],
        i = s$f[, 1] - 1L, j = s$f[, 2] - 1L, k = s$f[, 3] - 1L, inherit = FALSE,
        opacity = alpha[[n]], hoverinfo = "skip", name = n,
        flatshading = FALSE, lighting = list(ambient = 0.35, diffuse = 0.8, specular = 0.25, roughness = 0.6, fresnel = 0.1),
        lightposition = list(x = -2000, y = -5000, z = 4000))
    }
    a <- as.integer(isolate(input$plane3)); q <- plane_trace(V, a, isolate(cur())[a])
    fig <- add_trace(fig, type = "surface", x = q$x, y = q$y, z = q$z, surfacecolor = q$col, inherit = FALSE,
      cmin = 0, cmax = 1, colorscale = list(list(0, "black"), list(1, "white")), showscale = FALSE,
      visible = input$show_plane, hoverinfo = "skip", contours = list(x = list(highlight = FALSE), y = list(highlight = FALSE), z = list(highlight = FALSE)),
      lighting = list(ambient = 1, diffuse = 0, specular = 0))
    ax <- function(t) list(title = t, color = "#9fc9c6", gridcolor = "#24424c", zerolinecolor = "#24424c",
                           showbackground = FALSE, showspikes = FALSE)
    # Small anatomy: frame the surface, not the whole empty image
    R <- NULL; all_v <- do.call(rbind, lapply(meshes(), function(s) apply(s$v, 2, range)))
    if (!is.null(all_v)) { R <- apply(all_v, 2, range); pad <- max(R[2, ] - R[1, ]) * 0.08; R <- R + c(-pad, pad) }
    axs <- lapply(1:3, function(k) c(ax(c("Right - Left (mm)", "Front - Back (mm)", "Feet - Head (mm)")[k]),
                                     if (!is.null(R)) list(range = R[, k])))
    fig <- layout(fig, uirevision = paste(opened), showlegend = FALSE, margin = list(l = 0, r = 0, t = 0, b = 0),
      paper_bgcolor = "#0b1f27",
      scene = list(xaxis = axs[[1]], yaxis = axs[[2]], zaxis = axs[[3]], aspectmode = if (is.null(R)) "data" else "manual",
                   aspectratio = if (!is.null(R)) as.list(setNames((R[2, ] - R[1, ]) / max(R[2, ] - R[1, ]), c("x", "y", "z"))),
                   camera = list(eye = list(x = -0.9, y = -1.6, z = 0.5))))
    fig <- plotly_build(config(fig, displaylogo = FALSE,
                               modeBarButtonsToRemove = list("hoverClosest3d", "tableRotation")))
    for (t in seq_along(fig$x$data)) if (identical(fig$x$data[[t]]$type, "mesh3d"))
      fig$x$data[[t]]$color <- COLOURS[[fig$x$data[[t]]$name]]
    fig
  })
  # Move the layer without redrawing the whole model
  observeEvent(list(layer3(), input$plane3, win()), {
    V <- rv$V; if (is.null(V) || input$tabs != "view3d" || !input$show_plane || input$cut != "no") return()
    a <- as.integer(input$plane3); q <- plane_trace(V, a, cur()[a])
    plotlyProxyInvoke(plotlyProxy("scene", session), "restyle",
      list(x = list(q$x), y = list(q$y), z = list(q$z), surfacecolor = list(q$col)), list(length(shown())))
  }, ignoreInit = TRUE)

  output$note3d <- renderUI({
    V <- req(rv$V); miss <- setdiff(input$parts, names(meshes()))
    tagList(
      if (length(miss)) div(class = "status-info", icon("circle-info"),
        paste0("Nothing found in these layers for: ", paste(miss, collapse = ", "), ".")),
      if (V$dims[V$native] < 20) div(class = "status-warning", icon("triangle-exclamation"),
        sprintf("Only %d layers are loaded, so this is a thin slab. Load the full set to see the whole anatomy.", V$dims[V$native])))
  })

  output$target_ui <- renderUI({
    n <- names(meshes()); if (!length(n)) return(NULL)
    radioButtons("target", "Measure and export", setNames(n, tools::toTitleCase(n)),
                 selected = if ("bone" %in% n) "bone" else n[1], inline = TRUE)
  })
  target <- reactive({ m <- meshes(); req(length(m)); m[[if (isTRUE(input$target %in% names(m))) input$target else names(m)[1]]] })
  size_cm <- reactive(apply(target()$v, 2, function(x) diff(range(x))) / 10)
  output$dim_x <- renderText(sprintf("%.1f", size_cm()[1]))
  output$dim_y <- renderText(sprintf("%.1f", size_cm()[2]))
  output$dim_z <- renderText(sprintf("%.1f", size_cm()[3]))
  output$vol_txt <- renderText(sprintf("%.1f", mesh_volume(target()$v, target()$f) / 1000))
  output$tri_txt <- renderText(format(nrow(target()$f), big.mark = ","))
  output$bed <- renderUI({
    ok <- all(size_cm() <= 25.6)
    div(class = if (ok) "status-success" else "status-warning",
        if (ok) "Fits the Bambu Lab A1 bed at real size (256 x 256 x 256 mm)."
        else "Too big for the Bambu Lab A1 bed at real size (256 x 256 x 256 mm). Scale it down in the slicer.")
  })
  output$save_stl <- downloadHandler(
    function() paste0("ct_", if (length(input$target)) input$target else "surface", ".stl"),
    function(file) { write_stl(target(), file); add_log("Saved STL, ", nrow(target()$f), " triangles (whole model, real size in mm)") })

  # -------------------------------------------------------------- Details, log
  output$details <- renderDT({
    V <- req(rv$V); h <- V$header
    if (!input$private) h <- h[setdiff(names(h), PRIVATE_FIELDS)]
    datatable(data.frame(Field = gsub("([a-z])([A-Z])", "\\1 \\2", names(h)),
                         Value = vapply(h, function(x) paste(x, collapse = ", "), "")),
              rownames = FALSE, options = list(pageLength = 50, dom = "ft"))
  })
  output$log <- renderText(paste(rv$log, collapse = "\n"))
  output$save_log <- downloadHandler("ct_viewer_log.txt", function(file) writeLines(rv$log, file))
}

shinyApp(ui, server)
