# modules/timesheets.R -- Project > Records > Timesheets and costs (1.8.0)
# Days against the plan (66 Atera days, 33 a month; 15 operator days), by person, work-package task and month, and the
# cost register (invoices and receipts) against the Q12 budget lines.

timesheets_ui <- function(id) {
  ns <- NS(id)
  tagList(uiOutput(ns("kpis")),
    fluidRow(column(4, section_box("Log time", icon_name = "user-clock",
                      selectInput(ns("role"), "Who", setNames(PROJECT_ROLES$role, paste0(PROJECT_ROLES$person, " (", PROJECT_ROLES$role, ")"))),
                      dateInput(ns("date"), "Day", value = max(min(Sys.Date(), PROJECT_END), PROJECT_START), min = PROJECT_START - 30, max = PROJECT_END + 30),
                      selectInput(ns("task"), "Task", WP_TASKS), numericInput(ns("days"), "Days", 1, 0.5, 1, 0.5), textInput(ns("note"), "Note"),
                      actionButton(ns("add_ts"), "Add", class = "btn-primary", icon = icon("plus"))),
                    section_box("Record a cost", icon_name = "receipt",
                      dateInput(ns("cdate"), "Date", value = max(min(Sys.Date(), PROJECT_END), PROJECT_START)), textInput(ns("supplier"), "Supplier"),
                      selectInput(ns("cat"), "Budget line", setdiff(names(BUDGET_EX_VAT), "Labour")), numericInput(ns("amount"), "Amount, excluding VAT (GBP)", 0, 0),
                      textInput(ns("ref"), "Invoice or receipt reference"), selectInput(ns("ms"), "Milestone", MILESTONES_PLAN$id),
                      actionButton(ns("add_cost"), "Add", class = "btn-primary", icon = icon("plus")))),
             column(8, section_box("Days against the plan", icon_name = "table", tableOutput(ns("summary"))),
                       section_box("Budget against actual (excluding VAT)", icon_name = "pound-sign", tableOutput(ns("bva"))),
                       section_box("Entries", icon_name = "list", DTOutput(ns("entries")), DTOutput(ns("costs")),
                                   actionButton(ns("del"), "Delete the selected entry", icon = icon("trash"))))))
}

timesheets_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    am <- api_manager
    ts <- reactiveVal(store_read("timesheets", list())); cs <- reactiveVal(store_read("cost_register", list()))
    output$kpis <- renderUI({
      s <- timesheet_summary(ts_df(ts())); lab <- PROJECT_ROLES$kind == "labour"
      b <- budget_vs_actual(ts_df(ts()), costs_df(cs()))
      kpi_row(kpi_card("Atera days", sprintf("%.1f / %d", sum(s$`Actual days`[lab]), sum(s$`Plan days`[lab])), "logged / planned", "user-clock", "brand"),
              kpi_card("Operator days", sprintf("%.1f / %d", sum(s$`Actual days`[!lab]), sum(s$`Plan days`[!lab])), "Nexus Nine", "paper-plane", "brand"),
              kpi_card("Spent", gbp0(sum(b$Actual)), sprintf("of %s budget", gbp0(sum(b$Budget))), "pound-sign", if (sum(b$Actual) > sum(b$Budget)) "error" else "ok"),
              kpi_card("Costs recorded", length(cs()), "invoices and receipts", "receipt", "brand"))
    })
    output$summary <- renderTable(timesheet_summary(ts_df(ts())), striped = TRUE, spacing = "s", digits = 1)
    output$bva <- renderTable(budget_vs_actual(ts_df(ts()), costs_df(cs())), striped = TRUE, spacing = "s", digits = 0)
    observeEvent(input$add_ts, {
      r <- PROJECT_ROLES[PROJECT_ROLES$role == input$role, ]
      x <- ts(); x[[length(x) + 1]] <- list(date = format(input$date), person = r$person, role = r$role, task = input$task, days = input$days, note = input$note, by = am$who())
      ts(x); store_write("timesheets", x); audit_log("timesheet_add", r$person, detail = sprintf("%s %.1f d %s", input$date, input$days, input$task))
    })
    observeEvent(input$add_cost, {
      if (!nzchar(trimws(input$supplier)) || !(input$amount > 0)) { showNotification("Supplier and an amount, please", type = "warning"); return() }
      x <- cs(); x[[length(x) + 1]] <- list(date = format(input$cdate), supplier = trimws(input$supplier), category = input$cat, amount_ex_vat = input$amount,
                                             reference = trimws(input$ref), milestone = input$ms, by = am$who())
      cs(x); store_write("cost_register", x); audit_log("cost_add", input$supplier, detail = sprintf("%s GBP %.2f", input$cat, input$amount))
    })
    output$entries <- renderDT({ d <- ts_df(ts()); datatable(d, rownames = FALSE, selection = "single", caption = "Timesheet", options = list(dom = "tp", pageLength = 8, order = list(list(0, "desc")))) })
    output$costs <- renderDT({ d <- costs_df(cs()); datatable(d, rownames = FALSE, selection = "single", caption = "Cost register", options = list(dom = "tp", pageLength = 8)) })
    observeEvent(input$del, {
      if (length(input$entries_rows_selected)) { x <- ts(); x[[input$entries_rows_selected]] <- NULL; ts(x); store_write("timesheets", x) }
      else if (length(input$costs_rows_selected)) { x <- cs(); x[[input$costs_rows_selected]] <- NULL; cs(x); store_write("cost_register", x) }
      else showNotification("Select an entry first", type = "warning")
    })
  })
}
