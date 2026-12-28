# R/viz_aieng.R — interactive visualisations for the AI Engineering (Huyen, 2025) and MTS Frontier AI integration:
# scaling_calc (g1), arena_bt, signal_check, rater_calib, failure_triage (g5), llm_infer (g6).

wilson_ci <- function(k, n, z = 1.96) { if (n == 0) return(c(0, 0, 0)); p <- k / n; d <- 1 + z^2 / n; c0 <- (p + z^2 / (2 * n)) / d; h <- z * sqrt(p * (1 - p) / n + z^2 / (4 * n^2)) / d; c(p, max(0, c0 - h), min(1, c0 + h)) }

# ---------------------------------------------------------------- scaling laws + MoE
VIZ$scaling_calc <- list(title = "Scaling laws, compute budgets and mixture of experts",
  desc = "Pick a training budget. The chart shows how a fixed compute budget can buy a big model on few tokens or a small model on many, and where the compute-optimal point lies. Below, see why an MoE model is cheap per token but not small to host.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("sc_lc"), "Training compute (log10 FLOPs)", 21, 26, 23.5, step = 0.1), sliderInput(ns("sc_r"), "Tokens per parameter (Chinchilla \u2248 20)", 5, 2000, 20, step = 5),
                                    tags$hr(), sliderInput(ns("sc_e"), "MoE: experts E", 1, 128, 8), sliderInput(ns("sc_k"), "MoE: active experts k", 1, 8, 2), numericInput(ns("sc_exp"), "Parameters per expert (B)", 5.6, min = 0.1, step = 0.1), numericInput(ns("sc_sh"), "Shared parameters (B)", 1.6, min = 0, step = 0.1)),
                             column(8, uiOutput(ns("sc_kpi")), plotlyOutput(ns("sc_plot"), height = "280px"), plotlyOutput(ns("sc_moe"), height = "180px"))),
  server = function(input, output, session) {
    output$sc_kpi <- renderUI({ C <- 10^input$sc_lc; N <- sqrt(C / (6 * input$sc_r)); D <- input$sc_r * N
      kpi_row(kpi(sprintf("%.1f B", N / 1e9), "parameters", GROUP_COL[["g1"]]), kpi(sprintf("%.2f T", D / 1e12), "training tokens", PAL$info), kpi(sprintf("%.0f GB", N * 2 / 1e9), "bf16 weights to serve", PAL$warn),
              kpi(sprintf("%.1f GFLOP", 2 * N / 1e9), "inference compute per token", PAL$mute)) })
    output$sc_plot <- renderPlotly({ C <- 10^input$sc_lc; r <- 10^seq(log10(2), log10(5000), length.out = 120); N <- sqrt(C / (6 * r))
      loss <- 1.69 + 406.4 / N^0.34 + 410.7 / (r * N)^0.28
      plot_ly(x = r, y = loss, type = "scatter", mode = "lines", line = list(color = GROUP_COL[["g1"]], width = 3), name = "estimated loss",
              text = sprintf("%.1fB params, %.2fT tokens", N / 1e9, r * N / 1e12), hoverinfo = "text+y") %>%
        add_markers(x = input$sc_r, y = 1.69 + 406.4 / sqrt(C / (6 * input$sc_r))^0.34 + 410.7 / (input$sc_r * sqrt(C / (6 * input$sc_r)))^0.28, marker = list(size = 13, color = PAL$warn), name = "your split") %>%
        af_layout(xt = "tokens per parameter (log)", yt = "loss (Chinchilla fit)", legend = FALSE) %>% layout(xaxis = list(type = "log")) })
    output$sc_moe <- renderPlotly({ E <- input$sc_e; k <- min(input$sc_k, E); tot <- input$sc_sh + E * input$sc_exp; act <- input$sc_sh + k * input$sc_exp
      plot_ly(y = c("Memory (all experts)", "Compute per token (k experts)"), x = c(tot, act), type = "bar", orientation = "h", marker = list(color = c(PAL$warn, GROUP_COL[["g1"]])), text = sprintf("%.1f B", c(tot, act)), textposition = "outside") %>%
        af_layout(xt = "billions of parameters", legend = FALSE) })
  })

