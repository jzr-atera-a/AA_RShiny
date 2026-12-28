# modules/rl_lab.R - 25 Dec 2026 (1.17.0): Trading Desk H2. Reinforcement Learning.
# Agents that learn a trading policy by trial and error on past or simulated prices, tested against simple rules and
# checked for backtest overfitting: seven hypotheses, each with its statistical test and a plain verdict.
# Nothing here places a deal. Engine: R/utils_rl.R. Research basis: four papers, linked in the tab.

RL_SOURCES <- data.frame(stringsAsFactors = FALSE,
  source = c("Moody & Saffell (1998), Reinforcement Learning for Trading, NeurIPS 11",
             "Zhang, Zohren & Roberts (2019), Deep Reinforcement Learning for Trading, Oxford-Man Institute",
             "Th\u00e9ate & Ernst (2021), An Application of Deep RL to Algorithmic Trading, Expert Systems with Applications 173",
             "Gort, Liu et al. (2022), Deep RL for Cryptocurrency Trading: Practical Approach to Address Backtest Overfitting"),
  url = c("https://papers.nips.cc/paper/1998/hash/4e6cd95227cb0c280e99a195be5f6615-Abstract.html", "https://arxiv.org/abs/1911.10107",
          "https://arxiv.org/abs/2004.06627", "https://arxiv.org/abs/2209.05559"),
  found = c("Train the trading rule directly on a risk-adjusted objective (the differential Sharpe ratio) instead of forecasting prices; this was more consistent than maximising profit, and both beat forecasts tuned for accuracy. Costs make decisions path-dependent, which RL handles naturally.",
            "On 50 futures, 2011-2019, DQN had the best Sharpe (1.29) ahead of A2C (1.05) and the baselines Sign(R) 0.44, MACD 0.09 and long-only 0.06; RL stayed profitable at higher costs. Long-only still won on equity indices in a strong bull market.",
            "Over 30 stocks the TDQN agent's average Sharpe (0.40) only just beat buy & hold (0.37); results varied widely by stock and by run, training was high-variance, and at high costs the agent stopped trading.",
            "Backtest overfitting is the main risk: treat it as a hypothesis test, estimate the probability of backtest overfitting (PBO) with combinatorial cross-validation and reject agents above 10%. Walk-forward PPO was rejected (17.5%)."),
  used = c("Agent 2: Recurrent RL, position = tanh(w \u00b7 state), trained on the differential Sharpe ratio with a cost on each change of position; traded long / flat / short.",
           "State = returns over 1, 5, 20 and 60 bars scaled by volatility, MACD, RSI (+ ADX, the plan's filter); actions short / flat / long; volatility-scaled reward minus costs; baselines long-only, Sign(R), MACD; walk-forward retraining.",
           "Agent 1: Q-learning that scores every action on the same price path (the agent does not move the market), with noise and shifted starts as data augmentation; benchmarks buy & hold, sell & hold, trend following, mean reversion; several seeds averaged.",
           "H5: PBO by CSCV (8 blocks, 70 splits) over every trial; H3: the best rule must also clear the expected best Sharpe of that many tries with no skill (deflated Sharpe)."))

