# R/mx_engine.R
# ===============================================================================
# Page engine for the v2 content groups (pattern from AgentForge Academy).
# A group = an Introduction page + topic pages. Every topic page has five
# horizontal subtabs, all generated from its content spec in content/*.R:
#   Learn · Architecture · Interactive · Check & Feedback · Read & Cite
# A module manifest that declares `content_group: gX` is expanded by global.R
# into one sidebar group with an Introduction item and one item per topic.
# ===============================================================================

MX_GROUPS <- list()   # filled by content/*.R

MX_SUBTABS <- c(learn = "\U0001F4D8 Learn", arch = "\U0001F9ED Architecture", viz = "\U0001F4CA Interactive",
                check = "\u2705 Check & Feedback", read = "\U0001F4DA Read & Cite")

mx_topic_refs <- function(t) unique(c(t$refs %||% character(0)))
mx_group_refs <- function(g) unique(c(g$refs %||% character(0), unlist(lapply(g$topics, mx_topic_refs))))

# ---------------------------------------------------------------- subtab builders
mx_learn_ui <- function(t, col) {
  L <- t$learn
  tagList(
    tags$div(class = "mx-lead", style = sprintf("--lc:%s;", col), HTML(L$lead)),
    if (length(L$cards)) tagList(tags$h3(class = "mx-h3", "Key ideas"), mx_concepts(L$cards, col, cols = L$card_cols %||% 3)),
    if (!is.null(L$visual)) tagList(tags$h3(class = "mx-h3", L$visual_title %||% "The idea at a glance"),
                                    flow_ui(L$visual, id = paste0(t$id, "-lv"), compact = TRUE)),
    if (length(L$sections)) tags$div(class = "mx-sections", lapply(L$sections, function(s) mx_section(s$h, s$html))),
    if (!is.null(L$table)) tagList(tags$h3(class = "mx-h3", L$table_title %||% "Compare"), mx_table(L$table)),
    if (length(L$formulas)) tagList(tags$h3(class = "mx-h3", "Formulas"),
                                    mx_grid(cols = 2, lapply(L$formulas, function(f) mx_formula(f$name, f$expr, f$note)))),
    if (length(L$pitfalls)) mx_grid(cols = 2,
      mx_card("Common mistakes", tags$ul(lapply(L$pitfalls, function(x) tags$li(HTML(x)))), col = MX$err, icon_txt = "\u26A0"),
      mx_card("Key takeaways", tags$ul(lapply(L$takeaways %||% list(), function(x) tags$li(HTML(x)))), col = MX$ok, icon_txt = "\u2713"))
  )
}

mx_arch_ui <- function(t, col) {
  d <- t$diagram
  tagList(
    mx_callout(paste0("<b>How to read it.</b> Columns are layers and boxes are components, coloured by kind. Press <b>Play</b> to walk through the flow: ",
                      "each step lights up the parts involved, tokens travel along the active connections, and the text under the picture says what happens and why. ",
                      "Click any step to jump to it. When stopped, hover a box to see its connections. Export with <b>SVG</b> or <b>PNG</b>."), "info"),
    flow_ui(d, id = paste0(t$id, "-arch")),
    if (length(t$design_notes)) tagList(tags$h3(class = "mx-h3", "Design decisions"), mx_concepts(t$design_notes, col, cols = 3)),
    tags$h3(class = "mx-h3", "Components"), flow_parts_table(d),
    if (length(t$extra_diagrams)) lapply(seq_along(t$extra_diagrams), function(i)
      tagList(tags$h3(class = "mx-h3", t$extra_diagrams[[i]]$title), flow_ui(t$extra_diagrams[[i]], id = paste0(t$id, "-x", i))))
  )
}

mx_viz_ui <- function(t, ns) {
  ids <- t$viz %||% character(0)
  if (!length(ids)) return(mx_callout("This topic has no interactive tool.", "info"))
  tagList(
    mx_callout("Every tool on this tab runs on <b>simulated data</b> or on the project's planning figures. Nothing here is a finding about real users.", "warn"),
    lapply(ids, function(v) {
      V <- MX_VIZ[[v]]; if (is.null(V)) return(mx_callout(paste("Missing tool:", v), "warn"))
      mx_card(V$title, tags$p(class = "mx-muted", HTML(V$desc)), V$ui(ns), class = "mx-viz", icon_txt = "\U0001F4CA")
    }))
}

