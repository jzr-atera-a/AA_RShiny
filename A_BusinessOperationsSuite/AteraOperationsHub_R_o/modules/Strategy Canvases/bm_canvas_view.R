# modules/Strategy Canvases/bm_canvas_view.R
# Subtab: Business Model Canvas (view)

bm_canvas_view_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      column(12,
             div(class = "selection-controls-box",
                 h3("Select Business Model Canvas", style = "margin-top: 0; color: #002C3C;"),
                 fluidRow(
                   column(3, selectInput(ns("business_area"), "Category - Business Area:", choices = NULL, width = "100%")),
                   column(3, selectInput(ns("project"), "Domain - Project:", choices = NULL, width = "100%")),
                   column(3, selectInput(ns("business_focus"), "Topic - Business Focus:", choices = NULL, width = "100%")),
                   column(3, br(), actionButton(ns("load_btn"), "Load Canvas", class = "btn btn-success btn-lg", icon = icon("download"), width = "100%"))
                 )))
    ),
    fluidRow(
      column(12,
             tags$div(class = "canvas-tilt", icon("rotate"), " Tip: turn the phone or tablet sideways (landscape) to see the whole canvas; upright, scroll sideways."),
             tags$div(id = ns("canvas_area"), class = "canvas-sheet", `data-anim-type` = "canvas_sheet",
             h2("Business Model Canvas", style = "text-align: center; color: white; margin-bottom: 20px; text-shadow: 2px 2px 4px rgba(0,0,0,0.3);"),
             div(class = "canvas-grid",
                 div(`data-cat` = 0, class = "canvas-section x-cat key-partners partners",
                     div(class = "section-title", span(class = "section-icon", "🤝"), "Key Partners"), htmlOutput(ns("f_key_partners"))),
                 div(`data-cat` = 1, class = "canvas-section x-cat key-activities activities",
                     div(class = "section-title", span(class = "section-icon", "⚡"), "Key Activities"), htmlOutput(ns("f_key_activities"))),
                 div(`data-cat` = 2, class = "canvas-section x-cat key-resources resources",
                     div(class = "section-title", span(class = "section-icon", "🏗️"), "Key Resources"), htmlOutput(ns("f_key_resources"))),
                 div(`data-cat` = 3, class = "canvas-section x-cat value-propositions value-prop",
                     div(class = "section-title", span(class = "section-icon", "🎁"), "Value Propositions"), htmlOutput(ns("f_value_propositions"))),
                 div(`data-cat` = 4, class = "canvas-section x-cat customer-relationships relationships",
                     div(class = "section-title", span(class = "section-icon", "💝"), "Customer Relationships"), htmlOutput(ns("f_customer_relationships"))),
                 div(`data-cat` = 5, class = "canvas-section x-cat channels channels-grid",
                     div(class = "section-title", span(class = "section-icon", "📢"), "Channels"), htmlOutput(ns("f_channels"))),
                 div(`data-cat` = 6, class = "canvas-section x-cat customer-segments segments",
                     div(class = "section-title", span(class = "section-icon", "👥"), "Customer Segments"), htmlOutput(ns("f_customer_segments"))),
                 div(`data-cat` = 7, class = "canvas-section x-cat cost-structure costs",
                     div(class = "section-title", span(class = "section-icon", "💰"), "Cost Structure"), htmlOutput(ns("f_cost_structure"))),
                 div(`data-cat` = 8, class = "canvas-section x-cat revenue-streams revenue",
                     div(class = "section-title", span(class = "section-icon", "💵"), "Revenue Streams"), htmlOutput(ns("f_revenue_streams")))
             ), uiOutput(ns("foot"))),
             canvas_view_actions_ui(ns), diagram_save_ui(ns("save_canvas"), formats = c("html", DIAGRAM_IMAGE_FORMATS, "csv"), palette_target = ns("canvas_area")))
    )
  )
}

