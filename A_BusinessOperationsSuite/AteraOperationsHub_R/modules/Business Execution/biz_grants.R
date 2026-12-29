# modules/Business Execution/biz_grants.R
# ---- module ----------------------------------------------
# id:           biz_grants
# name:         Grant Applications
# icon:         file-signature
# description:  The grant pipeline, each competition's questions and word limits, an answer library and a Claude assessor check
# packages:     shiny, shinydashboard, DT
# -----------------------------------------------------------
# 1.4.72. Engine: R/hub_bizexec.R (tables biz_grant_applications, biz_grant_answers). Programmes can be picked from
# Funding: Find & Add (funding_programmes). The questions and word limits are entered from the competition brief:
# Innovate UK competitions differ, so the app does not assume them.

biz_grants_ui <- function(id) {
  ns <- NS(id)
  tagList(tags$style(HTML(BX_CSS)),
    fluidRow(box(title = tagList(icon("stream"), " Pipeline"), status = "primary", solidHeader = TRUE, width = 12, htmlOutput(ns("pipeline")), DT::DTOutput(ns("table")))),
    fluidRow(
      box(title = tagList(icon("file-signature"), " Application"), status = "info", solidHeader = TRUE, width = 5,
        selectInput(ns("pick"), "Application:", choices = c("+ New application" = ""), width = "100%"),
        selectInput(ns("from_prog"), "Fill from a saved funding programme (optional):", choices = c("(none)" = ""), width = "100%"),
        textInput(ns("programme"), "Programme: *", width = "100%", placeholder = "e.g., Innovate UK Smart Grants"),
        fluidRow(column(7, textInput(ns("competition"), "Competition / round:")), column(5, textInput(ns("funder"), "Funder:", value = "Innovate UK"))),
        fluidRow(column(6, textInput(ns("deadline"), "Deadline (YYYY-MM-DD):")), column(6, selectInput(ns("stage"), "Stage:", choices = BX_STAGES))),
        fluidRow(column(6, numericInput(ns("amount_requested"), "Grant requested (GBP):", value = NA, min = 0)), column(6, numericInput(ns("amount_won"), "Grant won (GBP):", value = NA, min = 0))),
        selectInput(ns("goal_id"), "Serves the objective (optional):", choices = c("(none)" = ""), width = "100%"),
        textAreaInput(ns("brief"), "Competition brief: scope and assessment criteria (paste from the brief):", rows = 5, width = "100%"),
        textAreaInput(ns("notes"), "Notes:", rows = 2, width = "100%"),
        actionButton(ns("save"), "Save application to BigQuery", icon = icon("save"), class = "btn-success", style = "width:100%;"), htmlOutput(ns("save_status"))),
      box(title = tagList(icon("list-ol"), " Questions and answers"), status = "primary", solidHeader = TRUE, width = 7,
        htmlOutput(ns("ready")),
        fluidRow(column(8, selectInput(ns("qn"), "Question:", choices = NULL, width = "100%")), column(4, br(), actionButton(ns("q_add"), "Add question", icon = icon("plus"), style = "width:100%;"))),
        textInput(ns("q_text"), "Question (as in the brief): *", width = "100%"),
        fluidRow(column(9, textInput(ns("q_guid"), "Guidance (what the assessors look for):", width = "100%")), column(3, numericInput(ns("q_limit"), "Word limit:", value = NA, min = 1))),
        textAreaInput(ns("q_answer"), "Answer:", rows = 10, width = "100%"), htmlOutput(ns("q_count")),
        fluidRow(column(3, actionButton(ns("q_save"), "Save answer", icon = icon("save"), class = "btn-success", style = "width:100%;")),
                 column(3, actionButton(ns("q_assess"), "Assessor check", icon = icon("user-check"), class = "btn-primary", style = "width:100%;")),
                 column(3, actionButton(ns("q_lib"), "To library", icon = icon("book"), style = "width:100%;")),
                 column(3, actionButton(ns("q_del"), "Remove", icon = icon("trash"), style = "width:100%;"))),
        htmlOutput(ns("q_status")), htmlOutput(ns("assess")), hr(),
        h4(icon("book"), " Answer library"), p(class = "bx-note", "Your best answers, to reuse and adapt. Search, then insert into the question above."),
        fluidRow(column(8, textInput(ns("lib_q"), NULL, placeholder = "search: team, market, risks, innovation ...", width = "100%")), column(4, actionButton(ns("lib_insert"), "Insert selected", icon = icon("file-import"), style = "width:100%;"))),
        DT::DTOutput(ns("lib"))))
  )
}

