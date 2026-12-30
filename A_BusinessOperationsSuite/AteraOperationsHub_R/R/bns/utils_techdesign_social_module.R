# R/utils_techdesign_social_module.R
# Tabs for the Social Dynamics Algorithms: one tab per audience + a guide/index tab.

social_rank <- function(id) which(vapply(SOC_SPECS, function(s) s$id == id, TRUE))

# 1.4.47: the parts of a Social Dynamics tab for the standard layout (R/hub_layout.R); input ids as before.
social_tab_parts <- function(id, aud) {
  ns <- NS(id)
  specs <- social_specs_for(aud)
  ch <- setNames(vapply(specs, function(s) s$id, ""), vapply(specs, function(s) sprintf("#%d  %s  (%s)", social_rank(s$id), hub_q_label(s$id, s$label), s$src), ""))
  list(
    file = tagList(hub_note(sprintf('Optional - empty = "%s" / the algorithm\'s name.', SOC_AUDIENCES[[aud]])), td_genre_topic_ui(ns)),
    sum_file = paste0(ns("td_new_category"), "+", ns("td_new_domain"), "+", ns("td_new_topic")),
    generate = tagList(
      hub_info(sprintf("%d of the top 36 algorithms apply to this audience. Pick one: the procedure is drawn at once (no API needed) as a network of boxes with a step-by-step player. Honest intent, mutual benefit and consent are assumed.", length(specs))),
      hub_grid(cols = 4,
        hub_cell(span = 2, selectInput(ns("algo"), "Algorithm:", choices = ch, width = "100%")),
        hub_cell(span = 2, textInput(ns("title_hint"), "Title (optional):", width = "100%",   # 1.4.46: as in Strategic Analysis
                  placeholder = "Blank = the algorithm's name. The saved files and the table row use it."))),
      uiOutput(ns("blurb")),
      td_arch_ui(ns, "a swimlane architecture diagram", example = FALSE), tags$div(style = "font-size:12px;color:#4A5A63;", "The style applies to 'Tailor with the Editing Tool'; the built-in design keeps its original drawing."),   # 1.4.61
      textAreaInput(ns("context"), "Optional: your specific situation (the Editing Tool tailors the boxes to it):", rows = 3, width = "100%",
                    placeholder = "e.g., Seed round pitch to a climate fund that has backed two battery start-ups; my BATNA is a smaller angel round."),
      hub_anim_strip(ns),
      hub_btns(
        actionButton(ns("tailor"), "Tailor with the Editing Tool", icon = icon("magic"), class = "btn-primary btn-lg"),
        actionButton(ns("reset"), "Back to the built-in design", icon = icon("undo"), class = "btn-default btn-lg"),
        actionButton(ns("save"), "Preview & Save to BigQuery", icon = icon("cloud-upload-alt"), class = "btn-success btn-lg")),
      htmlOutput(ns("status"))),
    sum_generate = c(ns("algo"), ns("title_hint")),
    visual = tagList(export_controls_ui(ns, ns("export_target"), paste0("social_", aud), grid = TRUE), uiOutput(ns("diagram"))),
    title = paste("Social Dynamics:", SOC_AUDIENCES[[aud]]))
}
social_tab_ui <- function(id, aud) hub_std(td_std_boxes(id, social_tab_parts(id, aud)))

