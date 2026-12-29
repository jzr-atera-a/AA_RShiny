# R/material_view.R - "Tu material": the student's own course material (data/material/<id>.json, built from the
# semester text files written by Extraer material) and the visual types used to show it.
#   Hub-style SVG charts (after the chart layer of the Atera Operations Hub app): title, axes with units, value
#   labels, callouts, a "Calculado por la app" panel and a "Como leer la grafica" panel; bars grow and lines draw
#   themselves when the chart scrolls into view (www/js/app.js + css/theme.css).
#   kpis, hub_bars (bars, horizontal bars, Pareto), hub_line (timeline with bands and callouts), kgraph (interactive
#   knowledge graph, www/js/tec_kg.js), docs (document reader), qbank (question bank), formulas, code, refs.

MAT_TYPES <- c("kpis", "hub_line", "hub_bars", "kgraph", "docs", "qbank", "formulas", "code", "refs")
MAT_DIR_DATA <- "data/material"
.mat_cache <- new.env()
mat_get <- function(cid) {
  if (!is.null(.mat_cache[[cid]])) return(.mat_cache[[cid]])
  f <- file.path(MAT_DIR_DATA, paste0(cid, ".json")); if (!file.exists(f)) return(NULL)
  m <- jsonlite::read_json(f, simplifyVector = FALSE); assign(cid, m, envir = .mat_cache); m
}
load_material_overview <- function() { f <- file.path(MAT_DIR_DATA, "_overview.json"); if (file.exists(f)) jsonlite::read_json(f, simplifyVector = FALSE) else NULL }
mat_fmt <- function(n) formatC(as.numeric(n), format = "d", big.mark = "\u2009")
hx <- function(x) htmltools::htmlEscape(as.character(x))

# ---- SVG chart engine ------------------------------------------------------------------------------------------------
HC_INK <- "#111827"; HC_MUTED <- "#64748B"; HC_GRID <- "#E2E6EC"; HC_BLUE <- "#2563EB"; HC_LIGHT <- "#C9D8FB"
hc_t <- function(x, y, t, size = 12, fill = HC_INK, anchor = "start", weight = 400, extra = "")
  sprintf('<text x="%.1f" y="%.1f" font-size="%g" fill="%s" text-anchor="%s" font-weight="%s"%s>%s</text>', x, y, size, fill, anchor, weight, extra, hx(t))
hc_ticks <- function(hi, n = 5) {
  if (!is.finite(hi) || hi <= 0) return(c(0, 1)); raw <- hi / n; mag <- 10^floor(log10(raw))
  step <- mag * c(1, 2, 2.5, 5, 10)[which(raw / mag <= c(1, 2, 2.5, 5, 10))[1]]; seq(0, ceiling(hi / step) * step, by = step)
}
hc_wrap2 <- function(t, n = 14) { w <- strsplit(as.character(t), "\\s+")[[1]]; out <- character(0); cur <- ""
  for (x in w) { if (nchar(cur) + nchar(x) + 1 > n && nzchar(cur)) { out <- c(out, cur); cur <- x } else cur <- trimws(paste(cur, x)) }
  out <- c(out, cur); if (length(out) > 2) { out <- out[1:2]; out[2] <- paste0(substr(out[2], 1, n - 1), "\u2026") }; out }