# Default reference-framework content shown before any canvas is loaded
# (ported from the source app's loadDefaultCanvas()).
bm_canvas_default_html <- list(
  key_partners = '<p><strong>Who are our Key Partners?</strong></p><p><strong>Who are our key suppliers?</strong></p><p><strong>Which Key Resources are we acquiring from partners?</strong></p><p><strong>Which Key Activities do partners perform?</strong></p><hr><p><strong>Motivations for partnerships:</strong></p><ul><li>Optimization and economy of scale</li><li>Reduction of risk and uncertainty</li><li>Acquisition of particular resources and activities</li></ul>',
  key_activities = '<p><strong>What Key Activities does our Value Proposition require?</strong></p><p><strong>Our Distribution Channels?</strong></p><p><strong>Customer Relationships?</strong></p><p><strong>Revenue Streams?</strong></p><hr><p><strong>Categories:</strong></p><ul><li>Production</li><li>Problem Solving</li><li>Platform/Network</li></ul>',
  key_resources = '<p><strong>What Key Resources does our Value Proposition require?</strong></p><p><strong>Our Distribution Channels?</strong></p><p><strong>Customer Relationships?</strong></p><p><strong>Revenue Streams?</strong></p><hr><p><strong>Types of resources:</strong></p><ul><li>Physical</li><li>Intellectual</li><li>Human</li><li>Financial</li></ul>',
  value_propositions = "<p><strong>What value do we deliver to the customer?</strong></p><p><strong>Which one of our customer's problems are we helping to solve?</strong></p><p><strong>What bundles of products and services are we offering to each Customer Segment?</strong></p><p><strong>Which customer needs are we satisfying?</strong></p><hr><p><strong>Characteristics:</strong></p><ul><li>Newness</li><li>Performance</li><li>Customization</li><li>Getting the Job Done</li><li>Design</li><li>Brand/Status</li><li>Price</li><li>Cost Reduction</li><li>Risk Reduction</li><li>Accessibility</li><li>Convenience/Usability</li></ul>",
  customer_relationships = '<p><strong>What type of relationship does each Customer Segment expect?</strong></p><p><strong>Which ones have we established?</strong></p><p><strong>How are they integrated?</strong></p><p><strong>How costly are they?</strong></p><hr><p><strong>Categories:</strong></p><ul><li>Personal assistance</li><li>Dedicated assistance</li><li>Self-service</li><li>Automated services</li><li>Communities</li><li>Co-creation</li></ul>',
  channels = '<p><strong>Through which Channels do our Customer Segments want to be reached?</strong></p><p><strong>How are we reaching them now?</strong></p><p><strong>How are our Channels integrated?</strong></p><p><strong>Which ones work best?</strong></p><p><strong>Which ones are most cost-efficient?</strong></p><hr><p><strong>Channel phases:</strong></p><ul><li>1. Awareness</li><li>2. Evaluation</li><li>3. Purchase</li><li>4. Delivery</li><li>5. After sales</li></ul>',
  customer_segments = '<p><strong>For whom are we creating value?</strong></p><p><strong>Who are our most important customers?</strong></p><hr><p><strong>Groups of people or organizations:</strong></p><ul><li>Mass market</li><li>Niche market</li><li>Segmented</li><li>Diversified</li><li>Multi-sided platforms</li></ul><hr><p><strong>Customer characteristics:</strong></p><ul><li>Common needs</li><li>Common behaviors</li><li>Common attributes</li><li>Profitability</li><li>Distribution channels</li><li>Relationship types</li></ul>',
  cost_structure = '<p><strong>What are the most important costs inherent in our business model?</strong></p><p><strong>Which Key Resources are most expensive?</strong></p><p><strong>Which Key Activities are most expensive?</strong></p><hr><p><strong>Is your business more:</strong></p><ul><li>Cost Driven (leanest cost structure, low price value proposition, maximum automation, extensive outsourcing)</li><li>Value Driven (focused on value creation, premium value propositions)</li></ul><hr><p><strong>Sample characteristics:</strong></p><ul><li>Fixed Costs</li><li>Variable costs</li><li>Economies of scale</li><li>Economies of scope</li></ul>',
  revenue_streams = '<p><strong>What value are our customers really willing to pay for?</strong></p><p><strong>For what do they currently pay?</strong></p><p><strong>How are they currently paying?</strong></p><p><strong>How would they prefer to pay?</strong></p><p><strong>How much does each Revenue Stream contribute to overall revenues?</strong></p><hr><p><strong>Types:</strong></p><ul><li>Asset sale</li><li>Usage fee</li><li>Subscription fees</li><li>Lending/Renting/Leasing</li><li>Licensing</li><li>Brokerage fees</li><li>Advertising</li></ul><hr><p><strong>Fixed Menu Pricing:</strong></p><ul><li>List price</li><li>Product feature dependent</li><li>Customer segment dependent</li><li>Volume dependent</li></ul><hr><p><strong>Dynamic Pricing:</strong></p><ul><li>Negotiation</li><li>Yield management</li><li>Real-time-market</li></ul>'
)

