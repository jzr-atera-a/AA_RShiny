# R/utils_techdesign_module.R
# Shared UI + server for the three Technical Designs subtabs. Each subtab is a
# thin wrapper (modules/Technical Designs/<id>/) that passes its group.

# genre / topic (the user's choice when generating) are written in too, when given
td_force_header <- function(text, group, design_type = NULL, genre = NULL, topic = NULL) {
  lines <- strsplit(gsub("\r", "", text), "\n", fixed = TRUE)[[1]]
  set_line <- function(lines, key, value) {
    idx <- grep(paste0("^\\s*", key, "\\s*:"), lines)
    # only consider the header region (before the first @block)
    first_block <- grep("^\\s*@", lines)[1]
    if (length(idx) > 0 && (is.na(first_block) || idx[1] < first_block)) { lines[idx[1]] <- paste0(key, ": ", value); lines }
    else c(paste0(key, ": ", value), lines)
  }
  if (!is.null(topic) && nzchar(trimws(topic))) lines <- set_line(lines, "topic", trimws(topic))
  if (!is.null(genre) && nzchar(trimws(genre))) lines <- set_line(lines, "genre", trimws(genre))
  if (!is.null(design_type)) lines <- set_line(lines, "design_type", design_type)
  lines <- set_line(lines, "design_group", group)
  paste(lines, collapse = "\n")
}

td_design_name <- function(group, design_type, fallback = "") {
  e <- td_catalog_entry(group, design_type)
  if (!is.null(e)) return(e$label)
  if (nzchar(fallback)) return(fallback)
  tools::toTitleCase(gsub("_", " ", design_type))
}


# ---- Shared handoff buttons (Mind Map / Flex Table) -------------------
td_actions_ui <- function(ns) {
  div(class = "td-actions",
      p(style = "color:#7f8c8d;font-size:12px;margin:4px 0 8px 0;",
        "Send the design currently shown above to another tab group:"),
      fluidRow(
        column(3, actionButton(ns("act_mindmap"), "Create Mind Map", icon = icon("project-diagram"), class = "btn-primary", style = "width:100%;margin-bottom:6px;")),
        column(3, actionButton(ns("act_flex_components"), "Components to Flex Table", icon = icon("table"), class = "btn-info", style = "width:100%;margin-bottom:6px;")),
        column(3, actionButton(ns("act_flex_tradeoffs"), "Trade-offs to Flex Table", icon = icon("balance-scale"), class = "btn-info", style = "width:100%;margin-bottom:6px;")),
        column(3, actionButton(ns("act_flex_connections"), "Connections to Flex Table", icon = icon("exchange-alt"), class = "btn-info", style = "width:100%;margin-bottom:6px;"))
      ))
}

# Call inside a moduleServer. get_design() must return a parsed design or NULL.
td_actions_server <- function(input, session, api_manager, get_design) {
  need <- function() {
    d <- get_design()
    if (is.null(d)) showNotification("Generate or load a design first.", type = "warning")
    d
  }
  observeEvent(input$act_mindmap, {
    d <- need(); if (is.null(d)) return()
    if (!api_manager$bq_authenticated) { showNotification("Please authenticate with BigQuery first!", type = "error"); return() }
    tryCatch({
      df <- techdesign_to_mindmap_df(d)
      df$change_type <- "create"
      df$category <- TD_MINDMAP_CATEGORY
      df$domain <- TD_GROUP_LABELS[[d$meta$design_group]]
      df$topic <- d$meta$title
      df$map_id <- generate_new_map_id(d$meta$title)
      df$map_title <- d$meta$title
      n <- api_manager$bq_insert_mindmap(df, source = "claude")
      api_manager$trigger_state_update_mindmap()
      showNotification(sprintf("Mind map created (%d nodes) under category '%s'. Open it in the Mind Map group.", n, TD_MINDMAP_CATEGORY),
                       type = "message", duration = 10)
    }, error = function(e) showNotification(paste("Mind map failed:", app_err_text(e)), type = "error", duration = 12))
  })
  send_flex <- function(which) {
    d <- need(); if (is.null(d)) return()
    tryCatch({
      api_manager$set_pending_bulk_text_flex(techdesign_to_flex_text(d, which))
      td_nav(session, "bulk_import")
      showNotification("Sent to Flex Table's Bulk Import tab.", type = "message")
    }, error = function(e) showNotification(paste("Could not send:", app_err_text(e)), type = "error"))
  }
  observeEvent(input$act_flex_components, send_flex("components"))
  observeEvent(input$act_flex_tradeoffs, send_flex("tradeoffs"))
  observeEvent(input$act_flex_connections, send_flex("connections"))
}