mx_check_ui <- function(t, ns) {
  tagList(
    if (length(t$quiz)) mx_card(sprintf("Quiz \u00B7 %d questions", length(t$quiz)), icon_txt = "\u2753",
      lapply(seq_along(t$quiz), function(i) { q <- t$quiz[[i]]
        tags$div(class = "mx-q", tags$div(class = "mx-q-n", sprintf("Q%d", i)),
          radioButtons(ns(paste0("q", i)), HTML(q$q), choiceNames = lapply(q$options, HTML),
                       choiceValues = as.character(seq_along(q$options)), selected = character(0))) }),
      tags$div(class = "mx-btns", actionButton(ns("quiz_submit"), "Check my answers", class = "mx-btn"),
               actionButton(ns("quiz_reset"), "Clear", class = "mx-btn-ghost")),
      uiOutput(ns("quiz_res"))),
    if (length(t$exit)) mx_card(sprintf("Exit check \u00B7 %d questions", length(t$exit)), icon_txt = "\u270D",
      tags$p(class = "mx-muted", "Write your answer first, then reveal the key points and tick the ones your answer really covers."),
      lapply(seq_along(t$exit), function(i) { x <- t$exit[[i]]
        tags$div(class = "mx-exit", tags$div(class = "mx-exit-q", sprintf("E%d. ", i), HTML(x$q)),
          textAreaInput(ns(paste0("x", i)), NULL, rows = 3, width = "100%", placeholder = "Your answer, in your own words\u2026"),
          actionButton(ns(paste0("xr", i)), "Reveal key points", class = "mx-btn-ghost"),
          uiOutput(ns(paste0("xk", i)))) })),
    if (length(t$checklist)) mx_card("Readiness checklist", icon_txt = "\u2611",
      checkboxGroupInput(ns("checklist"), NULL, choiceNames = lapply(t$checklist, HTML),
                         choiceValues = as.character(seq_along(t$checklist)), width = "100%"),
      uiOutput(ns("checklist_res")))
  )
}

mx_read_ui <- function(t) {
  tagList(
    if (length(t$reading)) tagList(tags$h3(class = "mx-h3", "Further reading and why"), tags$ul(class = "mx-list", lapply(t$reading, function(b) tags$li(HTML(b))))),
    mx_refs_box(mx_topic_refs(t), id = paste0(t$id, "-refs"), title = "References for this topic (Harvard style)")
  )
}

mx_topic_ui <- function(t, g) {
  ns <- NS(t$id); col <- MX_GROUP_COL[[g$id]]
  tags$div(class = "mx-topic", style = sprintf("--gc:%s;--gt:%s;", col, mx_tint(col, 0.18)),
    mx_hero(t$title, t$summary, col = col, kicker = paste(g$title, "\u203A", t$short %||% t$title), icon_txt = t$icon %||% g$icon,
            pills = c(t$phase %||% "", sprintf("%d animated steps", length(t$diagram$steps %||% list())),
                      sprintf("%d interactive tools", length(t$viz %||% character(0))), sprintf("%d quiz questions", length(t$quiz %||% list())))),
    tabsetPanel(id = ns("sub"), type = "pills",
      tabPanel(MX_SUBTABS[["learn"]], value = "learn", mx_learn_ui(t, col)),
      tabPanel(MX_SUBTABS[["arch"]], value = "arch", mx_arch_ui(t, col)),
      tabPanel(MX_SUBTABS[["viz"]], value = "viz", mx_viz_ui(t, ns)),
      tabPanel(MX_SUBTABS[["check"]], value = "check", mx_check_ui(t, ns)),
      tabPanel(MX_SUBTABS[["read"]], value = "read", mx_read_ui(t))))
}

MX_QUIZ <- NULL   # per-session reactiveValues, created in mx_groups_server