# ---------------------------------------------------------------- arena / Bradley-Terry
bt_fit <- function(w, l, models, iters = 150) { W <- table(factor(w, models)); n <- matrix(0, length(models), length(models), dimnames = list(models, models))
  for (i in seq_along(w)) { n[w[i], l[i]] <- n[w[i], l[i]] + 1; n[l[i], w[i]] <- n[l[i], w[i]] + 1 }
  p <- setNames(rep(1, length(models)), models)
  for (it in seq_len(iters)) { d <- vapply(models, function(i) sum(n[i, ] / (p[i] + p)), 0); p <- ifelse(d > 0, as.numeric(W) / d, p); p <- pmax(p, 1e-6); p <- p / exp(mean(log(p))) }
  400 * log10(p) + 1000 }
VIZ$arena_bt <- list(title = "An arena: pairwise votes to ratings, with uncertainty",
  desc = "Six models with hidden true strengths play pairwise battles judged with some noise. Fit Bradley\u2013Terry ratings with bootstrap intervals, and compare with online Elo, whose result depends on the order of the votes.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("ar_n"), "Number of votes", 50, 5000, 600, step = 50), sliderInput(ns("ar_noise"), "Judge noise (share of random votes)", 0, 0.6, 0.2, step = 0.05),
                                    sliderInput(ns("ar_k"), "Online Elo K-factor", 4, 64, 32, step = 4), numericInput(ns("ar_seed"), "Seed", 1), actionButton(ns("ar_shuffle"), "Shuffle vote order", class = "af-btn-ghost")),
                             column(8, plotlyOutput(ns("ar_plot"), height = "330px"), uiOutput(ns("ar_note")))),
  server = function(input, output, session) {
    models <- c("Model A", "Model B", "Model C", "Model D", "Model E", "Model F"); true <- c(1180, 1150, 1100, 1095, 1020, 960); names(true) <- models
    sh <- reactiveVal(0); observeEvent(input$ar_shuffle, sh(sh() + 1))
    votes <- reactive({ set.seed(input$ar_seed); n <- input$ar_n; i <- sample(6, n, TRUE); j <- (i + sample(5, n, TRUE) - 1) %% 6 + 1
      p <- 1 / (1 + 10^((true[j] - true[i]) / 400)); win <- runif(n) < p; rnd <- runif(n) < input$ar_noise; win[rnd] <- runif(sum(rnd)) < 0.5
      data.frame(w = models[ifelse(win, i, j)], l = models[ifelse(win, j, i)], stringsAsFactors = FALSE) })
    res <- reactive({ v <- votes(); bt <- bt_fit(v$w, v$l, models); set.seed(2)
      B <- replicate(60, { s <- sample(nrow(v), replace = TRUE); bt_fit(v$w[s], v$l[s], models, 60) })
      set.seed(100 + sh()); o <- sample(nrow(v)); e <- setNames(rep(1000, 6), models)
      for (r in o) { a <- v$w[r]; b <- v$l[r]; pa <- 1 / (1 + 10^((e[b] - e[a]) / 400)); e[a] <- e[a] + input$ar_k * (1 - pa); e[b] <- e[b] - input$ar_k * (1 - pa) }
      data.frame(model = models, bt = bt, lo = apply(B, 1, quantile, 0.025), hi = apply(B, 1, quantile, 0.975), elo = e, true = true - mean(true) + 1000) })
    output$ar_plot <- renderPlotly({ r <- res(); r <- r[order(r$bt), ]; y <- factor(r$model, levels = r$model)
      plot_ly(r, y = y) %>% add_segments(x = ~lo, xend = ~hi, yend = y, line = list(color = "#FCD34D", width = 8), name = "BT 95% interval") %>%
        add_markers(x = ~bt, marker = list(color = GROUP_COL[["g5"]], size = 12), name = "Bradley\u2013Terry") %>%
        add_markers(x = ~elo, marker = list(color = "#0F172A", symbol = "x", size = 10), name = "online Elo (this order)") %>%
        add_markers(x = ~true, marker = list(color = PAL$ok, symbol = "diamond-open", size = 11), name = "true strength") %>% af_layout(xt = "rating") %>% layout(yaxis = list(title = "")) })
    output$ar_note <- renderUI({ r <- res(); ov <- r$hi[r$model == "Model C"] > r$lo[r$model == "Model B"] || r$hi[r$model == "Model D"] > r$lo[r$model == "Model C"]
      callout(sprintf("Models C and D are only 5 true points apart. %s Press <b>Shuffle vote order</b>: the online Elo crosses move, the Bradley\u2013Terry fit does not.", if (ov) "Their intervals overlap, so the data cannot rank them yet." else "With this many votes the intervals separate."), "info") })
  })

