# modules/Flex Table/generate_table.R
# ---- module --------------------------------------------------------------------------------------
# id:           generate_table
# name:         Generate Table
# icon:         magic
# description:  AI-powered generation of a comparison table with a flexible (row-decided) number of columns
# packages:     shiny, shinydashboard, shinyjs
# api_required: claude
# api_optional: bigquery
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

generate_table_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "Table Definition",
        status = "primary",
        solidHeader = TRUE,
        width = 12,

        p("Define what the ROWS and COLUMNS of your comparison table represent. ",
          "The Editing Tool decides how many columns are actually relevant - the number can be ",
          "different every time you generate a table, and that's fine: it's stored as ",
          "flexible delimited text, not fixed BigQuery columns."),

        fluidRow(
          column(6,
                 category_topic_dropdown_ui(ns)
          ),
          column(6,
                 # The title is how a table is found again (Table Viewer) and the folder saved files go
                 # into (Category / Topic / Table Title), so it is required. The two axis labels only
                 # describe the grid, so they are optional (18 Dec 2026).
                 textInput(ns("table_title"), "Table Title: *",
                           placeholder = "e.g., ML Models for Forecasting Asset Class Prices"),
                 textInput(ns("row_dimension_label"), "What do the ROWS represent?",
                           placeholder = "optional - e.g., Financial Asset Class"),
                 textInput(ns("column_dimension_label"), "What do the COLUMNS represent?",
                           placeholder = "optional - e.g., Machine Learning Model")
          )
        ),

        textAreaInput(ns("request_description"), "Describe what you want compared: *",
                      rows = 5, width = "100%",
                      placeholder = paste0(
                        "e.g., For each major financial asset class, contrast the strengths and ",
                        "weaknesses of the different machine learning models commonly used to ",
                        "forecast their prices. Include model name, typical accuracy trade-offs, ",
                        "data requirements, and when it is the wrong tool for that asset class.")),

        hr(),
        h4("Generation Settings"),

        fluidRow(
          column(3,
                 numericInput(ns("expected_rows"), "Expected Rows (approx.):",
                              value = 5, min = 1, max = 50, step = 1),
                 p(style = "color: #7f8c8d; font-size: 12px; margin-top: -10px;",
                   "Used only to budget the response size - your description's wording ",
                   "(e.g. 'top 5') still decides the actual count.")
          ),
          column(3,
                 numericInput(ns("expected_columns"), "Expected Columns (approx.):",
                              value = 5, min = 1, max = 50, step = 1)
          ),
          column(3,
                 radioButtons(ns("include_latex"), "Include LaTeX in cell values?",
                              choices = c("No (plain text only)" = "no", "Yes" = "yes"),
                              selected = "no")
          ),
          column(3,
                 sliderInput(ns("words_per_cell"), "Max Words per Cell:",
                            min = 20, max = 200, value = 40, step = 10)
          )
        ),

        hr(),

        hub_anim_row(ns),   # Include animation + default speed (R/hub_content.R)
        fluidRow(
          column(3,
                 actionButton(ns("generate"), "Generate Table", icon = icon("magic"),
                              class = "btn-primary btn-lg", style = "width: 100%;")
          ),
          column(3,
                 actionButton(ns("copy_to_bulk"), "Copy to Bulk Import", icon = icon("arrow-right"),
                              class = "btn-info btn-lg", style = "width: 100%;")
          ),
          column(3,
                 actionButton(ns("parse_and_upload"), "Parse & Preview, then Upload", icon = icon("cloud-upload-alt"),
                              class = "btn-success btn-lg", style = "width: 100%;")
          ),
          column(3,
                 text_save_ui(ns("save_text"), "Save text")
          )
        )
      )
    ),

    fluidRow(
      box(
        title = "Generated Table (raw delimited text)",
        status = "success",
        solidHeader = TRUE,
        width = 12,

        div(id = ns("loading_spinner"), style = "display: none; text-align: center; padding: 20px;",
            icon("spinner", class = "fa-spin fa-3x"),
            h4("Generating table... This may take a minute or two for wide tables.")),

        verbatimTextOutput(ns("generated_table_text")),
        htmlOutput(ns("status"))
      )
    ),

    fluidRow(
      box(
        title = "Preview",
        status = "info",
        solidHeader = TRUE,
        width = 12,
        collapsible = TRUE,
        p("A quick preview of the parsed rows/columns before you upload. Load it via 'Parse & Upload Direct' above, ",
          "or check the Table Viewer tab after uploading for the full scrollable, LaTeX-rendered grid."),
        htmlOutput(ns("preview_html"))
      )
    )
  )
}

# ==== Server =======================================================================================