# Insert a parsed design as a NEW design or a new version. Returns design_id.
td_save_design <- function(api_manager, d, design_id = NULL, change_type = NULL, name = NULL) {
  exists <- !is.null(design_id)
  did <- design_id %||% generate_new_design_id(d$meta$design_type)
  row <- techdesign_to_row(d, did, name %||% td_design_name(d$meta$design_group, d$meta$design_type, d$meta$title),
                           change_type = change_type %||% (if (exists) "update" else "create"))
  api_manager$bq_insert_techdesign(row)
  did
}

techdesign_module_ui <- function(id, group) {
  ns <- NS(id)
  choices <- c(td_catalog_choices(group), "+ Custom design..." = TD_CUSTOM_VALUE)
  kind_txt <- if (TD_GROUP_DIAGRAM_KIND[[group]] == "class") "a UML class diagram" else "a swimlane architecture diagram"

  algo_box <- if (identical(group, "algorithms")) fluidRow(
    box(
      title = "Algorithm Selector - paste the interview question", status = "warning", solidHeader = TRUE, width = 12,
      div(class = "alert alert-warning",
          tags$strong("How this works:"), " type the algorithm or design question (for example a LeetCode problem, or a Meta system-design / data-structure question). ",
          "The Editing Tool picks the best-fitting LeetCode pattern from all topic groups, explains why, and returns the full design as a network of boxes ",
          "with a worked example and a step-by-step trace. Then save it to BigQuery (Technical Designs table) and download it as HTML, PDF, PPTX or image."),
      textAreaInput(ns("question"), "Question: *", rows = 5, width = "100%",
                    placeholder = "e.g., Given a stream of posts from friends, return the 10 most recent posts for a user's news feed. Followed accounts can be up to 5,000."),
      fluidRow(
        column(5, textInput(ns("language"), "Language for code-level detail (optional):", placeholder = "e.g., Python, Java, C++")),
        column(4, radioButtons(ns("algo_detail"), "Detail:", inline = TRUE, choices = c("Compact" = "1", "Standard" = "2", "Detailed" = "3"), selected = "2")),
        column(3, br(), actionButton(ns("recommend"), "Recommend and Design", icon = icon("lightbulb"), class = "btn-warning btn-lg", style = "width: 100%;"))
      )
    )
  ) else NULL

  tagList(
    fluidRow(box(title = "File this design under", status = "info", solidHeader = TRUE, width = 12,
      p(style = "color:#7f8c8d;font-size:12px;", sprintf("%s > Genre > Topic > Title: the Design Library finds the design with these drop-downs. Pick a genre and topic you used before, or type new ones.", TD_GROUP_LABELS[[group]])),
      td_genre_topic_ui(ns))),
    algo_box,
    fluidRow(
      box(
        title = paste("Design:", TD_GROUP_LABELS[[group]]), status = "primary", solidHeader = TRUE, width = 12,
        div(class = "alert alert-info",
            tags$strong("How this works:"), sprintf(" pick a design, describe your use case, and the Editing Tool fills in the entities (boxes), relationships (arrows), flow steps, trade-offs and references. The app computes the layout and draws %s with hover highlighting, click-for-details and a step-by-step flow player. Each design is stored as ONE row in the Technical Designs table.", kind_txt)),
        fluidRow(
          column(6, selectInput(ns("design_type"), "Design: *", choices = choices)),
          column(6, conditionalPanel(
            condition = sprintf("input['%s'] == '%s'", ns("design_type"), TD_CUSTOM_VALUE),
            textInput(ns("custom_name"), "Name of the custom design: *", placeholder = "e.g., Feature Flag Rollout Architecture")))
        ),
        textAreaInput(ns("context"), "Use case / context to tailor the design to:", rows = 3, width = "100%",
                      placeholder = "e.g., A bank wants employees to ask questions over 50,000 internal policy PDFs with citations."),
        fluidRow(
          column(6, textInput(ns("constraints"), "Constraints / preferred stack (optional):",
                              placeholder = "e.g., AWS only, Postgres, no external LLM APIs")),
          column(6, textInput(ns("reference"), "Book or online resource to follow (optional):",
                              placeholder = "e.g., Designing Machine Learning Systems by Chip Huyen"))
        ),
        radioButtons(ns("detail"), "Level of detail:", inline = TRUE,
                     choices = c("Compact" = "1", "Standard" = "2", "Detailed" = "3"), selected = "2"),
        hr(),
        fluidRow(
          column(3, actionButton(ns("generate"), "Generate Design", icon = icon("magic"), class = "btn-primary btn-lg", style = "width: 100%;")),
          column(3, actionButton(ns("preview"), "Re-Parse & Draw", icon = icon("sync"), class = "btn-info btn-lg", style = "width: 100%;")),
          column(3, actionButton(ns("save"), "Preview & Save to BigQuery", icon = icon("cloud-upload-alt"), class = "btn-success btn-lg", style = "width: 100%;")),
          column(3, text_save_ui(ns("save_text"), "Save text"))
        ),
        br(),
        fluidRow(column(3, actionButton(ns("to_bulk"), "Send to Bulk Import", icon = icon("share-square"), class = "btn-default", style = "width: 100%;")))
      )
    ),

    fluidRow(
      box(
        title = "Generated Design Data (editable text)", status = "success", solidHeader = TRUE, width = 12, collapsible = TRUE,
        div(id = ns("loading_spinner"), style = "display: none; text-align: center; padding: 20px;",
            icon("spinner", class = "fa-spin fa-3x"), h4("Generating design... this can take 30-90 seconds.")),
        p(style = "color:#7f8c8d;font-size:12px;",
          "Edit anything here (a label, a connection, a trade-off), then click 'Re-Parse & Draw'. 'Save' stores exactly what is in this box; ",
          "if you loaded a saved design for editing, saving adds a NEW VERSION of it."),
        textAreaInput(ns("gen_text"), NULL, rows = 16, width = "100%",
                      placeholder = "The generated design text will appear here."),
        htmlOutput(ns("status"))
      )
    ),

    fluidRow(
      box(
        title = "Diagram", status = "info", solidHeader = TRUE, width = 12,
        export_controls_ui(ns, ns("export_target"), "technical_design"),
        uiOutput(ns("diagram"))
      )
    ),

    fluidRow(
      box(title = "Use This Design Elsewhere", status = "success", solidHeader = TRUE, width = 12, collapsible = TRUE, collapsed = TRUE,
          td_actions_ui(ns))
    ),

    fluidRow(
      box(
        title = "Saved Designs", status = "primary", solidHeader = TRUE, width = 12, collapsible = TRUE,
        td_chain_ui(ns, "saved"),
        fluidRow(
          column(3, actionButton(ns("load_view"), "Show Diagram", icon = icon("eye"), class = "btn-primary", style = "width: 100%;")),
          column(3, actionButton(ns("load_edit"), "Load into Editor", icon = icon("edit"), class = "btn-info", style = "width: 100%;")),
          column(3, actionButton(ns("delete"), "Delete", icon = icon("trash"), class = "btn-danger", style = "width: 100%;")),
          column(3, actionButton(ns("refresh"), "Refresh List", icon = icon("sync"), class = "btn-default", style = "width: 100%;"))
        )
      )
    ),

    fluidRow(
      box(
        title = "Browse Stored Rows", status = "warning", solidHeader = TRUE, width = 12, collapsible = TRUE, collapsed = TRUE,
        p(style = "color:#7f8c8d;font-size:12px;", "Every stored version of every design in this group (append-only history)."),
        actionButton(ns("browse_refresh"), "Load Rows", icon = icon("table"), class = "btn-default"),
        br(), br(),
        DT::dataTableOutput(ns("browse_table"))
      )
    )
  )
}

