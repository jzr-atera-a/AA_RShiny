# R/bns/utils_techdesign_example.R  (26 Dec 2026, R app 1.4.59)
# Algorithm designs (Technical Designs > Algorithms): the WORKED EXAMPLE drawn the way textbooks and interview guides draw
# it - the data itself (array cells with indices and pointers, a sliding-window bracket, a tree, a graph with weights, a grid,
# a linked list, intervals on a number line) - one small picture per iteration of the trace, with the highlighted elements,
# the pointers, the state (stack, heap, map, sum ...) and a note. Claude supplies example_kind / example_data in the header
# and one @trace block per iteration; the app draws it.

TDX_INK <- "#002C3C"; TDX_HL <- "#00A39A"; TDX_HL2 <- "#F5B041"; TDX_MUTED <- "#5D6D7E"; TDX_FONT <- "Segoe UI,Helvetica,Arial,sans-serif"
tdx_e <- function(x) htmltools::htmlEscape(as.character(x %||% ""))
tdx_t <- function(x, y, s, size = 13, col = TDX_INK, weight = "600", anchor = "middle") sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="%s" font-size="%s" font-weight="%s" fill="%s">%s</text>', x, y, anchor, TDX_FONT, size, weight, col, tdx_e(s))
tdx_tokens <- function(x) { x <- trimws(unlist(strsplit(as.character(x %||% ""), "[,;]"))); x[nzchar(x) & !toupper(x) %in% c("N/A", "NA", "NONE")] }
tdx_pointers <- function(x) { tk <- tdx_tokens(x); out <- list(); for (t in tk) { kv <- strsplit(t, "\\s*[=:]\\s*")[[1]]; if (length(kv) == 2) out[[trimws(kv[1])]] <- trimws(kv[2]) }; out }
tdx_edges <- function(x) { tk <- tdx_tokens(gsub("\\s+", " ", x)); m <- regmatches(tk, regexec("^\\s*([^-<>: ]+)\\s*(->|-)\\s*([^:]+?)\\s*(?::\\s*(-?[0-9.]+))?\\s*$", tk, perl = TRUE))
  m <- m[vapply(m, length, 0L) >= 4]; if (!length(m)) return(NULL)
  data.frame(a = vapply(m, `[`, "", 2), dir = vapply(m, `[`, "", 3) == "->", b = vapply(m, `[`, "", 4), w = vapply(m, function(z) if (length(z) >= 5) z[5] else "", ""), stringsAsFactors = FALSE) }

