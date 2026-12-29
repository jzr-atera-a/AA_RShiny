# ---- module ----------------------------------------------
# id:           admin_notifications
# name:         Notifications
# icon:         bell
# description:  Email (SMTP) and Slack status and tests, the weekly digest preview and send, and the calendar file
# packages:     shiny, DT
# -----------------------------------------------------------

admin_notifications_ui <- function(id) {
  ns <- NS(id)
  tagList(
    layout_columns(col_widths = c(6, 6),
      card("Email", uiOutput(ns("smtp")),
        div(class = "btn-row", textInput(ns("test_to"), NULL, placeholder = "send a test to...", width = "260px"),
            actionButton(ns("test_mail"), "Send test email", class = "btn-ghost"))),
      card("Slack", uiOutput(ns("slack")), actionButton(ns("test_slack"), "Post a test message", class = "btn-ghost"))),
    card("Weekly digest",
      p(class = "small muted", "shinyapps.io cannot send on a schedule. Press the button each Monday, or run ",
        tags$code("Rscript scripts/send_digest.R"), " from Windows Task Scheduler or cron on a computer with the same .Renviron."),
      div(class = "btn-row", selectInput(ns("who"), "Preview for", ""), actionButton(ns("send_all"), "Send the digest to everyone now", class = "btn-brand")),
      tags$pre(class = "summary", textOutput(ns("preview")))),
    card("Calendar", p("Closing dates, POC end dates, TRL targets and monitoring meetings as one calendar file (with a 7-day reminder). ",
                       "Import it into Google Calendar or Outlook; download again to refresh."),
      downloadButton(ns("ics"), "Download calendar (.ics)", class = "btn-ghost")),
    card("Sent", DTOutput(ns("log"))))
}

admin_notifications_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    output$smtp <- renderUI({
      req(ctx$admin_ok())
      tagList(status_pill(smtp_configured(), no = "Not set up"),
              p(class = "small", "Server: ", tags$code(if (nzchar(cfg$smtp_host)) paste0(cfg$smtp_host, ":", cfg$smtp_port) else "SMTP_HOST not set"),
                ", from: ", tags$code(if (nzchar(cfg$smtp_from)) cfg$smtp_from else "SMTP_FROM not set")),
              p(class = "small muted", "Set SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASSWORD and SMTP_FROM in shinyapps.io > Settings > Variables."))
    })
    output$slack <- renderUI({
      req(ctx$admin_ok())
      tagList(status_pill(slack_configured(), no = "Not set up"),
              p(class = "small muted", "Set SLACK_WEBHOOK_URL (a Slack incoming webhook). Events posted: ", ctx$settings()$slack_events,
                " (change in General settings)."))
    })
    observeEvent(input$test_mail, {
      req(ctx$admin_ok(), nzchar(input$test_to))
      r <- tryCatch({ send_email(input$test_to, paste(APP_NAME, "test"), "Email from Collaboration Planning works."); "Test email sent." },
                    error = function(e) paste("Failed:", safe_error_text(e)))
      showNotification(r, duration = 8)
    })
    observeEvent(input$test_slack, { req(ctx$admin_ok()); showNotification(if (slack_post(paste(APP_NAME, "test message"))) "Posted." else "Slack is not set up or the post failed.") })
    observe({ u <- ctx$data$users(); updateSelectInput(session, "who", choices = u$email, selected = isolate(input$who) %||% ctx$user()) })
    output$preview <- renderText({
      req(ctx$admin_ok(), input$who)
      rec <- user_record(input$who); role <- if (is_admin_email(input$who)) "admin" else (rec$role %||% "member")
      digest_text(rec$name %||% input$who, build_digest(input$who, role)) %||% "Nothing for this person this week, so no email would be sent."
    })
    observeEvent(input$send_all, {
      req(ctx$admin_ok())
      if (!mail_ready()) return(showNotification("Set up email first (Titan or SMTP).", type = "warning"))
      r <- withProgress(message = "Sending digests", send_all_digests())
      showNotification(sprintf("Sent %d, nothing to send for %d, failed %d.", r$sent, r$skipped, r$failed), duration = 8); ctx$bump()
    })
    output$ics <- downloadHandler(filename = function() "collaboration_planning.ics",
      content = function(f) { ctx$log_view("calendar", "all", "download"); writeLines(build_ics(calendar_events(ctx$data$programmes())), f, useBytes = TRUE) })
    output$log <- renderDT({
      req(ctx$admin_ok()); l <- ctx$read("notifications_log")
      datatable(utils::head(l[order(l$timestamp, decreasing = TRUE), ], 300), rownames = FALSE, options = list(pageLength = 10, dom = "tip"))
    })
  })
}
