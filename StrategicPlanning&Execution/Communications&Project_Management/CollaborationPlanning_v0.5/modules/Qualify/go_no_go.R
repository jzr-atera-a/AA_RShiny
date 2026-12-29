# ---- module ----------------------------------------------
# id:           go_no_go
# name:         Go/no-go tree
# icon:         code-branch
# description:  Expected value of bidding against not bidding, from grant size, chance of winning and cost of the bid
# packages:     shiny
# -----------------------------------------------------------

go_no_go_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "A simple decision tree: bid (cost of writing it) then win (chance x value to us) or lose; or don't bid (nothing). ",
         "Value to us = grant x share that is ours, plus any follow-on value you expect from winning."),
    layout_columns(col_widths = c(5, 7),
      card("Inputs",
        selectInput(ns("opp"), "Opportunity", ""),
        numericInput(ns("grant"), "Grant to the consortium (GBP)", 100000, min = 0, step = 5000),
        sliderInput(ns("share"), "Our share of the grant (%)", 0, 100, 60, step = 5),
        numericInput(ns("follow"), "Follow-on value if we win (GBP)", 0, min = 0, step = 5000),
        sliderInput(ns("p"), "Chance of winning (%)", 0, 100, 30, step = 5),
        numericInput(ns("days"), "Days to write the bid", 15, min = 0), numericInput(ns("rate"), "Cost per day (GBP)", 500, min = 0),
        actionButton(ns("save"), "Save on the opportunity", class = "btn-ghost")),
      card("Result", plotOutput(ns("tree"), height = "260px"), uiOutput(ns("verdict")))))
}

gng_value <- function(grant, share, follow, p, days, rate) {
  cost <- days * rate; win <- grant * share / 100 + follow
  list(cost = cost, win = win, ev = p / 100 * win - cost)
}

go_no_go_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    observeEvent(input$opp, { p <- ctx$data$programmes(); r <- p[p$programme_id == input$opp, ]; req(nrow(r))
      g <- num0(r$max_gbp[1]); if (isTRUE(g[1] > 0)) updateNumericInput(session, "grant", value = g) })
    v <- reactive(gng_value(num0(input$grant), num0(input$share), num0(input$follow), num0(input$p), num0(input$days), num0(input$rate)))
    output$tree <- renderPlot({
      x <- v(); par(mar = c(0, 0, 0, 0)); plot(NA, xlim = c(0, 10), ylim = c(0, 6), axes = FALSE, xlab = "", ylab = "")
      gbp <- function(n) paste0("GBP ", format(round(n), big.mark = ","))
      rect(0.2, 2.6, 1.6, 3.4, col = "#0f4a5c", border = NA); text(0.9, 3, "Decide", col = "white", cex = .8)
      segments(1.6, 3, 3.2, 4.6, col = "#9aa8b2"); segments(1.6, 3, 3.2, 1.2, col = "#9aa8b2")
      text(2.2, 4.3, paste("Bid:", gbp(-x$cost)), cex = .75, pos = 3); text(2.4, 1.6, "Don't bid: GBP 0", cex = .75, pos = 1)
      symbols(3.6, 4.6, circles = .35, inches = FALSE, add = TRUE, bg = "#1a9aa8", fg = NA)
      segments(3.95, 4.6, 6.2, 5.5, col = "#9aa8b2"); segments(3.95, 4.6, 6.2, 3.7, col = "#9aa8b2")
      text(6.3, 5.5, paste0("Win (", input$p, "%): ", gbp(x$win)), pos = 4, cex = .8); text(6.3, 3.7, paste0("Lose (", 100 - num0(input$p), "%): GBP 0"), pos = 4, cex = .8)
      text(3.6, 3.85, paste("Expected value of bidding:", gbp(x$ev)), cex = .85, font = 2, col = if (x$ev >= 0) "#2f9e6e" else "#d6336c")
    }, res = 96)
    output$verdict <- renderUI({ x <- v()
      be <- if (x$win > 0) round(100 * x$cost / x$win) else NA
      tagList(if (x$ev >= 0) note("ok", "Bidding is worth more than not bidding, on these numbers.") else note("warn", "On these numbers, not bidding is worth more."),
              p(class = "small", sprintf("Break-even chance of winning: %s%%. Change the inputs to test how sure you need to be.", if (is.na(be)) "-" else be))) })
    observeEvent(input$save, {
      team_only(ctx); req(nzchar(input$opp)); x <- v()
      store_append("insights", data.frame(insight_id = new_id("ins"), programme_id = input$opp,
        text = sprintf("Go/no-go: expected value GBP %s (chance %s%%, value if won GBP %s, bid cost GBP %s)", format(round(x$ev), big.mark = ","), input$p,
                       format(round(x$win), big.mark = ","), format(round(x$cost), big.mark = ",")),
        source = "Go/no-go tree", weight = "0", sensitivity = "internal", added_by = ctx$user(), added_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      update_opp(input$opp, list(expected_value_gbp = as.character(round(x$win))), ctx$user(), "go/no-go value")
      ctx$bump(); showNotification("Saved as an insight; expected value updated on the opportunity.", type = "message")
    })
  })
}
