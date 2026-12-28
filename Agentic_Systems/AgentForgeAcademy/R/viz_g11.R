# R/viz_g11.R — interactive visualisations for group 11 (ML System Design).

auc_fast <- function(y, s) { r <- rank(s); np <- sum(y == 1); nn <- sum(y == 0); if (!np || !nn) return(NA_real_); (sum(r[y == 1]) - np * (np + 1) / 2) / (np * nn) }

# ---------------------------------------------------------------- latency budget and fleet size
SB_STAGES <- c(feature_fetch = "Feature fetch", candidates = "Candidate generation", ranking = "Ranking model", rerank = "Re-rank + rules", network = "Network + serialisation")
VIZ$slo_budget <- list(title = "Latency budget and fleet size",
  desc = "Set each stage's p99 and the SLO. The waterfall shows where the budget goes; Little's law turns QPS and latency into replicas and monthly cost.",
  ui = function(ns) fluidRow(
    column(4, lapply(seq_along(SB_STAGES), function(i) sliderInput(ns(paste0("sb_", names(SB_STAGES)[i])), paste(SB_STAGES[i], "p99 (ms)"), 1, 60, c(12, 18, 25, 6, 8)[i])),
           sliderInput(ns("sb_target"), "SLO: end-to-end p99 (ms)", 30, 200, 80, step = 5), sliderInput(ns("sb_head"), "Headroom kept free", 0, 0.4, 0.1, step = 0.05)),
    column(8, uiOutput(ns("sb_kpi")), plotlyOutput(ns("sb_plot"), height = "300px"),
           fluidRow(column(4, numericInput(ns("sb_qps"), "Peak QPS", 20000, min = 1)), column(4, numericInput(ns("sb_conc"), "Concurrent requests per replica", 8, min = 1)),
                    column(4, numericInput(ns("sb_cost"), "Cost per replica-hour ($)", 0.9, min = 0, step = 0.1))), uiOutput(ns("sb_fleet")))),
  server = function(input, output, session) {
    st <- reactive(vapply(names(SB_STAGES), function(k) as.numeric(input[[paste0("sb_", k)]] %||% 10), 1))
    output$sb_kpi <- renderUI({ s <- st(); b <- input$sb_target * (1 - input$sb_head); tot <- sum(s)
      kpi_row(kpi(sprintf("%.0f ms", tot), "sum of stage p99s", if (tot <= b) PAL$ok else PAL$err), kpi(sprintf("%.0f ms", b), "usable budget", GROUP_COL[["g11"]]),
              kpi(sprintf("%+.0f ms", b - tot), "slack", if (tot <= b) PAL$ok else PAL$err), kpi(SB_STAGES[[names(which.max(s))]], "largest stage", PAL$warn)) })
    output$sb_plot <- renderPlotly({ s <- st(); b <- input$sb_target * (1 - input$sb_head); cum <- cumsum(s); base <- c(0, head(cum, -1))
      p <- plot_ly() %>% add_bars(x = unname(SB_STAGES), y = unname(s), base = base, marker = list(color = ifelse(cum > b, PAL$err, GROUP_COL[["g11"]])), text = sprintf("%d ms", s), textposition = "inside", name = "stage") %>%
        add_bars(x = "Total", y = sum(s), marker = list(color = if (sum(s) <= b) PAL$ok else PAL$err), text = sprintf("%d ms", sum(s)), textposition = "inside", name = "total")
      p %>% af_layout(yt = "cumulative p99 (ms)", legend = FALSE) %>% layout(xaxis = list(categoryorder = "array", categoryarray = c(unname(SB_STAGES), "Total")),
        shapes = list(list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = b, y1 = b, line = list(color = PAL$err, dash = "dash")),
                      list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = input$sb_target, y1 = input$sb_target, line = list(color = PAL$mute, dash = "dot"))),
        annotations = list(list(xref = "paper", x = 1, y = b, text = "usable budget", showarrow = FALSE, xanchor = "right", yanchor = "bottom", font = list(color = PAL$err)))) })
    output$sb_fleet <- renderUI({ lat <- sum(st()); q <- max(1, input$sb_qps %||% 1); cc <- max(1, input$sb_conc %||% 1)
      inflight <- q * lat / 1000; rep <- max(2, ceiling(inflight / cc * 1.3)); cost <- rep * (input$sb_cost %||% 0) * 730
      tagList(kpi_row(kpi(sprintf("%.0f", inflight), "requests in flight (Little's law)", PAL$info), kpi(rep, "replicas (+30% headroom, min 2)", GROUP_COL[["g11"]]), kpi(sprintf("$%s", format(round(cost), big.mark = ",")), "per month", PAL$warn)),
              callout(sprintf("Cutting the slowest stage by 10 ms would save about %d replicas.", max(0, rep - max(2, ceiling(q * max(0, lat - 10) / 1000 / cc * 1.3)))), "tip")) })
  })

