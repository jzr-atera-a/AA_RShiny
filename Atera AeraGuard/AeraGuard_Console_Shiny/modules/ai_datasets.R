# modules/ai_datasets.R -- AI · Detector > Datasets
# Open drone datasets (daylight, thermal, multi-sensor) and their licences;
# importers (Anti-UAV RGB-T, any YOLO folder, video frames); the local
# datasets with their mix of modality, lighting and source; train/val/test
# splits stratified by modality and lighting.

ai_datasets_ui <- function(id) {
  ns <- NS(id)
  tagList(
    section_box("Open datasets", icon_name = "database", DTOutput(ns("public")), uiOutput(ns("public_detail"))),
    fluidRow(
      column(5, section_box("Import", icon_name = "file-import",
        textInput(ns("target"), "Dataset name (folder under data/ai/datasets)", "aeraguard_main"),
        radioButtons(ns("kind"), "Source", c("Anti-UAV folder" = "antiuav", "YOLO folder" = "yolo", "Video frames" = "frames")),
        textInput(ns("src"), "Folder or video path on this PC", width = "100%"),
        fluidRow(column(6, selectInput(ns("modality"), "Modality", c("rgb", "thermal"))), column(6, selectInput(ns("lighting"), "Lighting", c("day", "overcast", "dusk", "backlit", "night")))),
        conditionalPanel(sprintf("input['%s'] == 'yolo'", ns("kind")), textInput(ns("class_map"), "Class map (source:ours; ours: 0 multirotor, 1 fixed-wing, 2 hybrid VTOL, 3 bird, 4 payload)", "0:0"), textInput(ns("prefix"), "Source name", "ext")),
        conditionalPanel(sprintf("input['%s'] == 'antiuav'", ns("kind")), numericInput(ns("step"), "Take every n-th frame", 25, min = 1)),
        conditionalPanel(sprintf("input['%s'] == 'frames'", ns("kind")), numericInput(ns("every"), "One frame every (s)", 1, min = 0.1, step = 0.1)),
        actionButton(ns("import"), "Import", class = "btn-primary", icon = icon("download")), uiOutput(ns("import_status")))),
      column(7, section_box("Local datasets", icon_name = "folder-open",
        selectInput(ns("ds"), "Dataset", NULL, width = "100%"), uiOutput(ns("summary")),
        fluidRow(column(6, plotlyOutput(ns("mix"), height = 240)), column(6, plotlyOutput(ns("mix2"), height = 240))),
        fluidRow(column(4, numericInput(ns("val"), "Validation share", 0.15, 0.05, 0.4, 0.05)), column(4, numericInput(ns("test"), "Test share", 0.15, 0.05, 0.4, 0.05)),
                 column(4, br(), actionButton(ns("build"), "Build splits", icon = icon("random")))), uiOutput(ns("build_out")))))
  )
}

