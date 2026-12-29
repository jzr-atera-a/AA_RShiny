# ============================================================================
# ATERA GITHUB WORKSPACE - Connections > BigQuery (module "bq")
# ============================================================================

bq_ui <- function(id, S) {
  ns <- NS(id)
  list(
    "Connection" = layout_columns(col_widths = c(6, 6),
      card(card_header("Service-account key"),
        p(class = "small text-muted", "The key stays in your keys folder. The app keeps only the file's path, never copies it, never shows what is inside, ",
          "and refuses a key placed inside the code workspace (it could be pushed to GitHub)."),
        textInput(ns("keys_dir"), "Keys folder", S$keys_dir, width = "100%"),
        actionButton(ns("scan"), "Look for keys in this folder", icon = icon("magnifying-glass"), class = "btn-sm"),
        selectInput(ns("key"), "Key file", choices = if (nzchar(S$bq_key_path)) setNames(S$bq_key_path, basename(S$bq_key_path)) else NULL, width = "100%"),
        uiOutput(ns("key_info")),
        textInput(ns("project"), "Project ID", S$bq_project),
        textInput(ns("location"), "Location (optional, e.g. EU or europe-west2)", S$bq_location),
        numericInput(ns("max_gb"), "Most data one query may read (GB)", S$bq_max_gb, min = 0.01, max = 1000, step = 0.5, width = "260px"),
        div(class = "d-flex flex-wrap gap-1",
          actionButton(ns("connect"), "Save and connect", class = "btn-primary", icon = icon("plug")),
          actionButton(ns("disconnect"), "Disconnect", icon = icon("power-off")))),
      card(card_header("Status"), uiOutput(ns("status")),
        tags$ul(class = "small mt-2",
          tags$li("Read-only by default: only SELECT runs unless you tick 'Allow changes'."),
          tags$li("Every query is estimated first (free) and stopped if it would read more than your limit."),
          tags$li("Table previews are free (they don't run a query)."),
          tags$li("Results are capped at 1,000 rows on screen; download them as CSV.")))),
    "Explore & query" = layout_columns(col_widths = c(4, 8),
      card(card_header("Datasets and tables"),
        selectInput(ns("dataset"), "Dataset", choices = NULL, width = "100%"),
        actionButton(ns("load_tables"), "List tables", icon = icon("table"), class = "btn-sm"),
        div(style = "max-height:46vh;overflow:auto", tableOutput(ns("tables"))),
        selectInput(ns("table"), "Table", choices = NULL, width = "100%"),
        div(class = "d-flex flex-wrap gap-1",
          actionButton(ns("preview"), "Preview (free)", icon = icon("eye"), class = "btn-sm"),
          actionButton(ns("insert_select"), "Write a SELECT for it", icon = icon("i-cursor"), class = "btn-sm"))),
      card(card_header("SQL (Ctrl+Enter runs)"),
        div(id = ns("sql"), class = "atera-ace", `data-mode` = "sql", style = "height:220px"),
        div(class = "d-flex flex-wrap gap-1 align-items-center mt-2",
          actionButton(ns("estimate"), "Estimate cost", icon = icon("calculator")),
          actionButton(ns("run"), "Run query", class = "btn-primary", icon = icon("play")),
          checkboxInput(ns("allow_changes"), "Allow changes (INSERT, UPDATE, DELETE, CREATE...)", FALSE),
          downloadButton(ns("csv"), "Download CSV", class = "btn-sm")),
        uiOutput(ns("q_msg")),
        div(style = "max-height:52vh;overflow:auto", tableOutput(ns("result")))))
  )
}

display_df <- function(df) {
  if (is.null(df) || !nrow(df)) return(df)
  for (j in seq_along(df)) if (is.numeric(df[[j]])) {
    x <- df[[j]]; whole <- all(is.na(x) | abs(x - round(x)) < 1e-9)
    df[[j]] <- ifelse(is.na(x), "", if (whole) format(round(x), big.mark = ",", scientific = FALSE, trim = TRUE)
                                    else format(signif(x, 8), scientific = FALSE, trim = TRUE, drop0trailing = TRUE))
  }
  df
}

