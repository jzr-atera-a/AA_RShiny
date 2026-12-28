# R/viz_g7.R — interactive visualisations for group 7 (Capstone and Roadmap)

CAP_OPTS <- data.frame(name = c("Customer-support agent", "Data-analyst agent", "Coding agent", "Research agent", "Operations / IT agent"),
                       data = c(4, 3, 4, 2, 3), reward = c(3, 5, 5, 2, 3), risk = c(3, 4, 3, 2, 5), demo = c(5, 5, 4, 4, 3), stringsAsFactors = FALSE)
VIZ$capstone_pick <- list(title = "Choose your capstone",
  desc = "Weigh what matters to you. Each option is scored on data availability, how verifiable the reward is (for RL), risk (higher = safer to build) and how well it demos.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("cp_d"), "Weight: data I can get", 0, 5, 3), sliderInput(ns("cp_r"), "Weight: verifiable reward for RL", 0, 5, 3), sliderInput(ns("cp_k"), "Weight: low risk", 0, 5, 2), sliderInput(ns("cp_m"), "Weight: demo value", 0, 5, 2)),
                             column(8, plotlyOutput(ns("cp_plot"), height = "330px"), uiOutput(ns("cp_note")))),
  server = function(input, output, session) {
    sc <- reactive({ w <- c(input$cp_d, input$cp_r, input$cp_k, input$cp_m); s <- as.matrix(CAP_OPTS[, 2:5]) %*% w / max(1, 5 * sum(w)); setNames(as.numeric(s), CAP_OPTS$name) })
    output$cp_plot <- renderPlotly({ s <- sort(sc()); plot_ly(x = s, y = factor(names(s), levels = names(s)), type = "bar", orientation = "h", marker = list(color = c(rep("#A7F3D0", length(s) - 1), GROUP_COL[["g7"]]))) %>%
      af_layout(xt = "fit score", legend = FALSE) %>% layout(xaxis = list(range = c(0, 1), tickformat = ".0%")) })
    output$cp_note <- renderUI({ s <- sc(); callout(sprintf("Best fit for your weights: <b>%s</b> (%.0f%%). See the Learn tab for its model-training route and key metric.", names(which.max(s)), 100 * max(s)), "ok") })
  })

RUB <- c(problem = "Problem and KPI", architecture = "Architecture", own_model = "Own model", evals = "Evals with intervals", production = "Production readiness", security = "Security", report = "Report and demo")
RUB_W <- c(problem = 1, architecture = 2, own_model = 2, evals = 3, production = 2, security = 2, report = 1)
VIZ$rubric <- list(title = "Capstone rubric self-assessment",
  desc = "Score your capstone 0\u20134 on each weighted criterion. A zero anywhere means resubmit; distinction needs 85 % and no criterion below 3.",
  ui = function(ns) fluidRow(column(4, lapply(names(RUB), function(k) sliderInput(ns(paste0("ru_", k)), sprintf("%s (weight %d)", RUB[[k]], RUB_W[[k]]), 0, 4, 2, step = 1))),
                             column(8, uiOutput(ns("ru_kpi")), plotlyOutput(ns("ru_plot"), height = "320px"))),
  server = function(input, output, session) {
    lv <- reactive(vapply(names(RUB), function(k) as.numeric(input[[paste0("ru_", k)]] %||% 0), 1))
    output$ru_kpi <- renderUI({ l <- lv(); s <- sum(RUB_W * l) / (4 * sum(RUB_W)); g <- if (s >= 0.85 && min(l) >= 3) "Distinction" else if (s >= 0.6 && min(l) > 0) "Pass" else "Resubmit"
      kpi_row(kpi(sprintf("%.0f%%", 100 * s), "weighted score", GROUP_COL[["g7"]]), kpi(g, "grade", switch(g, Distinction = PAL$ok, Pass = SERIES[1], PAL$err))) })
    output$ru_plot <- renderPlotly({ l <- lv(); plot_ly(x = unname(RUB), y = l * RUB_W, type = "bar", name = "earned", marker = list(color = GROUP_COL[["g7"]])) %>%
      add_bars(y = (4 - l) * RUB_W, name = "available", marker = list(color = "#E2E8F0")) %>% layout(barmode = "stack") %>% af_layout(yt = "weighted points") })
  })

