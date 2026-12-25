# modules/Book Summary/generate_summary.R
# ---- module --------------------------------------------------------------------------------------
# id:           generate_summary
# name:         Generate Summary
# icon:         magic
# description:  AI-powered book summary generation with the Editing Tool
# packages:     shiny, shinydashboard, httr, jsonlite, shinyjs
# api_required: claude
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

generate_summary_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "Book Information",
        status = "primary",
        solidHeader = TRUE,
        width = 12,

        fluidRow(
          column(6,
                 genre_topic_dropdown_ui(ns)            # 1.4.22: drop-downs first
          ),
          column(6,
                 textInput(ns("book_title"), "Book Title:", placeholder = "e.g., Super Founders"),
                 textInput(ns("book_author"), "Author Name:", placeholder = "e.g., Ali Tamaseb")
          )
        ),

        checkboxInput(ns("include_math"),
                      "Include mathematical formulas & numeric/graph data",
                      value = FALSE),
        p(class = "text-muted", style = "margin-top: -10px; font-size: 0.9em;",
          "Leave unchecked for books where formulas and numeric metrics wouldn't make sense ",
          "(fiction, biography, philosophy, etc). When unchecked, those fields are saved blank."),

        hr(),

        h4(icon("list-ol"), " Book index / table of contents (optional)"),
        fileInput(ns("index_files"), "Upload images or PDFs of the book's index:",
                  multiple = TRUE, width = "100%",
                  accept = c("image/*", ".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp", ".tif", ".tiff", ".heic", ".pdf", "application/pdf"),
                  buttonLabel = "Browse...", placeholder = "JPEG, PNG, GIF, WEBP, PDF, ... (several files allowed)"),
        checkboxInput(ns("sort_index_files"), "Order files by file name (untick to keep the order they were selected in)", value = TRUE),
        p(class = "text-muted", style = "margin-top: -10px; font-size: 0.9em;",
          "Optional. If you upload the index pages, all files are sent together to the Editing Tool in one request, in order, and the summary will have ",
          "exactly one entry per chapter in that index, with the same numbers, titles and order. ",
          "If you upload nothing, the Editing Tool still aims to cover all the actual chapters of the book."),
        uiOutput(ns("index_files_info")),

        hr(),

        hub_anim_row(ns),   # Include animation + default speed (R/hub_content.R)
        fluidRow(
          column(3,
                 actionButton(ns("generate"), "Generate Summary", icon = icon("magic"),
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
        title = "Generated Summary",
        status = "success",
        solidHeader = TRUE,
        width = 12,

        div(id = ns("loading_spinner"), style = "display: none; text-align: center; padding: 20px;",
            icon("spinner", class = "fa-spin fa-3x"),
            h4("Generating summary... This may take a minute or two.")),

        verbatimTextOutput(ns("summary_text")),
        htmlOutput(ns("status"))
      )
    )
  )
}

# ==== Server =======================================================================================

