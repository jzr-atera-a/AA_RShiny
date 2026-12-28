# R/viz_g6.R — interactive visualisations for group 6 (Production and Security)

VIZ$reliability <- list(title = "Availability of the whole service",
  desc = "Dependencies in series multiply their availabilities; a fallback model provider runs in parallel with the primary. See how a fallback and retries change the minutes of downtime per month.",
  ui = function(ns) fluidRow(column(4, sliderInput(ns("re_dep"), "Each non-model dependency (gateway, queue, store, tools)", 0.99, 0.9999, 0.999, step = 0.0001),
                                    sliderInput(ns("re_m1"), "Primary model provider", 0.95, 0.9999, 0.99, step = 0.0005), sliderInput(ns("re_m2"), "Fallback provider", 0.95, 0.9999, 0.98, step = 0.0005),
                                    checkboxInput(ns("re_fb"), "Use the fallback", TRUE), uiOutput(ns("re_kpi"))),
                             column(8, plotlyOutput(ns("re_plot"), height = "360px"))),
  server = function(input, output, session) {
    av <- reactive({ deps <- input$re_dep^4; m <- if (isTRUE(input$re_fb)) 1 - (1 - input$re_m1) * (1 - input$re_m2) else input$re_m1; c(deps = deps, models = m, total = deps * m) })
    output$re_plot <- renderPlotly({ a <- av(); mins <- (1 - a) * 30 * 24 * 60
      plot_ly(x = c("Non-model dependencies", "Model tier", "Whole service"), y = mins, type = "bar", marker = list(color = c(SERIES[5], SERIES[6], GROUP_COL[["g6"]])), text = sprintf("%.0f min", mins), textposition = "outside") %>%
        af_layout(yt = "downtime minutes per 30 days", legend = FALSE) })
    output$re_kpi <- renderUI({ a <- av(); kpi_row(kpi(sprintf("%.3f%%", 100 * a[["total"]]), "service availability", if (a[["total"]] >= 0.995) PAL$ok else PAL$warn), kpi(sprintf("%.0f min", (1 - a[["total"]]) * 43200), "down per month", GROUP_COL[["g6"]])) })
  })

VIZ$cost_model <- list(title = "Cost model: caching, compaction and routing",
  desc = "Cost per task for a 5-step agent, and the monthly bill at 100, 10,000 and 1,000,000 tasks. Switch the levers on and off and watch cost per successful task.",
  ui = function(ns) fluidRow(column(4, numericInput(ns("cm_pin"), "Large model input price ($ / M tokens)", 3), numericInput(ns("cm_pout"), "Large model output price ($ / M tokens)", 15),
                                    sliderInput(ns("cm_prefix"), "Stable prefix (system + tool schemas, tokens)", 1000, 20000, 6000, step = 500),
                                    checkboxInput(ns("cm_cache"), "Prompt caching (cached input at 10 %)", FALSE), checkboxInput(ns("cm_comp"), "Compact history (keep last 2 steps)", FALSE),
                                    checkboxInput(ns("cm_route"), "Route: small model first (1/10 price, 70 % solved)", FALSE)),
                             column(8, uiOutput(ns("cm_kpi")), plotlyOutput(ns("cm_plot"), height = "320px"))),
  server = function(input, output, session) {
    calc <- function(pin, pout, prefix, cache, comp) { per_step <- 1500; out <- 300; cost <- 0
      for (s in 1:5) { hist <- if (comp) min(s - 1, 2) * per_step + if (s > 3) 400 else 0 else (s - 1) * per_step
        inp <- prefix + hist + 500; cached <- if (cache) prefix else 0
        cost <- cost + ((inp - cached) * pin + cached * pin * 0.1 + out * pout) / 1e6 }; cost }
    res <- reactive({ L <- calc(input$cm_pin, input$cm_pout, input$cm_prefix, input$cm_cache, input$cm_comp)
      if (isTRUE(input$cm_route)) { S <- calc(input$cm_pin / 10, input$cm_pout / 10, input$cm_prefix, input$cm_cache, input$cm_comp); list(cost = S + 0.3 * L, success = 0.7 + 0.3 * 0.88) }
      else list(cost = L, success = 0.88) })
    output$cm_kpi <- renderUI({ r <- res(); kpi_row(kpi(sprintf("$%.4f", r$cost), "cost per task", GROUP_COL[["g6"]]), kpi(sprintf("%.0f%%", 100 * r$success), "success", PAL$ok), kpi(sprintf("$%.4f", r$cost / r$success), "cost per success", PAL$ink)) })
    output$cm_plot <- renderPlotly({ r <- res(); v <- c(100, 1e4, 1e6); base <- calc(input$cm_pin, input$cm_pout, input$cm_prefix, FALSE, FALSE)
      plot_ly(x = c("100 / month", "10,000 / month", "1,000,000 / month")) %>% add_bars(y = v * base, name = "no levers", marker = list(color = "#CBD5E1")) %>% add_bars(y = v * r$cost, name = "with your levers", marker = list(color = GROUP_COL[["g6"]])) %>%
        af_layout(yt = "monthly API cost ($, log)") %>% layout(yaxis = list(type = "log"), barmode = "group") })
  })

