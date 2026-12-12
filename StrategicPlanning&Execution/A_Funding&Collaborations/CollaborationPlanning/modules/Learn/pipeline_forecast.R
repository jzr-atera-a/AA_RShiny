# ---- module ----------------------------------------------
# id:           pipeline_forecast
# name:         Pipeline forecast
# icon:         chart-area
# description:  Expected income by quarter from bids and commercial ideas, weighted by their chance, and how it changes month by month
# packages:     shiny, plotly, DT
# -----------------------------------------------------------
# Logic in R/forecast.R. Snapshots (forecast_snapshots) are taken once a month when the owner signs in, or by button.

pipeline_forecast_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Each bid counts as its value times its chance of winning (from the Go/no-go tree, or a default for its stage); ",
         "each commercial idea as its possible value times a chance for its status. Won work counts in full. Change a chance in 2 Qualify > Go/no-go tree."),
    uiOutput(ns("kpis")),
    layout_columns(col_widths = c(7, 5),
      card("Expected income by quarter", plotlyOutput(ns("by_q"), height = "330px")),
      card("Weighted pipeline over time", plotlyOutput(ns("trend"), height = "330px"), uiOutput(ns("snap_box")))),
    card("What is in the pipeline", DTOutput(ns("table")), downloadButton(ns("dl"), "Download (.csv)", class = "btn-ghost sm")),
    card("Chances used when no Go/no-go tree is filled in",
      layout_columns(col_widths = c(6, 6),
        tags$table(class = "qs-table", tags$thead(tags$tr(tags$th("Bid stage"), tags$th("Chance"))),
                   tags$tbody(lapply(names(STAGE_CHANCE), function(k) tags$tr(tags$td(k), tags$td(paste0(STAGE_CHANCE[[k]], "%")))))),
        tags$table(class = "qs-table", tags$thead(tags$tr(tags$th("Idea status"), tags$th("Chance"))),
                   tags$tbody(lapply(names(STATUS_CHANCE), function(k) tags$tr(tags$td(k), tags$td(paste0(STATUS_CHANCE[[k]], "%")))))))))
}

pipeline_forecast_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    items <- reactive({
      ctx$data$programmes(); ctx$table("gonogo")(); ctx$table("collab_ideas")(); ctx$data$eligibility()
      f <- forecast_items(); if (ctx$is_partner()) f <- f[f$kind == "Grant" & f$ref_id %in% ctx$programmes()$programme_id, , drop = FALSE]; f
    })
    output$kpis <- renderUI({
      f <- items(); stat <- function(n, l) div(class = "stat", div(class = "stat-n", n), div(class = "stat-l", l))
      sec <- f$probability_pct >= 100
      div(class = "stat-row", stat(fmt_num(sum(f$expected_gbp)), "weighted pipeline (GBP)"), stat(fmt_num(sum(f$value_gbp[!sec])), "if everything open is won (GBP)"),
          stat(fmt_num(sum(f$value_gbp[sec])), "secured (GBP)"), stat(nrow(f), "items"))
    })
    output$by_q <- renderPlotly({
      f <- items(); req(nrow(f) > 0)
      qs <- sort(unique(f$quarter)); qs <- c(setdiff(qs, "No date"), intersect(qs, "No date"))
      t <- expand.grid(quarter = qs, kind = c("Grant", "Commercial"), stringsAsFactors = FALSE)
      t$gbp <- vapply(seq_len(nrow(t)), function(i) sum(f$expected_gbp[f$quarter == t$quarter[i] & f$kind == t$kind[i]]), 1)
      plot_ly(t, x = ~quarter, y = ~gbp, color = ~kind, colors = c(Commercial = "#e3a21a", Grant = "#1a9aa8"), type = "bar",
              hovertemplate = "%{x}<br>%{fullData.name}: GBP %{y:,.0f}<extra></extra>") |>
        layout(barmode = "stack", xaxis = list(title = "", categoryorder = "array", categoryarray = qs), yaxis = list(title = "Expected (GBP)"),
               legend = list(orientation = "h", y = -0.15)) |> config(displayModeBar = FALSE)
    })
    snaps <- reactive(ctx$table("forecast_snapshots")())
    output$trend <- renderPlotly({
      s <- snaps(); req(nrow(s) > 0)
      d <- unique(s$snapshot_date)
      t <- data.frame(date = d, total = vapply(d, function(x) sum(num(s$expected_gbp[s$snapshot_date == x])), 1))
      plot_ly(t, x = ~date, y = ~total, type = "scatter", mode = "lines+markers", line = list(color = "#0f4a5c", width = 3), marker = list(color = "#1a9aa8", size = 9),
              hovertemplate = "%{x}<br>GBP %{y:,.0f}<extra></extra>") |>
        layout(xaxis = list(title = "Snapshot", type = "category"), yaxis = list(title = "Weighted pipeline (GBP)")) |> config(displayModeBar = FALSE)
    })
    output$snap_box <- renderUI({
      s <- ctx$settings()
      tagList(p(class = "small muted", "A snapshot is kept each month. Last: ", s$forecast_last_snapshot %|% "none yet", "."),
              if (ctx$is_owner()) actionButton(ns("snap"), "Take a snapshot now", class = "btn-ghost sm", icon = icon("camera")))
    })
    observeEvent(input$snap, { req(ctx$is_owner()); n <- forecast_snapshot(ctx$user()); ctx$bump()
      showNotification(sprintf("Snapshot saved (%d items).", n), type = "message") })
    output$table <- renderDT({
      f <- items(); f <- f[order(-f$expected_gbp), , drop = FALSE]
      datatable(data.frame(Type = f$kind, Item = f$title, `Stage or status` = f$stage_status, `Value (GBP)` = f$value_gbp, `Chance %` = f$probability_pct,
                           `Expected (GBP)` = f$expected_gbp, Quarter = f$quarter, check.names = FALSE),
                rownames = FALSE, options = list(dom = "ftip", pageLength = 15, scrollX = TRUE)) |>
        formatCurrency(c("Value (GBP)", "Expected (GBP)"), currency = "", digits = 0)
    })
    output$dl <- downloadHandler(filename = function() paste0("pipeline_forecast_", format(Sys.Date(), "%Y%m%d"), ".csv"),
                                 content = function(file) writeLines(csv_text(items()), file, sep = "", useBytes = TRUE))
  })
}
