# R/viz_mx_cd.R — interactive tools for groups C (governance and delivery) and D (prediction modelling).
# Planning figures come from the advisory paper and the mid-point deck. Every model output is synthetic.

# ---------------------------------------------------------------- C2 release readiness
MX_GATES <- c(g0 = "G0 Research consent field", g1 = "G1 Controller decisions", g2 = "G2 DPIA and Article 9", g3 = "G3 Self-harm content route", g4 = "G4 Test pass", g5 = "G5 Approved live sample", g6 = "G6 Signed release record")
MX_GATE_NEEDS <- list(g0 = character(0), g1 = "g0", g2 = character(0), g3 = character(0), g4 = "g1", g5 = c("g1", "g2", "g3", "g4"), g6 = "g5")
MX_VIZ$mx_readiness <- list(title = "Which gates are closed, and what is still blocked?",
  desc = "Tick the gates that have their evidence. A gate cannot count as closed while a gate it depends on is open.",
  ui = function(ns) fluidRow(column(4, checkboxGroupInput(ns("rd_g"), "Evidence in hand", choiceNames = unname(MX_GATES), choiceValues = names(MX_GATES))), column(8, uiOutput(ns("rd_out")))),
  server = function(input, output, session) {
    output$rd_out <- renderUI({ have <- input$rd_g %||% character(0); closed <- character(0)
      for (g in names(MX_GATES)) if (g %in% have && all(MX_GATE_NEEDS[[g]] %in% closed)) closed <- c(closed, g)
      tagList(mx_bar(length(closed) / length(MX_GATES), if (length(closed) == length(MX_GATES)) MX$ok else MX$warn, sprintf("%d of %d gates closed", length(closed), length(MX_GATES))),
        tags$div(class = "mx-grid mx-grid-3", lapply(names(MX_GATES), function(g) { st <- if (g %in% closed) "Closed" else if (g %in% have) "Waiting on earlier gate" else "Open"
          tags$div(class = "mx-concept", style = sprintf("--cc:%s;--ct:%s;", switch(st, Closed = MX$ok, Open = MX$err, MX$warn), mx_tint(switch(st, Closed = MX$ok, Open = MX$err, MX$warn), 0.12)),
            tags$div(class = "mx-concept-t", MX_GATES[[g]]), tags$div(class = "mx-concept-b", st,
              if (length(MX_GATE_NEEDS[[g]])) tags$div(style = "font-size:11.5px;margin-top:4px;", paste("Needs:", paste(sub(" .*", "", MX_GATES[MX_GATE_NEEDS[[g]]]), collapse = ", "))))) })),
        if ("g6" %in% closed) mx_callout("All gates closed: the redacted extract can be released.", "ok")
        else if ("g4" %in% closed) mx_callout("Testing has passed. Live text still waits for the gates marked open.", "tip")
        else mx_callout("Testing on fictitious data can continue while decisions are pending.", "info")) })
  })

# ---------------------------------------------------------------- D1 use-case weighting
MX_VIZ$mx_usecase <- list(title = "Weigh the criteria yourself",
  desc = "Scores of 1 (weak) to 5 (strong) per criterion are an illustrative reading of the mid-point deck. Change the weights to see how robust the ranking is.",
  ui = function(ns) fluidRow(column(4, lapply(seq_len(nrow(GD_USECASE)), function(i) sliderInput(ns(paste0("uc_w", i)), GD_USECASE$criterion[i], 0, 5, c(5, 4, 4, 3, 2, 3, 3)[i], 1))),
                             column(8, uiOutput(ns("uc_kpi")), plotlyOutput(ns("uc_plot"), height = "300px"), uiOutput(ns("uc_tab")))),
  server = function(input, output, session) {
    sc <- reactive({ w <- vapply(seq_len(nrow(GD_USECASE)), function(i) as.numeric(input[[paste0("uc_w", i)]] %||% 1), 1); if (sum(w) == 0) w <- rep(1, length(w))
      c(`Perinatal mental health` = sum(w * GD_USECASE$pmh), `Gestational diabetes` = sum(w * GD_USECASE$gdm), `Pre-eclampsia` = sum(w * GD_USECASE$pe)) / sum(w) })
    output$uc_kpi <- renderUI({ s <- sc(); mx_kpi_row(mx_kpi(names(which.max(s)), "ranks first with these weights", MX$ok)) })
    output$uc_plot <- renderPlotly(plot_ly(x = names(sc()), y = unname(sc()), type = "bar", marker = list(color = c("#276B55", "#2E6F66", "#7A6099")), text = sprintf("%.2f", sc()), textposition = "outside") %>%
      mx_layout(yt = "weighted score (1-5)", legend = FALSE) %>% plotly::layout(yaxis = list(range = c(0, 5.5))))
    output$uc_tab <- renderUI(mx_table(data.frame(Criterion = GD_USECASE$criterion, PMH = GD_USECASE$pmh, GDM = GD_USECASE$gdm, PE = GD_USECASE$pe, `Basis (mid-point deck)` = GD_USECASE$note, check.names = FALSE)))
  })

