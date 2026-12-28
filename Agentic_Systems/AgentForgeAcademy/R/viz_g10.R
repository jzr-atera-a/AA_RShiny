# R/viz_g10.R — interactive visualisations for group 10 (Frameworks in Action) and the Notebook Builder case study.

# ---------------------------------------------------------------- framework comparison
FW_SCORES <- matrix(c(5,2,3,5,3, 3,4,4,2,3, 4,4,3,3,4, 3,3,4,2,4, 4,5,5,4,5, 4,4,4,4,4), ncol = 5, byrow = TRUE,
  dimnames = list(c("Raw SDK", "AutoGen 0.4", "CrewAI", "Semantic Kernel", "Agent Framework 1.0", "LangChain 1.x"), c("Control", "Multi-agent", "Enterprise", "Simplicity", "Ecosystem")))
FW_STATUS <- c("Raw SDK" = "active", "AutoGen 0.4" = "maintenance", "CrewAI" = "active", "Semantic Kernel" = "maintenance", "Agent Framework 1.0" = "active", "LangChain 1.x" = "active")
VIZ$fw_compare <- list(title = "Which framework fits your project?",
  desc = "Weight what matters to you. Scores (1\u20135) are an AgentForge assessment for orientation, not a benchmark. Frameworks in maintenance mode get bug fixes only, so they are excluded by default.",
  ui = function(ns) fluidRow(column(4, lapply(colnames(FW_SCORES), function(k) sliderInput(ns(paste0("fw_", k)), paste("Weight:", k), 0, 5, 3, step = 1)),
                                    checkboxInput(ns("fw_ex"), "Exclude maintenance-mode frameworks", TRUE)),
                             column(8, plotlyOutput(ns("fw_radar"), height = "330px"), plotlyOutput(ns("fw_rank"), height = "240px"))),
  server = function(input, output, session) {
    w <- reactive(vapply(colnames(FW_SCORES), function(k) as.numeric(input[[paste0("fw_", k)]] %||% 3), 1))
    output$fw_radar <- renderPlotly({ p <- plot_ly(type = "scatterpolar", fill = "toself")
      for (i in seq_len(nrow(FW_SCORES))) p <- p %>% add_trace(r = c(FW_SCORES[i, ], FW_SCORES[i, 1]), theta = c(colnames(FW_SCORES), colnames(FW_SCORES)[1]), name = rownames(FW_SCORES)[i],
                                                             line = list(color = SERIES[i]), opacity = if (FW_STATUS[i] == "maintenance") 0.35 else 0.75)
      p %>% layout(polar = list(radialaxis = list(range = c(0, 5))), paper_bgcolor = "rgba(0,0,0,0)", margin = list(l = 40, r = 40, t = 20, b = 20), legend = list(orientation = "h")) })
    output$fw_rank <- renderPlotly({ ww <- w(); if (sum(ww) == 0) ww[] <- 1; s <- as.vector(FW_SCORES %*% (ww / sum(ww))); names(s) <- rownames(FW_SCORES)
      if (isTRUE(input$fw_ex)) s <- s[FW_STATUS[names(s)] != "maintenance"]; s <- sort(s)
      plot_ly(x = s, y = factor(names(s), levels = names(s)), type = "bar", orientation = "h", marker = list(color = c(rep("#CBD5E1", length(s) - 1), GROUP_COL[["g10"]])),
              text = sprintf("%.2f", s), textposition = "outside") %>% af_layout(xt = "weighted score", legend = FALSE) %>% layout(xaxis = list(range = c(0, 5.5))) })
  })

