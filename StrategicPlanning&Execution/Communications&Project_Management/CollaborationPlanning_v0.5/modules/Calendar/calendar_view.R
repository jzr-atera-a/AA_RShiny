# ---- module ----------------------------------------------
# id:           calendar_view
# name:         Calendar
# icon:         calendar-days
# description:  Month calendar of every deadline and key date; admins appoint people to events and email them from here
# packages:     shiny, DT
# -----------------------------------------------------------

cal_month_html <- function(ev, ym, sel, input_id, counts) {
  first <- as.Date(paste0(ym, "-01")); last <- seq(first, by = "month", length.out = 2)[2] - 1
  start <- first - ((as.integer(format(first, "%u")) - 1))            # Monday on or before the 1st
  days <- seq(start, by = "day", length.out = 42)
  if (days[36] > last) days <- days[1:35]
  today <- Sys.Date()
  cell <- function(d) {
    e <- ev[ev$date == format(d), , drop = FALSE]
    chips <- lapply(seq_len(min(nrow(e), 4)), function(i) {
      n <- counts[e$event_id[i]] %||% 0; n <- if (is.na(n)) 0 else n
      tags$div(class = paste("cal-chip", if (identical(e$event_id[i], sel)) "sel"),
               style = paste0("border-left-color:", EVENT_KIND_COLOURS[e$kind[i]] %||% "#999"),
               title = paste0(e$title[i], if (nzchar(e$time[i])) paste0(" at ", e$time[i]), if (nzchar(e$programme[i])) paste0(" (", e$programme[i], ")")),
               onclick = sprintf("Shiny.setInputValue('%s', '%s', {priority:'event'})", input_id, e$event_id[i]),
               if (nzchar(e$time[i])) tags$span(class = "cal-time", e$time[i]), e$title[i],
               if (n > 0) tags$span(class = "cal-people", icon("user"), n) else if (e$kind[i] == "deadline") tags$span(class = "cal-people none", "nobody"))
    })
    tags$div(class = paste("cal-cell", if (format(d, "%m") != format(first, "%m")) "out", if (d == today) "today",
                           if (as.integer(format(d, "%u")) >= 6) "wkend"),
             tags$div(class = "cal-day", format(d, "%e")), chips,
             if (nrow(e) > 4) tags$div(class = "cal-more", sprintf("+%d more", nrow(e) - 4)))
  }
  tags$div(class = "cal-grid",
    lapply(c("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"), function(w) tags$div(class = "cal-head", w)),
    lapply(days, cell))
}

calendar_view_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL,
      div(class = "kind-filter", checkboxGroupInput(ns("kinds"), "Show", EVENT_KINDS, selected = EVENT_KINDS, inline = TRUE)),
      layout_columns(col_widths = c(4, 4, 4),
        selectInput(ns("opp"), "Opportunity", c("All" = "")),
        selectInput(ns("person"), "Person appointed", c("Anyone" = "", "Nobody yet" = "__none")),
        div(class = "align-bottom btn-row",
          actionButton(ns("prev"), NULL, icon = icon("chevron-left"), class = "btn-ghost sm"),
          actionButton(ns("today"), "Today", class = "btn-ghost sm"),
          actionButton(ns("next"), NULL, icon = icon("chevron-right"), class = "btn-ghost sm"),
          downloadButton(ns("ics"), ".ics", class = "btn-ghost sm"))),
      uiOutput(ns("legend"))),
    layout_columns(col_widths = c(8, 4),
      card(NULL, h4(class = "cp-card-title", textOutput(ns("month_title"), inline = TRUE)), uiOutput(ns("grid"))),
      tagList(uiOutput(ns("detail")), uiOutput(ns("assign_box")))),
    card("Next 60 days", DTOutput(ns("upcoming"))),
    uiOutput(ns("add_box")))
}

