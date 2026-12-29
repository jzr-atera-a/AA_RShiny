# modules/Library/lib_review.R
# ---- module --------------------------------------------------------------------------------------
# id:           lib_review
# name:         Library Review Cards
# label:        Review Cards
# icon:         layer-group
# description:  Flashcards made from book summaries or imported highlights, reviewed with spaced repetition (SM-2)
# packages:     shiny, shinydashboard, DT
# api_optional: bigquery, claude
# --------------------------------------------------------------------------------------------------

lib_review_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Today", status = "primary", solidHeader = TRUE, width = 12, uiOutput(ns("stats")),
        fluidRow(
          column(6, selectInput(ns("deck"), "Deck:", choices = NULL, width = "100%")),
          column(3, br(), actionButton(ns("start"), "Review due cards", icon = icon("play"), class = "btn-primary", style = "width:100%")),
          column(3, br(), actionButton(ns("start_all"), "Review every card", icon = icon("redo"), style = "width:100%"))))),
    fluidRow(box(title = "Review", status = "success", solidHeader = TRUE, width = 12, uiOutput(ns("card")))),
    fluidRow(
      box(title = "Make a deck from a book summary", status = "info", solidHeader = TRUE, width = 6,
        selectInput(ns("book"), "Book:", choices = NULL, width = "100%"),
        radioButtons(ns("how"), "Cards:", choices = c("One card per section (key idea)" = "rows", "Written by the Editing Tool from the summary" = "ai"), selected = "rows"),
        numericInput(ns("n_ai"), "Number of cards (Editing Tool):", value = 12, min = 4, max = 40),
        actionButton(ns("make"), "Make deck", icon = icon("plus"), class = "btn-info"),
        tags$p(style = "color:#7f8c8d;font-size:12px;margin-top:8px", "Imported Kindle or Readwise highlights become decks in Import and Export.")),
      box(title = "Edit the selected deck", status = "warning", solidHeader = TRUE, width = 6, collapsible = TRUE, collapsed = TRUE,
        tags$p(style = "font-size:12px;color:#7f8c8d", "One card per block: 'Q: ...' then 'A: ...', blank line between cards. Cards whose question is unchanged keep their schedule."),
        textAreaInput(ns("edit_text"), NULL, rows = 12, width = "100%"),
        actionButton(ns("save_edit"), "Save cards", icon = icon("save")),
        actionButton(ns("delete_deck"), "Delete deck", icon = icon("trash"), class = "btn-danger"),
        downloadButton(ns("anki"), "Download for Anki (.csv)")))
  )
}

