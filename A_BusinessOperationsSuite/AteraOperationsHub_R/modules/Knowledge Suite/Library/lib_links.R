# modules/Library/lib_links.R
# ---- module --------------------------------------------------------------------------------------
# id:           lib_links
# name:         Library Links Map
# label:        Links Map
# icon:         project-diagram
# description:  The links between saved items (book -> diagram -> decision ...) as a map and a list
# packages:     shiny, shinydashboard, DT
# api_optional: bigquery
# --------------------------------------------------------------------------------------------------

lib_links_ui <- function(id) {
  ns <- NS(id)
  tagList(fluidRow(box(title = "Links between your items", status = "primary", solidHeader = TRUE, width = 12,
    tags$p("Make links in Search and Ask (select two results, then 'Link'). Each dot is an item, each line a link; hover for details."),
    actionButton(ns("refresh"), "Refresh", icon = icon("sync")),
    export_controls_ui(ns, ns("export_target"), "library_links"),
    uiOutput(ns("map")),
    h4("All links"),
    DT::DTOutput(ns("table")),
    actionButton(ns("delete"), "Delete the selected link", icon = icon("trash"), class = "btn-danger"))))
}

lib_links_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    links <- reactiveVal(list())
    load <- function() links(lib_all(api_manager, "link"))
    observeEvent(input$refresh, load(), ignoreNULL = FALSE)
    observeEvent(LIB_CHANGED(), load(), ignoreInit = TRUE)   # a link made in Search and Ask
    output$map <- renderUI(export_capture_wrapper(session$ns, lib_links_svg(links()), "Library links"))
    output$table <- DT::renderDT({
      l <- links(); if (!length(l)) return(NULL)
      DT::datatable(data.frame(From = vapply(l, function(x) paste(lib_suite_label(x$a$suite), "-", x$a$title), ""),
                               To = vapply(l, function(x) paste(lib_suite_label(x$b$suite), "-", x$b$title), ""),
                               Note = vapply(l, function(x) lib_chr(x$note), ""), Saved = vapply(l, function(x) substr(lib_chr(x$updated), 1, 16), ""),
                               Synced = vapply(l, function(x) if (isTRUE(x$synced)) "BigQuery" else "this computer", ""), stringsAsFactors = FALSE),
                    rownames = FALSE, selection = "single", filter = "top", options = list(pageLength = 10, scrollX = TRUE))
    })
    observeEvent(input$delete, {
      s <- input$table_rows_selected; l <- links()
      if (!length(s)) { showNotification("Select a link first.", type = "warning"); return() }
      lib_delete(api_manager, l[[s]]); load(); showNotification("Link deleted.", type = "message")
    })
  })
}
