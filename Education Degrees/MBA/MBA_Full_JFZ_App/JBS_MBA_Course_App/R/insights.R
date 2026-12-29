# R/insights.R - the evidence engine: charts and visual blocks built from data/insights/<ID>.json.
# Every chart shows what the text actually says (figures, positions, sequences), never word counts.
#
# Plotly types: bar, grouped, donut, waterfall, diverging, gantt, milestones, range
# HTML types:   cards, steps, versus, table
# All plotly calls are namespaced (plotly::) and no %>% is used.

PLOTLY_TYPES <- c("bar", "grouped", "donut", "waterfall", "diverging", "gantt", "milestones", "range", "line")
WIDE_TYPES   <- c("gantt", "milestones", "table", "versus", "steps")
DEFAULT_PAL  <- c("#1a3a6a", "#E8A020", "#2A6FB5", "#2E9D6A", "#C0392B", "#8e44ad", "#16a085", "#7f8c8d")

num <- function(x) { if (is.list(x)) x <- lapply(x, function(v) if (is.null(v)) NA else v); suppressWarnings(as.numeric(unlist(x))) }   # null-safe: gaps stay aligned
chr <- function(x) as.character(unlist(x) %||% character(0))

fmt_num <- function(v) {
  a <- abs(v)
  d <- if (a == 0) 0 else if (a >= 100) 0 else if (a >= 10) 1 else if (a >= 1) 2 else if (a >= 0.01) 3 else 5
  s <- formatC(round(a, d), format = "f", digits = d, big.mark = ",")
  if (grepl("\\.", s)) s <- sub("\\.?0+$", "", s)
  s
}
# sign before the prefix: -GBP68.98m, never GBP-68.98m
val_text <- function(v, prefix = "", suffix = "") {
  vapply(v, function(x) if (is.na(x)) "" else paste0(if (x < 0) "-" else "", prefix, fmt_num(x), suffix), "")
}
wrap_txt <- function(s, n = 24) vapply(as.character(s), function(x) paste(strwrap(x, n), collapse = "<br>"), "", USE.NAMES = FALSE)
pal_for <- function(ch, n) { cl <- chr(ch$colors); if (length(cl) >= n) cl[seq_len(n)] else rep_len(DEFAULT_PAL, n) }

ch_height <- function(ch) {
  if (!is.null(ch$height)) return(num(ch$height))
  n <- length(chr(ch$labels) %||% ch$items)
  switch(ch$type,
         bar = if (isTRUE(ch$horizontal)) max(220, 70 + 44 * n) else 320,
         grouped = if (isTRUE(ch$horizontal)) max(240, 80 + 52 * n) else 340,
         donut = 320, waterfall = 340, diverging = max(260, 70 + 40 * n),
         gantt = max(240, 80 + 40 * length(ch$items)), milestones = 300, range = max(240, 80 + 48 * n), line = 400, 320)
}

ch_finish <- function(p, ch, xaxis = list(), yaxis = list(), legend = TRUE, margin = list(l = 10, r = 20, t = 10, b = 40)) {
  p <- plotly::layout(p,
    paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)",
    font = list(family = "Nunito, Segoe UI, Arial", size = 12.5, color = "#1f2933"),
    margin = margin, showlegend = legend,
    legend = list(orientation = "h", x = 0, y = -0.18, font = list(size = 12)),
    xaxis = modifyList(list(gridcolor = "#e6eaf0", zerolinecolor = "#c8d0da", automargin = TRUE), xaxis),
    yaxis = modifyList(list(gridcolor = "#e6eaf0", zerolinecolor = "#c8d0da", automargin = TRUE), yaxis),
    hoverlabel = list(font = list(family = "Nunito, Arial")))
  plotly::config(p, displayModeBar = FALSE, responsive = TRUE)
}

