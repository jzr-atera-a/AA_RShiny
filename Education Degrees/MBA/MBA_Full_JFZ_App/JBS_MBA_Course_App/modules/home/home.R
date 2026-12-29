# modules/home/home.R - Start Here: what is in the app and where to find it.
# One card per term with one row per course (its tabs listed); tapping a row opens the course.

parse_hand_in <- function(s) {
  tk <- strsplit(trimws(gsub("\\(.*\\)", "", s %||% "")), "\\s+")[[1]]
  d <- if (length(tk) >= 3) as.Date(paste(tk[1:3], collapse = " "), format = "%d %b %Y") else NA
  if (is.na(d) && length(tk) >= 2) d <- as.Date(paste("15", tk[1], tk[2]), format = "%d %b %Y")
  d
}

home_ui <- function(id) {
  ns <- NS(id); cs <- all_courses()
  n_c <- length(cs); n_w <- length(WORKS); n_d <- length(DIAGRAMS) + sum(vapply(STORY, function(s) length(s$frames), 0))
  n_v <- sum(vapply(INS, function(i) length(i$charts), 0))
  cred <- sum(vapply(cs, function(c0) as.numeric(c0$credits %||% 0), 0))
  cards <- lapply(Filter(function(g) g$kind == "term", LAYOUT$groups), function(g) {
    rows <- lapply(g$sections, function(s) {
      c0 <- LAYOUT$courses[[s$course]]
      u <- UNITS[[c0$id]]
      nu <- if (is.null(u)) 0 else sum(vapply(u$tabs, function(t) t$kind == "unit", TRUE))
      other <- if (is.null(u)) character() else unique(vapply(Filter(function(t) t$kind != "unit", u$tabs), function(t) t$tab, ""))
      tabs <- c("Course & guidelines", if (nu) paste(nu, if (nu == 1) "unit" else "units"), other,
                if (length(c0$works)) paste(length(c0$works), if (length(c0$works) == 1) "written work" else "written works"),
                if (length(c0$diagrams)) "Frameworks")
      tags$a(class = "home-row", href = "#",
             onclick = sprintf("Shiny.setInputValue('nav_go', '%s', {priority: 'event'}); return false;", c0$id),
             tags$div(class = "home-row-title", icon(s$icon), " ", tags$b(c0$code), " ", c0$title,
                      tags$span(class = paste0("type-pill type-", slug(c0$type)), c0$type)),
             tags$div(class = "home-row-tabs", paste(tabs, collapse = "  \u00b7  ")))
    })
    tags$div(class = "home-card", style = paste0("border-top-color:", g$colour),
      tags$div(class = "home-card-head", style = paste0("color:", g$colour), icon(g$icon), " ", g$label,
               tags$span(class = "home-dates", g$dates)),
      tags$div(class = "home-card-blurb", g$blurb),
      tags$div(class = "home-rows", rows))
  })
  tagList(
    hero(kicker = "CAMBRIDGE JUDGE BUSINESS SCHOOL \u00b7 MBA 2024-2025", title = "The MBA, course by course",
         subtitle = paste0(REG$programme$student, ". Every course, organised by term. Inside each course the tabs run across the top: ",
                           "the course and its guidelines, one tab per unit (study notes, concepts, formulas, worked examples, cases, animated diagrams and charts), ",
                           "the assessment and exam preparation, and your written work (summary, analysis, insights, storyboard)."),
         colour = JBS$gold),
    tags$div(class = "kpi-row",
      lapply(list(c("4", "Terms"), c(n_c, "Courses"), c(sum(vapply(UNITS, function(u) length(u$tabs), 0L)), "Unit, assessment and exam tabs"), c(n_w, "Written works"), c(cred, "Credits covered (of 123)"),
                  c(n_d, "Diagrams and storyboard frames"), c(n_v, "Evidence visuals")),
             function(k) tags$div(class = "stat-card", tags$div(class = "kpi", k[1]), tags$div(class = "kpi-label", k[2])))),
    fluidRow(column(12, tags$div(class = "chart-box chart-wide", tags$div(class = "cb-head", "Hand-in timeline across the year"),
      plotly::plotlyOutput(ns("timeline"), height = "330px"),
      tags$div(class = "takeaway", tags$b("What it shows: "), "Michaelmas work clusters around the January deadlines; Lent runs from February to the GCP report in April; Easter work peaks in June; the summer report closes the year on 12 September.")))),
    tags$div(class = "home-grid", cards))
}

home_server <- function(id) {
  moduleServer(id, function(input, output, session) {
    output$timeline <- plotly::renderPlotly({
      df <- works_frame(); df$date <- as.Date(vapply(df$id, function(i) as.character(parse_hand_in(WORKS[[i]]$hand_in)), ""))
      df <- df[!is.na(df$date), ]; df <- df[order(df$date), ]
      lanes <- as.Date(character(0)); df$y <- 0
      for (i in seq_len(nrow(df))) {        # greedy lanes so labels of close hand-ins do not overlap
        free <- which(lanes < df$date[i] - 24)
        if (length(free)) { df$y[i] <- free[1]; lanes[free[1]] <- df$date[i] } else { lanes <- c(lanes, df$date[i]); df$y[i] <- length(lanes) }
      }
      p <- plotly::plot_ly(height = 330)
      for (t in unique(df$term_id)) {
        k <- df$term_id == t
        p <- plotly::add_trace(p, x = df$date[k], y = df$y[k], type = "scatter", mode = "markers+text", name = df$term[k][1],
                               marker = list(size = 16, color = TERM_COL[[t]], line = list(color = "#fff", width = 2)),
                               text = df$code[k], textposition = "top center", textfont = list(size = 10.5),
                               hovertext = paste0(df$code[k], " \u00b7 ", df$short[k], "<br>", format(df$date[k], "%d %b %Y")), hoverinfo = "text")
      }
      ch_finish(p, list(), xaxis = list(title = "", type = "date", dtick = "M1", tickformat = "%b %y"),
                yaxis = list(visible = FALSE, range = c(0.3, max(df$y) + 1)))
    })
  })
}
