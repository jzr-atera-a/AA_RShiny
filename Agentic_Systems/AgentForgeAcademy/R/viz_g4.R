# R/viz_g4.R — interactive visualisations for group 4 (Build Your Own Models)

VIZ$data_funnel <- list(title = "Dataset funnel: from raw logs to a clean training set",
  desc = "Start from raw agent trajectories and apply each cleaning step. The funnel shows how many examples survive, and the split shows what you can train, validate and test on. Adjust the rates to match your own logs.",
  ui = function(ns) fluidRow(column(4, numericInput(ns("df_raw"), "Raw trajectories in the logs", 6000, min = 100, step = 100), numericInput(ns("df_syn"), "Synthetic examples added", 800, min = 0, step = 50),
                                    numericInput(ns("df_cur"), "Hand-curated examples", 150, min = 0, step = 10), sliderInput(ns("df_succ"), "Share of logged runs that succeeded", 0.1, 1, 0.55, step = 0.01),
                                    sliderInput(ns("df_dup"), "Near-duplicate rate", 0, 0.6, 0.18, step = 0.01), sliderInput(ns("df_pii"), "Share dropped for personal data", 0, 0.2, 0.03, step = 0.01),
                                    sliderInput(ns("df_con"), "Share overlapping the eval set", 0, 0.1, 0.01, step = 0.005), sliderInput(ns("df_split"), "Train share (rest split evenly into validation and test)", 0.6, 0.95, 0.8, step = 0.05)),
                             column(8, plotlyOutput(ns("df_plot"), height = "360px"), uiOutput(ns("df_kpi")))),
  server = function(input, output, session) {
    st <- reactive({ a <- input$df_raw; s1 <- a * input$df_succ; s2 <- (s1 + input$df_syn + input$df_cur) * (1 - input$df_dup); s3 <- s2 * (1 - input$df_pii); s4 <- s3 * (1 - input$df_con)
      data.frame(stage = c("Raw logs", "Successful runs", "+ synthetic and curated, deduplicated", "Personal data removed", "Decontaminated (final)"), n = round(c(a, s1, s2, s3, s4))) })
    output$df_plot <- renderPlotly({ d <- st(); plot_ly(d, type = "funnel", y = ~stage, x = ~n, textinfo = "value+percent initial", marker = list(color = c("#C4B5FD", "#A78BFA", "#8B5CF6", "#7C3AED", "#6D28D9"))) %>% af_layout(legend = FALSE) %>% layout(yaxis = list(categoryorder = "array", categoryarray = rev(d$stage))) })
    output$df_kpi <- renderUI({ n <- tail(st()$n, 1); tr <- floor(n * input$df_split); rest <- n - tr
      tagList(kpi_row(kpi(format(tr, big.mark = ","), "train", GROUP_COL[["g4"]]), kpi(format(floor(rest / 2), big.mark = ","), "validation", PAL$ok), kpi(format(rest - floor(rest / 2), big.mark = ","), "held-out test", PAL$warn)),
              if (tr < 500) callout("Fewer than 500 training examples: add curated or synthetic data for the weakest task types before SFT.", "warn") else if (tr > 2000) callout("Plenty for LoRA SFT; spend effort on quality and coverage, not volume.", "ok") else callout("A realistic size for LoRA SFT on an agent task.", "ok")) })
  })

LORA_SHAPES <- list("1B-class (d=2048, 16 layers)" = list(L = 16, d = 2048, kv = 512, ff = 8192, total = 1.2e9), "3B-class (d=3072, 28 layers)" = list(L = 28, d = 3072, kv = 1024, ff = 8192, total = 3.2e9),
                    "8B-class (d=4096, 32 layers)" = list(L = 32, d = 4096, kv = 1024, ff = 14336, total = 8.0e9), "32B-class (d=5120, 64 layers)" = list(L = 64, d = 5120, kv = 1024, ff = 27648, total = 32.8e9))
