# modules/API Settings/tables_check.R
# Subtab: Tables Check (API Settings > Debug Console)
# Why a tab shows no data when it should: the keys folder and what is in it, both BigQuery connections, each Knowledge
# table (full name, state, rows), which table each Knowledge tab asks for, the trace of every table decision ([Tables]),
# and the BigQuery lines of the session log. Buttons: load every Knowledge table now; test-read every table (COUNT(*)).

tables_check_ui <- function(id) {
  ns <- NS(id)
  tagList(
    box(title = "Tables Check", status = "primary", solidHeader = TRUE, width = 12,
      p("Use this when a tab shows no data although BigQuery says it is connected. Everything below is read live; nothing is changed by opening it."),
      actionButton(ns("refresh"), "Refresh", icon = icon("rotate")),
      actionButton(ns("load_all"), "Load every Knowledge table now", icon = icon("download"), class = "btn-success"),
      actionButton(ns("test_all"), "Test-read every table (COUNT)", icon = icon("vial"), class = "btn-info"),
      br(), br(), uiOutput(ns("summary"))),
    box(title = "Knowledge tables", status = "info", solidHeader = TRUE, width = 12, DT::DTOutput(ns("groups"))),
    box(title = "Trace of table decisions (newest last)", status = "info", solidHeader = TRUE, width = 12,
      p(class = "text-muted", "Each time a Knowledge tab is opened the app writes here which table it needs and what it did: loading, already loaded, waiting for the connection, the browser's answer, the result or the error."),
      tags$pre(style = "max-height:360px;overflow:auto;font-size:12px;white-space:pre-wrap", textOutput(ns("events")))),
    box(title = "BigQuery lines of this session's log", status = "info", solidHeader = TRUE, width = 12,
      p(class = "text-muted", "Every query the Knowledge tabs ran ([bq_query] with time and rows, or FAILED with the error), connection lines and warnings."),
      tags$pre(style = "max-height:360px;overflow:auto;font-size:12px;white-space:pre-wrap", textOutput(ns("loglines")))),
    box(title = "Tabs without a table entry", status = "warning", solidHeader = TRUE, width = 12, collapsible = TRUE, collapsed = TRUE,
      uiOutput(ns("unmapped"))),
    box(title = "Save this report", status = "success", solidHeader = TRUE, width = 12, text_save_ui(ns("save_report"), "Save report")))
}

