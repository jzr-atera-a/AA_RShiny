# R/ml_engine.R — Group 13 custom page: the ML Pattern & Method Decision Engine.
# Ports the "ML Decision Engine v2" app: 48 methods in 12 families (its header said 52; the data holds 48) and the 30 ML design patterns, scored against a
# project profile. Data files are kept as delivered (R/ml_engine_models.R, R/ml_engine_patterns.R) and cleaned here:
# named companies in use-case examples are removed (they were not sourced) and dated model names are updated.

source(file.path("R", "ml_engine_models.R"), local = TRUE, encoding = "UTF-8")
source(file.path("R", "ml_engine_patterns.R"), local = TRUE, encoding = "UTF-8")

local({
  clean <- function(x) trimws(gsub("\\s*\\([^)]*\\)", "", x))
  for (i in seq_along(ML_MODELS)) { ML_MODELS[[i]]$use_cases <<- clean(ML_MODELS[[i]]$use_cases)
    if (ML_MODELS[[i]]$id == "llm") ML_MODELS[[i]]$aliases <<- "GPT-5 \u00B7 Llama 4 \u00B7 Mistral \u00B7 Gemini \u00B7 Claude" }
  for (i in seq_along(DESIGN_PATTERNS)) { DESIGN_PATTERNS[[i]]$use_cases <<- clean(DESIGN_PATTERNS[[i]]$use_cases)
    DESIGN_PATTERNS[[i]]$related <<- setdiff(DESIGN_PATTERNS[[i]]$related, DESIGN_PATTERNS[[i]]$name) }
})

ENG_INDUSTRY <- c("Finance / banking" = "finance", "Trading / quant" = "trading", "Social media" = "social", "Online retail" = "retail", "Autonomous vehicles" = "av", "Energy / utilities" = "energy", "General / other" = "general")
ENG_PROBLEM <- c("Classification" = "classification", "Regression" = "regression", "Forecasting" = "forecasting", "Ranking" = "ranking", "Recommendation" = "recommendation", "Anomaly / fraud" = "anomaly",
                 "Causal inference / uplift" = "causal", "Generation" = "generation", "Sequential decisions / RL" = "sequential", "Clustering / segmentation" = "clustering", "Retrieval / search" = "retrieval",
                 "Uncertainty quantification" = "calibration", "Simulation / digital twin" = "simulation", "Optimisation" = "optimisation")
ENG_DATA <- c("Tabular" = "tabular", "Time series" = "timeseries", "Text" = "text", "Image / video" = "image", "Audio" = "audio", "Graph" = "graph", "Sequences" = "sequence", "Multimodal" = "multimodal")
ENG_VOLUME <- c("Small (<10K rows)" = "small", "Medium (10K\u20131M)" = "medium", "Large (1M\u20131B)" = "large", "Extra large (>1B)" = "xlarge")
ENG_LATENCY <- c("Real time (<10 ms)" = "realtime", "Near real time (<1 s)" = "nearrealtime", "Batch" = "batch", "Streaming" = "streaming")
ENG_SERVING <- c("Online API" = "online", "Batch pipeline" = "batch", "Streaming" = "streaming", "Edge / on-device" = "edge")
ENG_INTERP <- c("Full (regulatory)" = "full", "Partial (SHAP/LIME acceptable)" = "partial", "Black box acceptable" = "blackbox")
ENG_TEAM <- c("Beginner" = "beginner", "Intermediate" = "intermediate", "Advanced" = "advanced")
ENG_COMPLY <- c("GDPR" = "gdpr", "FCA (UK financial conduct)" = "fca", "UK Automated Vehicles Act 2024" = "avact")
PG_COL <- c(data = "#1D4ED8", problem = "#16A34A", repro = "#D97706", resil = "#9333EA", resp = "#DC2626", train = "#0EA5E9")

eng_why <- function(m, p) { r <- character(0)
  if (!is.null(p$industry) && p$industry %in% m$industries) r <- c(r, "industry")
  if (!is.null(p$problem) && p$problem %in% m$problem_types) r <- c(r, "problem type")
  if (!is.null(p$data) && p$data %in% m$data_types) r <- c(r, "data type")
  if (!is.null(p$volume) && p$volume %in% m$data_volume) r <- c(r, "volume")
  if (!is.null(p$latency) && p$latency %in% m$latency) r <- c(r, "latency")
  if (!is.null(p$interp) && p$interp %in% m$interpretability) r <- c(r, "interpretability"); r }