VIZ$lora_calc <- list(title = "LoRA parameter and memory calculator",
  desc = "Trainable parameters for LoRA on a Llama-style model shape (grouped-query attention), and a rough training-memory estimate: frozen base weights at the chosen precision plus adapters, their gradients and AdamW states in 16/32-bit, plus an activation allowance. Use it to check a run fits your GPU before you rent one.",
  ui = function(ns) fluidRow(column(4, selectInput(ns("lc_m"), "Model shape", names(LORA_SHAPES), names(LORA_SHAPES)[3]), sliderInput(ns("lc_r"), "Rank r", 4, 128, 16, step = 4),
                                    checkboxGroupInput(ns("lc_t"), "Target modules", c("q, k, v, o (attention)" = "attn", "gate, up, down (MLP)" = "mlp"), c("attn", "mlp")),
                                    radioButtons(ns("lc_b"), "Frozen base precision", c("4-bit (QLoRA)" = 0.5, "8-bit" = 1, "16-bit" = 2), 0.5), sliderInput(ns("lc_act"), "Activation allowance (GB)", 1, 24, 4)),
                             column(8, uiOutput(ns("lc_kpi")), plotlyOutput(ns("lc_plot"), height = "300px"))),
  server = function(input, output, session) {
    calc <- reactive({ m <- LORA_SHAPES[[input$lc_m]]; r <- input$lc_r; t <- input$lc_t %||% character(0)
      attn <- r * ((m$d + m$d) + (m$d + m$kv) * 2 + (m$d + m$d)); mlp <- r * ((m$d + m$ff) * 2 + (m$ff + m$d))
      p <- m$L * ((if ("attn" %in% t) attn else 0) + (if ("mlp" %in% t) mlp else 0))
      base <- m$total * as.numeric(input$lc_b) / 1e9; adapt <- p * (2 + 2 + 8) / 1e9   # weights fp16, grads fp16, AdamW fp32 x2
      list(p = p, share = p / m$total, base = base, adapt = adapt, act = input$lc_act) })
    output$lc_kpi <- renderUI({ c <- calc(); tot <- c$base + c$adapt + c$act
      kpi_row(kpi(format(round(c$p), big.mark = ","), "trainable parameters", GROUP_COL[["g4"]]), kpi(sprintf("%.2f%%", 100 * c$share), "of the model", PAL$ok),
              kpi(sprintf("%.1f GB", tot), "approx. training memory", if (tot <= 24) PAL$ok else if (tot <= 80) PAL$warn else PAL$err, if (tot <= 24) "fits a 24 GB GPU" else if (tot <= 80) "needs an 80 GB GPU" else "needs several GPUs")) })
    output$lc_plot <- renderPlotly({ c <- calc(); d <- data.frame(part = c("Frozen base weights", "Adapters + gradients + optimiser", "Activations (allowance)"), gb = c(c$base, c$adapt, c$act))
      plot_ly(d, x = ~gb, y = "memory", color = ~part, colors = c("#C4B5FD", GROUP_COL[["g4"]], "#94A3B8"), type = "bar", orientation = "h") %>%
        add_trace(x = c(24, 24), y = c(-0.4, 0.4), type = "scatter", mode = "lines", name = "24 GB GPU", line = list(color = PAL$err, dash = "dash"), yaxis = "y2", inherit = FALSE) %>%
        add_trace(x = c(80, 80), y = c(-0.4, 0.4), type = "scatter", mode = "lines", name = "80 GB GPU", line = list(color = PAL$warn, dash = "dot"), yaxis = "y2", inherit = FALSE) %>%
        af_layout(xt = "GB") %>% layout(barmode = "stack", yaxis = list(showticklabels = FALSE), yaxis2 = list(overlaying = "y", range = c(-0.5, 0.5), visible = FALSE)) })
  })

