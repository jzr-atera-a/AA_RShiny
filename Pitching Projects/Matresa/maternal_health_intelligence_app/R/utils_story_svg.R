# R/utils_story_svg.R
# ==============================================================================
# Layout and SVG for story diagrams.
#
# Two things the motion engine depends on, so they are decided here and not in
# the player:
#
#   1. EVERY LINK IS A <path>. The player walks packets with
#      getPointAtLength(), which needs a geometry element with a length. A
#      <line> would work in a modern browser and fail in an older one, so links
#      are always cubic paths.
#
#   2. EVERY NODE IS CENTRED ON ITS OWN ORIGIN. The rect is drawn at
#      (-w/2, -h/2) and the outer <g> carries translate(x, y). That means the
#      inner <g> can be scaled with a plain `scale(s) translate(dx, dy)`
#      attribute and it grows about its own centre, with no translate-back
#      arithmetic and no risk of clobbering the outer translate.
#
# Layout is deterministic: same design, same picture, every time.
# ==============================================================================

STORY_NODE_W <- 168
STORY_NODE_H <- 62
STORY_COL_GAP <- 108
STORY_ROW_GAP <- 34
STORY_MARGIN <- 36

# ------------------------------------------------------------------------------
# Layered layout. Layer = longest path from a source, feedback links ignored so
# a loop cannot push a block to the right for ever.
# ------------------------------------------------------------------------------
story_layout <- function(d, dir = c("h", "v"), max_cols = 5L) {
  dir <- match.arg(dir)
  # A 4:5 frame is taller than it is wide, so a left-to-right diagram letterboxes
  # into a thin strip in the middle of it and the text shrinks to nothing. The
  # vertical layout is the actual fix: layers run DOWN the frame and wrap at
  # three across, which fills a portrait canvas instead of hiding in it.
  if (dir == "v") max_cols <- 2L
  ids <- d$components$id
  # Feedback links and back edges are both excluded: what remains is a DAG, so
  # the longest path is defined and the layering cannot flatten.
  drop <- d$connections$type %in% STORY_FEEDBACK | story_back_edges(d)
  cn <- d$connections[!drop, , drop = FALSE]

  layer <- setNames(rep(0L, length(ids)), ids)
  # Longest path, relaxed. A design with a cycle has no longest path, so the
  # value is capped as well as the iteration count: without the cap, every pass
  # round the loop pushes a block one column further right and the diagram ends
  # up thousands of pixels wide.
  cap <- max(1L, length(ids) - 1L)
  for (iter in seq_len(length(ids) + 1L)) {
    changed <- FALSE
    for (i in seq_len(nrow(cn))) {
      cand <- min(cap, layer[[cn$from[i]]] + 1L)
      if (cand > layer[[cn$to[i]]]) { layer[[cn$to[i]]] <- cand; changed <- TRUE }
    }
    if (!changed) break
  }

  ord <- story_build_order(d)
  comp <- d$components
  comp$layer <- as.integer(layer[comp$id])
  comp$rank <- match(comp$id, ord)

  # A long chain laid out in one row becomes an unreadable strip: eight blocks
  # at 168 px each is nearly 2,000 px wide against 230 px tall, so scaling it
  # to the page shrinks the text to nothing. Past max_cols the layers wrap onto
  # a second band. Reading order is unchanged: left to right, then down.
  comp$band <- comp$layer %/% max_cols
  comp$col <- comp$layer %% max_cols
  n_bands <- max(comp$band) + 1L
  n_cols <- if (n_bands > 1L) max_cols else max(comp$col) + 1L

  col_w <- STORY_NODE_W + STORY_COL_GAP
  row_h <- STORY_NODE_H + STORY_ROW_GAP

  # Rows needed inside each band, so bands stack without overlapping.
  band_rows <- vapply(seq_len(n_bands) - 1L, function(b) {
    sel <- comp[comp$band == b, , drop = FALSE]
    if (!nrow(sel)) return(1L)
    max(table(sel$col))
  }, integer(1))
  band_h <- band_rows * row_h - STORY_ROW_GAP
  band_gap <- if (n_bands > 1L) 46 else 0
  band_y0 <- cumsum(c(0, head(band_h + band_gap, -1)))

  width <- 2 * STORY_MARGIN + n_cols * col_w - STORY_COL_GAP
  height <- 2 * STORY_MARGIN + sum(band_h) + band_gap * (n_bands - 1L)

  comp$x <- NA_real_; comp$y <- NA_real_

  if (dir == "h") {
    for (b in sort(unique(comp$band))) {
      for (L in sort(unique(comp$col[comp$band == b]))) {
        sel <- which(comp$band == b & comp$col == L)
        sel <- sel[order(comp$rank[sel])]
        k <- length(sel)
        block_h <- k * row_h - STORY_ROW_GAP
        y0 <- STORY_MARGIN + band_y0[b + 1L] + (band_h[b + 1L] - block_h) / 2 +
          STORY_NODE_H / 2
        comp$x[sel] <- STORY_MARGIN + L * col_w + STORY_NODE_W / 2
        comp$y[sel] <- y0 + (seq_len(k) - 1L) * row_h
      }
    }
  } else {
    # Vertical: one ROW per layer, members spread across it, wrapping at three.
    row_i <- 0L
    widest <- 1L
    rows <- list()
    for (L in sort(unique(comp$layer))) {
      sel <- which(comp$layer == L)
      sel <- sel[order(comp$rank[sel])]
      for (chunk in split(sel, ceiling(seq_along(sel) / max_cols))) {
        rows[[length(rows) + 1L]] <- chunk
        widest <- max(widest, length(chunk))
      }
    }
    width <- 2 * STORY_MARGIN + widest * col_w - STORY_COL_GAP
    height <- 2 * STORY_MARGIN + length(rows) * row_h - STORY_ROW_GAP
    for (r in seq_along(rows)) {
      chunk <- rows[[r]]
      k <- length(chunk)
      block_w <- k * col_w - STORY_COL_GAP
      x0 <- (width - block_w) / 2 + STORY_NODE_W / 2
      comp$x[chunk] <- x0 + (seq_len(k) - 1L) * col_w
      comp$y[chunk] <- STORY_MARGIN + (r - 1L) * row_h + STORY_NODE_H / 2
    }
    comp$band <- 0L
    comp$col <- 0L
  }

  d$components <- comp
  d$width <- width
  d$height <- height
  d$dir <- dir
  d
}