hc_card <- function(title, svg, stats = character(0), notes = character(0)) {
  panel <- if (length(stats) || length(notes)) tags$div(class = "hc-panel",
    if (length(stats)) tags$div(class = "hc-col", tags$div(class = "hc-ph", icon("calculator"), " Calculado por la app"), lapply(stats, function(s) tags$div(class = "hc-li", s))),
    if (length(notes)) tags$div(class = "hc-col", tags$div(class = "hc-ph", icon("book-reader"), " C\u00f3mo leer la gr\u00e1fica"), lapply(notes, function(s) tags$div(class = "hc-li muted", s))))
  tags$div(class = "tec-hc", tags$div(class = "hc-title", title), HTML(svg), panel)
}
hc_bars_svg <- function(labels, values, horizontal = FALSE, pareto = FALSE, color = HC_BLUE, ylab = "", total = NULL) {
  labels <- as.character(unlist(labels)); values <- as.numeric(unlist(values)); n <- length(values); if (!n) return("")
  if (horizontal) {
    o <- order(-values); labels <- labels[o]; values <- values[o]
    W <- 1000; rowh <- 30; H <- 30 + rowh * n + 30; L <- 250; R <- 70; xmax <- max(values) * 1.05; ticks <- hc_ticks(xmax)
    sx <- function(v) L + (W - L - R) * v / max(ticks)
    body <- c(vapply(ticks, function(tk) paste0(sprintf('<line x1="%.1f" y1="20" x2="%.1f" y2="%.1f" stroke="%s"/>', sx(tk), sx(tk), H - 28, HC_GRID), hc_t(sx(tk), H - 10, mat_fmt(tk), 11, HC_MUTED, "middle")), ""),
              vapply(seq_len(n), function(i) { y <- 24 + (i - 1) * rowh
                paste0(hc_t(L - 10, y + rowh * 0.62, if (nchar(labels[i]) > 34) paste0(substr(labels[i], 1, 33), "\u2026") else labels[i], 12.5, HC_INK, "end"),
                       sprintf('<rect class="hb hbx" x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="4" fill="%s" style="animation-delay:%.2fs"/>', L, y + 4, sx(values[i]) - L, rowh - 9, if (i <= 3) HC_INK else color, 0.04 * i),
                       hc_t(sx(values[i]) + 6, y + rowh * 0.62, mat_fmt(values[i]), 12, HC_INK, "start", 600)) }, ""),
              hc_t(W - R + 40, H - 10, ylab, 11, HC_MUTED, "end"))
    return(sprintf('<svg class="hc-svg" viewBox="0 0 %d %d" width="100%%" role="img">%s</svg>', W, H, paste(body, collapse = "")))
  }
  W <- 1000; H <- 380; L <- 64; R <- if (pareto) 64 else 24; T <- 26; B <- 84
  ymax <- max(values) * 1.12; ticks <- hc_ticks(ymax); bw <- (W - L - R) / n
  sy <- function(v) H - B - (H - T - B) * v / max(ticks)
  grid <- vapply(ticks, function(tk) paste0(sprintf('<line x1="%d" y1="%.1f" x2="%d" y2="%.1f" stroke="%s"/>', L, sy(tk), W - R, sy(tk), HC_GRID), hc_t(L - 8, sy(tk) + 4, mat_fmt(tk), 11, HC_MUTED, "end")), "")
  bars <- vapply(seq_len(n), function(i) { x <- L + (i - 1) * bw; lab <- hc_wrap2(labels[i], max(9, floor(bw / 7.2)))
    paste0(sprintf('<rect class="hb" x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="4" fill="%s" style="animation-delay:%.2fs"/>', x + bw * 0.16, sy(values[i]), bw * 0.68, sy(0) - sy(values[i]), if (pareto && i == 1) HC_INK else color, 0.05 * i),
           hc_t(x + bw / 2, sy(values[i]) - 6, mat_fmt(values[i]), 12, HC_INK, "middle", 700),
           paste(vapply(seq_along(lab), function(j) hc_t(x + bw / 2, H - B + 18 + 14 * (j - 1), lab[j], 11.5, HC_INK, "middle"), ""), collapse = "")) }, "")
  par <- ""
  if (pareto) {
    cum <- 100 * cumsum(values) / (total %||% sum(values)); py <- function(p) H - B - (H - T - B) * p / 100
    pts <- paste(sprintf("%.1f,%.1f", L + (seq_len(n) - 0.5) * bw, py(cum)), collapse = " ")
    par <- paste0(sprintf('<line x1="%d" y1="%.1f" x2="%d" y2="%.1f" stroke="%s" stroke-dasharray="5 4"/>', L, py(80), W - R, py(80), "#7FA2F7"), hc_t(W - R - 4, py(80) - 5, "80 %", 11, "#2563EB", "end", 700),
                  sprintf('<polyline class="hl" pathLength="1" points="%s" fill="none" stroke="%s" stroke-width="2.5"/>', pts, "#F59E0B"),
                  paste(sprintf('<circle cx="%.1f" cy="%.1f" r="4" fill="#F59E0B"/>', L + (seq_len(n) - 0.5) * bw, py(cum)), collapse = ""),
                  paste(vapply(c(0, 50, 100), function(p) hc_t(W - R + 8, py(p) + 4, paste0(p, " %"), 11, "#B45309", "start"), ""), collapse = ""),
                  hc_t(W - 6, T - 8, "% acumulado", 11, "#B45309", "end"))
  }
  sprintf('<svg class="hc-svg" viewBox="0 0 %d %d" width="100%%" role="img">%s%s%s%s<line x1="%d" y1="%.1f" x2="%d" y2="%.1f" stroke="%s"/></svg>', W, H,
          paste(grid, collapse = ""), hc_t(L - 50, T - 10, ylab, 11, HC_MUTED, "start"), paste(bars, collapse = ""), par, L, sy(0), W - R, sy(0), HC_INK)
}
hc_line_svg <- function(x, series, callouts = list(), bands = list(), ylab = "", xlab = "") {
  x <- as.character(unlist(x)); n <- length(x); if (n < 2) return("")
  W <- 1000; H <- 360; L <- 60; R <- 24; T <- 30; B <- 58
  vals <- lapply(series, function(s) as.numeric(unlist(s$values))); ymax <- max(unlist(vals), 1) * 1.18; ticks <- hc_ticks(ymax)
  sx <- function(i) L + (W - L - R) * (i - 1) / (n - 1); sy <- function(v) H - B - (H - T - B) * v / max(ticks)
  out <- c()
  for (b in bands) { i1 <- as.numeric(b$i1); i2 <- as.numeric(b$i2)
    out <- c(out, sprintf('<rect x="%.1f" y="%d" width="%.1f" height="%.1f" fill="%s" opacity="0.55"/>', sx(i1), T, max(4, sx(i2) - sx(i1)), H - T - B, b$fill %||% "#EEF3FE"),
             hc_t((sx(i1) + sx(i2)) / 2, T + 13, b$label, 11, "#1E3A8A", "middle", 700)) }
  out <- c(out, vapply(ticks, function(tk) paste0(sprintf('<line x1="%d" y1="%.1f" x2="%d" y2="%.1f" stroke="%s"/>', L, sy(tk), W - R, sy(tk), HC_GRID), hc_t(L - 8, sy(tk) + 4, mat_fmt(tk), 11, HC_MUTED, "end")), ""))
  step <- max(1, ceiling(n / 14))
  out <- c(out, vapply(seq(1, n, by = step), function(i) hc_t(sx(i), H - B + 18, x[i], 11, HC_MUTED, "middle"), ""))
  cols <- c(HC_BLUE, HC_INK, "#7FA2F7", "#8E99AB")
  for (k in seq_along(vals)) { v <- vals[[k]]; col <- series[[k]]$color %||% cols[(k - 1) %% 4 + 1]
    pts <- sprintf("%.1f,%.1f", sx(seq_len(n)), sy(v))
    if (k == 1) out <- c(out, sprintf('<polygon class="ha" points="%s %.1f,%.1f %.1f,%.1f" fill="%s" opacity="0.13"/>', paste(pts, collapse = " "), sx(n), sy(0), sx(1), sy(0), col))
    out <- c(out, sprintf('<polyline class="hl" pathLength="1" points="%s" fill="none" stroke="%s" stroke-width="2.6" stroke-linejoin="round"/>', paste(pts, collapse = " "), col))
    if (n <= 40) out <- c(out, paste(sprintf('<circle class="hp" cx="%.1f" cy="%.1f" r="3.2" fill="#fff" stroke="%s" stroke-width="2"/>', sx(seq_len(n)), sy(v), col), collapse = "")) }
  for (cl in callouts) { i <- as.numeric(cl$i) + 1; v <- vals[[1]][i]; tx <- min(max(sx(i), L + 110), W - R - 110)
    out <- c(out, sprintf('<circle cx="%.1f" cy="%.1f" r="6" fill="%s" stroke="#fff" stroke-width="2"/>', sx(i), sy(v), "#F59E0B"),
             sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#F59E0B" stroke-dasharray="3 3"/>', sx(i), sy(v) - 6, tx, T + 26),
             sprintf('<rect x="%.1f" y="%d" width="220" height="22" rx="11" fill="#FFF7E6" stroke="#F59E0B"/>', tx - 110, T + 18), hc_t(tx, T + 33, cl$text, 11.5, "#92400E", "middle", 700)) }
  out <- c(out, sprintf('<line x1="%d" y1="%.1f" x2="%d" y2="%.1f" stroke="%s"/>', L, sy(0), W - R, sy(0), HC_INK), hc_t(L - 52, T - 12, ylab, 11, HC_MUTED, "start"), hc_t(W - R, H - 8, xlab, 11, HC_MUTED, "end"))
  leg <- if (length(series) > 1) paste(vapply(seq_along(series), function(k) paste0(sprintf('<rect x="%d" y="6" width="14" height="4" fill="%s"/>', L + 180 * (k - 1), series[[k]]$color %||% cols[(k - 1) %% 4 + 1]),
                                                                                    hc_t(L + 180 * (k - 1) + 20, 12, series[[k]]$name, 11.5)), ""), collapse = "") else ""
  sprintf('<svg class="hc-svg" viewBox="0 0 %d %d" width="100%%" role="img">%s%s</svg>', W, H, leg, paste(out, collapse = ""))
}

