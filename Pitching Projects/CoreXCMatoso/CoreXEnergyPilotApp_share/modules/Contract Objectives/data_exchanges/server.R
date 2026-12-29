# modules/Contract Objectives/data_exchanges/server.R

data_exchanges_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    X <- EXCHANGES
    lane <- function(x) ifelse(grepl("^Supplier|Both", x), "Supplier / Site", ifelse(grepl("^Atera", x), "Atera", "Digital2win"))
    X$from_l <- lane(X$from); X$to_l <- lane(X$to)
    lanes <- c("Supplier / Site", "Digital2win", "Atera")
    yv <- setNames(c(3, 2, 1), lanes)

    output$kpis <- renderUI(fluidRow(
      stat_block(nrow(X), "Dated exchanges"),
      stat_block(sum(X$from == "Atera"), "Sent by Atera"),
      stat_block(sum(grepl("Atera", X$to) | X$to == "Both partners"), "Received by Atera"),
      stat_block(sum(X$recurring), "Repeat weekly or daily")))

    output$swim <- plotly::renderPlotly({
      ann <- lapply(seq_len(nrow(X)), function(i) {
        y0 <- yv[[X$from_l[i]]]; y1 <- if (X$to[i] == "Both partners") 1.5 else yv[[X$to_l[i]]]
        list(x = X$date[i], y = y1, ax = X$date[i], ay = y0, xref = "x", yref = "y", axref = "x", ayref = "y",
             showarrow = TRUE, arrowhead = 3, arrowsize = 1.1, arrowwidth = 2,
             arrowcolor = if (X$from[i] == "Atera") COL$green else if (X$from[i] == "Digital2win") COL$bright else COL$amber, text = "")
      })
      lab <- lapply(seq_len(nrow(X)), function(i) list(x = X$date[i], y = yv[[X$from_l[i]]], text = X$id[i], showarrow = FALSE, yshift = 14,
                                                       font = list(color = "#ffffff", size = 10)))
      plotly::plot_ly(x = X$date, y = unname(yv[X$from_l]), type = "scatter", mode = "markers",
                      marker = list(size = ifelse(X$recurring, 16, 11), color = ifelse(X$from == "Atera", COL$green, ifelse(X$from == "Digital2win", COL$bright, COL$amber)),
                                    line = list(color = ifelse(X$recurring, "#ffffff", "rgba(0,0,0,0)"), width = 2, dash = "dot")),
                      hovertext = paste0("<b>", X$id, " ", X$what, "</b><br>", X$from, " \u2192 ", X$to, "<br>", X$when, "<br>Check: ", X$check), hoverinfo = "text") %>%
        apply_plotly_theme(legend = FALSE) %>%
        plotly::layout(annotations = c(ann, lab), yaxis = list(tickvals = c(1, 2, 3), ticktext = rev(lanes), range = c(0.5, 3.5), title = ""),
                       xaxis = list(type = "date", tickformat = "%d %b", title = ""),
                       shapes = list(list(type = "line", x0 = as.Date("2027-04-03"), x1 = as.Date("2027-04-03"), y0 = 0, y1 = 1, yref = "paper", line = list(color = COL$amber, dash = "dot"))),
                       margin = list(l = 120))
    })

    output$week <- plotly::renderPlotly({
      wk <- as.Date(cut(X$date, "week"))
      t <- as.data.frame(table(week = wk, from = X$from))
      t$week <- as.Date(as.character(t$week))
      p <- plotly::plot_ly()
      for (f in c("Atera", "Digital2win", "Supplier")) { s <- t[t$from == f, ]
        p <- p %>% plotly::add_bars(x = s$week, y = s$Freq, name = paste("Sent by", f),
          marker = list(color = c(Atera = COL$green, Digital2win = COL$bright, Supplier = COL$amber)[[f]])) }
      p %>% apply_plotly_theme(y_title = "Items due", barmode = "stack", title = "Exchanges due per week") %>% plotly::layout(xaxis = list(type = "date", tickformat = "%d %b"))
    })

    output$reg <- DT::renderDT({
      d <- X
      if (input$who == "Atera sends") d <- d[d$from == "Atera", ]
      if (input$who == "Atera receives") d <- d[grepl("Atera", d$to) | d$to == "Both partners", ]
      out <- data.frame(No. = d$id, Phase = d$phase, `What is exchanged` = d$what, From = d$from, To = d$to, When = d$when,
                        `Receiver checks` = d$check, check.names = FALSE)
      dt_dark(out, page = 20)
    })

    output$countdown <- plotly::renderPlotly({
      c <- COUNTDOWN
      cols <- c(Atera = COL$green, Digital2win = COL$bright, Supplier = COL$amber, All = COL$grey)[c$who]
      plotly::plot_ly(x = c$date, y = seq_len(nrow(c)), type = "scatter", mode = "markers+text", text = paste0(c$who, ": ", c$step),
                      textposition = "middle right", marker = list(size = 16, color = unname(cols)), textfont = list(color = "#ffffff", size = 11.5)) %>%
        apply_plotly_theme(legend = FALSE) %>%
        plotly::layout(yaxis = list(visible = FALSE, range = c(0.3, nrow(c) + 0.7), autorange = "reversed"),
                       xaxis = list(type = "date", tickformat = "%d %b", range = c(as.Date("2027-05-19"), as.Date("2027-06-20"))))
    })
    output$cd_table <- DT::renderDT({ d <- COUNTDOWN; d$date <- format(d$date, "%d %b %Y"); names(d) <- c("Date", "Who", "Step"); dt_dark(d) })
  })
}
