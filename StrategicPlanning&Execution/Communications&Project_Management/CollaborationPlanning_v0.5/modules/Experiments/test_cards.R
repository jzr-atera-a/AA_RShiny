# ---- module ----------------------------------------------
# id:           test_cards
# name:         Test cards
# icon:         vial
# description:  State what must be true, how it will be tested, what is measured, and what counts as success
# packages:     shiny, DT
# -----------------------------------------------------------

test_cards_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card("New test card",
      layout_columns(col_widths = c(6, 6),
        selectInput(ns("opp"), "Opportunity (idea, technology, project...)", ""),
        selectInput(ns("type"), "Experiment type", EXPERIMENT_LIBRARY$type)),
      uiOutput(ns("type_hint")),
      textAreaInput(ns("hyp"), "We believe that...", rows = 2, width = "100%"),
      textAreaInput(ns("test"), "To verify that, we will...", rows = 2, width = "100%"),
      layout_columns(col_widths = c(6, 6),
        textInput(ns("metric"), "And measure...", width = "100%"),
        textInput(ns("criteria"), "We are right if...", width = "100%", placeholder = "e.g. at least 3 of 10 sign a letter of intent")),
      layout_columns(col_widths = c(3, 3, 3, 3),
        dateInput(ns("start"), "Start", Sys.Date()), dateInput(ns("end"), "End", Sys.Date() + 21),
        numericInput(ns("cost"), "Cost (GBP)", 0, min = 0), textInput(ns("owner"), "Owner (email)")),
      actionButton(ns("add"), "Save test card", class = "btn-brand")),
    card("Test cards", DTOutput(ns("cards")), uiOutput(ns("status_box"))))
}

test_cards_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    observe(updateTextInput(session, "owner", value = ctx$user()))
    output$type_hint <- renderUI({
      e <- EXPERIMENT_LIBRARY[EXPERIMENT_LIBRARY$type == input$type, ]; req(nrow(e))
      p(class = "small muted", "Shows: ", e$shows, ". Cost ", tolower(e$cost), ", set-up in ", tolower(e$setup),
        ", runs for ", tolower(e$run), ". Evidence strength ", e$evidence, " of 5.")
    })
    cards <- reactive({
      t <- ctx$read("test_cards"); t <- t[t$programme_id %in% ctx$data$programmes()$programme_id, , drop = FALSE]
      t[order(t$created_at, decreasing = TRUE), , drop = FALSE]
    })
    output$cards <- renderDT({
      t <- cards(); lc <- ctx$read("learning_cards")
      d <- data.frame(Opportunity = opp_name(t$programme_id, ctx$data$all_programmes()), `We believe` = t$hypothesis,
                      Test = t$experiment_type, `Right if` = t$criteria, Ends = t$end_date, Owner = t$owner, Status = t$status,
                      Learning = ifelse(t$test_id %in% lc$test_id, "yes", ifelse(t$end_date < today_chr() & t$status != "done", "overdue", "")),
                      check.names = FALSE)
      datatable(d, rownames = FALSE, selection = "single", options = list(pageLength = 10, dom = "ftip", scrollX = TRUE))
    })
    picked <- reactive({ i <- input$cards_rows_selected; if (length(i)) cards()[i, , drop = FALSE] else NULL })
    output$status_box <- renderUI({
      r <- picked(); req(r); req(!ctx$is_partner())
      div(class = "btn-row", selectInput(ns("new_status"), "Status", c("planned", "running", "done"), selected = r$status, width = "180px"),
          actionButton(ns("set_status"), "Update", class = "btn-ghost"),
          span(class = "small muted", "Write what happened in Learning cards."))
    })
    observeEvent(input$set_status, {
      team_only(ctx); r <- picked(); req(r)
      update_row("test_cards", "test_id", r$test_id, list(status = input$new_status), ctx$user(), "test status")
      ctx$bump()
    })
    observeEvent(input$add, {
      team_only(ctx)
      if (blank(input$opp) || blank(input$hyp) || blank(input$criteria)) return(showNotification("Fill in the opportunity, the belief and 'we are right if'.", type = "warning"))
      store_append("test_cards", data.frame(test_id = new_id("test"), programme_id = input$opp, hypothesis = input$hyp,
        test = input$test, metric = input$metric, criteria = input$criteria, experiment_type = input$type,
        cost_gbp = as.character(input$cost %||% 0), start_date = format(input$start), end_date = format(input$end),
        owner = tolower(trimws(input$owner)), status = "planned", created_by = ctx$user(), created_at = now_ts(),
        updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      for (k in c("hyp", "test")) updateTextAreaInput(session, k, value = "")
      ctx$bump(); showNotification("Test card saved.", type = "message")
    })
  })
}
