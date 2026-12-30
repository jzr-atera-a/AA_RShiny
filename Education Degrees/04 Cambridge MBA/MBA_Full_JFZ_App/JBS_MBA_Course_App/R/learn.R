# R/learn.R - study tools, ported from the TEC IMT app (after AgentForge Academy) and written for the MBA:
#   * "Concepts & formulas" (kind conceptos): key ideas, LaTeX formulas (KaTeX, bundled), step-by-step derivations,
#     a worked example with numbers and charts (R/conceptos.R).
#   * "Simulator" (kind sim): finance, economics, strategy and operations simulators with sliders, a Plotly chart,
#     the values the app computes and a "What it illustrates and what to try" guide (R/sims.R).
#   * "Code lab" (kind codelab): R exercises in the Ace editor, checked by hidden tests in a separate R process
#     (tools/practice/runner_r.R), with hints and the reference solution.
#   * "Self-check" (kind quiz): multiple-choice quiz with explanations, exit questions with key points and a mastery
#     card; results are kept on this computer and summarised in Tools > My progress.
# Content: data/units/<course>.json, tabs written by /home/claude/work/content/learn/*.py.

LEARN_KINDS <- c("conceptos", "sim", "codelab", "quiz")

# ---- progress store (outside the app folder, so reinstalling the app keeps it) --------------------------------------
PROG_DIR <- local({ d <- tryCatch(tools::R_user_dir("JBS_MBA_Course_App", "data"), error = function(e) file.path(tempdir(), "jbsmba"))
  Sys.getenv("JBS_PROGRESS_DIR", d) })
PROG_FILE <- file.path(PROG_DIR, "progress.csv")
PROG_COLS <- c("ts", "course", "kind", "item", "score", "max")
.prog <- new.env()
prog_load <- function() {
  if (!is.null(.prog$df)) return(.prog$df)
  df <- if (file.exists(PROG_FILE)) tryCatch(suppressWarnings(utils::read.csv(PROG_FILE, stringsAsFactors = FALSE, encoding = "UTF-8")), error = function(e) NULL) else NULL
  if (is.null(df) || !all(PROG_COLS %in% names(df))) df <- data.frame(ts = character(0), course = character(0), kind = character(0), item = character(0), score = numeric(0), max = numeric(0), stringsAsFactors = FALSE)
  .prog$df <- df[, PROG_COLS]; .prog$df
}
prog_add <- function(course, kind, item, score, max) {
  df <- prog_load()
  row <- data.frame(ts = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), course = as.character(course), kind = as.character(kind), item = as.character(item),
                    score = as.numeric(score), max = as.numeric(max), stringsAsFactors = FALSE)
  .prog$df <- rbind(df, row)
  tryCatch({ dir.create(PROG_DIR, recursive = TRUE, showWarnings = FALSE); utils::write.csv(.prog$df, PROG_FILE, row.names = FALSE, fileEncoding = "UTF-8") },
           error = function(e) app_log("WARN", "Could not save progress: ", conditionMessage(e)))
  invisible(TRUE)
}
course_mastery <- function(cid, df = prog_load()) {
  d <- df[df$course == cid, , drop = FALSE]; L <- LEARN_INDEX[[cid]] %||% list(quiz = 0, exit = 0, labs = 0)
  best <- function(k) { x <- d[d$kind == k & d$max > 0, , drop = FALSE]; if (!nrow(x)) NA else max(x$score / x$max) }
  q <- if (L$quiz) best("quiz") else NA
  lb <- if (L$labs) { x <- d[d$kind == "lab", , drop = FALSE]; if (!nrow(x)) NA else length(unique(x$item[x$score >= x$max])) / L$labs } else NA
  ex <- if (L$exit) { x <- d[d$kind == "exit", , drop = FALSE]; if (!nrow(x)) NA else mean(tapply(x$score / x$max, x$item, max)) * min(1, length(unique(x$item)) / L$exit) } else NA
  w <- c(quiz = if (L$quiz) 0.45 else 0, labs = if (L$labs) 0.3 else 0, exit = if (L$exit) 0.25 else 0)
  p <- c(quiz = q, labs = lb, exit = ex)
  m <- if (sum(w)) sum(w * ifelse(is.na(p), 0, p)) / sum(w) else 0
  lev <- if (!nrow(d)) "Not started" else if (m >= 0.85) "Mastered" else if (m >= 0.6) "Competent" else "In progress"
  list(mastery = m, parts = p, weights = w, level = lev, n = nrow(d), last = if (nrow(d)) max(d$ts) else NA)
}
mastery_next <- function(m) {
  p <- m$parts; w <- m$weights
  if (!m$n) return("Start with the units and the Concepts & formulas tab, then take the quiz.")
  if (w[["quiz"]] > 0 && (is.na(p[["quiz"]]) || p[["quiz"]] < 0.7)) return("Review the units and retake the quiz: read the explanation of every answer you missed.")
  if (w[["labs"]] > 0 && (is.na(p[["labs"]]) || p[["labs"]] < 1)) return("Finish the pending code labs; use the hints before looking at the solution.")
  if (w[["exit"]] > 0 && (is.na(p[["exit"]]) || p[["exit"]] < 0.8)) return("Answer the exit questions without notes and compare with the key points.")
  "Course mastered. Explain its main framework out loud, without notes, to fix it."
}
LEVEL_COL <- c("Not started" = "#90a4ae", "In progress" = "#2A6FB5", "Competent" = "#1e5a5a", "Mastered" = "#E8A020")

