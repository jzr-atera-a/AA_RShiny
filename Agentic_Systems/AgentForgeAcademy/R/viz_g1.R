# R/viz_g1.R — interactive visualisations for group 1 (Foundations)

VIZ$readiness <- list(title = "Readiness radar",
  desc = "Rate yourself from 1 (new to me) to 5 (could teach it) in each area. The radar shows your profile against the level Phase 1 assumes (3), and the list tells you what to fix first.",
  ui = function(ns) fluidRow(
    column(4, lapply(1:7, function(i) sliderInput(ns(paste0("rd", i)), c("Async Python and Pydantic", "Git, Docker, shell", "Calling APIs, JSON", "Linear algebra", "Probability", "ML basics", "PyTorch")[i], 1, 5, 3, step = 1))),
    column(8, plotlyOutput(ns("rd_plot"), height = "420px"), uiOutput(ns("rd_fix")))),
  server = function(input, output, session) {
    labs <- c("Async Python", "Git / Docker", "APIs / JSON", "Linear algebra", "Probability", "ML basics", "PyTorch")
    fix <- c("Write a script that calls one API 50 times concurrently with asyncio and a semaphore; validate replies with Pydantic.",
             "Containerise the hello_model script with Docker; open a pull request for it on a branch.", "Add retries with back-off and the brace-matching JSON parser from the Code Lab.",
             "3Blue1Brown chapters 1\u20137; compute softmax(QK\u1D40/\u221Ad) by hand for 3 tokens.", "Re-derive cross-entropy; sample from a softmax at three temperatures.",
             "Huyen (2022) chapters 1\u20132 and 6; plot a train/validation loss curve.", "PyTorch Learn the Basics; train a 2-layer MLP on a toy dataset.")
    vals <- reactive(vapply(1:7, function(i) input[[paste0("rd", i)]] %||% 3, 1))
    output$rd_plot <- renderPlotly({
      v <- vals()
      plot_ly(type = "scatterpolar", fill = "toself") %>%
        add_trace(r = c(rep(3, 7), 3), theta = c(labs, labs[1]), name = "Phase 1 assumes", line = list(color = "#94A3B8", dash = "dash"), fillcolor = "rgba(148,163,184,.12)") %>%
        add_trace(r = c(v, v[1]), theta = c(labs, labs[1]), name = "You", line = list(color = GROUP_COL[["g1"]]), fillcolor = hex_tint(GROUP_COL[["g1"]], 0.25)) %>%
        af_layout() %>% layout(polar = list(radialaxis = list(range = c(0, 5), dtick = 1)))
    })
    output$rd_fix <- renderUI({
      v <- vals(); o <- order(v); o <- o[v[o] < 3]
      if (!length(o)) return(callout("Every area is at or above the level Phase 1 assumes: start Phase 1 in week 1.", "ok"))
      tagList(callout(sprintf("%d area(s) below the assumed level. Fix them in this order:", length(o)), "tip"),
              tags$ol(class = "af-list", lapply(o, function(i) tags$li(tags$b(labs[i]), sprintf(" (%d/5): ", v[i]), fix[i]))))
    })
  })

bpe_train <- function(text, merges) {
  w <- tolower(unlist(strsplit(text, "[^A-Za-z']+"))); w <- w[nzchar(w)]
  freq <- table(w); words <- lapply(names(freq), function(x) c(strsplit(x, "")[[1]], "</w>")); cnt <- as.integer(freq)
  log <- data.frame(step = integer(0), pair = character(0), count = integer(0), stringsAsFactors = FALSE)
  for (s in seq_len(merges)) {
    pc <- list()
    for (i in seq_along(words)) { x <- words[[i]]; if (length(x) < 2) next
      for (j in seq_len(length(x) - 1)) { k <- paste(x[j], x[j + 1], sep = "\u00A0"); pc[[k]] <- (pc[[k]] %||% 0) + cnt[i] } }
    if (!length(pc)) break
    v <- unlist(pc); best <- names(v)[order(-v, names(v))][1]; ab <- strsplit(best, "\u00A0")[[1]]
    log[nrow(log) + 1, ] <- list(s, paste0(ab[1], " + ", ab[2], " \u2192 ", ab[1], ab[2]), as.integer(v[[best]]))
    words <- lapply(words, function(x) { out <- character(0); j <- 1
      while (j <= length(x)) { if (j < length(x) && x[j] == ab[1] && x[j + 1] == ab[2]) { out <- c(out, paste0(ab[1], ab[2])); j <- j + 2 } else { out <- c(out, x[j]); j <- j + 1 } }; out })
  }
  list(words = setNames(words, names(freq)), counts = cnt, log = log)
}