calendar_view_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    ym <- reactiveVal(format(Sys.Date(), "%Y-%m")); sel <- reactiveVal(NULL)
    shift <- function(k) ym(format(seq(as.Date(paste0(ym(), "-01")), by = paste(k, "month"), length.out = 2)[2], "%Y-%m"))
    observeEvent(input$prev, shift(-1)); observeEvent(input$`next`, shift(1)); observeEvent(input$today, ym(format(Sys.Date(), "%Y-%m")))
    observeEvent(input$pick, sel(input$pick))

    events <- reactive(events_for(ctx))
    assigns <- reactive({ a <- assignments_latest(ctx$read("assignments")); a[a$status != "removed", , drop = FALSE] })
    observe({
      p <- ctx$data$programmes(); cur <- isolate(input$opp)
      updateSelectInput(session, "opp", choices = c("All" = "", choices_of(p$programme_id, p$programme_name)), selected = cur)
      a <- assigns(); em <- sort(unique(a$email)); cur2 <- isolate(input$person)
      updateSelectInput(session, "person", choices = c("Anyone" = "", "Nobody yet" = "__none", choices_of(em, em)), selected = cur2)
    })
    shown <- reactive({
      e <- events(); e <- e[e$kind %in% (input$kinds %||% EVENT_KINDS), , drop = FALSE]
      if (nzchar(input$opp %||% "")) e <- e[e$programme_id == input$opp, , drop = FALSE]
      a <- assigns()
      if (identical(input$person, "__none")) e <- e[!e$event_id %in% a$event_id, , drop = FALSE]
      else if (nzchar(input$person %||% "")) e <- e[e$event_id %in% a$event_id[tolower(a$email) == tolower(input$person)], , drop = FALSE]
      if (isTRUE(ctx$is_partner())) e <- e[nzchar(e$programme_id) | e$event_id %in% a$event_id[tolower(a$email) == tolower(ctx$user())], , drop = FALSE]
      e
    })
    output$legend <- renderUI(div(class = "small", lapply(names(EVENT_KINDS), function(n)
      span(class = "legend-item", span(class = "ev-dot", style = paste0("background:", EVENT_KIND_COLOURS[EVENT_KINDS[[n]]])), n)),
      span(class = "legend-item muted", icon("user"), " = people appointed")))
    output$month_title <- renderText(format(as.Date(paste0(ym(), "-01")), "%B %Y"))
    output$grid <- renderUI({
      a <- assigns(); counts <- table(a$event_id)
      cal_month_html(shown(), ym(), sel(), ns("pick"), setNames(as.integer(counts), names(counts)))
    })
    output$upcoming <- renderDT({
      e <- shown(); e <- e[e$date >= today_chr() & e$date <= format(Sys.Date() + 60), , drop = FALSE]
      a <- assigns(); who <- vapply(e$event_id, function(x) paste(a$email[a$event_id == x], collapse = ", "), "")
      datatable(data.frame(Date = e$date, Time = e$time, `Days left` = e$days_left, Kind = names(EVENT_KINDS)[match(e$kind, EVENT_KINDS)],
                           Event = e$title, Opportunity = e$programme, People = who, id = e$event_id, check.names = FALSE),
                rownames = FALSE, selection = "single", options = list(pageLength = 10, dom = "ftip", columnDefs = list(list(visible = FALSE, targets = 7)))) |>
        formatStyle("Days left", color = styleInterval(c(7, 21), c("#c0392b", "#d68910", "inherit")), fontWeight = "bold")
    })
    observeEvent(input$upcoming_rows_selected, {
      e <- shown(); e <- e[e$date >= today_chr() & e$date <= format(Sys.Date() + 60), , drop = FALSE]
      i <- input$upcoming_rows_selected; if (length(i)) { sel(e$event_id[i]); ym(substr(e$date[i], 1, 7)) }
    })
    cur_ev <- reactive({ s <- sel(); req(s); e <- events(); r <- e[e$event_id == s, , drop = FALSE]; req(nrow(r)); r })

    output$detail <- renderUI({
      s <- sel()
      if (is.null(s)) return(card("Event", p(class = "muted", "Click an event in the calendar or the list.")))
      e <- events(); r <- e[e$event_id == s, , drop = FALSE]
      if (!nrow(r)) return(card("Event", p(class = "muted", "This event is no longer in the calendar.")))
      a <- assigns(); a <- a[a$event_id == s, , drop = FALSE]
      card(r$title,
        p(span(class = "ev-dot", style = paste0("background:", EVENT_KIND_COLOURS[r$kind] %||% "#999")),
          names(EVENT_KINDS)[match(r$kind, EVENT_KINDS)], " - ", tags$b(r$date), if (nzchar(r$time)) paste0(" ", r$time, " ", r$timezone),
          span(class = "muted", sprintf(" (%s days)", r$days_left))),
        if (nzchar(r$programme)) p(class = "small", "Opportunity: ", tags$b(r$programme)),
        if (nzchar(r$description)) p(class = "small", r$description),
        if (grepl("^https?://", r$source_url)) p(tags$a(href = r$source_url, target = "_blank", rel = "noopener", class = "link-chip", r$source_url)),
        p(class = "small muted", "From: ", r$origin),
        h5("People appointed"),
        if (!nrow(a)) note(if (r$kind == "deadline") "warn" else "info", "Nobody is appointed yet.")
        else tags$ul(class = "small", lapply(seq_len(nrow(a)), function(i) tags$li(tags$b(a$email[i]), " - ",
          names(ASSIGN_ROLES)[match(a$role[i], ASSIGN_ROLES)] %||% a$role[i], ": ", a$action[i],
          if (nzchar(a$due_date[i])) paste0(" (by ", a$due_date[i], ")"), " ", span(class = paste("pill", if (a$status[i] == "done") "pill-ok" else "pill-off"),
          names(ASSIGN_STATUS)[match(a$status[i], ASSIGN_STATUS)] %||% a$status[i])))))
    })

    # ---- admin: appoint people -----------------------------------------------------------------
    output$assign_box <- renderUI({
      req(ctx$admin_ok(), sel())
      card("Appoint people (admin)",
        selectizeInput(ns("who"), "People", character(0), multiple = TRUE, options = list(create = TRUE, placeholder = "Pick or type emails")),
        layout_columns(col_widths = c(6, 6),
          selectInput(ns("role"), "Role", ASSIGN_ROLES),
          dateInput(ns("due"), "Action due by", value = NA)),
        textInput(ns("action"), "Action", width = "100%", placeholder = "e.g. Draft the technical section and send it for review"),
        textAreaInput(ns("msg"), "Message to them (optional)", rows = 3, width = "100%"),
        checkboxInput(ns("email_now"), "Email them now", TRUE),
        checkboxInput(ns("invite"), "Attach a calendar invitation (.ics)", TRUE),
        checkboxInput(ns("titan"), "Also save to the Titan calendar", is_true(ctx$settings()$titan_push) && titan_signed_in()),
        actionButton(ns("assign"), "Appoint", class = "btn-brand", icon = icon("user-plus")),
        uiOutput(ns("assign_result")))
    })
    observe({
      req(ctx$admin_ok(), sel())
      u <- ctx$data$users(); u <- u[toupper(u$active) != "FALSE", , drop = FALSE]
      pp <- latest_by(ctx$read("people"), "person_id")
      em <- unique(tolower(c(u$email, pp$email[nzchar(pp$email)])))
      lab <- vapply(em, function(x) { n <- c(u$name[tolower(u$email) == x], pp$name[tolower(pp$email) == x]); n <- n[nzchar(n)]
        if (length(n)) paste0(n[1], " <", x, ">") else x }, "")
      updateSelectizeInput(session, "who", choices = choices_of(em, lab), server = FALSE)
      r <- isolate(events()); r <- r[r$event_id == sel(), , drop = FALSE]
      if (nrow(r)) updateDateInput(session, "due", value = max(Sys.Date(), as.Date(r$date) - if (r$kind == "deadline") 7 else 0))
    })
    observeEvent(input$assign, {
      req(ctx$admin_ok()); ev <- cur_ev()
      who <- unique(tolower(trimws(input$who %||% character(0)))); who <- who[nzchar(who)]
      if (!length(who)) return(showNotification("Pick at least one person.", type = "warning"))
      bad <- who[!grepl("^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$", who)]
      if (length(bad)) return(showNotification(paste("Not an email address:", paste(bad, collapse = ", ")), type = "error"))
      due <- if (length(input$due) && !is.na(input$due)) format(input$due) else ""
      have <- assigns(); have <- have[have$event_id == ev$event_id, , drop = FALSE]
      rows <- data.frame(assign_id = vapply(who, function(x) { h <- have$assign_id[tolower(have$email) == x]; if (length(h)) h[1] else new_id("asg") }, ""),
        event_id = ev$event_id, email = who, role = input$role, action = trimws(input$action), due_date = due, status = "assigned", note = "",
        assigned_by = ctx$user(), assigned_at = now_ts(), updated_by = ctx$user(), updated_at = now_ts(), last_reminder = "", reminders_sent = "0",
        stringsAsFactors = FALSE)
      store_append("assignments", rows, user = ctx$user())
      sent <- 0; failed <- character(0)
      if (isTRUE(input$email_now)) for (i in seq_len(nrow(rows))) {
        ok <- email_assignee(rows[i, ], ev, "assign", ctx$user(), message = input$msg %||% "", invite = isTRUE(input$invite))
        if (isTRUE(ok)) sent <- sent + 1 else failed <- c(failed, paste0(rows$email[i], ": ", attr(ok, "msg") %||% "failed"))
      }
      titan_msg <- ""
      if (isTRUE(input$titan)) {
        allp <- unique(c(have$email, who)); r <- push_event_to_titan(ev, allp); titan_msg <- r$message
        if (grepl("^ev_", ev$event_id)) tryCatch({ e0 <- events_latest(store_read("fund_events", fresh = TRUE)); e0 <- e0[e0$event_id == ev$event_id, , drop = FALSE]
          if (nrow(e0)) { e0$titan_status <- if (r$ok) paste("saved", today_chr()) else r$message; e0$updated_at <- now_ts(); store_append("fund_events", e0, ctx$user(), log = FALSE) } },
          error = function(e) NULL)
      }
      notify_event("assign", sprintf("%s appointed to %s (%s)", paste(who, collapse = ", "), ev$title, ev$date))
      ctx$bump()
      output$assign_result <- renderUI(tagList(
        note("ok", sprintf("%d appointed.", length(who)), if (isTRUE(input$email_now)) sprintf(" %d email(s) sent.", sent)),
        if (length(failed)) note("bad", "Not sent: ", paste(failed, collapse = "; "), ". Check Admin > Titan mail and calendar."),
        if (nzchar(titan_msg)) note("info", "Titan calendar: ", titan_msg)))
      updateSelectizeInput(session, "who", selected = character(0)); updateTextInput(session, "action", value = ""); updateTextAreaInput(session, "msg", value = "")
    })

    # ---- admin: add an event by hand -------------------------------------------------------------
    output$add_box <- renderUI({
      req(ctx$admin_ok())
      card("Add an event (admin)",
        layout_columns(col_widths = c(4, 2, 2, 2, 2),
          textInput(ns("n_title"), "Title"), selectInput(ns("n_kind"), "Kind", EVENT_KINDS),
          dateInput(ns("n_date"), "Date"), textInput(ns("n_time"), "Time (HH:MM)", ""),
          { p <- isolate(ctx$data$programmes()); selectInput(ns("n_opp"), "Opportunity", c("None" = "", choices_of(p$programme_id, p$programme_name))) }),
        layout_columns(col_widths = c(8, 4),
          textInput(ns("n_desc"), "Description", width = "100%"), textInput(ns("n_url"), "Source link", width = "100%")),
        actionButton(ns("n_save"), "Add to calendar", class = "btn-brand sm"))
    })
    observe({ req(ctx$admin_ok()); p <- ctx$data$programmes()
      updateSelectInput(session, "n_opp", choices = c("None" = "", choices_of(p$programme_id, p$programme_name)), selected = isolate(input$n_opp)) })
    observeEvent(input$n_save, {
      req(ctx$admin_ok(), nzchar(trimws(input$n_title %||% "")))
      tm <- trimws(input$n_time %||% ""); if (nzchar(tm) && !grepl("^\\d{1,2}:\\d{2}$", tm)) return(showNotification("Time must be HH:MM.", type = "error"))
      id <- new_id("ev")
      store_append("fund_events", data.frame(event_id = id, programme_id = input$n_opp %||% "", title = trimws(input$n_title), kind = input$n_kind,
        date = format(input$n_date), time = tm, timezone = ctx$settings()$timezone %||% "Europe/London", description = input$n_desc %||% "",
        source_url = input$n_url %||% "", found_by = "added by hand", status = "active", created_by = ctx$user(), created_at = now_ts(),
        updated_at = now_ts(), titan_status = "", stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); sel(id); ym(substr(format(input$n_date), 1, 7)); updateTextInput(session, "n_title", value = "")
      showNotification("Event added.", type = "message")
    })

    output$ics <- downloadHandler(
      filename = function() paste0("collaboration-planning-calendar-", today_chr(), ".ics"),
      content = function(file) {
        e <- shown(); ctx$log_view("calendar", "all", "download")
        writeLines(build_ics(data.frame(date = e$date, title = e$title, detail = paste(e$programme, e$description, e$source_url), uid = e$event_id)), file, sep = "")
      })
  })
}