# ---- explanation layer (shared with the unit pages) --------------------------------------------------------------
vis_wrap <- function(v, el) {
  if (is.null(v$intro) || !nzchar(v$intro)) return(el)
  tags$div(class = "vis-item", tags$div(class = "vis-intro tex", tags$span(class = "vi-h", icon("info-circle"), " What you will see"), " ", HTML(md_inline(v$intro))), el)
}
ctx_quote <- function(x, label = "From the course material") {
  if (is.null(x) || is.null(x$q)) return(NULL)
  tags$div(class = "ctx-q", tags$div(class = "ctx-h", icon("folder-open"), " ", label), tags$div(class = "ctx-t", "\u201c", x$q, "\u201d"),
           if (nzchar(x$doc %||% "")) tags$div(class = "ctx-doc", "\u2014 ", x$doc))
}

# ---- UI pieces -----------------------------------------------------------------------------------------------------
mastery_ui <- function(cid) tags$div(class = "mastery-slot", uiOutput(paste0("mastery_", cid)))
mastery_card <- function(cid) {
  m <- course_mastery(cid)
  part <- function(lbl, k) if (m$weights[[k]] > 0) { v <- m$parts[[k]]
    tags$div(class = "m-part", tags$span(class = "m-l", lbl), tags$div(class = "hb-track", tags$div(class = "hb-fill", style = sprintf("width:%.0f%%", 100 * ifelse(is.na(v), 0, v)))),
             tags$span(class = "m-v", if (is.na(v)) "not yet" else sprintf("%.0f%%", 100 * v))) }
  tags$div(class = "mastery-card",
    tags$div(class = "m-top", tags$div(class = "m-ring", style = sprintf("--p:%.0f;--c:%s", 100 * m$mastery, LEVEL_COL[[m$level]]), tags$span(sprintf("%.0f%%", 100 * m$mastery))),
             tags$div(tags$div(class = "m-k", "Course mastery"), tags$div(class = "m-lev", style = paste0("color:", LEVEL_COL[[m$level]]), m$level),
                      tags$div(class = "muted small-p", if (m$n) paste0(m$n, " records \u00b7 last: ", m$last) else "No records on this computer yet."))),
    part("Quiz (best attempt)", "quiz"), part("Code labs passed", "labs"), part("Exit questions", "exit"),
    tags$div(class = "tip-box", icon("route"), " ", mastery_next(m)))
}
quiz_ui <- function(cid, quiz) {
  if (!length(quiz)) return(NULL)
  tags$div(class = "jbs-quiz", `data-course` = cid, `data-quiz` = as.character(jsonlite::toJSON(quiz, auto_unbox = TRUE)),
    tags$div(class = "lq-h", icon("question-circle"), sprintf(" Quiz \u00b7 %d questions", length(quiz))),
    tags$p(class = "muted", "Pick one answer per question and press Check answers: you get your score and the explanation of every answer. Your best attempt is kept."),
    tags$div(class = "lq-body"))
}
exit_ui <- function(cid, ex) {
  if (!length(ex)) return(NULL)
  tags$div(class = "jbs-exit", `data-course` = cid, `data-exit` = as.character(jsonlite::toJSON(ex, auto_unbox = TRUE)),
    tags$div(class = "lq-h", icon("pen-fancy"), sprintf(" Exit questions \u00b7 %d to answer without notes", length(ex))),
    tags$p(class = "muted", "Write your answer first. Then show the key points, tick the ones your answer covers and save your self-assessment."),
    tags$div(class = "lq-body"))
}
codelab_ui <- function(cid, labs) {
  if (!length(labs)) return(NULL)
  tagList(lapply(labs, function(l) {
    lid <- paste0(cid, "_", l$id)
    tags$div(class = "codelab", id = paste0("lab-", lid),
      tags$div(class = "cl-grid",
        tags$div(class = "cl-brief",
          tags$div(class = "cl-title", tags$span(class = "mchip", "R"), " ", l$title),
          tags$div(class = "cl-prompt tex", HTML(md_inline(l$prompt))),
          tags$div(class = "cl-tests", tags$b(sprintf("%d hidden tests compare your result with the reference solution:", length(l$tests))),
                   tags$ul(lapply(l$tests, function(x) tags$li(tags$code(x$expr))))),
          tags$details(class = "cl-hints", tags$summary(icon("lightbulb"), sprintf(" Hints (%d)", length(l$hints))), tags$ol(lapply(unlist(l$hints), function(h) tags$li(HTML(md_inline(h))))))),
        tags$div(class = "cl-editor",
          tags$div(class = "ace-host", id = paste0("ace-", lid), `data-lab` = lid, `data-code` = l$starter),
          tags$div(class = "cl-btns",
            tags$button(type = "button", class = "btn btn-gold cl-run", `data-lab` = lid, icon("play"), " Run the tests"),
            tags$button(type = "button", class = "btn btn-default cl-reset", `data-lab` = lid, icon("undo"), " Reset"),
            tags$button(type = "button", class = "btn btn-default cl-sol", `data-lab` = lid, icon("eye"), " Show solution"),
            tags$span(class = "muted small-p", "Ctrl/Cmd + Enter runs")),
          tags$pre(class = "cl-solution", style = "display:none", l$solution),
          tags$div(class = "cl-res", id = paste0("labres-", lid), tags$div(class = "muted", "Run the tests to see the result here."))))) }))
}

