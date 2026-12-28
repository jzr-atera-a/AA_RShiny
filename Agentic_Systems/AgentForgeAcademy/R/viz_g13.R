# R/viz_g13.R — interactive visualisations for group 13 (ML Design Patterns).

DP_COL <- "#4D7C0F"

# ---------------------------------------------------------------- hashing collisions + cross cardinality
VIZ$hash_collide <- list(title = "Hash buckets, collisions and cross explosion",
  desc = "How many buckets does a hashed feature need? The curve is the expected share of values that collide; the bars show how feature crosses multiply cardinality.",
  ui = function(ns) fluidRow(column(4, numericInput(ns("hc_n"), "Distinct values N", 100000, min = 10), sliderInput(ns("hc_lb"), "Buckets B (log10)", 2, 8, 5, step = 0.25),
                                    tags$hr(), numericInput(ns("hc_a"), "Cardinality of feature A", 400, min = 1), numericInput(ns("hc_b"), "Cardinality of feature B", 24, min = 1), numericInput(ns("hc_c"), "Cardinality of feature C", 7, min = 1)),
                             column(8, uiOutput(ns("hc_kpi")), plotlyOutput(ns("hc_plot"), height = "260px"), plotlyOutput(ns("hc_cross"), height = "200px"))),
  server = function(input, output, session) {
    output$hc_kpi <- renderUI({ n <- max(1, input$hc_n %||% 1); B <- 10^input$hc_lb; p <- 1 - exp(-(n - 1) / B)
      kpi_row(kpi(format(round(B), big.mark = ","), "buckets", DP_COL), kpi(sprintf("%.1f%%", 100 * p), "values sharing a bucket", if (p > 0.2) PAL$err else PAL$ok), kpi(sprintf("%.0f MB", B * 32 * 4 / 1e6), "embedding table at d = 32", PAL$info)) })
    output$hc_plot <- renderPlotly({ n <- max(1, input$hc_n %||% 1); lb <- seq(2, 8, 0.05); p <- 1 - exp(-(n - 1) / 10^lb)
      plot_ly(x = 10^lb, y = 100 * p, type = "scatter", mode = "lines", line = list(color = DP_COL, width = 3), name = "collision share") %>%
        add_markers(x = 10^input$hc_lb, y = 100 * (1 - exp(-(n - 1) / 10^input$hc_lb)), marker = list(size = 13, color = PAL$warn), name = "your B") %>%
        af_layout(xt = "buckets B", yt = "% of values colliding", legend = FALSE) %>% layout(xaxis = list(type = "log")) })
    output$hc_cross <- renderPlotly({ a <- input$hc_a %||% 1; b <- input$hc_b %||% 1; c <- input$hc_c %||% 1; lab <- c("A", "A \u00D7 B", "A \u00D7 B \u00D7 C"); v <- c(a, a * b, a * b * c)
      plot_ly(x = lab, y = v, type = "bar", marker = list(color = c("#BEF264", "#84CC16", DP_COL)), text = format(v, big.mark = ","), textposition = "outside") %>% af_layout(yt = "distinct values (log)", legend = FALSE) %>% layout(yaxis = list(type = "log")) })
  })