VIZ$bpe <- list(title = "Byte-pair encoding, merge by merge",
  desc = "Type a small corpus and choose how many merges to learn. Each merge joins the most frequent adjacent pair; watch common words become single tokens while rare words stay in pieces. <code>&lt;/w&gt;</code> marks the end of a word.",
  ui = function(ns) fluidRow(
    column(4, textAreaInput(ns("bpe_text"), "Corpus", "low lower lowest newer newest widest wider low low lower new new newest agent agents agentic agentic agent", rows = 6, width = "100%"),
              sliderInput(ns("bpe_k"), "Number of merges", 0, 40, 10, step = 1), uiOutput(ns("bpe_kpi"))),
    column(8, tags$b("Words as tokens after these merges"), uiOutput(ns("bpe_words")), tags$b("Merges learned"), tableOutput(ns("bpe_log")))),
  server = function(input, output, session) {
    res <- reactive(bpe_train(input$bpe_text %||% "", input$bpe_k %||% 10))
    pal <- c("#E0E7FF", "#CCFBF1", "#FEF3C7", "#FCE7F3", "#E0F2FE", "#EDE9FE", "#DCFCE7", "#FFE4E6")
    output$bpe_words <- renderUI({ r <- res(); ord <- order(-r$counts)
      tags$div(style = "margin:6px 0 12px;", lapply(ord, function(i) tags$div(style = "margin:4px 0;",
        tags$span(class = "af-muted", style = "display:inline-block;width:110px;", sprintf("%s \u00D7%d", names(r$words)[i], r$counts[i])),
        lapply(seq_along(r$words[[i]]), function(j) tags$span(class = "af-tok", style = paste0("background:", pal[(j - 1) %% 8 + 1]), r$words[[i]][j]))))) })
    output$bpe_log <- renderTable({ r <- res(); if (!nrow(r$log)) data.frame(Note = "No merges yet") else setNames(r$log, c("Step", "Merge", "Pair count")) }, striped = TRUE, spacing = "xs")
    output$bpe_kpi <- renderUI({ r <- res(); ntok <- sum(vapply(seq_along(r$words), function(i) length(r$words[[i]]) * r$counts[i], 1)); nch <- sum(vapply(seq_along(r$words), function(i) (length(strsplit(names(r$words)[i], "")[[1]]) + 1) * r$counts[i], 1))
      kpi_row(kpi(ntok, "tokens in the corpus", GROUP_COL[["g1"]]), kpi(sprintf("%.2f", nch / max(1, ntok)), "characters per token", PAL$ok)) })
  })

