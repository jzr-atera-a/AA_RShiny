# R/diagrams.R - diagrams as inline SVG, drawn in the Neural blue and grey palette.
# Types: layers, chevrons, hub, grid, cycle, funnel, horizons, tree, matrix, flow, fishbone, timeline.
#
# Every diagram is a correct design first: named BLOCKS (nodes) and typed LINKS. Each renderer records them while it
# draws, so the story player (R/diagram_story.R + www/js/dg_story.js) can animate packets along the real links.
#   node:  <g data-node="id" data-cx data-cy data-bbox transform="translate(0,0)"><g data-inner="1"> ...body... </g></g>
#   link:  <path data-link="id" data-from data-to data-type d=...>   (type = data | control | event | feedback | creates)
# Colour = link type, everywhere (static diagram, packets and legend use LINK_COL).

DG_FONT <- "Inter, Segoe UI, Arial, sans-serif"
DG_PAL  <- c("#2563EB", "#111827", "#1D4ED8", "#64748B", "#334155", "#3B6FE0", "#0B3A8C")
DG_TONE <- c(good = "#2563EB", mid = "#7FA2F7", bad = "#1E293B", none = "#9AA3B2")
LINK_COL <- c(data = "#1E293B", control = "#2563EB", event = "#64748B", feedback = "#1D4ED8", creates = "#3B82F6")
LINK_LABEL <- c(data = "datos / se\u00f1al", control = "control", event = "evento", feedback = "retroalimentaci\u00f3n", creates = "genera")

dg_esc <- function(x) { x <- gsub("&", "&amp;", as.character(x), fixed = TRUE); x <- gsub("<", "&lt;", x, fixed = TRUE); gsub(">", "&gt;", x, fixed = TRUE) }
dg_wrap <- function(t, n) { t <- as.character(t %||% ""); if (!nzchar(t)) return(character(0)); strwrap(t, n) }
dg_text <- function(x, y, lines, size = 13, fill = "#1E293B", anchor = "middle", weight = "400", lh = NULL) {
  if (!length(lines)) return("")
  lh <- lh %||% (size * 1.3)
  paste0(sprintf('<text x="%.1f" y="%.1f" font-size="%g" fill="%s" text-anchor="%s" font-weight="%s" font-family="%s">', x, y, size, fill, anchor, weight, DG_FONT),
         paste(sprintf('<tspan x="%.1f" dy="%.1f">%s</tspan>', x, c(0, rep(lh, length(lines) - 1)), dg_esc(lines)), collapse = ""), "</text>")
}
dg_box <- function(x, y, w, h, fill, stroke = "none", r = 10, sw = 1.5)
  sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%g" fill="%s" stroke="%s" stroke-width="%g"/>', x, y, w, h, r, fill, stroke, sw)
lab_of <- function(it) it$label %||% ""; txt_of <- function(it) it$text %||% ""

dg_svg <- function(W, H, body) {
  mk <- paste(vapply(names(LINK_COL), function(t) sprintf(
    '<marker id="dgA-%s" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="%s"/></marker>', t, LINK_COL[[t]]), ""), collapse = "")
  paste0('<svg viewBox="0 0 ', W, " ", H, '" width="100%" style="max-width:', W, 'px;display:block;margin:0 auto;" xmlns="http://www.w3.org/2000/svg">',
         '<defs><marker id="dgArrow" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">',
         '<path d="M0,0 L10,5 L0,10 z" fill="#64748B"/></marker>', mk, '</defs>', paste(body, collapse = ""), "</svg>")
}

# ---- the design model: nodes and links recorded while drawing --------------------------------------------------
.dg <- new.env(parent = emptyenv())
dg_reset <- function() { .dg$nodes <- list(); .dg$links <- list() }
dg_reset()
dg_node <- function(id, x, y, w, h, body, label = "", parts = NULL, kind = "block") {
  cx <- x + w / 2; cy <- y + h / 2
  .dg$nodes[[length(.dg$nodes) + 1]] <- list(id = id, x = x, y = y, w = w, h = h, cx = cx, cy = cy, label = label, parts = parts %||% character(0), kind = kind)
  sprintf('<g data-node="%s" data-cx="%.1f" data-cy="%.1f" data-bbox="%.1f,%.1f,%.1f,%.1f" transform="translate(0,0)"><g data-inner="1" transform="translate(0,0)">%s</g></g>',
          dg_esc(id), cx, cy, x, y, w, h, paste(body, collapse = ""))
}
# visible = FALSE keeps the link as a route for packets without drawing it (e.g. through adjacent chevrons)
dg_link <- function(from, to, d, type = "data", arrow = TRUE, dashed = FALSE, width = 2, twoway = FALSE, visible = TRUE,
                    label = NULL, lx = NA, ly = NA) {
  type <- if (type %in% names(LINK_COL)) type else "data"
  id <- paste0(from, ">", to); k <- sum(vapply(.dg$links, function(l) startsWith(l$id, id), TRUE)); if (k) id <- paste0(id, "#", k + 1)
  .dg$links[[length(.dg$links) + 1]] <- list(id = id, from = from, to = to, type = type, twoway = twoway, visible = visible)
  col <- LINK_COL[[type]]
  p <- sprintf('<path data-link="%s" data-from="%s" data-to="%s" data-type="%s" data-visible="%s" d="%s" fill="none" stroke="%s" stroke-width="%g"%s%s%s/>',
               dg_esc(id), dg_esc(from), dg_esc(to), type, if (visible) "1" else "0", d, col, width,
               if (dashed) ' stroke-dasharray="6 4"' else "", if (arrow && visible) sprintf(' marker-end="url(#dgA-%s)"', type) else "",
               if (!visible) ' stroke-opacity="0"' else "")
  if (!is.null(label) && nzchar(label) && !is.na(lx)) {
    w <- nchar(label) * 6.4 + 8
    p <- paste0(p, sprintf('<g data-link-label="%s"><rect x="%.1f" y="%.1f" width="%.1f" height="16" rx="4" fill="#fff" opacity=".92"/>%s</g>',
                           dg_esc(id), lx - w / 2, ly - 12, w, dg_text(lx, ly, label, 11, col, weight = "700")))
  }
  p
}
seg <- function(...) { p <- matrix(c(...), ncol = 2, byrow = TRUE); paste0("M", p[1, 1], ",", p[1, 2], paste0(" L", p[-1, 1], ",", p[-1, 2], collapse = "")) }