# ---------------------------------------------------------------- behavior tree simulator
BT_NODES <- list(
  root = list(label = "Selector ?", type = "sel", kids = c("seq1", "seq2", "esc"), x = 480, y = 40),
  seq1 = list(label = "Sequence \u2192 known intent", type = "seq", kids = c("c1", "a1"), x = 160, y = 140),
  seq2 = list(label = "Sequence \u2192 ask the LLM", type = "seq", kids = c("c2", "a2", "c3"), x = 530, y = 140),
  esc  = list(label = "Action: escalate", type = "act", key = "escalate", x = 870, y = 140),
  c1 = list(label = "Intent known?", type = "cond", key = "intent", x = 80, y = 250), a1 = list(label = "Answer from KB", type = "act", key = "kb", x = 240, y = 250),
  c2 = list(label = "Under budget?", type = "cond", key = "budget", x = 380, y = 250), a2 = list(label = "Ask LLM", type = "llm", key = "llm", x = 530, y = 250),
  c3 = list(label = "Answer grounded?", type = "cond", key = "grounded", x = 680, y = 250))
bt_tick <- function(id, bb, st) {
  n <- BT_NODES[[id]]
  r <- switch(n$type,
    cond = if (isTRUE(bb[[n$key]])) "SUCCESS" else "FAILURE",
    act = if (n$key == "kb") "SUCCESS" else "SUCCESS",
    llm = { bb$llm_ticks <- (bb$llm_ticks %||% 0) + 1; if (bb$llm_ticks < bb$llm_need) "RUNNING" else { bb$llm_ticks <- 0; "SUCCESS" } },
    { stop_on <- if (n$type == "seq") "FAILURE" else "SUCCESS"; res <- if (n$type == "seq") "SUCCESS" else "FAILURE"
      for (k in n$kids) { o <- bt_tick(k, bb, st); bb <- o$bb; st <- o$st; if (o$r %in% c("RUNNING", stop_on)) { res <- o$r; break } }; res })
  st[[id]] <- r; list(r = r, bb = bb, st = st)
}
bt_svg <- function(st) {
  col <- c(SUCCESS = "#10B981", FAILURE = "#EF4444", RUNNING = "#F59E0B"); ic <- c(SUCCESS = "\u2714", FAILURE = "\u2716", RUNNING = "\u21BB")
  lines <- unlist(lapply(names(BT_NODES), function(id) { n <- BT_NODES[[id]]; lapply(n$kids, function(k) { m <- BT_NODES[[k]]; on <- !is.null(st[[k]])
    sprintf("<path d='M%d,%d C%d,%d %d,%d %d,%d' stroke='%s' stroke-width='%s' fill='none'/>", n$x, n$y + 24, n$x, n$y + 60, m$x, m$y - 60, m$x, m$y - 24, if (on) col[[st[[k]]]] else "#CBD5E1", if (on) 3 else 1.5) }) }))
  boxes <- vapply(names(BT_NODES), function(id) { n <- BT_NODES[[id]]; s <- st[[id]]; f <- if (is.null(s)) "#F8FAFC" else hex_tint(col[[s]], 0.82); b <- if (is.null(s)) "#94A3B8" else col[[s]]
    w <- if (n$type %in% c("sel", "seq")) 190 else 132
    sprintf("<g class='bt-node%s'><rect x='%d' y='%d' width='%d' height='48' rx='10' fill='%s' stroke='%s' stroke-width='2'/><text x='%d' y='%d' text-anchor='middle' font-size='12' font-weight='700' fill='#0F172A'>%s</text><text x='%d' y='%d' text-anchor='middle' font-size='11' fill='%s'>%s</text></g>",
            if (identical(s, "RUNNING")) " bt-run" else "", n$x - w / 2, n$y - 24, w, f, b, n$x, n$y - 4, esc(n$label), n$x, n$y + 14, b, if (is.null(s)) "not ticked" else paste(ic[[s]], s)) }, "")
  HTML(sprintf("<svg viewBox='0 0 960 290' width='100%%' style='max-height:330px'><style>.bt-node rect{transition:fill .5s,stroke .5s}.bt-run rect{animation:afpulse 1.2s infinite}</style>%s%s</svg>", paste(lines, collapse = ""), paste(boxes, collapse = "")))
}
VIZ$bt_sim <- list(title = "Behavior tree simulator",
  desc = "Set the blackboard, then tick the tree (or switch on auto-tick). Colours show what each node returned on the last tick. Grey nodes were never ticked because a composite short-circuited. 'Ask LLM' stays RUNNING for as many ticks as the model takes.",
  ui = function(ns) fluidRow(column(3, tags$b("Blackboard"), checkboxInput(ns("bt_intent"), "Intent known (rule matched)", FALSE), checkboxInput(ns("bt_budget"), "Under budget", TRUE),
                                    checkboxInput(ns("bt_ground"), "LLM answer grounded", TRUE), sliderInput(ns("bt_need"), "Ticks the LLM needs", 1, 4, 2),
                                    tags$div(class = "af-btns", actionButton(ns("bt_tick"), "Tick", class = "af-btn"), actionButton(ns("bt_reset"), "Reset", class = "af-btn-ghost")),
                                    checkboxInput(ns("bt_auto"), "Auto-tick every 1.2 s", FALSE)),
                             column(9, uiOutput(ns("bt_tree")), uiOutput(ns("bt_log")))),
  server = function(input, output, session) {
    S <- reactiveValues(st = list(), bb = list(llm_ticks = 0), log = data.frame(Tick = integer(0), Root = character(0), Path = character(0), stringsAsFactors = FALSE))
    do_tick <- function() { bb <- S$bb; bb$intent <- isTRUE(input$bt_intent); bb$budget <- isTRUE(input$bt_budget); bb$grounded <- isTRUE(input$bt_ground); bb$llm_need <- input$bt_need
      o <- bt_tick("root", bb, list()); S$st <- o$st; S$bb <- o$bb
      path <- paste(vapply(names(o$st), function(k) sprintf("%s=%s", BT_NODES[[k]]$label, substr(o$st[[k]], 1, 1)), ""), collapse = " \u00B7 ")
      S$log <- rbind(data.frame(Tick = nrow(S$log) + 1L, Root = o$r, Path = path, stringsAsFactors = FALSE), S$log)[seq_len(min(8, nrow(S$log) + 1)), ] }
    observeEvent(input$bt_tick, do_tick())
    observeEvent(input$bt_reset, { S$st <- list(); S$bb <- list(llm_ticks = 0); S$log <- S$log[0, ] })
    observe({ req(isTRUE(input$bt_auto)); invalidateLater(1200); isolate(do_tick()) })
    output$bt_tree <- renderUI(bt_svg(S$st))
    output$bt_log <- renderUI({ if (!nrow(S$log)) return(callout("Press <b>Tick</b>. Try: intent unknown + LLM needs 2 ticks (watch RUNNING), then untick 'grounded' to see the fallback to escalation.", "info")); html_table(S$log) })
  })