VIZ$lr_schedule <- list(title = "Learning-rate schedules",
  desc = "Compare warm-up + cosine, warm-up + linear decay and constant schedules over your run. The shaded band is warm-up.",
  ui = function(ns) fluidRow(column(4, numericInput(ns("lr_total"), "Total steps", 1200, min = 50, step = 50), sliderInput(ns("lr_w"), "Warm-up (% of steps)", 0, 20, 3), numericInput(ns("lr_peak"), "Peak learning rate", 2e-4, step = 1e-5),
                                    numericInput(ns("lr_floor"), "Final learning rate", 2e-5, step = 1e-6)), column(8, plotlyOutput(ns("lr_plot"), height = "340px"))),
  server = function(input, output, session) {
    output$lr_plot <- renderPlotly({ T <- max(50, input$lr_total); w <- round(T * input$lr_w / 100); s <- 0:T; pk <- input$lr_peak; fl <- input$lr_floor
      wu <- function(x) ifelse(x < w, pk * x / max(1, w), NA); pr <- pmin(1, pmax(0, (s - w) / max(1, T - w)))
      cosv <- ifelse(s < w, wu(s), fl + 0.5 * (pk - fl) * (1 + cos(pi * pr))); linv <- ifelse(s < w, wu(s), pk - (pk - fl) * pr); cst <- ifelse(s < w, wu(s), pk)
      plot_ly(x = s) %>% add_lines(y = cosv, name = "warm-up + cosine", line = list(color = GROUP_COL[["g4"]], width = 3)) %>% add_lines(y = linv, name = "warm-up + linear", line = list(color = SERIES[2], width = 2)) %>%
        add_lines(y = cst, name = "constant", line = list(color = "#94A3B8", dash = "dot")) %>% af_layout(xt = "step", yt = "learning rate") %>%
        layout(shapes = list(list(type = "rect", x0 = 0, x1 = w, y0 = 0, y1 = pk * 1.05, fillcolor = hex_tint(GROUP_COL[["g4"]], 0.08), line = list(width = 0)))) })
  })

VIZ$dpo <- list(title = "DPO loss, margin and beta",
  desc = "The DPO loss as a function of the margin m = (log \u03C0(y<sub>w</sub>) \u2212 log \u03C0<sub>ref</sub>(y<sub>w</sub>)) \u2212 (log \u03C0(y<sub>l</sub>) \u2212 log \u03C0<sub>ref</sub>(y<sub>l</sub>)) for several \u03B2. Enter log-probabilities for one pair to see where it sits.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("dp_b"), "\u03B2 (your choice)", 0.01, 1, 0.1, step = 0.01), numericInput(ns("dp_pw"), "log \u03C0(chosen)", -35), numericInput(ns("dp_pl"), "log \u03C0(rejected)", -44),
                                    numericInput(ns("dp_rw"), "log \u03C0_ref(chosen)", -40), numericInput(ns("dp_rl"), "log \u03C0_ref(rejected)", -42), uiOutput(ns("dp_kpi"))),
                             column(8, plotlyOutput(ns("dp_plot"), height = "380px"))),
  server = function(input, output, session) {
    m <- reactive((input$dp_pw - input$dp_rw) - (input$dp_pl - input$dp_rl))
    output$dp_plot <- renderPlotly({ x <- seq(-60, 60, by = 0.5); p <- plot_ly()
      for (b in c(0.05, 0.1, 0.3, 1)) p <- p %>% add_lines(x = x, y = -log(plogis(b * x)), name = sprintf("\u03B2 = %s", b), line = list(width = if (abs(b - input$dp_b) < 1e-9) 4 else 2))
      p %>% add_lines(x = x, y = -log(plogis(input$dp_b * x)), name = sprintf("your \u03B2 = %s", input$dp_b), line = list(color = GROUP_COL[["g4"]], width = 4, dash = "dash")) %>%
        add_markers(x = m(), y = -log(plogis(input$dp_b * m())), name = "this pair", marker = list(size = 14, color = PAL$err)) %>% af_layout(xt = "margin m (nats)", yt = "DPO loss") %>% layout(yaxis = list(range = c(0, 4))) })
    output$dp_kpi <- renderUI({ mm <- m(); b <- input$dp_b
      kpi_row(kpi(sprintf("%.1f", mm), "margin (nats)", GROUP_COL[["g4"]]), kpi(sprintf("%.3f", -log(plogis(b * mm))), "loss for this pair", PAL$warn), kpi(sprintf("%.2f", b * (input$dp_pw - input$dp_rw)), "implied reward of chosen", PAL$ok)) })
  })

