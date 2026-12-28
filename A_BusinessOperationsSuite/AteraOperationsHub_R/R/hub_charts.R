# ============================================================================================================
# Atera Hub chart layer (WP2). One SVG chart engine on the Hub tokens, replacing default Plotly for the
# strategy timing charts and the Six Sigma statistical charts. Every chart has: title, axis titles with units,
# legend, Hub colours, value or point labels, phase bands and callouts from the reply, and a "Computed by the
# app" panel (crossovers, changes, conversion rates, control limits, Cp/Cpk, regression, normal fit).
# Claude supplies data and notes only; every statistic is computed here.
# Pure functions: they take the components data frame and return an HTML string.
# ============================================================================================================
hc_num <- function(x) suppressWarnings(as.numeric(x))
hc_real <- function(x) { x <- as.character(x %||% ""); length(x) > 0 && !is.na(x[1]) && nzchar(trimws(x[1])) && !toupper(trimws(x[1])) %in% c("N/A", "NA", "NONE") }
hc_fmt <- function(v, d = NULL) {
  if (length(v) != 1) return(vapply(v, hc_fmt, "", d = d))
  if (is.na(v)) return("\u2013"); a <- abs(v)
  if (is.null(d)) d <- if (a >= 1000) 0 else if (a >= 100) 0 else if (a >= 10) 1 else if (a >= 1) 2 else 3
  s <- formatC(round(v, d), format = "f", digits = d, big.mark = if (a >= 10000) "," else ""); if (grepl("\\.", s)) s <- sub("\\.?0+$", "", s); s
}
hc_ticks <- function(lo, hi, n = 6) {
  if (!is.finite(lo) || !is.finite(hi)) return(c(0, 1)); if (hi == lo) { lo <- lo - 1; hi <- hi + 1 }
  raw <- (hi - lo) / n; mag <- 10^floor(log10(raw)); step <- mag * c(1, 2, 2.5, 5, 10)[which(raw / mag <= c(1, 2, 2.5, 5, 10))[1]]
  seq(floor(lo / step) * step, ceiling(hi / step) * step, by = step)
}
hc_wrap <- function(t, n = 22, max_lines = 3) {
  t <- trimws(as.character(t %||% "")); if (!nzchar(t)) return(character(0))
  w <- strsplit(t, "\\s+")[[1]]; out <- character(0); cur <- ""
  for (x in w) { if (nchar(cur) + nchar(x) + 1 > n && nzchar(cur)) { out <- c(out, cur); cur <- x } else cur <- trimws(paste(cur, x)) }
  out <- c(out, cur); if (length(out) > max_lines) { if (exists("hub_cut_note")) hub_cut_note(t, n * max_lines); out <- out[seq_len(max_lines)]; out[max_lines] <- paste0(sub("\\s*\\S*$", "", out[max_lines]), "\u2026") }; out
}
hc_text <- function(x, y, t, size = 11, fill = HUB_INK, anchor = "start", weight = "normal", lh = NULL, style = "") {
  if (length(x) > 1 || length(y) > 1) { n <- max(length(x), length(y)); x <- rep_len(x, n); y <- rep_len(y, n); t <- rep_len(as.character(t), n)
    return(paste(vapply(seq_len(n), function(i) hc_text(x[i], y[i], t[i], size, fill, anchor, weight, lh, style), ""), collapse = "")) }
  lines <- if (length(t) > 1) t else as.character(t); lh <- lh %||% (size * 1.25)
  paste0(sprintf('<text x="%.1f" y="%.1f" font-size="%g" fill="%s" text-anchor="%s" font-weight="%s"%s>', x, y, size, fill, anchor, weight, if (nzchar(style)) paste0(' style="', style, '"') else ""),
         paste(sprintf('<tspan x="%.1f" dy="%.1f">%s</tspan>', x, c(0, rep(lh, length(lines) - 1)), hub_esc(lines)), collapse = ""), '</text>')
}
hc_col <- function(h, i) { h <- as.character(h %||% ""); if (hc_real(h) && h %in% names(HUB_HINT)) HUB_HINT[[h]] else HUB_PAL[(i - 1) %% length(HUB_PAL) + 1] }
hc_title <- function(df) { t <- df[df$component_type == "title", , drop = FALSE]; if (nrow(t) && hc_real(t$label_text[1])) t$label_text[1] else as.character(df$title[1] %||% df$diagram_name[1] %||% "") }
hc_axis_name <- function(df, ax, default) {
  a <- df[df$component_type %in% c("axis", "axis_label") & tolower(as.character(df$value_axis)) == ax, , drop = FALSE]
  if (nrow(a) && hc_real(a$metric_name[1])) a$metric_name[1] else if (nrow(a) && hc_real(a$label_text[1])) a$label_text[1] else default
}
hc_card <- function(title, svg, legend = "", stats = character(0), notes = character(0), formula = character(0)) {
  st <- if (length(stats)) paste0('<div style="flex:1;min-width:280px;"><div style="font-weight:700;color:', HUB_INK, ';font-size:12.5px;margin-bottom:4px;">Computed by the app</div>',
                                 paste(sprintf('<div style="font-size:12px;color:%s;margin:2px 0;">%s</div>', HUB_INK, stats), collapse = ""), '</div>') else ""
  nt <- if (length(notes)) paste0('<div style="flex:1;min-width:280px;"><div style="font-weight:700;color:', HUB_INK, ';font-size:12.5px;margin-bottom:4px;">Reading the chart</div>',
                                 paste(sprintf('<div style="font-size:12px;color:%s;margin:2px 0;">%s</div>', HUB_MUTED, notes), collapse = ""), '</div>') else ""
  if (!isTRUE(getOption("hub.latex", FALSE))) formula <- character(0)
  fm <- if (length(formula)) paste0('<div class="hub-formulas" style="font-size:12px;color:', HUB_INK, ';margin-top:6px;">', paste(formula, collapse = " &nbsp;&middot;&nbsp; "), '</div>') else ""
  paste0('<div class="hub-chart" style="background:#fff;border:1px solid ', HUB_LINE, ';border-left:5px solid ', HUB_HINT[["accent_teal"]], ';border-radius:12px;padding:16px 18px;font-family:', HUB_FONT, ';" data-anim-type="hub_chart">',   # 1.4.37: every Hub chart animates (axes, bars grow, lines draw)
         '<div style="font-size:20px;font-weight:700;color:', HUB_INK, ';margin-bottom:6px;">', hub_esc(title), '</div>', legend, svg,
         if (nzchar(st) || nzchar(nt)) paste0('<div style="display:flex;gap:18px;flex-wrap:wrap;margin-top:10px;padding:10px 12px;background:', HUB_PANEL, ';border-radius:8px;">', st, nt, '</div>') else "", fm, '</div>')
}
hc_legend <- function(names, cols, dashed = rep(FALSE, length(names))) {
  if (!length(names)) return("")
  paste0('<div style="display:flex;flex-wrap:wrap;gap:16px;margin:2px 0 6px;font-size:12px;color:', HUB_INK, ';">',
         paste(sprintf('<span style="display:inline-flex;align-items:center;gap:6px;"><svg width="22" height="10"><line x1="1" y1="5" x2="21" y2="5" stroke="%s" stroke-width="3"%s/></svg>%s</span>',
                       cols, ifelse(dashed, ' stroke-dasharray="4 3"', ""), hub_esc(names)), collapse = ""), '</div>')
}
# Plot frame: returns a list with sx, sy (data -> px), and the svg of grid + axes.
hc_frame <- function(xr, yr, W = 1060, H = 430, m = c(t = 36, r = 30, b = 64, l = 74), xlab = "", ylab = "", xticks = NULL, yticks = NULL,
                     xcat = NULL, y2 = NULL, y2lab = "") {
  yt <- yticks %||% hc_ticks(yr[1], yr[2]); yr <- range(c(yr, yt))
  if (is.null(xcat)) { xt <- xticks %||% hc_ticks(xr[1], xr[2]); xr <- range(c(xr, xt)) } else xt <- NULL
  if (!is.null(y2)) m[["r"]] <- max(m[["r"]], 70)
  pw <- W - m[["l"]] - m[["r"]]; ph <- H - m[["t"]] - m[["b"]]
  sx <- if (is.null(xcat)) function(v) m[["l"]] + (v - xr[1]) / (xr[2] - xr[1]) * pw else function(i) m[["l"]] + (i - 0.5) / length(xcat) * pw
  sy <- function(v) m[["t"]] + ph - (v - yr[1]) / (yr[2] - yr[1]) * ph
  g <- character(0)
  for (v in yt) g <- c(g, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1"/>', m[["l"]], sy(v), m[["l"]] + pw, sy(v), HUB_LINE),
                       hc_text(m[["l"]] - 8, sy(v) + 4, hc_fmt(v), 11, HUB_MUTED, "end"))
  if (is.null(xcat)) for (v in xt) g <- c(g, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1" stroke-dasharray="2 4"/>', sx(v), m[["t"]], sx(v), m[["t"]] + ph, HUB_LINE),
                                         hc_text(sx(v), m[["t"]] + ph + 18, hc_fmt(v), 11, HUB_MUTED, "middle"))
  else for (i in seq_along(xcat)) g <- c(g, hc_text(sx(i), m[["t"]] + ph + 18, hc_wrap(xcat[i], max(8, floor(pw / length(xcat) / 7)), 2), 11, HUB_INK, "middle"))
  g <- c(g, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1.5"/>', m[["l"]], m[["t"]] + ph, m[["l"]] + pw, m[["t"]] + ph, HUB_MUTED),
         sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1.5"/>', m[["l"]], m[["t"]], m[["l"]], m[["t"]] + ph, HUB_MUTED),
         hc_text(m[["l"]] + pw / 2, H - 12, xlab, 12.5, HUB_INK, "middle", "700"),
         sprintf('<text transform="translate(18,%.1f) rotate(-90)" font-size="12.5" font-weight="700" fill="%s" text-anchor="middle">%s</text>', m[["t"]] + ph / 2, HUB_INK, hub_esc(ylab)))
  if (!is.null(y2)) {
    sy2 <- function(v) m[["t"]] + ph - (v - y2[1]) / (y2[2] - y2[1]) * ph
    for (v in hc_ticks(y2[1], y2[2], 5)) if (v >= y2[1] && v <= y2[2]) g <- c(g, hc_text(m[["l"]] + pw + 8, sy2(v) + 4, paste0(hc_fmt(v), "%"), 11, HUB_MUTED, "start"))
    g <- c(g, sprintf('<text transform="translate(%.1f,%.1f) rotate(90)" font-size="12.5" font-weight="700" fill="%s" text-anchor="middle">%s</text>', W - 8, m[["t"]] + ph / 2, HUB_INK, hub_esc(y2lab)))
  } else sy2 <- NULL
  list(sx = sx, sy = sy, sy2 = sy2, W = W, H = H, m = m, pw = pw, ph = ph, xr = xr, yr = yr, grid = paste(g, collapse = ""))
}
hc_svg <- function(f, body) sprintf('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="100%%" style="display:block;margin:0 auto;max-width:%dpx;font-family:%s" role="img">%s%s</svg>',
                                    f$W, f$H, f$W, HUB_FONT, f$grid, paste(body, collapse = ""))
