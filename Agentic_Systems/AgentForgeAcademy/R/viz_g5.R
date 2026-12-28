# R/viz_g5.R — interactive visualisations for group 5 (Evaluation and Observability)

VIZ$passk <- list(title = "pass@k against pass^k",
  desc = "For a per-attempt success probability p, pass@k = 1 \u2212 (1 \u2212 p)<sup>k</sup> (at least one of k succeeds) rises with k, while pass^k = p<sup>k</sup> (all k succeed) falls. The gap is the difference between capability and reliability.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("pk_p"), "Per-attempt success p", 0.3, 0.99, 0.8, step = 0.01), sliderInput(ns("pk_k"), "Largest k", 2, 20, 10), uiOutput(ns("pk_kpi"))),
                             column(8, plotlyOutput(ns("pk_plot"), height = "360px"))),
  server = function(input, output, session) {
    output$pk_plot <- renderPlotly({ k <- 1:input$pk_k; p <- input$pk_p
      plot_ly(x = k) %>% add_lines(y = 1 - (1 - p)^k, name = "pass@k (capability)", line = list(color = PAL$ok, width = 3)) %>% add_lines(y = p^k, name = "pass^k (reliability)", line = list(color = PAL$err, width = 3)) %>%
        af_layout(xt = "k", yt = "probability") %>% layout(yaxis = list(range = c(0, 1), tickformat = ".0%")) })
    output$pk_kpi <- renderUI({ p <- input$pk_p; kpi_row(kpi(sprintf("%.0f%%", 100 * (1 - (1 - p)^5)), "pass@5", PAL$ok), kpi(sprintf("%.0f%%", 100 * p^5), "pass^5", PAL$err)) })
  })

VIZ$wilson <- list(title = "How many test cases do you need?",
  desc = "Wilson 95 % intervals for an observed success rate at different numbers of cases. Two versions are only clearly different when their intervals stop overlapping.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("wi_a"), "Version A observed success", 0.3, 0.99, 0.70, step = 0.01), sliderInput(ns("wi_b"), "Version B observed success", 0.3, 0.99, 0.80, step = 0.01),
                                    selectInput(ns("wi_n"), "Cases", c(20, 50, 100, 150, 300, 500, 1000), 150)),
                             column(8, plotlyOutput(ns("wi_plot"), height = "340px"), uiOutput(ns("wi_note")))),
  server = function(input, output, session) {
    w <- function(p, n, z = 1.96) { d <- 1 + z^2 / n; c0 <- (p + z^2 / (2 * n)) / d; h <- z * sqrt(p * (1 - p) / n + z^2 / (4 * n^2)) / d; c(c0 - h, c0 + h) }
    output$wi_plot <- renderPlotly({ ns_ <- c(20, 50, 100, 150, 300, 500, 1000)
      d <- do.call(rbind, lapply(ns_, function(n) data.frame(n = n, v = c("A", "B"), p = c(input$wi_a, input$wi_b), lo = c(w(input$wi_a, n)[1], w(input$wi_b, n)[1]), hi = c(w(input$wi_a, n)[2], w(input$wi_b, n)[2]))))
      d$x <- paste(d$n, "cases"); d$x <- factor(d$x, levels = paste(ns_, "cases"))
      plot_ly(d, x = ~x, y = ~p, color = ~v, colors = c(SERIES[1], SERIES[2]), type = "scatter", mode = "markers", marker = list(size = 10),
              error_y = list(type = "data", symmetric = FALSE, array = d$hi - d$p, arrayminus = d$p - d$lo)) %>% af_layout(yt = "success rate with 95 % interval") %>% layout(yaxis = list(tickformat = ".0%")) })
    output$wi_note <- renderUI({ n <- as.numeric(input$wi_n); a <- w(input$wi_a, n); b <- w(input$wi_b, n); ov <- a[1] <= b[2] && b[1] <= a[2]
      callout(sprintf("At %d cases: A %.0f%% [%.0f\u2013%.0f], B %.0f%% [%.0f\u2013%.0f]. %s", n, 100 * input$wi_a, 100 * a[1], 100 * a[2], 100 * input$wi_b, 100 * b[1], 100 * b[2],
                      if (ov) "The intervals overlap: you cannot yet say B is better." else "The intervals do not overlap: the difference is clear."), if (ov) "tip" else "ok") })
  })

