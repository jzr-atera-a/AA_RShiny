# modules/Project Overview/delivery_plan/server.R

delivery_plan_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    output$n_lead <- renderText(sum(grepl("^L", WORK_SPLIT$joseph)))

    output$split <- DT::renderDT({
      d <- WORK_SPLIT
      names(d) <- c("Area", "Joseph (Atera)", "Michael (Digital2win)", "Gordon", "Mila (Vidina)")
      DT::formatStyle(dt_dark(d, page = 18), "Joseph (Atera)", backgroundColor = "rgba(39,174,96,0.22)", fontWeight = "bold")
    })

    output$days_plot <- plotly::renderPlotly({
      d <- JOSEPH_PLAN[!is.na(JOSEPH_PLAN$days_lo) & JOSEPH_PLAN$phase != "After pilot", ]
      lab <- paste0(d$phase, ": ", d$when)
      lab <- factor(lab, levels = lab)
      plotly::plot_ly(x = lab, y = d$days_lo, type = "bar", name = "Planned days (low)", marker = list(color = COL$green)) %>%
        plotly::add_bars(y = d$days_hi - d$days_lo, name = "Up to (high)", marker = list(color = "rgba(39,174,96,0.35)")) %>%
        apply_plotly_theme(y_title = "Analyst days", barmode = "stack") %>%
        plotly::layout(xaxis = list(tickfont = list(size = 10, color = "#e0e7ff")))
    })

    output$plan <- DT::renderDT({
      d <- JOSEPH_PLAN
      d$days <- ifelse(is.na(d$days_lo), "\u2013", ifelse(d$days_lo == d$days_hi, d$days_lo, paste0(d$days_lo, "\u2013", d$days_hi)))
      d$days[d$phase == "After pilot"] <- "3\u20136 / month"
      d <- d[, c("phase", "when", "tasks", "deliverables", "days")]
      names(d) <- c("Phase", "When", "Joseph's tasks", "Deliverables", "Days")
      dt_dark(d, page = 10)
    })

    output$handoffs <- DT::renderDT({
      d <- HANDOFFS; names(d) <- c("When", "From", "To", "What"); dt_dark(d)
    })
  })
}
