# ---- module ----------------------------------------------
# id:           budget
# name:         Budget by partner
# icon:         sterling-sign
# description:  Costs by partner and category, the grant each partner claims, and checks against the programme's limits
# packages:     shiny, DT
# -----------------------------------------------------------

budget_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL, selectInput(ns("opp"), "Project", ""), uiOutput(ns("checks")), DTOutput(ns("summary"))),
    layout_columns(col_widths = c(5, 7),
      card("Add a cost line",
        layout_columns(col_widths = c(6, 6), textInput(ns("partner"), "Partner organisation", "Our company"), selectInput(ns("cat"), "Category", COST_CATEGORIES)),
        layout_columns(col_widths = c(6, 6), numericInput(ns("amt"), "Cost (GBP)", 0, min = 0, step = 500), numericInput(ns("rate"), "Funding rate %", 70, min = 0, max = 100)),
        textInput(ns("note"), "Note", width = "100%"),
        actionButton(ns("add"), "Add", class = "btn-brand")),
      card("Lines", DTOutput(ns("lines")), actionButton(ns("del"), "Remove selected line", class = "btn-ghost sm"))))
}

budget_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", projects_only(ctx$data$programmes())))   # 1.4.82: a project starts at Decide
    lines <- reactive({ b <- latest_by(ctx$read("budget"), "budget_id"); b[b$programme_id == input$opp & b$category != "deleted", , drop = FALSE] })
    observeEvent(input$opp, { p <- ctx$data$programmes(); r <- num0(p$funding_rate_pct[p$programme_id == input$opp]); if (isTRUE(r[1] > 0)) updateNumericInput(session, "rate", value = r[1]) })
    summ <- reactive({ b <- lines(); if (!nrow(b)) return(data.frame())
      b$grant <- num0(b$amount_gbp) * num0(b$funded_pct) / 100
      b$cost <- num0(b$amount_gbp); b$partner[!nzchar(b$partner %||% "")] <- "(not set)"
      a <- data.frame(partner = sort(unique(b$partner)), stringsAsFactors = FALSE)
      a$cost <- as.numeric(tapply(b$cost, b$partner, sum)[a$partner]); a$grant <- as.numeric(tapply(b$grant, b$partner, sum)[a$partner])
      a$share <- if (sum(a$cost) > 0) round(100 * a$cost / sum(a$cost)) else 0; a })
    output$summary <- renderDT({ a <- summ(); req(nrow(a))
      datatable(data.frame(Partner = a$partner, `Cost GBP` = num0(a$cost), `Grant GBP` = round(num0(a$grant)), `Share of cost %` = a$share, check.names = FALSE),
                rownames = FALSE, options = list(dom = "t")) })
    output$checks <- renderUI({ a <- summ(); req(nrow(a)); p <- ctx$data$programmes(); r <- p[p$programme_id == input$opp, ]
      mx <- c(num0(r$max_gbp), 0)[1]; g <- sum(a$grant)
      c <- latest_by(ctx$read("consortium"), c("programme_id", "email")); c <- c[c$programme_id == input$opp & nzchar(c$budget_share_pct) & c$status != "declined", ]
      tagList(div(class = "stat-row",
          div(class = "stat", div(class = "stat-n", format(sum(a$cost), big.mark = ",")), div(class = "stat-l", "GBP total cost")),
          div(class = "stat", div(class = "stat-n", format(round(g), big.mark = ",")), div(class = "stat-l", "GBP grant asked")),
          div(class = "stat", div(class = "stat-n", if (mx > 0) format(mx, big.mark = ",") else "-"), div(class = "stat-l", "GBP programme maximum")),
          div(class = "stat", div(class = "stat-n", nrow(a)), div(class = "stat-l", "partners"))),
        if (mx > 0 && g > mx) note("bad", "The grant asked is above the programme maximum."),
        if (nrow(c)) note("info", "Consortium budget shares agreed: ", paste0(c$email, " ", c$budget_share_pct, "%", collapse = "; ")))
    })
    output$lines <- renderDT(datatable(data.frame(Partner = lines()$partner, Category = lines()$category, `GBP` = lines()$amount_gbp, `Rate %` = lines()$funded_pct,
      Note = lines()$note, check.names = FALSE), rownames = FALSE, selection = "single", options = list(pageLength = 10, dom = "tip")))
    observeEvent(input$add, { team_only(ctx); req(nzchar(input$opp))
      store_append("budget", data.frame(budget_id = new_id("bud"), programme_id = input$opp, partner = input$partner, category = input$cat,
        amount_gbp = as.character(input$amt %||% 0), funded_pct = as.character(input$rate %||% 0), note = input$note %||% "", updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump() })
    observeEvent(input$del, { team_only(ctx); i <- input$lines_rows_selected; req(length(i)); r <- lines()[i, ]; r$category <- "deleted"; r$updated_at <- now_ts()
      store_append("budget", r, user = ctx$user()); ctx$bump() })
  })
}
