# modules/app_extras.R - the phone's Today, Keys Folder, App Lock & Audit and Session Logs in the R app
# (rules in R/utils_app_rules.R, the same as lib/core/app_rules.dart).
#   Today: what needs attention (keys, records waiting for BigQuery with Send now, errors in this run's log, quiz topics and
#          questions to revise), the connections, the tabs opened lately; a summary to save.
#   Keys Folder: which key files are in the folder (masked), read the keys again.
#   App Lock & Audit: a password asked again after N minutes away; the writes made in this run.
#   Session Logs: one .txt file per run, the last ones kept; read, save, choose how many to keep.

# a link that opens a sidebar tab (one event input for all links, so no observer is made per link)
app_go_link <- function(input_id, tab, label) tags$a(href = "#", onclick = sprintf("Shiny.setInputValue('%s', '%s', {priority: 'event'}); return false;", input_id, tab), icon("arrow-right"), " ", label)
app_tab_label <- function(tab) { r <- tryCatch(app_registry, error = function(e) NULL); hit <- if (is.null(r)) NULL else r$section[r$section_id == tab]; if (length(hit)) hit[1] else tab }

# ---- Today ---------------------------------------------------------------------------------------------------------------
app_today_ui <- function(id) { ns <- NS(id)
  tagList(
    box(width = 12, status = "primary", solidHeader = TRUE, title = "Needs attention", uiOutput(ns("attention")),
      actionButton(ns("send_now"), "Send waiting records to BigQuery now", icon = icon("cloud-arrow-up")), uiOutput(ns("send_msg"))),
    box(width = 6, status = "info", solidHeader = TRUE, title = "Connections", uiOutput(ns("conn"))),
    box(width = 6, status = "info", solidHeader = TRUE, title = "Recent tabs", uiOutput(ns("recent"))),
    box(width = 12, status = "success", solidHeader = FALSE, title = "Today in one table", save_tableOutput(ns("summary_tbl")))) }

