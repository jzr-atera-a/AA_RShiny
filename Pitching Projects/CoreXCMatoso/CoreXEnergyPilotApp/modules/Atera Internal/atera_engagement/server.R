# modules/Atera Engagement/atera_engagement/server.R

atera_engagement_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    rate <- 700

    output$fees <- renderUI({
      fluidRow(
        stat_block("\u00a35,600", "Phase 1: 8 days, fixed", 4),
        stat_block("\u00a38.4\u201312.6k", "Phase 2: 12\u201318 days, capped", 4),
        stat_block(paste0("\u00a3", fmt_int(sum(SUPPORT$Standard) * rate * 12)), "Standard support per year (option)", 4))
    })

    output$days <- plotly::renderPlotly({
      task <- c("Data foundations + quality report", "Baseline model", "Opportunity register",
                "M&V plan + attribution rules", "Net-value ledger + guardrails", "Report + working sessions")
      d <- c(1.5, 2, 1.5, 1.5, 0.5, 1)
      new <- c(FALSE, FALSE, FALSE, TRUE, TRUE, FALSE)
      plotly::plot_ly(y = factor(task, levels = rev(task)), x = d, type = "bar", orientation = "h",
                      marker = list(color = ifelse(new, COL$amber, COL$bright)),
                      text = paste0(d, " d"), textposition = "outside",
                      hovertemplate = "%{y}: %{x} days<extra></extra>") %>%
        apply_plotly_theme(x_title = "Days (amber = added by CoreX's questions)", legend = FALSE, x_range = c(0, 2.6)) %>%
        plotly::layout(margin = list(l = 220))
    })

    output$terms <- DT::renderDT({
      d <- data.frame(
        Item = c("Day rate", "Phase 1 (18 Jan\u20132 Apr 2027)", "Phase 2 (5 Apr\u201328 May 2027)", "Payment",
                 "Phase 1 certainty", "Travel", "Preparation work", "Support after pilot"),
        Position = c("\u00a3700/day incl. VAT", "8 days (2 days/week x 4 weeks), \u00a35,600 fixed, regardless of PI option",
                     "12\u201318 days, \u00a38,400\u2013\u00a312,600, capped", "Within 7 days of CoreX paying Vidina, and no later than 30 days after deliverables",
                     "Paid whether or not CoreX continues to Phase 2", "Excluded from the fees",
                     "Pre-start hours to be recognised", "Separate priced agreement (3\u20136 days/month)"),
        check.names = FALSE)
      dt_dark(d)
    })

    output$open <- DT::renderDT({
      d <- data.frame(
        Point = c("Atera named as delivery partner and analytics lead", "Commercial section in the proposal",
                  "Optimisation specialist's role in 'independent checks'", "Recognition of pre-start hours",
                  "IP, liability and fee terms aligned across partners", "Formal contract before Phase 1"),
        Status = c("Ask again (v17 section 8 empty)", "Missing in v17", "Clarify", "Ask", "Before replying to CoreX", "Ask for a date"),
        check.names = FALSE)
      dt_dark(d)
    })
  })
}