VIZ$attention <- list(title = "Attention weights for your sentence",
  desc = "Each word gets a fixed pseudo-random embedding (seeded from the word), projected to queries and keys with fixed random matrices. The heat map is softmax(QK\u1D40/\u221Ad) row by row: row = the word that is looking, column = the word it looks at. The weights are untrained, so the <i>pattern</i> is arbitrary; what you can see is the <b>mechanics</b>: rows sum to 1, the causal mask blanks the future, and the scale changes how peaked each row is.",
  ui = function(ns) fluidRow(
    column(4, textInput(ns("at_text"), "Sentence (up to 10 words)", "the agent calls the search tool then answers", width = "100%"),
              checkboxInput(ns("at_causal"), "Causal mask (decoder)", TRUE), sliderInput(ns("at_scale"), "Score scale (1 = divide by \u221Ad)", 0.2, 4, 1, step = 0.1),
              sliderInput(ns("at_d"), "Head dimension d", 4, 64, 16, step = 4), uiOutput(ns("at_note"))),
    column(8, plotlyOutput(ns("at_plot"), height = "460px"))),
  server = function(input, output, session) {
    att <- reactive({
      w <- head(strsplit(tolower(trimws(input$at_text %||% "")), "\\s+")[[1]], 10); w <- w[nzchar(w)]; req(length(w) >= 2)
      d <- input$at_d %||% 16; dm <- 32
      emb <- t(vapply(w, function(x) { set.seed(sum(utf8ToInt(x)) * 7919 %% 100000); rnorm(dm) }, numeric(dm)))
      set.seed(42); Wq <- matrix(rnorm(dm * d, sd = 1 / sqrt(dm)), dm); Wk <- matrix(rnorm(dm * d, sd = 1 / sqrt(dm)), dm)
      S <- (emb %*% Wq) %*% t(emb %*% Wk) / sqrt(d) * (input$at_scale %||% 1)
      if (isTRUE(input$at_causal)) S[upper.tri(S)] <- -Inf
      A <- t(apply(S, 1, function(r) { e <- exp(r - max(r[is.finite(r)])); e[!is.finite(r)] <- 0; e / sum(e) }))
      list(w = make.unique(w, sep = "\u2032"), A = A)
    })
    output$at_plot <- renderPlotly({ a <- att()
      plot_ly(x = a$w, y = a$w, z = a$A, type = "heatmap", colorscale = list(c(0, "#F8FAFC"), c(0.5, "#A5B4FC"), c(1, "#3730A3")), zmin = 0, zmax = 1,
              text = round(a$A, 2), texttemplate = "%{text}", hovertemplate = "%{y} \u2192 %{x}: %{z:.3f}<extra></extra>") %>%
        af_layout(xt = "attends to (key)", yt = "query (the word looking)", legend = FALSE) %>% layout(yaxis = list(autorange = "reversed"), xaxis = list(side = "top"))
    })
    output$at_note <- renderUI({ a <- att(); ent <- mean(apply(a$A, 1, function(p) { p <- p[p > 0]; -sum(p * log2(p)) }))
      kpi_row(kpi(sprintf("%.2f bits", ent), "average row entropy", GROUP_COL[["g1"]], "lower = more peaked"), kpi(length(a$w)^2, "scores computed", PAL$warn, "grows as n\u00B2")) })
  })

KV_PRESETS <- list("1B-class (16 layers, 8 KV heads, d=64)" = c(16, 8, 64), "8B-class (32 layers, 8 KV heads, d=128)" = c(32, 8, 128),
                   "70B-class (80 layers, 8 KV heads, d=128)" = c(80, 8, 128), "8B without GQA (32 layers, 32 KV heads, d=128)" = c(32, 32, 128))
