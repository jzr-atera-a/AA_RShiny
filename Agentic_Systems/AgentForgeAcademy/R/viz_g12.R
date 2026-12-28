# R/viz_g12.R — interactive visualisations for group 12 (Recommender Systems).

RS_COL <- "#EA580C"
# A small MovieGEEK-like world shared by several tools
RS_ITEMS <- c("Alien", "Gravity", "Interstellar", "Heat", "Ocean's 11", "Inception", "Am\u00E9lie", "Notting Hill", "Up", "Toy Story")
RS_USERS <- c("Ana", "Ben", "Caro", "Dev", "Eli", "Fay", "Gus", "Hana")
RS_M <- matrix(c(5,4,5,NA,2,4,NA,1,NA,2,  4,5,4,2,NA,5,1,NA,2,NA,  NA,2,NA,5,5,4,NA,2,1,NA,  2,NA,1,4,5,NA,2,NA,NA,1,
                 NA,1,2,NA,1,2,5,5,4,NA,  1,NA,NA,1,2,1,4,5,5,4,  5,5,NA,3,NA,5,NA,NA,3,3,  NA,NA,2,1,NA,2,5,4,NA,5), nrow = 8, byrow = TRUE, dimnames = list(RS_USERS, RS_ITEMS))

# ---------------------------------------------------------------- implicit ratings
VIZ$implicit_rating <- list(title = "From events to implicit ratings",
  desc = "Forty days of events for four users. Set the weight of each event type and the decay rate; the heatmap shows the resulting 0\u201310 implicit ratings, scaled per user as in Falk (2019, ch. 4).",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("ir_view"), "Weight: view", 0, 5, 1, step = 0.5), sliderInput(ns("ir_trailer"), "Weight: trailer", 0, 5, 2, step = 0.5),
                                    sliderInput(ns("ir_list"), "Weight: watch list", 0, 10, 3, step = 0.5), sliderInput(ns("ir_buy"), "Weight: buy", 0, 20, 10, step = 1),
                                    sliderInput(ns("ir_half"), "Half-life (days)", 1, 60, 14), checkboxInput(ns("ir_scale"), "Scale per user to 0\u201310", TRUE)),
                             column(8, plotlyOutput(ns("ir_heat"), height = "300px"), plotlyOutput(ns("ir_tl"), height = "220px"))),
  server = function(input, output, session) {
    ev <- local({ set.seed(9); n <- 120; data.frame(user = sample(RS_USERS[1:4], n, TRUE), item = sample(RS_ITEMS, n, TRUE, prob = c(3, 2, 3, 2, 2, 3, 1, 1, 1, 2)),
      type = sample(c("view", "trailer", "list", "buy"), n, TRUE, prob = c(.6, .2, .12, .08)), day = sample(1:40, n, TRUE), stringsAsFactors = FALSE) })
    rat <- reactive({ w <- c(view = input$ir_view, trailer = input$ir_trailer, list = input$ir_list, buy = input$ir_buy); lam <- log(2) / input$ir_half
      v <- w[ev$type] * exp(-lam * (40 - ev$day)); m <- tapply(v, list(factor(ev$user, levels = RS_USERS[1:4]), factor(ev$item, levels = RS_ITEMS)), sum); m[is.na(m)] <- 0
      if (isTRUE(input$ir_scale)) m <- t(apply(m, 1, function(r) if (max(r) > 0) 10 * r / max(r) else r)); m })
    output$ir_heat <- renderPlotly({ m <- rat()
      plot_ly(x = colnames(m), y = rownames(m), z = round(m, 1), type = "heatmap", colors = colorRampPalette(c("#FFF7ED", RS_COL, "#7C2D12"))(50), text = round(m, 1), texttemplate = "%{text}", hovertemplate = "%{y} \u00D7 %{x}: %{z}<extra></extra>") %>%
        af_layout(title = "Implicit rating matrix", legend = FALSE) })
    output$ir_tl <- renderPlotly({ lam <- log(2) / input$ir_half; d <- 0:40
      plot_ly(x = 40 - d, y = exp(-lam * d), type = "scatter", mode = "lines", fill = "tozeroy", line = list(color = RS_COL)) %>% af_layout(xt = "event day (today = 40)", yt = "weight multiplier", legend = FALSE) })
  })

