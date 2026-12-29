# ---- module ----------------------------------------------
# id:           eligibility_check
# name:         Eligibility check
# icon:         clipboard-check
# description:  Each condition of a programme marked met, unclear or not met, with evidence; Claude can suggest
# packages:     shiny
# -----------------------------------------------------------

eligibility_check_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Each condition is compared with the company profile (Admin > General settings). Claude can suggest a result; ",
         "a person confirms it. Any 'not met' stops the opportunity moving to 4 Decide or later."),
    card(NULL,
      selectInput(ns("opp"), "Programme", ""),
      uiOutput(ns("profile")),
      div(class = "btn-row", actionButton(ns("suggest"), "Ask Claude to suggest results", class = "btn-ghost", icon = icon("robot")))),
    uiOutput(ns("conds")))
}

eligibility_check_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    observe(update_opp_select(session, "opp", ctx$data$programmes(), types = "programme"))
    opp <- reactive({ p <- ctx$data$programmes(); r <- p[p$programme_id == input$opp, , drop = FALSE]; if (nrow(r)) r[1, ] else NULL })
    conds <- reactive({ o <- opp(); req(o); split_conditions(o$conditions) })
    saved <- reactive({ e <- latest_by(ctx$read("eligibility"), c("programme_id", "condition"), "checked_at"); e[e$programme_id == input$opp, , drop = FALSE] })
    suggestion <- reactiveVal(list())
    output$profile <- renderUI({
      prof <- ctx$settings()$company_profile
      if (!nzchar(prof)) note("warn", "No company profile yet. An admin can add one in Admin > General settings.")
      else p(class = "small muted", tags$b("Company profile: "), prof)
    })
    output$conds <- renderUI({
      cs <- conds(); o <- opp()
      if (!length(cs)) return(card(NULL, p(class = "muted", "This programme has no conditions recorded. Add them in Portfolio > Opportunities or Programmes.")))
      sv <- isolate(saved()); sg <- suggestion()
      card(paste("Conditions:", o$programme_name), elig_badge(eligibility_status(o$programme_id)),
        lapply(seq_along(cs), function(i) {
          prev <- sv[sv$condition == cs[i], , drop = FALSE]; s <- sg[[cs[i]]]
          sel <- if (!is.null(s)) s$result else if (nrow(prev)) prev$result[1] else "unclear"
          ev <- if (!is.null(s)) s$evidence else if (nrow(prev)) prev$evidence[1] else ""
          div(class = "gate-item",
            p(tags$b(i, ". "), cs[i]),
            layout_columns(col_widths = c(3, 9),
              radioButtons(ns(paste0("r_", i)), NULL, c("Met" = "met", "Unclear" = "unclear", "Not met" = "not met"), selected = sel, inline = TRUE),
              textInput(ns(paste0("e_", i)), NULL, ev, width = "100%", placeholder = "Evidence or reason")))
        }),
        actionButton(ns("save"), "Save results", class = "btn-brand"))
    })
    observeEvent(input$suggest, {
      team_only(ctx); o <- opp(); req(o)
      if (identical(sens_of(o$sensitivity), "confidential")) return(showNotification("Confidential items are never sent to Claude.", type = "warning"))
      cs <- conds(); req(length(cs))
      prompt <- paste0("Applicant profile: ", ctx$settings()$company_profile, "\n\nFor each eligibility condition below, say whether the applicant ",
                       "meets it: met, unclear or not met, and give one short line of evidence from the profile. ",
                       "Reply with one line per condition, exactly: <number> | <met/unclear/not met> | <evidence>\n\n",
                       paste0(seq_along(cs), ". ", cs, collapse = "\n"))
      res <- tryCatch(withProgress(message = "Asking Claude...", claude_call(prompt, max_tokens = 1500)), error = function(e) { showNotification(safe_error_text(e), type = "error"); NULL })
      req(res)
      out <- list()
      for (ln in strsplit(res$text, "\n")[[1]]) {
        pr <- trimws(strsplit(ln, "|", fixed = TRUE)[[1]])
        k <- suppressWarnings(as.integer(gsub("\\D", "", pr[1])))
        if (length(pr) >= 3 && !is.na(k) && k <= length(cs) && tolower(pr[2]) %in% c("met", "unclear", "not met"))
          out[[cs[k]]] <- list(result = tolower(pr[2]), evidence = paste("Claude:", pr[3]))
      }
      suggestion(out); showNotification(sprintf("Claude suggested %d result(s). Check them, then save.", length(out)), type = "message")
    })
    observeEvent(input$save, {
      team_only(ctx); cs <- conds(); req(length(cs))
      df <- data.frame(programme_id = input$opp, condition = cs,
                       result = vapply(seq_along(cs), function(i) input[[paste0("r_", i)]] %||% "unclear", ""),
                       evidence = vapply(seq_along(cs), function(i) input[[paste0("e_", i)]] %||% "", ""),
                       checked_by = ctx$user(), checked_at = now_ts(), stringsAsFactors = FALSE)
      store_append("eligibility", df, user = ctx$user()); suggestion(list()); ctx$bump()
      st <- eligibility_status(input$opp)
      showNotification(paste("Saved. Status:", st), type = if (st == "ineligible") "warning" else "message")
    })
  })
}
