# modules/terrain_lab.R -- Lab · Open tools > Fusion and terrain > Terrain (LiDAR)
# Environment Agency LiDAR (1 m DSM, optional DTM; Open Government Licence v3) around the site -> a height grid in
# the site frame. Once loaded and switched on, the digital twin, siting planner, heatmaps and drop prediction use
# it: trees, buildings and ground block a sensor's view as walls do. Viewsheds show where a drone at a given height
# can be seen from each sensor. rasterio (BSD-3) reads the GeoTIFF tiles.

terrain_lab_ui <- function(id) {
  ns <- NS(id)
  tagList(
    data_note("Download the 'LIDAR Composite Digital Surface Model (DSM) - 1m' tiles covering the site from environment.data.gov.uk (Defra Data Services Platform, free, OGL v3), and the DTM if you want ground heights under trees. Point this tab at the folder."),
    fluidRow(
      column(4, section_box("Load LiDAR", icon_name = "mountain",
        textInput(ns("dsm"), "Folder or file of DSM GeoTIFF tiles on this PC", ""),
        textInput(ns("dtm"), "Optional: folder of DTM tiles (ground heights)", ""),
        sliderInput(ns("extent"), "Half-width around the site (m)", 200, 1500, 500, step = 50),
        sliderInput(ns("cell"), "Grid cell (m)", 1, 10, 2),
        actionButton(ns("build"), "Build the height grid", class = "btn-primary", icon = icon("cogs")),
        actionButton(ns("test"), "Try with a made-up tile (two blocks)", icon = icon("vial")),
        uiOutput(ns("grid_info")),
        checkboxInput(ns("enabled"), "Use the LiDAR in line of sight (twin, siting, heatmaps)", TRUE))),
      column(8, section_box("Heights and sensors", icon_name = "map", plotOutput(ns("hmap"), height = 420),
        uiOutput(ns("attrib"))))
    ),
    fluidRow(
      column(4, section_box("Viewsheds", icon_name = "eye",
        sliderInput(ns("alt"), "Drone height above ground (m)", 5, 120, 20),
        sliderInput(ns("vcell"), "Cell (m)", 5, 25, 10),
        actionButton(ns("vs"), "Compute for every sensor", icon = icon("play")), uiOutput(ns("vs_status")), tableOutput(ns("vs_table")))),
      column(8, section_box("Where a drone at that height is seen (green) or hidden (red)", icon_name = "eye-slash",
        plotOutput(ns("vsmap"), height = 420))))
  )
}