# ---------------------------------------------------------------- D2 prediction point explorer (D3 section 2)
MX_VIZ$mx_schedule <- list(title = "Pick a prediction point: what may be used, and how much time is left to act",
  desc = "D3's candidate points (weeks since conception, approximate; birth at about week 40). Contacts before the point may feed predictors; anything after it is excluded; the outcome is the EPDS or PHQ-9 at 6-8 weeks after the birth.",
  ui = function(ns) fluidRow(column(4, radioButtons(ns("sch_t"), "Prediction point", choiceNames = GD_POINTS$label, choiceValues = GD_POINTS$key, selected = "p2"), uiOutput(ns("sch_kpi"))),
                             column(8, plotlyOutput(ns("sch_plot"), height = "280px"), uiOutput(ns("sch_txt")))),
  server = function(input, output, session) {
    pt <- reactive(GD_POINTS[GD_POINTS$key == (input$sch_t %||% "p2"), ])
    st <- reactive({ w <- pt()$week; ifelse(GD_CONTACTS$outcome, "Outcome", ifelse(GD_CONTACTS$week < w | (GD_CONTACTS$week == w), "Predictor", "Excluded (after the point)")) })
    output$sch_kpi <- renderUI({ p <- pt(); left <- 47 - p$week
      mx_kpi_row(mx_kpi(sprintf("~%d weeks", left), "from the point to the outcome", if (left >= 4) MX$ok else MX$err),
                 mx_kpi(paste("Route", p$route), if (p$route == "B") "often detection, not prediction" else "joins in pregnancy", if (p$route == "B") MX$warn else MX$info)) })
    output$sch_plot <- renderPlotly({ s <- st(); colr <- c(Predictor = "#276B55", Outcome = "#7A6099", `Excluded (after the point)` = "#B23B22")
      plot_ly(x = GD_CONTACTS$week, y = 0.85 + 0.22 * ((seq_len(nrow(GD_CONTACTS)) - 1) %% 3), type = "scatter", mode = "markers+text", text = gsub(":.*", "", GD_CONTACTS$visit), textposition = "top center", textfont = list(size = 10, color = "#22403E"),
              marker = list(size = 18, color = unname(colr[s]), line = list(color = "#FFFFFF", width = 1)), hovertext = paste(GD_CONTACTS$visit, "\u00B7", s), hoverinfo = "text") %>%
        mx_layout(xt = "weeks since conception (approx.)", yt = "", legend = FALSE) %>%
        plotly::layout(yaxis = list(visible = FALSE, range = c(0.7, 1.55)), xaxis = list(range = c(5, 50)),
                       shapes = list(list(type = "line", x0 = pt()$week + 0.3, x1 = pt()$week + 0.3, y0 = 0.7, y1 = 1.5, line = list(color = "#9A5F12", dash = "dash")),
                                     list(type = "line", x0 = 40, x1 = 40, y0 = 0.7, y1 = 1.5, line = list(color = "#55736E", dash = "dot")))) })
    output$sch_txt <- renderUI({ s <- st(); d <- DS_D3_POINTS[which(GD_POINTS$key == input$sch_t), ]
      tagList(mx_callout(sprintf("<b>%d</b> contacts can feed predictors; <b>%d</b> fall after the point and are excluded. The grey dotted line marks the birth.", sum(s == "Predictor"), sum(s == "Excluded (after the point)")), "info"),
              tags$div(class = "mx-status", tags$b("Signal (D3): "), d$signal), tags$div(class = "mx-status", tags$b("Reach: "), d$reach, ". ", tags$b("Caveat: "), d$burden)) })
  })

