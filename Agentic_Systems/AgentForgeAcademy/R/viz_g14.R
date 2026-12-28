# R/viz_g14.R — interactive visualisations for group 14 (MLOps & Production ML).

OP_COL <- "#7E22CE"

# ---------------------------------------------------------------- batch vs online + compression
VIZ$serve_cost <- list(title = "Batch or online, and what compression buys",
  desc = "Monthly cost of nightly batch scoring against an always-on online fleet, as the share of items ever requested changes. Below, the effect of precision on model size and latency.",
  ui = function(ns) fluidRow(column(4, numericInput(ns("sc_n"), "Items or users to score", 1e8, min = 1), numericInput(ns("sc_c"), "Cost per prediction ($)", 2e-6, min = 0, step = 1e-6),
                                    numericInput(ns("sc_fleet"), "Online fleet cost per hour ($)", 3, min = 0), sliderInput(ns("sc_share"), "Share of items actually requested", 0, 1, 0.05, step = 0.01),
                                    tags$hr(), numericInput(ns("sc_params"), "Model parameters (millions)", 350, min = 1), selectInput(ns("sc_prec"), "Precision", c("float32", "float16", "int8", "int4"), "int8")),
                             column(8, uiOutput(ns("sc_kpi")), plotlyOutput(ns("sc_plot"), height = "260px"), plotlyOutput(ns("sc_comp"), height = "200px"))),
  server = function(input, output, session) {
    cost <- function(s) c(batch = 30 * input$sc_n * input$sc_c, online = 30 * input$sc_n * s * input$sc_c + input$sc_fleet * 730)
    output$sc_kpi <- renderUI({ k <- cost(input$sc_share); be <- 1 - input$sc_fleet * 730 / (30 * input$sc_n * input$sc_c)
      kpi_row(kpi(sprintf("$%s", format(round(k[["batch"]]), big.mark = ",")), "batch per month", PAL$info), kpi(sprintf("$%s", format(round(k[["online"]]), big.mark = ",")), "online per month", OP_COL),
              kpi(if (be > 0) sprintf("%.0f%%", 100 * be) else "never", "break-even requested share", PAL$warn)) })
    output$sc_plot <- renderPlotly({ s <- seq(0, 1, 0.01); m <- t(vapply(s, cost, c(batch = 0, online = 0)))
      plot_ly(x = s) %>% add_lines(y = m[, "batch"], name = "batch", line = list(color = PAL$info, width = 3)) %>% add_lines(y = m[, "online"], name = "online", line = list(color = OP_COL, width = 3)) %>%
        af_layout(xt = "share of items requested", yt = "$ per month") %>% layout(shapes = list(list(type = "line", yref = "paper", y0 = 0, y1 = 1, x0 = input$sc_share, x1 = input$sc_share, line = list(dash = "dash", color = PAL$ink)))) })
    output$sc_comp <- renderPlotly({ b <- c(float32 = 4, float16 = 2, int8 = 1, int4 = 0.5); lat <- c(float32 = 1, float16 = 0.6, int8 = 0.4, int4 = 0.3); gb <- input$sc_params * 1e6 * b / 1e9
      plot_ly(x = names(b), y = gb, type = "bar", marker = list(color = ifelse(names(b) == input$sc_prec, OP_COL, "#E9D5FF")), text = sprintf("%.2f GB, ~%.0f%% latency", gb, 100 * lat), textposition = "outside") %>%
        af_layout(yt = "weights (GB)", legend = FALSE) })
  })

