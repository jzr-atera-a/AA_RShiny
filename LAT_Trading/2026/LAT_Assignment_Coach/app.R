# app.R - LAT Assignment Coach (Units 1-3). The student writes; Claude only gives feedback against each question's criteria.
source("global.R")

ui <- dashboardPage(skin = "black",
  dashboardHeader(title = "LAT Assignment Coach", titleWidth = 260),
  dashboardSidebar(width = 260, sidebarMenu(id = "side",
    menuItem("Start here", tabName = "start", icon = icon("flag")),
    menuItem("Unit 1: Concepts", tabName = "u1", icon = icon("building-columns")),
    menuItem("Unit 2: Trading Theory", tabName = "u2", icon = icon("brain")),
    menuItem("Unit 3: Practical Applications", tabName = "u3", icon = icon("chart-line")),
    menuItem("Dashboard", tabName = "dash", icon = icon("gauge-high")),
    menuItem("Understanding drills", tabName = "drills", icon = icon("graduation-cap")),
    menuItem("Settings", tabName = "settings", icon = icon("gear"))),
    uiOutput("side_status"), tags$div(class = "side-note", "Feedback only. Every word of your answers is yours.")),
  dashboardBody(tags$head(tags$link(rel = "stylesheet", href = "app.css"), tags$script(src = "coach.js"), tags$link(rel = "icon", href = "favicon.svg"), tags$title("LAT Assignment Coach")),
    uiOutput("status_strip"),
    tabItems(
      tabItem("start", tags$div(class = "hero", tags$h3("Write it yourself, then test it against the criteria"),
          tags$p("Each unit has one tab per marked question. Inside each one you work in six stages: capture your ideas and plan, write, look at the automatic checks, get criteria feedback, prove your understanding in a short viva, and compare your versions. Improve and ask again until every criterion is met.")),
        fluidRow(column(7, tags$div(class = "card", tags$h5("The six stages of each question"), tags$ol(
            tags$li(tags$b("Ideas & plan: "), "idea cards in your own words (claims, evidence, examples, counter-arguments, judgements), each tagged to the criteria; sections with word budgets."),
            tags$li(tags$b("Write: "), "the answer box, saved as you type, with a live word bar and live flags. Focus mode fills the screen with a timer."),
            tags$li(tags$b("Checks: "), "instant checks by the app, without AI: required elements, rough criteria coverage, an analysis meter, evidence and citations, the answer-sheet instructions, readability."),
            tags$li(tags$b("Feedback: "), "judge yourself first, then criteria feedback, paragraph by paragraph, devil's advocate objections, or a second opinion from another model."),
            tags$li(tags$b("Viva: "), "six questions to answer from memory, checked for understanding."),
            tags$li(tags$b("Versions & authorship: "), "compare any two versions, the criteria heatmap, and the authorship log of your writing time."))),
          tags$div(class = "card accent-card", tags$h5(icon("layer-group"), " Whole-task feedback and versions"), tags$p("In each unit, the ", tags$b("Whole-task feedback & versions"), " tab has every part of each task in one place. Write all the parts, press ",
              tags$b("Send the whole task for feedback"), ", read the feedback beside your answers, then ", tags$b("Save version + feedback"), ". Each save is appended to the unit's own text file (Unit1_Assignment.txt, Unit2_Assignment.txt, Unit3_Assignment.txt). Load any earlier version, improve it and send it again.")),
          tags$div(class = "card", tags$h5("The rules this app keeps"), tags$ul(
            tags$li("Claude never writes, rewrites, completes or rephrases any part of your answer, and never supplies facts, examples or sources."),
            tags$li("Every reply is checked before you see it: wording suggestions and quotes that are not from your draft are removed."),
            tags$li("The app has no button that generates text for your answers."),
            tags$li("Turnitin checks for AI-written text. Feedback on your own writing is different, but check LAT's policy on AI feedback; the Submission check tab builds a statement on how you used it.")))),
          column(5, tags$div(class = "card", tags$h5("Where you are"), uiOutput("start_status")), tags$div(class = "card", tags$h5("Today"), uiOutput("today"))))),
      tabItem("u1", unit_page(UNITS$u1)), tabItem("u2", unit_page(UNITS$u2)), tabItem("u3", unit_page(UNITS$u3)),
      tabItem("dash", tags$div(class = "hero", tags$h3("Dashboard"), tags$p("Readiness, writing habits, milestones, and the strong and weak points across all your answers.")),
        uiOutput("dash_units"),
        fluidRow(column(6, tags$div(class = "card", tags$h5("Writing days (words written each day)"), plotOutput("dash_cal", height = "220px"), uiOutput("dash_streak"))), column(6, tags$div(class = "card", tags$h5("Milestones"), uiOutput("dash_miles")))),
        fluidRow(column(6, tags$div(class = "card", tags$h5("Strong and weak points across every question"), uiOutput("dash_profile"))), column(6, tags$div(class = "card", tags$h5("My checklist"), tags$p(class = "muted", "Your own rules to apply in every answer, for example from the weak points on the left."),
            fluidRow(column(9, textInput("ck_new", NULL, placeholder = "e.g. Date every example and give its source")), column(3, actionButton("ck_add", "Add", icon = icon("plus")))), uiOutput("ck_list")))),
        tags$div(class = "card", tags$h5("Criteria met at each feedback round"), plotOutput("progress_plot", height = "320px")), tags$div(class = "card", tags$h5("Every question"), tableOutput("progress_table"))),
      tabItem("drills", tags$div(class = "hero", tags$h3("Understanding drills"), tags$p("Every 'check your understanding' question from your feedback becomes a card. Answer from memory, rate yourself, and the card comes back in 1, 3, 7, 14 or 30 days.")),
        fluidRow(column(4, tags$div(class = "card", tags$h5("Your deck"), uiOutput("drill_stats"), selectInput("drill_unit", "Show", c("All units" = "", setNames(names(UNITS), vapply(UNITS, `[[`, "", "short")))), checkboxInput("drill_due", "Only cards due today", TRUE))),
          column(8, uiOutput("drill_card")))),
      tabItem("settings", fluidRow(
        column(6, tags$div(class = "card", tags$h5("You (printed on the Word export)"), textInput("p_name", "Student name"), textInput("p_lat", "LAT Student ID (D100xxxx)"), textInput("p_abe", "ABE Registration No."), textInput("p_date", "Date"), actionButton("p_save", "Save", icon = icon("floppy-disk")), uiOutput("p_msg")),
          tags$div(class = "card", tags$h5("Goals and deadlines"), numericInput("goal", "Daily word goal", 300, min = 50, step = 50), lapply(UNITS, function(u) textInput(paste0("dl_date_", u$id), paste(u$short, "deadline (YYYY-MM-DD)"), placeholder = "2027-01-31")), actionButton("goal_save", "Save goals", icon = icon("floppy-disk")))),
        column(6, tags$div(class = "card", tags$h5("Claude API (feedback only)"), uiOutput("key_src"),
            textInput("cred_dir", "Keys folder (holds ap_claude_1_line.txt)", placeholder = "C:/111_SecA/_q_api"), tags$div(actionButton("cred_save", "Save folder and reload the key", icon = icon("folder-open")), actionButton("key_test", "Test the connection", icon = icon("plug"))),
            tags$details(tags$summary("Use another key for this session only"), passwordInput("key", NULL, placeholder = "sk-ant-... (never saved)"), tags$p(class = "muted", "A key typed here wins over the file for this session and is forgotten when the app closes.")),
            selectInput("model", "Model", CLAUDE_MODELS, selected = CLAUDE_MODEL_DEFAULT), uiOutput("key_msg")),
          tags$div(class = "card", tags$h5("Claude usage"), uiOutput("usage_box")),
          tags$div(class = "card", tags$h5("Where things are kept"), uiOutput("store_msg"))))))))