# ------------------------------------------------------------------------------
# Edge geometry. A cubic from the right edge of the source to the left edge of
# the target, bowed when the two sit in the same column so the path still has a
# length to walk.
# ------------------------------------------------------------------------------
# The midpoint of the cubic we actually drew, at t = 0.5. Labels used to sit
# at the midpoint of the straight line between the two nodes, which for a back
# edge or a same-layer bow is nowhere near the curve: that is how "scores" and
# "correct" came to overprint each other on the prediction pipeline.
.story_path_mid <- function(pth) {
  v <- as.numeric(regmatches(pth, gregexpr("-?[0-9.]+", pth))[[1]])
  if (length(v) < 8L) return(c(NA_real_, NA_real_))
  m <- matrix(v[1:8], ncol = 2L, byrow = TRUE)   # P0, C1, C2, P3
  c((m[1, 1] + 3 * m[2, 1] + 3 * m[3, 1] + m[4, 1]) / 8,
    (m[1, 2] + 3 * m[2, 2] + 3 * m[3, 2] + m[4, 2]) / 8)
}

.story_edge_path <- function(ax, ay, bx, by, same_layer, back, dir = "h") {
  hw <- STORY_NODE_W / 2; hh <- STORY_NODE_H / 2
  if (dir == "v") {
    # Vertical: leave the bottom edge, enter the top edge.
    if (same_layer) {
      x1 <- ax + if (bx > ax) hw else -hw; y1 <- ay - hh * 0.2
      x2 <- bx + if (bx > ax) -hw else hw; y2 <- by - hh * 0.2
      k <- 38
      return(sprintf("M %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f",
                     x1, y1, x1, y1 - k, x2, y2 - k, x2, y2))
    }
    if (back) {
      x1 <- ax + hw; y1 <- ay
      x2 <- bx + hw; y2 <- by
      out <- 46 + abs(ay - by) * 0.05
      return(sprintf("M %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f",
                     x1, y1, x1 + out, y1, x2 + out, y2, x2, y2))
    }
    x1 <- ax; y1 <- ay + hh
    x2 <- bx; y2 <- by - hh
    k <- max(24, (y2 - y1) * 0.45)
    return(sprintf("M %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f",
                   x1, y1, x1, y1 + k, x2, y2 - k, x2, y2))
  }
  if (same_layer) {
    # Vertical neighbours: bow out to the right.
    x1 <- ax + hw * 0.2; y1 <- ay + if (by > ay) hh else -hh
    x2 <- bx + hw * 0.2; y2 <- by + if (by > ay) -hh else hh
    k <- 54
    return(sprintf("M %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f",
                   x1, y1, x1 + k, y1, x2 + k, y2, x2, y2))
  }
  if (back) {
    # Right to left: leave the bottom, return underneath.
    x1 <- ax; y1 <- ay + hh
    x2 <- bx; y2 <- by + hh
    dip <- 46 + abs(ax - bx) * 0.06
    return(sprintf("M %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f",
                   x1, y1, x1, y1 + dip, x2, y2 + dip, x2, y2))
  }
  x1 <- ax + hw; y1 <- ay
  x2 <- bx - hw; y2 <- by
  k <- max(28, (x2 - x1) * 0.45)
  sprintf("M %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f",
          x1, y1, x1 + k, y1, x2 - k, y2, x2, y2)
}

