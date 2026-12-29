# ---- module ----------------------------------------------
# id:           consortium
# name:         Consortium
# icon:         people-group
# description:  Who is in each bid, their role, status, budget share and documents still owed
# packages:     shiny, DT
# -----------------------------------------------------------

consortium_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL, selectInput(ns("opp"), "Opportunity", ""), uiOutput(ns("check")), DTOutput(ns("members"))),
    card("Add or update a member",
      layout_columns(col_widths = c(4, 3, 3, 2),
        selectInput(ns("email"), "Person", ""), selectInput(ns("role"), "Role", c("Lead" = "lead", "Partner" = "partner", "Subcontractor" = "subcontractor")),
        selectInput(ns("status"), "Status", c("Asked" = "asked", "Interested" = "interested", "Committed" = "committed", "Declined" = "declined")),
        numericInput(ns("share"), "Budget %", NA, min = 0, max = 100)),
      textInput(ns("owed"), "Documents owed", width = "100%", placeholder = "e.g. letter of support; finance form"),
      p(class = "small muted", "A partner marked Committed who can sign in is given access to this opportunity automatically."),
      actionButton(ns("save"), "Save", class = "btn-brand")))
}

consortium_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    observe({ p <- latest_by(ctx$read("people"), "person_id"); p <- p[nzchar(p$email), , drop = FALSE]
      updateSelectInput(session, "email", choices = c("Choose..." = "", choices_of(tolower(p$email), paste0(p$name, " (", p$organisation, ")"))), selected = isolate(input$email)) })
    mem <- reactive({ c <- latest_by(ctx$read("consortium"), c("programme_id", "email")); c[c$programme_id == input$opp, , drop = FALSE] })
    output$members <- renderDT({
      c <- mem(); p <- latest_by(ctx$read("people"), "person_id")
      datatable(data.frame(Person = ifelse(is.na(p$name[match(tolower(c$email), tolower(p$email))]), c$email, p$name[match(tolower(c$email), tolower(p$email))]), Email = c$email,
                           Organisation = p$organisation[match(tolower(c$email), tolower(p$email))], Role = c$role, Status = c$status,
                           `Budget %` = c$budget_share_pct, Owed = c$documents_owed, check.names = FALSE),
                rownames = FALSE, selection = "single", options = list(dom = "tip"))
    })
    observeEvent(input$members_rows_selected, { r <- mem()[input$members_rows_selected, ]
      updateSelectInput(session, "email", selected = r$email); updateSelectInput(session, "role", selected = r$role)
      updateSelectInput(session, "status", selected = r$status); updateNumericInput(session, "share", value = suppressWarnings(as.numeric(r$budget_share_pct)))
      updateTextInput(session, "owed", value = r$documents_owed) })
    output$check <- renderUI({
      c <- mem(); c <- c[c$status != "declined", , drop = FALSE]; req(nrow(c))
      tot <- sum(num0(c$budget_share_pct)); leads <- sum(c$role == "lead")
      tagList(
        if (any(nzchar(c$budget_share_pct)) && abs(tot - 100) > 0.5) note("warn", sprintf("Budget shares add up to %s%%, not 100%%.", tot)),
        if (leads != 1) note("warn", sprintf("A bid needs exactly one lead (now %d).", leads)),
        if (any(nzchar(trimws(c$documents_owed)))) note("info", "Documents still owed: ", paste(c$email[nzchar(trimws(c$documents_owed))], collapse = ", ")))
    })
    observeEvent(input$save, {
      team_only(ctx); req(nzchar(input$opp), nzchar(input$email))
      store_append("consortium", data.frame(programme_id = input$opp, email = input$email, role = input$role, status = input$status,
        budget_share_pct = if (is.na(input$share %||% NA)) "" else as.character(input$share), documents_owed = input$owed %||% "",
        updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      # committed partners who can sign in get access to this opportunity
      u <- user_record(input$email)
      if (identical(input$status, "committed") && !is.null(u) && identical(u$role, "partner") &&
          !input$opp %in% active_access()$programme_id[tolower(active_access()$email) == input$email]) {
        o <- ctx$data$all_programmes(); if (identical(sens_of(o$sensitivity[o$programme_id == input$opp]), "internal"))
          update_opp(input$opp, list(sensitivity = "shared"), ctx$user(), "shared with consortium")
        store_append("access", data.frame(access_id = new_id("acc"), programme_id = input$opp, email = input$email, level = "contribute",
          granted_by = ctx$user(), granted_at = now_ts(), expires_on = format(Sys.Date() + num0(ctx$settings()$partner_access_days)), status = "active",
          reviewed_at = now_ts(), reviewed_by = ctx$user(), note = "committed to consortium", stringsAsFactors = FALSE), user = ctx$user())
        showNotification("Partner given access to this opportunity.", type = "message")
      }
      ctx$bump(); showNotification("Saved.", type = "message")
    })
  })
}