# ---------------------------------------------------------------- leakage simulator
leak_data <- local({ set.seed(42); n <- 3000; day <- sort(sample(1:100, n, TRUE)); x1 <- rnorm(n); x2 <- rnorm(n)
  beta <- 1.4 - 0.9 * day / 100; y <- rbinom(n, 1, plogis(-0.6 + beta * x1 + 0.5 * x2))
  data.frame(day, x1, x2, y, leak = y + rnorm(n, 0, 0.6)) })
VIZ$leak_sim <- list(title = "Leakage and the wrong split, measured",
  desc = "Synthetic churn data over 100 days, where the signal weakens over time. 'Days since account closed' is a leaky feature: it is known only after the outcome, so at serving time it is unavailable. Compare the AUC you would report offline with the AUC the model really gets on the next 15 days.",
  ui = function(ns) fluidRow(column(4, radioButtons(ns("lk_split"), "Validation split", c("Random 80/20" = "random", "By time (train days 1\u201370, validate 71\u201385)" = "time"), "random"),
                                    checkboxInput(ns("lk_leak"), "Include the leaky feature", TRUE),
                                    callout("Production is days 86\u2013100. The leaky feature is unknown there, so it is replaced by its training mean.", "info")),
                             column(8, uiOutput(ns("lk_kpi")), plotlyOutput(ns("lk_plot"), height = "300px"))),
  server = function(input, output, session) {
    res <- reactive({ d <- leak_data; prod <- d[d$day > 85, ]; dev <- d[d$day <= 85, ]
      grid <- expand.grid(split = c("random", "time"), leak = c(FALSE, TRUE), stringsAsFactors = FALSE)
      grid$offline <- NA; grid$online <- NA
      for (i in seq_len(nrow(grid))) { set.seed(1)
        if (grid$split[i] == "random") { idx <- sample(nrow(dev), 0.8 * nrow(dev)); tr <- dev[idx, ]; va <- dev[-idx, ] } else { tr <- dev[dev$day <= 70, ]; va <- dev[dev$day > 70, ] }
        f <- if (grid$leak[i]) y ~ x1 + x2 + leak else y ~ x1 + x2
        m <- suppressWarnings(glm(f, binomial, tr)); pr <- prod; pr$leak <- mean(tr$leak)
        grid$offline[i] <- auc_fast(va$y, predict(m, va)); grid$online[i] <- auc_fast(pr$y, predict(m, pr)) }
      grid })
    output$lk_kpi <- renderUI({ g <- res(); r <- g[g$split == input$lk_split & g$leak == isTRUE(input$lk_leak), ]
      gap <- r$offline - r$online
      tagList(kpi_row(kpi(sprintf("%.3f", r$offline), "offline AUC you would report", GROUP_COL[["g11"]]), kpi(sprintf("%.3f", r$online), "AUC in production (days 86\u2013100)", PAL$info),
                      kpi(sprintf("%+.3f", -gap), "surprise on launch day", if (gap > 0.05) PAL$err else PAL$ok)),
              if (gap > 0.05) callout("The offline number is a promise production cannot keep. Leakage and random splits on drifting data both inflate it.", "warn") else callout("Offline and production agree: this is the honest set-up.", "ok")) })
    output$lk_plot <- renderPlotly({ g <- res(); g$label <- paste0(ifelse(g$split == "random", "Random split", "Time split"), ifelse(g$leak, " + leak", ""))
      cur <- g$split == input$lk_split & g$leak == isTRUE(input$lk_leak)
      plot_ly(g, x = ~label) %>% add_bars(y = ~offline, name = "offline (validation)", marker = list(color = ifelse(cur, GROUP_COL[["g11"]], "#93C5FD"))) %>%
        add_bars(y = ~online, name = "production", marker = list(color = ifelse(cur, PAL$warn, "#FCD34D"))) %>%
        af_layout(yt = "AUC") %>% layout(barmode = "group", yaxis = list(range = c(0.5, 1))) })
  })