mx_topic_server <- function(t) moduleServer(t$id, function(input, output, session) {
  for (v in t$viz %||% character(0)) if (!is.null(MX_VIZ[[v]]$server)) MX_VIZ[[v]]$server(input, output, session)
  quiz_out <- reactiveVal(NULL)
  observeEvent(input$quiz_submit, {
    ans <- vapply(seq_along(t$quiz), function(i) input[[paste0("q", i)]] %||% "", "")
    if (any(!nzchar(ans))) { showNotification(sprintf("Answer all %d questions first (%d left).", length(ans), sum(!nzchar(ans))), type = "warning"); return() }
    right <- vapply(seq_along(t$quiz), function(i) as.integer(ans[i]) == t$quiz[[i]]$answer, TRUE)
    quiz_out(list(right = right))
    sq <- session$userData$mx_quiz; if (!is.null(sq)) sq[[t$id]] <- mean(right)
  })
  observeEvent(input$quiz_reset, { for (i in seq_along(t$quiz)) updateRadioButtons(session, paste0("q", i), selected = character(0)); quiz_out(NULL) })
  output$quiz_res <- renderUI({
    o <- quiz_out(); if (is.null(o)) return(NULL)
    sc <- mean(o$right)
    tagList(
      mx_kpi_row(mx_kpi(sprintf("%d / %d", sum(o$right), length(o$right)), "correct", if (sc >= 0.7) MX$ok else MX$warn)),
      mx_callout(if (sc == 1) "All correct. Move on to the Architecture diagram and explain each step out loud."
                 else if (sc >= 0.7) "Good. Re-read the explanations for the ones you missed."
                 else "Go back to Learn and the Architecture steps, then try again.", if (sc >= 0.7) "ok" else "tip"),
      lapply(seq_along(t$quiz), function(i) { q <- t$quiz[[i]]
        tags$div(class = paste("mx-qfb", if (o$right[i]) "ok" else "bad"),
          tags$b(sprintf("Q%d %s ", i, if (o$right[i]) "\u2713" else "\u2717")),
          if (!o$right[i]) tags$span(HTML(paste0("Correct answer: ", q$options[[q$answer]], ". "))),
          tags$span(HTML(q$why))) }))
  })
  for (i in seq_along(t$exit)) local({ k <- i; x <- t$exit[[k]]
    observeEvent(input[[paste0("xr", k)]], {
      output[[paste0("xk", k)]] <- renderUI(tags$div(class = "mx-keys", tags$b("Key points a strong answer covers:"),
        tags$ul(lapply(x$keys, function(p) tags$li(HTML(p))))))
    })
  })
  if (length(t$checklist)) output$checklist_res <- renderUI({
    n <- length(input$checklist %||% character(0)); tot <- length(t$checklist)
    tagList(mx_bar(n / tot, if (n == tot) MX$ok else MX$warn, sprintf("%d of %d in place", n, tot)),
            if (n < tot) mx_callout(paste0("<b>Still open:</b> ", paste(gsub("<[^>]+>", "", unlist(t$checklist[setdiff(seq_len(tot), as.integer(input$checklist %||% character(0)))])), collapse = "; ")), "warn")
            else mx_callout("Every item is in place.", "ok"))
  })
})

