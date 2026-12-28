# modules/Project Application/claude_diagrams.R
# Subtab: Claude Diagrams - uses the SAME Claude API config as API Settings
# (api_manager$claude_authenticated / api_manager$call_claude()), so nothing
# to configure here beyond API Settings > Claude API Config.

claude_diagrams_ui <- function(id) {   # 1.4.47: the standard boxes (R/hub_layout.R); input ids as before
  ns <- NS(id)
  st <- pa_store_parts(ns)
  hub_std(
    hub_box(ns("box_setup"), "Diagram setup", open = TRUE,
            sum = c(ns("claude_diagram_type_select"), paste0(ns("pa_category"), "+", ns("pa_domain"), "+", ns("pa_topic")), paste0("hubopt_model__", id)),
      hub_row("1 \u00b7 Diagram type", hub_grid(cols = 4,
        selectInput(ns("claude_diagram_type_select"), "Type of Diagram:", width = "100%",
                    choices = hub_q_choices(c("Flowchart" = "flowchart", "Timeline" = "timeline", "Organizational Chart" = "org_chart",
                                "Mind Map" = "mindmap", "Architecture" = "architecture", "Data Visualization" = "data_viz"), "fund_"), selected = "flowchart"),
        selectInput(ns("claude_diagram_output_format"), "Output Format:", choices = c("SVG" = "svg", "HTML" = "html", "Mermaid" = "mermaid"), selected = "svg", width = "100%"),
        hub_cell(span = 2, hub_note("Claude draws the diagram from your application's own text (Application: Sections) and the instructions below.")))),
      hub_row("2 \u00b7 File this diagram under", hub_note("Category > Domain > Topic: used for the saved list below, the BigQuery row and the Drive folder."), st$file),
      hub_row("3 \u00b7 Content options and model", hub_options_grid(id, latex = TRUE))),
    hub_box(ns("box_generate"), "Diagram instructions for Claude", open = TRUE,
      hub_sub("Context (save and load application context)", open = FALSE, icon_name = "database",
        hub_grid(cols = 2,
          div(actionButton(ns("save_context_csv"), "Save Context to CSV", class = "btn-warning", icon = icon("download"), style = "width: 100%; margin-bottom: 10px;"),
              downloadButton(ns("download_context_csv"), "Download Context CSV", class = "btn-info", style = "width: 100%;")),
          div(fileInput(ns("upload_context_csv"), "Load Context CSV:", accept = c(".csv"), placeholder = "Choose CSV file...", width = "100%"),
              verbatimTextOutput(ns("context_csv_info"))))),
      hub_sub("Reference file (optional)", open = FALSE, icon_name = "paperclip",
        hub_note("Upload a file to keep alongside your instructions (supports images, PDFs, documents)."),
        fileInput(ns("claude_diagram_ref_file"), "Select File:", accept = c(".jpg", ".jpeg", ".png", ".gif", ".pdf", ".docx", ".csv", ".txt"), placeholder = "Choose file...", width = "100%"),
        verbatimTextOutput(ns("claude_diagram_file_info"))),
      textInput(ns("title_hint"), "Diagram title:", width = "100%", placeholder = "e.g., Project Timeline 2027 (empty: the Editing Tool writes one)"),   # 1.4.51
      textAreaInput(ns("claude_diagram_instructions"), "Describe the diagram you want Claude to generate: *", width = "100%", height = "200px",
                    placeholder = "Example: Create a comprehensive flowchart analyzing the project lifecycle..."),
      checkboxInput(ns("claude_use_loaded_context"), "Include loaded context from CSV", value = TRUE),
      hub_anim_strip(ns),
      hub_btns(
        actionButton(ns("generate_claude_diagram_btn"), "Generate with Claude", icon = icon("wand-magic-sparkles"), class = "btn-primary btn-lg"),
        st$save_btn)),
    hub_box(ns("box_visual"), "Claude generated diagram", open = TRUE,
      uiOutput(ns("claude_diagram_preview_display")),
      uiOutput(ns("claude_diagram_status_ui")),
      diagram_save_ui(ns("save_diagram"), formats = c("html", DIAGRAM_IMAGE_FORMATS, "source"), grid = TRUE),
      hub_sub("Claude analysis", open = TRUE, icon_name = "comment", verbatimTextOutput(ns("claude_diagram_analysis"))),
      hub_sub("Download the code", open = FALSE, icon_name = "download",
        hub_grid(cols = 3,
          downloadButton(ns("download_claude_diagram_main"), "Download", class = "btn-success"),
          downloadButton(ns("download_claude_diagram_svg"), "Download SVG", class = "btn-info"),
          downloadButton(ns("download_claude_diagram_html"), "Download HTML", class = "btn-info")))),
    hub_box(ns("box_saved"), "Saved diagrams", open = TRUE, sum = c(paste0(ns("pas_category"), "+", ns("pas_domain"), "+", ns("pas_topic"))), st$saved))
}

