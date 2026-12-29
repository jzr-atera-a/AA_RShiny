# ---- module ----------------------------------------------
# id:           comms_log
# name:         Messages
# icon:         envelope-open-text
# description:  Write to the people on an event (templates, checks before sending, invitation), and every message sent or received
# packages:     shiny, DT
# -----------------------------------------------------------

# Checks before sending (from Atera Operations Hub hub_email_checks): block = cannot send, warn = think again
email_checks <- function(to, cc, subject, body) {
  R <- list(); add <- function(level, what) R[[length(R) + 1]] <<- list(level = level, what = what)
  all <- unique(c(to, cc)); bad <- all[!grepl("^[^@\\s<>]+@[^@\\s<>]+\\.[A-Za-z]{2,}$", all, perl = TRUE)]
  if (!length(to)) add("block", "No recipient.")
  if (length(bad)) add("block", paste("Not valid email address(es):", paste(bad, collapse = ", ")))
  if (length(all) > 50) add("block", sprintf("%d recipients: send in smaller batches.", length(all)))
  else if (length(all)) add("ok", sprintf("%d recipient(s), each gets their own email.", length(all)))
  if (!nzchar(trimws(subject))) add("block", "The subject is empty.") else if (nchar(subject) > 78) add("warn", sprintf("Subject is %d characters (keep under 78).", nchar(subject)))
  if (!nzchar(trimws(body))) add("block", "The message is empty.")
  if (grepl("\\b(attached|attachment|enclosed)\\b", tolower(body))) add("warn", "The message mentions an attachment; only the calendar invitation can be attached here.")
  if (grepl("\\[(name|company|date|x|xx|insert[^]]*)\\]|lorem ipsum", tolower(paste(subject, body)))) add("block", "Placeholder text left in (e.g. [Name]). Use {name} to fill names in.")
  left <- regmatches(paste(subject, body), gregexpr("\\{[a-z_]+\\}", paste(subject, body)))[[1]]
  unk <- setdiff(gsub("[{}]", "", left), names(assignment_vals(data.frame(email = "a@b.c", role = "", action = "", due_date = "", status = ""), data.frame(title = "", date = today_chr(), programme = "", description = "", source_url = ""))))
  if (length(unk)) add("block", paste("Unknown placeholder(s):", paste0("{", unk, "}", collapse = ", ")))
  R
}

comms_log_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("compose")),
    layout_columns(col_widths = c(8, 4),
      card("Messages about events",
        layout_columns(col_widths = c(6, 6), selectInput(ns("f_person"), "Person", c("Everyone" = "")), selectInput(ns("f_event"), "Event", c("All" = ""))),
        DTOutput(ns("log"))),
      card("Timeline for the person", uiOutput(ns("timeline")))))
}