lib_review_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    decks <- reactiveVal(list()); queue <- reactiveVal(list()); shown <- reactiveVal(FALSE); done <- reactiveVal(0L); dirty <- reactiveVal(FALSE)

    load <- function(select = NULL) {
      d <- lib_all(api_manager, "deck"); decks(d)
      ch <- if (length(d)) setNames(names(d), vapply(d, function(x) sprintf("%s  (%d due / %d)", lib_chr(x$title), length(lib_due_cards(x)), length(x$cards %||% list())), "")) else c("(no decks yet)" = "")
      updateSelectInput(session, "deck", choices = ch, selected = select %||% (if (isTRUE(isolate(input$deck) %in% names(d))) isolate(input$deck) else ch[1]))
    }
    observeEvent(LIB_CHANGED(), { if (!length(queue())) load() })   # a deck made in another tab (Import and Export)
    observe({
      if (!lib_bq_on(api_manager)) return()
      tax <- tryCatch(api_manager$bq_get_books_taxonomy(), error = function(e) NULL)
      if (is.data.frame(tax) && nrow(tax)) updateSelectInput(session, "book", choices = sort(unique(tax$book_name)))
    })

    output$stats <- renderUI({
      d <- decks(); due <- lib_due_count(d); tot <- sum(vapply(d, function(x) length(x$cards %||% list()), 0L))
      tagList(tags$span(class = "lib-stat", tags$b(due), "due today"), tags$span(class = "lib-stat", tags$b(length(d)), "decks"),
              tags$span(class = "lib-stat", tags$b(tot), "cards"), tags$span(class = "lib-stat", tags$b(done()), "reviewed now"))
    })

    cur_deck <- reactive({ d <- decks(); id <- input$deck; if (is.null(id) || !nzchar(id)) NULL else d[[id]] })
    observeEvent(cur_deck(), {
      k <- cur_deck(); if (is.null(k)) return()
      updateTextAreaInput(session, "edit_text", value = paste(vapply(k$cards %||% list(), function(c) sprintf("Q: %s\nA: %s", c$q, c$a), ""), collapse = "\n\n"))
    })

    begin <- function(all) {
      k <- cur_deck(); if (is.null(k)) { showNotification("Pick or make a deck first.", type = "warning"); return() }
      q <- if (all) k$cards %||% list() else lib_due_cards(k)
      if (!length(q)) { showNotification("Nothing is due in this deck today.", type = "message"); return() }
      queue(sample(q)); shown(FALSE)
    }
    observeEvent(input$start, begin(FALSE)); observeEvent(input$start_all, begin(TRUE))

    save_deck <- function(upload) {
      k <- cur_deck(); if (is.null(k)) return()
      d <- decks(); d[[k$id]] <- lib_put(api_manager, k, "deck", upload = upload); decks(d); if (upload) dirty(FALSE)
    }

    output$card <- renderUI({
      q <- queue()
      if (!length(q)) return(tags$div(style = "color:#7f8c8d", if (done() > 0) sprintf("Session finished: %d card(s) reviewed. Saved.", done()) else "Press 'Review due cards' to start."))
      c0 <- q[[1]]
      tagList(
        tags$div(style = "color:#7f8c8d;font-size:12px;margin-bottom:6px", sprintf("%d left in this session%s", length(q), if (nzchar(lib_chr(c0$src))) paste0("  |  ", c0$src) else "")),
        tags$div(class = "lib-card", id = session$ns("card_box"), tags$div(class = "lib-q", c0$q), if (shown()) tags$div(class = "lib-a", c0$a)),
        tags$div(class = "lib-grades", style = "margin-top:10px",
          tags$button(class = "btn btn-default btn-sm app-read-aloud", `data-target` = paste0("#", session$ns("card_box")), icon("volume-up"), " Read"),
          if (!shown()) actionButton(session$ns("show"), "Show answer", class = "btn-primary") else tagList(
            actionButton(session$ns("g1"), "Again", class = "btn-danger"), actionButton(session$ns("g3"), "Hard", class = "btn-warning"),
            actionButton(session$ns("g4"), "Good", class = "btn-success"), actionButton(session$ns("g5"), "Easy", class = "btn-info")),
          actionButton(session$ns("stop"), "Stop and save")))
    })
    observeEvent(input$show, shown(TRUE))
    grade <- function(g) {
      q <- queue(); if (!length(q)) return()
      c1 <- lib_sm2(q[[1]], g); k <- cur_deck()
      idx <- which(vapply(k$cards, function(x) identical(x$id, c1$id), TRUE))
      if (length(idx)) k$cards[[idx[1]]] <- c1
      d <- decks(); d[[k$id]] <- k; decks(d)
      rest <- q[-1]; if (g < 3) rest <- c(rest, list(c1))   # "Again" comes back in this session
      queue(rest); shown(FALSE); done(done() + 1L); dirty(TRUE)
      save_deck(upload = !length(rest) || done() %% 10 == 0)   # BigQuery every 10 cards and at the end; this computer every card
      if (!length(rest)) load(k$id)
    }
    observeEvent(input$g1, grade(1)); observeEvent(input$g3, grade(3)); observeEvent(input$g4, grade(4)); observeEvent(input$g5, grade(5))
    observeEvent(input$stop, { if (isTRUE(dirty())) save_deck(TRUE); queue(list()); load(isolate(input$deck)) })

    observeEvent(input$make, {
      b <- input$book; if (is.null(b) || !nzchar(b)) { showNotification("Pick a book (BigQuery must be connected).", type = "warning"); return() }
      rows <- tryCatch(api_manager$bq_query(sprintf("SELECT * FROM `%s` WHERE book_name = '%s' ORDER BY id", api_manager$bq_full_table_books, safe_sql_escape(b))), error = function(e) NULL)
      if (!is.data.frame(rows) || !nrow(rows)) { showNotification("No rows found for this book.", type = "warning"); return() }
      cards <- if (input$how == "rows") lib_cards_from_book(rows) else {
        if (!isTRUE(api_manager$claude_authenticated)) { showNotification("Connect the Editing Tool first.", type = "warning"); return() }
        txt <- paste(sprintf("%s / %s: %s", rows$chapter, rows$section, rows$main_details), collapse = "\n")
        out <- withProgress(message = "The Editing Tool is writing cards ...", value = 0.5,
                            tryCatch(api_manager$call_claude(lib_cards_prompt(b, txt, input$n_ai), max_tokens = 4000), error = function(e) { showNotification(app_err_text(e), type = "error"); NULL }))
        if (is.null(out)) return(); lib_parse_cards(out)
      }
      if (!length(cards)) { showNotification("No cards could be made.", type = "warning"); return() }
      o <- lib_put(api_manager, list(kind = "deck", title = b, source = list(suite = "books", ref = b), cards = cards, summary = sprintf("%d cards", length(cards)), tags = "books"), "deck")
      load(o$id); showNotification(sprintf("Deck '%s' made: %d cards, all due today.", b, length(cards)), type = "message")
    })

    observeEvent(input$save_edit, {
      k <- cur_deck(); if (is.null(k)) return()
      new <- lib_parse_cards(input$edit_text %||% "", src = "edited")
      old <- setNames(k$cards, vapply(k$cards, function(c) c$q, ""))
      k$cards <- lapply(new, function(c) { o <- old[[c$q]]; if (is.null(o)) c else { o$a <- c$a; o } })
      lib_put(api_manager, k, "deck"); load(k$id); showNotification(sprintf("%d cards saved.", length(k$cards)), type = "message")
    })
    observeEvent(input$delete_deck, { k <- cur_deck(); if (is.null(k)) return(); lib_delete(api_manager, k); load(); showNotification("Deck deleted.", type = "message") })
    output$anki <- downloadHandler(filename = function() paste0(lib_slug(cur_deck()$title %||% "deck"), "_anki.csv"),
                                   content = function(file) writeLines(lib_deck_csv(cur_deck() %||% list()), file, useBytes = TRUE))
  })
}