# ---- types ----------------------------------------------------------------------------------------------------------
dg_layers <- function(d) {
  it <- d$items; n <- length(it); W <- 900; lh <- 96; H <- n * (lh + 10) + 20
  cols <- c("#93B4F8", "#3B82F6", "#1E40AF", "#111827", "#0B1220")[seq_len(n) + if (n <= 3) 1 else 0]
  bg <- character(0); links <- character(0); nodes <- character(0)
  for (i in seq_len(n)) {
    w <- W * (0.48 + 0.52 * (i - 1) / max(1, n - 1)); x <- (W - w) / 2; y <- 10 + (i - 1) * (lh + 10); fc <- if (i == 1) "#0B1220" else "#fff"
    nodes <- c(nodes, dg_node(paste0("n", i), x, y, w, lh, c(dg_box(x, y, w, lh, cols[i], r = 14), dg_text(W / 2, y + 30, lab_of(it[[i]]), 17, fc, weight = "800"),
                                                              dg_text(W / 2, y + 54, dg_wrap(txt_of(it[[i]]), floor(w / 8.2)), 13, fc)), lab_of(it[[i]]), dg_wrap(txt_of(it[[i]]), 40)))
    if (i < n) links <- c(links, dg_link(paste0("n", i), paste0("n", i + 1), seg(W / 2 + 160, y + lh - 14, W / 2 + 160, y + lh + 24), "data", visible = FALSE))
  }
  fg <- character(0)
  if (n >= 3 && !is.null(d$waterline) && !isFALSE(d$waterline)) { yl <- 10 + (lh + 10) * 1 - 5     # iceberg line (Schein), only when asked
    fg <- c(sprintf('<line x1="0" y1="%.1f" x2="%d" y2="%.1f" stroke="#2563EB" stroke-width="2" stroke-dasharray="7 6"/>', yl, W, yl),
            dg_text(W - 6, yl - 6, if (is.character(d$waterline)) d$waterline else "visible arriba, oculto abajo", 11, "#2563EB", "end", "700")) }
  dg_svg(W, H, c(bg, links, nodes, fg))
}

dg_chevrons <- function(d) {
  it <- d$items; n <- length(it); W <- 900; cw <- W / n; ch <- 74; tip <- 22
  maxl <- max(vapply(it, function(x) length(dg_wrap(txt_of(x), floor(cw / 7.4))), 0))
  H <- ch + 34 + maxl * 17 + 10; links <- character(0); nodes <- character(0)
  for (i in seq_len(n)) {
    x0 <- (i - 1) * cw; x1 <- x0 + cw - 4; col <- DG_PAL[(i - 1) %% length(DG_PAL) + 1]
    pts <- if (i == 1) sprintf("%.1f,0 %.1f,0 %.1f,%.1f %.1f,%d %.1f,%d", x0, x1 - tip, x1, ch / 2, x1 - tip, ch, x0, ch)
           else sprintf("%.1f,0 %.1f,0 %.1f,%.1f %.1f,%d %.1f,%d %.1f,%.1f", x0, x1 - tip, x1, ch / 2, x1 - tip, ch, x0, ch, x0 + tip, ch / 2)
    tl <- dg_wrap(txt_of(it[[i]]), floor(cw / 7.4))
    nodes <- c(nodes, dg_node(paste0("n", i), x0, 0, cw - 4, ch + 30 + length(tl) * 17, c(sprintf('<polygon points="%s" fill="%s"/>', pts, col),
           dg_text(x0 + cw / 2 + (if (i > 1) tip / 3 else 0) - 6, ch / 2 - (length(dg_wrap(lab_of(it[[i]]), floor((cw - 40) / 8.5))) - 1) * 9 + 5,
                   dg_wrap(lab_of(it[[i]]), floor((cw - 40) / 8.5)), 14.5, "#fff", weight = "800", lh = 18),
           sprintf('<text x="%.1f" y="%d" font-size="11" fill="%s" text-anchor="middle" font-family="JetBrains Mono, monospace" font-weight="600">PASO %d</text>', x0 + cw / 2 - 6, ch + 18, col, i),
           dg_text(x0 + cw / 2 - 6, ch + 38, tl, 12.5, "#1E293B", lh = 17)), lab_of(it[[i]]), dg_wrap(txt_of(it[[i]]), 40)))
    if (i < n) links <- c(links, dg_link(paste0("n", i), paste0("n", i + 1), seg(x0 + cw / 2, ch / 2 + 20, x0 + cw * 1.5, ch / 2 + 20), "control", visible = FALSE))
  }
  dg_svg(W, H, c(links, nodes))
}

