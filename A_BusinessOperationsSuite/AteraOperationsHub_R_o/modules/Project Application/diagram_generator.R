# modules/Project Application/diagram_generator.R
# Subtab: Diagram Generator (ChatGPT-based)

# 1.4.47 (owner, 25 Dec 2026): ChatGPT or Claude, the person's choice; the Model drop-down lists that API's models.
# Prices and ids checked on developers.openai.com/api/docs/models (25 Dec 2026). "" = the model set in API settings.
DG_OPENAI_MODELS <- c("GPT-6.2 Sol - balanced (default)" = "gpt-6.2-sol", "GPT-6.3 Astra - most capable" = "gpt-6.3-astra",
                      "GPT-6.1 Terra - fast" = "gpt-6.1-terra", "GPT-6 Luna - cheapest" = "gpt-6-luna", "App default (API settings)" = "")
DG_PROVIDERS <- c("ChatGPT (OpenAI)" = "chatgpt", "Claude (Anthropic)" = "claude")

diagram_generator_ui <- function(id) {   # 1.4.47: the standard boxes (R/hub_layout.R); input ids as before
  ns <- NS(id)
  st <- pa_store_parts(ns)
  og <- hub_options_grid(id, latex = TRUE, models = DG_OPENAI_MODELS)
  hub_std(
    hub_box(ns("box_setup"), "Diagram setup", open = TRUE,
            sum = c(ns("ai_provider"), ns("diagram_type_select"), paste0(ns("pa_category"), "+", ns("pa_domain"), "+", ns("pa_topic")), paste0("hubopt_model__", id)),
      hub_row("1 \u00b7 AI and diagram type", hub_grid(cols = 4,
        selectInput(ns("ai_provider"), "Generate with: *", choices = DG_PROVIDERS, selected = "chatgpt", width = "100%"),
        selectInput(ns("diagram_type_select"), "Type of Diagram:", width = "100%",
                    choices = hub_q_choices(c("Flowchart" = "flowchart", "Timeline" = "timeline", "Organizational Chart" = "org_chart",
                                "Mind Map" = "mindmap", "Network Diagram" = "network", "Bar Chart" = "bar"), "fund_"), selected = "flowchart"),
        selectInput(ns("diagram_output_format"), "Output Format:", width = "100%",
                    choices = c("SVG (Vector)" = "svg", "HTML (Interactive)" = "html", "Mermaid" = "mermaid"), selected = "svg"),
        hub_note("The Model drop-down below lists the models of the chosen AI. Sources and the explanation are always checked with Claude."))),
      hub_row("2 \u00b7 File this diagram under", hub_note("Category > Domain > Topic: used for the saved list below, the BigQuery row and the Drive folder."), st$file),
      hub_row("3 \u00b7 Content options and model", og)),
    hub_box(ns("box_generate"), "Diagram instructions", open = TRUE,
      hub_sub("Reference file (optional)", open = FALSE, icon_name = "paperclip",
        hub_note("Upload a reference file to keep alongside your instructions (optional)."),
        fileInput(ns("diagram_ref_file"), "Select File:", accept = c(".jpg", ".jpeg", ".png", ".svg", ".pdf", ".docx", ".csv"), placeholder = "Choose file...", width = "100%"),
        verbatimTextOutput(ns("diagram_file_info"))),
      textInput(ns("title_hint"), "Diagram title:", width = "100%", placeholder = "e.g., Project Timeline 2027 (empty: the Editing Tool writes one)"),   # 1.4.51
      textAreaInput(ns("diagram_instructions"), "Describe the diagram you want: *", width = "100%", height = "200px",
                    placeholder = "Example: Create a flowchart showing the 5 phases of our project..."),
      hub_anim_strip(ns),
      hub_btns(
        actionButton(ns("generate_diagram_btn"), "Generate with ChatGPT", icon = icon("wand-magic-sparkles"), class = "btn-primary btn-lg"),
        st$save_btn)),
    hub_box(ns("box_visual"), "Generated diagram", open = TRUE,
      uiOutput(ns("diagram_preview_display")),
      uiOutput(ns("diagram_status_ui")),
      diagram_save_ui(ns("save_diagram"), formats = c("html", DIAGRAM_IMAGE_FORMATS, "source"), grid = TRUE),
      hub_sub("Download the code", open = FALSE, icon_name = "download",
        hub_grid(cols = 3,
          downloadButton(ns("download_diagram_main"), "Download", class = "btn-success"),
          downloadButton(ns("download_diagram_svg"), "Download SVG", class = "btn-info"),
          downloadButton(ns("download_diagram_html"), "Download HTML", class = "btn-info")))),
    hub_box(ns("box_saved"), "Saved diagrams", open = TRUE, sum = c(paste0(ns("pas_category"), "+", ns("pas_domain"), "+", ns("pas_topic"))), st$saved))
}