VIZ$kvcache <- list(title = "KV cache memory against context length",
  desc = "Approximate cache size for Llama-3-style configurations (2 \u00D7 layers \u00D7 KV heads \u00D7 head dim \u00D7 tokens \u00D7 batch \u00D7 bytes). Compare grouped-query attention with full multi-head, and 16-bit with 8-bit caches. The dashed line is your GPU memory left after the weights.",
  ui = function(ns) fluidRow(
    column(4, selectInput(ns("kv_m"), "Model shape", names(KV_PRESETS), names(KV_PRESETS)[2]), sliderInput(ns("kv_b"), "Batch (concurrent sequences)", 1, 64, 8),
              radioButtons(ns("kv_bytes"), "Cache precision", c("16-bit (2 bytes)" = 2, "8-bit (1 byte)" = 1), 2, inline = TRUE),
              sliderInput(ns("kv_free"), "GPU memory free for the cache (GiB)", 2, 160, 40), uiOutput(ns("kv_kpi"))),
    column(8, plotlyOutput(ns("kv_plot"), height = "430px"))),
  server = function(input, output, session) {
    output$kv_plot <- renderPlotly({
      n <- c(512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072); b <- input$kv_b %||% 8; by <- as.numeric(input$kv_bytes %||% 2)
      p <- plot_ly()
      for (k in seq_along(KV_PRESETS)) { m <- KV_PRESETS[[k]]; g <- 2 * m[1] * m[2] * m[3] * n * b * by / 2^30
        p <- p %>% add_trace(x = n, y = g, type = "scatter", mode = "lines+markers", name = names(KV_PRESETS)[k], line = list(width = if (names(KV_PRESETS)[k] == input$kv_m) 4 else 2, color = SERIES[k])) }
      p %>% add_trace(x = range(n), y = rep(input$kv_free %||% 40, 2), type = "scatter", mode = "lines", name = "free memory", line = list(dash = "dash", color = "#DC2626")) %>%
        af_layout(xt = "context length (tokens, log scale)", yt = "KV cache (GiB, log scale)") %>% layout(xaxis = list(type = "log"), yaxis = list(type = "log"))
    })
    output$kv_kpi <- renderUI({ m <- KV_PRESETS[[input$kv_m]]; by <- as.numeric(input$kv_bytes %||% 2); per <- 2 * m[1] * m[2] * m[3] * by
      fit <- floor((input$kv_free %||% 40) * 2^30 / (per * (input$kv_b %||% 8)))
      kpi_row(kpi(sprintf("%.0f KiB", per / 1024), "cache per token", GROUP_COL[["g1"]]), kpi(format(fit, big.mark = ","), "max tokens per sequence", PAL$ok, sprintf("at batch %d", input$kv_b %||% 8))) })
  })

VIZ$sampling <- list(title = "Sampling explorer: temperature, top-k and top-p",
  desc = "Edit the candidate next tokens and their logits. The bars show the distribution after temperature (light) and after top-k / top-p filtering and renormalising (dark). Draw samples to see how diverse the output becomes.",
  ui = function(ns) fluidRow(
    column(4, textAreaInput(ns("sp_logits"), "Candidates (token: logit)", "Paris: 4.0\nLyon: 2.2\nFrance: 1.9\nthe: 1.2\nMarseille: 1.0\nLondon: 0.3\nbanana: -1.5", rows = 8, width = "100%"),
              sliderInput(ns("sp_t"), "Temperature", 0.05, 2, 1, step = 0.05), sliderInput(ns("sp_k"), "Top-k (0 = off)", 0, 7, 0, step = 1),
              sliderInput(ns("sp_p"), "Top-p", 0.1, 1, 1, step = 0.05), actionButton(ns("sp_draw"), "Draw 30 samples", class = "af-btn")),
    column(8, plotlyOutput(ns("sp_plot"), height = "380px"), uiOutput(ns("sp_kpi")), uiOutput(ns("sp_draws")))),
  server = function(input, output, session) {
    dist <- reactive({
      l <- strsplit(trimws(strsplit(input$sp_logits %||% "", "\n")[[1]]), ":"); l <- Filter(function(x) length(x) == 2, l); req(length(l) >= 2)
      tok <- trimws(vapply(l, `[`, "", 1)); z <- suppressWarnings(as.numeric(vapply(l, `[`, "", 2))); ok <- !is.na(z); tok <- tok[ok]; z <- z[ok]
      Tm <- input$sp_t %||% 1; e <- exp((z - max(z)) / Tm); p <- e / sum(e)
      keep <- rep(TRUE, length(p)); o <- order(-p)
      if ((input$sp_k %||% 0) > 0) keep[o[-seq_len(min(length(o), input$sp_k))]] <- FALSE
      cs <- cumsum(p[o]); cut <- which(cs >= (input$sp_p %||% 1) - 1e-12)[1]; if (!is.na(cut) && cut < length(o)) keep[o[(cut + 1):length(o)]] <- FALSE
      q <- ifelse(keep, p, 0); q <- q / sum(q)
      list(tok = tok, p = p, q = q, keep = keep)
    })
    draws <- reactiveVal(NULL)
    observeEvent(input$sp_draw, { d <- dist(); draws(sample(d$tok, 30, replace = TRUE, prob = d$q)) })
    output$sp_plot <- renderPlotly({ d <- dist(); f <- factor(d$tok, levels = d$tok[order(-d$p)])
      plot_ly() %>% add_bars(x = f, y = d$p, name = "after temperature", marker = list(color = hex_tint(GROUP_COL[["g1"]], 0.3))) %>%
        add_bars(x = f, y = d$q, name = "after top-k / top-p (sampled from)", marker = list(color = GROUP_COL[["g1"]])) %>%
        af_layout(yt = "probability") %>% layout(barmode = "group", yaxis = list(range = c(0, 1)))
    })
    output$sp_kpi <- renderUI({ d <- dist(); H <- function(p) { p <- p[p > 0]; -sum(p * log2(p)) }
      kpi_row(kpi(sum(d$keep), "tokens that can be sampled", GROUP_COL[["g1"]]), kpi(sprintf("%.2f bits", H(d$q)), "entropy of what is sampled", PAL$warn),
              kpi(sprintf("%.0f%%", 100 * max(d$q)), "chance of the top token", PAL$ok)) })
    output$sp_draws <- renderUI({ x <- draws(); if (is.null(x)) return(NULL); tb <- sort(table(x), decreasing = TRUE)
      tags$div(tags$b("30 samples: "), lapply(x, function(t) tags$span(class = "af-tok", style = "background:#EEF2FF;", t)), tags$div(class = "af-muted", paste(sprintf("%s \u00D7%d", names(tb), as.integer(tb)), collapse = " \u00B7 "))) })
  })

