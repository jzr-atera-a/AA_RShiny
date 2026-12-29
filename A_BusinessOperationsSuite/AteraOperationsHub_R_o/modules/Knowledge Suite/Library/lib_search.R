# modules/Library/lib_search.R
# ---- module --------------------------------------------------------------------------------------
# id:           lib_search
# name:         Library Search and Ask
# label:        Search and Ask
# icon:         search
# description:  Search everything saved in every suite, Google Drive and the Library; link items; ask questions answered from your own work
# packages:     shiny, shinydashboard, DT
# api_optional: bigquery, claude
# --------------------------------------------------------------------------------------------------

lib_search_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(box(title = "Search everything you have saved", status = "primary", solidHeader = TRUE, width = 12,
      fluidRow(
        column(7, textInput(ns("q"), "Words to find (all must appear):", placeholder = "e.g. pricing power moat", width = "100%")),
        column(2, br(), actionButton(ns("go"), "Search", icon = icon("search"), class = "btn-primary", style = "width:100%")),
        column(3, numericInput(ns("limit"), "Items per suite:", value = 25, min = 5, max = 100, step = 5))),
      checkboxGroupInput(ns("suites"), "Look in:", choices = setNames(names(LIB_SUITES), LIB_SUITES), selected = names(LIB_SUITES), inline = TRUE),
      htmlOutput(ns("status")),
      DT::DTOutput(ns("results")),
      tags$div(style = "margin-top:10px",
        actionButton(ns("open"), "Open the selected item", icon = icon("external-link-alt")),
        tags$span(style = "display:inline-block;width:14px"),
        tags$span(style = "display:inline-block;width:320px;vertical-align:middle", textInput(ns("link_note"), NULL, placeholder = "How are they related? (optional)", width = "100%")),
        actionButton(ns("link"), "Link the two selected items", icon = icon("link")),
        tags$p(style = "color:#7f8c8d;font-size:12px;margin-top:6px",
               "Select rows in the table (tap them). Links show in the Links Map and as [[links]] in Markdown exports."))
    )),
    fluidRow(box(title = "Ask your library", status = "success", solidHeader = TRUE, width = 12,
      tags$p("The Editing Tool answers from the search results above only and cites them as [1], [2] ... (hover a number to see the item). ",
             "If your saved work does not cover the question, it says so."),
      textAreaInput(ns("question"), "Question:", rows = 3, width = "100%", placeholder = "e.g. What have I saved about pricing strategy, and which decisions used it?"),
      fluidRow(
        column(4, actionButton(ns("ask"), "Ask", icon = icon("comments"), class = "btn-success", style = "width:100%")),
        column(8, checkboxInput(ns("ask_search"), "Search first with the main words of the question (when the table is empty)", value = TRUE))),
      uiOutput(ns("answer"))
    ))
  )
}