learn_page_ui <- function(c0, t) {
  cid <- c0$id; col <- TERM_COL[[c0$term]] %||% JBS$gold
  head <- hero(kicker = toupper(paste(c0$code %||% cid, t$tab, sep = " \u00b7 ")), title = t$title, subtitle = t$tagline, colour = col, badges = unlist(t$topics))
  lead <- if (!is.null(t$lead)) tags$div(class = "insight-box", tags$div(class = "ib-title", icon("lightbulb"), " The big idea"), tags$p(class = "tex", HTML(md_inline(t$lead))))
  body <- switch(t$kind,
    conceptos = conceptos_ui(c0, t),
    sim = tagList(lapply(seq_along(t$sims), function(k) sim_ui(t$sims[[k]], paste0(cid, "_", k)))),
    codelab = pbox("Code lab", icon_name = "code", status = "dark", sub = paste(length(t$labs), "exercises"),
      tags$div(class = "tip-box", icon("code"), " Write R in the editor and press ", tags$b("Run the tests"),
               ". Your code runs in a separate R process on this computer (5 s per test); the tests compare your results with the reference solution."),
      codelab_ui(cid, t$labs)),
    quiz = fluidRow(column(8, pbox("Self-check", icon_name = "question-circle", status = "primary", quiz_ui(cid, t$quiz), exit_ui(cid, t$exit))),
                    column(4, pbox("Mastery", icon_name = "medal", status = "warning", mastery_ui(cid),
      tags$div(class = "lq-side", tags$div(class = "lq-h", icon("compass"), " Study route"),
               tags$ol(tags$li("Units: notes, worked example and formulas."), tags$li("Concepts & formulas and the simulators, if the course has them."),
                       tags$li("Your written work for the course."), tags$li("This quiz and the exit questions."), tags$li("Code labs for the quantitative courses.")))))),
    NULL)
  tags$div(class = "pane unit-pane learn-pane", head, if (!identical(t$kind, "quiz")) lead, body)
}

