# modules/ai_synthetic.R -- AI · Detector > Synthetic data
# Generates labelled daylight and thermal images of drones (three quadcopter
# sizes and a fixed-wing) and birds (hard negatives), over a grid of
# conditions: heading 0-360 deg, camera elevation, distance, position in the
# frame, lighting (day, overcast, dusk, backlit, night) and background (trees,
# buildings, a prison wall, open sky). Thermal images mimic a 256 x 192 LWIR
# core: hot motors and battery, blur, fixed-pattern noise, white-hot, and
# occasional thermal crossover. Use them to start training before real
# footage exists, then mix with real data; never report synthetic-only scores.

ai_synthetic_ui <- function(id) {
  ns <- NS(id)
  tagList(
    data_note("Synthetic images teach the detector shapes, angles and thermal signatures early (week 1) and fill gaps in real footage (night, backlit, long range). Real footage from the Tello EDU and the operator's flights must make up the test set."),
    fluidRow(
      column(5, section_box("Generator", icon_name = "magic",
        revision_note("airframe_data"),
        textInput(ns("target"), "Dataset name", "aeraguard_main"),
        sliderInput(ns("n"), "Images", 100, 5000, 600, step = 100),
        checkboxGroupInput(ns("modalities"), "Cameras", c("Daylight (RGB)" = "rgb", "Thermal (LWIR)" = "thermal"), c("rgb", "thermal"), inline = TRUE),
        checkboxGroupInput(ns("lightings"), "Lighting", c("day", "overcast", "dusk", "backlit", "night"), c("day", "overcast", "dusk", "backlit", "night"), inline = TRUE),
        checkboxGroupInput(ns("airframes"), "Airframes", c("Small quad" = "small", "Medium quad" = "medium", "Large quad" = "large", "Fixed-wing" = "fixed_wing", "Hybrid VTOL" = "hybrid_vtol"),
                           c("small", "medium", "large", "fixed_wing", "hybrid_vtol"), inline = TRUE),
        sliderInput(ns("payload"), "Share of multirotor and hybrid drones carrying a payload", 0, 0.8, 0.3, step = 0.05),
        checkboxGroupInput(ns("positions"), "Position in frame", c("centre", "edge", "corner", "low"), c("centre", "edge", "corner", "low"), inline = TRUE),
        sliderInput(ns("dist"), "Distance (m)", 5, 500, c(20, 300)),
        sliderInput(ns("elev"), "Camera elevation to the drone (deg)", -30, 80, c(-10, 60)),
        sliderInput(ns("birds"), "Share of bird images", 0, 0.6, 0.25, step = 0.05),
        fluidRow(column(6, numericInput(ns("w"), "Width (px)", 640)), column(6, numericInput(ns("h"), "Height (px)", 480))),
        numericInput(ns("seed"), "Seed (change for new images)", 1),
        actionButton(ns("go"), "Generate", class = "btn-primary", icon = icon("play")), uiOutput(ns("status")))),
      column(7, section_box("Isaac Sim prison scenes", icon_name = "cubes", collapsible = TRUE,
        p(class = "help-block", "Photo-real frames of this site from NVIDIA Isaac Sim: the wall, wings and yards from the site twin, the cameras where they stand, drones of every airframe (some with a payload) and birds at random ranges, heights, sun angles and haze. Needs a PC with an RTX GPU and Isaac Sim 4.5 or later."),
        tags$ol(tags$li("Download the scene and the script, copy both to the Isaac Sim PC."),
                tags$li("Run there: ", tags$code(textOutput(ns("isaac_cmd"), inline = TRUE))),
                tags$li("Copy the output folder back and import it below into the dataset named on the left.")),
        fluidRow(column(4, numericInput(ns("isaac_frames"), "Frames", 2000, 50, 50000, 50)),
                 column(8, br(), downloadButton(ns("isaac_scene"), "Scene (JSON)"), downloadButton(ns("isaac_script"), "Script (Python)"))),
        fluidRow(column(8, textInput(ns("isaac_src"), "Isaac Sim output folder on this computer", placeholder = "/data/isaac_hurn")),
                 column(4, br(), actionButton(ns("isaac_import"), "Import", icon = icon("file-import")))),
        hw_note("hw_isaac"),
        actionButton(ns("isaac_fake"), "Make simulated Isaac output (to try the import)", icon = icon("magic")),
        uiOutput(ns("isaac_status")),
        data_note("Isaac Sim is free for commercial R&D and the images are ours; the scene is built from plain shapes, so no NVIDIA asset licence applies. Do not redistribute Isaac Sim itself. Thermal frames still come from the OpenCV generator here."),
        revision_note("isaac_wording")),
      section_box("Samples", icon_name = "images", actionButton(ns("refresh"), "Show samples", icon = icon("sync")),
        selectInput(ns("filter"), NULL, c("All" = "", "Daylight" = "rgb", "Thermal" = "thermal"), width = "200px"),
        plotOutput(ns("grid"), height = 520))))
  )
}