# ---------------------------------------------------------------- experiment tracker
ET_SURF <- function(lr, depth, n_est, sub, seed) { set.seed(seed)
  auc <- 0.80 + 0.06 * (1 - abs(log10(lr) + 1.2) / 1.5) + 0.018 * log2(n_est / 100) / 3 + 0.02 * (1 - abs(depth - 7) / 6) + 0.01 * (sub < 1) + rnorm(1, 0, 0.003)
  list(auc = round(min(0.95, auc), 4), logloss = round(0.62 - 0.25 * (auc - 0.78) / 0.15 + rnorm(1, 0, 0.004), 4), p99_ms = round(0.9 + 0.0009 * n_est * depth + rnorm(1, 0, 0.15), 2)) }
et_seed <- function() { p <- data.frame(id = sprintf("run-%02d", 1:6), lr = c(0.3, 0.1, 0.1, 0.05, 0.05, 0.02), depth = c(4, 6, 8, 6, 10, 8), n_est = c(100, 300, 300, 600, 800, 1500), subsample = c(1, 1, 0.8, 0.8, 0.8, 0.8),
    tag = c("baseline", "deeper", "subsample", "more trees", "very deep", "slow + many"), stringsAsFactors = FALSE)
  m <- do.call(rbind, lapply(seq_len(nrow(p)), function(i) as.data.frame(ET_SURF(p$lr[i], p$depth[i], p$n_est[i], p$subsample[i], i)))); cbind(p, m) }
