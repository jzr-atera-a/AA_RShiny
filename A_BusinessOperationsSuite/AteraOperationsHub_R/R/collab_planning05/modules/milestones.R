# ---- module ----------------------------------------------
# id:           milestones
# name:         Milestones and claims
# icon:         flag-checkered
# description:  Project milestones and grant claim dates with status; a missed one opens a decision
# packages:     shiny, DT
# -----------------------------------------------------------

milestones_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL, selectInput(ns("opp"), "Project", ""), DTOutput(ns("list")), uiOutput(ns("missed"))),
    card("Add or update",
      layout_columns(col_widths = c(5, 3, 2, 2),
        textInput(ns("title"), "Milestone or claim", width = "100%"), selectInput(ns("kind"), "Kind", c("Milestone" = "milestone", "Grant claim" = "claim", "Report" = "report")),
        dateInput(ns("due"), "Due", Sys.Date() + 90), numericInput(ns("amt"), "Claim GBP", NA, min = 0)),
      layout_columns(col_widths = c(3, 9), selectInput(ns("status"), "Status", c("Planned" = "planned", "Done" = "done", "Late" = "late")), textInput(ns("note"), "Note", width = "100%")),
      actionButton(ns("save"), "Save", class = "btn-brand")))
}

milestones_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    observe(update_opp_select(session, "opp", projects_only(ctx$data$programmes())))   # 1.4.82: a project starts at Decide
    ms <- reactive({ m <- latest_by(ctx$read("milestones"), "milestone_id"); m <- m[m$programme_id == input$opp, , drop = FALSE]; m[order(m$due_date), , drop = FALSE] })
    output$list <- renderDT({ m <- ms(); missed <- m$status != "done" & m$due_date < today_chr()
      datatable(data.frame(Due = m$due_date, Item = m$title, Kind = m$kind, Status = ifelse(missed, "MISSED", m$status), `Claim GBP` = m$amount_gbp, Note = m$note, check.names = FALSE),
                rownames = FALSE, selection = "single", options = list(dom = "tip")) })
    observeEvent(input$list_rows_selected, { r <- ms()[input$list_rows_selected, ]
      updateTextInput(session, "title", value = r$title); updateSelectInput(session, "kind", selected = r$kind); updateDateInput(session, "due", value = as.Date(r$due_date))
      updateNumericInput(session, "amt", value = suppressWarnings(as.numeric(r$amount_gbp))); updateSelectInput(session, "status", selected = r$status); updateTextInput(session, "note", value = r$note) })
    output$missed <- renderUI({ m <- ms(); m <- m[m$status != "done" & m$due_date < today_chr(), ]; req(nrow(m), !ctx$is_partner())
      d <- latest_by(ctx$read("decisions"), "decision_id"); has <- vapply(m$title, function(t) any(grepl(t, d$title, fixed = TRUE)), TRUE)
      tagList(note("warn", "Missed: ", paste(m$title, collapse = "; ")),
              if (any(!has)) actionButton(ns("open_dec"), "Open a decision on what to do", class = "btn-ghost")) })
    observeEvent(input$open_dec, { team_only(ctx); m <- ms(); m <- m[m$status != "done" & m$due_date < today_chr(), ]
      for (i in seq_len(nrow(m))) new_decision(input$opp, paste0("Milestone missed: ", m$title[i], " - what now?"),
        paste0(opp_name(input$opp), ": '", m$title[i], "' was due ", m$due_date[i], ". ", m$note[i]),
        c("Re-plan" = "Agree a new date and tell the funder if needed", "Reduce scope" = "Drop or shrink part of the work", "Escalate" = "Raise with the funder's monitoring officer"),
        1, ctx$user())
      ctx$bump(); showNotification("Decision opened in 4 Decide.", type = "message") })
    observeEvent(input$save, { team_only(ctx); req(nzchar(input$opp)); if (blank(input$title)) return(showNotification("Name it.", type = "warning"))
      sel <- input$list_rows_selected
      store_append("milestones", data.frame(milestone_id = if (length(sel)) ms()$milestone_id[sel] else new_id("ms"), programme_id = input$opp, title = input$title,
        kind = input$kind, due_date = format(input$due), status = input$status, amount_gbp = if (is.na(input$amt %||% NA)) "" else as.character(input$amt),
        note = input$note %||% "", updated_by = ctx$user(), updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("Saved.", type = "message") })
  })
}
