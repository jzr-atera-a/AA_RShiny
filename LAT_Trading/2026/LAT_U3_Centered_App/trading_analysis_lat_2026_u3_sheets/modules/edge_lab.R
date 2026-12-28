# modules/edge_lab.R - 22 Dec 2026: the parts of the performance review that need a screen.
#   * verdict bar (top of the Trading Desk): GO / NO TRADE / OLD PRICES in one line, the checks as chips, Fast check and Approve
#   * trade manager bar: every open trade in R, the move your rule asks for, one button to send it (DEMO)
#   * I. Edge Lab: long test of the two course set-ups, no-edge test, the frozen-rules demo test, records check
# cc_edge_desk() runs INSIDE cc_trading_records_server (its environment is set there), so it uses that module's prices,
# scenarios, store and client. Rules and calculations: R/utils_cc_edge.R (tested without Shiny).

edge_css <- "
.vb{display:flex;flex-wrap:wrap;align-items:center;gap:10px;border-radius:12px;padding:10px 14px;margin:6px 0;border:2px solid}
.vb .big{font-size:20px;font-weight:900;letter-spacing:.3px;padding:3px 14px;border-radius:8px;color:#fff}
.vb .what{flex:1 1 320px;font-size:13.5px;color:#0f172a}.vb .what b{font-size:15px}
.vb.go{background:#f0fdf4;border-color:#16a34a}.vb.go .big{background:#16a34a}
.vb.no{background:#fef2f2;border-color:#dc2626}.vb.no .big{background:#b91c1c}
.vb.old{background:#fffbeb;border-color:#d97706}.vb.old .big{background:#b45309}
.vb.ready{background:#f8fafc;border-color:#94a3b8}.vb.ready .big{background:#475569}
.vchip{display:inline-block;font-size:12px;font-weight:700;border-radius:999px;padding:2px 10px;margin:3px 4px 0 0;border:1px solid}
.vchip.y{background:#dcfce7;color:#14532d;border-color:#86efac}.vchip.n{background:#fee2e2;color:#7f1d1d;border-color:#fca5a5}
.mg{display:flex;flex-wrap:wrap;gap:10px;align-items:center;background:#fff;border:1px solid #cbd5e1;border-left:6px solid #0f766e;border-radius:10px;padding:8px 12px;margin:6px 0;font-size:13px}
.mg.act{border-left-color:#ea580c;background:#fff7ed}.mg .r{font-size:18px;font-weight:900}"
edge_chips <- c("Expected result proven" = "Proven result", "Higher time-frame trend" = "Trend", "Market regime" = "Regime", "High-impact news" = "News", "Trading session" = "Hours", "Spread small" = "Spread", "Stop far enough" = "Stop", "Risk in line" = "Risk",
                "A normal day" = "Normal day", "Weekly energy report" = "Energy report", "Morning Sheet allows" = "Morning Sheet", "Daily loss limit" = "Day limit", "Weekly loss limit" = "Week limit")

cc_edge_lab_ui <- function(id) { ns <- NS(id)
  tagList(tags$style(HTML(edge_css)), story_fold("Animated diagram: how the long test works", story_slot("edge_test", "lab")),
    cc_rec_box(1, "Long test: do the two course set-ups make money after the spread?", tint = "#f0fdfa",
      cc_rec_note("Reads up to two years of candles, finds every Pivot Point Bounce and Holy Grail, and replays each with the spread. Stop, reward:risk and stop management are chosen on the older prices only; the newest six months are used once, to check. A set-up passes only with 100 or more separate trades and a result in the check period that chance does not explain. Passed rules become scenarios in B, with that exact stop and target."),
      fluidRow(column(3, textInput(ns("lab_epic"), cc_rec_lab("Market (Capital.com epic)"), "OIL_BRENT")), column(2, selectInput(ns("lab_res"), cc_rec_lab("Candle size"), c("1 hour" = "HOUR", "30 min" = "MINUTE_30", "15 min" = "MINUTE_15", "4 hours" = "HOUR_4"), "HOUR")),
               column(2, numericInput(ns("lab_days"), cc_rec_lab("Days of history"), 730, min = 120, max = 1460, step = 30)), column(2, numericInput(ns("lab_spread"), cc_rec_lab("Spread (empty = now)"), NA, min = 0)),
               column(3, radioButtons(ns("lab_src"), cc_rec_lab("Prices from"), c("Capital.com" = "CC", "Yahoo (1 hour, 2 years)" = "YAHOO"), "CC", inline = TRUE))),
      fluidRow(column(4, checkboxInput(ns("lab_sess"), cc_rec_lab("Only signals inside my session hours (Setup)"), TRUE)), column(4, numericInput(ns("lab_hold"), cc_rec_lab("Close after (hours)"), 24, min = 1, max = 240)),
               column(4, tags$div(style = "margin-top:22px;", actionButton(ns("lab_go"), "Run the long test", icon = icon("flask"), class = "btn-primary", style = "color:#fff; font-weight:800;")))),
      uiOutput(ns("lab_msg")), save_DTOutput(ns("lab_tbl")), plotly::plotlyOutput(ns("lab_eq"), height = "300px"),
      tags$h4(style = "margin-top:16px; font-weight:800; color:#002C3C;", "Exit rules on the same signals"),
      cc_rec_note("Each set-up's chosen stop and reward:risk, replayed with all five exit rules: leave the stop, stop to the entry at +1 R, trail 1 R behind, and the two that take half at +1 R. A rule is recommended only when it beats leaving the stop on the older AND the newest prices."),
      uiOutput(ns("lab_exit_msg")), save_DTOutput(ns("lab_exits")),
      tags$details(class = "gd-more", tags$summary("Every setting tried on the older prices"), tags$div(save_DTOutput(ns("lab_grid")))),
      tags$details(class = "gd-more", tags$summary("Tests saved before (cc_edge_tests)"), tags$div(save_DTOutput(ns("lab_saved"))))),
    cc_rec_box(2, "No-edge test: how often does the platform see a trade that is not there?", tint = "#fefce8",
      cc_rec_note("Takes the chart loaded in B and decides the direction of every candle by a coin, so nothing in it can predict anything. Any scenario that still comes out PROVEN is a false alarm. It must be 5% or less. The same test is shown for the method used before version 1.11."),
      fluidRow(column(3, numericInput(ns("ne_n"), cc_rec_lab("Coin copies"), 20, min = 5, max = 100, step = 5)), column(4, tags$div(style = "margin-top:24px;", actionButton(ns("ne_go"), "Run the no-edge test", icon = icon("coins"), class = "btn-primary", style = "color:#fff; font-weight:800;")))),
      uiOutput(ns("ne_out"))),
    cc_rec_box(3, "Demo test: 100 trades with the same rules", tint = "#eff6ff",
      cc_rec_note("Press Start when your rules are set. Every trade is saved with the code of the rules in force; a change of rules during the test is flagged and starts a new count. The result is judged with its likely range, not with the last few trades."),
      uiOutput(ns("ft_state")), fluidRow(column(3, numericInput(ns("ft_need"), cc_rec_lab("Trades needed"), 100, min = 30, max = 500, step = 10)),
        column(9, tags$div(style = "margin-top:24px;", actionButton(ns("ft_start"), "Start the test: freeze my rules", icon = icon("lock"), class = "btn-success", style = "color:#fff; font-weight:800;"), actionButton(ns("ft_stop"), "End the test", icon = icon("lock-open"))))),
      plotly::plotlyOutput(ns("ft_plot"), height = "260px"), save_DTOutput(ns("ft_tbl"))),
    cc_rec_box(4, "Records check: entry, exit and result must come from the broker", tint = "#fef2f2",
      cc_rec_note("A wrong or missing record makes every statistic wrong. Each row says what is missing and how to put it right."), uiOutput(ns("ra_sum")), save_DTOutput(ns("ra_tbl"))),
    cc_rec_box(5, "Your own closed trades, replayed with each exit rule", tint = "#f5f3ff",
      cc_rec_note("For each closed Capital.com trade: the 15-minute candles after your real entry, with your entry, your FIRST stop and your target, replayed with the five exit rules. It shows what each rule would have done with the trades you actually took. A handful of trades proves nothing on its own: use it next to the long test above."),
      actionButton(ns("own_go"), "Replay my closed trades", icon = icon("clock-rotate-left"), class = "btn-primary", style = "color:#fff; font-weight:800;"),
      uiOutput(ns("own_sum")), save_DTOutput(ns("own_rules")), tags$details(class = "gd-more", tags$summary("Trade by trade"), tags$div(save_DTOutput(ns("own_tbl")))))) }

cc_edge_desk <- function() {
  # ---- rules in force: the review's, until you save your own ---------------------------------------------------------------
  output$strict_box <- renderUI({ if (!isTRUE(strict_on())) return(NULL); k <- names(cc_strict_rules); old <- vapply(k, function(x) as.character(sv0(x, "")), ""); num_ <- suppressWarnings(as.numeric(old) == as.numeric(cc_strict_rules)); ch <- nzchar(old) & old != cc_strict_rules & !(num_ %in% TRUE)
    tags$div(style = "background:#fffbeb; border:2px solid #d97706; border-radius:10px; padding:10px 14px; margin:10px 0;",
      tags$div(style = "font-weight:800; font-size:15px; color:#78350f;", "New rules in force since version 1.11 (from the review of your 17 trades)"),
      tags$div(style = "font-size:12.5px; color:#334155; margin:4px 0;", "They replace the settings below for this session. Save them to keep them, change any of them first, or go back to yours. Your saved values have not been deleted."),
      if (any(ch)) tags$table(class = "table table-condensed", style = "font-size:12.5px; background:#fff; max-width:620px;", tags$tr(tags$th("Setting"), tags$th("Yours"), tags$th("Now")), lapply(which(ch), function(i) tags$tr(tags$td(cc_strict_text[[k[i]]]), tags$td(old[i]), tags$td(tags$b(cc_strict_rules[[i]]))))) else NULL,
      actionButton(session$ns("strict_keep"), "Keep these rules (save)", class = "btn-success", icon = icon("check"), style = "color:#fff; font-weight:700;"), " ", actionButton(session$ns("strict_mine"), "Use my earlier settings", icon = icon("rotate-left"))) })
  observeEvent(input$strict_keep, { d <- data.frame(setting_key = c(names(cc_strict_rules), "rec_rules_profile"), setting_value = c(unname(cc_strict_rules), "1.11"), stringsAsFactors = FALSE); store$write("settings", d); touch(); note("The new rules are saved in BigQuery.") })
  observeEvent(input$strict_mine, { store$write("settings", data.frame(setting_key = "rec_rules_profile", setting_value = "own", stringsAsFactors = FALSE)); touch(); note("Your earlier settings are in force again. The unproven-result rule can be set to Warn or Block in the same list.", "warning") })

  # ---- rules frozen during the demo test ----------------------------------------------------------------------------------
  rules_set <- function() { x <- stats::setNames(lapply(cc_rules_ids, function(k) input[[k]]), cc_rules_ids); c(x, stats::setNames(pm_modes(), paste0("mode_", names(cc_plan_mode_rules)))) }
  rules_now <- function() tryCatch(cc_rules_version(rules_set()), error = function(e) NA_character_)
  test_state <- function() tryCatch({ e <- tbl("events"); e <- e[e$event_type %in% c("TEST_START", "TEST_END"), , drop = FALSE]; if (!nrow(e)) NULL else { e <- e[order(e$saved_at), , drop = FALSE]; l <- e[nrow(e), ]
    if (l$event_type == "TEST_END") NULL else { j <- tryCatch(jsonlite::fromJSON(l$response_json), error = function(x) list()); list(at = l$saved_at, version = j$version %||% NA_character_, rules = j$rules, need = j$need %||% 100) } } }, error = function(e) NULL)
  frozen_check <- function() { ts <- test_state(); if (is.null(ts)) return(NULL); v <- rules_now(); if (identical(v, ts$version)) return(list(ok = TRUE, text = paste("test rules", v)))
    df <- tryCatch(cc_rules_diff(lapply(rules_set(), function(z) paste(format(z, trim = TRUE), collapse = ",")), ts$rules), error = function(e) character(0)); list(ok = FALSE, text = sprintf("rules are now %s, the test uses %s%s: this trade will not count in the test", v, ts$version, if (length(df)) paste0(" (changed: ", paste(gsub("^s_pl_|^s_|^mode_", "", df), collapse = ", "), ")") else "")) }
  observeEvent(input$ft_start, { v <- rules_now(); store$write("events", data.frame(event_id = cc_id("TS"), trade_id = NA_character_, event_type = "TEST_START", note = paste("Demo test started with rules", v),
      response_json = cc_json(list(version = v, need = input$ft_need %||% 100, rules = lapply(rules_set(), function(z) paste(format(z, trim = TRUE), collapse = ",")))), stringsAsFactors = FALSE)); touch(); note(sprintf("Test started. Rules %s are frozen: every trade from now on counts.", v)) })
  observeEvent(input$ft_stop, { if (is.null(test_state())) { note("No test is running.", "warning"); return() }; store$write("events", data.frame(event_id = cc_id("TS"), trade_id = NA_character_, event_type = "TEST_END", note = paste("Demo test ended, rules", rules_now()), stringsAsFactors = FALSE)); touch(); note("Test ended. Its trades keep their rules code.") })
  ft <- reactive({ bump(); ts <- test_state(); if (is.null(ts)) return(NULL); t <- trades(); t <- t[t$status %in% "CLOSED" & !is.na(t$placed_ts) & t$placed_ts >= ts$at & (t$rules_version %in% ts$version), , drop = FALSE]; t <- t[order(t$exit_ts), , drop = FALSE]
    list(ts = ts, t = t, r = cc_r_multiple(t), p = cc_test_progress(cc_r_multiple(t), as.integer(ts$need))) })
  output$ft_state <- renderUI({ x <- ft(); if (is.null(x)) return(tags$div(style = "font-weight:700; color:#475569;", sprintf("No test running. Rules in force now: %s.", rules_now()))); p <- x$p; col <- c(START = "#475569", CONTINUE = "#0369a1", STOP = "#b91c1c", PASS = "#166534", `NOT YET` = "#b45309")[[p$state]]
    tags$div(tags$div(style = "display:flex; flex-wrap:wrap;", cc_rec_tile("Trades", sprintf("%d / %d", p$n, p$need), sprintf("since %s, rules %s", format(x$ts$at, "%d/%m/%Y", tz = "Europe/London"), x$ts$version)),
        cc_rec_tile("Average", if (is.finite(p$mean)) sprintf("%+.2f R", p$mean) else "-", if (is.finite(p$lo %||% NA)) sprintf("likely between %+.2f and %+.2f R", p$lo, p$hi) else "needs 5 trades"), cc_rec_tile("Decision", p$state, "", col)),
      tags$div(style = sprintf("height:10px; background:#e2e8f0; border-radius:6px; overflow:hidden; margin:4px 0;"), tags$div(style = sprintf("height:10px; width:%d%%; background:%s;", as.integer(min(100, 100 * p$n / p$need)), col))), tags$div(style = sprintf("font-weight:700; color:%s;", col), p$text)) })
  output$ft_plot <- plotly::renderPlotly({ x <- ft(); if (is.null(x) || x$p$n < 1) return(edge_empty_plot("The running total in R appears here after the first closed trade of the test.")); r <- x$r[is.finite(x$r)]
    edge_layout(plotly::plot_ly(x = seq_along(r), y = cumsum(r), type = "scatter", mode = "lines+markers", line = list(color = "#008A82", width = 2), marker = list(color = "#002C3C", size = 6), hovertemplate = "Trade %{x}: total %{y:.2f} R<extra></extra>"), "Trade number", "Total result (R)") })
  output$ft_tbl <- save_renderDT({ x <- ft(); if (is.null(x) || !nrow(x$t)) return(NULL); DT::datatable(data.frame(Closed = format(x$t$exit_ts, "%d/%m/%Y %H:%M", tz = "Europe/London"), Trade = x$t$trade_id, Market = x$t$epic, Side = x$t$direction, `Set-up` = x$t$strategy, R = round(x$r, 2), Rules = x$t$rules_version, check.names = FALSE), rownames = FALSE, options = list(pageLength = 10, scrollX = TRUE)) })

  # ---- long test ------------------------------------------------------------------------------------------------------------
  edge_rows <- reactive({ e <- tryCatch(tbl("edge_tests"), error = function(x) NULL); if (is.null(e) || !NROW(e)) NULL else e[e$kind %in% "LONG", , drop = FALSE] })
  tested_here <- function(epic) { e <- tryCatch(isolate(edge_rows()), error = function(x) NULL); r <- scan_meta()$res; if (is.null(e) || is.null(r)) return(NULL); e[e$epic %in% epic & e$resolution %in% r & e$saved_at >= now_fn() - 120 * 86400, , drop = FALSE] }   # a test older than four months has to be run again
  lab <- reactiveVal(NULL); lab_note <- reactiveVal(NULL)
  observeEvent(input$lab_go, withProgress(message = "Long test: reading the prices...", value = 0.05, { ep <- toupper(trimws(input$lab_epic %||% "")); res <- input$lab_res; mins <- cc_res_minutes[[res]]; lab_note(NULL)
    x <- tryCatch({ yh <- identical(input$lab_src, "YAHOO"); f <- NULL
      if (!yh || !is.finite(tr_num0(input$lab_spread, NA))) f <- if (isTRUE(client$connected())) tryCatch(cc_market_facts(client$market(ep)), error = function(e) NULL) else NULL
      if (yh) { res <- "HOUR"; mins <- 60; b <- yahoo_fn(cc_yahoo_symbol(ep, f$name %||% ep), "730d", "60m")$bars; b <- b[stats::complete.cases(b[, c("open", "high", "low", "close")]), , drop = FALSE] }
      else { if (!isTRUE(client$connected())) stop("Connect Capital.com first, or choose Yahoo."); to <- now_fn(); from <- to - (input$lab_days %||% 730) * 86400
        setProgress(0.1, message = sprintf("Long test: reading %d days of %s candles from Capital.com (one request a week of prices)...", as.integer(input$lab_days), res)); b <- if (isTRUE(own_bars)) fetch_bars(ep, res, from, to) else cc_fetch_bars(client, ep, res, from, to, max_calls = 230) }
      if (NROW(b) < 1500) stop(sprintf("Only %d candles came back; 1500 or more are needed.", NROW(b)))
      sp <- tr_num0(input$lab_spread, NA); if (!is.finite(sp)) sp <- suppressWarnings(as.numeric((f$offer %||% NA) - (f$bid %||% NA))); if (!isTRUE(is.finite(sp) && sp > 0)) stop("The spread is not known: type it (for Brent about 0.03-0.05).")
      hz <- max(4L, as.integer(round((input$lab_hold %||% 24) * 60 / mins))); L <- cc_lab_test(b, mins, list(horizon = hz, adx_trend = input$s_adx_t, adx_range = input$s_adx_r), spread = sp, from_hm = if (isTRUE(input$lab_sess)) input$s_pl_from else NA, to_hm = if (isTRUE(input$lab_sess)) input$s_pl_to else NA,
        progress = function(v) setProgress(0.35 + 0.55 * v, message = "Long test: replaying every signal..."))
      L$epic <- ep; L$res <- res; L$source <- if (yh) "Yahoo" else "Capital.com"; L$horizon <- hz; L }, error = function(e) { lab_note(conditionMessage(e)); NULL })
    if (is.null(x)) return(); lab(x); setProgress(0.95, message = "Saving the test to BigQuery (cc_edge_tests)..."); r <- x$result
    tryCatch({ store$write("edge_tests", data.frame(test_id = paste0(cc_id("ET"), "_", r$setup), kind = "LONG", epic = x$epic, resolution = x$res, source = x$source, setup = r$setup, k_atr = r$k_atr, rr = r$rr, manage = r$manage, horizon = x$horizon, spread = x$spread, candles = x$candles,
      tested_from = x$from, tested_to = x$to, check_from = x$cut, cases = r$cases, exp_r = r$exp_r, win_pct = r$win_pct, lo_r = r$lo_r, check_n = r$check_n, check_r = r$check_r, passed = r$passed, why = r$why, detail_json = as.character(jsonlite::toJSON(x$tried, digits = 4)), stringsAsFactors = FALSE)); touch() }, error = function(e) cat("[C.C] long test not saved:", conditionMessage(e), "\n")) }))
  output$lab_msg <- renderUI({ if (!is.null(lab_note())) return(tags$div(style = "color:#b91c1c; font-weight:700;", lab_note())); x <- lab(); if (is.null(x)) return(NULL); ok <- sum(x$result$passed)
    tags$div(style = sprintf("margin:8px 0; padding:8px 12px; border-radius:8px; font-weight:700; background:%s; color:%s;", if (ok) "#dcfce7" else "#fee2e2", if (ok) "#14532d" else "#7f1d1d"),
      if (ok) sprintf("%d set-up(s) passed on %s. When one appears, B shows it as a TESTED scenario.", ok, x$epic) else sprintf("Neither set-up passed on %s. That is a result: do not trade them here. Try another market or candle size, but every extra try raises the chance of a lucky pass.", x$epic),
      tags$div(style = "font-weight:400; font-size:12.5px;", sprintf("%s candles from %s, %s to %s; spread %s taken off every trade; settings chosen before %s, checked after it.", format(x$candles, big.mark = ","), x$source, format(x$from, "%d/%m/%Y"), format(x$to, "%d/%m/%Y"), format(signif(x$spread, 3)), format(x$cut, "%d/%m/%Y")))) })
  lab_name <- function(s) { n <- names(cc_lab_setups)[match(s, cc_lab_setups)]; ifelse(is.na(n), s, n) }
  output$lab_tbl <- save_renderDT({ x <- lab(); if (is.null(x)) return(NULL); r <- x$result
    dt <- DT::datatable(data.frame(`Set-up` = lab_name(r$setup), Result = ifelse(r$passed, "PASSED", "NOT PASSED"), `Stop (ATR)` = r$k_atr, `Reward:risk` = r$rr, `At +1 R` = ifelse(nzchar(r$manage), cc_manage_label[r$manage], "-"), Trades = r$cases, `R per trade, all` = round(r$exp_r, 2), `Trades in the check` = r$check_n, `R per trade in the check` = round(r$check_r, 2), `At least, allowing for chance` = round(r$check_lo, 2), Why = r$why, check.names = FALSE), rownames = FALSE, options = list(dom = "t", scrollX = TRUE))
    DT::formatStyle(dt, "Result", fontWeight = "800", color = DT::styleEqual(c("PASSED", "NOT PASSED"), c("#166534", "#b91c1c"))) })
  output$lab_eq <- plotly::renderPlotly({ x <- lab(); if (is.null(x) || is.null(x$cases)) return(edge_empty_plot("Run the long test to see the running total of each set-up.")); p <- plotly::plot_ly(); cl <- c("#008A82", "#B45309"); u <- unique(x$cases$setup)
    for (i in seq_along(u)) { d <- x$cases[x$cases$setup == u[i], , drop = FALSE]; d <- d[order(d$time), ]; p <- plotly::add_trace(p, x = d$time, y = cumsum(d$r), type = "scatter", mode = "lines", name = lab_name(u[i]), line = list(color = cl[i], width = 2), hovertemplate = "%{x|%d/%m/%Y}: %{y:.1f} R<extra></extra>") }
    p <- edge_layout(p, "", "Running total (R, after the spread)", legend = TRUE); plotly::layout(p, shapes = list(list(type = "line", x0 = x$cut, x1 = x$cut, yref = "paper", y0 = 0, y1 = 1, line = list(color = "#64748b", dash = "dot"))), annotations = list(list(x = x$cut, y = 1, yref = "paper", text = "check starts", showarrow = FALSE, xanchor = "left", font = list(size = 11, color = "#64748b")))) })
  output$lab_grid <- save_renderDT({ x <- lab(); if (is.null(x)) return(NULL); g <- x$tried; DT::datatable(data.frame(`Set-up` = lab_name(g$setup), `Stop (ATR)` = g$k_atr, `Reward:risk` = g$rr, `At +1 R` = unname(cc_manage_label[g$manage]), Trades = g$n, `R per trade` = round(g$exp_r, 3), `Made money %` = round(g$win_pct), check.names = FALSE), rownames = FALSE, options = list(pageLength = 9, order = list(list(5, "desc")))) })
  output$lab_saved <- save_renderDT({ e <- edge_rows(); if (is.null(e) || !nrow(e)) return(NULL); e <- e[order(e$saved_at, decreasing = TRUE), , drop = FALSE]; DT::datatable(data.frame(Saved = format(e$saved_at, "%d/%m/%Y %H:%M", tz = "Europe/London"), Market = e$epic, Candles = e$resolution, `Set-up` = lab_name(e$setup), Passed = e$passed, Trades = e$cases, `R per trade` = round(e$exp_r, 2), `R in the check` = round(e$check_r, 2), Why = e$why, check.names = FALSE), rownames = FALSE, options = list(pageLength = 10, scrollX = TRUE)) })

  # ---- no-edge test ------------------------------------------------------------------------------------------------------------
  ne <- reactiveVal(NULL)
  observeEvent(input$ne_go, { s <- scan(); f <- mkt(); if (is.null(s)) { note("Load a chart in B. Analyse and place the trade first.", "warning"); return() }
    withProgress(message = "No-edge test: scanning coin copies of this chart...", value = 0, { r <- cc_noedge_test(s$ctx$b, s$ctx$minutes, list(horizon = s$ctx$horizon), suppressWarnings(as.numeric(f$offer - f$bid)), as.integer(input$ne_n %||% 20), rrr_min(), progress = function(v) setProgress(v))
      ne(r); if (!is.null(r)) tryCatch({ store$write("edge_tests", data.frame(test_id = cc_id("NE"), kind = "NO_EDGE", epic = f$epic, resolution = scan_meta()$res %||% NA, candles = s$n, false_now = r$false_now, false_before = r$false_before, passed = r$ok, cases = r$copies, stringsAsFactors = FALSE)); touch() }, error = function(e) NULL) }) })
  output$ne_out <- renderUI({ r <- ne(); if (is.null(r)) return(NULL); tags$div(tags$div(style = "display:flex; flex-wrap:wrap;", cc_rec_tile("False alarms now", sprintf("%.0f%%", r$false_now), sprintf("%d of %d copies; likely below %.0f%%", sum(r$runs$passed_now > 0), r$copies, r$hi), if (r$ok) "#166534" else "#b91c1c"),
      cc_rec_tile("Method before 1.11", sprintf("%.0f%%", r$false_before), sprintf("%d of %d copies called PROVEN", sum(r$runs$passed_before > 0), r$copies), "#b91c1c")), tags$div(style = sprintf("font-weight:700; color:%s;", if (r$ok) "#166534" else "#b91c1c"), if (r$ok) "Passed: a PROVEN label is not something this platform gives to luck." else "Too many false alarms: do not rely on PROVEN on this chart; use a longer history.")) })

  # ---- records check --------------------------------------------------------------------------------------------------------------
  ra <- reactive({ bump(); tryCatch(cc_record_audit(ig_bind(trades(), ig_cc())), error = function(e) NULL) })
  output$ra_sum <- renderUI({ r <- ra(); t <- ig_bind(trades(), ig_cc()); n <- sum(!(t$status %in% c("DUPLICATE", "REJECTED", "CANCELLED", "EXPIRED"))); tags$div(style = sprintf("font-weight:700; color:%s; margin-bottom:6px;", if (is.null(r)) "#166534" else "#b91c1c"), if (is.null(r)) sprintf("%d trades checked (Capital.com %d, IG %d): complete and consistent.", n, sum(!(t$source %in% "IG") & !(t$status %in% c("DUPLICATE", "REJECTED", "CANCELLED", "EXPIRED"))), sum(t$source %in% "IG")) else sprintf("%d problem(s) in %d of %d trades.", nrow(r), length(unique(r$Trade)), n)) })
  output$ra_tbl <- save_renderDT({ r <- ra(); if (is.null(r)) return(NULL); DT::datatable(r, rownames = FALSE, options = list(pageLength = 10, scrollX = TRUE)) })

  # ---- verdict bar --------------------------------------------------------------------------------------------------------------------
  observeEvent(input$vb_fast, withProgress(message = "Fast check: prices, patterns and rules (no Claude)...", value = 0.2, { if (is.null(mkt())) { note("Choose a market in B first.", "warning"); return() }; t0 <- Sys.time(); do_load(); if (!is.null(scan())) do_build(); cat(sprintf("[C.C] fast check in %.1f s\n", as.numeric(Sys.time() - t0, units = "secs"))) }))
  observeEvent(input$vb_use, { v <- cc_verdict(scen()); if (identical(v$state, "GO")) { id <- scen()$id[v$k]; updateRadioButtons(session, "p_pick", selected = id); do_use(quiet = TRUE, pick = id) } })
  story_told <- NULL
  output$verdict_bar <- renderUI({ sc <- scen(); f <- mkt(); at <- attr(sc, "at"); if (!is.null(sc)) invalidateLater(30000); age <- if (is.null(at)) 0 else as.numeric(difftime(now_fn(), at, units = "mins")); v <- cc_verdict(sc, age); cls <- c(GO = "go", `NO TRADE` = "no", OLD = "old", READY = "ready")[[v$state]]
    fast <- actionButton(session$ns("vb_fast"), "Fast check", icon = icon("bolt"), style = "background:#002C3C; color:#fff; font-weight:800;", title = "Prices, patterns, scenarios and every rule for the market in B, without waiting for the Claude API")
    r <- if (is.na(v$k)) NULL else sc[v$k, , drop = FALSE]; d <- attr(sc, "d") %||% 4; fails <- if (is.null(r)) character(0) else { p <- as.character(r$plan %||% ""); if (grepl("^BREAKS: ", p)) trimws(strsplit(sub(" \\| WARN.*$", "", sub("^BREAKS: ", "", p)), ";", fixed = TRUE)[[1]]) else character(0) }
    isolate({ told <- list(state = v$state, id = if (is.null(r)) "" else as.character(r$id), reasons = v$reasons, market = as.character((f$name %||% f$epic) %||% ""), evidence = if (is.null(r)) "" else as.character(r$evidence %||% "")); if (!identical(told, story_told)) { story_told <<- told; story_tell(session, "trade", told) } })   # the animated diagram follows this verdict
    chips <- if (is.null(r)) NULL else tags$div(lapply(if (!is.null(f) && is.null(hf_energy_near(f$epic, now_fn()))) setdiff(names(edge_chips), "Weekly energy report") else names(edge_chips), function(k) { bad <- any(startsWith(fails, k)); tags$span(class = paste("vchip", if (bad) "n" else "y"), title = k, if (bad) "\u2717 " else "\u2713 ", edge_chips[[k]]) }))
    tagList(tags$style(HTML(edge_css)), tags$div(class = paste("vb", cls), tags$span(class = "big", switch(v$state, GO = "GO", `NO TRADE` = "NO TRADE", OLD = "OLD PRICES", "NO VERDICT")),
      tags$div(class = "what", if (!is.null(f)) tags$b(f$name %||% f$epic, " "), if (is.null(r)) (if (is.null(f)) "Choose a market in B, then press Analyse or Fast check." else "Press Fast check for a verdict in seconds, or Analyse in B for the full reading.") else tagList(
        if (v$state != "GO") tags$span(style = "color:#64748b;", if (v$state == "NO TRADE") "closest scenario: " else ""), sprintf("%s at %s, stop %s, target %s, size %s, risk %s, reward %s (R:R %.2f)", r$id, cc_fmt_px(r$entry, d), cc_fmt_px(r$stop, d), cc_fmt_px(r$target, d), if (is.finite(r$size %||% NA)) format(r$size) else "-", cc_money(r$risk_acc, attr(sc, "ccy")), cc_money(r$reward_acc, attr(sc, "ccy")), as.numeric(r$rrr)),
        tags$div(style = "font-size:12.5px; color:#334155;", r$evidence), if (v$state == "NO TRADE" && length(v$reasons)) tags$div(style = "font-size:12.5px; color:#7f1d1d; font-weight:700;", "Because: ", paste(v$reasons, collapse = "; "), "."), if (v$state == "OLD") tags$div(style = "font-weight:700; color:#92400e;", v$title), chips)),
      tags$div(fast, if (v$state == "GO") tagList(" ", actionButton(session$ns("vb_use"), "Fill the ticket", icon = icon("arrow-down"), style = "font-weight:800;"), " ",
        tags$button(type = "button", class = "btn", style = "background:#16a34a; color:#fff; font-weight:800;", onclick = sprintf("Shiny.setInputValue('%s', Math.random()); setTimeout(function(){var c=document.getElementById('%s'); if(c && !c.checked){c.checked=true; $(c).trigger('change');} setTimeout(function(){document.getElementById('%s').click();}, 500);}, 900);", session$ns("vb_use"), session$ns("o_ok"), session$ns("o_send")), icon("check"), " Approve (DEMO)"))))) })
  outputOptions(output, "verdict_bar", suspendWhenHidden = FALSE)

  # ---- exit rules: on the long test's signals, and on the user's own closed trades (24 Dec 2026) ------------------------------------------
  output$lab_exit_msg <- renderUI({ x <- lab(); if (is.null(x) || is.null(x$exits)) return(NULL); r <- x$result
    tags$div(style = "font-size:13px; margin:6px 0;", lapply(seq_len(nrow(r)), function(q) { p <- cc_exit_pick(x$exits, r$setup[q]); if (is.null(p)) return(NULL)
      tags$p(style = "margin:3px 0;", tags$b(lab_name(r$setup[q]), ": "), p$why, if (p$manage != "none") tags$span(style = "color:#475569;", " Choose it in Setup (Trade manager) if you want it.")) })) })
  output$lab_exits <- save_renderDT({ x <- lab(); if (is.null(x) || is.null(x$exits)) return(NULL); e <- x$exits
    DT::datatable(data.frame(`Set-up` = lab_name(e$setup), `Exit rule` = unname(cc_manage_label[e$manage]), Prices = ifelse(e$part == "older", "older (settings chosen here)", "newest (checked once)"), Trades = e$n,
      `Average R` = round(e$exp_r, 2), `Win %` = round(e$win_pct), `Total R` = round(e$total_r, 1), `Worst run (R)` = round(e$worst_run, 1), `Was +1 R, ended at a loss (%)` = round(e$gave_back), check.names = FALSE),
      rownames = FALSE, options = list(dom = "t", pageLength = 50, ordering = FALSE)) })
  own_x <- reactiveVal(NULL)
  observeEvent(input$own_go, withProgress(message = "Reading the candles after each of your closed trades...", value = 0.05, {
    t <- tryCatch(trades(), error = function(e) NULL); num <- function(v) suppressWarnings(as.numeric(v))
    if (!is.null(t) && nrow(t)) t <- t[t$status %in% "CLOSED" & is.finite(num(t$entry_level)) & is.finite(num(t$stop_initial)) & !is.na(t$entry_ts), , drop = FALSE]
    if (is.null(t) || !nrow(t)) { own_x(list(note = "No closed Capital.com trade with its entry, first stop and entry time recorded.")); return() }
    t <- utils::tail(t[order(t$entry_ts), , drop = FALSE], 60); rows <- list(); miss <- 0L
    for (i in seq_len(nrow(t))) { setProgress(0.05 + 0.9 * i / nrow(t), message = sprintf("Replaying trade %d of %d...", i, nrow(t)))
      b <- tryCatch(fetch_bars(t$epic[i], "MINUTE_15", t$entry_ts[i] - 900, min(now_fn(), t$entry_ts[i] + 5 * 86400)), error = function(e) NULL)
      if (is.null(b) || NROW(b) < 3) { miss <- miss + 1L; next }
      sp <- num(t$spread_entry[i] %||% NA); if (!isTRUE(is.finite(sp))) sp <- 0; e0 <- num(t$entry_level[i]); s0 <- num(t$stop_initial[i]); d <- if (toupper(t$direction[i]) == "BUY") 1 else -1
      real <- if (is.finite(num(t$exit_level[i]))) d * (num(t$exit_level[i]) - e0) / (d * (e0 - s0)) else NA_real_
      for (m in cc_manage_rules) { p <- cc_replay_trade(b, t$entry_ts[i], e0, s0, num(t$target_level[i]), t$direction[i], m, sp)
        if (!is.null(p)) rows[[length(rows) + 1]] <- data.frame(trade_id = t$trade_id[i], entry_ts = t$entry_ts[i], epic = t$epic[i], direction = t$direction[i], manage = m, r = p$r, best = p$best, how = p$how, real_r = real, spread_known = sp > 0, stringsAsFactors = FALSE) } }
    own_x(list(rows = if (length(rows)) do.call(rbind, rows) else NULL, miss = miss)) }))
  output$own_sum <- renderUI({ x <- own_x(); if (is.null(x)) return(NULL); if (!is.null(x$note)) return(tags$div(style = "margin-top:8px; color:#b45309; font-weight:700;", x$note)); z <- x$rows
    if (is.null(z)) return(tags$div(style = "margin-top:8px; color:#b91c1c; font-weight:700;", "No candles came back for these trades (Capital.com keeps a limited history of short candles)."))
    k <- tapply(z$r, z$manage, sum); n <- length(unique(z$trade_id)); b <- names(k)[which.max(k)]; up <- z[z$manage == "none" & z$best >= 1, , drop = FALSE]
    tags$div(style = "margin-top:8px; font-size:13px; line-height:1.6;", tags$b(sprintf("%d trades replayed", n)), if (x$miss) sprintf(" (%d without candles).", x$miss) else ".",
      sprintf(" Leaving the stop: %+.1f R in total. Best here: %s, %+.1f R.", k[["none"]], cc_manage_label[[b]], k[[b]]),
      if (nrow(up)) sprintf(" %d of them went +1 R or more in your favour; %d of those ended at a loss with the stop left where it was.", nrow(up), sum(up$r <= 0)) else "",
      if (any(!z$spread_known)) tags$span(style = "color:#475569;", " The spread was not recorded for some older trades: they are replayed without it.")) })
  output$own_rules <- save_renderDT({ x <- own_x(); z <- x$rows; if (is.null(z)) return(NULL)
    s <- do.call(rbind, lapply(cc_manage_rules, function(m) { y <- z[z$manage == m, , drop = FALSE]; data.frame(`Exit rule` = cc_manage_label[[m]], Trades = nrow(y), `Total R` = round(sum(y$r), 2), `Average R` = round(mean(y$r), 2), `Win %` = round(100 * mean(y$r > 0)), check.names = FALSE) }))
    DT::datatable(s, rownames = FALSE, options = list(dom = "t", ordering = FALSE)) })
  output$own_tbl <- save_renderDT({ x <- own_x(); z <- x$rows; if (is.null(z)) return(NULL)
    w <- reshape(z[, c("trade_id", "entry_ts", "epic", "direction", "real_r", "best", "manage", "r")], idvar = c("trade_id", "entry_ts", "epic", "direction", "real_r"), timevar = "manage", v.names = c("r", "best"), direction = "wide")
    out <- data.frame(Opened = format(w$entry_ts, "%d %b %Y %H:%M", tz = "Europe/London"), Market = w$epic, Side = w$direction, `Real result (R)` = round(w$real_r, 2), `Best reached (R)` = round(w$best.none, 2), check.names = FALSE)
    for (m in cc_manage_rules) out[[cc_manage_label[[m]]]] <- round(w[[paste0("r.", m)]], 2)
    DT::datatable(out, rownames = FALSE, options = list(dom = "tip", pageLength = 15, scrollX = TRUE)) })

  # ---- trade manager --------------------------------------------------------------------------------------------------------------------
  mgr_best <- new.env(parent = emptyenv()); mgr_told <- new.env(parent = emptyenv())
  best_since <- function(id, epic, from, dir, px) { z <- mgr_best[[id]]; if (is.null(z) || difftime(now_fn(), z$at, units = "mins") > 5) { b <- if (is.na(from)) NULL else tryCatch(fetch_bars(epic, "MINUTE_15", from, now_fn()), error = function(e) NULL); b <- if (is.null(b)) NULL else b[b$time >= from, , drop = FALSE]
      z <- list(at = now_fn(), v = if (is.null(b) || !nrow(b)) px else if (dir > 0) max(b$high) else min(b$low)); }; z$v <- if (dir > 0) max(z$v, px) else min(z$v, px); assign(id, z, envir = mgr_best); z$v }
  mgr <- reactive({ l <- live(); p <- l$pos; if (is.null(p) || !NROW(p)) return(NULL)
    out <- lapply(seq_len(nrow(p)), function(i) { t <- trade_of(p$deal_id[i]); dir <- if (toupper(p$direction[i]) == "BUY") 1 else -1; px <- if (dir > 0) p$bid[i] else p$offer[i]; s0 <- if (is.null(t)) NA_real_ else suppressWarnings(as.numeric(t$stop_initial)); if (!isTRUE(is.finite(s0))) s0 <- p$stop_level[i]
      ts <- if (is.null(t) || is.na(t$entry_ts)) cc_ts(p$created_utc[i]) else t$entry_ts; hrs <- as.numeric(difftime(now_fn(), ts, units = "hours")); d <- max(2, nchar(sub("^[^.]*\\.?", "", format(p$level[i], scientific = FALSE))))
      m <- cc_manage_now(p$direction[i], p$level[i], s0, p$stop_level[i], p$profit_level[i], px, input$s_mgr %||% "be", best_since(p$deal_id[i], p$epic[i], ts, dir, px), hrs, if (is.null(t)) NA else suppressWarnings(as.numeric(t$expected_hours)), p$offer[i] - p$bid[i], d)
      c(m, list(id = p$deal_id[i], name = p$name[i], side = p$direction[i], size = p$size[i], upl = p$upl[i], ccy = p$currency[i], stop = p$stop_level[i], tgt = p$profit_level[i])) })
    out })
  observe({ m <- mgr(); for (x in m) if (identical(x$level, "act") && !identical(mgr_told[[x$id]], x$new_stop)) { assign(x$id, x$new_stop, envir = mgr_told); showNotification(paste0(x$name, ": ", x$text), type = "warning", duration = 30) } })
  output$manager_bar <- renderUI({ m <- mgr(); if (is.null(m)) return(NULL)
    tagList(lapply(m, function(x) tags$div(class = paste("mg", if (x$level == "act") "act"), tags$span(class = "r", style = sprintf("color:%s;", if (isTRUE(x$r >= 0)) "#166534" else "#b91c1c"), if (is.finite(x$r)) sprintf("%+.1f R", x$r) else "R ?"),
      tags$div(style = "flex:1 1 300px;", tags$b(sprintf("%s %s %s", x$side, format(x$size), x$name)), sprintf(" | %s | stop %s | target %s", cc_money(x$upl, x$ccy), format(x$stop), format(x$tgt)), tags$div(style = "color:#334155;", x$text)),
      if (is.finite(x$new_stop)) tags$button(type = "button", class = "btn", style = "background:#ea580c; color:#fff; font-weight:800;", onclick = sprintf("Shiny.setInputValue('%s', '%s|%s|' + Math.random());", session$ns("mgr_go"), x$id, format(x$new_stop, digits = 12)), icon("shield"), sprintf(" Move the stop to %s (DEMO)", format(x$new_stop)))))) })
  observeEvent(input$mgr_go, withProgress(message = "Moving the stop on Capital.com...", value = 0.4, { a <- strsplit(input$mgr_go, "|", fixed = TRUE)[[1]]; id <- a[1]; ns_ <- as.numeric(a[2]); p <- live()$pos; k <- match(id, p$deal_id); if (is.na(k) || !is.finite(ns_)) return()
    res <- tryCatch(client$update_position(id, ns_, p$profit_level[k]), error = function(e) list(dealStatus = "ERROR", reason = conditionMessage(e))); ok <- identical(toupper(res$dealStatus %||% ""), "ACCEPTED"); r <- trade_of(id)
    store$write("events", data.frame(event_id = cc_id("EV"), trade_id = if (is.null(r)) NA_character_ else r$trade_id, event_type = "LEVELS_CHANGED", deal_id = id, deal_status = res$dealStatus %||% NA, stop_level = ns_, target_level = p$profit_level[k], note = paste("Trade manager:", cc_manage_label[[input$s_mgr %||% "be"]]), stringsAsFactors = FALSE))
    if (ok && !is.null(r)) new_version(r, stop_level = ns_); read_live(); touch(); note(if (ok) sprintf("Stop moved to %s.", format(ns_)) else paste("Not accepted:", res$reason %||% res$dealStatus), if (ok) "message" else "error") }))
  # everything defined here is used by the rest of the desk (plan check, scenarios, trade row)
  for (n in c("rules_now", "rules_set", "test_state", "frozen_check", "tested_here", "edge_rows")) assign(n, get(n), envir = parent.env(environment()))
}
edge_empty_plot <- function(txt) plotly::layout(plotly::plot_ly(x = 0, y = 0, type = "scatter", mode = "markers", marker = list(opacity = 0), hoverinfo = "none"), xaxis = list(visible = FALSE), yaxis = list(visible = FALSE), annotations = list(list(text = txt, x = 0, y = 0, showarrow = FALSE, font = list(size = 13, color = "#64748b"))), paper_bgcolor = "#fff", plot_bgcolor = "#fff")
edge_layout <- function(p, xt, yt, legend = FALSE) plotly::config(plotly::layout(p, xaxis = list(title = xt, gridcolor = "#eef2f5"), yaxis = list(title = yt, gridcolor = "#eef2f5", zerolinecolor = "#94a3b8"), showlegend = legend, legend = list(orientation = "h", y = 1.12), margin = list(l = 60, r = 20, t = 24, b = 44), paper_bgcolor = "#fff", plot_bgcolor = "#fff", font = list(color = "#334155")), displaylogo = FALSE)
