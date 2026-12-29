# R/ui_kit.R
# ------------------------------------------------------------------
# The studio's design system. Every page is built from these pieces, so the look stays
# consistent: page heroes, cards, KPI tiles, cost chips, status rows, media frames,
# pipeline steps, empty states, buttons, tables and the chart theme. Styling lives in
# www/css/app.css; each page sets its accent colour through the CSS variable --gc.
# ------------------------------------------------------------------

PAL <- list(ink = "#0F172A", ink2 = "#334155", mute = "#64748B", line = "#E2E8F0", bg = "#F5F7FB",
            ok = "#059669", warn = "#D97706", err = "#DC2626", info = "#0284C7", accent = "#4F46E5")
SERIES <- c("#4F46E5", "#0D9488", "#D97706", "#E11D48", "#0284C7", "#7C3AED", "#059669", "#C026D3", "#64748B")

hex_tint <- function(hex, a = 0.12) {
  v <- grDevices::col2rgb(hex)[, 1]
  sprintf("rgba(%d,%d,%d,%.2f)", v[1], v[2], v[3], a)
}

js_set <- function(id, val) sprintf("Shiny.setInputValue('%s', %s, {priority:'event'})", id, val)

# ---- page structure --------------------------------------------------------

tb_hero <- function(title, lead, kicker = NULL, icon_name = NULL, pills = NULL, right = NULL) {
  tags$div(class = "tb-hero",
    if (!is.null(icon_name)) tags$div(class = "tb-hero-icon", icon(icon_name)),
    tags$div(class = "tb-hero-body",
      if (!is.null(kicker)) tags$div(class = "tb-kicker", kicker),
      tags$h2(title),
      tags$p(if (is.character(lead)) HTML(lead) else lead),
      if (!is.null(pills)) tags$div(class = "tb-pills", pills)),
    if (!is.null(right)) tags$div(class = "tb-hero-right", right))
}

tb_pill <- function(text, icon_name = NULL) tags$span(class = "tb-pill", if (!is.null(icon_name)) icon(icon_name), text)

# Sticky pill sub-navigation inside a page
tb_subtabs <- function(id, ...) tags$div(class = "tb-subtabs", tabsetPanel(id = id, type = "pills", ...))
tb_tab <- function(title, icon_name, ...) tabPanel(title = tagList(icon(icon_name), title), value = title, ...)

tb_card <- function(title = NULL, ..., icon_name = NULL, tools = NULL, footer = NULL, class = NULL, subtitle = NULL) {
  tags$div(class = paste("tb-card", class),
    if (!is.null(title)) tags$div(class = "tb-card-h",
      if (!is.null(icon_name)) tags$span(class = "tb-card-i", icon(icon_name)),
      tags$div(class = "tb-card-tt", tags$div(class = "tb-card-t", title),
               if (!is.null(subtitle)) tags$div(class = "tb-card-st", subtitle)),
      if (!is.null(tools)) tags$div(class = "tb-card-tools", tools)),
    tags$div(class = "tb-card-b", ...),
    if (!is.null(footer)) tags$div(class = "tb-card-f", footer))
}

tb_grid <- function(..., cols = 2, class = NULL) tags$div(class = paste0("tb-grid tb-grid-", cols, " ", class %||% ""), ...)
tb_label <- function(text) tags$div(class = "tb-label", text)
tb_divider <- function(text = NULL) tags$div(class = "tb-divider", if (!is.null(text)) tags$span(text))

# ---- numbers and states ------------------------------------------------------

tb_kpi <- function(value, label, sub = NULL, col = NULL, icon_name = NULL) {
  tags$div(class = "tb-kpi", style = if (!is.null(col)) sprintf("--kc:%s;", col),
    tags$div(class = "tb-kpi-top", if (!is.null(icon_name)) tags$span(class = "tb-kpi-i", icon(icon_name)),
             tags$span(class = "tb-kpi-l", label)),
    tags$div(class = "tb-kpi-v", value),
    if (!is.null(sub)) tags$div(class = "tb-kpi-s", sub))
}
tb_kpi_row <- function(...) tags$div(class = "tb-kpi-row", ...)

