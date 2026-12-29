# ---- module ----------------------------------------------
# id:           submit_checklist
# name:         Submit checklist
# icon:         list-check
# description:  Everything that must be true before submitting, checked from the app's own data; then mark submitted
# packages:     shiny
# -----------------------------------------------------------

submit_checklist_ui <- function(id) {
  ns <- NS(id)
  card(NULL, layout_columns(col_widths = c(6, 6), selectInput(ns("opp"), "Project", ""), selectInput(ns("set"), "Question set", "")),
       uiOutput(ns("checks")), uiOutput(ns("submit")))
}

submit_checklist_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    observe({ q <- ctx$data$question_sets(); ids <- unique(q$set_id); updateSelectInput(session, "set", choices = setNames(ids, q$set_name[match(ids, q$set_id)]), selected = isolate(input$set)) })
    checks <- reactive({
      req(nzchar(input$opp)); id <- input$opp; o <- ctx$data$programmes(); o <- o[o$programme_id == id, ][1, ]
      q <- ctx$data$question_sets(); q <- q[q$set_id == input$set, ]
      a <- latest_by(ctx$read("answers")[ctx$read("answers")$programme_id == id & ctx$read("answers")$set_id == input$set, , drop = FALSE], "question_no")
      words <- num0(a$words[match(q$question_no, a$question_no)]); lim <- num0(q$word_limit)
      c <- latest_by(ctx$read("consortium"), c("programme_id", "email")); c <- c[c$programme_id == id & c$status != "declined", ]
      b <- latest_by(ctx$read("budget"), "budget_id"); b <- b[b$programme_id == id & b$category != "deleted", ]
      grant <- sum(num0(b$amount_gbp) * num0(b$funded_pct) / 100)
      t <- latest_by(ctx$read("tasks"), "task_id"); t <- t[t$project_id == id, ]
      r <- latest_by(ctx$read("risks"), "risk_id"); r <- r[r$programme_id == id, ]
      el <- eligibility_status(id, ctx$read("eligibility"))
      days <- if (grepl("^\\d{4}-", o$closes_date)) as.numeric(as.Date(o$closes_date) - Sys.Date()) else NA
      list(
        list("Every question answered", nrow(q) > 0 && all(words > 0), sprintf("%d of %d answered", sum(words > 0), nrow(q))),
        list("Every answer within its word limit", all(lim == 0 | words <= lim), paste(q$question[lim > 0 & words > lim], collapse = "; ")),
        list("No [ADD: ...] gaps left in answers", !any(grepl("[ADD:", a$text, fixed = TRUE)), ""),
        list("Eligibility: every condition met", el == "eligible", if (nzchar(el)) el else "not checked"),
        list("Consortium has one lead and nobody still 'asked'", sum(c$role == "lead") == 1 && !any(c$status == "asked"), sprintf("%d member(s)", nrow(c))),
        list("No documents still owed by partners", !any(nzchar(trimws(c$documents_owed))), ""),
        { dr <- docs_latest(ctx$read("doc_requests")); dr <- dr[dr$programme_id == id, , drop = FALSE]; miss <- dr[!dr$status %in% DOC_DONE, , drop = FALSE]
          list("Every requested document uploaded", !nrow(miss), if (nrow(miss)) paste(miss$title, "from", miss$email, collapse = "; ") else sprintf("%d received", nrow(dr))) },
        list("Budget entered and within the programme maximum", nrow(b) > 0 && (num0(o$max_gbp) == 0 || grant <= num0(o$max_gbp)), sprintf("grant GBP %s", format(round(grant), big.mark = ","))),
        list("Work packages and risks recorded", nrow(t) > 0 && nrow(r) > 0, sprintf("%d tasks, %d risks", nrow(t), nrow(r))),
        list("Deadline not passed", is.na(days) || days >= 0, if (is.na(days)) "no exact date" else sprintf("%d day(s) left", days)))
    })
    output$checks <- renderUI({ ch <- checks()
      tags$ul(class = "checklist", lapply(ch, function(x) tags$li(class = if (isTRUE(x[[2]])) "done" else "", icon(if (isTRUE(x[[2]])) "circle-check" else "circle-xmark"), " ", x[[1]],
                                                            if (nzchar(x[[3]])) span(class = "small muted", " - ", x[[3]])))) })
    output$submit <- renderUI({ req(!ctx$is_partner()); ok <- all(vapply(checks(), function(x) isTRUE(x[[2]]), TRUE))
      tagList(if (!ok) p(class = "small muted", "You can still mark it submitted; the open items are recorded with it."),
              actionButton(ns("go"), "Mark as submitted", class = if (ok) "btn-brand" else "btn-ghost")) })
    observeEvent(input$go, { team_only(ctx); id <- input$opp
      open <- vapply(Filter(function(x) !isTRUE(x[[2]]), checks()), `[[`, "", 1)
      pr <- latest_by(store_read("projects", fresh = TRUE), "programme_id")
      if (id %in% pr$programme_id) update_row("projects", "programme_id", id, list(status = "submitted"), ctx$user(), "submitted")
      else store_append("projects", conform(data.frame(project_id = new_id("proj"), programme_id = id, title = opp_name(id), status = "submitted",
                                                       created_by = ctx$user(), created_at = now_ts(), updated_at = now_ts()), "projects"), user = ctx$user())
      log_change(ctx$user(), "submitted", opp_name(id), if (length(open)) paste("Open at submission:", paste(open, collapse = "; ")) else "all checks passed")
      notify_event("gate", sprintf("%s submitted by %s", opp_name(id), ctx$user())); ctx$bump()
      showNotification("Marked as submitted. Record the result in 8 Learn when it arrives.", type = "message") })
  })
}
