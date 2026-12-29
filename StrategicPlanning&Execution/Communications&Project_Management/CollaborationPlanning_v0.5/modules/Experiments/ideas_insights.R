# ---- module ----------------------------------------------
# id:           ideas_insights
# name:         Ideas and insights
# icon:         lightbulb
# description:  Ideas ranked by evidence and RICE; attach insights (quotes, data, links) with a weight
# packages:     shiny, DT
# -----------------------------------------------------------

ideas_insights_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Ideas are opportunities of type Idea (add them in Portfolio > Opportunities). Attach insights to any ",
         "opportunity: a customer quote, a data point, a competitor move, a link. Weight from -3 (against) to +3 (for). ",
         "Insights count towards the evidence score."),
    layout_columns(col_widths = c(7, 5),
      card("Ranked ideas", DTOutput(ns("ideas"))),
      card("Add an insight",
        selectInput(ns("opp"), "Opportunity", ""),
        textAreaInput(ns("text"), "Insight", rows = 3, width = "100%",
                      placeholder = "e.g. 4 of 6 fleet managers said they would pay for charger uptime alerts"),
        layout_columns(col_widths = c(6, 3, 3),
          textInput(ns("source"), "Source (who, link)"),
          numericInput(ns("weight"), "Weight", 1, min = -3, max = 3, step = 1),
          selectInput(ns("sens"), "Sharing", SENSITIVITY)),
        actionButton(ns("add"), "Add insight", class = "btn-brand"))),
    card("Insights for the chosen opportunity", DTOutput(ns("list"))))
}

ideas_insights_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    ins <- reactive(ctx$read("insights"))

    output$ideas <- renderDT({
      p <- ctx$data$programmes(); p <- p[opp_type_of(p) == "idea", , drop = FALSE]
      i <- ins()
      ev <- evidence_scores(p$programme_id, ctx$read("learning_cards"), i, ctx$read("pocs"), p)
      d <- data.frame(Idea = p$programme_name, Stage = p$stage, RICE = rice_score(p), Evidence = ev,
                      Insights = vapply(p$programme_id, function(x) sum(i$programme_id == x), 0),
                      `Net weight` = vapply(p$programme_id, function(x) sum(num0(i$weight[i$programme_id == x])), 0),
                      check.names = FALSE)
      d <- d[order(-d$Evidence, -ifelse(is.na(d$RICE), -1, d$RICE)), , drop = FALSE]
      datatable(d, rownames = FALSE, options = list(pageLength = 10, dom = "tip"))
    })

    output$list <- renderDT({
      req(input$opp); i <- ins(); i <- i[i$programme_id == input$opp, , drop = FALSE]
      if (ctx$is_partner()) i <- i[sens_of(i$sensitivity) == "shared", , drop = FALSE]
      datatable(data.frame(Insight = i$text, Source = i$source, Weight = i$weight, Sharing = unname(sens_label(i$sensitivity)),
                           By = i$added_by, When = substr(i$added_at, 1, 10)), rownames = FALSE, options = list(dom = "tip"))
    })

    observeEvent(input$add, {
      team_only(ctx)
      if (blank(input$opp) || blank(input$text)) return(showNotification("Choose an opportunity and write the insight.", type = "warning"))
      store_append("insights", data.frame(insight_id = new_id("ins"), programme_id = input$opp, text = input$text,
        source = input$source %||% "", weight = as.character(input$weight %||% 0), sensitivity = input$sens,
        added_by = ctx$user(), added_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      updateTextAreaInput(session, "text", value = ""); ctx$bump()
      showNotification("Insight added.", type = "message")
    })
  })
}