# ---------------------------------------------------------------- research signal checker
VIZ$signal_check <- list(title = "Is the gain real? A research-signal checker",
  desc = "Two models answer the same eval items. Set the true gain, the eval size, run-to-run noise and the traps (contamination, a changed grader). The checker runs the five checks and gives a verdict, with the paired interval that should decide it.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("sg_true"), "True accuracy gain (points)", -5, 15, 3, step = 1), sliderInput(ns("sg_n"), "Eval items", 50, 2000, 100, step = 50),
                                    sliderInput(ns("sg_noise"), "Run-to-run noise (SD, points)", 0, 6, 2.5, step = 0.5), checkboxInput(ns("sg_cont"), "Eval set was used to tune the prompt (+5 points of bias)", TRUE),
                                    checkboxInput(ns("sg_grader"), "Grader model changed at the same time (+3 points)", FALSE), checkboxInput(ns("sg_heldout"), "Re-run on a fresh held-out slice", FALSE), numericInput(ns("sg_seed"), "Seed", 3)),
                             column(8, uiOutput(ns("sg_kpi")), plotlyOutput(ns("sg_plot"), height = "260px"), uiOutput(ns("sg_checks")))),
  server = function(input, output, session) {
    sim <- reactive({ set.seed(input$sg_seed); n <- input$sg_n; base <- 0.70; a <- rbinom(n, 1, base)
      bias <- (if (isTRUE(input$sg_cont) && !isTRUE(input$sg_heldout)) 5 else 0) + (if (isTRUE(input$sg_grader)) 3 else 0)
      gain <- (input$sg_true + bias + rnorm(1, 0, input$sg_noise)) / 100
      flip_up <- max(0, gain) / (1 - base) + 0.08; flip_dn <- max(0, -gain) / base + 0.08 * (1 - base) / base
      b <- ifelse(a == 1, rbinom(n, 1, 1 - flip_dn), rbinom(n, 1, flip_up))
      ds <- replicate(1000, { s <- sample(n, replace = TRUE); mean(b[s]) - mean(a[s]) })
      list(a = a, b = b, d = mean(b) - mean(a), lo = quantile(ds, 0.025), hi = quantile(ds, 0.975), ds = ds, bias = bias, bo = sum(b == 1 & a == 0), ao = sum(a == 1 & b == 0)) })
    output$sg_kpi <- renderUI({ s <- sim(); sig <- s$lo > 0
      verdict <- if (s$bias > 0) "Hold: confounded" else if (!sig) "Hold: not yet significant" else "Report, with the interval"
      kpi_row(kpi(sprintf("%+.1f pts", 100 * s$d), "observed gain", GROUP_COL[["g5"]]), kpi(sprintf("[%+.1f, %+.1f]", 100 * s$lo, 100 * s$hi), "paired 95% interval", PAL$info),
              kpi(sprintf("%d vs %d", s$bo, s$ao), "discordant items (B only vs A only)", PAL$mute), kpi(verdict, "verdict", if (grepl("Report", verdict)) PAL$ok else PAL$err)) })
    output$sg_plot <- renderPlotly({ s <- sim()
      plot_ly(x = 100 * s$ds, type = "histogram", nbinsx = 40, marker = list(color = GROUP_COL[["g5"]], line = list(color = "#fff", width = 1)), name = "bootstrap") %>%
        af_layout(xt = "gain (points), paired bootstrap", yt = "resamples", legend = FALSE) %>%
        layout(shapes = list(list(type = "line", x0 = 0, x1 = 0, yref = "paper", y0 = 0, y1 = 1, line = list(color = PAL$err, dash = "dash")),
                             list(type = "line", x0 = input$sg_true, x1 = input$sg_true, yref = "paper", y0 = 0, y1 = 1, line = list(color = PAL$ok, dash = "dot")))) })
    output$sg_checks <- renderUI({ s <- sim(); st <- function(ok, t) tags$li(HTML(sprintf("%s %s", if (ok) "\u2705" else "\u274C", t)))
      af_card("The five checks", icon_txt = "\U0001F6A6", tags$ul(class = "af-list",
        st(!(isTRUE(input$sg_cont) && !isTRUE(input$sg_heldout)), "Baseline: the set was not used for tuning (or a fresh held-out slice was used)"),
        st(s$lo > 0, sprintf("Noise: interval excludes zero (SE \u2248 %.1f points at n = %d)", 100 * sqrt(0.21 / input$sg_n), input$sg_n)),
        st(!isTRUE(input$sg_grader), "Confounds: only one thing changed"),
        st(isTRUE(input$sg_heldout), "Reproduction: confirmed on a fresh held-out slice"),
        st(TRUE, "Error shift: compare per-category errors before reporting (manual step)")),
        tags$p(class = "af-muted", "The green dotted line is the true gain; the red dashed line is zero.")) })
  })

