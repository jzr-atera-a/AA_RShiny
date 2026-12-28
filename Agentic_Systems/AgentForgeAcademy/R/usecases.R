# R/usecases.R — pages for main group 9 (Top 16 AI use cases): overview with ranking and pattern matrix,
# and one page per cluster with a horizontal tab per use case (stats, animated architecture, data layers, decisions, sources).

uc_link <- function(key) {
  r <- REFS[[key]] %||% ""; url <- regmatches(r, regexpr("https?://[^ ]+", r))
  short <- sub("^([^(]+\\([0-9n.d]+\\)).*$", "\\1", gsub("<[^>]+>", "", r))
  if (length(url) && nzchar(url)) tags$a(href = url, target = "_blank", rel = "noopener", short) else tags$span(short)
}

uc_stat_card <- function(s, col) tags$div(class = "af-kpi uc-stat", style = sprintf("--kc:%s;", col),
  tags$div(class = "af-kpi-v", s$value), tags$div(class = "af-kpi-l", s$label), tags$div(class = "af-kpi-s uc-src", "Source: ", uc_link(s$ref)))

uc_panel <- function(uc, col) {
  cl <- UC_CLUSTERS[[uc$cluster]]
  tagList(
    tags$div(class = "uc-strip", tags$span(class = "uc-rank", sprintf("#%d", uc$rank)), tags$span(class = "uc-title", uc$title),
             badge(uc$industry, col), badge(uc$example, PAL$mute), badge(uc$pattern, "#0F172A")),
    tags$div(class = "af-kpi-row", lapply(uc$stats, uc_stat_card, col = col)),
    fluidRow(
      column(8, af_card(paste("Architecture:", uc$example), icon_txt = "\U0001F9ED", flow_ui(uc$flow),
                        footer = tags$div(class = "uc-mini", "Redrawn from the cited source; it plays automatically and loops until you press a control. Dots show data moving along each connection.", " Primary source: ", uc_link(uc$refs[1])))),
      column(4, af_card("Why it is popular", icon_txt = "\U0001F4C8", tags$p(HTML(uc$popularity))),
                af_card("What makes this architecture different", icon_txt = "\u2728", tags$div(class = "uc-diff", HTML(uc$diff)), tags$p(class = "af-muted", HTML(sprintf("<b>Pattern:</b> %s", uc$pattern)))),
                af_card("Risks to design for", icon_txt = "\u26A0", tags$ul(class = "af-list", lapply(uc$risks, tags$li))))),
    af_card("How it works", icon_txt = "\U0001F4D6", tags$p(HTML(uc$summary))),
    af_card("Data architecture by layer", icon_txt = "\U0001F5C4", html_table(uc$layers)),
    af_card("Design decisions (AgentForge analysis)", icon_txt = "\U0001F9E0", concept_cards(uc$decisions, col, cols = 3)),
    af_card("Components in the diagram", icon_txt = "\U0001F9E9", flow_parts_table(uc$flow)),
    refs_box(uc$refs, id = paste0(uc$id, "-refs"), title = sprintf("Sources for %s (Harvard style)", uc$short))
  )
}

usecase_cluster_ui <- function(t, g) {
  ns <- NS(t$id); col <- GROUP_COL[[g$id]] %||% "#0EA5E9"
  ucs <- USECASES[t$ucs]
  tags$div(class = "af-topic", style = sprintf("--gc:%s;--gt:%s;", col, hex_tint(col, 0.10)),
    af_hero(t$title, t$summary, pills = c(sprintf("%d use cases", length(ucs)), vapply(ucs, function(u) sprintf("#%d %s", u$rank, u$short), "")), col = col, kicker = paste(g$title, "\u203A", t$title), icon_txt = t$icon),
    do.call(tabsetPanel, c(list(id = ns("sub"), type = "pills"),
      lapply(unname(ucs), function(u) tabPanel(paste(u$icon, u$short), value = u$id, uc_panel(u, col))),
      list(tabPanel("\U0001F4DA Read & Cite", value = "read", topic_read_ui(t, col))))))
}
usecase_cluster_server <- function(t, g) moduleServer(t$id, function(input, output, session) {
  observeEvent(input$sub, log_event("visit", t$id, input$sub), ignoreInit = FALSE)
})