server <- function(input, output, session) {
  S <- list(D = reactiveValues(), H = reactiveVal(history_load()), IDE = reactiveVal(IDEAS$load()), SRC = reactiveVal(SOURCES$load()), VIV = reactiveVal(VIVA$load()), DRL = reactiveVal(DRILLS$load()), AUT = reactiveVal(AUTH$load()),
    PRF = reactiveVal(modifyList(list(goal = 300, deadlines = list(), manual = list()), PREFS$load())), CHK = reactiveVal(CHECKLIST$load()), saved_at = reactiveValues(), mode = reactiveValues(),
    K = reactiveVal(claude_key_load()), CS = reactiveVal(list(state = "testing", msg = "Testing the connection...")), tpending = reactiveValues(), loaded = reactiveValues(), load_want = reactiveValues(),
    txt_tick = reactiveVal(0), usage_tick = reactiveVal(0), pushed = new.env(), last_src = new.env(), savers = new.env())
  S$key <- reactive(if (nzchar(input$key %||% "")) input$key else S$K()$key)
  S$pushed$t <- list(); S$pushed$q <- list()
  d0 <- drafts_load(); for (k in names(d0)) S$D[[k]] <- d0[[k]]
  P <- profile_load(); updateTextInput(session, "p_name", value = P$name); updateTextInput(session, "p_lat", value = P$lat_id); updateTextInput(session, "p_abe", value = P$abe); updateTextInput(session, "p_date", value = P$date)
  updateNumericInput(session, "goal", value = isolate(S$PRF())$goal); for (u in UNITS) { d <- isolate(S$PRF())$deadlines[[u$id]]; if (!is.null(d) && nzchar(d)) updateTextInput(session, paste0("dl_date_", u$id), value = d) }
  qs <- all_questions(); box_ids <- c(vapply(qs, `[[`, "", "id"), paste0(names(UNITS), "_refs"))
  for (k in box_ids) local({ id <- k; updateTextAreaInput(session, paste0("txt_", id), value = d0[[id]] %||% "") })
  for (q in qs) local({ id <- q$id; S$pushed$t[[id]] <- d0[[id]] %||% ""; updateTextAreaInput(session, paste0("ttxt_", id), value = d0[[id]] %||% "") })
  total_words <- function() sum(vapply(qs, function(q) words_of(isolate(S$D[[q$id]]) %||% ""), 0))

  # autosave every box two seconds after typing stops; flush when the session ends
  save_box <- function(id, v) { if (identical(v, isolate(S$D[[id]]) %||% "")) return(); S$D[[id]] <- v; drafts_save(reactiveValuesToList(isolate(S$D))); S$saved_at[[id]] <- format(Sys.time(), "%H:%M:%S"); if (!grepl("_refs$", id)) daily_update(total_words()) }
  for (k in box_ids) local({ id <- k; tx <- debounce(reactive(input[[paste0("txt_", id)]]), 2000); observeEvent(tx(), save_box(id, tx() %||% ""), ignoreInit = TRUE) })
  session$onSessionEnded(function() isolate({ for (id in box_ids) { v <- if (identical(S$last_src[[id]], "t")) input[[paste0("ttxt_", id)]] else input[[paste0("txt_", id)]]; if (!is.null(v)) save_box(id, v) }
    for (f in ls(S$savers)) tryCatch(S$savers[[f]](), error = function(e) NULL) }))
  observeEvent(input$auth_evt, { e <- input$auth_evt; if (!is.null(e$id)) S$AUT(auth_add(e)) })

  for (q in qs) server_question(q, input, output, session, S)
  for (u in UNITS) server_unit(u, input, output, session, S)
  for (u in UNITS) for (tk in unit_tasks(u)) server_task(tk, u, input, output, session, S)

  # ---- Claude: key loaded at start-up (like the Atera Operations Hub), tested once the page is up ----
  run_test <- function() { k <- isolate(S$key()); if (!nzchar(k)) { S$CS(list(state = "nokey", msg = "No key found")); return() }
    r <- claude_test(k, isolate(input$model) %||% CLAUDE_MODEL_DEFAULT); S$CS(list(state = if (r$ok) "ok" else "fail", msg = r$msg, at = format(Sys.time(), "%H:%M"))); S$usage_tick(isolate(S$usage_tick()) + 1) }
  session$onFlushed(function() run_test(), once = TRUE)
  updateTextInput(session, "cred_dir", value = cred_dir())
  observeEvent(input$cred_save, { d <- trimws(input$cred_dir %||% ""); if (nzchar(d) && !dir.exists(d)) { showNotification(paste("That folder does not exist:", d), type = "error"); return() }
    if (nzchar(Sys.getenv("LAT_CRED_DIR"))) showNotification("LAT_CRED_DIR is set in .Renviron, so it wins over the saved folder.", type = "warning", duration = 8)
    cred_dir_save(d); S$K(claude_key_load()); S$CS(list(state = "testing", msg = "Testing...")); run_test() })
  observeEvent(input$key_test, { S$CS(list(state = "testing", msg = "Testing...")); run_test() })
  observeEvent(input$key, { if (nzchar(input$key %||% "")) S$CS(list(state = "untested", msg = "Session key typed: press Test the connection")) }, ignoreInit = TRUE)
  key_where <- reactive({ k <- S$K(); if (nzchar(input$key %||% "")) "typed in Settings (this session only)" else switch(k$source, file = k$where, env = "ANTHROPIC_API_KEY (.Renviron)", "nowhere yet") })
  output$key_src <- renderUI({ k <- S$K(); tags$div(class = "keybox", tags$p(tags$b("Key: "), tags$code(cred_mask(S$key())), " from ", key_where()), if (!nzchar(S$key())) tags$ul(class = "small", lapply(k$notes, tags$li)),
      tags$p(class = "muted", "Looked for in this order: ap_claude_1_line.txt in the folder in LAT_CRED_DIR, the folder saved below, C:/111_SecA/_q_api on Windows; then ANTHROPIC_API_KEY. The app never writes or prints the key.")) })
  output$key_msg <- renderUI({ c <- S$CS(); switch(c$state, ok = tags$p(class = "ok-line", icon("circle-check"), sprintf(" %s (tested %s). The key is not saved by the app.", c$msg, c$at %||% "")), fail = tags$p(class = "err-line", icon("circle-xmark"), " ", c$msg),
    nokey = tags$p(class = "err-line", "No key yet: put ap_claude_1_line.txt in your keys folder and press Save folder and reload the key."), tags$p(class = "muted", c$msg)) })
  usage <- reactive({ S$usage_tick(); invalidateLater(60000); usage_summary() })
  output$usage_box <- renderUI({ x <- usage(); tags$ul(tags$li(sprintf("Today: %d call(s), %s input and %s output tokens, about %s", x$calls_today, format(x$input_today, big.mark = ","), format(x$output_today, big.mark = ","), fmt_cost(x$cost_today))),
    tags$li(sprintf("All time: %d call(s), about %s", x$calls_all, fmt_cost(x$cost_all))), tags$li(class = "muted", "List prices per million tokens: Sonnet 5.6 $2 in / $10 out; Opus 5.6 $4 / $20; Haiku 5.5 $0.10 / $0.50. Your bill in the Claude Console is the real figure.")) })
  output$status_strip <- renderUI({ c <- S$CS(); x <- usage(); pend <- names(Filter(Negate(is.null), reactiveValuesToList(S$tpending)))
    cls <- switch(c$state, ok = "ok", fail = "bad", nokey = "bad", "wait"); lab <- switch(c$state, ok = sprintf("Claude connected: %s", MODEL_NAME(input$model %||% CLAUDE_MODEL_DEFAULT)), fail = "Claude not connected", nokey = "No Claude key", testing = "Testing Claude...", "Claude: not tested")
    tags$div(class = "status-strip", tags$span(class = paste("sdot", cls)), tags$span(class = "sitem", tags$b(lab), if (c$state %in% c("ok", "untested")) tags$span(class = "muted", " key ", cred_mask(S$key())), if (c$state == "fail") tags$span(class = "err-small", " ", substr(c$msg, 1, 90))),
      tags$span(class = "sitem", icon("coins"), sprintf(" Today: %d call(s), %s", x$calls_today, fmt_cost(x$cost_today))),
      if (length(pend)) tags$span(class = "sitem warn", icon("comment-dots"), " Feedback not saved: ", paste(vapply(pend, function(t) { tk <- find_task(t); paste(UNITS[[tk$unit]]$short, tk$task) }, ""), collapse = ", ")),
      tags$span(class = "sitem right", icon("folder"), " ", tags$code(store_dir()), tags$a(href = "#", onclick = "$('a[data-value=\'settings\']').click(); return false;", " Settings"))) })

  latest <- function(qid) { h <- Filter(function(r) r$kind == "feedback", history_for(S$H(), qid)); if (length(h)) h[[length(h)]]$feedback else NULL }
  unit_words <- function(u) sum(vapply(u$questions, function(q) words_of(input[[paste0("txt_", q$id)]] %||% S$D[[q$id]] %||% ""), 0))
  ready_n <- function(u) sum(vapply(u$questions, function(q) identical(latest(q$id)$readiness, "ready"), TRUE))
  output$side_status <- renderUI(tags$div(class = "side-status", lapply(UNITS, function(u) tags$div(sprintf("%s: %d / %d Ready", u$short, ready_n(u), length(u$questions)), tags$div(class = "sbar", tags$div(style = sprintf("width:%d%%", round(100 * ready_n(u) / length(u$questions)))))))))
  output$start_status <- renderUI(tags$ul(lapply(UNITS, function(u) tags$li(tags$b(u$short), sprintf(": %d words, %d of %d questions Ready", unit_words(u), ready_n(u), length(u$questions))))))
  dly <- reactive({ invalidateLater(30000); daily_series(DAILY$load()) })
  output$today <- renderUI({ df <- dly(); w <- if (nrow(df) && tail(df$day, 1) == Sys.Date()) tail(df$written, 1) else 0; g <- S$PRF()$goal %||% 300
    due <- sum(vapply(S$DRL(), function(d) as.Date(d$due) <= Sys.Date(), TRUE)); tags$ul(tags$li(sprintf("%d of %d words today (goal)", w, g), tags$div(class = "sbar dark", tags$div(style = sprintf("width:%d%%", min(100, round(100 * w / g)))))), tags$li(sprintf("Writing streak: %d day(s)", streak(df))), tags$li(sprintf("%d drill card(s) due", due))) })

  # dashboard
  output$dash_units <- renderUI(fluidRow(lapply(UNITS, function(u) { tw <- unit_words(u); acc <- sum(vapply(u$questions, function(q) length((latest(q$id) %||% list())$accuracy %||% list()), 0)); src <- S$SRC()[[u$id]] %||% list(); ans <- paste(vapply(u$questions, function(q) input[[paste0("txt_", q$id)]] %||% "", ""), collapse = " ")
    unused <- sum(!vapply(src, source_cited, TRUE, answers = ans)); d <- suppressWarnings(as.Date(S$PRF()$deadlines[[u$id]] %||% ""))
    column(4, tags$div(class = "card unit-tile", tags$h5(u$title), tags$div(class = "big", sprintf("%d / %d Ready", ready_n(u), length(u$questions))),
      tags$ul(tags$li(sprintf("%s words (needs %d-%d)", format(tw, big.mark = ","), u$words[1], u$words[2])), tags$li(sprintf("%d open 'check in a source' flag(s)", acc)), tags$li(sprintf("%d source(s), %d not cited yet", length(src), unused)), if (!is.na(d)) tags$li(sprintf("Deadline %s: %d day(s)", format(d, "%d %b"), as.integer(d - Sys.Date())))))) })))
  output$dash_cal <- renderPlot({ df <- dly(); par(mar = c(3, 4, 1, 1)); days <- seq(Sys.Date() - 59, Sys.Date(), by = "day"); w <- df$written[match(days, df$day)]; w[is.na(w)] <- 0; g <- S$PRF()$goal %||% 300
    barplot(w, col = ifelse(w >= g, "#008A82", ifelse(w > 0, "#7dd3c8", "#e2e8f0")), border = NA, ylab = "Words", names.arg = ifelse(format(days, "%d") %in% c("01", "15"), format(days, "%d %b"), ""), las = 1, cex.names = .8); abline(h = g, lty = 3, col = "#b45309") })
  output$dash_streak <- renderUI({ df <- dly(); tags$p(sprintf("Streak: %d day(s). Days at goal in the last 30: %d.", streak(df), sum(df$written[df$day > Sys.Date() - 30] >= (S$PRF()$goal %||% 300)))) })
  output$dash_miles <- renderUI({ m <- milestones(S$H(), lapply(setNames(qs, vapply(qs, `[[`, "", "id")), function(q) input[[paste0("txt_", q$id)]] %||% S$D[[q$id]] %||% ""), S$VIV())
    tags$div(class = "miles", lapply(seq_len(nrow(m)), function(i) tags$span(class = paste("mile", if (m$done[i]) "done"), if (m$done[i]) icon("trophy") else icon("lock"), m$milestone[i]))) })
  output$dash_profile <- renderUI({ ls <- Filter(Negate(is.null), lapply(qs, function(q) latest(q$id))); if (!length(ls)) return(tags$p(class = "muted", "Ask for feedback on a few questions to see your profile."))
    gen <- lapply(GENERIC_CRITERIA, function(g) { st <- vapply(ls, function(l) { x <- Filter(function(c) c$id == g$id, l$criteria); if (length(x)) x[[1]]$status else "not_met" }, ""); list(id = g$id, text = g$text, met = mean(st == "met"), partly = mean(st == "partly")) })
    flags <- table(unlist(lapply(qs, function(q) { d <- input[[paste0("txt_", q$id)]] %||% ""; if (words_of(d) < 40) return(NULL); check_flags(all_checks(q, d, input[[paste0("txt_", q$unit, "_refs")]] %||% "")) })))
    weak <- table(unlist(lapply(qs, function(q) { l <- latest(q$id); if (is.null(l)) return(NULL); paste(UNITS[[q$unit]]$short, q$label, vapply(Filter(function(c) c$status == "not_met" && !grepl("^G", c$id), l$criteria), `[[`, "", "id")) })))
    tagList(tags$h6("The five Level 5 criteria, across your answers"), tags$table(class = "fb-table", tags$tbody(lapply(gen, function(g) tags$tr(tags$td(tags$b(g$id)), tags$td(class = "small", g$text), tags$td(tags$div(class = "covbar", tags$div(style = sprintf("width:%d%%", round(100 * g$met)))), sprintf("%d%% met", round(100 * g$met))))))),
      tags$h6("Strongest and weakest"), { s <- vapply(gen, `[[`, 0, "met"); tags$p(tags$b("Strongest: "), gen[[which.max(s)]]$text, tags$br(), tags$b("Weakest: "), gen[[which.min(s)]]$text) },
      if (length(flags)) tagList(tags$h6("Recurring flags from the automatic checks"), tags$ul(lapply(names(sort(flags, decreasing = TRUE)), function(f) tags$li(sprintf("%s (%d question(s))", f, flags[[f]]))))),
      if (length(weak)) tagList(tags$h6("Criteria still not met"), tags$p(class = "small", paste(names(weak), collapse = "; ")))) })
  observeEvent(input$ck_add, { t <- trimws(input$ck_new %||% ""); if (!nzchar(t)) return(); c0 <- S$CHK(); c0[[length(c0) + 1]] <- list(id = new_id("K"), text = t, done = FALSE); S$CHK(c0); CHECKLIST$save(c0); updateTextInput(session, "ck_new", value = "") })
  observeEvent(input$ck_act, { a <- input$ck_act; c0 <- S$CHK(); i <- which(vapply(c0, `[[`, "", "id") == a$k); if (!length(i)) return(); if (a$do == "del") c0 <- c0[-i] else c0[[i]]$done <- !isTRUE(c0[[i]]$done); S$CHK(c0); CHECKLIST$save(c0) })
  output$ck_list <- renderUI({ c0 <- S$CHK(); if (!length(c0)) return(tags$p(class = "muted", "Empty.")); b <- function(k, do, ic) tags$button(type = "button", class = "btn btn-default btn-xs", onclick = sprintf("Shiny.setInputValue('ck_act', {k:'%s', do:'%s', t:Date.now()}, {priority:'event'})", k, do), icon(ic))
    tags$ul(class = "crit plain", lapply(c0, function(x) tags$li(b(x$id, "tog", if (isTRUE(x$done)) "square-check" else "square"), " ", tags$span(style = if (isTRUE(x$done)) "text-decoration:line-through;color:#64748b" else "", x$text), " ", b(x$id, "del", "trash")))) })
  output$progress_table <- renderTable({ do.call(rbind, lapply(qs, function(q) { h <- Filter(function(r) r$kind == "feedback", history_for(S$H(), q$id)); l <- if (length(h)) h[[length(h)]]$feedback else NULL
    data.frame(Unit = UNITS[[q$unit]]$short, Question = q$label, Marks = q$marks, Words = words_of(input[[paste0("txt_", q$id)]] %||% ""), Target = q$words, Ideas = length(S$IDE()[[q$id]] %||% list()), Rounds = length(h), `Criteria met` = if (is.null(l)) "-" else sprintf("%d / %d", l$counts$met, l$counts$total), Status = if (is.null(l)) "Not checked" else READY_TXT[[l$readiness]], check.names = FALSE) })) }, striped = TRUE, digits = 0)
  output$progress_plot <- renderPlot({ h <- Filter(function(r) r$kind == "feedback" && !grepl("_refs$", r$qid), S$H()); par(mar = c(4, 4, 1, 1))
    if (!length(h)) { plot.new(); text(0.5, 0.5, "No feedback yet", col = "grey40"); return() }
    ids <- unique(vapply(h, `[[`, "", "qid")); cols <- grDevices::hcl.colors(length(ids), "Dark 3"); mx <- max(vapply(ids, function(i) length(history_for(h, i)), 0))
    plot(NA, xlim = c(1, max(2, mx)), ylim = c(0, 100), xlab = "Feedback round", ylab = "% of criteria met", las = 1, xaxt = "n"); axis(1, seq_len(max(2, mx)))
    for (i in seq_along(ids)) { y <- vapply(history_for(h, ids[i]), function(r) 100 * r$feedback$counts$met / r$feedback$counts$total, 0); lines(seq_along(y), y, type = "b", pch = 19, col = cols[i], lwd = 2) }
    legend("bottomright", legend = vapply(ids, function(x) { q <- find_question(x); paste(UNITS[[q$unit]]$short, q$label) }, ""), col = cols, lwd = 2, bty = "n", cex = 0.85) })

  # drills
  observe({ d <- drills_from_history(S$H(), isolate(S$DRL())); if (length(d) != length(isolate(S$DRL()))) { S$DRL(d); DRILLS$save(d) } })
  deck <- reactive({ d <- S$DRL(); if (nzchar(input$drill_unit %||% "")) d <- Filter(function(x) startsWith(x$qid, input$drill_unit), d); if (isTRUE(input$drill_due)) d <- Filter(function(x) as.Date(x$due) <= Sys.Date(), d); d })
  output$drill_stats <- renderUI({ d <- S$DRL(); b <- vapply(d, function(x) as.numeric(x$box), 0); tags$ul(tags$li(sprintf("%d card(s), %d due today", length(d), sum(vapply(d, function(x) as.Date(x$due) <= Sys.Date(), TRUE)))), tags$li(sprintf("%d secure (box 4-5), %d learning", sum(b >= 4), sum(b < 4)))) })
  output$drill_card <- renderUI({ d <- deck(); if (!length(d)) return(tags$div(class = "card", tags$p(class = "muted", "Nothing due. Cards come from the 'Check your understanding' questions in your feedback.")))
    k <- names(d)[1]; x <- d[[1]]; q <- find_question(x$qid)
    tags$div(class = "card drill", tags$p(class = "muted", sprintf("%s %s - box %s - %d left", UNITS[[q$unit]]$short, q$label, x$box, length(d))), tags$h4(x$question), textAreaInput("drill_ans", NULL, "", width = "100%", height = "120px", placeholder = "Answer from memory, in your own words"),
      tags$div(actionButton("drill_got", "I knew it", class = "btn-success"), actionButton("drill_shaky", "Shaky", class = "btn-warning"), actionButton("drill_no", "I didn't know", class = "btn-danger")), tags$p(class = "muted", "Then check your answer against your notes and sources."),
      if (length(x$answers)) tags$details(tags$summary(sprintf("Your earlier answers (%d)", length(x$answers))), tags$ul(lapply(rev(x$answers), function(a) tags$li(tags$span(class = "muted", paste0(a$at, " (", a$rating, "): ")), a$text)))), tags$span(id = "drill_key", style = "display:none", k)) })
  rate <- function(r) { d <- deck(); if (!length(d)) return(); k <- names(d)[1]; all <- S$DRL(); x <- all[[k]]; n <- drill_next(as.numeric(x$box), r); x$box <- n$box; x$due <- n$due
    x$answers[[length(x$answers) + 1]] <- list(at = format(Sys.Date()), rating = r, text = input$drill_ans %||% ""); all[[k]] <- x; S$DRL(all); DRILLS$save(all) }
  observeEvent(input$drill_got, rate("got")); observeEvent(input$drill_shaky, rate("shaky")); observeEvent(input$drill_no, rate("no"))

  # settings
  observeEvent(input$p_save, { profile_save(list(name = input$p_name, lat_id = input$p_lat, abe = input$p_abe, date = input$p_date)); output$p_msg <- renderUI(tags$p(class = "ok-line", "Saved on this computer.")) })
  observeEvent(input$goal_save, { p <- S$PRF(); p$goal <- input$goal %||% 300; p$deadlines <- lapply(setNames(names(UNITS), names(UNITS)), function(k) { v <- suppressWarnings(as.Date(trimws(input[[paste0("dl_date_", k)]] %||% ""))); if (length(v) && !is.na(v)) format(v) else "" }); S$PRF(p); PREFS$save(p); showNotification("Goals saved.", type = "message") })
  output$store_msg <- renderUI(tags$ul(tags$li("Whole-task versions with their feedback, one text file per unit: ", tags$code(file.path(store_dir(), "Unit1_Assignment.txt")), ", Unit2_..., Unit3_... (appended, never overwritten)"), tags$li("Drafts, ideas, sources, versions, feedback, vivas, drills, usage and the authorship log: ", tags$code(store_dir())), tags$li("BigQuery: ", if (bq_ready()) sprintf("on, %s.%s.%s (append-only)", bq_cfg()$project, bq_cfg()$dataset, bq_cfg()$table) else "off (set LAT_COACH_BQ_JSON to a service-account key file in .Renviron to turn it on)")))
}

shinyApp(ui, server)
