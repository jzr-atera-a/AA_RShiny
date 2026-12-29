# ---- module ----------------------------------------------
# id:           monitoring_meetings
# name:         Monitoring meetings
# icon:         people-arrows
# description:  Notes and actions from each monitoring meeting with the funder, and the next date
# packages:     shiny, DT
# -----------------------------------------------------------

monitoring_meetings_ui <- function(id) {
  ns <- NS(id)
  tagList(
    layout_columns(col_widths = c(5, 7),
      card("Record a meeting",
        selectInput(ns("opp"), "Grant or project", ""),
        layout_columns(col_widths = c(6, 6), dateInput(ns("date"), "Meeting date", Sys.Date()), dateInput(ns("next"), "Next meeting", Sys.Date() + 90)),
        textInput(ns("who"), "Attendees", width = "100%"),
        textAreaInput(ns("notes"), "Notes (progress, spend, risks raised)", rows = 4, width = "100%"),
        textAreaInput(ns("actions"), "Actions (one per line: action - owner - date)", rows = 3, width = "100%"),
        actionButton(ns("save"), "Save", class = "btn-brand")),
      card("Meetings", DTOutput(ns("list")))))
}

monitoring_meetings_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    observe(update_opp_select(session, "opp", ctx$data$programmes()))
    output$list <- renderDT({
      m <- ctx$read("monitoring"); m <- m[m$programme_id %in% ctx$data$programmes()$programme_id, , drop = FALSE]
      m <- m[order(m$meeting_date, decreasing = TRUE), , drop = FALSE]
      datatable(data.frame(Project = opp_name(m$programme_id, ctx$data$all_programmes()), Date = m$meeting_date, Notes = m$notes,
                           Actions = m$actions, Next = m$next_date), rownames = FALSE, options = list(pageLength = 10, dom = "ftip", scrollX = TRUE))
    })
    observeEvent(input$save, {
      team_only(ctx)
      if (blank(input$opp) || blank(input$notes)) return(showNotification("Choose the project and add notes.", type = "warning"))
      store_append("monitoring", data.frame(meeting_id = new_id("mon"), programme_id = input$opp, meeting_date = format(input$date),
        attendees = input$who, notes = input$notes, actions = input$actions, next_date = format(input[["next"]]),
        created_by = ctx$user(), created_at = now_ts(), stringsAsFactors = FALSE), user = ctx$user())
      for (k in c("notes", "actions")) updateTextAreaInput(session, k, value = "")
      ctx$bump(); showNotification("Meeting saved.", type = "message")
    })
  })
}