comms_log_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    events <- reactive(all_events(ctx$data$programmes(), FALSE, ctx$read("fund_events"), ctx$read("milestones")))
    msgs <- reactive({ m <- ctx$read("messages"); m <- m[nzchar(m$event_id) & m$programme_id %in% c("", ctx$data$programmes()$programme_id), , drop = FALSE]
      m[order(m$created_at, decreasing = TRUE), , drop = FALSE] })
    observe({
      m <- msgs(); e <- events(); em <- sort(unique(tolower(m$email))); ids <- unique(m$event_id)
      updateSelectInput(session, "f_person", choices = c("Everyone" = "", choices_of(em, em)), selected = isolate(input$f_person))
      updateSelectInput(session, "f_event", choices = c("All" = "", choices_of(ids, e$title[match(ids, e$event_id)] %||% ids)), selected = isolate(input$f_event))
    })
    output$compose <- renderUI({
      req(ctx$admin_ok())
      card("Write to the people on an event (admin)",
        layout_columns(col_widths = c(6, 3, 3),
          { e <- isolate(events()); e <- e[e$date >= format(Sys.Date() - 30), , drop = FALSE]
            selectInput(ns("ev"), "Event", choices_of(e$event_id, paste(e$date, "-", e$title))) },
          selectInput(ns("tpl"), "Start from", c("Update" = "update", "Reminder" = "reminder", "Chaser" = "chase", "Appointment" = "assign")),
          div(class = "align-bottom", checkboxInput(ns("invite"), "Attach calendar invitation", FALSE))),
        selectizeInput(ns("to"), "To (the people on the event; you can add others)", character(0), multiple = TRUE, options = list(create = TRUE)),
        textInput(ns("cc"), "CC (comma separated)", width = "100%"),
        textInput(ns("subject"), "Subject", width = "100%"),
        textAreaInput(ns("body"), "Message", rows = 8, width = "100%"),
        p(class = "small muted", "Placeholders filled in for each person: {name} {event} {date} {days_left} {programme} {role} {action} {due} {status} {description} {url} {message} {app_url}"),
        textAreaInput(ns("message"), "Text for {message}", rows = 2, width = "100%"),
        uiOutput(ns("checks")),
        actionButton(ns("send"), "Send", class = "btn-brand", icon = icon("paper-plane")))
    })
    observe({ req(ctx$admin_ok()); e <- events(); e <- e[e$date >= format(Sys.Date() - 30), , drop = FALSE]
      updateSelectInput(session, "ev", choices = choices_of(e$event_id, paste(e$date, "-", e$title)), selected = isolate(input$ev)) })
    observeEvent(input$ev, { req(ctx$admin_ok(), nzchar(input$ev))
      a <- assignments_latest(ctx$read("assignments")); a <- a[a$event_id == input$ev & a$status != "removed", , drop = FALSE]
      updateSelectizeInput(session, "to", choices = choices_of(unique(a$email), unique(a$email)), selected = unique(a$email[a$status %in% OPEN_STATUS])) })
    observeEvent(input$tpl, { req(ctx$admin_ok()); t <- MESSAGE_TEMPLATES[[input$tpl]]
      updateTextInput(session, "subject", value = t$subject); updateTextAreaInput(session, "body", value = t$body) })
    ccs <- reactive({ x <- trimws(strsplit(input$cc %||% "", "[,;]")[[1]]); x[nzchar(x)] })
    checks <- reactive(email_checks(input$to %||% character(0), ccs(), input$subject %||% "", input$body %||% ""))
    output$checks <- renderUI({ req(ctx$admin_ok()); R <- checks()
      div(class = "small", lapply(R, function(r) div(class = paste("note", c(ok = "ok", warn = "warn", block = "bad")[[r$level]]), r$what))) })
    observeEvent(input$send, {
      req(ctx$admin_ok())
      if (any(vapply(checks(), function(r) r$level == "block", TRUE))) return(showNotification("Fix the red items first.", type = "error"))
      if (!mail_ready()) return(showNotification("Email is not set up (Admin > Titan mail and calendar).", type = "error"))
      ev <- events(); ev <- ev[ev$event_id == input$ev, , drop = FALSE]; req(nrow(ev))
      a <- assignments_latest(ctx$read("assignments")); a <- a[a$event_id == ev$event_id, , drop = FALSE]
      ok <- 0; to <- unique(tolower(input$to))
      for (x in to) {
        row <- a[tolower(a$email) == x, , drop = FALSE]
        if (!nrow(row)) row <- data.frame(email = x, role = "informed", action = "", due_date = "", status = "", stringsAsFactors = FALSE)
        if (isTRUE(email_assignee(row[1, ], ev, input$tpl, ctx$user(), message = input$message %||% "", subject = input$subject, body = input$body,
                                  cc = ccs(), invite = isTRUE(input$invite)))) ok <- ok + 1
      }
      ctx$bump(); showNotification(sprintf("%d of %d sent.", ok, length(to)), type = if (ok == length(to)) "message" else "warning")
    })
    shown <- reactive({ m <- msgs()
      if (nzchar(input$f_person %||% "")) m <- m[tolower(m$email) == input$f_person, , drop = FALSE]
      if (nzchar(input$f_event %||% "")) m <- m[m$event_id == input$f_event, , drop = FALSE]
      m })
    output$log <- renderDT({
      m <- shown(); e <- events()
      datatable(data.frame(When = m$created_at, Direction = ifelse(m$direction == "in", "received", "sent"), Person = m$email,
                           Event = e$title[match(m$event_id, e$event_id)], Kind = m$purpose, Subject = m$subject, Status = m$status,
                           Detail = m$detail, By = m$created_by, check.names = FALSE),
                rownames = FALSE, options = list(pageLength = 10, dom = "ftip", scrollX = TRUE)) |>
        formatStyle("Status", color = styleEqual(c("failed"), c("#c0392b")))
    })
    output$timeline <- renderUI({
      who <- input$f_person %||% ""
      if (!nzchar(who)) return(p(class = "muted small", "Choose a person to see everything sent to them and what they are on."))
      m <- msgs(); m <- m[tolower(m$email) == who, , drop = FALSE]; e <- events()
      a <- assignment_view(e, assignments_latest(ctx$read("assignments"))); a <- a[tolower(a$email) == who & a$status %in% OPEN_STATUS, , drop = FALSE]
      tagList(
        if (nrow(a)) note("info", sprintf("%d open action(s); next due %s.", nrow(a), min(a$target))),
        div(class = "timeline", lapply(seq_len(min(nrow(m), 30)), function(i) div(class = "tl-item",
          div(class = "small muted", m$created_at[i], " - ", if (m$direction[i] == "in") "from them" else paste("sent by", m$created_by[i])),
          div(tags$b(m$subject[i])), div(class = "small", e$title[match(m$event_id[i], e$event_id)] %||% "")))))
    })
  })
}