# Label placement: keep callouts from overlapping by nudging them vertically.
hc_place <- function(xs, ys, h = 30, w = 150) {
  o <- order(xs); out <- ys
  for (k in seq_along(o)) { i <- o[k]
    for (j in o[seq_len(k - 1)]) if (abs(xs[j] - xs[i]) < w && abs(out[j] - out[i]) < h) out[i] <- out[j] - h }
  out
}
hc_cross <- function(x, y1, y2) {   # first crossing of two series sampled at the same x
  d <- y1 - y2; sg <- sign(d); k <- which(sg[-length(sg)] * sg[-1] < 0)[1]; if (is.na(k)) return(NULL)
  t <- d[k] / (d[k] - d[k + 1]); list(x = x[k] + t * (x[k + 1] - x[k]), y = y1[k] + t * (y1[k + 1] - y1[k]))
}

# ---------- 1. Line charts: value curve, lifecycle, disruptive innovation, Kano, active waiting -------------------
hub_chart_lines <- function(df, type = "line_chart") {
  ttl <- hc_title(df); pts <- df[df$component_type == "data_point", , drop = FALSE]
  if (!nrow(pts)) return(NULL)
  pts$series_name[!vapply(pts$series_name, hc_real, TRUE)] <- "Series"
  ser <- unique(pts$series_name); S <- list(); cols <- character(0)
  for (i in seq_along(ser)) {
    p <- pts[pts$series_name == ser[i], , drop = FALSE]; ax <- tolower(as.character(p$value_axis))
    if (any(ax == "x", na.rm = TRUE) && any(ax == "y", na.rm = TRUE)) {
      px <- p[ax %in% "x", , drop = FALSE]; py <- p[ax %in% "y", , drop = FALSE]
      k <- intersect(px$sequence_order, py$sequence_order); px <- px[match(k, px$sequence_order), ]; py <- py[match(k, py$sequence_order), ]
      d <- data.frame(x = hc_num(px$value_numeric), y = hc_num(py$value_numeric), lab = py$label_text, sub = py$sub_text, seq = k, unit = py$unit_label, stringsAsFactors = FALSE)
    } else {
      p <- p[order(hc_num(p$sequence_order)), , drop = FALSE]
      d <- data.frame(x = hc_num(p$sequence_order), y = hc_num(p$value_numeric), lab = p$label_text, sub = p$sub_text, seq = p$sequence_order, unit = p$unit_label, stringsAsFactors = FALSE)
    }
    d <- d[is.finite(d$x) & is.finite(d$y), , drop = FALSE]; d <- d[order(d$x), , drop = FALSE]
    if (nrow(d)) { S[[ser[i]]] <- d; cols[ser[i]] <- hc_col(p$color_hint[1], i) }
  }
  if (!length(S)) return(NULL)
  allx <- unlist(lapply(S, `[[`, "x")); ally <- unlist(lapply(S, `[[`, "y"))
  bands <- df[df$component_type == "band", , drop = FALSE]
  if (nrow(bands)) allx <- c(allx, hc_num(bands$axis_min), hc_num(bands$axis_max))
  unit <- unlist(lapply(S, function(d) d$unit[vapply(d$unit, hc_real, TRUE)])); unit <- if (length(unit)) unit[1] else ""
  ylab <- hc_axis_name(df, "y", if (nzchar(unit)) unit else "Value"); xlab <- hc_axis_name(df, "x", "Order")
  d1 <- S[[1]]; catx <- type %in% c("value_curve") || (all(d1$x == seq_len(nrow(d1))) && all(vapply(d1$lab, hc_real, TRUE)) && nrow(d1) <= 12)
  yl <- range(ally); pad <- diff(yl) * 0.12 + 1e-9; ylim <- c(min(0, yl[1] - pad * (yl[1] < 0)), yl[2] + pad)
  f <- if (catx) hc_frame(c(0, 1), ylim, xlab = xlab, ylab = ylab, xcat = d1$lab) else hc_frame(range(allx, na.rm = TRUE), ylim, xlab = xlab, ylab = ylab)
  body <- character(0)
  if (nrow(bands)) for (b in seq_len(nrow(bands))) {
    x0 <- f$sx(hc_num(bands$axis_min[b])); x1 <- f$sx(hc_num(bands$axis_max[b])); col <- hc_col(bands$color_hint[b], b)
    body <- c(body, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" fill-opacity="0.10"/>', x0, f$m[["t"]], x1 - x0, f$ph, col),
              sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="5" fill="%s"/>', x0, f$m[["t"]], x1 - x0, col),
              hc_text((x0 + x1) / 2, f$m[["t"]] + 20, hc_wrap(bands$label_text[b], floor((x1 - x0) / 7), 2), 11.5, col, "middle", "700"))
  }
  stats <- character(0); notes <- character(0); lab_x <- numeric(0); lab_y <- numeric(0); labs <- list()
  for (i in seq_along(S)) {
    d <- S[[i]]; col <- cols[[names(S)[i]]]
    path <- if (nrow(d) >= 3 && !catx) { # smooth curve through the points (Catmull-Rom to Bezier)
      P <- cbind(f$sx(d$x), f$sy(d$y)); s <- sprintf("M%.1f,%.1f", P[1, 1], P[1, 2])
      for (k in 1:(nrow(P) - 1)) { p0 <- P[max(1, k - 1), ]; p1 <- P[k, ]; p2 <- P[k + 1, ]; p3 <- P[min(nrow(P), k + 2), ]
        c1 <- p1 + (p2 - p0) / 6; c2 <- p2 - (p3 - p1) / 6; s <- paste0(s, sprintf(" C%.1f,%.1f %.1f,%.1f %.1f,%.1f", c1[1], c1[2], c2[1], c2[2], p2[1], p2[2])) }
      s } else paste0("M", paste(sprintf("%.1f,%.1f", f$sx(d$x), f$sy(d$y)), collapse = " L"))
    body <- c(body, sprintf('<path d="%s" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round"/>', path, col),
              sprintf('<circle cx="%.1f" cy="%.1f" r="4.5" fill="#fff" stroke="%s" stroke-width="2.5"/>', f$sx(d$x), f$sy(d$y), col))
    blabs <- tolower(trimws(as.character(bands$label_text)))
    for (k in which(tolower(trimws(d$lab)) %in% blabs & vapply(d$sub, hc_real, TRUE))) notes <- c(notes, sprintf('<b style="color:%s">%s</b>: %s', col, hub_esc(d$lab[k]), hub_esc(d$sub[k])))
    for (k in which(vapply(d$lab, hc_real, TRUE) & !catx & !(tolower(trimws(d$lab)) %in% blabs))) { lab_x <- c(lab_x, f$sx(d$x[k])); lab_y <- c(lab_y, f$sy(d$y[k]) - 16); labs[[length(labs) + 1]] <- list(t = d$lab[k], s = d$sub[k], col = col, px = f$sx(d$x[k]), py = f$sy(d$y[k])) }
    ch <- if (d$y[1] != 0) (tail(d$y, 1) - d$y[1]) / abs(d$y[1]) * 100 else NA
    stats <- c(stats, sprintf('<b style="color:%s">%s</b>: from %s to %s (%s%s%%), peak %s at %s', col, hub_esc(names(S)[i]), hc_fmt(d$y[1]), hc_fmt(tail(d$y, 1)),
                              if (!is.na(ch) && ch >= 0) "+" else "", hc_fmt(ch, 1), hc_fmt(max(d$y)), hc_fmt(d$x[which.max(d$y)])))
  }
  # computed crossovers between every pair of series (on a common x grid)
  if (catx && length(S) >= 2) { gap <- abs(S[[1]]$y - S[[2]]$y[match(S[[1]]$x, S[[2]]$x)]); j <- which.max(gap)
    stats <- c(stats, sprintf("Largest gap: %s (%s vs %s); average gap %s", hub_esc(d1$lab[j]), hc_fmt(S[[1]]$y[j]), hc_fmt(S[[2]]$y[match(S[[1]]$x[j], S[[2]]$x)]), hc_fmt(mean(gap, na.rm = TRUE))),
               sprintf("%s leads on %d of %d factors", hub_esc(names(S)[1]), sum(S[[1]]$y > S[[2]]$y[match(S[[1]]$x, S[[2]]$x)], na.rm = TRUE), nrow(d1))) }
  if (!catx && length(S) >= 2) for (a in 1:(length(S) - 1)) for (b in (a + 1):length(S)) {
    xa <- S[[a]]; xb <- S[[b]]; gx <- sort(unique(c(xa$x, xb$x))); gx <- gx[gx >= max(min(xa$x), min(xb$x)) & gx <= min(max(xa$x), max(xb$x))]
    if (length(gx) < 2) next
    cr <- hc_cross(gx, stats::approx(xa$x, xa$y, gx)$y, stats::approx(xb$x, xb$y, gx)$y)
    if (!is.null(cr)) {
      body <- c(body, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-dasharray="4 3"/>', f$sx(cr$x), f$m[["t"]], f$sx(cr$x), f$m[["t"]] + f$ph, HUB_INK),
                sprintf('<circle cx="%.1f" cy="%.1f" r="7" fill="none" stroke="%s" stroke-width="2"/>', f$sx(cr$x), f$sy(cr$y), HUB_INK),
                hc_text(f$sx(cr$x) + 6, f$m[["t"]] + f$ph - 8, sprintf("Crossover x \u2248 %s", hc_fmt(cr$x, 1)), 11, HUB_INK, "start", "700"))
      stats <- c(stats, sprintf("%s crosses %s at x \u2248 %s (y \u2248 %s)", hub_esc(names(S)[a]), hub_esc(names(S)[b]), hc_fmt(cr$x, 1), hc_fmt(cr$y, 1)))
    }
  }
  if (length(labs)) { ly <- hc_place(lab_x, lab_y, 30, 160)
    for (k in seq_along(labs)) { L <- labs[[k]]; y <- max(f$m[["t"]] + 34, ly[k])
      body <- c(body, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1"/>', L$px, L$py - 6, L$px, y + 4, L$col),
                hc_text(L$px, y, hc_wrap(L$t, 24, 2), 11.5, L$col, "middle", "700", 13))
      if (hc_real(L$s)) notes <- c(notes, sprintf('<b style="color:%s">%s</b>: %s', L$col, hub_esc(L$t), hub_esc(L$s))) } }
  ann <- df[df$component_type == "annotation", , drop = FALSE]
  for (k in seq_len(nrow(ann))) {
    d <- S[[ann$series_name[k]]] %||% S[[1]]; j <- match(ann$sequence_order[k], d$seq); if (is.na(j)) j <- min(nrow(d), max(1, hc_num(ann$sequence_order[k])))
    px <- f$sx(d$x[j]); py <- f$sy(d$y[j]); bx <- min(f$W - 230, max(f$m[["l"]] + 6, px + 18)); by <- min(f$m[["t"]] + f$ph - 60, max(f$m[["t"]] + 40, py + 28))
    lines <- c(hc_wrap(ann$label_text[k], 30, 1), hc_wrap(ann$sub_text[k], 34, 3))
    body <- c(body, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1.2"/>', px, py, bx, by, HUB_INK),
              sprintf('<rect x="%.1f" y="%.1f" width="220" height="%.1f" rx="6" fill="#fff" stroke="%s"/>', bx, by - 4, 10 + length(lines) * 14, HUB_INK),
              hc_text(bx + 8, by + 10, lines, 11, HUB_INK, "start", "normal", 14))
  }
  hc_card(ttl, hc_svg(f, body), hc_legend(names(S), unname(cols[names(S)])), stats, notes)
}

