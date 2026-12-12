# modules/Library/lib_decisions.R
# ---- module --------------------------------------------------------------------------------------
# id:           lib_decisions
# name:         Library Decision Journal
# label:        Decision Journal
# icon:         balance-scale
# description:  Record decisions with confidence and a review date, stress-test them with a pre-mortem, then record the outcome
# packages:     shiny, shinydashboard, DT
# api_optional: bigquery, claude
# --------------------------------------------------------------------------------------------------

lib_decisions_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(box(title = "Your decisions", status = "primary", solidHeader = TRUE, width = 12,
      uiOutput(ns("stats")),
      DT::DTOutput(ns("table")),
      tags$div(style = "margin-top:8px",
        actionButton(ns("new"), "New decision", icon = icon("plus"), class = "btn-primary"),
        tags$span(style = "display:inline-block;width:12px"),
        tags$span(style = "display:inline-block;width:340px;vertical-align:middle", selectInput(ns("wheel"), NULL, choices = c("Start from a saved Questions Wheel ..." = ""), width = "100%")),
        actionButton(ns("from_wheel"), "Use this wheel", icon = icon("dharmachakra")),
        downloadButton(ns("md"), "Download the journal (.md)")))),
    fluidRow(
      box(title = "Decision", status = "success", solidHeader = TRUE, width = 7,
        textInput(ns("title"), "Short title:", width = "100%"),
        textAreaInput(ns("decision"), "What is being decided?", rows = 2, width = "100%"),
        textAreaInput(ns("options"), "Options considered:", rows = 2, width = "100%"),
        textInput(ns("chosen"), "Chosen option:", width = "100%"),
        textAreaInput(ns("why"), "Why (the reasoning at the time):", rows = 3, width = "100%"),
        textAreaInput(ns("expected"), "What do you expect to happen, and by when?", rows = 2, width = "100%"),
        fluidRow(column(4, sliderInput(ns("confidence"), "Confidence (%):", min = 0, max = 100, value = 60, step = 5)),
                 column(4, dateInput(ns("decide_date"), "Decided on:", value = Sys.Date())),
                 column(4, dateInput(ns("review_date"), "Review on:", value = Sys.Date() + 90))),
        textAreaInput(ns("notes"), "Notes (e.g. answers from the Questions Wheel):", rows = 4, width = "100%"),
        actionButton(ns("save"), "Save decision", icon = icon("save"), class = "btn-success"),
        actionButton(ns("delete"), "Delete", icon = icon("trash"), class = "btn-danger")),
      box(title = "Stress test and review", status = "warning", solidHeader = TRUE, width = 5,
        tags$p("Pre-mortem: the Editing Tool imagines the decision has failed and works back to why, then argues for another option."),
        actionButton(ns("premortem"), "Run a pre-mortem", icon = icon("user-secret"), class = "btn-warning"),
        tags$button(class = "btn btn-default app-read-aloud", `data-target` = paste0("#", ns("pm_box")), icon("volume-up"), " Read"),
        tags$div(id = ns("pm_box"), style = "white-space:pre-wrap;max-height:380px;overflow:auto;margin:10px 0;font-size:13px", textOutput(ns("pm"))),
        hr(),
        h4("At the review date"),
        radioButtons(ns("outcome_rating"), "How did it go?", choices = LIB_OUTCOMES, selected = "", inline = TRUE),
        textAreaInput(ns("outcome"), "What actually happened:", rows = 3, width = "100%"),
        textAreaInput(ns("lessons"), "Lessons (what to repeat or change):", rows = 3, width = "100%"),
        tags$p(style = "color:#7f8c8d;font-size:12px", "Press 'Save decision' to keep the review.")))
  )
}

