# modules/Six Sigma Analysis/generate_sixsigma.R
# ---- module --------------------------------------------------------------------------------------
# id:           generate_sixsigma
# name:         Generate Six Sigma Diagram
# label:        Generate Diagram
# icon:         magic
# description:  AI-powered Six Sigma diagram generation (Fishbone, Pareto, Control Chart, CTQ Tree, FMEA, etc.) via the Editing Tool
# packages:     shiny, shinydashboard, shinyjs, DT
# api_required: claude
# api_optional: bigquery
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

generate_sixsigma_ui <- function(id) {   # 1.4.47: the standard boxes (R/hub_layout.R); input ids as before
  ns <- NS(id)
  hub_std(
    hub_box(ns("box_setup"), "Diagram setup", open = TRUE,
            sum = c(ns("diagram_group_select"), ns("diagram_type_select"), paste0(ns("category_select"), "+", ns("domain_select"), "+", ns("topic_select")), paste0("hubopt_model__", id)),
      hub_row("1 \u00b7 DMAIC phase and tool",
        hub_grid(cols = 2, sixsigma_group_dropdown_ui(ns), sixsigma_type_dropdown_ui(ns)),
        hub_note(tags$strong("Diagram Group"), " = which DMAIC phase this tool belongs to. ", tags$strong("Diagram Type"), " = the specific Six Sigma tool.")),
      hub_row("2 \u00b7 File this diagram under",
        hub_note(tags$strong("Category"), " = broad life domain. ", tags$strong("Domain"), " = subject area. ", tags$strong("Topic"), " = the specific subject."),
        category_domain_topic_dropdown_ui(ns, grid = TRUE)),
      hub_row("3 \u00b7 Content options and model", hub_options_grid(id, latex = TRUE))),
    hub_box(ns("box_generate"), "Generate a Six Sigma Diagram", open = TRUE, sum = c(ns("title_hint")),
      hub_info(tags$strong("How this works:"), " The Editing Tool never places elements on the canvas or does the maths - it ",
               "only fills in labels, causes, and raw values. Cumulative percentages, control limits, RPN scores, ",
               "and Pugh totals are always calculated by the app itself, never trusted to the AI."),
      textInput(ns("title_hint"), "Diagram Title (optional):", width = "100%", placeholder = "Leave blank to let the Editing Tool choose one"),
      textAreaInput(ns("user_request"), "Describe the process/problem this diagram should cover: *", height = "120px", width = "100%",
                    placeholder = "e.g. Investigate why our cereal boxes have inconsistent fill weight"),
      hub_anim_strip(ns),
      hub_btns(
        actionButton(ns("generate"), "Generate Diagram", icon = icon("magic"), class = "btn-primary btn-lg"),
        actionButton(ns("copy_to_bulk"), "Copy to Bulk Import", icon = icon("arrow-right"), class = "btn-info btn-lg"),
        actionButton(ns("parse_and_upload"), "Parse & Preview, then Upload", icon = icon("cloud-upload-alt"), class = "btn-success btn-lg"))),
    hub_box(ns("box_data"), "Generated component rows (editable text)", open = TRUE, lines = ns("diagram_text_edit"),
      div(id = ns("loading_spinner"), style = "display: none; text-align: center; padding: 20px;",
          icon("spinner", class = "fa-spin fa-3x"), h4("Generating... This may take 20-60 seconds.")),
      hub_note("Review & edit (re-parse after any manual fix)."),
      textAreaInput(ns("diagram_text_edit"), NULL, height = "350px", width = "100%",
                    placeholder = "Generated component rows will appear here - editable before upload."),
      div(actionButton(ns("reparse"), "Re-Parse & Update Preview", icon = icon("sync"), class = "btn-default")),
      htmlOutput(ns("status")), uiOutput(ns("hub_quality"))),
    hub_box(ns("box_visual"), "Preview", open = TRUE,
      hub_note("The parsed rows. 'Save, draw & export' draws the diagram in Six Sigma > Visualise and saves it as HTML, PDF and PNG; the Saved diagrams box below opens any saved one there."),
      DT::dataTableOutput(ns("preview_table")),
      hub_sub("Save text", open = FALSE, icon_name = "file-lines", text_save_ui(ns("save_text"), "Save text"))),
    hub_box(ns("box_saved"), "Saved diagrams", open = TRUE, sum = hub_saved_sum(ns), hub_saved_ui(ns, "Diagram")))
}