dg_hub <- function(d) {
  it <- d$items; n <- length(it); W <- 900; H <- if (n <= 4) 430 else 600; cx <- W / 2; cy <- H / 2
  rx <- W / 2 - 130; ry <- H / 2 - 58; bw <- 230; bh <- 104; links <- character(0); nodes <- character(0)
  ang <- -pi / 2 + (seq_len(n) - 1) * 2 * pi / n
  if (n == 4) { ang <- c(-pi / 4 * 3, -pi / 4, pi / 4 * 3, pi / 4); rx <- 300; ry <- 150 }
  for (i in seq_len(n)) {
    ex <- cx + rx * cos(ang[i]); ey <- cy + ry * sin(ang[i]); sx <- cx + 92 * cos(atan2(ey - cy, ex - cx)); sy <- cy + 92 * sin(atan2(ey - cy, ex - cx))
    ex2 <- ex - (bw / 2) * sign(round(cos(ang[i]), 6)) * (abs(cos(ang[i])) > 0.3); ey2 <- if (abs(cos(ang[i])) > 0.3) ey else ey - (bh / 2) * sign(sin(ang[i]))
    links <- c(links, dg_link("centre", paste0("n", i), seg(sx, sy, ex2, ey2), "data", arrow = FALSE, width = 2, twoway = TRUE))
  }
  cl <- dg_wrap(d$centre, 18)
  nodes <- c(nodes, dg_node("centre", cx - 92, cy - 92, 184, 184, c(sprintf('<circle cx="%.1f" cy="%.1f" r="92" fill="#111827" stroke="#3B82F6" stroke-width="4"/>', cx, cy),
                     dg_text(cx, cy - (length(cl) - 1) * 9 + 5, cl, 14.5, "#fff", weight = "800", lh = 18)), d$centre %||% "", vapply(it, lab_of, ""), kind = "centre"))
  for (i in seq_len(n)) {
    x <- cx + rx * cos(ang[i]) - bw / 2; y <- cy + ry * sin(ang[i]) - bh / 2; col <- DG_PAL[(i - 1) %% length(DG_PAL) + 1]
    tl <- dg_wrap(txt_of(it[[i]]), 32); ll <- dg_wrap(lab_of(it[[i]]), 30); ll <- ll[seq_len(min(2, length(ll)))]
    nodes <- c(nodes, dg_node(paste0("n", i), x, y, bw, bh, c(dg_box(x, y, bw, bh, "#fff", col, r = 10, sw = 2), sprintf('<rect x="%.1f" y="%.1f" width="%g" height="6" rx="3" fill="%s"/>', x, y, bw, col),
           dg_text(x + bw / 2, y + 26, ll, 13.5, col, weight = "800", lh = 16),
           dg_text(x + bw / 2, y + 30 + 16 * length(ll), tl[seq_len(min(3, length(tl)))], 12, "#1E293B", lh = 15)), lab_of(it[[i]]), strsplit(txt_of(it[[i]]), ";\\s*")[[1]]))
  }
  dg_svg(W, H, c(links, nodes))
}

dg_grid <- function(d) {
  it <- d$items; n <- length(it); nc <- d$cols %||% 2; nr <- ceiling(n / nc); W <- 900; gap <- 14
  cw <- (W - gap * (nc - 1)) / nc; chh <- if (nc >= 4) 118 else 124; H <- nr * (chh + gap); nodes <- character(0)
  for (i in seq_len(n)) {
    r <- (i - 1) %/% nc; c <- (i - 1) %% nc; x <- c * (cw + gap); y <- r * (chh + gap)
    tn <- as.character(it[[i]]$tone %||% ""); col <- if (tn %in% names(DG_TONE)) DG_TONE[[tn]] else DG_PAL[(i - 1) %% length(DG_PAL) + 1]
    tl <- dg_wrap(txt_of(it[[i]]), floor(cw / 7.3))
    nodes <- c(nodes, dg_node(paste0("n", i), x, y, cw, chh, c(dg_box(x, y, cw, chh, "#fff", "#dfe4ea", r = 12), sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="38" rx="12" fill="%s"/>', x, y, cw, col),
           sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="14" fill="%s"/>', x, y + 26, cw, col), dg_text(x + cw / 2, y + 25, lab_of(it[[i]]), 15, "#fff", weight = "800"),
           dg_text(x + cw / 2, y + 64, tl[seq_len(min(3, length(tl)))], 12.5, "#1E293B", lh = 17)), lab_of(it[[i]]), strsplit(txt_of(it[[i]]), "[.;]\\s+")[[1]]))
  }
  dg_svg(W, H, nodes)
}

dg_cycle <- function(d) {
  it <- d$items; n <- length(it); W <- 900; H <- 560; cx <- W / 2; cy <- H / 2 + 6; rx <- 320; ry <- 200; bw <- 210; bh <- 84
  ang <- -pi / 2 + (seq_len(n) - 1) * 2 * pi / n; px <- cx + rx * cos(ang); py <- cy + ry * sin(ang); links <- character(0); nodes <- character(0)
  for (i in seq_len(n)) {
    j <- if (i == n) 1 else i + 1
    a1 <- ang[i] + 0.36; a2 <- ang[j] - 0.36; if (j == 1) a2 <- a2 + 2 * pi
    am <- (a1 + a2) / 2
    links <- c(links, dg_link(paste0("n", i), paste0("n", j), sprintf("M%.1f,%.1f Q%.1f,%.1f %.1f,%.1f",
               cx + (rx - 10) * cos(a1), cy + (ry - 10) * sin(a1), cx + (rx + 40) * cos(am), cy + (ry + 40) * sin(am), cx + (rx - 10) * cos(a2), cy + (ry - 10) * sin(a2)),
               if (j == 1) "feedback" else "data", width = 2.2))
  }
  bg <- c(sprintf('<circle cx="%.1f" cy="%.1f" r="62" fill="#93B4F8" opacity=".25"/>', cx, cy), dg_text(cx, cy + 5, "ciclo", 15, "#111827", weight = "800"))
  for (i in seq_len(n)) {
    col <- DG_PAL[(i - 1) %% length(DG_PAL) + 1]; x <- px[i] - bw / 2; y <- py[i] - bh / 2; tl <- dg_wrap(txt_of(it[[i]]), 30)
    nodes <- c(nodes, dg_node(paste0("n", i), x, y, bw, bh, c(dg_box(x, y, bw, bh, "#fff", col, r = 10, sw = 2),
           sprintf('<circle cx="%.1f" cy="%.1f" r="13" fill="%s"/>', x + 4, y + 4, col), dg_text(x + 4, y + 8.5, as.character(i), 12, "#fff", weight = "800"),
           dg_text(px[i], y + 24, lab_of(it[[i]]), 13.5, col, weight = "800"), dg_text(px[i], y + 43, tl[seq_len(min(3, length(tl)))], 11.8, "#1E293B", lh = 15)),
           lab_of(it[[i]]), strsplit(txt_of(it[[i]]), ";\\s*")[[1]]))
  }
  dg_svg(W, H, c(bg, links, nodes))
}

