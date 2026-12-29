# ---- module ----------------------------------------------
# id:           spend_profile
# name:         Spend against profile
# icon:         sterling-sign
# description:  Planned and actual spend by quarter and cost category, with the gap
# packages:     shiny, DT
# -----------------------------------------------------------


spend_profile_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL, selectInput(ns("opp"), "Grant or project", ""), uiOutput(ns("totals"))),
    layout_columns(col_widths = c(4, 8),
      card("Add or update a line",
        textInput(ns("period"), "Quarter (e.g. 2027-Q1)"),
        selectInput(ns("cat"), "Category", COST_CATEGORIES),
        layout_columns(col_widths = c(6, 6), numericInput(ns("plan"), "Planned GBP", 0, min = 0), numericInput(ns("act"), "Actual GBP", 0, min = 0)),
        textInput(ns("note"), "Note", width = "100%"),
        actionButton(ns("save"), "Save", class = "btn-brand")),
      card("By quarter", DTOutput(ns("table")))))
}

spend_profile_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    lines <- reactive({ s <- latest_by(ctx$read("spend"), c("programme_id", "period", "category")); s[s$programme_id == input$opp, , drop = FALSE] })
    output$totals <- renderUI({
      s <- lines(); req(nrow(s))
      pl <- sum(num0(s$planned_gbp)); ac <- sum(num0(s$actual_gbp)); gap <- if (pl > 0) round(100 * (ac - pl) / pl) else 0
      div(class = "stat-row",
          div(class = "stat", div(class = "stat-n", format(pl, big.mark = ",")), div(class = "stat-l", "GBP planned")),
          div(class = "stat", div(class = "stat-n", format(ac, big.mark = ",")), div(class = "stat-l", "GBP spent")),
          div(class = "stat", div(class = "stat-n", paste0(gap, "%")), div(class = "stat-l", "over (+) or under (-) plan")),
          div(class = "stat", div(class = "stat-n", length(unique(s$period))), div(class = "stat-l", "quarters")))
    })
    output$table <- renderDT({
      s <- lines(); s <- s[order(s$period, s$category), , drop = FALSE]
      d <- data.frame(Quarter = s$period, Category = s$category, Planned = num0(s$planned_gbp), Actual = num0(s$actual_gbp))
      d$Gap <- d$Actual - d$Planned
      datatable(d, rownames = FALSE, options = list(pageLength = 20, dom = "tip")) |>
        formatStyle("Gap", color = styleInterval(c(-0.5, 0.5), c("#2f9e6e", "#5b6b77", "#d6336c")))
    })
    observeEvent(input$save, {
      team_only(ctx)
      if (blank(input$opp) || !grepl("^\\d{4}-Q[1-4]$", input$period)) return(showNotification("Choose a project and give the quarter as 2027-Q1.", type = "warning"))
      store_append("spend", data.frame(spend_id = new_id("sp"), programme_id = input$opp, period = input$period, category = input$cat,
        planned_gbp = as.character(input$plan %||% 0), actual_gbp = as.character(input$act %||% 0), note = input$note %||% "",
        updated_by = ctx$user(), updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("Saved.", type = "message")
    })
  })
}