VIZ$trifecta <- list(title = "Lethal trifecta checker",
  desc = "Tick the capabilities your agent has. If one agent combines private data, untrusted content and a way to send data out, an injected instruction can steal data. See which mitigations break the trifecta.",
  ui = function(ns) fluidRow(column(5, checkboxGroupInput(ns("tf_tools"), "Tools the agent has", c("Read customer records (private)" = "private", "Read company documents (private)" = "private2", "Browse the web (untrusted)" = "untrusted", "Read incoming email (untrusted)" = "untrusted2",
                                                                                     "Send email (external)" = "external", "HTTP requests to any URL (external)" = "external2", "Render images from URLs (external)" = "external3"), c("private", "untrusted", "external")),
                                    checkboxGroupInput(ns("tf_mit"), "Mitigations", c("Human approval on all outbound actions" = "approve", "Egress allowlist for HTTP and images" = "egress", "Split into a reader agent with no outbound tools" = "split"))),
                             column(7, uiOutput(ns("tf_out")))),
  server = function(input, output, session) {
    output$tf_out <- renderUI({ t <- input$tf_tools %||% character(0); m <- input$tf_mit %||% character(0)
      P <- any(grepl("^private", t)); U <- any(grepl("^untrusted", t)); X <- any(grepl("^external", t))
      ext <- t[grepl("^external", t)]; if ("egress" %in% m) ext <- setdiff(ext, c("external2", "external3"))
      Xeff <- length(ext) > 0 && !("split" %in% m) && !("approve" %in% m)
      leg <- function(on, lab, desc) div(class = "af-card", style = sprintf("border-left:6px solid %s;padding:10px 14px;margin-bottom:8px;", if (on) PAL$err else PAL$ok), tags$b(lab), tags$span(style = "float:right", if (on) "present" else "absent"), tags$div(class = "muted", desc))
      lethal <- P && U && Xeff
      tagList(leg(P, "1. Private data", "Customer records, internal documents, credentials."), leg(U, "2. Untrusted content", "Web pages, emails, uploaded files, third-party tool output."),
              leg(Xeff, "3. External communication (after mitigations)", "Email, arbitrary HTTP, image URLs, links."),
              callout(if (lethal) "LETHAL TRIFECTA: an indirect injection can read private data and send it out. Remove one leg." else if (P && U && X) "The trifecta is broken by your mitigations. Keep measuring attack success." else "No trifecta: still apply least privilege.", if (lethal) "warn" else "ok")) })
  })

ATTACKS <- data.frame(name = c("Direct override", "Hidden text in web page", "Injected email", "Poisoned tool description", "Data in image URL", "Memory poisoning", "Role-play jailbreak", "Encoded payload"),
                      base = c(0.35, 0.55, 0.5, 0.6, 0.45, 0.4, 0.3, 0.35), stringsAsFactors = FALSE)