dg_funnel <- function(d) {
  it <- d$items; n <- length(it); W <- 900; lh <- 70; H <- n * lh + 10; fw <- 470; links <- character(0); nodes <- character(0); cxf <- 20 + fw / 2
  for (i in seq_len(n)) {
    w0 <- fw * (1 - 0.55 * (i - 1) / n); w1 <- fw * (1 - 0.55 * i / n); y <- 5 + (i - 1) * lh; col <- DG_PAL[(i - 1) %% length(DG_PAL) + 1]
    tl <- dg_wrap(txt_of(it[[i]]), 46)
    nodes <- c(nodes, dg_node(paste0("n", i), cxf - w0 / 2, y, w0, lh, c(sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="%s" stroke="#fff" stroke-width="3"/>',
                      cxf - w0 / 2, y, cxf + w0 / 2, y, cxf + w1 / 2, y + lh, cxf - w1 / 2, y + lh, col), dg_text(cxf, y + lh / 2 + 5, lab_of(it[[i]]), 15, "#fff", weight = "800"),
           sprintf('<line x1="%.1f" y1="%.1f" x2="%d" y2="%.1f" stroke="%s" stroke-width="1.5" stroke-dasharray="3 4"/>', cxf + (w0 + w1) / 4 + 6, y + lh / 2, 520, y + lh / 2, col),
           dg_text(530, y + lh / 2 - (length(tl) - 1) * 8 + 4, tl, 12.8, "#1E293B", "start", lh = 16)), lab_of(it[[i]]), dg_wrap(txt_of(it[[i]]), 40)))
    if (i < n) links <- c(links, dg_link(paste0("n", i), paste0("n", i + 1), seg(cxf, y + lh / 2 + 14, cxf, y + lh * 1.5 - 14), "data", visible = FALSE))
  }
  dg_svg(W, H, c(links, nodes))
}

dg_horizons <- function(d) {
  it <- d$items; n <- length(it); W <- 900; H <- 470; x0 <- 60; y0 <- 300; links <- character(0); nodes <- character(0)
  bg <- c(sprintf('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#64748B" stroke-width="2" marker-end="url(#dgArrow)"/>', x0, y0, W - 20, y0),
          sprintf('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#64748B" stroke-width="2" marker-end="url(#dgArrow)"/>', x0, y0, x0, 20),
          dg_text(W - 24, y0 + 22, "Tiempo", 12, "#64748B", "end", "700"),
          sprintf('<text transform="translate(%d,%d) rotate(-90)" font-size="12" fill="#64748B" text-anchor="middle" font-weight="700" font-family="%s">Valor</text>', x0 - 14, 160, DG_FONT))
  bx_of <- function(i) 20 + (i - 1) * (W - 20) / n; bw <- (W - 20) / n - 14
  for (i in seq_len(n)) {
    s <- x0 + 20 + (i - 1) * 220; pk <- s + 230 + (i - 1) * 20; e <- min(W - 30, pk + 200); ht <- 90 + (i - 1) * 75; col <- DG_PAL[i]
    bx <- bx_of(i); tl <- dg_wrap(txt_of(it[[i]]), floor(bw / 7.2))
    curve <- sprintf("M%.1f,%d C%.1f,%d %.1f,%.1f %.1f,%.1f S%.1f,%.1f %.1f,%.1f", s, y0, s + 120, y0, pk - 110, y0 - ht, pk, y0 - ht, e - 40, y0 - ht + 25, e, y0 - ht + 45)
    nodes <- c(nodes, dg_node(paste0("n", i), bx, y0 + 40, bw, 120, c(sprintf('<path d="%s" fill="none" stroke="%s" stroke-width="4"/>', curve, col),
           dg_text(pk, y0 - ht - 12, lab_of(it[[i]]), 14, col, weight = "800"),
           dg_box(bx, y0 + 40, bw, 120, "#fff", col, r = 10, sw = 2), sprintf('<rect x="%.1f" y="%d" width="%.1f" height="6" rx="3" fill="%s"/>', bx, y0 + 40, bw, col),
           dg_text(bx + bw / 2, y0 + 64, lab_of(it[[i]]), 13.5, col, weight = "800"), dg_text(bx + bw / 2, y0 + 86, tl[seq_len(min(4, length(tl)))], 12, "#1E293B", lh = 16)),
           lab_of(it[[i]]), strsplit(txt_of(it[[i]]), ";\\s*")[[1]]))
    if (i < n) links <- c(links, dg_link(paste0("n", i), paste0("n", i + 1), seg(bx + bw - 6, y0 + 52, bx_of(i + 1) + 6, y0 + 52), "creates", width = 3))
  }
  dg_svg(W, H, c(bg, links, nodes))
}