ai_datasets_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    refresh <- reactiveVal(0)
    observe({ refresh(); updateSelectInput(session, "ds", choices = dataset_choices(), selected = isolate(input$ds)) })
    pub <- public_datasets()
    output$public <- renderDT(datatable(data.frame(Dataset = vapply(pub, `[[`, "", "name"), Modality = vapply(pub, `[[`, "", "modality"),
      Licence = vapply(pub, `[[`, "", "licence")), rownames = FALSE, selection = "single", options = list(dom = "t")))
    output$public_detail <- renderUI({
      i <- input$public_rows_selected; if (length(i) == 0) return(data_note("Select a dataset for what it holds, how close it is to our sensors and how to import it."))
      d <- pub[[i]]
      kv_table(list(Content = d$content, `Close to our kit` = d$closest_to_ours, Import = d$import, Link = tags$a(href = d$url, target = "_blank", d$url)))
    })
    job <- reactiveVal(NULL); st <- job_watcher(job)
    observeEvent(input$import, {
      root <- file.path(ai_dir("datasets"), gsub("[^A-Za-z0-9_-]", "_", input$target))
      if (!nzchar(input$src) || !file.exists(input$src)) { showNotification("Folder or file not found on this PC", type = "error"); return() }
      args <- switch(input$kind,
        antiuav = c("import-antiuav", "--src", shQuote(input$src), "--out", shQuote(root), "--step", input$step, "--lighting", input$lighting),
        yolo = c("import-yolo", "--src", shQuote(input$src), "--out", shQuote(root), "--prefix", input$prefix, "--modality", input$modality, "--lighting", input$lighting, "--class-map", input$class_map),
        frames = c("frames", "--video", shQuote(input$src), "--out", shQuote(root), "--every-s", input$every, "--modality", input$modality, "--lighting", input$lighting))
      r <- ai_start_job("import", args, am$cfg, label = "Import")
      if (!isTRUE(r$ok)) showNotification(r$error, type = "error") else job(r$job)
    })
    output$import_status <- renderUI({ s <- st(); if (!is.null(s) && s$state != "running") isolate(refresh(refresh() + 1)); job_status_ui(s, "Import") })
    summ <- reactive({ refresh(); req(nzchar(input$ds %||% "")); ai_dataset_summary(input$ds) })
    output$summary <- renderUI({
      s <- summ(); if (s$images == 0) return(data_note("Empty dataset."))
      tagList(if (isTRUE(s$legacy)) tagList(data_note("Pre-1.8.0 classes (drone, bird). Migrate to label airframes and payloads: drone becomes multirotor; relabel fixed-wing and hybrid drones by hand.", warn = TRUE),
                                         actionButton(session$ns("migrate"), "Migrate to the 1.8.0 classes", icon = icon("exchange-alt"))),
      kpi_row(kpi_card("Images", s$images, sprintf("%d labelled", s$labelled), "images"),
              kpi_card("Drone images", s$drone, sprintf("multirotor %d, fixed-wing %d, hybrid %d", s$multirotor %||% 0, s$fixed_wing %||% 0, s$hybrid_vtol %||% 0), "paper-plane"),
              kpi_card("With payload", s$payload %||% 0, "visible package", "box"),
              kpi_card("Bird images", s$bird, "hard negatives", "dove"), kpi_card("Splits", if (s$has_yaml) "Built" else "Not built",
              paste(names(s$by_split), s$by_split, collapse = ", "), "random", if (s$has_yaml) "ok" else "warn")))
    })
    bar <- function(t, title) plot_ly(x = names(t), y = as.numeric(t), type = "bar", marker = list(color = TONES$m3)) |>
      layout(title = list(text = title, font = list(size = 13)), yaxis = list(title = ""), xaxis = list(title = ""), margin = list(t = 30))
    output$mix <- renderPlotly({ s <- summ(); req(s$images > 0); bar(s$by_lighting, "By lighting") })
    output$mix2 <- renderPlotly({ s <- summ(); req(s$images > 0); m <- ai_manifest(input$ds); bar(table(paste(m$modality, sub(":.*$", "", m$source))), "By modality and source") })
    build_msg <- reactiveVal(NULL)
    output$build_out <- renderUI(build_msg())
    observeEvent(input$migrate, {
      py_run_async(c("migrate-classes", "--root", shQuote(input$ds)), cfg = am$cfg, message = "Migrating the labels", done = function(r) {
        if (isTRUE(r$ok)) { showNotification(sprintf("%d label files migrated. %s", r$migrated, r$note %||% ""), duration = 10); refresh(refresh() + 1) }
        else showNotification(r$error %||% "Failed", type = "error", duration = 15) })
    })
    observeEvent(input$build, {
      req(nzchar(input$ds %||% ""))
      py_run_async(c("build", "--root", shQuote(input$ds), "--val", input$val, "--test", input$test), cfg = am$cfg, message = "Building the splits", done = function(r) {
        build_msg(if (isTRUE(r$ok)) data_note(sprintf("Splits built: %d train, %d validation, %d test, across %d modality x lighting groups.",
          r$counts$train, r$counts$val, r$counts$test, r$conditions)) else data_note(r$error %||% "Failed", warn = TRUE))
        refresh(refresh() + 1) })
    })
  })
}
