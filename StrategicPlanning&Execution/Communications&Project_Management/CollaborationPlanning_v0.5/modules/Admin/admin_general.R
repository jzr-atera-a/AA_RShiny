# ---- module ----------------------------------------------
# id:           admin_general
# name:         General settings
# icon:         gear
# description:  Company profile, scoring weights and decision rules used by later phases
# packages:     shiny
# -----------------------------------------------------------

admin_general_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card("Company profile",
      p(class = "small muted", "Used by the eligibility check (phase 2): size, location, sector, stage, past grants."),
      textAreaInput(ns("profile"), NULL, rows = 5, width = "100%",
                    placeholder = "e.g. UK micro company in Cambridge, AI for energy and mobility, 2 Innovate UK grants won...")),
    card("Fit score weights",
      p(class = "small muted", "From Grant Compass: each person scores alignment, interest and capability from 1 to 5, ",
        "and these weights turn them into a 0 to 100 fit score."),
      layout_columns(col_widths = c(4, 4, 4),
        numericInput(ns("w_alignment"), "Alignment", 1.5, min = 0, max = 5, step = 0.5),
        numericInput(ns("w_interest"), "Interest", 1, min = 0, max = 5, step = 0.5),
        numericInput(ns("w_capability"), "Capability", 1.5, min = 0, max = 5, step = 0.5))),
    card("Decision rules",
      layout_columns(col_widths = c(4, 4, 4),
        numericInput(ns("decision_days"), "Days to weigh in", 3, min = 1, max = 30),
        checkboxInput(ns("blind_input"), "Hide others' views until you add yours", TRUE),
        checkboxInput(ns("silence_agrees"), "No objection by the deadline = recommendation stands", TRUE))),
    card("Programme checks",
      numericInput(ns("verify_days"), "Show \"check at source\" after this many days", 30, min = 1, max = 365)),
    card("Security",
      layout_columns(col_widths = c(4, 4, 4),
        selectInput(ns("otp_mode"), "Email a one-time code at sign-in", c("Off" = "off", "Partners only" = "partners", "Everyone" = "everyone")),
        numericInput(ns("partner_access_days"), "Default partner access (days)", 180, min = 7, max = 730),
        numericInput(ns("review_days"), "Review partner access every (days)", 30, min = 7, max = 365)),
      p(class = "small muted", "One-time codes need email set up (Admin > Notifications). Without email the app signs people in without a code and logs a warning.")),
    card("Technology radar and notifications",
      textInput(ns("radar_segments"), "Radar segments (up to 4, separated by ;)", width = "100%"),
      layout_columns(col_widths = c(8, 4),
        textInput(ns("slack_events"), "Slack events (gate, funding, poc, request, assign, separated by commas)", width = "100%"),
        numericInput(ns("digest_days_ahead"), "Digest looks ahead (days)", 14, min = 1, max = 60))),
    card("Inviting partners",
      layout_columns(col_widths = c(4, 4, 2, 2),
        textInput(ns("org_name"), "Your organisation name (on invitation pages)", width = "100%"),
        textInput(ns("privacy_contact"), "Email for privacy questions", width = "100%"),
        numericInput(ns("magic_link_days"), "Sign-in links work for (days)", 7, min = 1, max = 30),
        numericInput(ns("max_upload_mb"), "Largest upload (MB)", 15, min = 1, max = 50)),
      textAreaInput(ns("privacy_notice"), "Privacy notice shown on invitation pages", rows = 3, width = "100%"),
      textAreaInput(ns("track_record"), "Track record shown on invitation pages (optional)", rows = 3, width = "100%",
                    placeholder = "e.g. Since 2021 we have delivered 6 funded projects with universities and transport operators."),
      textInput(ns("drive_folder_id"), "Google shared-drive folder ID for uploaded documents (blank = keep on this server)", width = "100%")),
    card("Calendar and follow-up",
      layout_columns(col_widths = c(4, 3, 3, 2),
        textInput(ns("reminder_days"), "Remind people this many days before (commas)", width = "100%"),
        numericInput(ns("chase_after_days"), "Chase unconfirmed or overdue every (days)", 3, min = 1, max = 30),
        numericInput(ns("scan_months"), "Funding scan looks ahead (months)", 6, min = 1, max = 24),
        textInput(ns("timezone"), "Time zone", "Europe/London"))),
    actionButton(ns("save"), "Save settings", class = "btn-brand"))
}

admin_general_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    keys <- c("w_alignment", "w_interest", "w_capability", "decision_days", "verify_days", "partner_access_days", "review_days", "digest_days_ahead", "chase_after_days", "scan_months", "magic_link_days", "max_upload_mb")
    text_keys <- c("otp_mode", "radar_segments", "slack_events", "reminder_days", "timezone", "org_name", "privacy_contact", "privacy_notice", "track_record", "drive_folder_id")
    observe({
      s <- ctx$settings()
      updateTextAreaInput(session, "profile", value = s$company_profile)
      for (k in keys) updateNumericInput(session, k, value = suppressWarnings(as.numeric(s[[k]])))
      updateSelectInput(session, "otp_mode", selected = s$otp_mode)
      updateTextInput(session, "radar_segments", value = s$radar_segments)
      updateTextInput(session, "slack_events", value = s$slack_events)
      updateTextInput(session, "reminder_days", value = s$reminder_days); updateTextInput(session, "timezone", value = s$timezone)
      for (k in c("org_name", "privacy_contact", "drive_folder_id")) updateTextInput(session, k, value = s[[k]])
      for (k in c("privacy_notice", "track_record")) updateTextAreaInput(session, k, value = s[[k]])
      updateCheckboxInput(session, "blind_input", value = is_true(s$blind_input))
      updateCheckboxInput(session, "silence_agrees", value = is_true(s$silence_agrees))
    })
    observeEvent(input$save, {
      req(ctx$admin_ok())
      rd <- trimws(input$reminder_days %||% "")
      if (!grepl("^\\s*\\d+(\\s*,\\s*\\d+)*\\s*$", rd)) return(showNotification("Reminder days must be numbers separated by commas, e.g. 14,7,2,0.", type = "error"))
      if (!input$timezone %in% OlsonNames()) return(showNotification("Unknown time zone (use e.g. Europe/London).", type = "error"))
      s <- ctx$settings()
      new <- c(list(company_profile = input$profile %||% ""),
               setNames(lapply(keys, function(k) as.character(input[[k]])), keys),
               setNames(lapply(text_keys, function(k) as.character(input[[k]] %||% "")), text_keys),
               list(blind_input = tolower(as.character(isTRUE(input$blind_input))),
                    silence_agrees = tolower(as.character(isTRUE(input$silence_agrees)))))
      changed <- 0
      for (k in names(new)) if (!identical(as.character(s[[k]]), new[[k]])) { set_setting(k, new[[k]], ctx$user()); changed <- changed + 1 }
      ctx$bump()
      showNotification(sprintf("Saved (%d change%s).", changed, if (changed == 1) "" else "s"), type = "message")
    })
  })
}