# ---------------------------------------------------------------- rebalancing
rb_data <- local({ set.seed(21); n <- 6000; y <- rbinom(n, 1, 0.02); x1 <- rnorm(n, 1.6 * y); x2 <- rnorm(n, 0.9 * y); data.frame(y, x1, x2) })
VIZ$rebalance_sim <- list(title = "Rebalancing a rare class (2% positive)",
  desc = "Train a logistic model with no rebalancing, with downsampling of the majority, or with class weights. Compare PR curves, the recall you get at your threshold, and what happens to calibration.",
  ui = function(ns) fluidRow(column(4, radioButtons(ns("rb_m"), "Strategy", c("None" = "none", "Downsample majority to 1:k" = "down", "Class weights" = "weight"), "none"),
                                    sliderInput(ns("rb_k"), "k for downsampling (negatives per positive)", 1, 20, 4), sliderInput(ns("rb_t"), "Threshold", 0.02, 0.9, 0.5, step = 0.01)),
                             column(8, uiOutput(ns("rb_kpi")), plotlyOutput(ns("rb_pr"), height = "300px"))),
  server = function(input, output, session) {
    fit <- reactive({ d <- rb_data; set.seed(1); idx <- sample(nrow(d), 0.7 * nrow(d)); tr <- d[idx, ]; te <- d[-idx, ]; w <- NULL
      if (input$rb_m == "down") { pos <- tr[tr$y == 1, ]; neg <- tr[tr$y == 0, ]; tr <- rbind(pos, neg[sample(nrow(neg), min(nrow(neg), input$rb_k * nrow(pos))), ]) }
      if (input$rb_m == "weight") w <- ifelse(tr$y == 1, sum(tr$y == 0) / sum(tr$y == 1), 1)
      m <- suppressWarnings(glm(y ~ x1 + x2, binomial, tr, weights = w)); list(te = te, p = predict(m, te, type = "response")) })
    output$rb_kpi <- renderUI({ f <- fit(); yh <- f$p >= input$rb_t; tp <- sum(yh & f$te$y == 1)
      kpi_row(kpi(sprintf("%.0f%%", 100 * tp / max(1, sum(f$te$y))), "recall", DP_COL), kpi(sprintf("%.0f%%", 100 * tp / max(1, sum(yh))), "precision", PAL$info),
              kpi(sprintf("%.3f", mean(f$p)), sprintf("mean score (true rate %.3f)", mean(f$te$y)), if (abs(mean(f$p) - mean(f$te$y)) > 0.02) PAL$err else PAL$ok)) })
    output$rb_pr <- renderPlotly({ f <- fit(); th <- sort(unique(quantile(f$p, seq(0, 1, 0.01)))); y <- f$te$y
      pr <- t(vapply(th, function(t) { yh <- f$p >= t; c(sum(yh & y == 1) / max(1, sum(y)), sum(yh & y == 1) / max(1, sum(yh))) }, c(0, 0)))
      plot_ly(x = pr[, 1], y = pr[, 2], type = "scatter", mode = "lines", line = list(color = DP_COL, width = 3), name = "PR curve") %>% af_layout(xt = "recall", yt = "precision", legend = FALSE) %>% layout(yaxis = list(range = c(0, 1))) })
  })

# ---------------------------------------------------------------- HPO race
hpo_f <- function(lr, d) exp(-60 * (lr - 0.37)^2) * (0.85 + 0.15 * exp(-8 * (d - 0.6)^2))
VIZ$hpo_race <- list(title = "Grid, random and adaptive search on the same budget",
  desc = "The score depends strongly on the learning rate and weakly on depth. Each method gets the same number of trials. The 'adaptive' search samples around the best points found so far, a simple stand-in for Bayesian optimisation.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("hp_n"), "Trials", 4, 64, 16, step = 4), numericInput(ns("hp_seed"), "Random seed", 7)),
                             column(8, fluidRow(column(7, plotlyOutput(ns("hp_map"), height = "330px")), column(5, plotlyOutput(ns("hp_curve"), height = "330px"))))),
  server = function(input, output, session) {
    runs <- reactive({ n <- input$hp_n; k <- max(2, round(sqrt(n))); g <- expand.grid(lr = seq(0.05, 0.95, length.out = k), d = seq(0.05, 0.95, length.out = k))[seq_len(min(n, k * k)), ]
      set.seed(input$hp_seed); r <- data.frame(lr = runif(n), d = runif(n))
      a <- data.frame(lr = runif(4), d = runif(4)); while (nrow(a) < n) { s <- hpo_f(a$lr, a$d); b <- a[order(-s)[1:2], ]; j <- sample(2, 1); a <- rbind(a, data.frame(lr = min(1, max(0, b$lr[j] + rnorm(1, 0, 0.08))), d = min(1, max(0, b$d[j] + rnorm(1, 0, 0.15))))) }
      rbind(cbind(g, m = "Grid", i = seq_len(nrow(g))), cbind(r, m = "Random", i = seq_len(n)), cbind(a, m = "Adaptive", i = seq_len(n))) })
    output$hp_map <- renderPlotly({ x <- seq(0, 1, 0.02); z <- outer(x, x, function(a, b) hpo_f(b, a)); r <- runs()
      plot_ly() %>% add_contour(x = x, y = x, z = z, colorscale = "Greens", showscale = FALSE, contours = list(coloring = "heatmap")) %>%
        add_markers(data = r, x = ~lr, y = ~d, symbol = ~m, color = I("#0F172A"), marker = list(size = 8)) %>% af_layout(xt = "learning rate (scaled)", yt = "depth (scaled)") })
    output$hp_curve <- renderPlotly({ r <- runs(); r$s <- hpo_f(r$lr, r$d); p <- plot_ly()
      for (mm in c("Grid", "Random", "Adaptive")) { q <- r[r$m == mm, ]; p <- p %>% add_lines(x = q$i, y = cummax(q$s), name = mm, line = list(width = 3)) }
      p %>% af_layout(xt = "trial", yt = "best score so far") })
  })

