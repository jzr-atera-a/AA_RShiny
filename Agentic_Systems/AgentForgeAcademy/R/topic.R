# R/topic.R — one page per topic with six horizontal subtabs:
#   Learn · Architecture · Interactive · Code Lab · Check & Feedback · Read & Cite
# Everything comes from the topic's content spec (content/g*.R), so every topic looks and behaves the same.

# VIZ (defined in ui_kit.R) is filled by R/viz_g*.R

SUBTABS <- c(learn = "\U0001F4D8 Learn", arch = "\U0001F9ED Architecture", viz = "\U0001F4CA Interactive",
             lab = "\U0001F4BB Code Lab", check = "\u2705 Check & Feedback", read = "\U0001F4DA Read & Cite")

topic_learn_ui <- function(t, col) {
  L <- t$learn
  tagList(
    tags$div(class = "af-lead", style = sprintf("--lc:%s;", col), HTML(L$lead)),
    if (length(L$cards)) tagList(tags$h3(class = "af-h3", "Key ideas"), concept_cards(L$cards, col, cols = L$card_cols %||% 3)),
    if (!is.null(L$visual)) tagList(tags$h3(class = "af-h3", L$visual_title %||% "The idea at a glance"), flow_ui(L$visual, id = paste0(t$id, "-lv"), compact = TRUE)),
    if (length(L$sections)) tags$div(class = "af-sections", lapply(L$sections, function(s) af_section(s$h, s$html))),
    if (!is.null(L$table)) tagList(tags$h3(class = "af-h3", L$table_title %||% "Compare"), html_table(L$table)),
    if (length(L$formulas)) tagList(tags$h3(class = "af-h3", "Formulas"), af_grid(cols = 2, lapply(L$formulas, function(f) formula_card(f$name, f$expr, f$note)))),
    if (length(L$pitfalls)) af_grid(cols = 2,
      af_card("Common mistakes", tags$ul(lapply(L$pitfalls, function(x) tags$li(HTML(x)))), col = PAL$err, icon_txt = "\u26A0"),
      af_card("Key takeaways", tags$ul(lapply(L$takeaways %||% list(), function(x) tags$li(HTML(x)))), col = PAL$ok, icon_txt = "\u2713"))
  )
}

topic_arch_ui <- function(t, col) {
  d <- t$diagram
  tagList(
    callout(paste0("<b>How to read it.</b> Columns are layers; boxes are components, coloured by kind. Press <b>Play</b> to walk through the flow: ",
                   "each step lights up the parts involved, tokens travel along the active connections, and the text under the picture says what happens and why. ",
                   "Hover a box when the player is stopped to see what it connects to. Export with <b>SVG</b> or <b>PNG</b>."), "info"),
    flow_ui(d, id = paste0(t$id, "-arch")),
    if (length(t$design_notes)) tagList(tags$h3(class = "af-h3", "Design decisions"), concept_cards(t$design_notes, col, cols = 3)),
    tags$h3(class = "af-h3", "Components"), flow_parts_table(d),
    if (length(t$extra_diagrams)) lapply(seq_along(t$extra_diagrams), function(i) tagList(tags$h3(class = "af-h3", t$extra_diagrams[[i]]$title), flow_ui(t$extra_diagrams[[i]], id = paste0(t$id, "-x", i))))
  )
}

topic_viz_ui <- function(t, ns) {
  ids <- t$viz %||% character(0)
  if (!length(ids)) return(callout("No interactive visualisation for this topic.", "info"))
  tagList(lapply(ids, function(v) {
    V <- VIZ[[v]]; if (is.null(V)) return(callout(paste("Missing visualisation:", v), "warn"))
    af_card(V$title, tags$p(class = "af-muted", HTML(V$desc)), V$ui(ns), class = "af-viz", icon_txt = "\U0001F4CA")
  }))
}

topic_lab_ui <- function(t, ns) {
  labs <- t$labs %||% list()
  if (!length(labs)) return(callout("This topic has no code lab. Its practice lives in the Interactive and Check & Feedback tabs.", "info"))
  ch <- setNames(vapply(labs, `[[`, "", "id"), vapply(labs, function(l) sprintf("%s  \u00B7  %s", l$title, toupper(l$lang)), ""))
  tagList(
    tags$div(class = "af-lab-top",
      selectInput(ns("lab_pick"), NULL, choices = ch, width = "100%"),
      tags$div(class = "af-lab-runtime", uiOutput(ns("lab_rt")))),
    uiOutput(ns("lab_ui")))
}