mx_phq <- local({ set.seed(5); n <- 3000; sev <- rbeta(n, 1.4, 4); items <- sapply(1:9, function(j) pmin(3, rbinom(n, 3, pmin(0.95, sev * c(1, 1, 1.1, 1.1, .9, 1, .9, .8, .35)[j]))))
  data.frame(total = rowSums(items), item9 = items[, 9]) })
MX_VIZ$mx_item9 <- list(title = "Why item 9 must be independent of the total (simulated)",
  desc = "Simulated PHQ-9 responses. Positive item 9 answers occur across a wide range of totals, so a rule based on the total alone would miss some.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("i9_cut"), "A total-only rule would escalate at a total of", 5, 27, 20, 1)), column(8, uiOutput(ns("i9_kpi")), plotlyOutput(ns("i9_plot"), height = "260px"))),
  server = function(input, output, session) {
    output$i9_kpi <- renderUI({ d <- mx_phq[mx_phq$item9 > 0, ]; missed <- sum(d$total < input$i9_cut)
      mx_kpi_row(mx_kpi(nrow(d), "simulated item 9 positives", MX$info), mx_kpi(missed, "a total-only rule would miss", MX$err, sub = sprintf("%.0f%%", 100 * missed / nrow(d))),
                 mx_kpi(sprintf("%d to %d", min(d$total), max(d$total)), "range of totals with item 9 positive", MX$warn)) })
    output$i9_plot <- renderPlotly({ d <- mx_phq[mx_phq$item9 > 0, ]; tb <- table(factor(d$total, levels = 0:27)); x <- as.integer(names(tb))
      plot_ly(x = x, y = as.vector(tb), type = "bar", marker = list(color = ifelse(x < input$i9_cut, "#B23B22", "#276B55"))) %>%
        mx_layout(xt = "PHQ-9 total for item 9 positives", yt = "responses", legend = FALSE) %>%
        plotly::layout(shapes = list(list(type = "line", x0 = input$i9_cut - 0.5, x1 = input$i9_cut - 0.5, yref = "paper", y0 = 0, y1 = 1, line = list(color = "#9A5F12", dash = "dash")))) })
  })

# ---------------------------------------------------------------- D3 predictors map
MX_VIZ$mx_predictors <- list(title = "Predictor map: evidence against intrusiveness",
  desc = "Dr Agne's predictors placed by strength of published evidence (illustrative 1-5) and intrusiveness (1-5). Bubble size shows how much the app collects today; the number in each bubble matches the key below. Hover for the gate each needs.",
  ui = function(ns) tagList(fluidRow(column(3, checkboxGroupInput(ns("pd_type"), "Show", c("Active", "Passive", "Text"), c("Active", "Passive", "Text")),
                                                checkboxInput(ns("pd_s1"), "Stage 1 only (defer GPS and phone use; text after redaction)", FALSE)),
                                     column(9, plotlyOutput(ns("pd_plot"), height = "420px"))), uiOutput(ns("pd_key"))),
  server = function(input, output, session) {
    sel <- reactive({ x <- GD_PREDICTORS; x$no <- seq_len(nrow(x)); x <- x[x$type %in% (input$pd_type %||% character(0)), ]; if (isTRUE(input$pd_s1)) x <- x[x$stage1, ]; x })
    output$pd_plot <- renderPlotly({ x <- sel(); req(nrow(x)); colr <- c(Active = "#276B55", Passive = "#2E6F66", Text = "#7A6099")
      # spread bubbles that share a cell in a small ring so none sit on top of each other
      key <- paste(x$intrusiveness, x$evidence); dx <- dy <- numeric(nrow(x))
      for (k in unique(key)) { i <- which(key == k); if (length(i) > 1) { a <- 2 * pi * (seq_along(i) - 1) / length(i); dx[i] <- 0.22 * cos(a); dy[i] <- 0.22 * sin(a) } }
      plot_ly(x = x$intrusiveness + dx, y = x$evidence + dy, type = "scatter", mode = "markers+text", text = x$no, textposition = "middle center",
              textfont = list(size = 11, color = "#1B3A3C"), marker = list(size = 22 + 30 * x$available, color = unname(colr[x$type]), opacity = 0.9, line = list(color = "#FFFFFF", width = 1)),
              hovertext = sprintf("%d. %s<br>%s \u00B7 collected today: %.0f%%<br>Gate: %s", x$no, x$predictor, x$type, 100 * x$available, x$gate), hoverinfo = "text") %>%
        mx_layout(xt = "intrusiveness (1 low - 5 high)", yt = "evidence strength (1-5)", legend = FALSE) %>% plotly::layout(xaxis = list(range = c(0.4, 5.6)), yaxis = list(range = c(0.4, 5.6))) })
    output$pd_key <- renderUI({ x <- sel(); req(nrow(x))
      mx_table(data.frame(`#` = x$no, Predictor = paste0("<b>", x$predictor, "</b>"), Type = x$type, `Collected today` = sprintf("%.0f%%", 100 * x$available),
                          `Stage 1` = ifelse(x$stage1, "Yes", "Deferred or gated"), Gate = x$gate, check.names = FALSE)) })
  })