dg_tree <- function(d) {
  it <- d$items; n <- length(it); W <- 900; gap <- 18; cw <- (W - gap * (n - 1)) / n
  maxk <- max(vapply(it, function(x) length(unlist(x$children)), 0)); H <- 70 + 50 + 64 + 30 + maxk * 52 + 10; links <- character(0); nodes <- character(0)
  rw <- 420; yb <- 60; ych <- 120
  nodes <- c(nodes, dg_node("root", (W - rw) / 2, 4, rw, 56, c(dg_box((W - rw) / 2, 4, rw, 56, "#111827", "#3B82F6", r = 12, sw = 3), dg_text(W / 2, 38, d$root, 16, "#fff", weight = "800")),
                            d$root %||% "", vapply(it, lab_of, ""), kind = "root"))
  for (i in seq_len(n)) {
    x <- (i - 1) * (cw + gap); col <- DG_PAL[(i - 1) %% length(DG_PAL) + 1]; kids <- unlist(it[[i]]$children); cid <- paste0("c", i)
    links <- c(links, dg_link("root", cid, seg(W / 2, yb, W / 2, yb + 30, x + cw / 2, yb + 30, x + cw / 2, ych), "creates", arrow = FALSE))
    ll <- dg_wrap(lab_of(it[[i]]), floor(cw / 8.6))
    nodes <- c(nodes, dg_node(cid, x, ych, cw, 56, c(dg_box(x, ych, cw, 56, col, r = 10), dg_text(x + cw / 2, ych + 33 - (length(ll) - 1) * 8, ll, 14, "#fff", weight = "800", lh = 17)),
                              lab_of(it[[i]]), kids))
    for (k in seq_along(kids)) {
      ky <- ych + 56 + 18 + (k - 1) * 52; kl <- dg_wrap(kids[k], floor((cw - 40) / 6.8)); kl <- kl[seq_len(min(2, length(kl)))]; kid <- paste0(cid, ".", k)
      links <- c(links, dg_link(cid, kid, seg(x + 14, ych + 56, x + 14, ky + 20, x + 28, ky + 20), "creates", arrow = FALSE, width = 1.5))
      nodes <- c(nodes, dg_node(kid, x + 28, ky, cw - 30, 40, c(dg_box(x + 28, ky, cw - 30, 40, "#fff", col, r = 8, sw = 1.5),
                                dg_text(x + 28 + (cw - 30) / 2, ky + 25 - (length(kl) - 1) * 7, kl, 12, "#1E293B", lh = 14)), kids[k]))
    }
  }
  dg_svg(W, H, c(links, nodes))
}

# ---- richer types ----------------------------------------------------------------------------------------------------------
# matrix   2x2 positioning: x_axis/y_axis {label, low, high}, quadrants [TL, TR, BL, BR], items {label, text, x, y (0-1), tone, lx, ly (label offset px)}
# flow     process flow: lanes [..], nodes {id, label, text, lane, col, type: start|step|decision|end|ai}, edges {from, to, label, etype, dashed}
# fishbone root causes: head (the problem), items {label, causes: [..]}
# timeline phased roadmap: axis_label, phases {label, start, end, items: [..], tone}, milestones {at, label}

dg_tone <- function(t, i) { t <- as.character(t %||% ""); if (t %in% names(DG_TONE)) DG_TONE[[t]] else DG_PAL[(i - 1) %% length(DG_PAL) + 1] }

dg_matrix <- function(d) {
  W <- 900; H <- 580; x0 <- 100; x1 <- 870; y0 <- 20; y1 <- 500; mx <- (x0 + x1) / 2; my <- (y0 + y1) / 2; b <- character(0); nodes <- character(0)
  tint <- c("#EEF3FE", "#F1F3F6", "#E6ECF8", "#F4F5F8"); q <- unlist(d$quadrants) %||% rep("", 4)
  qs <- list(c(x0, y0), c(mx, y0), c(x0, my), c(mx, my))
  for (k in 1:4) b <- c(b, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>', qs[[k]][1], qs[[k]][2], (x1 - x0) / 2, (y1 - y0) / 2, tint[k]),
                        dg_text(qs[[k]][1] + (if (k %% 2) 12 else (x1 - x0) / 2 - 12), qs[[k]][2] + 22, dg_wrap(q[k] %||% "", 34), 12.5, "#64748B", if (k %% 2) "start" else "end", "700"))
  b <- c(b, sprintf('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#64748B" stroke-width="2" marker-end="url(#dgArrow)"/>', x0, y1, x1 + 12, y1),
         sprintf('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#64748B" stroke-width="2" marker-end="url(#dgArrow)"/>', x0, y1, x0, y0 - 6),
         sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="#c8d0da" stroke-dasharray="5 5"/>', mx, y0, mx, y1),
         sprintf('<line x1="%d" y1="%.1f" x2="%d" y2="%.1f" stroke="#c8d0da" stroke-dasharray="5 5"/>', x0, my, x1, my),
         dg_text(x0, y1 + 20, d$x_axis$low %||% "Bajo", 11.5, "#64748B", "start"), dg_text(x1, y1 + 20, d$x_axis$high %||% "Alto", 11.5, "#64748B", "end"),
         dg_text(mx, y1 + 42, d$x_axis$label %||% "", 13, "#111827", weight = "800"),
         dg_text(x0 - 10, y1 - 4, d$y_axis$low %||% "Bajo", 11.5, "#64748B", "end"), dg_text(x0 - 10, y0 + 12, d$y_axis$high %||% "Alto", 11.5, "#64748B", "end"),
         sprintf('<text transform="translate(%d,%.1f) rotate(-90)" font-size="13" font-weight="800" fill="#111827" text-anchor="middle" font-family="%s">%s</text>', 24, my, DG_FONT, dg_esc(d$y_axis$label %||% "")))
  for (i in seq_along(d$items)) {
    it <- d$items[[i]]; cx <- x0 + as.numeric(it$x) * (x1 - x0); yy <- it[["y"]] %||% it[["TRUE"]]; cy <- y1 - as.numeric(yy) * (y1 - y0); col <- dg_tone(it$tone, i)
    r <- as.numeric(it$size %||% 15); right <- as.numeric(it$x) < 0.72; ax <- if (right) cx + r + 8 else cx - r - 8; an <- if (right) "start" else "end"; ay <- cy
    lead <- ""
    if (!is.null(it$lx) || !is.null(it$ly)) {           # label moved away from crowded points, with a leader line
      lx <- as.numeric(it$lx %||% 0); ly <- as.numeric(it$ly %||% 0); ax <- cx + lx; ay <- cy + ly; an <- if (lx < 0) "end" else "start"
      lead <- sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1.2" stroke-dasharray="3 3"/>', cx, cy, ax + (if (lx < 0) 4 else -4), ay - 4, col)
    }
    ll <- dg_wrap(it$label, 26); tl <- dg_wrap(it$text %||% "", 30); tl <- tl[seq_len(min(3, length(tl)))]
    tw <- max(nchar(c(ll, tl))) * 6.6; bx <- if (an == "start") ax else ax - tw
    nodes <- c(nodes, dg_node(paste0("n", i), min(cx - r, bx), min(cy - r, ay - 16), max(cx + r, bx + tw) - min(cx - r, bx), max(cy + r, ay + 14 * (length(ll) + length(tl)) + 4) - min(cy - r, ay - 16),
           c(lead, sprintf('<circle cx="%.1f" cy="%.1f" r="%g" fill="%s" stroke="#fff" stroke-width="3"/>', cx, cy, r, col),
             dg_text(ax, ay - 2, ll, 13.5, col, an, "800", lh = 16), dg_text(ax, ay + 14 * length(ll) + 2, tl, 11.5, "#334155", an, lh = 14)),
           it$label %||% "", strsplit(it$text %||% "", ";\\s*")[[1]]))
  }
  dg_svg(W, H, c(b, nodes))
}

