# modules/hub_tools.R - two API Settings tabs taken from the Atera Operations Hub (R app 1.4.18, 20 Dec 2026)
#   * Database Stats & Backup: one catalogue query per dataset (__TABLES__, no data scanned) and a backup zip for a local
#     PostgreSQL / MySQL (CSV + load scripts, SQL dumps). Helpers in R/utils_bq_backup.R.
#   * Tables Check: the keys folder, the BigQuery connection, every trading_ and cc_ table (in BigQuery? read in this run?
#     shown from the offline copy?), records waiting to be sent, a test read (COUNT) of every table, and the offline copies.

hub_n <- function(x) formatC(suppressWarnings(as.numeric(x)), format = "d", big.mark = ",")
hub_status <- function(kind, title, detail = "") {
  col <- switch(kind, ok = "#27AE60", warn = "#E67E22", err = "#C0392B", "#2C3E50")
  tags$div(style = sprintf("border-left:5px solid %s; background:#f8fafb; padding:8px 12px; margin:6px 0; white-space:pre-wrap; font-size:12.5px;", col),
           tags$b(title), detail)
}

# ---------------------------------------------------------------- Database Stats & Backup
db_backup_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(box(title = "Database Statistics", status = "primary", solidHeader = TRUE, width = 12,
      p("One catalogue query per dataset (", tags$code("__TABLES__"), "): no table data is read, so it takes a few seconds and costs nothing."),
      fluidRow(column(4, textInput(ns("project"), "Project", value = "atera-2", width = "100%")),
               column(8, textInput(ns("datasets"), "Datasets (comma separated)", value = "business_strategy", width = "100%"))),
      actionButton(ns("stats"), "Get statistics", icon = icon("chart-column"), class = "btn-success"),
      br(), br(), uiOutput(ns("stats_status")),
      save_tableOutput(ns("ds_table")),
      save_DTOutput(ns("tb_table")))),
    fluidRow(box(title = "Backup for PostgreSQL / MySQL", status = "warning", solidHeader = TRUE, width = 12,
      p("Get the statistics first, then choose the tables and the formats. Everything comes in one zip, with a README explaining how to load it."),
      checkboxGroupInput(ns("formats"), "Formats", choiceNames = unname(BQB_FORMATS), choiceValues = names(BQB_FORMATS), selected = "csv"),
      selectizeInput(ns("tables"), "Tables", choices = NULL, multiple = TRUE, width = "100%",
                     options = list(plugins = list("remove_button"), placeholder = "Get the statistics to list the tables")),
      actionButton(ns("all"), "Select all tables", icon = icon("check-double"), class = "btn-sm"),
      actionButton(ns("none"), "Clear", icon = icon("xmark"), class = "btn-sm"),
      uiOutput(ns("estimate")),
      downloadButton(ns("backup"), "Download backup (zip)", class = "btn-warning"),
      uiOutput(ns("last_backup"))))
  )
}