diagram_generator_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    values <- reactiveValues(diagram_code = NULL, diagram_type = NULL)
    root <- session$rootScope(); mid <- "diagram_generator"
    provider <- reactive(input$ai_provider %||% "chatgpt")
    who <- reactive(if (identical(provider(), "claude")) "Claude" else "ChatGPT")
    # 1.4.47: the Model drop-down follows the chosen AI; the Generate button names it
    observeEvent(input$ai_provider, {
      if (identical(provider(), "claude")) {
        mch <- c("App default (API settings)" = ""); for (k in names(HUB_MODELS)) mch[sprintf("%s - %.2f credits", HUB_MODELS[[k]]$label, hub_credit(k))] <- k
        updateSelectInput(root, paste0("hubopt_model__", mid), choices = mch, selected = "claude-sonnet-5-5")   # default: Sonnet 5.5
      } else updateSelectInput(root, paste0("hubopt_model__", mid), choices = DG_OPENAI_MODELS, selected = DG_OPENAI_MODELS[[1]])
      updateActionButton(session, "generate_diagram_btn", label = paste("Generate with", who()))
    }, ignoreInit = FALSE)

    observeEvent(input$diagram_ref_file, {
      req(input$diagram_ref_file)
      output$diagram_file_info <- renderText(preview_uploaded_file(input$diagram_ref_file$datapath, input$diagram_ref_file$name))
    })

    observeEvent(input$generate_diagram_btn, {
      req(input$diagram_instructions)
      if (nchar(trimws(input$diagram_instructions)) < 20) {
        showNotification("Please provide more detailed instructions", type = "warning", duration = 3)
        return()
      }
      use_claude <- identical(provider(), "claude")
      if (use_claude && !isTRUE(api_manager$claude_authenticated)) {
        showNotification("Please configure the Claude API first (API Settings)!", type = "error", duration = 5); return()
      }
      if (!use_claude && !api_manager$openai_authenticated) {
        showNotification("Please configure OpenAI API first (API Settings > ChatGPT API Config)!", type = "error", duration = 5)
        return()
      }
      gpt_model <- isolate(root$input[[paste0("hubopt_model__", mid)]]) %||% ""
      if (!use_claude && !gpt_model %in% DG_OPENAI_MODELS) gpt_model <- DG_OPENAI_MODELS[[1]]
      ask <- function(pr) if (use_claude) api_manager$call_claude(pr, max_tokens = 6000)$text else api_manager$call_openai(pr, max_tokens = 6000, model = gpt_model)$text

      showNotification("Generating diagram...", type = "message", duration = NULL, id = "gen_diagram")

      # Same specification as Claude Diagrams (WP10): real application text, title, checks, Hub theme
      fmt <- input$diagram_output_format; kind <- input$diagram_type_select; k2 <- if (kind %in% names(HUB_FUND_KIND)) kind else if (kind == "bar") "data_viz" else "architecture"
      prompt <- hub_fund_prompt(k2, fmt, paste0(trimws(input$diagram_instructions), if (nzchar(trimws(input$title_hint %||% ""))) paste0("\nUse exactly this title, word for word: ", trimws(input$title_hint)) else ""), hub_fund_context(session$rootScope()$input))
      result <- tryCatch({ r <- hub_fund_clean(ask(prompt), fmt)
          if (FALSE && length(hub_fund_check(r$code, fmt))) { r2 <- hub_fund_clean(ask(paste0(prompt, "\n\nPROBLEMS TO FIX: ", paste(hub_fund_check(r$code, fmt), collapse = "; "))), fmt)
            if (length(hub_fund_check(r2$code, fmt)) <= length(hub_fund_check(r$code, fmt))) r <- r2 }
          values$title <- if (nzchar(trimws(isolate(input$title_hint) %||% ""))) trimws(isolate(input$title_hint)) else if (nzchar(r$title)) r$title else HUB_FUND_KIND[[k2]]; hub_fund_theme(r$code, fmt) },
        error = function(e) { showNotification(paste(if (use_claude) "Claude error:" else "OpenAI error:", e$message), type = "error", duration = 8); NULL })
      removeNotification(id = "gen_diagram")

      if (!is.null(result)) {
        values$diagram_code <- result
        values$diagram_type <- input$diagram_output_format

        fmt <- input$diagram_output_format
        # 1.4.38: ChatGPT draws; Claude finds the verified sources and writes the explanation (Content options of this tab)
        # 1.4.53: the sources and explanation come in the same single call (Claude or ChatGPT) - no second call
        if (FALSE) tryCatch(withProgress(message = "Finding verified sources and writing the explanation...", value = 0.5, hub_attach_extras(result, values$title, HUB_FUND_KIND[[k2]], "funding_diagram")),
                 error = function(e) showNotification(paste("Sources and explanation not added:", conditionMessage(e)), type = "warning", duration = 12))
        output$diagram_preview_display <- renderUI(tagList(pa_preview_ui(result, fmt), hub_visual_foot_ui(HUB_FUND_KIND[[k2]], values$title, "funding_diagram")))

        output$diagram_status_ui <- renderUI(create_status_ui(TRUE, " Diagram generated successfully!"))
        showNotification("Diagram generated!", type = "message", duration = 5)
      } else {
        output$diagram_status_ui <- renderUI(create_status_ui(FALSE, " Failed to generate diagram"))
      }
    })

    store <- pa_store_server(input, output, session, values, function() isolate(input$diagram_type_select), function() isolate(input$diagram_instructions), who,
                             show = function(code, type, row) { ti <- isolate(values$title); output$diagram_preview_display <- renderUI(tagList(pa_preview_ui(code, type), hub_visual_foot_ui("Diagram", ti %||% "", "funding_diagram"))) },
                             auto_save = function(done) dsave$auto_save(done))
    dsave <- diagram_save_server("save_diagram", "diagram_generator", session$ns("diagram_preview_display"), "html", function() {
      sp <- diagram_code_spec(values$diagram_code, values$diagram_type, isolate(input$diagram_type_select), isolate(input$diagram_instructions), isolate(who()))
      if (!is.null(values$title)) { sp$title <- values$title; sp$html <- hub_page_with_foot(diagram_code_page(values$diagram_code, values$diagram_type, values$title), "Diagram", values$title) }
      sp$folders <- isolate(store$folders()); sp   # Drive: <Group>/<Section>/<Category>/<Domain>/<Topic>
    })

    output$download_diagram_main <- downloadHandler(
      filename = function() paste0("diagram_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".", values$diagram_type),
      content = function(file) if (!is.null(values$diagram_code)) writeLines(values$diagram_code, file)
    )
    output$download_diagram_svg <- downloadHandler(
      filename = function() paste0("diagram_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".svg"),
      content = function(file) if (!is.null(values$diagram_code)) writeLines(values$diagram_code, file)
    )
    output$download_diagram_html <- downloadHandler(
      filename = function() paste0("diagram_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".html"),
      content = function(file) if (!is.null(values$diagram_code)) writeLines(pa_diagram_page(values$diagram_code), file, useBytes = TRUE)
    )

    output$diagram_file_info <- renderText("")
    output$diagram_status_ui <- renderUI({ tags$div() })
  })
}