# ---------------------------------------------------------------- prompting lab
PT <- data.frame(t = c("Zero-shot", "Few-shot", "CoT with examples", "Zero-shot CoT", "Structured reasoning", "Grounded Q&A", "Prompt chaining", "Self-consistency", "Self-consistency + evaluation", "Tree-of-Thoughts", "ToT + evaluation"), stringsAsFactors = FALSE)
pt_template <- function(t, k, steps) switch(t,
  "Zero-shot" = "Classify the sentiment of this review as positive or negative.\nReview: {review}",
  "Few-shot" = "Classify the sentiment.\n###\nReview: Loved it!\nSentiment: positive\n###\nReview: Broke in a day.\nSentiment: negative\n###\nReview: {review}\nSentiment:",
  "CoT with examples" = "Q: Ann has 3 apples and buys 2 bags of 4. How many?\nA: She buys 2 \u00D7 4 = 8. 3 + 8 = 11. The answer is 11.\nQ: {question}\nA:",
  "Zero-shot CoT" = "Q: {question}\nA: Let's think step by step.",
  "Structured reasoning" = "Solve the problem. Respond in this format:\n1. Known facts\n2. Plan\n3. Steps\n4. Final answer\nProblem: {question}",
  "Grounded Q&A" = "Answer ONLY from the context. If the answer is not there, say 'I don't know'. Cite the passage id.\nContext:\n[1] {passage_1}\n[2] {passage_2}\nQuestion: {question}",
  "Prompt chaining" = paste0("Step 1 prompt: 'Extract the key facts from {doc}'\n\u2193 output feeds\nStep 2 prompt: 'Given these facts: {step1}, draft an answer'\n\u2193\nStep 3 prompt: 'Check {step2} against the facts and fix errors'", if (steps > 3) sprintf("\n\u2026 (%d steps in total)", steps) else ""),
  "Self-consistency" = sprintf("Same CoT prompt sampled %d times at temperature 0.7:\nQ: {question}\nA: Let's think step by step.\n\u2192 extract each final answer \u2192 majority vote", k),
  "Self-consistency + evaluation" = sprintf("Sample %d answers, then ask a judge:\n'Here are %d candidate answers to {question}. Which is best supported? Reply with its number and why.'", k, k),
  "Tree-of-Thoughts" = "Propose 3 possible next steps for the partial solution {state}.\n\u2192 expand each \u2192 keep the best b states \u2192 repeat for d levels",
  "ToT + evaluation" = "Generator: 'Propose next steps for {state}'\nEvaluator: 'Rate how promising {candidate} is (sure / likely / impossible)'\n\u2192 keep the best b \u2192 repeat")