tb_meter <- function(frac, label = NULL, col = NULL) {
  frac <- max(0, min(1, frac %||% 0))
  state <- if (frac >= 0.9) "bad" else if (frac >= 0.7) "warn" else "ok"
  tags$div(class = paste("tb-meter", state),
           tags$div(class = "tb-meter-fill", style = sprintf("width:%.0f%%;%s", 100 * frac, if (!is.null(col)) paste0("background:", col, ";") else "")),
           if (!is.null(label)) tags$span(class = "tb-meter-l", label))
}

tb_callout <- function(html, type = c("info", "tip", "warn", "ok"), title = NULL) {
  type <- match.arg(type)
  ic <- c(info = "circle-info", tip = "lightbulb", warn = "triangle-exclamation", ok = "circle-check")[[type]]
  tags$div(class = paste("tb-callout", paste0("tb-callout-", type)), icon(ic),
           tags$div(if (!is.null(title)) tags$b(title, " "), if (is.character(html)) HTML(html) else html))
}

tb_dot <- function(state) tags$span(class = paste("tb-dot", state))

# One row of a readiness checklist: state is "ok", "off", "warn"
tb_check <- function(label, state, detail = NULL, action = NULL) {
  tags$div(class = paste("tb-check", state), tb_dot(state),
           tags$div(class = "tb-check-b", tags$div(class = "tb-check-t", label),
                    if (!is.null(detail)) tags$div(class = "tb-check-d", if (is.character(detail)) HTML(detail) else detail)),
           if (!is.null(action)) tags$div(class = "tb-check-a", action))
}

# Cost of a request as a chip: green when free, amber when paid, with the provider units
tb_cost <- function(q, prefix = NULL) {
  if (is.null(q)) return(NULL)
  if (isTRUE(q$free)) {
    tags$div(class = "tb-cost free", icon("leaf"),
             tags$div(tags$b(prefix %||% "Free"), tags$span(class = "tb-cost-n", q$note)))
  } else {
    units <- if (isTRUE(q$credits > 0) && nzchar(q$unit %||% "")) sprintf("%s %s", format(round(q$credits, 1), big.mark = ","), q$unit) else NULL
    tags$div(class = "tb-cost paid", icon("coins"),
             tags$div(tags$b(sprintf("%s$%.3f", if (is.null(prefix)) "About " else paste0(prefix, " "), q$usd)),
                      if (!is.null(units)) tags$span(class = "tb-cost-u", units),
                      tags$span(class = "tb-cost-n", q$note)))
  }
}

tb_status_chip <- function(status) {
  s <- tolower(status %||% "")
  cls <- if (grepl("^(done|ok|video ready|frame ready)", s)) "ok" else if (grepl("^(error|fail)", s)) "bad"
         else if (grepl("running|queued|render|frame queued", s)) "run" else if (grepl("cancel", s)) "mute" else "idle"
  sprintf('<span class="tb-chip %s">%s</span>', cls, htmltools::htmlEscape(status))
}

# ---- media ---------------------------------------------------------------------

tb_empty <- function(icon_name, title, text = NULL, tall = FALSE) {
  tags$div(class = paste("tb-empty", if (tall) "tall"),
           tags$div(class = "tb-empty-i", icon(icon_name)),
           tags$div(class = "tb-empty-t", title),
           if (!is.null(text)) tags$div(class = "tb-empty-d", if (is.character(text)) HTML(text) else text))
}