techdesign_module_server <- function(id, api_manager, group) {
  moduleServer(id, function(input, output, session) {
    # saved designs of this group: Genre / Topic suggestions and the Saved Designs drop-downs
    saved_list <- reactive({
      api_manager$state_trigger_techdesign()
      input$refresh
      if (!api_manager$bq_authenticated) return(data.frame())
      api_manager$bq_get_techdesign_list(group)
    })
    gt <- td_genre_topic_server(input, session, saved_list)
    saved_id <- td_chain_server(input, session, saved_list, "saved")

    current_design <- reactiveVal(NULL)
    editing_id <- reactiveVal(NULL)

    set_status <- function(cls, icon_cls, msg, extra = NULL) {
      output$status <- renderUI({
        tags$div(class = cls, tags$i(class = icon_cls), " ", msg, extra)
      })
    }

    draw <- function(d) {
      current_design(d)
      output$diagram <- renderUI({ export_capture_wrapper(session$ns, render_techdesign(d), d$meta$title %||% "technical_design", meta = d) })
    }

    warn_ui <- function(d) {
      if (length(d$warnings) == 0) return(NULL)
      tags$ul(style = "margin-top:6px;", lapply(d$warnings, tags$li))
    }

    chosen_type <- reactive({
      dt <- input$design_type %||% ""
      if (identical(dt, TD_CUSTOM_VALUE)) td_slug(trimws(input$custom_name %||% "")) else dt
    })
    chosen_label <- reactive({
      dt <- input$design_type %||% ""
      if (identical(dt, TD_CUSTOM_VALUE)) trimws(input$custom_name %||% "") else (td_catalog_entry(group, dt)$label %||% dt)
    })

    # ---------------- Generate ----------------
    observeEvent(input$generate, {
      if (!api_manager$claude_authenticated) {
        showNotification("Please configure and save Editing Tool API credentials first!", type = "error", duration = 10)
        return()
      }
      dt <- input$design_type %||% ""
      custom <- identical(dt, TD_CUSTOM_VALUE)
      if (custom && nchar(trimws(input$custom_name %||% "")) == 0) {
        showNotification("Please enter a name for the custom design.", type = "error"); return()
      }
      entry <- if (custom) NULL else td_catalog_entry(group, dt)

      prompt <- generate_techdesign_prompt(
        group = group, design_type = chosen_type(), design_label = chosen_label(),
        guidance = entry$guidance %||% "", context = input$context %||% "",
        constraints = input$constraints %||% "", reference = input$reference %||% "",
        detail = as.integer(input$detail %||% "2"), custom = custom
      )

      editing_id(NULL)
      shinyjs::show("loading_spinner")
      updateTextAreaInput(session, "gen_text", value = "")
      progress_msg <- reactiveVal("Sending request to the Editing Tool...")
      output$status <- renderUI({ tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " ", progress_msg()) })

      tryCatch({
        resp <- api_manager$call_claude(prompt = prompt, max_tokens = 9000, progress_callback = function(msg) progress_msg(msg))
        truncated <- claude_incomplete(resp)
        txt <- td_force_header(resp, group, chosen_type(), gt$genre(), gt$topic())
        updateTextAreaInput(session, "gen_text", value = txt)
        shinyjs::hide("loading_spinner")

        d <- parse_techdesign_text(txt)
        draw(d)
        if (truncated) {
          set_status("status-warning", "fa fa-exclamation-triangle",
                     "Response was cut off by the token limit. The diagram shows what was complete; consider the Compact level of detail and regenerate.", warn_ui(d))
        } else {
          set_status("status-success", "fa fa-check-circle",
                     sprintf("Generated %d components and %d connections. Review the diagram, then 'Save to BigQuery'.", nrow(d$components), nrow(d$connections)), warn_ui(d))
        }
      }, error = function(e) {
        shinyjs::hide("loading_spinner")
        set_status("status-error", "fa fa-times-circle", paste("Failed:", app_err_text(e)))
        showNotification(paste("Error:", app_err_text(e)), type = "error", duration = 12)
      })
    })

    # ---------------- Algorithm Selector: question -> pattern + full design in one call ----------------
    if (identical(group, "algorithms")) observeEvent(input$recommend, {
      if (!api_manager$claude_authenticated) {
        showNotification("Please configure and save Editing Tool API credentials first!", type = "error", duration = 10)
        return()
      }
      q <- trimws(input$question %||% "")
      if (nchar(q) < 10) { showNotification("Please type the question first (at least a sentence).", type = "warning"); return() }
      prompt <- generate_algo_prompt(q, input$language %||% "", as.integer(input$algo_detail %||% "2"))
      editing_id(NULL)
      shinyjs::show("loading_spinner")
      updateTextAreaInput(session, "gen_text", value = "")
      progress_msg <- reactiveVal("Choosing the best pattern for your question...")
      output$status <- renderUI({ tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " ", progress_msg()) })
      tryCatch({
        resp <- api_manager$call_claude(prompt = prompt, max_tokens = 9000, progress_callback = function(msg) progress_msg(msg))
        truncated <- claude_incomplete(resp)
        txt <- td_force_header(resp, group, NULL, gt$genre(), gt$topic())
        d <- parse_techdesign_text(txt)
        txt <- td_force_header(txt, group, d$meta$design_type, gt$genre(), gt$topic())
        updateTextAreaInput(session, "gen_text", value = txt)
        shinyjs::hide("loading_spinner")
        draw(d)
        set_status(if (truncated) "status-warning" else "status-success", if (truncated) "fa fa-exclamation-triangle" else "fa fa-check-circle",
                   sprintf("%s Pattern: %s. %d boxes, %d connections. Review the diagram, then 'Save to BigQuery'.",
                           if (truncated) "Response was cut off (try Compact)." else "Done.",
                           td_design_name(group, d$meta$design_type, d$meta$title), nrow(d$components), nrow(d$connections)), warn_ui(d))
      }, error = function(e) {
        shinyjs::hide("loading_spinner")
        set_status("status-error", "fa fa-times-circle", paste("Failed:", app_err_text(e)))
        showNotification(paste("Error:", app_err_text(e)), type = "error", duration = 12)
      })
    })

    # ---------------- Handoffs ----------------
    td_actions_server(input, session, api_manager, function() current_design())

    observeEvent(input$to_bulk, {
      if (nchar(trimws(input$gen_text %||% "")) == 0) { showNotification("Nothing to send - generate a design first.", type = "warning"); return() }
      api_manager$set_pending_bulk_text_techdesign(td_force_header(input$gen_text, group, NULL, gt$genre(), gt$topic()))
      td_nav(session, "techdesign_bulk_import")
      showNotification("Design sent to the Technical Designs Bulk Import tab.", type = "message")
    })

    # Recommender / Guide -> this subtab: preselect the design and optionally the context
    observeEvent(api_manager$pending_techdesign_selection(), {
      sel <- api_manager$pending_techdesign_selection()
      if (is.null(sel) || !identical(sel$group, group)) return()
      if (!is.null(sel$design_type) && !is.null(td_catalog_entry(group, sel$design_type))) {
        updateSelectInput(session, "design_type", selected = sel$design_type)
      }
      if (nzchar(sel$context %||% "")) updateTextAreaInput(session, "context", value = sel$context)
      if (identical(group, "algorithms") && nzchar(sel$context %||% "")) updateTextAreaInput(session, "question", value = sel$context)   # the Algorithm Selector's question box
      api_manager$set_pending_techdesign_selection(NULL)
      showNotification(sprintf("Preselected: %s", td_design_name(group, sel$design_type %||% "")), type = "message")
    }, ignoreInit = FALSE, ignoreNULL = TRUE)   # FALSE: the tab's server is built on first visit, after the handoff value was set

    # ---------------- Re-parse & draw ----------------
    observeEvent(input$preview, {
      if (nchar(trimws(input$gen_text %||% "")) == 0) { showNotification("The text box is empty.", type = "warning"); return() }
      tryCatch({
        d <- parse_techdesign_text(td_force_header(input$gen_text, group, NULL, gt$genre(), gt$topic()))
        draw(d)
        set_status("status-success", "fa fa-check-circle",
                   sprintf("Parsed %d components, %d connections, %d steps.", nrow(d$components), nrow(d$connections), nrow(d$steps)), warn_ui(d))
      }, error = function(e) set_status("status-error", "fa fa-times-circle", paste("Parse problem:", app_err_text(e))))
    })

    # ---------------- Save ----------------
    bq_gate_observe(input, output, session, "save", source = function() input$gen_text, suite = NULL, cut_text = NULL, handler = function() {
      if (!api_manager$bq_authenticated) { showNotification("Please authenticate with BigQuery first!", type = "error"); return() }
      if (nchar(trimws(input$gen_text %||% "")) == 0) { showNotification("Nothing to save - generate a design first.", type = "warning"); return() }
      tryCatch({
        eid <- editing_id()
        txt <- if (is.null(eid) && !identical(group, "algorithms") && !is.null(chosen_type()) && nzchar(chosen_type())) td_force_header(input$gen_text, group, chosen_type(), gt$genre(), gt$topic())
               else td_force_header(input$gen_text, group, NULL, gt$genre(), gt$topic())
        d <- parse_techdesign_text(txt)
        if (!nzchar(td_na(d$meta$genre)) || !nzchar(td_na(d$meta$topic))) {
          set_status("status-error", "fa fa-times-circle", "Choose the Genre and the Topic (under \"File this design under\") before saving.")
          showNotification("Choose a Genre and a Topic first.", type = "warning"); return()
        }
        design_id <- eid %||% generate_new_design_id(d$meta$design_type)
        row <- techdesign_to_row(d, design_id, td_design_name(group, d$meta$design_type, chosen_label()),
                                 change_type = if (is.null(eid)) "create" else "update")
        api_manager$bq_insert_techdesign(row)
        editing_id(design_id)
        draw(d)
        set_status("status-success", "fa fa-check-circle",
                   sprintf("Saved '%s' (design_id: %s) under %s / %s. It now appears under 'Saved Designs' and in the Design Library.", d$meta$title, design_id, d$meta$genre, d$meta$topic), warn_ui(d))
        showNotification("Design saved", type = "message")
      }, error = function(e) {
        set_status("status-error", "fa fa-times-circle", paste("Save failed:", app_err_text(e)))
        showNotification(paste("Error:", app_err_text(e)), type = "error", duration = 12)
      })
    })

    text_save_server("save_text", tab_id = id, spec = function() {
      .t <- paste(input$gen_text %||% "", collapse = "\n")
      list(title = "Technical design", text = .t, folders = save_text_folders(.t))
    }, drive = "bns")


    fetch_selected <- function() {
      sid <- saved_id()
      if (!nzchar(sid)) { showNotification("Select a saved design first.", type = "warning"); return(NULL) }
      row <- api_manager$bq_get_techdesign(sid)
      if (nrow(row) == 0) { showNotification("Could not load that design.", type = "error"); return(NULL) }
      list(row = row, design = techdesign_from_row(row), id = sid)
    }

    observeEvent(input$load_view, {
      sel <- fetch_selected(); if (is.null(sel)) return()
      draw(sel$design)
      set_status("status-success", "fa fa-check-circle", sprintf("Showing saved design '%s'.", sel$design$meta$title))
    })

    observeEvent(input$load_edit, {
      sel <- fetch_selected(); if (is.null(sel)) return()
      updateTextAreaInput(session, "gen_text", value = techdesign_to_text(sel$design))
      gt$set(td_na(sel$design$meta$genre), td_na(sel$design$meta$topic))
      editing_id(sel$id)
      draw(sel$design)
      set_status("status-info", "fa fa-info-circle", "Loaded into the editor. Saving now adds a NEW VERSION of this same design.")
    })

    observeEvent(input$delete, {
      sid <- saved_id()
      if (!nzchar(sid)) { showNotification("Select a saved design first.", type = "warning"); return() }
      showModal(modalDialog(
        title = "Delete this design?",
        "It will be hidden from the lists (a 'delete' version is appended; nothing is physically removed from BigQuery).",
        footer = tagList(modalButton("Cancel"), actionButton(session$ns("confirm_delete"), "Delete", class = "btn-danger"))
      ))
    })
    observeEvent(input$confirm_delete, {
      removeModal()
      sid <- saved_id()
      row <- api_manager$bq_get_techdesign(sid)
      if (nrow(row) == 0) return()
      row$change_type <- "delete"; row$id <- NULL; row$created_at <- NULL
      tryCatch({
        api_manager$bq_insert_techdesign(row)
        showNotification("Design deleted.", type = "message")
      }, error = function(e) showNotification(paste("Error:", app_err_text(e)), type = "error"))
    })

    # ---------------- Browse ----------------
    observeEvent(input$browse_refresh, {
      if (!api_manager$bq_authenticated) { showNotification("Please authenticate with BigQuery first!", type = "error"); return() }
      df <- tryCatch(api_manager$bq_query(sprintf(
        "SELECT id, created_at, design_id, design_type, title, variant, change_type, complexity_level, diagram_kind, schema_version, created_by
         FROM `%s` WHERE design_group = '%s' ORDER BY id DESC LIMIT 300", api_manager$bq_full_table_techdesign, safe_sql_escape(group))),
        error = function(e) { showNotification(paste("Error:", app_err_text(e)), type = "error"); data.frame() })
      output$browse_table <- DT::renderDataTable(DT::datatable(df, options = list(pageLength = 15, scrollX = TRUE), rownames = FALSE))
    })

    output$status <- renderUI({ tags$div() })
    output$diagram <- renderUI({ tags$div(class = "status-info", "Generate or load a design to see its diagram here.") })
  })
}