build_chart <- function(ch) {
  pre <- ch$prefix %||% ""; suf <- ch$suffix %||% ""
  h <- ch_height(ch)
  switch(ch$type,
    # line: curves and series on a numeric x axis, e.g. supply and demand, NPV profiles, yield curves.
    #   x: [..] shared by all series (or per-series x), series: [{name, values, color, dash, fill}],
    #   points: [{x, y, text}] marked and labelled, vlines / hlines: [{at, text}], xlab / ylab
    line = {
      p <- plotly::plot_ly(height = h)
      cols <- pal_for(ch, length(ch$series))
      for (k in seq_along(ch$series)) { s0 <- ch$series[[k]]; xs <- num(s0$x %||% ch$x); ys <- num(s0$values)
        p <- plotly::add_trace(p, x = xs, y = ys, type = "scatter", mode = if (isTRUE(s0$markers)) "lines+markers" else "lines", name = s0$name %||% paste("Series", k),
                               line = list(color = s0$color %||% cols[k], width = s0$width %||% 3, dash = s0$dash %||% "solid", shape = s0$shape %||% "linear"),
                               fill = s0$fill %||% "none", hovertemplate = paste0(s0$name %||% "", ": %{y}<extra>%{x}</extra>")) }
      shapes <- list(); ann <- list()
      for (v in ch$vlines) { shapes[[length(shapes) + 1]] <- list(type = "line", x0 = num(v$at), x1 = num(v$at), y0 = 0, y1 = 1, yref = "paper", line = list(color = "#7f8c8d", dash = "dot", width = 1.5))
        if (!is.null(v$text)) ann[[length(ann) + 1]] <- list(x = num(v$at), y = 1, yref = "paper", text = v$text, showarrow = FALSE, yanchor = "bottom", font = list(size = 11, color = "#555")) }
      for (v in ch$hlines) { shapes[[length(shapes) + 1]] <- list(type = "line", y0 = num(v$at), y1 = num(v$at), x0 = 0, x1 = 1, xref = "paper", line = list(color = "#7f8c8d", dash = "dot", width = 1.5))
        if (!is.null(v$text)) ann[[length(ann) + 1]] <- list(y = num(v$at), x = 1, xref = "paper", text = v$text, showarrow = FALSE, xanchor = "right", yanchor = "bottom", font = list(size = 11, color = "#555")) }
      if (length(ch$points)) { px <- vapply(ch$points, function(q) num(q$x), 0); py <- vapply(ch$points, function(q) num(q$y), 0)
        p <- plotly::add_trace(p, x = px, y = py, type = "scatter", mode = "markers", marker = list(size = 11, color = "#C0392B", line = list(color = "#fff", width = 2)),
                               name = "Key points", showlegend = FALSE, hoverinfo = "text", hovertext = vapply(ch$points, function(q) q$text %||% "", ""))
        for (q in ch$points) if (!is.null(q$text)) ann[[length(ann) + 1]] <- list(x = num(q$x), y = num(q$y), text = q$text, showarrow = TRUE, arrowhead = 0, ax = num(q$ax %||% 30), ay = num(q$ay %||% -30), font = list(size = 11.5, color = "#1a3a6a"), bgcolor = "rgba(255,255,255,0.85)") }
      p <- plotly::layout(p, shapes = shapes, annotations = ann)
      p <- ch_finish(p, ch, xaxis = list(title = list(text = ch$xlab %||% "", standoff = 6), zeroline = TRUE), yaxis = list(title = ch$ylab %||% "", zeroline = TRUE),
                     legend = length(ch$series) > 1, margin = list(l = 10, r = 20, t = 34, b = 40))
      plotly::layout(p, legend = list(orientation = "h", x = 0, y = -0.3, font = list(size = 12)))
    },
    bar = {
      lab <- chr(ch$labels); v <- num(ch$values); col <- pal_for(ch, length(v))
      txt <- if (!is.null(ch$text)) chr(ch$text) else val_text(v, pre, suf)
      if (isTRUE(ch$horizontal)) {
        p <- plotly::plot_ly(x = v, y = factor(lab, levels = rev(lab)), type = "bar", orientation = "h",
                             marker = list(color = col), text = txt, textposition = "auto", insidetextanchor = "end",
                             hovertext = paste0(lab, ": ", val_text(v, pre, suf)), hoverinfo = "text", height = h)
        ch_finish(p, ch, xaxis = list(title = ch$xlab %||% "", showticklabels = is.null(ch$text)), yaxis = list(title = ""), legend = FALSE)
      } else {
        p <- plotly::plot_ly(x = factor(lab, levels = lab), y = v, type = "bar", marker = list(color = col),
                             text = txt, textposition = "outside", cliponaxis = FALSE,
                             hovertext = paste0(lab, ": ", val_text(v, pre, suf)), hoverinfo = "text", height = h)
        ch_finish(p, ch, xaxis = list(title = ""), yaxis = list(title = ch$ylab %||% "", range = c(min(0, min(v) * 1.15), max(v) * 1.18)), legend = FALSE)
      }
    },
    grouped = {
      lab <- chr(ch$labels); hz <- isTRUE(ch$horizontal)
      p <- plotly::plot_ly(height = h)
      for (i in seq_along(ch$series)) {
        s <- ch$series[[i]]; v <- num(s$values); col <- s$color %||% DEFAULT_PAL[i]
        if (hz) p <- plotly::add_trace(p, x = v, y = factor(lab, levels = rev(lab)), type = "bar", orientation = "h", name = s$name,
                                       marker = list(color = col), text = val_text(v, pre, suf), textposition = "auto",
                                       hovertext = paste0(s$name, " | ", lab, ": ", val_text(v, pre, suf)), hoverinfo = "text")
        else p <- plotly::add_trace(p, x = factor(lab, levels = lab), y = v, type = "bar", name = s$name,
                                    marker = list(color = col), text = val_text(v, pre, suf), textposition = "outside", cliponaxis = FALSE,
                                    hovertext = paste0(s$name, " | ", lab, ": ", val_text(v, pre, suf)), hoverinfo = "text")
      }
      allv <- unlist(lapply(ch$series, function(s) num(s$values)))
      p <- plotly::layout(p, barmode = if (isTRUE(ch$stacked)) "stack" else "group")
      if (hz) ch_finish(p, ch, xaxis = list(title = ch$xlab %||% ""), yaxis = list(title = ""))
      else ch_finish(p, ch, xaxis = list(title = ""), yaxis = list(title = ch$ylab %||% "", range = c(min(0, min(allv) * 1.15), max(allv) * (if (isTRUE(ch$stacked)) 1.05 else 1.2))))
    },
    donut = {
      lab <- chr(ch$labels); v <- num(ch$values)
      p <- plotly::plot_ly(labels = lab, values = v, type = "pie", hole = 0.55, sort = FALSE,
                           marker = list(colors = pal_for(ch, length(v)), line = list(color = "#fff", width = 2)),
                           textinfo = "percent", hovertext = paste0(lab, ": ", val_text(v, pre, suf)), hoverinfo = "text", height = h)
      ch_finish(p, ch, margin = list(l = 10, r = 10, t = 10, b = 10))
    },
    waterfall = {
      lab <- chr(ch$labels); v <- num(ch$values); ms <- chr(ch$measure) %||% rep("relative", length(v))
      p <- plotly::plot_ly(x = factor(lab, levels = lab), y = v, measure = ms, type = "waterfall",
                           text = val_text(v, pre, suf), textposition = "outside", cliponaxis = FALSE,
                           connector = list(line = list(color = "#9aa5b1")),
                           increasing = list(marker = list(color = JBS$green)), decreasing = list(marker = list(color = JBS$red)),
                           totals = list(marker = list(color = JBS$navy)), hoverinfo = "x+text", height = h)
      ch_finish(p, ch, xaxis = list(title = ""), yaxis = list(title = ""), legend = FALSE)
    },
    diverging = {
      lab <- chr(ch$labels); v <- num(ch$values); col <- pal_for(ch, length(v))
      col <- if (is.null(ch$colors)) ifelse(v >= 0, JBS$green, JBS$red) else col
      txt <- if (!is.null(ch$text)) chr(ch$text) else val_text(v, pre, suf)
      xt <- ch$xticks
      p <- plotly::plot_ly(x = v, y = factor(lab, levels = rev(lab)), type = "bar", orientation = "h",
                           marker = list(color = col), text = txt, textposition = "none",
                           hovertext = paste0(lab, ": ", txt), hoverinfo = "text", height = h)
      p <- plotly::add_annotations(p, x = v, y = factor(lab, levels = rev(lab)), text = txt, showarrow = FALSE,
                                   xanchor = ifelse(v >= 0, "left", "right"), xshift = ifelse(v >= 0, 6, -6),
                                   font = list(size = 11.5, color = "#334"))
      rng <- range(c(v, 0)); span <- diff(rng); rng <- rng + c(-1, 1) * span * 0.9
      ch_finish(p, ch, xaxis = list(title = "", range = rng, zeroline = TRUE, zerolinewidth = 2,
                                    tickvals = if (!is.null(xt)) num(xt$vals) else NULL, ticktext = if (!is.null(xt)) chr(xt$text) else NULL,
                                    tickangle = 0, tickfont = list(size = 11)),
                yaxis = list(title = ""), legend = FALSE)
    },
    gantt = {
      it <- ch$items; lab <- vapply(it, function(x) x$label, ""); st <- vapply(it, function(x) num(x$start), 0)
      en <- vapply(it, function(x) num(x$end), 0); gr <- vapply(it, function(x) x$group %||% "", "")
      tx <- vapply(it, function(x) x$text %||% "", "")
      ug <- unique(gr); gcol <- setNames(rep_len(DEFAULT_PAL, length(ug)), ug)
      p <- plotly::plot_ly(height = h)
      for (g in ug) {
        k <- which(gr == g)
        p <- plotly::add_trace(p, x = pmax(en[k] - st[k], 0.15), base = st[k], y = factor(lab[k], levels = rev(lab)), type = "bar",
                               orientation = "h", name = g, marker = list(color = gcol[[g]]), text = tx[k], textposition = "inside",
                               insidetextanchor = "middle", textfont = list(color = "#fff"),
                               hovertext = paste0(lab[k], ": ", st[k], " to ", en[k], if (any(nzchar(tx[k]))) paste0(" (", tx[k], ")") else ""),
                               hoverinfo = "text")
      }
      ch_finish(p, ch, xaxis = list(title = ch$xlab %||% "", dtick = if (max(en) - min(st) <= 20) 1 else NULL),
                yaxis = list(title = "", categoryorder = "array", categoryarray = rev(lab)), legend = length(ug) > 1)
    },
    milestones = {
      it <- ch$items; yr <- vapply(it, function(x) num(x$year), 0)
      when <- vapply(it, function(x) as.character(x$when %||% x$year), "")
      lab <- vapply(it, function(x) x$label, "")
      rg <- range(yr); pad <- max(1.5, diff(rg) * 0.14)
      side <- rep(c(1, -1), length.out = length(yr))
      p <- plotly::plot_ly(height = h)
      p <- plotly::add_trace(p, x = c(rg[1] - pad, rg[2] + pad), y = c(0, 0), type = "scatter", mode = "lines",
                             line = list(color = "#9aa5b1", width = 3), hoverinfo = "none", showlegend = FALSE)
      p <- plotly::add_trace(p, x = yr, y = rep(0, length(yr)), type = "scatter", mode = "markers",
                             marker = list(size = 15, color = JBS$gold, line = list(color = JBS$navy, width = 2)),
                             hovertext = paste0(when, ": ", lab), hoverinfo = "text", showlegend = FALSE)
      p <- plotly::add_annotations(p, x = yr, y = side * 0.55, text = paste0("<b>", when, "</b><br>", wrap_txt(lab, 24)),
                                   showarrow = TRUE, ax = 0, ay = 0, axref = "pixel", arrowcolor = "#9aa5b1",
                                   font = list(size = 11.5), align = "center", bgcolor = "rgba(255,255,255,.92)",
                                   bordercolor = "#d5dbe3", borderpad = 4, yanchor = ifelse(side > 0, "bottom", "top"))
      p <- plotly::layout(p, shapes = lapply(seq_along(yr), function(i) list(type = "line", x0 = yr[i], x1 = yr[i], y0 = 0, y1 = side[i] * 0.5,
                                                                          line = list(color = "#9aa5b1", width = 1.5))))
      ch_finish(p, ch, xaxis = list(title = "", range = c(rg[1] - pad, rg[2] + pad), showgrid = FALSE, zeroline = FALSE),
                yaxis = list(range = c(-1.25, 1.25), visible = FALSE, showgrid = FALSE, zeroline = FALSE), legend = FALSE,
                margin = list(l = 20, r = 20, t = 10, b = 30))
    },
    range = {
      lab <- chr(ch$labels); lo <- num(ch$low); hi <- num(ch$high); yl <- factor(lab, levels = rev(lab))
      p <- plotly::plot_ly(height = h)
      p <- plotly::add_trace(p, x = hi - lo, base = lo, y = yl, type = "bar", orientation = "h", marker = list(color = JBS$blue),
                             text = paste0(val_text(lo, pre, suf), " to ", val_text(hi, pre, suf)), textposition = "outside",
                             cliponaxis = FALSE, hoverinfo = "y+text", showlegend = FALSE, width = 0.45)
      ch_finish(p, ch, xaxis = list(title = ch$xlab %||% "", range = c(0, max(hi) * 1.3)), yaxis = list(title = ""), legend = FALSE)
    },
    NULL)
}