VIZ$grpo <- list(title = "GRPO: from a group's rewards to advantages, and a reward-hacking monitor",
  desc = "Type the rewards of one group of sampled answers. Bars show each answer's advantage (how much the update pushes towards it). Below, a simulated training run: when the reward has a loophole, reward keeps rising while true eval success turns down \u2014 the signal to read samples.",
  ui = function(ns) fluidRow(column(4, textInput(ns("gr_r"), "Rewards in the group (comma-separated)", "1, 0, 0, 0.2, 1, 0, 0.2, 0", width = "100%"), sliderInput(ns("gr_hack"), "Loophole strength in the reward", 0, 1, 0.4, step = 0.05),
                                    sliderInput(ns("gr_steps"), "Training steps", 100, 2000, 800, step = 100), uiOutput(ns("gr_kpi"))),
                             column(8, plotlyOutput(ns("gr_adv"), height = "260px"), plotlyOutput(ns("gr_run"), height = "260px"))),
  server = function(input, output, session) {
    rw <- reactive({ v <- suppressWarnings(as.numeric(strsplit(input$gr_r %||% "", "[,; ]+")[[1]])); v[!is.na(v)] })
    adv <- reactive({ r <- rw(); req(length(r) >= 2); sd <- sqrt(mean((r - mean(r))^2)); (r - mean(r)) / (sd + 1e-6) })
    output$gr_adv <- renderPlotly({ a <- adv(); r <- rw(); plot_ly(x = paste0("answer ", seq_along(a)), y = a, type = "bar", text = sprintf("reward %.2f", r), marker = list(color = ifelse(a >= 0, PAL$ok, PAL$err))) %>%
      af_layout(yt = "advantage", legend = FALSE) %>% layout(xaxis = list(categoryorder = "array", categoryarray = paste0("answer ", seq_along(a)))) })
    output$gr_kpi <- renderUI({ r <- rw(); a <- adv(); if (length(unique(r)) == 1) return(callout("All rewards are equal: every advantage is 0 and this group teaches nothing.", "warn"))
      kpi_row(kpi(sprintf("%.2f", mean(r)), "group mean reward", GROUP_COL[["g4"]]), kpi(sprintf("%+.2f", max(a)), "strongest push", PAL$ok), kpi(sprintf("%+.2f", min(a)), "strongest pull away", PAL$err)) })
    output$gr_run <- renderPlotly({ n <- input$gr_steps; s <- seq(0, n, length.out = 60); h <- input$gr_hack
      true <- 0.35 + 0.4 * (1 - exp(-s / (n / 3))) - h * 0.5 * pmax(0, (s - n * 0.45) / n)^1.3; rew <- 0.3 + 0.45 * (1 - exp(-s / (n / 3))) + h * 0.4 * pmax(0, (s - n * 0.35) / n)
      plot_ly(x = s) %>% add_lines(y = pmin(1, rew), name = "training reward", line = list(color = GROUP_COL[["g4"]], width = 3)) %>% add_lines(y = pmax(0, true), name = "held-out eval success", line = list(color = PAL$ok, width = 3)) %>%
        af_layout(xt = "training step (simulated)", yt = "score") %>% layout(yaxis = list(range = c(0, 1))) })
  })