generate_summary_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    summary_data <- reactiveVal("")
    genre_topic <- setup_genre_topic_cascade(input, output, session, api_manager)

    # Generate summary
    output$index_files_info <- renderUI({
      f <- input$index_files
      if (is.null(f) || nrow(f) == 0) return(NULL)
      f <- if (isTRUE(input$sort_index_files)) f[order(tolower(f$name)), , drop = FALSE] else f
      tags$div(class = "status-info", style = "font-size:12.5px;",
               tags$strong(sprintf("%d file(s) will be sent together, in this order: ", nrow(f))),
               paste(sprintf("%d. %s (%.0f KB)", seq_len(nrow(f)), f$name, f$size / 1024), collapse = "  |  "))
    })

    observeEvent(input$generate, {

      cat("\n🖱️  [generate_summary] Generate button clicked\n")

      if (!api_manager$claude_authenticated) {
        cat("❌ [generate_summary] Blocked: api_manager$claude_authenticated is FALSE\n")
        cat("   -> Go to Editing Tool API Config tab and click 'Test Connection' (not just 'Save Credentials')\n")
        showNotification("Please configure and save Editing Tool API credentials first!", type = "error", duration = 10)
        output$status <- renderUI({
          tags$div(class = "status-error",
                   tags$i(class = "fa fa-exclamation-triangle"),
                   " Please configure Editing Tool API in the Editing Tool API Config tab first!")
        })
        return()
      }
      cat("✓ [generate_summary] claude_authenticated = TRUE, model =", api_manager$claude_model, "\n")

      if (nchar(input$book_title) == 0 || nchar(input$book_author) == 0) {
        cat("❌ [generate_summary] Blocked: book_title or book_author is empty\n")
        showNotification("Please enter both book title and author!", type = "error")
        return()
      }
      cat("✓ [generate_summary] Title:", input$book_title, "| Author:", input$book_author, "\n")

      gt <- genre_topic()
      if (nchar(gt$genre) == 0 || nchar(gt$topic) == 0) {
        cat("❌ [generate_summary] Blocked: genre or topic not resolved (genre='", gt$genre,
            "', topic='", gt$topic, "')\n")
        showNotification("Please select or enter both Genre and Topic!", type = "error")
        return()
      }
      cat("✓ [generate_summary] Genre:", gt$genre, "| Topic:", gt$topic, "\n")

      shinyjs::show("loading_spinner")
      output$summary_text <- renderText({ "" })

      # Progress tracking
      progress_msg <- reactiveVal("Initializing...")

      output$status <- renderUI({
        tags$div(class = "status-info",
                 tags$i(class = "fa fa-spinner fa-spin"),
                 " ", progress_msg())
      })

      # Optional index files (images / PDFs) -> content blocks sent with the prompt
      att <- NULL
      if (!is.null(input$index_files) && nrow(input$index_files) > 0) {
        att <- tryCatch(build_claude_attachments(input$index_files, sort_by_name = isTRUE(input$sort_index_files)),
                        error = function(e) {
                          shinyjs::hide("loading_spinner")
                          output$status <- renderUI(tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"),
                                                             " Index files problem: ", app_err_text(e)))
                          showNotification(paste("Index files:", app_err_text(e)), type = "error", duration = 12)
                          NULL })
        if (is.null(att)) return()
        for (nt in att$notes) showNotification(nt, type = "message", duration = 6)
        cat("📎 [generate_summary] Attaching", att$n, "index file(s)\n")
      }

      cat("⚙️  [generate_summary] Building prompt... (include_math =", input$include_math, ")\n")
      prompt <- tryCatch({
        generate_summary_prompt(
          book_title = input$book_title,
          author = input$book_author,
          genre = gt$genre,
          topic = gt$topic,
          include_math = input$include_math,
          has_index_files = !is.null(att),
          n_index_files = if (is.null(att)) 0 else att$n
        )
      }, error = function(e) {
        cat("❌ [generate_summary] generate_summary_prompt() failed:", app_err_text(e), "\n")
        shinyjs::hide("loading_spinner")
        output$status <- renderUI({
          tags$div(class = "status-error",
                   tags$i(class = "fa fa-times-circle"),
                   " Failed to build prompt: ", app_err_text(e))
        })
        showNotification(paste("Error building prompt:", app_err_text(e)), type = "error", duration = 10)
        NULL
      })

      if (is.null(prompt)) {
        cat("❌ [generate_summary] Aborting: prompt is NULL\n")
        return()
      }
      cat("✓ [generate_summary] Prompt built (", nchar(prompt), "characters )\n")

      tryCatch({
        progress_msg("Building prompt...")
        Sys.sleep(0.3)

        progress_msg("Connecting to Editing Tool API...")
        Sys.sleep(0.3)

        progress_msg("Sending request (this may take 1-3 minutes for long summaries)...")

        cat("📡 [generate_summary] Calling api_manager$call_claude() now...\n")

        # Call API with progress callback
        summary_text <- api_manager$call_claude(
          prompt = prompt,
          attachments = if (is.null(att)) NULL else att$blocks,
          progress_callback = function(msg) {
            cat("   …", msg, "\n")
            progress_msg(msg)
          }
        )
        if (exists("hub_gate")) summary_text <- hub_gate(summary_text, "summary", prompt, function(pr) api_manager$call_claude(prompt = pr, attachments = if (is.null(att)) NULL else att$blocks), function(msg) progress_msg(msg))   # Hub R11

        cat("✓ [generate_summary] call_claude() returned", nchar(summary_text), "characters\n")

        was_truncated <- claude_incomplete(summary_text)
        gen_res <- summary_text

        # Force-overwrite the entire metadata header with the exact known
        # values, guaranteeing no mismatch regardless of however Claude
        # formatted (or mis-formatted) its own header lines
        summary_text <- overwrite_metadata_header(
          summary_text, input$book_title, input$book_author, gt$genre, gt$topic
        )
        cat("✓ [generate_summary] Metadata header force-set to:",
            input$book_title, "/", input$book_author, "/", gt$genre, "/", gt$topic, "\n")

        if (!isTRUE(input$include_math)) {
          summary_text <- blank_math_fields(summary_text)
          cat("✓ [generate_summary] Math fields force-blanked (include_math unchecked)\n")
        }

        summary_data(summary_text)

        output$summary_text <- renderText({ summary_text })
        gen_track_set(session, api_manager, gen_res, prompt, summary_text, get_text = function() isolate(summary_data()),
                      set_text = function(t) { summary_data(t); output$summary_text <- renderText({ t }) }, attachments = if (is.null(att)) NULL else att$blocks)

        truncation_warning <- if (was_truncated) {
          tagList(
            tags$br(), tags$br(),
            tags$span(style = "color: #e67e22; font-weight: bold;",
                      "⚠️ Warning: this response was cut off because it hit the Max Tokens limit. ",
                      "It is likely incomplete (missing later chapters or a cut-off final entry). ",
                      "Increase Max Tokens in Editing Tool API Config and regenerate.")
          )
        } else {
          NULL
        }

        output$status <- renderUI({
          tags$div(class = if (was_truncated) "status-warning" else "status-success",
                   tags$i(class = if (was_truncated) "fa fa-exclamation-triangle" else "fa fa-check-circle"),
                   if (was_truncated) " Summary generated, but truncated" else " ✓ Summary generated successfully!",
                   tags$br(),
                   tags$small(sprintf("Generated %d characters", nchar(summary_text))),
                   truncation_warning)
        })

        shinyjs::hide("loading_spinner")

        if (was_truncated) {
          showNotification(
            "⚠️ Response was cut off (max_tokens reached) - the summary is likely incomplete. Increase Max Tokens and regenerate.",
            type = "warning", duration = 20
          )
        } else {
          showNotification("✓ Summary generated successfully!", type = "message")
        }

      }, error = function(e) {
        cat("❌ [generate_summary] call_claude() FAILED:", app_err_text(e), "\n")
        shinyjs::hide("loading_spinner")

        error_message <- app_err_text(e)

        # Provide helpful suggestions based on error type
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
                   } else {
                     NULL
                   })
        })

        showNotification(
          paste("Error:", error_message),
          type = "error",
          duration = 15
        )
      })
    })

    # Copy to bulk import
    observeEvent(input$copy_to_bulk, {
      if (nchar(summary_data()) > 0) {
        api_manager$set_pending_bulk_text_books(summary_data())
        # session is namespaced to this module; rootScope() is needed to
        # update the sidebarMenu input, which lives outside any module
        td_nav(session, "books_bulk_import")
        showNotification("✓ Summary copied to Bulk Import tab!", type = "message")
      } else {
        showNotification("No summary to copy. Generate first.", type = "warning")
      }
    })

    # Parse and upload direct
    bq_gate_observe(input, output, session, "parse_and_upload", source = function() summary_data(), suite = "books", cut_text = function() gen_cut_text(session), handler = function() {

      if (!api_manager$bq_authenticated) {
        showNotification("Please authenticate with BigQuery first!", type = "error")
        return()
      }

      if (nchar(summary_data()) == 0) {
        showNotification("No summary to upload. Generate first.", type = "warning")
        return()
      }

      output$status <- renderUI({
        tags$div(class = "status-info",
                 tags$i(class = "fa fa-spinner fa-spin"),
                 " Parsing and uploading...")
      })

      tryCatch({
        parsed_df <- parse_summary_text(summary_data())
        rows_uploaded <- api_manager$bq_insert_books(parsed_df)

        # ⭐ TRIGGER DATA REFRESH - notify other modules
        api_manager$trigger_state_update_books()

        output$status <- renderUI({
          tags$div(class = "status-success",
                   tags$i(class = "fa fa-check-circle"),
                   sprintf(" Successfully uploaded %d entries! Visualizations updated.", rows_uploaded))
        })

        showNotification(sprintf("✓ Uploaded %d entries!", rows_uploaded), type = "message")

      }, error = function(e) {
        output$status <- renderUI({
          tags$div(class = "status-error",
                   tags$i(class = "fa fa-times-circle"),
                   " Error: ", app_err_text(e))
        })
        showNotification(paste("Error:", app_err_text(e)), type = "error")
      })
    })

    # Download summary
    text_save_server("save_text", tab_id = id, spec = function() {
      .t <- paste(summary_data(), collapse = "\n")
      save_text_spec(.t, "Book summary")
    }, drive = "bns")

    # Default outputs
    output$summary_text <- renderText({ "" })
    output$status <- renderUI({ tags$div() })

  })
}
