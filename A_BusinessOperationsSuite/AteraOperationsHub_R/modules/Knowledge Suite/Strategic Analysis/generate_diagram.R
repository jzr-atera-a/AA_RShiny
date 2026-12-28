# modules/Strategic Analysis/generate_diagram.R
# ---- module --------------------------------------------------------------------------------------
# id:           generate_diagram
# name:         Generate Diagram
# icon:         magic
# description:  AI-powered strategy diagram generation (SWOT, PESTEL, Five Forces, etc.) via the Editing Tool
# packages:     shiny, shinydashboard, shinyjs, DT
# api_required: claude
# api_optional: bigquery
# --------------------------------------------------------------------------------------------------

# ==== UI ===========================================================================================

generate_diagram_ui <- function(id) {   # 1.4.47: the standard boxes (R/hub_layout.R); input ids as before
  ns <- NS(id)
  hub_std(
    hub_box(ns("box_setup"), "Diagram setup", open = TRUE,
            sum = c(ns("diagram_group_select"), ns("diagram_type_select"), paste0(ns("category_select"), "+", ns("domain_select"), "+", ns("topic_select")), paste0("hubopt_model__", id)),
      hub_row("1 \u00b7 Diagram group and framework",
        hub_grid(cols = 2, diagram_group_dropdown_ui(ns), diagram_type_dropdown_ui(ns)),
        hub_note(tags$strong("Diagram Group"), " = the strategic lens (e.g. Competitive Positioning). ", tags$strong("Framework"),
                 " = the specific named diagram (e.g. BCG Matrix). Not sure which Framework fits? Check the Tool Guide tab first.")),
      hub_row("2 \u00b7 File this diagram under",
        hub_note(tags$strong("Category"), " = broad life domain (e.g. Business, Personal Life, Health). ", tags$strong("Domain"),
                 " = subject area (e.g. Manufacturing Quality, Tech Startups). ", tags$strong("Topic"), " = the specific subject."),
        category_domain_topic_dropdown_ui(ns, grid = TRUE)),
      hub_row("3 \u00b7 Content options and model", hub_options_grid(id, latex = TRUE))),
    hub_box(ns("box_generate"), "Generate a Strategy Diagram", open = TRUE, sum = c(ns("title_hint")),
      hub_info(tags$strong("How this works:"), " The Editing Tool never places elements on the canvas directly - it only ",
               "fills in labels, bullets, and structural slots (which grid cell, which quadrant, which position ",
               "in a sequence). The renderer computes actual layout, so nothing overlaps."),
        # Rules Table options - only shown when that framework is selected
        conditionalPanel(
          condition = sprintf("input['%s'] == 'rules_table'", ns("diagram_type_select")),
          div(class = "well",
              tags$strong("Rules Table options"),
              fluidRow(
                column(4, numericInput(ns("rules_count"), "Number of rules:", value = 6, min = 2, max = 15, step = 1)),
                column(4, textInput(ns("rules_outcome"), "Critical outcome wanted:",
                                    placeholder = "e.g., Both people want a second date")),
                column(4, textInput(ns("rules_reference"), "Book or online resource to follow (optional):",
                                    placeholder = "e.g., Never Split the Difference"))
              ))
        ),
        conditionalPanel(
          condition = sprintf("input['%s'] == 'decision_tree'", ns("diagram_type_select")),
          dt_settings_ui(ns)
        ),
        # 1.4.28: Venn diagram options - only shown when that framework is selected
        conditionalPanel(
          condition = sprintf("input['%s'] == 'venn_diagram'", ns("diagram_type_select")),
          div(class = "well",
              tags$strong("Venn diagram options"),
              fluidRow(
                column(3, sliderInput(ns("venn_sets"), "Number of circles (sets):", min = 2, max = 8, value = 3, step = 1)),
                column(5, textAreaInput(ns("venn_circles"), "What each circle represents (optional):", rows = 3,
                                        placeholder = "e.g., Technology (feasibility); Business (viability); Human values (desirability)")),
                column(4, textAreaInput(ns("venn_criteria"), "Criteria for the overlaps (optional):", rows = 3,
                                        placeholder = "e.g., the centre = design innovation: feasible, viable and desirable at once"))
              ),
              p(style = "font-size: 12px; color: #555; margin: 0;",
                "The app draws the circles and puts each overlap in its real place; with 4 or more circles not every combination has its own area, so the table under the diagram lists every overlap."))
        ),
        # 1.4.29: Spider / radar options - only shown when that framework is selected
        conditionalPanel(
          condition = sprintf("input['%s'] == 'spider_chart'", ns("diagram_type_select")),
          div(class = "well",
              tags$strong("Spider / radar options"),
              fluidRow(
                column(3, sliderInput(ns("spider_axes"), "Number of axes:", min = 3, max = 16, value = 8, step = 1)),
                column(5, textAreaInput(ns("spider_axis_list"), "The axes / criteria (optional):", rows = 3,
                                        placeholder = "e.g., Price; Quality; Delivery speed; Service; Brand; Range; Digital; Sustainability")),
                column(4, textAreaInput(ns("spider_profiles"), "What to compare (optional):", rows = 3,
                                        placeholder = "e.g., Our company (subject); Competitor A; Competitor B; Target for 2027"))
              ),
              p(style = "font-size: 12px; color: #555; margin: 0;",
                "Each axis keeps its own scale (and can be 'lower is better'); the app turns every value into 0-100, weights the axes and works out the overall scores, strengths, weaknesses and gaps."))
        ),
        # Hard Decision Questions Wheel options - only shown when that framework is selected
        conditionalPanel(
          condition = sprintf("input['%s'] == 'decision_questions_wheel'", ns("diagram_type_select")),
          div(class = "well",
              tags$strong("Hard Decision Questions Wheel options"),
              p(style = "font-size: 12.5px; color: #555; margin: 4px 0 8px;",
                "The 20 questions and their four angles (Problem & Purpose, Facts & Options, Risks & Costs, People & Action) ",
                "are fixed. The Editing Tool answers each one for your decision, marks it clear, partly answered or open, ",
                "and gives a verdict. Describe the decision below; the more facts you give, the fewer questions stay open. ",
                "Each slice of the wheel opens a pop-up with more context."),
              fluidRow(
                column(5, textInput(ns("qw_options"), "Options being considered (optional):",
                                    placeholder = "e.g., keep the memory business, exit it, or sell it")),
                column(3, textInput(ns("qw_deadline"), "Decision deadline (optional):", placeholder = "e.g., end of Q1")),
                column(4, textInput(ns("qw_decider"), "Who is deciding (optional):", placeholder = "e.g., CEO with board approval"))
              ),
              actionButton(ns("qw_template"), "Load Blank Wheel (answer it yourself)", icon = icon("chart-pie"), class = "btn-default btn-sm")
          )
        ),
        textInput(ns("title_hint"), "Diagram Title (optional):", width = "100%",
                  placeholder = "Leave blank to let the Editing Tool choose one"),
        textAreaInput(ns("user_request"), "Describe what you want the diagram to cover: *", height = "120px", width = "100%",
                      placeholder = "e.g. Build a SWOT for whether we should acquire Competitor X"),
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
      hub_note("The parsed rows. 'Save, draw & export' draws the diagram in Strategic Analysis > Visualise and saves it as HTML, PDF and PNG; the Saved diagrams box below opens any saved one there."),
      DT::dataTableOutput(ns("preview_table")),
      # Hard Decision Questions Wheel only: live preview of the parsed text, with the clickable pop-ups
      conditionalPanel(condition = sprintf("input['%s'] == 'decision_questions_wheel'", ns("diagram_type_select")),
        hub_sub("Wheel preview (click a slice for more context)", open = TRUE, icon_name = "chart-pie", uiOutput(ns("qw_preview")))),
      # Decision trees only: edit every node and see expected values, risk and critical probabilities
      conditionalPanel(condition = sprintf("input['%s'] == 'decision_tree'", ns("diagram_type_select")), dt_workbench_ui(ns)),
      hub_sub("Save text", open = FALSE, icon_name = "file-lines", text_save_ui(ns("save_text"), "Save text"))),
    hub_box(ns("box_saved"), "Saved diagrams", open = TRUE, sum = hub_saved_sum(ns), hub_saved_ui(ns, "Diagram")))
}

