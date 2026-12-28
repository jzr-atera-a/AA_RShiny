# modules/Home/app_diagram_directory.R
# Start Here > Diagram Directory: every diagram the app can draw, with what it shows, where it is made, how it animates,
# and the result of the last quality check (R/hub_directory.R).
app_diagram_directory_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(box(title = tagList(icon("list-check"), " Diagram Directory: every diagram in the app"), status = "primary", solidHeader = TRUE, width = 12,
      uiOutput(ns("sum")),
      fluidRow(column(4, selectInput(ns("suite"), "Suite", choices = c("All suites" = ""), width = "100%")),
               column(8, div(style = "margin-top:25px;display:flex;gap:10px;flex-wrap:wrap;",
                             actionButton(ns("open"), "Open the selected diagram's Generate tab", icon = icon("arrow-right"), class = "btn-primary"),
                             downloadButton(ns("csv"), "Download the directory (CSV)", class = "btn-default")))),
      DT::DTOutput(ns("tbl")))))
}
app_diagram_directory_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    d0 <- reactive({ d <- hub_directory(); q <- hub_directory_qc(); d$check <- if (is.null(q$items)) "Not checked" else { v <- q$items$result[match(d$id, q$items$id)]; ifelse(is.na(v), "Not checked", v) }; d })
    observe({ s <- unique(d0()$suite); updateSelectInput(session, "suite", choices = c("All suites" = "", stats::setNames(s, s)), selected = isolate(input$suite)) })
    shown <- reactive({ d <- d0(); if (nzchar(input$suite %||% "")) d <- d[d$suite == input$suite, , drop = FALSE]; d })
    output$sum <- renderUI({ d <- d0(); q <- hub_directory_qc(); n <- table(d$suite)
      tagList(p(tags$b(sprintf("%d diagrams. ", nrow(d))), paste(sprintf("%s: %d", names(n), as.integer(n)), collapse = " \u00b7 ")),
              p(style = "color:#4A5A63;font-size:13px;", "Every one asks Claude for an explanation and, with the source box ticked, for sources that the app opens and checks. ",
                if (!is.null(q)) sprintf("Last quality check: version %s, %s.", q$version, q$date))) })
    output$tbl <- DT::renderDT({ d <- shown()[, c("label", "suite", "where", "desc", "anim", "check")]; names(d) <- c("Diagram", "Suite", "Where to make it", "What it shows", "How it animates", "Quality check")
      DT::datatable(d, selection = "single", rownames = FALSE, options = list(pageLength = 25, scrollX = TRUE, autoWidth = FALSE)) })
    observeEvent(input$open, {
      i <- input$tbl_rows_selected; if (!length(i)) return(showNotification("Select a row first.", type = "warning"))
      r <- shown()[i, ]; nav_goto(session, r$module)
      c0 <- Find(function(x) x$id == r$id, hub_reco_catalog())
      if (!is.null(c0) && length(c0$presets)) session$rootScope()$sendCustomMessage("hub-prefill", lapply(seq_along(c0$presets), function(k) list(id = paste0(c0$module, "-", names(c0$presets)[k]), value = c0$presets[[k]], delay = 400 * k)))
    })
    output$csv <- downloadHandler(filename = "Atera Hub - Diagram Directory.csv", content = function(file) utils::write.csv(d0(), file, row.names = FALSE, fileEncoding = "UTF-8"))
  })
}
