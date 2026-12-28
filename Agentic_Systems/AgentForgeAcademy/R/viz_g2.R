# R/viz_g2.R — interactive visualisations for group 2 (Agent Architectures)

VIZ$agent_sim <- list(title = "Agent loop simulator: success, steps and cost",
  desc = "Simulates 2,000 runs of an agent that needs <i>n</i> successful tool steps. Each tool call fails with some probability; a failed call is retried up to your limit; the run stops at the step budget. Input cost grows each step because the history is re-sent (optionally compacted). Change the settings and watch the success rate and the cost distribution.",
  ui = function(ns) fluidRow(
    column(4, sliderInput(ns("as_n"), "Tool steps the task needs", 1, 15, 5), sliderInput(ns("as_fail"), "Chance a tool call fails", 0, 0.5, 0.15, step = 0.01),
              sliderInput(ns("as_retry"), "Retries per step", 0, 3, 1), sliderInput(ns("as_max"), "Step budget (max model calls)", 2, 30, 10),
              sliderInput(ns("as_tok"), "Tokens added to the history per step", 200, 4000, 1200, step = 100), checkboxInput(ns("as_compact"), "Compact the history (keep the last 3 steps in full)", FALSE),
              numericInput(ns("as_price"), "Price per million input tokens ($)", 3, min = 0.1, step = 0.5)),
    column(8, uiOutput(ns("as_kpi")), plotlyOutput(ns("as_hist"), height = "300px"), plotlyOutput(ns("as_cost"), height = "260px"))),
  server = function(input, output, session) {
    sim <- reactive({
      set.seed(7); n <- input$as_n; pf <- input$as_fail; R <- input$as_retry; M <- input$as_max; tk <- input$as_tok; base <- 1500
      runs <- replicate(2000, { calls <- 0; done <- 0; hist <- base; cost_tok <- 0; ok <- TRUE
        while (done < n) { tries <- 0; success <- FALSE
          while (!success && tries <= R) { if (calls >= M) { ok <- FALSE; break }
            calls <- calls + 1; tries <- tries + 1; cost_tok <- cost_tok + hist; hist <- if (isTRUE(input$as_compact)) min(hist + tk, base + 3 * tk) else hist + tk; success <- runif(1) > pf }
          if (!ok) break; if (!success) { ok <- FALSE; break }; done <- done + 1 }
        if (ok && calls < M) { calls <- calls + 1; cost_tok <- cost_tok + hist }
        c(ok = ok, calls = calls, tok = cost_tok) })
      data.frame(ok = as.logical(runs["ok", ]), calls = runs["calls", ], cost = runs["tok", ] / 1e6 * (input$as_price %||% 3))
    })
    output$as_kpi <- renderUI({ d <- sim()
      kpi_row(kpi(sprintf("%.1f%%", 100 * mean(d$ok)), "runs that finish", if (mean(d$ok) >= 0.9) PAL$ok else PAL$warn), kpi(sprintf("%.1f", mean(d$calls)), "model calls per run", GROUP_COL[["g2"]]),
              kpi(sprintf("$%.4f", mean(d$cost)), "average cost per run", PAL$warn), kpi(sprintf("$%.4f", mean(d$cost) / max(mean(d$ok), 1e-9)), "cost per successful run", PAL$err)) })
    output$as_hist <- renderPlotly({ d <- sim(); tb <- as.data.frame(table(calls = d$calls, ok = ifelse(d$ok, "finished", "stopped by budget or failure")))
      plot_ly(tb, x = ~calls, y = ~Freq, color = ~ok, colors = c(PAL$ok, PAL$err), type = "bar") %>% af_layout(xt = "model calls used", yt = "runs (of 2,000)") %>% layout(barmode = "stack") })
    output$as_cost <- renderPlotly({ d <- sim(); plot_ly(d, x = ~cost, type = "histogram", nbinsx = 40, marker = list(color = GROUP_COL[["g2"]])) %>% af_layout(xt = "cost per run ($)", yt = "runs", legend = FALSE) })
  })