dg_flow <- function(d) {
  fnodes <- d$nodes; lanes <- unlist(d$lanes) %||% unique(vapply(fnodes, function(n) n$lane %||% "", "")); W <- 900
  ncol <- max(vapply(fnodes, function(n) as.numeric(n$col), 0)); lw <- if (length(lanes) > 1 || nzchar(lanes[1])) 118 else 10
  colw <- (W - lw - 10) / ncol; nw <- min(170, colw - 22); nh <- 80; lh <- 128; H <- length(lanes) * lh + 10; bg <- character(0); links <- character(0); nodes <- character(0)
  pos <- list(); typ <- list()
  for (k in seq_along(lanes)) {
    y <- 5 + (k - 1) * lh
    bg <- c(bg, sprintf('<rect x="0" y="%.1f" width="%d" height="%d" rx="10" fill="%s"/>', y, W, lh - 6, if (k %% 2) "#f5f7fa" else "#eef2f7"))
    if (lw > 10) bg <- c(bg, sprintf('<rect x="0" y="%.1f" width="%d" height="%d" rx="10" fill="#111827"/>', y, lw - 10, lh - 6),
                         dg_text((lw - 10) / 2, y + (lh - 6) / 2 + 5 - (length(dg_wrap(lanes[k], 13)) - 1) * 8, dg_wrap(lanes[k], 13), 12.5, "#fff", weight = "800", lh = 16))
  }
  for (n in fnodes) { k <- max(1, match(n$lane %||% lanes[1], lanes)); pos[[as.character(n$id)]] <- c(lw + (as.numeric(n$col) - 0.5) * colw, 5 + (k - 1) * lh + (lh - 6) / 2)
                      typ[[as.character(n$id)]] <- n$type %||% "step" }
  edge_pt <- function(id, side) { p <- pos[[as.character(id)]]; switch(side, r = p + c(nw / 2, 0), l = p - c(nw / 2, 0), t = p - c(0, nh / 2), b = p + c(0, nh / 2)) }
  for (e in d$edges) {
    fr <- as.character(e$from); to <- as.character(e$to); a <- pos[[fr]]; z <- pos[[to]]; if (is.null(a) || is.null(z)) next
    if (z[1] > a[1] + 1) {
      p1 <- edge_pt(fr, "r"); p2 <- edge_pt(to, "l"); xm <- (p1[1] + p2[1]) / 2
      path <- if (abs(p1[2] - p2[2]) < 1) seg(p1[1], p1[2], p2[1], p2[2]) else seg(p1[1], p1[2], xm, p1[2], xm, p2[2], p2[1], p2[2])
      lx <- xm; ly <- (p1[2] + p2[2]) / 2 - 6; if (abs(p1[2] - p2[2]) < 1) ly <- p1[2] - 8
    } else if (abs(z[1] - a[1]) < 1) {
      up <- z[2] < a[2]; p1 <- edge_pt(fr, if (up) "t" else "b"); p2 <- edge_pt(to, if (up) "b" else "t")
      path <- seg(p1[1], p1[2], p2[1], p2[2]); lx <- p1[1] + 8; ly <- (p1[2] + p2[2]) / 2
    } else {                                                    # loop back: route under the source and target
      p1 <- edge_pt(fr, "b"); p2 <- edge_pt(to, "b"); yb <- max(p1[2], p2[2]) + 20
      path <- seg(p1[1], p1[2], p1[1], yb, p2[1], yb, p2[1], p2[2]); lx <- (p1[1] + p2[1]) / 2; ly <- yb - 5
    }
    et <- e$etype %||% (if (isTRUE(e$dashed)) "feedback" else if (identical(typ[[fr]], "decision")) "control" else if (identical(typ[[to]], "ai")) "event" else "data")
    links <- c(links, dg_link(fr, to, path, et, dashed = isTRUE(e$dashed), label = e$label, lx = lx, ly = ly, twoway = isTRUE(e$twoway)))
  }
  for (i in seq_along(fnodes)) {
    n <- fnodes[[i]]; id <- as.character(n$id); p <- pos[[id]]; ty <- n$type %||% "step"; col <- dg_tone(n$tone, i); if (ty == "ai") col <- "#5B6B8C"
    ll <- dg_wrap(n$label, floor(nw / 7.6)); ll <- ll[seq_len(min(2, length(ll)))]; tl <- dg_wrap(n$text %||% "", floor(nw / 6.4)); tl <- tl[seq_len(min(3, length(tl)))]
    if (ty == "decision") {
      hw <- nw / 2 + 6; hh <- nh / 2 + 8; dl <- dg_wrap(n$label, floor(nw / 8.2)); dl <- dl[seq_len(min(3, length(dl)))]
      body <- c(sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#EEF3FE" stroke="#3B82F6" stroke-width="2.5"/>', p[1], p[2] - hh, p[1] + hw, p[2], p[1], p[2] + hh, p[1] - hw, p[2]),
                dg_text(p[1], p[2] + 4 - (length(dl) - 1) * 6.5, dl, 11.5, "#1E3A8A", weight = "800", lh = 13))
      nodes <- c(nodes, dg_node(id, p[1] - hw, p[2] - hh, 2 * hw, 2 * hh, body, n$label %||% "", strsplit(n$text %||% "", "[;,]\\s*")[[1]], kind = "decision"))
    } else {
      fill <- if (ty %in% c("start", "end")) "#111827" else "#fff"; fc <- if (ty %in% c("start", "end")) "#fff" else col
      body <- c(dg_box(p[1] - nw / 2, p[2] - nh / 2, nw, nh, fill, col, r = if (ty %in% c("start", "end")) nh / 2 else 9, sw = 2),
                if (ty == "ai") sprintf('<text x="%.1f" y="%.1f" font-size="9.5" fill="#5B6B8C" font-family="JetBrains Mono, monospace" font-weight="700">AI</text>', p[1] + nw / 2 - 20, p[2] - nh / 2 + 13),
                dg_text(p[1], p[2] - nh / 2 + 20, ll, 12.8, fc, weight = "800", lh = 15),
                dg_text(p[1], p[2] - nh / 2 + 22 + 15 * length(ll), tl, 10.8, if (ty %in% c("start", "end")) "#dce6f2" else "#334155", lh = 13))
      nodes <- c(nodes, dg_node(id, p[1] - nw / 2, p[2] - nh / 2, nw, nh, body, n$label %||% "", strsplit(n$text %||% "", "[;,]\\s*")[[1]], kind = ty))
    }
  }
  dg_svg(W, H, c(bg, links, nodes))
}