VIZ$timeline <- list(title = "40-week timeline",
  desc = "All eleven phases on the calendar from your plan start date. The red line is today; the bars show where each phase sits.",
  ui = function(ns) fluidRow(column(12, plotlyOutput(ns("tl_plot"), height = "420px"), uiOutput(ns("tl_note")))),
  server = function(input, output, session) {
    output$tl_plot <- renderPlotly({ STORE_TICK(); st <- plan_start(); P <- PHASES
      s <- st + (P$w1 - 1) * 7; e <- st + P$w2 * 7 - 1; lv <- paste0(P$phase, ": ", P$name); lab <- factor(lv, levels = rev(lv))
      cols <- unname(GROUP_COL[P$group])
      plot_ly(y = lab, x = as.numeric(e - s + 1) * 86400000, base = as.numeric(as.POSIXct(s)) * 1000, type = "bar", orientation = "h", marker = list(color = cols),
              text = sprintf("wk %d\u2013%d", P$w1, P$w2), textposition = "inside", hovertemplate = "%{y}<extra></extra>") %>%
        af_layout(legend = FALSE) %>% layout(xaxis = list(type = "date"), shapes = list(list(type = "line", x0 = as.numeric(as.POSIXct(Sys.Date())) * 1000, x1 = as.numeric(as.POSIXct(Sys.Date())) * 1000, y0 = 0, y1 = 1, yref = "paper", line = list(color = PAL$err, dash = "dash")))) })
    output$tl_note <- renderUI({ STORE_TICK(); w <- plan_week(); callout(if (w <= 0) sprintf("The plan starts on %s. Change the start date on the Progress page.", format(plan_start(), "%d %B %Y")) else sprintf("You are in week %d of 40.", min(w, 40)), "info") })
  })

WATCH <- data.frame(item = c("MCP spec release (Mar 2027)", "MCP spec release (Sep 2027)", "Agentic RL with tool use", "Computer-use reliability", "Small tool-use models", "A2A and MCP", "Contamination-resistant benchmarks", "EU AI Act GPAI guidance"),
                    impact = c(5, 5, 4, 3, 4, 3, 3, 3), certainty = c(5, 4, 4, 3, 4, 2, 3, 4), stringsAsFactors = FALSE)
VIZ$watchlist <- list(title = "2027 watch-list matrix",
  desc = "Each item placed by expected impact on agent builders and by how certain it is to arrive. Adjust an item to match your own view; top-right items deserve a test slot in your calendar.",
  ui = function(ns) fluidRow(column(4, selectInput(ns("wl_item"), "Item", WATCH$item), sliderInput(ns("wl_imp"), "Impact on my system", 1, 5, 5), sliderInput(ns("wl_cer"), "Certainty", 1, 5, 5)),
                             column(8, plotlyOutput(ns("wl_plot"), height = "380px"))),
  server = function(input, output, session) {
    W <- reactiveVal(WATCH)
    observeEvent(input$wl_item, { w <- W(); i <- match(input$wl_item, w$item); updateSliderInput(session, "wl_imp", value = w$impact[i]); updateSliderInput(session, "wl_cer", value = w$certainty[i]) })
    observeEvent(list(input$wl_imp, input$wl_cer), { w <- W(); i <- match(input$wl_item, w$item); if (!is.na(i)) { w$impact[i] <- input$wl_imp; w$certainty[i] <- input$wl_cer; W(w) } }, ignoreInit = TRUE)
    output$wl_plot <- renderPlotly({ w <- W(); set.seed(2); jx <- runif(nrow(w), -0.15, 0.15); jy <- runif(nrow(w), -0.15, 0.15)
      plot_ly(x = w$certainty + jx, y = w$impact + jy, text = w$item, type = "scatter", mode = "markers+text", textposition = "top center", marker = list(size = 14, color = ifelse(w$impact + w$certainty >= 8, GROUP_COL[["g7"]], "#94A3B8"))) %>%
        af_layout(xt = "certainty", yt = "impact", legend = FALSE) %>% layout(xaxis = list(range = c(0.5, 5.8)), yaxis = list(range = c(0.5, 5.8))) })
  })
