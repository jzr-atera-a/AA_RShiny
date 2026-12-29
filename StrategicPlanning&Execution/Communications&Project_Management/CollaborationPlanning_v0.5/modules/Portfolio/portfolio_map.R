# ---- module ----------------------------------------------
# id:           portfolio_map
# name:         Portfolio map
# icon:         chart-area
# description:  Opportunities placed by expected value against evidence, split into explore and exploit
# packages:     shiny, DT
# -----------------------------------------------------------

portfolio_map_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Each dot is an opportunity: higher = more value expected, further right = more evidence gathered. ",
         "Make many small bets on the left, fund more as evidence grows, and stop what stays bottom-left. ",
         "Evidence score: ", EVIDENCE_FORMULA),
    card(NULL,
      layout_columns(col_widths = c(4, 4, 4),
        selectInput(ns("f_type"), "Type", c("All" = "all", OPP_TYPES)),
        selectInput(ns("f_ee"), "Show", c("Explore and exploit" = "all", EXPLORE_EXPLOIT)),
        checkboxInput(ns("hide_learn"), "Hide opportunities at Learn (finished)", TRUE)),
      plotOutput(ns("map"), height = "460px")),
    card("Key", DTOutput(ns("key"))))
}

portfolio_map_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    pts <- reactive({
      p <- ctx$data$programmes()
      if (input$f_type != "all") p <- p[opp_type_of(p) == input$f_type, , drop = FALSE]
      if (input$f_ee != "all") p <- p[p$explore_exploit == input$f_ee, , drop = FALSE]
      if (isTRUE(input$hide_learn)) p <- p[p$stage != "Learn", , drop = FALSE]
      if (!nrow(p)) return(p)
      p$evidence <- evidence_scores(p$programme_id, ctx$read("learning_cards"), ctx$read("insights"), ctx$read("pocs"), p)
      p$value <- expected_value(p)
      f <- ctx$read("funding_rounds")
      p$released <- vapply(p$programme_id, function(i) sum(num0(f$amount_gbp[f$programme_id == i & f$status == "released"])), 0)
      p$n <- seq_len(nrow(p))
      p
    })

    output$map <- renderPlot({
      p <- pts()
      par(mar = c(4.5, 7.5, 1, 1), family = "sans")
      if (!nrow(p)) { plot.new(); text(0.5, 0.5, "No opportunities to show yet", col = "#5b6b77"); return() }
      y <- log10(pmax(p$value, 1000))
      ylim <- range(c(3, y, y + 0.3))
      plot(NA, xlim = c(0, 100), ylim = ylim, xlab = "Evidence gathered (0 to 100)", ylab = "", yaxt = "n", bty = "n",
           col.lab = "#1d2b36", col.axis = "#5b6b77")
      ticks <- seq(floor(ylim[1]), ceiling(ylim[2]))
      axis(2, at = ticks, labels = paste0("GBP ", format(10^ticks, big.mark = ",", scientific = FALSE)), las = 1, col.axis = "#5b6b77", cex.axis = 0.8)
      mtext("Expected value", side = 2, line = 6.3, col = "#1d2b36")
      mid_y <- mean(ylim)
      abline(v = 50, h = mid_y, col = "#cfdde3", lty = 2)
      text(98, ylim[2], "Fund and scale", adj = c(1, 1), col = "#5b6b77", cex = 0.85)
      text(2, ylim[2], "Test more before funding", adj = c(0, 1), col = "#5b6b77", cex = 0.85)
      text(98, ylim[1], "Keep only if cheap", adj = c(1, 0), col = "#5b6b77", cex = 0.85)
      text(2, ylim[1], "Stop or park", adj = c(0, 0), col = "#5b6b77", cex = 0.85)
      col <- ifelse(p$explore_exploit == "explore", "#1a9aa8", ifelse(p$explore_exploit == "exploit", "#0f4a5c", "#9aa8b2"))
      size <- 3 + 2.5 * sqrt(p$released / max(1, max(p$released)))   # bigger dot = more money released
      points(p$evidence, y, pch = 21, bg = adjustcolor(col, 0.75), col = "white", cex = size, lwd = 1.5)
      text(p$evidence, y, p$n, col = "white", cex = 0.8, font = 2)
      legend("bottomright", inset = c(0, 0.08), bty = "n", pt.bg = c("#1a9aa8", "#0f4a5c", "#9aa8b2", NA), pch = c(21, 21, 21, NA), col = "white",
             legend = c("Explore", "Exploit", "Not set", "Bigger dot = more released"), pt.cex = c(2, 2, 2, NA), cex = 0.85, text.col = "#1d2b36")
    }, res = 96)

    output$key <- renderDT({
      p <- pts()
      d <- data.frame(`#` = p$n, Name = p$programme_name, Type = opp_type_label(opp_type_of(p)), Stage = p$stage,
                      Evidence = p$evidence, `Value GBP` = p$value, `Released GBP` = p$released, check.names = FALSE)
      datatable(d, rownames = FALSE, options = list(pageLength = 10, dom = "tip"))
    })
  })
}
