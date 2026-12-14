# modules/AV Development/av_route_preview.R
# AV Development > Simulation Testing > Route Preview: quality scoring of every scenario + the estimated incident profile.

av_route_preview_ui <- function(id) {
  ns <- NS(id)
  tagList(
    fluidRow(
      box(title = "Trajectory Quality Scoring", status = "primary", solidHeader = TRUE, width = 12,
        uiOutput(ns("empty")),
        plotly::plotlyOutput(ns("chart"), height = "340px"),
        p(class = "text-muted", "Each dot is one scenario, placed by its traffic condition and its 0-100 quality score. Hover a dot for its details. Bands: GREEN 70+, AMBER 50-69, RED below 50."),
        diagram_save_ui(ns("save_chart"), formats = c("html", "pdf", "png", "jpg", "svg", "csv"), title = "Save chart"))
    ),
    fluidRow(
      box(title = "Quality Analysis", status = "info", solidHeader = TRUE, width = 6, uiOutput(ns("analysis"))),
      box(title = "Incident Estimate", status = "warning", solidHeader = TRUE, width = 6,
        p(class = "text-muted", "Expected incidents across all scenarios, estimated from their distance, traffic and weather. This is a planning model, not detections from a drive."),
        tableOutput(ns("incidents")))
    ),
    fluidRow(box(title = "Detailed Analysis", status = "primary", solidHeader = TRUE, width = 12, uiOutput(ns("details"))))
  )
}

av_route_preview_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    st <- av_state(session)
    counts <- reactive({
      d <- av_sc_table(st$scenarios)
      if (is.null(d)) return(NULL)
      g <- sum(d$av_readiness == "GREEN"); a <- sum(d$av_readiness == "AMBER"); r <- sum(d$av_readiness == "RED"); n <- nrow(d)
      list(d = d, n = n, g = g, a = a, r = r, rec = if (g >= n * 0.7) "✓ Route is AV-ready for deployment" else if (a > r) "⚠ Route needs optimization" else "❌ Route not ready for AV deployment")
    })
    pct <- function(x, n) sprintf("%.1f", 100 * x / n)
    output$empty <- renderUI(if (is.null(counts())) p(style = "padding:30px; text-align:center;", "No scenarios available"))
    chart <- reactive({ req(counts()); av_quality_plot(st$scenarios) })
    output$chart <- plotly::renderPlotly(chart())
    diagram_save_server("save_chart", tab_id = "av_route_preview", target = session$ns("chart"), kind = "plotly", spec = function() {
      k <- isolate(counts())
      if (is.null(k)) return(list(ready = FALSE, why = "No scenarios yet."))
      list(title = "Route Quality Scoring", subtitle = sprintf("%d scenario(s): %d GREEN, %d AMBER, %d RED. %s", k$n, k$g, k$a, k$r, k$rec),
           plot = isolate(chart()), data = k$d)
    })
    output$analysis <- renderUI({
      k <- counts(); if (is.null(k)) return(p("No scenarios to analyze"))
      bar <- function(label, n, col) tags$div(style = "display:flex; align-items:center; gap:8px; margin:4px 0;",
        tags$b(style = sprintf("width:96px; color:%s;", av_readiness_colour(col)), label),
        tags$div(style = "flex:1; background:#eee; height:10px; border-radius:5px;",
                 tags$div(style = sprintf("width:%s%%; background:%s; height:10px; border-radius:5px;", pct(n, k$n), av_readiness_colour(col)))),
        tags$span(style = "width:150px; font-size:12.5px;", sprintf("%d scenarios (%s%%)", n, pct(n, k$n))))
      tagList(tags$b("Quality Distribution"), bar("\U0001F7E2 GREEN", k$g, "GREEN"), bar("\U0001F7E0 AMBER", k$a, "AMBER"), bar("\U0001F534 RED", k$r, "RED"),
              tags$hr(), tags$b(paste("Recommendation:", k$rec)))
    })
    output$incidents <- renderTable({ req(counts()); av_incidents(st$scenarios) }, striped = TRUE, bordered = TRUE, digits = 0)
    output$details <- renderUI({
      k <- counts()
      if (is.null(k)) return(av_mono("No scenario data available for preview analysis"))
      inc <- av_incidents(st$scenarios)
      av_mono(paste0("ROUTE PREVIEW ANALYSIS\n", AV_RULE, "\n\nQUALITY SCORE SUMMARY:\n  Total Scenarios Tested: ", k$n,
        "\n  Green (Ready): ", k$g, " (", pct(k$g, k$n), "%)\n  Amber (Caution): ", k$a, " (", pct(k$a, k$n), "%)\n  Red (Not Ready): ", k$r, " (", pct(k$r, k$n), "%)\n\n",
        "TRAJECTORY QUALITY METRICS:\n  Average Quality Score: ", sprintf("%.2f", (k$g * 3 + k$a * 2 + k$r) / k$n), "/3\n  Average Points: ", sprintf("%.1f", mean(k$d$score)),
        "/100\n  Success Rate: ", pct(k$g, k$n), "%\n  Risk Profile: ",
        if (k$r > 0) "HIGH - Critical failures detected" else if (k$a > k$n * 0.3) "MODERATE - Review recommended" else "LOW - Safe for deployment",
        "\n\nINCIDENT ESTIMATE (model):\n  Total Incidents Expected: ", sum(inc$Count), "\n",
        paste(sprintf("  %s (%s): %d", inc$Type, inc$Severity, as.integer(inc$Count)), collapse = "\n"), "\n\nDEPLOYMENT RECOMMENDATION:\n",
        if (k$g >= k$n * 0.7) "✓ APPROVED FOR AV DEPLOYMENT\n  Route is suitable for autonomous vehicle testing\n"
        else if (k$a > k$r) "⚠ CONDITIONAL DEPLOYMENT\n  Route needs optimization in specific conditions\n"
        else "❌ NOT RECOMMENDED FOR DEPLOYMENT\n  Route requires significant modifications\n",
        "\nNEXT STEPS:\n1. Review the scenarios scored AMBER or RED\n2. Address the conditions behind them\n3. Re-test route with updated parameters\n4. Proceed to Advanced Visualization for the trajectory views\n"))
    })
  })
}
