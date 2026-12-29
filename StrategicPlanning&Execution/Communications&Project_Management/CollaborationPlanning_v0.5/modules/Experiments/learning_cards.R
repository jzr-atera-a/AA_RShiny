# ---- module ----------------------------------------------
# id:           learning_cards
# name:         Learning cards
# icon:         graduation-cap
# description:  What was observed, what it means, and the decision: continue, change or stop
# packages:     shiny, DT
# -----------------------------------------------------------

learning_cards_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card("New learning card",
      selectInput(ns("test"), "Test card", ""),
      uiOutput(ns("test_info")),
      textAreaInput(ns("obs"), "We observed...", rows = 2, width = "100%"),
      textAreaInput(ns("learn"), "From that we learned...", rows = 2, width = "100%"),
      layout_columns(col_widths = c(4, 4, 4),
        selectInput(ns("result"), "Result", c("Validated" = "validated", "Invalidated" = "invalidated", "Inconclusive" = "inconclusive")),
        selectInput(ns("decision"), "Therefore we will...", c("Continue" = "continue", "Change direction" = "change", "Stop" = "stop")),
        sliderInput(ns("strength"), "Evidence strength", 1, 5, 3, step = 1)),
      actionButton(ns("add"), "Save learning card", class = "btn-brand")),
    card("Learning cards", DTOutput(ns("cards"))))
}

learning_cards_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    tests <- reactive({ t <- ctx$read("test_cards"); t[t$programme_id %in% ctx$data$programmes()$programme_id, , drop = FALSE] })
    observe({
      t <- tests()
      ch <- if (nrow(t)) choices_of(t$test_id, paste0(opp_name(t$programme_id, ctx$data$all_programmes()), ": ", substr(t$hypothesis, 1, 60))) else character(0)
      updateSelectInput(session, "test", choices = c("Choose..." = "", ch), selected = isolate(input$test))
    })
    observeEvent(input$test, {
      e <- EXPERIMENT_LIBRARY$evidence[match(tests()$experiment_type[tests()$test_id == input$test], EXPERIMENT_LIBRARY$type)]
      if (length(e) && !is.na(e)) updateSliderInput(session, "strength", value = e)
    })
    output$test_info <- renderUI({
      t <- tests(); r <- t[t$test_id == input$test, , drop = FALSE]; req(nrow(r))
      p(class = "small muted", tags$b("Right if: "), r$criteria, " (", r$experiment_type, ")")
    })
    output$cards <- renderDT({
      l <- ctx$read("learning_cards"); l <- l[l$programme_id %in% ctx$data$programmes()$programme_id, , drop = FALSE]
      l <- l[order(l$created_at, decreasing = TRUE), , drop = FALSE]
      datatable(data.frame(Opportunity = opp_name(l$programme_id, ctx$data$all_programmes()), Observed = l$observation,
                           Learned = l$learning, Result = l$result, Decision = l$decision, Strength = l$evidence_strength,
                           When = substr(l$created_at, 1, 10)), rownames = FALSE, options = list(pageLength = 10, dom = "ftip", scrollX = TRUE))
    })
    observeEvent(input$add, {
      team_only(ctx)
      t <- tests(); r <- t[t$test_id == input$test, , drop = FALSE]
      if (!nrow(r) || blank(input$obs) || blank(input$learn)) return(showNotification("Choose a test and fill in what you observed and learned.", type = "warning"))
      store_append("learning_cards", data.frame(learning_id = new_id("learn"), test_id = r$test_id, programme_id = r$programme_id,
        observation = input$obs, learning = input$learn, result = input$result, decision = input$decision,
        evidence_strength = as.character(input$strength), created_by = ctx$user(), created_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      update_row("test_cards", "test_id", r$test_id, list(status = "done"), ctx$user(), "test done")
      for (k in c("obs", "learn")) updateTextAreaInput(session, k, value = "")
      ctx$bump(); showNotification("Learning card saved; the test is marked done.", type = "message")
    })
  })
}
