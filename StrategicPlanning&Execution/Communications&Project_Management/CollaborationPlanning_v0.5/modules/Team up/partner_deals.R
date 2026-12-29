# ---- module ----------------------------------------------
# id:           partner_deals
# name:         Partner deals
# icon:         file-signature
# description:  What each partner gets and is asked to do: role, budget share, grant, time, IP and payment; offered by an admin, accepted by the partner
# packages:     shiny, DT
# -----------------------------------------------------------

partner_deals_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL, selectInput(ns("opp"), "Opportunity", character(0))),
    card("Deals for this opportunity", DTOutput(ns("list")), uiOutput(ns("sum_note"))),
    uiOutput(ns("editor")))
}

partner_deals_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    deals <- reactive({ d <- deals_latest(ctx$read("deals")); d[d$programme_id == (input$opp %||% ""), , drop = FALSE] })
    sel <- reactiveVal(NULL)
    output$list <- renderDT({
      d <- deals()
      datatable(data.frame(Partner = d$email, Organisation = d$organisation, Role = d$role, `Share %` = d$budget_share_pct,
        `Their cost` = vapply(d$partner_cost_gbp, money, ""), `Grant to them` = vapply(d$grant_gbp, money, ""),
        Status = names(DEAL_STATUS)[match(d$status, DEAL_STATUS)], `Their reply` = d$response_note, check.names = FALSE),
        rownames = FALSE, selection = "single", options = list(pageLength = 8, dom = "tp"))
    })
    observeEvent(input$list_rows_selected, { k <- input$list_rows_selected; d <- deals(); sel(if (length(k)) d[k, ] else NULL) }, ignoreNULL = FALSE)
    observeEvent(input$opp, sel(NULL))
    output$sum_note <- renderUI({
      d <- deals(); d <- d[!d$status %in% c("declined", "withdrawn"), , drop = FALSE]; if (!nrow(d)) return(NULL)
      tot <- sum(num0(d$budget_share_pct))
      if (tot > 100) note("bad", sprintf("Shares offered add up to %d%%: more than the whole budget.", tot))
      else note("info", sprintf("Shares offered to partners: %d%% (the rest is ours).", tot))
    })
    output$editor <- renderUI({
      req(nzchar(input$opp %||% ""))
      d <- sel(); v <- function(k, dflt = "") if (is.null(d)) dflt else d[[k]]
      cons <- latest_by(ctx$read("consortium"), c("programme_id", "email")); cons <- cons[cons$programme_id == input$opp & cons$status != "declined", ]
      people <- unique(c(cons$email, get_users()$email[get_users()$role == "partner"]))
      ag <- latest_by(ctx$read("agreements"), "agreement_id"); ag <- ag[ag$programme_id == input$opp, ]
      card(if (is.null(d)) "New deal" else paste("Deal with", d$email),
        layout_columns(col_widths = c(4, 4, 4),
          selectizeInput(ns("email"), "Partner email", choices_of(people, people), selected = v("email"), options = list(create = TRUE)),
          textInput(ns("org"), "Organisation", v("organisation")), textInput(ns("role"), "Role", v("role"), placeholder = "e.g. Partner: field trials")),
        layout_columns(col_widths = c(3, 3, 3, 3),
          numericInput(ns("share"), "Budget share %", num0(v("budget_share_pct", if (nrow(cons)) cons$budget_share_pct[match(v("email"), cons$email)] %||% "0" else "0"))),
          numericInput(ns("cost"), "Their cost (GBP)", num0(v("partner_cost_gbp", "0"))),
          numericInput(ns("rate"), "Funding rate %", num0(v("funding_rate_pct", "0"))),
          numericInput(ns("grant"), "Grant to them (GBP)", num0(v("grant_gbp", "0")))),
        actionButton(ns("calc"), "Work out cost and grant from the budget", class = "btn-ghost sm"),
        layout_columns(col_widths = c(4, 8),
          textInput(ns("time"), "Time it needs", v("time_commitment")),
          textAreaInput(ns("oblig"), "What we ask of them (work, documents, meetings)", v("obligations"), rows = 2, width = "100%")),
        layout_columns(col_widths = c(6, 6),
          textAreaInput(ns("ip"), "IP in short", v("ip_summary", if (nrow(ag)) paste0("Collaboration agreement: ", ag$lambert_model[1], " (", ag$type[1], "). ", ag$notes[1]) else ""), rows = 3, width = "100%"),
          textAreaInput(ns("pay"), "When they get paid", v("payment_terms", DEFAULT_PAYMENT_TERMS), rows = 3, width = "100%")),
        div(class = "btn-row",
          actionButton(ns("save"), "Save as draft", class = "btn-ghost"),
          if (ctx$admin_ok()) actionButton(ns("offer"), "Offer it and email them", class = "btn-brand", icon = icon("paper-plane")),
          if (!is.null(d) && ctx$admin_ok()) actionButton(ns("withdraw"), "Withdraw", class = "btn-ghost"),
          if (!is.null(d)) actionButton(ns("new"), "New deal", class = "btn-ghost")),
        if (!ctx$admin_ok()) p(class = "small muted", "Only an admin can offer a deal."))
    })
    observeEvent(input$new, sel(NULL))
    observeEvent(input$calc, { req(nzchar(input$opp)); n <- deal_numbers(input$opp, input$share, ctx$data$all_programmes(), ctx$read("budget"))
      updateNumericInput(session, "cost", value = n$cost); updateNumericInput(session, "rate", value = n$rate); updateNumericInput(session, "grant", value = n$grant)
      if (!n$total) showNotification("No budget yet (5 Plan > Budget) and no maximum on the programme.", type = "warning") })
    row_now <- function(status) {
      d <- sel(); em <- tolower(trimws(input$email %||% ""))
      data.frame(deal_id = if (is.null(d)) new_id("deal") else d$deal_id, programme_id = input$opp, email = em, organisation = trimws(input$org),
        role = trimws(input$role), budget_share_pct = as.character(num0(input$share)), partner_cost_gbp = as.character(num0(input$cost)),
        funding_rate_pct = as.character(num0(input$rate)), grant_gbp = as.character(num0(input$grant)), time_commitment = trimws(input$time),
        obligations = trimws(input$oblig), ip_summary = trimws(input$ip), payment_terms = trimws(input$pay), status = status,
        offered_by = if (status == "offered") ctx$user() else (d$offered_by %||% ""), offered_at = if (status == "offered") now_ts() else (d$offered_at %||% ""),
        responded_at = "", response_note = "", updated_by = ctx$user(), updated_at = now_ts(), stringsAsFactors = FALSE)
    }
    valid <- function() {
      em <- tolower(trimws(input$email %||% ""))
      if (!grepl("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", em, perl = TRUE)) { showNotification("Give the partner's email.", type = "warning"); return(FALSE) }
      if (num0(input$share) < 0 || num0(input$share) > 100) { showNotification("Share must be 0 to 100%.", type = "warning"); return(FALSE) }
      TRUE
    }
    observeEvent(input$save, { team_only(ctx); req(valid()); r <- row_now("draft"); store_append("deals", r, ctx$user()); sel(r); ctx$bump()
      showNotification("Draft saved.", type = "message") })
    observeEvent(input$offer, {
      req(ctx$admin_ok(), valid()); r <- row_now("offered")
      o <- ctx$data$all_programmes(); o <- o[o$programme_id == r$programme_id, ]
      res <- tryCatch({ add_partner_user(r$email, "", r$organisation, "", ctx$user()); grant_partner_access(r$programme_id, r$email, ctx$user(), "deal offered"); TRUE },
                      error = function(e) { showNotification(safe_error_text(e), type = "error", duration = 10); FALSE })
      req(res)
      store_append("deals", r, ctx$user()); sel(r); ctx$bump()
      txt <- paste0("Hello,\n\nWe would like you to join us on ", o$programme_name, " (", o$funder, ") as ", r$role, ".\n\n",
        "What you would get:\n  Budget share: ", r$budget_share_pct, "%\n  Your eligible costs: ", money(r$partner_cost_gbp),
        "\n  Grant to you: ", money(r$grant_gbp), " (at ", r$funding_rate_pct, "%)\n\nWhat we ask: ", r$obligations, "\nTime: ", r$time_commitment,
        "\n\nIP: ", r$ip_summary, "\nPayment: ", r$payment_terms, "\n\nPlease accept, decline or ask a question in the app:\n",
        link_line(r$email, "partners/my_deal", ctx$user()), "\n\n", ctx$settings()$org_name, "\n")
      tryCatch({ send_email(r$email, paste("Your proposed deal:", o$programme_name), txt); showNotification("Offered and emailed.", type = "message") },
               error = function(e) showNotification(paste("Offered, but the email was not sent:", safe_error_text(e)), type = "warning", duration = 10))
    })
    observeEvent(input$withdraw, { req(ctx$admin_ok()); d <- sel(); req(d); d$status <- "withdrawn"; d$updated_by <- ctx$user(); d$updated_at <- now_ts()
      store_append("deals", d, ctx$user()); sel(NULL); ctx$bump() })
  })
}
