# modules/tools/programme.R - credits, dates and rules from the MBA Programme Handbook.

programme_ui <- function(id) {
  ns <- NS(id); p <- REG$programme
  dates <- lapply(REG$terms, function(t) jbs_box(paste(t$label, "\u00b7", t$dates), icon_name = t$icon, width = 3,
    tags$table(class = "kv-table", lapply(t$key_dates, function(r) tags$tr(tags$th(r[[1]]), tags$td(r[[2]]))))))
  tagList(
    hero(kicker = "TOOLS \u00b7 PROGRAMME", title = "Programme structure and rules", subtitle = paste(p$name, "\u00b7", p$credits_total, "assessed credits"), colour = JBS$gold),
    fluidRow(
      column(7, tags$div(class = "chart-box chart-wide", tags$div(class = "cb-head", "Credits of the courses in this app, by term and type"),
                         plotly::plotlyOutput(ns("credits"), height = "340px"),
                         tags$div(class = "takeaway", tags$b("What it shows: "), "The projects (CVP 6, GCP 12, concentration 6, summer 6) carry 30 of the 123 credits; courses without written work (exams only) are not listed in this app."))),
      jbs_box("How the MBA is passed", icon_name = "graduation-cap", width = 5,
        tags$ul(tags$li(tags$b(p$pass_mark)), tags$li(p$attendance), lapply(p$rules, tags$li)))),
    fluidRow(dates),
    fluidRow(
      jbs_box("Cambridge mark bands", icon_name = "star", width = 6,
        tags$table(class = "algo-table", tags$thead(tags$tr(tags$th("Mark"), tags$th("Standard"))),
                   tags$tbody(lapply(p$mark_bands, function(r) tags$tr(tags$td(tags$b(r[[1]])), tags$td(r[[2]])))))),
      jbs_box("Courses in this app", icon_name = "list", width = 6, DT::dataTableOutput(ns("courses")))))
}

programme_server <- function(id) {
  moduleServer(id, function(input, output, session) {
    cs <- all_courses()
    df <- data.frame(term = vapply(cs, function(c0) c0$term_label, ""), term_id = vapply(cs, function(c0) c0$term, ""),
                     code = vapply(cs, function(c0) c0$code, ""), title = vapply(cs, function(c0) c0$title, ""),
                     type = vapply(cs, function(c0) c0$type, ""), credits = vapply(cs, function(c0) as.numeric(c0$credits %||% NA), 0),
                     stringsAsFactors = FALSE)
    output$credits <- plotly::renderPlotly({
      terms <- vapply(REG$terms, function(t) t$label, "")
      p <- plotly::plot_ly(height = 340)
      for (ty in names(TYPE_COL)) {
        v <- vapply(terms, function(t) sum(df$credits[df$term == t & df$type == ty], na.rm = TRUE), 0)
        if (sum(v) > 0) p <- plotly::add_trace(p, x = factor(terms, levels = terms), y = v, type = "bar", name = ty,
                                               marker = list(color = TYPE_COL[[ty]]), text = ifelse(v > 0, v, ""), textposition = "inside")
      }
      ch_finish(plotly::layout(p, barmode = "stack"), list(), xaxis = list(title = ""), yaxis = list(title = "Credits"))
    })
    output$courses <- DT::renderDataTable(DT::datatable(df[, c("term", "code", "title", "type", "credits")], rownames = FALSE,
      colnames = c("Term", "Code", "Course", "Type", "Credits"), options = list(pageLength = 20, dom = "t")))
  })
}