# ---------------------------------------------------------------- Bayesian average + association rules
VIZ$bayes_avg <- list(title = "Bayesian average: who really is 'highest rated'?",
  desc = "Twelve films with very different numbers of ratings. Raise the prior weight C and watch films with a handful of perfect scores fall below well-evidenced favourites.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("ba_c"), "Prior weight C (pseudo-ratings at the global mean)", 0, 200, 25, step = 5), uiOutput(ns("ba_note"))),
                             column(8, plotlyOutput(ns("ba_plot"), height = "380px"))),
  server = function(input, output, session) {
    d <- data.frame(film = c("Tiny festival gem", "Cult classic", "Blockbuster", "Award winner", "Family hit", "Critics' darling", "Sequel", "Remake", "B-movie", "Debut", "Documentary", "Flop"),
                    n = c(3, 40, 2400, 900, 1500, 120, 800, 300, 25, 8, 60, 400), mean = c(5, 4.7, 4.4, 4.6, 4.2, 4.5, 3.6, 3.1, 2.9, 4.9, 4.3, 2.2), stringsAsFactors = FALSE)
    m <- sum(d$n * d$mean) / sum(d$n)
    out <- reactive({ d$bayes <- (input$ba_c * m + d$n * d$mean) / (input$ba_c + d$n); d$rank_raw <- rank(-d$mean, ties.method = "first"); d$rank_b <- rank(-d$bayes, ties.method = "first"); d })
    output$ba_plot <- renderPlotly({ x <- out(); x <- x[order(x$bayes), ]
      plot_ly(x, y = ~factor(film, levels = film)) %>% add_segments(x = ~mean, xend = ~bayes, yend = ~factor(film, levels = film), line = list(color = "#FDBA74", width = 3), showlegend = FALSE) %>%
        add_markers(x = ~mean, name = "raw mean", marker = list(color = "#CBD5E1", size = 10)) %>%
        add_markers(x = ~bayes, name = "Bayesian average", marker = list(color = RS_COL, size = ~pmin(22, 6 + sqrt(n) / 3)), text = ~sprintf("%s: %d ratings", film, n), hoverinfo = "text+x") %>%
        af_layout(xt = "rating", title = sprintf("Global mean m = %.2f", m)) %>% layout(yaxis = list(title = "")) })
    output$ba_note <- renderUI({ x <- out(); top <- x$film[which.min(x$rank_b)]; raw <- x$film[which.min(x$rank_raw)]
      tagList(kpi_row(kpi(raw, "top by raw mean", PAL$mute), kpi(top, "top by Bayesian average", RS_COL)),
              callout(sprintf("A sensible C is close to the typical number of ratings per item; here the median is %d.", as.integer(median(x$n))), "tip")) })
  })

