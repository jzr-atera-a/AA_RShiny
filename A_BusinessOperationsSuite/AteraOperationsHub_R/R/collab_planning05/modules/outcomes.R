# ---- module ----------------------------------------------
# id:           outcomes
# name:         Outcomes
# icon:         trophy
# description:  The result of each bid or project, the score and feedback, and lessons for next time
# packages:     shiny, DT
# -----------------------------------------------------------

outcomes_ui <- function(id) {
  ns <- NS(id)
  tagList(
    layout_columns(col_widths = c(5, 7),
      card("Record an outcome",
        selectInput(ns("opp"), "Opportunity", ""),
        layout_columns(col_widths = c(6, 6),
          selectInput(ns("result"), "Result", c("Won" = "won", "Lost" = "lost", "Withdrawn" = "withdrawn", "Not pursued" = "not pursued", "Completed (project)" = "completed")),
          textInput(ns("score"), "Assessor score (if given)")),
        textAreaInput(ns("feedback"), "Reviewer or customer feedback", rows = 4, width = "100%"),
        textAreaInput(ns("lessons"), "Lessons for next time", rows = 3, width = "100%"),
        checkboxInput(ns("move"), "Move to 8 Learn (or to 7 Deliver if won)", TRUE),
        actionButton(ns("save"), "Save outcome", class = "btn-brand")),
      card("Outcomes", DTOutput(ns("list")))))
}

outcomes_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    output$list <- renderDT({ o <- ctx$read("outcomes"); o <- o[o$programme_id %in% ctx$data$programmes()$programme_id, ]; o <- o[order(o$recorded_at, decreasing = TRUE), ]
      datatable(data.frame(Opportunity = opp_name(o$programme_id, ctx$data$all_programmes()), Result = o$result, Score = o$score, Feedback = o$feedback,
                           Lessons = o$lessons, When = substr(o$recorded_at, 1, 10)), rownames = FALSE, options = list(pageLength = 10, dom = "ftip", scrollX = TRUE)) })
    observeEvent(input$save, { team_only(ctx); req(nzchar(input$opp))
      store_append("outcomes", data.frame(programme_id = input$opp, result = input$result, score = input$score, feedback = input$feedback,
        lessons = input$lessons, recorded_by = ctx$user(), recorded_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      pr <- store_read("projects", fresh = TRUE)
      if (isTRUE(input$opp %in% pr$programme_id)) update_row("projects", "programme_id", input$opp, list(status = if (input$result == "won") "live" else input$result), ctx$user(), "outcome")
      if (isTRUE(input$move)) update_opp(input$opp, list(stage = if (input$result == "won") "Deliver" else "Learn"), ctx$user(), paste("outcome:", input$result))
      notify_event("gate", sprintf("Outcome for %s: %s", opp_name(input$opp), input$result))
      ctx$bump(); showNotification("Outcome saved.", type = "message") })
  })
}
