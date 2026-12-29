# modules/Business Execution/biz_queue.R
# ---- module ----------------------------------------------
# id:           biz_queue
# name:         Posts & E-mails
# icon:         calendar-alt
# description:  The content calendar: LinkedIn posts and e-mails with a time and a mode (auto or confirm), drafted by hand or with Claude
# packages:     shiny, shinydashboard, DT
# -----------------------------------------------------------
# 1.4.72. Engine: R/hub_bizexec.R (table biz_queue). Sending: the app's LinkedIn sign-in and its one e-mail send step.

biz_queue_ui <- function(id) {
  ns <- NS(id)
  tagList(tags$style(HTML(BX_CSS)),
    fluidRow(box(title = tagList(icon("calendar-alt"), " Content calendar"), status = "primary", solidHeader = TRUE, width = 12,
      fluidRow(column(3, dateInput(ns("week"), "Week of:", value = bx_today())), column(3, selectInput(ns("show"), "Show:", choices = c("LinkedIn and e-mail" = "all", "LinkedIn" = "linkedin", "E-mail" = "email")))),
      htmlOutput(ns("calendar")), htmlOutput(ns("load_status")))),
    fluidRow(
      box(title = tagList(icon("edit"), " Plan a post or an e-mail"), status = "info", solidHeader = TRUE, width = 6,
        selectInput(ns("pick"), "Item:", choices = c("+ New item" = ""), width = "100%"),
        radioButtons(ns("channel"), "Channel:", inline = TRUE, choices = c("LinkedIn post" = "linkedin", "E-mail" = "email")),
        textInput(ns("title"), "Title (for the calendar):", width = "100%"),
        conditionalPanel(sprintf("input['%s'] == 'email'", ns("channel")),
          textInput(ns("recipients"), "To: *", width = "100%", placeholder = "name@company.com, ..."), textInput(ns("subject"), "Subject: *", width = "100%")),
        textAreaInput(ns("body"), "Text: *", rows = 8, width = "100%"), htmlOutput(ns("count")),
        fluidRow(column(6, textInput(ns("when"), "Date and time: *", value = format(bx_next_open(bx_now() + 3600), "%Y-%m-%d %H:%M"))),
                 column(6, textInput(ns("campaign"), "Campaign (link tags):", placeholder = "e.g., grants-2027-q1"))),
        radioButtons(ns("mode"), "When it is due:", choices = c("Confirm: wait for me to press Send" = "confirm", "Auto: send by itself in business hours" = "auto"), selected = bx_settings()$default_mode),
        fluidRow(column(4, actionButton(ns("save_draft"), "Save draft", icon = icon("save"), style = "width:100%;")),
                 column(4, actionButton(ns("approve"), "Approve", icon = icon("check"), class = "btn-success", style = "width:100%;")),
                 column(4, actionButton(ns("cancel"), "Cancel item", icon = icon("ban"), style = "width:100%;"))),
        actionButton(ns("send_now"), "Send now", icon = icon("paper-plane"), class = "btn-warning", style = "width:100%;margin-top:6px;"),
        htmlOutput(ns("save_status"))),
      box(title = tagList(icon("magic"), " Draft a week of LinkedIn posts with Claude"), status = "primary", solidHeader = TRUE, width = 6,
        p(class = "bx-note", "Claude drafts the posts in your brand voice; they are saved as drafts on the days you pick, for you to edit and approve. One Claude call."),
        textAreaInput(ns("themes"), "Themes and news for the week:", rows = 4, width = "100%", placeholder = "e.g., our Innovate UK bid on AI for logistics; a new case study; the analytics webinar on Thursday"),
        checkboxGroupInput(ns("days"), "Days:", inline = TRUE, choices = c(Mon = 1, Tue = 2, Wed = 3, Thu = 4, Fri = 5), selected = c(2, 4)),
        fluidRow(column(6, textInput(ns("post_time"), "Time:", value = "10:00")), column(6, selectInput(ns("tone"), "Tone:", choices = c("Professional", "Friendly", "Bold", "Educational")))),
        actionButton(ns("draft_week"), "Draft the posts", icon = icon("magic"), class = "btn-primary", style = "width:100%;"),
        htmlOutput(ns("draft_status")), hr(), DT::DTOutput(ns("table"))))
  )
}

