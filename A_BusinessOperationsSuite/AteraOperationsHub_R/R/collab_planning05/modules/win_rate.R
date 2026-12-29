# ---- module ----------------------------------------------
# id:           win_rate
# name:         Win rate
# icon:         chart-pie
# description:  Win rate by funder, category and theme; fit score of won against lost bids; lessons in one place
# packages:     shiny, DT
# -----------------------------------------------------------

win_rate_ui <- function(id) {
  ns <- NS(id)
  tagList(
    uiOutput(ns("stats")),
    layout_columns(col_widths = c(6, 6),
      card("Win rate by", selectInput(ns("by"), NULL, c("Funder" = "funder", "Category" = "category", "Type" = "opp_type")), plotOutput(ns("bars"), height = "300px")),
      card("Team fit score: won against lost", plotOutput(ns("fit"), height = "300px"),
           p(class = "small muted", "If won bids did not score higher, the fit weights in Admin > General settings may need changing."))),
    card("All lessons", DTOutput(ns("lessons"))))
}

win_rate_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    data <- reactive({ o <- latest_by(ctx$read("outcomes"), "programme_id", "recorded_at"); o <- o[o$result %in% c("won", "lost"), , drop = FALSE]
      p <- ctx$data$programmes(); o <- o[o$programme_id %in% p$programme_id, , drop = FALSE]
      m <- p[match(o$programme_id, p$programme_id), ]; f <- fit_summary(ctx$read("priorities"), ctx$settings())
      data.frame(id = o$programme_id, won = o$result == "won", funder = ifelse(nzchar(m$funder), m$funder, "Unknown"),
                 category = ifelse(nzchar(m$category), m$category, "Other"), opp_type = opp_type_label(opp_type_of(m)),
                 fit = f$fit[match(o$programme_id, f$programme_id)], stringsAsFactors = FALSE) })
    output$stats <- renderUI({ d <- data()
      o <- ctx$read("outcomes"); sub <- latest_by(o, "programme_id", "recorded_at")
      div(class = "stat-row",
        div(class = "stat", div(class = "stat-n", nrow(d)), div(class = "stat-l", "bids decided")),
        div(class = "stat", div(class = "stat-n", sum(d$won)), div(class = "stat-l", "won")),
        div(class = "stat", div(class = "stat-n", if (nrow(d)) paste0(round(100 * mean(d$won)), "%") else "-"), div(class = "stat-l", "win rate")),
        div(class = "stat", div(class = "stat-n", sum(sub$result == "not pursued")), div(class = "stat-l", "not pursued"))) })
    output$bars <- renderPlot({ d <- data(); par(mar = c(3, 11, 1, 1))
      if (!nrow(d)) { plot.new(); text(.5, .5, "No won or lost bids yet", col = "#5b6b77"); return() }
      g <- d[[input$by]]; r <- tapply(d$won, g, mean) * 100; n <- table(g); r <- sort(r)
      bp <- barplot(r, horiz = TRUE, las = 1, xlim = c(0, 115), col = "#1a9aa8", border = NA, cex.names = .8, col.axis = "#5b6b77")
      text(r, bp, paste0(round(r), "% (", n[names(r)], ")"), pos = 4, cex = .8) }, res = 96)
    output$fit <- renderPlot({ d <- data(); d <- d[!is.na(d$fit), ]; par(mar = c(3, 4, 1, 1))
      if (!nrow(d)) { plot.new(); text(.5, .5, "No scored bids with a result yet", col = "#5b6b77"); return() }
      boxplot(fit ~ factor(ifelse(won, "Won", "Lost"), levels = c("Lost", "Won")), data = d, col = c("#f3c6d4", "#bfe6ea"), border = "#0f4a5c", ylim = c(0, 100), ylab = "Fit score", xlab = "")
      stripchart(fit ~ factor(ifelse(won, "Won", "Lost"), levels = c("Lost", "Won")), data = d, vertical = TRUE, add = TRUE, pch = 19, col = "#0f4a5c", method = "jitter") }, res = 96)
    output$lessons <- renderDT({ o <- ctx$read("outcomes"); o <- o[nzchar(o$lessons) & o$programme_id %in% ctx$data$programmes()$programme_id, ]
      datatable(data.frame(Opportunity = opp_name(o$programme_id, ctx$data$all_programmes()), Result = o$result, Lessons = o$lessons, When = substr(o$recorded_at, 1, 10)),
                rownames = FALSE, options = list(pageLength = 10, dom = "ftip")) })
  })
}