# ---- Genre / Topic / Title drop-downs (14 Dec 2026, same as the phone app) ---------------------------------------
# Library, Saved Designs, Editor and Compare pick a saved design with Genre -> Topic -> Title (inside one group).
td_chain_ui <- function(ns, prefix = "td") {
  fluidRow(
    column(4, selectInput(ns(paste0(prefix, "_genre")), "Genre:", choices = c("(no designs yet)" = ""))),
    column(4, selectInput(ns(paste0(prefix, "_topic")), "Topic:", choices = c("(no topics for this genre)" = ""))),
    column(4, selectInput(ns(paste0(prefix, "_title")), "Title:", choices = c("(no designs for this topic)" = ""))))
}

# rows: a reactive data.frame of saved designs (bq_get_techdesign_list, already filtered to one group).
# Returns a reactive with the chosen design_id ("" when none).
td_chain_server <- function(input, session, rows, prefix = "td") {
  nm <- function(x) paste0(prefix, "_", x)
  keep <- function(sel, ch) if (!is.null(sel) && sel %in% ch) sel else if (length(ch)) ch[[1]] else ""
  tagged <- reactive({
    df <- rows()
    if (is.null(df) || !nrow(df)) return(data.frame())
    df$x_genre <- td_genre_of(df); df$x_topic <- td_topic_of(df); df$x_title <- td_title_label(df)
    df
  })
  observe({
    df <- tagged(); g <- if (nrow(df)) sort(unique(df$x_genre)) else character(0)
    updateSelectInput(session, nm("genre"), choices = if (length(g)) g else c("(no designs yet)" = ""), selected = keep(isolate(input[[nm("genre")]]), g))
  })
  observe({
    df <- tagged(); gs <- input[[nm("genre")]] %||% ""
    t <- if (nrow(df)) sort(unique(df$x_topic[df$x_genre == gs])) else character(0)
    updateSelectInput(session, nm("topic"), choices = if (length(t)) t else c("(no topics for this genre)" = ""), selected = keep(isolate(input[[nm("topic")]]), t))
  })
  observe({
    df <- tagged(); gs <- input[[nm("genre")]] %||% ""; ts <- input[[nm("topic")]] %||% ""
    d <- if (nrow(df)) df[df$x_genre == gs & df$x_topic == ts, , drop = FALSE] else df
    ch <- if (nrow(d)) setNames(d$design_id, d$x_title) else c("(no designs for this topic)" = "")
    updateSelectInput(session, nm("title"), choices = ch, selected = keep(isolate(input[[nm("title")]]), unname(ch)))
  })
  reactive(input[[nm("title")]] %||% "")
}