terrain_lab_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    site_id <- reactive(am$hub$site$id)
    gfile <- reactive(file.path(lab_dir("terrain"), paste0(site_id(), ".json")))
    tick <- reactiveVal(0)
    tifs <- function(p) {
      if (!nzchar(p)) return(character())
      if (dir.exists(p)) list.files(p, pattern = "\\.(tif|tiff)$", full.names = TRUE, ignore.case = TRUE, recursive = TRUE) else if (file.exists(p)) p else character()
    }
    build <- function(dsm, dtm = character()) {
      s <- am$hub$site
      args <- c("terrain-grid", "--dsm", shQuote(dsm), if (length(dtm)) c("--dtm", shQuote(dtm)), "--lat", s$origin$lat, "--lon", s$origin$lon,
                "--site", shQuote(s$id), "--out", shQuote(gfile()), "--extent", input$extent, "--cell", input$cell)
      lab_run_async(args, cfg = am$cfg, timeout = 900, message = "Reading LiDAR tiles", done = function(r) {
        if (!isTRUE(r$ok)) { showNotification(r$error %||% "Failed", type = "error", duration = 15); return() }
        audit_log("terrain_grid", s$id, sprintf("%d cells, %.0f%% covered", r$cells, 100 * r$coverage))
        showNotification(sprintf("Height grid built: %.0f%% of the area covered; surface %.1f to %.1f m", 100 * r$coverage, r$surface_min, r$surface_max))
        tick(tick() + 1); am$hub$bump() })
    }
    observeEvent(input$build, {
      d <- tifs(input$dsm); if (!length(d)) { showNotification("No .tif files found there", type = "error"); return() }
      build(d, tifs(input$dtm))
    })
    observeEvent(input$test, {
      s <- am$hub$site; f <- file.path(lab_dir("terrain"), "test_tile.tif")
      lab_run_async(c("terrain-test-tile", "--out", shQuote(f), "--lat", s$origin$lat, "--lon", s$origin$lon), cfg = am$cfg,
                    message = "Making a test tile", done = function(r) if (!isTRUE(r$ok)) showNotification(r$error %||% "Failed", type = "error", duration = 15) else build(f))
    })
    grid <- reactive({ tick(); f <- gfile(); if (file.exists(f)) lab_read_json(f) else NULL })
    observeEvent(input$enabled, {
      f <- gfile(); req(file.exists(f))
      j <- jsonlite::fromJSON(f, simplifyVector = FALSE); j$enabled <- isTRUE(input$enabled)
      writeLines(jsonlite::toJSON(j, auto_unbox = TRUE, digits = NA, null = "null"), f); am$hub$bump()
    }, ignoreInit = TRUE)
    output$grid_info <- renderUI({
      g <- grid(); if (is.null(g)) return(p(class = "suite-note", "No LiDAR for this site yet: line of sight uses walls and wings only."))
      kv_table(list(Site = g$site_id, Cells = sprintf("%d x %d at %g m", g$nx, g$ny, g$cell_m), Covered = sprintf("%.0f%%", 100 * g$coverage),
                    Tiles = paste(g$dsm_files, collapse = ", "), `In use` = status_pill(if (isFALSE(g$enabled)) "Switched off" else "Used in line of sight", if (isFALSE(g$enabled)) "idle" else "ok")))
    })
    output$attrib <- renderUI({ g <- grid(); req(g); p(class = "suite-note", g$attribution) })
    draw_base <- function(g) {
      S <- as.matrix(g$surface); x <- g$x0 + (seq_len(g$nx) - 1) * g$cell_m; y <- g$y0 + (seq_len(g$ny) - 1) * g$cell_m
      image(x, y, t(S), col = hcl.colors(64, "terrain"), asp = 1, xlab = "East (m)", ylab = "North (m)")
      s <- am$hub$site
      for (w in s$walls) lines(w$pts[, 1], w$pts[, 2], col = "#002C3C", lwd = 2)
      ss <- s$sensors; points(ss$x, ss$y, pch = 19, col = "#C0392B", cex = 1.5); text(ss$x, ss$y, ss$id, pos = 3, cex = 0.8)
    }
    output$hmap <- renderPlot({
      g <- grid(); shiny::validate(shiny::need(!is.null(g), "Load LiDAR tiles (or try the made-up tile)."))
      par(mar = c(3.5, 3.5, 1, 0.5), mgp = c(2, 0.6, 0)); draw_base(g)
    })
    vjob <- reactiveVal(NULL); vst <- job_watcher(vjob)
    vfile <- reactive({ vst(); f <- list.files(lab_dir("terrain"), pattern = paste0("^viewshed_", site_id()), full.names = TRUE); if (length(f)) f[which.max(file.mtime(f))] else "" })
    observeEvent(input$vs, {
      req(file.exists(gfile()))
      sj <- file.path(lab_dir("terrain"), "sensors.json")
      ss <- am$hub$site$sensors
      writeLines(jsonlite::toJSON(lapply(seq_len(nrow(ss)), function(i) as.list(ss[i, c("id", "x", "y", "height_m", "heading_deg", "fov_deg", "range_m")])), auto_unbox = TRUE, digits = NA), sj)
      out <- file.path(lab_dir("terrain"), paste0("viewshed_", site_id(), "_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".json")); prog <- lab_progress_file("viewshed")
      r <- lab_start_job("viewshed", c("terrain-viewshed", "--grid", shQuote(gfile()), "--sensors", shQuote(sj), "--out", shQuote(out), "--alt", input$alt,
                                       "--cell", input$vcell, "--progress", shQuote(prog)), am$cfg, label = "Viewsheds", progress_file = prog)
      if (!isTRUE(r$ok)) showNotification(r$error, type = "error") else vjob(r$job)
    })
    output$vs_status <- renderUI(job_status_ui(vst(), "Viewsheds", show_answer = FALSE))
    vres <- reactive({ f <- vfile(); if (nzchar(f)) lab_read_json(f) else NULL })
    output$vs_table <- renderTable({ v <- vres(); req(v); data.frame(Sensor = names(v$viewsheds), `Hidden share in range` = sprintf("%.0f%%", 100 * vapply(v$viewsheds, function(x) x$blocked_share, 0)), check.names = FALSE) })
    output$vsmap <- renderPlot({
      g <- grid(); v <- vres(); shiny::validate(shiny::need(!is.null(g) && !is.null(v), "Build the height grid, then compute viewsheds."))
      par(mar = c(3.5, 3.5, 1, 0.5), mgp = c(2, 0.6, 0)); draw_base(g)
      for (vs in v$viewsheds) {
        m <- as.matrix(vs$visible); n <- vs$n; xs <- vs$x0 + (seq_len(n) - 1) * vs$cell_m
        ok <- which(m == 1, arr.ind = TRUE); bad <- which(m == 0, arr.ind = TRUE)
        points(xs[ok[, 2]], xs[ok[, 1]], pch = 15, cex = 0.5, col = adjustcolor("#1E9E62", 0.35))
        points(xs[bad[, 2]], xs[bad[, 1]], pch = 15, cex = 0.5, col = adjustcolor("#C0392B", 0.6))
      }
    })
  })
}