# ---------------------------------------------------------------- two-phase predictions
tp_data <- local({ set.seed(4); n <- 3000; hard <- runif(n) < 0.3; conf <- ifelse(hard, rbeta(n, 3, 3), rbeta(n, 9, 1.3)); edge_ok <- runif(n) < ifelse(hard, 0.55, 0.97); cloud_ok <- runif(n) < ifelse(hard, 0.9, 0.99); data.frame(conf, edge_ok, cloud_ok) })
VIZ$two_phase <- list(title = "Two-phase predictions: where to draw the line",
  desc = "A small edge model answers when it is confident; otherwise the case goes to the large cloud model. Set the confidence threshold and the relative costs.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("tp_tau"), "Confidence threshold \u03C4", 0, 1, 0.75, step = 0.01), numericInput(ns("tp_cc"), "Cost per cloud call", 1, min = 0, step = 0.1),
                                    numericInput(ns("tp_ce"), "Cost per edge call", 0.02, min = 0, step = 0.01), numericInput(ns("tp_lat"), "Cloud round-trip latency (ms)", 350, min = 0)),
                             column(8, uiOutput(ns("tp_kpi")), plotlyOutput(ns("tp_plot"), height = "300px"))),
  server = function(input, output, session) {
    ev <- function(tau) { d <- tp_data; cl <- d$conf < tau; c(share = mean(cl), acc = mean(ifelse(cl, d$cloud_ok, d$edge_ok)), cost = mean(ifelse(cl, input$tp_cc + input$tp_ce, input$tp_ce))) }
    output$tp_kpi <- renderUI({ e <- ev(input$tp_tau)
      kpi_row(kpi(sprintf("%.0f%%", 100 * e[["share"]]), "sent to cloud", PAL$info), kpi(sprintf("%.1f%%", 100 * e[["acc"]]), "accuracy", DP_COL), kpi(sprintf("%.3f", e[["cost"]]), "cost per request", PAL$warn),
              kpi(sprintf("%.0f ms", e[["share"]] * input$tp_lat + 15), "mean latency", PAL$mute)) })
    output$tp_plot <- renderPlotly({ tt <- seq(0, 1, 0.02); m <- t(vapply(tt, ev, c(share = 0, acc = 0, cost = 0)))
      plot_ly(x = tt) %>% add_lines(y = m[, "acc"], name = "accuracy", line = list(color = DP_COL, width = 3)) %>% add_lines(y = m[, "share"], name = "cloud share", line = list(color = PAL$info, dash = "dot")) %>%
        add_lines(y = m[, "cost"] / max(m[, "cost"]), name = "cost (relative)", line = list(color = PAL$warn)) %>% af_layout(xt = "threshold \u03C4", yt = "") %>%
        layout(shapes = list(list(type = "line", yref = "paper", y0 = 0, y1 = 1, x0 = input$tp_tau, x1 = input$tp_tau, line = list(color = PAL$ink, dash = "dash")))) })
  })

# ---------------------------------------------------------------- repeatable splitting
rs_flights <- local({ set.seed(13); days <- seq(as.Date("2026-01-01"), by = "day", length.out = 120); storm <- runif(120) < 0.15
  d <- data.frame(day = rep(days, each = 25)); d$storm <- rep(storm, each = 25); d$delay <- rbinom(nrow(d), 1, ifelse(d$storm, 0.7, 0.12)); d$hash <- vapply(as.character(d$day), function(s) sum(utf8ToInt(s) * seq_along(utf8ToInt(s))) %% 100, 0); d })
VIZ$repeat_split <- list(title = "Split by row or by day: the leakage you cannot see",
  desc = "120 days of flights; storms delay most flights on the day. A model that memorises 'storm days' looks brilliant when flights from the same day are on both sides of the split.",
  ui = function(ns) fluidRow(column(4, radioButtons(ns("rs_how"), "Split", c("Random rows" = "row", "Hash of the date" = "day"), "row"), sliderInput(ns("rs_pct"), "Training share", 50, 90, 80, step = 5)),
                             column(8, uiOutput(ns("rs_kpi")), plotlyOutput(ns("rs_plot"), height = "280px"))),
  server = function(input, output, session) {
    res <- reactive({ d <- rs_flights; set.seed(2); tr <- if (input$rs_how == "row") runif(nrow(d)) < input$rs_pct / 100 else d$hash < input$rs_pct
      dayrate <- tapply(d$delay[tr], as.character(d$day[tr]), mean); pred <- dayrate[as.character(d$day[!tr])]; pred[is.na(pred)] <- mean(d$delay[tr])
      list(d = d, tr = tr, auc = auc_fast(d$delay[!tr], pred), shared = mean(unique(d$day[!tr]) %in% unique(d$day[tr]))) })
    output$rs_kpi <- renderUI({ r <- res(); kpi_row(kpi(sprintf("%.3f", r$auc), "test AUC of 'memorise the day'", if (r$auc > 0.7) PAL$err else PAL$ok), kpi(sprintf("%.0f%%", 100 * r$shared), "test days also seen in training", DP_COL)) })
    output$rs_plot <- renderPlotly({ r <- res(); s <- aggregate(cbind(train = r$tr, test = !r$tr) ~ day, data = data.frame(day = r$d$day, tr = r$tr), FUN = sum)
      plot_ly(s, x = ~day) %>% add_bars(y = ~train, name = "train flights", marker = list(color = DP_COL)) %>% add_bars(y = ~test, name = "test flights", marker = list(color = PAL$warn)) %>% af_layout(yt = "flights per day") %>% layout(barmode = "stack") })
  })

