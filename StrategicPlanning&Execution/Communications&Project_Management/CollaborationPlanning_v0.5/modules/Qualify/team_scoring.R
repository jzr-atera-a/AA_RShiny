# ---- module ----------------------------------------------
# id:           team_scoring
# name:         Team scoring
# icon:         star-half-stroke
# description:  Each person scores alignment, interest and capability (1 to 5) and picks a stance
# packages:     shiny
# -----------------------------------------------------------

team_scoring_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Score on your own first. Others' scores are hidden until you add yours, so early views don't sway the team. ",
         "Fit score (0 to 100) uses the weights in Admin > General settings."),
    layout_columns(col_widths = c(6, 6),
      card("Your score",
        selectInput(ns("opp"), "Opportunity", ""),
        uiOutput(ns("about")),
        sliderInput(ns("a"), "Alignment with our strategy", 1, 5, 3, step = 1),
        sliderInput(ns("i"), "Our interest", 1, 5, 3, step = 1),
        sliderInput(ns("c"), "Our capability to deliver", 1, 5, 3, step = 1),
        radioButtons(ns("stance"), "Stance", c("Lead" = "lead", "Partner" = "partner", "Watch" = "watch", "Pass" = "pass"), inline = TRUE),
        textInput(ns("note"), "Note", width = "100%"),
        div(class = "btn-row", actionButton(ns("save"), "Save my score", class = "btn-brand"), textOutput(ns("preview"), inline = TRUE))),
      card("Team view", uiOutput(ns("team")))))
}

team_scoring_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    pri <- reactive(latest_by(ctx$read("priorities"), c("email", "programme_id")))
    observeEvent(input$opp, {
      m <- pri(); m <- m[m$programme_id == input$opp & tolower(m$email) == tolower(ctx$user()), , drop = FALSE]
      if (nrow(m)) { updateSliderInput(session, "a", value = num0(m$alignment)); updateSliderInput(session, "i", value = num0(m$interest))
        updateSliderInput(session, "c", value = num0(m$capability)); updateRadioButtons(session, "stance", selected = m$stance[1]); updateTextInput(session, "note", value = m$note) }
    })
    output$about <- renderUI({ p <- ctx$data$programmes(); r <- p[p$programme_id == input$opp, ]; req(nrow(r))
      p(class = "small muted", r$summary %||% "", if (!blank(r$closes_date)) paste(" Closes", r$closes_date), elig_badge(eligibility_status(r$programme_id))) })
    output$preview <- renderText(paste("Your fit score:", calc_fit(input$a, input$i, input$c, ctx$settings())))
    output$team <- renderUI({
      req(input$opp); m <- pri(); m <- m[m$programme_id == input$opp, , drop = FALSE]
      mine <- any(tolower(m$email) == tolower(ctx$user()))
      if (is_true(ctx$settings()$blind_input) && !mine) return(p(class = "muted", sprintf("%d person(s) have scored. Add your score to see theirs.", nrow(m))))
      if (!nrow(m)) return(p(class = "muted", "No scores yet."))
      m$fit <- calc_fit(m$alignment, m$interest, m$capability, ctx$settings())
      tagList(div(class = "stat-row",
                  div(class = "stat", div(class = "stat-n", round(mean(m$fit))), div(class = "stat-l", "team fit")),
                  div(class = "stat", div(class = "stat-n", nrow(m)), div(class = "stat-l", "scorers")),
                  div(class = "stat", div(class = "stat-n", sum(m$stance %in% c("lead", "partner"))), div(class = "stat-l", "lead or partner")),
                  div(class = "stat", div(class = "stat-n", sum(m$stance == "pass")), div(class = "stat-l", "pass"))),
              tags$table(class = "qs-table", tags$thead(tags$tr(tags$th("Who"), tags$th("A"), tags$th("I"), tags$th("C"), tags$th("Fit"), tags$th("Stance"), tags$th("Note"))),
                tags$tbody(lapply(seq_len(nrow(m)), function(k) tags$tr(tags$td(m$email[k]), tags$td(m$alignment[k]), tags$td(m$interest[k]), tags$td(m$capability[k]),
                                                                       tags$td(m$fit[k]), tags$td(m$stance[k]), tags$td(m$note[k]))))))
    })
    observeEvent(input$save, {
      team_only(ctx); req(nzchar(input$opp))
      store_append("priorities", data.frame(email = ctx$user(), programme_id = input$opp, alignment = as.character(input$a), interest = as.character(input$i),
        capability = as.character(input$c), stance = input$stance, note = input$note %||% "", updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("Score saved.", type = "message")
    })
  })
}