ai_synthetic_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    job <- reactiveVal(NULL); st <- job_watcher(job, 1000)
    root <- reactive({ req(nzchar(input$target %||% "")); file.path(ai_dir("datasets"), gsub("[^A-Za-z0-9_-]", "_", input$target)) })
    output$isaac_cmd <- renderText(isaac_run_command("isaac_scene.json", "isaac_out", input$isaac_frames %||% 2000))
    output$isaac_scene <- downloadHandler(filename = function() sprintf("isaac_scene_%s.json", am$hub$site$id),
      content = function(f) writeLines(jsonlite::toJSON(isaac_scene_config(am$hub$site, objects = list(multirotor = 3, fixed_wing = 1, hybrid_vtol = 1, bird = 3,
                                                                                         payload_share = input$payload %||% 0.3),
                                                        range_m = input$dist %||% c(20, 300)), auto_unbox = TRUE, pretty = TRUE, digits = NA), f))
    output$isaac_script <- downloadHandler(filename = function() "aeraguard_isaac_scene.py", content = function(f) file.copy(ISAAC_SCRIPT, f, overwrite = TRUE))
    isaac_msg <- reactiveVal(NULL)
    observeEvent(input$isaac_fake, {
      out <- lab_dir("isaac_simulated")
      lab_run_async(c("isaac-sim-output", "--out", shQuote(out), "--frames", 24), cfg = am$cfg, timeout = 180, message = "Writing Isaac-format files", done = function(r) {
        if (isTRUE(r$ok)) { updateTextInput(session, "isaac_src", value = out)
          isaac_msg(hw_note(text = sprintf("%d frames written in Isaac Sim's file format to %s (folder filled in above). Press Import to try the path.", r$frames, out),
                            replace_with = "a real Isaac Sim render before results are reported.")) }
        else isaac_msg(data_note(r$error %||% "Failed", warn = TRUE)) }) })
    observeEvent(input$isaac_import, {
      src <- trimws(input$isaac_src %||% "")
      if (!dir.exists(src)) { isaac_msg(data_note("That folder does not exist on this computer.", warn = TRUE)); return() }
      py_run_async(c("import-isaac", "--src", shQuote(src), "--out", shQuote(root()), "--prefix", gsub("[^A-Za-z0-9]", "", am$hub$site$id)), cfg = am$cfg,
                   timeout = 1800, message = "Importing Isaac Sim frames", done = function(r) {
        isaac_msg(if (isTRUE(r$ok)) data_note(sprintf("%d Isaac Sim frames imported (%d boxes dropped as hidden or too small). Build the splits in Datasets.", r$made, r$boxes_dropped))
                  else data_note(r$error %||% "Failed", warn = TRUE))
        audit_log("ai_import_isaac", basename(src), ok = isTRUE(r$ok)) })
    })
    output$isaac_status <- renderUI(isaac_msg())
    observeEvent(input$go, {
      if (length(input$modalities) == 0 || length(input$lightings) == 0 || length(input$airframes) == 0) { showNotification("Pick at least one camera, lighting and airframe", type = "warning"); return() }
      prog <- file.path(ai_dir("logs"), paste0("synth_", as.integer(Sys.time()), ".json"))
      args <- c("synth", "--out", shQuote(root()), "--n", input$n, "--seed", input$seed, "--width", input$w, "--height", input$h,
                "--modalities", paste(input$modalities, collapse = ","), "--lightings", paste(input$lightings, collapse = ","),
                "--airframes", paste(input$airframes, collapse = ","), "--positions", paste(input$positions, collapse = ","),
                "--dist-min", input$dist[1], "--dist-max", input$dist[2], "--elev-min", input$elev[1], "--elev-max", input$elev[2],
                "--bird-share", input$birds, "--payload-share", input$payload %||% 0.3, "--progress", shQuote(prog))
      r <- ai_start_job("synth", args, am$cfg, label = "Synthetic data", progress_file = prog)
      if (!isTRUE(r$ok)) showNotification(r$error, type = "error") else job(r$job)
    })
    output$status <- renderUI(job_status_ui(st(), "Generation"))
    output$grid <- renderPlot({
      input$refresh; s <- st(); m <- ai_manifest(root()); req(nrow(m) > 0)
      if (nzchar(input$filter)) m <- m[m$modality == input$filter, ]
      m <- m[m$source == "synthetic", ]; req(nrow(m) > 0)
      set.seed(nrow(m)); pick <- m[sample.int(nrow(m), min(12, nrow(m))), ]
      op <- par(mfrow = c(3, 4), mar = c(0.2, 0.2, 1.6, 0.2)); on.exit(par(op))
      for (i in seq_len(nrow(pick))) {
        r <- pick[i, ]; f <- file.path(root(), r$image)
        img <- jpeg::readJPEG(f); h <- dim(img)[1]; w <- dim(img)[2]
        plot(NA, xlim = c(0, w), ylim = c(h, 0), asp = 1, axes = FALSE, xlab = "", ylab = "",
             main = sprintf("%s %s, %s m, el %s", r$modality, r$lighting, round(as.numeric(r$distance_m)), round(as.numeric(r$elevation_deg))), cex.main = 0.8)
        rasterImage(img, 0, h, w, 0)
        b <- read_labels(root(), r$id, w, h)
        if (nrow(b)) rect(b$x0, b$y1, b$x1, b$y0, border = AI_CLASS_COLOURS[ai_dataset_classes(root())[b$cls + 1]], lwd = 1.5)
      }
    })
  })
}