VIZ$prompt_lab <- list(title = "Prompting technique explorer",
  desc = "Pick a technique to see its prompt shape and its cost for your token sizes. The chart shows majority-vote accuracy for self-consistency, which climbs with k only when each sample is right more than half the time.",
  ui = function(ns) fluidRow(column(4, selectInput(ns("pl_t"), "Technique", PT$t, "Zero-shot CoT"), numericInput(ns("pl_in"), "Prompt tokens per call", 400, min = 10), numericInput(ns("pl_out"), "Output tokens per call", 250, min = 10),
                                    sliderInput(ns("pl_k"), "Samples k (self-consistency)", 3, 21, 5, step = 2), sliderInput(ns("pl_b"), "ToT breadth \u00D7 depth", 2, 5, 3), sliderInput(ns("pl_steps"), "Chain steps", 2, 6, 3),
                                    sliderInput(ns("pl_p"), "Per-sample accuracy p", 0.3, 0.95, 0.7, step = 0.01)),
                             column(8, uiOutput(ns("pl_kpi")), tags$pre(class = "af-pre", textOutput(ns("pl_tpl"))), plotlyOutput(ns("pl_vote"), height = "260px"))),
  server = function(input, output, session) {
    calls <- reactive(switch(input$pl_t, "Prompt chaining" = input$pl_steps, "Self-consistency" = input$pl_k, "Self-consistency + evaluation" = input$pl_k + 1,
                             "Tree-of-Thoughts" = input$pl_b^2 + input$pl_b, "ToT + evaluation" = 2 * (input$pl_b^2 + input$pl_b), 1))
    output$pl_tpl <- renderText(pt_template(input$pl_t, input$pl_k, input$pl_steps))
    output$pl_kpi <- renderUI({ c0 <- calls(); tok <- c0 * (input$pl_in + input$pl_out) * if (input$pl_t %in% c("Few-shot", "CoT with examples")) 1.6 else 1
      kpi_row(kpi(c0, "model calls", GROUP_COL[["g10"]]), kpi(format(round(tok), big.mark = ","), "tokens per question", SERIES[2]), kpi(sprintf("%.1f\u00D7", tok / (input$pl_in + input$pl_out)), "vs zero-shot", PAL$ink)) })
    output$pl_vote <- renderPlotly({ k <- seq(1, 21, 2); p <- input$pl_p; a <- 1 - pbinom(floor(k / 2), k, p)
      plot_ly(x = k, y = a, type = "scatter", mode = "lines+markers", name = "majority vote", line = list(color = GROUP_COL[["g10"]], width = 3)) %>%
        add_lines(x = k, y = rep(p, length(k)), name = "single sample", line = list(color = PAL$mute, dash = "dot")) %>% af_layout(xt = "samples k", yt = "P(correct)") %>% layout(yaxis = list(range = c(0, 1), tickformat = ".0%")) })
  })