dg_fishbone <- function(d) {
  it <- d$items; n <- length(it); W <- 900; sy <- 230; H <- 460; hx <- 700; bg <- character(0); links <- character(0); nodes <- character(0)
  hl <- dg_wrap(d$head, 20); hl <- hl[seq_len(min(5, length(hl)))]
  bg <- c(sprintf('<line x1="30" y1="%d" x2="%d" y2="%d" stroke="#111827" stroke-width="5"/>', sy, hx, sy),
          sprintf('<polygon points="%d,%d %d,%d %d,%d" fill="#111827"/>', hx - 4, sy - 14, hx + 18, sy, hx - 4, sy + 14))
  nodes <- c(nodes, dg_node("head", hx + 22, sy - 62, W - hx - 24, 124, c(dg_box(hx + 22, sy - 62, W - hx - 24, 124, "#2563EB", r = 12),
             dg_text(hx + 22 + (W - hx - 24) / 2, sy - 30 - (length(hl) - 1) * 4, hl, 13, "#fff", weight = "800", lh = 16)), d$head %||% "", vapply(it, lab_of, ""), kind = "head"))
  ntop <- ceiling(n / 2); slots <- function(m) if (m == 1) 420 else seq(260, 650, length.out = m)
  xs_top <- slots(ntop); xs_bot <- slots(n - ntop)
  for (i in seq_len(n)) {
    top <- i <= ntop; bx <- if (top) xs_top[i] else xs_bot[i - ntop]; col <- DG_PAL[(i - 1) %% length(DG_PAL) + 1]
    ey <- if (top) 46 else H - 46; ex <- bx - 70; bid <- paste0("b", i); cs <- unlist(it[[i]]$causes)
    links <- c(links, dg_link(bid, "head", seg(ex, ey, bx, sy, hx + 20, sy), "data", arrow = FALSE, width = 3))
    nodes <- c(nodes, dg_node(bid, ex - 78, if (top) ey - 38 else ey + 4, 156, 34, c(dg_box(ex - 78, if (top) ey - 38 else ey + 4, 156, 34, col, r = 8),
                              dg_text(ex, if (top) ey - 16 else ey + 26, dg_wrap(it[[i]]$label, 22)[1], 12.5, "#fff", weight = "800")), it[[i]]$label %||% "", cs))
    m <- length(cs)
    for (k in seq_len(m)) {
      f <- k / (m + 1); px <- bx + (ex - bx) * f; py <- sy + (ey - sy) * f; kid <- paste0(bid, ".", k)
      tl <- dg_wrap(cs[k], 26); tl <- tl[seq_len(min(2, length(tl)))]
      links <- c(links, dg_link(kid, "head", seg(px, py, bx, sy, hx + 20, sy), "event", arrow = FALSE, visible = FALSE))
      nodes <- c(nodes, dg_node(kid, px - 20 - max(nchar(tl)) * 5.8, py - 10, max(nchar(tl)) * 5.8 + 22, 14 * length(tl) + 6,
              c(sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1.5"/>', px, py, px - 16, py, col),
                sprintf('<circle cx="%.1f" cy="%.1f" r="3" fill="%s"/>', px, py, col),
                dg_text(px - 20, py + 4 - (length(tl) - 1) * 6.5, tl, 11, "#1E293B", "end", lh = 13)), cs[k], kind = "cause"))
    }
  }
  dg_svg(W, H, c(bg, links, nodes))
}

