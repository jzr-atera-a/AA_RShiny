# ---- module ----------------------------------------------
# id:           follow_up
# name:         Follow-up
# icon:         clipboard-check
# description:  Every appointed action on one board: status columns, overdue and unconfirmed flags, reminders and chasers
# packages:     shiny, DT
# -----------------------------------------------------------

follow_up_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("stats")),
    card("Board", checkboxInput(ns("hide_done"), "Hide done and declined", TRUE), uiOutput(ns("board"))),
    uiOutput(ns("reminders")),
    card("All actions (select rows to act on them)", DTOutput(ns("list")), uiOutput(ns("actions"))))
}

follow_up_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    events <- reactive(all_events(ctx$data$programmes(), FALSE, ctx$read("fund_events"), ctx$read("milestones")))
    av <- reactive(assignment_view(events(), assignments_latest(ctx$read("assignments"))))
    output$stats <- renderUI({
      v <- av(); o <- v[v$status %in% OPEN_STATUS, , drop = FALSE]
      e <- events(); up <- e[e$kind == "deadline" & e$days_left >= 0 & e$days_left <= 30, , drop = FALSE]
      div(class = "stat-row",
        div(class = "stat", div(class = "stat-n", nrow(o)), div(class = "stat-l", "open actions")),
        div(class = "stat", div(class = "stat-n", sum(o$overdue)), div(class = "stat-l", "overdue")),
        div(class = "stat", div(class = "stat-n", sum(o$stale)), div(class = "stat-l", "not confirmed yet")),
        div(class = "stat", div(class = "stat-n", sum(!up$event_id %in% v$event_id)), div(class = "stat-l", "deadlines in 30 days with nobody")))
    })
    output$board <- renderUI({
      v <- av(); cols <- ASSIGN_STATUS; if (isTRUE(input$hide_done)) cols <- cols[!cols %in% c("done", "declined")]
      div(class = "kanban", lapply(names(cols), function(n) {
        x <- v[v$status == cols[[n]], , drop = FALSE]
        div(class = "kan-col", div(class = "kan-head", n, span(class = "muted", paste0(" ", nrow(x)))),
          lapply(seq_len(nrow(x)), function(i) div(class = paste("kan-card", if (x$overdue[i]) "late" else if (x$stale[i]) "stale"),
            div(tags$b(x$email[i])), div(class = "small", x$action[i]), div(class = "small muted", x$title[i]),
            div(class = "small", "Due ", x$target[i], sprintf(" (%d d)", x$days_left[i]),
                if (x$overdue[i]) span(class = "pill pill-confidential", "overdue") else if (x$stale[i]) span(class = "pill pill-example", "unconfirmed")))))
      }))
    })
    output$reminders <- renderUI({
      req(ctx$admin_ok()); d <- due_reminders(av())
      card("Reminders due today",
        p(class = "small muted", "Sent when the days left are one of ", tags$code(ctx$settings()$reminder_days),
          "; overdue or unconfirmed actions are chased every ", ctx$settings()$chase_after_days, " days. Change these in Admin > General settings. ",
          "On shinyapps.io run ", tags$code("scripts/send_digest.R"), " daily to send them automatically."),
        if (!nrow(d)) note("ok", "Nothing due today.")
        else tagList(tags$ul(class = "small", lapply(seq_len(nrow(d)), function(i) tags$li(tags$b(d$email[i]), ": ", d$send_kind[i], " - ", d$action[i], " for ", d$title[i]))),
                     actionButton(ns("send_due"), sprintf("Send %d now", nrow(d)), class = "btn-brand sm")))
    })
    observeEvent(input$send_due, {
      req(ctx$admin_ok()); if (!mail_ready()) return(showNotification("Email is not set up (Admin > Titan mail and calendar).", type = "error"))
      r <- withProgress(message = "Sending reminders...", send_event_reminders(ctx$user(), ctx$data$all_programmes()))
      ctx$bump(); showNotification(sprintf("Reminders: %d sent, %d failed.", r$sent, r$failed), type = if (r$failed) "warning" else "message")
    })
    output$list <- renderDT({
      v <- av()
      datatable(data.frame(Person = v$email, Event = v$title, Date = v$date, Due = v$target, `Days left` = v$days_left,
                           Role = names(ASSIGN_ROLES)[match(v$role, ASSIGN_ROLES)], Action = v$action,
                           Status = names(ASSIGN_STATUS)[match(v$status, ASSIGN_STATUS)], Note = v$note, Reminders = v$reminders_sent,
                           `Last reminder` = substr(v$last_reminder, 1, 10), check.names = FALSE),
                rownames = FALSE, selection = "multiple", options = list(pageLength = 15, dom = "ftip", scrollX = TRUE)) |>
        formatStyle("Days left", color = styleInterval(c(-1, 7), c("#c0392b", "#d68910", "inherit")), fontWeight = "bold")
    })
    picked <- reactive({ i <- input$list_rows_selected; v <- av(); if (length(i)) v[i[i <= nrow(v)], , drop = FALSE] else v[0, ] })
    output$actions <- renderUI({
      req(ctx$admin_ok()); a <- picked(); req(nrow(a))
      tagList(hr(), p(tags$b(nrow(a)), " selected"),
        div(class = "btn-row",
          actionButton(ns("chase"), "Send a chaser", class = "btn-brand sm"),
          actionButton(ns("remind"), "Send a reminder", class = "btn-ghost sm"),
          actionButton(ns("done"), "Mark done", class = "btn-ghost sm"),
          actionButton(ns("remove"), "Remove from event", class = "btn-ghost sm")))
    })
    mail_rows <- function(kind) {
      req(ctx$admin_ok()); a <- picked(); req(nrow(a))
      if (!mail_ready()) return(showNotification("Email is not set up (Admin > Titan mail and calendar).", type = "error"))
      ev <- events(); ok <- 0
      for (i in seq_len(nrow(a))) { e <- ev[match(a$event_id[i], ev$event_id), ]
        if (isTRUE(email_assignee(a[i, ], e, kind, ctx$user()))) { ok <- ok + 1
          save_assignment(a[i, ], list(last_reminder = now_ts(), reminders_sent = num0(a$reminders_sent[i]) + 1), ctx$user()) } }
      ctx$bump(); showNotification(sprintf("%d of %d sent.", ok, nrow(a)), type = if (ok == nrow(a)) "message" else "warning")
    }
    observeEvent(input$chase, mail_rows("chase"))
    observeEvent(input$remind, mail_rows("reminder"))
    observeEvent(input$done, { req(ctx$admin_ok()); a <- picked(); req(nrow(a))
      for (i in seq_len(nrow(a))) save_assignment(a[i, ], list(status = "done"), ctx$user()); ctx$bump() })
    observeEvent(input$remove, { req(ctx$admin_ok()); a <- picked(); req(nrow(a))
      for (i in seq_len(nrow(a))) save_assignment(a[i, ], list(status = "removed"), ctx$user()); ctx$bump()
      showNotification(sprintf("%d removed.", nrow(a)), type = "message") })
  })
}
