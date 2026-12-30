# R/utils_techdesign_module.R
# Shared UI + server for the three Technical Designs subtabs. Each subtab is a
# thin wrapper (modules/Technical Designs/<id>/) that passes its group.

# genre / topic (the user's choice when generating) are written in too, when given
# 1.4.46 (owner, 24 Dec 2026): a Title box, as in Strategic Analysis. The title names the saved files (so several designs
# share one topic folder) and goes into the title column of the Technical Designs table. "Title:" and marks are cleaned off.
td_title_clean <- function(x) {
  x <- as.character(x %||% ""); if (!length(x) || is.na(x[1])) return("")
  x <- if (exists("hub_clean_title", mode = "function")) hub_clean_title(x[1]) else trimws(x[1])
  x <- gsub("\\[(\\d+|[a-z])\\]|\\[\\^?\\d+\\]", "", x)      # source marks [1] [a] [^1]
  x <- gsub("^[#*>`_ ]+|[*`_ ]+$", "", x)                           # heading / bold marks
  trimws(gsub("\\s+", " ", gsub("\\*\\*|__", "", x)))
}
td_force_header <- function(text, group, design_type = NULL, genre = NULL, topic = NULL, category = NULL, title = NULL) {
  lines <- strsplit(gsub("\r", "", text), "\n", fixed = TRUE)[[1]]
  set_line <- function(lines, key, value) {
    idx <- grep(paste0("^\\s*", key, "\\s*:"), lines)
    # only consider the header region (before the first @block)
    first_block <- grep("^\\s*@", lines)[1]
    if (length(idx) > 0 && (is.na(first_block) || idx[1] < first_block)) { lines[idx[1]] <- paste0(key, ": ", value); lines }
    else c(paste0(key, ": ", value), lines)
  }
  if (!is.null(topic) && nzchar(trimws(topic))) lines <- set_line(lines, "topic", trimws(topic))
  if (!is.null(genre) && nzchar(trimws(genre))) { lines <- set_line(lines, "genre", trimws(genre)); lines <- set_line(lines, "domain", trimws(genre)) }
  if (!is.null(category) && nzchar(trimws(category))) lines <- set_line(lines, "category", trimws(category))
  if (!is.null(design_type)) lines <- set_line(lines, "design_type", design_type)
  lines <- set_line(lines, "design_group", group)
  if (nzchar(td_title_clean(title))) lines <- set_line(lines, "title", td_title_clean(title))   # 1.4.46: the person's title wins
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
      ),
      # 1.4.31 Story mode: Claude writes the storyboard (@scene blocks); the app checks it and animates it
      fluidRow(
        column(6, textInput(ns("story_angle"), NULL, width = "100%", placeholder = "Story angle (optional), e.g. what breaks at peak load and how the design copes")),
        column(3, actionButton(ns("act_story"), "Write story with Claude", icon = icon("film"), class = "btn-warning", style = "width:100%;margin-bottom:6px;")),
        column(3, p(style = "font-size:12px;color:#4A5A63;margin:6px 0 0;", "Then press Play in the Animation section, or tick Record video."))))
}