app_today_server <- function(id, parent_session, records_store, cc_store, api_manager, cc_client, gd_client, sidebar) { moduleServer(id, function(input, output, session) {
  bank <- tryCatch(quiz_load(), error = function(e) NULL); tick <- reactiveVal(0)
  # the tabs opened lately (remembered across runs in prefs.json)
  observeEvent(sidebar(), { s <- sidebar(); if (!length(s) || !nzchar(s)) return(); tryCatch(app_prefs_set(recent = as.list(app_add_recent(s))), error = function(e) NULL) }, ignoreInit = TRUE)
  facts <- reactive({ invalidateLater(10000); tick()
    pend <- sum(tryCatch(records_store$pending_count(), error = function(e) 0L), tryCatch(cc_store$pending_count(), error = function(e) 0L))
    lines <- tryCatch(get_debug_log_lines(), error = function(e) character(0)); errs <- lines[app_is_error_line(lines)]
    ks <- app_keys_status(tr_cred_dir())
    weak <- character(0); wrong <- 0L
    if (!is.null(bank)) { ev <- tryCatch(cc_store$current("events"), error = function(e) NULL); at <- tryCatch(quiz_attempts_from_events(bank, ev), error = function(e) list())
      ans <- tryCatch(quiz_answers(bank, at), error = function(e) NULL); if (!is.null(ans) && nrow(ans)) { weak <- quiz_weak_topics(ans); wrong <- length(quiz_wrong_ids(ans)) } }
    list(pend = pend, errs = errs, ks = ks, weak = weak, wrong = wrong,
         att = app_today_attention(pend, errs, ks$found, ks$missing, weak, wrong)) })
  output$attention <- renderUI({ a <- facts()$att
    if (!nrow(a)) return(tags$div(style = "color:#166534; font-weight:700; margin-bottom:8px;", icon("circle-check"), " Nothing needs attention."))
    tags$div(lapply(seq_len(nrow(a)), function(i) tags$div(style = "border-left:4px solid #f59e0b; background:#fffbeb; padding:6px 10px; margin:4px 0; border-radius:6px;",
      tags$b(a$title[i]), tags$div(style = "font-size:12.5px; color:#475569;", a$detail[i]),
      app_go_link(session$ns("go"), app_tab_target(a$tab[i]), "Open")))) })
  observeEvent(input$go, updateTabItems(parent_session, "sidebar_menu", input$go))
  observeEvent(input$send_now, { m <- character(0)
    for (s in list(list("Records", records_store), list("Capital.com records", cc_store))) { n0 <- tryCatch(s[[2]]$pending_count(), error = function(e) 0L); if (!n0) next
      r <- tryCatch({ s[[2]]$sync(); sprintf("%s: %d sent.", s[[1]], n0) }, error = function(e) sprintf("%s: not sent (%s).", s[[1]], conditionMessage(e))); m <- c(m, r) }
    if (!length(m)) m <- "Nothing is waiting."; cat("[Today] send now:", paste(m, collapse = " "), "\n")
    output$send_msg <- renderUI(tags$div(style = "margin-top:6px; font-size:12.5px;", paste(m, collapse = " "))); tick(tick() + 1) })
  conn <- reactive({ invalidateLater(5000)
    data.frame(Connection = c("BigQuery", "Claude", "Capital.com", "Google Drive", "Keys folder"),
      Status = c(if (isTRUE(api_manager$bq_authenticated)) "ready" else "not connected", if (isTRUE(api_manager$claude_authenticated)) "ready" else "no key",
                 if (isTRUE(tryCatch(cc_client$connected(), error = function(e) FALSE))) "ready" else "not connected", if (isTRUE(tryCatch(gd_client$connected(), error = function(e) FALSE))) "ready" else "optional, not set up",
                 { k <- facts()$ks; if (k$found) k$dir else "not found" }), stringsAsFactors = FALSE) })
  output$conn <- renderUI({ d <- conn(); tags$table(class = "table table-condensed", style = "font-size:12.5px;", lapply(seq_len(nrow(d)), function(i) tags$tr(tags$td(tags$b(d$Connection[i])),
    tags$td(style = sprintf("color:%s;", if (d$Status[i] == "ready") "#166534" else "#b45309"), d$Status[i])))) })
  output$recent <- renderUI({ sidebar(); r <- tryCatch(app_prefs()$recent, error = function(e) character(0)); if (!length(r)) return(tags$em("No tabs opened yet."))
    tags$div(lapply(r, function(x) tags$div(app_go_link(session$ns("go"), x, app_tab_label(x))))) })
  output$summary_tbl <- save_renderTable({ f <- facts(); a <- f$att; d <- conn()
    rbind(if (nrow(a)) data.frame(Part = "Needs attention", Item = a$title, Detail = a$detail, stringsAsFactors = FALSE),
          data.frame(Part = "Connection", Item = d$Connection, Detail = d$Status, stringsAsFactors = FALSE)) })
}) }

# ---- Keys Folder + App Lock & Audit -----------------------------------------------------------------------------------------
app_keys_ui <- function(id) { ns <- NS(id)
  tagList(
    box(width = 12, status = "primary", solidHeader = TRUE, title = "Keys Folder",
      tags$p(style = "font-size:12.5px; color:#475569;", "The app reads its keys from this folder when it starts (Windows: C:\\111_SecA\\_q_api, or the folder in LAT_CRED_DIR). Keys are never shown in full: only the first and last characters."),
      uiOutput(ns("dir")), save_tableOutput(ns("keys_tbl")), actionButton(ns("reread"), "Read the keys again", icon = icon("rotate"))),
    box(width = 12, status = "warning", solidHeader = TRUE, title = "App Lock",
      tags$p(style = "font-size:12.5px; color:#475569;", "Ask for a password again after some minutes away from the app (no mouse or key use). The password is kept only as a salted hash in your LAT U3 Desk folder."),
      uiOutput(ns("lock_state")),
      fluidRow(column(4, passwordInput(ns("pw1"), "Password")), column(4, passwordInput(ns("pw2"), "Password again")), column(4, sliderInput(ns("mins"), "Lock after (minutes away)", 1, 60, 5))),
      actionButton(ns("lock_on"), "Turn the lock on / change it", icon = icon("lock")), actionButton(ns("lock_off"), "Turn the lock off", icon = icon("lock-open")), uiOutput(ns("lock_msg"))),
    box(width = 12, status = "info", solidHeader = TRUE, title = "Audit: what this run wrote", tags$p(style = "font-size:12.5px; color:#475569;", "Every save, upload, queue and send recorded in this run's log."),
      save_tableOutput(ns("audit_tbl")))) }

