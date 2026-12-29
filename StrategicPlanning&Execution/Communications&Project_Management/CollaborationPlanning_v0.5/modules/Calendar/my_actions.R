# ---- module ----------------------------------------------
# id:           my_actions
# name:         My actions
# icon:         list-check
# description:  What you have been appointed to, by date; accept, update or flag a block, and the admin who appointed you is told
# packages:     shiny, DT
# -----------------------------------------------------------

my_actions_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("stats")),
    card("Your actions",
      checkboxInput(ns("open_only"), "Only open actions", TRUE),
      DTOutput(ns("list"))),
    uiOutput(ns("edit")))
}

my_actions_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    events <- reactive(events_for(ctx))
    mine <- reactive({
      v <- assignment_view(events(), assignments_latest(ctx$read("assignments")))
      v <- v[tolower(v$email) == tolower(ctx$user()), , drop = FALSE]
      if (isTRUE(input$open_only)) v <- v[v$status %in% OPEN_STATUS, , drop = FALSE]
      v
    })
    output$stats <- renderUI({
      v <- assignment_view(events(), assignments_latest(ctx$read("assignments"))); v <- v[tolower(v$email) == tolower(ctx$user()), , drop = FALSE]
      o <- v[v$status %in% OPEN_STATUS, , drop = FALSE]
      div(class = "stat-row",
        div(class = "stat", div(class = "stat-n", nrow(o)), div(class = "stat-l", "open actions")),
        div(class = "stat", div(class = "stat-n", sum(o$days_left >= 0 & o$days_left <= 7)), div(class = "stat-l", "due in 7 days")),
        div(class = "stat", div(class = "stat-n", sum(o$overdue)), div(class = "stat-l", "overdue")),
        div(class = "stat", div(class = "stat-n", sum(v$status == "done")), div(class = "stat-l", "done")))
    })
    output$list <- renderDT({
      v <- mine()
      datatable(data.frame(`Due` = v$target, `Days left` = v$days_left, Event = v$title, Opportunity = v$programme,
                           Role = names(ASSIGN_ROLES)[match(v$role, ASSIGN_ROLES)], Action = v$action,
                           Status = names(ASSIGN_STATUS)[match(v$status, ASSIGN_STATUS)], `Appointed by` = v$assigned_by, check.names = FALSE),
                rownames = FALSE, selection = "single", options = list(pageLength = 10, dom = "tip")) |>
        formatStyle("Days left", color = styleInterval(c(-1, 7), c("#c0392b", "#d68910", "inherit")), fontWeight = "bold")
    })
    picked <- reactive({ i <- input$list_rows_selected; v <- mine(); if (length(i) && i <= nrow(v)) v[i, , drop = FALSE] else NULL })
    output$edit <- renderUI({
      a <- picked(); req(a)
      card(paste("Update:", a$title),
        p(class = "small", tags$b("Action: "), a$action, " - due ", tags$b(a$target)),
        layout_columns(col_widths = c(4, 8),
          selectInput(ns("status"), "Status", ASSIGN_STATUS[ASSIGN_STATUS != "assigned"], selected = if (a$status == "assigned") "accepted" else a$status),
          textInput(ns("note"), "Note (what you did, or what is blocking you)", width = "100%")),
        checkboxInput(ns("tell"), paste("Email", a$assigned_by, "about this update"), TRUE),
        div(class = "btn-row", actionButton(ns("save"), "Save", class = "btn-brand"),
            downloadButton(ns("ics"), "Add to my calendar (.ics)", class = "btn-ghost sm")))
    })
    observeEvent(input$save, {
      a <- picked(); req(a)
      save_assignment(a, list(status = input$status, note = trimws(input$note %||% "")), ctx$user())
      ev <- events(); ev <- ev[ev$event_id == a$event_id, , drop = FALSE]
      if (nrow(ev)) {
        st <- names(ASSIGN_STATUS)[match(input$status, ASSIGN_STATUS)]
        txt <- sprintf("%s set their action for %s (%s) to %s.%s", ctx$user(), ev$title, ev$date, st,
                       if (nzchar(input$note %||% "")) paste0("\nNote: ", input$note) else "")
        log_message(ctx$user(), ev, "app", "status update", paste("Status:", st), txt, ctx$user(), "recorded", direction = "in")
        if (isTRUE(input$tell) && nzchar(a$assigned_by) && !identical(tolower(a$assigned_by), tolower(ctx$user())) && mail_ready())
          tryCatch(send_email(a$assigned_by, paste0("Update on ", ev$title, ": ", st), paste0(txt, "\n", if (nzchar(cfg$app_url)) cfg$app_url else "")),
                   error = function(e) showNotification(paste("Saved, but the email was not sent:", safe_error_text(e)), type = "warning"))
        if (input$status == "blocked") notify_event("assign", paste0("Blocked: ", ctx$user(), " on ", ev$title, " - ", input$note %||% ""))
      }
      ctx$bump(); showNotification("Saved.", type = "message")
    })
    output$ics <- downloadHandler(filename = function() "action.ics", content = function(file) {
      a <- picked(); req(a)
      writeLines(build_ics(data.frame(date = a$target, title = paste0(a$action, " (", a$title, ")"), detail = a$programme, uid = a$assign_id)), file, sep = "")
    })
  })
}