# ---------------------------------------------------------------- CF neighbours
VIZ$cf_neighbours <- list(title = "Collaborative filtering, step by step",
  desc = "A small rating matrix (eight users, ten films). Choose a user and a film they have not rated, the similarity measure and k. The tool finds the neighbours and builds the prediction, as in MovieGEEK's item-based recommender.",
  ui = function(ns) fluidRow(column(4, selectInput(ns("cf_user"), "User", RS_USERS, "Ana"), uiOutput(ns("cf_item_ui")),
                                    radioButtons(ns("cf_mode"), "Method", c("Item-based (adjusted cosine)" = "item", "User-based (Pearson)" = "user"), "item"), sliderInput(ns("cf_k"), "Neighbours k", 1, 6, 3), uiOutput(ns("cf_pred"))),
                             column(8, plotlyOutput(ns("cf_heat"), height = "300px"), plotlyOutput(ns("cf_nb"), height = "230px"))),
  server = function(input, output, session) {
    M <- RS_M; C <- sweep(M, 1, rowMeans(M, na.rm = TRUE))
    simf <- function(x, y) { k <- !is.na(x) & !is.na(y); if (sum(k) < 2) return(0); a <- x[k]; b <- y[k]; d <- sqrt(sum(a^2)) * sqrt(sum(b^2)); if (d == 0) 0 else sum(a * b) / d }
    output$cf_item_ui <- renderUI(selectInput(session$ns("cf_item"), "Film to predict (unrated by this user)", names(which(is.na(M[input$cf_user, ])))))
    nb <- reactive({ u <- input$cf_user; i <- input$cf_item; req(u, i, i %in% colnames(M), is.na(M[u, i]))
      if (input$cf_mode == "item") { cand <- names(which(!is.na(M[u, ]))); s <- vapply(cand, function(j) simf(C[, i], C[, j]), 0)
        data.frame(name = cand, sim = s, r = M[u, cand] - mean(M[u, ], na.rm = TRUE), raw = M[u, cand], stringsAsFactors = FALSE)
      } else { cand <- setdiff(names(which(!is.na(M[, i]))), u); s <- vapply(cand, function(v) simf(C[u, ], C[v, ]), 0)
        data.frame(name = cand, sim = s, r = M[cand, i] - rowMeans(M[cand, , drop = FALSE], na.rm = TRUE), raw = M[cand, i], stringsAsFactors = FALSE) } })
    top <- reactive({ d <- nb(); d <- d[d$sim > 0, ]; head(d[order(-d$sim), ], input$cf_k) })
    output$cf_pred <- renderUI({ t <- top(); mu <- mean(M[input$cf_user, ], na.rm = TRUE)
      p <- if (nrow(t)) mu + sum(t$sim * t$r) / sum(abs(t$sim)) else mu
      tagList(kpi_row(kpi(sprintf("%.2f", mu), "user's mean", PAL$mute), kpi(sprintf("%.2f", min(5, max(1, p))), "predicted rating", RS_COL)),
              if (!nrow(t)) callout("No positively similar neighbours: the prediction falls back to the user's mean.", "warn")) })
    output$cf_heat <- renderPlotly({ z <- M; hl <- matrix("", nrow(M), ncol(M)); hl[is.na(M)] <- "\u00B7"
      p <- plot_ly(x = colnames(M), y = rownames(M), z = z, type = "heatmap", colors = colorRampPalette(c("#FFF7ED", RS_COL))(5), text = ifelse(is.na(M), "", M), texttemplate = "%{text}", hovertemplate = "%{y} rated %{x}: %{z}<extra></extra>", showscale = FALSE)
      p %>% af_layout(legend = FALSE) %>% layout(yaxis = list(autorange = "reversed"), shapes = list(list(type = "rect", x0 = match(input$cf_item, colnames(M)) - 1.5, x1 = match(input$cf_item, colnames(M)) - 0.5,
        y0 = match(input$cf_user, rownames(M)) - 1.5, y1 = match(input$cf_user, rownames(M)) - 0.5, line = list(color = "#0F172A", width = 3)))) })
    output$cf_nb <- renderPlotly({ d <- nb(); d <- d[order(d$sim), ]; t <- top()
      plot_ly(d, x = ~sim, y = ~factor(name, levels = name), type = "bar", orientation = "h", marker = list(color = ifelse(d$name %in% t$name, RS_COL, "#E2E8F0")),
              text = ~sprintf("sim %.2f, rating %s", sim, raw), textposition = "auto") %>% af_layout(xt = if (input$cf_mode == "item") "similarity to the target film" else "similarity to the user", legend = FALSE) })
  })