# ---- HTML visual blocks ------------------------------------------------------------------------------------
tag_class <- function(tag) paste("ins-tag", paste0("tag-", slug(tag)))

html_block <- function(ch) {
  switch(ch$type,
    cards = {
      tags$div(class = paste0("ins-cards cols-", ch$cols %||% 3),
        lapply(ch$items, function(it) tags$div(class = "ins-card",
          if (!is.null(it$tag)) tags$span(class = tag_class(it$tag), it$tag),
          tags$h5(it$title %||% ""),
          if (!is.null(it$text) && nzchar(it$text)) tags$p(it$text),
          if (!is.null(it$items)) tags$ul(lapply(unlist(it$items), tags$li)))))
    },
    steps = tags$ol(class = "ins-steps", lapply(seq_along(ch$items), function(i) {
      it <- ch$items[[i]]
      tags$li(tags$span(class = "step-n", i), tags$div(tags$b(it$title), tags$p(it$text %||% "")))
    })),
    versus = tags$div(class = "ins-versus",
      tags$div(class = "vs-left", tags$h5(ch$left$title), tags$ul(lapply(unlist(ch$left$items), tags$li))),
      tags$div(class = "vs-mid", tags$span(ch$mid %||% "vs")),
      tags$div(class = "vs-right", tags$h5(ch$right$title), tags$ul(lapply(unlist(ch$right$items), tags$li)))),
    table = tags$table(class = "algo-table",
      tags$thead(tags$tr(lapply(unlist(ch$columns), tags$th))),
      tags$tbody(lapply(ch$rows, function(r) tags$tr(lapply(unlist(r), tags$td))))),
    tags$p("Unknown block type"))
}