# ---------------------------------------------------------------- group introduction
mx_intro_ui <- function(g) {
  col <- MX_GROUP_COL[[g$id]]; ns <- NS(paste0(g$id, "_intro"))
  tags$div(class = "mx-topic", style = sprintf("--gc:%s;--gt:%s;", col, mx_tint(col, 0.18)),
    mx_hero(g$title, g$lead, col = col, kicker = paste(g$kicker %||% "Programme group", "\u00B7 Introduction"), icon_txt = g$icon,
            pills = c(sprintf("%d topics", length(g$topics)),
                      sprintf("%d animated diagrams", 1 + length(g$topics) + sum(vapply(g$topics, function(t) length(t$extra_diagrams %||% list()), 1L))),
                      sprintf("%d interactive tools", sum(vapply(g$topics, function(t) length(t$viz %||% character(0)), 1L))),
                      sprintf("%d sources cited", length(mx_group_refs(g))))),
    fluidRow(
      column(8,
        mx_card("The group at a glance", icon_txt = "\U0001F9ED", flow_ui(g$overview, id = paste0(g$id, "-overview"))),
        mx_card("What this group lets the team do", icon_txt = "\U0001F3AF", mx_concepts(g$outcomes, col, cols = 2)),
        mx_card("Topics in this group", icon_txt = "\U0001F5C2",
          tags$div(class = "mx-topic-cards", lapply(g$topics, function(t)
            tags$div(class = "mx-tcard", onclick = sprintf("Shiny.setInputValue('mx_goto','%s',{priority:'event'})", t$id),
              tags$div(class = "mx-tcard-i", t$icon %||% "\u25C6"),
              tags$div(class = "mx-tcard-b", tags$div(class = "mx-tcard-t", t$title), tags$div(class = "mx-tcard-s", HTML(t$summary)),
                tags$div(class = "mx-tcard-m", mx_badge(t$phase %||% "Topic", col),
                         mx_badge(sprintf("%d steps animated", length(t$diagram$steps %||% list())), MX$mute),
                         mx_badge(sprintf("%d tools", length(t$viz %||% character(0))), MX$mute),
                         mx_badge(sprintf("%d quiz", length(t$quiz %||% list())), MX$mute)))))))),
      column(4,
        mx_card("Status at a glance", icon_txt = "\U0001F6A6", lapply(g$status %||% list(), function(s)
          tags$div(class = "mx-status", mx_badge(s$state, switch(s$state, "Done" = MX$ok, "Blocked" = MX$err, "Open" = MX$warn, MX$info)), HTML(s$text)))),
        mx_card("Your quiz progress", icon_txt = "\U0001F4C8", uiOutput(ns("progress"))),
        mx_card("How to work through it", icon_txt = "\U0001F9E0", tags$ol(class = "mx-list", lapply(g$how %||% list(
          "Read <b>Learn</b>, then press Play on the <b>Architecture</b> diagram.",
          "Use the <b>Interactive</b> tools until the numbers make sense.",
          "Take the quiz and the exit check on <b>Check & Feedback</b>.",
          "Use <b>Read & Cite</b> for the sources behind each claim."), function(x) tags$li(HTML(x))))))),
    mx_card("Citations for this group (Harvard style)", icon_txt = "\U0001F4DA",
            mx_refs_box(mx_group_refs(g), id = paste0(g$id, "-refs"), title = sprintf("%s \u00B7 reference list", g$title)))
  )
}

mx_intro_server <- function(g) moduleServer(paste0(g$id, "_intro"), function(input, output, session) {
  output$progress <- renderUI({
    sq <- session$userData$mx_quiz; col <- MX_GROUP_COL[[g$id]]
    sc <- vapply(g$topics, function(t) { v <- if (is.null(sq)) NULL else sq[[t$id]]; if (is.null(v)) NA_real_ else v }, 0)
    tagList(mx_kpi_row(mx_kpi(sprintf("%d / %d", sum(!is.na(sc)), length(sc)), "quizzes taken", col),
                       mx_kpi(if (all(is.na(sc))) "\u2013" else sprintf("%.0f%%", 100 * mean(sc, na.rm = TRUE)), "average score", MX$ok)),
      lapply(seq_along(g$topics), function(i) tags$div(class = "mx-mrow", tags$div(class = "mx-mrow-t", g$topics[[i]]$short %||% g$topics[[i]]$title),
        mx_bar(if (is.na(sc[i])) 0 else sc[i], col, if (is.na(sc[i])) "not taken" else sprintf("%.0f%%", 100 * sc[i])))))
  })
})

# Called once per session from create_server()
mx_groups_server <- function(session) {
  session$userData$mx_quiz <- reactiveValues()
  for (g in MX_GROUPS) {
    mx_intro_server(g)
    for (t in g$topics) mx_topic_server(t)
  }
  observeEvent(session$input$mx_goto, shinydashboard::updateTabItems(session, "sidebar_menu", session$input$mx_goto))
}
