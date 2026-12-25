# modules/Strategy Canvases/de_canvas_view.R
# Subtab: Disciplined Ent. Canvas (view)

DE_BOX_META <- list(
  list(num = 1, field = "raison_detre", title = "Raison d'Être", subtitle = "Why are you in business?",
       default = "Mission, Passion, Values, Initial Assets, Initial Idea"),
  list(num = 2, field = "initial_market", title = "Initial Market", subtitle = "Who is your customer?",
       default = "Beachhead, End User Profile, TAM, Persona, First 10 Customers"),
  list(num = 3, field = "value_creation", title = "Value Creation", subtitle = "What can you do for your customer?",
       default = "Use Case, Product Description, Problem Being Solved, Quantified Value Proposition"),
  list(num = 4, field = "competitive_advantage", title = "Competitive Advantage", subtitle = "Why you?",
       default = "Moats, Core, Competitive Positioning"),
  list(num = 5, field = "customer_acquisition", title = "Customer Acquisition", subtitle = "How does your customer acquire your product?",
       default = "DMU, Process to Acquire Customer, Windows of Opportunity, Possible Triggers"),
  list(num = 6, field = "product_unit_economics", title = "Product Unit Economics", subtitle = "Can you make money?",
       default = "Business Model, Estimated Pricing, Short/Medium/Long Term LTV and COCA"),
  list(num = 7, field = "sales", title = "Sales", subtitle = "How do you sell your product?",
       default = "Preferred Sales Channel, Sales Funnel, Short/Medium/Long Term Mix"),
  list(num = 8, field = "overall_economics", title = "Overall Economics", subtitle = "Does your product make money?",
       default = "Estimated R&D Expenses, Estimated G&A Expenses, LTV/COCA Ratio High Enough"),
  list(num = 9, field = "design_build", title = "Design & Build", subtitle = "How do you produce the product?",
       default = "Identify Key Assumptions, Test Key Assumptions, MVBP, Tracking Metrics"),
  list(num = 10, field = "scaling", title = "Scaling", subtitle = "How do you scale?",
       default = "Product Plan for Beachhead, Next Market, Product Plan Beyond Beachhead, Follow-on TAM")
)

de_canvas_view_ui <- function(id) {
  ns <- NS(id)

  box_div <- function(meta) {
    # the reading-order arrows of the official canvas (1 v 2 > 3 ^ 4 > 5 v 6 > 7 ^ 8 > 9 v 10)
    arrow <- switch(as.character(meta$num), "1" = "down", "5" = "down", "9" = "down", "3" = "up", "7" = "up", "2" = "right", "4" = "right", "6" = "right", "8" = "right", "")
    div(class = paste0("de-box x-cat de-box", meta$num), `data-cat` = meta$num - 1,
        div(class = "de-box-number", as.character(meta$num)),
        if (nzchar(arrow)) div(class = paste("de-arrow x-cat-keep", arrow), c(down = "\u2193", up = "\u2191", right = "\u2192")[[arrow]]),
        div(class = "de-box-title", meta$title),
        div(class = "de-box-subtitle", meta$subtitle),
        htmlOutput(ns(paste0("box", meta$num, "_content"))))
  }

  tagList(
    fluidRow(
      column(12,
             div(class = "selection-controls-box",
                 h3("Select Disciplined Entrepreneurship Canvas", style = "margin-top: 0; color: #002C3C;"),
                 fluidRow(
                   column(3, selectInput(ns("business_area"), "Category - Business Area:", choices = NULL, width = "100%")),
                   column(3, selectInput(ns("project"), "Domain - Project:", choices = NULL, width = "100%")),
                   column(3, selectInput(ns("business_focus"), "Topic - Business Focus:", choices = NULL, width = "100%")),
                   column(3, br(), actionButton(ns("load_btn"), "Load Data", class = "btn btn-success btn-lg", icon = icon("download"), width = "100%"))
                 )))
    ),
    fluidRow(
      column(12,
             tags$div(class = "canvas-tilt", icon("rotate"), " Tip: turn the phone or tablet sideways (landscape) to see the whole canvas; upright, scroll sideways."),
             tags$div(id = ns("canvas_area"), class = "canvas-sheet", `data-anim-type` = "canvas_sheet",
             h2("The Disciplined Entrepreneurship Canvas", style = "text-align: center; color: white; margin-bottom: 20px; text-shadow: 2px 2px 4px rgba(0,0,0,0.3);"),
             div(class = "de-canvas-grid", lapply(DE_BOX_META, box_div)), uiOutput(ns("foot"))),
             canvas_view_actions_ui(ns), diagram_save_ui(ns("save_canvas"), formats = c("html", DIAGRAM_IMAGE_FORMATS, "csv"), palette_target = ns("canvas_area")))
    )
  )
}

