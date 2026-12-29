# modules/Cloud & Data/ask_data.R
# Cloud & Data > Ask Your Data (same as the Android app): a question in plain English -> Claude writes ONE read-only
# SELECT from the real table columns -> dry run (how much it would read) -> run under your byte limit -> short answer.

ask_data_ui <- function(id) {
  ns <- NS(id)
  tagList(
    box(title = "Ask Your Data", status = "primary", solidHeader = TRUE, width = 12,
      p("Questions in plain English, answered from BigQuery. Claude writes one read-only query from your real table columns; the app checks how much it would read before running it."),
      fluidRow(column(6, selectizeInput(ns("datasets"), "Datasets", choices = c("business_strategy", "Wonderfulp_March"), selected = c("business_strategy", "Wonderfulp_March"),
                                        multiple = TRUE, options = list(create = TRUE), width = "100%")),
               column(3, numericInput(ns("limit_gb"), "Most it may read (GB)", value = 1, min = 0.01, step = 0.5)),
               column(3, br(), actionButton(ns("schema"), "Reload columns", icon = icon("table-columns")))),
      uiOutput(ns("schema_info")),
      textAreaInput(ns("question"), "Question", rows = 3, width = "100%", placeholder = "e.g. How many contacts did we add each month this year?"),
      tags$div(style = "margin-bottom:8px", lapply(c("How many funding programmes close in the next 60 days?", "Which 10 books were added most recently?",
                                                     "How many contacts per country?"), function(q) actionLink(ns(paste0("ex_", gsub("[^a-z]", "", tolower(q)))), q, style = "margin-right:14px"))),
      actionButton(ns("ask"), "Ask", icon = icon("paper-plane"), class = "btn-success"),
      uiOutput(ns("progress"))),
    box(title = "Answer", status = "info", solidHeader = TRUE, width = 12,
      uiOutput(ns("answer")), DT::DTOutput(ns("rows")),
      text_save_ui(ns("save_answer"), "Save answer")))
}

ask_data_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    schema <- reactiveVal(NULL); result <- reactiveVal(NULL); err <- reactiveVal("")
    for (q in c("How many funding programmes close in the next 60 days?", "Which 10 books were added most recently?", "How many contacts per country?")) local({
      qq <- q; observeEvent(input[[paste0("ex_", gsub("[^a-z]", "", tolower(qq)))]], updateTextAreaInput(session, "question", value = qq))
    })
    load_schema <- function() withProgress(message = "Reading the table columns...", {
      s <- tryCatch(ask_schema(cloud_project(api_manager), input$datasets %||% character(0)), error = function(e) { err(conditionMessage(e)); NULL })
      schema(s); s
    })
    observeEvent(input$schema, load_schema())
    output$schema_info <- renderUI({ s <- schema(); if (is.null(s)) return(tags$div(class = "text-muted", "The columns are read on the first question."))
      tags$div(class = "text-muted", sprintf("%d table(s) known: %s", length(s), paste(head(names(s), 12), collapse = ", ")), if (length(s) > 12) "...") })
    observeEvent(input$ask, {
      q <- trimws(input$question %||% ""); req(nzchar(q))
      err(""); result(NULL)
      if (!isTRUE(api_manager$claude_authenticated)) return(err("Claude is not connected: API Settings > AI & Mail Keys > Claude."))
      s <- schema() %||% load_schema()
      withProgress(message = "Asking...", value = 0.1, {
        r <- tryCatch(ask_data(api_manager, cloud_project(api_manager), s, q, max_bytes = (input$limit_gb %||% 1) * 1e9,
                               progress = function(m) incProgress(0.2, detail = m)), error = function(e) e)
      })
      if (inherits(r, "error")) err(conditionMessage(r)) else result(r)
    })
    output$progress <- renderUI(if (nzchar(err())) tags$div(class = "alert alert-danger", style = "white-space:pre-wrap;margin-top:8px", err()))
    output$answer <- renderUI({
      r <- result(); if (is.null(r)) return(tags$div(class = "text-muted", "Ask a question above."))
      tagList(tags$p(style = "font-size:15px", r$answer),
              tags$details(tags$summary(sprintf("The query (%s read, %d row(s))", if (r$bytes < 1e8) sprintf("%.1f MB", r$bytes / 1e6) else sprintf("%.2f GB", r$bytes / 1e9), nrow(r$rows))), tags$pre(r$sql)))
    })
    output$rows <- DT::renderDT({ r <- result(); req(r); DT::datatable(r$rows, rownames = FALSE, options = list(pageLength = 15, scrollX = TRUE)) })
    text_save_server("save_answer", tab_id = id, spec = function() {
      r <- result(); if (is.null(r)) return(list(ready = FALSE, why = "Ask a question first."))
      list(title = paste("Ask Your Data -", substr(r$question, 1, 60)),
           text = paste0("# ", r$question, "\n\n", r$answer, "\n\n## Query\n\n```sql\n", r$sql, "\n```\n"), data = r$rows)
    })
  })
}
