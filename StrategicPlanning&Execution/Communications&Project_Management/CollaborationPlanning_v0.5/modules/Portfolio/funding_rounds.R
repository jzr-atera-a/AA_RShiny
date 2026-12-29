# ---- module ----------------------------------------------
# id:           funding_rounds
# name:         Metered funding
# icon:         coins
# description:  Release time and money in small rounds, each asking for evidence before the next
# packages:     shiny, DT
# -----------------------------------------------------------

funding_rounds_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Metered funding: instead of one large budget, an opportunity gets a small round (money and days), ",
         "shows the evidence it promised, then asks for the next round. Anyone can ask; admins approve, release or stop."),
    layout_columns(col_widths = c(5, 7),
      card("Ask for a round",
        selectInput(ns("opp"), "Opportunity", ""),
        layout_columns(col_widths = c(6, 6),
          numericInput(ns("amount"), "Amount (GBP)", 2000, min = 0, step = 500),
          numericInput(ns("days"), "Team days", 10, min = 0, step = 1)),
        textAreaInput(ns("evidence"), "Evidence this round will produce", rows = 3, width = "100%",
                      placeholder = "e.g. 10 interviews with fleet operators; a learning card on willingness to pay"),
        textInput(ns("note"), "Note", width = "100%"),
        actionButton(ns("ask"), "Ask for this round", class = "btn-brand")),
      card("Rounds", uiOutput(ns("summary")), DTOutput(ns("rounds")),
        uiOutput(ns("decide")))))
}

funding_rounds_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    rounds <- reactive({
      f <- ctx$read("funding_rounds")
      f <- f[f$programme_id %in% ctx$data$programmes()$programme_id, , drop = FALSE]
      f[order(f$requested_at, decreasing = TRUE), , drop = FALSE]
    })

    output$summary <- renderUI({
      f <- rounds()
      tot <- function(s) format(sum(num0(f$amount_gbp[f$status == s])), big.mark = ",")
      div(class = "stat-row",
          div(class = "stat", div(class = "stat-n", tot("released")), div(class = "stat-l", "GBP released")),
          div(class = "stat", div(class = "stat-n", tot("approved")), div(class = "stat-l", "GBP approved, not released")),
          div(class = "stat", div(class = "stat-n", sum(f$status == "requested")), div(class = "stat-l", "rounds waiting")),
          div(class = "stat", div(class = "stat-n", sum(f$status == "stopped")), div(class = "stat-l", "stopped")))
    })

    output$rounds <- renderDT({
      f <- rounds()
      d <- data.frame(Opportunity = opp_name(f$programme_id, ctx$data$all_programmes()), Round = f$round_no,
                      `GBP` = f$amount_gbp, Days = f$days, Evidence = f$evidence_required, Status = f$status,
                      `Asked by` = f$requested_by, Decided = f$decided_at, check.names = FALSE)
      datatable(d, rownames = FALSE, selection = "single", options = list(pageLength = 8, dom = "tip", scrollX = TRUE))
    })

    observeEvent(input$ask, {
      team_only(ctx)
      if (blank(input$opp)) return(showNotification("Choose an opportunity.", type = "warning"))
      if (blank(input$evidence)) return(showNotification("Say what evidence this round will produce.", type = "warning"))
      f <- store_read("funding_rounds", fresh = TRUE)
      n <- sum(f$programme_id == input$opp) + 1
      store_append("funding_rounds", data.frame(round_id = new_id("round"), programme_id = input$opp, round_no = as.character(n),
        amount_gbp = as.character(input$amount %||% 0), days = as.character(input$days %||% 0),
        evidence_required = input$evidence, status = "requested", requested_by = ctx$user(), requested_at = now_ts(),
        decided_by = "", decided_at = "", note = input$note %||% "", stringsAsFactors = FALSE), user = ctx$user())
      notify_event("funding", sprintf("%s asks for round %d on %s: GBP %s", ctx$user(), n, opp_name(input$opp), input$amount))
      updateTextAreaInput(session, "evidence", value = ""); ctx$bump()
      showNotification("Round requested. An admin will decide.", type = "message")
    })

    picked <- reactive({ i <- input$rounds_rows_selected; if (length(i)) rounds()[i, , drop = FALSE] else NULL })
    output$decide <- renderUI({
      r <- picked(); req(r, ctx$is_admin())
      div(class = "btn-row",
          span(tags$b("Round ", r$round_no, ": "), r$status),
          if (r$status == "requested") actionButton(ns("approve"), "Approve", class = "btn-brand"),
          if (r$status %in% c("requested", "approved")) actionButton(ns("release"), "Mark released", class = "btn-ghost"),
          if (r$status != "stopped") actionButton(ns("stop"), "Stop funding", class = "btn-ghost"))
    })
    decide <- function(status) {
      req(ctx$is_admin()); r <- picked(); req(r)
      update_row("funding_rounds", "round_id", r$round_id, list(status = status, decided_by = ctx$user(), decided_at = now_ts()),
                 ctx$user(), detail = paste("round", status))
      notify_event("funding", sprintf("Round %s on %s %s by %s", r$round_no, opp_name(r$programme_id), status, ctx$user()))
      ctx$bump(); showNotification(paste("Round", status), type = "message")
    }
    observeEvent(input$approve, decide("approved"))
    observeEvent(input$release, decide("released"))
    observeEvent(input$stop, decide("stopped"))
  })
}