db_backup_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    stats <- reactiveVal(NULL); last <- reactiveVal(NULL)
    isolate({ p0 <- api_manager$bq_project_id; d0 <- api_manager$bq_dataset_id
      if (!is.null(p0) && nzchar(p0)) updateTextInput(session, "project", value = p0)
      if (!is.null(d0) && nzchar(d0)) updateTextInput(session, "datasets", value = d0) })
    datasets <- reactive({ x <- trimws(strsplit(input$datasets %||% "", ",")[[1]]); unique(x[nzchar(x) & grepl("^[A-Za-z0-9_]+$", x)]) })

    observeEvent(input$stats, {
      p <- trimws(input$project); ds <- datasets()
      if (!grepl("^[A-Za-z0-9_-]+$", p) || !length(ds)) return(showNotification("Enter the project and at least one dataset.", type = "error"))
      if (!isTRUE(api_manager$bq_authenticated)) return(showNotification("BigQuery is not connected: API Settings > BigQuery.", type = "error"))
      s <- withProgress(message = "Reading the table catalogue...", value = 0,
        bqb_stats(p, ds, progress = function(d) incProgress(1 / length(ds), detail = d)))
      s$project <- p; stats(s)
      tb <- s$tables
      choices <- if (is.null(tb)) character(0) else { b <- tb[tb$type == "table", ]
        setNames(paste(b$dataset, b$table, sep = "."), sprintf("%s.%s  (%s rows, %s)", b$dataset, b$table, hub_n(b$rows), vapply(b$size_bytes, bqb_size, ""))) }
      updateSelectizeInput(session, "tables", choices = choices, selected = choices, server = FALSE)
    })
    observeEvent(input$all, { s <- stats(); req(s$tables); b <- s$tables[s$tables$type == "table", ]; updateSelectizeInput(session, "tables", selected = paste(b$dataset, b$table, sep = ".")) })
    observeEvent(input$none, updateSelectizeInput(session, "tables", selected = character(0)))

    output$stats_status <- renderUI({
      s <- stats(); if (is.null(s)) return(p(class = "text-muted", "No statistics yet."))
      hub_status(if (length(s$errors)) "warn" else "ok", sprintf("Read at %s in %.1f s (project %s).", s$at, s$seconds, s$project),
                 if (length(s$errors)) paste0("\n", paste(sprintf("%s: %s", names(s$errors), s$errors), collapse = "\n")) else "")
    })
    output$ds_table <- save_renderTable({
      s <- stats(); req(s$datasets); d <- s$datasets
      data.frame(Dataset = d$dataset, Tables = d$tables, Rows = hub_n(d$rows), Size = vapply(d$size_bytes, bqb_size, ""), `Last change` = d$last_modified,
                 `Query (s)` = d$query_seconds, check.names = FALSE)
    }, striped = TRUE, bordered = TRUE)
    output$tb_table <- save_renderDT({
      s <- stats(); shiny::validate(shiny::need(!is.null(s$tables), ""))
      t <- s$tables
      DT::datatable(data.frame(Dataset = t$dataset, Table = t$table, Type = t$type, Rows = t$rows, Size = vapply(t$size_bytes, bqb_size, ""),
                               Created = t$created, `Last modified` = t$last_modified, check.names = FALSE),
                    rownames = FALSE, options = list(pageLength = 15, scrollX = TRUE, order = list(list(3, "desc"))))
    })
    picked <- reactive({ x <- input$tables %||% character(0); if (!length(x)) return(NULL)
      data.frame(dataset = sub("\\..*$", "", x), table = sub("^[^.]*\\.", "", x), stringsAsFactors = FALSE) })
    output$estimate <- renderUI({
      s <- stats(); pk <- picked(); if (is.null(s$tables) || is.null(pk)) return(NULL)
      m <- merge(pk, s$tables, by = c("dataset", "table"))
      p(class = "text-muted", sprintf("%d table(s), %s rows, %s in BigQuery. The rows are read page by page with the free tabledata API (no query cost).",
                                      nrow(m), hub_n(sum(m$rows, na.rm = TRUE)), bqb_size(sum(m$size_bytes, na.rm = TRUE))))
    })
    output$backup <- downloadHandler(
      filename = function() sprintf("lat_u3_bigquery_backup_%s.zip", format(Sys.time(), "%Y%m%d_%H%M")),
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
      hub_status(if (nrow(bad)) "warn" else "ok", sprintf("Backup made %s: %d table(s), %s row(s).", l$at, sum(l$sm$result == "OK"), hub_n(sum(l$sm$rows, na.rm = TRUE))),
                 if (nrow(bad)) paste0("\nNot included: ", paste(sprintf("%s.%s (%s)", bad$dataset, bad$table, bad$result), collapse = "; ")) else "")
    })
  })
}

# ---------------------------------------------------------------- Tables Check
# One row per table the app uses: where it lives, whether it is in BigQuery, read in this run, from the offline copy.
hub_tables_frame <- function(api, records_store = NULL, cc_store = NULL) {
  rows <- c(lapply(names(tr_tables), function(n) list(group = "Trading records (IG, Morning Sheets)", key = n, table = tr_tables[[n]]$table)),
            lapply(names(cc_tables), function(n) list(group = "Capital.com records", key = n, table = cc_tables[[n]]$table)))
  off <- hub_offline_tables(); cache <- hub_cache_list()
  data.frame(Group = vapply(rows, `[[`, "", "group"), Table = vapply(rows, `[[`, "", "table"),
             `Full name` = sprintf("%s.%s.%s", api$bq_project_id %||% "?", api$bq_dataset_id %||% "?", vapply(rows, `[[`, "", "table")),
             `Offline copy` = vapply(rows, function(r) { k <- match(r$table, cache$table); if (is.na(k)) "none" else cache$saved[k] }, ""),
             `Shown from offline copy` = vapply(rows, function(r) if (r$table %in% off$table) "YES" else "", ""),
             check.names = FALSE, stringsAsFactors = FALSE)
}