tables_check_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    tick <- reactiveVal(0); tests <- reactiveVal(list())
    observeEvent(input$refresh, tick(tick() + 1))
    bns <- function() session$userData$bns
    kapi <- function() bns()$api

    key_info <- function() {
      d <- tryCatch(cred_dir(), error = function(e) "")
      f <- if (nzchar(d) && dir.exists(d)) list.files(d) else character(0)
      list(dir = d, exists = nzchar(d) && dir.exists(d), json = f[grepl("\\.json$", f, ignore.case = TRUE)],
           claude = "ap_claude_1_line.txt" %in% f, openai = "ap_openai_1_line.txt" %in% f, titan = "authenticateT.R" %in% f)
    }

    group_rows <- reactive({
      tick(); b <- bns(); if (!is.null(b)) b$events_tick()
      a <- kapi(); if (is.null(a)) return(data.frame())
      ch <- if (!is.null(b$checks)) shiny::isolate(b$checks()) else list(); ts <- tests()
      gs <- a$bq_group_names()
      data.frame(group = gs, suite = unname(BNS_ENV$APP_BQ_LABELS[gs]),
                 table = vapply(gs, function(g) a[[paste0("bq_full_table_", g)]] %||% "", ""),
                 loaded = ifelse(gs %in% a$bq_groups_loaded, "yes", "no"),
                 state = vapply(gs, function(g) ch[[g]]$status %||% "not asked yet", ""),
                 message = vapply(gs, function(g) ch[[g]]$msg %||% "", ""),
                 test_read = vapply(gs, function(g) ts[[g]] %||% "", ""), stringsAsFactors = FALSE, row.names = NULL)
    })

    observeEvent(input$load_all, {
      a <- kapi(); b <- bns(); req(a)
      if (!isTRUE(a$bq_connected)) return(showNotification("The Knowledge BigQuery connection is not ready.", type = "error"))
      withProgress(message = "Loading every Knowledge table...", {
        for (g in a$bq_group_names()) {
          incProgress(1 / 8, detail = g)
          r <- tryCatch(shiny::isolate(a$bq_open_group(g)), error = function(e) e)
          if (inherits(r, "error")) b$diag("Tables Check: %s FAILED: %s", g, conditionMessage(r))
          else b$diag("Tables Check: %s loaded (%s rows in the list)", g, if (is.na(r$rows)) "?" else r$rows)
        }
      })
      tick(tick() + 1)
    })

    observeEvent(input$test_all, {
      a <- kapi(); req(a); out <- list()
      withProgress(message = "Test-reading every table...", {
        for (g in a$bq_group_names()) {
          incProgress(1 / 8, detail = g); t <- a[[paste0("bq_full_table_", g)]]
          r <- tryCatch(a$bq_query(sprintf("SELECT COUNT(*) AS n FROM `%s`", t)), error = function(e) e)
          out[[g]] <- if (inherits(r, "error")) paste("FAILED:", conditionMessage(r)) else paste(format(as.numeric(r$n[1]), big.mark = ","), "rows")
          if (!is.null(bns())) bns()$diag("test read %s: %s", t, out[[g]])
        }
      })
      tests(out)
    })

    output$summary <- renderUI({
      tick(); k <- key_info(); a <- kapi(); b <- bns()
      ok <- function(x) if (isTRUE(x)) tags$span(style = "color:#2E7D32;font-weight:600", "yes") else tags$span(style = "color:#C62828;font-weight:600", "no")
      sec <- shiny::isolate(session$rootScope()$input$sidebar_menu) %||% "-"
      tags$table(class = "table table-condensed", style = "max-width:900px",
        tags$tr(tags$th("Keys folder"), tags$td(tags$code(k$dir %|g|% "(none)"), " exists: ", ok(k$exists))),
        tags$tr(tags$th("Files found"), tags$td(sprintf("%d .json key(s): %s; Claude key: %s; OpenAI key: %s; Titan: %s", length(k$json), paste(k$json, collapse = ", "),
                                                      if (k$claude) "yes" else "no", if (k$openai) "yes" else "no", if (k$titan) "yes" else "no"))),
        tags$tr(tags$th("BigQuery (business tabs)"), tags$td(ok(api_manager$bq_authenticated), " ", api_manager$bq_project_id %||% "", " / ", api_manager$bq_dataset_id %||% "")),
        tags$tr(tags$th("BigQuery (Knowledge tabs)"), tags$td(if (is.null(a)) "not started" else tagList(ok(a$bq_connected), " ", a$bq_project_id, " / ", a$bq_dataset_id,
                                                         " - key: ", tags$code(basename(a$bq_key_path %||% "-"))))),
        tags$tr(tags$th("Knowledge tables loaded"), tags$td(if (is.null(a)) "-" else paste(a$bq_groups_loaded, collapse = ", ") %|g|% "none yet")),
        tags$tr(tags$th("Screen (browser)"), tags$td(sprintf("section %s, tab %s", b$visible$sec %||% "-", b$visible$leaf %||% "-"))),
        tags$tr(tags$th("Sidebar input"), tags$td(sec)),
        tags$tr(tags$th("Knowledge sections"), tags$td(sprintf("%d known: %s", length(b$sec_mods), paste(names(b$sec_mods), collapse = ", ")))),
        tags$tr(tags$th("Tabs started"), tags$td(paste(b$built %||% character(0), collapse = ", "))),
        tags$tr(tags$th("Tab map"), tags$td(sprintf("%d Knowledge tabs know their table; %d Knowledge tabs built in this session", length(BNS_TAB_BQ), length(b$built %||% character(0))))),
        tags$tr(tags$th("R packages"), tags$td(paste(sprintf("%s %s", c("shiny", "bigrquery", "gargle", "DT"), vapply(c("shiny", "bigrquery", "gargle", "DT"),
          function(p) tryCatch(as.character(utils::packageVersion(p)), error = function(e) "missing"), "")), collapse = ", "), "; ", R.version.string)))
    })

    output$groups <- DT::renderDT(DT::datatable(group_rows(), rownames = FALSE, options = list(dom = "t", pageLength = 20, scrollX = TRUE)) |>
      DT::formatStyle("loaded", color = DT::styleEqual(c("yes", "no"), c("#2E7D32", "#C62828"))))

    events_text <- reactive({ tick(); b <- bns(); if (is.null(b)) return("(the Knowledge Suite has not started in this session)"); b$events_tick()
      if (length(b$events)) paste(b$events, collapse = "\n") else "(nothing yet: open a Knowledge tab, e.g. Knowledge & Library > Book Summaries > Visualise)" })
    output$events <- renderText(events_text())

    log_text <- reactive({
      tick(); b <- bns(); if (!is.null(b)) b$events_tick()
      f <- tryCatch({ session_log_sync(); session_log_env$path }, error = function(e) NULL)
      if (is.null(f) || !file.exists(f)) return("(no session log file)")
      l <- readLines(f, warn = FALSE, encoding = "UTF-8")
      hit <- grepl("bq_query|BigQuery|\\[Tables\\]|Query failed|failed to load|Knowledge|\\[Keys\\]", l, useBytes = TRUE)
      paste(utils::tail(l[hit], 150), collapse = "\n") %|g|% "(no BigQuery lines yet)"
    })
    output$loglines <- renderText(log_text())

    output$unmapped <- renderUI({
      tick(); st <- BNS_ENV$APP_BQ_STATIC
      miss <- setdiff(BNS_MODULES[!grepl(st, BNS_MODULES)], names(BNS_TAB_BQ))
      tagList(p("Knowledge tabs that are not static text but have no table entry. They now fall back to their section's table; listed so the map can be completed."),
              if (length(miss)) tags$code(paste(miss, collapse = ", ")) else p("None."))
    })

    text_save_server("save_report", tab_id = id, spec = function() {
      k <- key_info(); a <- kapi()
      list(title = "Tables Check", subtitle = format(Sys.time(), "%Y-%m-%d %H:%M"),
           text = paste0("Keys folder: ", k$dir, " (exists: ", k$exists, ")\nKey files: ", paste(k$json, collapse = ", "),
                         "\nKnowledge BigQuery connected: ", isTRUE(a$bq_connected), "\nLoaded: ", paste(a$bq_groups_loaded, collapse = ", "),
                         "\n\n## Trace\n\n", events_text(), "\n\n## Session log (BigQuery lines)\n\n", log_text()),
           data = group_rows())
    })
  })
}
