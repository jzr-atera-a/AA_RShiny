# modules/Business Execution/biz_automation.R
# ---- module ----------------------------------------------
# id:           biz_automation
# name:         Automation
# icon:         robot
# description:  Business hours, the default mode, the in-app runner and the scheduled job (Windows Task Scheduler) for auto posts and e-mails
# packages:     shiny, shinydashboard, DT
# -----------------------------------------------------------
# 1.4.72. Two runners send the AUTO items that are due, in business hours only, and never the same item twice
# (each claims an item before sending it, R/hub_bizexec.R bx_send_item):
#   * the app, every 5 minutes while it is open, once a Business Execution tab has been opened in the session;
#   * tools/hub_jobs.R, run by Windows Task Scheduler every 15 minutes, so items go out with the app closed.
# CONFIRM items are only ever sent by a click (Dashboard > Waiting for you, or Send now).

biz_automation_ui <- function(id) {
  ns <- NS(id); s <- bx_settings()
  tagList(tags$style(HTML(BX_CSS)),
    fluidRow(
      box(title = tagList(icon("clock"), " Business hours"), status = "primary", solidHeader = TRUE, width = 5,
        p(class = "bx-note", "Auto posts and e-mails are sent only inside these hours (this computer's time). A step that falls outside waits for the next opening."),
        checkboxGroupInput(ns("days"), "Days:", inline = TRUE, choices = c(Mon = 1, Tue = 2, Wed = 3, Thu = 4, Fri = 5, Sat = 6, Sun = 7), selected = s$days),
        fluidRow(column(6, textInput(ns("start"), "From (HH:MM):", value = s$start)), column(6, textInput(ns("end"), "To (HH:MM):", value = s$end))),
        radioButtons(ns("default_mode"), "Default mode for new items:", choices = c("Confirm: wait for me to press Send" = "confirm", "Auto: send by itself when due" = "auto"), selected = s$default_mode),
        checkboxInput(ns("app_runner"), "Let the app send due auto items while it is open (every 5 minutes)", value = isTRUE(s$job_enabled)),
        actionButton(ns("save"), "Save", icon = icon("save"), class = "btn-success", style = "width:100%;"), htmlOutput(ns("save_status"))),
      box(title = tagList(icon("robot"), " Runners"), status = "info", solidHeader = TRUE, width = 7,
        htmlOutput(ns("state")),
        fluidRow(column(6, actionButton(ns("run_now"), "Send due auto items now", icon = icon("play"), class = "btn-primary", style = "width:100%;")),
                 column(6, actionButton(ns("check"), "Check connections", icon = icon("plug"), style = "width:100%;"))),
        htmlOutput(ns("run_status")), hr(),
        h4(icon("windows"), " The scheduled job (app closed)"),
        p(class = "bx-note", "Run this once in a Windows command prompt to send due auto items every 15 minutes during the day, with the app closed. It uses the same keys folder (BigQuery key, linkedin_cred.txt, authenticateT.R for the Titan mailbox) and writes only a log of what it sent, never a key."),
        verbatimTextOutput(ns("schtasks")),
        p(class = "bx-note", "Remove it with: schtasks /Delete /TN \"AteraHub business jobs\" /F. The job checks the business hours itself, so it can run every 15 minutes all day."),
        h4(icon("list"), " Last runs"), DT::DTOutput(ns("log"))))
  )
}

