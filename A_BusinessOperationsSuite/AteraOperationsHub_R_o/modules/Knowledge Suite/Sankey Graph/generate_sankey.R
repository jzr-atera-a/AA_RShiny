# modules/Sankey Graph/generate_sankey.R
# ---- module --------------------------------------------------------------------------------------
# id:           generate_sankey
# name:         Generate Sankey Graph
# label:        Generate Sankey
# icon:         magic
# description:  AI-powered Sankey flow diagram generation via the Editing Tool, rendered with D3's d3-sankey layout
# packages:     shiny, shinydashboard, shinyjs, DT
# api_required: claude
# api_optional: bigquery
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

generate_sankey_ui <- function(id) {   # 1.4.47: the standard boxes (R/hub_layout.R); input ids as before
  ns <- NS(id)
  hub_std(
    hub_box(ns("box_setup"), "Sankey setup", open = TRUE, sum = c(paste0(ns("category_select"), "+", ns("domain_select"), "+", ns("topic_select")), paste0("hubopt_model__", id)),
      hub_row("1 \u00b7 File this Sankey under", category_domain_topic_dropdown_ui(ns, grid = TRUE)),
      hub_row("2 \u00b7 Content options and model", hub_options_grid(id, latex = TRUE))),
    hub_box(ns("box_generate"), "Generate a Sankey Flow Diagram", open = TRUE, sum = c(ns("title_hint")),
      hub_info(tags$strong("How this works:"), " The Editing Tool decides which nodes exist, which column each sits in, ",
               "and each link's flow value - it never places anything on the canvas directly, and links may skip ",
               "ahead past intermediate columns. The actual layout (node heights, link curve widths) is computed ",
               "by the d3-sankey library from those raw values at render time, not by the Editing Tool or by this app."),
      hub_grid(cols = 2,
        sliderInput(ns("num_columns"), "Number of Columns (left-to-right stages):", min = 2, max = 12, value = 6, step = 1, width = "100%"),
        sliderInput(ns("num_initial_rows"), "Number of Initial Rows (starting streams in column 1):", min = 2, max = 20, value = 8, step = 1, width = "100%")),
      hub_note("Later columns can have a different number of nodes than this, as flows merge or split on their way across the diagram."),
      textInput(ns("title_hint"), "Sankey Title (optional):", width = "100%", placeholder = "Leave blank to let the Editing Tool choose one"),
      textAreaInput(ns("user_request"), "Describe the flow this Sankey should show: *", height = "120px", width = "100%",
                    placeholder = "e.g. Show electricity flow in the UK from generation sources (gas, wind, nuclear) through the grid to end users, including transmission losses"),
      hub_anim_strip(ns),
      hub_btns(
        actionButton(ns("generate"), "Generate Sankey", icon = icon("magic"), class = "btn-primary btn-lg"),
        actionButton(ns("copy_to_bulk"), "Copy to Bulk Import", icon = icon("arrow-right"), class = "btn-info btn-lg"),
        actionButton(ns("parse_and_upload"), "Parse & Preview, then Upload", icon = icon("cloud-upload-alt"), class = "btn-success btn-lg")),
      div(actionButton(ns("repair_links"), "Ask the Editing Tool to add the missing links", icon = icon("link"), class = "btn-warning")),
      uiOutput(ns("sankey_check"))),
    hub_box(ns("box_data"), "Generated node / link rows (editable text)", open = TRUE, lines = ns("sankey_text_edit"),
      div(id = ns("loading_spinner"), style = "display: none; text-align: center; padding: 20px;",
          icon("spinner", class = "fa-spin fa-3x"), h4("Generating... This may take 20-60 seconds.")),
      hub_note("Review & edit (re-parse after any manual fix)."),
      textAreaInput(ns("sankey_text_edit"), NULL, height = "350px", width = "100%",
                    placeholder = "Generated node/link rows will appear here - editable before upload."),
      div(actionButton(ns("reparse"), "Re-Parse & Update Preview", icon = icon("sync"), class = "btn-default")),
      htmlOutput(ns("status"))),
    hub_box(ns("box_visual"), "Preview", open = TRUE,
      hub_note("The parsed rows. 'Save, draw & export' draws the Sankey in Sankey Flows > Visualise and saves it as HTML, PDF and PNG; the Saved Sankeys box below opens any saved one there."),
      DT::dataTableOutput(ns("preview_table")),
      hub_sub("Save text", open = FALSE, icon_name = "file-lines", text_save_ui(ns("save_text"), "Save text"))),
    hub_box(ns("box_saved"), "Saved Sankeys", open = TRUE, sum = hub_saved_sum(ns), hub_saved_ui(ns, "Sankey")))
}

