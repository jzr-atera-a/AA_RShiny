# modules/Strategy Canvases/de_roadmap_view.R
# Subtab: Disciplined Ent. Roadmap (view)
#
# NOTE ON FIDELITY: in the source app, this tab's "Load Data" button only
# showed a placeholder notification ("...requires data in BigQuery table")
# and never actually rendered anything - the 24 boxes always showed the
# static framework description, regardless of selection. That was a stub,
# not a design choice (the equivalent BM Canvas and DE Canvas view tabs WERE
# fully wired). This version completes it: selecting a saved roadmap and
# clicking "Load Data" now renders each step's actual generated content,
# using the exact same query/render pattern as the other two view tabs.

DE_GROUPS <- c("Who is your customer?", "What can you do for your customer?", "How does your customer acquire your product?",
               "How do you make money off your product?", "How do you design & build your product?", "How do you scale your business?")
DE_STEP_GROUP <- c(1, 1, 1, 1, 1, 2, 2, 2, 1, 2, 2, 3, 3, 6, 4, 4, 4, 3, 4, 5, 5, 5, 5, 6)

de_roadmap_view_ui <- function(id) {
  ns <- NS(id)

  # the six questions of Disciplined Entrepreneurship (B. Aulet) and the group of each step, as in the book's roadmap
  step_box <- function(step_num) {
    g <- DE_STEP_GROUP[step_num]
    div(class = paste0("de-roadmap-box x-cat rm-g", g), `data-cat` = g - 1, `data-step` = step_num,
        div(class = "de-roadmap-number", as.character(step_num)),
        div(class = "de-roadmap-title", ROADMAP_STEP_TITLES[step_num]),
        htmlOutput(ns(paste0("step", sprintf("%02d", step_num), "_content"))))
  }

  tagList(
    fluidRow(
      column(12,
             div(class = "selection-controls-box",
                 h3("Select Disciplined Entrepreneurship Roadmap", style = "margin-top: 0; color: #002C3C;"),
                 fluidRow(
                   column(3, selectInput(ns("business_area"), "Category - Business Area:", choices = NULL, width = "100%")),
                   column(3, selectInput(ns("project"), "Domain - Project:", choices = NULL, width = "100%")),
                   column(3, selectInput(ns("business_focus"), "Topic - Business Focus:", choices = NULL, width = "100%")),
                   column(3, br(), actionButton(ns("load_btn"), "Load Data", class = "btn btn-success btn-lg", icon = icon("download"), width = "100%"))
                 )))
    ),
    fluidRow(
      column(12,
             tags$div(class = "canvas-tilt", icon("rotate"), " Tip: turn the phone or tablet sideways (landscape) to see the whole roadmap; upright, scroll sideways."),
             tags$div(id = ns("canvas_area"), class = "canvas-sheet", `data-anim-type` = "canvas_sheet",
             h2("Disciplined Entrepreneurship Roadmap - 24 Steps", style = "text-align: center; color: white; margin-bottom: 20px; text-shadow: 2px 2px 4px rgba(0,0,0,0.3);"),
             div(class = "de-roadmap-container rm-sheet",
                 div(class = "rm-legend", lapply(seq_along(DE_GROUPS), function(g)
                   div(class = "rm-legend-item", span(class = paste0("rm-dot x-cat rm-g", g), `data-cat` = g - 1), DE_GROUPS[g]))),
                 # the snake: 1-6 left to right, 12-7, 13-18, 24-19 (read right to left)
                 lapply(1:4, function(r) {
                   steps <- list(1:6, 12:7, 13:18, 24:19)[[r]]
                   arrow <- if (r %% 2 == 1) "\u2192" else "\u2190"
                   tagList(
                     div(class = "rm-row", lapply(seq_along(steps), function(k) tagList(step_box(steps[k]), if (k < 6) span(class = "rm-arrow", arrow)))),
                     if (r < 4) div(class = paste("rm-down", if (r %% 2 == 1) "right" else "left"), span(class = "rm-arrow", "\u2193")))
                 }),
                 tags$svg(class = "rm-loops", xmlns = "http://www.w3.org/2000/svg")),
             tags$script(HTML(sprintf("setTimeout(function(){ if (window.bosRoadmapLoops) bosRoadmapLoops('%s'); }, 300);", ns("canvas_area")))), uiOutput(ns("foot"))
      ),
             canvas_view_actions_ui(ns), diagram_save_ui(ns("save_canvas"), formats = c("html", DIAGRAM_IMAGE_FORMATS, "csv"), palette_target = ns("canvas_area")))
    )
  )
}