VIZ$quant <- list(title = "Quantisation error on a weight tensor",
  desc = "A simulated weight tensor (normal, with a few outliers). Quantise it symmetrically to 8, 6, 4 or 3 bits, per tensor or per group of 128 weights, and compare the reconstruction error. Outliers inflate the scale and hurt per-tensor quantisation most.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("qt_bits"), "Bits", 3, 8, 4, step = 1), radioButtons(ns("qt_g"), "Scales", c("Per tensor" = "tensor", "Per group of 128" = "group"), "group"),
                                    sliderInput(ns("qt_out"), "Outliers per 10,000 weights", 0, 50, 5), uiOutput(ns("qt_kpi"))),
                             column(8, plotlyOutput(ns("qt_plot"), height = "360px"))),
  server = function(input, output, session) {
    res <- reactive({ set.seed(11); w <- rnorm(8192, 0, 0.02); k <- round(8192 * input$qt_out / 10000); if (k) w[sample(8192, k)] <- rnorm(k, 0, 0.3)
      qmax <- 2^(input$qt_bits - 1) - 1; qz <- function(x) { s <- max(abs(x)) / qmax; if (s == 0) s <- 1; pmax(-qmax, pmin(qmax, round(x / s))) * s }
      wq <- if (input$qt_g == "group") unlist(lapply(split(w, ceiling(seq_along(w) / 128)), qz)) else qz(w)
      list(w = w, e = w - wq, snr = 10 * log10(sum(w^2) / sum((w - wq)^2))) })
    output$qt_plot <- renderPlotly({ r <- res(); plot_ly(x = r$e, type = "histogram", nbinsx = 80, marker = list(color = GROUP_COL[["g4"]])) %>% af_layout(xt = "reconstruction error (w \u2212 \u0175)", yt = "weights", legend = FALSE) })
    output$qt_kpi <- renderUI({ r <- res(); kpi_row(kpi(sprintf("%.1f dB", r$snr), "signal-to-noise", if (r$snr > 25) PAL$ok else PAL$warn), kpi(sprintf("%.2g", sqrt(mean(r$e^2))), "RMS error", GROUP_COL[["g4"]]),
                                                     kpi(sprintf("%.1f GB", 8 * input$qt_bits / 8 + if (input$qt_g == "group") 8e9 * 2 / 128 / 1e9 else 0), "an 8B model's weights", PAL$mute)) })
  })

VIZ$breakeven <- list(title = "Self-hosting break-even",
  desc = "Daily cost of serving your tasks through a frontier API against renting GPUs for your own quantised model. The crossing point is the break-even volume; the shaded region is where one GPU's throughput runs out and you need another.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("be_tok"), "Tokens per task (in + out)", 500, 30000, 6000, step = 500), numericInput(ns("be_price"), "API price per million tokens ($)", 3, min = 0.05, step = 0.25),
                                    numericInput(ns("be_gpu"), "GPU rental per hour ($)", 2.1, min = 0.1, step = 0.1), numericInput(ns("be_tps"), "Your model's throughput per GPU (tokens per second)", 2500, min = 50, step = 50),
                                    numericInput(ns("be_eng"), "Engineering and on-call per day ($)", 60, min = 0, step = 10), uiOutput(ns("be_kpi"))),
                             column(8, plotlyOutput(ns("be_plot"), height = "380px"))),
  server = function(input, output, session) {
    calc <- reactive({ v <- seq(0, 200000, by = 1000); per <- input$be_tok / 1e6 * input$be_price; cap <- input$be_tps * 86400 / input$be_tok
      gpus <- pmax(1, ceiling(v / cap)); host <- gpus * input$be_gpu * 24 + input$be_eng; api <- v * per
      be <- v[which(api >= host)[1]]; list(v = v, api = api, host = host, be = be, cap = cap) })
    output$be_plot <- renderPlotly({ c <- calc(); plot_ly(x = c$v) %>% add_lines(y = c$api, name = "frontier API", line = list(color = PAL$err, width = 3)) %>%
      add_lines(y = c$host, name = "self-hosted (GPUs + engineering)", line = list(color = GROUP_COL[["g4"]], width = 3, shape = "hv")) %>% af_layout(xt = "tasks per day", yt = "$ per day") })
    output$be_kpi <- renderUI({ c <- calc(); kpi_row(kpi(if (is.na(c$be)) "> 200k" else format(c$be, big.mark = ","), "break-even tasks per day", GROUP_COL[["g4"]]),
                                                    kpi(format(round(c$cap), big.mark = ","), "tasks one GPU can serve per day", PAL$ok)) })
  })
