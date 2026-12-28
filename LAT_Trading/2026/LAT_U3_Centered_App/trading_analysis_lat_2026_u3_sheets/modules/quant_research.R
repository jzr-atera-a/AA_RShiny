# modules/quant_research.R - 26 Dec 2026 (1.19.0): the Quant Research sidebar group, pages 1-3
# (FX Factors, Pairs & Spreads, Factor Lab). Pages 4-6 are in modules/quant_research2.R. Engines: R/utils_quant*.R.
# Every strategy is tested the same way (qr_eval): costs included, block bootstrap p-value, Bayesian Sharpe and the
# no-skill bar for the number of strategies tried; each page can check its own method on simulated markets first.

qr_css <- "
.qrban{background:linear-gradient(135deg,#002C3C 0%,#008A82 100%);border-radius:12px;padding:14px 20px;margin-bottom:10px;color:#fff}
.qrban h3{margin:0 0 4px;font-size:20px;font-weight:800;color:#fff}.qrban div{font-size:12.5px;opacity:.92;line-height:1.5}
.qrpanel{background:#fff;border:1px solid #dbe3ea;border-radius:10px;padding:10px 14px;margin-bottom:10px}
.qrmsg{padding:7px 10px;border-radius:8px;font-size:12.5px;margin:6px 0}.qrmsg.info{background:#eff6ff;color:#1e3a8a}.qrmsg.ok{background:#f0fdf4;color:#14532d}.qrmsg.warn{background:#fffbeb;color:#78350f}.qrmsg.err{background:#fef2f2;color:#7f1d1d}
.qrverdict{background:#f8fafc;border-left:5px solid #008A82;padding:8px 12px;border-radius:6px;font-size:13px;margin:6px 0 10px 0}
.qrnote{font-size:12px;color:#64748b;margin:4px 0 10px 0;line-height:1.5}
.qrh{font-weight:800;color:#002C3C;font-size:14px;margin:10px 0 4px 0}
.qrcard{border:1px solid #dbe3ea;border-radius:8px;margin:6px 0;background:#fff}.qrcard summary{padding:8px 12px;font-weight:700;color:#002C3C;cursor:pointer}.qrcard div.qrbody{padding:2px 14px 10px 14px;font-size:13px;line-height:1.6}
.qrtag{display:inline-block;background:#e6f4f3;color:#00756e;border-radius:9px;padding:1px 8px;font-size:11px;font-weight:700;margin-right:4px}
"
qr_banner <- function(title, sub) tagList(tags$style(HTML(qr_css)), tags$div(class = "qrban", tags$h3(title), tags$div(sub)))
qr_msg <- function(text, kind = "info") tags$div(class = paste("qrmsg", kind), text)
qr_h <- function(t, note = NULL) tagList(tags$div(class = "qrh", t), if (!is.null(note)) tags$div(class = "qrnote", note))
qr_btn <- function(id, label, icon_name = "play", col = "#008A82") actionButton(id, label, icon = icon(icon_name), style = sprintf("color:#fff;background:%s;border-color:%s;font-weight:700;margin-top:24px;", col, col))
qr_plot <- function(id, h = "360px") plotly::plotlyOutput(id, height = h)
qr_lay <- function(p, y = "", x = "", fmt = NULL, legend = TRUE, title = NULL) plotly::config(plotly::layout(p, title = if (is.null(title)) NULL else list(text = title, font = list(size = 13, color = "#002C3C")),
  xaxis = list(title = x, gridcolor = "#f1f5f9", automargin = TRUE), yaxis = list(title = y, gridcolor = "#eef2f5", zerolinecolor = "#94a3b8", tickformat = fmt, automargin = TRUE),
  showlegend = legend, legend = list(orientation = "h", y = -0.18), margin = list(t = if (is.null(title)) 10 else 40)), displaylogo = FALSE)
QR_COL <- c("#002C3C", "#008A82", "#D97706", "#2563EB", "#DB2777", "#7C3AED", "#059669", "#B91C1C", "#334155", "#0891B2")
qr_col <- function(i) QR_COL[(i - 1) %% length(QR_COL) + 1]
qr_empty <- function(t) edge_empty_plot(t)
qr_round <- function(d, k = 3) { for (n in names(d)) if (is.numeric(d[[n]])) d[[n]] <- round(d[[n]], k); d }
qr_eval_dt <- function(e) { if (is.null(e)) return(NULL); d <- e[, c("strategy", "total_pct", "ann_ret_pct", "ann_vol_pct", "sharpe", "max_dd_pct", "hit_pct", "p_value", "p_sharpe_pos", "bayes_lo", "bayes_hi", "sr_bar", "verdict")]
  names(d) <- c("Strategy", "Total %", "A year %", "Volatility %", "Sharpe", "Deepest fall %", "Hit rate %", "p-value", "P(true Sharpe > 0)", "Sharpe low (90%)", "Sharpe high (90%)", "No-skill bar", "Verdict"); qr_round(d, 3) }
qr_verdict_ui <- function(e) tags$div(class = "qrverdict", tags$b("Verdict. "), qr_verdict_text(e))
qr_cum_plot <- function(L, dates, y = "Growth of 100", log_ret = TRUE) { p <- plotly::plot_ly(); i <- 0
  for (k in names(L)) { i <- i + 1; r <- L[[k]]; r[!is.finite(r)] <- 0; v <- 100 * exp(cumsum(r)); p <- plotly::add_lines(p, x = dates, y = v, name = k, line = list(color = qr_col(i), width = if (i == 1) 2.6 else 1.6)) }
  qr_lay(p, y) }
qr_save <- function(store, row) { if (is.null(store)) return("Not saved (no store)."); ok <- tryCatch({ store$write("quant_runs", row); TRUE }, error = function(e) conditionMessage(e))
  if (isTRUE(ok)) { if (isTRUE(tryCatch(store$connected(), error = function(e) FALSE))) "Saved to BigQuery (cc_quant_runs)." else "Kept in this session; it goes to BigQuery (cc_quant_runs) when you connect." } else paste("Not saved:", ok) }
qr_src_ui <- function(ns, choices, selected, multiple = TRUE, ranges = c("5 years" = "5y", "10 years" = "10y", "All" = "max"), range = "10y", sim_note = NULL, extra = NULL)
  tags$div(class = "qrpanel", fluidRow(column(2, radioButtons(ns("src"), "Prices", c("Yahoo daily" = "yahoo", "Simulated" = "sim"), "yahoo")),
    column(5, conditionalPanel(sprintf("input['%s'] == 'yahoo'", ns("src")), selectizeInput(ns("syms"), "Markets (type any Yahoo ticker)", choices, selected, multiple = multiple, width = "100%", options = list(create = TRUE, plugins = list("remove_button")))),
      conditionalPanel(sprintf("input['%s'] == 'sim'", ns("src")), tags$div(class = "qrnote", sim_note %||% "Simulated markets: useful to see how the page works and to check the method. They are not real prices."))),
    column(2, conditionalPanel(sprintf("input['%s'] == 'yahoo'", ns("src")), selectInput(ns("range"), "History", ranges, range)), conditionalPanel(sprintf("input['%s'] == 'sim'", ns("src")), numericInput(ns("seed"), "Seed", 1, 1, 9999, 1))),
    column(3, qr_btn(ns("load"), "Load prices", "cloud-arrow-down"))), extra, uiOutput(ns("o_msg")))

# =======================================================================================================================
# Page 1. FX Factors: carry, UIP, momentum, value (PPP), combined, crash risk, market states, CFTC positioning, EM vs developed
# =======================================================================================================================
qr_fx_ui <- function(id) { ns <- NS(id); d <- QR_FX
  tagList(qr_banner("FX Factors", "The four best-documented currency strategies - carry, momentum, value and the failure of uncovered interest parity - tested on real Yahoo FX prices with costs, walk-forward choices and the same statistics as H2. Monthly rebalancing. Rates come from the table below; edit it."),
    tags$div(class = "qrpanel", fluidRow(column(2, radioButtons(ns("src"), "Prices", c("Yahoo daily" = "yahoo", "Simulated" = "sim"), "yahoo")),
      column(5, conditionalPanel(sprintf("input['%s'] == 'yahoo'", ns("src")), selectizeInput(ns("ccy"), "Currencies against the dollar", stats::setNames(d$ccy, sprintf("%s (%s)", d$ccy, d$group)), d$ccy[1:9], multiple = TRUE, width = "100%", options = list(plugins = list("remove_button")))),
        conditionalPanel(sprintf("input['%s'] == 'sim'", ns("src")), radioButtons(ns("sim_edge"), "Simulated world", c("Carry pays (spot is a random walk)" = "edge", "No edge (UIP holds)" = "none"), "edge"))),
      column(2, conditionalPanel(sprintf("input['%s'] == 'yahoo'", ns("src")), selectInput(ns("range"), "History", c("10 years" = "10y", "All (from about 2003)" = "max"), "max")), conditionalPanel(sprintf("input['%s'] == 'sim'", ns("src")), numericInput(ns("seed"), "Seed", 1, 1, 9999, 1))),
      column(3, qr_btn(ns("load"), "Load and test", "cloud-arrow-down"))),
      fluidRow(column(2, numericInput(ns("k"), "Long / short how many", 3, 1, 5, 1)), column(2, numericInput(ns("cost"), "Cost per change (bp)", 10, 0, 100, 1)), column(2, numericInput(ns("f"), "Momentum: months looked back", 3, 1, 12, 1)),
        column(2, numericInput(ns("h"), "Momentum: months held", 1, 1, 12, 1)), column(2, selectInput(ns("val"), "Value signal", c("5-year reversal (proxy)" = "reversal", "Real exchange rate (needs inflation)" = "real"))), column(2, selectInput(ns("cmb"), "Combine by", c("Equal weights" = "equal", "Inverse volatility" = "invvol", "My weights" = "custom")))),
      tags$details(class = "gd-more", tags$summary("Interest rates, inflation and your weights"), fluidRow(
        column(5, textAreaInput(ns("rates"), "Policy rates: date, currency, rate % (a level holds until the next line)", qr_rates_text(), rows = 8, width = "100%"), tags$div(class = "qrnote", QR_RATES_SOURCE)),
        column(4, textAreaInput(ns("infl"), "Yearly inflation %, for the real exchange rate: currency, %", "USD, \nEUR, \nGBP, \nJPY, ", rows = 8, width = "100%"), tags$div(class = "qrnote", "Fill in the figures you trust (an average over the period); empty lines are left out.")),
        column(3, numericInput(ns("w_carry"), "My weight: carry", 1, 0, 10, .5), numericInput(ns("w_mom"), "My weight: momentum", 1, 0, 10, .5), numericInput(ns("w_val"), "My weight: value", 1, 0, 10, .5)))),
      uiOutput(ns("o_msg"))),
    uiOutput(ns("o_verdict")), save_DTOutput(ns("o_eval")), fluidRow(column(3, actionButton(ns("save"), "Save this test", icon = icon("database"))), column(9, uiOutput(ns("o_saved")))),
    shinydashboard::tabBox(width = 12, id = ns("tabs"),
      tabPanel("Carry", qr_h("Long the high-rate currencies, short the low-rate ones", "Excess return = the currency's move against the dollar plus the rate gap earned for the month. Costs on every change."), qr_plot(ns("o_carry")), qr_h("Ranking now"), save_DTOutput(ns("o_rank"))),
      tabPanel("UIP test", qr_h("Does the high-rate currency fall by its rate gap? (Fama 1984)", "Monthly change of the dollar price of the currency on the rate gap (dollar minus foreign). UIP says the slope is 1. Below 1 (often below 0) is the forward premium puzzle - the reason carry can pay."), uiOutput(ns("o_uipk")), save_DTOutput(ns("o_uip")), qr_h("Slope over the last 36 months"), qr_plot(ns("o_uipr"))),
      tabPanel("Momentum", qr_h("Buy last months' winners, sell the losers (Menkhoff, Sarno, Schmeling & Schrimpf 2012)"), fluidRow(column(6, qr_plot(ns("o_momg"), "340px")), column(6, qr_plot(ns("o_mome"), "340px"))), uiOutput(ns("o_momk"))),
      tabPanel("Value (PPP)", qr_h("Buy the currencies that are cheap against their own past, sell the dear ones", "Proxy: minus the 5-year change. With inflation figures: minus the 5-year deviation of the real exchange rate (purchasing power parity)."), qr_plot(ns("o_val"))),
      tabPanel("Combined", qr_h("Carry, momentum and value together"), fluidRow(column(7, qr_plot(ns("o_cmb"))), column(5, qr_plot(ns("o_cor"), "360px"))), uiOutput(ns("o_cmbw"))),
      tabPanel("Carry crash risk & filters", qr_h("Carry earns slowly and loses fast (Brunnermeier, Nagel & Pedersen 2008)"), fluidRow(column(6, qr_plot(ns("o_hist"), "320px")), column(6, save_DTOutput(ns("o_reg")))), qr_h("Volatility filter and stop", "Filter: no carry in a month when FX volatility is above its 80th percentile so far. Stop: flat for a month after a monthly loss beyond the stop."), numericInput(ns("stop"), "Stop after a monthly loss of (%)", 3, 0.5, 20, 0.5), save_DTOutput(ns("o_filt")), qr_h("Worst months"), save_DTOutput(ns("o_worst"))),
      tabPanel("Momentum by market state", qr_h("Does momentum work everywhere, or only in some states?"), fluidRow(column(6, qr_h("By the dollar's 12-month trend"), save_DTOutput(ns("o_st1"))), column(6, qr_h("By FX volatility"), save_DTOutput(ns("o_st2"))))),
      tabPanel("Positioning (CFTC)", qr_h("Leveraged funds' positions in currency futures - the free stand-in for order flow (Evans & Lyons 2002)", "CFTC Traders in Financial Futures, weekly. Upload the year files (fut_fin_txt_YYYY.zip or the .txt inside) from cftc.gov, or read them from there."),
        fluidRow(column(4, fileInput(ns("cot_file"), "CFTC files", multiple = TRUE, accept = c(".zip", ".txt", ".csv"))), column(4, textInput(ns("cot_years"), "Or read these years from cftc.gov", paste(as.integer(format(Sys.Date(), "%Y")) - 4:0, collapse = ", "))), column(4, qr_btn(ns("cot_go"), "Read from CFTC", "download"))),
        uiOutput(ns("o_cotmsg")), qr_plot(ns("o_cotd"), "320px"), save_DTOutput(ns("o_cott")), tags$div(class = "qrnote", "Rank correlation between the weekly change in leveraged funds' net position (% of open interest) and the currency's move over the next 1 to 8 weeks, from the Friday the report is published. A signal that decays to zero within a week or two is of little use to a daily trader.")),
      tabPanel("EM vs developed", qr_h("Emerging-market currencies against developed ones"), qr_plot(ns("o_em")), save_DTOutput(ns("o_emt")), qr_plot(ns("o_real"), "320px"), tags$div(class = "qrnote", "Real exchange rates are drawn only for the currencies with inflation figures (and the dollar's). Emerging currencies usually earn a higher rate and fall in crises - the carry trade in one picture.")),
      tabPanel("Method check", qr_h("Does the test find carry when there is carry, and nothing when there is none?"), fluidRow(column(3, numericInput(ns("mc_n"), "Simulated worlds of each kind", 6, 2, 20, 1)), column(3, qr_btn(ns("mc_go"), "Check the method", "vial-circle-check", "#4338ca"))), uiOutput(ns("o_mck")), save_DTOutput(ns("o_mc"))),
      tabPanel("Method & sources", tags$ul(class = "qrnote", style = "font-size:13px;", tags$li("Monthly: prices at the last weekday of each month; the rate gap earned over a month is the gap at the start of it."), tags$li("Long-short portfolios: 1 unit long split over the top k, 1 unit short over the bottom k. Cost = basis points on every unit of weight changed."),
        tags$li("Momentum and value choose their settings on the first 70% only when you read 'chosen on training' - the grid shows all 15 tries and the probability of backtest overfitting (PBO)."), tags$li("Rates are end-of-December levels from the BIS (2015-2026), held until the next year-end: a change during the year shows up at the year-end. Before 2015 the 2015 level is used, so results from 2003-2014 rest on that assumption."),
        tags$li("Sources: Fama (1984) J. Monetary Economics; Lustig & Verdelhan (2007) AER; Brunnermeier, Nagel & Pedersen (2008) NBER Macro Annual; Menkhoff, Sarno, Schmeling & Schrimpf (2012) J. Finance (carry) and J. Financial Economics 106(3) (momentum); Asness, Moskowitz & Pedersen (2013) J. Finance; Evans & Lyons (2002) J. Political Economy.")))))
}
qr_fx_server <- function(id, store = NULL, fetch = hf_fetch_many, fetch_text = tr_http_text) moduleServer(id, function(input, output, session) {
  P <- reactiveVal(NULL); info <- reactiveVal(NULL); COT <- reactiveVal(NULL); saved <- reactiveVal(NULL)
  say <- function(t, k = "info") output$o_msg <- renderUI(qr_msg(t, k)); output$o_msg <- renderUI(NULL)
  rates <- reactive(qr_rates_parse(input$rates) %||% QR_RATES_YE)
  infl <- reactive({ l <- trimws(strsplit(input$infl %||% "", "\n")[[1]]); m <- regmatches(l, regexec("^([A-Za-z]{3})\\s*[,;:=]\\s*([-0-9.]+)", l)); m <- Filter(function(z) length(z) == 3, m); if (!length(m)) return(NULL); stats::setNames(as.list(as.numeric(vapply(m, `[`, "", 3))), toupper(vapply(m, `[`, "", 2))) })
  observeEvent(input$load, withProgress(message = "FX Factors...", value = 0.2, {
    if (input$src == "sim") { P(qr_sim_fx(edge = input$sim_edge == "edge", seed = input$seed)); info(list(source = "sim", markets = "simulated"))
      return(say(sprintf("Simulated world (%s), %d months, %d currencies.", if (input$sim_edge == "edge") "carry pays" else "no edge", nrow(P()$xr), ncol(P()$xr)), "ok")) }
    sy <- QR_FX$yahoo[QR_FX$ccy %in% input$ccy]; if (length(sy) < 3) return(say("Choose at least three currencies.", "warn"))
    r <- qr_load(sy, input$range, fetch, progress = function(v, s) setProgress(0.2 + 0.6 * v, detail = s))
    if (length(r$data) < 3) return(say(paste("Yahoo returned too few currencies.", paste(names(r$failed), collapse = ", ")), "err"))
    z <- tryCatch(qr_fx_monthly(r$data, rates()), error = function(e) e); if (inherits(z, "error")) return(say(conditionMessage(z), "err"))
    no_rate <- z$ccy[colSums(is.finite(z$dif)) == 0]; P(z); info(list(source = "yahoo", markets = z$ccy))
    say(sprintf("%d currencies, %d months (%s to %s).%s%s", length(z$ccy), nrow(z$xr), format(z$date[1], "%b %Y"), format(max(z$date), "%b %Y"), if (length(r$failed)) paste(" Not read:", paste(names(r$failed), collapse = ", "), ".") else "",
                if (length(no_rate)) paste0(" No rate for ", paste(no_rate, collapse = ", "), ": they take part in momentum and value only.") else ""), "ok") }))
  RES <- reactive({ p <- P(); req(p); k <- min(input$k %||% 3, floor(ncol(p$xr) / 2)); cost <- input$cost %||% 10
    car <- qr_carry(p, k, cost); grid <- qr_mom_grid(p, k = k, cost_bp = cost); mom <- qr_momentum(p, input$f %||% 3, input$h %||% 1, k, cost)
    vl <- tryCatch(qr_value(p, k, cost, input$val %||% "reversal", infl()), error = function(e) NULL)
    L <- list(Carry = car$ret, Momentum = mom$ret); if (!is.null(vl)) L$Value <- vl$ret
    cm <- qr_combine(L, input$cmb %||% "equal", c(Carry = input$w_carry, Momentum = input$w_mom, Value = input$w_val))
    list(p = p, k = k, carry = car, grid = grid, mom = mom, value = vl, comb = cm, L = c(L, Combined = list(cm$ret))) })
  EV <- reactive({ r <- RES(); qr_eval_table(r$L, 12, n_trials = c(Carry = 1, Momentum = length(r$grid$ret), Value = 2, Combined = 1)) })   # momentum: its 15 settings; value: two signals
  output$o_verdict <- renderUI({ if (is.null(P())) return(qr_msg("Choose the currencies and press Load and test (or try the simulated worlds first).")); qr_verdict_ui(EV()) })
  output$o_eval <- save_renderDT(hf_dt(qr_eval_dt(EV()), page = 10))
  observeEvent(input$save, { e <- EV(); r <- RES(); b <- qr_best_row(e); saved(qr_save(store, qr_run_row("FX Factors", "carry, momentum, value, combined", info()$source, info()$markets, r$p$date[1], max(r$p$date),
    list(k = r$k, cost_bp = input$cost, f = input$f, h = input$h, value = input$val, combine = input$cmb), e[, c("strategy", "sharpe", "p_value", "verdict")], b$best, b$sharpe, b$p, b$verdict))) })
  output$o_saved <- renderUI({ s <- saved(); if (!is.null(s)) qr_msg(s, if (grepl("^Not", s)) "warn" else "ok") })
  output$o_carry <- plotly::renderPlotly({ r <- RES(); g <- r$carry$gross; qr_cum_plot(list(`Carry after costs` = r$carry$ret, `Before costs` = g, `Dollar against all (long all)` = rowMeans(r$p$xr, na.rm = TRUE)), r$p$date) })
  output$o_rank <- save_renderDT({ r <- RES(); p <- r$p; t <- nrow(p$dif); d <- data.frame(Currency = p$ccy, Group = p$group, `Rate %` = p$I[t, ], `Dollar rate %` = p$usd[t], `Gap %` = p$dif[t, ], check.names = FALSE)
    d <- d[order(-d$`Gap %`), ]; w <- r$carry$w[t, d$Currency]; d$Position <- ifelse(w > 0, "Long", ifelse(w < 0, "Short", "-")); hf_dt(qr_round(d, 2), page = 15) })
  U <- reactive(qr_uip(P()))
  output$o_uipk <- renderUI({ u <- U(); req(u$pooled); hf_kpis(c("Pooled slope", hf_n(u$pooled[["beta"]]), "UIP says 1"), c("Standard error", hf_n(u$pooled[["se"]]), "Newey-West"), c("p-value (slope = 1)", hf_n(u$pooled[["p"]], 3), if (u$pooled[["p"]] < 0.05) "UIP rejected" else "not rejected")) })
  output$o_uip <- save_renderDT({ u <- U()$table; req(u); names(u) <- c("Currency", "Group", "Slope", "Std error", "t (slope = 1)", "p (slope = 1)", "R2", "Months"); hf_dt(qr_round(u, 3), page = 15) })
  output$o_uipr <- plotly::renderPlotly({ u <- U(); p <- plotly::plot_ly(); i <- 0; for (k in names(u$rolling)) { i <- i + 1; p <- plotly::add_lines(p, x = u$date, y = u$rolling[[k]], name = k, line = list(color = qr_col(i), width = 1.4)) }
    qr_lay(plotly::layout(p, shapes = list(list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = 1, y1 = 1, line = list(dash = "dash", color = "#16a34a")))), "Slope (UIP = 1)") })
  MG <- reactive({ r <- RES(); M <- do.call(cbind, r$grid$ret); ok <- stats::complete.cases(M); n <- sum(ok); cut <- floor(0.7 * n); sh <- function(v) if (stats::sd(v) > 0) mean(v) / stats::sd(v) * sqrt(12) else 0
    tr <- apply(M[ok, , drop = FALSE][1:cut, , drop = FALSE], 2, sh); te <- apply(M[ok, , drop = FALSE][(cut + 1):n, , drop = FALSE], 2, sh); best <- which.max(tr)
    list(M = M, ok = ok, train = tr, test = te, best = names(tr)[best], pbo = rl_pbo(M[ok, , drop = FALSE])$pbo, all = apply(M[ok, , drop = FALSE], 2, sh)) })
  output$o_momg <- plotly::renderPlotly({ g <- RES()$grid$grid; s <- MG()$all; z <- tapply(s, list(g$h, g$f), mean)
    qr_lay(plotly::plot_ly(x = paste(colnames(z), "m back"), y = paste(rownames(z), "m held"), z = z, type = "heatmap", colorscale = list(c(0, "#b91c1c"), c(.5, "#f8fafc"), c(1, "#008A82")), zmid = 0, text = round(z, 2), texttemplate = "%{text}", hovertemplate = "Sharpe %{z:.2f}<extra></extra>"), legend = FALSE, title = "Sharpe of each setting (all months)") })
  output$o_mome <- plotly::renderPlotly({ r <- RES(); m <- MG(); qr_cum_plot(list(`Your setting` = r$mom$ret, `Chosen on training` = m$M[, m$best]), r$p$date) })
  output$o_momk <- renderUI({ m <- MG(); hf_kpis(c("Best on the first 70%", m$best, sprintf("Sharpe %.2f", m$train[[m$best]])), c("Same setting, last 30%", hf_n(m$test[[m$best]]), "what you would have got"), c("PBO", hf_pct(m$pbo, 0), if (is.finite(m$pbo) && m$pbo > 0.1) "the best in-sample often fails" else "low")) })
  output$o_val <- plotly::renderPlotly({ r <- RES(); if (is.null(r$value)) return(qr_empty("The real exchange rate needs inflation figures (More settings).")); qr_cum_plot(list(Value = r$value$ret, `Before costs` = r$value$gross), r$p$date) })
  output$o_cmb <- plotly::renderPlotly({ r <- RES(); qr_cum_plot(r$L[c("Combined", setdiff(names(r$L), "Combined"))], r$p$date) })
  output$o_cor <- plotly::renderPlotly({ c <- RES()$comb$corr; req(c); qr_lay(plotly::plot_ly(x = colnames(c), y = colnames(c), z = round(c, 2), type = "heatmap", zmin = -1, zmax = 1, colorscale = list(c(0, "#b91c1c"), c(.5, "#f8fafc"), c(1, "#008A82")), text = round(c, 2), texttemplate = "%{text}"), legend = FALSE, title = "Correlation of monthly returns") })
  output$o_cmbw <- renderUI({ w <- RES()$comb$weights; do.call(hf_kpis, lapply(names(w), function(k) c(k, hf_pct(w[[k]], 0), "weight"))) })
  output$o_hist <- plotly::renderPlotly({ r <- RES()$carry$ret; r <- r[is.finite(r)]; qr_lay(plotly::plot_ly(x = 100 * r, type = "histogram", nbinsx = 40, marker = list(color = "#008A82")), "Months", "Monthly carry return %", legend = FALSE, title = sprintf("Skew %.2f, excess kurtosis %.2f", qr_skew(r), qr_kurt(r))) })
  output$o_reg <- save_renderDT({ r <- RES(); d <- qr_regime_table(r$carry$ret, qr_terciles(r$p$fx_vol)); names(d) <- c("FX volatility", "Months", "Mean %", "Volatility %", "Sharpe", "Hit %", "Worst %"); hf_dt(qr_round(d, 2)) })
  output$o_filt <- save_renderDT({ r <- RES(); p <- r$p; L <- list(Carry = r$carry$ret, `With volatility filter` = qr_carry(p, r$k, input$cost, vol_filter = TRUE)$ret, `With stop` = qr_carry(p, r$k, input$cost, stop_pct = input$stop %||% 3)$ret, `Filter and stop` = qr_carry(p, r$k, input$cost, TRUE, stop_pct = input$stop %||% 3)$ret)
    hf_dt(qr_eval_dt(qr_eval_table(L, 12)), page = 6) })
  output$o_worst <- save_renderDT({ r <- RES(); x <- data.frame(Month = format(r$p$date, "%b %Y"), `Carry %` = 100 * r$carry$ret, `FX volatility %` = 100 * r$p$fx_vol, check.names = FALSE); x <- x[is.finite(x$`Carry %`), ]; hf_dt(qr_round(utils::head(x[order(x$`Carry %`), ], 10), 2)) })
  ST <- reactive({ r <- RES(); s <- qr_states(r$p); list(a = qr_regime_table(r$mom$ret, s$dollar), b = qr_regime_table(r$mom$ret, s$vol)) })
  nms <- c("State", "Months", "Mean %", "Volatility %", "Sharpe", "Hit %", "Worst %")
  output$o_st1 <- save_renderDT({ d <- ST()$a; names(d) <- nms; hf_dt(qr_round(d, 2)) }); output$o_st2 <- save_renderDT({ d <- ST()$b; names(d) <- nms; hf_dt(qr_round(d, 2)) })
  read_cot_files <- function(paths) { txt <- unlist(lapply(paths, function(f) { if (grepl("\\.zip$", f, ignore.case = TRUE)) { d <- tempfile(); utils::unzip(f, exdir = d); g <- list.files(d, full.names = TRUE, recursive = TRUE); vapply(g, function(x) paste(readLines(x, warn = FALSE), collapse = "\n"), "") } else paste(readLines(f, warn = FALSE), collapse = "\n") }))
    do.call(rbind, lapply(txt, qr_cot_parse)) }
  cot_say <- function(t, k = "info") output$o_cotmsg <- renderUI(qr_msg(t, k)); output$o_cotmsg <- renderUI(NULL)
  observeEvent(input$cot_file, { f <- input$cot_file; z <- tryCatch(read_cot_files(f$datapath), error = function(e) e); if (inherits(z, "error")) return(cot_say(conditionMessage(z), "err")); COT(z); cot_say(sprintf("%d weekly reports for %s.", nrow(z), paste(unique(z$ccy), collapse = ", ")), "ok") })
  observeEvent(input$cot_go, withProgress(message = "Reading the CFTC files...", { y <- as.integer(strsplit(gsub("\\s", "", input$cot_years), ",")[[1]]); y <- y[is.finite(y)]; paths <- c()
    for (yy in y) { f <- tempfile(fileext = ".zip"); ok <- tryCatch({ curl::curl_download(sprintf("https://www.cftc.gov/files/dea/history/fut_fin_txt_%d.zip", yy), f, quiet = TRUE); TRUE }, error = function(e) FALSE); if (ok) paths <- c(paths, f) }
    if (!length(paths)) return(cot_say("cftc.gov could not be reached from here. Download the year files from the CFTC's historical compressed reports page and upload them.", "err"))
    z <- tryCatch(read_cot_files(paths), error = function(e) e); if (inherits(z, "error")) return(cot_say(conditionMessage(z), "err")); COT(z); cot_say(sprintf("%d weekly reports read from cftc.gov.", nrow(z)), "ok") }))
  CD <- reactive({ z <- COT(); p <- P(); req(z, p); shiny::validate(shiny::need(!is.null(p$daily), "Load Yahoo prices (positioning needs daily prices).")); qr_cot_decay(z, p$daily) })
  output$o_cotd <- plotly::renderPlotly({ d <- CD(); req(d); p <- plotly::plot_ly(x = colnames(d$ic), y = d$mean, type = "bar", name = "Average", marker = list(color = "#008A82")); qr_lay(p, "Rank correlation", "Weeks ahead", legend = FALSE, title = "Signal decay: positioning change against the move that followed") })
  output$o_cott <- save_renderDT({ d <- CD(); req(d); hf_dt(qr_round(data.frame(Currency = rownames(d$ic), d$ic, check.names = FALSE), 3)) })
  EM <- reactive(qr_em_dm(P(), infl()))
  output$o_em <- plotly::renderPlotly({ e <- EM(); L <- unlist(lapply(names(e$groups), function(g) stats::setNames(list(e$groups[[g]]$excess, e$groups[[g]]$spot), paste(g, c("(with the rate gap)", "(spot only)")))), recursive = FALSE); qr_cum_plot(L, P()$date) })
  output$o_emt <- save_renderDT({ e <- EM(); L <- unlist(lapply(names(e$groups), function(g) stats::setNames(list(e$groups[[g]]$excess, e$groups[[g]]$spot), paste(g, c("with the rate gap", "spot only")))), recursive = FALSE); hf_dt(qr_eval_dt(qr_eval_table(L, 12))) })
  output$o_real <- plotly::renderPlotly({ e <- EM(); if (is.null(e$real) || all(!is.finite(e$real))) return(qr_empty("Type inflation figures (More settings) to draw real exchange rates.")); p <- plotly::plot_ly(); i <- 0
    for (k in colnames(e$real)) if (any(is.finite(e$real[, k]))) { i <- i + 1; p <- plotly::add_lines(p, x = P()$date, y = e$real[, k], name = k, line = list(color = qr_col(i))) }; qr_lay(p, "Real exchange rate (start = 100)") })
  MC <- reactiveVal(NULL)
  observeEvent(input$mc_go, withProgress(message = "Simulated worlds...", { n <- input$mc_n %||% 6; rows <- list()
    for (kind in c("edge", "none")) for (s in seq_len(n)) { incProgress(1 / (2 * n)); p <- qr_sim_fx(edge = kind == "edge", seed = 1000 + s); e <- qr_eval(qr_carry(p, 3, 10)$ret, per_year = 12); u <- qr_uip(p)$pooled
      rows[[length(rows) + 1]] <- data.frame(World = if (kind == "edge") "Carry pays" else "No edge (UIP holds)", Seed = 1000 + s, `Carry Sharpe` = e$sharpe, `p-value` = e$p_value, Verdict = e$verdict, `UIP slope` = u[["beta"]], check.names = FALSE) }
    MC(do.call(rbind, rows)) }))
  output$o_mc <- save_renderDT({ d <- MC(); req(d); hf_dt(qr_round(d, 3), page = 12) })
  output$o_mck <- renderUI({ d <- MC(); if (is.null(d)) return(qr_msg("Press Check the method: carry should pass in most 'carry pays' worlds and in about 5% (or fewer) of the 'no edge' ones.")); a <- d[d$World == "Carry pays", ]; b <- d[d$World != "Carry pays", ]
    hf_kpis(c("Found when it pays", sprintf("%d of %d", sum(a$Verdict == "Supported"), nrow(a)), "power"), c("False passes", sprintf("%d of %d", sum(b$Verdict == "Supported"), nrow(b)), "should be about 5% or less"), c("UIP slope", sprintf("%.2f / %.2f", mean(a$`UIP slope`), mean(b$`UIP slope`)), "pays / no edge (0 and 1 expected)")) })
  reactive({ p <- P(); if (is.null(p)) return(NULL); list(page = "FX Factors", table = EV(), note = sprintf("Carry, momentum (%s months back, %s held), value and the three combined on %d currencies, monthly, %s bp costs", input$f, input$h, length(p$ccy), input$cost)) })   # for the page's diagram panel (1.20.0)
})

# =======================================================================================================================
# Page 2. Pairs & Spreads: cointegration, half-life, walk-forward trading of the gap, threshold grid and PBO
# =======================================================================================================================
QR_PAIR_SYMS <- c("Brent crude" = "BZ=F", "WTI crude" = "CL=F", "Gold" = "GC=F", "Silver" = "SI=F", "Copper" = "HG=F", "AUD/USD" = "AUDUSD=X", "NZD/USD" = "NZDUSD=X", "EUR/USD" = "EURUSD=X", "GBP/USD" = "GBPUSD=X", "S&P 500" = "^GSPC", "Nasdaq-100" = "^NDX", "Dow Jones" = "^DJI", "DAX" = "^GDAXI", "FTSE 100" = "^FTSE", "Heating oil" = "HO=F", "Gasoline" = "RB=F")
qr_pairs_ui <- function(id) { ns <- NS(id)
  tagList(qr_banner("Pairs & Spreads", "Two markets that share a long-run link (cointegration, Engle & Granger 1987) drift apart and come back. The gap is traded only when it is stretched, with the hedge ratio, mean and spread re-estimated walk-forward on the last year (Gatev, Goetzmann & Rouwenhorst 2006)."),
    qr_src_ui(ns, QR_PAIR_SYMS, c("BZ=F", "CL=F", "GC=F", "SI=F", "AUDUSD=X", "NZDUSD=X", "HO=F"), sim_note = "Simulated: six markets with a common factor; the second is tied to the first (a true pair), the others are not."),
    shinydashboard::tabBox(width = 12, id = ns("tabs"),
      tabPanel("Pair scan", qr_h("Every pair of the markets loaded, tested on the first 70% of the history", "Cointegrated at 5%: ADF statistic of the gap below -3.34 (MacKinnon). Half-life: days for half of a gap to close. Prefer pairs that are cointegrated, with a half-life of days to weeks and a reason to be linked."), save_DTOutput(ns("o_scan"))),
      tabPanel("Trade the gap", fluidRow(column(2, selectInput(ns("y"), "Market", NULL)), column(2, selectInput(ns("x"), "Against", NULL)), column(1, numericInput(ns("zin"), "Enter |z| >", 2, .5, 5, .25)), column(1, numericInput(ns("zout"), "Exit |z| <", .5, 0, 3, .25)),
        column(1, numericInput(ns("zstop"), "Stop |z| >", 4, 1, 10, .5)), column(1, numericInput(ns("train"), "Days estimated", 250, 60, 1000, 10)), column(1, numericInput(ns("step"), "Days traded", 63, 5, 250, 1)), column(2, numericInput(ns("cost"), "Cost per leg (bp)", 5, 0, 100, 1))),
        uiOutput(ns("o_pk")), uiOutput(ns("o_verdict")), save_DTOutput(ns("o_eval")), fluidRow(column(3, actionButton(ns("save"), "Save this test", icon = icon("database"))), column(9, uiOutput(ns("o_saved")))),
        qr_plot(ns("o_z"), "320px"), qr_plot(ns("o_eq"), "320px")),
      tabPanel("Thresholds & overfitting", qr_h("All entry and exit levels tried, and the chance the best one was luck (PBO)"), fluidRow(column(6, qr_plot(ns("o_grid"), "340px")), column(6, uiOutput(ns("o_gk")))), save_DTOutput(ns("o_gt"))),
      tabPanel("Method check", qr_h("Does the scan find the pair that is tied, and avoid the ones that are not?"), fluidRow(column(3, numericInput(ns("mc_n"), "Simulated panels", 8, 2, 30, 1)), column(3, qr_btn(ns("mc_go"), "Check the method", "vial-circle-check", "#4338ca"))), uiOutput(ns("o_mck")), save_DTOutput(ns("o_mc"))),
      tabPanel("Method & sources", tags$ul(class = "qrnote", style = "font-size:13px;", tags$li("Gap = log(market) - a - b x log(against); b and a by least squares on the last 'days estimated'; z = (gap - its mean) / its spread, both from the same window."), tags$li("Long the gap (buy the market, sell b of the other) below -z in; short above +z in; out inside z out, when the gap crosses its mean, or beyond the stop. Returns are per unit of gross exposure."),
        tags$li("Cointegration found on the past can break: the walk-forward test pays for every break. A pair can be cointegrated and still not pay after costs."), tags$li("Sources: Engle & Granger (1987) Econometrica; MacKinnon (2010) critical values; Gatev, Goetzmann & Rouwenhorst (2006) Review of Financial Studies; Jansen (2020) Machine Learning for Algorithmic Trading, ch. 9.")))))
}
qr_pairs_server <- function(id, store = NULL, fetch = hf_fetch_many) moduleServer(id, function(input, output, session) {
  A <- reactiveVal(NULL); info <- reactiveVal(NULL); saved <- reactiveVal(NULL); say <- function(t, k = "info") output$o_msg <- renderUI(qr_msg(t, k)); output$o_msg <- renderUI(NULL)
  observeEvent(input$load, withProgress(message = "Pairs...", value = 0.2, {
    if (input$src == "sim") { s <- qr_sim_panel(paste0("SIM", 1:6), 2500, input$seed, pairs = list(c(1, 2))); a <- qr_align(s$data); info(list(source = "sim", markets = colnames(a$m))) } else {
      r <- qr_load(input$syms, input$range, fetch, progress = function(v, s) setProgress(0.2 + 0.6 * v, detail = s)); if (length(r$data) < 2) return(say("At least two markets are needed.", "err"))
      a <- qr_align(r$data); k <- stats::complete.cases(a$m); a <- list(date = a$date[k], m = a$m[k, , drop = FALSE]); info(list(source = "yahoo", markets = colnames(a$m))) }
    A(a); ch <- colnames(a$m); updateSelectInput(session, "y", choices = ch, selected = ch[min(2, length(ch))]); updateSelectInput(session, "x", choices = ch, selected = ch[1])
    say(sprintf("%d markets, %d common days (%s to %s).", ncol(a$m), nrow(a$m), format(a$date[1]), format(max(a$date))), "ok") }))
  SC <- reactive({ a <- A(); req(a); qr_pair_scan(a) })
  output$o_scan <- save_renderDT({ d <- SC(); req(d); d <- d[order(d$adf_t), ]; names(d) <- c("Market", "Against", "Hedge ratio", "ADF statistic", "Cointegrated (5%)", "Half-life (days)", "Correlation of daily moves"); hf_dt(qr_round(d, 3), page = 15) })
  observeEvent(SC(), { d <- SC(); if (is.null(d) || !nrow(d)) return(); b <- d[which.min(d$adf_t), ]; updateSelectInput(session, "y", selected = b$y); updateSelectInput(session, "x", selected = b$x) })
  BT <- reactive({ a <- A(); req(a, input$y, input$x, input$y != input$x, input$y %in% colnames(a$m), input$x %in% colnames(a$m)); shiny::validate(shiny::need(nrow(a$m) > (input$train %||% 250) + 100, "Not enough history for the window."))
    qr_pairs_bt(a$m[, input$y], a$m[, input$x], input$train, input$step, input$zin, input$zout, input$zstop, input$cost) })
  GR <- reactive({ a <- A(); req(a, input$y != input$x); qr_pairs_grid(a$m[, input$y], a$m[, input$x], train = input$train, step = input$step, z_stop = input$zstop, cost_bp = input$cost) })
  EV <- reactive({ b <- BT(); a <- A(); bh <- c(NA, diff(log(a$m[, input$y]))); qr_eval_table(list(`Pair trade` = b$ret, `Hold the market` = bh), 252, n_trials = c(`Pair trade` = length(GR()$ret), `Hold the market` = 1)) })
  output$o_pk <- renderUI({ a <- A(); req(a, input$y != input$x); z <- qr_coint(a$m[, input$y], a$m[, input$x]); b <- BT(); hf_kpis(c("Hedge ratio (all)", hf_n(z$beta), paste("of", input$x)), c("ADF statistic", hf_n(z$adf_t), if (z$coint_5) "cointegrated (5%)" else "not cointegrated"), c("Half-life", if (is.finite(z$half_life)) sprintf("%.0f days", z$half_life) else "none", ""), c("Trades", b$trades, "walk-forward"), c("Time in a trade", hf_pct(mean(b$pos != 0), 0), "")) })
  output$o_verdict <- renderUI({ if (is.null(A())) return(qr_msg("Load the prices first.")); qr_verdict_ui(EV()) }); output$o_eval <- save_renderDT(hf_dt(qr_eval_dt(EV())))
  observeEvent(input$save, { e <- EV(); a <- A(); b <- qr_best_row(e); saved(qr_save(store, qr_run_row("Pairs & Spreads", paste(input$y, "against", input$x), info()$source, c(input$y, input$x), a$date[1], max(a$date),
    list(z_in = input$zin, z_out = input$zout, z_stop = input$zstop, train = input$train, step = input$step, cost_bp = input$cost), e[, c("strategy", "sharpe", "p_value", "verdict")], b$best, b$sharpe, b$p, b$verdict))) })
  output$o_saved <- renderUI({ s <- saved(); if (!is.null(s)) qr_msg(s, if (grepl("^Not", s)) "warn" else "ok") })
  output$o_z <- plotly::renderPlotly({ b <- BT(); d <- A()$date; p <- plotly::add_lines(plotly::plot_ly(), x = d, y = b$z, name = "z of the gap", line = list(color = "#002C3C", width = 1.2))
    p <- plotly::add_markers(p, x = d[b$pos == 1], y = b$z[b$pos == 1], name = "Long the gap", marker = list(color = "#16a34a", size = 3)); p <- plotly::add_markers(p, x = d[b$pos == -1], y = b$z[b$pos == -1], name = "Short the gap", marker = list(color = "#dc2626", size = 3))
    hl <- function(v, c) list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = v, y1 = v, line = list(dash = "dot", color = c, width = 1)); qr_lay(plotly::layout(p, shapes = list(hl(input$zin, "#dc2626"), hl(-input$zin, "#16a34a"), hl(0, "#94a3b8"))), "z") })
  output$o_eq <- plotly::renderPlotly({ b <- BT(); a <- A(); qr_cum_plot(list(`Pair trade` = b$ret, `Hold the market` = c(NA, diff(log(a$m[, input$y])))), a$date) })
  GE <- reactive({ g <- GR(); M <- do.call(cbind, g$ret); ok <- stats::complete.cases(M); sh <- apply(M[ok, , drop = FALSE], 2, function(v) if (stats::sd(v) > 0) mean(v) / stats::sd(v) * sqrt(252) else 0); list(g = g$grid, sh = sh, pbo = rl_pbo(M[ok, , drop = FALSE])$pbo) })
  output$o_grid <- plotly::renderPlotly({ x <- GE(); z <- tapply(x$sh, list(x$g$z_out, x$g$z_in), mean); qr_lay(plotly::plot_ly(x = paste("in", colnames(z)), y = paste("out", rownames(z)), z = z, type = "heatmap", zmid = 0, colorscale = list(c(0, "#b91c1c"), c(.5, "#f8fafc"), c(1, "#008A82")), text = round(z, 2), texttemplate = "%{text}"), legend = FALSE, title = "Sharpe of each setting") })
  output$o_gk <- renderUI({ x <- GE(); hf_kpis(c("Settings tried", length(x$sh), ""), c("Best Sharpe", hf_n(max(x$sh)), names(x$sh)[which.max(x$sh)]), c("PBO", hf_pct(x$pbo, 0), if (is.finite(x$pbo) && x$pbo > 0.1) "likely luck" else "low"), c("No-skill bar", hf_n(rl_sr_bar(length(x$sh), nrow(A()$m))), "best of that many with no edge")) })
  output$o_gt <- save_renderDT(hf_dt(qr_eval_dt(qr_eval_table(GR()$ret, 252)), page = 12))
  MC <- reactiveVal(NULL)
  observeEvent(input$mc_go, withProgress(message = "Simulated panels...", { n <- input$mc_n %||% 8; rows <- list()
    for (s in seq_len(n)) { incProgress(1 / n); a <- qr_align(qr_sim_panel(paste0("S", 1:4), 2000, 500 + s, pairs = list(c(1, 2)))$data); sc <- qr_pair_scan(a)
      tp <- sc[sc$y == "S1" & sc$x == "S2", ]; fp <- sc[!(sc$y == "S1" & sc$x == "S2"), ]; e1 <- qr_eval(qr_pairs_bt(a$m[, 2], a$m[, 1])$ret); e0 <- qr_eval(qr_pairs_bt(a$m[, 4], a$m[, 3])$ret)
      rows[[s]] <- data.frame(Seed = 500 + s, `Tied pair found` = tp$cointegrated_5pct, `Untied pairs flagged` = sum(fp$cointegrated_5pct), `of` = nrow(fp), `Tied pair Sharpe` = e1$sharpe, `Tied verdict` = e1$verdict, `Untied pair Sharpe` = e0$sharpe, `Untied verdict` = e0$verdict, check.names = FALSE) }
    MC(do.call(rbind, rows)) }))
  output$o_mc <- save_renderDT({ d <- MC(); req(d); hf_dt(qr_round(d, 3), page = 15) })
  output$o_mck <- renderUI({ d <- MC(); if (is.null(d)) return(qr_msg("The tied pair should be found nearly every time; untied pairs should be flagged rarely (about 5%, a little more because a common factor links them).")); hf_kpis(c("Tied pair found", sprintf("%d of %d", sum(d$`Tied pair found`), nrow(d)), ""), c("Untied pairs flagged", sprintf("%d of %d", sum(d$`Untied pairs flagged`), sum(d$of)), "false finds"), c("Untied pair passed the trade test", sprintf("%d of %d", sum(d$`Untied verdict` == "Supported"), nrow(d)), "should be rare")) })
  reactive({ if (is.null(A()) || is.null(input$y) || identical(input$y, input$x)) return(NULL); g <- tryCatch(qr_eval_table(GR()$ret, 252), error = function(e) NULL); list(page = "Pairs & Spreads", table = g, note = sprintf("%s against %s: every entry and exit level tried, walk-forward", input$y, input$x)) })
})

# =======================================================================================================================
# Page 3. Factor Lab: which inputs predict (IC), quintiles, formulaic alphas, ridge model, PCA, regimes, unusual days, bars
# =======================================================================================================================
QR_FACTOR_SYMS <- c("Brent crude" = "BZ=F", "WTI crude" = "CL=F", "Natural gas" = "NG=F", "Gold" = "GC=F", "Silver" = "SI=F", "EUR/USD" = "EURUSD=X", "GBP/USD" = "GBPUSD=X", "USD/JPY" = "JPY=X", "S&P 500" = "^GSPC", "Nasdaq-100" = "^NDX", "FTSE 100" = "^FTSE", "DAX" = "^GDAXI", "Bitcoin" = "BTC-USD")
qr_factor_ui <- function(id) { ns <- NS(id)
  tagList(qr_banner("Factor Lab", "Does each input the Morning Sheet uses - and 22 more, including time-series versions of the '101 Formulaic Alphas' - predict the next 1, 5 or 20 days? Measured by the information coefficient (rank correlation), quintiles without look-ahead, and a ridge model tested walk-forward."),
    qr_src_ui(ns, QR_FACTOR_SYMS, c("BZ=F", "GC=F", "EURUSD=X", "^GSPC"), sim_note = "Simulated: trending, mean-reverting and random-walk markets (in a random walk no factor should predict)."),
    tags$div(class = "qrpanel", fluidRow(column(3, selectInput(ns("mk"), "Market", NULL)), column(3, checkboxInput(ns("pool"), "Pool all loaded markets for the IC table", FALSE)), column(3, selectInput(ns("fac"), "Factor to look at", stats::setNames(names(QR_FACTORS), QR_FACTORS), "mom_20")), column(3, selectInput(ns("hz"), "Horizon", c("1 day" = 1, "5 days" = 5, "20 days" = 20), 5)))),
    shinydashboard::tabBox(width = 12, id = ns("tabs"),
      tabPanel("Which inputs predict", qr_h("Information coefficient (IC) of each factor", "Rank correlation between today's value and the return that followed. |IC| of 0.02-0.05 is already useful for a daily trader if it is stable; |t| above 2 (overlap-adjusted) is the usual bar, but with 22 factors one or two pass by luck."), qr_plot(ns("o_icb"), "420px"), save_DTOutput(ns("o_ic"))),
      tabPanel("One factor in depth", fluidRow(column(7, qr_h("Rolling IC (250 days)"), qr_plot(ns("o_ric"), "320px")), column(5, qr_h("Return after each quintile", "Quintile from the factor's rank against its own last 250 days (no look-ahead)."), qr_plot(ns("o_q"), "320px")))),
      tabPanel("Ridge model", qr_h("All factors in one linear model, refitted every quarter on what was known", "Ridge regression of the next day's return; the penalty is chosen on the last 20% of each training window. Position = sign of the forecast."), uiOutput(ns("o_rk")), uiOutput(ns("o_verdict")), save_DTOutput(ns("o_eval")),
        fluidRow(column(3, actionButton(ns("save"), "Save this test", icon = icon("database"))), column(9, uiOutput(ns("o_saved")))), fluidRow(column(7, qr_plot(ns("o_req"))), column(5, qr_plot(ns("o_rc"), "360px")))),
      tabPanel("Risk factors & regimes", fluidRow(column(5, qr_h("Principal components of daily moves", "How much of all the markets' moves the first components explain. A large first one: one trade wearing several names."), qr_plot(ns("o_pca"), "300px")), column(7, qr_h("Loadings"), qr_plot(ns("o_load"), "300px"))),
        qr_h("Market regimes (k-means on volatility, trend and how alike the markets move)"), qr_plot(ns("o_reg"), "320px"), save_DTOutput(ns("o_regt"))),
      tabPanel("Unusual days", qr_h("Days the factors could not be rebuilt from their usual pattern", "PCA fitted on the first 70%; a day is flagged when its rebuild error is beyond the 99th percentile of training - the base-R stand-in for an autoencoder."), qr_plot(ns("o_an"), "360px"), save_DTOutput(ns("o_ant"))),
      tabPanel("Volume & dollar bars", qr_h("Sampling by activity instead of by the clock (Lopez de Prado 2018)", "A new bar each time three average days of volume (or traded value) has passed. Returns of activity bars are usually closer to normal. Tick bars need tick data, which Yahoo and Capital.com do not give."), save_DTOutput(ns("o_bars")), qr_plot(ns("o_barp"), "300px")),
      tabPanel("Method check", qr_h("On random walks no factor should predict"), fluidRow(column(3, numericInput(ns("mc_n"), "Simulated markets", 6, 2, 20, 1)), column(3, qr_btn(ns("mc_go"), "Check the method", "vial-circle-check", "#4338ca"))), uiOutput(ns("o_mck")), save_DTOutput(ns("o_mc"))),
      tabPanel("Method & sources", tags$ul(class = "qrnote", style = "font-size:13px;", tags$li("Every factor uses only prices up to the close of the day; the return measured starts at that close."), tags$li("t-statistics divide the number of days by the horizon, because 5- and 20-day returns overlap."),
        tags$li("The alphas are Kakushadze's (2016) formulas with the cross-sectional rank() steps dropped, so they read as one market's history. They were designed for stocks; on futures, FX and indices most are noise."),
        tags$li("Sources: Grinold & Kahn, Active Portfolio Management (IC and the fundamental law); Kakushadze (2016) '101 Formulaic Alphas', Wilmott; Hoerl & Kennard (1970) ridge regression; Lopez de Prado (2018) Advances in Financial Machine Learning (information bars); Jansen (2020) ch. 4, 7, 13.")))))
}
qr_factor_server <- function(id, store = NULL, fetch = hf_fetch_many) moduleServer(id, function(input, output, session) {
  B <- reactiveVal(NULL); info <- reactiveVal(NULL); saved <- reactiveVal(NULL); say <- function(t, k = "info") output$o_msg <- renderUI(qr_msg(t, k)); output$o_msg <- renderUI(NULL)
  observeEvent(input$load, withProgress(message = "Factor Lab...", value = 0.2, {
    if (input$src == "sim") { s <- input$seed; L <- list(`SIM trend` = qr_sim_bars(2500, "trend", s), `SIM revert` = qr_sim_bars(2500, "revert", s + 1), `SIM random` = qr_sim_bars(2500, "random", s + 2), `SIM mixed` = qr_sim_bars(2500, "mixed", s + 3)); info(list(source = "sim", markets = names(L))) } else {
      r <- qr_load(input$syms, input$range, fetch, progress = function(v, s) setProgress(0.2 + 0.6 * v, detail = s)); if (!length(r$data)) return(say("Yahoo returned no prices.", "err")); L <- lapply(r$data, function(d) { d$close <- d$adj; d }); info(list(source = "yahoo", markets = names(L))) }
    L <- Filter(function(b) nrow(b) > 400, L); if (!length(L)) return(say("At least 400 days are needed.", "err")); B(L); updateSelectInput(session, "mk", choices = names(L), selected = names(L)[1])
    say(sprintf("%d markets loaded: %s.", length(L), paste(names(L), collapse = ", ")), "ok") }))
  one <- reactive({ L <- B(); req(L, input$mk %in% names(L)); L[[input$mk]] }); FF <- reactive(qr_factors(one()))
  IC <- reactive({ if (isTRUE(input$pool) && length(B()) > 1) qr_ic_pooled(B()) else qr_ic_table(FF(), one()$close) })
  output$o_icb <- plotly::renderPlotly({ d <- IC(); h <- input$hz; v <- d[[paste0("ic_", h)]]; t <- d[[paste0("t_", h)]]; o <- order(v); qr_lay(plotly::plot_ly(x = v[o], y = factor(d$label[o], levels = d$label[o]), type = "bar", orientation = "h", marker = list(color = ifelse(abs(t[o]) > 2, ifelse(v[o] > 0, "#008A82", "#b91c1c"), "#cbd5e1")), hovertemplate = "IC %{x:.3f}<extra></extra>"), "", "IC", legend = FALSE, title = sprintf("Horizon %s day(s): coloured = |t| > 2", h)) })
  output$o_ic <- save_renderDT({ d <- IC(); names(d) <- c("Factor", "What it is", "IC 1 day", "t 1 day", "IC 5 days", "t 5 days", "IC 20 days", "t 20 days"); hf_dt(qr_round(d, 3), page = 22) })
  output$o_ric <- plotly::renderPlotly({ b <- one(); f <- FF()[[input$fac]]; h <- as.integer(input$hz); r <- qr_rolling_ic(f, qr_fwd(b$close, h)); ok <- is.finite(r); qr_lay(plotly::add_lines(plotly::plot_ly(), x = b$date[ok], y = r[ok], line = list(color = "#008A82"), name = "Rolling IC"), "IC", legend = FALSE) })
  output$o_q <- plotly::renderPlotly({ b <- one(); h <- as.integer(input$hz); q <- qr_quantile_returns(FF()[[input$fac]], qr_fwd(b$close, h)); qr_lay(plotly::plot_ly(x = paste("Q", 1:5), y = 100 * q, type = "bar", marker = list(color = ifelse(q > 0, "#008A82", "#b91c1c"))), sprintf("Mean return over %d day(s) %%", h), legend = FALSE) })
  RW <- reactive(qr_ridge_wf(FF(), one()$close))
  EV <- reactive({ r <- RW(); b <- one(); qr_eval_table(list(`Ridge model` = r$ret, `Buy and hold` = ifelse(is.finite(r$pred), qr_fwd(b$close, 1), NA)), 252, n_trials = 1) })
  output$o_rk <- renderUI({ r <- RW(); hf_kpis(c("Out-of-sample R2", hf_pct(r$oos_r2, 2), "above 0 beats 'no change'"), c("Direction right", hf_pct(r$hit, 1), "of test days"), c("Penalty chosen", paste(unique(r$lambda), collapse = ", "), "lambda")) })
  output$o_verdict <- renderUI(qr_verdict_ui(EV())); output$o_eval <- save_renderDT(hf_dt(qr_eval_dt(EV())))
  observeEvent(input$save, { e <- EV(); b <- one(); x <- qr_best_row(e); saved(qr_save(store, qr_run_row("Factor Lab", paste("IC and ridge:", input$mk), info()$source, input$mk, b$date[1], max(b$date), list(horizon = input$hz, pooled = isTRUE(input$pool)),
    list(eval = e[, c("strategy", "sharpe", "p_value", "verdict")], ic = IC()[, c("factor", "ic_1", "t_1", "ic_5", "t_5")]), x$best, x$sharpe, x$p, x$verdict))) })
  output$o_saved <- renderUI({ s <- saved(); if (!is.null(s)) qr_msg(s, if (grepl("^Not", s)) "warn" else "ok") })
  output$o_req <- plotly::renderPlotly({ r <- RW(); b <- one(); qr_cum_plot(list(`Ridge model` = r$ret, `Buy and hold` = ifelse(is.finite(r$pred), qr_fwd(b$close, 1), NA)), b$date) })
  output$o_rc <- plotly::renderPlotly({ c <- RW()$coef; req(c); o <- order(c); lab <- vapply(names(c), function(k) QR_FACTORS[[k]] %||% k, ""); qr_lay(plotly::plot_ly(x = c[o], y = factor(lab[o], levels = lab[o]), type = "bar", orientation = "h", marker = list(color = ifelse(c[o] > 0, "#008A82", "#b91c1c"))), "", "Weight (standardised)", legend = FALSE, title = "Last fit") })
  AL <- reactive({ L <- B(); req(L); A <- qr_align(lapply(L, function(b) data.frame(date = b$date, adj = b$close))); k <- stats::complete.cases(A$m); list(date = A$date[k], m = A$m[k, , drop = FALSE]) })
  output$o_pca <- plotly::renderPlotly({ a <- AL(); shiny::validate(shiny::need(ncol(a$m) > 1, "Load two or more markets.")); p <- qr_pca(diff(log(a$m))); qr_lay(plotly::plot_ly(x = paste0("PC", seq_along(p$explained)), y = 100 * p$explained, type = "bar", marker = list(color = "#002C3C")), "% of all moves", legend = FALSE) })
  output$o_load <- plotly::renderPlotly({ a <- AL(); shiny::validate(shiny::need(ncol(a$m) > 1, "Load two or more markets.")); l <- qr_pca(diff(log(a$m)))$loadings[, 1:min(3, ncol(a$m)), drop = FALSE]; qr_lay(plotly::plot_ly(x = colnames(l), y = rownames(l), z = round(l, 2), type = "heatmap", zmid = 0, colorscale = list(c(0, "#b91c1c"), c(.5, "#f8fafc"), c(1, "#008A82")), text = round(l, 2), texttemplate = "%{text}"), legend = FALSE) })
  RG <- reactive({ a <- AL(); qr_regimes(a) })
  output$o_reg <- plotly::renderPlotly({ g <- RG(); a <- AL(); req(g); v <- 100 * a$m[-1, 1] / a$m[2, 1]; p <- plotly::plot_ly(); cols <- c(Calm = "#16a34a", Normal = "#94a3b8", Stressed = "#dc2626")
    for (k in names(cols)) { i <- which(g$regime == k); if (length(i)) p <- plotly::add_markers(p, x = g$date[i], y = v[i], name = k, marker = list(color = cols[[k]], size = 3)) }; qr_lay(p, paste(colnames(a$m)[1], "(start = 100)")) })
  output$o_regt <- save_renderDT({ g <- RG(); a <- AL(); req(g); R <- diff(log(a$m)); d <- do.call(rbind, lapply(stats::na.omit(unique(g$regime)), function(k) { i <- which(g$regime == k); data.frame(Regime = k, Days = length(i), `Volatility %` = 100 * mean(g$vol[i]), `Mean correlation` = mean(g$corr[i]), t(100 * 252 * colMeans(R[i, , drop = FALSE])), check.names = FALSE) }))
    names(d)[-(1:4)] <- paste(names(d)[-(1:4)], "return % a year"); hf_dt(qr_round(d, 2)) })
  AN <- reactive(qr_anomaly(FF()))
  output$o_an <- plotly::renderPlotly({ b <- one(); a <- AN(); p <- plotly::add_lines(plotly::plot_ly(), x = b$date, y = b$close, name = "Price", line = list(color = "#002C3C", width = 1.2)); p <- plotly::add_markers(p, x = b$date[a$flag], y = b$close[a$flag], name = "Unusual day", marker = list(color = "#dc2626", size = 7)); qr_lay(p, "Price") })
  output$o_ant <- save_renderDT({ b <- one(); a <- AN(); i <- which(a$flag); r <- c(NA, diff(log(b$close))); hf_dt(qr_round(data.frame(Date = b$date[i], `Rebuild error` = a$error[i], `Day's move %` = 100 * r[i], `Next 5 days %` = 100 * qr_fwd(b$close, 5)[i], check.names = FALSE), 3)) })
  output$o_bars <- save_renderDT({ b <- one(); v <- qr_info_bars(b, 3, "volume"); d <- qr_info_bars(b, 3, "dollar"); shiny::validate(shiny::need(!is.null(v), "This market has no volume from Yahoo (FX has none)."))
    x <- rbind(cbind(Bars = "Daily (time)", qr_bar_stats(b$close)), cbind(Bars = "Volume bars", qr_bar_stats(v$close)), cbind(Bars = "Dollar bars", qr_bar_stats(d$close))); names(x) <- c("Bars", "Count", "Skew", "Excess kurtosis", "Jarque-Bera", "Autocorrelation", "Autocorrelation of squares"); hf_dt(qr_round(x, 3)) })
  output$o_barp <- plotly::renderPlotly({ b <- one(); v <- qr_info_bars(b, 3, "volume"); shiny::validate(shiny::need(!is.null(v), "No volume.")); qr_lay(plotly::add_markers(plotly::add_lines(plotly::plot_ly(), x = b$date, y = b$close, name = "Daily", line = list(color = "#cbd5e1")), x = v$date, y = v$close, name = "Volume bars", marker = list(color = "#008A82", size = 4)), "Price") })
  MC <- reactiveVal(NULL)
  observeEvent(input$mc_go, withProgress(message = "Random walks...", { n <- input$mc_n %||% 6; rows <- list()
    for (s in seq_len(n)) { incProgress(1 / n); b <- qr_sim_bars(2000, "random", 700 + s); d <- qr_ic_table(qr_factors(b), b$close); rows[[s]] <- data.frame(Seed = 700 + s, Factors = nrow(d), `|t| > 2 at 1 day` = sum(abs(d$t_1) > 2, na.rm = TRUE), `|t| > 2 at 5 days` = sum(abs(d$t_5) > 2, na.rm = TRUE), `Ridge verdict` = qr_eval(qr_ridge_wf(qr_factors(b), b$close)$ret)$verdict, check.names = FALSE) }
    MC(do.call(rbind, rows)) }))
  output$o_mc <- save_renderDT({ d <- MC(); req(d); hf_dt(d) })
  output$o_mck <- renderUI({ d <- MC(); if (is.null(d)) return(qr_msg("About 5% of factors should pass |t| > 2 by luck on random walks (about 1 of 22), and the ridge model should rarely be supported.")); hf_kpis(c("Share passing at 1 day", hf_pct(sum(d$`|t| > 2 at 1 day`) / sum(d$Factors), 1), "expected about 5%"), c("Share passing at 5 days", hf_pct(sum(d$`|t| > 2 at 5 days`) / sum(d$Factors), 1), "expected about 5%"), c("Ridge supported", sprintf("%d of %d", sum(d$`Ridge verdict` == "Supported"), nrow(d)), "should be rare")) })
  reactive({ if (is.null(B())) return(NULL); e <- tryCatch(EV(), error = function(e) NULL); ic <- tryCatch(IC(), error = function(e) NULL); list(page = "Factor Lab", table = e, note = paste0("Ridge model on ", input$mk, if (!is.null(ic)) paste0("; strongest factors at 5 days: ", paste(utils::head(ic$label[order(-abs(ic$ic_5))], 4), collapse = ", ")) else "")) })
})
