# modules/Gantt to Tickets/email_configuration.R
# Subtab: Email Configuration (SMTP) - sends with curl through the same send_email_with_curl() as the
# Communications suite (Titan / GoDaddy, Gmail, Outlook); the settings are kept separate from
# Communications' SMTP Configuration (see the api_manager.R comment)

email_configuration_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(title = "SMTP Email Configuration", status = "primary", solidHeader = TRUE, width = 12,
          p("Configure your email settings to send task notifications directly to team members."),
          hr(),
          selectInput(ns("email_provider"), "Email Provider:", choices = c("Titan / GoDaddy (smtpout.secureserver.net)", "Titan (smtp.titan.email)", "Gmail", "Outlook/Office365", "Custom SMTP")),
          textInput(ns("smtp_server"), "SMTP Server:", placeholder = "smtp.gmail.com"),
          numericInput(ns("smtp_port"), "SMTP Port:", value = 587, min = 1, max = 65535),
          textInput(ns("smtp_username"), "Email Address:", placeholder = "your.email@example.com"),
          passwordInput(ns("smtp_password"), "Password/App Password:", ""),
          checkboxInput(ns("use_ssl"), "Use SSL/TLS", value = TRUE),
          actionButton(ns("test_email"), "Test Email Connection", class = "btn-success"),
          br(), br(), htmlOutput(ns("email_status")))
    ),
    fluidRow(
      box(title = "Email Template Settings", status = "info", solidHeader = TRUE, width = 12,
          textInput(ns("email_subject_template"), "Email Subject Template:", value = "New Task Assignment: {Task_Name}",
                    placeholder = "Use {Task_Name} for dynamic content"),
          textAreaInput(ns("email_body_template"), "Email Body Template:",
                        value = "Hello {Assignee},\n\nYou have been assigned a new task:\n\nTask: {Task_Name}\nDescription: {Description}\nStart Date: {Start_Date}\nEnd Date: {End_Date}\nPriority: {Priority}\n\nPlease review and confirm.\n\nBest regards",
                        rows = 10),
          p("Available placeholders: {Task_Name}, {Description}, {Start_Date}, {End_Date}, {Duration_Days}, {Assignee}, {Priority}, {Status}, {Labels}"))
    ),
    fluidRow(
      box(title = "Gmail & Outlook Instructions", status = "warning", width = 12,
          HTML("<h4>How to configure email:</h4>
               <p><strong>Gmail:</strong></p>
               <ul>
                 <li>SMTP Server: smtp.gmail.com</li>
                 <li>Port: 587 (TLS) or 465 (SSL)</li>
                 <li>Enable 2-factor authentication on your Google account</li>
                 <li>Generate an App Password: <a href='https://myaccount.google.com/apppasswords' target='_blank'>Google App Passwords</a></li>
                 <li>Use the App Password (not your regular password)</li>
               </ul>
               <p><strong>Outlook/Office365:</strong></p>
               <ul>
                 <li>SMTP Server: smtp-mail.outlook.com or smtp.office365.com</li>
                 <li>Port: 587</li>
                 <li>Use your regular Outlook password</li>
                 <li>May require app-specific password if using 2FA</li>
               </ul>
               <p><strong>Custom SMTP:</strong></p>
               <ul>
                 <li>Contact your email provider for SMTP settings</li>
                 <li>Common ports: 25, 465 (SSL), 587 (TLS), 2525</li>
               </ul>"))
    )
  )
}

email_configuration_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    observeEvent(input$email_provider, {
      if (startsWith(input$email_provider, "Titan / GoDaddy")) {
        updateTextInput(session, "smtp_server", value = "smtpout.secureserver.net")   # same server as Communications
        updateNumericInput(session, "smtp_port", value = 465)
        updateCheckboxInput(session, "use_ssl", value = TRUE)
      } else if (startsWith(input$email_provider, "Titan (")) {
        updateTextInput(session, "smtp_server", value = "smtp.titan.email")
        updateNumericInput(session, "smtp_port", value = 465)
        updateCheckboxInput(session, "use_ssl", value = TRUE)
      } else if (input$email_provider == "Gmail") {
        updateTextInput(session, "smtp_server", value = "smtp.gmail.com")
        updateNumericInput(session, "smtp_port", value = 587)
        updateCheckboxInput(session, "use_ssl", value = TRUE)
      } else if (input$email_provider == "Outlook/Office365") {
        updateTextInput(session, "smtp_server", value = "smtp-mail.outlook.com")
        updateNumericInput(session, "smtp_port", value = 587)
        updateCheckboxInput(session, "use_ssl", value = TRUE)
      }
    })

    # 1.4.30: start from the one saved mail setting (Communications > SMTP Settings writes the same one)
    local({ ms <- hub_mail_settings()
      if (nzchar(ms$user %||% "")) { updateTextInput(session, "smtp_server", value = ms$host); updateNumericInput(session, "smtp_port", value = as.numeric(ms$port))
        updateTextInput(session, "smtp_username", value = ms$user) } })

    observeEvent(input$test_email, {
      req(input$smtp_server, input$smtp_port, input$smtp_username, input$smtp_password)

      tryCatch({
        api_manager$set_gantt_smtp_config(host = input$smtp_server, port = input$smtp_port,
                                           user = input$smtp_username, password = input$smtp_password, use_ssl = input$use_ssl)
        api_manager$test_gantt_email_connection()
        # 1.4.30: one mail setting for the whole app - remember host/port/address (never the password) and, when the
        # Communications mailbox is not open yet, open it with the same verified login so every sender uses it.
        hub_mail_settings_save(input$smtp_server, input$smtp_port, input$smtp_username, input$email_provider)
        if (!isTRUE(api_manager$smtp_connected)) tryCatch({
          api_manager$smtp_tested <- TRUE
          api_manager$smtp_open_connection(input$smtp_server, input$smtp_port, input$smtp_username, input$smtp_password)
        }, error = function(e) NULL)

        output$email_status <- renderUI(tags$div(class = "status-success", tags$i(class = "fa fa-check-circle"),
                                                   " ✓ Email configuration successful! Test email sent to your address."))
        showNotification("Test email sent successfully!", type = "message")
      }, error = function(e) {
        output$email_status <- renderUI(tags$div(class = "status-error", tags$i(class = "fa fa-times-circle"),
                                                   " Email configuration failed: ", tags$br(), tags$small(e$message)))
        showNotification(paste("Email test failed:", e$message), type = "error")
      })
    })

    output$email_status <- renderUI({ tags$div() })
  })
}
