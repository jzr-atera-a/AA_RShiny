# R/charts.R - chart engine (plotly) and visual blocks (cards, steps, versus, tables).
# Every chart shows what the text actually says (figures, positions, sequences), never word counts.
#
# Plotly types: bar, grouped, donut, waterfall, diverging, gantt, milestones, range
# HTML types:   cards, steps, versus, table
# All plotly calls are namespaced (plotly::) and no %>% is used.

PLOTLY_TYPES <- c("bar", "grouped", "donut", "waterfall", "diverging", "gantt", "milestones", "range", "line", "treemap", "heatmap", "sankey")
WIDE_TYPES   <- c("gantt", "milestones", "table", "versus", "steps")
DEFAULT_PAL  <- c("#3E93EF", "#0F4C81", "#8CC0F6", "#64748B", "#2F7FD6", "#A9B4C4", "#5BA6F2", "#2A6CB0")

num <- function(x) { if (is.list(x)) x <- lapply(x, function(v) if (is.null(v)) NA else v); suppressWarnings(as.numeric(unlist(x))) }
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
         donut = 320, waterfall = 340, treemap = 520, sankey = 560, heatmap = max(280, 90 + 30 * length(ch$y)), diverging = max(260, 70 + 40 * n),
         gantt = max(240, 80 + 40 * length(ch$items)), milestones = 300, range = max(240, 80 + 48 * n), line = 400, 320)
}

ch_finish <- function(p, ch, xaxis = list(), yaxis = list(), legend = TRUE, margin = list(l = 10, r = 20, t = 10, b = 40)) {
  p <- plotly::layout(p,
    paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)",
    font = list(family = "Inter, Segoe UI, Arial", size = 12.5, color = "#155A96"),
    margin = margin, showlegend = legend,
    legend = list(orientation = "h", x = 0, y = -0.18, font = list(size = 12)),
    xaxis = modifyList(list(gridcolor = "#e6eaf0", zerolinecolor = "#c8d0da", automargin = TRUE), xaxis),
    yaxis = modifyList(list(gridcolor = "#e6eaf0", zerolinecolor = "#c8d0da", automargin = TRUE), yaxis),
    hoverlabel = list(font = list(family = "Inter, Arial")))
  plotly::config(p, displayModeBar = FALSE, responsive = TRUE)
}