# ==== Server =======================================================================================

generate_diagram_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    hub_saved_server(input, output, session, api_manager, "diagram")   # 1.4.47: the Saved diagrams box

    parsed_preview <- reactiveVal(NULL)
    current_diagram_id <- reactiveVal(NULL)

    # Shared 3-level Category -> Domain -> Topic cascade (same helper Mind
    # Map/Knowledge Graph's Generate tabs use), backed by this suite's own
    # taxonomy/state trigger.
    cat_dom_topic_react <- setup_category_domain_topic_cascade(
      input, output, session, api_manager,
      taxonomy_method = "bq_get_diagram_taxonomy",
      empty_taxonomy_method = "empty_diagram_taxonomy",
      state_trigger_field = "state_trigger_diagram"
    )

    # Independent Diagram Group -> Framework cascade (which strategic lens,
    # then which of the ~29 specific named frameworks within it).
    setup_diagram_group_type_cascade(input, output, session)

    # Tool Recommender -> Generate Diagram handoff: when a recommended
    # framework's name is clicked on the Tool Recommender tab, its
    # diagram_type id is stored on api_manager and the user is switched
    # to this tab. This observer picks that up and auto-selects both the
    # Group and Framework dropdowns to match. Both dropdowns are set
    # explicitly here (not left to setup_diagram_group_type_cascade's own
    # group-change observer to fill in the Framework choices) because
    # that observer's re-fire happens on a LATER reactive flush, after
    # the browser round-trips the Group change back - setting Framework's
    # choices AND selection directly here, in the same pass as Group,
    # avoids relying on timing between the two. (It's still safe for that
    # other observer to also fire afterward: it never passes `selected=`,
    # so per Shiny's update*Input semantics it preserves whatever is
    # already selected - the value this observer set - rather than
    # clearing it.)
    observeEvent(api_manager$pending_diagram_selection(), {
      dtype <- api_manager$pending_diagram_selection()
      if (is.null(dtype) || !dtype %in% DIAGRAM_TYPES) return()

      grp <- names(which(sapply(DIAGRAM_TYPES_BY_GROUP, function(x) dtype %in% x)))[1]
      if (is.null(grp) || is.na(grp)) return()

      cat(sprintf("🎯 [Strategic Analysis][DEBUG] Auto-selecting recommended framework: %s (group: %s)\n", dtype, grp))

      updateSelectInput(session, "diagram_group_select",
                        choices = setNames(DIAGRAM_GROUPS, DIAGRAM_GROUP_LABELS[DIAGRAM_GROUPS]), selected = grp)
      types <- DIAGRAM_TYPES_BY_GROUP[[grp]]
      updateSelectInput(session, "diagram_type_select",
                        choices = setNames(types, hub_q_label(types, DIAGRAM_TYPE_LABELS[types])), selected = dtype)

      # Consume it so revisiting this tab later (without a fresh click)
      # doesn't keep re-forcing the same selection over the user's own
      # subsequent manual changes.
      api_manager$set_pending_diagram_selection(NULL)
    }, ignoreNULL = TRUE, ignoreInit = TRUE)

    # Decision tree extras: the node table writes back into the text box, so Parse & Upload saves what is shown
    dt_wb <- dt_workbench_server(input, output, session, api_manager, set_text = function(txt) {
      updateTextAreaInput(session, "diagram_text_edit", value = txt)
      run_parse_preview(txt, quiet = TRUE)
    })
    is_tree_text <- function(text) grepl("^\\s*\\[decision_tree\\]", text %||% "")

    run_parse_preview <- function(text, quiet = FALSE) {
      if (trimws(text) == "") {
        parsed_preview(NULL)
        output$preview_table <- DT::renderDataTable({})
        return(invisible(NULL))
      }
      cdt <- cat_dom_topic_react()
      tryCatch({
        diag_id <- current_diagram_id() %||% generate_new_diagram_id(cdt$topic)
        current_diagram_id(diag_id)

        # diagram_type/diagram_group/category/domain/topic/title now come
        # FROM the text itself (the metadata block Claude was instructed
        # to write) - only diagram_id is supplied by the app, same
        # convention as every other suite's Generate tab.
        df <- parse_diagram_text(text, diagram_id = diag_id, is_template = FALSE, created_by = "claude_agent")
        parsed_preview(df)
        output$preview_table <- DT::renderDataTable({
          DT::datatable(df[, c("component_type", "layout_role", "grid_row", "grid_col",
                                "sequence_order", "label_text", "sub_text", "items_packed")],
                       options = list(pageLength = 10, scrollX = TRUE), rownames = FALSE)
        })
        if (!quiet) {
          output$status <- renderUI({
            tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"),
                     sprintf(" Parsed %d component row(s) (%s [%s] / %s / %s / %s)",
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
        showNotification("Please select a Framework!", type = "error"); return()
      }
      if (nchar(trimws(input$user_request %||% "")) == 0) { showNotification("Please describe what the diagram should cover!", type = "error"); return() }

      # New diagram_id for every fresh generation
      new_diag_id <- generate_new_diagram_id(cdt$topic)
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

      prompt <- generate_diagram_prompt(
        diagram_type = diagram_type,
        diagram_group = diagram_group,
        category = cdt$category,
        domain = cdt$domain,
        topic = cdt$topic,
        title_hint = title_hint,
        user_request = if (identical(diagram_type, "decision_tree")) paste0(input$user_request, dt_settings_request(input))
                       else if (identical(diagram_type, "decision_questions_wheel"))
                         paste0(input$user_request, qw_settings_request(input$qw_options, input$qw_deadline, input$qw_decider))
                       else if (identical(diagram_type, "venn_diagram"))
                         paste0(input$user_request,
                                if (nzchar(trimws(input$venn_circles %||% ""))) paste0(" | The circles (sets), in this order: ", trimws(input$venn_circles)) else "",
                                if (nzchar(trimws(input$venn_criteria %||% ""))) paste0(" | Criteria for the overlaps: ", trimws(input$venn_criteria)) else "")
                       else if (identical(diagram_type, "spider_chart"))
                         paste0(input$user_request,
                                if (nzchar(trimws(input$spider_axis_list %||% ""))) paste0(" | The axes, in this order: ", trimws(input$spider_axis_list)) else "",
                                if (nzchar(trimws(input$spider_profiles %||% ""))) paste0(" | The profiles to compare: ", trimws(input$spider_profiles)) else "")
                       else input$user_request,
        rules_count = if (identical(diagram_type, "rules_table")) (input$rules_count %||% 6) else if (identical(diagram_type, "venn_diagram")) (input$venn_sets %||% 3)
                      else if (identical(diagram_type, "spider_chart")) (input$spider_axes %||% 8) else NULL,
        outcome = if (identical(diagram_type, "rules_table")) (input$rules_outcome %||% "") else "",
        reference = if (identical(diagram_type, "rules_table")) (input$rules_reference %||% "") else ""
      )

      # ---- DEBUG: everything about this generation request, printed to
      #     the console every time a new diagram is generated via Claude. --
      cat("========================================================\n")
      cat("🧠 [Strategic Analysis][DEBUG] Requesting diagram generation from the Editing Tool\n")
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
            parse_fn = function(t) parse_diagram_text(t, diagram_id = "check", is_template = FALSE, created_by = "claude_agent"),
            call_fn = function(pr) api_manager$call_claude(prompt = pr, progress_callback = function(msg) progress_msg(msg)),
            progress = function(msg) progress_msg(msg))
          hub_gate <- list(p = attr(response_text, "hub_problems"), r = isTRUE(attr(response_text, "hub_repaired")))
          output$hub_quality <- renderUI(hub_problems_ui(hub_gate$p, hub_gate$r))
        }
        elapsed <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
        was_truncated <- claude_incomplete(response_text)

        # Force diagram_type/diagram_group/category/domain/topic back to
        # the authoritative dropdown values regardless of what Claude
        # echoed; only force the title if the user explicitly gave one,
        # otherwise keep Claude's own invented title.
        diagram_text <- overwrite_diagram_header(
          response_text, diagram_type, diagram_group, cdt$category, cdt$domain, cdt$topic,
          title_override = if (nchar(title_hint) > 0) title_hint else NULL
        )

        # ---- DEBUG: what came back, before any parsing happens ----------
        cat("--------------------------------------------------------\n")
        cat("🧠 [Strategic Analysis][DEBUG] the Editing Tool generation complete\n")
        cat(sprintf("    elapsed_seconds : %s\n", elapsed))
        cat(sprintf("    response_chars  : %d\n", nchar(response_text)))
        cat(sprintf("    truncated       : %s\n", was_truncated))
        cat(sprintf("    delimiter_check : contains '%s'? %s\n",
                    DIAG_ITEM_SEP, grepl(DIAG_ITEM_SEP, diagram_text, fixed = TRUE)))
        cat("--------------------------------------------------------\n")

        # 1.4.48 (owner): nothing may be cut with "..." - draw it once in memory; any text that does not fit goes back to Claude to shorten
        diagram_text <- hub_fit_warn(hub_fit_reply(diagram_text, function(t) render_diagram(parse_diagram_text(t, "fit_check"), diagram_type), hub_ask_fn(api_manager), say = progress_msg))
        updateTextAreaInput(session, "diagram_text_edit", value = diagram_text)
        gen_track_set(session, api_manager, response_text, prompt, diagram_text, get_text = function() isolate(input$diagram_text_edit), set_text = function(t) updateTextAreaInput(session, "diagram_text_edit", value = t))
        shinyjs::hide("loading_spinner")

        run_parse_preview(diagram_text, quiet = TRUE)
        if (identical(diagram_type, "decision_tree")) tryCatch(dt_wb$load_text(diagram_text, from_draft = TRUE),
          error = function(e) cat("[DecisionTree] could not load the generated tree:", app_err_text(e), "\n"))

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
        cat(sprintf("❌ [Strategic Analysis][DEBUG] Generation failed: %s\n", error_message))
        output$status <- renderUI({
          tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"), " Generation Failed",
                   tags$br(), tags$strong("Error: "), tags$small(error_message))
        })
        showNotification(paste("Error:", error_message), type = "error", duration = 15)
      })
    })

    observeEvent(input$reparse, {
      run_parse_preview(input$diagram_text_edit)
      if (is_tree_text(input$diagram_text_edit)) tryCatch(dt_wb$load_text(input$diagram_text_edit),
        error = function(e) showNotification(paste("Decision tree table not updated:", app_err_text(e)), type = "warning"))
    })

    observeEvent(input$copy_to_bulk, {
      current_text <- input$diagram_text_edit
      if (nchar(trimws(current_text %||% "")) > 0) {
        api_manager$set_pending_bulk_text_diagram(current_text)
        td_nav(session, "diagram_bulk_import")
        showNotification("✓ Diagram copied to Bulk Import tab!", type = "message")
      } else {
        showNotification("No diagram to copy. Generate one first.", type = "warning")
      }
    })

    bq_gate_observe(input, output, session, "parse_and_upload", source = function() input$diagram_text_edit, suite = "diagram", cut_text = function() gen_cut_text(session), handler = function() {
      if (!api_manager$bq_authenticated) { showNotification("Please authenticate with BigQuery first!", type = "error"); return() }

      current_text <- input$diagram_text_edit
      if (nchar(trimws(current_text %||% "")) == 0) { showNotification("No diagram to upload. Generate one first.", type = "warning"); return() }

      output$status <- renderUI({
        tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " Parsing and uploading...")
      })

      cdt <- cat_dom_topic_react()
      tryCatch({
        diag_id <- current_diagram_id() %||% generate_new_diagram_id(cdt$topic)
        parsed_df <- parse_diagram_text(current_text, diagram_id = diag_id, is_template = FALSE, created_by = "claude_agent")
        parsed_df$anim_spec <- { ho <- hub_opts_now(session); hub_anim_spec(parsed_df$diagram_type[1], !identical(ho$anim, FALSE), ho$anim_speed %||% 1) }
        rows_uploaded <- api_manager$bq_insert_diagram(parsed_df)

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
      save_text_spec(.t, "Strategic analysis (generated)")
    }, drive = "bns")

    # Wheel preview follows the parsed text (generated, re-parsed or the blank template)
    output$qw_preview <- renderUI({
      df <- parsed_preview()
      if (is.null(df) || nrow(df) == 0 || !identical(df$diagram_type[1], "decision_questions_wheel")) {
        return(render_question_wheel(NULL, show_list = FALSE))
      }
      render_question_wheel(df)
    })

    observeEvent(input$qw_template, {
      cdt <- cat_dom_topic_react()
      title <- trimws(input$title_hint %||% "")
      txt <- qw_template_text(
        category = if (nzchar(cdt$category)) cdt$category else "Business",
        domain = if (nzchar(cdt$domain)) cdt$domain else "Leadership",
        topic = if (nzchar(cdt$topic)) cdt$topic else "Hard decisions",
        title = if (nzchar(title)) title else "Hard Decision Questions Wheel")
      current_diagram_id(NULL)
      updateTextAreaInput(session, "diagram_text_edit", value = txt)
      run_parse_preview(txt)
      showNotification("Blank wheel loaded: replace each N/A with your answer (color_hint: clear, partial or open), then Re-Parse.", type = "message", duration = 8)
    })

    output$status <- renderUI({ tags$div() })
    output$preview_table <- DT::renderDataTable({})

  })
}