# ---------------------------------------------------------------- fairness lens
fl_data <- local({ set.seed(31); n <- 4000; g <- sample(c("A", "B"), n, TRUE); y <- rbinom(n, 1, ifelse(g == "A", 0.45, 0.30)); s <- plogis(-0.6 + 2.2 * y + ifelse(g == "B", -0.5, 0) + rnorm(n)); data.frame(g, y, s, stringsAsFactors = FALSE) })
VIZ$fairness_lens <- list(title = "Fairness lens: one threshold or two?",
  desc = "A credit model scores two groups with different base rates, and scores group B lower for the same qualification. Move the thresholds and watch approval rates, true positive rates and accuracy.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("fl_ta"), "Threshold for group A", 0.1, 0.9, 0.5, step = 0.01), sliderInput(ns("fl_tb"), "Threshold for group B", 0.1, 0.9, 0.5, step = 0.01),
                                    actionButton(ns("fl_eo"), "Equalise true positive rates", class = "af-btn-ghost"), actionButton(ns("fl_dp"), "Equalise approval rates", class = "af-btn-ghost"),
                                    callout("Group-specific thresholds may be unlawful in some domains; this tool shows the trade-off, not a recommendation.", "warn")),
                             column(8, uiOutput(ns("fl_kpi")), plotlyOutput(ns("fl_plot"), height = "280px"))),
  server = function(input, output, session) {
    st <- function(g, t) { d <- fl_data[fl_data$g == g, ]; yh <- d$s >= t; c(rate = mean(yh), tpr = mean(yh[d$y == 1]), acc = mean(yh == (d$y == 1))) }
    observeEvent(input$fl_eo, { target <- st("A", input$fl_ta)[["tpr"]]; tt <- seq(0.1, 0.9, 0.01); updateSliderInput(session, "fl_tb", value = tt[which.min(abs(vapply(tt, function(t) st("B", t)[["tpr"]], 0) - target))]) })
    observeEvent(input$fl_dp, { target <- st("A", input$fl_ta)[["rate"]]; tt <- seq(0.1, 0.9, 0.01); updateSliderInput(session, "fl_tb", value = tt[which.min(abs(vapply(tt, function(t) st("B", t)[["rate"]], 0) - target))]) })
    output$fl_kpi <- renderUI({ a <- st("A", input$fl_ta); b <- st("B", input$fl_tb); n <- table(fl_data$g); acc <- (a[["acc"]] * n[["A"]] + b[["acc"]] * n[["B"]]) / sum(n)
      kpi_row(kpi(sprintf("%.2f", abs(a[["rate"]] - b[["rate"]])), "demographic-parity gap", if (abs(a[["rate"]] - b[["rate"]]) > 0.1) PAL$err else PAL$ok),
              kpi(sprintf("%.2f", abs(a[["tpr"]] - b[["tpr"]])), "equal-opportunity gap", if (abs(a[["tpr"]] - b[["tpr"]]) > 0.1) PAL$err else PAL$ok), kpi(sprintf("%.1f%%", 100 * acc), "overall accuracy", DP_COL)) })
    output$fl_plot <- renderPlotly({ a <- st("A", input$fl_ta); b <- st("B", input$fl_tb); m <- c("Approval rate", "True positive rate", "Accuracy")
      plot_ly(x = m) %>% add_bars(y = unname(a), name = "Group A", marker = list(color = DP_COL)) %>% add_bars(y = unname(b), name = "Group B", marker = list(color = "#A3E635")) %>% af_layout() %>% layout(barmode = "group", yaxis = list(range = c(0, 1))) })
  })