topic_check_ui <- function(t, ns, col) {
  tagList(
    uiOutput(ns("mastery")),
    if (length(t$quiz)) af_card(sprintf("Quiz \u00B7 %d questions", length(t$quiz)), icon_txt = "\u2753",
      lapply(seq_along(t$quiz), function(i) { q <- t$quiz[[i]]
        tags$div(class = "af-q", tags$div(class = "af-q-n", sprintf("Q%d", i)),
          radioButtons(ns(paste0("q", i)), HTML(q$q), choiceNames = lapply(q$options, HTML), choiceValues = as.character(seq_along(q$options)), selected = character(0))) }),
      tags$div(class = "af-btns", actionButton(ns("quiz_submit"), "Check my answers", class = "af-btn"), actionButton(ns("quiz_reset"), "Clear", class = "af-btn-ghost")),
      uiOutput(ns("quiz_res"))),
    if (length(t$exit)) af_card(sprintf("Exit check \u00B7 %d questions to answer without notes", length(t$exit)), icon_txt = "\u270D",
      tags$p(class = "af-muted", "Write your answer first. Then reveal the key points, tick the ones your answer really covers, and save. ",
             "If Claude is connected, ask it for feedback on your wording and gaps."),
      lapply(seq_along(t$exit), function(i) { x <- t$exit[[i]]
        tags$div(class = "af-exit",
          tags$div(class = "af-exit-q", sprintf("E%d. ", i), HTML(x$q)),
          textAreaInput(ns(paste0("x", i)), NULL, rows = 4, width = "100%", placeholder = "Your answer, in your own words\u2026"),
          tags$div(class = "af-btns",
            actionButton(ns(paste0("xr", i)), "Reveal key points", class = "af-btn-ghost"),
            actionButton(ns(paste0("xc", i)), "Ask Claude for feedback", class = "af-btn-ghost")),
          uiOutput(ns(paste0("xk", i))), uiOutput(ns(paste0("xf", i)))) })),
    if (length(t$checklist)) af_card("Checklist", icon_txt = "\u2611",
      checkboxGroupInput(ns("checklist"), NULL, choiceNames = lapply(t$checklist, HTML), choiceValues = as.character(seq_along(t$checklist)), width = "100%"),
      actionButton(ns("checklist_save"), "Save checklist", class = "af-btn"))
  )
}

topic_read_ui <- function(t, col) {
  R <- t$reading
  books <- R$books %||% list()
  tagList(
    if (length(books)) tagList(tags$h3(class = "af-h3", "Book chapters for this topic"),
      html_table(data.frame(Book = vapply(books, function(b) { s <- gsub("<[^>]+>", "", ref_html(b$ref)); sprintf("<b>%s</b><br><span class='af-muted'>%s</span>", esc(sub("^.*\\([0-9]{4}\\) ", "", sub("\\. (Sebastopol|Early|Cambridge|Indianapolis|Raleigh).*$", "", s))), cite(b$ref)) }, ""),
                            Chapters = vapply(books, `[[`, "", "ch"), `Why read it` = vapply(books, function(b) b$why %||% "", ""), check.names = FALSE, stringsAsFactors = FALSE))),
    if (length(R$beyond)) tagList(tags$h3(class = "af-h3", "Beyond the books"), tags$ul(class = "af-list", lapply(R$beyond, function(b) tags$li(HTML(b))))),
    refs_box(c(vapply(books, `[[`, "", "ref"), R$refs %||% character(0)), id = paste0(t$id, "-refs"), title = "References for this topic (Harvard style)")
  )
}