# ---------------------------------------------------------------- D4 sample size and recruitment (D3 section 5)
MX_VIZ$mx_samplesize <- list(title = "From women with an outcome to women to recruit, and months",
  desc = "D3's method: at least 100 women with the outcome (Collins 2016); women needed = 100 / share screening positive; women to recruit = women needed / share reaching the outcome; months = recruits / new users per month, plus up to 9 months' follow-up.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("ss_p"), "Share screening positive", 0.05, 0.25, 0.12, 0.01), sliderInput(ns("ss_r"), "Share reaching the outcome", 0.05, 0.6, 0.20, 0.01),
                                     numericInput(ns("ss_u"), "New pregnant users per month", 300, 10, 100000, 10), numericInput(ns("ss_n"), "Confirmed participants today", 80, 0, 100000, 10)),
                             column(8, uiOutput(ns("ss_kpi")), plotlyOutput(ns("ss_plot"), height = "280px"))),
  server = function(input, output, session) {
    output$ss_kpi <- renderUI({ p <- input$ss_p; r <- input$ss_r; need <- ceiling(100 / p); rec <- ceiling(need / r); mon <- rec / max(1, input$ss_u %||% 1); have <- (input$ss_n %||% 0) * r * p
      mx_kpi_row(mx_kpi(format(need, big.mark = ","), "women with an outcome to test a score", MX$accent, sub = "D3 at 12%: about 850"),
                 mx_kpi(format(rec, big.mark = ","), "women to recruit", MX$warn),
                 mx_kpi(sprintf("~%.0f + 9", mon), "months to recruit, plus follow-up", MX$info),
                 mx_kpi(sprintf("%.1f", have), "outcome cases from today's cohort", if (have >= 100) MX$ok else MX$err, sub = "floor: 100")) })
    output$ss_plot <- renderPlotly({ rr <- seq(0.05, 0.6, 0.01); need <- ceiling(100 / input$ss_p)
      plot_ly(x = 100 * rr, y = need / rr, type = "scatter", mode = "lines", name = "to test a score", line = list(color = "#224B4D", width = 3)) %>%
        add_trace(y = 1000 / rr, name = "to develop (~1,000 with outcome)", line = list(color = "#9A5F12", width = 3, dash = "dash")) %>%
        add_trace(x = 100 * input$ss_r, y = need / input$ss_r, mode = "markers", marker = list(size = 12, color = "#B23B22"), name = "your setting", showlegend = FALSE) %>%
        mx_layout(xt = "share reaching the outcome (%)", yt = "women to recruit (log)") %>% plotly::layout(yaxis = list(type = "log")) })
  })

