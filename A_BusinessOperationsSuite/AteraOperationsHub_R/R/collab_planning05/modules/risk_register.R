# ---- module ----------------------------------------------
# id:           risk_register
# name:         Risk register
# icon:         triangle-exclamation
# description:  Risks with cause, effect, likelihood x impact score, owner and mitigation, highest first
# packages:     shiny, DT
# -----------------------------------------------------------

risk_register_ui <- function(id) {
  ns <- NS(id)
  tagList(
    card(NULL, selectInput(ns("opp"), "Project", ""), DTOutput(ns("list"))),
    card("Add or update a risk",
      textInput(ns("risk"), "Risk", width = "100%"),
      layout_columns(col_widths = c(6, 6), textInput(ns("cause"), "Cause", width = "100%"), textInput(ns("effect"), "Effect", width = "100%")),
      layout_columns(col_widths = c(3, 3, 3, 3),
        sliderInput(ns("l"), "Likelihood", 1, 5, 3, step = 1), sliderInput(ns("i"), "Impact", 1, 5, 3, step = 1),
        textInput(ns("owner"), "Owner (email)"), selectInput(ns("status"), "Status", c("Open" = "open", "Reducing" = "reducing", "Closed" = "closed"))),
      textAreaInput(ns("mit"), "Mitigation", rows = 2, width = "100%"),
      actionButton(ns("save"), "Save risk", class = "btn-brand")))
}

risk_register_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", projects_only(ctx$data$programmes())))   # 1.4.82: a project starts at Decide
    risks <- reactive({ r <- latest_by(ctx$read("risks"), "risk_id"); r <- r[r$programme_id == input$opp, , drop = FALSE]
      r$score <- num0(r$likelihood) * num0(r$impact); r[order(-r$score), , drop = FALSE] })
    output$list <- renderDT({ r <- risks()
      datatable(data.frame(Score = r$score, Risk = r$risk, Cause = r$cause, Effect = r$effect, L = r$likelihood, I = r$impact,
                           Owner = r$owner_email, Mitigation = r$mitigation, Status = r$status), rownames = FALSE, selection = "single",
                options = list(pageLength = 10, dom = "tip", scrollX = TRUE)) |>
        formatStyle("Score", backgroundColor = styleInterval(c(6, 14), c("#e7f5ee", "#fdf3dc", "#fbe3eb")), fontWeight = "bold") })
    observeEvent(input$list_rows_selected, { r <- risks()[input$list_rows_selected, ]
      updateTextInput(session, "risk", value = r$risk); updateTextInput(session, "cause", value = r$cause); updateTextInput(session, "effect", value = r$effect)
      updateSliderInput(session, "l", value = num0(r$likelihood)); updateSliderInput(session, "i", value = num0(r$impact))
      updateTextInput(session, "owner", value = r$owner_email); updateSelectInput(session, "status", selected = r$status); updateTextAreaInput(session, "mit", value = r$mitigation) })
    observeEvent(input$save, { team_only(ctx); req(nzchar(input$opp)); if (blank(input$risk)) return(showNotification("Describe the risk.", type = "warning"))
      sel <- input$list_rows_selected
      store_append("risks", data.frame(risk_id = if (length(sel)) risks()$risk_id[sel] else new_id("risk"), programme_id = input$opp, risk = input$risk,
        cause = input$cause, effect = input$effect, likelihood = as.character(input$l), impact = as.character(input$i), owner_email = tolower(trimws(input$owner)),
        mitigation = input$mit, status = input$status, updated_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("Risk saved.", type = "message") })
  })
}
