# modules/Library/lib_templates.R
# ---- module --------------------------------------------------------------------------------------
# id:           lib_templates
# name:         Library Templates and Examples
# label:        Templates and Examples
# icon:         th-large
# description:  Every framework, tool and design the app can make, plus the worked examples that come with it, in one gallery
# packages:     shiny, shinydashboard, DT
# --------------------------------------------------------------------------------------------------

lib_templates_ui <- function(id) {
  ns <- NS(id)
  tagList(fluidRow(box(title = "Templates and worked examples", status = "primary", solidHeader = TRUE, width = 12,
    tags$p("Pick a row and press 'Use it': frameworks open in their Generate tab with the framework chosen; worked examples open ready to load."),
    DT::DTOutput(ns("table")),
    tags$div(style = "margin-top:8px", actionButton(ns("use"), "Use it", icon = icon("arrow-right"), class = "btn-primary"),
             tags$span(style = "color:#7f8c8d;font-size:12px;margin-left:10px", "Type in the boxes above the columns to filter, e.g. 'SWOT' or 'Six Sigma'.")))))
}

lib_templates_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    g <- lib_gallery()
    output$table <- DT::renderDT(DT::datatable(g[, c("Suite", "Group", "Name", "Description")], rownames = FALSE, selection = "single", filter = "top",
                                               options = list(pageLength = 15, scrollX = TRUE)))
    observeEvent(input$use, {
      s <- input$table_rows_selected; if (!length(s)) { showNotification("Pick a row first.", type = "warning"); return() }
      r <- g[s, ]
      switch(r$action,
        diagram = { api_manager$set_pending_diagram_selection(r$id); app_nav(session, "generate_diagram") },
        sixsigma = { api_manager$set_pending_sixsigma_selection(r$id); app_nav(session, "generate_sixsigma") },
        techdesign = { p <- strsplit(r$id, "::", fixed = TRUE)[[1]]; td_goto_generate(api_manager, session, p[1], p[2], "") },
        example_wheel = { api_manager$set_pending_bulk_text_diagram(qw_template_text()); app_nav(session, "diagram_bulk_import") },
        example_td = { api_manager$set_pending_bulk_text_techdesign(td_seed_texts()[[r$id]]); app_nav(session, "techdesign_bulk_import") },
        example_matrix = app_nav(session, "techdesign_matrix"),
        example_ig = app_nav(session, "techdesign_infographic"))
      showNotification(sprintf("Opened: %s", r$Name), type = "message", duration = 4)
    })
  })
}