de_roadmap_view_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    render_defaults <- function() {
      for (i in 1:24) {
        local({
          n <- i
          desc <- sprintf("<em>%s</em> - select a saved roadmap above and click 'Load Data' to see the generated content for this step.",
                           c("Identify broad market opportunities and segment into distinct groups",
                             "Choose the best target market to focus initial resources",
                             "Define the characteristics of your target end user",
                             "Quantify the Total Addressable Market revenue opportunity",
                             "Create detailed persona including demographics and behaviors",
                             "Map complete customer journey with your product",
                             "Define key features and specifications of your product",
                             "Calculate tangible value delivered to customers",
                             "List specific target customers for initial sales",
                             "Identify unique capabilities that differentiate you",
                             "Analyze competitive landscape and your positioning",
                             "Identify all stakeholders involved in purchase decision",
                             "Document steps to convert prospect to paying customer",
                             "Quantify opportunities in adjacent market segments",
                             "Define how you create, deliver, and capture value",
                             "Establish pricing strategy aligned with value delivered",
                             "Determine total revenue from average customer relationship",
                             "Document complete sales cycle and touchpoints",
                             "Determine total cost to acquire one customer",
                             "List critical assumptions that must be validated",
                             "Run experiments to validate or invalidate assumptions",
                             "Create simplest product that delivers core value proposition",
                             "Prove customers will actually pay for your product",
                             "Create roadmap for product development and scaling")[n])
          output[[paste0("step", sprintf("%02d", n), "_content")]] <- renderUI(HTML(paste0('<div class="de-roadmap-description">', desc, '</div>')))
        })
      }
    }
    render_defaults()
    loaded <- reactiveVal(NULL)
    canvas_sel <- function() paste(c(input$business_area, input$project, input$business_focus), collapse = " / ")
    output$foot <- renderUI({ r <- loaded(); if (is.null(r)) NULL else tags$div(style = "background:#fff;border-radius:10px;padding:10px 16px;margin-top:10px;", hub_visual_foot_ui("DE Roadmap", paste("DE Roadmap", attr(r, "sel")), "de_roadmap")) })
    canvas_saver <- diagram_save_server("save_canvas", "de_roadmap_view", session$ns("canvas_area"), "html", function() {
      r <- loaded(); t <- if (is.null(r)) "" else attr(r, "sel")
      cols <- if (is.null(r)) character(0) else names(r)[grepl("^step_", names(r))]
      list(title = if (is.null(r)) "DE Roadmap (template)" else paste("DE Roadmap", t), subtitle = t, folders = if (is.null(r)) character(0) else attr(r, "parts"),   # Business Area / Project / Business Focus: three folder levels
           bg = "#006b66", one_page = TRUE, paletted = TRUE,
           data = data.frame(step = 1:24, title = ROADMAP_STEP_TITLES[1:24],
                             content = vapply(1:24, function(n) if (n <= length(cols)) diagram_plain(as.character(r[[cols[n]]][1])) else "", ""), stringsAsFactors = FALSE))
    })

    setup_canvas_selection_cascade(input, output, session, api_manager, kind = "roadmap")

    # "Save, draw & export" (R/utils_upload_gate.R): opens the canvas just saved, as Load does, then saves it
    auto_pick <- reactiveVal(NULL); load_go <- reactiveVal(0)
    auto_show_register(session, "de_roadmap", function(cap) {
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
        result <- api_manager$bq_load_de_roadmap(sel_area, sel_project, sel_focus)

        if (nrow(result) > 0) {
          roadmap_cols <- names(result)[grepl("^step_", names(result))]
          # roadmap_cols are already in step_01_.../step_24_... order from the table schema
          for (i in seq_along(ROADMAP_STEP_FIELDS)) {
            local({
              n <- i
              col <- roadmap_cols[n]
              output[[paste0("step", sprintf("%02d", n), "_content")]] <- renderUI(
                HTML(paste0('<div class="de-roadmap-description" style="display:block;">', gsub("\n", "<br>", result[[col]][1]), '</div>'))
              )
            })
          }
          r <- result[1, , drop = FALSE]; attr(r, "sel") <- paste(c(sel_area, sel_project, sel_focus), collapse = " / "); attr(r, "parts") <- c(sel_area, sel_project, sel_focus); loaded(r)
          showNotification("✓ Roadmap loaded successfully!", type = "message")
        } else {
          showNotification("No roadmap found for this selection.", type = "warning")
        }
      }, error = function(e) {
        showNotification(paste("Error loading roadmap:", e$message), type = "error")
      })
    }, ignoreInit = TRUE)   # list(): the Load button or "Save, draw & export"
    canvas_view_actions_server(input, session, api_manager, loaded, function(f) api_manager$bq_insert_de_roadmap(f), canvas_saver)   # 1.4.24
  })
}
