# modules/Communications/smtp_config.R
# Subtab: SMTP Configuration (under the "Communications" main tab)

smtp_config_ui <- function(id) {
  ns <- NS(id)

  tagList(
    fluidRow(
      box(
        title = "SMTP Configuration (GoDaddy)", status = "primary", solidHeader = TRUE, width = 12,

        fluidRow(
          column(6, textInput(ns("smtp_host"), "SMTP Host:", value = "smtpout.secureserver.net")),
          column(6, textInput(ns("smtp_port"), "SMTP Port:", value = "465"))
        ),
        hr(),
        fluidRow(
          column(6, textInput(ns("smtp_username"), "Email Address:", value = "")),
          column(6, passwordInput(ns("smtp_password"), "Password:", value = ""))
        ),
        br(),
        fluidRow(
          column(4, actionButton(ns("test_connection"), "Test Connection", icon = icon("vial"), class = "btn-info", width = "100%")),
          column(4, actionButton(ns("open_connection"), "Open Connection", icon = icon("plug"), class = "btn-success", width = "100%")),
          column(4, actionButton(ns("close_connection"), "Close Connection", icon = icon("times-circle"), class = "btn-danger", width = "100%"))
        ),
        br(),
        uiOutput(ns("connection_status"))
      )
    )
  )
}

smtp_config_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    status_message <- reactiveVal("")
    # 1.4.30: start from the one saved mail setting (API Settings > Email (SMTP) writes the same one)
    local({ ms <- hub_mail_settings()
      if (nzchar(ms$user %||% "")) { updateTextInput(session, "smtp_host", value = ms$host); updateTextInput(session, "smtp_port", value = as.character(ms$port))
        updateTextInput(session, "smtp_username", value = ms$user) } })

    observeEvent(input$test_connection, {
      if (input$smtp_host == "" || input$smtp_username == "" || input$smtp_password == "") {
        status_message("ERROR: Fill all fields")
        showNotification("Fill all fields", type = "error", duration = 5)
        return()
      }

      showNotification("Testing SMTP connection...", type = "message", duration = NULL, id = "testing")

      tryCatch({
        api_manager$smtp_test_connection(input$smtp_host, input$smtp_port, input$smtp_username, input$smtp_password)
        status_message(paste0(
          "✓ CONNECTION TEST SUCCESSFUL!\n\n",
          "Server: ", input$smtp_host, ":", input$smtp_port, "\n",
          "Authentication: Verified\nStatus: Ready to send emails\n\n",
          "Click 'Open Connection' to enable sending."
        ))
        removeNotification(id = "testing")
        showNotification("✓ Connection verified! No test email sent.", type = "message", duration = 5)
      }, error = function(e) {
        status_message(paste0("✗ TEST FAILED\n\nError: ", e$message, "\n\nCheck credentials and server settings"))
        removeNotification(id = "testing")
        showNotification(paste("Failed:", e$message), type = "error", duration = 10)
      })
    })

    observeEvent(input$open_connection, {
      if (!api_manager$smtp_tested) {
        showNotification("⚠ Test connection first", type = "warning", duration = 5)
        return()
      }
      api_manager$smtp_open_connection(input$smtp_host, input$smtp_port, input$smtp_username, input$smtp_password)
      # 1.4.30: one mail setting for the whole app (host, port, address - never the password), and the same open
      # mailbox for the Gantt task e-mails (API Settings > Email (SMTP)) so it does not have to be entered twice
      hub_mail_settings_save(input$smtp_host, input$smtp_port, input$smtp_username)
      tryCatch(if (!isTRUE(api_manager$gantt_email_connected)) {
        api_manager$set_gantt_smtp_config(host = input$smtp_host, port = as.numeric(input$smtp_port), user = input$smtp_username,
                                          password = input$smtp_password, use_ssl = identical(as.character(input$smtp_port), "465"))
        api_manager$gantt_email_connected <- TRUE      # the same login was just verified above
      }, error = function(e) NULL)
      status_message("✓ CONNECTION OPEN!\n\nCredentials stored.\nReady to send - NO password prompts!")
      showNotification("✓ Connection open!", type = "message", duration = 5)
    })

    observeEvent(input$close_connection, {
      api_manager$smtp_close_connection()
      status_message("Connection closed.")
      showNotification("Connection closed", type = "warning", duration = 3)
    })

    output$connection_status <- renderUI({
      msg <- status_message()
      if (msg == "") return(NULL)

      cls <- if (api_manager$smtp_connected) "alert-success"
             else if (api_manager$smtp_tested) "alert-warning"
             else "alert-danger"

      div(class = cls, style = "white-space: pre-wrap;", icon("check-circle"), strong(" Status:\n"), msg)
    })
  })
}
