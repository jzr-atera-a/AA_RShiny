# modules/CoreX Questions/after_the_pilot/server.R

after_the_pilot_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    output$effort <- plotly::renderPlotly({
      tiers <- c("Light", "Standard", "Enhanced")
      cols <- c(COL$bright, COL$purple, COL$green, COL$amber, COL$light, COL$grey)
      p <- plotly::plot_ly()
      for (i in seq_len(nrow(SUPPORT))) {
        op <- ifelse(tiers == input$tier, 1, 0.35)
        p <- p %>% plotly::add_bars(x = tiers, y = as.numeric(SUPPORT[i, tiers]), name = SUPPORT$activity[i],
                                    marker = list(color = cols[i], opacity = op))
      }
      tot <- colSums(SUPPORT[, tiers])
      p %>% plotly::add_text(x = tiers, y = tot + 0.6, text = paste0(tot, " days/month"), showlegend = FALSE,
                             textfont = list(color = "#ffffff")) %>%
        apply_plotly_theme(y_title = "Days per month", barmode = "stack", y_range = c(0, max(tot) + 1.8)) %>%
        plotly::layout(xaxis = list(categoryorder = "array", categoryarray = tiers))
    })

    output$tier_text <- renderUI({
      txt <- list(
        Light = "Monthly drift check, light recalibration, tag-change fixes, a monthly call and a short savings report. Suits a stable plant where the site team runs the models day to day.",
        Standard = "Weekly drift monitoring, monthly recalibration, pipeline upkeep, monthly review and savings report under the M&V plan, plus an annual re-baseline. Suits the first year after the pilot.",
        Enhanced = "Standard plus new use cases (e.g. gas-curtailment scenarios, fuel-switching studies), deeper retraining and on-site sessions. Scope and price agreed separately.")
      tot <- sum(SUPPORT[[input$tier]])
      div(class = "mint-card",
        tags$h5(icon("layer-group"), " ", input$tier, " \u2013 ", tot, " days/month"),
        p(style = "font-size:12.5px;", txt[[input$tier]]),
        p(style = "font-size:11.5px; color:#a8b6d8;", "Effort in analyst days; does not include CoreX's own time or platform costs."))
    })

    output$licences <- DT::renderDT({
      d <- LICENCES; names(d) <- c("Component", "Licence", "Holder", "Note"); dt_dark(d)
    })

    output$ownership <- DT::renderDT({
      d <- OWNERSHIP; names(d) <- c("Item", "Owner", "CoreX access"); dt_dark(d)
    })
  })
}