# ---- one panel per data-structure kind: returns the inner SVG for a W x H box ---------------------------------------
tdx_array <- function(vals, W, H, hl, ptr, win, kind = "array") {
  n <- length(vals); if (!n) return("")
  cw <- min(54, (W - 40) / n); x0 <- (W - n * cw) / 2; y <- 52; P <- character(0)
  hi <- suppressWarnings(as.integer(hl)); hi <- hi[!is.na(hi)]
  if (length(win) && grepl("^-?[0-9]+\\s*-\\s*-?[0-9]+$", win)) { ab <- as.integer(strsplit(win, "\\s*-\\s*")[[1]]); ab <- pmax(0, pmin(n - 1, ab))
    P <- c(P, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="8" fill="none" stroke="%s" stroke-width="3"/>', x0 + ab[1] * cw - 4, y - 8, (ab[2] - ab[1] + 1) * cw + 8, cw + 16, TDX_HL2),
      tdx_t(x0 + (ab[1] + ab[2] + 1) / 2 * cw, y - 14, "window", 11, "#B9770E", "700")) }
  for (i in seq_len(n)) { x <- x0 + (i - 1) * cw; h <- (i - 1) %in% hi
    P <- c(P, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" stroke="%s" stroke-width="1.6"/>', x, y, cw, cw, if (h) TDX_HL else "#FFFFFF", TDX_INK),
      tdx_t(x + cw / 2, y + cw / 2 + 5, vals[i], if (cw < 34) 11 else 14, if (h) "#FFFFFF" else TDX_INK, "700"), tdx_t(x + cw / 2, y + cw + 14, i - 1, 10, TDX_MUTED, "400")) }
  k <- 0; for (nm in names(ptr)) { ix <- suppressWarnings(as.integer(ptr[[nm]])); if (is.na(ix) || ix < 0 || ix >= n) next; k <- k + 1; x <- x0 + (ix + .5) * cw; yy <- y + cw + 22 + 16 * ((k - 1) %% 2)
    P <- c(P, sprintf('<path d="M%.1f,%.1f l-5,9 h10 z" fill="%s"/>', x, yy, "#C0392B"), tdx_t(x, yy + 22, nm, 12, "#C0392B", "800")) }
  paste(P, collapse = "")
}
tdx_grid <- function(rows, W, H, hl) {
  r <- length(rows); c <- max(vapply(rows, length, 0L)); if (!r || !c) return("")
  cs <- min(44, (W - 40) / c, (H - 70) / r); x0 <- (W - c * cs) / 2; y0 <- 40; P <- character(0)
  hk <- gsub("[^0-9,]", "", hl); hk <- hk[nzchar(hk)]
  for (i in seq_len(r)) for (j in seq_len(c)) { v <- if (j <= length(rows[[i]])) rows[[i]][j] else ""; h <- paste(i - 1, j - 1, sep = ",") %in% hk
    P <- c(P, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" stroke="%s"/>', x0 + (j - 1) * cs, y0 + (i - 1) * cs, cs, cs, if (h) TDX_HL else if (v %in% c("1", "#", "X")) "#D5DBDB" else "#FFFFFF", TDX_INK),
      tdx_t(x0 + (j - .5) * cs, y0 + (i - .5) * cs + 5, v, 12, if (h) "#fff" else TDX_INK, "700")) }
  paste(P, collapse = "")
}
tdx_tree <- function(ed, W, H, hl, root = NULL, heap_vals = NULL) {
  if (!is.null(heap_vals)) { n <- length(heap_vals); ed <- data.frame(a = character(0), b = character(0), w = character(0), stringsAsFactors = FALSE)
    lab <- setNames(heap_vals, as.character(seq_len(n) - 1)); for (i in seq_len(n)[-1]) ed <- rbind(ed, data.frame(a = as.character((i - 2) %/% 2), b = as.character(i - 1), w = "", stringsAsFactors = FALSE)); root <- "0"
  } else lab <- NULL
  if (is.null(ed) || !nrow(ed)) return("")
  root <- root %||% ed$a[1]; lev <- list(); lev[[root]] <- 0; q <- root; seen <- root
  while (length(q)) { v <- q[1]; q <- q[-1]; for (ch in ed$b[ed$a == v]) if (!ch %in% seen) { lev[[ch]] <- lev[[v]] + 1; seen <- c(seen, ch); q <- c(q, ch) } }
  nodes <- seen; L <- max(unlist(lev)) + 1; pos <- list(); x <- 0
  place <- function(v) { kids <- ed$b[ed$a == v]; kids <- kids[kids %in% nodes & vapply(kids, function(k) lev[[k]] == lev[[v]] + 1, TRUE)]
    if (!length(kids)) { x <<- x + 1; pos[[v]] <<- x } else { for (k in kids) place(k); pos[[v]] <<- mean(unlist(pos[kids])) } }
  place(root); nx <- max(unlist(pos)); r <- 17
  X <- function(v) 30 + (pos[[v]] - .5) / nx * (W - 60); Y <- function(v) 34 + lev[[v]] * min(70, (H - 70) / max(1, L - 1))
  P <- character(0)
  for (i in seq_len(nrow(ed))) if (ed$a[i] %in% nodes && ed$b[i] %in% nodes) P <- c(P, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2"/>', X(ed$a[i]), Y(ed$a[i]), X(ed$b[i]), Y(ed$b[i]), "#7F8C8D"))
  for (v in nodes) { h <- v %in% hl; P <- c(P, sprintf('<circle cx="%.1f" cy="%.1f" r="%d" fill="%s" stroke="%s" stroke-width="2"/>', X(v), Y(v), r, if (h) TDX_HL else "#fff", TDX_INK),
    tdx_t(X(v), Y(v) + 5, if (!is.null(lab)) lab[[v]] else v, 12.5, if (h) "#fff" else TDX_INK, "700")) }
  paste(P, collapse = "")
}
tdx_graph <- function(ed, W, H, hl) {
  if (is.null(ed) || !nrow(ed)) return("")
  nodes <- unique(c(ed$a, ed$b)); n <- length(nodes); cx <- W / 2; cy <- (H - 10) / 2 + 6; R <- min(W, H - 40) / 2 - 28
  ang <- setNames(2 * pi * (seq_len(n) - 1) / n - pi / 2, nodes); X <- function(v) cx + R * cos(ang[[v]]); Y <- function(v) cy + R * sin(ang[[v]])
  hle <- hl[grepl("-", hl)]; P <- c(sprintf('<defs><marker id="tdxA%d" viewBox="0 0 10 10" refX="20" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="#566573"/></marker></defs>', W))
  for (i in seq_len(nrow(ed))) { h <- paste(ed$a[i], ed$b[i], sep = "-") %in% hle || paste(ed$b[i], ed$a[i], sep = "-") %in% hle
    P <- c(P, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"%s/>', X(ed$a[i]), Y(ed$a[i]), X(ed$b[i]), Y(ed$b[i]), if (h) TDX_HL else "#95A5A6", if (h) 4 else 2, if (isTRUE(ed$dir[i])) sprintf(' marker-end="url(#tdxA%d)"', W) else ""),
      if (nzchar(ed$w[i])) paste0(sprintf('<rect x="%.1f" y="%.1f" width="22" height="16" rx="4" fill="#fff"/>', (X(ed$a[i]) + X(ed$b[i])) / 2 - 11, (Y(ed$a[i]) + Y(ed$b[i])) / 2 - 10), tdx_t((X(ed$a[i]) + X(ed$b[i])) / 2, (Y(ed$a[i]) + Y(ed$b[i])) / 2 + 3, ed$w[i], 11, "#B9770E", "700")) else "") }
  for (v in nodes) { h <- v %in% hl; P <- c(P, sprintf('<circle cx="%.1f" cy="%.1f" r="17" fill="%s" stroke="%s" stroke-width="2"/>', X(v), Y(v), if (h) TDX_HL else "#fff", TDX_INK), tdx_t(X(v), Y(v) + 5, v, 12.5, if (h) "#fff" else TDX_INK, "700")) }
  paste(P, collapse = "")
}
tdx_linked <- function(vals, W, H, hl, ptr) {
  n <- length(vals); if (!n) return(""); bw <- min(64, (W - 40) / n - 22); g <- 22; x0 <- (W - n * (bw + g) + g) / 2; y <- 56; P <- character(0)
  for (i in seq_len(n)) { x <- x0 + (i - 1) * (bw + g); h <- (i - 1) %in% suppressWarnings(as.integer(hl)) || vals[i] %in% hl
    P <- c(P, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="34" rx="6" fill="%s" stroke="%s" stroke-width="1.8"/>', x, y, bw, if (h) TDX_HL else "#fff", TDX_INK), tdx_t(x + bw / 2, y + 22, vals[i], 13, if (h) "#fff" else TDX_INK, "700"),
      if (i < n) sprintf('<path d="M%.1f,%.1f h%.1f" stroke="%s" stroke-width="2" marker-end="url(#tdxL%d)"/>', x + bw, y + 17, g - 4, TDX_INK, W) else tdx_t(x + bw + 14, y + 22, "\u2205", 13, TDX_MUTED)) }
  P <- c(sprintf('<defs><marker id="tdxL%d" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="6" markerHeight="6" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="%s"/></marker></defs>', W, TDX_INK), P)
  k <- 0; for (nm in names(ptr)) { ix <- suppressWarnings(as.integer(ptr[[nm]])); if (is.na(ix)) ix <- match(ptr[[nm]], vals) - 1; if (is.na(ix) || ix < 0 || ix >= n) next; k <- k + 1
    x <- x0 + ix * (bw + g) + bw / 2; P <- c(P, tdx_t(x, y - 14 - 14 * ((k - 1) %% 2), nm, 12, "#C0392B", "800"), sprintf('<path d="M%.1f,%.1f v8" stroke="#C0392B" stroke-width="2"/>', x, y - 10)) }
  paste(P, collapse = "")
}
tdx_intervals <- function(txt, W, H, hl) {
  m <- regmatches(txt, gregexpr("\\[\\s*-?[0-9.]+\\s*,\\s*-?[0-9.]+\\s*\\]", txt))[[1]]; if (!length(m)) return("")
  iv <- t(vapply(m, function(z) as.numeric(regmatches(z, gregexpr("-?[0-9.]+", z))[[1]][1:2]), c(0, 0))); lo <- min(iv); hi <- max(iv)
  X <- function(v) 30 + (v - lo) / max(1e-9, hi - lo) * (W - 110); P <- sprintf('<line x1="30" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s"/>', H - 36, W - 30, H - 36, TDX_MUTED)
  for (v in pretty(c(lo, hi), 8)) if (v >= lo && v <= hi) P <- c(P, tdx_t(X(v), H - 20, v, 10, TDX_MUTED, "400"))
  for (i in seq_len(nrow(iv))) { y <- 30 + (i - 1) * min(24, (H - 80) / nrow(iv)); h <- (i - 1) %in% suppressWarnings(as.integer(hl))
    P <- c(P, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="14" rx="7" fill="%s"/>', X(iv[i, 1]), y, max(4, X(iv[i, 2]) - X(iv[i, 1])), if (h) TDX_HL else "#AEB6BF"), tdx_t(X(iv[i, 2]) + 6, y + 11, sprintf("[%s, %s]", format(iv[i, 1]), format(iv[i, 2])), 10.5, TDX_INK, "600", "start")) }
  paste(P, collapse = "")
}
tdx_panel <- function(kind, data, W, H, hl = character(0), ptr = list(), win = "") {
  kind <- tolower(kind)
  if (kind %in% c("array", "string", "stack", "queue", "deque", "list", "sorted_array", "prefix_sum")) { v <- tdx_tokens(data); if (length(v) == 1 && kind == "string") v <- strsplit(v, "")[[1]]; return(tdx_array(v, W, H, hl, ptr, win)) }
  if (kind %in% c("heap", "priority_queue")) return(tdx_tree(NULL, W, H, hl, heap_vals = tdx_tokens(data)))
  if (kind %in% c("tree", "binary_tree", "trie", "bst")) return(tdx_tree(tdx_edges(data), W, H, hl))
  if (kind %in% c("graph", "dag", "weighted_graph")) return(tdx_graph(tdx_edges(data), W, H, hl))
  if (kind %in% c("grid", "matrix", "dp_table", "board")) return(tdx_grid(lapply(strsplit(as.character(data), ";")[[1]], function(r) trimws(strsplit(r, ",")[[1]])), W, H, hl))
  if (kind %in% c("linked_list", "linkedlist")) return(tdx_linked(tdx_tokens(data), W, H, hl, ptr))
  if (kind %in% c("intervals", "interval")) return(tdx_intervals(data, W, H, hl))
  tdx_array(tdx_tokens(data), W, H, hl, ptr, win)
}

td_example_html <- function(d) {
  m <- d$meta; kind <- m$example_kind %||% ""; data <- m$example_data %||% ""
  if (!nzchar(kind) || !nzchar(data)) return("")
  tr <- d$traces; if (is.null(tr)) tr <- data.frame(); n <- nrow(tr)
  PW <- 560; PH <- if (tolower(kind) %in% c("tree", "binary_tree", "graph", "dag", "weighted_graph", "heap", "priority_queue", "trie", "bst", "grid", "matrix", "dp_table", "board", "intervals")) 260 else 170
  frames <- if (n) seq_len(min(n, 8)) else 0L
  one <- function(k) {
    hraw <- if (k > 0) as.character(tr$highlight[k] %||% "") else ""
    hl <- if (tolower(kind) %in% c("grid", "matrix", "dp_table", "board")) trimws(strsplit(hraw, ";")[[1]]) else tdx_tokens(hraw); ptr <- if (k > 0) tdx_pointers(tr$pointers[k]) else list(); win <- if (k > 0) trimws(tr$window[k] %||% "") else ""
    inner <- tryCatch(tdx_panel(kind, data, PW, PH, hl, ptr, win), error = function(e) "")
    st <- if (k > 0) trimws(tr$state[k] %||% "") else ""; nt <- if (k > 0) trimws(tr$note[k] %||% "") else ""
    sprintf('<div data-anim-step="%d" style="flex:1 1 520px;max-width:600px;border:1px solid #D5E3E2;border-radius:10px;background:#fff;padding:8px 10px;"><div style="font-weight:800;color:%s;font-size:13px;">%s</div><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" style="width:100%%;height:auto;display:block;">%s</svg>%s%s</div>',
            max(1, k), TDX_INK, if (k > 0) sprintf("Step %d", k) else "The input", PW, PH, inner,
            if (nzchar(st)) sprintf('<div style="font-family:Consolas,monospace;font-size:12px;background:#F4F6F7;border-radius:6px;padding:4px 8px;color:%s;">%s</div>', TDX_INK, tdx_e(st)) else "",
            if (nzchar(nt)) sprintf('<div style="font-size:12.5px;color:%s;margin-top:4px;">%s</div>', TDX_MUTED, tdx_e(nt)) else "") }
  caps <- if (n) vapply(frames, function(k) paste0("Step ", k, ": ", trimws(tr$note[k] %||% "")), "") else "The input"
  paste0('<div class="td-example" style="margin:14px 0;"><h4 style="color:', TDX_INK, ';margin:0 0 6px;"><i class="fa fa-shoe-prints"></i> Worked example: the algorithm step by step</h4>',
         '<div data-anim-caps="', htmltools::htmlEscape(as.character(jsonlite::toJSON(caps)), attribute = TRUE), '" style="display:flex;flex-wrap:wrap;gap:10px;">',
         paste(vapply(frames, one, ""), collapse = ""), '</div></div>')
}

