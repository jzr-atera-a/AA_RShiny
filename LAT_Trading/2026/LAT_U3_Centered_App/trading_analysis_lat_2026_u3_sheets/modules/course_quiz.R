# modules/course_quiz.R - Course Quiz: the 240-question questionnaire of the six-week (six-step) course, the same bank
# (www/quiz/lat_u3_quiz.json), options and feedback as the Flutter app. Tabs: Take a quiz (weeks, topics, difficulty,
# number, practice or exam mode, which questions, timer, pass mark; feedback after each answer or at the end), Progress
# (per week, per topic, weak topics, history), Review mistakes, Question bank (study mode). Each finished quiz is saved to
# BigQuery as event QUIZ; quizzes from the phone and from this app are read back as one history.
quiz_bank <- local({ b <- NULL; function() { if (is.null(b)) b <<- quiz_load(); b } })

quiz_dl_ui <- function(ns, id) tags$div(style = "margin:4px 0 8px 0;", tags$span(style = "font-size:12px; font-weight:600; margin-right:6px;", "Save:"),
  downloadButton(ns(paste0(id, "_csv")), "CSV", class = "btn-xs"), downloadButton(ns(paste0(id, "_html")), "HTML", class = "btn-xs"), downloadButton(ns(paste0(id, "_pdf")), "PDF", class = "btn-xs"), downloadButton(ns(paste0(id, "_all")), "All formats (zip)", class = "btn-xs"))

course_quiz_ui <- function(id) { ns <- NS(id); b <- quiz_bank()
  wk <- setNames(vapply(b$weeks, function(w) w$week, 1L), vapply(b$weeks, function(w) sprintf("Week %d (step %d): %s", w$week, w$step, w$title), ""))
  tagList(
    tags$h2("Course Questionnaire (Weeks 1-6)"),
    cc_rec_note("240 multiple-choice questions, 40 for each week (step) of the LAT Unit 3 course, written for the app from the lecture schedule (not the LAT quizzes). The same questions, options and feedback as the phone app; quizzes from both are kept together in BigQuery (event QUIZ)."),
    tabsetPanel(id = ns("tabs"),
      tabPanel("Take a quiz", value = "take",
        conditionalPanel(sprintf("output['%s'] == 'setup'", ns("stage")),
          fluidRow(column(6, checkboxGroupInput(ns("weeks"), "Weeks (none ticked = all six)", choices = wk)),
                   column(6, selectizeInput(ns("topics"), "Topics (empty = all)", choices = quiz_topics_of(b), multiple = TRUE, width = "100%"),
                          actionLink(ns("weak_topics"), "Choose my weak topics"),
                          checkboxGroupInput(ns("diff"), "Difficulty (none ticked = all)", choices = setNames(1:3, quiz_difficulty), inline = TRUE))),
          fluidRow(column(4, selectInput(ns("pool"), "Which questions", quiz_pools)),
                   column(4, selectInput(ns("count"), "How many", c("10 questions" = 10, "20 questions" = 20, "40 questions (a full week)" = 40, "60 questions" = 60, "All matching" = 0))),
                   column(4, selectInput(ns("mode"), "Mode", quiz_modes))),
          fluidRow(column(4, selectInput(ns("minutes"), "Time limit", c("No time limit" = 0, "5 minutes" = 5, "10 minutes" = 10, "20 minutes" = 20, "40 minutes" = 40, "60 minutes" = 60))),
                   column(4, selectInput(ns("pass"), "Pass mark", c("60%" = 60, "70% (default)" = 70, "80%" = 80, "90%" = 90), selected = 70)),
                   column(4, checkboxInput(ns("shq"), "Shuffle the questions", TRUE), checkboxInput(ns("sho"), "Shuffle the answers (A-D)", TRUE))),
          uiOutput(ns("matching")),
          actionButton(ns("start"), "Start the quiz", icon = icon("play"), class = "btn-success"), actionButton(ns("mock"), "Mock exam set-up", icon = icon("clipboard-list")),
          uiOutput(ns("where"))),
        conditionalPanel(sprintf("output['%s'] == 'run'", ns("stage")), uiOutput(ns("runner"))),
        conditionalPanel(sprintf("output['%s'] == 'done'", ns("stage")), uiOutput(ns("results")),
          tags$h4("By topic"), save_DTOutput(ns("res_topic")), quiz_dl_ui(ns, "dl_res_topic"),
          tags$h4("Every question with the right answer and why"), cc_rec_note("Green = right, red = wrong or not answered."), save_DTOutput(ns("res_review")), quiz_dl_ui(ns, "dl_review"))),
      tabPanel("Progress", value = "progress",
        uiOutput(ns("prog_head")),
        tags$h4("Progress by week"), cc_rec_note("Answered = different questions tried at least once. Mastered = right the last two times. Best / last quiz = quizzes on that week only."), save_DTOutput(ns("prog_week")), quiz_dl_ui(ns, "dl_week"),
        tags$h4("Progress by topic"), uiOutput(ns("prog_weak")), save_DTOutput(ns("prog_topic")), quiz_dl_ui(ns, "dl_topic"),
        tags$h4("Quiz history"), cc_rec_note("Every finished quiz, newest first, from this app and the phone (BigQuery event QUIZ)."), actionButton(ns("reload"), "Read the quizzes again from BigQuery", icon = icon("rotate")),
        save_DTOutput(ns("prog_hist")), quiz_dl_ui(ns, "dl_hist")),
      tabPanel("Review mistakes", value = "mistakes",
        uiOutput(ns("mis_head")), actionButton(ns("mis_go"), "Practise them", icon = icon("rotate-right"), class = "btn-success"), save_DTOutput(ns("mis_tbl")), quiz_dl_ui(ns, "dl_mis")),
      tabPanel("Question bank", value = "bank",
        cc_rec_note("Study mode: every question with its answer and explanation. Click a question to show its answer."),
        fluidRow(column(5, selectInput(ns("bk_week"), "Week", c("All weeks (240)" = 0, wk))), column(4, textInput(ns("bk_find"), "Search the questions")), column(3, checkboxInput(ns("bk_all"), "Show every answer", FALSE))),
        quiz_dl_ui(ns, "dl_bank"), uiOutput(ns("bk_list")))))
}