# ==== Server =======================================================================================

generate_sankey_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    hub_saved_server(input, output, session, api_manager, "sankey")   # 1.4.47: the Saved Sankeys box

    parsed_preview <- reactiveVal(NULL)
    current_sankey_id <- reactiveVal(NULL)

    cat_dom_topic_react <- setup_category_domain_topic_cascade(
      input, output, session, api_manager,
      taxonomy_method = "bq_get_sankey_taxonomy",
      empty_taxonomy_method = "empty_sankey_taxonomy",
      state_trigger_field = "state_trigger_sankey"
    )

    run_parse_preview <- function(text, quiet = FALSE) {
      if (trimws(text) == "") {
        parsed_preview(NULL)
        output$preview_table <- DT::renderDataTable({})
        return(invisible(NULL))
      }
      cdt <- cat_dom_topic_react()
      tryCatch({
        sky_id <- current_sankey_id() %||% generate_new_sankey_id(cdt$topic)
        current_sankey_id(sky_id)

        df <- parse_sankey_text(text, sankey_id = sky_id, is_template = FALSE, created_by = "claude_agent")
        parsed_preview(df)
        output$preview_table <- DT::renderDataTable({
          DT::datatable(df[, c("row_kind", "component_ref", "column_index", "sequence_order",
                                "label_text", "source_ref", "target_ref", "value_numeric", "unit_label")],
                       options = list(pageLength = 12, scrollX = TRUE), rownames = FALSE)
        })
        chk <- check_sankey_rows(df)
        output$sankey_check <- renderUI(if (length(chk$errors)) tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"),
          sprintf(" The Sankey has %d problem(s) - upload is blocked until they are fixed:", length(chk$errors)), tags$ul(lapply(chk$errors, tags$li))))
        if (!quiet) {
          node_count <- sum(df$row_kind == "node")
          link_count <- sum(df$row_kind == "link")
          output$status <- renderUI({
            tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"),
                     sprintf(" Parsed %d node(s) and %d link(s) across %d columns (%s / %s / %s)",
                             node_count, link_count, df$num_columns[1], df$category[1], df$domain[1], df$topic[1]))
          })
        }
      }, error = function(e) {
        parsed_preview(NULL)
        output$preview_table <- DT::renderDataTable({})
        if (!quiet) {
          output$status <- renderUI({
            tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Parse issue (blocking): ", app_err_text(e))
          })
        }
      })
    }

    observeEvent(input$generate, {

      if (!api_manager$claude_authenticated) {
        showNotification("Please configure and save Editing Tool API credentials first!", type = "error", duration = 10)
        return()
      }
      cdt <- cat_dom_topic_react()
      if (nchar(cdt$category) == 0) { showNotification("Please select or enter a Category!", type = "error"); return() }
      if (nchar(cdt$domain) == 0) { showNotification("Please select or enter a Domain!", type = "error"); return() }
      if (nchar(cdt$topic) == 0) { showNotification("Please select or enter a Topic!", type = "error"); return() }
      if (nchar(trimws(input$user_request %||% "")) == 0) { showNotification("Please describe the flow!", type = "error"); return() }

      new_sky_id <- generate_new_sankey_id(cdt$topic)
      current_sankey_id(new_sky_id)

      shinyjs::show("loading_spinner")
      updateTextAreaInput(session, "sankey_text_edit", value = "")

      progress_msg <- reactiveVal("Initializing...")
      output$status <- renderUI({
        tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " ", progress_msg())
      })

      title_hint <- trimws(input$title_hint %||% "")
      num_columns <- input$num_columns
      num_initial_rows <- input$num_initial_rows
      # 1.4.21: say so when both sliders are still at their starting values (6 columns, 8 rows) - not a block
      if (identical(as.integer(num_columns), 6L) && identical(as.integer(num_initial_rows), 8L))
        showNotification("The sliders are at their starting values: 6 columns and 8 starting rows. If your flow needs another shape, change them and press Generate again.",
                         type = "warning", duration = 10)

      prompt <- generate_sankey_prompt(
        category = cdt$category, domain = cdt$domain, topic = cdt$topic,
        title_hint = title_hint, num_columns = num_columns, num_initial_rows = num_initial_rows,
        user_request = input$user_request
      )

      # ---- DEBUG: everything about this generation request ----
      cat("========================================================\n")
      cat("🧠 [Sankey Graph][DEBUG] Requesting Sankey generation from the Editing Tool\n")
      cat(sprintf("    sankey_id       : %s\n", new_sky_id))
      cat(sprintf("    num_columns     : %d\n", num_columns))
      cat(sprintf("    num_initial_rows: %d\n", num_initial_rows))
      cat(sprintf("    category        : %s\n", cdt$category))
      cat(sprintf("    domain          : %s\n", cdt$domain))
      cat(sprintf("    topic           : %s\n", cdt$topic))
      cat(sprintf("    title_hint      : %s\n", ifelse(nchar(title_hint) > 0, title_hint, "(none - the Editing Tool will choose)")))
      cat(sprintf("    user_request    : %s\n", input$user_request))
      cat(sprintf("    prompt_length   : %d characters\n", nchar(prompt)))
      cat(sprintf("    claude_model    : %s\n", api_manager$claude_model))
      cat("========================================================\n")

      tryCatch({
        progress_msg("Generating (this may take 20-60 seconds)...")

        t0 <- Sys.time()
        response_text <- api_manager$call_claude(
          prompt = prompt,
          progress_callback = function(msg) { progress_msg(msg) }
        )
        elapsed <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
        was_truncated <- claude_incomplete(response_text)

        sankey_text <- overwrite_sankey_header(
          response_text, num_columns, num_initial_rows, cdt$category, cdt$domain, cdt$topic,
          title_override = if (nchar(title_hint) > 0) title_hint else NULL
        )

        # ---- DEBUG: what came back ----
        cat("--------------------------------------------------------\n")
        cat("🧠 [Sankey Graph][DEBUG] the Editing Tool generation complete\n")
        cat(sprintf("    elapsed_seconds : %s\n", elapsed))
        cat(sprintf("    response_chars  : %d\n", nchar(response_text)))
        cat(sprintf("    truncated       : %s\n", was_truncated))
        cat(sprintf("    delimiter_check : contains '%s'? %s\n",
                    SANKEY_ITEM_SEP, grepl(SANKEY_ITEM_SEP, sankey_text, fixed = TRUE)))
        cat("--------------------------------------------------------\n")

        updateTextAreaInput(session, "sankey_text_edit", value = sankey_text)
        gen_track_set(session, api_manager, response_text, prompt, sankey_text, get_text = function() isolate(input$sankey_text_edit), set_text = function(t) updateTextAreaInput(session, "sankey_text_edit", value = t))
        shinyjs::hide("loading_spinner")

        run_parse_preview(sankey_text, quiet = TRUE)

        truncation_note <- if (was_truncated) {
          tagList(tags$br(), tags$span(style = "color: #f39c12;",
                                        "⚠️ Response truncated - increase Max Tokens and try again"))
        } else NULL

        output$status <- renderUI({
          tags$div(class = if (was_truncated) "status-warning" else "status-success",
                   tags$i(class = if (was_truncated) "fa fa-exclamation-triangle" else "fa fa-check-circle"),
                   " ✓ Sankey generated!", truncation_note)
        })
        showNotification("✓ Sankey generated!", type = "message")

      }, error = function(e) {
        shinyjs::hide("loading_spinner")
        error_message <- app_err_text(e)
        cat(sprintf("❌ [Sankey Graph][DEBUG] Generation failed: %s\n", error_message))
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Generation Failed",
                   tags$br(), tags$strong("Error: "), tags$small(error_message))
        })
        showNotification(paste("Error:", error_message), type = "error", duration = 15)
      })
    })

    observeEvent(input$reparse, {
      run_parse_preview(input$sankey_text_edit)
    })

    observeEvent(input$copy_to_bulk, {
      current_text <- input$sankey_text_edit
      if (nchar(trimws(current_text %||% "")) > 0) {
        api_manager$set_pending_bulk_text_sankey(current_text)
        td_nav(session, "sankey_bulk_import")
        showNotification("✓ Sankey copied to Bulk Import tab!", type = "message")
      } else {
        showNotification("No Sankey to copy. Generate one first.", type = "warning")
      }
    })

    bq_gate_observe(input, output, session, "parse_and_upload", source = function() input$sankey_text_edit, suite = "sankey", cut_text = function() gen_cut_text(session), handler = function() {
      if (!api_manager$bq_authenticated) { showNotification("Please authenticate with BigQuery first!", type = "error"); return() }

      current_text <- input$sankey_text_edit
      if (nchar(trimws(current_text %||% "")) == 0) { showNotification("No Sankey to upload. Generate one first.", type = "warning"); return() }

      output$status <- renderUI({
        tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " Parsing and uploading...")
      })

      cdt <- cat_dom_topic_react()
      tryCatch({
        sky_id <- current_sankey_id() %||% generate_new_sankey_id(cdt$topic)
        parsed_df <- parse_sankey_text(current_text, sankey_id = sky_id, is_template = FALSE, created_by = "claude_agent")
        chk <- check_sankey_rows(parsed_df)
        if (length(chk$errors)) {
          output$status <- renderUI(tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"),
            sprintf(" The Sankey has %d problem(s) - nothing was uploaded:", length(chk$errors)), tags$ul(lapply(chk$errors, tags$li))))
          for (e in chk$errors) showNotification(e, type = "error", duration = 12)
          return()
        }
        for (w in chk$warnings) showNotification(w, type = "warning")
        rows_uploaded <- api_manager$bq_insert_sankey(parsed_df)

        output$status <- renderUI({
          tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"),
                   sprintf(" Successfully uploaded %d row(s)! Sankey ID: %s", rows_uploaded, sky_id))
        })
        showNotification(sprintf("✓ Uploaded %d row(s)!", rows_uploaded), type = "message")

      }, error = function(e) {
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Error: ", app_err_text(e))
        })
        showNotification(paste("Error:", app_err_text(e)), type = "error")
      })
    })


    # "Ask the Editing Tool to add the missing links": sends the text and its problems, puts the repaired text back.
    observeEvent(input$repair_links, {
      txt <- input$sankey_text_edit %||% ""
      chk <- tryCatch(check_sankey_rows(parse_sankey_text(txt, sankey_id = "check")), error = function(e) list(errors = paste("Cannot repair:", app_err_text(e))))
      if (!length(chk$errors)) return(showNotification("Nothing to repair - every node is linked.", type = "message"))
      if (!isTRUE(api_manager$claude_authenticated)) return(showNotification("Please configure the Editing Tool API first.", type = "error"))
      nid <- showNotification("Asking the Editing Tool to add the missing links...", duration = NULL)
      r <- tryCatch(hub_quiet(api_manager$call_claude(sankey_repair_prompt(txt, chk))), error = function(e) e)
      removeNotification(nid)
      if (inherits(r, "error")) return(showNotification(paste("Repair failed:", app_err_text(r)), type = "error", duration = 12))
      if (claude_incomplete(r)) return(showNotification(claude_incomplete_note(r), type = "error", duration = 15))
      updateTextAreaInput(session, "sankey_text_edit", value = as.character(r))
      chk2 <- tryCatch(check_sankey_rows(parse_sankey_text(as.character(r), sankey_id = "check")), error = function(e) list(errors = app_err_text(e)))
      if (length(chk2$errors)) showNotification(paste("Still to fix:", paste(chk2$errors, collapse = " | ")), type = "warning", duration = 15)
      else showNotification("Repaired: every node is linked now. Parse it again, then preview and upload.", type = "message", duration = 10)
    })

    text_save_server("save_text", tab_id = id, spec = function() {
      .t <- paste(input$sankey_text_edit %||% "", collapse = "\n")
      save_text_spec(.t, "Sankey flow (generated)")
    }, drive = "bns")

    output$status <- renderUI({ tags$div() })
    output$preview_table <- DT::renderDataTable({})

  })
}
