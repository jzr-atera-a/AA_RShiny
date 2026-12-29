# modules/Data Sources/data_sources/server.R

data_sources_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    q <- tag_quality()

    output$kpis <- renderUI(fluidRow(
      stat_block(length(SOURCES$source), "Simulated sources"),
      stat_block(fmt_int(nrow(UNIT_HIST)), "PI shift x unit records (2025\u201326)"),
      stat_block(nrow(PI_TAGS), "Priority PI tags"),
      stat_block(fmt_pct(mean(q$completeness)), "Tag-sample completeness")))

    output$catalogue <- DT::renderDT({
      d <- SOURCES; d$records <- ifelse(is.na(d$records), "Phase 2", fmt_int(d$records))
      names(d) <- c("Source", "Content", "Records", "Simulated period", "Used for (analytics)", "Needed by")
      dt_dark(d, page = 10)
    })

    output$quality <- DT::renderDT({
      d <- q[, c("tag", "completeness", "issue")]
      col <- ifelse(d$issue == "OK", COL$green, COL$red)
      d$issue <- sprintf("<span class='risk-badge' style='background:%s'>%s</span>", col, d$issue)
      d$completeness <- fmt_pct(d$completeness)
      d$tag <- sub("CM.L1.", "", d$tag, fixed = TRUE)
      names(d) <- c("Tag", "Complete", "Check")
      dt_dark(d[order(q$issue == "OK"), ], page = 18)
    })

    output$tag_plot <- plotly::renderPlotly({
      x <- TAG_SAMPLE[TAG_SAMPLE$tag == input$tag, ]; t <- PI_TAGS[PI_TAGS$tag == input$tag, ]
      plotly::plot_ly(x = x$time, y = x$value, type = "scatter", mode = "lines", line = list(color = COL$light), name = "Value") %>%
        apply_plotly_theme(y_title = paste0(t$description, " (", t$units, ")"), legend = FALSE) %>%
        plotly::layout(shapes = list(
          list(type = "line", x0 = min(x$time), x1 = max(x$time), y0 = t$low, y1 = t$low, line = list(color = COL$red, dash = "dot")),
          list(type = "line", x0 = min(x$time), x1 = max(x$time), y0 = t$high, y1 = t$high, line = list(color = COL$red, dash = "dot"))))
    })

    output$heat <- plotly::renderPlotly({
      x <- TAG_SAMPLE; x$day <- as.Date(x$time)
      z <- tapply(!is.na(x$value), list(sub("CM.L1.", "", x$tag, fixed = TRUE), x$day), mean)
      plotly::plot_ly(x = colnames(z), y = rownames(z), z = z, type = "heatmap",
                      colorscale = list(c(0, "#e74c3c"), c(0.9, "#f39c12"), c(1, "#27ae60")), zmin = 0, zmax = 1,
                      hovertemplate = "%{y}<br>%{x}: %{z:.0%} complete<extra></extra>") %>%
        apply_plotly_theme(title = "Completeness by tag and day", legend = FALSE) %>%
        plotly::layout(margin = list(l = 170))
    })

    src <- reactive({
      switch(input$src,
        pi = UNIT_HIST[UNIT_HIST$date >= as.Date("2026-12-01"), c("date", "shift", "crew", "unit", "feed_t", "moisture_pct", "tph", "kiln_o2_pct", "calcine_c", "energy", "apc_on", "state")],
        lab = LAB, elec = ELEC, apc = transform(APC_LOG, time = format(time, "%Y-%m-%d %H:%M")),
        fuel = FUEL_DELIV, met = MET_BALANCE, maint = MAINT, dl = P2$decisions)
    })
    output$src_note <- renderUI({
      d <- src()
      tags$p(style = "font-size:12.5px; margin-top:24px;", sim_badge(), " ", fmt_int(nrow(d)), " rows, ", ncol(d), " fields",
             if (input$src == "pi") " (December 2026 shown: curtailment, stop on 3\u20135 Dec, retrofit works on KLN2/EF2)")
    })
    output$src_table <- DT::renderDT(dt_dark(src(), page = 12))

    output$cr_plot <- plotly::renderPlotly({
      d <- CHANGE_REGISTER; d$end2 <- ifelse(is.na(d$end), as.character(as.Date("2027-05-28")), as.character(d$end))
      p <- plotly::plot_ly()
      for (i in seq_len(nrow(d))) p <- p %>% plotly::add_segments(x = d$start[i], xend = as.Date(d$end2[i]), y = d$description[i], yend = d$description[i],
        line = list(color = c(COL$purple, COL$green, COL$amber, COL$amber, COL$red, COL$light)[i], width = 14), showlegend = FALSE,
        hovertext = paste0(d$id[i], ": ", d$effect[i]), hoverinfo = "text")
      p %>% apply_plotly_theme(legend = FALSE) %>% plotly::layout(margin = list(l = 260), xaxis = list(type = "date", title = ""))
    })
    output$cr_table <- DT::renderDT({
      d <- CHANGE_REGISTER; d$start <- format(d$start); d$end <- ifelse(is.na(d$end), "ongoing", format(d$end))
      names(d) <- c("ID", "Type", "Description", "Units", "Start", "End", "Effect", "Baseline treatment"); dt_dark(d)
    })
  })
}