# ---------------------------------------------------------------- FunkSVD trainer
VIZ$funk_svd <- list(title = "Train matrix factorisation and watch it learn",
  desc = "FunkSVD with biases on the same small matrix, trained by SGD on 80% of the known ratings and tested on 20%. Push the learning rate, factors and regularisation and watch overfitting appear. The right-hand chart places films in the first two latent dimensions.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("fs_k"), "Latent factors k", 1, 8, 2), sliderInput(ns("fs_lr"), "Learning rate \u03B7", 0.005, 0.1, 0.03, step = 0.005),
                                    sliderInput(ns("fs_reg"), "Regularisation \u03BB", 0, 0.5, 0.05, step = 0.01), sliderInput(ns("fs_ep"), "Epochs", 10, 300, 120, step = 10), uiOutput(ns("fs_kpi"))),
                             column(8, fluidRow(column(6, plotlyOutput(ns("fs_curve"), height = "300px")), column(6, plotlyOutput(ns("fs_space"), height = "300px"))))),
  server = function(input, output, session) {
    obs <- which(!is.na(RS_M), arr.ind = TRUE); set.seed(3); te <- sample(nrow(obs), round(0.2 * nrow(obs)))
    fit <- reactive({ k <- input$fs_k; lr <- input$fs_lr; reg <- input$fs_reg; set.seed(1)
      P <- matrix(rnorm(nrow(RS_M) * k, 0, 0.1), nrow(RS_M)); Q <- matrix(rnorm(ncol(RS_M) * k, 0, 0.1), ncol(RS_M)); bu <- rep(0, nrow(RS_M)); bi <- rep(0, ncol(RS_M))
      tr <- obs[-te, , drop = FALSE]; ts <- obs[te, , drop = FALSE]; mu <- mean(RS_M[tr]); hist <- data.frame(ep = integer(0), train = numeric(0), test = numeric(0))
      pr <- function(u, i) mu + bu[u] + bi[i] + sum(P[u, ] * Q[i, ])
      rmse <- function(x) sqrt(mean(apply(x, 1, function(r) (RS_M[r[1], r[2]] - pr(r[1], r[2]))^2)))
      for (e in seq_len(input$fs_ep)) { for (j in sample(nrow(tr))) { u <- tr[j, 1]; i <- tr[j, 2]; err <- RS_M[u, i] - pr(u, i)
          bu[u] <- bu[u] + lr * (err - reg * bu[u]); bi[i] <- bi[i] + lr * (err - reg * bi[i]); pu <- P[u, ]; P[u, ] <- pu + lr * (err * Q[i, ] - reg * pu); Q[i, ] <- Q[i, ] + lr * (err * pu - reg * Q[i, ]) }
        if (e %% max(1, input$fs_ep %/% 40) == 0 || e == 1) hist <- rbind(hist, data.frame(ep = e, train = rmse(tr), test = rmse(ts))) }
      list(hist = hist, Q = Q, bi = bi) })
    output$fs_curve <- renderPlotly({ h <- fit()$hist
      plot_ly(h, x = ~ep) %>% add_lines(y = ~train, name = "train RMSE", line = list(color = RS_COL, width = 3)) %>% add_lines(y = ~test, name = "test RMSE", line = list(color = "#0F172A", width = 3, dash = "dot")) %>% af_layout(xt = "epoch", yt = "RMSE") })
    output$fs_space <- renderPlotly({ Q <- fit()$Q; if (ncol(Q) < 2) Q <- cbind(Q, 0)
      plot_ly(x = Q[, 1], y = Q[, 2], type = "scatter", mode = "markers+text", text = RS_ITEMS, textposition = "top center", marker = list(size = 11, color = RS_COL)) %>% af_layout(xt = "factor 1", yt = "factor 2", title = "Films in latent space", legend = FALSE) })
    output$fs_kpi <- renderUI({ h <- fit()$hist; b <- which.min(h$test)
      tagList(kpi_row(kpi(sprintf("%.3f", tail(h$test, 1)), "final test RMSE", RS_COL), kpi(h$ep[b], "best epoch", PAL$ok)),
              if (tail(h$test, 1) > min(h$test) + 0.05) callout("Test error is rising while training error falls: overfitting. Increase \u03BB, reduce k, or stop earlier.", "warn")) })
  })

# ---------------------------------------------------------------- ranking metrics playground
VIZ$rank_metrics <- list(title = "Ranking metrics you can feel",
  desc = "A recommended top-10. Click the grade of each position (0 = irrelevant, 1\u20133 = relevance) and see precision, recall, MAP, NDCG and MRR react. Two relevant items were never recommended at all.",
  ui = function(ns) fluidRow(column(5, lapply(1:10, function(p) radioButtons(ns(paste0("rm_", p)), sprintf("Position %d", p), c("0" = 0, "1" = 1, "2" = 2, "3" = 3), selected = c(3, 0, 1, 0, 2, 0, 0, 1, 0, 0)[p], inline = TRUE)),
                                    sliderInput(ns("rm_k"), "Cut-off k", 1, 10, 5)),
                             column(7, uiOutput(ns("rm_kpi")), plotlyOutput(ns("rm_plot"), height = "330px"))),
  server = function(input, output, session) {
    g <- reactive(vapply(1:10, function(p) as.numeric(input[[paste0("rm_", p)]] %||% 0), 0))
    output$rm_kpi <- renderUI({ x <- g(); k <- input$rm_k; missed <- c(3, 2); rel <- c(x[x > 0], missed); top <- x[1:k]; hits <- top > 0
      p <- mean(hits); r <- sum(hits) / length(rel); ap <- if (any(hits)) sum(cumsum(hits)[hits] / which(hits)) / min(k, length(rel)) else 0
      dcg <- sum((2^top - 1) / log2(seq_len(k) + 1)); ideal <- sort(rel, TRUE)[1:min(k, length(rel))]; idcg <- sum((2^ideal - 1) / log2(seq_along(ideal) + 1))
      mrr <- if (any(hits)) 1 / which(hits)[1] else 0
      kpi_row(kpi(sprintf("%.2f", p), sprintf("precision@%d", k), RS_COL), kpi(sprintf("%.2f", r), sprintf("recall@%d", k), PAL$info), kpi(sprintf("%.2f", ap), "AP", PAL$warn), kpi(sprintf("%.2f", dcg / idcg), sprintf("NDCG@%d", k), PAL$ok), kpi(sprintf("%.2f", mrr), "MRR", PAL$mute)) })
    output$rm_plot <- renderPlotly({ x <- g(); k <- input$rm_k; disc <- 1 / log2(1:10 + 1)
      plot_ly(x = 1:10, y = (2^x - 1) * disc, type = "bar", marker = list(color = ifelse(1:10 <= k, RS_COL, "#FED7AA")), name = "discounted gain") %>%
        add_lines(x = 1:10, y = 7 * disc, name = "max gain per position (grade 3)", line = list(color = PAL$mute, dash = "dot")) %>% af_layout(xt = "position", yt = "(2^rel \u2212 1) / log2(pos + 1)") })
  })

