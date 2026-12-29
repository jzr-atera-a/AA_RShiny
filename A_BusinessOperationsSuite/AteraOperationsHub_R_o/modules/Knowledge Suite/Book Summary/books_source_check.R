# modules/Book Summary/books_source_check.R
# ---- module --------------------------------------------------------------------------------------
# id:           books_source_check
# name:         Book Summary Source Check
# label:        Source Check
# icon:         check-double
# description:  Opens each summary row's reference and shows the passage that supports it, with a link to that spot
# packages:     shiny, shinydashboard, DT
# api_optional: bigquery
# --------------------------------------------------------------------------------------------------

books_source_check_ui <- function(id) {
  ns <- NS(id)
  tagList(fluidRow(box(title = "Check a summary against its references", status = "primary", solidHeader = TRUE, width = 12,
    tags$p("For every row with a reference link, the page (or PDF) is opened and the passage that best matches the row's text is shown, with its PDF page and a link that opens the source at that passage. ",
           "Support: found = most of the row's key words are in one passage; partly / weak = some; not found = none. It compares words, so a correct paraphrase can still show 'partly': read the passage."),
    fluidRow(column(8, selectInput(ns("book"), "Book:", choices = NULL, width = "100%")),
             column(4, br(), actionButton(ns("go"), "Check sources", icon = icon("check-double"), class = "btn-primary", style = "width:100%"))),
    uiOutput(ns("stats")),
    DT::DTOutput(ns("table")),
    text_save_ui(ns("save_csv"), "Save"))))
}

books_source_check_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    res <- reactiveVal(NULL)
    observe({
      api_manager$state_trigger_books()
      tax <- tryCatch(api_manager$bq_get_books_taxonomy(), error = function(e) NULL)
      if (is.data.frame(tax) && nrow(tax)) updateSelectInput(session, "book", choices = sort(unique(tax$book_name)))
    })
    observeEvent(input$go, {
      b <- input$book; if (is.null(b) || !nzchar(b)) { showNotification("Pick a book (BigQuery must be connected).", type = "warning"); return() }
      rows <- tryCatch(api_manager$bq_query(sprintf("SELECT * FROM `%s` WHERE book_name = '%s' ORDER BY id", api_manager$bq_full_table_books, safe_sql_escape(b))), error = function(e) NULL)
      if (!is.data.frame(rows) || !nrow(rows)) { showNotification("No rows for this book.", type = "warning"); return() }
      withProgress(message = "Opening the references ...", value = 0, {
        d <- sc_check_book_rows(rows, progress = function(k, n, u) incProgress(1 / max(1, n), detail = sprintf("%d of %d: %s", k, n, substr(u, 1, 60))))
      })
      res(d)
    })
    output$stats <- renderUI({ d <- res(); if (is.null(d)) return(NULL)
      t <- table(factor(d$Support, levels = c("found", "partly", "weak", "not found", "could not read", "no source")))
      tags$div(lapply(names(t), function(k) tags$span(class = "lib-stat", tags$b(t[[k]]), k))) })
    output$table <- DT::renderDT({
      d <- res(); if (is.null(d)) return(NULL)
      show <- data.frame(Chapter = d$Chapter, Section = d$Section, Support = d$Support, Page = d$Page,
                         Passage = mapply(function(p, c) if (nzchar(p)) sc_highlight(p, c) else "", d$Passage, d$Claim, USE.NAMES = FALSE),
                         Open = sc_a(d$Link), Problem = d$Error, Summary_text = substr(d$Claim, 1, 300), stringsAsFactors = FALSE)
      DT::datatable(show, rownames = FALSE, filter = "top", escape = setdiff(names(show), c("Passage", "Open")), options = list(pageLength = 10, scrollX = TRUE))
    })
    text_save_server("save_csv", tab_id = id, spec = function() list(title = paste(input$book %||% "Book", "- source check"), data = res(), folders = { d <- res(); if (is.data.frame(d) && nrow(d) && all(c("genre", "topic") %in% names(d))) c(d$genre[1], d$topic[1], input$book) else input$book }), drive = "bns")
  })
}