# ---------------------------------------------------------------- D5 synthetic model
MX_VIZ$mx_synthmodel <- list(title = "Prove the pipeline on a synthetic cohort",
  desc = "Generate a synthetic cohort, fit a logistic regression at the prediction time and evaluate it on a held-out split. Turn on the leaked feature to see an inflated AUC. Every number here is synthetic and is not a finding.",
  ui = function(ns) fluidRow(column(4, numericInput(ns("sm_n"), "Synthetic pregnancies", 850, 100, 20000, 50), sliderInput(ns("sm_eff"), "Strength of the simulated signal", 0, 2, 0.8, 0.1),
                                     checkboxInput(ns("sm_leak"), "Include a feature recorded after the prediction time", FALSE), actionButton(ns("sm_go"), "Generate and fit", class = "mx-btn")),
                             column(8, uiOutput(ns("sm_kpi")), plotlyOutput(ns("sm_plot"), height = "300px"))),
  server = function(input, output, session) {
    fit <- eventReactive(input$sm_go, { set.seed(100 + as.integer(input$sm_go)); n <- input$sm_n; b <- input$sm_eff
      hist <- rbinom(n, 1, 0.25); stress <- rnorm(n); support <- rnorm(n); phq_b <- pmax(0, round(rnorm(n, 5 + 3 * hist, 3)))
      lp <- -2.4 + b * (0.9 * hist + 0.5 * stress - 0.4 * support + 0.12 * phq_b); y <- rbinom(n, 1, plogis(lp))
      post <- y * 1.5 + rnorm(n)   # recorded after the prediction time
      d <- data.frame(y, hist, stress, support, phq_b, post); tr <- sample(n, 0.7 * n); te <- setdiff(seq_len(n), tr)
      f <- if (isTRUE(input$sm_leak)) y ~ hist + stress + support + phq_b + post else y ~ hist + stress + support + phq_b
      m <- suppressWarnings(glm(f, binomial, d[tr, ])); pr <- predict(m, d[te, ], type = "response"); yt <- d$y[te]
      r <- rank(pr); np <- sum(yt == 1); nn <- sum(yt == 0); auc <- if (np && nn) (sum(r[yt == 1]) - np * (np + 1) / 2) / (np * nn) else NA
      q <- cut(pr, unique(quantile(pr, seq(0, 1, 0.1))), include.lowest = TRUE)
      list(auc = auc, prev = mean(y), cal = data.frame(pred = tapply(pr, q, mean), obs = tapply(yt, q, mean)), events = sum(y)) }, ignoreNULL = FALSE)
    output$sm_kpi <- renderUI({ f <- fit(); tagList(
      mx_kpi_row(mx_kpi(sprintf("%.3f", f$auc), "held-out AUC (synthetic)", if (isTRUE(input$sm_leak)) MX$err else MX$info), mx_kpi(sprintf("%.1f%%", 100 * f$prev), "simulated prevalence", MX$mute),
                 mx_kpi(f$events, "simulated outcome events", MX$accent)),
      mx_callout(if (isTRUE(input$sm_leak)) "The leaked feature inflates the AUC: the model is using information it would not have at the prediction time. The leakage check exists to fail this build." else "Synthetic result: it shows the pipeline runs end to end. It says nothing about how a real model would perform.", "warn")) })
    output$sm_plot <- renderPlotly({ f <- fit(); c <- f$cal
      plot_ly(x = c$pred, y = c$obs, type = "scatter", mode = "lines+markers", name = "model", line = list(color = "#276B55", width = 3), marker = list(size = 9)) %>%
        add_trace(x = c(0, 1), y = c(0, 1), mode = "lines", name = "perfect calibration", line = list(color = "#55736E", dash = "dash")) %>%
        mx_layout(xt = "mean predicted risk (decile)", yt = "observed outcome rate", title = "Calibration (synthetic, held-out)") %>% plotly::layout(xaxis = list(range = c(0, max(1e-3, max(c$pred, c$obs)) * 1.1)), yaxis = list(range = c(0, max(1e-3, max(c$pred, c$obs)) * 1.1))) })
  })