# ---------- 2. Bar charts: adoption, commoditisation, Gage R&R, histogram, Pareto --------------------------
hub_chart_bars <- function(df, type = "bar_chart") {
  ttl <- hc_title(df); p <- df[df$component_type == "data_point", , drop = FALSE]; if (!nrow(p)) return(NULL)
  if (any(vapply(p$sequence_order, hc_real, TRUE))) p <- p[order(hc_num(p$sequence_order)), , drop = FALSE]
  v <- hc_num(p$value_numeric); labs <- as.character(p$label_text); unit <- if (hc_real(p$unit_label[1])) p$unit_label[1] else ""
  pareto <- type == "pareto"; if (pareto) { o <- order(-v); v <- v[o]; labs <- labs[o]; p <- p[o, , drop = FALSE] }
  cum <- cumsum(v) / sum(v) * 100
  ylab <- hc_axis_name(df, "y", if (nzchar(unit)) unit else "Value"); xlab <- hc_axis_name(df, "x", if (type == "histogram") "Bin" else "")
  f <- hc_frame(c(0, 1), c(0, if (unit == "%" && max(v) <= 100) 100 else max(v) * 1.15), xlab = xlab, ylab = if (type == "gage_rr") "Share of total variation (%)" else ylab, xcat = labs, y2 = if (pareto) c(0, 100) else NULL, y2lab = "Cumulative %")
  bw <- f$pw / length(v) * (if (type == "histogram") 0.96 else 0.62); body <- character(0); stats <- character(0); notes <- character(0)
  for (i in seq_along(v)) {
    col <- if (pareto) (if (cum[i] - v[i] / sum(v) * 100 < 80) HUB_HINT[["accent_red"]] else HUB_HINT[["neutral_light"]]) else if (type == "gage_rr") hc_col(p$color_hint[i], i) else HUB_HINT[["accent_teal"]]
    if (type == "gage_rr") col <- if (grepl("part", labs[i], ignore.case = TRUE)) HUB_HINT[["accent_green"]] else if (v[i] > 30) HUB_HINT[["accent_red"]] else if (v[i] > 10) HUB_HINT[["accent_orange"]] else HUB_HINT[["accent_green"]]
    if (!pareto && !type %in% c("gage_rr", "histogram") && hc_real(p$color_hint[i])) col <- hc_col(p$color_hint[i], i)
    body <- c(body, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="3" fill="%s"/>', f$sx(i) - bw / 2, f$sy(v[i]), bw, f$sy(0) - f$sy(v[i]), col),
              hc_text(f$sx(i), f$sy(v[i]) - 6, paste0(hc_fmt(v[i]), if (unit == "%") "%" else ""), 11.5, HUB_INK, "middle", "700"))
    it <- if (exists("hub_items")) hub_strip_marks(hub_items(p$items_packed[i], group = labs[i])) else character(0)
    if (length(it)) notes <- c(notes, sprintf("<b>%s</b>: %s", hub_esc(labs[i]), hub_esc(paste(it, collapse = "; "))))
  }
  if (pareto) {
    body <- c(body, sprintf('<polyline points="%s" fill="none" stroke="%s" stroke-width="2.5"/>', paste(sprintf("%.1f,%.1f", f$sx(seq_along(v)), f$sy2(cum)), collapse = " "), HUB_HINT[["accent_dark"]]),
              sprintf('<circle cx="%.1f" cy="%.1f" r="3.5" fill="%s"/>', f$sx(seq_along(v)), f$sy2(cum), HUB_HINT[["accent_dark"]]),
              hc_text(f$sx(seq_along(v)) + 8, f$sy2(cum) - 10, paste0(round(cum), "%"), 10.5, HUB_HINT[["accent_dark"]], "start", "700"),
              sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-dasharray="5 4"/>', f$m[["l"]], f$sy2(80), f$m[["l"]] + f$pw, f$sy2(80), HUB_HINT[["accent_red"]]),
              hc_text(f$m[["l"]] + f$pw - 4, f$sy2(80) - 6, "80% line", 11, HUB_HINT[["accent_red"]], "end", "700"))
    vf <- which(c(0, head(cum, -1)) < 80)
    stats <- c(stats, sprintf("Vital few: %d of %d causes (%s) give %s%% of the total", length(vf), length(v), hub_esc(paste(labs[vf], collapse = ", ")), hc_fmt(cum[max(vf)], 1)),
               sprintf("Total %s %s; largest cause %s%% of the total", hc_fmt(sum(v)), hub_esc(unit), hc_fmt(v[1] / sum(v) * 100, 1)))
  } else if (type == "histogram") {
    mids <- vapply(labs, function(l) { l <- gsub(",", "", l); parts <- strsplit(l, "\\s*(to|\u2013|\u2014)\\s*|(?<=[0-9])\\s*-\\s*(?=-?[0-9])", perl = TRUE)[[1]]
      n <- hc_num(vapply(parts, function(z) { m <- regmatches(z, regexpr("-?[0-9]*\\.?[0-9]+", z)); if (length(m)) m else NA_character_ }, ""))
      n <- n[is.finite(n)]; if (length(n) >= 2) mean(n[1:2]) else if (length(n)) n[1] else NA }, 0, USE.NAMES = FALSE)
    if (all(is.finite(mids))) {
      N <- sum(v); m <- sum(mids * v) / N; s <- sqrt(sum(v * (mids - m)^2) / (N - 1)); bwid <- if (length(mids) > 1) stats::median(diff(mids)) else 1
      xs <- seq(min(mids) - bwid / 2, max(mids) + bwid / 2, length.out = 120); ys <- stats::dnorm(xs, m, s) * N * bwid
      fx <- function(x) f$sx(1) + (x - mids[1]) / bwid * (f$sx(2) - f$sx(1))
      body <- c(body, sprintf('<polyline points="%s" fill="none" stroke="%s" stroke-width="2.5"/>', paste(sprintf("%.1f,%.1f", fx(xs), f$sy(ys)), collapse = " "), HUB_HINT[["accent_orange"]]),
                sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-dasharray="5 4" stroke-width="1.5"/>', fx(m), f$m[["t"]], fx(m), f$sy(0), HUB_INK),
                hc_text(fx(m) + 5, f$m[["t"]] + 14, paste0("mean ", hc_fmt(m)), 11, HUB_INK, "start", "700"))
      sk <- sum(v * (mids - m)^3) / N / s^3
      stats <- c(stats, sprintf("n = %s, mean = %s, standard deviation = %s (from the bin mid-points)", hc_fmt(N), hc_fmt(m), hc_fmt(s)),
                 sprintf("Skewness = %s (%s); modal bin %s", hc_fmt(sk, 2), if (abs(sk) < 0.5) "roughly symmetric" else if (sk > 0) "right-skewed" else "left-skewed", hub_esc(labs[which.max(v)])))
    }
  } else if (type == "gage_rr") {
    grr <- sum(v[grepl("repeat|reprod", labs, ignore.case = TRUE)])
    for (th in c(10, 30)) if (th < max(v) * 1.15) body <- c(body, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-dasharray="5 4"/>', f$m[["l"]], f$sy(th), f$m[["l"]] + f$pw, f$sy(th), if (th == 10) HUB_HINT[["accent_green"]] else HUB_HINT[["accent_red"]]),
                                                       hc_text(f$m[["l"]] + 6, f$sy(th) - 6, paste0(th, "% threshold"), 11, HUB_INK, "start", "700"))
    stats <- c(stats, sprintf("Total Gage R&amp;R = repeatability + reproducibility = <b>%s%%</b>", hc_fmt(grr, 1)),
               sprintf("Verdict (AIAG): <b>%s</b>", if (grr < 10) "acceptable" else if (grr <= 30) "conditionally acceptable" else "not acceptable - fix the measurement system first"),
               sprintf("Number of distinct categories \u2248 %s", hc_fmt(floor(1.41 * sqrt(max(0, 100 - grr) / max(grr, 1e-9))), 0)))
  } else {
    stats <- c(stats, sprintf("Total %s, mean %s, largest %s (%s)", hc_fmt(sum(v)), hc_fmt(mean(v)), hub_esc(labs[which.max(v)]), hc_fmt(max(v))))
    if (length(v) > 1 && v[1] != 0) stats <- c(stats, sprintf("Change from %s to %s: %s%%", hub_esc(labs[1]), hub_esc(tail(labs, 1)), hc_fmt((tail(v, 1) - v[1]) / abs(v[1]) * 100, 1)))
    if (unit == "%" && abs(sum(v) - 100) < 2) stats <- c(stats, paste("Cumulative share:", paste(sprintf("%s %s%%", hub_esc(labs), hc_fmt(cumsum(v), 1)), collapse = " &rarr; ")))
  }
  leg <- if (pareto) hc_legend(c("Vital few (first 80%)", "Other causes", "Cumulative %"), c(HUB_HINT[["accent_red"]], HUB_HINT[["neutral_light"]], HUB_HINT[["accent_dark"]]))
         else if (type == "histogram") hc_legend(c("Frequency", "Fitted normal curve"), c(HUB_HINT[["accent_teal"]], HUB_HINT[["accent_orange"]])) else ""
  hc_card(ttl, hc_svg(f, body), leg, stats, notes, formula = if (pareto) "\\(\\text{Cum}_k=\\frac{\\sum_{i\\le k}x_i}{\\sum x_i}\\times100\\)" else if (type == "gage_rr") "\\(\\%GRR=\\%EV+\\%AV\\)" else character(0))
}