app_keys_server <- function(id) { moduleServer(id, function(input, output, session) {
  tick <- reactiveVal(0)
  ks <- reactive({ tick(); app_keys_status(tr_cred_dir()) })
  output$dir <- renderUI({ k <- ks(); tags$div(style = "margin-bottom:6px;", tags$b("Folder: "), if (nzchar(k$dir)) k$dir else "(none: set LAT_CRED_DIR)", if (!k$found) tags$span(style = "color:#b91c1c;", " (not found)")) })
  output$keys_tbl <- save_renderTable(ks()$table)
  observeEvent(input$reread, { lc <- tryCatch(tr_local_credentials(), error = function(e) list(notes = conditionMessage(e))); cat("[Keys] read again:", paste(lc$notes %||% "ok", collapse = " "), "\n"); tick(tick() + 1)
    showNotification("Keys read again. Connections pick up new keys at the next start, or in each API Settings tab.", type = "message") })
  lock_tick <- reactiveVal(0)
  output$lock_state <- renderUI({ lock_tick(); p <- app_prefs(); if (app_lock_active()) tags$div(style = "color:#166534; font-weight:700;", sprintf("The lock is ON: after %d minute(s) away.", as.integer(p$lock_minutes))) else tags$div(style = "color:#b45309; font-weight:700;", "The lock is off.") })
  observeEvent(input$lock_on, { m <- if (!identical(input$pw1, input$pw2)) "The two passwords differ." else tryCatch({ app_lock_set(input$pw1, input$mins); cat("[Lock] App Lock turned on (", input$mins, "min )\n"); "The lock is on." }, error = function(e) conditionMessage(e))
    updateTextInput(session, "pw1", value = ""); updateTextInput(session, "pw2", value = ""); output$lock_msg <- renderUI(tags$div(style = "margin-top:6px;", m)); lock_tick(lock_tick() + 1)
    session$sendCustomMessage("app_lock_cfg", list(on = app_lock_active(), minutes = app_prefs()$lock_minutes)) })
  observeEvent(input$lock_off, { app_lock_off(); cat("[Lock] App Lock turned off\n"); output$lock_msg <- renderUI(tags$div(style = "margin-top:6px;", "The lock is off.")); lock_tick(lock_tick() + 1)
    session$sendCustomMessage("app_lock_cfg", list(on = FALSE, minutes = 5)) })
  output$audit_tbl <- save_renderTable({ invalidateLater(5000); a <- app_audit(tryCatch(get_debug_log_lines(), error = function(e) character(0)))
    if (!length(a)) data.frame(Write = "No writes recorded in this run yet.") else data.frame(`#` = seq_along(a), Write = rev(a), check.names = FALSE) })
}) }