# ---------------------------------------------------------------- canary rollout + bandit
VIZ$rollout_sim <- list(title = "A canary rollout, and a bandit next to an A/B test",
  desc = "Left: a staged canary where the new version may be broken; the gate rolls back on breach. Right: 5,000 visitors split 50/50 (A/B) or allocated by Thompson sampling; the bandit sends more traffic to the better arm as it learns.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("ro_err"), "True error rate of the new version (%)", 0.5, 3, 1.4, step = 0.1), sliderInput(ns("ro_gate"), "Gate: max error rate (%)", 0.8, 2.5, 1.3, step = 0.1),
                                    tags$hr(), sliderInput(ns("ro_pa"), "Conversion of A (%)", 1, 10, 4, step = 0.1), sliderInput(ns("ro_pb"), "Conversion of B (%)", 1, 10, 4.8, step = 0.1), numericInput(ns("ro_seed"), "Seed", 3)),
                             column(8, fluidRow(column(6, plotlyOutput(ns("ro_canary"), height = "320px")), column(6, plotlyOutput(ns("ro_band"), height = "320px"))), uiOutput(ns("ro_kpi")))),
  server = function(input, output, session) {
    can <- reactive({ set.seed(input$ro_seed); st <- c(1, 5, 25, 50, 100); n <- st * 2000; e <- rbinom(length(n), n, input$ro_err / 100) / n
      fail <- which(e * 100 > input$ro_gate)[1]; list(st = st, e = e, fail = fail) })
    output$ro_canary <- renderPlotly({ c1 <- can(); k <- if (is.na(c1$fail)) length(c1$st) else c1$fail
      plot_ly(x = paste0(c1$st[1:k], "%"), y = 100 * c1$e[1:k], type = "bar", marker = list(color = ifelse(100 * c1$e[1:k] > input$ro_gate, PAL$err, OP_COL)), text = sprintf("%.2f%%", 100 * c1$e[1:k]), textposition = "outside") %>%
        af_layout(xt = "traffic stage", yt = "observed error %", title = if (is.na(c1$fail)) "Promoted" else sprintf("Rolled back at %d%%", c1$st[c1$fail]), legend = FALSE) %>%
        layout(xaxis = list(categoryorder = "array", categoryarray = paste0(c1$st, "%")), shapes = list(list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = input$ro_gate, y1 = input$ro_gate, line = list(color = PAL$err, dash = "dash")))) })
    band <- reactive({ set.seed(input$ro_seed); p <- c(input$ro_pa, input$ro_pb) / 100; n <- 5000; s <- f <- c(0, 0); share <- numeric(n); conv_ts <- 0
      for (t in 1:n) { k <- which.max(rbeta(2, 1 + s, 1 + f)); r <- runif(1) < p[k]; s[k] <- s[k] + r; f[k] <- f[k] + !r; conv_ts <- conv_ts + r; share[t] <- (s[2] + f[2]) / t }
      list(share = share, conv_ts = conv_ts, conv_ab = n * mean(p)) })
    output$ro_band <- renderPlotly({ b <- band()
      plot_ly(x = seq_along(b$share), y = 100 * b$share, type = "scatter", mode = "lines", line = list(color = OP_COL, width = 3), name = "bandit") %>% add_lines(x = c(1, 5000), y = c(50, 50), name = "A/B", line = list(color = PAL$mute, dash = "dot")) %>%
        af_layout(xt = "visitor", yt = "% of traffic to B", title = "Traffic allocation") })
    output$ro_kpi <- renderUI({ b <- band(); kpi_row(kpi(round(b$conv_ts), "conversions with Thompson sampling", OP_COL), kpi(round(b$conv_ab), "expected conversions with 50/50", PAL$mute),
      kpi(sprintf("%+.0f", b$conv_ts - b$conv_ab), "difference (regret saved)", PAL$ok)) })
  })