lib_search_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    res <- reactiveVal(NULL)

    run_search <- function(q) {
      if (!lib_bq_on(api_manager)) output$status <- renderUI(tags$div(class = "status-warning", "BigQuery is not connected: only the Library and Google Drive are searched."))
      withProgress(message = "Searching ...", value = 0.5, { d <- lib_search(api_manager, q, input$suites, input$limit %||% 25) })
      res(d)
      output$status <- renderUI(tags$div(class = if (nrow(d)) "status-success" else "status-info",
        if (nrow(d)) sprintf("%d item(s) found: %s.", nrow(d), paste(vapply(split(d$suite, d$suite), function(x) sprintf("%s %d", lib_suite_label(x[1]), length(x)), ""), collapse = ", ")) else "Nothing found. Try fewer or shorter words."))
      d
    }
    observeEvent(input$go, { if (!nzchar(trimws(input$q))) { showNotification("Type something to find.", type = "warning"); return() }; run_search(input$q) })

    output$results <- DT::renderDT({
      d <- res(); if (is.null(d)) return(NULL)
      show <- data.frame(`#` = seq_len(nrow(d)), Suite = lib_suite_label(d$suite), Title = d$title, Where = d$place, Matches = d$hits,
                         Snippet = substr(gsub("\\s+", " ", d$snippet), 1, 220), Saved = substr(d$created_at, 1, 16), check.names = FALSE, stringsAsFactors = FALSE)
      DT::datatable(show, rownames = FALSE, filter = "top", selection = "multiple", options = list(pageLength = 10, scrollX = TRUE))
    })

    observeEvent(input$open, {
      d <- res(); s <- input$results_rows_selected
      if (is.null(d) || !length(s)) { showNotification("Select an item first.", type = "warning"); return() }
      r <- d[s[1], ]
      if (r$suite == "drive") { if (nzchar(r$ref)) shinyjs::runjs(sprintf("window.open(%s, '_blank')", jsonlite::toJSON(r$ref, auto_unbox = TRUE))); return() }
      tab <- LIB_OPEN_TAB[[r$suite]] %||% NULL
      if (is.null(tab)) return()
      if (r$suite == "techdesign") api_manager$set_pending_techdesign_load(r$ref)
      app_nav(session, tab)
      showNotification(sprintf("Opened %s: pick '%s' there.", lib_suite_label(r$suite), r$title), type = "message", duration = 6)
    })

    observeEvent(input$link, {
      d <- res(); s <- input$results_rows_selected
      if (is.null(d) || length(s) != 2) { showNotification("Select exactly two items to link.", type = "warning"); return() }
      it <- function(i) list(suite = d$suite[i], ref = d$ref[i], title = d$title[i])
      o <- lib_put(api_manager, lib_link_obj(it(s[1]), it(s[2]), trimws(input$link_note %||% "")), "link")
      updateTextInput(session, "link_note", value = "")
      showNotification(sprintf("Linked: %s%s", o$title, if (isTRUE(o$synced)) "" else " (saved on this computer; uploaded when BigQuery is connected)"), type = "message", duration = 6)
    })

    observeEvent(input$ask, {
      q <- trimws(input$question %||% "")
      if (!nzchar(q)) { showNotification("Type a question.", type = "warning"); return() }
      if (!isTRUE(api_manager$claude_authenticated)) { showNotification("Connect the Editing Tool first (API Configuration > Claude).", type = "warning"); return() }
      d <- res()
      if ((is.null(d) || !nrow(d)) && isTRUE(input$ask_search)) {
        w <- lib_search_words(q); w <- setdiff(w, SC_STOP); w <- w[nchar(w) > 3]
        d <- NULL
        for (k in seq_along(w)) { x <- tryCatch(lib_search(api_manager, w[k], input$suites, 8), error = function(e) NULL); if (is.data.frame(x) && nrow(x)) d <- rbind(d, x) }
        if (!is.null(d)) { d <- d[!duplicated(paste(d$suite, d$ref)), , drop = FALSE]; res(d) }
      }
      if (is.null(d) || !nrow(d)) { output$answer <- renderUI(tags$div(class = "status-warning", "Nothing in your saved work matches this question yet.")); return() }
      d <- head(d, 40)
      withProgress(message = "The Editing Tool is reading your items ...", value = 0.5, {
        a <- tryCatch(api_manager$call_claude(lib_ask_prompt(q, d), max_tokens = 1500), error = function(e) { showNotification(app_err_text(e), type = "error"); NULL })
      })
      if (is.null(a)) return()
      cited <- sort(unique(as.integer(unlist(regmatches(a, gregexpr("(?<=\\[)[0-9]+(?=\\])", a, perl = TRUE))))))
      cited <- cited[!is.na(cited) & cited >= 1 & cited <= nrow(d)]
      output$answer <- renderUI(tags$div(class = "lib-answer", style = "margin-top:12px",
        tags$div(id = session$ns("answer_text"), style = "font-size:15px;line-height:1.55", lib_render_answer(a, d)),
        tags$button(class = "btn btn-default btn-sm app-read-aloud", `data-target` = paste0("#", session$ns("answer_text")), style = "margin-top:8px", icon("volume-up"), " Read aloud"),
        if (length(cited)) tags$div(style = "margin-top:10px", tags$b("Cited:"), tags$ol(lapply(seq_len(nrow(d)), function(i) if (i %in% cited) tags$li(value = i, sprintf("%s - %s (%s)", lib_suite_label(d$suite[i]), d$title[i], d$place[i]))))),
        tags$p(style = "color:#7f8c8d;font-size:12px", "Answers use only the items listed; check them against the items before relying on them.")))
    })
  })
}