# Genre and Topic for a NEW design: pick one used before in this group or type a new one.
td_genre_topic_ui <- function(ns) {
  fluidRow(
    column(6, selectizeInput(ns("td_new_genre"), "Genre: *", choices = NULL, options = list(create = TRUE, placeholder = "Pick or type a new genre (e.g., Healthcare AI)"))),
    column(6, selectizeInput(ns("td_new_topic"), "Topic: *", choices = NULL, options = list(create = TRUE, placeholder = "Pick or type a new topic (e.g., Maternal mental health)"))))
}
td_genre_topic_server <- function(input, session, rows) {
  clean <- function(x) { x <- trimws(as.character(x)); x <- x[!is.na(x) & nzchar(x) & toupper(x) != "N/A"]; sort(unique(x)) }
  observe({
    df <- rows(); g <- if (nrow(df) && "genre" %in% names(df)) clean(df$genre) else character(0)
    updateSelectizeInput(session, "td_new_genre", choices = g, selected = isolate(input$td_new_genre) %||% character(0), server = FALSE)
  })
  observe({
    df <- rows(); gs <- input$td_new_genre %||% ""
    t <- if (nrow(df) && all(c("genre", "topic") %in% names(df))) clean(df$topic[!is.na(df$genre) & df$genre == gs]) else character(0)
    updateSelectizeInput(session, "td_new_topic", choices = t, selected = isolate(input$td_new_topic) %||% character(0), server = FALSE)
  })
  list(genre = reactive(trimws(input$td_new_genre %||% "")), topic = reactive(trimws(input$td_new_topic %||% "")),
       set = function(genre, topic) {
         updateSelectizeInput(session, "td_new_genre", choices = unique(c(genre, isolate(input$td_new_genre))), selected = genre)
         updateSelectizeInput(session, "td_new_topic", choices = unique(c(topic)), selected = topic)
       })
}