rl_lab_ui <- function(id) { ns <- NS(id); mk <- stats::setNames(NC_DEFAULT, vapply(NC_DEFAULT, nc_label, ""))
  tagList(
    tags$div(style = "background:#ecfdf5; border:1px solid #a7f3d0; border-radius:10px; padding:10px 14px; margin-bottom:10px;",
      tags$div(style = "font-weight:800; font-size:16px; color:#064e3b;", "H2. Reinforcement learning: agents that learn by trading, and the hypotheses they must pass"),
      tags$div(style = "font-size:12.5px; color:#334155; line-height:1.5;",
        "Supervised learning (tab H) predicts whether a trade will win; reinforcement learning learns ", tags$b("what to do"), " (short, flat or long, or which exit rule to use) from the reward its actions earn, costs included. ",
        "Two agents and an exit-rule learner are trained on past or simulated prices, traded on a later period they have never seen, and compared with simple rules. Seven hypotheses are tested; a result counts only if it passes its test. ",
        tags$b("Nothing here places a deal, and a passed test is evidence about the past, not a promise about the future."))),
    cc_rec_box(1, "Research basis: four papers and what the tab takes from each", tint = "#f8fafc",
      tags$table(class = "table table-condensed", style = "font-size:12.5px; background:#fff;", tags$thead(tags$tr(tags$th("Source"), tags$th("What it found"), tags$th("What this tab uses"))),
        tags$tbody(lapply(seq_len(nrow(RL_SOURCES)), function(i) tags$tr(tags$td(tags$a(href = RL_SOURCES$url[i], target = "_blank", RL_SOURCES$source[i])), tags$td(RL_SOURCES$found[i]), tags$td(RL_SOURCES$used[i]))))),
      cc_rec_note(tags$b("What fits this app best, given what we have: "), "a few years of daily prices or a few thousand candles per market, your exit rules and a laptop. That rules out deep networks trained for hours (they overfit small samples, as Th\u00e9ate & Ernst and Gort et al. show). ",
        "It favours (1) small agents with few inputs - tabular Q-learning and Recurrent RL with nine inputs; (2) a risk-adjusted reward with costs (Moody & Saffell, Zhang et al.); (3) RL on a decision you already make - which exit rule to use in which market state - where every choice can be replayed on the same prices; ",
        "(4) testing as the main work: walk-forward periods, several seeds, simple-rule benchmarks, doubled costs, the deflated-Sharpe bar and PBO, and (5) a simulator with a known answer, to show the method finds an edge where there is one and none in a random walk.")),
    cc_rec_box(2, "Data and settings", tint = "#f8fafc",
      fluidRow(column(4, radioButtons(ns("src"), "Prices", c("Simulated market (known answer)" = "sim", "Yahoo daily history" = "yahoo", "Capital.com candles" = "cc"), "sim")),
        column(8, conditionalPanel(sprintf("input['%s'] == 'sim'", ns("src")),
            fluidRow(column(5, selectInput(ns("sim_kind"), "Kind of market", c("Mixed: trend, mean reversion and random spells" = "mixed", "Random walk (no edge: nothing should pass)" = "random", "Trending" = "trend", "Mean-reverting" = "revert"))),
                     column(3, numericInput(ns("sim_n"), "Bars", 2500, 600, 10000, 100)), column(2, numericInput(ns("sim_seed"), "Seed", 1, 1, 9999, 1)))),
          conditionalPanel(sprintf("input['%s'] == 'yahoo'", ns("src")), fluidRow(column(6, selectInput(ns("y_code"), "Market", mk, "BRENT")), column(4, selectInput(ns("y_range"), "History", c("2 years" = "2y", "5 years" = "5y", "10 years" = "10y"), "10y")))),
          conditionalPanel(sprintf("input['%s'] == 'cc'", ns("src")), fluidRow(column(4, textInput(ns("epic"), "Epic", "OIL_BRENT")), column(4, selectInput(ns("res"), "Candles", c("HOUR", "HOUR_4", "DAY"), "HOUR_4")),
                                                                                   column(4, numericInput(ns("days"), "Days back", 300, 30, 2000, 10)))))),
      fluidRow(column(2, numericInput(ns("cost"), "Cost per change (bp of price)", 5, 0, 100, 0.5)), column(2, numericInput(ns("folds"), "Walk-forward folds", 3, 1, 6, 1)),
               column(2, numericInput(ns("seeds"), "Seeds per agent", 3, 1, 10, 1)), column(2, numericInput(ns("epochs"), "Training epochs", 20, 5, 80, 5)),
               column(4, checkboxGroupInput(ns("agents"), "Agents", c("Q-learning" = "q", "Recurrent RL (Sharpe)" = "rrl"), c("q", "rrl"), inline = TRUE))),
      fluidRow(column(3, checkboxInput(ns("scale"), "Volatility-scaled positions (Zhang et al.)", TRUE)), column(3, numericInput(ns("adx"), "Set-up: ADX at least", 25, 10, 50, 1)),
               column(3, numericInput(ns("rrr"), "Set-up: R:R", 1.5, 0.5, 5, 0.1)), column(3, numericInput(ns("stop_atr"), "Set-up: stop in ATRs", 1.5, 0.5, 5, 0.1))),
      tags$div(style = "display:flex; gap:8px; flex-wrap:wrap;",
        actionButton(ns("go"), "Train, test and check the hypotheses", icon = icon("flask"), class = "btn-primary", style = "color:#fff; background:#008A82; border-color:#00756e;"),
        actionButton(ns("check"), "Check the method on simulated markets", icon = icon("vial-circle-check"))),
      cc_rec_note("The last 30% of the bars is the test period, cut into the walk-forward folds: each fold is traded by agents trained only on the bars before it. Every run is saved to BigQuery (cc_rl_runs)."),
      uiOutput(ns("status"))),
    cc_rec_box(3, "Hypotheses: what passed and what did not", tint = "#fffbeb", uiOutput(ns("hyp"))),
    cc_rec_box(4, "Compare the algorithms on the test period", tint = "#f0fdfa",
      tabsetPanel(type = "pills",
        tabPanel("Equity", plotly::plotlyOutput(ns("eq"), height = "420px"), cc_rec_note("Cumulative return after costs. RL lines are the average of their seeds; click a name in the legend to show or hide it.")),
        tabPanel("Drawdown", plotly::plotlyOutput(ns("dd"), height = "380px"), cc_rec_note("How far each strategy was below its best point: depth and length of the losing spells.")),
        tabPanel("Risk vs return", fluidRow(column(6, plotly::plotlyOutput(ns("rr"), height = "380px")), column(6, plotly::plotlyOutput(ns("shb"), height = "380px"))),
                 cc_rec_note("Left: annual return against annual volatility, bubble size = maximum drawdown. Right: Sharpe of each strategy; the dashed line is the best Sharpe expected from this many strategies with no skill (H3's bar).")),
        tabPanel("Rolling Sharpe", fluidRow(column(3, numericInput(ns("roll_w"), "Window (bars)", 60, 20, 500, 10))), plotly::plotlyOutput(ns("roll"), height = "360px"),
                 cc_rec_note("Sharpe over a moving window: a steady line is a lasting edge; one burst then nothing is luck or a regime that ended.")),
        tabPanel("Seeds & folds", fluidRow(column(7, plotly::plotlyOutput(ns("foldmap"), height = "340px")), column(5, plotly::plotlyOutput(ns("seedbox"), height = "340px"))),
                 cc_rec_note("Left: test Sharpe of every seed in every walk-forward fold (green good, red bad). Right: each seed's Sharpe over the whole test period. A wide spread means the result depends on luck in training (Th\u00e9ate & Ernst).")),
        tabPanel("Cost sensitivity", plotly::plotlyOutput(ns("costc"), height = "360px"), cc_rec_note("The same positions re-priced at other costs per change of position. Where a line crosses zero is the cost that wipes the edge out; frequent traders fall fastest. The dotted line is the cost used.")),
        tabPanel("Statistical evidence", fluidRow(column(6, plotly::plotlyOutput(ns("boot"), height = "330px")), column(6, plotly::plotlyOutput(ns("pbo"), height = "330px"))),
                 cc_rec_note("Left: what the best agent would average per bar if it had no edge (bootstrap) against what it really earned (line); H1's p-value is the share of samples right of the line. Right: Gort et al.'s test - each sample is one of 70 splits; left of zero means the best in-sample choice landed in the worse half out of sample. PBO = the share left of zero.")),
        tabPanel("Metrics table", save_DTOutput(ns("met")), cc_rec_note("Returns are per unit of position (volatility-scaled when ticked), after the cost on every change of position.")))),
        tabPanel("Bayesian Sharpe", plotly::plotlyOutput(ns("bayes"), height = "380px"), save_DTOutput(ns("bayes_t")), cc_rec_note("Probability that each strategy's true Sharpe is above zero, starting from a sceptical prior (most strategies have none: mean 0, sd 1) and the Sharpe's own sampling error (Lo 2002). Bars show the 90% range of believable Sharpes. 26 Dec 2026 (1.19.0).")),
        tabPanel("You vs the agents", uiOutput(ns("you_k")), plotly::plotlyOutput(ns("you_p"), height = "340px"), cc_rec_note("Your closed trades in this market (matched on the market name) during the test period, in R per trade, against the agents' returns on the same days. Different units, so compare the hit rate, the Bayesian probability and the shape, not the size. Without your trades in this market, all your closed trades are used.")),
    cc_rec_box(5, "The policies: what each algorithm does, and how they differ", tint = "#f8fafc",
      tabsetPanel(type = "pills",
        tabPanel("Policy on the chart", fluidRow(column(5, uiOutput(ns("pol_pick_ui")))), plotly::plotlyOutput(ns("polc"), height = "460px"),
                 cc_rec_note("Price in the test period, drawn green while the strategy is long, red while short and grey while flat; below, the size of its position. On a simulated market the true regime runs along the top (blue trend, purple mean reversion, grey random), so you can see whether the agent was long in up-trends and stood aside in random spells.")),
        tabPanel("Q-learning policy map", plotly::plotlyOutput(ns("qmap"), height = "420px"), save_DTOutput(ns("qpol")),
                 cc_rec_note("The Q-learning agent's action in each of the 54 market states (last fold, seed 1): rows trend and ADX, columns volatility and RSI. Grey = a state it never met in training. The table gives the values behind each choice when flat.")),
        tabPanel("Recurrent RL weights", plotly::plotlyOutput(ns("w"), height = "340px"), cc_rec_note("How much each input pushes the position towards long (+) or short (-) (last fold, seed 1). A large weight on the previous position = the agent holds trades and saves costs.")),
        tabPanel("Exit rule map", plotly::plotlyOutput(ns("bmap"), height = "340px"), save_DTOutput(ns("band")),
                 cc_rec_note("For the plan's trend set-up: average R of each exit rule in each market state in the training period (green good, red bad); \u2605 marks the rule the learner picked. States with fewer than 5 set-ups use the best overall rule.")),
        tabPanel("How alike the policies are", plotly::plotlyOutput(ns("agree"), height = "460px"),
                 cc_rec_note("Share of test bars on which two strategies held the same direction. An RL agent at 90%+ with a simple rule has only re-learned that rule; a low figure means it learned something different - which still has to pass the tests.")),
        tabPanel("Learning curves", plotly::plotlyOutput(ns("curves"), height = "320px"), cc_rec_note("Reward earned on the training bars in each epoch. A curve that keeps rising while the test result is poor is the sign of overfitting.")))),
    cc_rec_box(6, "Method check on simulated markets", tint = "#f8fafc", uiOutput(ns("check_out"))),
    cc_rec_box(7, "Automated analysis: the same experiment over many markets, with findings written from the numbers", tint = "#eef2ff",
      fluidRow(column(3, radioButtons(ns("b_src"), "Markets", c("Yahoo daily history" = "yahoo", "Simulated markets (several seeds)" = "sim"), "yahoo")),
        column(9, conditionalPanel(sprintf("input['%s'] == 'yahoo'", ns("b_src")), fluidRow(column(8, selectizeInput(ns("b_codes"), "Markets", stats::setNames(NC_DEFAULT, vapply(NC_DEFAULT, nc_label, "")), NC_DEFAULT, multiple = TRUE, width = "100%", options = list(plugins = list("remove_button")))),
                                                                                    column(4, selectInput(ns("b_range"), "History", c("5 years" = "5y", "10 years" = "10y"), "10y")))),
          conditionalPanel(sprintf("input['%s'] == 'sim'", ns("b_src")), fluidRow(column(8, checkboxGroupInput(ns("b_kinds"), "Kinds", c("Random walk" = "random", "Trending" = "trend", "Mean-reverting" = "revert", "Mixed" = "mixed"), c("random", "trend", "revert", "mixed"), inline = TRUE)),
                                                                                  column(4, numericInput(ns("b_reps"), "Seeds per kind", 3, 1, 10, 1)))))),
      actionButton(ns("b_go"), "Run the automated analysis", icon = icon("robot"), class = "btn-primary", style = "color:#fff; background:#4338ca; border-color:#3730a3;"),
      cc_rec_note("Uses the settings of box 2 (cost, folds, seeds, epochs, agents). About 3-4 seconds per market; every market's run is saved to BigQuery (cc_rl_runs)."),
      uiOutput(ns("b_find")), plotly::plotlyOutput(ns("b_heat"), height = "auto"), plotly::plotlyOutput(ns("b_bar"), height = "380px"), save_DTOutput(ns("b_tbl"))),
    cc_rec_box(8, "Saved runs", tint = "#f8fafc", save_DTOutput(ns("runs"))))

}