biz_queue_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    m <- bx_main(api_manager); rev <- bx_rev(session)
    open_id <- reactiveVal("")   # the item being edited (set when picked and when saved; the dropdown may lag behind); esc <- function(x) htmltools::htmlEscape(x %||% "")
    say <- function(ok, txt) output$save_status <- renderUI(tags$div(class = if (ok) "status-success" else "status-error", txt))
    q <- reactive({ rev(); req(bx_opened(session, "biz_queue")); if (!bx_connected(m)) return(structure(data.frame(), err = "BigQuery is not connected yet (API Settings).")); tryCatch(bx_load(m, "queue", all = TRUE), error = function(e) structure(data.frame(), err = conditionMessage(e))) })
    output$load_status <- renderUI({ e <- attr(q(), "err"); if (!is.null(e)) tags$div(class = "status-error", e) })
    observe({ d <- q(); if (!NROW(d)) return(); d <- d[!d$status %in% c("cancelled"), ]; d <- d[order(d$scheduled_at, decreasing = TRUE), ]
      updateSelectInput(session, "pick", choices = c("+ New item" = "", setNames(d$item_id, sprintf("%s  %s  %s (%s)", d$scheduled_at, ifelse(d$channel == "linkedin", "LinkedIn", "E-mail"), substr(ifelse(nzchar(d$title), d$title, d$body), 1, 50), d$status))), selected = isolate(open_id())) })
    observeEvent(input$pick, { open_id(input$pick %||% ""); d <- q(); r <- d[d$item_id == input$pick, ]; new <- !nrow(r)
      updateRadioButtons(session, "channel", selected = if (new) "linkedin" else r$channel); updateTextInput(session, "title", value = if (new) "" else r$title)
      updateTextInput(session, "recipients", value = if (new) "" else r$recipients); updateTextInput(session, "subject", value = if (new) "" else r$subject)
      updateTextAreaInput(session, "body", value = if (new) "" else r$body); updateTextInput(session, "when", value = if (new) format(bx_next_open(bx_now() + 3600), "%Y-%m-%d %H:%M") else r$scheduled_at)
      updateTextInput(session, "campaign", value = if (new) "" else r$campaign); updateRadioButtons(session, "mode", selected = if (new) bx_settings()$default_mode else r$mode) }, ignoreInit = TRUE)
    output$count <- renderUI({ n <- nchar(input$body %||% ""); lim <- if (identical(input$channel, "linkedin")) 3000 else NA
      tags$div(class = "bx-note", style = "margin:-8px 0 8px;", sprintf("%d characters%s", n, if (!is.na(lim)) sprintf(" of %d", lim) else ""), if (!is.na(lim) && n > lim) tags$span(class = "bx-down", " too long")) })
    form <- function(status) list(channel = input$channel, title = input$title, body = input$body, recipients = if (input$channel == "email") input$recipients else "",
                                  subject = if (input$channel == "email") input$subject else "", campaign = input$campaign, scheduled_at = trimws(input$when), mode = input$mode, status = status)
    save_as <- function(status) {
      if (!bx_connected(m)) return(say(FALSE, "Connect BigQuery first (API Settings)."))
      r <- tryCatch(bx_queue_save(m, form(status), open_id()), error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(r, "err"))) return(say(FALSE, attr(r, "err")))
      at <- as.POSIXct(input$when, format = "%Y-%m-%d %H:%M")
      say(TRUE, if (status == "draft") sprintf("Draft %s saved.", r) else if (input$mode == "auto") sprintf("%s approved: it goes out by itself at %s%s.", r, input$when, if (!bx_in_hours(at)) " (outside business hours: at the next opening)" else "")
                else sprintf("%s approved: at %s it waits on the Dashboard for you to press Send.", r, input$when))
      bx_bump(session); open_id(r); updateSelectInput(session, "pick", selected = r)
    }
    observeEvent(input$save_draft, save_as("draft"))
    observeEvent(input$approve, save_as("approved"))
    observeEvent(input$cancel, { if (!nzchar(open_id())) return(say(FALSE, "Pick the item to cancel."))
      r <- tryCatch({ bx_queue_set(m, open_id(), "cancelled", result = "cancelled by hand"); TRUE }, error = function(e) conditionMessage(e))
      if (isTRUE(r)) { say(TRUE, paste(open_id(), "cancelled.")); bx_bump(session) } else say(FALSE, r) })
    observeEvent(input$send_now, {
      if (!bx_connected(m)) return(say(FALSE, "Connect BigQuery first (API Settings)."))
      id <- tryCatch(bx_queue_save(m, utils::modifyList(form("approved"), list(scheduled_at = format(bx_now(), "%Y-%m-%d %H:%M"))), open_id()), error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(id, "err"))) return(say(FALSE, attr(id, "err")))
      showModal(modalDialog(title = "Send now?", sprintf("This %s goes out now%s.", if (input$channel == "linkedin") "post is published on the company LinkedIn page" else "e-mail is sent", if (input$channel == "email") paste(" to", input$recipients) else ""),
        footer = tagList(modalButton("Not yet"), actionButton(session$ns("send_ok"), "Send", class = "btn-success")))); session$userData$bx_send_id <- id })
    observeEvent(input$send_ok, { removeModal(); id <- session$userData$bx_send_id
      r <- bx_send_item(m, id, bx_app_senders(m), "app"); say(isTRUE(r$ok), if (isTRUE(r$ok)) paste(id, r$msg) else paste("Not sent:", r$msg)); bx_bump(session) })
    output$calendar <- renderUI({ d <- q(); if (is.null(d) || !is.data.frame(d)) return(NULL)
      wk <- as.Date(input$week %||% bx_today()); mon <- wk - (as.integer(format(wk, "%u")) - 1); days <- mon + 0:6
      if (NROW(d)) { d <- d[d$status != "cancelled", ]; if (input$show != "all") d <- d[d$channel == input$show, ] }
      col <- function(day) { it <- if (NROW(d)) d[substr(d$scheduled_at, 1, 10) == format(day), , drop = FALSE] else d; it <- it[order(it$scheduled_at), , drop = FALSE]
        cards <- if (!NROW(it)) '<div class="bx-empty" style="font-size:12px">&mdash;</div>' else paste(vapply(seq_len(nrow(it)), function(i) { r <- it[i, ]
          sprintf('<div class="bx-cal-i bx-cal-%s" title="%s"><div><span class="bx-tag %s">%s</span> <b>%s</b></div><div class="bx-cal-t">%s</div><div><span class="bx-tag bx-tag-%s">%s</span> <span class="bx-note">%s</span></div></div>',
                  r$status, esc(substr(r$body, 1, 300)), if (r$channel == "linkedin") "bx-tag-li" else "bx-tag-em", if (r$channel == "linkedin") "in" else "@", substr(r$scheduled_at, 12, 16),
                  esc(substr(if (nzchar(r$title)) r$title else r$body, 1, 60)), r$mode, r$mode, r$status) }, ""), collapse = "")
        off <- !as.integer(format(day, "%u")) %in% as.integer(bx_settings()$days)
        sprintf('<div class="bx-cal-d%s"><div class="bx-cal-h">%s <span>%s</span></div>%s</div>', if (off) " bx-cal-off" else "", format(day, "%a"), format(day, "%d %b"), cards) }
      HTML(paste0('<style>.bx-cal{display:grid;grid-template-columns:repeat(7,1fr);gap:8px}.bx-cal-d{background:#F7FBFB;border-radius:10px;padding:6px;min-height:130px}.bx-cal-off{background:#f1f3f4;opacity:.8}',
        '.bx-cal-h{font-weight:700;color:#002C3C;font-size:13px;margin-bottom:6px}.bx-cal-h span{color:#6b7a86;font-weight:400}',
        '.bx-cal-i{background:#fff;border-radius:8px;padding:6px;margin-bottom:6px;box-shadow:0 2px 8px rgba(0,44,60,.10);font-size:12px;border-left:3px solid #00A39A}',
        '.bx-cal-draft{border-left-color:#cfd8dc}.bx-cal-sent{border-left-color:#1e9e5a;opacity:.8}.bx-cal-failed{border-left-color:#c0392b}.bx-cal-t{margin:3px 0;color:#22313f}</style>',
        '<div class="bx-cal">', paste(vapply(days, col, ""), collapse = ""), '</div>')) })
    observeEvent(input$draft_week, {
      if (!bx_connected(m)) return(output$draft_status <- renderUI(tags$div(class = "status-error", "Connect BigQuery first.")))
      days <- as.integer(input$days); if (!length(days) || !nzchar(trimws(input$themes))) return(output$draft_status <- renderUI(tags$div(class = "status-error", "Give the themes and pick at least one day.")))
      wk <- as.Date(input$week %||% bx_today()); mon <- wk - (as.integer(format(wk, "%u")) - 1)
      prompt <- paste0("Write ", length(days), " LinkedIn posts for the company page of Atera Analytics (www.atera-analytics.co.uk), one per day, for the week of ", format(mon, "%d %B %Y"), ". ",
        "Tone: ", input$tone, ". Brand voice: ", tryCatch(hub_brand_voice(), error = function(e) "clear, expert, practical"), ". Themes and news: ", input$themes, ". ",
        "Each post: a strong first line, 80-200 words, one clear call to action, at most 3 hashtags, no invented facts, figures, clients or quotes. ",
        "Return only the posts, separated by a line with ===== and nothing else.")
      output$draft_status <- renderUI(tags$div(class = "status-info", icon("spinner", class = "fa-spin"), " Asking Claude..."))
      txt <- tryCatch(m$call_claude(prompt, max_tokens = 3000), error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(txt, "err")) || !nzchar(txt %||% "")) return(output$draft_status <- renderUI(tags$div(class = "status-error", "Claude: ", attr(txt, "err") %||% "empty answer")))
      posts <- trimws(strsplit(txt, "\n=====+\n?")[[1]]); posts <- posts[nzchar(posts)]; ids <- character(0)
      for (i in seq_len(min(length(posts), length(days)))) ids <- c(ids, tryCatch(bx_queue_save(m, list(channel = "linkedin", title = substr(sub("\n.*", "", posts[i]), 1, 60), body = posts[i],
        scheduled_at = paste(format(mon + days[i] - 1), input$post_time), mode = input$mode, status = "draft", campaign = input$campaign)), error = function(e) NA))
      output$draft_status <- renderUI(tags$div(class = "status-success", sprintf("%d draft post(s) added to the calendar. Open each one, edit, then Approve.", sum(!is.na(ids)))))
      bx_bump(session) })
    output$table <- DT::renderDT({ d <- q(); if (!NROW(d)) return(NULL); d <- d[order(d$scheduled_at, decreasing = TRUE), ]
      DT::datatable(data.frame(ID = d$item_id, When = d$scheduled_at, Channel = d$channel, Title = substr(ifelse(nzchar(d$title), d$title, d$body), 1, 60), Mode = d$mode, Status = d$status,
                               Sent = d$sent_at, Result = substr(d$result, 1, 60)), rownames = FALSE, options = list(dom = "tp", pageLength = 8)) })
  })
}
