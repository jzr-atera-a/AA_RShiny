# ---- module ----------------------------------------------
# id:           admin_titan
# name:         Titan mail and calendar
# icon:         envelope-circle-check
# description:  Sign in to the Titan mailbox (same as Atera Operations Hub): sends the app's email and saves events to the Titan calendar
# packages:     shiny, httr, xml2, curl
# -----------------------------------------------------------

admin_titan_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Same Titan connection as Atera Operations Hub: one mailbox sign-in sends every email the app writes ",
         "(assignments, reminders, sign-in codes, the digest) and saves events to the Titan calendar. ",
         "The password stays in this server's memory only: it is never written to the Sheet, BigQuery, the browser or a log."),
    layout_columns(col_widths = c(6, 6),
      card("Sign-in",
        uiOutput(ns("state")),
        p(class = "small muted", "Loaded automatically at start from ", tags$code("TITAN_EMAIL"), " and ", tags$code("TITAN_PASSWORD"),
          " (shinyapps.io > Settings > Variables) or, on Windows, from ", tags$code("authenticateT.R"), " in ",
          tags$code("C:/111_SecA/_q_api"), " (or ", tags$code("CP_KEYS_DIR"), "). Or load the file here: two lines, ",
          tags$code("e:you@domain.com"), " then ", tags$code("p:mailbox-password"), "."),
        fileInput(ns("file"), "Load authenticateT.R", accept = c(".R", ".r", ".txt", "text/plain")),
        div(class = "btn-row",
          actionButton(ns("reload"), "Reload from environment / keys folder", class = "btn-ghost sm"),
          actionButton(ns("signout"), "Sign out", class = "btn-ghost sm"))),
      card("Which mailbox sends the app's email",
        radioButtons(ns("route"), NULL, c("Titan when signed in, else SMTP settings (recommended)" = "auto",
                                          "Always Titan" = "titan", "Always the SMTP settings (Admin > Notifications)" = "smtp")),
        layout_columns(col_widths = c(7, 5),
          selectInput(ns("smtp_host"), "Outgoing server", TITAN_SMTP_SERVERS),
          selectInput(ns("smtp_port"), "Port", c("465 (SSL)" = "465", "587 (STARTTLS)" = "587"))),
        div(class = "btn-row",
          actionButton(ns("save_mail"), "Save", class = "btn-brand sm"),
          actionButton(ns("test_mail"), "Test email login", class = "btn-ghost sm"),
          actionButton(ns("send_test"), "Send me a test email", class = "btn-ghost sm")),
        uiOutput(ns("mail_result")))),
    card("Titan calendar",
      layout_columns(col_widths = c(5, 7),
        selectInput(ns("server"), "Calendar server", TITAN_SERVERS),
        div(class = "align-bottom btn-row", actionButton(ns("connect"), "Connect and list calendars", class = "btn-brand sm"))),
      uiOutput(ns("cal_result")),
      selectInput(ns("calendar"), "Calendar to save events in", character(0), width = "100%"),
      checkboxInput(ns("push"), "When an admin assigns people to an event, also save it to this calendar (attendees = the people)", FALSE),
      textInput(ns("tz"), "Time zone for event times", "Europe/London"),
      actionButton(ns("save_cal"), "Save calendar settings", class = "btn-brand sm")),
    card("Titan log (this session of the server; no passwords)", verbatimTextOutput(ns("log"))))
}