# ---------------------------------------------------------------- DAG simulator
DAG_UP <- list(inputs = character(0), retrieve = "inputs", rewrite = "inputs", format = c("retrieve", "rewrite"), llm = "format", grounded = "llm", relevance = "llm", report = c("grounded", "relevance"))
VIZ$dag_sim <- list(title = "DAG scheduler and critical path",
  desc = "Change each node's duration. Nodes start as soon as all their upstreams finish, so parallel branches overlap. The critical path (red) sets end-to-end latency, and speeding up any other node does not help.",
  ui = function(ns) fluidRow(column(4, lapply(setdiff(names(DAG_UP), "inputs"), function(n) sliderInput(ns(paste0("dg_", n)), paste("Duration:", n, "(s)"), 0, 4, c(retrieve = 0.8, rewrite = 1.2, format = 0.05, llm = 2.5, grounded = 1.1, relevance = 0.9, report = 0.1)[[n]], step = 0.05))),
                             column(8, uiOutput(ns("dg_kpi")), plotlyOutput(ns("dg_gantt"), height = "380px"))),
  server = function(input, output, session) {
    sched <- reactive({ t <- c(inputs = 0, vapply(setdiff(names(DAG_UP), "inputs"), function(n) as.numeric(input[[paste0("dg_", n)]] %||% 0), 1))
      fin <- c(); st <- c(); par <- c()
      for (n in names(DAG_UP)) { u <- DAG_UP[[n]]; s0 <- if (length(u)) max(fin[u]) else 0; par[n] <- if (length(u)) u[which.max(fin[u])] else NA; st[n] <- s0; fin[n] <- s0 + t[[n]] }
      crit <- c(); k <- names(which.max(fin)); while (!is.na(k)) { crit <- c(k, crit); k <- par[[k]] }
      data.frame(node = names(DAG_UP), start = st, finish = fin, crit = names(DAG_UP) %in% crit, stringsAsFactors = FALSE) })
    output$dg_kpi <- renderUI({ d <- sched(); serial <- sum(d$finish - d$start)
      kpi_row(kpi(sprintf("%.2f s", max(d$finish)), "end-to-end latency", GROUP_COL[["g10"]]), kpi(sprintf("%.2f s", serial), "if run serially", PAL$mute), kpi(paste(d$node[d$crit], collapse = " \u2192 "), "critical path", PAL$err)) })
    output$dg_gantt <- renderPlotly({ d <- sched(); d$node <- factor(d$node, levels = rev(names(DAG_UP)))
      plot_ly(d, y = ~node, x = ~pmax(finish - start, 0.02), base = ~start, type = "bar", orientation = "h", marker = list(color = ifelse(d$crit, PAL$err, SERIES[1])),
              hovertemplate = "%{y}: %{base:.2f}s \u2192 %{x:.2f}s<extra></extra>") %>% af_layout(xt = "seconds", legend = FALSE) })
  })

# ---------------------------------------------------------------- conversation state simulator
VIZ$state_sim <- list(title = "What a long conversation costs",
  desc = "Input tokens per request as a chat grows, sending the full history, a sliding window of recent turns, or a window plus a fixed-size summary. Keeping state on the server changes who stores it, not how many tokens the model reads.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("ss_T"), "Turns", 5, 200, 60), numericInput(ns("ss_s"), "System prompt tokens", 800, min = 0), numericInput(ns("ss_m"), "Tokens per turn (user + assistant)", 300, min = 10),
                                    sliderInput(ns("ss_w"), "Window (recent turns kept)", 2, 30, 8), numericInput(ns("ss_sum"), "Summary size (tokens)", 400, min = 0), numericInput(ns("ss_p"), "Input price ($ / M tokens)", 3, min = 0), uiOutput(ns("ss_kpi"))),
                             column(8, plotlyOutput(ns("ss_plot"), height = "400px"))),
  server = function(input, output, session) {
    d <- reactive({ t <- seq_len(input$ss_T); s <- input$ss_s; m <- input$ss_m; w <- input$ss_w
      data.frame(t = t, full = s + t * m, window = s + pmin(t, w) * m, summary = s + pmin(t, w) * m + ifelse(t > w, input$ss_sum, 0)) })
    output$ss_plot <- renderPlotly({ x <- d(); plot_ly(x, x = ~t) %>% add_lines(y = ~full, name = "full history", line = list(color = PAL$err, width = 3)) %>%
      add_lines(y = ~window, name = "sliding window", line = list(color = SERIES[1], width = 3)) %>% add_lines(y = ~summary, name = "window + summary", line = list(color = GROUP_COL[["g10"]], width = 3, dash = "dash")) %>%
      af_layout(xt = "turn", yt = "input tokens in this request") })
    output$ss_kpi <- renderUI({ x <- d(); p <- input$ss_p / 1e6
      kpi_row(kpi(sprintf("$%.2f", sum(x$full) * p), "full history, whole chat", PAL$err), kpi(sprintf("$%.2f", sum(x$summary) * p), "window + summary", GROUP_COL[["g10"]])) })
  })

