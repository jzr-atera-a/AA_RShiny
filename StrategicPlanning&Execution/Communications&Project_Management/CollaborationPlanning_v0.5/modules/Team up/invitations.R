# ---- module ----------------------------------------------
# id:           invitations
# name:         Invitations
# icon:         share-from-square
# description:  A public page for each call that people can open without an account; review replies and bring partners in with one click
# packages:     shiny, DT
# -----------------------------------------------------------

invitations_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("setup_note")),
    uiOutput(ns("editor")),
    card("Invitations", DTOutput(ns("list")), uiOutput(ns("inv_actions"))),
    card("Replies", checkboxInput(ns("new_only"), "Only replies not yet reviewed", TRUE), DTOutput(ns("replies")), uiOutput(ns("reply_box"))))
}

invitations_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    invs <- reactive({ i <- latest_by(ctx$read("invitations"), "invite_id"); i[i$programme_id %in% ctx$data$programmes()$programme_id, , drop = FALSE] })
    resp <- reactive({ r <- latest_by(ctx$read("invite_responses"), "response_id", "created_at"); r[r$invite_id %in% invs()$invite_id, , drop = FALSE] })
    views <- reactive({ v <- ctx$read("view_log"); v <- v[v$entity == "invitation", , drop = FALSE]; table(v$entity_id) })
    editing <- reactiveVal(NULL)

    output$setup_note <- renderUI({
      tagList(
        if (!nzchar(cfg$app_url)) note("warn", "Set CP_APP_URL (shinyapps.io > Settings > Variables) to the app's address, e.g. ",
          tags$code("https://you.shinyapps.io/CollaborationPlanning"), ". Without it the links below are only the end part, and emails have no sign-in links."),
        if (!ctx$admin_ok()) note("info", "Admins create invitations and bring people in (unlock Admin with the code)."))
    })
    output$editor <- renderUI({
      req(ctx$admin_ok())
      p <- isolate(ctx$data$programmes()); p <- p[sens_of(p$sensitivity) != "confidential" & !p$stage %in% c("Learn"), , drop = FALSE]
      e <- editing()
      v <- function(k, d = "") if (is.null(e)) d else e[[k]]
      card(if (is.null(e)) "New invitation" else paste("Edit:", e$headline),
        layout_columns(col_widths = c(6, 6),
          selectInput(ns("opp"), "Opportunity (Confidential ones cannot be used)", choices_of(p$programme_id, p$programme_name), selected = v("programme_id")),
          textInput(ns("headline"), "Headline", v("headline"), width = "100%", placeholder = "e.g. Partner wanted: depot data for an AI grid pilot")),
        textAreaInput(ns("pitch"), "The opportunity, in plain words", v("pitch"), rows = 4, width = "100%"),
        layout_columns(col_widths = c(4, 2, 3, 3),
          textInput(ns("role"), "Role offered", v("role_offered"), placeholder = "e.g. Partner: field trials"),
          numericInput(ns("share"), "Budget share %", num0(v("budget_share_pct", "0")), min = 0, max = 100),
          numericInput(ns("grant"), "Grant to them (GBP, estimate)", num0(v("grant_estimate_gbp", "0")), min = 0),
          textInput(ns("time"), "Time it needs", v("time_commitment"), placeholder = "e.g. 2 days a month for 12 months")),
        layout_columns(col_widths = c(6, 6),
          textAreaInput(ns("bring"), "What we bring", v("what_we_bring"), rows = 3, width = "100%"),
          textAreaInput(ns("need"), "What we are looking for", v("what_we_need"), rows = 3, width = "100%")),
        layout_columns(col_widths = c(4, 4, 4),
          checkboxInput(ns("show"), "Show the funder, programme name, amounts and deadline", if (is.null(e)) TRUE else is_true(e$show_programme)),
          dateInput(ns("expires"), "Closes on", value = if (is.null(e) || !nzchar(e$expires_on)) NA else as.Date(e$expires_on)),
          div(class = "btn-row align-bottom",
            actionButton(ns("calc"), "Work out the grant", class = "btn-ghost sm"),
            actionButton(ns("draft"), "Draft the pitch with Claude", class = "btn-ghost sm"))),
        div(class = "btn-row", actionButton(ns("save"), if (is.null(e)) "Create invitation" else "Save changes", class = "btn-brand"),
            if (!is.null(e)) actionButton(ns("cancel_edit"), "Cancel", class = "btn-ghost")))
    })
    observeEvent(input$calc, {
      req(ctx$admin_ok(), nzchar(input$opp %||% ""))
      n <- deal_numbers(input$opp, input$share, ctx$data$all_programmes(), ctx$read("budget"))
      updateNumericInput(session, "grant", value = n$grant)
      showNotification(sprintf("Budget %s x %s%% share = cost %s; at %s%% funding, grant %s.", money(n$total), num0(input$share), money(n$cost), n$rate, money(n$grant)), type = "message", duration = 8)
    })
    observeEvent(input$draft, {
      req(ctx$admin_ok(), nzchar(input$opp %||% ""))
      o <- claude_safe(ctx$data$programmes()); o <- o[o$programme_id == input$opp, , drop = FALSE]
      if (!nrow(o)) return(showNotification("Confidential items are not sent to Claude.", type = "warning"))
      r <- tryCatch(withProgress(message = "Claude is drafting...", claude_call(paste0(
        "Write a short, warm, plain-English invitation (120 to 170 words, no headings, no hype, British spelling) asking an organisation ",
        "to join us as '", input$role, "' on a bid for this funding call. Say what the project would do, why their part matters, ",
        "and what they would get. Do not invent facts or numbers.\n\nCall: ", o$programme_name, " (", o$funder, ")\nSummary: ", o$summary,
        "\nThemes: ", o$themes, "\nAbout us: ", ctx$settings()$company_profile, "\nWhat we need: ", input$need), max_tokens = 600)),
        error = function(e) { showNotification(safe_error_text(e), type = "error"); NULL })
      req(r); updateTextAreaInput(session, "pitch", value = trimws(r$text))
    })
    observeEvent(input$cancel_edit, editing(NULL))
    observeEvent(input$save, {
      req(ctx$admin_ok(), nzchar(input$opp %||% ""))
      if (!nzchar(trimws(input$headline)) || !nzchar(trimws(input$pitch))) return(showNotification("A headline and the pitch are needed.", type = "warning"))
      e <- editing()
      row <- data.frame(invite_id = if (is.null(e)) new_id("inv") else e$invite_id, programme_id = input$opp,
        code = if (is.null(e)) make_token(10) else e$code, headline = trimws(input$headline), pitch = trimws(input$pitch),
        role_offered = trimws(input$role), budget_share_pct = as.character(num0(input$share)), grant_estimate_gbp = as.character(num0(input$grant)),
        time_commitment = trimws(input$time), what_we_bring = trimws(input$bring), what_we_need = trimws(input$need),
        show_programme = if (isTRUE(input$show)) "TRUE" else "FALSE",
        expires_on = if (length(input$expires) && !is.na(input$expires)) format(input$expires) else "",
        status = if (is.null(e)) "open" else e$status, created_by = if (is.null(e)) ctx$user() else e$created_by,
        created_at = if (is.null(e)) now_ts() else e$created_at, updated_at = now_ts(), stringsAsFactors = FALSE)
      store_append("invitations", row, user = ctx$user()); editing(NULL); ctx$bump()
      showNotification("Saved. Copy the link from the list below and send or post it.", type = "message", duration = 8)
    })

    output$list <- renderDT({
      i <- invs(); r <- resp(); vw <- views()
      if (!nrow(i)) return(datatable(data.frame(Invitations = character(0)), rownames = FALSE, options = list(dom = "t", language = list(emptyTable = "No invitations yet."))))
      datatable(data.frame(Headline = i$headline, Opportunity = opp_name(i$programme_id, ctx$data$programmes()), Status = i$status,
        Closes = i$expires_on, Views = { x <- as.integer(vw[i$invite_id]); x[is.na(x)] <- 0L; x },
        Replies = vapply(i$invite_id, function(x) sum(r$invite_id == x), 0L),
        Link = sprintf('<input class="copy-link" readonly value="%s" onclick="this.select()">', htmltools::htmlEscape(invite_url(i$code))),
        check.names = FALSE), escape = FALSE, rownames = FALSE, selection = "single", options = list(pageLength = 5, dom = "tp", scrollX = TRUE))
    })
    picked_inv <- reactive({ k <- input$list_rows_selected; i <- invs(); if (length(k) && k <= nrow(i)) i[k, ] else NULL })
    output$inv_actions <- renderUI({
      req(ctx$admin_ok()); i <- picked_inv(); req(i)
      div(class = "btn-row", actionButton(ns("edit"), "Edit", class = "btn-ghost sm"),
          actionButton(ns("toggle"), if (i$status == "open") "Close it" else "Open it again", class = "btn-ghost sm"),
          tags$a(class = "btn btn-ghost sm", href = invite_url(i$code), target = "_blank", rel = "noopener", "Preview the page"))
    })
    observeEvent(input$edit, { req(ctx$admin_ok()); editing(picked_inv()) })
    observeEvent(input$toggle, { req(ctx$admin_ok()); i <- picked_inv(); req(i)
      i$status <- if (i$status == "open") "closed" else "open"; i$updated_at <- now_ts(); store_append("invitations", i, user = ctx$user()); ctx$bump() })

    shown_resp <- reactive({ r <- resp(); if (isTRUE(input$new_only)) r <- r[r$status == "new", , drop = FALSE]; r[order(r$created_at, decreasing = TRUE), , drop = FALSE] })
    output$replies <- renderDT({
      r <- shown_resp(); i <- invs()
      if (!nrow(r)) return(datatable(data.frame(Replies = character(0)), rownames = FALSE, options = list(dom = "t", language = list(emptyTable = "No replies to review."))))
      datatable(data.frame(When = substr(r$created_at, 1, 16), Name = r$name, Organisation = r$organisation, Type = r$org_type, Email = r$email,
        Invitation = i$headline[match(r$invite_id, i$invite_id)], `What they could bring` = substr(r$skills, 1, 140), Status = r$status, check.names = FALSE),
        rownames = FALSE, selection = "single", options = list(pageLength = 8, dom = "tip", scrollX = TRUE))
    })
    picked_resp <- reactive({ k <- input$replies_rows_selected; r <- shown_resp(); if (length(k) && k <= nrow(r)) r[k, ] else NULL })
    output$reply_box <- renderUI({
      r <- picked_resp(); req(r); i <- invs(); i <- i[i$invite_id == r$invite_id, ]
      tagList(hr(), h4(r$name, span(class = "muted", paste0(" - ", r$organisation, ", ", r$country))),
        p(tags$b("Could bring: "), r$skills), if (nzchar(r$message)) p(tags$b("Message: "), r$message),
        p(class = "small muted", "Consent given ", substr(r$created_at, 1, 10), " (privacy notice version ", r$consent_version, ")."),
        if (ctx$admin_ok() && r$status == "new") tagList(
          layout_columns(col_widths = c(4, 4, 4),
            textInput(ns("a_role"), "Role", i$role_offered), numericInput(ns("a_share"), "Budget share %", num0(i$budget_share_pct)),
            textInput(ns("a_time"), "Time it needs", i$time_commitment)),
          checkboxInput(ns("a_deal"), "Offer them a deal now (they can accept it in the app)", TRUE),
          checkboxInput(ns("a_email"), "Email them a welcome with a sign-in link", TRUE),
          div(class = "btn-row", actionButton(ns("approve"), "Bring them in", class = "btn-brand", icon = icon("handshake")),
              actionButton(ns("decline"), "Not this time", class = "btn-ghost"),
              checkboxInput(ns("d_email"), "Send a polite no", TRUE))))
    })
    observeEvent(input$approve, {
      req(ctx$admin_ok()); r <- picked_resp(); req(r, r$status == "new")
      i <- invs(); i <- i[i$invite_id == r$invite_id, ]; opps <- ctx$data$all_programmes(); o <- opps[opps$programme_id == r$programme_id, ]
      res <- tryCatch({
        add_partner_user(r$email, r$name, r$organisation, r$skills, ctx$user())
        grant_partner_access(r$programme_id, r$email, ctx$user(), paste("joined from invitation", i$headline))
        add_contact(r$email, r$name, r$organisation, r$skills, r$message, ctx$user())
        store_append("consortium", data.frame(programme_id = r$programme_id, email = r$email, role = "partner", status = "interested",
          budget_share_pct = as.character(num0(input$a_share)), documents_owed = "", updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
        if (isTRUE(input$a_deal)) {
          n <- deal_numbers(r$programme_id, input$a_share, opps, ctx$read("budget"))
          store_append("deals", data.frame(deal_id = new_id("deal"), programme_id = r$programme_id, email = r$email, organisation = r$organisation,
            role = input$a_role, budget_share_pct = as.character(num0(input$a_share)), partner_cost_gbp = as.character(n$cost),
            funding_rate_pct = as.character(n$rate), grant_gbp = as.character(if (num0(i$grant_estimate_gbp)) num0(i$grant_estimate_gbp) else n$grant),
            time_commitment = input$a_time, obligations = i$what_we_need, ip_summary = "", payment_terms = DEFAULT_PAYMENT_TERMS, status = "offered",
            offered_by = ctx$user(), offered_at = now_ts(), responded_at = "", response_note = "", updated_by = ctx$user(), updated_at = now_ts(),
            stringsAsFactors = FALSE), user = ctx$user())
        }
        r$status <- "approved"; r$reviewed_by <- ctx$user(); r$reviewed_at <- now_ts(); store_append("invite_responses", r, user = ctx$user())
        sent <- ""
        if (isTRUE(input$a_email)) sent <- tryCatch({
          send_email(r$email, paste0("Welcome: ", i$headline),
            paste0("Hello ", r$name, ",\n\nThank you for your interest. We would like you to join us on ", if (is_true(i$show_programme)) o$programme_name else "this bid",
                   " as ", input$a_role, ".\n\n", if (isTRUE(input$a_deal)) "Your proposed deal (role, budget share, grant and what we ask of you) is waiting for you to look at and accept.\n\n" else "",
                   link_line(r$email, if (isTRUE(input$a_deal)) "partners/my_deal" else "home", ctx$user()), "\n\n", ctx$settings()$org_name, "\n"))
          " Welcome email sent." }, error = function(e) paste(" Welcome email not sent:", safe_error_text(e)))
        paste0(r$name, " can now sign in and see this opportunity.", sent)
      }, error = function(e) e)
      if (inherits(res, "error")) return(showNotification(safe_error_text(res), type = "error", duration = 10))
      ctx$bump(); showNotification(res, type = "message", duration = 10)
    })
    observeEvent(input$decline, {
      req(ctx$admin_ok()); r <- picked_resp(); req(r)
      r$status <- "declined"; r$reviewed_by <- ctx$user(); r$reviewed_at <- now_ts(); store_append("invite_responses", r, user = ctx$user())
      if (isTRUE(input$d_email)) tryCatch(send_email(r$email, "Thank you for your interest",
        paste0("Hello ", r$name, ",\n\nThank you for replying. This time we are going ahead with partners whose work fits this call more closely, ",
               "but we would be glad to keep in touch about future calls.\n\n", ctx$settings()$org_name, "\n")), error = function(e) showNotification(safe_error_text(e), type = "warning"))
      ctx$bump()
    })
  })
}