admin_titan_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ver <- reactiveVal(0); bump <- function() ver(ver() + 1)
    observe({
      s <- ctx$settings()
      updateRadioButtons(session, "route", selected = s$mail_route %||% "auto")
      updateSelectInput(session, "smtp_host", selected = s$titan_smtp_host %||% "auto")
      updateSelectInput(session, "smtp_port", selected = s$titan_smtp_port %||% "465")
      updateSelectInput(session, "server", selected = s$titan_server %||% "auto")
      updateCheckboxInput(session, "push", value = is_true(s$titan_push))
      updateTextInput(session, "tz", value = s$timezone %||% "Europe/London")
    })
    output$state <- renderUI({
      req(ctx$admin_ok()); ver()
      if (titan_signed_in()) tagList(status_pill(TRUE, yes = "Signed in"),
        p("Mailbox: ", tags$b(.titan$email), span(class = "muted", paste0(" (from ", .titan$source, ")"))),
        p(class = "small", "Sends through ", tags$code(paste0(titan_smtp_host(), ":", ctx$settings()$titan_smtp_port %||% "465")),
          if (isTRUE(.titan$smtp_ok)) span(class = "pill pill-ok", "login tested") else if (identical(.titan$smtp_ok, FALSE)) span(class = "pill pill-confidential", "login failed")),
        p(class = "small", "Email goes out by: ", tags$b(if (mail_route() == "titan") "Titan" else "SMTP settings")))
      else tagList(status_pill(FALSE, no = "Not signed in"), p(class = "small muted", "Email uses the SMTP settings until Titan is signed in."))
    })
    observeEvent(input$file, {
      req(ctx$admin_ok()); f <- input$file
      lines <- tryCatch(readLines(f$datapath, warn = FALSE, encoding = "UTF-8"), error = function(e) NULL); unlink(f$datapath)
      r <- if (is.null(lines)) list(ok = FALSE, msg = "The file could not be read.") else titan_parse_auth_file(lines)
      if (isTRUE(r$ok)) { titan_set_login(r$email, r$pass, "file loaded by an admin"); log_change(ctx$user(), "titan sign-in", "titan", r$email)
        showNotification(paste("Signed in as", r$email, "- use Test email login to check the password."), type = "message") }
      else showNotification(r$msg, type = "error", duration = 8)
      bump()
    })
    observeEvent(input$reload, { req(ctx$admin_ok()); ok <- titan_autoload(); bump()
      showNotification(if (isTRUE(ok)) paste("Signed in as", .titan$email) else "Nothing found in TITAN_EMAIL / TITAN_PASSWORD or the keys folder.",
                       type = if (isTRUE(ok)) "message" else "warning") })
    observeEvent(input$signout, { req(ctx$admin_ok()); titan_sign_out(); log_change(ctx$user(), "titan sign-out", "titan", ""); bump() })
    observeEvent(input$save_mail, {
      req(ctx$admin_ok())
      set_setting("mail_route", input$route, ctx$user()); set_setting("titan_smtp_host", input$smtp_host, ctx$user())
      set_setting("titan_smtp_port", input$smtp_port, ctx$user()); ctx$bump(); bump()
      showNotification("Mail settings saved.", type = "message")
    })
    observeEvent(input$test_mail, {
      req(ctx$admin_ok()); r <- titan_smtp_test(num0(input$smtp_port)); bump()
      output$mail_result <- renderUI(note(if (r$ok) "ok" else "bad", r$msg))
    })
    observeEvent(input$send_test, {
      req(ctx$admin_ok())
      r <- tryCatch({ send_email(ctx$user(), paste(APP_NAME, "test email"), paste0("This test was sent by ", APP_NAME, " through ",
                     if (mail_route() == "titan") paste("Titan as", .titan$email) else "the SMTP settings", ".\n")); note("ok", "Sent to ", ctx$user(), ".") },
                    error = function(e) note("bad", safe_error_text(e)))
      output$mail_result <- renderUI(r)
    })
    observeEvent(input$connect, {
      req(ctx$admin_ok())
      r <- tryCatch(withProgress(message = "Connecting to the Titan calendar...", titan_connect_calendar(input$server)), error = function(e) e)
      bump()
      if (inherits(r, "error")) { output$cal_result <- renderUI(note("bad", HTML(gsub("\n", "<br>", htmltools::htmlEscape(conditionMessage(r)))))); return() }
      updateSelectInput(session, "calendar", choices = choices_of(r$url, r$name), selected = ctx$settings()$titan_calendar_url %||% r$url[1])
      output$cal_result <- renderUI(note("ok", sprintf("Connected on %s: %d calendar(s).", sub("^https://", "", .titan$server), nrow(r))))
    })
    observeEvent(input$save_cal, {
      req(ctx$admin_ok())
      set_setting("titan_server", input$server, ctx$user())
      if (nzchar(input$calendar %||% "")) set_setting("titan_calendar_url", input$calendar, ctx$user())
      set_setting("titan_push", tolower(as.character(isTRUE(input$push))), ctx$user())
      if (nzchar(trimws(input$tz))) set_setting("timezone", trimws(input$tz), ctx$user())
      ctx$bump(); showNotification("Calendar settings saved.", type = "message")
    })
    output$log <- renderText({ req(ctx$admin_ok()); ver(); ctx$tick()
      if (length(.titan$log)) paste(rev(.titan$log), collapse = "\n") else "Nothing yet." })
  })
}