# One design for the Editor and Compare tabs: Group -> (Saved) Genre -> Topic -> Title, or a starter design of the
# group. The server returns a reactive key for td_load_design() ("db:<design_id>" or "seed:<type>").
td_picker_ui <- function(ns, prefix, label = "") {
  nm <- function(x) ns(paste0(prefix, "_", x))
  tagList(
    if (nzchar(label)) tags$label(label),
    fluidRow(
      column(7, selectInput(nm("group"), "Group:", choices = setNames(TD_GROUPS, unlist(TD_GROUP_LABELS[TD_GROUPS])))),
      column(5, selectInput(nm("from"), "From:", choices = c("Saved designs" = "saved", "Starter library" = "starter")))),
    conditionalPanel(sprintf("input['%s'] == 'saved'", nm("from")), td_chain_ui(ns, prefix)),
    conditionalPanel(sprintf("input['%s'] == 'starter'", nm("from")), selectInput(nm("seed"), "Starter design:", choices = c("(none)" = ""))))
}
td_picker_server <- function(input, session, api_manager, prefix) {
  nm <- function(x) paste0(prefix, "_", x)
  saved <- reactive({
    api_manager$state_trigger_techdesign()
    if (!isTRUE(api_manager$bq_authenticated)) return(data.frame())
    g <- input[[nm("group")]] %||% TD_GROUPS[1]
    api_manager$bq_get_techdesign_list(g)
  })
  did <- td_chain_server(input, session, saved, prefix)
  observe({
    g <- input[[nm("group")]] %||% TD_GROUPS[1]
    seeds <- names(td_seed_texts()); seeds <- seeds[vapply(seeds, function(t) !is.null(td_catalog_entry(g, t)), TRUE)]
    ch <- if (length(seeds)) setNames(paste0("seed:", seeds), vapply(seeds, function(t) td_catalog_entry(g, t)$label, "")) else c("(no starter designs in this group)" = "")
    updateSelectInput(session, nm("seed"), choices = ch)
  })
  # no saved designs in this group yet: show the starter library (the user can switch back)
  observeEvent(saved(), { if (!nrow(saved()) && identical(isolate(input[[nm("from")]]), "saved")) updateSelectInput(session, nm("from"), selected = "starter") }, ignoreNULL = FALSE)
  reactive({
    if (identical(input[[nm("from")]], "starter")) input[[nm("seed")]] %||% ""
    else { d <- did(); if (nzchar(d)) paste0("db:", d) else "" }
  })
}
