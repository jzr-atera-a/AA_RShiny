# R/mx_kit.R
# ===============================================================================
# Visual language for the v2 content pages: heroes, cards, concept cards,
# call-outs, KPIs, formulas, tables and the Plotly theme. Styled for the app's
# dark navy glass theme (www/css/mx.css). Pattern taken from AgentForge's
# ui_kit.R; colours remapped to the Matresa palette.
# ===============================================================================

MX <- list(ink = "#1B3A3C", text = "#22403E", mute = "#55736E", line = "#E3DACB",
           ok = "#276B55", warn = "#9A5F12", err = "#B23B22", info = "#2E6F66",
           accent = "#224B4D", teal = "#2E6F66", coral = "#EE7159")
MX_GROUP_COL <- c(home = "#C4452C", gA = "#2E6F66", gB = "#B23B22", gD = "#276B55", hm = "#224B4D")
MX_SERIES <- c("#224B4D", "#EE7159", "#2E6F66", "#9A5F12", "#7A6099", "#276B55", "#FF8849", "#55736E")

mx_esc <- function(x) htmltools::htmlEscape(as.character(x))

mx_tint <- function(hex, a = 0.15) {
  v <- grDevices::col2rgb(hex)[, 1]
  sprintf("rgba(%d,%d,%d,%.2f)", v[1], v[2], v[3], a)
}

mx_hero <- function(title, lead, pills = character(0), col = MX$accent, kicker = NULL, icon_txt = NULL) {
  tags$div(class = "mx-hero", style = sprintf("--hc:%s;--ht:%s;", col, mx_tint(col, 0.22)),
    if (!is.null(icon_txt)) tags$div(class = "mx-hero-icon", icon_txt),
    tags$div(class = "mx-hero-body",
      if (!is.null(kicker)) tags$div(class = "mx-kicker", kicker),
      tags$h2(title), tags$p(HTML(lead)),
      if (length(pills)) tags$div(class = "mx-pills", lapply(pills[nzchar(pills)], function(p) tags$span(class = "mx-pill", p)))))
}

mx_card <- function(title = NULL, ..., col = NULL, icon_txt = NULL, class = NULL) {
  tags$div(class = paste("mx-card", class), style = if (!is.null(col)) sprintf("--cc:%s;", col),
    if (!is.null(title)) tags$div(class = "mx-card-h", if (!is.null(icon_txt)) tags$span(class = "mx-card-i", icon_txt), title),
    tags$div(class = "mx-card-b", ...))
}

mx_grid <- function(..., cols = 3) tags$div(class = paste0("mx-grid mx-grid-", cols), ...)

mx_concepts <- function(cards, col = MX$accent, cols = 3) {
  mx_grid(cols = cols, lapply(cards, function(c)
    tags$div(class = "mx-concept", style = sprintf("--cc:%s;--ct:%s;", col, mx_tint(col, 0.12)),
      tags$div(class = "mx-concept-i", c$icon %||% "\u25C6"),
      tags$div(class = "mx-concept-t", c$title),
      tags$div(class = "mx-concept-b", HTML(c$body)))))
}

mx_callout <- function(html, type = c("info", "tip", "warn", "ok")) {
  type <- match.arg(type)
  lab <- c(info = "Note", tip = "Tip", warn = "Watch out", ok = "Good practice")[[type]]
  tags$div(class = paste("mx-callout", paste0("mx-callout-", type)), tags$b(paste0(lab, ". ")), HTML(html))
}

mx_kpi <- function(value, label, col = MX$accent, sub = NULL)
  tags$div(class = "mx-kpi", style = sprintf("--kc:%s;", col),
    tags$div(class = "mx-kpi-v", value), tags$div(class = "mx-kpi-l", label),
    if (!is.null(sub)) tags$div(class = "mx-kpi-s", sub))
mx_kpi_row <- function(...) tags$div(class = "mx-kpi-row", ...)

mx_formula <- function(name, expr, note = NULL)
  tags$div(class = "mx-formula", tags$div(class = "mx-formula-n", name),
    tags$div(class = "mx-formula-e", HTML(expr)),
    if (!is.null(note)) tags$div(class = "mx-formula-note", HTML(note)))

mx_section <- function(h, html) tags$div(class = "mx-section", tags$h4(h), HTML(html))

mx_badge <- function(txt, col = MX$accent)
  tags$span(class = "mx-badge", style = sprintf("--bc:%s;", col), txt)

mx_table <- function(df) {
  tags$div(class = "mx-table-wrap", tags$table(class = "mx-table",
    tags$thead(tags$tr(lapply(names(df), tags$th))),
    tags$tbody(lapply(seq_len(nrow(df)), function(i)
      tags$tr(lapply(df[i, , drop = TRUE], function(v) tags$td(HTML(as.character(v)))))))))
}

mx_bar <- function(frac, col = MX$accent, label = NULL) {
  frac <- max(0, min(1, frac %||% 0))
  tags$div(class = "mx-bar", tags$div(class = "mx-bar-fill", style = sprintf("width:%.0f%%;background:%s;", 100 * frac, col)),
           if (!is.null(label)) tags$span(class = "mx-bar-l", label))
}

# One theme for every Plotly chart on the light cards
mx_layout <- function(p, xt = "", yt = "", title = NULL, legend = TRUE, ...) {
  ax <- function(t) list(title = list(text = t, font = list(color = "#22403E")), gridcolor = "#EFE8DC",
                         zerolinecolor = "#D6CCBC", linecolor = "#D6CCBC", tickfont = list(color = "#22403E"), automargin = TRUE)
  p %>% plotly::layout(
    title = if (!is.null(title)) list(text = title, font = list(size = 14, color = "#1B3A3C"), x = 0.01, xanchor = "left") else NULL,
    font = list(family = "Helvetica Neue, Arial, sans-serif", size = 12, color = "#22403E"),
    paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)",
    xaxis = ax(xt), yaxis = ax(yt), showlegend = legend,
    legend = list(orientation = "h", y = -0.22, font = list(size = 11, color = "#22403E")),
    hoverlabel = list(bgcolor = "#1B3A3C", font = list(color = "#FFFFFF"), bordercolor = "#224B4D"),
    margin = list(l = 10, r = 10, t = if (is.null(title)) 16 else 40, b = 10), ...) %>%
    plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = c("lasso2d", "select2d", "autoScale2d"),
                   toImageButtonOptions = list(format = "png", scale = 2))
}

MX_VIZ <- list()   # filled by R/viz_mx_*.R: MX_VIZ[[id]] <- list(title, desc, ui = function(ns), server = function(input, output, session))
