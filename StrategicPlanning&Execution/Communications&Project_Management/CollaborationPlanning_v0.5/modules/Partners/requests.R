# ---- module ----------------------------------------------
# id:           requests
# name:         Requests and challenges
# icon:         bullhorn
# description:  Post a need or a problem to the team or to chosen partners; collect and score their proposals
# packages:     shiny, DT
# -----------------------------------------------------------

requests_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("create")),
    card("Open requests", uiOutput(ns("list"))),
    uiOutput(ns("respond")),
    uiOutput(ns("review")))
}

requests_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    sel <- reactiveVal(NULL)
    reqs <- reactive({
      r <- ctx$read("requests"); me <- tolower(ctx$user())
      if (ctx$is_partner()) r <- r[vapply(r$audience, function(a) me %in% tolower(trimws(strsplit(a, "[,;]")[[1]])), TRUE), , drop = FALSE]
      r[order(r$created_at, decreasing = TRUE), , drop = FALSE]
    })

    output$create <- renderUI({
      req(!ctx$is_partner())
      card("Post a request or challenge",
        p(class = "small muted", "A request asks partners for something specific (a test site, a technology, a dataset). ",
          "A challenge states a problem and invites proposals. Write the problem, not the solution you expect."),
        layout_columns(col_widths = c(3, 9),
          selectInput(ns("kind"), "Kind", c("Request" = "request", "Challenge" = "challenge")),
          textInput(ns("title"), "Title", width = "100%")),
        textAreaInput(ns("need"), "The need or problem, and why it matters", rows = 3, width = "100%"),
        textInput(ns("criteria"), "How proposals will be judged", width = "100%"),
        layout_columns(col_widths = c(6, 3, 3),
          textInput(ns("audience"), "Who sees it (emails, comma-separated, or 'team')", "team"),
          textInput(ns("deadline"), "Deadline (YYYY-MM-DD)"),
          selectInput(ns("opp"), "For opportunity (optional)", "")),
        actionButton(ns("post"), "Post", class = "btn-brand"))
    })
    observe(update_opp_select(session, "opp", ctx$data$programmes()))

    output$list <- renderUI({
      r <- reqs(); r <- r[r$status == "open", , drop = FALSE]
      if (!nrow(r)) return(p(class = "muted", "No open requests."))
      resp <- ctx$read("responses")
      tagList(lapply(seq_len(nrow(r)), function(i) {
        x <- r[i, ]
        div(class = "gate-item",
          div(span(class = "pill pill-example", x$kind), " ", tags$b(x$title),
              span(class = "small muted", " closes ", if (nzchar(x$deadline)) x$deadline else "no date", ", ",
                   sum(resp$request_id == x$request_id), " proposal(s)")),
          p(x$need), if (nzchar(x$criteria)) p(class = "small", tags$b("Judged on: "), x$criteria),
          actionLink(ns(paste0("open_", x$request_id)), "Open",
                     onclick = sprintf("Shiny.setInputValue('%s', '%s', {priority: 'event'})", ns("open"), x$request_id)))
      }))
    })
    observeEvent(input$open, sel(input$open))

    output$respond <- renderUI({
      rid <- sel(); req(rid); r <- reqs(); x <- r[r$request_id == rid, ]; req(nrow(x))
      mine <- ctx$read("responses"); mine <- mine[mine$request_id == rid & tolower(mine$email) == tolower(ctx$user()), ]
      card(paste("Your proposal:", x$title),
        textAreaInput(ns("proposal"), NULL, if (nrow(mine)) mine$proposal[nrow(mine)] else "", rows = 4, width = "100%"),
        actionButton(ns("send"), if (nrow(mine)) "Update proposal" else "Send proposal", class = "btn-brand"))
    })
    observeEvent(input$send, {
      rid <- sel(); req(rid, nzchar(trimws(input$proposal %||% "")))
      req(rid %in% reqs()$request_id)   # partners can only answer requests addressed to them
      store_append("responses", data.frame(response_id = new_id("resp"), request_id = rid, email = ctx$user(), proposal = input$proposal,
        score = "", reviewer_note = "", created_at = now_ts(), updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      notify_event("request", sprintf("New proposal from %s on '%s'", ctx$user(), reqs()$title[reqs()$request_id == rid][1]))
      ctx$bump(); showNotification("Proposal sent.", type = "message")
    })

    output$review <- renderUI({
      req(!ctx$is_partner()); rid <- sel(); req(rid)
      resp <- latest_by(ctx$read("responses"), c("request_id", "email")); resp <- resp[resp$request_id == rid, , drop = FALSE]
      card("Proposals received",
        if (!nrow(resp)) p(class = "muted", "None yet.") else tagList(lapply(seq_len(nrow(resp)), function(i) {
          x <- resp[i, ]
          div(class = "gate-item", div(tags$b(x$email), span(class = "small muted", " ", substr(x$updated_at, 1, 10))), p(x$proposal),
              div(class = "btn-row",
                numericInput(ns(paste0("s_", x$response_id)), "Score (1-5)", suppressWarnings(as.numeric(x$score)), min = 1, max = 5, width = "120px"),
                textInput(ns(paste0("n_", x$response_id)), "Note", x$reviewer_note, width = "300px"),
                actionButton(ns(paste0("b_", x$response_id)), "Save score", class = "btn-ghost sm",
                             onclick = sprintf("Shiny.setInputValue('%s', '%s', {priority: 'event'})", ns("score"), x$response_id))))
        })),
        hr(), actionButton(ns("close_req"), "Close this request", class = "btn-ghost"))
    })
    observeEvent(input$score, {
      team_only(ctx); id <- input$score
      r <- latest_by(ctx$read("responses"), c("request_id", "email")); x <- r[r$response_id == id, ]; req(nrow(x))
      x$score <- as.character(input[[paste0("s_", id)]] %||% ""); x$reviewer_note <- input[[paste0("n_", id)]] %||% ""; x$updated_at <- now_ts()
      store_append("responses", x, user = ctx$user()); ctx$bump(); showNotification("Score saved.", type = "message")
    })
    observeEvent(input$close_req, { team_only(ctx); update_row("requests", "request_id", sel(), list(status = "closed"), ctx$user(), "request closed"); sel(NULL); ctx$bump() })
    observeEvent(input$post, {
      team_only(ctx)
      if (blank(input$title) || blank(input$need)) return(showNotification("Give a title and describe the need.", type = "warning"))
      store_append("requests", data.frame(request_id = new_id("req"), kind = input$kind, title = input$title, need = input$need,
        criteria = input$criteria, audience = input$audience, deadline = input$deadline, status = "open", programme_id = input$opp,
        sensitivity = if (identical(trimws(input$audience), "team")) "internal" else "shared", created_by = ctx$user(), created_at = now_ts(),
        stringsAsFactors = FALSE), user = ctx$user())
      notify_event("request", sprintf("New %s posted: %s", input$kind, input$title))
      ctx$bump(); showNotification("Posted.", type = "message")
    })
  })
}