# Call inside a moduleServer. get_design() must return a parsed design or NULL.
td_actions_server <- function(input, session, api_manager, get_design, on_story = NULL) {
  # 1.4.31 Story mode: ask Claude for @scene blocks for the design shown; on_story(d) redraws and keeps them
  observeEvent(input$act_story, {
    d <- get_design()
    if (is.null(d)) { showNotification("Show a design first.", type = "warning"); return() }
    if (is.null(on_story)) { showNotification("Write the story from Generate or the Library tab (this tab redraws from its tables).", type = "warning"); return() }
    id <- showNotification("Claude is writing the storyboard...", duration = NULL, type = "message")
    on.exit(removeNotification(id), add = TRUE)
    resp <- tryCatch(hub_quiet(api_manager$call_claude(prompt = generate_td_story_prompt(d, input$story_angle %||% ""), max_tokens = 3000)), error = function(e) e)
    if (inherits(resp, "error")) { showNotification(paste("Claude call failed:", conditionMessage(resp)), type = "error", duration = 8); return() }
    txt <- if (is.list(resp)) (resp$text %||% resp$content %||% "") else as.character(resp)
    sc <- parse_td_story(txt)
    if (!nrow(sc)) { showNotification("No @scene blocks came back - try again.", type = "error"); return() }
    d$scenes <- sc
    p <- td_story_plan(d)
    on_story(d)
    showNotification(sprintf("Storyboard ready: %d scenes%s. Press Play story.", length(p$scenes),
                             if (length(p$notes)) sprintf(" (%d adjusted by the app - see the notes)", length(p$notes)) else ""), type = "message", duration = 8)
  })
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

# 1.4.63: the formulas, verified sources and explanation of a reply are found again by the design's title. The title
# shown can differ from the one Claude wrote (the Title box replaces it), so the stored record also gets the final title.
td_extras_retitle <- function(resp, d) { t <- d$meta$title %||% ""; if (nzchar(t) && exists("hub_extras_tag", mode = "function")) try(hub_extras_tag(as.character(resp), t, save = FALSE), silent = TRUE); invisible() }

# 1.4.68: the 20 AI use-case architectures imported from AgentForge Academy (tools/afa_import.R), ML / GenAI only.
# Opening one makes no API call; it is a normal design afterwards (edit, Re-Parse & Draw, Save to BigQuery, save files).
td_usecase_dir <- function() { c <- c(file.path(getwd(), "seed", "techdesign_usecases"), file.path(Sys.getenv("HUB_ROOT", "."), "seed", "techdesign_usecases")); c <- c[dir.exists(c)]; if (length(c)) c[1] else "" }
td_usecase_choices <- function() {
  d <- td_usecase_dir(); if (!nzchar(d)) return(character(0))
  f <- list.files(d, pattern = "\\.txt$", full.names = TRUE); if (!length(f)) return(character(0))
  ttl <- vapply(f, function(x) { h <- readLines(x, n = 12, warn = FALSE, encoding = "UTF-8"); t <- sub("^title:\\s*", "", grep("^title:", h, value = TRUE)[1]); if (is.na(t)) basename(x) else t }, "")
  slug <- sub("\\.txt$", "", basename(f)); uc <- startsWith(slug, "usecase_")
  o <- order(ttl); slug <- slug[o]; ttl <- unname(ttl[o]); uc <- uc[o]; out <- list()
  if (any(uc)) out[[sprintf("AI use cases (%d)", sum(uc))]] <- as.list(setNames(slug[uc], ttl[uc]))
  if (any(!uc)) out[[sprintf("ML system case studies (%d)", sum(!uc))]] <- as.list(setNames(slug[!uc], ttl[!uc]))
  out
}
td_usecase_text <- function(slug) { d <- td_usecase_dir(); f <- file.path(d, paste0(basename(slug), ".txt")); if (!nzchar(d) || !file.exists(f)) stop("use case not found: ", slug); paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n") }
td_usecase_ui <- function(ns) {   # 1.4.79: only the list; the one Open button is in td_start_ui()
  ch <- td_usecase_choices(); if (!length(ch)) return(NULL)
  tagList(selectInput(ns("usecase"), "AI use case (20, from public sources):", choices = ch, width = "100%"),
    tags$div(style = "font-size:12px;color:#4A5A63;margin-top:-6px;", "Boxes, arrows (data, control, event, feedback), steps with why, layers, decisions, risks and sources. Press Play in Animation to walk through it."))
}
# 1.4.79 (owner, 29 Dec 2026): ONE choice of where the design comes from - a new design, a ready-made AI use case, or the
# reference design of an architecture form - with only that choice's controls shown and ONE Open button. Opening draws
# the diagram and scrolls to it, so it is clear that it opened.
td_start_ui <- function(ns, usecases = FALSE) {
  ch <- c("Generate a new design (Claude)" = "gen")
  if (usecases) ch <- c(ch, "Open a ready-made AI use case" = "uc")
  ch <- c(ch, "Open the reference design of an architecture form" = "ref")
  open_cond <- sprintf("input['%s'] == 'uc' || input['%s'] == 'ref'", ns("start"), ns("start"))
  tags$div(class = "td-start", style = "border:1px solid #D5E3E2;border-radius:8px;padding:8px 12px 2px;margin:6px 0 10px;background:#F6FAFA;",
    radioButtons(ns("start"), tags$span(icon("project-diagram"), " Start from:"), inline = TRUE, choices = ch, selected = "gen"),
    if (usecases) conditionalPanel(sprintf("input['%s'] == 'uc'", ns("start")), td_usecase_ui(ns)),
    conditionalPanel(sprintf("input['%s'] == 'ref'", ns("start")),
      tags$div(style = "font-size:12px;color:#4A5A63;margin:-4px 0 6px;", "Pick the architecture form below and open its own example. No API call.")),
    conditionalPanel(open_cond,
      tags$div(style = "margin:0 0 8px;", actionButton(ns("open_selected"), "Open and show the diagram", icon = icon("eye"), class = "btn-primary"),
               tags$span(style = "font-size:12px;color:#4A5A63;margin-left:10px;", "No API call. The page moves to the diagram when it is drawn."))))
}

# 1.4.61: Original / Advanced, for every design tab. ns: the tab's namespace; kind_txt: what the original draws.
td_arch_ui <- function(ns, kind_txt, example = TRUE) {
  st <- ns("start"); lv <- ns("level")
  tagList(
    conditionalPanel(sprintf("!input['%s'] || input['%s'] == 'gen'", st, st),
      radioButtons(lv, "Diagram style:", inline = TRUE, choices = setNames(c("original", "advanced"), c(sprintf("Original (%s)", sub("^an? ", "", kind_txt)), "Advanced architecture (14 forms, 30-80 boxes)")), selected = "original")),
    # 1.4.80 (owner, 30 Dec 2026): ONE list per choice. Generate: the Design list only - the drawing layout is picked
    # from the design and shown as a note. Reference design: the form list only (no Design list).
    conditionalPanel(sprintf("input['%s'] == 'ref'", st),
      hub_grid(cols = 4, hub_cell(span = 2, selectInput(ns("arch_type"), "Architecture form:", choices = td_arch_choices()[-1], width = "100%")))),
    conditionalPanel(sprintf("input['%s'] == 'ref' || ((!input['%s'] || input['%s'] == 'gen') && input['%s'] == 'advanced')", st, st, st, lv),
      uiOutput(ns("arch_hint"))))
}

# 1.4.47: the parts of a design tab, laid out by td_std_ui() in the standard six boxes (R/hub_layout.R). Input ids
# are the same as before, so techdesign_module_server() is unchanged.
techdesign_module_parts <- function(id, group) {
  ns <- NS(id)
  choices <- c(hub_q_choices(td_catalog_choices(group)), "+ Custom design..." = TD_CUSTOM_VALUE)
  kind_txt <- if (TD_GROUP_DIAGRAM_KIND[[group]] == "class") "a UML class diagram" else "a swimlane architecture diagram"
  algo <- identical(group, "algorithms")
  list(
    file = td_genre_topic_ui(ns),
    sum_file = c(paste0(ns("td_new_category"), "+", ns("td_new_domain"), "+", ns("td_new_topic"))),
    generate = tagList(
      if (algo) tagList(
        hub_info(tags$strong("How this works:"), " type the algorithm or design question (a LeetCode problem, or a Meta system-design / data-structure question). ",
                 "The Editing Tool picks the best-fitting LeetCode pattern, explains why, and returns the full design as a network of boxes with a worked example and a step-by-step trace."),
        textAreaInput(ns("question"), "Question: *", rows = 4, width = "100%",
                      placeholder = "e.g., Given a stream of posts from friends, return the 10 most recent posts for a user's news feed. Followed accounts can be up to 5,000."),
        hub_grid(cols = 4,
          hub_cell(span = 2, textInput(ns("language"), "Language for code-level detail (optional):", placeholder = "e.g., Python, Java, C++", width = "100%")),
          radioButtons(ns("algo_detail"), "Detail:", inline = TRUE, choices = c("Compact" = "1", "Standard" = "2", "Detailed" = "3"), selected = "2"),
          actionButton(ns("recommend"), "Recommend and Design", icon = icon("lightbulb"), class = "btn-warning btn-lg", style = "width:100%;")),
        tags$hr(style = "margin:4px 0;")),
      hub_info(tags$strong("How this works:"), sprintf(" pick a design, describe your use case, and the Editing Tool fills in the entities (boxes), relationships (arrows), flow steps, trade-offs and references. The app computes the layout and draws %s, or one of the 14 advanced architectures. Each design is stored as ONE row in the Technical Designs table.", kind_txt)),
      td_start_ui(ns, usecases = identical(group, "ml_genai")),   # 1.4.79: one choice, one Open button
      td_arch_ui(ns, kind_txt),   # 1.4.61: Original / Advanced
      conditionalPanel(sprintf("!input['%s'] || input['%s'] == 'gen'", ns("start"), ns("start")), hub_grid(cols = 4,
        hub_cell(span = 2, selectInput(ns("design_type"), "Design: *", choices = choices, width = "100%")),
        hub_cell(span = 2, textInput(ns("title_hint"), "Title (optional):", width = "100%",   # 1.4.46
                  placeholder = "Blank = the Editing Tool chooses one. The saved files and the table row use it."))),
      conditionalPanel(condition = sprintf("input['%s'] == '%s'", ns("design_type"), TD_CUSTOM_VALUE),
        textInput(ns("custom_name"), "Name of the custom design: *", placeholder = "e.g., Feature Flag Rollout Architecture", width = "100%"))),
      conditionalPanel(sprintf("input['%s'] == 'gen'", ns("start")),
      textAreaInput(ns("context"), "Use case / context to tailor the design to:", rows = 3, width = "100%",
                    placeholder = "e.g., A bank wants employees to ask questions over 50,000 internal policy PDFs with citations."),
      hub_grid(cols = 2,
        textInput(ns("constraints"), "Constraints / preferred stack (optional):", placeholder = "e.g., AWS only, Postgres, no external LLM APIs", width = "100%"),
        textInput(ns("reference"), "Book or online resource to follow (optional):", placeholder = "e.g., Designing Machine Learning Systems by Chip Huyen", width = "100%"))),
      hub_anim_strip(ns, radioButtons(ns("detail"), "Level of detail:", inline = TRUE, choices = c("Compact" = "1", "Standard" = "2", "Detailed" = "3"), selected = "2")),
      hub_btns(
        actionButton(ns("generate"), "Generate Design", icon = icon("magic"), class = "btn-primary btn-lg"),
        actionButton(ns("preview"), "Re-Parse & Draw", icon = icon("sync"), class = "btn-info btn-lg"),
        actionButton(ns("save"), "Preview & Save to BigQuery", icon = icon("cloud-upload-alt"), class = "btn-success btn-lg"))),
    sum_generate = c(ns("design_type"), ns("title_hint")),
    data = tagList(
      div(id = ns("loading_spinner"), style = "display: none; text-align: center; padding: 20px;",
          icon("spinner", class = "fa-spin fa-3x"), h4("Generating design... this can take 30-90 seconds.")),
      hub_note("Edit anything here (a label, a connection, a trade-off), then click 'Re-Parse & Draw'. 'Save' stores exactly what is in this box; ",
               "if you loaded a saved design for editing, saving adds a NEW VERSION of it."),
      textAreaInput(ns("gen_text"), NULL, rows = 14, width = "100%", placeholder = "The generated design text will appear here."),
      htmlOutput(ns("status"))),
    data_id = ns("gen_text"),
    visual = tagList(export_controls_ui(ns, ns("export_target"), "technical_design", grid = TRUE), uiOutput(ns("diagram"))),
    save_text = text_save_ui(ns("save_text"), "Save text"),
    saved = tagList(
      td_chain_ui(ns, "saved", wide = TRUE),
      hub_btns(
        actionButton(ns("load_view"), "Show Diagram", icon = icon("eye"), class = "btn-primary"),
        actionButton(ns("load_edit"), "Load into Editor", icon = icon("edit"), class = "btn-info"),
        actionButton(ns("delete"), "Delete", icon = icon("trash"), class = "btn-danger"),
        actionButton(ns("refresh"), "Refresh List", icon = icon("sync"), class = "btn-default"))),
    sum_saved = c(paste0(ns("saved_category"), "+", ns("saved_domain"), "+", ns("saved_topic"))),
    browse = tagList(
      hub_note("Every stored version of every design in this group (append-only history)."),
      div(style = "margin:8px 0;", actionButton(ns("browse_refresh"), "Load Rows", icon = icon("table"), class = "btn-default")),
      DT::dataTableOutput(ns("browse_table"))),
    elsewhere = tagList(td_actions_ui(ns),
      div(style = "margin-top:8px;", actionButton(ns("to_bulk"), "Send to Bulk Import", icon = icon("share-square"), class = "btn-default"))),
    title = paste("Design:", TD_GROUP_LABELS[[group]])
  )
}

# The six boxes of one design tab. top: what goes in row 1 of the Setup box (the Design Group drop-down of a merged
# tab, or NULL). Each box id starts with the module id, so two groups on one page never share an id.
td_std_boxes <- function(id, p, top = NULL, top_sum = NULL, skip_setup = FALSE) {
  ns <- NS(id)
  tagList(
    if (!skip_setup) hub_box(ns("box_setup"), "Design setup", open = TRUE, sum = c(top_sum, p$sum_file, paste0("hubopt_model__", id)),
      if (!is.null(top)) hub_row("1 \u00b7 Design group", top),
      hub_row(if (is.null(top)) "1 \u00b7 File this design under" else "2 \u00b7 File this design under", p$file),
      hub_row(if (is.null(top)) "2 \u00b7 Content options and model" else "3 \u00b7 Content options and model", hub_options_grid(id, latex = TRUE))),
    hub_box(ns("box_generate"), p$title, open = TRUE, sum = p$sum_generate, p$generate),
    if (!is.null(p$data)) hub_box(ns("box_data"), "Generated design data (editable text)", open = TRUE, lines = p$data_id, p$data),
    hub_box(ns("box_visual"), "Diagram", open = TRUE, p$visual, if (!is.null(p$save_text)) hub_sub("Save text", open = FALSE, icon_name = "file-lines", p$save_text)),
    if (!is.null(p$saved)) hub_box(ns("box_saved"), "Saved designs", open = TRUE, sum = p$sum_saved, p$saved),
    if (!is.null(p$browse) || !is.null(p$elsewhere)) hub_box(ns("box_more"), "Stored rows and use elsewhere", open = FALSE,
      if (!is.null(p$browse)) hub_sub("Browse stored rows", icon_name = "table", p$browse),
      if (!is.null(p$elsewhere)) hub_sub("Use this design elsewhere", icon_name = "share-alt", p$elsewhere)))
}
techdesign_module_ui <- function(id, group) hub_std(td_std_boxes(id, techdesign_module_parts(id, group)))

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

    # 1.4.61: "" = the original drawing; otherwise the advanced form ("auto" = the form that suits the chosen design)
    # 1.4.80: Reference design = the form picked in its own list; Generate + Advanced = the layout that suits the Design
    # (no second list); Original = the original drawing
    arch_now <- function(type = chosen_type()) {
      if (identical(input$start, "ref")) { a <- input$arch_type %||% ""; return(if (a %in% names(TD_ARCH_TYPES)) a else names(TD_ARCH_TYPES)[1]) }
      if (!identical(input$level, "advanced")) return("")
      td_arch_suggest(group, type)
    }
    output$arch_hint <- renderUI({ a <- arch_now(); if (!nzchar(a)) return(NULL); T <- TD_ARCH_TYPES[[a]]
      if (identical(input$start, "ref")) hub_note(tags$b(T$label), ": best for ", T$best, ". Zones: ", paste(names(T$roles), collapse = ", "), ".")
      else hub_note("Drawn as: ", tags$b(T$label), " - picked automatically for ", tags$b(chosen_label()), " (best for ", T$best, ").") })
    open_reference <- function() {
      a <- arch_now(); tryCatch({ d <- td_arch_reference(a); txt <- td_force_header(techdesign_to_text(d), group, NULL, gt$genre(), gt$topic(), gt$category())
        editing_id(NULL); updateTextAreaInput(session, "gen_text", value = txt); d <- parse_techdesign_text(txt); draw(d)
        set_status("status-success", "fa fa-check-circle", sprintf("Reference design '%s': %d boxes. No API call was made. You can edit the text, save it to BigQuery or save files; Generate makes the same form for your own use case.", TD_ARCH_TYPES[[a]]$label, nrow(d$components)))
      }, error = function(e) set_status("status-error", "fa fa-times-circle", paste("Could not open the reference design:", app_err_text(e))))
    }
    open_usecase <- function() {   # 1.4.68: no API call; the design keeps its own category, domain and topic
      tryCatch({ txt <- td_force_header(td_usecase_text(input$usecase), group); editing_id(NULL)
        updateTextAreaInput(session, "gen_text", value = txt); d <- parse_techdesign_text(txt); draw(d)
        set_status("status-success", "fa fa-check-circle", sprintf("AI use case '%s': %d boxes, %d arrows, %d steps. No API call was made. You can edit the text, save it to BigQuery or save files.", d$meta$title, nrow(d$components), nrow(d$connections), nrow(d$steps)), warn_ui(d))
      }, error = function(e) set_status("status-error", "fa fa-times-circle", paste("Could not open the use case:", app_err_text(e))))
    }
    observeEvent(input$open_selected, {   # 1.4.79: the one Open button, then the page moves to the drawn diagram
      if (identical(input$start, "uc")) open_usecase() else open_reference()
      shinyjs::runjs(sprintf("(function(){var n=0,t=setInterval(function(){var el=document.getElementById('%s');n++;
        if(el && el.querySelector('svg,canvas,img,.td-canvas,[class*=diagram]')){clearInterval(t);var b=el.closest('.box')||el;
          var c=b.querySelector('.collapsed-box');b.scrollIntoView({behavior:'smooth',block:'start'});}else if(n>40){clearInterval(t);if(el)el.scrollIntoView({behavior:'smooth',block:'start'});}},150);})();", session$ns("diagram")))
    })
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
        detail = as.integer(input$detail %||% "2"), custom = custom, arch = arch_now()
      )
      mt <- if (nzchar(arch_now())) 24000 else 9000   # 1.4.61: an advanced design is 4-5 times longer

      editing_id(NULL)
      shinyjs::show("loading_spinner")
      updateTextAreaInput(session, "gen_text", value = "")
      progress_msg <- reactiveVal("Sending request to the Editing Tool...")
      output$status <- renderUI({ tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " ", progress_msg()) })

      tryCatch({
        resp <- api_manager$call_claude(prompt = prompt, max_tokens = mt, progress_callback = function(msg) progress_msg(msg))
        if (exists("hub_gate")) resp <- hub_gate(resp, "techdesign", prompt, function(pr) api_manager$call_claude(prompt = pr, max_tokens = mt), function(msg) progress_msg(msg))   # Hub R11
        truncated <- claude_incomplete(resp)
        txt <- td_force_header(resp, group, chosen_type(), gt$genre(), gt$topic(), gt$category(), title = input$title_hint)
        updateTextAreaInput(session, "gen_text", value = txt)
        shinyjs::hide("loading_spinner")

        d <- parse_techdesign_text(txt)
        td_extras_retitle(resp, d)   # 1.4.63: formulas and sources follow the title the design is shown and saved with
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
      prompt <- generate_algo_prompt(q, input$language %||% "", as.integer(input$algo_detail %||% "2")); arch <- arch_now("algorithm")
      if (nzchar(arch)) prompt <- paste0(prompt, "\n\nWHERE THE FOLLOWING DIFFERS FROM THE FORMAT ABOVE, FOLLOW THIS:\n", td_arch_prompt_block(arch, as.integer(input$algo_detail %||% "2")))   # 1.4.61
      mt <- if (nzchar(arch)) 24000 else 9000
      editing_id(NULL)
      shinyjs::show("loading_spinner")
      updateTextAreaInput(session, "gen_text", value = "")
      progress_msg <- reactiveVal("Choosing the best pattern for your question...")
      output$status <- renderUI({ tags$div(class = "status-info", tags$i(class = "fa fa-spinner fa-spin"), " ", progress_msg()) })
      tryCatch({
        resp <- api_manager$call_claude(prompt = prompt, max_tokens = mt, progress_callback = function(msg) progress_msg(msg))
        if (exists("hub_gate")) resp <- hub_gate(resp, "techdesign", prompt, function(pr) api_manager$call_claude(prompt = pr, max_tokens = mt), function(msg) progress_msg(msg))   # Hub R11
        truncated <- claude_incomplete(resp)
        txt <- td_force_header(resp, group, NULL, gt$genre(), gt$topic(), gt$category(), title = input$title_hint)
        d <- parse_techdesign_text(txt)
        txt <- td_force_header(txt, group, d$meta$design_type, gt$genre(), gt$topic(), gt$category(), title = input$title_hint)
        updateTextAreaInput(session, "gen_text", value = txt)
        shinyjs::hide("loading_spinner")
        td_extras_retitle(resp, parse_techdesign_text(txt))   # 1.4.63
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
    td_actions_server(input, session, api_manager, function() current_design(), on_story = function(d) {
      draw(d); updateTextAreaInput(session, "gen_text", value = techdesign_to_text(d))   # Save keeps the scenes
    })

    observeEvent(input$to_bulk, {
      if (nchar(trimws(input$gen_text %||% "")) == 0) { showNotification("Nothing to send - generate a design first.", type = "warning"); return() }
      api_manager$set_pending_bulk_text_techdesign(td_force_header(input$gen_text, group, NULL, gt$genre(), gt$topic(), gt$category(), title = input$title_hint))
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
        d <- parse_techdesign_text(td_force_header(input$gen_text, group, NULL, gt$genre(), gt$topic(), gt$category(), title = input$title_hint))
        draw(d)
        set_status("status-success", "fa fa-check-circle",
                   sprintf("Parsed %d components, %d connections, %d steps.", nrow(d$components), nrow(d$connections), nrow(d$steps)), warn_ui(d))
      }, error = function(e) set_status("status-error", "fa fa-times-circle", paste("Parse problem:", app_err_text(e))))
    })

    # ---------------- Save ----------------
    bq_gate_observe(input, output, session, "save", source = function() input$gen_text, suite = NULL, cut_text = NULL, auto = list(show = function(cap) invisible(), target = session$ns("export_target")),   # drawn by the save itself
    handler = function() {
      if (!api_manager$bq_authenticated) { showNotification("Please authenticate with BigQuery first!", type = "error"); return() }
      if (nchar(trimws(input$gen_text %||% "")) == 0) { showNotification("Nothing to save - generate a design first.", type = "warning"); return() }
      tryCatch({
        eid <- editing_id()
        txt <- if (is.null(eid) && !identical(group, "algorithms") && !is.null(chosen_type()) && nzchar(chosen_type())) td_force_header(input$gen_text, group, chosen_type(), gt$genre(), gt$topic(), gt$category(), title = input$title_hint)
               else td_force_header(input$gen_text, group, NULL, gt$genre(), gt$topic(), gt$category(), title = input$title_hint)
        d <- parse_techdesign_text(txt)
        if (!nzchar(td_na(d$meta$category)) || !nzchar(td_na(d$meta$genre)) || !nzchar(td_na(d$meta$topic))) {
          set_status("status-error", "fa fa-times-circle", "Choose the Category, Domain and Topic (under \"File this design under\") before saving.")
          showNotification("Choose a Category, Domain and Topic first.", type = "warning"); return()
        }
        design_id <- eid %||% generate_new_design_id(d$meta$design_type)
        row <- techdesign_to_row(d, design_id, td_design_name(group, d$meta$design_type, chosen_label()),
                                 change_type = if (is.null(eid)) "create" else "update")
        api_manager$bq_insert_techdesign(row)
        editing_id(design_id)
        draw(d)
        set_status("status-success", "fa fa-check-circle",
                   sprintf("Saved '%s' (design_id: %s) under %s / %s / %s. It now appears under 'Saved Designs' and in the Design Library.", d$meta$title, design_id, d$meta$category, d$meta$genre, d$meta$topic), warn_ui(d))
        showNotification("Design saved", type = "message")
      }, error = function(e) {
        set_status("status-error", "fa fa-times-circle", paste("Save failed:", app_err_text(e)))
        showNotification(paste("Error:", app_err_text(e)), type = "error", duration = 12)
      })
    })

    text_save_server("save_text", tab_id = id, spec = function() {
      .t <- paste(input$gen_text %||% "", collapse = "\n")
      save_text_spec(.t, "Technical design")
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
      gt$set(td_na(sel$design$meta$category), td_na(sel$design$meta$domain %|d|% sel$design$meta$genre), td_na(sel$design$meta$topic))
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


# ==== Category -> Domain -> Topic drop-downs, the same everywhere (owner, 20 Dec 2026) ===========================
# cdt_new_*: the three choices for NEW content: pick one used before or "+ Add New ..." and type it (like the
# Generate tabs of Strategic Analysis, Six Sigma, Sankey ...). cdt_pick_*: find SAVED content with
# Category -> Domain -> Topic -> item. rows(): a data.frame with columns category, domain, topic (and id, label).
CDT_NEW <- c(category = "__ADD_NEW_CATEGORY__", domain = "__ADD_NEW_DOMAIN__", topic = "__ADD_NEW_TOPIC__")
cdt_new_ui <- function(ns, prefix = "cdt") {
  one <- function(k, lab, ph) tagList(
    selectInput(ns(paste0(prefix, "_", k)), paste0(lab, ": *"), choices = setNames(CDT_NEW[[k]], paste0("+ Add New ", lab))),
    conditionalPanel(sprintf("input['%s'] == '%s'", ns(paste0(prefix, "_", k)), CDT_NEW[[k]]),
                     textInput(ns(paste0(prefix, "_new_", k)), paste0("New ", lab, " Name:"), placeholder = ph)))
  fluidRow(column(4, one("category", "Category", "e.g., Finance")), column(4, one("domain", "Domain", "e.g., LAT Trading")),
           column(4, one("topic", "Topic", "e.g., 3 FX participants")))
}
cdt_clean <- function(x) { x <- trimws(as.character(x)); sort(unique(x[!is.na(x) & nzchar(x) & toupper(x) != "N/A"])) }
cdt_new_server <- function(input, session, rows, prefix = "cdt") {
  id <- function(k) paste0(prefix, "_", k)
  pref <- reactiveValues(category = NULL, domain = NULL, topic = NULL)   # values set by cdt$set() (a loaded item)
  ch <- function(k, vals) c(setNames(CDT_NEW[[k]], paste0("+ Add New ", tools::toTitleCase(k))), setNames(vals, vals))
  pick <- function(k, vals) { cur <- pref[[k]] %||% isolate(input[[id(k)]]); if (!is.null(cur) && cur %in% vals) cur else if (length(vals)) vals[[1]] else CDT_NEW[[k]] }
  df <- reactive({ d <- tryCatch(rows(), error = function(e) NULL); if (is.data.frame(d) && nrow(d) && all(c("category", "domain", "topic") %in% names(d))) d else data.frame(category = character(0), domain = character(0), topic = character(0)) })
  observe({ v <- cdt_clean(df()$category); updateSelectInput(session, id("category"), choices = ch("category", v), selected = pick("category", v)) })
  observe({ d <- df(); c0 <- input[[id("category")]] %||% ""; v <- cdt_clean(d$domain[d$category == c0])
            updateSelectInput(session, id("domain"), choices = ch("domain", v), selected = pick("domain", v)) })
  observe({ d <- df(); c0 <- input[[id("category")]] %||% ""; d0 <- input[[id("domain")]] %||% ""; v <- cdt_clean(d$topic[d$category == c0 & d$domain == d0])
            updateSelectInput(session, id("topic"), choices = ch("topic", v), selected = pick("topic", v)) })
  val <- function(k) reactive({ v <- input[[id(k)]] %||% ""; if (identical(v, CDT_NEW[[k]])) trimws(input[[paste0(prefix, "_new_", k)]] %||% "") else trimws(v) })
  out <- list(category = val("category"), domain = val("domain"), topic = val("topic"))
  out$missing <- function() { m <- c(Category = isolate(out$category()), Domain = isolate(out$domain()), Topic = isolate(out$topic())); names(m)[!nzchar(m)] }
  out$set <- function(category, domain, topic) {
    for (k in c("category", "domain", "topic")) {
      v <- list(category = category, domain = domain, topic = topic)[[k]]; v <- if (is.null(v) || is.na(v)) "" else trimws(as.character(v))
      if (!nzchar(v) || v %in% c("General", "(not set)")) next
      pref[[k]] <- v
      updateSelectInput(session, id(k), choices = ch(k, unique(c(v, cdt_clean(isolate(df())[[k]])))), selected = v)
    }
  }
  out
}
cdt_pick_ui <- function(ns, prefix = "pick", item_label = "Title", wide = FALSE) {
  if (isTRUE(wide)) return(tagList(   # 1.4.47 standard layout: Category | Domain | Topic, then the Title on its own row
    hub_grid(cols = 3,
      selectInput(ns(paste0(prefix, "_category")), "Category:", choices = c("(nothing saved yet)" = ""), width = "100%"),
      selectInput(ns(paste0(prefix, "_domain")), "Domain:", choices = c("(choose a category)" = ""), width = "100%"),
      selectInput(ns(paste0(prefix, "_topic")), "Topic:", choices = c("(choose a domain)" = ""), width = "100%")),
    div(class = "hub-title-pick", selectInput(ns(paste0(prefix, "_item")), paste0(item_label, ":"), choices = c("(choose a topic)" = ""), width = "100%"))))
  fluidRow(
    column(3, selectInput(ns(paste0(prefix, "_category")), "Category:", choices = c("(nothing saved yet)" = ""))),
    column(3, selectInput(ns(paste0(prefix, "_domain")), "Domain:", choices = c("(choose a category)" = ""))),
    column(3, selectInput(ns(paste0(prefix, "_topic")), "Topic:", choices = c("(choose a domain)" = ""))),
    column(3, selectInput(ns(paste0(prefix, "_item")), paste0(item_label, ":"), choices = c("(choose a topic)" = ""))))
}
# rows(): data.frame with category, domain, topic, id, label. Returns a reactive with the chosen id ("" when none);
# $select(id) jumps the four drop-downs to one item (after a save).
cdt_pick_server <- function(input, session, rows, prefix = "pick") {
  id <- function(k) paste0(prefix, "_", k)
  want <- reactiveVal(NULL)
  keep <- function(sel, vals) if (!is.null(sel) && sel %in% vals) sel else if (length(vals)) vals[[1]] else ""
  df <- reactive({ d <- tryCatch(rows(), error = function(e) NULL); if (is.data.frame(d) && nrow(d)) d else NULL })
  wrow <- function(d) { w <- want(); if (is.null(w) || is.null(d)) NULL else d[d$id == w, , drop = FALSE][1, , drop = FALSE] }
  observe({ d <- df(); v <- if (is.null(d)) character(0) else cdt_clean(d$category); w <- wrow(d)
            updateSelectInput(session, id("category"), choices = if (length(v)) v else c("(nothing saved yet)" = ""), selected = keep(if (!is.null(w) && nrow(w)) w$category else isolate(input[[id("category")]]), v)) })
  observe({ d <- df(); c0 <- input[[id("category")]] %||% ""; v <- if (is.null(d)) character(0) else cdt_clean(d$domain[d$category == c0]); w <- wrow(d)
            updateSelectInput(session, id("domain"), choices = if (length(v)) v else c("(choose a category)" = ""), selected = keep(if (!is.null(w) && nrow(w)) w$domain else isolate(input[[id("domain")]]), v)) })
  observe({ d <- df(); c0 <- input[[id("category")]] %||% ""; d0 <- input[[id("domain")]] %||% ""
            v <- if (is.null(d)) character(0) else cdt_clean(d$topic[d$category == c0 & d$domain == d0]); w <- wrow(d)
            updateSelectInput(session, id("topic"), choices = if (length(v)) v else c("(choose a domain)" = ""), selected = keep(if (!is.null(w) && nrow(w)) w$topic else isolate(input[[id("topic")]]), v)) })
  observe({ d <- df(); c0 <- input[[id("category")]] %||% ""; d0 <- input[[id("domain")]] %||% ""; t0 <- input[[id("topic")]] %||% ""
            s <- if (is.null(d)) NULL else d[d$category == c0 & d$domain == d0 & d$topic == t0, , drop = FALSE]
            chs <- if (!is.null(s) && nrow(s)) setNames(s$id, s$label) else c("(choose a topic)" = "")
            w <- want(); sel <- keep(w %||% isolate(input[[id("item")]]), unname(chs))
            updateSelectInput(session, id("item"), choices = chs, selected = sel)
            if (!is.null(w) && w %in% unname(chs)) want(NULL) })   # jumped to the saved item: the user is free to choose again
  r <- reactive(input[[id("item")]] %||% "")
  attr(r, "select") <- function(x) want(x)
  r
}

# ---- Genre / Topic / Title drop-downs (14 Dec 2026, same as the phone app) ---------------------------------------
# Library, Saved Designs, Editor and Compare pick a saved design with Genre -> Topic -> Title (inside one group).
td_chain_ui <- function(ns, prefix = "td", wide = FALSE) cdt_pick_ui(ns, prefix, "Title", wide = wide)

# rows: a reactive data.frame of saved designs (bq_get_techdesign_list, already filtered to one group).
# Returns a reactive with the chosen design_id ("" when none). Category -> Domain -> Topic -> Title (20 Dec 2026).
td_chain_server <- function(input, session, rows, prefix = "td") {
  cdt_pick_server(input, session, reactive({
    df <- rows(); if (is.null(df) || !nrow(df)) return(NULL)
    t <- td_cdt_of(df)
    data.frame(category = t$category, domain = t$domain, topic = t$topic, id = df$design_id, label = td_title_label(df), stringsAsFactors = FALSE)
  }), prefix)
}

# Genre and Topic for a NEW design: pick one used before in this group or type a new one.
td_genre_topic_ui <- function(ns) cdt_new_ui(ns, "td_new")
td_genre_topic_server <- function(input, session, rows) {
  g <- cdt_new_server(input, session, reactive({
    df <- rows(); if (is.null(df) || !nrow(df)) return(NULL)
    t <- td_cdt_of(df); data.frame(category = t$category, domain = t$domain, topic = t$topic, stringsAsFactors = FALSE)
  }), "td_new")
  g$genre <- g$domain   # older code paths read genre: it is the Domain
  g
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

# ---- 1.4.46 (owner, 24-25 Dec 2026): one tab per section, with a Design Group drop-down ----------------------------
# Architectures & Patterns: ML / GenAI, Data Processing and Software Patterns become ONE tab; Social Dynamics: its five
# audience tabs become ONE tab. Design Group picks the former tab; its own Design / Algorithm drop-down then lists only
# that group's designs, and every other box belongs to that group. The former tabs keep their ids, inputs, Content
# options, saved designs and Drive folders, so nothing they did changes; links to them open this tab and pick the group.
TD_ARCH_KINDS <- c("Machine Learning / GenAI Architectures" = "techdesign_ml", "Data Processing Architectures" = "techdesign_data",
                   "Software Design Patterns" = "techdesign_patterns")
TD_SOCIAL_KINDS <- c("Influencing" = "techdesign_soc_influence", "Romantic" = "techdesign_soc_romantic", "Business" = "techdesign_soc_business",
                     "Investors" = "techdesign_soc_investors", "Collaborators" = "techdesign_soc_collab")
TD_KIND_GROUP <- c(techdesign_ml = "ml_genai", techdesign_data = "data_processing", techdesign_patterns = "software_patterns")
TD_KIND_AUD <- c(techdesign_soc_influence = "I", techdesign_soc_romantic = "R", techdesign_soc_business = "B", techdesign_soc_investors = "V", techdesign_soc_collab = "C")
td_kind_parts <- function(m) if (m %in% names(TD_KIND_GROUP)) techdesign_module_parts(m, TD_KIND_GROUP[[m]]) else social_tab_parts(m, TD_KIND_AUD[[m]])
# 1.4.47: the merged tab in the standard layout. ONE Setup box: Design Group (row 1), then File under and Content
# options of the chosen group (rows 2 and 3); below it the chosen group's own boxes.
td_wrap_ui <- function(id, kinds) {
  ns <- shiny::NS(id)
  parts <- lapply(stats::setNames(unname(kinds), unname(kinds)), td_kind_parts)
  cond <- function(m) sprintf("input['%s'] == '%s'", ns("pick"), m)
  hub_std(
    hub_box(ns("box_setup"), "Design setup", open = TRUE, sum = c(ns("pick"), unlist(lapply(names(parts), function(m) parts[[m]]$sum_file)),
                                                                   paste0("hubopt_model__", names(parts))),
      hub_row("1 \u00b7 Design group", hub_grid(cols = 4,
        hub_cell(span = 2, shiny::selectInput(ns("pick"), "Design Group: *", choices = kinds, width = "100%")),
        hub_cell(span = 2, hub_note("The Design list below shows this group's designs; every box below belongs to this group.")))),
      hub_row("2 \u00b7 File this design under", lapply(names(parts), function(m) shiny::conditionalPanel(cond(m), parts[[m]]$file))),
      hub_row("3 \u00b7 Content options and model", lapply(names(parts), function(m) shiny::conditionalPanel(cond(m), hub_options_grid(m, latex = TRUE))))),
    lapply(names(parts), function(m) shiny::conditionalPanel(cond(m), td_std_boxes(m, parts[[m]], skip_setup = TRUE))))
}

# ---- 1.4.47 (owner, 25 Dec 2026): the Saved items box of the standard layout, for tabs whose drawings live in a
# Visualise tab (Strategy, Six Sigma, Sankey, Mind Maps, Knowledge Graphs, Comparison Tables, Book Summaries).
# Category > Domain > Topic > Title from the suite's BigQuery list; "Show in Visualise" opens that tab with the item drawn,
# through the same route "Save, draw & export" uses (auto_show_register in each Visualise tab).
HUB_SAVED_SUITES <- list(
  diagram  = list(tax = "bq_get_diagram_taxonomy",  id = "diagram_id", label = "diagram_name", noun = "diagram",
                  cap = function(api, id) list(rows = api$bq_get_diagram_components(id))),
  sixsigma = list(tax = "bq_get_sixsigma_taxonomy", id = "diagram_id", label = "diagram_name", noun = "diagram",
                  cap = function(api, id) list(rows = api$bq_get_sixsigma_components(id))),
  sankey   = list(tax = "bq_get_sankey_taxonomy",   id = "sankey_id",  label = "title",        noun = "Sankey",
                  cap = function(api, id) list(rows = api$bq_get_sankey_components(id))),
  mindmap  = list(tax = "bq_get_mindmap_taxonomy",  id = "map_id",     label = "map_title",    noun = "map",
                  cap = function(api, id) list(rows = data.frame(map_id = id, stringsAsFactors = FALSE))),
  kg       = list(tax = "bq_get_kg_taxonomy",       id = "graph_id",   label = "graph_title",  noun = "graph",
                  cap = function(api, id) list(rows = data.frame(graph_id = id, stringsAsFactors = FALSE))),
  flex     = list(tax = "bq_get_flex_taxonomy",     id = "table_title", label = "table_title", noun = "table", cat = "category", dom = NULL, top = "topic",
                  cap = function(api, id, row) list(rows = data.frame(category = row$category, topic = row$topic, table_title = id, stringsAsFactors = FALSE))),
  books    = list(tax = "bq_get_books_taxonomy",    id = "book_name",  label = "book_name",    noun = "book", cat = "genre", dom = NULL, top = "topic",
                  cap = function(api, id) list(rows = data.frame(book_name = id, stringsAsFactors = FALSE))))

hub_saved_ui <- function(ns, item_label = "Title") tagList(
  cdt_pick_ui(ns, "hsv", item_label, wide = TRUE),
  hub_btns(
    actionButton(ns("hsv_show"), "Show in Visualise", icon = icon("eye"), class = "btn-primary"),
    actionButton(ns("hsv_refresh"), "Refresh List", icon = icon("sync"), class = "btn-default")),
  uiOutput(ns("hsv_status")))
hub_saved_sum <- function(ns) paste0(ns("hsv_category"), "+", ns("hsv_domain"), "+", ns("hsv_topic"))

hub_saved_server <- function(input, output, session, api_manager, suite) {
  sp <- HUB_SAVED_SUITES[[suite]]; bump <- reactiveVal(0)
  observeEvent(input$hsv_refresh, bump(bump() + 1))
  tax <- reactive({
    bump(); if (!isTRUE(api_manager$bq_authenticated)) return(NULL)
    d <- tryCatch(api_manager[[sp$tax]](), error = function(e) NULL)
    if (!is.data.frame(d) || !nrow(d)) return(NULL)
    col <- function(k, dflt) { nm <- sp[[k]] %||% dflt; if (is.null(nm) || !nm %in% names(d)) rep("All", nrow(d)) else as.character(d[[nm]]) }
    out <- data.frame(category = col("cat", "category"), domain = if ("dom" %in% names(sp)) rep("All", nrow(d)) else col("dom", "domain"),
                      topic = col("top", "topic"), id = as.character(d[[sp$id]]), label = as.character(d[[sp$label]] %||% d[[sp$id]]), stringsAsFactors = FALSE)
    out$category[is.na(out$category) | !nzchar(out$category)] <- "(none)"; out$domain[is.na(out$domain) | !nzchar(out$domain)] <- "(none)"
    out$topic[is.na(out$topic) | !nzchar(out$topic)] <- "(none)"
    out[!duplicated(out$id), , drop = FALSE]
  })
  chosen <- cdt_pick_server(input, session, tax, "hsv")
  say <- function(cls, ico, msg) output$hsv_status <- renderUI(tags$div(class = cls, style = "margin-top:8px;", tags$i(class = ico), " ", msg))
  observeEvent(input$hsv_show, {
    id <- chosen(); if (is.null(id) || !nzchar(id)) { say("status-warning", "fa fa-info-circle", paste("Choose a saved", sp$noun, "first.")); return() }
    row <- { t <- tax(); t[t$id == id, , drop = FALSE][1, , drop = FALSE] }
    cap <- tryCatch(if (length(formals(sp$cap)) > 2) sp$cap(api_manager, id, row) else sp$cap(api_manager, id), error = function(e) e)
    if (inherits(cap, "error")) { say("status-error", "fa fa-times-circle", paste("Could not read it from BigQuery:", conditionMessage(cap))); return() }
    hub_show_saved(session, suite, cap, function(ok, msg) say(if (ok) "status-success" else "status-error", if (ok) "fa fa-check-circle" else "fa fa-times-circle", msg))
  })
  invisible(chosen)
}

# Open the suite's Visualise tab and draw cap there (the same handler "Save, draw & export" calls).
hub_show_saved <- function(session, group, cap, done) {
  root <- session$rootScope(); ud <- root$userData; tab <- AUTO_VIS_TABS[[group]]
  tryCatch(BNS_ENV$td_nav(root, tab), error = function(e) NULL)
  tries <- 0L
  obs <- observe({
    tries <<- tries + 1L
    h <- if (!is.null(ud$auto_show)) ud$auto_show[[group]] else NULL
    if (is.null(h)) { if (tries > 40L) { obs$destroy(); done(FALSE, sprintf("The %s tab did not open in time.", AUTO_VIS_NAMES[[group]] %||% tab)) } else invalidateLater(500); return() }
    obs$destroy()
    r <- tryCatch({ isolate(h$show(cap)); TRUE }, error = function(e) e)
    if (inherits(r, "error")) done(FALSE, conditionMessage(r)) else done(TRUE, sprintf("Drawn in %s.", AUTO_VIS_NAMES[[group]] %||% tab))
  })
  invisible(TRUE)
}