VIZ$pattern_picker <- list(title = "Pattern picker",
  desc = "Answer five questions about your task. The picker recommends the simplest pattern that fits and shows how the candidates compare on predictability, latency and cost (relative scores, 1 = best).",
  ui = function(ns) fluidRow(
    column(5, radioButtons(ns("pp1"), "Can you write the steps down in advance?", c("Yes, always the same" = "fixed", "They depend on the input type" = "type", "They depend on what tools return" = "dynamic"), "fixed"),
              radioButtons(ns("pp2"), "Can sub-tasks run independently?", c("No" = "no", "Yes" = "yes"), "no", inline = TRUE),
              radioButtons(ns("pp3"), "Are there clear, checkable quality criteria?", c("No" = "no", "Yes" = "yes"), "no", inline = TRUE),
              radioButtons(ns("pp4"), "How strict is the latency budget?", c("Strict (under 2 s)" = "strict", "Relaxed" = "relaxed"), "relaxed", inline = TRUE),
              radioButtons(ns("pp5"), "How costly is a wrong answer?", c("Low" = "low", "High" = "high"), "low", inline = TRUE)),
    column(7, uiOutput(ns("pp_rec")), plotlyOutput(ns("pp_plot"), height = "330px"))),
  server = function(input, output, session) {
    rec <- reactive({
      p <- c(input$pp1, input$pp2, input$pp3, input$pp4, input$pp5)
      main <- switch(p[1], fixed = "Prompt chain", type = "Router", dynamic = if (p[2] == "yes") "Orchestrator-worker" else "Agent (ReAct or planner-executor)")
      extra <- c(if (p[2] == "yes" && p[1] != "dynamic") "add parallel sections for independent sub-tasks", if (p[3] == "yes") "wrap the output in an evaluator-optimizer loop (max 2 rounds)",
                 if (p[4] == "strict" && grepl("Agent|Orchestrator", main)) "the latency budget argues against autonomy: try a router with a fast model first",
                 if (p[5] == "high") "add a gate (schema, policy, verifier) and human approval before side effects")
      list(main = main, extra = extra)
    })
    output$pp_rec <- renderUI({ r <- rec(); tagList(tags$div(class = "af-kpi", style = sprintf("--kc:%s;max-width:none;", GROUP_COL[["g2"]]), tags$div(class = "af-kpi-l", "Start with"), tags$div(class = "af-kpi-v", r$main)),
      if (length(r$extra)) tags$ul(class = "af-list", lapply(r$extra, function(x) tags$li(tools::toTitleCase(substr(x, 1, 1)), substring(x, 2)))) else callout("Nothing else needed: keep it simple.", "ok")) })
    output$pp_plot <- renderPlotly({
      d <- data.frame(pattern = c("Chain", "Router", "Parallel", "Orchestrator", "Evaluator loop", "Agent"), Predictability = c(1, 1.5, 1.5, 3, 2.5, 4.5), Latency = c(2.5, 1.5, 1.5, 3.5, 4, 4.5), Cost = c(2, 1.5, 3, 3.5, 3.5, 4.5))
      plot_ly(d, x = ~pattern, y = ~Predictability, type = "bar", name = "Unpredictability", marker = list(color = SERIES[1])) %>% add_bars(y = ~Latency, name = "Latency", marker = list(color = SERIES[3])) %>%
        add_bars(y = ~Cost, name = "Cost", marker = list(color = SERIES[4])) %>% af_layout(yt = "relative score (lower is better)") %>% layout(barmode = "group") })
  })

