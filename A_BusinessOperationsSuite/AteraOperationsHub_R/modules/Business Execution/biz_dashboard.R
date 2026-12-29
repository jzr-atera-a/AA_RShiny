# modules/Business Execution/biz_dashboard.R
# ---- module ----------------------------------------------
# id:           biz_dashboard
# name:         Dashboard
# icon:         tachometer-alt
# description:  Business execution at a glance: targets vs actual, website, LinkedIn, e-mail, grants, goals
# packages:     shiny, shinydashboard
# -----------------------------------------------------------
# 1.4.72. Engine: R/hub_bizexec.R. Website numbers come from the Website tabs' GA4 connection (demo data until it is
# connected); targets, queue and grants from BigQuery; the 12 objectives from Plans & Calendar > Goals.

biz_dashboard_ui <- function(id) {
  ns <- NS(id)
  tagList(tags$style(HTML(BX_CSS)),
    fluidRow(box(title = tagList(icon("tachometer-alt"), " Business execution"), status = "primary", solidHeader = TRUE, width = 12,
      fluidRow(column(8, p(style = "color:#4A5A63;margin:4px 0 0;", "Targets against actual for this month, quarter and year, paced by the days gone; the website, LinkedIn, e-mail and grants in one place. Set the targets in the Targets tab.")),
               column(4, div(style = "text-align:right;", actionButton(ns("refresh"), "Refresh", icon = icon("sync"))))),
      htmlOutput(ns("status")), htmlOutput(ns("kpis")))),
    fluidRow(column(7, htmlOutput(ns("targets"))), column(5, htmlOutput(ns("waiting")), htmlOutput(ns("pipeline")))),
    fluidRow(column(6, htmlOutput(ns("website"))), column(6, htmlOutput(ns("channels")))),
    fluidRow(column(12, htmlOutput(ns("goals")))))
}