course_quiz_server <- function(id, store) { moduleServer(id, function(input, output, session) { ns <- session$ns; b <- quiz_bank()
  attempts <- reactiveVal(list()); cur <- reactiveVal(NULL); idx <- reactiveVal(1L); revealed <- reactiveVal(FALSE); deadline <- reactiveVal(NULL); saved <- reactiveVal(""); qstart <- reactiveVal(Sys.time())
  load_history <- function() { ev <- tryCatch({ store$invalidate("events"); store$current("events") }, error = function(e) NULL); a <- quiz_attempts_from_events(b, ev)
    mine <- Filter(function(x) !(x$attempt_id %in% vapply(a, `[[`, "", "attempt_id")), attempts()); attempts(c(a, mine)) }
  session$onFlushed(function() isolate(load_history()), once = TRUE); observeEvent(input$reload, { load_history(); showNotification("Quizzes read again.", type = "message") })
  cfg <- reactive(quiz_config(weeks = as.integer(input$weeks %||% integer(0)), topics = input$topics %||% character(0), difficulty = as.integer(input$diff %||% integer(0)), count = as.integer(input$count %||% 10),
                              mode = input$mode %||% "practice", pool = input$pool %||% "all", shuffle_questions = isTRUE(input$shq), shuffle_options = isTRUE(input$sho), minutes = as.integer(input$minutes %||% 0), pass_pct = as.integer(input$pass %||% 70)))
  ans <- reactive(quiz_answers(b, attempts()))
  observeEvent(input$weeks, { t <- quiz_topics_of(b, as.integer(input$weeks %||% integer(0))); updateSelectizeInput(session, "topics", choices = t, selected = intersect(input$topics, t)) }, ignoreNULL = FALSE)
  observeEvent(input$weak_topics, { w <- quiz_weak_topics(ans(), cfg()$pass_pct); if (!length(w)) showNotification("No weak topic yet (needs 3 or more answers under the pass mark).", type = "message") else updateSelectizeInput(session, "topics", selected = intersect(w, quiz_topics_of(b, cfg()$weeks))) })
  observeEvent(input$mock, { updateCheckboxGroupInput(session, "weeks", selected = character(0)); updateSelectizeInput(session, "topics", selected = character(0)); updateCheckboxGroupInput(session, "diff", selected = character(0))
    updateSelectInput(session, "count", selected = 40); updateSelectInput(session, "mode", selected = "exam"); updateSelectInput(session, "pool", selected = "all") })
  output$matching <- renderUI({ c0 <- cfg(); c0$count <- 0L; c0$shuffle_questions <- FALSE; n <- length(quiz_build(b, c0, attempts(), seed = 1))
    cc_rec_note(sprintf("%d question(s) match%s.", n, if (cfg()$count > 0 && n > cfg()$count) sprintf("; %d will be asked", cfg()$count) else "")) })
  output$where <- renderUI({ a <- ans(); if (!nrow(a)) return(NULL); w <- quiz_weak_topics(a, cfg()$pass_pct)
    tags$div(style = "margin-top:12px;", tags$b("Where you are: "), sprintf("%d of 240 answered · %d mastered · %d to review.", length(unique(a$id)), length(quiz_mastered_ids(a)), length(quiz_wrong_ids(a))),
             if (length(w)) tags$div(sprintf("Weak topics: %s.", paste(head(w, 5), collapse = ", ")))) })

  stage <- reactive({ a <- cur(); if (is.null(a)) "setup" else if (is.null(a$finished)) "run" else "done" })
  output$stage <- renderText(stage()); outputOptions(output, "stage", suspendWhenHidden = FALSE)
  start_with <- function(items, cfg0) { if (!length(items)) { showNotification(switch(cfg0$pool, wrong = "No mistakes to practise in this selection: well done.", new = "You have answered every question in this selection: choose \"All matching questions\".", "No question matches these choices."), type = "warning"); return(invisible(FALSE)) }
    cur(quiz_new_attempt(items, cfg0)); idx(1L); revealed(FALSE); qstart(Sys.time()); deadline(if (cfg0$minutes > 0) Sys.time() + cfg0$minutes * 60 else NULL); updateTabsetPanel(session, "tabs", "take"); invisible(TRUE) }
  observeEvent(input$start, start_with(quiz_build(b, cfg(), attempts()), cfg()))
  start_only <- function(ids, label) { c0 <- cfg(); c0$label <- label; it <- lapply(ids, function(i) quiz_item(b$questions[[i]], c0$shuffle_options)); if (c0$shuffle_questions && length(it) > 1) it <- it[sample(length(it))]; start_with(it, c0) }
  tick <- function() { a <- cur(); if (is.null(a) || !is.null(a$finished)) return(); k <- idx(); a$items[[k]]$ms <- a$items[[k]]$ms + as.numeric(difftime(Sys.time(), qstart(), units = "secs")) * 1000; qstart(Sys.time()); cur(a) }
  finish <- function() { a <- cur(); if (is.null(a) || !is.null(a$finished)) return(); tick(); a <- cur(); a$finished <- Sys.time(); cur(a); attempts(c(attempts(), list(a))); deadline(NULL)
    w <- tryCatch(store$write("events", quiz_event_row(b, a)), error = function(e) paste("error:", conditionMessage(e)))
    saved(if (identical(as.character(w), "bigquery")) "Saved to BigQuery (event QUIZ)." else if (identical(as.character(w), "pending")) "Kept in this session; queued for BigQuery." else sprintf("Kept in this session (BigQuery: %s).", w)) }
  observe({ d <- deadline(); if (is.null(d)) return(); invalidateLater(1000); if (Sys.time() >= d) isolate(finish()) })

  observeEvent(input$opt, { a <- cur(); req(a, is.null(a$finished)); k <- idx(); it <- a$items[[k]]; practice <- a$config$mode == "practice"; if (practice && revealed()) return()
    a$items[[k]]$chosen <- it$order[as.integer(input$opt)]; cur(a); if (practice) { tick(); revealed(TRUE) } })
  go <- function(i) { a <- cur(); req(a); if (i < 1 || i > length(a$items)) return(); if (a$config$mode != "practice") tick(); idx(i); qstart(Sys.time()); revealed(a$config$mode == "practice" && !is.na(a$items[[i]]$chosen)) }
  observeEvent(input$nxt, go(idx() + 1L)); observeEvent(input$prv, go(idx() - 1L)); observeEvent(input$go, go(as.integer(input$go)))
  observeEvent(input$flag, { a <- cur(); k <- idx(); a$items[[k]]$flagged <- !isTRUE(a$items[[k]]$flagged); cur(a) })
  observeEvent(input$submit, { a <- cur(); s <- quiz_score(b, a); miss <- s$total - s$answered; fl <- sum(vapply(a$items, function(i) isTRUE(i$flagged), TRUE))
    if (miss > 0 || fl > 0) showModal(modalDialog(title = "Submit now?", paste(c(if (miss > 0) sprintf("%d question(s) not answered (they count as wrong).", miss), if (fl > 0) sprintf("%d question(s) flagged for review.", fl)), collapse = " "),
      footer = tagList(modalButton("Go back"), actionButton(ns("submit_ok"), "Submit", class = "btn-primary")))) else finish() })
  observeEvent(input$submit_ok, { removeModal(); finish() })
  observeEvent(input$leave, showModal(modalDialog(title = "Leave this quiz?", "Your answers to this quiz will not be kept.", footer = tagList(modalButton("Stay"), actionButton(ns("leave_ok"), "Leave")))))
  observeEvent(input$leave_ok, { removeModal(); cur(NULL); deadline(NULL) })

  output$runner <- renderUI({ a <- cur(); req(a, is.null(a$finished)); k <- idx(); n <- length(a$items); it <- a$items[[k]]; q <- b$questions[[it$id]]; practice <- a$config$mode == "practice"; rv <- revealed()
    cs <- quiz_correct_shown(b, it); ch <- if (is.na(it$chosen)) NA_integer_ else match(it$chosen, it$order); d <- deadline(); if (!is.null(d)) invalidateLater(1000)
    left <- if (is.null(d)) NULL else max(0, as.numeric(difftime(d, Sys.time(), units = "secs"))); s <- quiz_score(b, a)
    opt <- function(j) { bg <- if (practice && rv) { if (j == cs) "#DCFCE7" else if (isTRUE(j == ch)) "#FEE2E2" else "#fff" } else if (isTRUE(j == ch)) "#CCFBF1" else "#fff"
      mark <- if (practice && rv) { if (j == cs) " ✔" else if (isTRUE(j == ch)) " ✘" else "" } else ""
      tags$div(onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'})", ns("opt"), j), style = sprintf("cursor:pointer; background:%s; border:%s; border-radius:10px; padding:10px 12px; margin:6px 0;", bg, if (isTRUE(j == ch)) "2px solid #008A82" else "1px solid #CBD5E1"),
               tags$b(paste0(quiz_letter(j), ". ")), q$options[it$order[j]], tags$b(mark)) }
    tagList(
      tags$div(style = "display:flex; justify-content:space-between; align-items:center;", tags$b(sprintf("Question %d of %d · %s", k, n, a$config$label)), if (!is.null(left)) tags$span(style = sprintf("font-weight:700; color:%s;", if (left < 60) "#B91C1C" else "#0F172A"), icon("clock"), sprintf(" %d:%02d", floor(left / 60), round(left) %% 60))),
      tags$div(class = "progress", style = "height:8px; margin:6px 0;", tags$div(class = "progress-bar", style = sprintf("width:%.0f%%; background:#008A82;", 100 * k / n))),
      if (practice) tags$div(style = "font-size:12.5px;", sprintf("Score so far: %d right of %d answered", s$correct, s$answered)),
      tags$div(style = "margin:8px 0;", tags$span(class = "label label-default", sprintf("Week %d · step %d", q$week, q$step)), " ", tags$span(class = "label label-info", q$topic), " ", tags$span(class = "label label-default", quiz_difficulty[[as.character(q$difficulty)]])),
      tags$div(style = "font-size:17px; font-weight:600; background:#F8FAFC; border:1px solid #E2E8F0; border-radius:10px; padding:14px;", q$question),
      lapply(1:4, opt),
      if (practice && rv) tags$div(style = sprintf("background:%s; border-radius:10px; padding:10px 12px; margin:6px 0;", if (quiz_is_right(b, it)) "#F0FDF4" else "#FEF2F2"),
        tags$b(style = sprintf("color:%s;", if (quiz_is_right(b, it)) "#15803D" else "#B91C1C"), if (quiz_is_right(b, it)) "Right!" else sprintf("Not quite. The answer is %s: %s", quiz_letter(cs), q$options[q$answer])), tags$div(q$explanation)),
      tags$div(style = "margin-top:8px;",
        if (!practice) actionButton(ns("prv"), "Previous", icon = icon("chevron-left")), if (!practice) actionButton(ns("flag"), if (isTRUE(it$flagged)) "Flagged" else "Flag for review", icon = icon("flag")),
        if (k < n) actionButton(ns("nxt"), "Next", icon = icon("chevron-right"), class = "btn-primary", disabled = if (practice && !rv) "disabled" else NULL)
        else if (practice) actionButton(ns("submit"), "Finish", icon = icon("check-double"), class = "btn-success", disabled = if (!rv) "disabled" else NULL)),
      if (!practice) tagList(tags$div(style = "font-size:12px; margin-top:10px;", "Go to a question (answered = filled, flagged = orange):"),
        tags$div(lapply(seq_len(n), function(i) { x <- a$items[[i]]; tags$span(onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'})", ns("go"), i),
          style = sprintf("display:inline-block; cursor:pointer; width:34px; text-align:center; margin:2px; padding:4px 0; border-radius:6px; border:%s; background:%s;", if (i == k) "2px solid #008A82" else "1px solid #CBD5E1",
                          if (isTRUE(x$flagged)) "#FDE68A" else if (!is.na(x$chosen)) "#CCFBF1" else "#fff"), i) })),
        actionButton(ns("submit"), sprintf("Submit (%d of %d answered)", s$answered, n), icon = icon("check-double"), class = "btn-success", style = "margin-top:8px;")),
      tags$div(actionLink(ns("leave"), "Leave without saving"), style = "margin-top:10px;")) })

  output$results <- renderUI({ a <- cur(); req(a, !is.null(a$finished)); s <- quiz_score(b, a); secs <- round(sum(vapply(a$items, function(i) i$ms, 0)) / 1000); wrong <- sum(!vapply(a$items, function(i) quiz_is_right(b, i), TRUE))
    tagList(tags$div(style = sprintf("text-align:center; background:%s; border-radius:12px; padding:16px; margin:8px 0;", if (s$passed) "#F0FDF4" else "#FFFBEB"),
      tags$div(style = "font-size:34px; font-weight:800;", sprintf("%d / %d", s$correct, s$total)),
      tags$div(style = sprintf("font-size:16px; font-weight:700; color:%s;", if (s$passed) "#15803D" else "#B45309"), sprintf("%.0f%% · %s · %s", s$pct, quiz_grade(s$pct, a$pass_pct), if (s$passed) "PASS" else sprintf("below the %d%% pass mark", a$pass_pct))),
      tags$div(style = "font-size:12.5px;", sprintf("%s · %d min %d s · %s", a$config$label, secs %/% 60, secs %% 60, saved())),
      tags$div(style = "margin-top:6px;", if (s$passed) { if (s$pct >= 90) "Excellent: move on to the next week or try exam mode." else "Good: review the questions you missed, then retry them." } else "Study the explanations below, then practise your mistakes.")),
      if (wrong > 0) actionButton(ns("res_wrong"), sprintf("Practise my %d mistake(s)", wrong), icon = icon("rotate-right"), class = "btn-success"),
      actionButton(ns("res_same"), "Retake the same questions", icon = icon("rotate")), actionButton(ns("res_new"), "New quiz", icon = icon("plus"))) })
  observeEvent(input$res_wrong, { a <- cur(); start_only(vapply(Filter(function(i) !quiz_is_right(b, i), a$items), `[[`, "", "id"), "Practise selected questions") })
  observeEvent(input$res_same, { a <- cur(); start_only(vapply(a$items, `[[`, "", "id"), "Practise selected questions") })
  observeEvent(input$res_new, cur(NULL))

  dt <- function(df, color_col = NULL, good = NULL, page = 25) { d <- DT::datatable(df, rownames = FALSE, options = list(pageLength = page, scrollX = TRUE, dom = "ftip"))
    if (!is.null(color_col) && color_col %in% names(df)) d <- DT::formatStyle(d, color_col, target = "row", backgroundColor = DT::styleEqual(c(good, setdiff(unique(df[[color_col]]), good)), c(rep("#F0FDF4", length(good)), rep("#FEF2F2", length(setdiff(unique(df[[color_col]]), good))))))
    d }
  res_topic <- reactive({ a <- cur(); req(a, !is.null(a$finished)); r <- quiz_review_rows(b, a); t <- unique(r$Topic)
    rt <- vapply(t, function(x) sum(r$Result[r$Topic == x] == "right"), 1L); ak <- vapply(t, function(x) sum(r$Topic == x), 1L)
    data.frame(Topic = t, Right = rt, Asked = ak, `%` = round(100 * rt / ak), Status = ifelse(100 * rt / ak >= a$pass_pct, "OK", "revise"), check.names = FALSE, row.names = NULL) })
  review <- reactive({ a <- cur(); req(a, !is.null(a$finished)); quiz_review_rows(b, a) })
  output$res_topic <- save_renderDT(dt(res_topic(), "Status", "OK")); output$res_review <- save_renderDT(dt(review(), "Result", "right", 50))

  pass <- reactive(cfg()$pass_pct)
  wk_tbl <- reactive(quiz_week_table(b, attempts())); tp_tbl <- reactive(quiz_topic_table(b, attempts(), pass())); hist_tbl <- reactive(quiz_history_table(b, attempts()))
  output$prog_head <- renderUI({ a <- ans(); cc_rec_note(sprintf("%d of 240 answered · %d mastered · %d wrong last time · %d quiz(zes) finished.", length(unique(a$id)), length(quiz_mastered_ids(a)), length(quiz_wrong_ids(a)), length(Filter(function(x) !is.null(x$finished), attempts())))) })
  output$prog_week <- save_renderDT(dt(wk_tbl(), page = 6)); output$prog_topic <- save_renderDT(dt(tp_tbl(), "Status", c("OK", "not tried", "too few answers"), 50)); output$prog_hist <- save_renderDT(dt(hist_tbl()))
  output$prog_weak <- renderUI({ w <- quiz_weak_topics(ans(), pass()); if (!length(w)) return(cc_rec_note("Revise the topics marked \"revise\" (under the pass mark with at least 3 answers)."))
    tagList(cc_rec_note(sprintf("Weakest: %s.", paste(w, collapse = ", "))), actionButton(ns("weak_go"), "Practise my weak topics", icon = icon("dumbbell"))) })
  observeEvent(input$weak_go, { c0 <- cfg(); c0$topics <- quiz_weak_topics(ans(), pass()); c0$weeks <- integer(0); c0$pool <- "weak"; c0$count <- 20L; c0$mode <- "practice"; c0$label <- "My weak topics"; start_with(quiz_build(b, c0, attempts()), c0) })

  mis <- reactive({ w <- quiz_wrong_ids(ans()); qs <- b$questions[intersect(names(b$questions), w)]
    if (!length(qs)) return(data.frame(Note = "Nothing to review: no question is wrong at the moment."))
    data.frame(Week = vapply(qs, `[[`, 1L, "week"), Topic = vapply(qs, `[[`, "", "topic"), Question = vapply(qs, `[[`, "", "question"), `Correct answer` = vapply(qs, function(q) q$options[q$answer], ""), Why = vapply(qs, `[[`, "", "explanation"), check.names = FALSE, row.names = NULL) })
  output$mis_head <- renderUI(tags$h4(sprintf("Questions to review (%d)", length(quiz_wrong_ids(ans())))))
  output$mis_tbl <- save_renderDT(dt(mis(), page = 40))
  observeEvent(input$mis_go, { w <- intersect(names(b$questions), quiz_wrong_ids(ans())); if (!length(w)) return(showNotification("Nothing to review.", type = "message")); updateSelectInput(session, "mode", selected = "practice"); start_only(w, "My mistakes") })

  bank_rows <- reactive({ wk <- as.integer(input$bk_week %||% 0); f <- tolower(input$bk_find %||% "")
    Filter(function(q) (wk == 0 || q$week == wk) && (!nzchar(f) || grepl(f, tolower(paste(q$question, q$topic, paste(q$options, collapse = " "))), fixed = TRUE)), b$questions) })
  output$bk_list <- renderUI({ qs <- bank_rows(); all <- isTRUE(input$bk_all); wk <- as.integer(input$bk_week %||% 0)
    tagList(if (wk > 0) cc_rec_note(paste("Topics:", paste(b$weeks[[wk]]$topics, collapse = " · "))), cc_rec_note(sprintf("%d question(s).", length(qs))),
      lapply(qs, function(q) tags$details(open = if (all) NA else NULL, style = "border:1px solid #E2E8F0; border-radius:8px; padding:8px 10px; margin:6px 0;",
        tags$summary(style = "cursor:pointer;", tags$span(style = "font-size:11.5px; color:#64748B;", sprintf("%s · %s · %s", q$id, q$topic, quiz_difficulty[[as.character(q$difficulty)]])), tags$br(), tags$b(q$question),
          tags$div(lapply(1:4, function(j) tags$div(sprintf("%s. %s", quiz_letter(j), q$options[j]))))),
        tags$div(style = "color:#15803D; font-weight:700; margin-top:4px;", sprintf("Answer %s: %s", quiz_letter(q$answer), q$options[q$answer])), tags$div(style = "font-style:italic;", q$explanation)))) })
  bank_df <- reactive({ qs <- bank_rows(); data.frame(ID = names(qs), Week = vapply(qs, `[[`, 1L, "week"), Topic = vapply(qs, `[[`, "", "topic"), Difficulty = vapply(qs, function(q) quiz_difficulty[[as.character(q$difficulty)]], ""),
    Question = vapply(qs, `[[`, "", "question"), A = vapply(qs, function(q) q$options[1], ""), B = vapply(qs, function(q) q$options[2], ""), C = vapply(qs, function(q) q$options[3], ""), D = vapply(qs, function(q) q$options[4], ""),
    Answer = vapply(qs, function(q) quiz_letter(q$answer), ""), Why = vapply(qs, `[[`, "", "explanation"), row.names = NULL, stringsAsFactors = FALSE) })

  # downloads: every table as CSV (UTF-8 with BOM, for Excel), HTML and PDF - every row and column
  reg_dl <- function(id, title, df) { stamp <- function() format(Sys.time(), "%Y%m%d_%H%M%S"); base <- function() paste0(gsub("[^A-Za-z0-9]+", "_", title), "_", stamp())
    output[[paste0(id, "_csv")]] <- downloadHandler(function() paste0(base(), ".csv"), function(file) { con <- file(file, "wb"); writeBin(as.raw(c(0xEF, 0xBB, 0xBF)), con); close(con); utils::write.table(df(), file, sep = ",", row.names = FALSE, qmethod = "double", fileEncoding = "UTF-8", append = TRUE) })
    output[[paste0(id, "_html")]] <- downloadHandler(function() paste0(base(), ".html"), function(file) writeLines(quiz_html(title, df()), file, useBytes = TRUE))
    output[[paste0(id, "_pdf")]] <- downloadHandler(function() paste0(base(), ".pdf"), function(file) vis_write_pdf(vis_doc(title, list(vis_table(title, df()))), file))
    output[[paste0(id, "_all")]] <- downloadHandler(function() paste0(base(), ".zip"), function(file) { d <- tempfile("save"); fs <- vis_save_formats(vis_doc(title, list(vis_table(title, df()))), c(vis_visual_formats, "Word", "Markdown", "Text"), d, title); zip::zipr(file, fs) }) }
  reg_dl("dl_res_topic", "Quiz result by topic", res_topic); reg_dl("dl_review", "Quiz review", review); reg_dl("dl_week", "Course quiz progress by week", wk_tbl)
  reg_dl("dl_topic", "Course quiz progress by topic", tp_tbl); reg_dl("dl_hist", "Course quiz history", hist_tbl); reg_dl("dl_mis", "Course quiz questions to review", mis); reg_dl("dl_bank", "Course question bank", bank_df)
}) }