build_chart <- function(ch) {
  pre <- ch$prefix %||% ""; suf <- ch$suffix %||% ""
  h <- ch_height(ch)
  switch(ch$type,
    # treemap: labels, parents (group names, created automatically), values
    treemap = {
      lab <- chr(ch$labels); par <- chr(ch$parents); val <- num(ch$values); grp <- unique(par)
      ids <- c(grp, paste0(par, " / ", seq_along(lab), ". ", lab)); labels <- c(grp, lab); parents <- c(rep("", length(grp)), par)
      values <- c(vapply(grp, function(g) sum(val[par == g]), 0), val)
      cols <- rep_len(c("#3E93EF", "#0F4C81", "#8CC0F6", "#8E99AB", "#0F4C81", "#A9B4C4", "#CFE0F7", "#2A6CB0"), length(grp))
      plotly::plot_ly(type = "treemap", ids = ids, labels = labels, parents = parents, values = values, branchvalues = "total", height = h,
                      marker = list(colors = c(cols, cols[match(par, grp)]), line = list(color = "#FFFFFF", width = 1.5)),
                      textinfo = "label+value", hovertemplate = "<b>%{label}</b><br>%{value:,} palabras<extra></extra>", pathbar = list(visible = TRUE)) |>
        plotly::layout(margin = list(l = 4, r = 4, t = 28, b = 4), font = list(family = "Inter, sans-serif", size = 12))
    },
    # heatmap: x (columns), y (rows), z (rows x columns)
    heatmap = {
      z <- do.call(rbind, lapply(ch$z, num)); y <- chr(ch$y); x <- chr(ch$x)
      plotly::plot_ly(x = x, y = y, z = z, type = "heatmap", height = h, colorscale = list(c(0, "#F1F3F6"), c(0.25, "#CFE0F7"), c(0.6, "#8CC0F6"), c(1, "#0D4373")),
                      text = z, texttemplate = "%{text}", hovertemplate = "<b>%{y}</b><br>%{x}: %{z} documento(s)<extra></extra>", xgap = 3, ygap = 3,
                      colorbar = list(title = list(text = "docs"), thickness = 12)) |>
        plotly::layout(margin = list(l = 10, r = 10, t = 20, b = 40), yaxis = list(autorange = "reversed", automargin = TRUE, tickfont = list(size = 11)),
                       xaxis = list(side = "top"), font = list(family = "Inter, sans-serif", size = 12))
    },
    # sankey: nodes (labels, colors), links (source, target, value) with 0-based indices
    sankey = {
      plotly::plot_ly(type = "sankey", orientation = "h", height = h, valueformat = ",d",
                      node = list(label = chr(ch$nodes), color = chr(ch$node_colors), pad = 12, thickness = 16, line = list(color = "#FFFFFF", width = 0.5)),
                      link = list(source = num(ch$source), target = num(ch$target), value = num(ch$value), color = chr(ch$link_colors) %||% "rgba(62,147,239,0.18)")) |>
        plotly::layout(margin = list(l = 6, r = 6, t = 10, b = 10), font = list(family = "Inter, sans-serif", size = 11))
    },
    # line: curves and series on a numeric x axis, e.g. supply and demand, NPV profiles, yield curves.
    #   x: [..] shared by all series (or per-series x), series: [{name, values, color, dash, fill}],
    #   points: [{x, y, text}] marked and labelled, vlines / hlines: [{at, text}], xlab / ylab
    line = {
      p <- plotly::plot_ly(height = h)
      cols <- pal_for(ch, length(ch$series))
      for (k in seq_along(ch$series)) { s0 <- ch$series[[k]]; xs <- num(s0$x %||% ch$x); ys <- num(s0$values)
        md0 <- s0$mode %||% (if (isTRUE(s0$markers)) "lines+markers" else "lines")
        p <- plotly::add_trace(p, x = xs, y = ys, type = "scatter", mode = md0, name = s0$name %||% paste("Serie", k), showlegend = !identical(s0$showlegend, FALSE),
                               marker = if (grepl("markers", md0)) list(size = s0$size %||% 7, symbol = s0$symbol %||% "circle", color = s0$color %||% cols[k]) else NULL,
                               line = if (grepl("lines", md0)) list(color = s0$color %||% cols[k], width = s0$width %||% 3, dash = s0$dash %||% "solid", shape = s0$shape %||% "linear") else NULL,
                               fill = s0$fill %||% "none", hovertemplate = paste0(s0$name %||% "", ": %{y}<extra>%{x}</extra>")) }
      shapes <- list(); ann <- list()
      for (v in ch$vlines) { shapes[[length(shapes) + 1]] <- list(type = "line", x0 = num(v$at), x1 = num(v$at), y0 = 0, y1 = 1, yref = "paper", line = list(color = "#7f8c8d", dash = "dot", width = 1.5))
        if (!is.null(v$text)) ann[[length(ann) + 1]] <- list(x = num(v$at), y = 1, yref = "paper", text = v$text, showarrow = FALSE, yanchor = "bottom", font = list(size = 11, color = "#555")) }
      for (v in ch$hlines) { shapes[[length(shapes) + 1]] <- list(type = "line", y0 = num(v$at), y1 = num(v$at), x0 = 0, x1 = 1, xref = "paper", line = list(color = "#7f8c8d", dash = "dot", width = 1.5))
        if (!is.null(v$text)) ann[[length(ann) + 1]] <- list(y = num(v$at), x = 1, xref = "paper", text = v$text, showarrow = FALSE, xanchor = "right", yanchor = "bottom", font = list(size = 11, color = "#555")) }
      if (length(ch$points)) { px <- vapply(ch$points, function(q) num(q$x), 0); py <- vapply(ch$points, function(q) num(q$y), 0)
        p <- plotly::add_trace(p, x = px, y = py, type = "scatter", mode = "markers", marker = list(size = 11, color = "#2F7FD6", line = list(color = "#fff", width = 2)),
                               name = "Puntos clave", showlegend = FALSE, hoverinfo = "text", hovertext = vapply(ch$points, function(q) q$text %||% "", ""))
        for (q in ch$points) if (!is.null(q$text)) ann[[length(ann) + 1]] <- list(x = num(q$x), y = num(q$y), text = q$text, showarrow = TRUE, arrowhead = 0, ax = num(q$ax %||% 30), ay = num(q$ay %||% -30), font = list(size = 11.5, color = "#0F4C81"), bgcolor = "rgba(255,255,255,0.85)") }
      p <- plotly::layout(p, shapes = shapes, annotations = ann)
      p <- ch_finish(p, ch, xaxis = c(list(title = list(text = ch$xlab %||% "", standoff = 6), zeroline = TRUE), if (isTRUE(ch$xlog)) list(type = "log"), if (!is.null(ch$xrange)) list(range = num(ch$xrange))),
                     yaxis = c(list(title = ch$ylab %||% "", zeroline = TRUE), if (isTRUE(ch$ylog)) list(type = "log"), if (!is.null(ch$yrange)) list(range = num(ch$yrange)), if (isTRUE(ch$equal)) list(scaleanchor = "x", scaleratio = 1)),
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
    tags$p("Tipo de bloque desconocido"))
}

chart_box <- function(wid, k, ch) {
  wide <- ch$type %in% WIDE_TYPES || isTRUE(ch$wide) || (ch$type == "cards" && (ch$cols %||% 3) >= 3)
  body <- if (ch$type %in% PLOTLY_TYPES) plotly::plotlyOutput(paste0("ich_", wid, "_", k), height = paste0(ch_height(ch), "px"))
          else html_block(ch)
  tags$div(class = if (wide) "chart-box chart-wide" else "chart-box",
    tags$div(class = "cb-head", ch$title),
    body,
    if (!is.null(ch$takeaway)) tags$div(class = "takeaway", tags$b("Qu\u00e9 muestra: "), ch$takeaway),
    if (is.character(ch$source)) tags$div(class = "cb-source", ch$source))
}

charts_view <- function(wid, ins) {
  if (is.null(ins) || !length(ins$charts)) return(tags$p(class = "muted", "Todav\u00eda no hay gr\u00e1ficas."))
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

