# modules/API Settings/bq_backup.R
# Subtab: Database Stats & Backup (API Settings > Google Data & Drive) - same as the Android app's tab.
# Statistics of the BigQuery datasets the app reads and writes (one fast catalogue query per dataset, see
# R/utils_bq_backup.R), and a backup zip of their tables for a local PostgreSQL or MySQL: CSV + load scripts and/or SQL
# dumps, chosen with the check boxes.

bq_backup_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Database Statistics", status = "primary", solidHeader = TRUE, width = 12,
        p("One catalogue query per dataset (", tags$code("__TABLES__"), "): no table data is read, so it takes a few seconds and costs nothing."),
        fluidRow(
          column(4, textInput(ns("project"), "Project", value = "atera-2", width = "100%")),
          column(8, checkboxGroupInput(ns("datasets"), "Datasets", choiceNames = unname(sprintf("%s - %s", names(BQB_DATASETS), BQB_DATASETS)),
                                       choiceValues = names(BQB_DATASETS), selected = names(BQB_DATASETS)))),
        textInput(ns("extra"), "Other datasets (optional, comma separated)", width = "100%"),
        actionButton(ns("stats"), "Get statistics", icon = icon("chart-column"), class = "btn-success"),
        text_save_ui(ns("save_stats_csv"), "Save"),
        br(), br(),
        uiOutput(ns("stats_status")),
        tableOutput(ns("ds_table")),
        DT::DTOutput(ns("tb_table")))
    ),
    fluidRow(
      box(title = "Backup for PostgreSQL / MySQL", status = "warning", solidHeader = TRUE, width = 12,
        p("Get the statistics first, then choose the tables and the formats. Every format comes in one zip, with a README explaining how to load it."),
        checkboxGroupInput(ns("formats"), "Formats", choiceNames = unname(BQB_FORMATS), choiceValues = names(BQB_FORMATS), selected = names(BQB_FORMATS)),
        selectizeInput(ns("tables"), "Tables", choices = NULL, multiple = TRUE, width = "100%",
                       options = list(plugins = list("remove_button"), placeholder = "Get the statistics to list the tables")),
        actionButton(ns("all"), "Select all tables", icon = icon("check-double"), class = "btn-sm"),
        actionButton(ns("none"), "Clear", icon = icon("xmark"), class = "btn-sm"),
        uiOutput(ns("estimate")),
        downloadButton(ns("backup"), "Download backup (zip)", class = "btn-warning"),
        uiOutput(ns("last_backup")))
    )
  )
}

