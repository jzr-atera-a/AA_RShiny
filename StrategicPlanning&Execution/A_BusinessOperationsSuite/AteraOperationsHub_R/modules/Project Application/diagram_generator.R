# modules/Project Application/diagram_generator.R
# Subtab: Diagram Generator (ChatGPT-based)

diagram_generator_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(title = "Upload Reference File", status = "info", solidHeader = TRUE, width = 12, collapsible = TRUE,
          p("Upload a reference file to keep alongside your instructions (optional)."),
          fileInput(ns("diagram_ref_file"), "Select File:", accept = c(".jpg", ".jpeg", ".png", ".svg", ".pdf", ".docx", ".csv"),
                    placeholder = "Choose file..."),
          verbatimTextOutput(ns("diagram_file_info")))
    ),
    fluidRow(   # 1.4.22: one box - drop-downs first, then the instructions, then the button
      box(title = "Diagram Instructions", status = "primary", solidHeader = TRUE, width = 12,
          fluidRow(column(6, selectInput(ns("diagram_type_select"), "Type of Diagram:",
                      choices = c("Flowchart" = "flowchart", "Timeline" = "timeline", "Organizational Chart" = "org_chart",
                                  "Mind Map" = "mindmap", "Network Diagram" = "network", "Bar Chart" = "bar"),
                      selected = "flowchart")),
                   column(6, selectInput(ns("diagram_output_format"), "Output Format:",
                      choices = c("SVG (Vector)" = "svg", "HTML (Interactive)" = "html", "Mermaid" = "mermaid"), selected = "svg"))),
          p("Describe the diagram you want ChatGPT to generate."),
          textAreaInput(ns("diagram_instructions"), "Instructions:",
                        placeholder = "Example: Create a flowchart showing the 5 phases of our project...",
                        height = "200px", width = "100%"),
          hub_anim_row(ns),   # Include animation + default speed (R/hub_content.R)
          actionButton(ns("generate_diagram_btn"), "Generate with ChatGPT", class = "generate-btn",
                       icon = icon("wand-magic-sparkles"), style = "font-size: 16px; padding: 12px 30px;"))
    ),
    fluidRow(
      box(title = "Generated Diagram", status = "success", solidHeader = TRUE, width = 12,
          uiOutput(ns("diagram_preview_display")),
          hr(),
          h4("Download Options:"),
          fluidRow(
            column(4, downloadButton(ns("download_diagram_main"), "Download", class = "btn-success")),
            column(4, downloadButton(ns("download_diagram_svg"), "Download SVG", class = "btn-info")),
            column(4, downloadButton(ns("download_diagram_html"), "Download HTML", class = "btn-info"))
          ),
          diagram_save_ui(ns("save_diagram"), formats = c("html", DIAGRAM_IMAGE_FORMATS, "source")),
          br(),
          uiOutput(ns("diagram_status_ui")))
    ),
    fluidRow(pa_store_ui(ns))   # Category > Domain > Topic, BigQuery and the saved list (20 Dec 2026)
  )
}

diagram_generator_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    values <- reactiveValues(diagram_code = NULL, diagram_type = NULL)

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
      if (!api_manager$openai_authenticated) {
        showNotification("Please configure OpenAI API first (API Settings > ChatGPT API Config)!", type = "error", duration = 5)
        return()
      }

      showNotification("Generating diagram...", type = "message", duration = NULL, id = "gen_diagram")

      # Same specification as Claude Diagrams (WP10): real application text, title, checks, Hub theme
      fmt <- input$diagram_output_format; kind <- input$diagram_type_select; k2 <- if (kind %in% names(HUB_FUND_KIND)) kind else if (kind == "bar") "data_viz" else "architecture"
      prompt <- hub_fund_prompt(k2, fmt, trimws(input$diagram_instructions), hub_fund_context(session$rootScope()$input))
      result <- tryCatch({ r <- hub_fund_clean(api_manager$call_openai(prompt, max_tokens = 6000)$text, fmt)
          if (length(hub_fund_check(r$code, fmt))) { r2 <- hub_fund_clean(api_manager$call_openai(paste0(prompt, "\n\nPROBLEMS TO FIX: ", paste(hub_fund_check(r$code, fmt), collapse = "; ")), max_tokens = 6000)$text, fmt)
            if (length(hub_fund_check(r2$code, fmt)) <= length(hub_fund_check(r$code, fmt))) r <- r2 }
          values$title <- if (nzchar(r$title)) r$title else HUB_FUND_KIND[[k2]]; hub_fund_theme(r$code, fmt) },
        error = function(e) { showNotification(paste("OpenAI error:", e$message), type = "error", duration = 8); NULL })
      removeNotification(id = "gen_diagram")

      if (!is.null(result)) {
        values$diagram_code <- result
        values$diagram_type <- input$diagram_output_format

        fmt <- input$diagram_output_format
        # 1.4.38: ChatGPT draws; Claude finds the verified sources and writes the explanation (Content options of this tab)
        tryCatch(withProgress(message = "Finding verified sources and writing the explanation...", value = 0.5, hub_attach_extras(result, values$title, HUB_FUND_KIND[[k2]], "funding_diagram")),
                 error = function(e) showNotification(paste("Sources and explanation not added:", conditionMessage(e)), type = "warning", duration = 12))
        output$diagram_preview_display <- renderUI(tagList(pa_preview_ui(result, fmt), hub_visual_foot_ui(HUB_FUND_KIND[[k2]], values$title, "funding_diagram")))

        output$diagram_status_ui <- renderUI(create_status_ui(TRUE, " Diagram generated successfully!"))
        showNotification("Diagram generated!", type = "message", duration = 5)
      } else {
        output$diagram_status_ui <- renderUI(create_status_ui(FALSE, " Failed to generate diagram"))
      }
    })

    store <- pa_store_server(input, output, session, values, function() isolate(input$diagram_type_select), function() isolate(input$diagram_instructions), "ChatGPT",
                             show = function(code, type, row) { ti <- isolate(values$title); output$diagram_preview_display <- renderUI(tagList(pa_preview_ui(code, type), hub_visual_foot_ui("Diagram", ti %||% "", "funding_diagram"))) },
                             auto_save = function(done) dsave$auto_save(done))
    dsave <- diagram_save_server("save_diagram", "diagram_generator", session$ns("diagram_preview_display"), "html", function() {
      sp <- diagram_code_spec(values$diagram_code, values$diagram_type, isolate(input$diagram_type_select), isolate(input$diagram_instructions), "ChatGPT")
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
