# modules/Contract Objectives/deliverables_plan/server.R

deliverables_plan_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    D <- DELIVERABLES

    output$kpis <- renderUI(fluidRow(
      stat_block(nrow(D), "Deliverables (J1\u2013J14)"),
      stat_block(nrow(ACCEPT_D2), "Acceptance criteria"),
      stat_block(nrow(GATES), "Gates and milestones"),
      stat_block("28 May", "Final Report (reserve to 11 June)")))

    output$gantt <- plotly::renderPlotly({
      lab <- paste0(D$id, "  ", D$name); lev <- rev(lab)
      p <- plotly::plot_ly()
      for (i in seq_len(nrow(D))) {
        col <- if (D$phase[i] == "Phase 1") COL$bright else COL$purple
        p <- p %>% plotly::add_segments(x = D$start[i], xend = D$due[i] + 0.8, y = lab[i], yend = lab[i], line = list(color = col, width = 14),
          showlegend = FALSE, hovertext = paste0("<b>", D$id, " ", D$name, "</b><br>", D$what[i], "<br>Due: ", D$due_text[i], "<br>Criterion: ", D$criterion[i]), hoverinfo = "text")
      }
      g <- GATES
      p %>% plotly::add_markers(x = D$due, y = lab, marker = list(symbol = "diamond", size = 9, color = COL$amber), showlegend = FALSE, hoverinfo = "skip") %>%
        apply_plotly_theme(legend = FALSE) %>%
        plotly::layout(yaxis = list(categoryorder = "array", categoryarray = lev, title = "", tickfont = list(size = 11, color = "#e0e7ff")),
                       xaxis = list(type = "date", title = "", tickformat = "%d %b"),
                       shapes = c(lapply(g$date, function(x) list(type = "line", x0 = x, x1 = x, y0 = 0, y1 = 1, yref = "paper", line = list(color = "rgba(243,156,18,0.45)", dash = "dot"))),
                                  list(list(type = "rect", x0 = as.Date("2027-03-22"), x1 = as.Date("2027-03-27"), y0 = 0, y1 = 1, yref = "paper", fillcolor = "rgba(149,165,166,0.18)", line = list(width = 0)))),
                       annotations = list(list(x = as.Date("2027-03-24"), y = 1.02, yref = "paper", text = "Holiday week", showarrow = FALSE, font = list(color = "#c7d2fe", size = 10))),
                       margin = list(l = 250))
    })
    output$table <- DT::renderDT({
      out <- data.frame(No. = D$id, Phase = D$phase, Deliverable = D$name, `What Atera delivers` = D$what, Due = D$due_text, Criterion = D$criterion, check.names = FALSE)
      dt_dark(out, page = 14)
    })

    crit_status <- function() {
      ft <- unit_fit_table()
      c(rep("Planned", 4), "Planned",
        paste0(sum(ft$pass), " of 6 Units within limits (sim.)"), paste0(sum(TWIN$stats$pass), " of 6 Units pass (sim.)"),
        "Traceable to PI tags (sim.)", paste0(nrow(weekly_results()), " of 6 weekly results on time (sim.)"), "Planned")
    }
    output$who_plot <- plotly::renderPlotly({
      t <- table(ACCEPT_D2$confirms)
      plotly::plot_ly(labels = names(t), values = as.numeric(t), type = "pie", hole = 0.55,
                      marker = list(colors = c(COL$bright, COL$purple, COL$green, COL$amber, COL$light)), textinfo = "label+value") %>%
        plotly::layout(paper_bgcolor = "rgba(0,0,0,0)", font = list(color = "#e0e7ff"), showlegend = FALSE, margin = list(t = 20, b = 20),
                       title = list(text = "Who confirms each criterion", font = list(size = 13, color = "#fff"))) %>% plotly::config(displaylogo = FALSE)
    })
    output$crit <- DT::renderDT({
      out <- data.frame(No. = ACCEPT_D2$no, Criterion = ACCEPT_D2$criterion, Evidence = ACCEPT_D2$evidence, Confirms = ACCEPT_D2$confirms,
                        `Simulated status` = crit_status(), check.names = FALSE)
      dt_dark(out, page = 10)
    })

    wk <- reactive({
      weeks <- seq(as.Date("2027-01-18"), as.Date("2027-05-24"), by = "week")
      ph <- ifelse(weeks < as.Date("2027-04-05"), "P1", "P2")
      days <- numeric(length(weeks))
      add <- function(a, b, total) { i <- which(weeks >= as.Date(a) & weeks <= as.Date(b)); days[i] <<- days[i] + total / length(i) }
      add("2027-01-18", "2027-02-01", 1.5); add("2027-02-08", "2027-03-01", 4); add("2027-03-08", "2027-03-29", 2.5)
      add("2027-04-05", "2027-04-12", 4.5); add("2027-04-12", "2027-04-12", 1); add("2027-04-19", "2027-05-17", 7); add("2027-05-24", "2027-05-24", 2.5)
      hol <- weeks == as.Date("2027-03-22"); days[hol] <- 0
      meet_h <- ifelse(ph == "P1", 1, 1.5); meet_h[hol] <- 0
      data.frame(week = weeks, days = days, meet_days = meet_h / 7.5)
    })
    output$load <- plotly::renderPlotly({
      d <- wk()
      plotly::plot_ly(x = d$week, y = d$days - d$meet_days, type = "bar", name = "Delivery work (days)", marker = list(color = COL$green)) %>%
        plotly::add_bars(y = d$meet_days, name = "Meetings (days)", marker = list(color = COL$amber)) %>%
        apply_plotly_theme(y_title = "Analyst days per week", barmode = "stack", hovermode = "x unified") %>%
        plotly::layout(xaxis = list(type = "date", tickformat = "%d %b"))
    })
    output$load_text <- renderUI({
      d <- wk(); p1 <- d$week < as.Date("2027-04-05")
      tags$p(style = "font-size:13px;", "Meetings use about ", tags$strong(paste0(formatC(sum(d$meet_days[p1]), format = "f", digits = 1), " of 8 days")),
             " in Phase 1 and ", tags$strong(paste0(formatC(sum(d$meet_days[!p1]), format = "f", digits = 1), " of 12\u201318 days")),
             " in Phase 2. With 20 dated exchanges and weekly rankings and reports, Phase 2 at 12 days is tight: about 1.5 days a week.")
    })
  })
}
