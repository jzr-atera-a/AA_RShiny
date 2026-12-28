# modules/API Settings/session_logs.R
# Subtab: Session Logs (API Settings > Debug Console) - same as the Android app's tab: one .txt file per run of the app
# with every console line, message, warning and error by time (R/session_log.R writes them). View a file, download one
# or all (zip), and choose how many files are kept (2-20, default 8; older ones are deleted automatically).

session_logs_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Session log files", status = "primary", solidHeader = TRUE, width = 12,
        p("Every run of the app writes one .txt file with all messages, errors and outputs, by time."),
        uiOutput(ns("folder")),
        sliderInput(ns("keep"), "Keep the newest N files:", min = 2, max = 20, value = session_log_keep(), step = 1, width = "100%"),
        p(class = "text-muted", "Older files are deleted automatically (now and at every start). The current run's file is never deleted."),
        actionButton(ns("refresh"), "Refresh", icon = icon("rotate")),
        downloadButton(ns("dl_all"), "Download all (zip)", class = "btn-success"),
        downloadButton(ns("dl_diag"), "Diagnostics (zip)", class = "btn-info", title = "The 3 newest logs + the app details (version, R, connections; no keys), to send when something goes wrong")
      )
    ),
    fluidRow(
      box(title = "Sessions", status = "primary", solidHeader = TRUE, width = 12,
        uiOutput(ns("list")),
        selectInput(ns("pick"), "File:", choices = NULL, width = "100%"),
        downloadButton(ns("dl_one"), "Download this file", class = "btn-primary"),
        br(), br(),
        tags$pre(style = "max-height:460px; overflow:auto; font-size:11.5px; white-space:pre-wrap; background:#f8fafa; border:1px solid #cfdede; border-radius:6px; padding:8px;",
                 textOutput(ns("view")))
      )
    )
  )
}

session_logs_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    tick <- reactiveVal(0)
    files <- reactive({ tick(); invalidateLater(10000); session_log_sync(); session_log_files() })
    label <- function(f) {
      n <- sub("^session_", "", sub("\\.txt$", "", basename(f)))
      p <- strsplit(n, "_")[[1]]
      l <- if (length(p) == 2) paste(p[1], gsub("-", ":", p[2])) else n
      if (identical(f, session_log_env$path)) paste(l, "(this session)") else l
    }

    output$folder <- renderUI(p(tags$b("Folder: "), tags$code(session_log_dir())))

    observeEvent(input$refresh, tick(tick() + 1))
    observeEvent(input$keep, {
      if (identical(as.integer(input$keep), session_log_keep()) ) return()
      n <- session_log_set_keep(input$keep)
      if (n > 0) showNotification(sprintf("Deleted %d older session file(s); keeping the newest %d.", n, as.integer(input$keep)), type = "message")
      tick(tick() + 1)
    }, ignoreInit = TRUE)

    observe({
      f <- files()
      sel <- isolate(input$pick)
      updateSelectInput(session, "pick", choices = setNames(f, vapply(f, label, "")),
                        selected = if (!is.null(sel) && sel %in% f) sel else if (length(f)) f[1] else NULL)
    })

    output$list <- renderUI({
      f <- files()
      if (!length(f)) return(p(class = "text-muted", "No session files yet."))
      tags$ul(style = "padding-left:18px;", lapply(f, function(x)
        tags$li(label(x), tags$span(class = "text-muted", sprintf("  -  %.1f KB", file.size(x) / 1024)))))
    })

    output$view <- renderText({
      tick(); f <- input$pick
      req(f, file.exists(f))
      paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    })

    output$dl_one <- downloadHandler(
      filename = function() basename(input$pick %||% "session.txt"),
      content = function(file) { session_log_sync(); file.copy(input$pick, file, overwrite = TRUE) },
      contentType = "text/plain")

    output$dl_all <- downloadHandler(
      filename = function() sprintf("AteraHub_session_logs_%s.zip", format(Sys.time(), "%Y-%m-%d")),
      content = function(file) {
        session_log_sync()
        f <- session_log_files()
        zip::zipr(file, f)
      },
      contentType = "application/zip")

    # same as the Android app's "Send diagnostics": the newest 3 logs + about.txt (no keys) in one zip
    output$dl_diag <- downloadHandler(
      filename = function() sprintf("AteraHub_diagnostics_%s.zip", format(Sys.time(), "%Y-%m-%d_%H%M")),
      content = function(file) {
        session_log_sync()
        d <- tempfile("diag_"); dir.create(d)
        f <- head(session_log_files(), 3); file.copy(f, d)
        writeLines(c(sprintf("Atera Hub %s (R Shiny)", if (exists("APP_VERSION")) APP_VERSION else "?"), paste("made", format(Sys.time())),
                     paste("R:", R.version.string), paste("OS:", utils::sessionInfo()$running %||% Sys.info()[["sysname"]]),
                     paste("app folder:", getwd()), paste("save folder:", tryCatch(std_save_folder(TRUE), error = function(e) "?")),
                     paste("BigQuery:", if (isTRUE(api_manager$bq_authenticated)) api_manager$bq_project_id else "not connected"),
                     paste("Claude:", if (isTRUE(api_manager$claude_authenticated)) "connected" else "not connected"),
                     paste("packages:", paste(sprintf("%s %s", c("shiny", "bigrquery", "httr2", "magick"), vapply(c("shiny", "bigrquery", "httr2", "magick"),
                       function(p) tryCatch(as.character(utils::packageVersion(p)), error = function(e) "-"), "")), collapse = ", "))), file.path(d, "about.txt"))
        zip::zipr(file, list.files(d, full.names = TRUE))
        cat("[Session Logs] diagnostics zip made\n")
      },
      contentType = "application/zip")
  })
}
