# R/intro.R — the Introduction tab of every main group: what the group covers, drawn as an animated overview,
# what you will be able to do, its topics with what each holds, where it sits in the 40-week plan, your progress
# in it, and every source the group cites in Harvard style.

group_refs <- function(g) {
  k <- c(g$refs %||% character(0))
  for (t in g$topics) k <- c(k, vapply(t$reading$books %||% list(), `[[`, "", "ref"), t$reading$refs %||% character(0))
  unique(k)
}

intro_ui <- function(g) {
  col <- GROUP_COL[[g$id]]; ns <- NS(paste0(g$id, "_intro"))
  ph <- PHASES[PHASES$group == g$id | vapply(strsplit(PHASES$topics, " "), function(x) any(x %in% vapply(g$topics, `[[`, "", "id")), TRUE), , drop = FALSE]
  weeks <- if (nrow(ph)) sprintf("Weeks %d\u2013%d", min(ph$w1), max(ph$w2)) else "All year"
  tags$div(class = "af-topic", style = sprintf("--gc:%s;--gt:%s;", col, hex_tint(col, 0.10)),
    af_hero(g$title, g$lead, pills = c(g$phases_label %||% "", weeks, sprintf("%d topics", length(g$topics)),
                                         sprintf("%d code labs", sum(vapply(g$topics, function(t) length(t$labs %||% list()), 1L))),
                                         sprintf("%d sources cited", length(group_refs(g)))),
            col = col, kicker = paste("Main group", sub("^g", "", g$id), "of", length(CONTENT), "\u00B7 Introduction"), icon_txt = g$icon),
    fluidRow(
      column(8,
        af_card("The group at a glance", icon_txt = "\U0001F9ED", flow_ui(g$overview, id = paste0(g$id, "-overview"))),
        af_card("What you will be able to do", icon_txt = "\U0001F3AF", concept_cards(g$outcomes, col, cols = 2)),
        af_card("Topics in this group", icon_txt = "\U0001F5C2",
          tags$div(class = "af-topic-cards", lapply(g$topics, function(t)
            tags$div(class = "af-tcard", onclick = js_set("goto_tab", sprintf("'%s'", t$id)),
              tags$div(class = "af-tcard-i", t$icon %||% "\u25C6"),
              tags$div(class = "af-tcard-b", tags$div(class = "af-tcard-t", t$title), tags$div(class = "af-tcard-s", HTML(t$summary)),
                tags$div(class = "af-tcard-m", badge(t$phase, col), badge(sprintf("%d labs", length(t$labs %||% list())), PAL$mute),
                         badge(sprintf("%d quiz", length(t$quiz %||% list())), PAL$mute), badge(sprintf("%d steps animated", length(t$diagram$steps %||% list())), PAL$mute))))))),
        if (nrow(ph)) af_card("Where this sits in the 40-week plan", icon_txt = "\U0001F4C5",
          tags$div(class = "af-weeks", lapply(seq_len(nrow(PHASES)), function(i) { p <- PHASES[i, ]; mine <- p$phase %in% ph$phase
            tags$div(class = paste("af-wk", if (mine) "mine"), style = sprintf("flex:%d;%s", p$w2 - p$w1 + 1, if (mine) sprintf("background:%s;", col) else ""),
                     title = sprintf("%s: %s (weeks %d-%d)", p$phase, p$name, p$w1, p$w2), sub("Phase ", "P", p$phase)) })),
          tags$div(class = "af-muted", style = "margin-top:6px;", paste(sprintf("%s \u00B7 %s (weeks %d\u2013%d)", ph$phase, ph$name, ph$w1, ph$w2), collapse = "  \u2502  ")))),
      column(4,
        af_card("Your progress in this group", icon_txt = "\U0001F4C8", uiOutput(ns("progress"))),
        if (length(g$books)) af_card("Books for this group", icon_txt = "\U0001F4D6", tags$ul(class = "af-list", lapply(g$books, function(b) tags$li(HTML(b))))),
        af_card("How to work through it", icon_txt = "\U0001F9E0", tags$ol(class = "af-list", lapply(g$how %||% list(
          "Read <b>Learn</b>, then press Play on the <b>Architecture</b> diagram.", "Play with the <b>Interactive</b> tools until the numbers make sense.",
          "Pass every <b>Code Lab</b> (Python and R).", "Take the quiz and write the <b>exit check</b> without notes.", "Use <b>Read & Cite</b> for the chapters and papers."), function(x) tags$li(HTML(x))))))),
    af_card("Citations for this group (Harvard style)", icon_txt = "\U0001F4DA", refs_box(group_refs(g), id = paste0(g$id, "-refs"), title = sprintf("%s \u00B7 reference list", g$title)))
  )
}

intro_server <- function(g) moduleServer(paste0(g$id, "_intro"), function(input, output, session) {
  output$progress <- renderUI({
    STORE_TICK(); ev <- events(); col <- GROUP_COL[[g$id]]
    ts <- Filter(function(t) !isTRUE(t$no_mastery), g$topics)
    if (!length(ts)) return(tags$p(class = "af-muted", "This group's pages are tools, so it has no mastery score."))
    M <- lapply(ts, function(t) topic_mastery(t$id, ev)); avg <- mean(vapply(M, `[[`, 0, "mastery"))
    tagList(kpi_row(kpi(sprintf("%.0f%%", 100 * avg), "group mastery", col), kpi(sum(vapply(M, function(m) m$level == "Mastered", TRUE)), "topics mastered", PAL$ok)),
      lapply(M, function(m) tags$div(class = "af-mrow", tags$div(class = "af-mrow-t", m$title, level_badge(m$level)), progress_bar(m$mastery, col, sprintf("%.0f%%", 100 * m$mastery)))),
      { low <- Filter(function(m) m$mastery < 0.8, M); if (length(low)) callout(paste0("<b>Next:</b> ", next_action(low[[1]])), "tip") else callout("Every topic in this group is mastered.", "ok") })
  })
})