VIZ$kappa <- list(title = "Judge agreement: accuracy can lie, kappa does not",
  desc = "Fill in the confusion matrix of judge verdicts against your labels. Watch observed agreement and Cohen's kappa \u2014 especially when most items are 'pass'.",
  ui = function(ns) fluidRow(column(4, tags$b("Human pass / judge pass"), numericInput(ns("ka_pp"), NULL, 40, min = 0), tags$b("Human pass / judge fail"), numericInput(ns("ka_pf"), NULL, 6, min = 0),
                                    tags$b("Human fail / judge pass"), numericInput(ns("ka_fp"), NULL, 8, min = 0), tags$b("Human fail / judge fail"), numericInput(ns("ka_ff"), NULL, 6, min = 0),
                                    actionButton(ns("ka_lazy"), "Show a lazy judge that always says pass", class = "af-btn-ghost")),
                             column(8, uiOutput(ns("ka_kpi")), plotlyOutput(ns("ka_plot"), height = "320px"))),
  server = function(input, output, session) {
    observeEvent(input$ka_lazy, { updateNumericInput(session, "ka_pp", value = 54); updateNumericInput(session, "ka_pf", value = 0); updateNumericInput(session, "ka_fp", value = 6); updateNumericInput(session, "ka_ff", value = 0) })
    m <- reactive(matrix(c(input$ka_pp, input$ka_fp, input$ka_pf, input$ka_ff), 2, dimnames = list(human = c("pass", "fail"), judge = c("pass", "fail"))))
    output$ka_kpi <- renderUI({ x <- m(); n <- sum(x); po <- sum(diag(x)) / n; pe <- sum(rowSums(x) * colSums(x)) / n^2; k <- if (pe == 1) 1 else (po - pe) / (1 - pe)
      kpi_row(kpi(sprintf("%.0f%%", 100 * po), "observed agreement", GROUP_COL[["g5"]]), kpi(sprintf("%.2f", k), "Cohen's kappa", if (k >= 0.6) PAL$ok else if (k >= 0.4) PAL$warn else PAL$err,
              if (k >= 0.8) "almost perfect" else if (k >= 0.6) "substantial" else if (k >= 0.4) "moderate" else "poor: do not trust"), kpi(n, "labelled items", PAL$mute)) })
    output$ka_plot <- renderPlotly({ x <- m(); plot_ly(x = colnames(x), y = rownames(x), z = x, type = "heatmap", colorscale = list(c(0, "#FFFBEB"), c(1, "#B45309")), text = x, texttemplate = "%{text}", showscale = FALSE) %>%
      af_layout(xt = "judge", yt = "human", legend = FALSE) %>% layout(yaxis = list(autorange = "reversed")) })
  })

VIZ$pareto <- list(title = "Failure Pareto chart",
  desc = "Enter the failure categories you tagged and their counts. Bars are counts, the line is the cumulative share; the categories left of the 80 % line are the vital few to fix first.",
  ui = function(ns) fluidRow(column(4, textAreaInput(ns("pa_txt"), "Category: count", "bad arguments: 23\nmissing context: 17\nwrong tool: 9\nloop or stuck: 6\nhallucinated fact: 5\ngave up early: 3\npolicy violation: 2\nenvironment error: 2", rows = 9, width = "100%")),
                             column(8, plotlyOutput(ns("pa_plot"), height = "360px"), uiOutput(ns("pa_note")))),
  server = function(input, output, session) {
    d <- reactive({ l <- strsplit(strsplit(input$pa_txt %||% "", "\n")[[1]], ":"); l <- Filter(function(x) length(x) == 2, l)
      x <- data.frame(c = trimws(vapply(l, `[`, "", 1)), n = suppressWarnings(as.numeric(vapply(l, `[`, "", 2))), stringsAsFactors = FALSE); x <- x[!is.na(x$n) & x$n > 0, ]; req(nrow(x) > 0)
      x <- x[order(-x$n, x$c), ]; x$cum <- cumsum(x$n) / sum(x$n); x })
    output$pa_plot <- renderPlotly({ x <- d(); f <- factor(x$c, levels = x$c)
      plot_ly() %>% add_bars(x = f, y = x$n, name = "failures", marker = list(color = ifelse(c(TRUE, head(x$cum, -1) < 0.8), GROUP_COL[["g5"]], "#FCD34D"))) %>%
        add_lines(x = f, y = x$cum, name = "cumulative share", yaxis = "y2", line = list(color = PAL$ink, width = 3)) %>%
        add_lines(x = f, y = rep(0.8, nrow(x)), name = "80 %", yaxis = "y2", line = list(color = PAL$err, dash = "dot")) %>%
        af_layout(yt = "failures") %>% layout(yaxis2 = list(overlaying = "y", side = "right", range = c(0, 1.05), tickformat = ".0%", showgrid = FALSE)) })
    output$pa_note <- renderUI({ x <- d(); k <- which(x$cum >= 0.8)[1]; callout(sprintf("Fix first: %s. These %d of %d categories explain %.0f%% of failures.", paste(x$c[seq_len(k)], collapse = ", "), k, nrow(x), 100 * x$cum[k]), "tip") })
  })