claude_diagrams_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    values <- reactiveValues(context_data = NULL, diagram_code = NULL, diagram_type = NULL, analysis = NULL)

    observeEvent(input$claude_diagram_ref_file, {
      req(input$claude_diagram_ref_file)
      output$claude_diagram_file_info <- renderText(
        preview_uploaded_file(input$claude_diagram_ref_file$datapath, input$claude_diagram_ref_file$name)
      )
    })

    observeEvent(input$save_context_csv, {
      values$context_data <- hub_fund_context(session$rootScope()$input)   # the real application text, not a placeholder
      if (!nrow(values$context_data)) showNotification("No application text yet: fill in Project Details, Business Case and Team & Impact first.", type = "warning", duration = 6)
      else showNotification(sprintf("Context ready: %d sections from the application tabs.", nrow(values$context_data)), type = "message", duration = 4)
    })

    output$download_context_csv <- downloadHandler(
      filename = function() paste0("context_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".csv"),
      content = function(file) if (!is.null(values$context_data)) write.csv(values$context_data, file, row.names = FALSE)
    )

    observeEvent(input$upload_context_csv, {
      req(input$upload_context_csv)
      tryCatch({
        values$context_data <- read.csv(input$upload_context_csv$datapath, stringsAsFactors = FALSE)
        output$context_csv_info <- renderText(paste0("Loaded: ", nrow(values$context_data), " sections\nReady for diagram generation"))
        showNotification("Context loaded successfully!", type = "message", duration = 3)
      }, error = function(e) {
        showNotification(paste("Error loading context:", e$message), type = "error", duration = 5)
      })
    })

    observeEvent(input$generate_claude_diagram_btn, {
      req(input$claude_diagram_instructions)
      if (nchar(trimws(input$claude_diagram_instructions)) < 20) {
        showNotification("Please provide more detailed instructions", type = "warning", duration = 3)
        return()
      }
      if (!api_manager$claude_authenticated) {
        showNotification("Please configure Claude API first (API Settings > Claude API Config)!", type = "error", duration = 5)
        return()
      }

      showNotification("Generating diagram with Claude...", type = "message", duration = NULL, id = "gen_claude")

      ctx <- if (isTRUE(input$claude_use_loaded_context) && !is.null(values$context_data)) values$context_data else hub_fund_context(session$rootScope()$input)
      fmt <- input$claude_diagram_output_format; kind <- input$claude_diagram_type_select
      ref <- if (!is.null(input$claude_diagram_ref_file)) hub_fund_ref(input$claude_diagram_ref_file$datapath, input$claude_diagram_ref_file$name) else list(blocks = list(), note = "")
      prompt <- hub_fund_prompt(kind, fmt, paste0(trimws(input$claude_diagram_instructions), if (nzchar(trimws(input$title_hint %||% ""))) paste0("\nUse exactly this title, word for word: ", trimws(input$title_hint)) else ""), ctx, if (length(ref$blocks)) paste("see the attached", ref$note) else ref$note)
      ask <- function(pr, hub = TRUE) api_manager$call_claude(pr, max_tokens = 8000, attachments = if (length(ref$blocks)) ref$blocks else NULL, hub = hub)$text
      result <- tryCatch({
        raw <- ask(prompt); values$raw_reply <- raw; r <- hub_fund_clean(raw, fmt); p1 <- hub_fund_check(r$code, fmt)
        if (FALSE && length(p1)) { r2 <- hub_fund_clean(ask(paste0(prompt, "\n\nYOUR PREVIOUS REPLY HAD THESE PROBLEMS:\n- ", paste(p1, collapse = "\n- "), "\nReply again in the same form."), hub = FALSE), fmt)
          if (length(hub_fund_check(r2$code, fmt)) <= length(p1)) r <- r2 }
        values$title <- if (nzchar(trimws(isolate(input$title_hint) %||% ""))) trimws(isolate(input$title_hint)) else if (nzchar(r$title)) r$title else HUB_FUND_KIND[[kind]]; values$problems <- hub_fund_check(r$code, fmt); values$notes <- r$notes
        hub_fund_theme(r$code, fmt)
      }, error = function(e) { showNotification(paste("Claude error:", e$message), type = "error", duration = 8); NULL })
      removeNotification(id = "gen_claude")

      if (!is.null(result)) {
        values$diagram_code <- result
        values$diagram_type <- input$claude_diagram_output_format
        values$analysis <- paste0(values$title, "\n", values$notes %||% "", if (length(values$problems)) paste0("\nCheck: ", paste(values$problems, collapse = "; ")) else "\nChecks passed (format, structure).",
                                  sprintf("\nContext used: %d application section(s)%s.", nrow(ctx), if (nzchar(ref$note) || length(ref$blocks)) " and the reference file" else ""))

        fmt <- input$claude_diagram_output_format
        # 1.4.38: explanation and verified sources under the diagram, kept with it
        hub_extras_tag(values$raw_reply, values$title, "funding_diagram")
        output$claude_diagram_preview_display <- renderUI(tagList(pa_preview_ui(result, fmt), hub_visual_foot_ui(HUB_FUND_KIND[[kind]], values$title, "funding_diagram")))

        output$claude_diagram_analysis <- renderText(values$analysis)
        output$claude_diagram_status_ui <- renderUI(create_status_ui(TRUE, " Diagram generated successfully by Claude!"))
        showNotification("Claude diagram generated!", type = "message", duration = 5)
      } else {
        output$claude_diagram_status_ui <- renderUI(create_status_ui(FALSE, " Failed to generate diagram"))
      }
    })

    store <- pa_store_server(input, output, session, values, function() isolate(input$claude_diagram_type_select), function() isolate(input$claude_diagram_instructions), "Claude",
                             show = function(code, type, row) { ti <- isolate(values$title); output$claude_diagram_preview_display <- renderUI(tagList(pa_preview_ui(code, type), hub_visual_foot_ui("Diagram", ti %||% "", "funding_diagram"))) },
                             auto_save = function(done) dsave$auto_save(done))
    dsave <- diagram_save_server("save_diagram", "claude_diagrams", session$ns("claude_diagram_preview_display"), "html", function() {
      sp <- diagram_code_spec(values$diagram_code, values$diagram_type, isolate(input$claude_diagram_type_select), isolate(input$claude_diagram_instructions), "Claude")
      if (!is.null(values$title)) { sp$title <- values$title; sp$html <- hub_page_with_foot(diagram_code_page(values$diagram_code, values$diagram_type, values$title), HUB_FUND_KIND[[isolate(input$claude_diagram_type_select)]] %||% "Diagram", values$title) }
      sp$type <- HUB_FUND_KIND[[isolate(input$claude_diagram_type_select)]] %||% "Diagram"
      sp$folders <- isolate(store$folders()); sp   # Drive: <Group>/<Section>/<Category>/<Domain>/<Topic>
    })

    output$download_claude_diagram_main <- downloadHandler(
      filename = function() content_file_name(HUB_FUND_KIND[[isolate(input$claude_diagram_type_select)]] %||% "Diagram", values$title %||% "Funding diagram", values$diagram_type),
      content = function(file) if (!is.null(values$diagram_code)) writeLines(values$diagram_code, file)
    )
    output$download_claude_diagram_svg <- downloadHandler(
      filename = function() content_file_name(HUB_FUND_KIND[[isolate(input$claude_diagram_type_select)]] %||% "Diagram", values$title %||% "Funding diagram", "svg"),
      content = function(file) { if (is.null(values$diagram_code)) return()
        if (identical(values$diagram_type, "svg")) writeLines(values$diagram_code, file)
        else { showNotification("This diagram is Mermaid or HTML: use the Save bar (SVG) to save it as a picture.", type = "warning", duration = 8); writeLines(values$diagram_code, file) } }
    )
    output$download_claude_diagram_html <- downloadHandler(
      filename = function() content_file_name(HUB_FUND_KIND[[isolate(input$claude_diagram_type_select)]] %||% "Diagram", values$title %||% "Funding diagram", "html"),
      content = function(file) if (!is.null(values$diagram_code)) writeLines(pa_diagram_page(values$diagram_code), file, useBytes = TRUE)
    )

    output$claude_diagram_file_info <- renderText("")
    output$context_csv_info <- renderText("")
    output$claude_diagram_analysis <- renderText("")
    output$claude_diagram_status_ui <- renderUI({ tags$div() })
  })
}