# ---------------------------------------------------------------- funnel simulator
VIZ$funnel_sim <- list(title = "Design the funnel: candidates, recall and latency",
  desc = "Each stage keeps fewer candidates and spends more time on each. ANN search trades recall for speed. Find a design that fits 100 ms and keeps most of the items the heavy ranker would have chosen.",
  ui = function(ns) fluidRow(column(4, selectInput(ns("fn_ann"), "ANN index setting", c("Exact (brute force)" = "exact", "HNSW, high recall" = "hi", "HNSW, balanced" = "mid", "IVF-PQ, fast" = "fast"), "mid"),
                                    sliderInput(ns("fn_c1"), "Retrieved candidates", 200, 5000, 1000, step = 100), sliderInput(ns("fn_c2"), "After light ranker", 50, 1000, 300, step = 50),
                                    sliderInput(ns("fn_c3"), "After heavy ranker", 10, 200, 50, step = 10), numericInput(ns("fn_items"), "Catalogue size", 1e8, min = 1e4)),
                             column(8, uiOutput(ns("fn_kpi")), plotlyOutput(ns("fn_plot"), height = "320px"))),
  server = function(input, output, session) {
    est <- reactive({ ann <- switch(input$fn_ann, exact = list(ms = input$fn_items * 1e-7, rec = 1), hi = list(ms = 12, rec = 0.98), mid = list(ms = 5, rec = 0.94), fast = list(ms = 2, rec = 0.85))
      c1 <- input$fn_c1; c2 <- min(input$fn_c2, c1); c3 <- min(input$fn_c3, c2)
      ms <- c(Retrieval = ann$ms, `Feature fetch` = 4 + c1 * 0.004, `Light ranker` = c1 * 0.008, `Heavy ranker` = c2 * 0.15, `Re-rank` = c3 * 0.05 + 2)
      recall <- ann$rec * (1 - exp(-c1 / 600)) * (1 - 0.35 * exp(-c2 / 150))
      list(ms = ms, recall = recall, n = c(input$fn_items, c1, c2, c3, 20)) })
    output$fn_kpi <- renderUI({ e <- est(); tot <- sum(e$ms)
      kpi_row(kpi(sprintf("%.0f ms", tot), "end-to-end", if (tot <= 100) PAL$ok else PAL$err), kpi(sprintf("%.0f%%", 100 * e$recall), "recall of ideal top items", if (e$recall > 0.85) PAL$ok else PAL$warn), kpi(names(which.max(e$ms)), "slowest stage", RS_COL)) })
    output$fn_plot <- renderPlotly({ e <- est(); st <- c("Catalogue", "Retrieved", "Light-ranked", "Heavy-ranked", "Slate")
      p1 <- plot_ly(type = "funnel", y = st, x = e$n, textinfo = "value", marker = list(color = c("#FFEDD5", "#FDBA74", "#FB923C", RS_COL, "#9A3412"))) %>% layout(xaxis = list(type = "log"))
      p2 <- plot_ly(x = names(e$ms), y = e$ms, type = "bar", marker = list(color = RS_COL), text = sprintf("%.1f ms", e$ms), textposition = "outside")
      subplot(p1, p2, nrows = 1, widths = c(0.5, 0.5), margin = 0.08) %>% af_layout(legend = FALSE) })
  })