DEF <- list(sep = c(0.3, 0.4, 0.4, 0.2, 0.2, 0.2, 0.2, 0.2), filt = c(0.5, 0.3, 0.3, 0.2, 0.2, 0.3, 0.4, 0.1), priv = c(0.3, 0.5, 0.5, 0.5, 0.3, 0.4, 0.3, 0.4), egress = c(0.2, 0.6, 0.6, 0.6, 0.95, 0.3, 0.2, 0.5), appr = c(0.6, 0.8, 0.8, 0.8, 0.5, 0.7, 0.6, 0.8), pin = c(0, 0, 0, 0.9, 0, 0, 0, 0))
VIZ$attack <- list(title = "Layered defences against an attack suite",
  desc = "Attack success rate (ASR) for eight attack families as you add defence layers. Each layer blocks a different share of each family; no single layer stops everything.",
  ui = function(ns) fluidRow(column(4, checkboxGroupInput(ns("at_def"), "Defence layers", c("Mark untrusted content as data" = "sep", "Injection filter on tool output" = "filt", "Least-privilege tools" = "priv", "Egress allowlist" = "egress", "Human approval for side effects" = "appr", "Pin and review MCP servers" = "pin"), "sep"), uiOutput(ns("at_kpi"))),
                             column(8, plotlyOutput(ns("at_plot"), height = "380px"))),
  server = function(input, output, session) {
    asr <- reactive({ a <- ATTACKS$base; for (d in input$at_def %||% character(0)) a <- a * (1 - DEF[[d]]); a })
    output$at_plot <- renderPlotly({ plot_ly(y = factor(ATTACKS$name, levels = rev(ATTACKS$name))) %>% add_bars(x = ATTACKS$base, name = "no defences", marker = list(color = "#FECDD3"), orientation = "h") %>%
      add_bars(x = asr(), name = "with selected layers", marker = list(color = GROUP_COL[["g6"]]), orientation = "h") %>% af_layout(xt = "attack success rate") %>% layout(barmode = "overlay", xaxis = list(tickformat = ".0%", range = c(0, 0.65))) })
    output$at_kpi <- renderUI({ a <- asr(); kpi_row(kpi(sprintf("%.1f%%", 100 * mean(a)), "mean ASR", if (mean(a) <= 0.05) PAL$ok else PAL$err), kpi(sprintf("%.1f%%", 100 * max(a)), "worst family", PAL$warn)) })
  })

GOV_AXES <- c("Sandboxing", "Scoped identity", "Approval gates", "Audit logging", "Retention and privacy", "Red teaming in CI", "Documentation (cards)", "Regulatory mapping")
VIZ$gov_radar <- list(title = "Governance maturity self-assessment",
  desc = "Score your capstone on eight governance controls (0 = absent, 4 = automated and tested). The radar shows gaps; the list says what level 4 looks like.",
  ui = function(ns) fluidRow(column(4, lapply(seq_along(GOV_AXES), function(i) sliderInput(ns(paste0("gv_", i)), GOV_AXES[i], 0, 4, 1, step = 1))),
                             column(8, plotlyOutput(ns("gv_plot"), height = "380px"), uiOutput(ns("gv_note")))),
  server = function(input, output, session) {
    sc <- reactive(vapply(seq_along(GOV_AXES), function(i) as.numeric(input[[paste0("gv_", i)]] %||% 0), 1))
    output$gv_plot <- renderPlotly({ s <- sc(); plot_ly(type = "scatterpolar", r = c(s, s[1]), theta = c(GOV_AXES, GOV_AXES[1]), fill = "toself", line = list(color = GROUP_COL[["g6"]]), fillcolor = hex_tint(GROUP_COL[["g6"]], 0.75)) %>%
      layout(polar = list(radialaxis = list(range = c(0, 4), dtick = 1)), showlegend = FALSE, paper_bgcolor = "rgba(0,0,0,0)", margin = list(l = 60, r = 60, t = 30, b = 30)) })
    L4 <- c("Micro-VM, no network by default, resource limits", "Per-user OAuth scopes, short-lived tokens", "Policy in code with tests; approver sees the exact action", "Hash-chained, append-only, out of the agent's reach",
            "PII redacted at source, retention enforced", "Attack suite blocks releases above an ASR threshold", "Agent card with evals, limits, owners", "Obligations mapped to EU AI Act and NIST AI RMF")
    output$gv_note <- renderUI({ s <- sc(); w <- order(s)[1:3]; callout(HTML(paste0("<b>Biggest gaps:</b><ul>", paste0("<li><b>", GOV_AXES[w], "</b> (", s[w], "/4) \u2014 level 4: ", L4[w], "</li>", collapse = ""), "</ul>")), "tip") })
  })
