# ---- module ----------------------------------------------
# id:           meet_by_exception
# name:         Meet by exception
# icon:         calendar-check
# description:  An agenda built only from what needs people together: objections, blocked work, missed milestones
# packages:     shiny
# -----------------------------------------------------------

meet_by_exception_ui <- function(id) {
  ns <- NS(id)
  tagList(
    note("info", "Meet only when something needs it. This agenda lists decisions with an objection, overdue decisions, blocked weekly updates ",
         "and missed milestones. If it is empty, cancel the meeting."),
    card("Agenda", uiOutput(ns("agenda")), downloadButton(ns("dl"), "Download agenda (.txt)", class = "btn-ghost sm")))
}

meet_agenda <- function(ids, s = get_settings()) {
  d <- latest_by(store_read("decisions"), "decision_id"); d <- d[!nzchar(d$programme_id) | d$programme_id %in% ids, , drop = FALSE]
  inp <- store_read("decision_inputs")
  st <- vapply(seq_len(nrow(d)), function(k) decision_status(d[k, ], inp, s), "")
  w <- latest_by(store_read("weekly"), c("email", "project_id")); w <- w[nzchar(trimws(w$blockers)) & w$project_id %in% ids, , drop = FALSE]
  m <- latest_by(store_read("milestones"), "milestone_id"); m <- m[m$programme_id %in% ids & m$status != "done" & grepl("^\\d{4}", m$due_date) & m$due_date < today_chr(), , drop = FALSE]
  list(
    "Decisions with an objection" = d$title[st == "needs meeting"],
    "Decisions past their deadline" = d$title[st == "ready to record"],
    "Blocked work" = sprintf("%s (%s): %s", opp_name(w$project_id), w$email, w$blockers),
    "Missed milestones" = sprintf("%s: %s, due %s", opp_name(m$programme_id), m$title, m$due_date))
}

meet_by_exception_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    ag <- reactive({ ctx$tick(); meet_agenda(ctx$data$programmes()$programme_id, ctx$settings()) })
    output$agenda <- renderUI({
      a <- ag(); a <- a[lengths(a) > 0]
      if (!length(a)) return(note("ok", "Nothing needs a meeting this week."))
      tagList(lapply(names(a), function(s) tagList(h5(s), tags$ul(lapply(a[[s]], tags$li)))))
    })
    output$dl <- downloadHandler(filename = function() paste0("agenda_", Sys.Date(), ".txt"), content = function(f) {
      a <- ag(); a <- a[lengths(a) > 0]
      writeLines(c(paste(APP_NAME, "meeting agenda", Sys.Date()), "", unlist(lapply(names(a), function(s) c(s, paste(" -", a[[s]]), "")))), f) })
  })
}