topic_ui <- function(t, g) {
  ns <- NS(t$id); col <- GROUP_COL[[g$id]]
  tabs <- list(
    tabPanel(SUBTABS[["learn"]], value = "learn", topic_learn_ui(t, col)),
    tabPanel(SUBTABS[["arch"]], value = "arch", topic_arch_ui(t, col)),
    tabPanel(SUBTABS[["viz"]], value = "viz", topic_viz_ui(t, ns)),
    tabPanel(SUBTABS[["lab"]], value = "lab", topic_lab_ui(t, ns)),
    tabPanel(SUBTABS[["check"]], value = "check", topic_check_ui(t, ns, col)),
    tabPanel(SUBTABS[["read"]], value = "read", topic_read_ui(t, col)))
  tags$div(class = "af-topic", style = sprintf("--gc:%s;--gt:%s;", col, hex_tint(col, 0.10)),
    af_hero(t$title, t$summary, pills = c(t$phase, sprintf("%d code labs", length(t$labs %||% list())), sprintf("%d quiz questions", length(t$quiz %||% list()))),
            col = col, kicker = paste(g$title, "\u203A", t$short %||% t$title), icon_txt = t$icon %||% g$icon),
    do.call(tabsetPanel, c(list(id = ns("sub"), type = "pills"), tabs)))
}