generate_table_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    table_data <- reactiveVal("")
    cat_topic <- setup_category_topic_cascade(input, output, session, api_manager)

    # Auto-fill dimension labels & title when an EXISTING topic is picked,
    # so the row/column axis meaning stays consistent for that topic.
    observeEvent(input$topic_select, {
      if (identical(input$topic_select, TOPIC_ADD_NEW_VALUE) || !api_manager$bq_authenticated) return()

      tryCatch({
        tax <- api_manager$bq_get_flex_taxonomy()
        match_row <- tax[tax$category == input$category_select & tax$topic == input$topic_select, ]
        if (nrow(match_row) > 0) {
          updateTextInput(session, "table_title", value = match_row$table_title[1])
          updateTextInput(session, "row_dimension_label", value = match_row$row_dimension_label[1])
          updateTextInput(session, "column_dimension_label", value = match_row$column_dimension_label[1])
        }
      }, error = function(e) {})
    }, ignoreInit = TRUE)

    observeEvent(input$generate, {

      if (!api_manager$claude_authenticated) {
        showNotification("Please configure and save Editing Tool API credentials first!", type = "error", duration = 10)
        output$status <- renderUI({
          tags$div(class = "status-error",
                   tags$i(class = "fa fa-exclamation-triangle"),
                   " Please configure Editing Tool API in the Editing Tool API Config tab first!")
        })
        return()
      }

      ct <- cat_topic()
      if (nchar(ct$category) == 0 || nchar(ct$topic) == 0) {
        showNotification("Please select or enter both Category and Topic!", type = "error")
        return()
      }

      if (nchar(trimws(input$table_title %||% "")) == 0) {
        showNotification("Please give the table a title: it is how you find it again and the folder its files are saved in.", type = "error")
        return()
      }

      if (nchar(trimws(input$request_description)) == 0) {
        showNotification("Please describe what you want compared!", type = "error")
        return()
      }

      table_title <- trimws(input$table_title)
      # Optional since 18 Dec 2026: left empty, the Table Viewer shows "Rows" / "Columns" as the axis headings.
      row_dim_in <- trimws(input$row_dimension_label %||% "")
      col_dim_in <- trimws(input$column_dimension_label %||% "")

      include_latex <- identical(input$include_latex, "yes")
      words_per_cell <- input$words_per_cell %||% 40
      expected_rows <- input$expected_rows %||% 5
      expected_columns <- input$expected_columns %||% 5

      dynamic_max_tokens <- estimate_max_tokens(
        expected_rows = expected_rows,
        expected_columns = expected_columns,
        words_per_cell = words_per_cell,
        include_latex = include_latex
      )

      shinyjs::show("loading_spinner")
      output$generated_table_text <- renderText({ "" })

      progress_msg <- reactiveVal("Initializing...")
      output$status <- renderUI({
        tags$div(class = "status-info",
                 tags$i(class = "fa fa-spinner fa-spin"),
                 " ", progress_msg())
      })

      prompt <- tryCatch({
        generate_table_prompt(
          category = ct$category,
          topic = ct$topic,
          table_title = table_title,
          row_dimension_label = if (nzchar(row_dim_in)) row_dim_in else "Rows",
          column_dimension_label = if (nzchar(col_dim_in)) col_dim_in else "Columns",
          request_description = trimws(input$request_description),
          include_latex = include_latex,
          words_per_cell = words_per_cell,
          expected_rows = expected_rows,
          expected_columns = expected_columns
        )
      }, error = function(e) {
        shinyjs::hide("loading_spinner")
        output$status <- renderUI({
          tags$div(class = "status-error",
                   tags$i(class = "fa fa-times-circle"),
                   " Failed to build prompt: ", app_err_text(e))
        })
        NULL
      })

      if (is.null(prompt)) return()

      tryCatch({
        progress_msg("Building prompt...")
        Sys.sleep(0.2)
        progress_msg("Connecting to Editing Tool API...")
        Sys.sleep(0.2)
        progress_msg(sprintf("Sending request (budgeted ~%d tokens for ~%d rows x %d columns, %d words/cell)...",
                             dynamic_max_tokens, expected_rows, expected_columns, words_per_cell))

        table_text <- api_manager$call_claude(
          prompt = prompt,
          max_tokens = dynamic_max_tokens,
          progress_callback = function(msg) progress_msg(msg)
        )
        if (exists("hub_gate")) table_text <- hub_gate(table_text, "table", prompt, function(pr) api_manager$call_claude(prompt = pr, max_tokens = dynamic_max_tokens), function(msg) progress_msg(msg))   # Hub R11

        table_data(table_text)
        output$generated_table_text <- renderText({ table_text })
        gen_track_set(session, api_manager, table_text, prompt, table_text, get_text = function() isolate(table_data()),
                      set_text = function(t) { table_data(t); output$generated_table_text <- renderText({ t }) })

        # Live preview
        output$preview_html <- renderUI({
          render_table_preview(table_text)
        })

        output$status <- renderUI({
          tags$div(class = "status-success",
                   tags$i(class = "fa fa-check-circle"),
                   " ✓ Table generated successfully!",
                   tags$br(),
                   tags$small(sprintf("Generated %d characters", nchar(table_text))))
        })

        shinyjs::hide("loading_spinner")
        showNotification("✓ Table generated successfully!", type = "message")

      }, error = function(e) {
        shinyjs::hide("loading_spinner")

        error_message <- app_err_text(e)
        suggestion <- ""
        if (grepl("timeout", error_message, ignore.case = TRUE)) {
          suggestion <- "💡 Try: Increase timeout in Editing Tool API Config (recommended: 300-600 seconds)"
        } else if (grepl("network|peer|connection", error_message, ignore.case = TRUE)) {
          suggestion <- "💡 Try: Check internet connection, firewall settings, or try again in a moment"
        } else if (grepl("401|authentication", error_message, ignore.case = TRUE)) {
          suggestion <- "💡 Try: Re-enter your API key in Editing Tool API Config"
        } else if (grepl("429|rate limit", error_message, ignore.case = TRUE)) {
          suggestion <- "💡 Try: Wait a few moments and try again"
        }

        output$status <- renderUI({
          tags$div(class = "status-error",
                   tags$i(class = "fa fa-times-circle"),
                   " Generation Failed",
                   tags$br(),
                   tags$strong("Error: "), tags$small(error_message),
                   if (nchar(suggestion) > 0) {
                     tagList(tags$br(), tags$br(), tags$span(style = "color: #f39c12;", suggestion))
                   } else NULL)
        })

        showNotification(paste("Error:", error_message), type = "error", duration = 15)
      })
    })

    # Copy to bulk import
    observeEvent(input$copy_to_bulk, {
      if (nchar(table_data()) > 0) {
        api_manager$set_pending_bulk_text_flex(table_data())
        td_nav(session, "bulk_import")
        showNotification("✓ Table copied to Bulk Import tab!", type = "message")
      } else {
        showNotification("No table to copy. Generate first.", type = "warning")
      }
    })

    # Parse and upload direct
    bq_gate_observe(input, output, session, "parse_and_upload", source = function() table_data(), suite = "flex", cut_text = function() gen_cut_text(session), handler = function() {

      if (!api_manager$bq_authenticated) {
        showNotification("Please authenticate with BigQuery first!", type = "error")
        return()
      }

      if (nchar(table_data()) == 0) {
        showNotification("No table to upload. Generate first.", type = "warning")
        return()
      }

      output$status <- renderUI({
        tags$div(class = "status-info",
                 tags$i(class = "fa fa-spinner fa-spin"),
                 " Parsing and uploading...")
      })

      tryCatch({
        parsed_df <- parse_table_text(table_data())
        rows_uploaded <- api_manager$bq_insert_flex(parsed_df, source = "claude")

        api_manager$trigger_state_update_flex()

        output$status <- renderUI({
          tags$div(class = "status-success",
                   tags$i(class = "fa fa-check-circle"),
                   sprintf(" Successfully uploaded %d rows! Table Viewer updated.", rows_uploaded))
        })

        showNotification(sprintf("✓ Uploaded %d rows!", rows_uploaded), type = "message")

      }, error = function(e) {
        output$status <- renderUI({
          tags$div(class = "status-error",
                   tags$i(class = "fa fa-times-circle"),
                   " Error: ", app_err_text(e))
        })
        showNotification(paste("Error:", app_err_text(e)), type = "error")
      })
    })

    text_save_server("save_text", tab_id = id, spec = function() {
      .t <- paste(table_data(), collapse = "\n")
      save_text_spec(.t, "Comparison table (generated)")
    }, drive = "bns")

    output$generated_table_text <- renderText({ "" })
    output$status <- renderUI({ tags$div() })
    output$preview_html <- renderUI({ tags$div(class = "status-info", "Generate a table above to see a live preview here.") })

  })
}

