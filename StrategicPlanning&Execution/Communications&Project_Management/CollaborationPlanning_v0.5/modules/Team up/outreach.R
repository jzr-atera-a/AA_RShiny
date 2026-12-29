# ---- module ----------------------------------------------
# id:           outreach
# name:         Outreach
# icon:         paper-plane
# description:  Draft a message to a collaborator for an opportunity, by channel and purpose; send by email or copy
# packages:     shiny, DT
# -----------------------------------------------------------

outreach_ui <- function(id) {
  ns <- NS(id)
  tagList(
    layout_columns(col_widths = c(5, 7),
      card("Draft",
        selectInput(ns("person"), "To", ""), selectInput(ns("opp"), "About", ""),
        layout_columns(col_widths = c(6, 6),
          selectInput(ns("channel"), "Channel", c("Email", "LinkedIn message", "Phone call notes", "Meeting request")),
          selectInput(ns("purpose"), "Purpose", c("First contact", "Invite to join a bid", "Ask for a letter of support", "Follow up", "Thank you"))),
        textInput(ns("points"), "Points to include", width = "100%"),
        actionButton(ns("draft"), "Draft with Claude", class = "btn-ghost", icon = icon("robot"))),
      card("Message",
        textInput(ns("subject"), "Subject", width = "100%"), textAreaInput(ns("body"), NULL, rows = 12, width = "100%"),
        div(class = "btn-row", actionButton(ns("send"), "Send by email", class = "btn-brand"), actionButton(ns("log"), "Save without sending", class = "btn-ghost")))),
    card("Messages", DTOutput(ns("list"))))
}

outreach_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    people <- reactive(latest_by(ctx$read("people"), "person_id"))
    observe({ p <- people(); updateSelectInput(session, "person", choices = c("Choose..." = "", choices_of(p$person_id, paste0(p$name, " (", p$organisation, ")"))), selected = isolate(input$person)) })
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    who <- reactive({ p <- people(); p[p$person_id == input$person, ][1, ] })
    observeEvent(input$draft, {
      team_only(ctx); req(nzchar(input$person)); w <- who(); o <- ctx$data$programmes(); o <- o[o$programme_id == input$opp, ]
      if (nrow(o) && identical(sens_of(o$sensitivity), "confidential")) return(showNotification("Confidential items are never sent to Claude.", type = "warning"))
      prompt <- paste0("Write a short ", input$channel, " (", input$purpose, ") from ", ctx$auth$name(), " to ", w$name, ", ", w$role_title, " at ", w$organisation, ".\n",
                       if (nrow(o)) paste0("It is about: ", o$programme_name, " (", o$funder, "). ", o$summary, "\n") else "",
                       if (nzchar(w$interests)) paste0("Their interests: ", w$interests, "\n") else "",
                       if (nzchar(input$points)) paste0("Include: ", input$points, "\n") else "",
                       "British English, warm and direct, under 150 words. First line: 'Subject: ...', then the message.")
      res <- tryCatch(claude_call(prompt, max_tokens = 700), error = function(e) { showNotification(safe_error_text(e), type = "error"); NULL }); req(res)
      sub <- sub("^Subject:\\s*", "", regmatches(res$text, regexpr("(?m)^Subject:.*$", res$text, perl = TRUE)))
      updateTextInput(session, "subject", value = if (length(sub)) sub else input$purpose)
      updateTextAreaInput(session, "body", value = trimws(sub("(?m)^Subject:.*$", "", res$text, perl = TRUE)))
    })
    save_msg <- function(status) {
      w <- who()
      store_append("messages", data.frame(message_id = new_id("msg"), email = w$email, programme_id = input$opp, channel = input$channel,
        purpose = paste(input$purpose, "-", status), content = paste0(input$subject, "\n\n", input$body), created_by = ctx$user(), created_at = now_ts(),
        stringsAsFactors = FALSE), user = ctx$user())
      o <- latest_by(ctx$read("organisations"), "org_id"); hit <- o[tolower(o$name) == tolower(w$organisation), ]
      if (nrow(hit)) { hit$last_contact_date <- today_chr(); hit$updated_at <- now_ts(); hit$updated_by <- ctx$user(); store_append("organisations", hit, user = ctx$user()) }
      ctx$bump()
    }
    observeEvent(input$send, {
      team_only(ctx); req(nzchar(input$person), nzchar(input$body)); w <- who()
      if (!nzchar(w$email)) return(showNotification("This person has no email.", type = "warning"))
      r <- tryCatch({ send_email(w$email, input$subject, input$body); TRUE }, error = function(e) { showNotification(safe_error_text(e), type = "error"); FALSE })
      if (r) { save_msg("sent"); showNotification("Sent and saved.", type = "message") }
    })
    observeEvent(input$log, { team_only(ctx); req(nzchar(input$person), nzchar(input$body)); save_msg("drafted"); showNotification("Saved.", type = "message") })
    output$list <- renderDT({
      m <- ctx$read("messages"); m <- m[order(m$created_at, decreasing = TRUE), , drop = FALSE]
      datatable(data.frame(To = m$email, About = ifelse(nzchar(m$programme_id), opp_name(m$programme_id, ctx$data$all_programmes()), ""),
                           Channel = m$channel, Purpose = m$purpose, When = substr(m$created_at, 1, 16)), rownames = FALSE, options = list(pageLength = 8, dom = "ftip"))
    })
  })
}
