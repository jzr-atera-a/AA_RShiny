# modules/Cloud & Data/cloud_costs.R
# Cloud & Data > Costs & Savings > Costs: from the Cloud Billing export table in BigQuery (found by itself if empty):
# this month so far, straight-line forecast, last month, budget, last 30 days, by month / service / project / item.

cloud_costs_ui <- function(id) {
  ns <- NS(id)
  tagList(
    box(title = "Billing export", status = "primary", solidHeader = TRUE, width = 12,
      p("Costs come from the Cloud Billing export table in BigQuery (found by itself if empty). One query reads 6 months."),
      fluidRow(column(8, textInput(ns("table"), "Billing table (project.dataset.gcp_billing_export_...)", width = "100%")),
               column(4, numericInput(ns("budget"), "Monthly budget (alert above it)", value = 0, min = 0))),
      actionButton(ns("refresh"), "Refresh costs", icon = icon("rotate"), class = "btn-success"),
      uiOutput(ns("status"))),
    box(title = "Cost report", status = "info", solidHeader = TRUE, width = 12,
      tags$div(id = ns("report"), style = "background:#fff;padding:8px",
        uiOutput(ns("tiles")),
        plotly::plotlyOutput(ns("daily"), height = "260px"),
        fluidRow(column(6, h4("By month"), uiOutput(ns("by_month"))), column(6, h4("This month by service"), uiOutput(ns("by_service")))),
        fluidRow(column(6, h4("This month by project"), uiOutput(ns("by_project"))), column(6, h4("Top 10 items this month"), uiOutput(ns("by_sku"))))),
      diagram_save_ui(ns("save_report"), formats = c("html", DIAGRAM_IMAGE_FORMATS, "csv"), title = "Save cost report")))
}

cloud_costs_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    cs <- cloud_state(session)
    s0 <- cloud_settings(); updateTextInput(session, "table", value = s0$billing_table %||% ""); updateNumericInput(session, "budget", value = s0$budget %||% 0)
    observeEvent(input$refresh, withProgress(message = "Reading the costs...", {
      pr <- cloud_project(api_manager); tb <- trimws(input$table %||% "")
      cloud_save(budget = as.numeric(input$budget %||% 0))
      cloud_run(cs, "costs", function() {
        if (!nzchar(tb)) {
          f <- gcp_find_billing_tables(pr)
          if (!length(f)) stop("No billing export table found in ", pr, ": switch on Billing > Billing export > BigQuery export (see Overview > One-time setup).")
          tb <<- f[1]; updateTextInput(session, "table", value = tb)
        }
        cloud_save(billing_table = tb)
        cs$costs <- gcp_costs(pr, tb)
      })
      cs$tick <- cs$tick + 1
    }))
    output$status <- renderUI(cloud_part_status(cs, "costs"))
    sm <- reactive(gcp_cost_summary(cs$costs))
    money <- function(v) cloud_money(v, sm()$currency %||% "")
    output$tiles <- renderUI({
      s <- sm(); if (is.null(s)) return(tags$div(class = "text-muted", "Press \"Refresh costs\"."))
      b <- cloud_settings()$budget %||% 0
      fluidRow(cloud_tile("This month so far", money(s$month_to_date)),
               cloud_tile("Forecast", money(s$forecast), if (b > 0 && s$forecast > b) "#C62828" else "#008A82"),
               cloud_tile("Last month", money(s$last_month)), cloud_tile("Budget", if (b > 0) money(b) else "not set"))
    })
    output$daily <- plotly::renderPlotly({
      s <- sm(); req(s)
      plotly::plot_ly(x = names(s$daily), y = unname(s$daily), type = "bar", marker = list(color = "#008A82")) |>
        plotly::layout(title = list(text = "Last 30 days", font = list(size = 13)), xaxis = list(title = ""), yaxis = list(title = s$currency), margin = list(t = 40))
    })
    output$by_month <- renderUI({ s <- sm(); req(s); x <- s$by_month; names(x) <- paste0(substr(names(x), 1, 4), "-", substr(names(x), 5, 6)); cloud_hbars(x, money, 6) })
    output$by_service <- renderUI({ s <- sm(); req(s); cloud_hbars(s$by_service, money) })
    output$by_project <- renderUI({ s <- sm(); req(s); cloud_hbars(s$by_project, money) })
    output$by_sku <- renderUI({ s <- sm(); req(s); cloud_hbars(s$by_sku, money) })
    diagram_save_server("save_report", tab_id = id, target = session$ns("report"), kind = "html", spec = function() {
      s <- isolate(sm()); if (is.null(s)) return(list(ready = FALSE, why = "Refresh the costs first."))
      part <- function(sec, x) if (length(x)) data.frame(Section = sec, Item = names(x), Value = vapply(x, money, ""), stringsAsFactors = FALSE)
      list(title = paste("Google Cloud costs -", cloud_project(api_manager)), subtitle = paste("Net cost in", s$currency),
           data = rbind(data.frame(Section = "Summary", Item = c("This month so far", "Forecast", "Last month"), Value = c(money(s$month_to_date), money(s$forecast), money(s$last_month))),
                        part("Last 30 days", s$daily), part("By month", s$by_month), part("This month by service", s$by_service),
                        part("This month by project", s$by_project), part("Top items this month", s$by_sku)))
    })
  })
}