lib_decisions_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    all <- reactiveVal(list()); cur <- reactiveVal(NULL); pm <- reactiveVal("")
    load <- function() all(lib_all(api_manager, "decision"))
    observeEvent(LIB_CHANGED(), load())

    observe({
      if (!lib_bq_on(api_manager)) return()
      tax <- tryCatch(api_manager$bq_get_diagram_taxonomy(), error = function(e) NULL)
      if (is.data.frame(tax) && nrow(tax)) {
        w <- tax[tax$diagram_type == "decision_questions_wheel", , drop = FALSE]
        if (nrow(w)) updateSelectInput(session, "wheel", choices = c("Start from a saved Questions Wheel ..." = "", setNames(w$diagram_id, paste(w$title, "-", w$topic))))
      }
    })

    output$stats <- renderUI({
      d <- all(); due <- Filter(function(o) !nzchar(lib_chr(o$outcome_rating)) && lib_chr(o$review_date, "9999") <= lib_today(), d)
      cal <- lib_calibration(d)
      tagList(tags$span(class = "lib-stat", tags$b(length(d)), "decisions"), tags$span(class = "lib-stat", tags$b(length(due)), "due for review"),
              if (!is.null(cal)) tags$span(class = "lib-stat", title = "Compare your average confidence with how often decisions went well. Far apart = over- or under-confident.",
                                           tags$b(sprintf("%.0f%% / %.0f%%", cal$mean_conf, cal$success)), sprintf("confidence vs went well (%d reviewed)", cal$n)))
    })

    output$table <- DT::renderDT({
      d <- all(); if (!length(d)) return(NULL)
      t <- data.frame(Title = vapply(d, function(o) lib_chr(o$title), ""), Chosen = vapply(d, function(o) lib_chr(o$chosen), ""),
                      Confidence = vapply(d, function(o) lib_chr(o$confidence), ""), Decided = vapply(d, function(o) lib_chr(o$decide_date), ""),
                      Review = vapply(d, function(o) lib_chr(o$review_date), ""),
                      Outcome = vapply(d, function(o) { r <- lib_chr(o$outcome_rating); if (nzchar(r)) names(LIB_OUTCOMES)[match(r, LIB_OUTCOMES)] else if (lib_chr(o$review_date, "9999") <= lib_today()) "DUE FOR REVIEW" else "open" }, ""),
                      `Pre-mortem` = vapply(d, function(o) if (nzchar(lib_chr(o$premortem))) "yes" else "", ""), check.names = FALSE, stringsAsFactors = FALSE)
      DT::datatable(t, rownames = FALSE, selection = "single", filter = "top", options = list(pageLength = 10, scrollX = TRUE))
    })

    fill <- function(o) {
      cur(o); pm(lib_chr(o$premortem))
      for (k in c("title", "chosen")) updateTextInput(session, k, value = lib_chr(o[[k]]))
      for (k in c("decision", "options", "why", "expected", "notes", "outcome", "lessons")) updateTextAreaInput(session, k, value = lib_chr(o[[k]]))
      updateSliderInput(session, "confidence", value = suppressWarnings(as.numeric(lib_chr(o$confidence, "60"))))
      updateDateInput(session, "decide_date", value = as.Date(lib_chr(o$decide_date, lib_today())))
      updateDateInput(session, "review_date", value = as.Date(lib_chr(o$review_date, format(Sys.Date() + 90))))
      updateRadioButtons(session, "outcome_rating", selected = lib_chr(o$outcome_rating))
    }
    output$pm <- renderText(pm())
    observeEvent(input$table_rows_selected, { s <- input$table_rows_selected; if (length(s)) fill(all()[[s]]) })
    observeEvent(input$new, fill(list(kind = "decision", confidence = 60, decide_date = lib_today(), review_date = format(Sys.Date() + 90))))
    observeEvent(input$from_wheel, {
      if (!nzchar(input$wheel %||% "")) { showNotification("Pick a saved wheel first.", type = "warning"); return() }
      comp <- tryCatch(api_manager$bq_get_diagram_components(input$wheel), error = function(e) NULL)
      if (!is.data.frame(comp) || !nrow(comp)) { showNotification("Could not load that wheel.", type = "error"); return() }
      fill(lib_decision_from_wheel(comp)); showNotification("Draft filled from the wheel: check it, then Save.", type = "message")
    })

    collect <- function() {
      o <- cur() %||% list(kind = "decision")
      for (k in c("title", "decision", "options", "chosen", "why", "expected", "notes", "outcome", "lessons")) o[[k]] <- input[[k]] %||% ""
      o$confidence <- input$confidence; o$decide_date <- format(input$decide_date); o$review_date <- format(input$review_date)
      o$outcome_rating <- input$outcome_rating %||% ""; o$premortem <- pm()
      if (!nzchar(trimws(o$title))) o$title <- substr(trimws(o$decision), 1, 60)
      o$summary <- substr(paste(o$decision, "->", o$chosen), 1, 400); o$tags <- "decision"
      o
    }
    observeEvent(input$save, {
      o <- collect(); if (!nzchar(trimws(o$title))) { showNotification("Give the decision a title or a description.", type = "warning"); return() }
      o <- lib_put(api_manager, o, "decision"); cur(o); load()
      showNotification(sprintf("Saved '%s'%s.", o$title, if (isTRUE(o$synced)) "" else " on this computer (uploaded when BigQuery is connected)"), type = "message")
    })
    observeEvent(input$delete, { o <- cur(); if (is.null(o$id)) return(); lib_delete(api_manager, o); cur(NULL); load(); showNotification("Decision deleted.", type = "message") })
    observeEvent(input$premortem, {
      if (!isTRUE(api_manager$claude_authenticated)) { showNotification("Connect the Editing Tool first (API Configuration > Claude).", type = "warning"); return() }
      o <- collect(); if (!nzchar(trimws(o$decision))) { showNotification("Describe the decision first.", type = "warning"); return() }
      withProgress(message = "Running the pre-mortem ...", value = 0.5, {
        txt <- tryCatch(api_manager$call_claude(lib_premortem_prompt(o), max_tokens = 2500), error = function(e) { showNotification(app_err_text(e), type = "error"); NULL })
      })
      if (!is.null(txt)) { pm(txt); showNotification("Pre-mortem ready. Save the decision to keep it.", type = "message") }
    })
    output$md <- downloadHandler(filename = function() paste0("decision_journal_", lib_today(), ".md"),
                                 content = function(file) writeLines(lib_decisions_md(all()), file, useBytes = TRUE))
  })
}