tables_check_ui <- function(id) {
  ns <- NS(id)
  tagList(fluidRow(box(title = "Tables Check", status = "primary", solidHeader = TRUE, width = 12,
    p("Everything the app needs to read and save its records: the keys folder, the BigQuery connection and every table. ",
      "A table that could not be read is shown from its offline copy (the last time it was read), and that is said here and in the Debug Console."),
    uiOutput(ns("conn")),
    actionButton(ns("count"), "Test-read every table (COUNT)", icon = icon("vial"), class = "btn-primary"),
    actionButton(ns("reload"), "Read every table again from BigQuery", icon = icon("rotate"), class = "btn-default"),
    br(), br(),
    save_DTOutput(ns("tables")),
    h4("Records waiting to be sent to BigQuery"), save_tableOutput(ns("pending")),
    h4("Offline copies on this computer"), p(class = "text-muted", textOutput(ns("cache_dir"), inline = TRUE)), save_tableOutput(ns("cache")))))
}

tables_check_server <- function(id, api_manager, records_store, cc_store) {
  moduleServer(id, function(input, output, session) {
    counts <- reactiveVal(NULL); tick <- reactiveVal(0)
    output$conn <- renderUI({ tick()
      kd <- tryCatch(tr_cred_dir(), error = function(e) NA)
      tagList(
        hub_status(if (!is.na(kd) && dir.exists(kd)) "ok" else "warn", "Keys folder: ", if (is.na(kd)) "not set" else kd),
        hub_status(if (isTRUE(api_manager$bq_authenticated)) "ok" else "err", "BigQuery: ",
                   if (isTRUE(api_manager$bq_authenticated)) sprintf("connected to %s.%s", api_manager$bq_project_id, api_manager$bq_dataset_id) else "not connected (API Settings > BigQuery)"),
        if (nrow(hub_offline_tables())) hub_status("warn", "Shown from offline copies: ", paste(hub_offline_tables()$table, collapse = ", ")))
    })
    observeEvent(input$count, {
      if (!isTRUE(api_manager$bq_authenticated)) return(showNotification("BigQuery is not connected.", type = "error"))
      tb <- hub_tables_frame(api_manager)
      res <- withProgress(message = "Counting rows...", value = 0, vapply(seq_len(nrow(tb)), function(i) {
        incProgress(1 / nrow(tb), detail = tb$Table[i])
        t0 <- Sys.time()
        r <- tryCatch({ q <- sprintf("SELECT COUNT(*) AS n FROM `%s`", tb$`Full name`[i])
          n <- bigrquery::bq_table_download(bigrquery::bq_project_query(api_manager$bq_project_id, q, quiet = TRUE), quiet = TRUE)$n[1]
          sprintf("%s rows (%.1f s)", hub_n(n), as.numeric(difftime(Sys.time(), t0, units = "secs"))) },
          error = function(e) paste("ERROR:", conditionMessage(e)))
        cat(sprintf("[Tables] %s: %s\n", tb$Table[i], r)); r }, ""))
      counts(setNames(res, tb$Table))
    })
    observeEvent(input$reload, {
      for (s in list(records_store, cc_store)) if (!is.null(s$invalidate)) s$invalidate()
      n <- 0; for (k in names(tr_tables)) { tryCatch(records_store$read(k), error = function(e) NULL); n <- n + 1 }
      for (k in names(cc_tables)) { tryCatch(cc_store$read(k), error = function(e) NULL); n <- n + 1 }
      tick(tick() + 1); showNotification(sprintf("%d table(s) read again.", n), type = "message")
    })
    output$tables <- save_renderDT({ tick(); input$count
      tb <- hub_tables_frame(api_manager); c <- counts()
      tb$`Test read` <- if (is.null(c)) "" else unname(c[tb$Table] %||% "")
      DT::datatable(tb, rownames = FALSE, options = list(pageLength = 25, scrollX = TRUE, dom = "ft"))
    })
    output$pending <- save_renderTable({ tick()
      p <- c(tryCatch(records_store$pending_data(), error = function(e) list()))
      n <- vapply(p, function(d) if (is.null(d)) 0L else nrow(d), 0L)
      ccn <- tryCatch(as.integer(cc_store$pending_count()), error = function(e) 0L)
      if ((!length(n) || sum(n) == 0) && ccn == 0) return(data.frame(Status = "Nothing waiting: every record is in BigQuery."))
      rbind(if (length(n) && sum(n) > 0) data.frame(Table = names(n)[n > 0], Rows = n[n > 0], check.names = FALSE),
            if (ccn > 0) data.frame(Table = "Capital.com records (cc_ tables)", Rows = ccn, check.names = FALSE))
    }, striped = TRUE)
    output$cache_dir <- renderText(hub_cache_dir())
    output$cache <- save_renderTable({ tick(); x <- hub_cache_list(); if (!nrow(x)) data.frame(Status = "No offline copies yet (they are made the first time each table is read).") else x }, striped = TRUE)
  })
}