# Small standalone preview renderer shared by the generate/bulk_import
# modules - shows just the first couple of rows so the user can sanity
# check the delimiter parsing worked before uploading.
render_table_preview <- function(table_text, max_rows = 3) {
  parsed <- tryCatch(parse_table_text(table_text), error = function(e) NULL)

  if (is.null(parsed) || nrow(parsed) == 0) {
    return(tags$div(class = "status-warning", "Could not parse a preview - check the raw text format."))
  }

  n_preview <- min(max_rows, nrow(parsed))
  cards <- lapply(seq_len(n_preview), function(i) {
    row <- parsed[i, ]
    cols <- parse_columns_data(row$columns_data)

    tags$div(class = "viz-card",
      tags$div(class = "chapter-title", tags$i(class = "fa fa-table"), " ", row$row_index),
      if (nrow(cols) > 0) {
        tagList(lapply(seq_len(nrow(cols)), function(j) {
          tags$div(style = "margin-bottom: 8px;",
                   tags$strong(cols$header[j], ": "),
                   tags$span(cols$value[j]))
        }))
      } else {
        tags$em("No columns_data parsed for this row.")
      }
    )
  })

  tagList(
    tags$p(class = "flex-table-note",
           sprintf("Parsed %d row(s), %d shown. Category: %s | Topic: %s | Rows = %s | Columns = %s",
                   nrow(parsed), n_preview, parsed$category[1], parsed$topic[1],
                   parsed$row_dimension_label[1], parsed$column_dimension_label[1])),
    do.call(tagList, cards),
    tags$script(HTML("if (typeof MathJax !== 'undefined') { MathJax.Hub.Queue(['Typeset', MathJax.Hub]); }"))
  )
}