chart_box <- function(wid, k, ch) {
  wide <- ch$type %in% WIDE_TYPES || isTRUE(ch$wide) || (ch$type == "cards" && (ch$cols %||% 3) >= 3)
  body <- if (ch$type %in% PLOTLY_TYPES) plotly::plotlyOutput(paste0("ich_", wid, "_", k), height = paste0(ch_height(ch), "px"))
          else html_block(ch)
  tags$div(class = if (wide) "chart-box chart-wide" else "chart-box",
    tags$div(class = "cb-head", ch$title),
    body,
    if (!is.null(ch$takeaway)) tags$div(class = "takeaway", tags$b("What it shows: "), ch$takeaway),
    if (!is.null(ch$source)) tags$div(class = "cb-source", ch$source))
}

charts_view <- function(wid, ins) {
  if (is.null(ins) || !length(ins$charts)) return(tags$p(class = "muted", "No charts for this work yet."))
  tags$div(class = "chart-grid", lapply(seq_along(ins$charts), function(k) chart_box(wid, k, ins$charts[[k]])))
}

# server side: one renderPlotly per plotly chart of a work
register_charts <- function(output, wid, ins) {
  if (is.null(ins)) return(invisible())
  for (k in seq_along(ins$charts)) local({
    kk <- k; ch <- ins$charts[[kk]]
    if (ch$type %in% PLOTLY_TYPES) output[[paste0("ich_", wid, "_", kk)]] <- plotly::renderPlotly(build_chart(ch))
  })
}