TRACE_DEMO <- data.frame(name = c("agent run", "plan (LLM)", "search_orders (tool)", "read_policy (tool)", "decide (LLM)", "refund_order (tool)", "reply (LLM)"),
                         kind = c("run", "llm", "tool", "tool", "llm", "tool", "llm"), start = c(0, 0.05, 1.6, 1.6, 2.9, 4.8, 6.1), end = c(7.9, 1.55, 2.4, 2.8, 4.7, 6.0, 7.8),
                         tokens = c(0, 2600, 0, 0, 4100, 0, 4800), stringsAsFactors = FALSE)
VIZ$trace <- list(title = "Trace waterfall and latency tail",
  desc = "A sample trace drawn as a waterfall: each bar is a span. Tools that run in parallel overlap. Below, simulate many requests to see why p95 differs from the mean.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("tr_slow"), "Chance a tool call is slow (\u00D7 6)", 0, 0.3, 0.05, step = 0.01), sliderInput(ns("tr_n"), "Requests to simulate", 100, 5000, 1000, step = 100), uiOutput(ns("tr_kpi"))),
                             column(8, plotlyOutput(ns("tr_plot"), height = "280px"), plotlyOutput(ns("tr_hist"), height = "240px"))),
  server = function(input, output, session) {
    output$tr_plot <- renderPlotly({ d <- TRACE_DEMO; d$name <- factor(d$name, levels = rev(d$name)); cols <- c(run = "#94A3B8", llm = SERIES[6], tool = SERIES[5])
      plot_ly(d, y = ~name, x = ~(end - start), base = ~start, type = "bar", orientation = "h", marker = list(color = unname(cols[d$kind])),
              text = ~ifelse(tokens > 0, paste(format(tokens, big.mark = ","), "tokens"), ""), textposition = "inside", hovertemplate = "%{y}: %{base:.2f}s \u2192 %{x:.2f}s long<extra></extra>") %>%
        af_layout(xt = "seconds since the request arrived", legend = FALSE) })
    sim <- reactive({ set.seed(3); n <- input$tr_n; base <- 1.5 + 1.8 + 1.6 + rexp(n, 2); slow <- matrix(runif(n * 3) < input$tr_slow, n); tool <- rowSums(ifelse(slow, 6, 1) * matrix(rexp(n * 3, 1.4), n)); base + tool })
    output$tr_hist <- renderPlotly({ v <- sim(); plot_ly(x = v, type = "histogram", nbinsx = 60, marker = list(color = GROUP_COL[["g5"]])) %>%
      add_lines(x = rep(quantile(v, 0.95), 2), y = c(0, length(v) / 8), name = "p95", line = list(color = PAL$err, dash = "dash"), inherit = FALSE) %>% af_layout(xt = "request latency (s)", yt = "requests") })
    output$tr_kpi <- renderUI({ v <- sim(); kpi_row(kpi(sprintf("%.1f s", mean(v)), "mean", GROUP_COL[["g5"]]), kpi(sprintf("%.1f s", quantile(v, 0.5)), "p50", PAL$ok), kpi(sprintf("%.1f s", quantile(v, 0.95)), "p95", PAL$err)) })
  })

VIZ$ab <- list(title = "A/B test sizing",
  desc = "How many conversations per arm you need to detect a change in success rate, for a two-sided test. Small lifts need a lot of traffic; that is why offline evals come first.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("ab_p"), "Current success rate", 0.3, 0.95, 0.70, step = 0.01), sliderInput(ns("ab_l"), "Smallest lift worth detecting (points)", 1, 20, 5),
                                    radioButtons(ns("ab_pow"), "Power", c("80 %" = 0.8, "90 %" = 0.9), 0.8, inline = TRUE), numericInput(ns("ab_day"), "Conversations per day (both arms)", 2000, min = 10), uiOutput(ns("ab_kpi"))),
                             column(8, plotlyOutput(ns("ab_plot"), height = "360px"))),
  server = function(input, output, session) {
    nfun <- function(p1, p2, pw) ceiling((qnorm(0.975) + qnorm(pw))^2 * (p1 * (1 - p1) + p2 * (1 - p2)) / (p1 - p2)^2)
    output$ab_plot <- renderPlotly({ l <- 1:20; p <- input$ab_p; n <- vapply(l, function(x) nfun(p, min(0.999, p + x / 100), as.numeric(input$ab_pow)), 1)
      plot_ly(x = l, y = n, type = "scatter", mode = "lines+markers", line = list(color = GROUP_COL[["g5"]], width = 3)) %>% af_layout(xt = "lift (percentage points)", yt = "conversations per arm (log)", legend = FALSE) %>% layout(yaxis = list(type = "log")) })
    output$ab_kpi <- renderUI({ p <- input$ab_p; n <- nfun(p, min(0.999, p + input$ab_l / 100), as.numeric(input$ab_pow)); days <- ceiling(2 * n / input$ab_day)
      kpi_row(kpi(format(n, big.mark = ","), "per arm", GROUP_COL[["g5"]]), kpi(days, "days of traffic", if (days <= 14) PAL$ok else PAL$warn)) })
  })