VIZ$exp_tracker <- list(title = "Experiment tracker: log runs, diff them, pick a champion",
  desc = "A working tracker in the style of MLflow. Each new run 'trains' a gradient-boosting model on a simulated response surface. Diff any two runs, and let a promotion rule written in advance choose the champion.",
  ui = function(ns) tagList(fluidRow(
    column(4, af_card("Log a new run", icon_txt = "\u2795",
      selectInput(ns("et_lr"), "Learning rate", c(0.3, 0.2, 0.1, 0.05, 0.03, 0.02, 0.01), 0.05), sliderInput(ns("et_depth"), "Max depth", 2, 12, 6),
      sliderInput(ns("et_n"), "Trees", 50, 2000, 400, step = 50), selectInput(ns("et_sub"), "Row subsample", c(1, 0.9, 0.8, 0.7), 0.8),
      textInput(ns("et_tag"), "Hypothesis tag", "my idea"), actionButton(ns("et_add"), "Train and log run", class = "af-btn"), actionButton(ns("et_reset"), "Reset", class = "af-btn-ghost"))),
    column(8, plotlyOutput(ns("et_plot"), height = "300px"),
      fluidRow(column(4, numericInput(ns("et_delta"), "Promotion margin (AUC)", 0.003, step = 0.001)), column(4, numericInput(ns("et_slo"), "Max p99 (ms)", 5, step = 0.5)), column(4, uiOutput(ns("et_champ")))))),
    af_card("Runs log", icon_txt = "\U0001F4CB", tableOutput(ns("et_tab"))),
    fluidRow(column(3, uiOutput(ns("et_pick"))), column(9, uiOutput(ns("et_diff"))))),
  server = function(input, output, session) {
    runs <- reactiveVal(et_seed())
    observeEvent(input$et_reset, runs(et_seed()))
    observeEvent(input$et_add, { r <- runs(); i <- nrow(r) + 1; lr <- as.numeric(input$et_lr); sb <- as.numeric(input$et_sub)
      m <- ET_SURF(lr, input$et_depth, input$et_n, sb, 100 + i)
      runs(rbind(r, data.frame(id = sprintf("run-%02d", i), lr = lr, depth = input$et_depth, n_est = input$et_n, subsample = sb, tag = substr(input$et_tag %||% "", 1, 30), auc = m$auc, logloss = m$logloss, p99_ms = m$p99_ms, stringsAsFactors = FALSE))) })
    champ <- reactive({ r <- runs(); cur <- r$id[1]
      for (i in seq_len(nrow(r))[-1]) if (r$auc[i] - r$auc[r$id == cur] >= (input$et_delta %||% 0) && r$p99_ms[i] <= (input$et_slo %||% Inf)) cur <- r$id[i]
      cur })
    output$et_champ <- renderUI({ tags$div(style = "margin-top:22px;", badge(paste("Champion:", champ()), PAL$ok)) })
    output$et_plot <- renderPlotly({ r <- runs(); ch <- champ()
      plot_ly(r, x = ~p99_ms, y = ~auc, type = "scatter", mode = "markers+text", text = ~id, textposition = "top center",
              marker = list(size = 13, color = ifelse(r$id == ch, PAL$ok, ifelse(r$p99_ms > (input$et_slo %||% Inf), PAL$err, GROUP_COL[["g11"]])), line = list(color = "#fff", width = 1)),
              hovertext = ~sprintf("%s (%s)<br>lr %s, depth %d, trees %d, subsample %s<br>AUC %.4f, log-loss %.4f, p99 %.2f ms", id, tag, lr, depth, n_est, subsample, auc, logloss, p99_ms), hoverinfo = "text") %>%
        af_layout(xt = "p99 latency (ms)", yt = "validation AUC", legend = FALSE) %>%
        layout(shapes = list(list(type = "line", yref = "paper", y0 = 0, y1 = 1, x0 = input$et_slo, x1 = input$et_slo, line = list(color = PAL$err, dash = "dash")))) })
    output$et_tab <- renderTable({ r <- runs(); r$champion <- ifelse(r$id == champ(), "\u2605", ""); r }, striped = TRUE, digits = 4)
    output$et_pick <- renderUI({ ids <- runs()$id; ns <- session$ns
      tagList(selectInput(ns("et_a"), "Run A", ids, ids[1]), selectInput(ns("et_b"), "Run B", ids, ids[min(4, length(ids))])) })
    output$et_diff <- renderUI({ r <- runs(); req(input$et_a, input$et_b); a <- r[r$id == input$et_a, ]; b <- r[r$id == input$et_b, ]; req(nrow(a), nrow(b))
      pr <- c("lr", "depth", "n_est", "subsample"); me <- c("auc", "logloss", "p99_ms")
      d <- data.frame(Field = c(pr, me), A = c(sapply(pr, function(k) as.character(a[[k]])), sapply(me, function(k) sprintf("%.4f", a[[k]]))),
                      B = c(sapply(pr, function(k) as.character(b[[k]])), sapply(me, function(k) sprintf("%.4f", b[[k]]))), stringsAsFactors = FALSE)
      d$Change <- c(ifelse(sapply(pr, function(k) a[[k]] != b[[k]]), "<b>changed</b>", ""), sapply(me, function(k) { v <- b[[k]] - a[[k]]; good <- if (k == "auc") v > 0 else v < 0
        sprintf("<span style='color:%s'>%+.4f</span>", if (abs(v) < 1e-9) PAL$mute else if (good) PAL$ok else PAL$err, v) }))
      af_card(sprintf("Run diff: %s \u2192 %s", a$id, b$id), icon_txt = "\U0001F50D", html_table(d)) })
  })

# ---------------------------------------------------------------- thresholds, slices and calibration
se_data <- local({ set.seed(11); seg <- sample(c("Web", "iOS", "Android"), 4000, TRUE, prob = c(0.5, 0.3, 0.2)); y <- rbinom(4000, 1, 0.12)
  sep <- c(Web = 2.2, iOS = 1.8, Android = 0.9)[seg]; z <- -2.3 + sep * y + rnorm(4000); data.frame(seg, y, z, stringsAsFactors = FALSE) })