# ---- profile, headline, facts -------------------------------------------------------------------------------
headline_view <- function(ins, colour = JBS$gold) {
  if (is.null(ins$headline)) return(NULL)
  tags$div(class = "kpi-row", lapply(ins$headline, function(h)
    tags$div(class = "stat-card", style = paste0("border-top-color:", colour),
             tags$div(class = "kpi", h$value), tags$div(class = "kpi-label", h$label))))
}

profile_view <- function(ins) {
  if (is.null(ins$profile)) return(NULL)
  icons <- c(Who = "user", `For whom` = "bullseye", What = "file-alt", When = "calendar", Where = "map-marker-alt", Why = "question-circle", How = "tools")
  tags$div(class = "profile-grid", lapply(ins$profile, function(p)
    tags$div(class = "profile-card", tags$div(class = "pc-q", icon(icons[[p$q]] %||% "circle"), " ", p$q), tags$div(class = "pc-a", p$a))))
}

page_ref <- function(page, basis) if (identical(basis, "deck")) paste0("slide ", page) else paste0("p. ", page)

facts_view <- function(ins) {
  if (is.null(ins$facts)) return(NULL)
  basis <- ins$page_basis %||% "bound"
  tags$table(class = "facts-table",
    tags$thead(tags$tr(tags$th("What the text states"), tags$th("Figure"), tags$th("Where"))),
    tags$tbody(lapply(ins$facts, function(f) tags$tr(tags$td(f$what), tags$td(class = "fv", f$value), tags$td(class = "fp", page_ref(f$page, basis))))),
    tags$caption(if (basis == "deck") "Slide numbers refer to the original deck." else "Page numbers refer to the numbered Works and Essays compendium (letter edition, v2)."))
}