topic_server <- function(t) moduleServer(t$id, function(input, output, session) {
  ns <- session$ns
  visited <- FALSE
  observeEvent(input$sub, { if (!visited) { visited <<- TRUE; log_event("visit", t$id, input$sub) } }, ignoreInit = FALSE)
  for (v in t$viz %||% character(0)) if (!is.null(VIZ[[v]]$server)) VIZ[[v]]$server(input, output, session)

  # ── Code lab ──
  labs <- t$labs %||% list(); attempts <- reactiveValues(); last_res <- reactiveValues(); hint_n <- reactiveVal(0)
  cur_lab <- reactive({ req(length(labs)); id <- input$lab_pick %||% labs[[1]]$id; Filter(function(l) l$id == id, labs)[[1]] })
  output$lab_rt <- renderUI({ l <- cur_lab(); if (tolower(l$lang) == "python") { p <- python_info(); if (p$ok) badge(paste("Python", p$version), PAL$ok) else badge("Python not found", PAL$err) } else badge(paste("R", getRversion()), PAL$ok) })
  output$lab_ui <- renderUI({
    l <- cur_lab(); ed <- ns(paste0("code_", l$id))
    tagList(
      af_grid(cols = 2,
        tags$div(class = "af-lab-brief",
          tags$div(class = "af-lab-title", badge(toupper(l$lang), if (tolower(l$lang) == "python") "#2563EB" else "#16A34A"), " ", l$title),
          tags$div(class = "af-lab-prompt", HTML(l$prompt)),
          tags$div(class = "af-lab-tests", tags$b(sprintf("%d tests", length(l$tests))), tags$ul(lapply(l$tests, function(x) tags$li(tags$code(x$expr)))))),
        tags$div(class = "af-lab-editor",
          tags$div(class = "ace-host", id = paste0("ace-", ed), `data-input` = ed, `data-lang` = tolower(l$lang), `data-run` = ns("run"), `data-code` = l$starter),
          tags$div(class = "af-btns",
            actionButton(ns("run"), "\u25B6 Run tests", class = "af-btn"),
            actionButton(ns("hint"), "Hint", class = "af-btn-ghost"),
            actionButton(ns("reset"), "Reset to starter", class = "af-btn-ghost"),
            actionButton(ns("sol"), "Show solution", class = "af-btn-ghost"),
            actionButton(ns("explain"), "Ask Claude to review", class = "af-btn-ghost")))),
      uiOutput(ns("lab_hint")), uiOutput(ns("lab_res")))
  })
  observeEvent(input$lab_pick, hint_n(0))
  observeEvent(input$run, {
    l <- cur_lab(); code <- input[[paste0("code_", l$id)]] %||% l$starter
    attempts[[l$id]] <- (attempts[[l$id]] %||% 0) + 1
    res <- withProgress(message = "Running your tests\u2026", value = 0.5, run_lab(l, code))
    last_res[[l$id]] <- res
    log_event("lab", t$id, l$id, score = if (identical(res$status, "ok")) res$passed else 0, max_score = length(l$tests),
              detail = list(lang = l$lang, status = res$status, attempt = attempts[[l$id]], code = substr(code, 1, 4000)))
  })
  output$lab_res <- renderUI({ l <- cur_lab(); lab_result_ui(last_res[[l$id]], l, attempts[[l$id]] %||% 1) })
  observeEvent(input$hint, { l <- cur_lab(); hint_n(min(length(l$hints), hint_n() + 1)) })
  output$lab_hint <- renderUI({ l <- cur_lab(); k <- hint_n(); if (k == 0 || !length(l$hints)) return(NULL)
    callout(paste(sprintf("<b>Hint %d of %d.</b> %s", seq_len(k), length(l$hints), unlist(l$hints[seq_len(k)])), collapse = "<br>"), "tip") })
  observeEvent(input$reset, { l <- cur_lab(); session$sendCustomMessage("af_ace_set", list(id = ns(paste0("code_", l$id)), code = l$starter)) })
  observeEvent(input$sol, { l <- cur_lab()
    showModal(modalDialog(title = paste("Reference solution \u00B7", l$title), size = "l", easyClose = TRUE,
      tags$p(class = "af-muted", "Try the hints first: reading a solution teaches less than finishing your own."),
      tags$pre(class = "af-code", l$solution), if (!is.null(l$takeaway)) callout(l$takeaway, "ok"),
      footer = tagList(actionButton(ns("sol_use"), "Load it into the editor", class = "af-btn-ghost"), modalButton("Close")))) })
  observeEvent(input$sol_use, { l <- cur_lab(); session$sendCustomMessage("af_ace_set", list(id = ns(paste0("code_", l$id)), code = l$solution)); removeModal() })
  observeEvent(input$explain, {
    l <- cur_lab(); code <- input[[paste0("code_", l$id)]] %||% l$starter; res <- last_res[[l$id]]
    if (!claude_has_key()) { showNotification("Connect Claude first (API & Design Studio > Claude Connection).", type = "warning"); return() }
    fails <- if (!is.null(res$tests)) paste(vapply(Filter(function(x) !isTRUE(x$passed), res$tests), function(x) paste0(x$expr, " -> got ", x$got %||% x$error %||% "", "; expected ", x$expected %||% ""), ""), collapse = "\n") else (res$error %||% "not run yet")
    r <- withProgress(message = "Asking Claude\u2026", value = 0.5, claude_call(paste0(
      "You are a patient tutor. A learner is solving this exercise:\n", gsub("<[^>]+>", "", l$prompt), "\n\nTheir ", l$lang, " code:\n```\n", code, "\n```\n\nFailing tests:\n", fails,
      "\n\nGive feedback in under 180 words: what is right, the one most important bug or gap, and a nudge (not the full solution). Use British English."), max_tokens = 600))
    showModal(modalDialog(title = "Claude's review", easyClose = TRUE, if (isTRUE(r$ok)) tags$div(class = "af-claude", HTML(gsub("\n", "<br>", esc(r$text)))) else callout(r$error, "warn")))
  })

  # ── Quiz ──
  quiz_out <- reactiveVal(NULL)
  observeEvent(input$quiz_submit, {
    ans <- vapply(seq_along(t$quiz), function(i) input[[paste0("q", i)]] %||% "", "")
    if (any(!nzchar(ans))) { showNotification(sprintf("Answer all %d questions first (%d left).", length(ans), sum(!nzchar(ans))), type = "warning"); return() }
    right <- vapply(seq_along(t$quiz), function(i) as.integer(ans[i]) == t$quiz[[i]]$answer, TRUE)
    log_event("quiz", t$id, "quiz", sum(right), length(right), detail = list(missed = which(!right)))
    quiz_out(list(ans = ans, right = right))
  })
  observeEvent(input$quiz_reset, { for (i in seq_along(t$quiz)) updateRadioButtons(session, paste0("q", i), selected = character(0)); quiz_out(NULL) })
  output$quiz_res <- renderUI({
    o <- quiz_out(); if (is.null(o)) return(NULL)
    fb <- quiz_feedback(sum(o$right), length(o$right), character(0))
    tagList(
      tags$div(class = "af-quiz-score", kpi(sprintf("%d / %d", sum(o$right), length(o$right)), "correct", if (mean(o$right) >= 0.7) PAL$ok else PAL$warn)),
      callout(fb$msg, fb$type),
      lapply(seq_along(t$quiz), function(i) { q <- t$quiz[[i]]
        tags$div(class = paste("af-qfb", if (o$right[i]) "ok" else "bad"),
          tags$b(sprintf("Q%d %s ", i, if (o$right[i]) "\u2713" else "\u2717")),
          if (!o$right[i]) tags$span(HTML(paste0("Correct answer: ", q$options[[q$answer]], ". "))),
          tags$span(HTML(q$why))) }))
  })

  # ── Exit check ──
  for (i in seq_along(t$exit)) local({
    k <- i; x <- t$exit[[k]]
    observeEvent(input[[paste0("xr", k)]], {
      output[[paste0("xk", k)]] <- renderUI(tags$div(class = "af-keys",
        tags$b("Key points a strong answer covers. Tick those yours really does:"),
        checkboxGroupInput(ns(paste0("xp", k)), NULL, choiceNames = lapply(x$points, HTML), choiceValues = as.character(seq_along(x$points)), width = "100%"),
        actionButton(ns(paste0("xs", k)), "Save my self-assessment", class = "af-btn")))
    })
    observeEvent(input[[paste0("xs", k)]], {
      got <- length(input[[paste0("xp", k)]] %||% character(0)); n <- length(x$points)
      log_event("exit", t$id, paste0("E", k), got, n, detail = list(answer = substr(input[[paste0("x", k)]] %||% "", 1, 3000)))
      showNotification(sprintf("Saved: %d of %d key points covered.", got, n), type = if (got / n >= 0.7) "message" else "warning")
    })
    observeEvent(input[[paste0("xc", k)]], {
      a <- input[[paste0("x", k)]] %||% ""
      if (nchar(trimws(a)) < 20) { showNotification("Write an answer of at least a sentence first.", type = "warning"); return() }
      if (!claude_has_key()) { showNotification("Connect Claude first (API & Design Studio > Claude Connection).", type = "warning"); return() }
      r <- withProgress(message = "Asking Claude\u2026", value = 0.5, claude_call(paste0(
        "You are an examiner for an AI engineering course. Question:\n", gsub("<[^>]+>", "", x$q), "\n\nKey points a strong answer covers:\n- ",
        paste(gsub("<[^>]+>", "", x$points), collapse = "\n- "), "\n\nLearner's answer:\n", a,
        "\n\nReply in British English, under 200 words, with: 1) which key points the answer covers, 2) what is missing or wrong, 3) one sentence that would most improve it. End with 'Score: N/", length(x$points), "' where N counts covered points."), max_tokens = 700))
      output[[paste0("xf", k)]] <- renderUI(if (isTRUE(r$ok)) tags$div(class = "af-claude", tags$b("Claude's feedback"), tags$div(HTML(gsub("\n", "<br>", esc(r$text))))) else callout(r$error, "warn"))
      if (isTRUE(r$ok)) { sc <- suppressWarnings(as.numeric(sub(".*Score:\\s*([0-9]+).*", "\\1", r$text))); if (!is.na(sc)) log_event("exit_ai", t$id, paste0("E", k), min(sc, length(x$points)), length(x$points)) }
    })
  })
  observeEvent(input$checklist_save, {
    sel <- input$checklist %||% character(0)
    for (j in seq_along(t$checklist)) log_event("check", t$id, paste0("C", j), as.numeric(as.character(j) %in% sel), 1)
    showNotification(sprintf("Checklist saved: %d of %d done.", length(sel), length(t$checklist)), type = "message")
  })

  output$mastery <- renderUI({
    STORE_TICK(); m <- topic_mastery(t$id); p <- m$parts
    part <- function(lbl, v, w) if (w > 0) tags$div(class = "af-mpart", tags$span(lbl), progress_bar(if (is.na(v)) 0 else v, GROUP_COL[[TOPIC_GROUP[[t$id]]]], if (is.na(v)) "not yet" else sprintf("%.0f%%", 100 * v)))
    af_card("Your feedback for this topic", icon_txt = "\U0001F3AF", class = "af-mastery",
      tags$div(class = "af-mastery-top", kpi(sprintf("%.0f%%", 100 * m$mastery), "topic mastery", GROUP_COL[[TOPIC_GROUP[[t$id]]]]), level_badge(m$level)),
      part("Quiz (best)", p[["quiz"]], m$weights[["quiz"]]), part("Code labs passed", p[["labs"]], m$weights[["labs"]]),
      part("Exit check (self-assessed)", p[["exit"]], m$weights[["exit"]]), part("Checklist", p[["check"]], m$weights[["check"]]),
      callout(next_action(m), if (m$level == "Mastered") "ok" else "tip"))
  })
})