mlengine_ui <- function(t, g) { ns <- NS(t$id); col <- GROUP_COL[[g$id]]
  fams <- unique(vapply(ML_MODELS, `[[`, "", "group_label"))
  page_shell(t, g, c(sprintf("%d methods in %d families", length(ML_MODELS), length(fams)), sprintf("%d design patterns", length(DESIGN_PATTERNS)), "Scored to your project", "Pattern relationship map"), list(
    tabPanel("\U0001F9ED Your project", value = "wiz",
      callout("Describe the project. The engine scores every method (industry and problem type 3 points each; data type, volume, latency and interpretability 2; serving and team maturity 1) and every design pattern, then explains each match. It is a structured starting point for a design discussion, not a substitute for a baseline experiment.", "info"),
      fluidRow(column(4, af_card("Business context", icon_txt = "1\uFE0F\u20E3", selectInput(ns("e_ind"), "Industry", ENG_INDUSTRY, "finance"), selectInput(ns("e_prob"), "Problem type", ENG_PROBLEM, "anomaly"))),
               column(4, af_card("Data", icon_txt = "2\uFE0F\u20E3", selectInput(ns("e_data"), "Primary data type", ENG_DATA, "tabular"), selectInput(ns("e_vol"), "Volume", ENG_VOLUME, "large"))),
               column(4, af_card("Operations", icon_txt = "3\uFE0F\u20E3", selectInput(ns("e_lat"), "Latency", ENG_LATENCY, "realtime"), selectInput(ns("e_serve"), "Serving", ENG_SERVING, "online")))),
      fluidRow(column(4, af_card("Governance", icon_txt = "4\uFE0F\u20E3", selectInput(ns("e_int"), "Interpretability", ENG_INTERP, "partial"), checkboxGroupInput(ns("e_comp"), "Compliance", ENG_COMPLY, "fca"))),
               column(4, af_card("Team", icon_txt = "5\uFE0F\u20E3", selectInput(ns("e_team"), "ML maturity", ENG_TEAM, "intermediate"), sliderInput(ns("e_cplx"), "Highest pattern complexity you can run", 1, 3, 3, step = 1, ticks = FALSE),
                                 tags$div(class = "af-muted", "1 = Low, 2 = Medium, 3 = High"))),
               column(4, af_card("Profile summary", icon_txt = "\U0001F4CB", uiOutput(ns("e_sum")))))),
    tabPanel("\U0001F3C6 Recommendations", value = "res", uiOutput(ns("e_top")), plotlyOutput(ns("e_bar"), height = "420px"), uiOutput(ns("e_pats"))),
    tabPanel("\U0001F5C3 Method atlas", value = "atlas",
      fluidRow(column(4, selectInput(ns("a_fam"), "Family", c("All families" = "", fams))), column(8, textInput(ns("a_q"), "Search names, aliases and use cases", ""))),
      plotlyOutput(ns("a_tree"), height = "420px"), uiOutput(ns("a_tab"))),
    tabPanel("\U0001F578 Pattern map", value = "map",
      callout("The 30 patterns of Lakshmanan, Robinson and Munn (2020), placed by family. Lines join patterns the book relates to each other. Patterns that match your project are larger; click a pattern to read it.", "info"),
      plotlyOutput(ns("m_net"), height = "680px"), uiOutput(ns("m_card")))))
}