bq_server <- function(id, app) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    st <- reactiveValues(msg = NULL, result = NULL, q_msg = NULL, tables = NULL, schema = NULL)
    note <- function(type, ...) div(class = paste0("alert alert-", type, " mt-2 small"), style = "white-space:pre-wrap", ...)
    set_app <- function(ok, msg) { app$bq <- list(ok = ok, msg = msg, project = app$s$bq_project); app$tick <- isolate(app$tick) + 1 }

    scan_keys <- function(dir) {
      k <- list_key_files(dir)
      if (!nrow(k)) { st$msg <- note("warning", "No Google service-account keys found in ", dir); return() }
      cur <- isolate(app$s$bq_key_path)
      updateSelectInput(session, "key", choices = setNames(k$file, sprintf("%s  (%s, project %s)", basename(k$file), k$email, k$project)),
                        selected = if (cur %in% k$file) cur else k$file[1])
    }
    observeEvent(input$scan, scan_keys(trimws(input$keys_dir)))
    output$key_info <- renderUI({
      req(input$key)
      pr <- key_problems(input$key, app$s$workspace)
      if (length(pr)) note("danger", paste(pr, collapse = "\n")) else p(class = "small text-success", icon("check"), " Key file looks right (contents not shown).")
    })

    connect <- function(silent = FALSE) {
      s <- app$s
      pr <- key_problems(s$bq_key_path, s$workspace)
      if (length(pr)) { st$msg <- note("danger", paste(pr, collapse = "\n")); set_app(FALSE, pr[1]); return(FALSE) }
      r <- bq_connect(s$bq_key_path)
      if (!r$ok) { st$msg <- note("danger", r$msg); set_app(FALSE, r$msg); return(FALSE) }
      d <- bq_datasets(s$bq_project)
      if (!d$ok) { st$msg <- note("danger", "Signed in, but listing datasets failed: ", d$msg); set_app(FALSE, d$msg); return(FALSE) }
      updateSelectInput(session, "dataset", choices = d$datasets, selected = isolate(input$dataset) %||% d$datasets[1])
      st$msg <- note("success", "Connected to project ", tags$b(s$bq_project), ". ", d$msg, ".")
      set_app(TRUE, d$msg); TRUE
    }
    observeEvent(input$connect, {
      s <- app$s
      s$keys_dir <- trimws(input$keys_dir); s$bq_key_path <- input$key %||% ""; s$bq_project <- trimws(input$project)
      s$bq_location <- trimws(input$location); s$bq_max_gb <- max(0.01, as.numeric(input$max_gb %||% 1))
      if (!nzchar(s$bq_project)) { st$msg <- note("danger", "Enter the project ID."); return() }
      save_settings(s); app$s <- s
      withProgress(message = "Connecting to BigQuery...", connect())
    })
    observeEvent(input$disconnect, { bq_disconnect(); st$msg <- note("info", "Disconnected."); set_app(FALSE, "Disconnected") })
    # connect at start-up when a key is already saved (BigQuery is one of the start-up connections)
    observeEvent(TRUE, once = TRUE, {
      s <- isolate(app$s)
      if (nzchar(s$keys_dir) && dir.exists(s$keys_dir)) scan_keys(s$keys_dir)
      if (nzchar(s$bq_key_path) && file.exists(s$bq_key_path)) connect(silent = TRUE) else set_app(FALSE, "No key chosen")
    })
    output$status <- renderUI(st$msg %||% note("info", "Not connected yet. Choose a key and press 'Save and connect'."))

    # ---------------------------------------------------------- explore
    observeEvent(input$load_tables, {
      req(input$dataset)
      if (!bq_connected()) return(showNotification("Connect first.", type = "error"))
      t <- withProgress(message = "Reading tables...", bq_tables(app$s$bq_project, input$dataset))
      if (!t$ok) { st$q_msg <- note("danger", t$msg); return() }
      st$tables <- t$tables
      updateSelectInput(session, "table", choices = t$tables$Table)
    })
    output$tables <- renderTable({ t <- st$tables; req(t); t$Rows <- ifelse(is.na(t$Rows), "", format(t$Rows, big.mark = ",", scientific = FALSE, trim = TRUE)); t },
                                 striped = TRUE, spacing = "xs", na = "")
    observeEvent(input$preview, {
      req(input$dataset, input$table)
      r <- withProgress(message = "Reading the first rows...", bq_preview(app$s$bq_project, input$dataset, input$table))
      if (!r$ok) { st$q_msg <- note("danger", r$msg); return() }
      st$result <- r$data; st$q_msg <- tagList(note("success", r$msg),
        tags$details(tags$summary(class = "small", "Columns"), renderTable(r$schema, spacing = "xs")))
    })
    observeEvent(input$insert_select, {
      req(input$dataset, input$table)
      sql <- sprintf("SELECT *\nFROM `%s.%s.%s`\nLIMIT 100", app$s$bq_project, input$dataset, input$table)
      session$sendCustomMessage("ace_set", list(id = ns("sql"), text = sql, mode = "sql"))
    })

    get_sql <- function(purpose) session$sendCustomMessage("ace_get", list(id = ns("sql"), purpose = purpose))
    observeEvent(input$estimate, get_sql("estimate"))
    observeEvent(input$run, get_sql("runbtn"))
    sql_of <- function(x) { s <- if (nzchar(trimws(x$sel %||% ""))) x$sel else x$text; trimws(s %||% "") }
    observeEvent(input$sql_estimate, {
      sql <- sql_of(input$sql_estimate); if (!nzchar(sql)) return()
      if (!bq_connected()) return(showNotification("Connect first.", type = "error"))
      e <- bq_estimate(app$s$bq_project, sql, app$s$bq_location)
      st$q_msg <- note(if (e$ok) "info" else "danger", e$msg)
    })
    run_sql <- function(x) {
      sql <- sql_of(x); if (!nzchar(sql)) return()
      if (!bq_connected()) return(showNotification("Connect first.", type = "error"))
      r <- withProgress(message = "Running the query...", bq_run(app$s$bq_project, sql, app$s$bq_max_gb, app$s$bq_location, isTRUE(input$allow_changes)))
      st$q_msg <- note(if (r$ok) "success" else "danger", r$msg)
      if (r$ok) st$result <- r$data
    }
    observeEvent(input$sql_runbtn, run_sql(input$sql_runbtn))
    observeEvent(input$sql_run, run_sql(input$sql_run))          # Ctrl+Enter in the editor
    output$q_msg <- renderUI(st$q_msg)
    output$result <- renderTable(if (!is.null(st$result)) display_df(head(st$result, 1000)), striped = TRUE, spacing = "xs", na = "")
    output$csv <- downloadHandler(filename = function() paste0("bigquery_", format(Sys.time(), "%Y%m%d_%H%M"), ".csv"),
                                  content = function(f) utils::write.csv(st$result %||% data.frame(), f, row.names = FALSE))
  })
}