LEARN_INDEX <- list()
build_learn_index <- function() {
  for (cid in names(UNITS)) {
    tabs <- UNITS[[cid]]$tabs; get <- function(k) Filter(function(t) identical(t$kind, k), tabs)
    a <- get("quiz"); cl <- get("codelab")
    LEARN_INDEX[[cid]] <<- list(quiz = sum(vapply(a, function(t) length(t$quiz), 0)), exit = sum(vapply(a, function(t) length(t$exit), 0)),
                                labs = sum(vapply(cl, function(t) length(t$labs), 0)), sim = sum(vapply(get("sim"), function(t) length(t$sims), 0)),
                                conceptos = length(get("conceptos")))
  }
}

# ---- code labs ---------------------------------------------------------------------------------------------------
LAB_INDEX <- list()
build_lab_index <- function() for (cid in names(UNITS)) for (t in UNITS[[cid]]$tabs) if (identical(t$kind, "codelab")) for (l in t$labs) LAB_INDEX[[paste0(cid, "_", l$id)]] <<- c(l, list(course = cid))
rscript_cmd <- function() file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
run_lab <- function(lab, code, timeout_total = 25) {
  job <- list(code = code, reference = lab$solution, setup = lab$setup %||% "", timeout = lab$timeout %||% 5,
              tests = lapply(lab$tests, function(t) list(name = t$name %||% t$expr, expr = t$expr, tol = t$tol %||% 1e-6, kind = t$kind %||% "eq")))
  f <- tempfile(fileext = ".json"); on.exit(unlink(f), add = TRUE)
  writeLines(enc2utf8(as.character(jsonlite::toJSON(job, auto_unbox = TRUE, null = "null"))), f, useBytes = TRUE)
  t0 <- Sys.time()
  out <- tryCatch(suppressWarnings(system2(rscript_cmd(), c("--vanilla", shQuote(normalizePath("tools/practice/runner_r.R")), shQuote(f)), stdout = TRUE, stderr = TRUE, timeout = timeout_total)),
                  error = function(e) structure(conditionMessage(e), status = 1))
  wall <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  line <- grep("^@@RESULT ", out, value = TRUE)
  if (length(line)) { res <- jsonlite::fromJSON(sub("^@@RESULT ", "", line[length(line)]), simplifyVector = FALSE); res$wall <- wall; return(res) }
  if (wall >= timeout_total - 0.5) return(list(status = "timeout", error = sprintf("Stopped after %.0f s. Check for an endless loop.", wall), wall = wall))
  list(status = "internal_error", error = paste(tail(out, 12), collapse = "\n"), wall = wall)
}
lab_result_html <- function(res, lab) {
  if (!identical(res$status, "ok")) return(as.character(tags$div(class = "cl-r bad",
    tags$div(class = "cl-rv", switch(res$status, compile_error = "Syntax error", runtime_error = "Your code stopped with an error", timeout = "Time limit reached", "Internal error")),
    tags$pre(class = "cl-err", res$error %||% ""), if (length(lab$hints)) tags$div(class = "tip-box", icon("lightbulb"), " ", HTML(md_inline(lab$hints[[1]]))))))
  ok <- res$passed == res$total
  as.character(tags$div(class = paste("cl-r", if (ok) "ok" else "bad"),
    tags$div(class = "cl-rv", if (ok) sprintf("All %d tests passed", res$total) else sprintf("%d of %d tests passed", res$passed, res$total), tags$span(class = "muted", sprintf(" \u00b7 %.1f s", res$wall %||% 0))),
    if (ok && !is.null(lab$takeaway)) tags$div(class = "success-box", icon("check-circle"), " ", HTML(md_inline(lab$takeaway))),
    lapply(res$tests, function(t) tags$div(class = paste("cl-t", if (isTRUE(t$passed)) "pass" else "fail"),
      tags$b(if (isTRUE(t$passed)) "\u2713 " else "\u2717 "), tags$code(t$expr),
      if (!isTRUE(t$passed)) tags$div(class = "cl-td", if (!is.null(t$error)) tags$div(tags$b("Error: "), t$error),
                                      if (!is.null(t$got)) tags$div(tags$b("You got: "), tags$code(t$got)), if (!is.null(t$expected)) tags$div(tags$b("Expected: "), tags$code(t$expected))))),
    if (!ok && length(lab$hints)) tags$div(class = "tip-box", icon("lightbulb"), " ", tags$b("Hint: "), HTML(md_inline(lab$hints[[min(length(lab$hints), 1 + res$passed %% length(lab$hints))]]))),
    if (nzchar(res$stdout %||% "")) tags$details(tags$summary("Output of your code"), tags$pre(class = "cl-err", res$stdout))))
}

