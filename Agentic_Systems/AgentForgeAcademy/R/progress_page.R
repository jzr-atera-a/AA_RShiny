# R/progress_page.R — the home-page panels and the "My Progress & Feedback" page (group 7).

pace_panel <- function() {
  STORE_TICK(); p <- pacing(); col <- switch(p$status, "on track" = PAL$ok, "slightly behind" = PAL$warn, "behind" = PAL$err, PAL$mute)
  tagList(
    kpi_row(kpi(if (p$week < 1) "\u2013" else sprintf("Week %d", min(40, p$week)), "of 40", GROUP_COL[["g1"]], sprintf("plan starts %s", format(plan_start(), "%d %b %Y"))),
            kpi(p$current, p$current_name, GROUP_COL[["g2"]]), kpi(tools::toTitleCase(p$status), "pacing", col), kpi(sprintf("%.0f%%", 100 * p$overall), "average mastery", GROUP_COL[["g7"]])),
    if (length(p$behind)) callout(paste0("<b>Catch up on:</b> ", paste(vapply(p$behind, function(id) sprintf("<a href='#' onclick=\"%s;return false;\">%s</a>", js_set("goto_tab", sprintf("'%s'", id)), esc(ALL_TOPICS[[id]]$title)), ""), collapse = ", "),
                                         ". These were due before this week and are below 50 % mastery."), "warn")
    else callout(if (p$week < 1) "The plan has not started yet. Use the time to work through Phase 0 in Foundations." else "Nothing overdue. Keep going with this week's phase.", "ok"),
    tags$div(class = "af-btns", lapply(head(recommendations(), 3), function(r) tags$button(class = "btn af-btn-ghost", onclick = js_set("goto_tab", sprintf("'%s'", r$id)), paste0("\u25B6 ", r$title)))))
}

recommendations <- function() {
  M <- all_mastery(); ord <- vapply(M, function(m) { ph <- phase_of_topic(m$id); if (is.null(ph)) 99 else ph$w1 }, 1)
  M <- M[order(ord)]; M <- Filter(function(m) m$mastery < 0.8, M)
  lapply(M, function(m) list(id = m$id, title = m$title, level = m$level, mastery = m$mastery, action = next_action(m)))
}

home_progress <- function() {
  STORE_TICK(); ev <- events(); M <- all_mastery()
  by_g <- tapply(vapply(M, `[[`, 0, "mastery"), TOPIC_GROUP[vapply(M, `[[`, "", "id")], mean)
  tagList(kpi_row(kpi(sum(vapply(M, function(m) m$level == "Mastered", TRUE)), sprintf("of %d topics mastered", length(M)), PAL$ok),
                  kpi(sum(ev$kind == "lab" & ev$score >= ev$max_score & ev$max_score > 0, na.rm = TRUE), "lab runs passed", GROUP_COL[["g4"]])),
    lapply(names(CONTENT), function(gid) if (!is.na(by_g[gid] %||% NA)) tags$div(class = "af-mrow", tags$div(class = "af-mrow-t", CONTENT[[gid]]$title),
      progress_bar(by_g[[gid]], GROUP_COL[[gid]], sprintf("%.0f%%", 100 * by_g[[gid]])))))
}

progress_page_ui <- function(t, g) {
  ns <- NS(t$id); col <- GROUP_COL[[g$id]]
  tags$div(class = "af-topic", style = sprintf("--gc:%s;--gt:%s;", col, hex_tint(col, 0.10)),
    af_hero(t$title, t$summary, pills = c("Mastery by topic", "Pacing against the calendar", "What to do next", "Export CSV"), col = col, kicker = paste(g$title, "\u203A My Progress"), icon_txt = t$icon),
    do.call(tabsetPanel, list(id = ns("sub"), type = "pills",
      tabPanel("\U0001F3AF Overview", value = "ov", uiOutput(ns("kpis")), fluidRow(column(7, af_card("Mastery by topic", plotlyOutput(ns("heat"), height = "560px"))),
                                                                                    column(5, af_card("What to do next", icon_txt = "\U0001F9ED", uiOutput(ns("recs")))))),
      tabPanel("\U0001F4C8 Activity", value = "act", af_card("Learning activity per day", plotlyOutput(ns("act"), height = "320px")),
               fluidRow(column(6, af_card("Quiz scores over time", plotlyOutput(ns("quiz"), height = "320px"))), column(6, af_card("Code labs: passed and attempted", plotlyOutput(ns("labs"), height = "320px"))))),
      tabPanel("\U0001F4C5 Plan settings", value = "set", af_card("Your 40-week calendar", icon_txt = "\U0001F4C5",
        tags$p("The calendar runs 40 weeks from the start date. Pacing on the home page compares your mastery with the phases that are already due."),
        dateInput(ns("start"), "Plan start date (a Monday is best)", value = PLAN_START_DEFAULT), actionButton(ns("save_start"), "Save start date", class = "af-btn"),
        tags$hr(), downloadButton(ns("csv"), "Download my progress (CSV)", class = "af-btn-ghost"),
        tags$p(class = "af-muted", "Events are kept on this computer in data/aia_store.rds and, when connected, in BigQuery table aia_events."))),
      tabPanel("\U0001F4DA Read & Cite", value = "read", topic_read_ui(t, col)))))
}