# ---- analytics helpers ---------------------------------------------------------------------------------------
THEME_ORDER <- c("AI & digital", "Finance & investment", "Strategy & competition", "Risk & regulation", "Sustainability & climate",
                 "Operations & data", "Leadership & teams", "Governance & ethics", "Health & social impact", "Real estate")

works_frame <- function() {
  cs <- all_courses()
  do.call(rbind, lapply(names(WORKS), function(id) {
    w <- WORKS[[id]]; c0 <- cs[[w$course]]; ins <- INS[[id]]
    data.frame(id = id, short = w$short, title = w$title, kind = w$kind, course = w$course, code = c0$code,
               course_title = c0$title, term = c0$term_label, term_id = c0$term, type = c0$type,
               audience = ins$audience %||% "", themes = paste(unlist(ins$themes), collapse = "; "),
               words = w$words %||% NA, stringsAsFactors = FALSE)
  }))
}

plot_theme_map <- function() {
  df <- works_frame()
  pts <- do.call(rbind, lapply(seq_len(nrow(df)), function(i) {
    th <- strsplit(df$themes[i], "; ")[[1]]; if (!length(th)) return(NULL)
    data.frame(work = paste0(df$code[i], " \u00b7 ", df$short[i]), theme = th, term = df$term[i], term_id = df$term_id[i], stringsAsFactors = FALSE)
  }))
  lvl <- unique(paste0(df$code, " \u00b7 ", df$short))
  p <- plotly::plot_ly(height = 760)
  for (t in unique(df$term_id)) {
    k <- pts$term_id == t
    p <- plotly::add_trace(p, data = pts[k, ], x = ~factor(theme, levels = THEME_ORDER), y = ~factor(work, levels = lvl), type = "scatter",
                           mode = "markers", name = pts$term[k][1], marker = list(size = 16, color = TERM_COL[[t]], symbol = "square",
                           line = list(color = "#fff", width = 1)), hovertext = ~paste0(work, " | ", theme), hoverinfo = "text")
  }
  ch_finish(p, list(), xaxis = list(title = "", side = "top", tickangle = -30), yaxis = list(title = "", autorange = "reversed"),
            margin = list(l = 10, r = 10, t = 110, b = 40))
}

