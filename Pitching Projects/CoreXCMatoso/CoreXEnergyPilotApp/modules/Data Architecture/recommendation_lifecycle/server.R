# modules/Data Architecture/recommendation_lifecycle/server.R

recommendation_lifecycle_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    D <- P2$decisions
    D$week <- as.integer(floor(as.numeric(D$date - min(D$date)) / 7)) + 1
    acc <- D$decision == "Accepted"
    top <- names(which.max(tapply(D$expected_saving_pct, D$type, mean)))
    output$head <- renderText(sprintf("%d of %d recommendations accepted (%s); '%s' carries the largest expected saving per change",
                                      sum(acc), nrow(D), fmt_pct(mean(acc), 0), top))
    output$kpis <- renderUI(fluidRow(
      stat_block(nrow(D), "Recommendations shown"), stat_block(sum(acc), "Accepted"), stat_block(sum(!acc), "Declined"),
      stat_block(length(unique(D$date[acc])), "Days with an accepted change")))
    output$sankey <- plotly::renderPlotly({
      types <- unique(D$type); nodes <- c(types, "Accepted", "Declined", "Dryers", "Kilns", "Furnaces")
      grp <- c(DRY = "Dryers", KLN = "Kilns", EF = "Furnaces")
      l1 <- aggregate(rec_id ~ type + decision, data = D, FUN = length)
      l2 <- aggregate(rec_id ~ decision + unit_group, data = D[acc, ], FUN = length)
      src <- c(match(l1$type, nodes), match(l2$decision, nodes)) - 1
      tgt <- c(match(l1$decision, nodes), match(grp[l2$unit_group], nodes)) - 1
      ncol <- c(rep(COL$bright, length(types)), COL$green, COL$red, "#16A34A", "#7C3AED", "#D97706")
      plotly::plot_ly(type = "sankey", arrangement = "snap",
        node = list(label = nodes, color = ncol, pad = 16, thickness = 16, line = list(color = "rgba(0,0,0,0)")),
        link = list(source = src, target = tgt, value = c(l1$rec_id, l2$rec_id),
                    color = ifelse(c(l1$decision, l2$decision) == "Accepted", "rgba(39,174,96,0.35)", "rgba(231,76,60,0.35)"))) %>%
        plotly::layout(title = list(text = "Type of change \u2192 decision \u2192 units where accepted changes applied", font = list(color = "#fff", size = 14)),
                       paper_bgcolor = "rgba(0,0,0,0)", font = list(color = "#e0e7ff", size = 12), margin = list(t = 40, l = 10, r = 10, b = 10))
    })
    output$by_type <- plotly::renderPlotly({
      t <- aggregate(acc ~ type, data = data.frame(type = D$type, acc = acc), FUN = mean)
      n <- as.numeric(table(D$type)[t$type])
      plotly::plot_ly(y = t$type, x = 100 * t$acc, type = "bar", orientation = "h", marker = list(color = COL$green),
                      text = paste0(round(100 * t$acc), "% of ", n), textposition = "inside") %>%
        apply_plotly_theme(title = "Accepted share by type", x_title = "% accepted", legend = FALSE, x_range = c(0, 100)) %>%
        plotly::layout(margin = list(l = 190, t = 40))
    })
    output$weekly <- plotly::renderPlotly({
      w <- aggregate(cbind(n = 1, a = acc) ~ week, data = data.frame(week = D$week, acc = acc), FUN = sum)
      plotly::plot_ly(w, x = ~paste("Week", week)) %>%
        plotly::add_bars(y = ~n, name = "Shown", marker = list(color = "rgba(74,144,226,0.5)")) %>%
        plotly::add_bars(y = ~a, name = "Accepted", marker = list(color = COL$green)) %>%
        apply_plotly_theme(title = "Uptake week by week", y_title = "Recommendations", barmode = "overlay") %>%
        plotly::layout(margin = list(t = 40), xaxis = list(title = ""))
    })
    output$expected <- plotly::renderPlotly({
      plotly::plot_ly(D, x = ~expected_saving_pct, y = ~decision, color = ~decision, colors = c(COL$green, COL$red), type = "box",
                      boxpoints = "all", jitter = 0.4, pointpos = 0, orientation = "h",
                      hovertext = ~paste(rec_id, type, operator), hoverinfo = "text+x") %>%
        apply_plotly_theme(title = "Expected saving of accepted and declined changes", x_title = "Expected saving (% of unit energy)", legend = FALSE) %>%
        plotly::layout(margin = list(l = 90, t = 40), yaxis = list(title = ""))
    })
  })
}