mlengine_server <- function(t, g) moduleServer(t$id, function(input, output, session) {
  col <- GROUP_COL[[g$id]]
  observeEvent(input$sub, log_event("visit", t$id, input$sub), ignoreInit = FALSE, once = TRUE)
  prof <- reactive(list(industry = input$e_ind, problem = input$e_prob, data = input$e_data, volume = input$e_vol, latency = input$e_lat, serving = input$e_serve, interp = input$e_int, team = input$e_team))
  meth <- reactive({ p <- prof(); score_methods(p$industry, p$problem, p$data, p$volume, p$latency, p$serving, p$interp, p$team) })
  pats <- reactive({ p <- prof(); ids <- vapply(head(meth()$all, 5), `[[`, "", "id")
    r <- score_patterns(ids, p$problem, p$data, p$latency, p$team, input$e_comp); lv <- c(`Very Low` = 1, Low = 1, `Low-Med` = 1.5, Medium = 2, High = 3)
    keep <- vapply(r$all, function(x) (lv[x$complexity] %||% 2) <= input$e_cplx + 0.01, TRUE); list(all = r$all[keep], scores = r$scores[keep]) })
  output$e_sum <- renderUI({ p <- prof(); lab <- function(v, set) names(set)[match(v, set)]
    tags$ul(class = "af-list", tags$li(lab(p$industry, ENG_INDUSTRY), ", ", tolower(lab(p$problem, ENG_PROBLEM))), tags$li(lab(p$data, ENG_DATA), ", ", lab(p$volume, ENG_VOLUME)),
            tags$li(lab(p$latency, ENG_LATENCY), ", ", lab(p$serving, ENG_SERVING)), tags$li("Interpretability: ", lab(p$interp, ENG_INTERP)), tags$li("Compliance: ", if (length(input$e_comp)) paste(names(ENG_COMPLY)[ENG_COMPLY %in% input$e_comp], collapse = ", ") else "none")) })
  output$e_top <- renderUI({ m <- meth(); p <- prof(); top <- head(m$all, 3); sc <- head(m$scores, 3)
    tagList(tags$h3(class = "af-h3", "Top three methods for this profile"), af_grid(cols = 3, lapply(seq_along(top), function(i) { x <- top[[i]]
      tags$div(class = "af-concept", style = sprintf("--cc:%s;--ct:%s;", col, hex_tint(col, 0.08)),
        tags$div(class = "af-concept-i", c("\U0001F947", "\U0001F948", "\U0001F949")[i]), tags$div(class = "af-concept-t", x$name), tags$div(class = "af-muted", x$aliases),
        tags$div(class = "af-concept-b", HTML(sprintf("<b>Score %d of 16.</b> Matches: %s.<br><b>Strengths:</b> %s<br><b>Watch:</b> %s<br><b>Typical uses:</b> %s<br><b>Architecture note:</b> %s",
          sc[i], paste(eng_why(x, p), collapse = ", "), paste(head(x$pros, 3), collapse = "; "), paste(head(x$cons, 2), collapse = "; "), paste(head(x$use_cases, 3), collapse = "; "), esc(x$arch_note))))) })),
      callout("Always benchmark the top method against a simple baseline on your own data before committing (Huyen, 2022, ch. 6).", "tip")) })
  output$e_bar <- renderPlotly({ m <- meth(); n <- 15; nm <- vapply(head(m$all, n), `[[`, "", "name"); fam <- vapply(head(m$all, n), `[[`, "", "group_label"); s <- head(m$scores, n)
    o <- rev(seq_along(nm)); plot_ly(x = s[o], y = factor(nm[o], levels = nm[o]), type = "bar", orientation = "h", color = fam[o], colors = SERIES, text = s[o], textposition = "outside") %>%
      af_layout(xt = "match score (max 16)", title = sprintf("Top 15 of %d methods", length(ML_MODELS))) })
  output$e_pats <- renderUI({ r <- pats(); top <- head(r$all, 6)
    tagList(tags$h3(class = "af-h3", "Design patterns to apply"), af_grid(cols = 3, lapply(seq_along(top), function(i) { x <- top[[i]]
      tags$div(class = "af-concept", style = sprintf("--cc:%s;--ct:%s;", PG_COL[[x$group]], hex_tint(PG_COL[[x$group]], 0.08)),
        tags$div(class = "af-concept-i", x$id), tags$div(class = "af-concept-t", x$name), tags$div(class = "af-muted", sprintf("%s \u00B7 complexity %s \u00B7 score %d", x$group_label, x$complexity, r$scores[i])),
        tags$div(class = "af-concept-b", HTML(sprintf("%s<br><b>When:</b> %s", esc(x$problem), esc(x$when_to_use))))) }))) })
  atlas <- reactive({ L <- ML_MODELS; if (nzchar(input$a_fam %||% "")) L <- Filter(function(m) m$group_label == input$a_fam, L)
    q <- tolower(input$a_q %||% ""); if (nzchar(q)) L <- Filter(function(m) grepl(q, tolower(paste(m$name, m$aliases, paste(m$use_cases, collapse = " ")))), L); L })
  output$a_tree <- renderPlotly({ fams <- unique(vapply(ML_MODELS, `[[`, "", "group_label")); L <- ML_MODELS; sel <- vapply(atlas(), `[[`, "", "id")
    plot_ly(type = "treemap", labels = c("All methods", fams, vapply(L, `[[`, "", "name")), parents = c("", rep("All methods", length(fams)), vapply(L, `[[`, "", "group_label")),
            ids = c("root", fams, vapply(L, `[[`, "", "id")), marker = list(colors = c("#F8FAFC", rep("#E2E8F0", length(fams)), ifelse(vapply(L, `[[`, "", "id") %in% sel, col, "#CBD5E1"))),
            hovertext = c("", fams, vapply(L, `[[`, "", "aliases")), hoverinfo = "label+text", branchvalues = "remainder") %>% layout(margin = list(l = 0, r = 0, t = 10, b = 0)) })
  output$a_tab <- renderUI({ L <- atlas(); if (!length(L)) return(callout("No method matches the search.", "warn"))
    html_table(data.frame(Method = vapply(L, function(m) sprintf("<b>%s</b><br><span class='af-muted'>%s</span>", m$name, m$aliases), ""), Family = vapply(L, `[[`, "", "group_label"),
      Strengths = vapply(L, function(m) paste(head(m$pros, 3), collapse = "; "), ""), Limitations = vapply(L, function(m) paste(head(m$cons, 2), collapse = "; "), ""),
      `Typical uses` = vapply(L, function(m) paste(head(m$use_cases, 3), collapse = "; "), ""), Streaming = vapply(L, function(m) m$streaming_fit %||% "", ""), check.names = FALSE, stringsAsFactors = FALSE)) })
  pos <- local({ gs <- names(PATTERN_GROUPS); P <- list()
    for (k in seq_along(gs)) { ids <- PATTERN_GROUPS[[gs[k]]]$ids; a0 <- 2 * pi * (k - 1) / length(gs); cx <- 4.4 * cos(a0); cy <- 4.4 * sin(a0)
      for (j in seq_along(ids)) { a <- 2 * pi * (j - 1) / length(ids); P[[ids[j]]] <- c(cx + 1.35 * cos(a), cy + 1.35 * sin(a)) } }; P })
  output$m_net <- renderPlotly({ D <- DESIGN_PATTERNS; nm <- vapply(D, `[[`, "", "name"); id <- vapply(D, `[[`, "", "id"); r <- pats(); good <- vapply(head(r$all, 8), `[[`, "", "id")
    ex <- ey <- numeric(0)
    for (d in D) for (rn in d$related) { j <- match(rn, nm); if (!is.na(j)) { a <- pos[[d$id]]; b <- pos[[id[j]]]; ex <- c(ex, a[1], b[1], NA); ey <- c(ey, a[2], b[2], NA) } }
    xy <- do.call(rbind, pos[id])
    plot_ly(source = session$ns("pmap")) %>% add_lines(x = ex, y = ey, line = list(color = "rgba(100,116,139,0.25)", width = 1), hoverinfo = "none", showlegend = FALSE) %>%
      { p <- .; for (gk in names(PATTERN_GROUPS)) { k <- vapply(D, `[[`, "", "group") == gk
          p <- p %>% add_markers(x = xy[k, 1], y = xy[k, 2], customdata = id[k], text = sprintf("%s %s", id[k], nm[k]), hoverinfo = "text", name = PATTERN_GROUPS[[gk]]$label,
                                 marker = list(color = PG_COL[[gk]], size = ifelse(id[k] %in% good, 24, 13), line = list(color = "#fff", width = 1.5))) }; p } %>%
      add_text(x = xy[, 1], y = xy[, 2] - 0.28, text = nm, textfont = list(size = 10, color = PAL$ink2), hoverinfo = "none", showlegend = FALSE) %>%
      af_layout() %>% layout(xaxis = list(visible = FALSE), yaxis = list(visible = FALSE, scaleanchor = "x")) %>% event_register("plotly_click") })
  output$m_card <- renderUI({ e <- event_data("plotly_click", source = session$ns("pmap")); pid <- if (!is.null(e$customdata)) e$customdata[[1]] else head(pats()$all, 1)[[1]]$id
    d <- Filter(function(x) x$id == pid, DESIGN_PATTERNS); if (!length(d)) return(NULL); d <- d[[1]]
    af_card(sprintf("%s \u00B7 %s", d$id, d$name), icon_txt = "\U0001F4D8", col = PG_COL[[d$group]],
      tags$p(HTML(sprintf("<b>%s</b> \u00B7 complexity %s", d$group_label, d$complexity))), tags$p(HTML(esc(d$problem))), tags$p(HTML(paste("<b>When to use:</b>", esc(d$when_to_use)))),
      af_grid(cols = 3, tags$div(tags$b("Advantages"), tags$ul(lapply(d$pros, tags$li))), tags$div(tags$b("Trade-offs"), tags$ul(lapply(d$cons, tags$li))),
              tags$div(tags$b("Related patterns"), tags$ul(lapply(d$related, tags$li)))), tags$p(class = "af-muted", "Typical uses: ", paste(d$use_cases, collapse = "; "))) })
})