# ---------------------------------------------------------------- drift monitor
VIZ$drift_monitor <- list(title = "Drift monitor: inject a shift and watch the detectors",
  desc = "Ninety days of a production feature and model accuracy. Inject a covariate shift, a label shift or a concept drift from day 45, and compare what PSI (no labels needed) and accuracy (labels arrive after a delay) can see.",
  ui = function(ns) fluidRow(column(4, radioButtons(ns("dm_type"), "Shift from day 45", c("None" = "none", "Covariate: inputs move" = "cov", "Label: more positives" = "label", "Concept: relationship changes" = "concept"), "cov"),
                                    sliderInput(ns("dm_size"), "Shift size", 0.1, 2, 0.8, step = 0.1), sliderInput(ns("dm_delay"), "Label delay (days)", 0, 30, 14), sliderInput(ns("dm_psi"), "PSI alert threshold", 0.05, 0.5, 0.25, step = 0.05)),
                             column(8, uiOutput(ns("dm_kpi")), plotlyOutput(ns("dm_plot"), height = "340px"))),
  server = function(input, output, session) {
    sim <- reactive({ set.seed(17); days <- 1:90; edges <- qnorm(seq(0.1, 0.9, 0.1)); base <- table(cut(rnorm(20000), c(-Inf, edges, Inf))) / 20000
      out <- lapply(days, function(d) { on <- d >= 45 && input$dm_type != "none"; sh <- if (on) input$dm_size else 0
        x <- rnorm(800, if (input$dm_type == "cov") sh else 0); pr <- if (input$dm_type == "label" && on) min(0.9, 0.3 + 0.2 * sh) else 0.3
        y <- rbinom(800, 1, pr); x <- x + ifelse(input$dm_type == "label" & on, 0, 0) + 1.2 * y * (if (input$dm_type == "concept" && on) max(0, 1 - sh) else 1)
        a <- table(cut(x - 1.2 * 0.3, c(-Inf, edges, Inf))) / 800; a <- pmax(a, 1e-4); b <- pmax(base, 1e-4)
        acc <- mean((x > 0.6) == (y == 1)); c(psi = sum((a - b) * log(a / b)), acc = acc) })
      M <- do.call(rbind, out); data.frame(day = days, psi = M[, "psi"], acc = M[, "acc"]) })
    output$dm_plot <- renderPlotly({ s <- sim(); vis <- s$day <= 90 - input$dm_delay
      p1 <- plot_ly(s, x = ~day, y = ~psi, type = "scatter", mode = "lines", line = list(color = OP_COL, width = 2.5), name = "PSI (input feature)") %>%
        layout(shapes = list(list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = input$dm_psi, y1 = input$dm_psi, line = list(color = PAL$err, dash = "dash"))))
      p2 <- plot_ly(s[vis, ], x = ~day, y = ~acc, type = "scatter", mode = "lines", line = list(color = PAL$ok, width = 2.5), name = "accuracy (labelled so far)")
      subplot(p1, p2, nrows = 2, shareX = TRUE, titleY = FALSE) %>% af_layout(xt = "day") %>%
        layout(shapes = list(list(type = "line", x0 = 45, x1 = 45, yref = "paper", y0 = 0, y1 = 1, line = list(color = PAL$mute, dash = "dot")))) })
    output$dm_kpi <- renderUI({ s <- sim(); alert <- s$day[s$day >= 45 & s$psi > input$dm_psi][1]; base_acc <- mean(s$acc[s$day < 45]); late <- mean(s$acc[s$day >= 60])
      kpi_row(kpi(if (is.na(alert)) "no alert" else sprintf("day %d", alert), "first PSI alert", OP_COL), kpi(sprintf("%.1f%% \u2192 %.1f%%", 100 * base_acc, 100 * late), "accuracy before \u2192 after", if (late < base_acc - 0.03) PAL$err else PAL$ok),
              kpi(sprintf("day %d", 45 + input$dm_delay), "earliest day labels can confirm", PAL$mute)) })
  })

# ---------------------------------------------------------------- retraining policy
VIZ$retrain_policy <- list(title = "Retraining policy: schedule against triggers",
  desc = "Accuracy decays after each training and drops sharply at a market change on day 120. Compare a fixed schedule with a trigger on accuracy, and see the trade between retraining cost and accuracy lost.",
  ui = function(ns) fluidRow(column(4, radioButtons(ns("rp_pol"), "Policy", c("Every N days" = "sched", "When accuracy < floor" = "trig", "Never" = "never"), "sched"), sliderInput(ns("rp_n"), "N (days)", 3, 90, 30),
                                    sliderInput(ns("rp_floor"), "Accuracy floor", 0.75, 0.92, 0.86, step = 0.01), sliderInput(ns("rp_decay"), "Decay per day (accuracy points)", 0.01, 0.3, 0.08, step = 0.01),
                                    numericInput(ns("rp_cost"), "Cost per retrain (in accuracy-point-days)", 40, min = 0)),
                             column(8, uiOutput(ns("rp_kpi")), plotlyOutput(ns("rp_plot"), height = "320px"))),
  server = function(input, output, session) {
    sim <- reactive({ d <- 1:240; acc <- numeric(240); last <- 0; n <- 0; top <- 0.92
      for (t in d) { shock <- if (t >= 120 && last < 120) 0.07 else 0; a <- top - input$rp_decay / 100 * (t - last) - shock
        retr <- switch(input$rp_pol, sched = (t - last) >= input$rp_n, trig = a < input$rp_floor, never = FALSE)
        if (retr) { last <- t; n <- n + 1; a <- top }; acc[t] <- a }
      list(d = d, acc = acc, n = n) })
    output$rp_plot <- renderPlotly({ s <- sim(); plot_ly(x = s$d, y = 100 * s$acc, type = "scatter", mode = "lines", line = list(color = OP_COL, width = 2.5), name = "accuracy") %>%
      af_layout(xt = "day", yt = "accuracy %", legend = FALSE) %>% layout(shapes = list(list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = 100 * input$rp_floor, y1 = 100 * input$rp_floor, line = list(color = PAL$err, dash = "dash")),
        list(type = "line", x0 = 120, x1 = 120, yref = "paper", y0 = 0, y1 = 1, line = list(color = PAL$mute, dash = "dot")))) })
    output$rp_kpi <- renderUI({ s <- sim(); lost <- sum(pmax(0, 0.92 - s$acc)) * 100; tot <- lost + s$n * input$rp_cost
      kpi_row(kpi(s$n, "retrains in 240 days", OP_COL), kpi(sprintf("%.0f", lost), "accuracy-point-days lost", PAL$warn), kpi(sprintf("%.0f", tot), "total cost (lower is better)", PAL$info), kpi(sprintf("%.1f%%", 100 * mean(s$acc)), "mean accuracy", PAL$ok)) })
  })

