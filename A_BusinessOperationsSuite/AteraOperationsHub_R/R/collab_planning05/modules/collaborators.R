# ---- module ----------------------------------------------
# id:           collaborators
# name:         Collaborators
# icon:         address-book
# description:  People you work with or might: paste a signature or CV and Claude fills the fields; invite to sign in
# packages:     shiny, DT
# -----------------------------------------------------------

collaborators_ui <- function(id) {
  ns <- NS(id)
  tagList(
    layout_columns(col_widths = c(5, 7),
      card("Add a person",
        textAreaInput(ns("paste"), "Paste an email signature, CV or profile text (optional)", rows = 4, width = "100%"),
        actionButton(ns("extract"), "Fill the fields with Claude", class = "btn-ghost sm", icon = icon("robot")),
        hr(),
        layout_columns(col_widths = c(6, 6), textInput(ns("name"), "Name"), textInput(ns("email"), "Email")),
        layout_columns(col_widths = c(6, 6), textInput(ns("org"), "Organisation"), textInput(ns("title"), "Role")),
        layout_columns(col_widths = c(6, 6), selectInput(ns("type"), "Type", c("Contact" = "contact", "Partner" = "partner", "Team" = "team")),
                       textInput(ns("phone"), "Phone")),
        textInput(ns("interests"), "Interests (separate with ;)", width = "100%"),
        textAreaInput(ns("past"), "Past projects", rows = 2, width = "100%"),
        textInput(ns("linkedin"), "LinkedIn", width = "100%"),
        actionButton(ns("save"), "Save person", class = "btn-brand")),
      card("People", DTOutput(ns("list")), uiOutput(ns("invite")))))
}

collaborators_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    people <- reactive({ p <- latest_by(ctx$read("people"), "person_id"); p[order(p$name), , drop = FALSE] })
    output$list <- renderDT({
      p <- people(); u <- get_users()
      datatable(data.frame(Name = p$name, Organisation = p$organisation, Role = p$role_title, Type = p$type, Interests = p$interests,
                           `Can sign in` = ifelse(tolower(p$email) %in% u$email, "yes", ""), check.names = FALSE),
                rownames = FALSE, selection = "single", options = list(pageLength = 12, dom = "ftip", scrollX = TRUE))
    })
    observeEvent(input$extract, {
      team_only(ctx); req(nzchar(input$paste))
      prompt <- paste0("From the text below, extract one person's details. Reply with exactly these lines, blank if unknown:\n",
                       "name: \nemail: \norganisation: \nrole: \nphone: \nlinkedin: \ninterests: (separated by ;)\npast_projects: \n\nText:\n", input$paste)
      res <- tryCatch(claude_call(prompt, max_tokens = 600), error = function(e) { showNotification(safe_error_text(e), type = "error"); NULL }); req(res)
      get <- function(k) { m <- regmatches(res$text, regexec(paste0("(?im)^", k, ":\\s*(.*)$"), res$text, perl = TRUE))[[1]]; if (length(m) == 2) trimws(m[2]) else "" }
      updateTextInput(session, "name", value = get("name")); updateTextInput(session, "email", value = get("email"))
      updateTextInput(session, "org", value = get("organisation")); updateTextInput(session, "title", value = get("role"))
      updateTextInput(session, "phone", value = get("phone")); updateTextInput(session, "linkedin", value = get("linkedin"))
      updateTextInput(session, "interests", value = get("interests")); updateTextAreaInput(session, "past", value = get("past_projects"))
    })
    observeEvent(input$list_rows_selected, { r <- people()[input$list_rows_selected, ]
      updateTextInput(session, "name", value = r$name); updateTextInput(session, "email", value = r$email); updateTextInput(session, "org", value = r$organisation)
      updateTextInput(session, "title", value = r$role_title); updateSelectInput(session, "type", selected = r$type); updateTextInput(session, "phone", value = r$phone)
      updateTextInput(session, "interests", value = r$interests); updateTextAreaInput(session, "past", value = r$past_projects); updateTextInput(session, "linkedin", value = r$linkedin) })
    observeEvent(input$save, {
      team_only(ctx)
      if (blank(input$name)) return(showNotification("Add a name.", type = "warning"))
      p <- people(); em <- tolower(trimws(input$email))
      hit <- if (nzchar(em)) p$person_id[tolower(p$email) == em] else p$person_id[tolower(p$name) == tolower(trimws(input$name))]
      store_append("people", data.frame(person_id = if (length(hit)) hit[1] else new_id("per"), email = em, name = trimws(input$name),
        organisation = input$org, role_title = input$title, type = input$type, interests = input$interests, past_projects = input$past,
        phone = input$phone, linkedin = input$linkedin, notes = "", source = if (nzchar(input$paste)) "pasted text" else "typed",
        added_by = ctx$user(), added_at = now_ts(), updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("Saved.", type = "message")
    })
    output$invite <- renderUI({ req(ctx$is_admin()); i <- input$list_rows_selected; req(length(i))
      r <- people()[i, ]; req(nzchar(r$email))
      if (tolower(r$email) %in% get_users()$email) return(p(class = "small muted", r$email, " can already sign in."))
      div(class = "btn-row", actionButton(ns("inv"), paste("Let", r$name, "sign in as a partner"), class = "btn-ghost")) })
    observeEvent(input$inv, {
      req(ctx$is_admin()); r <- people()[input$list_rows_selected, ]
      store_append("allowed_emails", conform(data.frame(email = tolower(r$email), role = "partner", name = r$name, organisation = r$organisation,
        interests = r$interests, active = "TRUE", added_by = ctx$user(), added_date = today_chr(),
        notes = paste("partner access until", format(Sys.Date() + num0(ctx$settings()$partner_access_days))),   # 1.4.83: allowed_emails has no expiry column in 0.8.0
        expires_on = format(Sys.Date() + num0(ctx$settings()$partner_access_days)), reviewed_at = now_ts(), reviewed_by = ctx$user()), "allowed_emails"), user = ctx$user())
      ctx$bump(); showNotification("Added to the approved list as a partner. Give them access to opportunities in Partners > Partner access.", type = "message", duration = 8)
    })
  })
}