social_tab_server <- function(id, api_manager, aud) {
  moduleServer(id, function(input, output, session) {
    gt <- td_genre_topic_server(input, session, reactive({ api_manager$state_trigger_techdesign(); if (!isTRUE(api_manager$bq_authenticated)) data.frame() else api_manager$bq_get_techdesign_list("social_dynamics") }))
    tailored <- reactiveVal(NULL)   # parsed design returned by the Editing Tool, or NULL
    saved_once <- reactiveVal(character(0))
    set_status <- function(cls, ico, msg) output$status <- renderUI(tags$div(class = cls, tags$i(class = ico), " ", msg))

    spec <- reactive({ req(input$algo); social_spec(input$algo) })
    base_text <- reactive(social_build_text(spec(), aud))
    retitled <- reactiveVal("")
    design <- reactive({ t <- tailored(); d <- if (!is.null(t) && identical(t$meta$design_type, spec()$id)) t else parse_techdesign_text(base_text())
      tt <- td_title_clean(input$title_hint); if (nzchar(tt)) d$meta$title <- tt   # 1.4.46: the person's title names the files and the row
      # 1.4.86: a title typed after tailoring: the tailored reply's formulas and sources follow it
      if (!is.null(t) && nzchar(d$meta$hub_body %||% "") && !identical(isolate(retitled()), d$meta$title)) { td_extras_retitle(d$meta$hub_body, d); retitled(d$meta$title) }
      d })

    observeEvent(input$algo, tailored(NULL), ignoreInit = TRUE)
    output$arch_hint <- renderUI({ if (!identical(input$level, "advanced")) return(NULL); hub_note("The drawing layout is picked automatically from the design (two-party, funnel or decision tree).") })   # 1.4.80: no second list
    output$blurb <- renderUI({
      s <- spec()
      div(style = "background:#fdf2f8;border-left:4px solid #C2185B;padding:8px 12px;border-radius:4px;",
          p(tags$b(sprintf("#%d %s", social_rank(s$id), s$label)), " - ", tags$i(s$src)),
          p(s$summary),
          p(tags$b("For ", tolower(SOC_AUDIENCES[[aud]]), ": "), unname(s$app[aud])))
    })
    output$diagram <- renderUI({
      d <- design()
      export_capture_wrapper(session$ns, render_techdesign(d), d$meta$title, meta = d)
    })

    observeEvent(input$reset, { tailored(NULL); set_status("status-info", "fa fa-info-circle", "Showing the built-in design.") })

    observeEvent(input$tailor, {
      if (!isTRUE(api_manager$claude_authenticated)) { showNotification("Please configure Editing Tool API credentials first!", type = "error"); return() }
      s <- spec(); ctx <- trimws(input$context %||% "")
      if (nchar(ctx) < 10) { showNotification("Describe your situation first (at least a sentence).", type = "warning"); return() }
      set_status("status-info", "fa fa-spinner fa-spin", "Tailoring the design to your situation ...")
      tryCatch({
        arch <- if (!identical(input$level, "advanced")) "" else if (grepl("tit|negot|exchange|reciproc", s$id)) "two_party" else if (grepl("fund|investor|funnel", s$id)) "funnel" else "decision_tree"   # 1.4.61
        prompt <- generate_techdesign_prompt("social_dynamics", s$id, paste0(s$label, " for ", tolower(SOC_AUDIENCES[[aud]])),
                    guidance = paste0("\nBASE DESIGN to adapt (keep its logic, the lanes Input, Signals and State, Procedure, Check and Act, Outcome, and the ethical guardrail box; rename and add boxes to fit the situation):\n", base_text(), "\n"),
                    context = ctx, detail = 2, arch = arch)
        resp <- api_manager$call_claude(prompt = prompt, max_tokens = if (nzchar(arch)) 24000 else 8000)
        d <- parse_techdesign_text(td_force_header(resp, "social_dynamics", s$id))
        d$meta$variant <- SOC_AUDIENCES[[aud]]
        d$meta$hub_body <- as.character(resp)
        # 1.4.86: the formulas and sources are stored under the title the design is SHOWN with: the "Title (optional)"
        # when given (before, they were stored under Claude's title, so the diagram said "No source is stored" and showed no formulas)
        tt <- td_title_clean(input$title_hint); dd <- d; if (nzchar(tt)) dd$meta$title <- tt
        td_extras_retitle(resp, dd); retitled(dd$meta$title)
        tailored(d)
        set_status("status-success", "fa fa-check-circle", sprintf("Tailored: %d boxes, %d connections. Save it to keep this version.", nrow(d$components), nrow(d$connections)))
      }, error = function(e) { set_status("status-error", "fa fa-times-circle", paste("Failed:", app_err_text(e))); showNotification(paste("Error:", app_err_text(e)), type = "error", duration = 12) })
    })

    bq_gate_observe(input, output, session, "save", source = function() paste(input$algo, input$aud, input$context), suite = NULL, cut_text = NULL, auto = list(show = function(cap) invisible(), target = session$ns("export_target")),   # drawn by the save itself
    handler = function() {
      if (!isTRUE(api_manager$bq_authenticated)) { showNotification("Please authenticate with BigQuery first!", type = "error"); return() }
      tryCatch({
        d <- design(); s <- spec()
        d$meta$genre <- if (nzchar(gt$genre())) gt$genre() else SOC_AUDIENCES[[aud]]
        d$meta$topic <- if (nzchar(gt$topic())) gt$topic() else s$label
        did <- paste0("social-", s$id, "-", tolower(aud))
        tt <- td_title_clean(input$title_hint); if (nzchar(tt)) did <- paste0(did, "-", substr(td_slug(tt), 1, 40))   # 1.4.46: each title is its own design
        first <- !(did %in% saved_once())
        row <- techdesign_to_row(d, did, s$label, change_type = if (first) "create" else "update")
        api_manager$bq_insert_techdesign(row)
        saved_once(c(saved_once(), did))
        set_status("status-success", "fa fa-check-circle", sprintf("Saved '%s' (design_id: %s). Find it in Technical Designs > Library.", d$meta$title, did))
        showNotification("Design saved", type = "message")
      }, error = function(e) { set_status("status-error", "fa fa-times-circle", paste("Save failed:", app_err_text(e))); showNotification(paste("Error:", app_err_text(e)), type = "error", duration = 12) })
    })

    output$status <- renderUI(tags$div())
  })
}