bm_canvas_view_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    render_defaults <- function() {
      for (field in BM_CANVAS_FIELDS) {
        local({
          f <- field
          extra <- if (f %in% c("cost_structure", "revenue_streams")) "two-column-content" else ""
          output[[paste0("f_", f)]] <- renderUI(HTML(paste0('<div class="section-content ', extra, '">', bm_canvas_default_html[[f]], '</div>')))
        })
      }
    }
    render_defaults()
    loaded <- reactiveVal(NULL)   # the canvas row shown (NULL = the template)
    canvas_sel <- function() paste(c(input$business_area, input$project, input$business_focus), collapse = " / ")
    output$foot <- renderUI({ r <- loaded(); if (is.null(r)) NULL else tags$div(style = "background:#fff;border-radius:10px;padding:10px 16px;margin-top:10px;", hub_visual_foot_ui("Business Model Canvas", paste("Business Model Canvas", attr(r, "sel")), "bm_canvas")) })
    canvas_saver <- diagram_save_server("save_canvas", "bm_canvas_view", session$ns("canvas_area"), "html", function() {
      r <- loaded(); t <- if (is.null(r)) "" else attr(r, "sel")
      list(title = if (is.null(r)) "Business Model Canvas (template)" else paste("Business Model Canvas", t), subtitle = t, folders = if (is.null(r)) character(0) else attr(r, "parts"),   # Business Area / Project / Business Focus: three folder levels
           bg = "#006b66", one_page = TRUE, paletted = TRUE,
           data = data.frame(box = BM_CANVAS_LABELS, content = vapply(BM_CANVAS_FIELDS, function(f) diagram_plain(if (is.null(r)) bm_canvas_default_html[[f]] else as.character(r[[f]][1])), ""),
                             stringsAsFactors = FALSE))
    })

    setup_canvas_selection_cascade(input, output, session, api_manager, kind = "bm")

    # "Save, draw & export" (R/utils_upload_gate.R): opens the canvas just saved, as Load does, then saves it
    auto_pick <- reactiveVal(NULL); load_go <- reactiveVal(0)
    auto_show_register(session, "bm_canvas", function(cap) {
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
        result <- api_manager$bq_load_bm_canvas(sel_area, sel_project, sel_focus)

        if (nrow(result) > 0) {
          for (field in BM_CANVAS_FIELDS) {
            local({
              f <- field
              extra <- if (f %in% c("cost_structure", "revenue_streams")) "two-column-content" else ""
              output[[paste0("f_", f)]] <- renderUI(canvas_html_field(result[[f]][1], extra))
            })
          }
          r <- result[1, , drop = FALSE]; attr(r, "sel") <- paste(c(sel_area, sel_project, sel_focus), collapse = " / "); attr(r, "parts") <- c(sel_area, sel_project, sel_focus); loaded(r)
          showNotification("✓ Canvas loaded successfully!", type = "message")
        } else {
          showNotification("No canvas found for this selection. Showing default template.", type = "warning")
          render_defaults(); loaded(NULL)
        }
      }, error = function(e) {
        showNotification(paste("Error loading canvas:", e$message), type = "error")
        render_defaults(); loaded(NULL)
      })
    }, ignoreInit = TRUE)   # list(): the Load button or "Save, draw & export"
    canvas_view_actions_server(input, session, api_manager, loaded, function(f) api_manager$bq_insert_bm_canvas(f), canvas_saver)   # 1.4.24
  })
}