plot_theme_counts <- function() {
  df <- works_frame()
  th <- unlist(strsplit(df$themes, "; ")); n <- table(factor(th, levels = THEME_ORDER))
  p <- plotly::plot_ly(x = as.numeric(n), y = factor(names(n), levels = rev(THEME_ORDER)), type = "bar", orientation = "h",
                       marker = list(color = JBS$navy), text = as.numeric(n), textposition = "auto", hoverinfo = "y+x", height = 380)
  ch_finish(p, list(), xaxis = list(title = "Works touching the theme"), yaxis = list(title = ""), legend = FALSE)
}

plot_term_themes <- function() {
  df <- works_frame()
  rows <- do.call(rbind, lapply(seq_len(nrow(df)), function(i) data.frame(term = df$term[i], term_id = df$term_id[i], theme = strsplit(df$themes[i], "; ")[[1]])))
  p <- plotly::plot_ly(height = 380)
  for (t in unique(df$term_id)) {
    k <- rows$term_id == t; n <- table(factor(rows$theme[k], levels = THEME_ORDER))
    p <- plotly::add_trace(p, x = as.numeric(n), y = factor(names(n), levels = rev(THEME_ORDER)), type = "bar", orientation = "h",
                           name = rows$term[k][1], marker = list(color = TERM_COL[[t]]))
  }
  ch_finish(plotly::layout(p, barmode = "stack"), list(), xaxis = list(title = "Works"), yaxis = list(title = ""))
}

plot_audience <- function() {
  df <- works_frame(); n <- sort(table(df$audience), decreasing = TRUE)
  p <- plotly::plot_ly(labels = names(n), values = as.numeric(n), type = "pie", hole = 0.55, sort = FALSE,
                       marker = list(colors = DEFAULT_PAL, line = list(color = "#fff", width = 2)), textinfo = "value", height = 380)
  ch_finish(p, list(), margin = list(l = 10, r = 10, t = 10, b = 10))
}

plot_words_by_course <- function() {
  df <- works_frame(); df <- df[!is.na(df$words), ]
  df$lab <- paste0(df$code, " \u00b7 ", df$short)
  p <- plotly::plot_ly(x = df$words, y = factor(df$lab, levels = rev(df$lab)), type = "bar", orientation = "h",
                       marker = list(color = unname(TERM_COL[df$term_id])), text = fmt_words(df$words), textposition = "auto",
                       hoverinfo = "y+x", height = max(320, 40 + 30 * nrow(df)))
  ch_finish(p, list(), xaxis = list(title = "Words submitted"), yaxis = list(title = ""), legend = FALSE)
}
fmt_words <- function(x) formatC(x, format = "d", big.mark = ",")

all_facts_table <- function() {
  cs <- all_courses()
  do.call(rbind, lapply(names(WORKS), function(id) {
    ins <- INS[[id]]; if (is.null(ins$facts)) return(NULL); w <- WORKS[[id]]; c0 <- cs[[w$course]]
    basis <- ins$page_basis %||% "bound"
    data.frame(Term = c0$term_label, Course = c0$code, Work = w$short,
               What = vapply(ins$facts, function(f) f$what, ""), Figure = vapply(ins$facts, function(f) as.character(f$value), ""),
               Where = vapply(ins$facts, function(f) page_ref(f$page, basis), ""), stringsAsFactors = FALSE)
  }))
}