social_guide_ui <- function(id) {
  ns <- NS(id)
  tagList(if (exists("hub_card_filter_ui")) hub_card_filter_ui(ns("ov_filter")), fluidRow(box(title = "Top 36 Social Dynamics Algorithms", status = "danger", solidHeader = TRUE, width = 12,
    p("Distilled from Games People Play, How to Win Friends and Influence People, Influence, Getting to Yes, Thinking in Bets, Algorithms to Live By, How Life Imitates Chess, Captivate, The Rational Male, The Game, the film Limitless and the series Elementary. Concept-level summaries in plain words; four start-up funding algorithms (narrative, traction ladder, fundraising sprint, investor fit) were added. Each expressed as an inputs - state - procedure - check - outcome algorithm."),
    div(class = "alert alert-warning", style = "color:#7a4b00;", tags$b("Ethics: "), "every algorithm assumes honest intent, mutual benefit and consent. Where a source is manipulative or contested (pickup tactics, the sexual-marketplace model), the design keeps the useful skill and states the limit."),
    fluidRow(column(4, selectInput(ns("aud"), "Audience:", choices = c("All" = "", setNames(names(SOC_AUDIENCES), unlist(SOC_AUDIENCES))))),
             column(4, br(), downloadButton(ns("dl"), "Download the full research (Markdown)", class = "btn-warning"))),
    DT::dataTableOutput(ns("tbl")),
    h4("Sources"), tags$ul(lapply(gsub(" \\| ", " - ", SOC_BOOK_REFS), tags$li)))))
}

social_guide_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    df <- reactive({
      d <- data.frame(Rank = seq_along(SOC_SPECS), Algorithm = vapply(SOC_SPECS, function(s) s$label, ""), Source = vapply(SOC_SPECS, function(s) s$src, ""),
                      Audiences = vapply(SOC_SPECS, function(s) paste(SOC_AUDIENCES[s$aud], collapse = ", "), ""), Summary = vapply(SOC_SPECS, function(s) s$summary, ""), stringsAsFactors = FALSE)
      a <- input$aud %||% ""; if (nzchar(a)) d <- d[vapply(SOC_SPECS, function(s) a %in% s$aud, TRUE), , drop = FALSE]
      d
    })
    output$tbl <- DT::renderDataTable(DT::datatable(df(), rownames = FALSE, options = list(pageLength = 40, scrollX = TRUE)))
    output$dl <- downloadHandler(filename = function() paste0("social_dynamics_top36_", format(Sys.Date(), "%Y%m%d"), ".md"),
                                 content = function(file) writeLines(social_report_md(), file, useBytes = TRUE))
  })
}