# ---------- 3. Funnel: economic profit mobility ---------------------------------------------------------------
hub_chart_funnel <- function(df, type = "funnel") {
  ttl <- hc_title(df); p <- df[df$component_type == "data_point", , drop = FALSE]; if (!nrow(p)) return(NULL)
  p <- p[order(hc_num(p$sequence_order)), , drop = FALSE]; v <- hc_num(p$value_numeric); unit <- if (hc_real(p$unit_label[1])) p$unit_label[1] else ""
  W <- 1060; rowH <- 58; H <- 30 + length(v) * rowH; cx <- 560; maxw <- 440; body <- character(0); stats <- character(0)
  for (i in seq_along(v)) {
    w <- maxw * v[i] / max(v); w2 <- if (i < length(v)) maxw * v[i + 1] / max(v) else w * 0.85; w <- max(w, 18); w2 <- max(w2, 14)
    y <- 14 + (i - 1) * rowH; col <- HUB_PAL[(i - 1) %% length(HUB_PAL) + 1]
    body <- c(body, sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="%s"/>', cx - w / 2, y, cx + w / 2, y, cx + w2 / 2, y + rowH - 8, cx - w2 / 2, y + rowH - 8, col),
              hc_text(cx - maxw / 2 - 16, y + 20, hc_wrap(p$label_text[i], 30, 2), 12.5, HUB_INK, "end", "700", 14),
              hc_text(if (w > 70) cx else cx + w / 2 + 8, y + 30, paste0(hc_fmt(v[i]), if (unit == "%") "%" else paste0(" ", unit)), 12.5, if (w > 70) "#fff" else HUB_INK, if (w > 70) "middle" else "start", "700"),
              if (i > 1) hc_text(cx + maxw / 2 + 16, y + 26, c(sprintf("%s%% of previous", hc_fmt(v[i] / v[i - 1] * 100, 1)), sprintf("%s%% of first", hc_fmt(v[i] / v[1] * 100, 1))), 11.5, HUB_MUTED, "start", "normal", 14) else "")
  }
  rates <- v[-1] / v[-length(v)]; worst <- which.min(rates)
  stats <- c(sprintf("Overall: %s%% of the first stage reach the last", hc_fmt(tail(v, 1) / v[1] * 100, 1)),
             sprintf("Largest drop: %s &rarr; %s (only %s%% continue)", hub_esc(p$label_text[worst]), hub_esc(p$label_text[worst + 1]), hc_fmt(rates[worst] * 100, 1)),
             sprintf("Average stage-to-stage retention %s%%", hc_fmt(exp(mean(log(rates))) * 100, 1)))
  hc_card(ttl, sprintf('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="100%%" style="display:block;margin:0 auto;max-width:%dpx;font-family:%s">%s</svg>', W, H, W, HUB_FONT, paste(body, collapse = "")), "", stats)
}