uc_table <- function() {
  U <- USECASES[order(vapply(USECASES, `[[`, 0, "rank"))]
  data.frame(Rank = vapply(U, function(u) sprintf("<b>#%d</b>", u$rank), ""),
             `Use case` = vapply(U, function(u) sprintf("%s <b>%s</b>", u$icon, esc(u$title)), ""),
             Industry = vapply(U, `[[`, "", "industry"),
             `Headline statistic` = vapply(U, function(u) sprintf("<b>%s</b> %s", esc(u$headline$value), esc(u$headline$label)), ""),
             Source = vapply(U, function(u) as.character(uc_link(u$headline$ref)), ""),
             Architecture = vapply(U, function(u) sprintf("%s<br><span class='af-muted'>%s</span>", esc(u$example), esc(u$pattern)), ""),
             check.names = FALSE, stringsAsFactors = FALSE)
}

usecase_overview_ui <- function(t, g) {
  ns <- NS(t$id); col <- GROUP_COL[[g$id]] %||% "#0EA5E9"
  tags$div(class = "af-topic", style = sprintf("--gc:%s;--gt:%s;", col, hex_tint(col, 0.10)),
    af_hero(t$title, t$summary, pills = c("16 use cases", "16 distinct architectures", sprintf("%d industries", length(unique(vapply(USECASES, `[[`, "", "industry")))), "10 statistical sources", "Every figure linked"),
            col = col, kicker = paste(g$title, "\u203A Ranking & evidence"), icon_txt = t$icon),
    do.call(tabsetPanel, list(id = ns("sub"), type = "pills",
      tabPanel("\U0001F3C6 Ranking", value = "rank",
        callout("<b>How the ranking was built.</b> The sources measure popularity in different ways: adoption share (LangChain, Menlo 2024), spend (Menlo 2025), share of usage (OpenAI/NBER, Anthropic) and where companies report impact or scaling (McKinsey). The order is an AgentForge composite. Use cases backed by several independent measures, and by higher adoption or spend, rank higher. Read each headline figure with its source.", "info"),
        af_card("The top 16 AI use cases worldwide", icon_txt = "\U0001F30D", html_table(uc_table()))),
      tabPanel("\U0001F4CA Evidence charts", value = "charts",
        fluidRow(column(6, af_card("Agent use cases by survey share (LangChain)", plotlyOutput(ns("lc"), height = "330px"), footer = tags$div(class = "uc-mini", "Sources: ", uc_link("lc2024"), " and ", uc_link("lcsae2026")))),
                 column(6, af_card("Enterprise AI spend by category, 2025 (Menlo Ventures)", plotlyOutput(ns("menlo"), height = "330px"), footer = tags$div(class = "uc-mini", "Source: ", uc_link("menlo2025"))))),
        fluidRow(column(6, af_card("Enterprise use-case adoption, 2024 (Menlo Ventures)", plotlyOutput(ns("adopt"), height = "300px"), footer = tags$div(class = "uc-mini", "Source: ", uc_link("menlo2024")))),
                 column(6, af_card("Claude.ai use by occupational category (Anthropic)", plotlyOutput(ns("aei"), height = "300px"), footer = tags$div(class = "uc-mini", "Source: ", uc_link("aei2025")))))),
      tabPanel("\U0001F3ED Industries", value = "ind",
        af_card("Industries represented by the documented examples", plotlyOutput(ns("ind"), height = "420px")),
        callout("Each use case is illustrated by a real deployment or vendor architecture from a different industry. Most patterns work across industries, so the industry shows where the example comes from rather than a limit on where it applies.", "tip")),
      tabPanel("\U0001F9EC Architecture patterns", value = "traits",
        af_card("Which building blocks each architecture uses", plotlyOutput(ns("traits"), height = "560px"),
                footer = tags$div(class = "uc-mini", "AgentForge classification of each cited architecture. Rows are sorted so similar designs sit together.")),
        af_card("How different are the architectures?", plotlyOutput(ns("dist"), height = "520px"),
                footer = tags$div(class = "uc-mini", "Jaccard distance between trait sets (0 = identical building blocks, 1 = nothing shared). No two architectures are identical."))),
      tabPanel("\U0001F4DA Read & Cite", value = "read", topic_read_ui(t, col)))))
}