# ---------------------------------------------------------------- verified sunset timeline
SUNSETS <- data.frame(item = c("gpt-4-1106-preview shut down", "Prompt Flow feature freeze", "Assistants API shut down", "gpt-3.5-turbo-1106 shut down", "gpt-4-turbo and gpt-image-1 shut down", "Prompt Flow retires", "Agent Framework 1.0 GA", "LangChain / LangGraph 1.0"),
  date = as.Date(c("2026-03-26", "2026-04-20", "2026-08-26", "2026-09-28", "2026-10-23", "2027-04-20", "2026-04-03", "2025-10-22")),
  kind = c("shutdown", "deprecation", "shutdown", "shutdown", "shutdown", "retirement", "release", "release"),
  source = c("oa_deprec", "pf_retire", "oa_assist", "oa_deprec", "oa_deprec", "pf_retire", "maf_ga", "lc_v1"), stringsAsFactors = FALSE)
VIZ$sunset_timeline <- list(title = "Verified timeline of changes affecting the book's code",
  desc = "Every date comes from the provider's own announcement or documentation (see the sources). The dashed line is today. Hover for details.",
  ui = function(ns) fluidRow(column(12, plotlyOutput(ns("su_plot"), height = "380px"), uiOutput(ns("su_tab")))),
  server = function(input, output, session) {
    output$su_plot <- renderPlotly({ d <- SUNSETS[order(SUNSETS$date), ]; cols <- c(shutdown = PAL$err, deprecation = PAL$warn, retirement = "#B45309", release = PAL$ok)
      d$y <- seq_len(nrow(d))
      plot_ly(d, x = ~date, y = ~y, type = "scatter", mode = "markers+text", text = ~item, textposition = "middle right", marker = list(size = 14, color = unname(cols[d$kind])),
              hovertemplate = "%{text}<br>%{x|%d %b %Y}<extra></extra>") %>%
        af_layout(legend = FALSE) %>% layout(yaxis = list(visible = FALSE, range = c(0, nrow(d) + 1)), xaxis = list(range = as.numeric(as.POSIXct(c("2025-09-01", "2027-09-30"))) * 1000, type = "date"),
          shapes = list(list(type = "line", x0 = as.numeric(as.POSIXct(Sys.Date())) * 1000, x1 = as.numeric(as.POSIXct(Sys.Date())) * 1000, y0 = 0, y1 = 1, yref = "paper", line = list(color = PAL$ink, dash = "dash")))) })
    output$su_tab <- renderUI({ d <- SUNSETS[order(SUNSETS$date), ]
      html_table(data.frame(Date = format(d$date, "%d %b %Y"), Change = d$item, Kind = d$kind, `Days from today` = as.integer(d$date - Sys.Date()),
                            Source = vapply(d$source, function(k) as.character(uc_link(k)), ""), check.names = FALSE)) })
  })

