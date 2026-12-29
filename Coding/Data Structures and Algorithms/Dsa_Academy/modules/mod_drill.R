# modules/mod_drill.R — Trace Drill (10.0): "what happens next?" on the 1,316 recorded steps of the LeetCode 150
# worked examples. The diagram stops at a step; you pick the next step from four options; the animation then plays the
# real step. Active recall on algorithm traces is the skill a whiteboard interview tests. Attempts go to drill_attempts.

DRILL_POOL <- local({ ps <- LC150$problems
  keep <- vapply(ps, function(p) !identical(p$diagram$type, "flow") && length(p$diagram$frames) >= 3, TRUE); ps <- ps[keep]
  lapply(ps, function(p) list(id = p$id, title = p$title, family = p$family, difficulty = p$difficulty, spec = p$diagram,
    caps = vapply(p$diagram$frames, function(f) as.character(f$cap %||% f$note %||% ""), ""), details = vapply(p$diagram$frames, function(f) as.character(f$detail %||% ""), ""))) })
DRILL_FAMILIES <- unique(vapply(DRILL_POOL, `[[`, "", "family"))

drill_make <- function(fam = "", diff = "", missed = NULL) {   # missed: data.frame(problem_id, step) to review
  pool <- Filter(function(p) (!nzchar(fam) || p$family == fam) && (!nzchar(diff) || p$difficulty == diff), DRILL_POOL)
  if (!is.null(missed)) pool <- Filter(function(p) p$id %in% missed$problem_id, pool)
  if (!length(pool)) return(NULL)
  p <- pool[[sample(length(pool), 1)]]; n <- length(p$caps); i <- sample(0:(n - 2), 1)
  if (!is.null(missed)) { st <- missed$step[missed$problem_id == p$id] - 1; st <- st[st >= 0 & st <= n - 2]; if (length(st)) i <- st[sample(length(st), 1)] }
  right <- p$caps[i + 2]; others <- unique(p$caps[-c(i + 1, i + 2)]); others <- setdiff(others[nzchar(others)], right)
  if (length(others) < 3) { fam_caps <- unique(unlist(lapply(Filter(function(q) q$family == p$family && q$id != p$id, DRILL_POOL), `[[`, "caps")))
    others <- unique(c(others, sample(setdiff(fam_caps, c(right, p$caps[i + 1])), min(6, length(setdiff(fam_caps, c(right, p$caps[i + 1]))))))) }
  opts <- sample(c(right, sample(others, min(3, length(others))))); list(p = p, i = i, opts = opts, right = right, t0 = Sys.time())
}

drill_ui <- function(id) { ns <- NS(id)
  tagList(topic_hero("\U0001F3AF", "Trace Drill", "Can you run the algorithm in your head? The diagram stops part-way through a worked example; choose what the algorithm does next, then watch the real step play. It is the skill an interviewer checks when they ask you to dry-run your code.",
                     c(sprintf("%d algorithms", length(DRILL_POOL)), sprintf("%s recorded steps", format(sum(vapply(DRILL_POOL, function(p) length(p$caps), 1L)), big.mark = ",")), "Instant feedback", "Accuracy by family")),
    fluidRow(
      box(title = "Drill settings and score", status = "primary", solidHeader = TRUE, width = 4,
        selectInput(ns("fam"), "Algorithm family", c("All families" = "", setNames(DRILL_FAMILIES, DRILL_FAMILIES))), selectInput(ns("diff"), "Difficulty", c("Any" = "", "Easy", "Medium", "Hard")),
        checkboxInput(ns("missed"), "Only steps I got wrong last time", FALSE),
        actionButton(ns("new"), "\u25B6 New question", class = "btn-dsa"), tags$hr(), uiOutput(ns("score")), plotlyOutput(ns("byfam"), height = "300px")),
      box(title = "What happens next?", status = "success", solidHeader = TRUE, width = 8, uiOutput(ns("head")),
        tags$div(id = ns("viz"), class = "lc-viz drill-viz"), uiOutput(ns("opts")), uiOutput(ns("fb")))))
}