# ---------------------------------------------------------------- rater calibration
VIZ$rater_calib <- list(title = "Rater calibration: agreement, gold accuracy and rubric clarity",
  desc = "Five raters label 200 items on a 4-level rubric. Rubric ambiguity blurs the boundaries between levels for everyone; one rater can be biased or careless. Watch Fleiss' kappa and gold accuracy, and see where the confusion sits.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("rc_amb"), "Rubric ambiguity", 0, 1, 0.35, step = 0.05), sliderInput(ns("rc_bias"), "Rater 5 bias (levels upward)", 0, 1.5, 0.6, step = 0.1),
                                    sliderInput(ns("rc_care"), "Rater 4 carelessness (random labels)", 0, 0.8, 0.1, step = 0.05), numericInput(ns("rc_seed"), "Seed", 2)),
                             column(8, uiOutput(ns("rc_kpi")), fluidRow(column(6, plotlyOutput(ns("rc_acc"), height = "260px")), column(6, plotlyOutput(ns("rc_conf"), height = "260px"))))),
  server = function(input, output, session) {
    sim <- reactive({ set.seed(input$rc_seed); n <- 200; truth <- sample(1:4, n, TRUE, c(.35, .3, .2, .15))
      L <- sapply(1:5, function(r) { z <- truth + rnorm(n, if (r == 5) input$rc_bias else 0, 0.25 + 0.9 * input$rc_amb); x <- pmin(4, pmax(1, round(z)))
        if (r == 4) { m <- runif(n) < input$rc_care; x[m] <- sample(1:4, sum(m), TRUE) }; x })
      list(truth = truth, L = L) })
    output$rc_kpi <- renderUI({ s <- sim(); tab <- t(apply(s$L, 1, function(x) tabulate(x, 4))); nr <- 5
      P <- (rowSums(tab^2) - nr) / (nr * (nr - 1)); pj <- colSums(tab) / sum(tab); k <- (mean(P) - sum(pj^2)) / (1 - sum(pj^2))
      kpi_row(kpi(sprintf("%.2f", k), "Fleiss' kappa", if (k < 0.4) PAL$err else if (k < 0.6) PAL$warn else PAL$ok), kpi(sprintf("%.0f%%", 100 * mean(s$L == s$truth)), "accuracy on gold", GROUP_COL[["g5"]]),
              kpi(if (k < 0.6) "Revise rubric" else "Scale up", "next step", PAL$info)) })
    output$rc_acc <- renderPlotly({ s <- sim(); a <- colMeans(s$L == s$truth)
      plot_ly(x = paste("Rater", 1:5), y = a, type = "bar", marker = list(color = ifelse(a < 0.7, PAL$err, GROUP_COL[["g5"]])), text = sprintf("%.0f%%", 100 * a), textposition = "outside") %>%
        af_layout(yt = "accuracy on gold", title = "Per-rater accuracy", legend = FALSE) %>% layout(yaxis = list(range = c(0, 1))) })
    output$rc_conf <- renderPlotly({ s <- sim(); m <- table(factor(rep(s$truth, 5), 1:4), factor(as.vector(s$L), 1:4)); m <- m / rowSums(m)
      plot_ly(x = paste("labelled", 1:4), y = paste("true", 1:4), z = round(unclass(m), 2), type = "heatmap", colorscale = "Blues", showscale = FALSE, text = round(unclass(m), 2), texttemplate = "%{text}") %>%
        af_layout(title = "Where raters disagree", legend = FALSE) %>% layout(yaxis = list(autorange = "reversed")) })
  })

