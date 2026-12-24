# modules/Project Overview/project_overview/server.R

project_overview_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {

    output$gas_plot <- plotly::renderPlotly({
      lab <- c("Contracted", "Needed (1 line)", "Delivered 1 Dec", "Delivered 3 Dec")
      val <- c(CONTEXT$gas_contracted, CONTEXT$fuel_need, CONTEXT$gas_1dec, CONTEXT$gas_3dec)
      cols <- c(COL$grey, COL$bright, COL$amber, COL$red)
      plotly::plot_ly(x = factor(lab, levels = lab), y = val, type = "bar",
                      marker = list(color = cols), text = fmt_int(val), textposition = "outside",
                      hovertemplate = "<b>%{x}</b><br>%{y:,} million BTU/day<extra></extra>") %>%
        apply_plotly_theme(y_title = "Million BTU/day", legend = FALSE, y_range = c(0, 18500))
    })

    output$partners <- renderUI({
      cols <- c(COL$grey, COL$purple, COL$green, COL$bright, COL$amber)
      fluidRow(lapply(seq_len(nrow(PARTNERS)), function(i) {
        column(if (i <= 2) 6 else 4, div(class = "mint-card", style = paste0("border-left:5px solid ", cols[i], "; margin-bottom:12px;"),
          tags$h5(icon(PARTNERS$icon[i]), " ", PARTNERS$who[i]),
          p(style = "font-size:12.5px;", PARTNERS$role[i])))
      }))
    })

    output$gantt <- plotly::renderPlotly({
      tl <- TIMELINE
      tl$row <- paste0(tl$lane, ": ", tl$task)
      lev <- rev(tl$row)
      kcol <- c(prep = COL$grey, phase1 = COL$bright, phase2 = COL$purple, reserve = "#7f8c8d", option = COL$amber,
                atera = COL$green, other = COL$light)
      p <- plotly::plot_ly()
      for (i in seq_len(nrow(tl))) {
        p <- p %>% plotly::add_segments(x = tl$start[i], xend = tl$end[i] + 1, y = tl$row[i], yend = tl$row[i],
          line = list(color = kcol[[tl$kind[i]]], width = 16), showlegend = FALSE,
          hovertext = paste0("<b>", tl$task[i], "</b><br>", format(tl$start[i], "%d %b %Y"), " \u2013 ", format(tl$end[i], "%d %b %Y")),
          hoverinfo = "text")
      }
      p %>% apply_plotly_theme(legend = FALSE) %>%
        plotly::layout(yaxis = list(categoryorder = "array", categoryarray = lev, title = "",
                                    tickfont = list(size = 10.5, color = "#e0e7ff"), gridcolor = "rgba(255,255,255,0.06)"),
                       xaxis = list(type = "date", title = "", tickformat = "%d %b", gridcolor = "rgba(255,255,255,0.12)",
                                    tickfont = list(color = "#e0e7ff")),
                       shapes = list(list(type = "line", x0 = as.Date("2027-04-03"), x1 = as.Date("2027-04-03"),
                                          y0 = 0, y1 = 1, yref = "paper", line = list(color = COL$amber, dash = "dot"))),
                       margin = list(l = 330, r = 20, t = 10, b = 40))
    })

    output$sankey <- plotly::renderPlotly({
      u <- SANKEY_UNITS
      nodes <- c("Gas / LPG", "Electricity", u$unit, "Useful process energy", u$loss_label)
      idx <- function(n) match(n, nodes) - 1
      src <- c(idx(u$source), idx(u$unit), idx(u$unit))
      tgt <- c(idx(u$unit), rep(idx("Useful process energy"), 3), idx(u$loss_label))
      val <- c(u$mj, u$mj * u$useful_share, u$mj * (1 - u$useful_share))
      ncol <- c(COL$amber, COL$bright, COL$purple, COL$purple, COL$purple, COL$green, COL$red, COL$red, COL$red)
      lcol <- c(rep("rgba(243,156,18,0.35)", 2), "rgba(74,144,226,0.35)",
                rep("rgba(39,174,96,0.35)", 3), rep("rgba(231,76,60,0.35)", 3))
      plotly::plot_ly(type = "sankey", orientation = "h", valueformat = ",.0f", valuesuffix = " MJ/dry t",
        node = list(label = nodes, color = ncol, pad = 18, thickness = 18,
                    line = list(color = "rgba(0,0,0,0)")),
        link = list(source = src, target = tgt, value = val, color = lcol)) %>%
        plotly::layout(paper_bgcolor = "rgba(0,0,0,0)", font = list(color = "#ffffff", size = 12),
                       margin = list(l = 10, r = 10, t = 10, b = 10)) %>%
        plotly::config(displaylogo = FALSE)
    })
  })
}
