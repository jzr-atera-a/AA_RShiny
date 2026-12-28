# R/ui_kit.R — the visual language of the app: colours, cards, heroes, call-outs, KPIs, formulas, chart theme.

PAL <- list(ink = "#0F172A", ink2 = "#334155", mute = "#64748B", line = "#E2E8F0", bg = "#F8FAFC",
            ok = "#059669", warn = "#D97706", err = "#DC2626", info = "#0284C7", accent = "#4F46E5")
GROUP_COL <- c(g1 = "#4F46E5", g2 = "#0D9488", g3 = "#0284C7", g4 = "#7C3AED",
               g5 = "#D97706", g6 = "#E11D48", g7 = "#059669", g8 = "#334155", g9 = "#C026D3", g10 = "#0891B2")
SERIES <- c("#4F46E5", "#0D9488", "#D97706", "#E11D48", "#0284C7", "#7C3AED", "#059669", "#64748B")

hex_tint <- function(hex, a = 0.12) {
  v <- grDevices::col2rgb(hex)[, 1]
  sprintf("rgba(%d,%d,%d,%.2f)", v[1], v[2], v[3], a)
}

# A page header for a topic or a group: icon, title, one-line point, pills
af_hero <- function(title, lead, pills = character(0), col = PAL$accent, kicker = NULL, icon_txt = NULL) {
  tags$div(class = "af-hero", style = sprintf("--hc:%s;--ht:%s;", col, hex_tint(col, 0.10)),
    if (!is.null(icon_txt)) tags$div(class = "af-hero-icon", icon_txt),
    tags$div(class = "af-hero-body",
      if (!is.null(kicker)) tags$div(class = "af-kicker", kicker),
      tags$h2(title),
      tags$p(HTML(lead)),
      if (length(pills)) tags$div(class = "af-pills", lapply(pills, function(p) tags$span(class = "af-pill", p)))))
}

af_card <- function(title = NULL, ..., col = NULL, icon_txt = NULL, class = NULL, footer = NULL) {
  tags$div(class = paste("af-card", class), style = if (!is.null(col)) sprintf("--cc:%s;", col),
    if (!is.null(title)) tags$div(class = "af-card-h", if (!is.null(icon_txt)) tags$span(class = "af-card-i", icon_txt), title),
    tags$div(class = "af-card-b", ...),
    if (!is.null(footer)) tags$div(class = "af-card-f", footer))
}

af_grid <- function(..., cols = 3) tags$div(class = paste0("af-grid af-grid-", cols), ...)

# Concept cards: list(list(title=, body=, icon=)) -> a responsive grid
concept_cards <- function(cards, col = PAL$accent, cols = 3) {
  af_grid(cols = cols, lapply(cards, function(c)
    tags$div(class = "af-concept", style = sprintf("--cc:%s;--ct:%s;", col, hex_tint(col, 0.08)),
      tags$div(class = "af-concept-i", c$icon %||% "\u25C6"),
      tags$div(class = "af-concept-t", c$title),
      tags$div(class = "af-concept-b", HTML(c$body)))))
}

callout <- function(html, type = c("info", "tip", "warn", "ok")) {
  type <- match.arg(type)
  lab <- c(info = "Note", tip = "Tip", warn = "Watch out", ok = "Good practice")[[type]]
  tags$div(class = paste("af-callout", paste0("af-callout-", type)), tags$b(paste0(lab, ". ")), HTML(html))
}

kpi <- function(value, label, col = PAL$accent, sub = NULL)
  tags$div(class = "af-kpi", style = sprintf("--kc:%s;", col),
           tags$div(class = "af-kpi-v", value), tags$div(class = "af-kpi-l", label),
           if (!is.null(sub)) tags$div(class = "af-kpi-s", sub))
kpi_row <- function(...) tags$div(class = "af-kpi-row", ...)

# Formulas are written in HTML (sub/sup and Unicode) so they show offline without a maths library
formula_card <- function(name, expr, note = NULL)
  tags$div(class = "af-formula",
           tags$div(class = "af-formula-n", name),
           tags$div(class = "af-formula-e", HTML(expr)),
           if (!is.null(note)) tags$div(class = "af-formula-note", HTML(note)))

af_section <- function(h, html) tags$div(class = "af-section", tags$h4(h), HTML(html))

badge <- function(txt, col = PAL$accent) tags$span(class = "af-badge", style = sprintf("--bc:%s;--bt:%s;", col, hex_tint(col, 0.12)), txt)

level_badge <- function(level) {
  col <- switch(level, "Mastered" = PAL$ok, "Proficient" = "#0D9488", "Learning" = PAL$warn, "Not started" = PAL$mute, PAL$mute)
  badge(level, col)
}

# A simple table from a data frame, HTML allowed in cells
html_table <- function(df, class = "af-table") {
  tags$div(class = "af-table-wrap", tags$table(class = class,
    tags$thead(tags$tr(lapply(names(df), tags$th))),
    tags$tbody(lapply(seq_len(nrow(df)), function(i)
      tags$tr(lapply(df[i, , drop = TRUE], function(v) tags$td(HTML(as.character(v)))))))))
}

progress_bar <- function(frac, col = PAL$accent, label = NULL) {
  frac <- max(0, min(1, frac %||% 0))
  tags$div(class = "af-bar", tags$div(class = "af-bar-fill", style = sprintf("width:%.0f%%;background:%s;", 100 * frac, col)),
           if (!is.null(label)) tags$span(class = "af-bar-l", label))
}

# One theme for every Plotly chart
af_layout <- function(p, xt = "", yt = "", title = NULL, legend = TRUE, ...) {
  p %>% layout(
    title = if (!is.null(title)) list(text = title, font = list(size = 15, color = PAL$ink), x = 0.01, xanchor = "left") else NULL,
    font = list(family = "Inter, 'Segoe UI', system-ui, sans-serif", size = 13, color = PAL$ink2),
    paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)",
    xaxis = list(title = list(text = xt, standoff = 8), gridcolor = "#EEF2F7", zerolinecolor = "#CBD5E1", automargin = TRUE),
    yaxis = list(title = list(text = yt, standoff = 8), gridcolor = "#EEF2F7", zerolinecolor = "#CBD5E1", automargin = TRUE),
    showlegend = legend, legend = list(orientation = "h", y = -0.2, font = list(size = 12)),
    margin = list(l = 10, r = 10, t = if (is.null(title)) 16 else 44, b = 10), hoverlabel = list(font = list(size = 12)), ...) %>%
    config(displaylogo = FALSE, modeBarButtonsToRemove = c("lasso2d", "select2d", "autoScale2d"),
           toImageButtonOptions = list(format = "png", scale = 2))
}

copy_btn <- function(target_id, label = "Copy")
  tags$button(class = "btn af-btn-ghost af-copy", `data-target` = target_id, type = "button", label)

js_set <- function(id, val) sprintf("Shiny.setInputValue('%s', %s, {priority:'event'})", id, val)
esc <- function(x) htmltools::htmlEscape(as.character(x))
VIZ <- list()   # filled by R/viz_g*.R: VIZ[[id]] <- list(title, desc, ui = function(ns), server = function(input, output, session))