# ---------- 4. Six Sigma: control chart, scatter, normal distribution, capability ------------------------------
hub_chart_control <- function(df, type = "control_chart") {
  ttl <- hc_title(df); p <- df[df$component_type == "data_point", , drop = FALSE]; p <- p[order(hc_num(p$sequence_order)), , drop = FALSE]
  v <- hc_num(p$value_numeric); v <- v[is.finite(v)]; n <- length(v); if (n < 3) return(NULL)
  metric <- if (hc_real(p$metric_name[1])) p$metric_name[1] else "Measured value"
  mr <- abs(diff(v)); mrbar <- mean(mr); cl <- mean(v); sig <- mrbar / 1.128; ucl <- cl + 3 * sig; lcl <- cl - 3 * sig
  if (min(v) >= 0) lcl <- max(lcl, 0)
  out <- which(v > ucl | v < lcl)
  run <- integer(0); side <- sign(v - cl); for (i in 8:n) if (i >= 8 && abs(sum(side[(i - 7):i])) == 8) run <- c(run, i)
  f <- hc_frame(c(1, n), range(c(v, ucl, lcl)) + c(-0.05, 0.08) * diff(range(c(v, ucl, lcl))), xlab = "Sample / time order", ylab = metric)
  zone <- function(a, b, col) sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" fill-opacity="0.08"/>', f$m[["l"]], f$sy(b), f$pw, f$sy(a) - f$sy(b), col)
  body <- c(zone(cl + 2 * sig, ucl, HUB_HINT[["accent_red"]]), zone(lcl, cl - 2 * sig, HUB_HINT[["accent_red"]]), zone(cl - sig, cl + sig, HUB_HINT[["accent_green"]]))
  for (h in list(c(ucl, "UCL"), c(cl, "CL"), c(lcl, "LCL"))) { y <- f$sy(as.numeric(h[1])); col <- if (h[2] == "CL") HUB_INK else HUB_HINT[["accent_red"]]
    body <- c(body, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1.6"%s/>', f$m[["l"]], y, f$m[["l"]] + f$pw, y, col, if (h[2] == "CL") "" else ' stroke-dasharray="7 4"'),
              hc_text(f$m[["l"]] + f$pw - 4, y - 6, sprintf("%s = %s", h[2], hc_fmt(as.numeric(h[1]))), 11.5, col, "end", "700")) }
  body <- c(body, sprintf('<polyline points="%s" fill="none" stroke="%s" stroke-width="2.2"/>', paste(sprintf("%.1f,%.1f", f$sx(seq_len(n)), f$sy(v)), collapse = " "), HUB_HINT[["accent_teal"]]))
  for (i in seq_len(n)) { bad <- i %in% c(out, run)
    body <- c(body, sprintf('<circle cx="%.1f" cy="%.1f" r="%s" fill="%s" stroke="#fff" stroke-width="1.5"/>', f$sx(i), f$sy(v[i]), if (bad) 6.5 else 4.5, if (bad) HUB_HINT[["accent_red"]] else HUB_HINT[["accent_teal"]]))
    if (i %in% out) body <- c(body, hc_text(f$sx(i), f$sy(v[i]) - 12, sprintf("#%d out of control", i), 11, HUB_HINT[["accent_red"]], "middle", "700")) }
  stats <- c(sprintf("Individuals chart: CL = mean = %s; MR&#772; = %s; &sigma; = MR&#772;/1.128 = %s", hc_fmt(cl), hc_fmt(mrbar), hc_fmt(sig)),
             sprintf("UCL = %s, LCL = %s (CL &plusmn; 3&sigma;)", hc_fmt(ucl), hc_fmt(lcl)),
             if (length(out)) sprintf("<b style='color:%s'>%d point(s) beyond the limits: %s</b> - look for a special cause", HUB_HINT[["accent_red"]], length(out), paste0("#", out, collapse = ", ")) else "All points inside the limits",
             if (length(run)) sprintf("Run of 8 on one side of CL ending at %s - a shift", paste0("#", run, collapse = ", ")) else "No run of 8 points on one side of the centre line")
  hc_card(ttl, hc_svg(f, body), hc_legend(c(metric, "Control limits", "Out of control"), c(HUB_HINT[["accent_teal"]], HUB_HINT[["accent_red"]], HUB_HINT[["accent_red"]]), c(FALSE, TRUE, FALSE)), stats,
          formula = "\\(UCL,LCL=\\bar{x}\\pm 3\\frac{\\overline{MR}}{1.128}\\)")
}
# 1.4.38: named points (label placed where it is free), works from ONE point up (the trend needs 3), and for a risk / return
# chart the app ranks the points by return per unit of risk.
hc_place_labels <- function(px, py, lab, f, size = 11.5) {
  n <- length(px); w <- nchar(lab) * size * 0.56; h <- size + 3; box <- list(); out <- vector("list", n)
  x0 <- f$m[["l"]]; x1 <- f$sx.max; y0 <- f$m[["t"]]; y1 <- f$sy.max
  hit <- function(b) { for (q in box) if (b[1] < q[3] && b[3] > q[1] && b[2] < q[4] && b[4] > q[2]) return(TRUE); any(px > b[1] - 5 & px < b[3] + 5 & py > b[2] - 5 & py < b[4] + 5) }
  for (i in order(py)) {
    cand <- list(c(9, 4, 0), c(-9, 4, 2), c(0, -11, 1), c(0, 20, 1), c(9, -9, 0), c(-9, -9, 2), c(9, 17, 0), c(-9, 17, 2), c(0, -26, 1), c(0, 35, 1), c(14, -24, 0), c(-14, -24, 2), c(14, 32, 0), c(-14, 32, 2))
    best <- NULL
    for (k in cand) { bx <- px[i] + k[1] - c(0, w[i] / 2, w[i])[k[3] + 1]; by <- py[i] + k[2] - size; b <- c(bx, by, bx + w[i], by + h)
      if (b[1] < x0 || b[3] > x1 || b[2] < y0 || b[4] > y1) next
      if (!hit(b)) { best <- list(x = px[i] + k[1], y = py[i] + k[2], a = c("start", "middle", "end")[k[3] + 1], b = b); break } }
    if (is.null(best)) { left <- px[i] + 9 + w[i] > x1; best <- list(x = px[i] + if (left) -9 else 9, y = py[i] + 4, a = if (left) "end" else "start", b = c(0, 0, 0, 0)) }
    box[[length(box) + 1]] <- best$b; out[[i]] <- best }
  out
}
hub_chart_scatter <- function(df, type = "scatter_plot") {
  ttl <- hc_title(df); p <- df[df$component_type == "data_point", , drop = FALSE]; ax <- tolower(as.character(p$value_axis))
  px <- p[ax %in% "x", , drop = FALSE]; py <- p[ax %in% "y", , drop = FALSE]; k <- intersect(px$sequence_order, py$sequence_order)
  x <- hc_num(px$value_numeric[match(k, px$sequence_order)]); y <- hc_num(py$value_numeric[match(k, py$sequence_order)]); ok <- is.finite(x) & is.finite(y)
  lab <- as.character(px$label_text[match(k, px$sequence_order)]); lb2 <- as.character(py$label_text[match(k, py$sequence_order)])
  lab <- ifelse(vapply(lab, hc_real, TRUE), lab, ifelse(vapply(lb2, hc_real, TRUE), lb2, "")); lab <- hub_strip_marks(trimws(gsub("\\s*\\(S[0-9, S]+\\)", "", lab)))
  x <- x[ok]; y <- y[ok]; lab <- unname(lab[ok]); n <- length(x)
  if (n < 1) return(NULL)
  xl <- hc_axis_name(df, "x", "X"); yl <- hc_axis_name(df, "y", "Y"); named <- any(nzchar(lab))
  pad <- function(v, a, b) { r <- range(v); d <- diff(r); if (d < 1e-9) d <- max(1, abs(r[1])); q <- r + c(-a, b) * d; if (r[1] >= 0) q[1] <- max(0, q[1]); q }
  f <- hc_frame(pad(x, 0.06, 0.08), pad(y, 0.12, 0.14), xlab = xl, ylab = yl)
  f$sx.max <- 1060 - f$m[["r"]]; f$sy.max <- 430 - f$m[["b"]]
  body <- character(0); stats <- character(0); leg <- hc_legend(if (named) "Each point is one item" else "Observations", HUB_HINT[["accent_teal"]])
  if (n >= 3 && diff(range(x)) > 1e-9) {
    fit <- stats::lm(y ~ x); b <- stats::coef(fit); xs <- seq(min(x), max(x), length.out = 60)
    r <- if (diff(range(y)) > 1e-9) stats::cor(x, y) else 0; tval <- r * sqrt((n - 2) / max(1e-12, 1 - r^2)); pv <- 2 * stats::pt(-abs(tval), n - 2)
    pr <- suppressWarnings(stats::predict(fit, data.frame(x = xs), interval = "confidence")); lo <- f$m[["t"]]; hi <- f$sy(pad(y, 0.12, 0.14)[1]); cl <- function(v) pmin(pmax(v, lo), hi)
    body <- c(body, sprintf('<polygon points="%s" fill="%s" fill-opacity="0.15"/>', paste(c(sprintf("%.1f,%.1f", f$sx(xs), cl(f$sy(pr[, "upr"]))), rev(sprintf("%.1f,%.1f", f$sx(xs), cl(f$sy(pr[, "lwr"]))))), collapse = " "), HUB_HINT[["accent_orange"]]),
      sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2.5"/>', f$sx(min(x)), f$sy(b[1] + b[2] * min(x)), f$sx(max(x)), f$sy(b[1] + b[2] * max(x)), HUB_HINT[["accent_orange"]]),
      hc_text(f$m[["l"]] + 12, f$m[["t"]] - 10, sprintf("y = %s %s %s x    r = %s    R\u00b2 = %s", hc_fmt(b[1]), if (b[2] < 0) "\u2212" else "+", hc_fmt(abs(b[2])), hc_fmt(r, 3), hc_fmt(r^2, 3)), 12, HUB_INK, "start", "700"))
    leg <- hc_legend(c(if (named) "Each point is one item" else "Observations", "Least-squares line", "95% confidence band"), c(HUB_HINT[["accent_teal"]], HUB_HINT[["accent_orange"]], hub_tint(HUB_HINT[["accent_orange"]], 0.35)))
    strength <- if (abs(r) >= 0.7) "strong" else if (abs(r) >= 0.4) "moderate" else "weak"
    stats <- c(sprintf("Least squares: y = %s + %s x (n = %d)", hc_fmt(b[1]), hc_fmt(b[2]), n), sprintf("Pearson r = %s (%s %s), R\u00b2 = %s: the line explains %s%% of the variation", hc_fmt(r, 3), strength, if (r > 0) "positive" else "negative", hc_fmt(r^2, 3), hc_fmt(r^2 * 100, 1)),
      sprintf("Significance: t = %s, p = %s (%s at 5%%)", hc_fmt(tval, 2), format.pval(pv, digits = 2), if (pv < 0.05) "significant" else "not significant"), "Correlation is not causation.")
  } else stats <- sprintf("Only %d point%s in the data: a trend line needs at least 3. Generate again and ask for one point per item.", n, if (n > 1) "s" else "")
  cols <- if (named) HUB_PAL[(seq_len(n) - 1) %% length(HUB_PAL) + 1] else rep(HUB_HINT[["accent_teal"]], n)
  dots <- sprintf('<circle cx="%.1f" cy="%.1f" r="%s" fill="%s" fill-opacity="0.9" stroke="#fff" stroke-width="1.5"/>', f$sx(x), f$sy(y), if (named) "7" else "5.5", cols)
  if (named) { pl <- hc_place_labels(f$sx(x), f$sy(y), ifelse(nzchar(lab), lab, " "), f)
    dots <- paste0(dots, vapply(seq_len(n), function(i) if (nzchar(lab[i])) hc_text(pl[[i]]$x, pl[[i]]$y, lab[i], 11.5, HUB_INK, pl[[i]]$a, "600", style = "paint-order:stroke;stroke:#fff;stroke-width:3.5px;stroke-linejoin:round") else "", "")) }
  body <- c(body, dots); notes <- character(0)
  if (named && n >= 2 && grepl("volatil|risk|deviation", xl, ignore.case = TRUE) && grepl("return", yl, ignore.case = TRUE) && all(x > 0)) {
    o <- order(-y / x); notes <- c("Return per unit of risk (y \u00f7 x, no risk-free rate taken off), best first:", sprintf("%d. %s: %s", seq_along(o), hub_esc(lab[o]), hc_fmt((y / x)[o], 2))) }
  hc_card(ttl, hc_svg(f, body), leg, stats, notes, formula = if (n >= 3) "\\(r=\\frac{\\sum(x_i-\\bar x)(y_i-\\bar y)}{\\sqrt{\\sum(x_i-\\bar x)^2\\sum(y_i-\\bar y)^2}}\\)" else character(0))
}
hub_chart_normal <- function(df, type = "normal_distribution") {
  ttl <- hc_title(df); p <- df[df$component_type == "data_point", , drop = FALSE]; mu <- hc_num(p$value_numeric[1]); s <- hc_num(p$axis_min[1])
  if (!is.finite(mu) || !is.finite(s) || s <= 0) return(NULL)
  cap <- type == "process_capability"; usl <- if (cap) hc_num(p$axis_max[1]) else NA; lsl <- if (cap) hc_num(p$unit_label[1]) else NA
  metric <- if (hc_real(p$metric_name[1])) p$metric_name[1] else "Value"
  lo <- min(mu - 4 * s, lsl, na.rm = TRUE); hi <- max(mu + 4 * s, usl, na.rm = TRUE); lo <- lo - 0.04 * (hi - lo); hi <- hi + 0.04 * (hi - lo)
  xs <- seq(lo, hi, length.out = 240); ys <- stats::dnorm(xs, mu, s); f <- hc_frame(c(lo, hi), c(0, max(ys) * 1.18), xlab = metric, ylab = "Probability density")
  area <- function(a, b, col, op) { k <- xs >= a & xs <= b; if (sum(k) < 2) return(""); sprintf('<polygon points="%s" fill="%s" fill-opacity="%s"/>', paste(c(sprintf("%.1f,%.1f", f$sx(xs[k]), f$sy(ys[k])), sprintf("%.1f,%.1f", f$sx(rev(xs[k])), f$sy(0))), collapse = " "), col, op) }
  body <- character(0); stats <- character(0)
  if (!cap) {
    for (k in 3:1) body <- c(body, area(mu - k * s, mu + k * s, HUB_HINT[["accent_teal"]], c(0.12, 0.18, 0.26)[k]))
    for (k in 1:3) { pct <- (stats::pnorm(k) - stats::pnorm(-k)) * 100
      body <- c(body, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-dasharray="3 3"/>', f$sx(mu + c(-k, k) * s), f$sy(0), f$sx(mu + c(-k, k) * s), f$m[["t"]] + 20 + k * 16, HUB_MUTED),
                hc_text(f$sx(mu), f$m[["t"]] + 18 + k * 16 - 4, sprintf("\u00b1%d\u03c3: %s%%", k, hc_fmt(pct, 2)), 11.5, HUB_INK, "middle", "700"),
                hc_text(f$sx(mu + c(-k, k) * s), f$sy(0) + 34, hc_fmt(mu + c(-k, k) * s), 10.5, HUB_MUTED, "middle"))
      stats <- c(stats, sprintf("%s%% of values between %s and %s (\u03bc \u00b1 %d\u03c3)", hc_fmt(pct, 2), hc_fmt(mu - k * s), hc_fmt(mu + k * s), k)) }
    stats <- c(sprintf("\u03bc = %s, \u03c3 = %s", hc_fmt(mu), hc_fmt(s)), stats, sprintf("5th and 95th percentiles: %s and %s", hc_fmt(stats::qnorm(0.05, mu, s)), hc_fmt(stats::qnorm(0.95, mu, s))))
    frm <- "\\(f(x)=\\frac{1}{\\sigma\\sqrt{2\\pi}}e^{-\\frac{(x-\\mu)^2}{2\\sigma^2}}\\)"
  } else {
    body <- c(body, area(lsl, usl, HUB_HINT[["accent_green"]], 0.22), area(lo, lsl, HUB_HINT[["accent_red"]], 0.35), area(usl, hi, HUB_HINT[["accent_red"]], 0.35))
    for (h in list(c(lsl, "LSL"), c(usl, "USL"))) body <- c(body, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2.2"/>', f$sx(as.numeric(h[1])), f$m[["t"]], f$sx(as.numeric(h[1])), f$sy(0), HUB_HINT[["accent_red"]]),
                                                             hc_text(f$sx(as.numeric(h[1])), f$m[["t"]] - 6, sprintf("%s = %s", h[2], hc_fmt(as.numeric(h[1]))), 12, HUB_HINT[["accent_red"]], "middle", "700"))
    body <- c(body, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-dasharray="5 4"/>', f$sx(mu), f$m[["t"]] + 20, f$sx(mu), f$sy(0), HUB_INK), hc_text(f$sx(mu) + 6, f$m[["t"]] + 34, paste0("\u03bc = ", hc_fmt(mu)), 11.5, HUB_INK, "start", "700"))
    cp <- (usl - lsl) / (6 * s); cpu <- (usl - mu) / (3 * s); cpl <- (mu - lsl) / (3 * s); cpk <- min(cpu, cpl); ppm <- (stats::pnorm(lsl, mu, s) + 1 - stats::pnorm(usl, mu, s)) * 1e6
    verdict <- if (cpk >= 1.33) "capable" else if (cpk >= 1) "marginal" else "not capable"
    stats <- c(sprintf("Cp = (USL \u2212 LSL) / 6\u03c3 = <b>%s</b>", hc_fmt(cp, 2)), sprintf("Cpk = min(CPU %s, CPL %s) = <b>%s</b> - %s (target \u2265 1.33)", hc_fmt(cpu, 2), hc_fmt(cpl, 2), hc_fmt(cpk, 2), verdict),
               sprintf("Expected out of specification: %s ppm (%s%%)", hc_fmt(ppm, 0), hc_fmt(ppm / 1e4, 3)), sprintf("Sigma level \u2248 3Cpk + 1.5 = %s", hc_fmt(3 * cpk + 1.5, 2)),
               if (cpk < cp - 0.05) sprintf("The process is off-centre by %s; centring it would raise Cpk to Cp", hc_fmt(mu - (usl + lsl) / 2)) else "The process is well centred")
    frm <- "\\(C_p=\\frac{USL-LSL}{6\\sigma},\\; C_{pk}=\\min\\left(\\frac{USL-\\mu}{3\\sigma},\\frac{\\mu-LSL}{3\\sigma}\\right)\\)"
  }
  body <- c(body, sprintf('<polyline points="%s" fill="none" stroke="%s" stroke-width="2.8"/>', paste(sprintf("%.1f,%.1f", f$sx(xs), f$sy(ys)), collapse = " "), HUB_HINT[["accent_dark"]]))
  hc_card(ttl, hc_svg(f, body), if (cap) hc_legend(c("Within specification", "Out of specification", "Specification limits"), c(HUB_HINT[["accent_green"]], HUB_HINT[["accent_red"]], HUB_HINT[["accent_red"]])) else "", stats, formula = frm)
}
# Dispatcher used by both suites. Returns an HTML string, or NULL when the data cannot be drawn (the caller then
# falls back to the old renderer, so nothing is ever lost).
hub_chart <- function(df, type, shape = NULL) {
  shape <- shape %||% type
  fn <- switch(type, pareto = , histogram = , gage_rr = hub_chart_bars, control_chart = hub_chart_control, scatter_plot = hub_chart_scatter,
               normal_distribution = , process_capability = hub_chart_normal, economic_profit_mobility = hub_chart_funnel,
               switch(shape, line_chart = , dual_axis_timeseries = hub_chart_lines, bar_chart = hub_chart_bars, funnel = hub_chart_funnel, NULL))
  if (is.null(fn)) return(NULL)
  out <- tryCatch(fn(df, type), error = function(e) { message("hub_chart ", type, ": ", conditionMessage(e)); NULL })
  if (is.null(out)) NULL else htmltools::HTML(out)
}
# Optional blocks the chart prompts now invite (appended to the timing-chart prompts).
hub_chart_rule_text <- function() paste0(
  "\n\nCHART ANNOTATIONS (optional, drawn by the app): to shade a phase, add a block [component_type]: band, [layout_role]: band, [label_text]: <phase name>, ",
  "[axis_min]: <x start>, [axis_max]: <x end>, [color_hint]: <accent>. To add a callout, add [component_type]: annotation, [layout_role]: annotation, [series_name]: <series>, ",
  "[sequence_order]: <point>, [label_text]: <short heading>, [sub_text]: <one sentence>. Give each axis block a metric_name with its unit. ",
  "Do not compute statistics, totals or crossovers: the app computes them.")

# ============================================================================================================
# Layered graph engine (WP5): Current Reality Tree, CTQ Tree, Voice of the Customer.
# Tiers come from grid_row; parent_ref may list several parents ("B1, B5"); nodes keep every parent. Order inside
# each tier by barycentre sweeps (fewer crossings); boxes sized to their text; the picture is sized to its content.
# Computed: for each deepest-tier node, how many top-tier nodes it reaches (its leverage).
# ============================================================================================================
HUB_TIER_NAMES <- list(
  current_reality_tree = c("Undesirable effects", "Observable causes", "Underlying causes", "Root causes", "Deeper roots"),
  ctq_tree = c("Customer need", "Quality drivers", "Measurable requirements (CTQs)", "Specifications"),
  voice_of_customer = c("What customers say", "Requirements", "Measures"))
hub_dag_svg <- function(rows, type = "current_reality_tree", W = 1120) {
  g <- function(col) if (col %in% names(rows)) as.character(rows[[col]]) else rep("", nrow(rows))
  n <- nrow(rows); if (!n) return(NULL)
  ref <- g("component_ref"); ref[is.na(ref) | !nzchar(ref) | ref == "N/A"] <- paste0("n", which(is.na(ref) | !nzchar(ref) | ref == "N/A"))
  lab <- g("label_text"); lab[is.na(lab)] <- ""; sub <- g("sub_text"); sub[is.na(sub) | toupper(sub) %in% c("N/A", "NA")] <- ""
  lev <- suppressWarnings(as.integer(g("grid_row"))); par <- g("parent_ref"); par[is.na(par) | toupper(par) == "N/A"] <- ""
  pl <- lapply(par, function(p) { x <- trimws(unlist(strsplit(p, "[,;|]"))); x[nzchar(x) & x %in% ref] })
  # levels: missing level = one below its deepest parent
  for (it in 1:5) for (i in which(is.na(lev))) { pp <- match(pl[[i]], ref); if (length(pp) && all(!is.na(lev[pp]))) lev[i] <- max(lev[pp]) + 1L }
  lev[is.na(lev)] <- 1L; tiers <- sort(unique(lev)); L <- length(tiers); ti <- match(lev, tiers)
  E <- do.call(rbind, lapply(seq_len(n), function(i) if (length(pl[[i]])) cbind(from = i, to = match(pl[[i]], ref)) else NULL))
  if (is.null(E)) E <- matrix(integer(0), 0, 2, dimnames = list(NULL, c("from", "to")))
  # order within tiers: barycentre sweeps
  pos <- numeric(n); for (t in seq_len(L)) { k <- which(ti == t); so <- suppressWarnings(as.numeric(g("sequence_order")[k])); pos[k] <- rank(ifelse(is.na(so), seq_along(k), so) + seq_along(k) / 1e4) }
  for (sweep in 1:6) for (t in if (sweep %% 2) 2:max(2, L) else rev(seq_len(max(1, L - 1)))) {
    if (t > L) next; k <- which(ti == t)
    bc <- vapply(k, function(i) { nb <- c(E[E[, "from"] == i, "to"], E[E[, "to"] == i, "from"]); nb <- nb[ti[nb] == (if (sweep %% 2) t - 1 else t + 1)]; if (length(nb)) mean(pos[nb]) else pos[i] }, 0)
    pos[k] <- rank(bc + pos[k] / 1e3, ties.method = "first")
  }
  # geometry
  left <- 170; gapx <- 18; gapy <- 70; avail <- W - left - 20
  cols <- c(HUB_HINT[["accent_red"]], HUB_HINT[["accent_orange"]], HUB_HINT[["accent_purple"]], HUB_HINT[["accent_dark"]], HUB_HINT[["accent_teal"]])
  if (type != "current_reality_tree") cols <- c(HUB_HINT[["accent_dark"]], HUB_HINT[["accent_teal"]], HUB_HINT[["accent_blue"]], HUB_HINT[["accent_green"]])
  bw <- numeric(n); bh <- numeric(n); lines <- vector("list", n); slines <- vector("list", n); x <- numeric(n); y <- numeric(n); ytop <- 20
  for (t in seq_len(L)) {
    k <- which(ti == t); k <- k[order(pos[k])]; w <- min(240, (avail - (length(k) - 1) * gapx) / length(k)); cw <- max(10, floor((w - 16) / 6.6))
    for (i in k) { lines[[i]] <- hc_wrap(lab[i], cw, 4); slines[[i]] <- hc_wrap(sub[i], cw + 4, 2); bw[i] <- w; bh[i] <- 16 + length(lines[[i]]) * 15 + length(slines[[i]]) * 13 }
    h <- max(bh[k]); tot <- length(k) * w + (length(k) - 1) * gapx; x0 <- left + (avail - tot) / 2
    for (j in seq_along(k)) { x[k[j]] <- x0 + (j - 1) * (w + gapx); y[k[j]] <- ytop; bh[k[j]] <- h }
    ytop <- ytop + h + gapy
  }
  H <- ytop - gapy + 70
  # computed leverage: top-tier nodes reachable from each node
  reach <- function(i) { seen <- integer(0); st <- i; while (length(st)) { a <- st[1]; st <- st[-1]; nx <- E[E[, "from"] == a, "to"]; nx <- setdiff(nx, seen); seen <- c(seen, nx); st <- c(st, nx) }; seen }
  topk <- which(ti == 1); lv <- vapply(seq_len(n), function(i) length(intersect(reach(i), topk)), 0L)
  deep <- which(ti == L & L > 1); best <- if (length(deep)) deep[lv[deep] == max(lv[deep])] else integer(0)
  body <- character(0)
  for (t in seq_len(L)) { k <- which(ti == t); nm <- (HUB_TIER_NAMES[[type]] %||% character(0))[tiers[t]]; if (is.na(nm) || !length(nm)) nm <- paste("Level", tiers[t])
    body <- c(body, sprintf('<rect x="8" y="%.1f" width="%d" height="%.1f" rx="8" fill="%s"/>', y[k[1]] - 6, W - 16, bh[k[1]] + 12, hub_tint(cols[(t - 1) %% length(cols) + 1], 0.07)),
              hc_text(20, y[k[1]] + bh[k[1]] / 2 - 4, hc_wrap(nm, 18, 2), 12.5, cols[(t - 1) %% length(cols) + 1], "start", "700", 15)) }
  arrow <- function(col) sprintf('<marker id="hubarr%s" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="%s"/></marker>', substring(col, 2), col)
  used <- unique(cols[(ti[E[, "from"]] - 1) %% length(cols) + 1]); defs <- paste0("<defs>", paste(vapply(c(used, HUB_INK), arrow, ""), collapse = ""), "</defs>")
  for (e in seq_len(nrow(E))) { a <- E[e, "from"]; b <- E[e, "to"]; col <- cols[(ti[a] - 1) %% length(cols) + 1]
    # cause (lower tier) -> effect (upper tier): arrow points up for CRT; down from need to driver for CTQ/VoC
    x1 <- x[a] + bw[a] / 2; y1 <- y[a]; x2 <- x[b] + bw[b] / 2; y2 <- y[b] + bh[b]; my <- (y1 + y2) / 2
    if (type == "current_reality_tree") body <- c(body, sprintf('<path d="M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="none" stroke="%s" stroke-width="1.8" stroke-opacity="0.75" marker-end="url(#hubarr%s)"/>', x1, y1, x1, my, x2, my, x2, y2 + 2, col, substring(col, 2)))
    else body <- c(body, sprintf('<path d="M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="none" stroke="%s" stroke-width="1.8" stroke-opacity="0.75" marker-end="url(#hubarr%s)"/>', x2, y2, x2, my, x1, my, x1, y1 - 2, col, substring(col, 2))) }
  for (i in seq_len(n)) { col <- cols[(ti[i] - 1) %% length(cols) + 1]; hl <- i %in% best
    body <- c(body, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="9" fill="%s" stroke="%s" stroke-width="%s"/>', x[i], y[i], bw[i], bh[i], col, if (hl) HUB_HINT[["accent_gold"]] else col, if (hl) 4 else 1),
              hc_text(x[i] + bw[i] / 2, y[i] + 20, lines[[i]], 12.5, "#FFFFFF", "middle", "700", 15))
    if (length(slines[[i]])) body <- c(body, hc_text(x[i] + bw[i] / 2, y[i] + 20 + length(lines[[i]]) * 15, slines[[i]], 10.5, "#FFFFFF", "middle", "normal", 13, "opacity:.85"))
    if (ti[i] > 1 && type == "current_reality_tree") body <- c(body, sprintf('<circle cx="%.1f" cy="%.1f" r="11" fill="#fff" stroke="%s" stroke-width="2"/>', x[i] + bw[i] - 4, y[i] + 4, col),
                                                             hc_text(x[i] + bw[i] - 4, y[i] + 8, lv[i], 11, col, "middle", "700")) }
  svg <- sprintf('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %.0f" width="100%%" style="display:block;margin:0 auto;max-width:%dpx;font-family:%s" role="img">%s%s</svg>', W, H, W, HUB_FONT, defs, paste(body, collapse = ""))
  stats <- character(0)
  if (type == "current_reality_tree" && length(best)) {
    stats <- c(sprintf("Highest leverage: <b>%s</b> drives %d of %d undesirable effects (gold border)", hub_esc(paste(lab[best], collapse = "; ")), max(lv[deep]), length(topk)),
               sprintf("%d nodes, %d cause-effect links, %d tiers; %d node(s) have more than one effect", n, nrow(E), L, sum(table(E[, "from"]) > 1)),
               "The number on each cause is how many undesirable effects it leads to (computed from the links).")
  } else stats <- c(sprintf("%d nodes on %d levels, %d links", n, L, nrow(E)), if (L >= 2) sprintf("Each %s breaks down into %.1f items on average", tolower((HUB_TIER_NAMES[[type]] %||% "item")[1]), nrow(E) / max(1, sum(ti == 1))) else NULL)
  list(svg = svg, stats = stats)
}
hub_dag_card <- function(df, type) {
  rows <- df[df$component_type == "tree_node", , drop = FALSE]; r <- hub_dag_svg(rows, type); if (is.null(r)) return(NULL)
  leg <- if (type == "current_reality_tree") hc_legend(c("Arrow = \"leads to\" (cause to effect)", "Gold border = highest-leverage root cause"), c(HUB_INK, HUB_HINT[["accent_gold"]])) else ""
  htmltools::HTML(hc_card(hc_title(df), r$svg, leg, r$stats))
}

# ============================================================================================================
# Pyramid / hierarchy (WP3): Purpose of Strategy and Six Sigma Roles Hierarchy drawn as real stacked tiers,
# narrow at the top. Each tier: name, definition, items with score badges. Computed: tier count, items per tier.
# ============================================================================================================
hub_pyramid_card <- function(df, type) {
  b <- df[df$component_type != "title", , drop = FALSE]; if (!nrow(b)) return(NULL)
  b <- b[order(suppressWarnings(as.numeric(b$sequence_order))), , drop = FALSE]; n <- nrow(b)
  W <- 1100; rowH <- 92; gap <- 8; top <- 18; minw <- 300; maxw <- 1040; cx <- W / 2; body <- character(0); notes <- character(0)
  for (i in seq_len(n)) {
    w0 <- minw + (maxw - minw) * (i - 1) / max(1, n); w1 <- minw + (maxw - minw) * i / max(1, n); y <- top + (i - 1) * (rowH + gap)
    col <- hc_col(b$color_hint[i], i); if (type == "six_sigma_roles_hierarchy") col <- c(HUB_INK, HUB_HINT[["accent_dark"]], HUB_HINT[["accent_teal"]], HUB_HINT[["accent_green"]], HUB_HINT[["accent_gold"]])[min(i, 5)]
    if (type == "six_sigma_roles_hierarchy" && grepl("yellow", b$label_text[i], ignore.case = TRUE)) col <- HUB_HINT[["accent_gold"]]
    if (type == "six_sigma_roles_hierarchy" && grepl("green", b$label_text[i], ignore.case = TRUE)) col <- HUB_HINT[["accent_green"]]
    if (type == "six_sigma_roles_hierarchy" && grepl("^black", b$label_text[i], ignore.case = TRUE)) col <- "#1B2631"
    it <- if (exists("hub_items")) hub_items(b$items_packed[i], group = b$label_text[i]) else character(0)
    sub <- if (hc_real(b$sub_text[i])) b$sub_text[i] else ""
    body <- c(body, sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="%s"/>', cx - w0 / 2, y, cx + w0 / 2, y, cx + w1 / 2, y + rowH, cx - w1 / 2, y + rowH, col),
              hc_text(cx, y + 26, b$label_text[i], 16, "#FFFFFF", "middle", "700"),
              hc_text(cx, y + 46, hc_wrap(sub, floor(w0 / 7.2), 2), 12, "#FFFFFF", "middle", "normal", 14, "opacity:.92"))
    if (length(it)) { it <- vapply(it, function(z) { m <- regmatches(z, regexpr(paste0(HUB_MARK, "S([0-9.]+)", HUB_MARK), z)); if (length(m)) paste0(hub_strip_marks(z), " (", gsub("[^0-9.]", "", m), "/10)") else z }, "", USE.NAMES = FALSE)
      line <- paste(it, collapse = "   \u00b7   "); body <- c(body, hc_text(cx, y + 78, hc_wrap(line, floor(w1 / 6.8), 1), 11.5, "#FFFFFF", "middle", "600")) }
  }
  H <- top + n * (rowH + gap) + 10
  svg <- sprintf('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="100%%" style="display:block;margin:0 auto;max-width:%dpx;font-family:%s" role="img">%s</svg>', W, H, W, HUB_FONT, paste(body, collapse = ""))
  stats <- c(sprintf("%d tiers, from %s (top) to %s (base)", n, hub_esc(b$label_text[1]), hub_esc(b$label_text[n])),
             if (type == "purpose_of_strategy") "Read top-down: each tier must serve the one above it; read bottom-up: each initiative should trace to the purpose." else "Fewer people at the top hold more authority; more people at the base do more of the hands-on work.")
  htmltools::HTML(hc_card(hc_title(df), svg, "", stats))
}

# ============================================================================================================
# One Hub theme on every remaining Plotly chart (Website Analytics, Funding programmes, editors): Hub colourway,
# font and grid, white background, the logo and cloud buttons removed. renderPlotly is wrapped once, so all 21
# module files and the GA suite pick it up without edits; explicit axis titles and colours in a chart are kept.
# ============================================================================================================
hub_plotly_theme <- function(p) {
  if (!inherits(p, "plotly")) return(p)
  p <- plotly::layout(p, colorway = unname(HUB_PAL), font = list(family = "Segoe UI, Helvetica, Arial, sans-serif", color = HUB_INK, size = 12),
                      paper_bgcolor = "#FFFFFF", plot_bgcolor = "#FFFFFF", hoverlabel = list(font = list(family = "Segoe UI, Arial")),
                      xaxis = list(gridcolor = HUB_LINE, zerolinecolor = HUB_LINE, linecolor = HUB_MUTED),
                      yaxis = list(gridcolor = HUB_LINE, zerolinecolor = HUB_LINE, linecolor = HUB_MUTED),
                      legend = list(font = list(size = 12, color = HUB_INK)))
  plotly::config(p, displaylogo = FALSE, modeBarButtonsToRemove = c("sendDataToCloud", "lasso2d", "select2d", "autoScale2d", "toggleSpikelines"))
}
renderPlotly <- function(expr, env = parent.frame(), quoted = FALSE) {
  func <- shiny::exprToFunction(expr, env, quoted)
  plotly::renderPlotly(hub_plotly_theme(func()))
}

# ============================================================================================================
# Message Hierarchy (pyramid principle, WP5): the core message on top, key points as columns, evidence stacked under
# each point; computed balance (evidence per point, points in the 3-5 range, words in the core message).
# ============================================================================================================
hub_message_pyramid <- function(parsed) {
  n <- parsed$nodes; if (!is.data.frame(n) || !nrow(n)) return(NULL)
  root <- n[n$parent_node_id %in% c("ROOT", "", NA), , drop = FALSE][1, ]
  pts <- n[n$parent_node_id == root$node_id, , drop = FALSE]; P <- nrow(pts); if (!P) return(NULL)
  ev <- lapply(pts$node_id, function(id) n[n$parent_node_id == id, , drop = FALSE])
  W <- 1120; colw <- min(330, (W - 40 - (P - 1) * 16) / P); x0 <- (W - (P * colw + (P - 1) * 16)) / 2
  cw <- floor(colw / 6.9); body <- character(0)
  topL <- hc_wrap(root$node_label, 70, 3); topS <- hc_wrap(root$node_content, 95, 2); th <- 30 + length(topL) * 19 + length(topS) * 15
  body <- c(body, sprintf('<rect x="%d" y="10" width="%d" height="%.0f" rx="12" fill="%s"/>', 120, W - 240, th, HUB_INK),
            hc_text(W / 2, 36, topL, 17, "#fff", "middle", "700", 19), hc_text(W / 2, 36 + length(topL) * 19 + 2, topS, 12, "#fff", "middle", "normal", 15, "opacity:.85"))
  y1 <- 10 + th + 36; ph <- 0
  heads <- lapply(seq_len(P), function(i) list(l = hc_wrap(pts$node_label[i], floor((colw - 24) / 8), 3), s = hc_wrap(pts$node_content[i], floor((colw - 20) / 6.4), 4)))
  ph <- max(vapply(heads, function(h) 30 + length(h$l) * 16 + length(h$s) * 14, 0))
  maxy <- 0
  for (i in seq_len(P)) {
    x <- x0 + (i - 1) * (colw + 16); col <- HUB_PAL[(i - 1) %% length(HUB_PAL) + 1]
    body <- c(body, sprintf('<path d="M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="none" stroke="%s" stroke-width="2"/>', W / 2, 10 + th, W / 2, y1 - 18, x + colw / 2, 10 + th + 10, x + colw / 2, y1, col),
              sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="10" fill="%s"/>', x, y1, colw, ph, col),
              sprintf('<circle cx="%.1f" cy="%.1f" r="12" fill="#fff" stroke="%s" stroke-width="2"/>', x + colw / 2, y1, col), hc_text(x + colw / 2, y1 + 4, i, 12, col, "middle", "700"),
              hc_text(x + colw / 2, y1 + 30, heads[[i]]$l, 13.5, "#fff", "middle", "700", 16),
              hc_text(x + colw / 2, y1 + 30 + length(heads[[i]]$l) * 16 + 2, heads[[i]]$s, 11.5, "#fff", "middle", "normal", 14, "opacity:.9"))
    y <- y1 + ph + 14
    for (k in seq_len(nrow(ev[[i]]))) { e <- ev[[i]][k, ]; L <- hc_wrap(e$node_label, cw + 2, 2); S <- hc_wrap(e$node_content, cw + 6, 4); h <- 18 + length(L) * 15 + length(S) * 13.5
      body <- c(body, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2"/>', x + colw / 2, y - 14, x + colw / 2, y, col),
                sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="8" fill="%s" stroke="%s"/>', x, y, colw, h, hub_tint(col, 0.10), col),
                hc_text(x + 10, y + 18, L, 12, HUB_INK, "start", "700", 15), hc_text(x + 10, y + 18 + length(L) * 15, S, 11, HUB_MUTED, "start", "normal", 13.5))
      y <- y + h + 12 }
    maxy <- max(maxy, y)
  }
  svg <- sprintf('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %.0f" width="100%%" style="display:block;margin:0 auto;max-width:%dpx;font-family:%s" role="img">%s</svg>', W, maxy + 6, W, HUB_FONT, paste(body, collapse = ""))
  ne <- vapply(ev, nrow, 0L); words <- length(strsplit(trimws(root$node_label), "\\s+")[[1]])
  stats <- c(sprintf("%d key point(s) %s; evidence per point: %s", P, if (P >= 3 && P <= 5) "(within the 3-5 the pyramid principle recommends)" else "(the pyramid principle recommends 3-5)", paste(ne, collapse = ", ")),
             sprintf("Core message: %d words %s", words, if (words <= 25) "(short enough to say in one breath)" else "(shorten to under 25 words)"),
             if (length(unique(ne)) > 1 && max(ne) - min(ne) >= 2) sprintf("Unbalanced: point %d has the least support", which.min(ne)) else "Points are evenly supported")
  htmltools::HTML(hc_card(parsed$map_title %||% root$node_label, svg, hc_legend(c("Core message", "Key points (in order)", "Evidence"), c(HUB_INK, HUB_PAL[1], hub_tint(HUB_PAL[1], 0.4))), stats))
}