# ---------------------------------------------------------------- failure triage
VIZ$failure_triage <- list(title = "Failure triage: from transcripts to a prioritised eval backlog",
  desc = "Sample transcripts from production, see how each failure mechanism's rate and interval tighten as you read more, and rank mechanisms by frequency \u00D7 severity. The spec card shows what you would hand to the data team.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("ft_n"), "Transcripts read", 10, 600, 40, step = 10), selectInput(ns("ft_seg"), "Segment", c("All conversations" = "all", "Conversations over 10 turns" = "long", "Short conversations" = "short")),
                                    numericInput(ns("ft_seed"), "Seed", 5), uiOutput(ns("ft_pick"))),
                             column(8, plotlyOutput(ns("ft_rates"), height = "280px"), uiOutput(ns("ft_spec")))),
  server = function(input, output, session) {
    mech <- data.frame(m = c("Forgets an instruction given >6 turns earlier", "Wrong tool or malformed arguments", "Output format drift", "Unsupported confident claim", "Loops without escalating"),
                       short = c(0.02, 0.05, 0.06, 0.03, 0.01), long = c(0.14, 0.06, 0.07, 0.04, 0.05), sev = c(3, 4, 1, 4, 2), stringsAsFactors = FALSE)
    rates <- reactive({ set.seed(input$ft_seed); n <- input$ft_n; p <- switch(input$ft_seg, all = 0.6 * mech$short + 0.4 * mech$long, long = mech$long, short = mech$short)
      k <- rbinom(nrow(mech), n, p); ci <- t(mapply(wilson_ci, k, n)); data.frame(mech, k = k, n = n, rate = ci[, 1], lo = ci[, 2], hi = ci[, 3], prio = ci[, 1] * mech$sev) })
    output$ft_pick <- renderUI(selectInput(session$ns("ft_m"), "Write the spec for", mech$m, mech$m[1]))
    output$ft_rates <- renderPlotly({ r <- rates(); r <- r[order(r$prio), ]; y <- factor(r$m, levels = r$m)
      plot_ly(r, y = y) %>% add_segments(x = ~100 * lo, xend = ~100 * hi, yend = y, line = list(color = "#C7D2FE", width = 9), name = "95% Wilson interval") %>%
        add_markers(x = ~100 * rate, marker = list(size = ~8 + 4 * sev, color = ~sev, colorscale = list(c(0, "#FDE68A"), c(1, "#DC2626")), cmin = 1, cmax = 4), name = "rate (size = severity)", text = ~sprintf("%d of %d, severity %d, priority %.3f", k, n, sev, prio), hoverinfo = "text") %>%
        af_layout(xt = "% of transcripts", title = "Mechanisms ordered by priority (frequency \u00D7 severity)") %>% layout(yaxis = list(title = "")) })
    output$ft_spec <- renderUI({ r <- rates(); req(input$ft_m); x <- r[r$m == input$ft_m, ]
      af_card("Eval spec, ready to hand over", icon_txt = "\U0001F4E8", tags$pre(sprintf("definition:   %s\nmeasurement:  binary pass/fail per conversation, rubric-graded\nseverity:     %d of 4\nfrequency:    %.0f%% (95%% CI %.0f\u2013%.0f%%) from %d sampled (%s)\nnext step:    build a %d-conversation eval set, stratified by conversation length",
        x$m, x$sev, 100 * x$rate, 100 * x$lo, 100 * x$hi, x$n, c(all = "all conversations", long = "conversations over 10 turns", short = "short conversations")[[input$ft_seg]], min(1000, max(100, 50 * ceiling(30 / max(0.01, x$rate) / 50))))),
        if (x$hi - x$lo > 0.15) callout("The interval is wide: read more transcripts before committing engineering time.", "warn")) })
  })