biz_dashboard_server <- function(id, api_manager) {
  moduleServer(id, function(input, output, session) {
    m <- bx_main(api_manager); rev <- bx_rev(session)
    esc <- function(x) htmltools::htmlEscape(x %||% "")
    data <- reactive({
      rev(); input$refresh; req(bx_opened(session, "biz_dashboard"))
      if (!bx_connected(m)) return(structure(list(), err = "BigQuery is not connected yet (API Settings). Targets, the queue and the grants are stored there."))
      ga <- tryCatch(bx_ga_fun(session), error = function(e) NULL)
      tryCatch(list(score = bx_scorecard(m, ga), q = bx_load(m, "queue", all = TRUE), g = bx_load(m, "grants"), ga = ga, ga_mode = attr(ga, "mode") %||% "none"),
               error = function(e) structure(list(), err = conditionMessage(e)))
    })
    output$status <- renderUI({ d <- data(); e <- attr(d, "err")
      tagList(if (!is.null(e)) tags$div(class = "status-error", icon("exclamation-triangle"), " ", e),
              if (identical(d$ga_mode, "demo")) tags$div(class = "bx-demo", icon("exclamation-triangle"), " Website numbers are GA4 demo data until GA4 is connected (Communications & Web > Website, or API Settings > Google Analytics)."),
              if (bx_connected(m) && !is.null(d$q) && !bx_in_hours()) tags$div(class = "bx-note", icon("moon"), " Outside business hours: automatic posts and e-mails wait until the next opening (Automation tab).")) })
    output$kpis <- renderUI({ d <- data(); if (is.null(d$score)) return(NULL)
      sc <- d$score; n <- nrow(sc); st <- if (n) table(factor(sc$state, c("green", "amber", "red", "none"))) else c(green = 0, amber = 0, red = 0, none = 0)
      qs <- bx_queue_summary(d$q); pl <- bx_pipeline(d$g)
      k <- function(lab, v, sub, col) sprintf('<div class="bx-kpi" style="--bx-c:%s"><div class="bx-kpi-l">%s</div><div class="bx-kpi-v">%s</div><div class="bx-kpi-s">%s</div></div>', col, lab, v, sub)
      HTML(paste0('<div class="bx-kpis">',
        k("Targets on track", sprintf("%d / %d", st[["green"]], n), if (n) sprintf("%d at risk &middot; %d behind", st[["amber"]], st[["red"]]) else "no targets yet: add them in Targets", if (n && st[["red"]] == 0) "#1e9e5a" else "#E67E22"),
        k("LinkedIn this month", sprintf("%d / %d", qs$linkedin$sent, qs$linkedin$planned), sprintf("published / planned &middot; %d draft", qs$linkedin$draft), "#0A66C2"),
        k("E-mails this month", qs$email$sent, sprintf("sent from the queue &middot; %d planned", qs$email$planned), "#8E44AD"),
        k("Waiting for you", nrow(qs$waiting), if (nrow(qs$failed)) sprintf('<span class="bx-down">%d failed</span>', nrow(qs$failed)) else "confirm-mode items that are due", if (nrow(qs$waiting) || nrow(qs$failed)) "#c0392b" else "#1e9e5a"),
        k("Grant pipeline", sum(pl$by_stage[c("Found", "Drafting", "Submitted")]), sprintf("%d due in 60 days &middot; won %s", nrow(pl$due60), bx_fmt(pl$won, "GBP")), "#E67E22"),
        '</div>')) })
    output$targets <- renderUI({ d <- data(); if (is.null(d$score)) return(NULL); sc <- d$score
      body <- if (!nrow(sc)) '<div class="bx-empty">No targets for this year yet. Add them in the Targets tab: each one picks where its actual value comes from.</div>' else {
        sc <- sc[order(match(sc$state, c("red", "amber", "green", "none")), sc$area), ]
        paste(vapply(seq_len(nrow(sc)), function(i) { r <- sc[i, ]; pct <- if (is.na(r$actual) || r$target <= 0) 0 else min(100, 100 * r$actual / r$target)
          col <- c(green = "#1e9e5a", amber = "#f39c12", red = "#c0392b", none = "#cfd8dc")[[r$state]]
          sprintf('<div class="bx-row"><span class="bx-dot bx-%s"></span><div class="bx-name">%s<small>%s &middot; %s %s%s</small></div><div class="bx-bar"><span style="width:%.0f%%;background:%s"></span><i style="left:%.0f%%"></i></div><div class="bx-num"><b>%s</b> / %s</div></div>',
                  r$state, esc(r$name), esc(r$area), names(BX_PERIODS)[BX_PERIODS == r$period], esc(r$period_key), if (is.na(r$actual)) " &middot; no value yet" else "",
                  pct, col, 100 * min(1, r$elapsed), bx_fmt(r$actual, r$unit), bx_fmt(r$target, r$unit)) }, ""), collapse = "") }
      HTML(sprintf('<div class="bx-panel"><div class="bx-h">Targets <span class="bx-sub">bar = actual of target; mark = where it should be by today</span></div>%s</div>', body)) })
    output$waiting <- renderUI({ d <- data(); if (is.null(d$q)) return(NULL); qs <- bx_queue_summary(d$q)
      items <- rbind(qs$waiting, qs$failed)
      body <- if (!nrow(items)) '<div class="bx-empty">Nothing waiting. Confirm-mode items appear here when they are due.</div>' else paste(vapply(seq_len(nrow(items)), function(i) { r <- items[i, ]
        sprintf('<div class="bx-item"><span class="bx-tag %s">%s</span><div style="flex:1">%s<div class="bx-note">%s %s</div></div>%s</div>',
                if (r$channel == "linkedin") "bx-tag-li" else "bx-tag-em", if (r$channel == "linkedin") "LinkedIn" else "E-mail", esc(if (nzchar(r$title)) r$title else substr(r$body, 1, 70)),
                esc(r$scheduled_at), if (r$status == "failed") paste('<span class="bx-down">failed:</span>', esc(substr(r$result, 1, 90))) else "",
                as.character(actionButton(session$ns(paste0("go_", r$item_id)), if (r$status == "failed") "Retry" else "Send", class = "btn-xs btn-success",
                  onclick = sprintf("Shiny.setInputValue('%s','%s',{priority:'event'})", session$ns("send_one"), r$item_id)))) }, ""), collapse = "")
      HTML(sprintf('<div class="bx-panel"><div class="bx-h">Waiting for you <span class="bx-sub">due posts and e-mails in confirm mode</span></div>%s</div>', body)) })
    observeEvent(input$send_one, {
      id <- input$send_one; q <- bx_load(m, "queue", all = TRUE); r <- q[q$item_id == id, ]
      if (nrow(r) && r$status == "failed") bx_queue_set(m, id, "approved", result = "retry")
      res <- bx_send_item(m, id, bx_app_senders(m), "app")
      showNotification(if (isTRUE(res$ok)) paste(id, "sent.") else paste("Not sent:", res$msg), type = if (isTRUE(res$ok)) "message" else "error", duration = 8)
      bx_bump(session)
    })
    output$pipeline <- renderUI({ d <- data(); if (is.null(d$g)) return(NULL); pl <- bx_pipeline(d$g)
      st <- paste(vapply(BX_STAGES[1:5], function(s) sprintf('<div class="bx-stage"><b>%d</b><span>%s</span></div>', pl$by_stage[[s]], s), ""), collapse = "")
      due <- if (!nrow(pl$due60)) '<div class="bx-empty">No deadline in the next 60 days.</div>' else paste(vapply(seq_len(nrow(pl$due60)), function(i) { r <- pl$due60[i, ]
        rd <- bx_readiness(bx_questions(r$questions_json)); left <- as.integer(as.Date(r$deadline, format = "%Y-%m-%d") - bx_today())
        sprintf('<div class="bx-item"><span class="bx-tag %s">%d days</span><div style="flex:1"><b>%s</b> %s<div class="bx-note">%s &middot; %d of %d questions ready%s</div></div></div>',
                if (left <= 14) "bx-tag-warn" else "", left, esc(r$app_id), esc(r$programme), esc(r$stage), rd$done, rd$n, if (rd$over) sprintf(' &middot; <span class="bx-down">%d over the limit</span>', rd$over) else "") }, ""), collapse = "")
      HTML(sprintf('<div class="bx-panel"><div class="bx-h">Grant applications <span class="bx-sub">applied %s &middot; won %s &middot; %d of %d decided won</span></div><div class="bx-stages">%s</div>%s</div>',
                   bx_fmt(pl$requested, "GBP"), bx_fmt(pl$won, "GBP"), pl$success, pl$decided, st, due)) })
    output$website <- renderUI({ d <- data(); ga <- d$ga
      if (is.null(ga)) return(HTML('<div class="bx-panel"><div class="bx-h">Website</div><div class="bx-empty">GA4 is not available in this session.</div></div>'))
      t <- bx_today(); s1 <- t - 27; s0 <- t - 55; e0 <- t - 28
      one <- function(lab, met, ev = NULL) { a <- tryCatch(ga(met, s1, t, ev), error = function(e) NA); b <- tryCatch(ga(met, s0, e0, ev), error = function(e) NA)
        ch <- if (is.na(a) || is.na(b) || b == 0) "" else { p <- 100 * (a - b) / b; sprintf('<span class="%s">%s%.0f%%</span>', if (p >= 0) "bx-up" else "bx-down", if (p >= 0) "+" else "", p) }
        sprintf('<div class="bx-row"><div class="bx-name">%s</div><div class="bx-num"><b>%s</b> %s</div></div>', lab, bx_fmt(a), ch) }
      HTML(paste0('<div class="bx-panel"><div class="bx-h">Website, last 28 days <span class="bx-sub">vs the 28 days before', if (identical(d$ga_mode, "demo")) " &middot; demo data" else "", '</span></div>',
        one("Sessions", "sessions"), one("Users", "totalUsers"), one("New users", "newUsers"), one("Key events (conversions)", "keyEvents"),
        one("Enquiries (generate_lead)", "eventCount", "generate_lead"), one("Form submits", "eventCount", "form_submit"),
        '<div class="bx-note" style="margin-top:6px">Details: Communications &amp; Web &gt; Website.</div></div>')) })
    output$channels <- renderUI({ d <- data(); if (is.null(d$q)) return(NULL); qs <- bx_queue_summary(d$q)
      up <- rbind(qs$linkedin$upcoming, qs$email$upcoming); up <- up[order(up$scheduled_at), , drop = FALSE]; up <- utils::head(up, 8)
      body <- if (!nrow(up)) '<div class="bx-empty">Nothing scheduled. Plan posts and e-mails in the Posts &amp; E-mails tab.</div>' else paste(vapply(seq_len(nrow(up)), function(i) { r <- up[i, ]
        sprintf('<div class="bx-item"><span class="bx-tag %s">%s</span><div style="flex:1">%s<div class="bx-note">%s</div></div><span class="bx-tag bx-tag-%s">%s</span></div>',
                if (r$channel == "linkedin") "bx-tag-li" else "bx-tag-em", if (r$channel == "linkedin") "LinkedIn" else "E-mail", esc(if (nzchar(r$title)) r$title else substr(r$body, 1, 70)), esc(r$scheduled_at), r$mode, r$mode) }, ""), collapse = "")
      HTML(sprintf('<div class="bx-panel"><div class="bx-h">Coming up <span class="bx-sub">next scheduled posts and e-mails</span></div>%s</div>', body)) })
    output$goals <- renderUI({ rev(); req(bx_opened(session, "biz_dashboard")); dm <- tryCatch(api_manager$dpet %||% m$dpet, error = function(e) NULL)
      if (is.null(dm) || !isTRUE(tryCatch(DPET_ENV$goals_connected(dm), error = function(e) FALSE))) return(NULL)
      gy <- tryCatch(DPET_ENV$goals_default_year(), error = function(e) as.integer(format(bx_today(), "%Y"))); t <- tryCatch(DPET_ENV$goals_tree(dm, gy), error = function(e) NULL); if (is.null(t)) return(NULL)
      a <- t$annual[t$annual$goal_type == "official" & t$annual$status != "Dropped", , drop = FALSE]
      biz <- vapply(a$goal_id, function(g) any(c("professional", "economic", "influence", "focus") %in% (t$areas[[g]] %||% character(0))), TRUE); a <- a[biz, , drop = FALSE]
      sc <- isolate(data()$score); body <- if (!nrow(a)) '<div class="bx-empty">No official objective of this year serves Professional, Economic, Leadership &amp; Influence or Focus &amp; Efficiency yet.</div>' else
        paste(vapply(seq_len(nrow(a)), function(i) { g <- a$goal_id[i]; n <- if (NROW(sc)) sum(sc$goal_id == g) else 0
          sprintf('<div class="bx-item"><b>%s</b><div style="flex:1">%s<div class="bx-note">%s &middot; %d target%s linked</div></div></div>', esc(g), esc(a$title[i]), esc(a$status[i]), n, if (n == 1) "" else "s") }, ""), collapse = "")
      HTML(sprintf('<div class="bx-panel"><div class="bx-h">Business objectives of %d <span class="bx-sub">official objectives serving the Work, Wealth &amp; Impact areas (Plans &amp; Calendar &gt; Goals)</span></div>%s</div>', gy, body)) })
  })
}