# ---------------------------------------------------------------- notebook builder Monte Carlo (case study)
VIZ$nb_sim <- list(title = "Notebook Builder run simulator",
  desc = "Simulate 400 runs of the writer \u2192 kernel \u2192 verifier loop. Each attempt costs tokens; failed cells are retried up to the limit; the circuit breakers stop the run on budget or consecutive failures. Watch how retries and verifier strictness trade completion against cost.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("nb_cells"), "Planned cells", 3, 20, 8), sliderInput(ns("nb_pw"), "P(code runs without error)", 0.3, 1, 0.75, step = 0.01),
                                    sliderInput(ns("nb_pv"), "P(verifier approves a running cell)", 0.3, 1, 0.85, step = 0.01), sliderInput(ns("nb_r"), "Max retries per cell", 0, 6, 3),
                                    sliderInput(ns("nb_c"), "Consecutive-skip limit", 1, 6, 3), numericInput(ns("nb_cost"), "Cost per attempt ($)", 0.03, min = 0, step = 0.005), numericInput(ns("nb_budget"), "Budget per run ($)", 1.0, min = 0, step = 0.1)),
                             column(8, uiOutput(ns("nb_kpi")), plotlyOutput(ns("nb_hist"), height = "250px"), plotlyOutput(ns("nb_one"), height = "220px"))),
  server = function(input, output, session) {
    sim1 <- function(cells, pw, pv, R, C, cost, budget) { spent <- 0; ok <- 0; consec <- 0; att <- integer(0); stop <- "completed"
      for (i in seq_len(cells)) { if (spent + cost > budget) { stop <- "budget"; break }; a <- 0; done <- FALSE
        while (a <= R) { if (spent + cost > budget) break; a <- a + 1; spent <- spent + cost; if (runif(1) < pw && runif(1) < pv) { done <- TRUE; break } }
        att <- c(att, if (done) a else -a); if (done) { ok <- ok + 1; consec <- 0 } else { consec <- consec + 1; if (spent + cost > budget) { stop <- "budget"; break }; if (consec >= C) { stop <- "consecutive failures"; break } } }
      list(ok = ok, spent = spent, stop = stop, att = att) }
    runs <- reactive({ set.seed(11); lapply(1:400, function(i) sim1(input$nb_cells, input$nb_pw, input$nb_pv, input$nb_r, input$nb_c, input$nb_cost, input$nb_budget)) })
    output$nb_kpi <- renderUI({ r <- runs(); okf <- vapply(r, function(x) x$ok / input$nb_cells, 0); st <- vapply(r, `[[`, "", "stop")
      kpi_row(kpi(sprintf("%.0f%%", 100 * mean(st == "completed" & okf == 1)), "runs fully approved", PAL$ok), kpi(sprintf("%.0f%%", 100 * mean(okf)), "cells approved (mean)", GROUP_COL[["g7"]]),
              kpi(sprintf("$%.2f", mean(vapply(r, `[[`, 0, "spent"))), "mean cost per run", SERIES[2]), kpi(sprintf("%.0f%%", 100 * mean(st != "completed")), "stopped by a breaker", PAL$err)) })
    output$nb_hist <- renderPlotly({ r <- runs(); d <- data.frame(ok = vapply(r, `[[`, 0, "ok"), stop = vapply(r, `[[`, "", "stop"))
      plot_ly(d, x = ~ok, color = ~stop, colors = c(completed = PAL$ok, budget = PAL$warn, `consecutive failures` = PAL$err), type = "histogram") %>% af_layout(xt = "cells approved in a run", yt = "runs") %>% layout(barmode = "stack") })
    output$nb_one <- renderPlotly({ a <- runs()[[1]]$att; if (!length(a)) return(plotly_empty())
      plot_ly(x = paste("cell", seq_along(a)), y = abs(a), type = "bar", marker = list(color = ifelse(a > 0, PAL$ok, PAL$err)), text = ifelse(a > 0, "approved", "skipped"), textposition = "outside") %>%
        af_layout(yt = "attempts", legend = FALSE) %>% layout(xaxis = list(categoryorder = "array", categoryarray = paste("cell", seq_along(a))), title = list(text = "One simulated run", font = list(size = 13))) })
  })