# A framed image or video from outputs/ (url made by out_url) with an optional caption bar
tb_media <- function(url, type = c("image", "video", "audio"), caption = NULL, vertical = FALSE) {
  type <- match.arg(type)
  el <- switch(type,
    image = tags$img(src = url),
    video = tags$video(src = url, controls = NA, preload = "metadata"),
    audio = tags$audio(src = url, controls = NA))
  tags$div(class = paste("tb-media", type, if (vertical) "vertical"),
           tags$div(class = "tb-media-stage", el),
           if (!is.null(caption)) tags$div(class = "tb-media-cap", caption))
}

# Pipeline: steps = list(list(label, sub, state = "done"|"active"|"todo", tab))
tb_steps <- function(steps) {
  tags$div(class = "tb-steps", lapply(seq_along(steps), function(i) {
    s <- steps[[i]]
    tags$div(class = paste("tb-step", s$state %||% "todo"),
             onclick = if (!is.null(s$tab)) js_set("goto_tab", sprintf("'%s'", s$tab)),
             tags$div(class = "tb-step-n", if (identical(s$state, "done")) icon("check") else i),
             tags$div(class = "tb-step-t", s$label),
             if (!is.null(s$sub)) tags$div(class = "tb-step-s", s$sub))
  }))
}

# ---- buttons -------------------------------------------------------------------

tb_btn <- function(id, label, icon_name = NULL, kind = c("primary", "ghost", "cta", "danger"), block = FALSE, ...) {
  kind <- match.arg(kind)
  actionButton(id, label, icon = if (!is.null(icon_name)) icon(icon_name),
               class = paste0("tb-btn tb-btn-", kind, if (block) " tb-btn-block"), ...)
}
tb_btns <- function(...) tags$div(class = "tb-btns", ...)
tb_dl <- function(id, label = "Download", block = FALSE)
  downloadButton(id, label, class = paste("tb-btn tb-btn-ghost", if (block) "tb-btn-block"))

# ---- tables and charts ------------------------------------------------------------

tb_dt <- function(df, page = 10, selection = "none", dom = "tip", escape = TRUE, ...) {
  DT::datatable(df, rownames = FALSE, selection = selection, escape = escape, class = "tb-dt compact hover",
                options = utils::modifyList(list(pageLength = page, dom = dom, autoWidth = FALSE, ordering = FALSE,
                                                 language = list(emptyTable = "Nothing here yet")), list(...)))
}

tb_layout <- function(p, xt = "", yt = "", title = NULL, legend = TRUE, ...) {
  plotly::layout(p,
    title = if (!is.null(title)) list(text = title, font = list(size = 14, color = PAL$ink), x = 0.01, xanchor = "left") else NULL,
    font = list(family = "Inter, 'Segoe UI', system-ui, sans-serif", size = 12.5, color = PAL$ink2),
    paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)", colorway = SERIES,
    xaxis = list(title = list(text = xt, standoff = 8), gridcolor = "#EEF2F7", zerolinecolor = "#CBD5E1", automargin = TRUE),
    yaxis = list(title = list(text = yt, standoff = 8), gridcolor = "#EEF2F7", zerolinecolor = "#CBD5E1", automargin = TRUE),
    showlegend = legend, legend = list(orientation = "h", y = -0.22, font = list(size = 11.5)),
    margin = list(l = 8, r = 8, t = if (is.null(title)) 10 else 40, b = 8), hoverlabel = list(font = list(size = 12)), ...) |>
    plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = c("lasso2d", "select2d", "autoScale2d"))
}

tb_empty_plot <- function(text = "No data yet") {
  plotly::plotly_empty(type = "scatter", mode = "markers") |>
    plotly::layout(annotations = list(list(text = text, showarrow = FALSE, font = list(size = 13, color = PAL$mute))),
                   paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)",
                   xaxis = list(visible = FALSE), yaxis = list(visible = FALSE)) |>
    plotly::config(displayModeBar = FALSE)
}

fmt_usd <- function(x, digits = 2) sprintf(paste0("$%.", digits, "f"), x %||% 0)
fmt_n <- function(x) format(round(x %||% 0), big.mark = ",", scientific = FALSE)