VIZ$planning_decay <- list(title = "Why long tasks fail, and what fixes it",
  desc = "Task success against the number of dependent steps for three designs: a plain loop (p<sup>n</sup>), one retry per step, and a critic that catches a share of failures and retries. The dotted line is your reliability target.",
  ui = function(ns) fluidRow(
    column(4, sliderInput(ns("pd_p"), "Per-step success p", 0.7, 0.995, 0.95, step = 0.005), sliderInput(ns("pd_c"), "Share of failures the critic catches", 0, 1, 0.8, step = 0.05),
              sliderInput(ns("pd_t"), "Reliability target", 0.5, 0.99, 0.8, step = 0.01), sliderInput(ns("pd_n"), "Longest task to show (steps)", 10, 100, 40, step = 5), uiOutput(ns("pd_kpi"))),
    column(8, plotlyOutput(ns("pd_plot"), height = "420px"))),
  server = function(input, output, session) {
    vals <- reactive({ p <- input$pd_p; c <- input$pd_c; n <- 1:input$pd_n
      list(n = n, plain = p^n, retry = (1 - (1 - p)^2)^n, critic = (p + (1 - p) * c * p)^n, p = p, c = c) })
    output$pd_plot <- renderPlotly({ v <- vals()
      plot_ly(x = v$n) %>% add_lines(y = v$plain, name = "plain loop", line = list(color = PAL$err, width = 3)) %>% add_lines(y = v$retry, name = "one blind retry", line = list(color = PAL$warn, width = 3)) %>%
        add_lines(y = v$critic, name = "critic + retry", line = list(color = PAL$ok, width = 3)) %>% add_lines(y = rep(input$pd_t, length(v$n)), name = "target", line = list(color = "#64748B", dash = "dot")) %>%
        af_layout(xt = "dependent steps in the task", yt = "chance the whole task succeeds") %>% layout(yaxis = list(range = c(0, 1), tickformat = ".0%")) })
    output$pd_kpi <- renderUI({ v <- vals(); t <- input$pd_t; f <- function(q) if (q >= 1) Inf else floor(log(t) / log(q))
      kpi_row(kpi(f(v$p), "steps within target, plain", PAL$err), kpi(f(v$p + (1 - v$p) * v$c * v$p), "steps within target, with critic", PAL$ok)) })
  })

VIZ$multiagent_cost <- list(title = "Single agent or supervisor with specialists?",
  desc = "A simple cost and latency model. The single agent does all sub-tasks in sequence with one growing context. The supervisor design pays for planning, merging and hand-offs, but runs workers in parallel with smaller contexts. Quality gain is your estimate from an evaluation.",
  ui = function(ns) fluidRow(
    column(4, sliderInput(ns("ma_k"), "Sub-tasks (workers)", 1, 8, 3), sliderInput(ns("ma_tok"), "Tokens per sub-task", 1000, 20000, 6000, step = 500),
              sliderInput(ns("ma_ctx"), "Shared context every agent must read (tokens)", 0, 20000, 4000, step = 500), sliderInput(ns("ma_h"), "Hand-offs per task", 0, 12, 6),
              sliderInput(ns("ma_q1"), "Single-agent quality (eval score)", 0.3, 1, 0.75, step = 0.01), sliderInput(ns("ma_q2"), "Multi-agent quality (eval score)", 0.3, 1, 0.80, step = 0.01),
              numericInput(ns("ma_price"), "Blended price per million tokens ($)", 4, min = 0.1, step = 0.5)),
    column(8, uiOutput(ns("ma_kpi")), plotlyOutput(ns("ma_plot"), height = "340px"))),
  server = function(input, output, session) {
    m <- reactive({ k <- input$ma_k; t <- input$ma_tok; s <- input$ma_ctx; h <- input$ma_h; pr <- input$ma_price %||% 4
      single_tok <- sum(s + (0:(k - 1)) * t + t)                              # one context that keeps growing
      multi_tok <- (s + 1500) + k * (s / 2 + t) + (s + k * 800 + 1500) + h * 1200   # plan + workers + merge + hand-offs
      list(single = single_tok / 1e6 * pr, multi = multi_tok / 1e6 * pr, single_lat = k * t / 60, multi_lat = t / 60 + 2 * 1500 / 60 + h * 2,
           q1 = input$ma_q1, q2 = input$ma_q2) })
    output$ma_kpi <- renderUI({ v <- m(); better <- (v$q2 / v$multi) > (v$q1 / v$single)
      tagList(kpi_row(kpi(sprintf("$%.3f", v$single), "single agent per task", SERIES[1]), kpi(sprintf("$%.3f", v$multi), "supervisor design per task", SERIES[2]),
                      kpi(sprintf("%.2f / %.2f", v$q1 / v$single, v$q2 / v$multi), "quality per $ (single / multi)", if (better) PAL$ok else PAL$warn)),
              callout(if (better) "On these numbers the supervisor design gives more quality per dollar." else "On these numbers the single agent gives more quality per dollar: keep it simple unless latency or specialist tools force a split.", if (better) "ok" else "tip")) })
    output$ma_plot <- renderPlotly({ v <- m(); d <- data.frame(design = c("Single agent", "Supervisor + workers"), cost = c(v$single, v$multi), latency = c(v$single_lat, v$multi_lat))
      plot_ly(d, x = ~design, y = ~cost, type = "bar", name = "cost per task ($)", marker = list(color = c(SERIES[1], SERIES[2]))) %>%
        add_trace(y = ~latency, name = "latency (s, right axis, rough)", yaxis = "y2", type = "scatter", mode = "markers", marker = list(size = 16, color = PAL$warn, symbol = "diamond")) %>%
        af_layout(yt = "$ per task") %>% layout(yaxis2 = list(overlaying = "y", side = "right", title = "seconds", showgrid = FALSE)) })
  })