VIZ$reasoning <- list(title = "Self-consistency and best-of-N: accuracy against cost",
  desc = "Each sample is correct with probability p. The chart shows accuracy for majority voting (a conservative lower bound) and for best-of-N with a perfect verifier as N grows, against the cost of N calls. The table gives cost per successful answer.",
  ui = function(ns) fluidRow(
    column(4, sliderInput(ns("rs_p"), "Per-sample accuracy p", 0.05, 0.95, 0.6, step = 0.05), sliderInput(ns("rs_tok"), "Tokens per sample (input + thinking + output)", 500, 30000, 6000, step = 500),
              numericInput(ns("rs_price"), "Price per million tokens ($)", 3, min = 0.01, step = 0.5), sliderInput(ns("rs_nmax"), "Largest N", 3, 31, 15, step = 2)),
    column(8, plotlyOutput(ns("rs_plot"), height = "380px"), tableOutput(ns("rs_tab")))),
  server = function(input, output, session) {
    curve <- reactive({ p <- input$rs_p %||% 0.6; N <- seq(1, input$rs_nmax %||% 15, by = 2)
      vote <-vapply(N, function(n) sum(dbinom(0:n, n, p)[(0:n) > n / 2]), 1)
      best <- 1 - (1 - p)^N; cost <- N * (input$rs_tok %||% 6000) / 1e6 * (input$rs_price %||% 3)
      data.frame(N = N, vote = vote, best = best, cost = cost) })
    output$rs_plot <- renderPlotly({ d <- curve()
      plot_ly(d, x = ~N) %>% add_lines(y = ~vote, name = "majority vote", line = list(color = GROUP_COL[["g1"]], width = 3)) %>%
        add_lines(y = ~best, name = "best-of-N, perfect verifier", line = list(color = PAL$ok, width = 3)) %>%
        add_lines(y = ~cost, name = "cost per question ($, right axis)", yaxis = "y2", line = list(color = PAL$warn, dash = "dot")) %>%
        af_layout(xt = "number of samples N", yt = "accuracy") %>% layout(yaxis = list(range = c(0, 1)), yaxis2 = list(overlaying = "y", side = "right", title = "$ per question", showgrid = FALSE))
    })
    output$rs_tab <- renderTable({ d <- curve(); data.frame(N = d$N, `Vote accuracy` = sprintf("%.1f%%", 100 * d$vote), `Best-of-N accuracy` = sprintf("%.1f%%", 100 * d$best),
      `$ per question` = sprintf("%.4f", d$cost), `$ per success (vote)` = sprintf("%.4f", d$cost / pmax(d$vote, 1e-9)), check.names = FALSE) }, striped = TRUE, spacing = "xs")
  })
