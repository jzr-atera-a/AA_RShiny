# ---- module ----------------------------------------------
# id:           programme_charts
# name:         Charts and calendar
# icon:         chart-column
# description:  Counters, programmes by category, closing dates on a timeline, and a calendar download
# packages:     shiny, DT
# -----------------------------------------------------------

programme_charts_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL,
      layout_columns(col_widths = c(3, 3, 3, 3),
        selectInput(ns("category"), "Category", "All"), selectInput(ns("country"), "Country", "All"),
        checkboxInput(ns("use_dates"), "Only closing between", FALSE),
        dateRangeInput(ns("range"), NULL, Sys.Date(), Sys.Date() + 180)),
      p(class = "small muted", "Rolling programmes and those without an exact date show unless a date filter is on.")),
    uiOutput(ns("stats")),
    layout_columns(col_widths = c(5, 7),
      card("By category", plotOutput(ns("bycat"), height = "300px")),
      card("Closing dates", plotOutput(ns("timeline"), height = "300px"))),
    card("Deadline list", DTOutput(ns("list")), downloadButton(ns("ics"), "Download closing dates (.ics)", class = "btn-ghost sm")))
}

programme_charts_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    all <- reactive({ p <- ctx$data$programmes(); p[opp_type_of(p) == "programme", , drop = FALSE] })
    observe({ p <- all()
      updateSelectInput(session, "category", choices = c("All", sort(unique(p$category[nzchar(p$category)]))), selected = isolate(input$category))
      updateSelectInput(session, "country", choices = c("All", sort(unique(p$country[nzchar(p$country)]))), selected = isolate(input$country)) })
    f <- reactive({
      p <- all()
      if (!is.null(input$category) && input$category != "All") p <- p[p$category == input$category, , drop = FALSE]
      if (!is.null(input$country) && input$country != "All") p <- p[p$country == input$country, , drop = FALSE]
      if (isTRUE(input$use_dates)) p <- p[grepl("^\\d{4}-", p$closes_date) & p$closes_date >= format(input$range[1]) & p$closes_date <= format(input$range[2]), , drop = FALSE]
      p
    })
    output$stats <- renderUI({
      p <- f(); soon <- sum(grepl("^\\d{4}-", p$closes_date) & p$closes_date >= today_chr() & p$closes_date <= format(Sys.Date() + 30))
      div(class = "stat-row",
        div(class = "stat", div(class = "stat-n", nrow(p)), div(class = "stat-l", "programmes")),
        div(class = "stat", div(class = "stat-n", length(unique(p$category))), div(class = "stat-l", "categories")),
        div(class = "stat", div(class = "stat-n", soon), div(class = "stat-l", "closing in 30 days")),
        div(class = "stat", div(class = "stat-n", sum(!nzchar(p$verified_at))), div(class = "stat-l", "not checked at source")))
    })
    output$bycat <- renderPlot({
      p <- f(); par(mar = c(3, 10, 1, 1))
      if (!nrow(p)) { plot.new(); text(.5, .5, "No programmes", col = "#5b6b77"); return() }
      t <- sort(table(ifelse(nzchar(p$category), p$category, "Other")))
      barplot(t, horiz = TRUE, las = 1, col = "#1a9aa8", border = NA, cex.names = 0.85, col.axis = "#5b6b77")
    }, res = 96)
    output$timeline <- renderPlot({
      p <- f(); p <- p[grepl("^\\d{4}-\\d{2}-\\d{2}$", p$closes_date) & p$closes_date >= today_chr(), , drop = FALSE]
      par(mar = c(3, 1, 1, 1))
      if (!nrow(p)) { plot.new(); text(.5, .5, "No upcoming exact closing dates", col = "#5b6b77"); return() }
      p <- p[order(p$closes_date), ][seq_len(min(nrow(p), 15)), ]
      d <- as.Date(p$closes_date); y <- rev(seq_len(nrow(p)))
      plot(d, y, xlim = range(c(Sys.Date(), d)) + c(-3, 25), ylim = c(0.5, nrow(p) + .5), pch = 18, cex = 1.6, col = "#0f4a5c", yaxt = "n", ylab = "", xlab = "", bty = "n", col.axis = "#5b6b77")
      abline(v = Sys.Date(), col = "#d6336c", lty = 2)
      text(d, y, substr(p$programme_name, 1, 40), pos = 4, cex = 0.75, col = "#1d2b36")
    }, res = 96)
    output$list <- renderDT({
      p <- f(); p <- p[order(p$closes_date == "", p$closes_date), ]
      datatable(data.frame(Programme = p$programme_name, Funder = p$funder, Closes = ifelse(nzchar(p$closes_date), p$closes_date, p$deadline_text),
                           Stage = p$stage, Checked = ifelse(nzchar(p$verified_at), substr(p$verified_at, 1, 10), "not yet")),
                rownames = FALSE, options = list(pageLength = 10, dom = "ftip"))
    })
    output$ics <- downloadHandler(filename = function() "programme_deadlines.ics",
      content = function(file) { e <- calendar_events(f()); writeLines(build_ics(e[grepl("^close-", e$uid), , drop = FALSE]), file, useBytes = TRUE) })
  })
}
