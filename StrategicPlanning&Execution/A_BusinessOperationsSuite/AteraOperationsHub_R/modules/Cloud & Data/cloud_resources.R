# modules/Cloud & Data/cloud_resources.R
# Cloud & Data > Cloud Overview > Resources: every resource (Cloud Asset Inventory), by type and location, searchable.

cloud_hbars <- function(x, fmt = function(v) formatC(v, format = "d", big.mark = ","), max = 15, colour = "#008A82") {
  if (!length(x)) return(tags$div(class = "text-muted", "Nothing to show."))
  x <- head(x, max); top <- max(abs(x))
  tagList(lapply(seq_along(x), function(i) tags$div(style = "margin:4px 0",
    tags$div(style = "display:flex;justify-content:space-between;font-size:12.5px", tags$span(names(x)[i]), tags$b(fmt(x[[i]]))),
    tags$div(style = "background:#e0f2f1;border-radius:3px;height:7px", tags$div(style = sprintf("background:%s;width:%.1f%%;height:7px;border-radius:3px", colour, if (top > 0) abs(x[[i]]) / top * 100 else 0))))))
}

cloud_resources_ui <- function(id) {
  ns <- NS(id)
  tagList(
    box(title = "Resources", status = "primary", solidHeader = TRUE, width = 12,
      actionButton(ns("refresh"), "Refresh", icon = icon("rotate"), class = "btn-success"),
      uiOutput(ns("status")),
      fluidRow(column(4, selectInput(ns("service"), "Service", choices = c("All services" = ""))),
               column(5, textInput(ns("search"), "Search name, type, location, label")),
               column(3, br(), checkboxInput(ns("unlabelled"), "Only resources without labels"))),
      text_save_ui(ns("save_list"), "Save list")),
    box(title = "By type and location", status = "info", solidHeader = TRUE, width = 12,
      tags$div(id = ns("charts"), style = "background:#fff;padding:8px", fluidRow(column(6, h4("By type"), uiOutput(ns("by_type"))), column(6, h4("By location"), uiOutput(ns("by_loc"))))),
      diagram_save_ui(ns("save_charts"), formats = c("html", DIAGRAM_IMAGE_FORMATS, "csv"), title = "Save charts")),
    box(title = "List", status = "info", solidHeader = TRUE, width = 12, DT::DTOutput(ns("table"))))
}

cloud_resources_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    cs <- cloud_state(session)
    observeEvent(input$refresh, withProgress(message = "Reading the resources...", cloud_run(cs, "resources", function() cs$resources <- gcp_resources(cloud_project(api_manager)))))
    output$status <- renderUI(cloud_part_status(cs, "resources"))
    observe({ r <- cs$resources; if (!is.null(r) && nrow(r)) { n <- sort(table(r$service), decreasing = TRUE)
      updateSelectInput(session, "service", choices = c("All services" = "", setNames(names(n), sprintf("%s (%d)", names(n), as.integer(n))))) } })
    rows <- reactive({
      r <- cs$resources; if (is.null(r)) return(NULL)
      q <- tolower(trimws(input$search %||% ""))
      keep <- (!nzchar(input$service %||% "") | r$service == input$service) & (!isTRUE(input$unlabelled) | !nzchar(r$labels)) &
        (!nzchar(q) | grepl(q, tolower(paste(r$name, r$type, r$location, r$labels)), fixed = TRUE))
      r[keep, , drop = FALSE]
    })
    by_type <- reactive({ r <- rows(); if (is.null(r) || !nrow(r)) c() else sort(table(paste(r$service, "/", r$kind)), decreasing = TRUE) })
    by_loc <- reactive({ r <- rows(); if (is.null(r) || !nrow(r)) c() else sort(table(ifelse(nzchar(r$location), r$location, "(none)")), decreasing = TRUE) })
    output$by_type <- renderUI(cloud_hbars(by_type()))
    output$by_loc <- renderUI(cloud_hbars(by_loc()))
    output$table <- DT::renderDT(DT::datatable(rows() %||% data.frame(), rownames = FALSE, options = list(pageLength = 25, scrollX = TRUE)))
    text_save_server("save_list", tab_id = id, spec = function() list(title = paste("Cloud resources -", cloud_project(api_manager)), data = rows()))
    diagram_save_server("save_charts", tab_id = id, target = session$ns("charts"), kind = "html", spec = function() {
      t <- by_type(); l <- by_loc()
      if (!length(t)) return(list(ready = FALSE, why = "Read the resources first."))
      list(title = "Cloud resources by type and location", subtitle = cloud_project(api_manager),
           data = rbind(data.frame(Section = "By type", Item = names(t), Value = as.integer(t)), data.frame(Section = "By location", Item = names(l), Value = as.integer(l))))
    })
  })
}