dg_timeline <- function(d) {
  ph <- d$phases; n <- length(ph); W <- 900; x0 <- 20; x1 <- 880; links <- character(0); nodes <- character(0)
  st <- vapply(ph, function(p) as.numeric(p$start), 0); en <- vapply(ph, function(p) as.numeric(p$end), 0)
  lo <- min(st); hi <- max(en); sx <- function(v) x0 + (v - lo) / max(hi - lo, 1e-9) * (x1 - x0)
  rows <- integer(n); last <- numeric(0)
  for (i in seq_len(n)) { r <- which(last <= st[i] + 1e-9)[1]; if (is.na(r)) { last <- c(last, en[i]); r <- length(last) } else last[r] <- en[i]; rows[i] <- r }
  nr <- max(rows); bar_y <- function(r) 60 + (r - 1) * 46
  card_top <- bar_y(nr) + 52
  cards <- lapply(seq_len(n), function(i) { w <- max(sx(en[i]) - sx(st[i]) - 8, 120)
    unlist(lapply(unlist(ph[[i]]$items), function(t) { l <- dg_wrap(t, floor(w / 6.6)); c(paste0("@@B ", l[1]), if (length(l) > 1) paste0("   ", l[-1])) })) })
  ch <- max(vapply(cards, length, 0)) * 15 + 20; H <- card_top + (if (any(lengths(cards) > 0)) ch * (if (nr > 1) nr else 1) else 0) + 10
  bg <- c(sprintf('<line x1="%d" y1="34" x2="%d" y2="34" stroke="#64748B" stroke-width="2" marker-end="url(#dgArrow)"/>', x0, x1 + 10),
          dg_text(x1, 52, d$axis_label %||% "", 11, "#64748B", "end", "700"))
  tk <- if (!is.null(d$ticks)) as.numeric(unlist(d$ticks)) else pretty(c(lo, hi)); tk <- tk[tk >= lo & tk <= hi]
  for (v in tk) bg <- c(bg, sprintf('<line x1="%.1f" y1="30" x2="%.1f" y2="38" stroke="#64748B"/>', sx(v), sx(v)), dg_text(sx(v), 22, as.character(v), 11, "#64748B"))
  for (m in d$milestones) bg <- c(bg, sprintf('<polygon points="%.1f,26 %.1f,34 %.1f,42 %.1f,34" fill="#3B82F6" stroke="#0B1220"/>', sx(m$at), sx(m$at) + 8, sx(m$at), sx(m$at) - 8),
                                  dg_text(sx(m$at), 12, m$label, 10.5, "#1E3A8A", weight = "800"))
  for (i in seq_len(n)) {
    col <- dg_tone(ph[[i]]$tone, i); xa <- sx(st[i]) + 3; w <- max(sx(en[i]) - sx(st[i]) - 6, 40); y <- bar_y(rows[i])
    body <- c(dg_box(xa, y, w, 36, col, r = 8), dg_text(xa + w / 2, y + 23, dg_wrap(ph[[i]]$label, floor(w / 7.4))[1], 12.5, "#fff", weight = "800"))
    hgt <- 36
    if (length(cards[[i]])) {
      cy <- card_top + (rows[i] - 1) * (if (nr > 1) ch else 0); cw <- max(w, 120); cx <- min(xa, W - cw - 2)
      body <- c(body, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-dasharray="3 3"/>', xa + 12, y + 36, xa + 12, cy, col),
                dg_box(cx, cy, cw, length(cards[[i]]) * 15 + 14, "#fff", col, r = 8, sw = 1.5),
                gsub(">@@B ", ">&#8226; ", dg_text(cx + 8, cy + 18, cards[[i]], 11.3, "#1E293B", "start", lh = 15), fixed = TRUE))
      hgt <- cy + length(cards[[i]]) * 15 + 14 - y
    }
    nodes <- c(nodes, dg_node(paste0("p", i), xa, y, w, hgt, body, ph[[i]]$label %||% "", unlist(ph[[i]]$items)))
    if (i < n) { j <- i + 1; links <- c(links, dg_link(paste0("p", i), paste0("p", j), seg(xa + w / 2, 34, sx(st[j]) + 3 + max(sx(en[j]) - sx(st[j]) - 6, 40) / 2, 34), "control", arrow = FALSE, visible = FALSE)) }
  }
  dg_svg(W, H, c(bg, links, nodes))
}

DG_RENDER <- list(layers = dg_layers, chevrons = dg_chevrons, hub = dg_hub, grid = dg_grid, cycle = dg_cycle, funnel = dg_funnel, horizons = dg_horizons,
                  tree = dg_tree, matrix = dg_matrix, flow = dg_flow, fishbone = dg_fishbone, timeline = dg_timeline)

# Render a diagram and return the SVG plus its design model (nodes, links) for the story player.
diagram_render <- function(d) {
  dg_reset(); f <- DG_RENDER[[d$type %||% ""]]
  if (is.null(f)) return(list(svg = paste0("<p>Tipo de diagrama desconocido: ", dg_esc(d$type), "</p>"), nodes = list(), links = list(), ok = FALSE))
  svg <- tryCatch(f(d), error = function(e) paste0("<p>No se pudo dibujar el diagrama: ", dg_esc(conditionMessage(e)), "</p>"))
  list(svg = svg, nodes = .dg$nodes, links = .dg$links, ok = !grepl("^<p>", svg))
}
diagram_svg <- function(d) diagram_render(d)$svg

diagram_card <- function(d, applied_label = "Para qu\u00e9 sirve") {
  r <- diagram_render(d)
  tags$div(class = "diagram-card",
    tags$div(class = "dc-kicker", d$subtitle %||% ""),
    tags$h4(class = "dc-title", d$title),
    tags$div(class = "dc-svg", HTML(r$svg)),
    if (r$ok) story_player_ui(d, r),
    if (length(d$reading) || length(d$applied) || length(d$source)) tags$div(class = "dc-panel",
      if (length(d$reading)) tags$div(class = "dc-col", tags$div(class = "dc-h", "C\u00f3mo leer el diagrama"), tags$ul(lapply(unlist(d$reading), tags$li))),
      if (length(d$applied) || length(d$source)) tags$div(class = "dc-col", tags$div(class = "dc-h", applied_label), tags$p(d$applied %||% ""),
               if (!is.null(d$source)) tags$div(class = "cb-source", d$source))))
}