# ---------------------------------------------------------------- LLM inference calculator
VIZ$llm_infer <- list(title = "LLM serving calculator: memory, TTFT, tokens per second and cost",
  desc = "Choose a model shape, precision, GPU and workload. The calculator estimates weight and KV memory, how many sequences fit, time to first token, decode speed per user and in aggregate, cost per million output tokens, and the effect of speculative decoding.",
  ui = function(ns) fluidRow(column(4, numericInput(ns("li_p"), "Parameters (B)", 70, min = 0.5), numericInput(ns("li_l"), "Layers", 80, min = 1), numericInput(ns("li_kvh"), "KV heads", 8, min = 1), numericInput(ns("li_hd"), "Head dimension", 128, min = 16),
                                    selectInput(ns("li_wb"), "Weight precision", c("bf16" = 2, "fp8 / int8" = 1, "int4" = 0.5), 2), selectInput(ns("li_kb"), "KV precision", c("bf16" = 2, "fp8" = 1), 2)),
                             column(4, numericInput(ns("li_ngpu"), "GPUs", 2, min = 1), numericInput(ns("li_mem"), "Memory per GPU (GB)", 80, min = 8), numericInput(ns("li_bw"), "Bandwidth per GPU (TB/s)", 3.35, min = 0.1, step = 0.05),
                                    numericInput(ns("li_tf"), "Dense TFLOPs per GPU (bf16)", 990, min = 10), numericInput(ns("li_cost"), "Cost per GPU-hour ($)", 2.5, min = 0, step = 0.1)),
                             column(4, sliderInput(ns("li_in"), "Prompt tokens", 100, 32000, 2000, step = 100), sliderInput(ns("li_out"), "Output tokens", 50, 4000, 400, step = 50), sliderInput(ns("li_conc"), "Concurrent sequences", 1, 256, 16),
                                    sliderInput(ns("li_alpha"), "Speculative acceptance \u03B1 (0 = off)", 0, 0.95, 0, step = 0.05)),
                             column(12, uiOutput(ns("li_kpi")), fluidRow(column(6, plotlyOutput(ns("li_mem_plot"), height = "260px")), column(6, plotlyOutput(ns("li_batch"), height = "260px"))))),
  server = function(input, output, session) {
    calc <- reactive({ P <- input$li_p * 1e9; wb <- as.numeric(input$li_wb); kb <- as.numeric(input$li_kb); G <- input$li_ngpu
      wgb <- P * wb / 1e9; kv_tok <- 2 * input$li_l * input$li_kvh * input$li_hd * kb; ctx <- input$li_in + input$li_out; kv_seq <- kv_tok * ctx / 1e9
      free <- G * input$li_mem * 0.9 - wgb; fit <- max(0, floor(free / kv_seq)); conc <- min(input$li_conc, max(1, fit))
      bw <- G * input$li_bw * 1e12; fl <- G * input$li_tf * 1e12 * 0.4
      ttft <- 2 * P * input$li_in / fl
      step <- (P * wb + conc * kv_tok * (input$li_in + input$li_out / 2)) / bw; step <- max(step, 2 * P * conc / fl)
      a <- input$li_alpha; spec <- if (a > 0) ((1 - a^5) / (1 - a)) / (1 + 4 * 0.05) else 1
      tps_user <- spec / step; agg <- conc * tps_user; cost <- G * input$li_cost / 3600 / agg * 1e6
      list(wgb = wgb, kv_seq = kv_seq, free = free, fit = fit, conc = conc, ttft = ttft, tps_user = tps_user, agg = agg, cost = cost, kv_tok = kv_tok, P = P, wb = wb, bw = bw, fl = fl) })
    output$li_kpi <- renderUI({ c1 <- calc()
      kpi_row(kpi(sprintf("%.0f GB", c1$wgb), "weights", PAL$info), kpi(sprintf("%.2f GB", c1$kv_seq), "KV per sequence", PAL$warn),
              kpi(if (c1$free <= 0) "does not fit" else c1$fit, "sequences that fit", if (c1$fit < input$li_conc) PAL$err else PAL$ok),
              kpi(sprintf("%.2f s", c1$ttft), "time to first token", GROUP_COL[["g6"]]), kpi(sprintf("%.0f tok/s", c1$tps_user), "per user", GROUP_COL[["g6"]]),
              kpi(sprintf("%.0f tok/s", c1$agg), "aggregate", PAL$ok), kpi(sprintf("$%.2f", c1$cost), "per 1M output tokens", PAL$mute)) })
    output$li_mem_plot <- renderPlotly({ c1 <- calc(); tot <- input$li_ngpu * input$li_mem; used_kv <- c1$conc * c1$kv_seq
      plot_ly(x = "GPU memory", y = c1$wgb, type = "bar", name = "weights", marker = list(color = PAL$info)) %>% add_bars(x = "GPU memory", y = used_kv, name = sprintf("KV for %d sequences", c1$conc), marker = list(color = PAL$warn)) %>%
        add_bars(x = "GPU memory", y = max(0, tot - c1$wgb - used_kv), name = "free", marker = list(color = "#E2E8F0")) %>% af_layout(yt = "GB") %>% layout(barmode = "stack") })
    output$li_batch <- renderPlotly({ c1 <- calc(); b <- 1:256
      st <- pmax((c1$P * c1$wb + b * c1$kv_tok * (input$li_in + input$li_out / 2)) / c1$bw, 2 * c1$P * b / c1$fl)
      plot_ly(x = b, y = b / st, type = "scatter", mode = "lines", name = "aggregate tok/s", line = list(color = PAL$ok, width = 3)) %>% add_lines(x = b, y = 1 / st, name = "per-user tok/s", yaxis = "y2", line = list(color = GROUP_COL[["g6"]], width = 3, dash = "dot")) %>%
        af_layout(xt = "concurrent sequences") %>% layout(yaxis2 = list(overlaying = "y", side = "right", title = "per user"),
          shapes = list(list(type = "line", x0 = c1$fit, x1 = c1$fit, yref = "paper", y0 = 0, y1 = 1, line = list(color = PAL$err, dash = "dash")))) })
  })