de_canvas_view_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    render_defaults <- function() {
      for (meta in DE_BOX_META) {
        local({
          m <- meta
          output[[paste0("box", m$num, "_content")]] <- renderUI(de_box_html_field(m$default))
        })
      }
    }
    render_defaults()
    loaded <- reactiveVal(NULL)
    canvas_sel <- function() paste(c(input$business_area, input$project, input$business_focus), collapse = " / ")
    output$foot <- renderUI({ r <- loaded(); if (is.null(r)) NULL else tags$div(style = "background:#fff;border-radius:10px;padding:10px 16px;margin-top:10px;", hub_visual_foot_ui("DE Canvas", paste("DE Canvas", attr(r, "sel")), "de_canvas")) })
    canvas_saver <- diagram_save_server("save_canvas", "de_canvas_view", session$ns("canvas_area"), "html", function() {
      r <- loaded(); t <- if (is.null(r)) "" else attr(r, "sel")
      list(title = if (is.null(r)) "DE Canvas (template)" else paste("DE Canvas", t), subtitle = t, folders = if (is.null(r)) character(0) else attr(r, "parts"),   # Business Area / Project / Business Focus: three folder levels
           bg = "#006b66", one_page = TRUE, paletted = TRUE,
           data = data.frame(no = vapply(DE_BOX_META, `[[`, 0, "num"), box = vapply(DE_BOX_META, `[[`, "", "title"), question = vapply(DE_BOX_META, `[[`, "", "subtitle"),
                             content = vapply(DE_BOX_META, function(m) diagram_plain(if (is.null(r)) m$default else as.character(r[[m$field]][1])), ""), stringsAsFactors = FALSE))
    })

    setup_canvas_selection_cascade(input, output, session, api_manager, kind = "de")

    # "Save, draw & export" (R/utils_upload_gate.R): opens the canvas just saved, as Load does, then saves it
    auto_pick <- reactiveVal(NULL); load_go <- reactiveVal(0)
    auto_show_register(session, "de_canvas", function(cap) {
      r <- cap$rows
      auto_pick(list(area = as.character(r$business_area[1]), project = as.character(r$project[1]), focus = as.character(r$business_focus[1])))
      load_go(isolate(load_go()) + 1)
    }, save = function(done) canvas_saver$auto_save(done))
    observeEvent(list(input$load_btn, load_go()), {
      ap <- auto_pick(); auto_pick(NULL)
      sel_area <- ap$area %||% input$business_area; sel_project <- ap$project %||% input$project; sel_focus <- ap$focus %||% input$business_focus
      if (!api_manager$bq_authenticated) { showNotification("Please authenticate first (API Settings > BigQuery Config)", type = "error"); return() }
      if (nchar(sel_area %||% "") == 0 || nchar(sel_project %||% "") == 0 || nchar(sel_focus %||% "") == 0) {
        showNotification("Please select Business Area, Project, and Business Focus", type = "warning")
        return()
      }

      tryCatch({
        result <- api_manager$bq_load_de_canvas(sel_area, sel_project, sel_focus)

        if (nrow(result) > 0) {
          for (meta in DE_BOX_META) {
            local({
              m <- meta
              output[[paste0("box", m$num, "_content")]] <- renderUI(de_box_html_field(result[[m$field]][1]))
            })
          }
          r <- result[1, , drop = FALSE]; attr(r, "sel") <- paste(c(sel_area, sel_project, sel_focus), collapse = " / "); attr(r, "parts") <- c(sel_area, sel_project, sel_focus); loaded(r)
          showNotification("✓ DE Canvas loaded successfully!", type = "message")
        } else {
          showNotification("No DE Canvas found for this selection.", type = "warning")
        }
      }, error = function(e) {
        showNotification(paste("Error loading DE Canvas:", e$message), type = "error")
      })
    }, ignoreInit = TRUE)   # list(): the Load button or "Save, draw & export"
    canvas_view_actions_server(input, session, api_manager, loaded, function(f) api_manager$bq_insert_de_canvas(f), canvas_saver)   # 1.4.24
  })
}