VIZ$slice_eval <- list(title = "Threshold, cost, slices and calibration",
  desc = "A fraud-style classifier on 4,000 cases (12% positive) across three app platforms. Price the errors, move the threshold, and watch the slices. The temperature slider makes the scores over- or under-confident without changing their ranking.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("se_thr"), "Decision threshold", 0.01, 0.99, 0.5, step = 0.01),
                                    numericInput(ns("se_cfp"), "Cost of a false positive", 5, min = 0), numericInput(ns("se_cfn"), "Cost of a false negative", 100, min = 0),
                                    sliderInput(ns("se_temp"), "Temperature (1 = calibrated)", 0.4, 2.5, 1, step = 0.1), actionButton(ns("se_best"), "Jump to cost-optimal threshold", class = "af-btn-ghost")),
                             column(8, uiOutput(ns("se_kpi")), plotlyOutput(ns("se_cost"), height = "230px"), fluidRow(column(6, plotlyOutput(ns("se_slice"), height = "250px")), column(6, plotlyOutput(ns("se_cal"), height = "250px"))))),
  server = function(input, output, session) {
    sc <- reactive({ d <- se_data; d$p <- plogis(d$z / input$se_temp); d })
    curve <- reactive({ d <- sc(); th <- seq(0.01, 0.99, 0.01)
      data.frame(th, cost = vapply(th, function(t) { yh <- d$p >= t; (input$se_cfp %||% 0) * sum(yh & d$y == 0) + (input$se_cfn %||% 0) * sum(!yh & d$y == 1) }, 0)) })
    observeEvent(input$se_best, { cv <- curve(); updateSliderInput(session, "se_thr", value = cv$th[which.min(cv$cost)]) })
    output$se_kpi <- renderUI({ d <- sc(); yh <- d$p >= input$se_thr; tp <- sum(yh & d$y == 1); fp <- sum(yh & d$y == 0); fn <- sum(!yh & d$y == 1)
      cost <- (input$se_cfp %||% 0) * fp + (input$se_cfn %||% 0) * fn; b <- d$p; bins <- pmin(floor(b * 10), 9); ece <- sum(tapply(seq_along(b), bins, function(i) length(i) / length(b) * abs(mean(d$y[i]) - mean(b[i]))))
      kpi_row(kpi(sprintf("%.3f", auc_fast(d$y, d$p)), "AUC (unchanged by temperature)", GROUP_COL[["g11"]]), kpi(sprintf("%.0f%%", 100 * tp / max(1, tp + fp)), "precision", PAL$info),
              kpi(sprintf("%.0f%%", 100 * tp / max(1, tp + fn)), "recall", PAL$info), kpi(format(round(cost), big.mark = ","), "expected cost", PAL$warn), kpi(sprintf("%.3f", ece), "ECE", if (ece > 0.05) PAL$err else PAL$ok)) })
    output$se_cost <- renderPlotly({ cv <- curve(); b <- cv$th[which.min(cv$cost)]
      plot_ly(cv, x = ~th, y = ~cost, type = "scatter", mode = "lines", line = list(color = GROUP_COL[["g11"]], width = 3), name = "cost") %>%
        add_markers(x = input$se_thr, y = cv$cost[which.min(abs(cv$th - input$se_thr))], marker = list(size = 12, color = PAL$warn), name = "your threshold") %>%
        add_markers(x = b, y = min(cv$cost), marker = list(size = 12, color = PAL$ok, symbol = "star"), name = "optimal") %>% af_layout(xt = "threshold", yt = "total cost") })
    output$se_slice <- renderPlotly({ d <- sc(); yh <- d$p >= input$se_thr
      s <- do.call(rbind, lapply(split(seq_len(nrow(d)), d$seg), function(i) data.frame(seg = d$seg[i[1]], recall = sum(yh[i] & d$y[i] == 1) / max(1, sum(d$y[i] == 1)), precision = sum(yh[i] & d$y[i] == 1) / max(1, sum(yh[i])))))
      plot_ly(s, x = ~seg) %>% add_bars(y = ~recall, name = "recall", marker = list(color = GROUP_COL[["g11"]])) %>% add_bars(y = ~precision, name = "precision", marker = list(color = "#93C5FD")) %>%
        af_layout(yt = "by platform", title = "Slices") %>% layout(barmode = "group", yaxis = list(range = c(0, 1))) })
    output$se_cal <- renderPlotly({ d <- sc(); bins <- pmin(floor(d$p * 10), 9); cal <- data.frame(conf = tapply(d$p, bins, mean), acc = tapply(d$y, bins, mean), n = as.vector(table(bins)))
      plot_ly(cal, x = ~conf, y = ~acc, type = "scatter", mode = "lines+markers", marker = list(size = ~pmax(6, sqrt(n))), line = list(color = PAL$warn), name = "model") %>%
        add_lines(x = c(0, 1), y = c(0, 1), line = list(color = PAL$mute, dash = "dash"), name = "perfect") %>% af_layout(xt = "mean score in bin", yt = "observed rate", title = "Reliability diagram", legend = FALSE) })
  })