.esc <- function(x) {
  x <- as.character(x)
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  gsub("\"", "&quot;", x, fixed = TRUE)
}

# Wrap a label into at most two lines that fit the node.
.story_wrap <- function(txt, max_chars = 22) {
  w <- strsplit(trimws(txt), "\\s+")[[1]]
  if (!length(w)) return("")
  lines <- character(0); cur <- ""
  for (word in w) {
    cand <- if (nzchar(cur)) paste(cur, word) else word
    if (nchar(cand) > max_chars && nzchar(cur)) { lines <- c(lines, cur); cur <- word }
    else cur <- cand
  }
  lines <- c(lines, cur)
  if (length(lines) > 2) {
    lines <- c(lines[1], paste0(substr(lines[2], 1, max_chars - 1), "\u2026"))
  }
  lines
}

# ------------------------------------------------------------------------------
# story_svg(): the diagram as a self-contained SVG string.
# No external CSS, no web font, no CDN. Everything the recorder needs to
# serialise is an inline attribute, because classes and external styles are
# lost the moment the SVG is drawn into a canvas.
# ------------------------------------------------------------------------------
story_svg <- function(d, svg_id, dir = c("h", "v")) {
  dir <- match.arg(dir)
  d <- story_layout(d, dir)
  comp <- d$components
  cn <- d$connections
  W <- d$width; H <- d$height

  # Markers, one per colour used, so an arrowhead matches its link.
  types <- unique(cn$type)
  cols <- unique(story_link_colour(types))
  defs <- paste0(vapply(cols, function(col) {
    sprintf(paste0('<marker id="%s-arw-%s" viewBox="0 0 10 10" refX="9" refY="5" ',
                   'markerWidth="6" markerHeight="6" orient="auto-start-reverse">',
                   '<path d="M 0 0 L 10 5 L 0 10 z" fill="%s"/></marker>'),
            svg_id, sub("#", "", col), col)
  }, character(1)), collapse = "")

  # Pass one: the geometry, and where each label wants to sit.
  n_ln  <- nrow(cn)
  paths <- character(n_ln)
  backs <- logical(n_ln)
  lx <- ly <- rep(NA_real_, n_ln); lw <- rep(0, n_ln)
  for (i in seq_len(n_ln)) {
    a <- comp[match(cn$from[i], comp$id), ]
    b <- comp[match(cn$to[i], comp$id), ]
    same <- a$layer == b$layer
    backs[i] <- if (dir == "v") b$y < a$y else (b$x < a$x || a$band != b$band)
    paths[i] <- .story_edge_path(a$x, a$y, b$x, b$y, same, backs[i], dir)
    lbl <- cn$label[i] %||% ""
    if (nzchar(lbl)) {
      m <- .story_path_mid(paths[i])
      lx[i] <- m[1]; ly[i] <- m[2] - 6
      lw[i] <- nchar(lbl) * 5.2          # Helvetica at 10px, near enough
    }
  }

  # Pass two: lift a label off any node box it landed on, then off its
  # neighbours. Both are cheap, and an unreadable label is worse than a
  # label a few pixels from its line.
  placed <- which(!is.na(lx))
  for (i in placed) for (j in seq_len(nrow(comp))) {
    if (abs(lx[i] - comp$x[j]) < STORY_NODE_W / 2 + lw[i] / 2 - 6 &&
        abs(ly[i] - comp$y[j]) < STORY_NODE_H / 2 + 7) {
      ly[i] <- comp$y[j] - STORY_NODE_H / 2 - 7
    }
  }
  for (pass in seq_len(14L)) {
    moved <- FALSE
    for (p in placed) for (q in placed) {
      if (q <= p) next
      if (abs(lx[p] - lx[q]) < (lw[p] + lw[q]) / 2 + 4 &&
          abs(ly[p] - ly[q]) < 12) {
        d <- if (ly[p] <= ly[q]) 1 else -1
        ly[p] <- ly[p] - 6.5 * d; ly[q] <- ly[q] + 6.5 * d
        moved <- TRUE
      }
    }
    if (!moved) break
  }

  link_svg <- vapply(seq_len(n_ln), function(i) {
    col <- story_link_colour(cn$type[i])
    dsh <- if (cn$type[i] %in% c("event", "async", "feedback")) "6 5" else "none"
    paste0(
      sprintf(paste0('<path id="%s-lnk-%d" class="st-link" data-from="%s" data-to="%s" ',
                     'data-type="%s" d="%s" fill="none" stroke="%s" stroke-width="2" ',
                     'stroke-dasharray="%s" stroke-linecap="round" ',
                     'marker-end="url(#%s-arw-%s)" opacity="1"/>'),
              svg_id, i - 1L, .esc(cn$from[i]), .esc(cn$to[i]), .esc(cn$type[i]),
              paths[i], col, dsh, svg_id, sub("#", "", col)),
      if (!is.na(lx[i]))
        sprintf(paste0('<text id="%s-lbl-%d" class="st-lnklbl" x="%.1f" y="%.1f" ',
                       'text-anchor="middle" font-family="Helvetica, Arial, sans-serif" ',
                       'font-size="10" fill="%s" opacity="1">%s</text>'),
                svg_id, i - 1L, lx[i], ly[i], col, .esc(cn$label[i]))
      else "")
  }, character(1))

  node_svg <- vapply(seq_len(nrow(comp)), function(i) {
    cw <- STORY_NODE_W; ch <- STORY_NODE_H
    lines <- .story_wrap(comp$label[i])
    tech <- comp$tech[i]
    y0 <- if (nzchar(tech %||% "")) -6 else 0
    label_svg <- paste0(vapply(seq_along(lines), function(j)
      sprintf(paste0('<text x="0" y="%.1f" text-anchor="middle" ',
                     'font-family="Helvetica, Arial, sans-serif" font-size="12.5" ',
                     'font-weight="600" fill="#22403E">%s</text>'),
              y0 + (j - 1) * 14 - (length(lines) - 1) * 7, .esc(lines[j])),
      character(1)), collapse = "")
    tech_svg <- if (nzchar(tech %||% ""))
      sprintf(paste0('<text class="st-tech" x="0" y="%.1f" text-anchor="middle" ',
                     'font-family="Helvetica, Arial, sans-serif" font-size="9.5" ',
                     'fill="#5A726D">%s</text>'), ch / 2 - 10, .esc(tech)) else ""
    sprintf(paste0('<g id="%s-nd-%s" class="st-node" data-id="%s" data-cx="%.1f" ',
                   'data-cy="%.1f" data-w="%d" data-h="%d" transform="translate(%.1f,%.1f)" ',
                   'opacity="1"><g class="st-in" transform="scale(1)">',
                   '<rect class="st-box" x="%.1f" y="%.1f" width="%d" height="%d" rx="9" ',
                   'fill="#FFFFFF" stroke="#EE7159" stroke-width="1.5"/>%s%s</g></g>'),
            svg_id, .esc(comp$id[i]), .esc(comp$id[i]), comp$x[i], comp$y[i],
            cw, ch, comp$x[i], comp$y[i], -cw / 2, -ch / 2, cw, ch,
            label_svg, tech_svg)
  }, character(1))

  paste0(
    sprintf(paste0('<svg id="%s" class="st-svg" viewBox="0 0 %.0f %.0f" ',
                   'preserveAspectRatio="xMidYMid meet" width="100%%" ',
                   'xmlns="http://www.w3.org/2000/svg" ',
                   'xmlns:xlink="http://www.w3.org/1999/xlink" ',
                   'data-w="%.0f" data-h="%.0f">'), svg_id, W, H, W, H),
    '<defs>', defs, '</defs>',
    sprintf('<rect x="0" y="0" width="%.0f" height="%.0f" fill="#FDFAF4"/>', W, H),
    '<g class="st-links">', paste(link_svg, collapse = ""), '</g>',
    '<g class="st-nodes">', paste(node_svg, collapse = ""), '</g>',
    '<g class="st-fx"></g>',
    '</svg>')
}

# A legend of the link types that actually appear, which rule 3 requires.
story_legend <- function(d) {
  types <- unique(d$connections$type)
  if (!length(types)) return(NULL)
  div(class = "st-legend",
      lapply(types, function(tp)
        tags$span(class = "st-legend-item",
          tags$span(class = "st-legend-swatch",
                    style = paste0("background:", story_link_colour(tp), ";")),
          tp)))
}