biz_automation_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    m <- bx_main(api_manager); rev <- bx_rev(session); tick <- reactiveVal(0L)
    observeEvent(input$save, {
      ok <- grepl("^\\d{2}:\\d{2}$", input$start) && grepl("^\\d{2}:\\d{2}$", input$end) && input$start < input$end && length(input$days)
      if (!ok) return(output$save_status <- renderUI(tags$div(class = "status-error", "Give the days and two times as HH:MM, the first earlier than the second.")))
      bx_settings_save(list(days = as.integer(input$days), start = input$start, end = input$end, default_mode = input$default_mode, job_enabled = isTRUE(input$app_runner)))
      output$save_status <- renderUI(tags$div(class = "status-success", "Saved. The scheduled job reads the same settings.")); tick(tick() + 1L); bx_bump(session) })
    # the in-app runner
    observe({ invalidateLater(5 * 60 * 1000)
      if (!isTRUE(bx_settings()$job_enabled) || !bx_connected(m) || !isTRUE(isolate(bx_opened(session)))) return()
      res <- tryCatch(bx_run_due(m, bx_app_senders(m), "app"), error = function(e) list(sent = 0, failed = 0, note = paste("error:", conditionMessage(e))))
      if ((res$sent %||% 0) + (res$failed %||% 0) > 0) { bx_job_log("app", res); bx_bump(session)
        showNotification(sprintf("Business Execution: %d sent, %d failed.", res$sent, res$failed), type = if (res$failed) "warning" else "message", duration = 8) }
      isolate(tick(tick() + 1L)) })
    observeEvent(input$run_now, {
      if (!bx_connected(m)) return(output$run_status <- renderUI(tags$div(class = "status-error", "Connect BigQuery first (API Settings).")))
      res <- tryCatch(bx_run_due(m, bx_app_senders(m), "app"), error = function(e) list(sent = 0, failed = 0, note = paste("error:", conditionMessage(e))))
      bx_job_log("app (by hand)", res); bx_bump(session); tick(tick() + 1L)
      output$run_status <- renderUI(tags$div(class = if (res$failed) "status-error" else "status-success",
        if (identical(res$note, "outside business hours")) "Outside business hours: nothing sent (Confirm items can still be sent from the Dashboard)." else sprintf("%d sent, %d failed. %s", res$sent, res$failed, substr(res$note, 1, 300)))) })
    observeEvent(input$check, {
      li <- tryCatch(li_ready(li_cred_read()), error = function(e) FALSE)
      tc <- tryCatch(api_manager$dpet$titan_credentials(), error = function(e) list(user = ""))
      mail <- nzchar(tc$user %||% "") || isTRUE(m$smtp_connected)
      output$run_status <- renderUI(tags$div(
        tags$div(class = if (bx_connected(m)) "status-success" else "status-error", "BigQuery: ", if (bx_connected(m)) "connected" else "not connected"),
        tags$div(class = if (li) "status-success" else "status-error", "LinkedIn: ", if (li) "ready (linkedin_cred.txt)" else "not set up: Communications & Web > Outreach > LinkedIn Post"),
        tags$div(class = if (mail) "status-success" else "status-error", "E-mail: ", if (nzchar(tc$user %||% "")) "Titan mailbox signed in" else if (isTRUE(m$smtp_connected)) "SMTP open" else "no mailbox open: sign in to Titan or open SMTP Settings"))) })
    output$state <- renderUI({ tick(); rev(); s <- bx_settings(); open <- bx_in_hours()
      q <- if (bx_connected(m) && isTRUE(bx_opened(session, "biz_automation"))) tryCatch(bx_load(m, "queue", all = TRUE), error = function(e) NULL) else NULL
      n_auto <- if (NROW(q)) sum(q$status == "approved" & q$mode == "auto") else NA; n_due <- if (NROW(q)) sum(bx_due(q) & q$mode == "auto") else NA
      HTML(sprintf('<div class="bx-kpis"><div class="bx-kpi" style="--bx-c:%s"><div class="bx-kpi-l">Now</div><div class="bx-kpi-v">%s</div><div class="bx-kpi-s">%s, %s&ndash;%s</div></div><div class="bx-kpi"><div class="bx-kpi-l">Auto items waiting</div><div class="bx-kpi-v">%s</div><div class="bx-kpi-s">%s due now</div></div><div class="bx-kpi" style="--bx-c:%s"><div class="bx-kpi-l">In-app runner</div><div class="bx-kpi-v">%s</div><div class="bx-kpi-s">every 5 minutes</div></div></div>',
        if (open) "#1e9e5a" else "#90a4ae", if (open) "Open" else "Closed", paste(c("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")[as.integer(s$days)], collapse = " "), s$start, s$end,
        if (is.na(n_auto)) "&mdash;" else n_auto, if (is.na(n_due)) "&mdash;" else n_due, if (isTRUE(s$job_enabled)) "#1e9e5a" else "#90a4ae", if (isTRUE(s$job_enabled)) "On" else "Off")) })
    output$schtasks <- renderText({ root <- normalizePath(Sys.getenv("HUB_ROOT", getwd()), winslash = "\\", mustWork = FALSE)
      rs <- file.path(R.home("bin"), "Rscript.exe"); rs <- normalizePath(rs, winslash = "\\", mustWork = FALSE)
      sprintf('schtasks /Create /TN "AteraHub business jobs" /SC MINUTE /MO 15 /TR "\\"%s\\" \\"%s\\\\tools\\\\hub_jobs.R\\" \\"%s\\"" /F', rs, root, root) })
    output$log <- DT::renderDT({ tick(); f <- bx_job_log_file(); if (!file.exists(f)) return(DT::datatable(data.frame(Note = "No runs yet."), rownames = FALSE, options = list(dom = "t")))
      x <- utils::tail(utils::read.delim(f, header = FALSE, col.names = c("When", "Runner", "Sent", "Failed", "Note"), quote = "", stringsAsFactors = FALSE), 50)
      DT::datatable(x[rev(seq_len(nrow(x))), ], rownames = FALSE, options = list(dom = "tp", pageLength = 8)) })
  })
}