# ---- server ------------------------------------------------------------------------------------------------------
learn_server <- function(input, output, session) {
  tick <- reactiveVal(0)
  observeEvent(input$jbs_prog, { p <- input$jbs_prog
    if (is.null(p$course) || !(p$kind %in% c("quiz", "exit"))) return()
    prog_add(p$course, p$kind, p$item %||% p$kind, p$score, p$max); tick(tick() + 1) })
  observeEvent(input$jbs_lab_run, { r <- input$jbs_lab_run; lab <- LAB_INDEX[[r$id %||% ""]]; if (is.null(lab)) return()
    res <- tryCatch(run_lab(lab, r$code %||% ""), error = function(e) list(status = "internal_error", error = conditionMessage(e)))
    if (identical(res$status, "ok")) { prog_add(lab$course, "lab", lab$id, res$passed, res$total); tick(tick() + 1) }
    session$sendCustomMessage("jbs_lab_res", list(id = r$id, html = lab_result_html(res, lab))) })
  for (cid in names(UNITS)) if (any(vapply(UNITS[[cid]]$tabs, function(t) identical(t$kind, "quiz"), TRUE))) local({ cc <- cid
    output[[paste0("mastery_", cc)]] <- renderUI({ tick(); mastery_card(cc) }) })
  for (cid in names(UNITS)) for (t in UNITS[[cid]]$tabs) if (identical(t$kind, "sim")) for (k in seq_along(t$sims)) sim_server(t$sims[[k]], paste0(cid, "_", k), input, output)
  output$progress_page <- renderUI({ tick(); progress_page_body() })
}

# ---- Tools > My progress -----------------------------------------------------------------------------------------
progress_ui <- function(id) tagList(
  hero(kicker = "TOOLS \u00b7 MY PROGRESS", title = "My progress",
       subtitle = "Your mastery of each course from its quiz, code labs and exit questions. Saved on this computer; reinstalling the app keeps it.",
       badges = c("Quizzes", "Code labs", "Exit questions")),
  uiOutput("progress_page"))
progress_page_body <- function() {
  df <- prog_load(); cs <- all_courses(); ids <- intersect(names(cs), names(LEARN_INDEX))
  ms <- lapply(ids, course_mastery, df = df); names(ms) <- ids
  mv <- vapply(ms, function(m) m$mastery, 0); lev <- vapply(ms, function(m) m$level, "")
  terms <- vapply(ids, function(i) cs[[i]]$term %||% "", "")
  kp <- function(v, l) tags$div(class = "stat-card", tags$div(class = "stat-v", v), tags$div(class = "stat-l", l))
  o <- order(-mv)
  tagList(
    pbox("Summary", icon_name = "medal", status = "warning",
      tags$div(class = "kpi-row prog-kpis", kp(sum(lev != "Not started"), "courses started"), kp(sum(lev == "Mastered"), "courses mastered"),
        kp(sprintf("%.0f%%", 100 * mean(mv)), "average mastery"), kp(sum(df$kind == "quiz"), "quizzes taken"),
        kp(length(unique(paste(df$course, df$item)[df$kind == "lab" & df$score >= df$max])), "code labs passed"), kp(nrow(df), "records saved")),
      tags$p(class = "muted", "Mastery = 45% quiz + 30% code labs + 25% exit questions (weights adapt to what each course offers). File: ", tags$code(PROG_FILE))),
    pbox("Courses", icon_name = "th-list", status = "primary",
      tags$div(class = "ft-table-wrap", tags$table(class = "kv-table prog-table", tags$tr(lapply(c("Course", "Term", "Level", "Mastery", "Quiz", "Labs", "Exit", "Last record"), tags$th)),
        lapply(ids[o], function(i) { m <- ms[[i]]; c0 <- cs[[i]]; f <- function(v) if (is.na(v)) "\u2013" else sprintf("%.0f%%", 100 * v)
          tags$tr(tags$td(go_link(i, tags$b(i), " ", c0$name %||% c0$title)), tags$td(tools::toTitleCase(terms[[i]])),
                  tags$td(tags$span(class = "mchip", style = paste0("background:", LEVEL_COL[[m$level]], ";color:#fff"), m$level)), tags$td(f(m$mastery)),
                  tags$td(f(m$parts[["quiz"]])), tags$td(f(m$parts[["labs"]])), tags$td(f(m$parts[["exit"]])), tags$td(m$last %||% "")) })))))
}