# the lock itself: a full-page cover asked for after the idle minutes (JS counts the idle time; the server checks the password)
app_lock_head <- function() tags$script(HTML("
(function(){ var cfg = {on:false, minutes:5}, last = Date.now(), locked = false;
  function act(){ if (!locked) last = Date.now(); } ['mousemove','keydown','click','scroll','touchstart'].forEach(function(e){ document.addEventListener(e, act, true); });
  function show(){ locked = true; var c = document.getElementById('app_lock_cover'); if (c) { c.style.display = 'flex'; var p = document.getElementById('app_lock_pw'); if (p) { p.value = ''; p.focus(); } } }
  setInterval(function(){ if (cfg.on && !locked && Date.now() - last > cfg.minutes * 60000) show(); }, 5000);
  $(document).on('shiny:connected', function(){
    Shiny.addCustomMessageHandler('app_lock_cfg', function(m){ cfg.on = !!m.on; cfg.minutes = m.minutes || 5; last = Date.now(); if (m.lock_now) show(); });
    Shiny.addCustomMessageHandler('app_lock_ok', function(m){ var e = document.getElementById('app_lock_err');
      if (m.ok) { locked = false; last = Date.now(); document.getElementById('app_lock_cover').style.display = 'none'; if (e) e.textContent = ''; } else if (e) e.textContent = 'Wrong password.'; });
  });
  window.appUnlock = function(){ Shiny.setInputValue('app_lock_try', {pw: document.getElementById('app_lock_pw').value, n: Math.random()}, {priority:'event'}); };
})();"))
app_lock_cover <- function() tags$div(id = "app_lock_cover", style = "display:none; position:fixed; inset:0; z-index:99999; background:#002C3C; color:#fff; align-items:center; justify-content:center; flex-direction:column; gap:10px;",
  tags$h3(icon("lock"), " LAT U3 Desk is locked"), tags$input(id = "app_lock_pw", type = "password", placeholder = "Password", style = "color:#000; padding:6px 10px; border-radius:6px; border:none;",
    onkeydown = "if(event.key==='Enter'){appUnlock();}"), tags$button("Unlock", class = "btn", style = "background:#00A39A; color:#fff;", onclick = "appUnlock()"), tags$div(id = "app_lock_err", style = "color:#fca5a5;"))
app_lock_server <- function(input, session) {
  observeEvent(input$app_boot, { p <- app_prefs(); session$sendCustomMessage("app_lock_cfg", list(on = app_lock_active(), minutes = p$lock_minutes, lock_now = app_lock_active())) }, once = TRUE)
  observeEvent(input$app_lock_try, { ok <- tryCatch(app_lock_check(input$app_lock_try$pw), error = function(e) FALSE); cat("[Lock]", if (ok) "unlocked" else "wrong password", "\n"); session$sendCustomMessage("app_lock_ok", list(ok = ok)) }) }

# ---- Session Logs ---------------------------------------------------------------------------------------------------------
app_logs_ui <- function(id) { ns <- NS(id)
  tagList(box(width = 12, status = "primary", solidHeader = TRUE, title = "Session Logs",
    tags$p(style = "font-size:12.5px; color:#475569;", "Every run of the app writes its log to a .txt file in your LAT U3 Desk folder, Session Logs. The newest files are kept; the oldest are deleted."),
    uiOutput(ns("where")), fluidRow(column(6, selectInput(ns("file"), "Log file", choices = NULL, width = "100%")), column(3, numericInput(ns("keep"), "Files to keep (2-20)", 8, 2, 20)),
      column(3, tags$div(style = "margin-top:25px;", checkboxInput(ns("errors"), "Errors only", FALSE)))),
    downloadButton(ns("dl"), "Save this log (.txt)"), save_tableOutput(ns("log_tbl")))) }
app_logs_server <- function(id) { moduleServer(id, function(input, output, session) {
  isolate(updateNumericInput(session, "keep", value = app_prefs()$keep_logs))
  files <- reactive({ invalidateLater(5000); app_log_flush(); app_log_files() })
  observe({ f <- files(); cur <- isolate(input$file); updateSelectInput(session, "file", choices = setNames(f, basename(f)), selected = if (!is.null(cur) && cur %in% f) cur else f[1]) })
  observeEvent(input$keep, { k <- as.integer(input$keep); if (is.na(k)) return(); app_prefs_set(keep_logs = max(2L, min(20L, k)))
    app_log_prune(k, tryCatch(get(".app_log_path", envir = .GlobalEnv), error = function(e) NULL)) }, ignoreInit = TRUE)
  output$where <- renderUI(tags$div(style = "font-size:12px; margin-bottom:6px;", tags$b("Folder: "), app_log_dir(), tags$br(), tags$b("This run: "), basename(tryCatch(get(".app_log_path", envir = .GlobalEnv), error = function(e) "-"))))
  output$log_tbl <- save_renderTable({ files(); f <- input$file; if (is.null(f) || !nzchar(f)) return(data.frame(Line = "No log file yet."))
    l <- app_log_read(f); if (isTRUE(input$errors)) l <- l[app_is_error_line(l)]; if (!length(l)) return(data.frame(Line = "No lines."))
    data.frame(`#` = seq_along(l), Line = l, check.names = FALSE) })
  output$dl <- downloadHandler(function() basename(input$file %||% "session.txt"), function(file) file.copy(input$file, file, overwrite = TRUE))
}) }