# ---- material visual types ------------------------------------------------------------------------------------------
mat_box <- function(title, ..., icon_name = "folder-open", sub = NULL) tags$div(class = "mat-box",
  tags$div(class = "mat-box-h", icon(icon_name), " ", title, if (!is.null(sub)) tags$span(class = "vis-n", sub)), ...)
kgraph_ui <- function(nodes, links, height = 520, palette = NULL) {
  ids <- unique(c(vapply(links, function(l) as.character(l$source), ""), vapply(links, function(l) as.character(l$target), "")))
  if (length(ids)) nodes <- Filter(function(n) as.character(n$id) %in% ids, nodes)
  nn <- vapply(nodes, function(n) as.numeric(n$n %||% 1), 0); rng <- range(nn)
  nodes2 <- lapply(seq_along(nodes), function(i) { n <- nodes[[i]]
    list(id = n$id, label = n$label %||% n$id, r = round(7 + 15 * if (diff(rng) > 0) (nn[i] - rng[1]) / diff(rng) else 0.5, 1),
         color = n$color %||% (if (!is.null(palette)) palette[[n$area %||% ""]] %||% HC_BLUE else if (i <= 8) HC_BLUE else "#7FA2F7"), type = n$type %||% "", desc = n$desc %||% "") })
  tags$div(class = "tec-kg", `data-kg` = as.character(jsonlite::toJSON(list(nodes = nodes2, links = links, directed = FALSE, showLabels = FALSE, height = height), auto_unbox = TRUE)))
}
mat_visual_ui <- function(v) {
  switch(v$type,
    kpis = tags$div(class = "kpi-strip", lapply(v$items, function(it) tags$div(class = "kpi-tile", tags$div(class = "kpi-v", it$v), tags$div(class = "kpi-l", it$l)))),
    hub_bars = hc_card(v$title, hc_bars_svg(v$labels, v$values, isTRUE(v$horizontal), isTRUE(v$pareto), v$color %||% HC_BLUE, v$ylab %||% "", v$total), unlist(v$stats), unlist(v$notes)),
    hub_line = hc_card(v$title, hc_line_svg(v$x, v$series, v$callouts %||% list(), v$bands %||% list(), v$ylab %||% "", v$xlab %||% ""), unlist(v$stats), unlist(v$notes)),
    kgraph = tags$div(class = "tec-hc", tags$div(class = "hc-title", v$title), if (!is.null(v$note)) tags$p(class = "muted", v$note), kgraph_ui(v$nodes, v$links, v$height %||% 520)),
    docs = mat_docs_ui(v$course), qbank = mat_qbank_ui(v$course), formulas = mat_formulas_ui(v$course), code = mat_code_ui(v$course), refs = mat_refs_ui(v$course),
    NULL)
}
chip <- function(x, cls = "") if (!is.null(x) && length(x) && nzchar(as.character(x))) tags$span(class = paste("mchip", cls), x)
mat_docs_ui <- function(cid) {
  m <- mat_get(cid); if (is.null(m) || !length(m$docs)) return(NULL)
  cats <- sort(unique(vapply(m$docs, function(d) d$cat, ""))); pars <- unique(vapply(m$docs, function(d) d$parcial, ""))
  mat_box("Lector de documentos", icon_name = "book-open", sub = length(m$docs),
    tags$div(class = "mat-filters",
      tags$select(class = "mat-f form-control", `data-k` = "cat", tags$option(value = "", "Todos los tipos"), lapply(cats, function(x) tags$option(value = x, x))),
      tags$select(class = "mat-f form-control", `data-k` = "par", tags$option(value = "", "Todos los parciales"), lapply(pars, function(x) tags$option(value = x, x))),
      tags$input(class = "mat-q form-control", type = "search", placeholder = "Buscar en el texto de los documentos\u2026"),
      tags$span(class = "mat-count muted")),
    tags$div(class = "mat-list", lapply(m$docs, function(d) tags$div(class = "doc-card", `data-cat` = d$cat, `data-par` = d$parcial,
      tags$div(class = "doc-h", tags$span(class = "doc-t", d$title)),
      tags$div(class = "doc-meta", chip(d$cat, "c-cat"), chip(d$parcial, "c-par"), chip(d$ext), if (!is.null(d$pages)) chip(paste(d$pages, "p\u00e1g.")),
               chip(paste(mat_fmt(d$words), "palabras")), chip(d$mtime), tags$span(class = "doc-rel muted", d$rel)),
      if (nzchar(d$summary %||% "")) tags$p(class = "doc-sum", d$summary),
      if (length(d$outline)) tags$div(class = "doc-outline", lapply(head(unlist(d$outline), 8), function(o) tags$span(class = "oc", o))),
      tags$details(class = "doc-full", tags$summary(icon("file-alt"), " Leer el documento completo"), tags$div(class = "doc-text", `data-full` = d$full, d$text,
        if (!is.null(d$full)) tags$div(class = "doc-more", tags$button(type = "button", class = "btn btn-gold btn-xs doc-loadfull", icon("book-open"),
          sprintf(" Mostrar el texto completo (%s caracteres)", format(d$full_chars %||% 0, big.mark = ","))))))))))
}
mat_qbank_ui <- function(cid) {
  m <- mat_get(cid); if (is.null(m) || !length(m$questions)) return(NULL)
  pars <- unique(vapply(m$questions, function(q) q$parcial, ""))
  mat_box("Banco de preguntas y ejercicios", icon_name = "question-circle", sub = length(m$questions),
    tags$p(class = "muted", "Preguntas y enunciados tomados de tus ex\u00e1menes, tareas, cuestionarios y pr\u00e1cticas. Resu\u00e9lvelos y comp\u00e1ralos con tus apuntes."),
    tags$div(class = "mat-filters",
      tags$select(class = "mat-f form-control", `data-k` = "par", tags$option(value = "", "Todos los parciales"), lapply(pars, function(x) tags$option(value = x, x))),
      tags$input(class = "mat-q form-control", type = "search", placeholder = "Buscar una pregunta\u2026"),
      tags$button(type = "button", class = "btn btn-gold mat-rand", icon("random"), " Pregunta al azar"), tags$span(class = "mat-count muted")),
    tags$div(class = "mat-pick"),
    tags$ol(class = "mat-list qlist", lapply(m$questions, function(q) tags$li(class = "doc-card q-item", `data-par` = q$parcial, `data-cat` = q$cat,
      tags$div(class = "q-text", q$q), tags$div(class = "doc-meta", chip(q$cat, "c-cat"), chip(q$parcial, "c-par"), tags$span(class = "muted", q$doc))))))
}
mat_formulas_ui <- function(cid) {
  m <- mat_get(cid); if (is.null(m) || !length(m$formulas)) return(NULL)
  mat_box("F\u00f3rmulas de tus documentos", icon_name = "square-root-alt", sub = length(m$formulas),
    tags$div(class = "f-grid", lapply(m$formulas, function(f) tags$div(class = "f-card", tags$div(class = "f-expr2", f$f), tags$div(class = "muted f-src", f$doc)))))
}
mat_code_ui <- function(cid) {
  m <- mat_get(cid); if (is.null(m) || !length(m$code)) return(NULL)
  langs <- table(vapply(m$code, function(x) x$lang, ""))
  mat_box("Tus programas", icon_name = "code", sub = length(m$code),
    tags$p(class = "muted", paste0("C\u00f3digo que escribiste en el curso: ", paste(sprintf("%s (%d)", names(langs), as.integer(langs)), collapse = ", "), ".")),
    lapply(m$code, function(x) tags$details(class = "code-wrap", tags$summary(icon("file-code"), " ", x$rel, tags$span(class = "mchip", x$lang), tags$span(class = "mchip", paste(x$lines, "l\u00edneas"))),
                                            tags$pre(class = "code-block", x$text))))
}
mat_refs_ui <- function(cid) {
  m <- mat_get(cid); if (is.null(m) || !length(m$refs)) return(NULL)
  mat_box("Libros, manuales y hojas de datos de referencia", icon_name = "book", sub = length(m$refs),
    tags$p(class = "muted", "Material de terceros que guardaste para el curso. Por derechos de autor solo se muestran el t\u00edtulo, el tama\u00f1o y su estructura."),
    tags$table(class = "kv-table ref-table", tags$tr(tags$th("Documento"), tags$th("P\u00e1g."), tags$th("Contenido (primeros t\u00edtulos)")),
      lapply(m$refs, function(r) tags$tr(tags$td(tags$b(r$title), tags$div(class = "muted", r$rel)), tags$td(r$pages %||% "-"),
                                         tags$td(paste(head(unlist(r$outline), 5), collapse = " \u00b7 "))))))
}
