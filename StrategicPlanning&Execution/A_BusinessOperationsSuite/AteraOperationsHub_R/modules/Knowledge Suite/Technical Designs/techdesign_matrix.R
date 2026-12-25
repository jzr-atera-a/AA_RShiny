# modules/Technical Designs/techdesign_matrix.R
# ---- module --------------------------------------------------------------------------------------
# id:           techdesign_matrix
# name:         Market Matrix
# icon:         th
# description:  Dual-hierarchy relevance matrix researched on the web with sources, saved to BigQuery
# packages:     shiny, shinydashboard, shinyjs, jsonlite, DT
# api_optional: claude, bigquery
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

techdesign_matrix_ui <- function(id) {
  ns <- NS(id)
  seeds <- tdm_seed_files()
  tagList(
    fluidRow(
      box(
        title = "Market Matrix: two hierarchies, one evidence matrix", status = "primary", solidHeader = TRUE, width = 12,
        div(class = "alert alert-info",
            tags$strong("How this works:"),
            " describe two things to contrast (for example financial markets vs economic and technology drivers). The Editing Tool plans the rows, columns and the measurable metric for each column, ",
            "then researches each column on the web and returns every score with its metric, value, date, a verbatim quote and the source URL. ",
            "The app then fetches each cited page and checks that the quote is really there, computes both hierarchies from the scores (Ward clustering), asks for names for the branches, and draws the diagram. ",
            "Cells without a source are marked as judgment. Everything is stored as one row per version in the Technical Designs table."),
        tags$h5(style = "margin-top:6px;font-weight:700;color:#002C3C;", "File this matrix under"),   # 1.4.22: drop-downs first
        p(style = "color:#7f8c8d;font-size:12px;margin-top:-4px;", "Category > Domain > Topic: the Saved Matrices list below and the saved files in your Drive folder use these, like every other tab."),
        cdt_new_ui(ns, "tm"),
        textAreaInput(ns("topic"), "What should be contrasted? *", rows = 3, width = "100%",
                      placeholder = "e.g., Major financial markets (equity indices, mega-cap tech, bonds, FX, oil, gold) versus the economic and technology drivers that move them."),
        textInput(ns("extra"), "Extra instructions (optional):", width = "100%",
                  placeholder = "e.g., focus on US and Europe; prefer central bank and exchange sources; use 5-year data"),
        fluidRow(
          column(3, numericInput(ns("n_rows"), "About how many rows:", value = 14, min = 5, max = 30, step = 1)),
          column(3, numericInput(ns("n_cols"), "About how many columns:", value = 8, min = 4, max = 14, step = 1)),
          column(3, radioButtons(ns("research"), "Evidence:", choices = c("Research the web (sourced)" = "web", "Knowledge only (all judgment)" = "knowledge"), selected = "web")),
          column(3, radioButtons(ns("tree_mode"), "Hierarchies:", choices = c("Computed from scores + named" = "computed", "Authored by the Editing Tool" = "authored"), selected = "computed"))
        ),
        fluidRow(
          column(3, numericInput(ns("max_uses"), "Max web searches per column:", value = 4, min = 1, max = 8, step = 1)),
          column(3, checkboxInput(ns("verify"), "Fetch cited pages and check the quotes", value = TRUE)),
          column(6, p(style = "color:#7f8c8d;font-size:12px;margin-top:6px;",
                      "Web research makes one call per column (about 20-60 seconds each), so 8 columns can take several minutes. Web search must be enabled for your organisation in the Anthropic Console."))
        ),
        hr(),
        hub_anim_row(ns),   # Include animation + default speed (R/hub_content.R)
        fluidRow(
          column(3, actionButton(ns("generate"), "Generate Matrix", icon = icon("magic"), class = "btn-primary btn-lg", style = "width: 100%;")),
          column(3, actionButton(ns("preview"), "Re-Parse & Draw", icon = icon("sync"), class = "btn-info btn-lg", style = "width: 100%;")),
          column(3, actionButton(ns("save"), "Preview & Save to BigQuery", icon = icon("cloud-upload-alt"), class = "btn-success btn-lg", style = "width: 100%;")),
          column(3, actionButton(ns("rename"), "Name Branches Again", icon = icon("tags"), class = "btn-default btn-lg", style = "width: 100%;"))
        ),
        br(),
        fluidRow(
          column(4, selectInput(ns("seed"), "Example:", choices = if (length(seeds) > 0) seeds else c("(none)" = ""))),
          column(2, br(), actionButton(ns("load_seed"), "Load Example", icon = icon("folder-open"), style = "width:100%;")),
          column(3, br(), downloadButton(ns("dl_json"), "Download JSON", style = "width:100%;")),
          column(3, br(), downloadButton(ns("dl_csv"), "Download Evidence CSV", style = "width:100%;"))
        ),
        htmlOutput(ns("status"))
      )
    ),
    fluidRow(
      box(title = "Diagram", status = "info", solidHeader = TRUE, width = 12,
          export_controls_ui(ns, ns("export_target"), "market_matrix"),
          uiOutput(ns("diagram")))
    ),
    fluidRow(
      box(title = "Use This Matrix Elsewhere", status = "success", solidHeader = TRUE, width = 12, collapsible = TRUE, collapsed = TRUE,
          fluidRow(column(4, actionButton(ns("to_flex"), "Matrix to Flex Table", icon = icon("table"), class = "btn-info", style = "width:100%;")),
                   column(8, p(style = "color:#7f8c8d;font-size:12px;", "Sends every row with its scores (and evidence status) to the Flex Table Bulk Import tab.")))
      )
    ),
    fluidRow(
      box(title = "Evidence Table", status = "warning", solidHeader = TRUE, width = 12, collapsible = TRUE, collapsed = TRUE,
          p(style = "color:#7f8c8d;font-size:12px;", "Every cell with its metric, value, date, quote, source and verification result."),
          DT::dataTableOutput(ns("evidence")))
    ),
    fluidRow(
      box(title = "Data (editable JSON)", status = "success", solidHeader = TRUE, width = 12, collapsible = TRUE, collapsed = TRUE,
          p(style = "color:#7f8c8d;font-size:12px;", "Edit any score, label, class, quote or branch name, then click 'Re-Parse & Draw'. 'Save' stores exactly what is in this box; ",
            "if you loaded a saved matrix, saving adds a NEW VERSION of it. Edited scores change the computed hierarchies; branch names follow the members, so new groupings may need 'Name Branches Again'."),
          textAreaInput(ns("gen_text"), NULL, rows = 18, width = "100%", placeholder = "The matrix JSON will appear here."))
    ),
    fluidRow(
      box(title = "Saved Matrices", status = "primary", solidHeader = TRUE, width = 12, collapsible = TRUE,
          cdt_pick_ui(ns, "tms", "Matrix"),
          fluidRow(
            column(3, actionButton(ns("load_view"), "Show Diagram", icon = icon("eye"), class = "btn-primary", style = "width: 100%;")),
            column(3, actionButton(ns("load_edit"), "Load into Editor", icon = icon("edit"), class = "btn-info", style = "width: 100%;")),
            column(3, actionButton(ns("delete"), "Delete", icon = icon("trash"), class = "btn-danger", style = "width: 100%;")),
            column(3, actionButton(ns("refresh"), "Refresh List", icon = icon("sync"), class = "btn-default", style = "width: 100%;"))
          ))
    )
  )
}