# ---------------------------------------------------------------- back-of-the-envelope calculator
VIZ$envelope_calc <- list(title = "Back-of-the-envelope estimator for the interview",
  desc = "Say the numbers before you draw the boxes. Change the product's scale and see which components it forces on you.",
  ui = function(ns) fluidRow(column(4, numericInput(ns("ev_dau"), "Daily active users", 5e7, min = 1), numericInput(ns("ev_req"), "Requests per user per day", 20, min = 0),
                                    sliderInput(ns("ev_peak"), "Peak factor", 1, 5, 3, step = 0.5), numericInput(ns("ev_items"), "Catalogue size (items)", 1e8, min = 1),
                                    selectInput(ns("ev_dim"), "Embedding dimension", c(32, 64, 128, 256, 512), 128), selectInput(ns("ev_bytes"), "Bytes per value", c("4 (float32)" = 4, "2 (float16)" = 2, "1 (int8)" = 1), 4),
                                    sliderInput(ns("ev_cand"), "Candidates sent to the ranker", 100, 5000, 1000, step = 100)),
                             column(8, uiOutput(ns("ev_kpi")), plotlyOutput(ns("ev_plot"), height = "300px"), uiOutput(ns("ev_advice")))),
  server = function(input, output, session) {
    est <- reactive({ avg <- (input$ev_dau %||% 0) * (input$ev_req %||% 0) / 86400; peak <- avg * input$ev_peak
      gb <- (input$ev_items %||% 0) * as.numeric(input$ev_dim) * as.numeric(input$ev_bytes) / 1e9
      list(avg = avg, peak = peak, gb = gb, scores = peak * input$ev_cand, brute = peak * (input$ev_items %||% 0)) })
    output$ev_kpi <- renderUI({ e <- est(); f <- function(x) format(round(x), big.mark = ",")
      kpi_row(kpi(f(e$avg), "average QPS", PAL$info), kpi(f(e$peak), "peak QPS", GROUP_COL[["g11"]]), kpi(sprintf("%.1f GB", e$gb), "embedding table per replica", PAL$warn), kpi(sprintf("%.2g", e$scores), "ranker scores per second", PAL$err)) })
    output$ev_plot <- renderPlotly({ e <- est(); st <- c("Brute force: score every item", "Retrieval (ANN) returns candidates", "Ranker scores candidates")
      v <- c(e$brute, e$peak * 1000 * 10, e$scores)
      plot_ly(x = v, y = factor(st, levels = rev(st)), type = "bar", orientation = "h", marker = list(color = c(PAL$err, "#93C5FD", GROUP_COL[["g11"]])), text = sprintf("%.2g / s", v), textposition = "outside") %>%
        af_layout(xt = "item scorings per second (log scale)", legend = FALSE) %>% layout(xaxis = list(type = "log")) })
    output$ev_advice <- renderUI({ e <- est(); tips <- c(
      if (e$gb > 32) "The embedding table will not fit in one ordinary server's memory: shard it, quantise to int8, or use a managed vector index.",
      if (e$peak > 5000) "Peak QPS needs horizontal scaling behind a load balancer, with caching for popular requests.",
      if (input$ev_items > 1e6) "The catalogue is too big to score per request: use a retrieval stage (two-tower + approximate nearest-neighbour search).",
      if (e$scores > 1e7) "The ranker sees tens of millions of items per second: add a light pre-ranker, or send it fewer candidates.")
      if (!length(tips)) callout("At this scale a single well-provisioned service can work.", "ok") else callout(paste(tips, collapse = "<br>"), "tip") })
  })