rl_lab_server <- function(id, client = NULL, store = NULL, fetch_bars = NULL, yahoo = function(s, rg) tr_yahoo_fetch(s, rg, "1d")$bars, closed = function() NULL) moduleServer(id, function(input, output, session) {
  run <- reactiveVal(NULL); meta <- reactiveVal(NULL)
  if (is.null(fetch_bars)) fetch_bars <- function(epic, res, from, to) cc_fetch_bars(client, epic, res, from, to)
  say <- function(msg, kind = "info") output$status <- renderUI(tags$div(style = sprintf("margin-top:8px; padding:7px 10px; border-radius:8px; font-size:12.5px; background:%s; color:%s;",
    c(info = "#eff6ff", ok = "#f0fdf4", warn = "#fffbeb", err = "#fef2f2")[[kind]], c(info = "#1e3a8a", ok = "#14532d", warn = "#78350f", err = "#7f1d1d")[[kind]]), msg))
  get_bars <- function() switch(input$src,
    sim = list(b = rl_simulate(input$sim_n, input$sim_kind, seed = input$sim_seed), market = paste("Simulated:", input$sim_kind), res = "DAY", per_year = 252),
    yahoo = { s <- nc_yahoo(input$y_code); b <- tryCatch(yahoo(s, input$y_range), error = function(e) stop("Yahoo did not return prices for ", s, ": ", conditionMessage(e), call. = FALSE))
      list(b = b, market = nc_label(input$y_code), res = "DAY", per_year = 252) },
    cc = { e <- toupper(trimws(input$epic)); to <- Sys.time(); b <- fetch_bars(e, input$res, to - input$days * 86400, to); mins <- cc_res_minutes[[input$res]]
      list(b = b, market = e, res = input$res, per_year = if (mins >= 1440) 252 else 252 * 1440 / mins) })
  observeEvent(input$go, { if (!length(input$agents)) return(say("Tick at least one agent.", "warn"))
    withProgress(message = "Reinforcement learning...", value = 0.05, {
      d <- tryCatch(get_bars(), error = function(e) e); if (inherits(d, "error")) return(say(conditionMessage(d), "err"))
      if (is.null(d$b) || NROW(d$b) < 400) return(say(sprintf("%d bars: at least 400 are needed.", NROW(d$b)), "err"))
      k <- 0; tot <- length(input$agents) * input$seeds * input$folds
      r <- tryCatch(rl_run(d$b, input$cost, input$folds, input$seeds, input$epochs, input$agents, isTRUE(input$scale), d$per_year, input$adx, input$rrr, input$stop_atr,
                           progress = function(v, m) { k <<- k + 1; setProgress(0.05 + 0.85 * min(1, k / tot), detail = m) }), error = function(e) e)
      if (inherits(r, "error")) return(say(conditionMessage(r), "err"))
      run(r); meta(d[c("market", "res")]); sv <- tryCatch({ store$write("rl_runs", rl_run_row(r, cc_id("RL"), input$src, d$market, d$res)); TRUE }, error = function(e) FALSE)
      n_ok <- sum(r$hyp$verdict == "Supported")
      say(sprintf("%s: %d bars, test period from %s (%d bars, %d folds, %d seeds), trained and tested in %.1f s. %d of %d hypotheses supported.%s", d$market, r$n, format(r$test_from, "%d %b %Y"),
                  r$test_n, r$folds, r$seeds, r$secs, n_ok, nrow(r$hyp), if (sv) " Saved to BigQuery (cc_rl_runs)." else " Not saved (BigQuery not connected)."), if (n_ok) "ok" else "warn") }) })
  output$hyp <- renderUI({ r <- run(); if (is.null(r)) return(tags$div(class = "hubd-note", "Press Train, test and check the hypotheses."))
    h <- r$hyp; col <- c(Supported = "#dcfce7", `Not supported` = "#fee2e2", `Not enough data` = "#e2e8f0")
    tagList(tags$table(class = "table table-condensed", style = "font-size:12.5px; background:#fff;",
      tags$thead(tags$tr(tags$th(""), tags$th("Hypothesis"), tags$th("Test"), tags$th("Result"), tags$th("p-value"), tags$th("Verdict"))),
      tags$tbody(lapply(seq_len(nrow(h)), function(i) tags$tr(tags$td(tags$b(h$id[i])), tags$td(h$hypothesis[i]), tags$td(h$test[i]), tags$td(h$result[i]),
        tags$td(if (is.finite(h$p_value[i])) sprintf("%.3f", h$p_value[i]) else "-"), tags$td(tags$span(style = sprintf("background:%s; padding:2px 8px; border-radius:9px; font-weight:700;", col[[h$verdict[i]]]), h$verdict[i])))))),
      cc_rec_note(tags$b("How to read it. "), "p-value = how often a result this good would appear by luck if the true edge were zero (bootstrap of 20-bar blocks, which keeps trends and volatility clusters); below 0.05 counts as supported. ",
        "H3 also needs the agent's Sharpe to clear the best Sharpe you would expect from that many strategies with no skill. H5 is Gort et al.'s test: above 10% PBO the best in-sample choice usually fails out of sample. ",
        if (sum(h$verdict == "Supported") == 0) tags$b("Nothing passed: on these prices the agents found no edge that survives costs and testing. That is the most common honest result, and a reason not to trade them.") else "")) })
  output$eq <- plotly::renderPlotly({ r <- run(); req(r); e <- r$equity; p <- plotly::plot_ly(); nm <- setdiff(names(e), "time")
    for (k in nm) { rl <- grepl("^RL:", k); p <- plotly::add_lines(p, x = e$time, y = e[[k]], name = k, line = list(width = if (rl) 3 else 1.3, dash = if (rl) "solid" else "dot"), visible = if (rl || k %in% c("Buy & hold", r$best_base, "Plan rule: ADX>=25 with the trend")) TRUE else "legendonly") }
    plotly::layout(p, title = list(text = sprintf("Test period from %s: cumulative return %%", format(r$test_from, "%d %b %Y")), font = list(size = 14, color = "#002C3C")), yaxis = list(title = "%"), xaxis = list(title = ""),
                   legend = list(orientation = "h", y = -0.15), margin = list(t = 45)) })
  output$met <- save_renderDT({ r <- run(); req(r); m <- r$metrics; m[, -(1:2)] <- lapply(m[, -(1:2)], function(v) round(v, 2))
    names(m) <- c("Strategy", "Kind", "Total %", "Annual return %", "Annual vol %", "Sharpe", "Sortino", "Max drawdown %", "Hit rate %", "Trades", "Time in market %"); m })
  output$curves <- plotly::renderPlotly({ r <- run(); req(r); p <- plotly::plot_ly(); for (k in names(r$curves)) p <- plotly::add_lines(p, y = r$curves[[k]], x = seq_along(r$curves[[k]]), name = k)
    plotly::layout(p, xaxis = list(title = "Epoch"), yaxis = list(title = "Training reward"), margin = list(t = 20)) })
  output$qpol <- save_renderDT({ r <- run(); req(r); m <- r$models[["q#1"]]; shiny::validate(shiny::need(!is.null(m), "Q-learning was not run.")); x <- rl_q_policy(m); names(x) <- c("Market state", "Value: short", "Value: flat", "Value: long", "Action"); x })
  output$w <- plotly::renderPlotly({ r <- run(); req(r); m <- r$models[["rrl#1"]]; shiny::validate(shiny::need(!is.null(m), "Recurrent RL was not run."))
    lab <- c("bias", "return 1 bar", "return 5 bars", "return 20 bars", "return 60 bars", "MACD", "RSI", "ADX", "DI+ - DI-", "volatility regime", "previous position")
    plotly::plot_ly(x = m$w, y = factor(lab, levels = rev(lab)), type = "bar", orientation = "h", marker = list(color = ifelse(m$w > 0, "#16a34a", "#dc2626"))) |>
      plotly::layout(xaxis = list(title = "Weight"), yaxis = list(title = ""), margin = list(l = 130, t = 10)) })
  output$band <- save_renderDT({ r <- run(); req(r); b <- r$bandit; shiny::validate(shiny::need(!is.null(b), sprintf("Only %d trend set-ups: at least 20 (10 in training, 5 in the test period) are needed.", r$signals)))
    a <- round(b$avg, 2); d <- data.frame(`Market state` = rownames(a), `Set-ups in training` = b$n, a, `Rule picked` = unname(cc_manage_label[b$policy] %||% b$policy), check.names = FALSE)
    names(d)[3:(2 + ncol(a))] <- paste("Avg R:", colnames(a)); rownames(d) <- NULL; d })
  # ---- 1.18.0: comparison views ----------------------------------------------------------------------------------------
  pal <- function(k) if (grepl("Q-learning", k)) "#2563eb" else if (grepl("Recurrent", k)) "#ea580c" else NULL
  shown <- function(r, k) grepl("^RL:", k) || k %in% c("Buy & hold", r$best_base, "Plan rule: ADX>=25 with the trend")
  zero_line <- list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = 0, y1 = 0, line = list(color = "#334155"))
  output$dd <- plotly::renderPlotly({ r <- run(); req(r); p <- plotly::plot_ly()
    for (k in names(r$ret_test)) p <- plotly::add_lines(p, x = r$time, y = rl_drawdown(r$ret_test[[k]]), name = k, line = list(width = if (grepl("^RL:", k)) 2.5 else 1.2, color = pal(k), dash = if (grepl("^RL:", k)) "solid" else "dot"), visible = if (shown(r, k)) TRUE else "legendonly")
    plotly::layout(p, yaxis = list(title = "Below the best point, %"), xaxis = list(title = ""), legend = list(orientation = "h", y = -0.15), margin = list(t = 10)) })
  output$rr <- plotly::renderPlotly({ r <- run(); req(r); m <- r$metrics
    plotly::plot_ly(m, x = ~ann_vol_pct, y = ~ann_ret_pct, text = ~strategy, type = "scatter", mode = "markers+text", textposition = "top center", color = ~kind, colors = c("#94a3b8", "#008A82"),
                    marker = list(size = pmax(8, pmin(40, m$max_dd_pct)), opacity = 0.75, line = list(color = "#fff", width = 1)), textfont = list(size = 10), hovertemplate = "%{text}<br>return %{y:.1f}%, vol %{x:.1f}%<extra></extra>") |>
      plotly::layout(xaxis = list(title = "Annual volatility %"), yaxis = list(title = "Annual return %", zeroline = TRUE), legend = list(orientation = "h", y = -0.2), margin = list(t = 10)) })
  output$shb <- plotly::renderPlotly({ r <- run(); req(r); m <- r$metrics[order(r$metrics$sharpe), ]
    plotly::plot_ly(x = m$sharpe, y = factor(m$strategy, levels = m$strategy), type = "bar", orientation = "h", marker = list(color = ifelse(m$kind == "RL agent", "#008A82", "#cbd5e1")), hovertemplate = "%{y}: %{x:.2f}<extra></extra>") |>
      plotly::layout(xaxis = list(title = "Sharpe (test)"), yaxis = list(title = ""), margin = list(l = 200, t = 24),
                     shapes = list(list(type = "line", x0 = r$bar, x1 = r$bar, yref = "paper", y0 = 0, y1 = 1, line = list(dash = "dash", color = "#b91c1c")), list(type = "line", x0 = 0, x1 = 0, yref = "paper", y0 = 0, y1 = 1, line = list(color = "#334155"))),
                     annotations = list(list(x = r$bar, y = 1.06, yref = "paper", text = sprintf("no-skill bar %.2f", r$bar), showarrow = FALSE, font = list(size = 11, color = "#b91c1c")))) })
  output$roll <- plotly::renderPlotly({ r <- run(); req(r); w <- max(20, input$roll_w %||% 60); p <- plotly::plot_ly()
    for (k in names(r$ret_test)) if (shown(r, k)) p <- plotly::add_lines(p, x = r$time, y = rl_rolling_sharpe(r$ret_test[[k]], w, r$per_year), name = k, line = list(width = if (grepl("^RL:", k)) 2.5 else 1.2, color = pal(k)))
    plotly::layout(p, yaxis = list(title = sprintf("Sharpe over %d bars", w)), xaxis = list(title = ""), legend = list(orientation = "h", y = -0.15), margin = list(t = 10), shapes = list(zero_line)) })
  output$foldmap <- plotly::renderPlotly({ r <- run(); req(r); f <- rl_fold_table(r); f$row <- sprintf("%s seed %d", sub("RL: ", "", f$agent), f$seed); f$col <- sprintf("Fold %d (from %s)", f$fold, f$from)
    z <- tapply(f$sharpe, list(f$row, f$col), mean); lim <- max(1, max(abs(z), na.rm = TRUE))
    plotly::plot_ly(x = colnames(z), y = rownames(z), z = z, type = "heatmap", colorscale = list(c(0, "#b91c1c"), c(0.5, "#f8fafc"), c(1, "#15803d")), zmin = -lim, zmax = lim,
                    text = round(z, 2), texttemplate = "%{text}", hovertemplate = "%{y}, %{x}: Sharpe %{z:.2f}<extra></extra>") |> plotly::layout(margin = list(l = 160, t = 10), xaxis = list(title = ""), yaxis = list(title = "")) })
  output$seedbox <- plotly::renderPlotly({ r <- run(); req(r); v <- vapply(names(r$seed_ret), function(k) { x <- r$seed_ret[[k]]; if (stats::sd(x) > 0) mean(x) / stats::sd(x) * sqrt(r$per_year) else 0 }, 0)
    ag <- unname(c(q = "Q-learning", rrl = "Recurrent RL")[sub("#.*", "", names(v))])
    plotly::plot_ly(x = ag, y = unname(v), type = "box", boxpoints = "all", jitter = 0.4, pointpos = 0, marker = list(size = 9, color = "#008A82"), line = list(color = "#334155"), fillcolor = "rgba(0,138,130,0.08)", text = names(v), hovertemplate = "%{text}: %{y:.2f}<extra></extra>") |>
      plotly::layout(yaxis = list(title = "Test Sharpe per seed", zeroline = TRUE), xaxis = list(title = ""), margin = list(t = 10), showlegend = FALSE) })
  output$costc <- plotly::renderPlotly({ r <- run(); req(r); d <- rl_cost_curve(r); p <- plotly::plot_ly()
    for (k in unique(d$strategy)) { x <- d[d$strategy == k, ]; p <- plotly::add_lines(p, x = x$cost_bp, y = x$sharpe, name = k, line = list(width = if (grepl("^RL:", k)) 3 else 1.2, color = pal(k)), visible = if (shown(r, k)) TRUE else "legendonly") }
    plotly::layout(p, xaxis = list(title = "Cost per change of position (bp of price)"), yaxis = list(title = "Sharpe (test)"), legend = list(orientation = "h", y = -0.2), margin = list(t = 10),
                   shapes = list(zero_line, list(type = "line", x0 = r$cost_bp, x1 = r$cost_bp, yref = "paper", y0 = 0, y1 = 1, line = list(dash = "dot", color = "#64748b")))) })
  output$boot <- plotly::renderPlotly({ r <- run(); req(r); shiny::validate(shiny::need(length(r$boot_h1) > 10, "Too few test bars for the bootstrap."))
    plotly::plot_ly(x = 1e4 * r$boot_h1, type = "histogram", nbinsx = 40, marker = list(color = "#cbd5e1", line = list(color = "#fff", width = 0.5))) |>
      plotly::layout(xaxis = list(title = sprintf("Average return per bar, bp (%s)", r$best)), yaxis = list(title = "Bootstrap samples (no edge)"), margin = list(t = 24), showlegend = FALSE,
                     shapes = list(list(type = "line", x0 = 1e4 * r$obs_h1, x1 = 1e4 * r$obs_h1, yref = "paper", y0 = 0, y1 = 1, line = list(color = "#008A82", width = 3))),
                     annotations = list(list(x = 1e4 * r$obs_h1, y = 1.06, yref = "paper", text = sprintf("earned %.2f bp, p = %.3f", 1e4 * r$obs_h1, r$hyp$p_value[1]), showarrow = FALSE, font = list(color = "#008A82")))) })
  output$pbo <- plotly::renderPlotly({ r <- run(); req(r); lg <- r$pbo$logits; shiny::validate(shiny::need(length(lg) > 0, "Not enough data for PBO."))
    plotly::plot_ly(x = lg, type = "histogram", nbinsx = 25, marker = list(color = "#a5b4fc", line = list(color = "#fff", width = 0.5))) |>
      plotly::layout(xaxis = list(title = "Logit of the out-of-sample rank of the best in-sample trial"), yaxis = list(title = "Splits"), margin = list(t = 24),
                     shapes = list(list(type = "line", x0 = 0, x1 = 0, yref = "paper", y0 = 0, y1 = 1, line = list(color = "#b91c1c", width = 2))),
                     annotations = list(list(x = 0, y = 1.06, yref = "paper", text = sprintf("PBO %.0f%% (left of the line)", 100 * r$pbo$pbo), showarrow = FALSE, font = list(color = "#b91c1c")))) })
  output$pol_pick_ui <- renderUI({ r <- run(); req(r); selectInput(session$ns("pol_pick"), "Strategy", c(names(r$P_full), names(r$base)), names(r$P_full)[1]) })
  output$polc <- plotly::renderPlotly({ r <- run(); req(r, input$pol_pick); k <- input$pol_pick; L <- c(r$P_full, r$base); req(k %in% names(L)); ps <- as.numeric(L[[k]][r$idx_test]); tm <- r$time; cl <- r$close; n <- length(ps)
    s_ <- sign(round(ps, 2)); seg <- function(v) { keep <- s_ == v | c(FALSE, s_[-n] == v); ifelse(keep, cl, NA) }   # price coloured by the position held
    p1 <- plotly::plot_ly(x = tm, y = seg(0), type = "scatter", mode = "lines", line = list(color = "#94a3b8", width = 1.3), name = "flat", connectgaps = FALSE) |>
      plotly::add_lines(y = seg(1), line = list(color = "#16a34a", width = 2), name = "long") |> plotly::add_lines(y = seg(-1), line = list(color = "#dc2626", width = 2), name = "short")
    if (!is.null(r$market_regime)) { top <- max(cl) + 0.04 * diff(range(cl)); colr <- c(trend = "#2563eb", revert = "#a855f7", random = "#cbd5e1"); nmr <- c(trend = "true regime: trend", revert = "true regime: mean reversion", random = "true regime: random")
      for (g in names(colr)) { w <- r$market_regime == g; if (any(w)) p1 <- plotly::add_markers(p1, x = tm[w], y = rep(top, sum(w)), marker = list(symbol = "square", size = 5, color = colr[[g]]), name = nmr[[g]]) } }
    p2 <- plotly::plot_ly(x = tm, y = pmax(ps, 0), type = "scatter", mode = "lines", line = list(shape = "hv", color = "#16a34a", width = 1), fill = "tozeroy", fillcolor = "rgba(22,163,74,0.35)", name = "long size", showlegend = FALSE) |>
      plotly::add_lines(y = pmin(ps, 0), line = list(shape = "hv", color = "#dc2626", width = 1), fill = "tozeroy", fillcolor = "rgba(220,38,38,0.35)", name = "short size", showlegend = FALSE)
    plotly::subplot(p1, p2, nrows = 2, heights = c(0.72, 0.28), shareX = TRUE, titleY = TRUE) |>
      plotly::layout(yaxis = list(title = "Price"), yaxis2 = list(title = "Position", range = c(-1.1, 1.1)), legend = list(orientation = "h", y = 1.02, yanchor = "bottom", x = 0), margin = list(t = 80),
                     title = list(text = sprintf("%s: long %.0f%%, short %.0f%%, flat %.0f%% of the test bars", k, 100 * mean(s_ > 0), 100 * mean(s_ < 0), 100 * mean(s_ == 0)), font = list(size = 13, color = "#002C3C"), x = 0.01, y = 0.985, yref = "container")) })
  output$qmap <- plotly::renderPlotly({ r <- run(); req(r); m <- r$models[["q#1"]]; shiny::validate(shiny::need(!is.null(m), "Q-learning was not run.")); G <- rl_q_grid(m)
    txt <- matrix(ifelse(is.na(G), "never seen", c("SHORT", "FLAT", "LONG")[G + 2]), nrow(G))
    plotly::plot_ly(x = colnames(G), y = rownames(G), z = G, type = "heatmap", zmin = -1, zmax = 1, colorscale = list(c(0, "#dc2626"), c(0.5, "#e2e8f0"), c(1, "#16a34a")), showscale = FALSE,
                    text = txt, texttemplate = "%{text}", hovertemplate = "%{y} / %{x}: %{text}<extra></extra>") |>
      plotly::layout(xaxis = list(title = "Volatility | RSI"), yaxis = list(title = "Trend | ADX", autorange = "reversed"), margin = list(l = 140, t = 10), plot_bgcolor = "#cbd5e1") })
  output$bmap <- plotly::renderPlotly({ r <- run(); req(r); b <- r$bandit; shiny::validate(shiny::need(!is.null(b), sprintf("Only %d trend set-ups: at least 20 are needed.", r$signals)))
    a <- b$avg; lim <- max(0.5, max(abs(a), na.rm = TRUE)); lab <- matrix(ifelse(is.na(a), "", sprintf("%.2f", a)), nrow(a))
    for (i in seq_len(nrow(a))) { j <- match(b$policy[i], colnames(a)); if (!is.na(j)) lab[i, j] <- paste0("\u2605 ", lab[i, j]) }
    plotly::plot_ly(x = colnames(a), y = sprintf("%s (n=%d)", rownames(a), b$n), z = a, type = "heatmap", zmin = -lim, zmax = lim, colorscale = list(c(0, "#b91c1c"), c(0.5, "#f8fafc"), c(1, "#15803d")),
                    text = lab, texttemplate = "%{text}", hovertemplate = "%{y}, %{x}: %{z:.2f} R<extra></extra>") |> plotly::layout(xaxis = list(title = "Exit rule (\u2605 = picked)"), yaxis = list(title = ""), margin = list(l = 180, t = 10)) })
  output$agree <- plotly::renderPlotly({ r <- run(); req(r); M <- rl_agreement(r)
    plotly::plot_ly(x = colnames(M), y = rownames(M), z = M, type = "heatmap", zmin = 0, zmax = 100, colorscale = list(c(0, "#f8fafc"), c(1, "#0f766e")), text = round(M), texttemplate = "%{text}",
                    hovertemplate = "%{y} and %{x}: same direction on %{z:.0f}% of bars<extra></extra>") |> plotly::layout(margin = list(l = 210, b = 160, t = 10), xaxis = list(tickangle = -35, title = ""), yaxis = list(title = "", autorange = "reversed")) })

  # ---- 1.18.0: automated analysis across markets -------------------------------------------------------------------------
  batch <- reactiveVal(NULL)
  observeEvent(input$b_go, { if (!length(input$agents)) return(say("Tick at least one agent in box 2.", "warn"))
    ds <- list(); df <- NULL
    withProgress(message = "Automated analysis: reading the markets...", value = 0.02, {
      if (identical(input$b_src, "yahoo")) { for (cd in input$b_codes) { b <- tryCatch(yahoo(nc_yahoo(cd), input$b_range), error = function(e) NULL); if (!is.null(b) && nrow(b) >= 400) ds[[nc_label(cd)]] <- list(b = b, per_year = 252) } }
      else for (k in input$b_kinds) for (sd in seq_len(input$b_reps)) ds[[sprintf("Simulated %s #%d", k, sd)]] <- list(b = rl_simulate(2500, k, seed = 100 + sd), per_year = 252)
      if (length(ds)) df <- rl_batch(ds, input$cost, input$folds, input$seeds, input$epochs, input$agents, keep_runs = TRUE, progress = function(v, m) setProgress(0.05 + 0.9 * v, message = "Automated analysis...", detail = m)) })
    if (is.null(df)) return(output$b_find <- renderUI(tags$div(class = "status-error", "No market had enough prices (at least 400 bars). Yahoo may be unreachable: try the simulated markets.")))
    runs <- attr(df, "runs"); for (nm in names(runs)) try(store$write("rl_runs", rl_run_row(runs[[nm]], cc_id("RL"), paste0("batch-", input$b_src), nm, "DAY")), silent = TRUE)
    attr(df, "runs") <- NULL; batch(df) })
  output$b_find <- renderUI({ df <- batch(); if (is.null(df)) return(tags$div(class = "hubd-note", "Press Run the automated analysis."))
    tags$div(style = "background:#fff; border-left:5px solid #4338ca; border-radius:8px; padding:10px 14px; margin:8px 0; font-size:13px;", tags$b("Findings (written by the app from the results)"), tags$ul(lapply(rl_batch_findings(df), tags$li))) })
  output$b_heat <- plotly::renderPlotly({ df <- batch(); req(df); ok <- df[df$status %in% "ok", , drop = FALSE]; req(nrow(ok)); ids <- names(RL_HYPOTHESES)
    z <- sapply(ids, function(i) ifelse(ok[[i]] %in% "Supported", 1, ifelse(ok[[i]] %in% "Not supported", 0, NA))); if (!is.matrix(z)) z <- matrix(z, nrow = 1)
    lab <- paste(ids, c("beats flat", "beats buy & hold", "beats best rule + bar", "doubled costs", "PBO < 10%", "exit rule by state", "beats plan rule"))
    plotly::plot_ly(x = lab, y = ok$market, z = z, type = "heatmap", zmin = 0, zmax = 1, colorscale = list(c(0, "#fee2e2"), c(1, "#16a34a")), showscale = FALSE,
                    text = ifelse(is.na(z), "-", ifelse(z == 1, "pass", "fail")), texttemplate = "%{text}", hovertemplate = "%{y}, %{x}: %{text}<extra></extra>", height = 140 + 28 * nrow(ok)) |>
      plotly::layout(margin = list(l = 180, b = 90, t = 10), xaxis = list(tickangle = -25, title = ""), yaxis = list(title = "", autorange = "reversed")) })
  output$b_bar <- plotly::renderPlotly({ df <- batch(); req(df); ok <- df[df$status %in% "ok", , drop = FALSE]; req(nrow(ok))
    plotly::plot_ly(ok, x = ~market, y = ~best_agent_sharpe, type = "bar", name = "Best RL agent", marker = list(color = "#008A82")) |>
      plotly::add_trace(y = ~best_baseline_sharpe, name = "Best simple rule", marker = list(color = "#94a3b8")) |> plotly::add_trace(y = ~buy_hold_sharpe, name = "Buy & hold", marker = list(color = "#cbd5e1")) |>
      plotly::add_trace(y = ~sharpe_bar, type = "scatter", mode = "markers", name = "No-skill bar", marker = list(symbol = "line-ew-open", size = 26, color = "#b91c1c", line = list(width = 3))) |>
      plotly::layout(barmode = "group", yaxis = list(title = "Test Sharpe"), xaxis = list(title = ""), legend = list(orientation = "h", y = -0.25), margin = list(t = 10)) })
  output$b_tbl <- save_renderDT({ df <- batch(); req(df); num <- vapply(df, is.numeric, TRUE); df[num] <- lapply(df[num], function(v) round(v, 2)); df })
  output$check_out <- renderUI(tags$div(class = "hubd-note", "Press Check the method on simulated markets: the same pipeline runs on a random walk (nothing should pass) and on a trending market (an edge exists)."))
  observeEvent(input$check, { withProgress(message = "Checking the method on simulated markets...", value = 0.1, {
    out <- lapply(c(random = "random", trend = "trend", revert = "revert"), function(k) { setProgress(NULL, detail = k); rl_run(rl_simulate(2500, k, seed = 11), input$cost, 3, 3, input$epochs, c("q", "rrl")) }) })
    row <- function(k, o) tags$tr(tags$td(tags$b(c(random = "Random walk (no edge)", trend = "Trending (edge exists)", revert = "Mean-reverting (edge exists)")[[k]])), tags$td(sprintf("%s, Sharpe %.2f", o$best, o$metrics$sharpe[o$metrics$strategy == o$best])),
      tags$td(paste(o$hyp$id[o$hyp$verdict == "Supported"], collapse = ", ") %||% ""), tags$td(sprintf("%.0f%%", 100 * o$pbo$pbo)))
    output$check_out <- renderUI(tagList(tags$table(class = "table table-condensed", style = "font-size:12.5px; background:#fff;", tags$thead(tags$tr(tags$th("Simulated market"), tags$th("Best agent (test)"), tags$th("Hypotheses supported"), tags$th("PBO"))),
      tags$tbody(lapply(names(out), function(k) row(k, out[[k]])))),
      cc_rec_note("A sound method supports nothing (or almost nothing) on the random walk, and finds the edge in at least one of the other two. If H1 passes on the random walk, treat every real-market result with extra suspicion."))) })
  output$runs <- save_renderDT({ run(); x <- tryCatch(store$current("rl_runs"), error = function(e) NULL); shiny::validate(shiny::need(!is.null(x) && NROW(x), "No saved runs yet."))
    x <- x[order(as.character(x$saved_at), decreasing = TRUE), c("saved_at", "source", "market", "resolution", "bars", "test_bars", "cost_bp", "best_agent", "best_sharpe", "best_baseline", "baseline_sharpe", "pbo", "supported"), drop = FALSE]
    x$best_sharpe <- round(x$best_sharpe, 2); x$baseline_sharpe <- round(x$baseline_sharpe, 2); x$pbo <- round(100 * x$pbo); x })

  # 26 Dec 2026 (1.19.0): Bayesian Sharpe of every strategy, and your own trades against the agents
  TEST <- reactive({ r <- run(); req(r); te <- r$idx_test; L <- c(r$P_full, r$base); lapply(L, function(p) rl_reward(p, r$r, r$sigma, r$cost_bp / 1e4, r$vt, r$scale)[te]) })
  BY <- reactive({ L <- TEST(); r <- run(); d <- do.call(rbind, lapply(names(L), function(k) { b <- qr_bayes_sharpe(L[[k]], r$per_year); data.frame(Strategy = k, Sharpe = b$sr, `Posterior mean` = b$post_mean, `Low (90%)` = b$lo, `High (90%)` = b$hi, `P(true Sharpe > 0)` = b$p_pos, check.names = FALSE) })); d[order(-d$`P(true Sharpe > 0)`), ] })
  output$bayes <- plotly::renderPlotly({ d <- BY(); o <- rev(seq_len(nrow(d))); rl <- grepl("^RL:", d$Strategy[o])
    plotly::plot_ly(x = d$`Posterior mean`[o], y = factor(d$Strategy[o], levels = d$Strategy[o]), type = "scatter", mode = "markers", marker = list(size = 10, color = ifelse(rl, "#008A82", "#64748b")), error_x = list(type = "data", symmetric = FALSE, array = d$`High (90%)`[o] - d$`Posterior mean`[o], arrayminus = d$`Posterior mean`[o] - d$`Low (90%)`[o], color = "#94a3b8"),
      text = sprintf("P(>0) = %.0f%%", 100 * d$`P(true Sharpe > 0)`[o]), hovertemplate = "%{y}: %{x:.2f} (%{text})<extra></extra>") |> plotly::layout(xaxis = list(title = "Annual Sharpe (posterior, 90% range)", zeroline = TRUE), yaxis = list(title = ""), margin = list(l = 190, t = 10)) })
  output$bayes_t <- save_renderDT({ d <- BY(); d[, -1] <- lapply(d[, -1], function(v) round(v, 3)); d })
  YOU <- reactive({ r <- run(); req(r); cl <- tryCatch(closed(), error = function(e) NULL); if (is.null(cl) || !nrow(cl)) return(NULL); m <- meta()$market %||% ""; t0 <- r$test_from
    k <- grepl(gsub("[^A-Za-z0-9]", "", tolower(m)), gsub("[^A-Za-z0-9]", "", tolower(paste(cl$market, cl$epic))), fixed = TRUE) & nzchar(m); x <- if (any(k)) cl[k, ] else cl; x <- x[is.finite(x$pnl), ]
    x <- x[is.na(x$entry_ts) | x$entry_ts >= t0, , drop = FALSE]; if (!nrow(x)) x <- cl[is.finite(cl$pnl), ]; list(x = x, matched = any(k)) })
  output$you_k <- renderUI({ y <- YOU(); if (is.null(y)) return(cc_rec_note("No closed trades yet: your results appear here once you have some.")); R <- qr_trade_R(y$x); b <- qr_bayes_sharpe(R, max(1, length(R)), prior_sd = 1); d <- BY(); best <- d[1, ]
    hf_kpis(c("Your trades", nrow(y$x), if (y$matched) "in this market" else "all markets"), c("You won", hf_pct(mean(R > 0, na.rm = TRUE), 0), sprintf("mean %.2f R", mean(R, na.rm = TRUE))), c("Your P(edge > 0)", hf_pct(stats::pnorm(mean(R, na.rm = TRUE) / (stats::sd(R, na.rm = TRUE) / sqrt(sum(is.finite(R))))), 0), "per trade"),
      c("Best strategy here", best$Strategy, sprintf("P(true Sharpe > 0) %.0f%%", 100 * best$`P(true Sharpe > 0)`))) })
  output$you_p <- plotly::renderPlotly({ y <- YOU(); r <- run(); req(r); L <- TEST(); p <- plotly::plot_ly(); i <- 0; tt <- r$equity$time
    for (k in names(L)[grepl("^RL:", names(L))]) { i <- i + 1; p <- plotly::add_lines(p, x = tt, y = 100 * (exp(cumsum(L[[k]])) - 1), name = k, line = list(width = 2)) }
    if (!is.null(y) && nrow(y$x)) { x <- y$x[order(y$x$entry_ts), ]; R <- qr_trade_R(x); p <- plotly::add_lines(p, x = x$entry_ts, y = cumsum(ifelse(is.finite(R), R, 0)), name = "You (cumulative R, right axis)", yaxis = "y2", line = list(color = "#D97706", width = 3, shape = "hv")) }
    plotly::layout(p, yaxis = list(title = "Agents: cumulative %"), yaxis2 = list(overlaying = "y", side = "right", title = "You: cumulative R"), legend = list(orientation = "h", y = -0.15), margin = list(t = 10)) })
})