# ---------------------------------------------------------------- MLOps maturity self-assessment
MM_Q <- list(
  list(area = "Data", q = "Data validation (schema, ranges, skew) runs automatically before training"),
  list(area = "Data", q = "Features come from a feature store with point-in-time joins"),
  list(area = "Model", q = "Experiments are tracked with code, data and parameters"),
  list(area = "Model", q = "Candidate models are validated against the champion automatically"),
  list(area = "Pipeline", q = "Training runs as an orchestrated pipeline, not a notebook"),
  list(area = "Pipeline", q = "Retraining is triggered automatically (schedule, drift or performance)"),
  list(area = "Pipeline", q = "Pipeline code has unit tests and is deployed by CI/CD"),
  list(area = "Release", q = "Models are registered with versions, stages and lineage"),
  list(area = "Release", q = "Releases use shadow or canary with automatic rollback"),
  list(area = "Monitor", q = "Input drift and prediction distributions are monitored"),
  list(area = "Monitor", q = "Accuracy is measured on production labels per slice"),
  list(area = "Monitor", q = "Alerts have owners and runbooks"))
VIZ$mlops_maturity <- list(title = "Where is your team? An MLOps maturity check",
  desc = "Answer twelve questions about one of your production models. The radar shows each area; the verdict maps your answers to Google Cloud's levels 0, 1 and 2, and the roadmap lists what to do next.",
  ui = function(ns) fluidRow(column(6, lapply(seq_along(MM_Q), function(i) radioButtons(ns(paste0("mm_", i)), HTML(sprintf("<b>%s.</b> %s", MM_Q[[i]]$area, MM_Q[[i]]$q)), c("No" = 0, "Partly / manual" = 0.5, "Yes, automated" = 1), 0, inline = TRUE))),
                             column(6, uiOutput(ns("mm_kpi")), plotlyOutput(ns("mm_radar"), height = "320px"), uiOutput(ns("mm_road")))),
  server = function(input, output, session) {
    a <- reactive(vapply(seq_along(MM_Q), function(i) as.numeric(input[[paste0("mm_", i)]] %||% 0), 0))
    output$mm_kpi <- renderUI({ x <- a(); lvl <- if (x[7] >= 1 && x[5] >= 1 && x[6] >= 1 && x[1] >= 1) 2 else if (x[5] >= 1 && x[6] >= 0.5 && x[4] >= 0.5) 1 else 0
      kpi_row(kpi(sprintf("Level %d", lvl), c("manual process", "pipeline automation", "CI/CD pipeline automation")[lvl + 1], OP_COL), kpi(sprintf("%.0f%%", 100 * mean(x)), "of practices in place", PAL$info)) })
    output$mm_radar <- renderPlotly({ x <- a(); ar <- vapply(MM_Q, `[[`, "", "area"); s <- tapply(x, factor(ar, levels = unique(ar)), mean)
      plot_ly(type = "scatterpolar", r = c(s, s[1]), theta = c(names(s), names(s)[1]), fill = "toself", line = list(color = OP_COL)) %>% layout(polar = list(radialaxis = list(range = c(0, 1))), showlegend = FALSE, paper_bgcolor = "rgba(0,0,0,0)", margin = list(l = 40, r = 40, t = 20, b = 20)) })
    output$mm_road <- renderUI({ x <- a(); gaps <- which(x < 1); if (!length(gaps)) return(callout("Every practice is automated: you are operating at level 2.", "ok"))
      pri <- c(5, 1, 3, 4, 6, 8, 10, 9, 11, 12, 2, 7); nxt <- head(pri[pri %in% gaps], 4)
      af_card("Next steps, in order", icon_txt = "\U0001F6E3", tags$ol(class = "af-list", lapply(nxt, function(i) tags$li(MM_Q[[i]]$q)))) })
  })
