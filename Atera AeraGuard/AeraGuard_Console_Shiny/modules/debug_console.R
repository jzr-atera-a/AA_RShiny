# modules/debug_console.R
# Debug Console (Atera AV Suite 6.1 / Ops Hub: Debug Console + Session Logs + Diagnostics zip).

debug_console_ui <- function(id) {
  ns <- NS(id)
  fluidRow(
    column(9,
      div(class = "suite-log-bar",
          checkboxGroupInput(ns("levels"), NULL, c("INFO", "WARN", "ERROR"), c("INFO", "WARN", "ERROR"), inline = TRUE),
          textInput(ns("filter"), NULL, placeholder = "Filter", width = "220px"),
          uiOutput(ns("counts"), inline = TRUE)),
      tags$pre(class = "suite-log", uiOutput(ns("log")))),
    column(3,
      box(title = "Session log files", width = NULL, status = "primary", solidHeader = TRUE,
          numericInput(ns("keep"), "Keep the newest runs", value = 8, min = 2, max = 20),
          uiOutput(ns("files")),
          downloadButton(ns("current"), "This run's log", class = "btn-sm")),
      box(title = "Diagnostics", width = NULL, status = "primary", solidHeader = TRUE,
          p(class = "suite-note", "Logs, settings with secrets removed, connection states, counts and the audit trail, in one zip."),
          downloadButton(ns("diag"), "Diagnostics zip", class = "btn-primary"))))
}

debug_console_server <- function(id, api_manager = NULL) {
  moduleServer(id, function(input, output, session) {
    updateNumericInput(session, "keep", value = log_keep())
    observeEvent(input$keep, if (!is.na(input$keep)) log_set_keep(input$keep), ignoreInit = TRUE)
    tick <- reactive({ invalidateLater(2000); length(log_lines()) + sum(log_counts()) })

    output$counts <- renderUI({
      tick(); n <- log_counts()
      tagList(status_pill(sprintf("%d error(s)", n[["ERROR"]]), if (n[["ERROR"]] > 0) "error" else "idle"),
              status_pill(sprintf("%d warning(s)", n[["WARN"]]), if (n[["WARN"]] > 0) "warn" else "idle"))
    })
    output$log <- renderUI({
      tick()
      l <- rev(log_lines())
      l <- l[grepl(paste0("\\[(", paste(input$levels %||% "NONE", collapse = "|"), ")\\]"), l)]
      if (nzchar(input$filter %||% "")) l <- l[grepl(input$filter, l, fixed = TRUE, ignore.case = FALSE)]
      if (!length(l)) return("Nothing logged.")
      lapply(utils::head(l, 800), function(x) tags$div(class = if (grepl("[ERROR]", x, fixed = TRUE)) "lv-e" else if (grepl("[WARN]", x, fixed = TRUE)) "lv-w" else "lv-i", x))
    })
    output$files <- renderUI({
      tick()
      f <- log_files()
      tags$ul(class = "suite-files", lapply(utils::head(f, 20), function(x)
        tags$li(if (identical(x, log_current_file())) tags$b(basename(x), " (this run)") else basename(x),
                sprintf(" %.1f KB", file.info(x)$size / 1024))))
    })
    output$current <- downloadHandler(filename = function() basename(log_current_file() %||% "session.txt"),
                                      content = function(file) file.copy(log_current_file(), file))
    output$diag <- downloadHandler(
      filename = function() format(Sys.time(), "aeraguard_console_diagnostics_%Y-%m-%d_%H-%M-%S.zip"),
      content = function(file) {
        d <- file.path(tempdir(), paste0("diag_", as.integer(Sys.time())))
        dir.create(d)
        cfg <- isolate(api_manager$cfg)
        strip <- function(x) if (is.character(x) && grepl("^https?://", x)) sub("^(https?://[^/]+).*", "\\1", x) else x
        safe_cfg <- rapply(cfg, strip, how = "replace")
        scrub <- function(x) { for (k in names(x)) { if (is.list(x[[k]])) x[[k]] <- scrub(x[[k]]) else if (grepl("key|token|secret|password|users|sha256", k, ignore.case = TRUE)) x[[k]] <- "(removed)" }; x }
        safe_cfg <- scrub(safe_cfg); safe_cfg$auth$users <- "(removed)"
        info <- list(app_version = APP_VERSION, created_at = format(Sys.time()), r = R.version.string,
                     platform = R.version$platform, settings = safe_cfg,
                     hub = list(mode = HUB$mode, link = HUB$link, level = HUB$level, site = HUB$site$id %||% "", alerts = nrow(HUB$alerts),
                                unacknowledged = HUB$unacknowledged(), evidence = length(HUB$evidence), chain_ok = verify_received_chain(HUB$evidence)$ok,
                                cert = if (is.null(HUB$cert)) NULL else HUB$cert[c("ok", "detail", "days_left")]),
                     optional_packages = as.list(optional_available),
                     connections = lapply(isolate(api_manager$conn) %||% list(), function(r) list(status = r$status, detail = r$detail, at = format(r$at))),
                     counts = list(datasets = length(ai_datasets()), models = nrow(ai_models()), evaluations = nrow(ai_evaluations()),
                                   upload_last = upload_state()$last, upload_error = upload_state()$last_error),
                     offline_answers_served = cache_served_count())
        jsonlite::write_json(info, file.path(d, "diagnostics.json"), auto_unbox = TRUE, pretty = TRUE, null = "null")
        writeLines(log_lines(), file.path(d, "app_log_this_session.txt"))
        for (f in utils::head(log_files(), 5)) file.copy(f, file.path(d, basename(f)))
        if (file.exists(audit_path())) file.copy(audit_path(), file.path(d, "audit.log"))
        zip::zipr(file, list.files(d, full.names = TRUE))
        app_log("Diagnostics", "zip downloaded")
      })
  })
}