biz_grants_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    m <- bx_main(api_manager); rev <- bx_rev(session)
    open_id <- reactiveVal("")   # the item being edited (set when picked and when saved; the dropdown may lag behind); esc <- function(x) htmltools::htmlEscape(x %||% "")
    st <- function(out, ok, txt) output[[out]] <- renderUI(tags$div(class = if (ok) "status-success" else "status-error", txt))
    g <- reactive({ rev(); req(bx_opened(session, "biz_grants")); if (!bx_connected(m)) return(structure(data.frame(), err = "BigQuery is not connected yet (API Settings).")); tryCatch(bx_load(m, "grants"), error = function(e) structure(data.frame(), err = conditionMessage(e))) })
    lib <- reactive({ rev(); req(bx_opened(session, "biz_grants")); if (!bx_connected(m)) return(data.frame()); tryCatch(bx_load(m, "answers"), error = function(e) data.frame()) })
    qs <- reactiveVal(list())   # the questions of the open application (saved with Save answer / Save application)
    cur <- reactive({ d <- g(); if (!NROW(d) || !nzchar(open_id())) return(NULL); r <- d[d$app_id == open_id(), ]; if (nrow(r)) r else NULL })
    observe({ d <- g(); updateSelectInput(session, "pick", choices = c("+ New application" = "", if (NROW(d)) setNames(d$app_id, sprintf("%s - %s (%s)", d$app_id, d$programme, d$stage))), selected = isolate(open_id())) })
    observe({ rev(); req(bx_opened(session, "biz_grants")); if (!bx_connected(m)) return()
      p <- tryCatch(m$bq_query(sprintf("SELECT programme_name, deadline, amount_of_money FROM `%s` ORDER BY created_at DESC LIMIT 300", m$bq_full_table_funding)), error = function(e) data.frame())
      if (NROW(p)) updateSelectInput(session, "from_prog", choices = c("(none)" = "", setNames(seq_len(nrow(p)), sprintf("%s (deadline %s)", p$programme_name, p$deadline))))
      session$userData$bx_progs <- p })
    observeEvent(input$from_prog, { p <- session$userData$bx_progs; i <- suppressWarnings(as.integer(input$from_prog)); if (is.na(i) || !NROW(p)) return()
      updateTextInput(session, "programme", value = p$programme_name[i]); d <- suppressWarnings(as.Date(p$deadline[i], tryFormats = c("%Y-%m-%d", "%d/%m/%Y", "%d %B %Y")))
      if (!is.na(d)) updateTextInput(session, "deadline", value = format(d)) }, ignoreInit = TRUE)
    observe({ rev(); req(bx_opened(session, "biz_grants")); dm <- tryCatch(api_manager$dpet %||% m$dpet, error = function(e) NULL)
      ch <- tryCatch({ a <- DPET_ENV$goals_load(dm, "annual", DPET_ENV$goals_default_year()); a <- a[a$status != "Dropped", ]; setNames(a$goal_id, sprintf("%s - %s", a$goal_id, a$title)) }, error = function(e) character(0))
      updateSelectInput(session, "goal_id", choices = c("(none)" = "", ch), selected = isolate(input$goal_id)) })
    observeEvent(input$pick, { open_id(input$pick %||% ""); r <- cur(); new <- is.null(r)
      for (k in c("programme", "competition", "deadline")) updateTextInput(session, k, value = if (new) "" else r[[k]])
      updateTextInput(session, "funder", value = if (new) "Innovate UK" else r$funder); updateSelectInput(session, "stage", selected = if (new) "Found" else r$stage)
      updateNumericInput(session, "amount_requested", value = if (new) NA else r$amount_requested); updateNumericInput(session, "amount_won", value = if (new) NA else r$amount_won)
      updateSelectInput(session, "goal_id", selected = if (new) "" else r$goal_id); updateTextAreaInput(session, "brief", value = if (new) "" else r$brief)
      updateTextAreaInput(session, "notes", value = if (new) "" else r$notes); qs(if (new) list() else bx_questions(r$questions_json)); output$assess <- renderUI(NULL) }, ignoreInit = TRUE)
    observe({ q <- qs(); updateSelectInput(session, "qn", choices = if (length(q)) setNames(seq_along(q), sprintf("Q%d. %s", seq_along(q), substr(vapply(q, function(x) x$q %||% "", ""), 1, 70))) else character(0),
                                          selected = isolate(input$qn) %||% if (length(q)) 1 else NULL) })
    observeEvent(input$qn, { q <- qs(); i <- suppressWarnings(as.integer(input$qn)); if (is.na(i) || i > length(q)) return(); x <- q[[i]]
      updateTextInput(session, "q_text", value = x$q %||% ""); updateTextInput(session, "q_guid", value = x$guidance %||% "")
      updateNumericInput(session, "q_limit", value = suppressWarnings(as.integer(x$limit %||% NA))); updateTextAreaInput(session, "q_answer", value = x$answer %||% ""); output$assess <- renderUI(NULL) })
    output$q_count <- renderUI({ w <- bx_words(input$q_answer); lim <- input$q_limit
      tags$div(class = "bx-note", style = "margin:-8px 0 8px;", sprintf("%d words", w), if (!is.na(lim %||% NA)) tagList(sprintf(" of %d", as.integer(lim)), if (w > lim) tags$span(class = "bx-down", sprintf(" - %d over the limit", w - as.integer(lim))))) })
    output$ready <- renderUI({ rd <- bx_readiness(qs()); if (!rd$n) return(tags$p(class = "bx-empty", "No questions yet: add them from the competition brief, with their word limits."))
      HTML(sprintf('<div class="bx-row"><div class="bx-name"><b>%d of %d questions ready</b>%s</div><div class="bx-bar"><span style="width:%d%%;background:%s"></span></div><div class="bx-num">%d%%</div></div>',
                   rd$done, rd$n, if (rd$over) sprintf(' &middot; <span class="bx-down">%d over the word limit</span>', rd$over) else "", rd$pct, if (rd$pct == 100) "#1e9e5a" else "#E67E22", rd$pct)) })
    persist <- function(extra = list()) {   # save the application with its questions
      f <- list(programme = input$programme, competition = input$competition, funder = input$funder, deadline = input$deadline, stage = input$stage,
                amount_requested = input$amount_requested, amount_won = input$amount_won, goal_id = input$goal_id, brief = input$brief, notes = input$notes,
                questions_json = as.character(jsonlite::toJSON(qs(), auto_unbox = TRUE, null = "null")))
      bx_save_grant(m, utils::modifyList(f, extra), open_id())
    }
    observeEvent(input$save, { if (!bx_connected(m)) return(st("save_status", FALSE, "Connect BigQuery first (API Settings)."))
      r <- tryCatch(persist(), error = function(e) structure("", err = conditionMessage(e))); if (!is.null(attr(r, "err"))) return(st("save_status", FALSE, attr(r, "err")))
      st("save_status", TRUE, sprintf("Saved %s (biz_grant_applications).", r)); bx_bump(session); open_id(r); updateSelectInput(session, "pick", selected = r) })
    observeEvent(input$q_add, { q <- qs(); q[[length(q) + 1]] <- list(q = "New question", guidance = "", limit = NA, answer = ""); qs(q); updateSelectInput(session, "qn", selected = length(q)) })
    upd_q <- function() { q <- qs(); i <- suppressWarnings(as.integer(input$qn)); if (is.na(i) || i > length(q)) stop("Add or pick a question first.", call. = FALSE)
      if (!nzchar(trimws(input$q_text))) stop("Write the question.", call. = FALSE)
      q[[i]] <- list(q = trimws(input$q_text), guidance = trimws(input$q_guid), limit = if (is.na(input$q_limit %||% NA)) NA else as.integer(input$q_limit), answer = input$q_answer); qs(q); i }
    observeEvent(input$q_save, { if (!bx_connected(m)) return(st("q_status", FALSE, "Connect BigQuery first."))
      r <- tryCatch({ upd_q(); persist() }, error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(r, "err"))) return(st("q_status", FALSE, attr(r, "err"))); st("q_status", TRUE, sprintf("Answer saved in %s.", r)); bx_bump(session)
      if (!nzchar(open_id())) open_id(r); updateSelectInput(session, "pick", selected = r) })
    observeEvent(input$q_del, { q <- qs(); i <- suppressWarnings(as.integer(input$qn)); if (is.na(i) || i > length(q)) return(); q[[i]] <- NULL; qs(q); st("q_status", TRUE, "Question removed: press Save answer or Save application to keep the change.") })
    observeEvent(input$q_assess, {
      i <- tryCatch(upd_q(), error = function(e) NA); if (is.na(i)) return(st("q_status", FALSE, "Add or pick a question first."))
      if (bx_words(input$q_answer) < 20) return(st("q_status", FALSE, "Write at least 20 words first."))
      if (!nzchar(trimws(input$brief))) return(st("q_status", FALSE, "Paste the competition brief (scope and assessment criteria) first: the check is against it."))
      output$assess <- renderUI(tags$div(class = "status-info", icon("spinner", class = "fa-spin"), " The assessor is reading..."))
      app <- list(programme = input$programme, competition = input$competition, brief = input$brief)
      txt <- tryCatch(m$call_claude(bx_assess_prompt(app, qs()[[i]]), max_tokens = 1200), error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(txt, "err"))) return(output$assess <- renderUI(tags$div(class = "status-error", "Claude: ", attr(txt, "err"))))
      sc <- suppressWarnings(as.integer(sub(".*SCORE:\\s*(\\d+).*", "\\1", txt)))
      output$assess <- renderUI(tags$div(class = "bx-panel", style = "border-left:4px solid #2E86C1;",
        tags$div(class = "bx-h", "Assessor check", if (!is.na(sc)) tags$span(class = "bx-tag", style = sprintf("background:%s;margin-left:8px;", if (sc >= 8) "#1e9e5a" else if (sc >= 6) "#E67E22" else "#c0392b"), sprintf("%d / 10", sc))),
        tags$pre(style = "white-space:pre-wrap;font-family:inherit;font-size:13px;background:none;border:0;padding:0;", trimws(sub("SCORE:\\s*\\d+\\s*", "", txt))))) })
    observeEvent(input$q_lib, { if (!bx_connected(m)) return(st("q_status", FALSE, "Connect BigQuery first."))
      r <- tryCatch(bx_save_answer(m, list(topic = substr(input$q_text, 1, 60), question = input$q_text, text = input$q_answer, tags = input$programme, source_app = open_id())), error = function(e) structure("", err = conditionMessage(e)))
      if (!is.null(attr(r, "err"))) return(st("q_status", FALSE, attr(r, "err"))); st("q_status", TRUE, sprintf("Saved to the answer library as %s.", r)); bx_bump(session) })
    lib_view <- reactive({ l <- lib(); if (!NROW(l)) return(l); s <- tolower(trimws(input$lib_q %||% "")); if (!nzchar(s)) return(l)
      l[grepl(s, tolower(paste(l$topic, l$question, l$text, l$tags)), fixed = TRUE), , drop = FALSE] })
    output$lib <- DT::renderDT({ l <- lib_view(); if (!NROW(l)) return(DT::datatable(data.frame(Note = "No saved answers yet."), rownames = FALSE, options = list(dom = "t")))
      DT::datatable(data.frame(ID = l$answer_id, Question = substr(l$question, 1, 70), Words = vapply(l$text, bx_words, 0L), From = l$tags, Start = substr(l$text, 1, 110)), selection = "single", rownames = FALSE, options = list(dom = "tp", pageLength = 5)) })
    observeEvent(input$lib_insert, { l <- lib_view(); k <- input$lib_rows_selected; if (!length(k)) return(st("q_status", FALSE, "Select an answer in the library."))
      updateTextAreaInput(session, "q_answer", value = paste(c(if (nzchar(input$q_answer)) input$q_answer, l$text[k]), collapse = "\n\n")); st("q_status", TRUE, "Inserted: adapt it to this competition, then Save answer.") })
    output$pipeline <- renderUI({ d <- g(); e <- attr(d, "err"); if (!is.null(e)) return(tags$div(class = "status-error", e)); pl <- bx_pipeline(d)
      HTML(sprintf('<div class="bx-stages">%s</div><div class="bx-note">Applied for %s &middot; won %s &middot; %d deadline(s) in the next 60 days%s</div>',
        paste(vapply(BX_STAGES, function(s) sprintf('<div class="bx-stage"><b>%d</b><span>%s</span></div>', pl$by_stage[[s]], s), ""), collapse = ""), bx_fmt(pl$requested, "GBP"), bx_fmt(pl$won, "GBP"),
        nrow(pl$due60), if (nrow(pl$overdue)) sprintf(' &middot; <span class="bx-down">%d past the deadline and not submitted</span>', nrow(pl$overdue)) else "")) })
    output$table <- DT::renderDT({ d <- g(); if (!NROW(d)) return(NULL)
      rd <- lapply(d$questions_json, function(j) bx_readiness(bx_questions(j)))
      DT::datatable(data.frame(ID = d$app_id, Programme = d$programme, Competition = d$competition, Deadline = d$deadline, Stage = d$stage,
                               Ready = vapply(rd, function(r) if (r$n) sprintf("%d/%d", r$done, r$n) else "", ""), Requested = vapply(d$amount_requested, bx_fmt, "", unit = "GBP"),
                               Won = vapply(d$amount_won, bx_fmt, "", unit = "GBP"), Objective = d$goal_id), rownames = FALSE, options = list(dom = "tp", pageLength = 8)) })
  })
}
