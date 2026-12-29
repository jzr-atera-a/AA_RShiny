# ---- module ----------------------------------------------
# id:           weekly_updates
# name:         Weekly updates
# icon:         calendar-week
# description:  Each person's done, next, blockers and thanks for a project, once a week; blockers go on the meeting agenda
# packages:     shiny, DT
# -----------------------------------------------------------

week_of <- function(d = Sys.Date()) format(d - as.numeric(format(d, "%u")) + 1)

weekly_updates_ui <- function(id) {
  ns <- NS(id)
  tagList(
    layout_columns(col_widths = c(5, 7),
      card("Your update for this week",
        selectInput(ns("opp"), "Project", ""), p(class = "small muted", "Week starting ", week_of()),
        textAreaInput(ns("done"), "Done", rows = 3, width = "100%"), textAreaInput(ns("next"), "Next", rows = 3, width = "100%"),
        textAreaInput(ns("block"), "Blocked by (leave empty if nothing)", rows = 2, width = "100%"),
        textInput(ns("thanks"), "Thanks to", width = "100%"),
        actionButton(ns("save"), "Save update", class = "btn-brand")),
      card("Updates", DTOutput(ns("list")))))
}

weekly_updates_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    w <- reactive({ x <- ctx$read("weekly"); x <- x[x$project_id %in% ctx$data$programmes()$programme_id, , drop = FALSE]; x[order(x$updated_at, decreasing = TRUE), , drop = FALSE] })
    observeEvent(input$opp, { x <- w(); m <- x[x$project_id == input$opp & tolower(x$email) == tolower(ctx$user()) & x$week == week_of(), , drop = FALSE]
      if (nrow(m)) { updateTextAreaInput(session, "done", value = m$done[1]); updateTextAreaInput(session, "next", value = m$`next`[1])
        updateTextAreaInput(session, "block", value = m$blockers[1]); updateTextInput(session, "thanks", value = m$shoutout[1]) } })
    output$list <- renderDT({ x <- w(); if (nzchar(input$opp %||% "")) x <- x[x$project_id == input$opp, , drop = FALSE]
      datatable(data.frame(Week = x$week, Who = x$email, Done = x$done, Next = x$`next`, Blocked = x$blockers, Thanks = x$shoutout),
                rownames = FALSE, options = list(pageLength = 10, dom = "tip", scrollX = TRUE)) |>
        formatStyle("Blocked", backgroundColor = styleEqual("", "transparent", default = "#fbe3eb")) })
    observeEvent(input$save, { req(nzchar(input$opp))
      if (ctx$is_partner()) req(input$opp %in% ctx$data$programmes()$programme_id)
      store_append("weekly", data.frame(email = ctx$user(), project_id = input$opp, week = week_of(), done = input$done, `next` = input[["next"]],
        blockers = trimws(input$block), shoutout = input$thanks, updated_at = now_ts(), check.names = FALSE, stringsAsFactors = FALSE), user = ctx$user())
      ctx$bump(); showNotification("Update saved.", type = "message") })
  })
}