# ==== Server =======================================================================================

generate_sixsigma_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    hub_saved_server(input, output, session, api_manager, "sixsigma")   # 1.4.47: the Saved diagrams box

    parsed_preview <- reactiveVal(NULL)
    current_diagram_id <- reactiveVal(NULL)

    cat_dom_topic_react <- setup_category_domain_topic_cascade(
      input, output, session, api_manager,
      taxonomy_method = "bq_get_sixsigma_taxonomy",
      empty_taxonomy_method = "empty_sixsigma_taxonomy",
      state_trigger_field = "state_trigger_sixsigma"
    )
    setup_sixsigma_group_type_cascade(input, output, session)

    # Tool Recommender -> Generate Six Sigma Diagram handoff: when a
    # recommended tool's name is clicked on the Tool Recommender tab, its
    # diagram_type id is stored on api_manager and the user is switched
    # to this tab. This observer picks that up and auto-selects both the
    # Group and Type dropdowns to match, setting both explicitly in one
    # pass rather than relying on setup_sixsigma_group_type_cascade's own
    # group-change observer to fill in Type's choices on a later reactive
    # flush (that observer never passes `selected=`, so it's still safe
    # for it to also fire afterward - it preserves whatever this observer
    # already selected rather than clearing it).
    observeEvent(api_manager$pending_sixsigma_selection(), {
      dtype <- api_manager$pending_sixsigma_selection()
      if (is.null(dtype) || !dtype %in% SIXSIGMA_ALL_TYPES) return()

      grp <- names(which(sapply(SIXSIGMA_TYPES_BY_GROUP, function(x) dtype %in% x)))[1]
      if (is.null(grp) || is.na(grp)) return()

      cat(sprintf("🎯 [Six Sigma Analysis][DEBUG] Auto-selecting recommended tool: %s (group: %s)\n", dtype, grp))

      updateSelectInput(session, "diagram_group_select",
                        choices = setNames(SIXSIGMA_GROUPS, SIXSIGMA_GROUP_LABELS[SIXSIGMA_GROUPS]), selected = grp)
      types <- SIXSIGMA_TYPES_BY_GROUP[[grp]]
      updateSelectInput(session, "diagram_type_select",
                        choices = setNames(types, hub_q_label(types, SIXSIGMA_TYPE_LABELS[types])), selected = dtype)

      # Consume it so revisiting this tab later doesn't keep re-forcing
      # the same selection over the user's own subsequent manual changes.
      api_manager$set_pending_sixsigma_selection(NULL)
    }, ignoreNULL = TRUE, ignoreInit = TRUE)

    run_parse_preview <- function(text, quiet = FALSE) {
      if (trimws(text) == "") {
        parsed_preview(NULL)
        output$preview_table <- DT::renderDataTable({})
        return(invisible(NULL))
      }
      cdt <- cat_dom_topic_react()
      tryCatch({
        diag_id <- current_diagram_id() %||% generate_new_sixsigma_id(cdt$topic)
        current_diagram_id(diag_id)

        df <- parse_sixsigma_text(text, diagram_id = diag_id, is_template = FALSE, created_by = "claude_agent")
        parsed_preview(df)
        output$preview_table <- DT::renderDataTable({
          DT::datatable(df[, c("component_type", "layout_role", "grid_row", "grid_col",
                                "sequence_order", "label_text", "sub_text", "items_packed")],
                       options = list(pageLength = 10, scrollX = TRUE), rownames = FALSE)
        })
        if (!quiet) {
          output$status <- renderUI({
            tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"),
                     sprintf(" Parsed %d component row(s) (%s / %s / %s / %s / %s)",
                             nrow(df), df$diagram_type[1], df$diagram_group[1], df$category[1], df$domain[1], df$topic[1]))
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
      if (is.null(input$diagram_type_select) || nchar(input$diagram_type_select) == 0) {
        showNotification("Please select a Diagram Type!", type = "error"); return()
      }
      if (nchar(trimws(input$user_request %||% "")) == 0) { showNotification("Please describe the process/problem!", type = "error"); return() }

      new_diag_id <- generate_new_sixsigma_id(cdt$topic)
      current_diagram_id(new_diag_id)

      shinyjs::show("loading_spinner")
      updateTextAreaInput(session, "diagram_text_edit", value = "")

      progress_msg <- reactiveVal("Initializing...")
      output$status <- renderUI({
        tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " ", progress_msg())
      })

      title_hint <- hub_clean_title(input$title_hint)
      diagram_type <- input$diagram_type_select
      diagram_group <- input$diagram_group_select

      prompt <- generate_sixsigma_prompt(
        diagram_type = diagram_type,
        diagram_group = diagram_group,
        category = cdt$category,
        domain = cdt$domain,
        topic = cdt$topic,
        title_hint = title_hint,
        user_request = input$user_request
      )

      # ---- DEBUG: everything about this generation request, printed to
      #     the console every time a new diagram is generated via Claude. --
      cat("========================================================\n")
      cat("🧠 [Six Sigma Analysis][DEBUG] Requesting diagram generation from the Editing Tool\n")
      cat(sprintf("    diagram_id      : %s\n", new_diag_id))
      cat(sprintf("    diagram_type    : %s (group: %s)\n", diagram_type, diagram_group))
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
        # Hub quality gate: parse and check the reply, one automatic repair call, problems shown before saving
        if (exists("hub_validate_repair")) {
          response_text <- hub_validate_repair(response_text, diagram_type, prompt,
            parse_fn = function(t) parse_sixsigma_text(t, diagram_id = "check", is_template = FALSE, created_by = "claude_agent"),
            call_fn = function(pr) api_manager$call_claude(prompt = pr, progress_callback = function(msg) progress_msg(msg)),
            progress = function(msg) progress_msg(msg))
          hub_gate <- list(p = attr(response_text, "hub_problems"), r = isTRUE(attr(response_text, "hub_repaired")))
          output$hub_quality <- renderUI(hub_problems_ui(hub_gate$p, hub_gate$r))
        }
        elapsed <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
        was_truncated <- claude_incomplete(response_text)

        diagram_text <- overwrite_sixsigma_header(
          response_text, diagram_type, diagram_group, cdt$category, cdt$domain, cdt$topic,
          title_override = if (nchar(title_hint) > 0) title_hint else NULL
        )

        # ---- DEBUG: what came back, before any parsing happens ----------
        cat("--------------------------------------------------------\n")
        cat("🧠 [Six Sigma Analysis][DEBUG] the Editing Tool generation complete\n")
        cat(sprintf("    elapsed_seconds : %s\n", elapsed))
        cat(sprintf("    response_chars  : %d\n", nchar(response_text)))
        cat(sprintf("    truncated       : %s\n", was_truncated))
        cat(sprintf("    delimiter_check : contains '%s'? %s\n",
                    SS_ITEM_SEP, grepl(SS_ITEM_SEP, diagram_text, fixed = TRUE)))
        cat(sprintf("    arithmetic_check: response contains a literal pct sign (possible cumulative-pct leakage)? %s\n",
                    grepl("%", response_text, fixed = TRUE)))
        cat("--------------------------------------------------------\n")

        # 1.4.48 (owner): nothing may be cut with "..." - draw it once in memory; any text that does not fit goes back to Claude to shorten
        diagram_text <- hub_fit_warn(hub_fit_reply(diagram_text, function(t) render_sixsigma(parse_sixsigma_text(t, "fit_check"), diagram_type), hub_ask_fn(api_manager), say = progress_msg))
        updateTextAreaInput(session, "diagram_text_edit", value = diagram_text)
        gen_track_set(session, api_manager, response_text, prompt, diagram_text, get_text = function() isolate(input$diagram_text_edit), set_text = function(t) updateTextAreaInput(session, "diagram_text_edit", value = t))
        shinyjs::hide("loading_spinner")

        run_parse_preview(diagram_text, quiet = TRUE)

        truncation_note <- if (was_truncated) {
          tagList(tags$br(), tags$span(style = "color: #f39c12;",
                                        "⚠️ Response truncated - increase Max Tokens and try again"))
        } else NULL

        output$status <- renderUI({
          tags$div(class = if (was_truncated) "status-warning" else "status-success",
                   tags$i(class = if (was_truncated) "fa fa-exclamation-triangle" else "fa fa-check-circle"),
                   " ✓ Diagram generated!", truncation_note)
        })
        showNotification("✓ Diagram generated!", type = "message")

      }, error = function(e) {
        shinyjs::hide("loading_spinner")
        error_message <- app_err_text(e)
        cat(sprintf("❌ [Six Sigma Analysis][DEBUG] Generation failed: %s\n", error_message))
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Generation Failed",
                   tags$br(), tags$strong("Error: "), tags$small(error_message))
        })
        showNotification(paste("Error:", error_message), type = "error", duration = 15)
      })
    })

    observeEvent(input$reparse, {
      run_parse_preview(input$diagram_text_edit)
    })

    observeEvent(input$copy_to_bulk, {
      current_text <- input$diagram_text_edit
      if (nchar(trimws(current_text %||% "")) > 0) {
        api_manager$set_pending_bulk_text_sixsigma(current_text)
        td_nav(session, "sixsigma_bulk_import")
        showNotification("✓ Diagram copied to Bulk Import tab!", type = "message")
      } else {
        showNotification("No diagram to copy. Generate one first.", type = "warning")
      }
    })

    bq_gate_observe(input, output, session, "parse_and_upload", source = function() input$diagram_text_edit, suite = "sixsigma", cut_text = function() gen_cut_text(session), handler = function() {
      if (!api_manager$bq_authenticated) { showNotification("Please authenticate with BigQuery first!", type = "error"); return() }

      current_text <- input$diagram_text_edit
      if (nchar(trimws(current_text %||% "")) == 0) { showNotification("No diagram to upload. Generate one first.", type = "warning"); return() }

      output$status <- renderUI({
        tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " Parsing and uploading...")
      })

      cdt <- cat_dom_topic_react()
      tryCatch({
        diag_id <- current_diagram_id() %||% generate_new_sixsigma_id(cdt$topic)
        parsed_df <- parse_sixsigma_text(current_text, diagram_id = diag_id, is_template = FALSE, created_by = "claude_agent")
        parsed_df$anim_spec <- { ho <- hub_opts_now(session); hub_anim_spec(parsed_df$diagram_type[1], !identical(ho$anim, FALSE), ho$anim_speed %||% 1) }
        rows_uploaded <- api_manager$bq_insert_sixsigma(parsed_df)

        output$status <- renderUI({
          tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"),
                   sprintf(" Successfully uploaded %d component row(s)! Diagram ID: %s", rows_uploaded, diag_id))
        })
        showNotification(sprintf("✓ Uploaded %d component row(s)!", rows_uploaded), type = "message")

      }, error = function(e) {
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Error: ", app_err_text(e))
        })
        showNotification(paste("Error:", app_err_text(e)), type = "error")
      })
    })

    text_save_server("save_text", tab_id = id, spec = function() {
      .t <- paste(input$diagram_text_edit %||% "", collapse = "\n")
      save_text_spec(.t, "Six Sigma diagram (generated)")
    }, drive = "bns")

    output$status <- renderUI({ tags$div() })
    output$preview_table <- DT::renderDataTable({})

  })
}