# ==== Server =======================================================================================

techdesign_matrix_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    current <- reactiveVal(NULL)
    editing_id <- reactiveVal(NULL)

    set_status <- function(cls, icon_cls, msg, extra = NULL) {
      output$status <- renderUI(tags$div(class = cls, style = "margin-top:10px;", tags$i(class = icon_cls), " ", msg, extra))
    }
    warn_ui <- function(d) if (length(d$warnings) == 0) NULL else tags$ul(style = "margin-top:6px;", lapply(d$warnings, tags$li))
    summary_msg <- function(d) {
      cnt <- tdm_status_counts(d)
      sprintf("%d rows x %d columns. Evidence: %d verified, %d unverified, %d contradicted, %d judgment, %d source(s).",
              nrow(d$rows), nrow(d$cols), cnt[["verified"]], cnt[["unverified"]], cnt[["contradicted"]], cnt[["judgment"]], nrow(d$sources))
    }

    draw <- function(d) {
      current(d)
      output$diagram <- renderUI(export_capture_wrapper(session$ns, render_matrix(d), d$meta$title %||% "market_matrix", meta = d))
      output$evidence <- DT::renderDataTable({ sc_dt <- sc_matrix_table(d); DT::datatable(sc_dt, rownames = FALSE, filter = "top", escape = setdiff(names(sc_dt), c("Source_passage", "Open")),
                                                           options = list(pageLength = 15, scrollX = TRUE)) })
    }
    show_text <- function(d) updateTextAreaInput(session, "gen_text", value = matrix_to_text(d))

    # ---- Example shown on first open (no API needed)
    load_seed <- function(path) {
      d <- parse_matrix_text(paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n"))
      editing_id(NULL); show_text(d); draw(d)
      set_status("status-info", "fa fa-info-circle", paste("Example loaded (illustrative judgments, no sources).", summary_msg(d)), warn_ui(d))
    }
    observeEvent(TRUE, {
      f <- tdm_seed_files()
      if (length(f) > 0) tryCatch(load_seed(f[[1]]), error = function(e) NULL)
    }, once = TRUE)
    observeEvent(input$load_seed, {
      sd <- input$seed %||% ""
      if (!nzchar(sd) || !file.exists(sd)) { showNotification("No example selected.", type = "warning"); return() }
      tryCatch(load_seed(sd), error = function(e) showNotification(paste("Could not load the example:", app_err_text(e)), type = "error"))
    })

    # ---- Generate (plan -> research per column -> verify -> hierarchies -> names)
    observeEvent(input$generate, {
      if (!api_manager$claude_authenticated) {
        showNotification("Please configure and save Editing Tool API credentials first!", type = "error", duration = 10); return()
      }
      topic <- trimws(input$topic %||% "")
      if (nchar(topic) < 10) { showNotification("Please describe what should be contrasted (at least a sentence).", type = "warning"); return() }
      research <- identical(input$research, "web")
      editing_id(NULL)
      run <- function(prog) {
        hub_studio_run("Market Matrix", tdm_run_pipeline, api_manager, topic, n_rows = input$n_rows %||% 14, n_cols = input$n_cols %||% 8,
                         tree_mode = input$tree_mode %||% "computed", research = research, max_uses = input$max_uses %||% 4,
                         verify = isTRUE(input$verify), extra = input$extra %||% "", progress = prog)
      }
      tryCatch({
        d <- withProgress(message = "Generating matrix", value = 0.1, {
          run(function(m) { cat("[Market Matrix]", m, "\n"); setProgress(detail = m) })
        })
        d <- file_under(d); show_text(d); draw(d)
        set_status(if (length(d$warnings) > 0) "status-warning" else "status-success", "fa fa-check-circle",
                   paste(summary_msg(d), "Review it, then 'Save to BigQuery'."), warn_ui(d))
      }, error = function(e) {
        set_status("status-error", "fa fa-times-circle", paste("Failed:", app_err_text(e)))
        showNotification(paste("Error:", app_err_text(e)), type = "error", duration = 12)
      })
    })

    observeEvent(input$preview, {
      if (nchar(trimws(input$gen_text %||% "")) == 0) { showNotification("The text box is empty.", type = "warning"); return() }
      tryCatch({
        d <- parse_matrix_text(input$gen_text); draw(d)
        set_status("status-success", "fa fa-check-circle", summary_msg(d), warn_ui(d))
      }, error = function(e) set_status("status-error", "fa fa-times-circle", paste("Parse problem:", app_err_text(e))))
    })

    observeEvent(input$rename, {
      d <- current()
      if (is.null(d)) { showNotification("Generate or load a matrix first.", type = "warning"); return() }
      if (!api_manager$claude_authenticated) { showNotification("Please configure the Editing Tool API credentials first!", type = "error"); return() }
      tryCatch({
        d <- withProgress(message = "Naming branches", value = 0.3, tdm_rename_branches(api_manager, d))
        show_text(d); draw(d)
        set_status("status-success", "fa fa-check-circle", "Branches renamed.")
      }, error = function(e) set_status("status-error", "fa fa-times-circle", paste("Could not name the branches:", app_err_text(e))))
    })

    # ---- Save
    bq_gate_observe(input, output, session, "save", source = function() input$gen_text, suite = NULL, cut_text = NULL, auto = list(show = function(cap) invisible(), target = session$ns("export_target")),   # drawn by the save itself
    handler = function() {
      if (!api_manager$bq_authenticated) { showNotification("Please authenticate with BigQuery first!", type = "error"); return() }
      if (nchar(trimws(input$gen_text %||% "")) == 0) { showNotification("Nothing to save - generate a matrix first.", type = "warning"); return() }
      tryCatch({
        d <- file_under(parse_matrix_text(input$gen_text))
        miss <- c(Category = d$meta$category %||% "", Domain = d$meta$domain %||% "", Topic = d$meta$tax_topic %||% ""); miss <- names(miss)[!nzchar(trimws(miss))]
        if (length(miss)) { set_status("status-error", "fa fa-times-circle", paste0("Choose the ", paste(miss, collapse = ", "), " under 'File this matrix under' before saving.")); return() }
        show_text(d)
        eid <- editing_id()
        did <- eid %||% generate_new_design_id("market_matrix")
        api_manager$bq_insert_techdesign(tdm_to_row(d, did, d$meta$title, change_type = if (is.null(eid)) "create" else "update"))
        editing_id(did); draw(d); attr(saved_id, "select")(did)
        set_status("status-success", "fa fa-check-circle", sprintf("Saved '%s' (design_id: %s).", d$meta$title, did), warn_ui(d))
        showNotification("Matrix saved", type = "message")
      }, error = function(e) {
        set_status("status-error", "fa fa-times-circle", paste("Save failed:", app_err_text(e)))
        showNotification(paste("Error:", app_err_text(e)), type = "error", duration = 12)
      })
    })

    # ---- Downloads and handoff
    output$dl_json <- downloadHandler(filename = function() paste0("market_matrix_", format(Sys.Date(), "%Y%m%d"), ".json"),
                                      content = function(file) writeLines(input$gen_text %||% "", file, useBytes = TRUE))
    output$dl_csv <- downloadHandler(filename = function() paste0("market_matrix_evidence_", format(Sys.Date(), "%Y%m%d"), ".csv"),
                                     content = function(file) { d <- current(); utils::write.csv(if (is.null(d)) data.frame() else tdm_cells_table(d), file, row.names = FALSE) })
    observeEvent(input$to_flex, {
      d <- current(); if (is.null(d)) { showNotification("Generate or load a matrix first.", type = "warning"); return() }
      tryCatch({
        api_manager$set_pending_bulk_text_flex(tdm_to_flex_text(d))
        td_nav(session, "bulk_import")
        showNotification("Sent to Flex Table's Bulk Import tab.", type = "message")
      }, error = function(e) showNotification(paste("Could not send:", app_err_text(e)), type = "error"))
    })

    # ---- Saved matrices
    saved_list <- reactive({
      api_manager$state_trigger_techdesign(); input$refresh
      if (!api_manager$bq_authenticated) return(data.frame())
      api_manager$bq_get_techdesign_list(TDM_GROUP)
    })
    # Category -> Domain -> Topic: for a new matrix (cdt) and to find saved ones (saved_id) - 20 Dec 2026
    tax_rows <- reactive({
      lst <- saved_list(); if (!nrow(lst)) return(NULL); t <- td_cdt_of(lst)
      data.frame(category = t$category, domain = t$domain, topic = t$topic, id = lst$design_id,
                 label = sprintf("%s  [%s]", lst$title, format(lst$created_at, "%Y-%m-%d %H:%M")), stringsAsFactors = FALSE)
    })
    cdt <- cdt_new_server(input, session, tax_rows, "tm")
    saved_id <- cdt_pick_server(input, session, tax_rows, "tms")
    file_under <- function(d) {   # the Category / Domain / Topic chosen above go into the matrix itself
      if (nzchar(cdt$category())) d$meta$category <- cdt$category()
      if (nzchar(cdt$domain())) d$meta$domain <- cdt$domain()
      if (nzchar(cdt$topic())) d$meta$tax_topic <- cdt$topic()
      d
    }
    fetch_selected <- function() {
      sid <- saved_id() %||% ""
      if (!nzchar(sid)) { showNotification("Select a saved matrix first.", type = "warning"); return(NULL) }
      row <- api_manager$bq_get_techdesign(sid)
      if (nrow(row) == 0) { showNotification("Could not load that matrix.", type = "error"); return(NULL) }
      list(row = row, design = matrix_from_row(row), id = sid)
    }
    observeEvent(input$load_view, {
      sel <- fetch_selected(); if (is.null(sel)) return()
      draw(sel$design); set_status("status-success", "fa fa-check-circle", paste0("Showing saved matrix '", sel$design$meta$title, "'. ", summary_msg(sel$design)))
    })
    observeEvent(input$load_edit, {
      sel <- fetch_selected(); if (is.null(sel)) return()
      show_text(sel$design); editing_id(sel$id); draw(sel$design)
      cdt$set(sel$design$meta$category, sel$design$meta$domain, sel$design$meta$tax_topic)
      set_status("status-info", "fa fa-info-circle", "Loaded into the editor. Saving now adds a NEW VERSION of this same matrix.")
    })
    observeEvent(input$delete, {
      if (!nzchar(saved_id() %||% "")) { showNotification("Select a saved matrix first.", type = "warning"); return() }
      showModal(modalDialog(title = "Delete this matrix?",
                            "It will be hidden from the lists (a 'delete' version is appended; nothing is physically removed from BigQuery).",
                            footer = tagList(modalButton("Cancel"), actionButton(session$ns("confirm_delete"), "Delete", class = "btn-danger"))))
    })
    observeEvent(input$confirm_delete, {
      removeModal()
      row <- api_manager$bq_get_techdesign(saved_id() %||% "")
      if (nrow(row) == 0) return()
      row$change_type <- "delete"; row$id <- NULL; row$created_at <- NULL
      tryCatch({ api_manager$bq_insert_techdesign(row); showNotification("Matrix deleted.", type = "message") },
               error = function(e) showNotification(paste("Error:", app_err_text(e)), type = "error"))
    })

    output$status <- renderUI(tags$div())
    output$diagram <- renderUI(tags$div(class = "status-info", "Generate or load a matrix to see the diagram here."))
  })
}
