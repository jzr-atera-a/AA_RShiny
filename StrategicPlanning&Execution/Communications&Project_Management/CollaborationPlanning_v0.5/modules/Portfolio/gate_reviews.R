# ---- module ----------------------------------------------
# id:           gate_reviews
# name:         Gate reviews
# icon:         door-open
# description:  Stage-gate requests waiting for an admin, with the checklist, and the history of decisions
# packages:     shiny, DT
# -----------------------------------------------------------

gate_reviews_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Moving an opportunity forward goes through a gate: a short checklist and an admin's approval. ",
         "The checklist for each stage is set in R/config.R (GATE_CRITERIA)."),
    card("Waiting for a decision", uiOutput(ns("pending"))),
    card("Gate checklists", uiOutput(ns("criteria"))),
    card("History", DTOutput(ns("history"))))
}

gate_reviews_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    reviews <- reactive({
      g <- ctx$read("gate_reviews")
      g <- g[g$programme_id %in% ctx$data$programmes()$programme_id, , drop = FALSE]
      g[order(g$requested_at, decreasing = TRUE), , drop = FALSE]
    })

    output$pending <- renderUI({
      g <- reviews(); g <- g[g$decision == "pending", , drop = FALSE]
      if (!nrow(g)) return(p(class = "muted", "Nothing waiting."))
      tagList(lapply(seq_len(nrow(g)), function(i) {
        r <- g[i, ]
        div(class = "gate-item",
          div(tags$b(opp_name(r$programme_id, ctx$data$all_programmes())), ": ", r$from_stage, " to ", r$to_stage,
              span(class = "small muted", " asked by ", r$requested_by, " on ", substr(r$requested_at, 1, 10))),
          if (nzchar(r$ticked)) div(class = "small", icon("circle-check"), " Done: ", r$ticked),
          if (nzchar(r$missing)) div(class = "small warn-text", icon("circle-exclamation"), " Not done: ", r$missing),
          if (ctx$is_admin()) div(class = "btn-row",
            textInput(ns(paste0("c_", r$review_id)), NULL, placeholder = "Comment (optional)", width = "320px"),
            actionButton(ns(paste0("a_", r$review_id)), "Approve", class = "btn-brand sm",
                         onclick = sprintf("Shiny.setInputValue('%s', {id: '%s', d: 'approved', n: Math.random()})", ns("act"), r$review_id)),
            actionButton(ns(paste0("r_", r$review_id)), "Send back", class = "btn-ghost sm",
                         onclick = sprintf("Shiny.setInputValue('%s', {id: '%s', d: 'rejected', n: Math.random()})", ns("act"), r$review_id))))
      }))
    })

    observeEvent(input$act, {
      req(ctx$is_admin())
      a <- input$act
      comment <- input[[paste0("c_", a$id)]] %||% ""
      res <- tryCatch({ apply_gate(a$id, a$d, ctx$user(), comment); TRUE }, error = function(e) { showNotification(safe_error_text(e), type = "error"); FALSE })
      if (res) showNotification(if (a$d == "approved") "Gate approved: stage moved." else "Sent back.", type = "message")
      ctx$bump()
    })

    output$criteria <- renderUI({
      tags$table(class = "qs-table", tags$thead(tags$tr(tags$th("Into stage"), tags$th("Checklist"))),
        tags$tbody(lapply(names(GATE_CRITERIA), function(s) tags$tr(tags$td(tags$b(s)), tags$td(paste(GATE_CRITERIA[[s]], collapse = "; "))))))
    })

    output$history <- renderDT({
      g <- reviews(); g <- g[g$decision != "pending", , drop = FALSE]
      d <- data.frame(Opportunity = opp_name(g$programme_id, ctx$data$all_programmes()), From = g$from_stage, To = g$to_stage,
                      Decision = g$decision, By = g$approver, Comment = g$comment, When = g$decided_at,
                      `Not done at the time` = g$missing, check.names = FALSE)
      datatable(d, rownames = FALSE, options = list(pageLength = 10, dom = "ftip", scrollX = TRUE))
    })
  })
}