FRAMEWORKS <- data.frame(name = c("LangGraph", "OpenAI Agents SDK", "Claude Agent SDK", "Google ADK", "Microsoft Agent Framework", "CrewAI", "Pydantic AI", "Mastra"),
  lang = c("Python, JS", "Python, TS", "Python, TS", "Python, Java, Go", ".NET, Python", "Python", "Python", "TypeScript"),
  durable = c(5, 2, 3, 3, 4, 2, 2, 3), multi = c(5, 4, 3, 4, 4, 5, 2, 3), light = c(2, 5, 3, 3, 2, 4, 5, 4), files = c(2, 3, 5, 2, 2, 1, 1, 2), provider_free = c(5, 3, 2, 3, 4, 4, 5, 5), stringsAsFactors = FALSE)
VIZ$framework_pick <- list(title = "Framework chooser",
  desc = "Weight what matters to you; frameworks are ranked by a weighted score of rough 1\u20135 ratings drawn from the 2026 comparisons cited in this topic (Wells, 2026; LangChain, 2026). Treat it as a starting point, then build a spike.",
  ui = function(ns) fluidRow(
    column(4, sliderInput(ns("fw_d"), "Durable state, crash recovery, human-in-the-loop", 0, 5, 4), sliderInput(ns("fw_m"), "Multi-agent coordination", 0, 5, 3),
              sliderInput(ns("fw_l"), "Minimal abstraction", 0, 5, 3), sliderInput(ns("fw_f"), "Works on files, shell and code", 0, 5, 2), sliderInput(ns("fw_p"), "Provider independence", 0, 5, 3)),
    column(8, plotlyOutput(ns("fw_plot"), height = "380px"))),
  server = function(input, output, session) {
    output$fw_plot <- renderPlotly({ w <- c(input$fw_d, input$fw_m, input$fw_l, input$fw_f, input$fw_p); d <- FRAMEWORKS
      d$score <- as.numeric(as.matrix(d[, c("durable", "multi", "light", "files", "provider_free")]) %*% w) / max(1, sum(w)); d <- d[order(d$score), ]
      plot_ly(d, x = ~score, y = ~factor(name, levels = name), type = "bar", orientation = "h", text = ~lang, textposition = "inside", marker = list(color = GROUP_COL[["g2"]])) %>%
        af_layout(xt = "weighted score (1\u20135)", legend = FALSE) %>% layout(xaxis = list(range = c(0, 5))) })
  })