progress_page_server <- function(t, g) moduleServer(t$id, function(input, output, session) {
  observe({ updateDateInput(session, "start", value = plan_start()) })
  observeEvent(input$save_start, { set_setting("plan_start", as.character(input$start)); showNotification(sprintf("Plan start saved: %s", format(input$start, "%d %B %Y")), type = "message") })
  output$kpis <- renderUI({ STORE_TICK(); p <- pacing(); ev <- events(); M <- all_mastery()
    kpi_row(kpi(sprintf("%.0f%%", 100 * p$overall), "average mastery", GROUP_COL[["g7"]]), kpi(sum(vapply(M, function(m) m$level == "Mastered", TRUE)), sprintf("of %d topics mastered", length(M)), PAL$ok),
            kpi(sum(ev$kind == "quiz"), "quizzes taken", GROUP_COL[["g1"]]), kpi(length(unique(ev$item[ev$kind == "lab" & ev$score >= ev$max_score & ev$max_score > 0])), "distinct labs passed", GROUP_COL[["g4"]]),
            kpi(length(unique(ev$day)), "active days", GROUP_COL[["g2"]]), kpi(tools::toTitleCase(p$status), sprintf("week %d", max(1, min(40, p$week))), PAL$warn)) })
  output$heat <- renderPlotly({ STORE_TICK(); M <- all_mastery()
    d <- data.frame(topic = vapply(M, `[[`, "", "title"), group = vapply(M, function(m) CONTENT[[TOPIC_GROUP[[m$id]]]]$title, ""), m = vapply(M, `[[`, 0, "mastery"), level = vapply(M, `[[`, "", "level"))
    d$topic <- factor(d$topic, levels = rev(d$topic))
    plot_ly(d, y = ~topic, x = ~m, type = "bar", orientation = "h", color = ~group, colors = unname(GROUP_COL[seq_along(unique(d$group))]),
            text = ~sprintf("%.0f%% \u00B7 %s", 100 * m, level), textposition = "outside", hovertemplate = "%{y}: %{text}<extra></extra>") %>%
      af_layout(xt = "mastery") %>% layout(xaxis = list(range = c(0, 1.15), tickformat = ".0%"), margin = list(l = 10), bargap = 0.25) })
  output$recs <- renderUI({ STORE_TICK(); R <- head(recommendations(), 6)
    if (!length(R)) return(callout("Every topic is mastered. Ship the capstone and write it up.", "ok"))
    tagList(lapply(R, function(r) tags$div(class = "af-mrow", tags$div(class = "af-mrow-t", tags$a(href = "#", onclick = paste0(js_set("goto_tab", sprintf("'%s'", r$id)), ";return false;"), r$title), level_badge(r$level)),
      progress_bar(r$mastery, GROUP_COL[[TOPIC_GROUP[[r$id]]]], sprintf("%.0f%%", 100 * r$mastery)), tags$div(class = "af-muted", style = "margin-top:4px;", r$action)))) })
  output$act <- renderPlotly({ STORE_TICK(); ev <- events(); if (!nrow(ev)) return(plotly_empty() %>% af_layout(title = "No activity yet"))
    a <- as.data.frame(table(day = ev$day, kind = ev$kind)); a <- a[a$Freq > 0, ]
    plot_ly(a, x = ~as.Date(day), y = ~Freq, color = ~kind, colors = SERIES[seq_along(unique(a$kind))], type = "bar") %>% af_layout(yt = "events") %>% layout(barmode = "stack") })
  output$quiz <- renderPlotly({ STORE_TICK(); ev <- events(); q <- ev[ev$kind == "quiz", ]; if (!nrow(q)) return(plotly_empty() %>% af_layout(title = "No quizzes yet"))
    q$topic <- vapply(q$topic_id, function(x) ALL_TOPICS[[x]]$short %||% x, ""); plot_ly(q, x = ~as.POSIXct(ts), y = ~score / max_score, color = ~topic, type = "scatter", mode = "markers+lines") %>%
      af_layout(yt = "score") %>% layout(yaxis = list(tickformat = ".0%", range = c(0, 1.05))) })
  output$labs <- renderPlotly({ STORE_TICK(); ev <- events(); l <- ev[ev$kind == "lab", ]; if (!nrow(l)) return(plotly_empty() %>% af_layout(title = "No lab runs yet"))
    s <- do.call(rbind, lapply(split(l, l$item), function(x) data.frame(lab = x$item[1], runs = nrow(x), passed = as.integer(any(x$score >= x$max_score & x$max_score > 0)))))
    plot_ly(s, x = ~lab, y = ~runs, type = "bar", name = "runs", marker = list(color = "#CBD5E1")) %>% add_bars(y = ~passed, name = "passed", marker = list(color = PAL$ok)) %>% af_layout(yt = "count") %>% layout(barmode = "overlay") })
  output$csv <- downloadHandler(filename = function() sprintf("agentforge_progress_%s.csv", Sys.Date()), content = function(f) utils::write.csv(events(), f, row.names = FALSE))
})