drill_server <- function(id, progress = NULL, bus = NULL) moduleServer(id, function(input, output, session) {
  cur <- reactiveVal(NULL); sess <- reactiveValues(n = 0, ok = 0, streak = 0, best = 0); answered <- reactiveVal(NULL); tick <- reactiveVal(0)
  missed <- reactive({ d <- hist(); if (!nrow(d)) return(d[0, c("problem_id", "step")])
    d <- d[order(d$id), ]; key <- paste(d$problem_id, d$step); last <- d[!duplicated(key, fromLast = TRUE), ]; last[last$correct == 0, c("problem_id", "step")] })
  ask <- function() { q <- drill_make(input$fam %||% "", input$diff %||% "", if (isTRUE(input$missed)) missed() else NULL)
    if (is.null(q)) { showNotification(if (isTRUE(input$missed)) "Nothing to review: you answered every step right last time." else "No algorithms match these filters.", type = "warning"); return() }
    cur(q); answered(NULL); session$sendCustomMessage("dsa-drill-show", list(id = session$ns("viz"), spec = q$p$spec, i = q$i)) }
  observeEvent(input$new, ask())
  observeEvent(input$ans, { q <- cur(); req(q, is.null(answered())); k <- as.integer(input$ans); ok <- identical(q$opts[k], q$right)
    answered(list(k = k, ok = ok)); sess$n <- sess$n + 1; sess$ok <- sess$ok + ok; sess$streak <- if (ok) sess$streak + 1 else 0; sess$best <- max(sess$best, sess$streak)
    db_insert("drill_attempts", list(ts = now_ts(), day = today(), problem_id = q$p$id, family = q$p$family, step = q$i + 1, correct = as.integer(ok), seconds = as.numeric(difftime(Sys.time(), q$t0, units = "secs"))))
    tick(tick() + 1); session$sendCustomMessage("dsa-drill-next", list(id = session$ns("viz"), i = q$i + 1)) })
  output$head <- renderUI({ q <- cur(); a <- answered(); if (is.null(q)) return(callout("Press <b>New question</b>. Tip: say the next step out loud before you look at the options.", "info"))
    tags$div(class = "drill-head", tags$div(tags$b(sprintf("%d. %s", LC150$problems[[q$p$id]]$num %||% 0, q$p$title)), tags$span(class = "hint", if (is.null(a)) sprintf(" \u00B7 %s \u00B7 %s \u00B7 stopped after step %d of %d", q$p$family, q$p$difficulty, q$i + 1, length(q$p$caps)) else sprintf(" \u00B7 %s \u00B7 %s \u00B7 now showing step %d of %d", q$p$family, q$p$difficulty, q$i + 2, length(q$p$caps)))),
             tags$div(class = "drill-now", tags$span(class = "drill-tag", "Where we are"), tags$b(q$p$caps[q$i + 1]), if (nzchar(q$p$details[q$i + 1])) tags$div(class = "hint", q$p$details[q$i + 1]))) })
  output$opts <- renderUI({ q <- cur(); req(q); a <- answered()
    tags$div(class = "drill-opts", lapply(seq_along(q$opts), function(k) { cls <- "drill-opt"
      if (!is.null(a)) { if (identical(q$opts[k], q$right)) cls <- paste(cls, "right") else if (k == a$k) cls <- paste(cls, "wrong") }
      tags$button(class = cls, disabled = if (!is.null(a)) NA else NULL, onclick = sprintf("Shiny.setInputValue('%s', %d, {priority:'event'})", session$ns("ans"), k), tags$span(class = "drill-letter", LETTERS[k]), q$opts[k]) })) })
  output$fb <- renderUI({ a <- answered(); q <- cur(); req(a, q)
    tagList(callout(sprintf("%s <b>Next step:</b> %s<br>%s", if (a$ok) "\u2705 Correct." else "\u274C Not quite.", htmltools::htmlEscape(q$right), htmltools::htmlEscape(q$p$details[q$i + 2])), if (a$ok) "success" else "warning"),
            tags$div(class = "stepper-btns", actionButton(session$ns("new2"), "\u25B6 Next question", class = "btn-dsa"), tags$button(class = "btn btn-dsa-outline", onclick = js_set("goto_tab", "'leetcode'"), "Open the full animation in LeetCode 150"))) })
  observeEvent(input$new2, ask())
  hist <- reactive({ tick(); bus$db_tick; d <- mem_tbl("drill_attempts"); d })
  output$score <- renderUI({ d <- hist(); acc_all <- if (nrow(d)) mean(d$correct, na.rm = TRUE) else NA
    tagList(kpi_row(kpi(sprintf("%d / %d", sess$ok, sess$n), "correct this session", COL$pri), kpi(sess$streak, sprintf("streak (best %d)", sess$best), COL$warn),
            kpi(if (is.na(acc_all)) "\u2014" else sprintf("%.0f%%", 100 * acc_all), sprintf("all-time accuracy (%d)", nrow(d)), COL$ok)),
            tags$p(class = "hint", sprintf("%d step(s) waiting in \u2018Only steps I got wrong\u2019.", nrow(missed())))) })
  output$byfam <- renderPlotly({ d <- hist(); req(nrow(d) > 0); a <- aggregate(correct ~ family, d, function(x) c(mean(x), length(x))); a <- data.frame(family = a$family, acc = a$correct[, 1], n = a$correct[, 2]); a <- a[order(a$acc), ]
    plot_ly(a, x = ~acc, y = ~factor(family, levels = family), type = "bar", orientation = "h", marker = list(color = ifelse(a$acc >= 0.8, COL$ok, ifelse(a$acc >= 0.5, COL$warn, COL$err))), text = ~sprintf("%.0f%% of %d", 100 * acc, n), textposition = "auto") %>%
      dsa_layout(xt = "accuracy by family") %>% layout(xaxis = list(range = c(0, 1), tickformat = ".0%")) })
})