usecase_overview_server <- function(t, g) moduleServer(t$id, function(input, output, session) {
  col <- GROUP_COL[[g$id]] %||% "#0EA5E9"
  hbar <- function(lbl, val, colr, xt, pre = "", suf = "") { o <- order(val); plot_ly(x = val[o], y = factor(lbl[o], levels = lbl[o]), type = "bar", orientation = "h", marker = list(color = colr),
    text = paste0(pre, val[o], suf), textposition = "outside", hoverinfo = "y+x") %>% af_layout(xt = xt, legend = FALSE) %>% layout(xaxis = list(range = c(0, max(val) * 1.25))) }
  output$lc <- renderPlotly({
    d <- data.frame(l = c("Research & summarisation (2024)", "Personal productivity (2024)", "Customer service (2024)", "Customer service (2025)", "Research & data analysis (2025)", "Internal workflow automation (2025)"),
                    v = c(58, 53.5, 45.8, 26.5, 24.4, 18), y = c("2024: any use", "2024: any use", "2024: any use", "2025: primary use", "2025: primary use", "2025: primary use"))
    plot_ly(d, x = ~v, y = ~factor(l, levels = rev(l)), color = ~y, colors = c(SERIES[2], col), type = "bar", orientation = "h", text = ~paste0(v, "%"), textposition = "outside") %>%
      af_layout(xt = "% of respondents") %>% layout(xaxis = list(range = c(0, 70))) })
  output$menlo <- renderPlotly(hbar(c("Coding", "Healthcare (vertical)", "Horizontal copilots", "IT", "Legal (vertical)", "Marketing", "Customer success", "Ambient scribes", "Creator tools"),
                                    c(4.0, 1.5, 7.2, 0.70, 0.65, 0.66, 0.63, 0.60, 0.36), col, "US$ billions, 2025", "$", "B"))
  output$adopt <- renderPlotly(hbar(c("Code copilots", "Support chatbots", "Enterprise search + retrieval", "Data extraction + transformation", "Meeting summarisation"), c(51, 31, 28, 27, 24), SERIES[1], "% of enterprises", "", "%"))
  output$aei <- renderPlotly(hbar(c("Computer & mathematical", "Educational instruction & library", "Arts & entertainment", "Life, physical & social science", "Business & financial ops", "Management"),
                                  c(36, 12.3, 8.2, 7, 3, 3), SERIES[6], "% of Claude.ai conversations", "", "%"))
  output$ind <- renderPlotly({ U <- USECASES
    cl <- vapply(U, function(u) UC_CLUSTERS[[u$cluster]]$title, ""); lab <- vapply(U, function(u) sprintf("%s<br>%s", u$industry, u$short), "")
    plot_ly(type = "treemap", labels = c(unique(cl), lab), parents = c(rep("", length(unique(cl))), cl), ids = c(unique(cl), paste0("u", seq_along(lab))),
            textinfo = "label", hovertemplate = "%{label}<extra></extra>", marker = list(colors = c(SERIES[seq_along(unique(cl))], rep(NA, length(lab)))),
            values = c(as.numeric(table(cl)[unique(cl)]), rep(1, length(lab))), branchvalues = "total") %>% layout(margin = list(l = 0, r = 0, t = 10, b = 0), paper_bgcolor = "rgba(0,0,0,0)") })
  M <- do.call(rbind, UC_TRAIT_MAP); rownames(M) <- vapply(names(UC_TRAIT_MAP), function(k) USECASES[[k]]$short, ""); colnames(M) <- UC_TRAITS
  ord <- if (nrow(M) > 2) hclust(dist(M, method = "binary"))$order else seq_len(nrow(M))
  output$traits <- renderPlotly({ m <- M[ord, , drop = FALSE]
    plot_ly(x = colnames(m), y = rownames(m), z = m, type = "heatmap", colorscale = list(c(0, "#F1F5F9"), c(1, col)), showscale = FALSE, xgap = 3, ygap = 3,
            hovertemplate = "%{y} \u2022 %{x}: %{z}<extra></extra>") %>% af_layout(legend = FALSE) %>% layout(xaxis = list(tickangle = -30), margin = list(l = 170, b = 120)) })
  output$dist <- renderPlotly({ D <- as.matrix(dist(M, method = "binary"))[ord, ord]
    plot_ly(x = colnames(D), y = rownames(D), z = round(D, 2), type = "heatmap", colorscale = "Blues", reversescale = TRUE, zmin = 0, zmax = 1, text = round(D, 2), texttemplate = "%{text}",
            hovertemplate = "%{y} vs %{x}: %{z}<extra></extra>") %>% af_layout(legend = FALSE) %>% layout(xaxis = list(tickangle = -40), yaxis = list(autorange = "reversed"), margin = list(l = 170, b = 140)) })
})