bq_backup_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    stats <- reactiveVal(NULL); last <- reactiveVal(NULL)
    p0 <- isolate(api_manager$bq_project_id); if (!is.null(p0) && nzchar(p0)) updateTextInput(session, "project", value = p0)

    datasets <- reactive({
      x <- c(input$datasets, trimws(strsplit(input$extra %||% "", ",")[[1]]))
      unique(x[nzchar(x) & grepl("^[A-Za-z0-9_]+$", x)])
    })
    ensure_auth <- function() {
      if (isTRUE(api_manager$bq_authenticated)) return(TRUE)
      lc <- tryCatch(cred_local(project = api_manager$bq_project_id), error = function(e) NULL)
      if (!is.null(lc$json_path) && !is.na(lc$json_path)) tryCatch({ api_manager$authenticate_bigquery(json_path = lc$json_path); TRUE }, error = function(e) FALSE) else FALSE
    }

    observeEvent(input$stats, {
      p <- trimws(input$project); ds <- datasets()
      if (!grepl("^[A-Za-z0-9_-]+$", p) || !length(ds)) return(showNotification("Enter the project and choose at least one dataset.", type = "error"))
      if (!ensure_auth()) return(showNotification("BigQuery is not connected: API Settings > Google Data & Drive > BigQuery.", type = "error"))
      s <- withProgress(message = "Reading the table catalogue...", value = 0, {
        i <- 0; bqb_stats(p, ds, progress = function(d) { i <<- i + 1; incProgress(1 / length(ds), detail = d) }) })
      s$project <- p; stats(s)
      tb <- s$tables
      choices <- if (is.null(tb)) character(0) else { b <- tb[tb$type == "table", ]; setNames(paste(b$dataset, b$table, sep = "."), sprintf("%s.%s  (%s rows, %s)", b$dataset, b$table, av_n(b$rows), vapply(b$size_bytes, bqb_size, ""))) }
      updateSelectizeInput(session, "tables", choices = choices, selected = choices, server = FALSE)
    })
    observeEvent(input$all, { s <- stats(); req(s$tables); b <- s$tables[s$tables$type == "table", ]; updateSelectizeInput(session, "tables", selected = paste(b$dataset, b$table, sep = ".")) })
    observeEvent(input$none, updateSelectizeInput(session, "tables", selected = character(0)))

    output$stats_status <- renderUI({
      s <- stats(); if (is.null(s)) return(p(class = "text-muted", "No statistics yet."))
      tagList(av_status(if (length(s$errors)) "warn" else "ok", sprintf("Read at %s in %.1f s (project %s).", s$at, s$seconds, s$project),
                        if (length(s$errors)) paste0("\n", paste(sprintf("%s: %s", names(s$errors), s$errors), collapse = "\n")) else ""))
    })
    output$ds_table <- renderTable({
      s <- stats(); req(s$datasets); d <- s$datasets
      data.frame(Dataset = d$dataset, Tables = d$tables, Rows = av_n(d$rows), Size = vapply(d$size_bytes, bqb_size, ""), `Last change` = d$last_modified,
                 `Query (s)` = d$query_seconds, check.names = FALSE)
    }, striped = TRUE, bordered = TRUE)
    output$tb_table <- DT::renderDT({
      s <- stats(); shiny::validate(shiny::need(!is.null(s$tables), ""))
      t <- s$tables
      DT::datatable(data.frame(Dataset = t$dataset, Table = t$table, Type = t$type, Rows = t$rows, Size = vapply(t$size_bytes, bqb_size, ""),
                               Created = t$created, `Last modified` = t$last_modified, check.names = FALSE),
                    rownames = FALSE, options = list(pageLength = 15, scrollX = TRUE, order = list(list(4, "desc"))))
    })
    text_save_server("save_stats_csv", tab_id = id, spec = function() list(title = "BigQuery statistics", data = { s <- stats(); if (is.null(s$tables)) NULL else s$tables }), drive = "hub")

    picked <- reactive({
      x <- input$tables %||% character(0); if (!length(x)) return(NULL)
      data.frame(dataset = sub("\\..*$", "", x), table = sub("^[^.]*\\.", "", x), stringsAsFactors = FALSE)
    })
    output$estimate <- renderUI({
      s <- stats(); pk <- picked(); if (is.null(s$tables) || is.null(pk)) return(NULL)
      m <- merge(pk, s$tables, by = c("dataset", "table"))
      p(class = "text-muted", sprintf("%d table(s), %s rows, %s in BigQuery. Large tables take a while: the data is read page by page (free, no query cost).",
                                      nrow(m), av_n(sum(m$rows, na.rm = TRUE)), bqb_size(sum(m$size_bytes, na.rm = TRUE))))
    })
    output$backup <- downloadHandler(
      filename = function() sprintf("bigquery_backup_%s.zip", format(Sys.time(), "%Y%m%d_%H%M")),
      content = function(file) {
        s <- stats(); pk <- picked(); fm <- input$formats
        if (is.null(s) || is.null(pk) || !length(fm)) { showNotification("Get the statistics, then choose at least one table and one format.", type = "error"); stop("nothing chosen") }
        sm <- withProgress(message = "Backing up tables...", value = 0,
          bqb_backup_zip(s$project, pk, fm, file, progress = function(k, n, d, t) setProgress(k / n, detail = sprintf("%d/%d %s.%s", k, n, d, t))))
        last(list(at = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), sm = sm))
      }, contentType = "application/zip")
    output$last_backup <- renderUI({
      l <- last(); if (is.null(l)) return(NULL)
      bad <- l$sm[l$sm$result != "OK", ]
      av_status(if (nrow(bad)) "warn" else "ok", sprintf("Backup made %s: %d table(s), %s row(s).", l$at, sum(l$sm$result == "OK"), av_n(sum(l$sm$rows, na.rm = TRUE))),
                if (nrow(bad)) paste0("\nNot included: ", paste(sprintf("%s.%s (%s)", bad$dataset, bad$table, bad$result), collapse = "; ")) else "")
    })
  })
}