# ---------------------------------------------------------------- D6 escalation load
MX_VIZ$mx_escalation <- list(title = "Can the responder keep up? (simulated)",
  desc = "Weekly item 9 positives from the enrolled cohort, against the responder's capacity within the agreed timeframe. Shows why the route and its capacity are agreed before enrolment.",
  ui = function(ns) fluidRow(column(4, numericInput(ns("es_n"), "Women enrolled", 80, 1, 50000, 10), sliderInput(ns("es_rate"), "Share with a positive item 9 at a visit", 0.01, 0.15, 0.05, 0.005),
                                     sliderInput(ns("es_visits"), "Visits per woman per month", 0.25, 4, 1, 0.25), numericInput(ns("es_cap"), "Responder capacity (contacts per week)", 5, 0, 500, 1)),
                             column(8, uiOutput(ns("es_kpi")), plotlyOutput(ns("es_plot"), height = "260px"))),
  server = function(input, output, session) {
    sim <- reactive({ set.seed(9); lam <- input$es_n * input$es_visits * 12 / 52 * input$es_rate; wk <- rpois(26, lam); cap <- input$es_cap %||% 0
      backlog <- numeric(26); b <- 0; for (i in 1:26) { b <- max(0, b + wk[i] - cap); backlog[i] <- b }; list(wk = wk, backlog = backlog, lam = lam, cap = cap) })
    output$es_kpi <- renderUI({ s <- sim(); mx_kpi_row(mx_kpi(sprintf("%.1f", s$lam), "expected positives per week", MX$info),
      mx_kpi(sum(s$backlog > 0), "weeks with a backlog (of 26)", if (any(s$backlog > 0)) MX$err else MX$ok), mx_kpi(max(s$backlog), "largest backlog", MX$warn)) })
    output$es_plot <- renderPlotly({ s <- sim(); plot_ly(x = 1:26, y = s$wk, type = "bar", name = "positives", marker = list(color = "#2E6F66")) %>%
      add_trace(y = s$backlog, type = "scatter", mode = "lines", name = "backlog", line = list(color = "#B23B22", width = 3)) %>%
      mx_layout(xt = "week", yt = "contacts") %>% plotly::layout(shapes = list(list(type = "line", xref = "paper", x0 = 0, x1 = 1, y0 = s$cap, y1 = s$cap, line = list(color = "#9A5F12", dash = "dash")))) })
  })

# ---------------------------------------------------------------- D5b what a flag means (D3 section 3)
MX_VIZ$mx_flag <- list(title = "What a flag actually means",
  desc = "D3's worked example uses 1,000 women, 12% screening positive and 250 flagged, close to the best published questionnaire model (90 true positives). Change the inputs to see how many flagged women would not have screened positive.",
  ui = function(ns) fluidRow(column(4, numericInput(ns("fl_n"), "Women", 1000, 100, 100000, 100), sliderInput(ns("fl_p"), "Share screening positive", 0.05, 0.25, 0.12, 0.01),
                                     sliderInput(ns("fl_f"), "Share flagged", 0.05, 0.6, 0.25, 0.01), sliderInput(ns("fl_s"), "Sensitivity (positives caught)", 0.3, 0.95, 0.75, 0.01)),
                             column(8, tags$span(class = "mx-src", "WORKED EXAMPLE FROM D3"), uiOutput(ns("fl_kpi")), plotlyOutput(ns("fl_plot"), height = "250px"))),
  server = function(input, output, session) {
    v <- reactive({ n <- input$fl_n %||% 1000; pos <- round(n * input$fl_p); fl <- round(n * input$fl_f); tp <- min(round(pos * input$fl_s), fl); fp <- fl - tp
      list(n = n, pos = pos, fl = fl, tp = tp, fp = fp, fn = pos - tp, tn = n - pos - fp) })
    output$fl_kpi <- renderUI({ x <- v(); mx_kpi_row(mx_kpi(x$tp, "flagged and screen positive", MX$ok), mx_kpi(x$fp, "flagged, would not screen positive", MX$warn),
      mx_kpi(x$fn, "screen positive but not flagged", MX$err), mx_kpi(sprintf("%.0f%%", 100 * x$tp / max(1, x$fl)), "of flagged women screen positive (PPV)", MX$info)) })
    output$fl_plot <- renderPlotly({ x <- v(); plot_ly(x = c("Flagged", "Not flagged"), y = c(x$tp, x$fn), type = "bar", name = "screen positive", marker = list(color = "#B23B22")) %>%
      add_trace(y = c(x$fp, x$tn), name = "screen negative", marker = list(color = "#B0D4CC")) %>% mx_layout(yt = "women") %>% plotly::layout(barmode = "stack") })
  })
