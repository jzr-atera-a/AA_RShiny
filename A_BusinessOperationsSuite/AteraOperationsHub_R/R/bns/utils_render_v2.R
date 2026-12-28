# R/bns/utils_render_v2.R  (20 Dec 2026, R app 1.4.18)
# Richer renderers for the Strategy and Six Sigma types that were still plain grey cards or bare tables:
#   - Weighted Decision Matrix: weights shown as bars, each cell coloured by its score and showing its weighted
#     contribution, totals and ranks COMPUTED HERE (never trusted from the model), the winner highlighted, a stacked
#     bar of each option's total by criterion, the reference as a footnote.
#   - Stakeholder Power / Interest grid: coloured quadrants on real Power and Interest axes, the engagement action of
#     each quadrant, each stakeholder as a numbered card (name, examples, reason), a summary strip, the source as a footnote.
#   - Quadrants (BCG, Ansoff, Porter generic strategies, Balanced Scorecard, any "quadrant" shape): coloured quadrants,
#     axis arrows, item cards.
#   - Grids (SWOT, PESTEL, GE-McKinsey, Blue Ocean ERRC, any "grid" shape): coloured header band per cell, item lists.
#   - Tables (VRIO, TOWS, RACI, and the Six Sigma tables DOE, House of Quality, Check Sheet, SMED, Poka-Yoke): a dark
#     header row, a tinted first column, zebra rows, coloured chips for RACI letters, Yes / No and numbers (heat).
#   - Six Sigma column boards (SIPOC, Seven Wastes, Andon, Cost of Quality): a coloured header per column.
# Everything is inline-styled HTML so it looks the same on screen and in the saved HTML, PDF and PNG.

RV2_PAL <- c("#008A82", "#2E86C1", "#8E44AD", "#E67E22", "#27AE60", "#C0392B", "#16A085", "#B7950B", "#2C3E50", "#D35400")
RV2_HINT <- c(accent_teal = "#008A82", accent_blue = "#2E86C1", accent_purple = "#8E44AD", accent_orange = "#E67E22",
              accent_green = "#27AE60", accent_red = "#C0392B", accent_dark = "#2C3E50", neutral_dark = "#34495E")
if (exists("HUB_HINT")) { RV2_HINT <- HUB_HINT; RV2_PAL <- HUB_PAL }   # one set of design tokens (quality check 5)
RV2_FONT <- "font-family:'Segoe UI',Helvetica,Arial,sans-serif;"

rv2_e <- function(x) htmltools::htmlEscape(gsub("</?(parameter|invoke|antml:[a-z_]+)\\b[^>]*>", "", as.character(x %||% ""), perl = TRUE))   # also cleans rows saved before 1.4.19
rv2_real <- function(x) { x <- as.character(x %||% ""); length(x) && !is.na(x[1]) && nzchar(trimws(x[1])) && !toupper(trimws(x[1])) %in% c("N/A", "NA", "NONE") }
rv2_items <- function(x) {
  x <- as.character(x %||% ""); if (!rv2_real(x)) return(character(0))
  if (exists("hub_items")) return(hub_items(x))
  it <- unlist(strsplit(x, "\\|\\|\\|(SSITEM|DIAGITEM)\\|\\|\\|", perl = TRUE)); it <- trimws(it)
  it[nzchar(it) & !toupper(it) %in% c("N/A", "NA")]
}
rv2_tint <- function(hex, a = 0.12) {   # a light tint of a colour, as a solid hex (prints the same everywhere)
  v <- grDevices::col2rgb(hex)[, 1]; v <- as.integer(round(255 - (255 - v) * a)); sprintf("#%02X%02X%02X", v[1], v[2], v[3])
}
rv2_hint <- function(h, i = 1) { h <- as.character(h %||% ""); if (rv2_real(h) && h %in% names(RV2_HINT)) RV2_HINT[[h]] else RV2_PAL[(i - 1) %% length(RV2_PAL) + 1] }
rv2_is_source <- function(t) grepl("^\\s*(Source|Reference|Ref)\\s*:|Available at:|https?://|\\(Accessed", t, ignore.case = TRUE)
rv2_card <- function(title, inner, icon = "fa-project-diagram") paste0(
  '<div class="diagram-card rv2-card" data-graphic="1" data-no-colwidth="1" style="', RV2_FONT, 'background:#fff;border-radius:12px;padding:18px 20px;border-left:5px solid #008A82;box-shadow:0 1px 6px rgba(0,44,60,.08);">',
  '<div class="chapter-title" style="font-size:20px;font-weight:700;color:#002C3C;margin-bottom:14px;"><i class="fa ', icon, '"></i> ', rv2_e(title), '</div>',
  inner, '</div>')
# a vertical axis label as SVG text: html2canvas (PNG / PDF) cannot draw vertical CSS text (garbled letters, 1.4.18)
rv2_vlabel <- function(txt, col = "#002C3C", size = 13) {
  t <- as.character(txt); h <- as.integer(ceiling(nchar(t) * size * 0.68 + 12))
  sprintf('<svg width="%d" height="%d" viewBox="0 0 %d %d" style="display:block;overflow:visible;"><text transform="rotate(-90)" x="%d" y="%d" text-anchor="middle" font-family="Segoe UI,Helvetica,Arial,sans-serif" font-size="%d" font-weight="800" letter-spacing="1" fill="%s">%s</text></svg>',
          as.integer(size + 6), h, as.integer(size + 6), h, as.integer(-h / 2), as.integer(size), as.integer(size), col, rv2_e(t))
}
rv2_footnote <- function(src) if (!length(src)) "" else paste0(
  '<div style="margin-top:14px;padding:8px 12px;border-top:1px solid #d5e3e2;font-size:12px;color:#4a5a63;line-height:1.45;">',
  '<i class="fa fa-book"></i> ', paste(rv2_e(src), collapse = "<br>"), '</div>')
rv2_title <- function(df) { t <- df[df$component_type == "title", , drop = FALSE]; if (nrow(t) && rv2_real(t$label_text[1])) t$label_text[1] else as.character(df$diagram_name[1] %||% df$title[1] %||% "") }
rv2_body <- function(df) df[df$component_type != "title", , drop = FALSE]
rv2_col <- function(df, n) if (n %in% names(df)) df[[n]] else rep(NA, nrow(df))
rv2_pos <- function(x) { x <- tolower(as.character(x %||% "")); m <- regmatches(x, regexpr("(top|bottom)[_ -](left|right)", x)); if (length(m)) sub("[ -]", "_", m) else "" }

# score 1..10 -> red .. amber .. green
rv2_score_col <- function(s, lo = 1, hi = 10) {
  if (is.na(s)) return("#95A5A6")
  t <- max(0, min(1, (s - lo) / (hi - lo)))
  a <- if (t < 0.5) c(192, 57, 43) + (c(230, 160, 30) - c(192, 57, 43)) * (t / 0.5) else c(230, 160, 30) + (c(39, 174, 96) - c(230, 160, 30)) * ((t - 0.5) / 0.5)
  a <- as.integer(round(a)); sprintf("#%02X%02X%02X", a[1], a[2], a[3])
}

# ---------------------------------------------------------------------------------------- Weighted Decision Matrix
rv2_wdm <- function(df) {
  body <- rv2_body(df)
  gr <- suppressWarnings(as.integer(rv2_col(body, "grid_row"))); gc <- suppressWarnings(as.integer(rv2_col(body, "grid_col")))
  cell <- function(r, c) { i <- which(gr == r & gc == c); if (length(i)) body[i[1], , drop = FALSE] else NULL }
  nr <- max(gr, na.rm = TRUE); nc <- max(gc, na.rm = TRUE)
  opts <- vapply(2:nc, function(c) { x <- cell(1, c); if (is.null(x)) paste("Option", c - 1) else as.character(x$label_text) }, "")
  src <- character(0)
  corner <- cell(1, 1); if (!is.null(corner)) src <- c(src, rv2_items(corner$items_packed), if (rv2_is_source(corner$sub_text %||% "")) corner$sub_text)
  crit <- list()
  for (r in 2:nr) {
    x <- cell(r, 1); if (is.null(x)) next
    lab <- as.character(x$label_text)
    w <- suppressWarnings(as.numeric(sub(".*\\(\\s*([0-9.]+)\\s*%?\\s*\\).*", "\\1", lab)))
    if (!grepl("\\(\\s*[0-9.]+\\s*%?\\s*\\)", lab)) w <- NA
    nm <- trimws(sub("\\(\\s*[0-9.]+\\s*%?\\s*\\)\\s*$", "", lab))
    sc <- vapply(2:nc, function(c) { y <- cell(r, c); if (is.null(y)) NA_real_ else suppressWarnings(as.numeric(regmatches(y$label_text, regexpr("-?[0-9.]+", y$label_text))[1] %||% NA)) }, 0)
    why <- vapply(2:nc, function(c) { y <- cell(r, c); if (is.null(y)) "" else paste(c(if (rv2_real(y$sub_text)) y$sub_text, rv2_items(y$items_packed)), collapse = " ") }, "")
    src <- c(src, Filter(rv2_is_source, rv2_items(x$items_packed)))
    crit[[length(crit) + 1]] <- list(name = nm, w = w, s = sc, why = why, note = Filter(Negate(rv2_is_source), rv2_items(x$items_packed)))
  }
  if (!length(crit)) return(NULL)
  w <- vapply(crit, function(k) k$w, 0); if (all(is.na(w))) w[] <- 100 / length(w); w[is.na(w)] <- 0
  wsum <- sum(w); wn <- if (wsum > 0) w / wsum else rep(1 / length(w), length(w))
  S <- do.call(rbind, lapply(crit, function(k) k$s)); if (is.null(dim(S))) S <- matrix(S, nrow = length(crit))
  contrib <- S * wn; contrib[is.na(contrib)] <- 0
  tot <- colSums(contrib); rk <- rank(-tot, ties.method = "min"); best <- which(rk == 1)
  ccol <- RV2_PAL[(seq_along(crit) - 1) %% length(RV2_PAL) + 1]
  medal <- function(r) c("#B7950B", "#95A5A6", "#CD7F32")[min(r, 3)]

  h <- c('<div style="overflow-x:auto;"><table style="border-collapse:separate;border-spacing:6px;width:100%;table-layout:fixed;font-size:13px;">',
         '<colgroup><col style="width:24%"><col style="width:12%">', rep(sprintf('<col style="width:%.1f%%">', 64 / length(opts)), length(opts)), '</colgroup>',
         '<tr><th style="background:#002C3C;color:#fff;padding:10px;border-radius:8px;text-align:left;">Criterion</th>',
         '<th style="background:#002C3C;color:#fff;padding:10px;border-radius:8px;">Weight</th>')
  for (j in seq_along(opts)) h <- c(h, sprintf('<th style="background:%s;color:#fff;padding:10px;border-radius:8px;font-size:15px;%s">%s%s</th>',
    if (j %in% best) "#008A82" else "#3D5A66", if (j %in% best) "box-shadow:0 0 0 3px #B7950B;" else "", rv2_e(opts[j]),
    if (j %in% best) '<div style="font-size:11px;font-weight:600;color:#FFE9A8;margin-top:2px;">&#9733; RECOMMENDED</div>' else ""))
  h <- c(h, '</tr>')
  for (i in seq_along(crit)) {
    k <- crit[[i]]
    h <- c(h, sprintf('<tr><td style="background:%s;border-left:6px solid %s;padding:10px;border-radius:8px;vertical-align:top;"><b style="color:#002C3C;">%s</b>%s</td>',
      rv2_tint(ccol[i], 0.12), ccol[i], rv2_e(k$name),
      if (length(k$note)) sprintf('<div style="font-size:11.5px;color:#4a5a63;margin-top:4px;">%s</div>', rv2_e(paste(k$note, collapse = " "))) else ""))
    h <- c(h, sprintf('<td style="background:#F4F8F8;padding:10px;border-radius:8px;text-align:center;vertical-align:top;"><div style="font-size:20px;font-weight:700;color:%s;">%s%%</div><div style="height:8px;background:#dde7e7;border-radius:4px;margin-top:6px;"><div style="height:8px;width:%.0f%%;background:%s;border-radius:4px;"></div></div><div style="font-size:11px;color:#5d6d75;margin-top:4px;">%s</div></td>',
      ccol[i], format(round(wn[i] * 100, 1), nsmall = 0), min(100, wn[i] * 100 / max(wn) * 100), ccol[i],
      if (wn[i] == max(wn)) "highest weight" else if (wn[i] == min(wn)) "lowest weight" else ""))
    for (j in seq_along(opts)) {
      s <- k$s[j]; col <- rv2_score_col(s)
      h <- c(h, sprintf('<td style="background:%s;border:1px solid %s;padding:10px;border-radius:8px;vertical-align:top;"><div style="display:flex;align-items:baseline;gap:8px;flex-wrap:wrap;"><span style="background:%s;color:#fff;font-weight:700;font-size:16px;border-radius:14px;padding:2px 10px;">%s<span style="font-size:11px;opacity:.85;">/10</span></span><span style="font-size:12px;color:#2c3e50;">&times; %s%% = <b>%s</b></span></div>%s</td>',
        rv2_tint(col, 0.10 + 0.25 * (contrib[i, j] / max(contrib))), rv2_tint(col, 0.45), col,
        if (is.na(s)) "-" else format(s), format(round(wn[i] * 100, 1)), format(round(contrib[i, j], 2), nsmall = 2),
        if (nzchar(k$why[j])) sprintf('<div style="font-size:12px;color:#34495e;margin-top:6px;line-height:1.4;">%s</div>', rv2_e(k$why[j])) else ""))
    }
    h <- c(h, '</tr>')
  }
  h <- c(h, '<tr><td style="background:#002C3C;color:#fff;padding:10px;border-radius:8px;font-weight:700;">WEIGHTED TOTAL<div style="font-size:11px;font-weight:400;opacity:.85;">&Sigma; score &times; weight (computed by the app)</div></td>',
         sprintf('<td style="background:#002C3C;color:#fff;padding:10px;border-radius:8px;text-align:center;font-weight:700;">%s%%</td>', format(round(sum(wn) * 100))))
  for (j in seq_along(opts)) h <- c(h, sprintf('<td style="background:%s;color:#fff;padding:10px;border-radius:8px;text-align:center;"><div style="font-size:24px;font-weight:800;">%s</div><div style="display:inline-block;margin-top:4px;background:%s;color:#fff;border-radius:10px;padding:1px 10px;font-size:12px;font-weight:700;">Rank %d</div></td>',
    if (j %in% best) "#008A82" else "#3D5A66", format(round(tot[j], 2), nsmall = 2), medal(rk[j]), rk[j]))
  h <- c(h, '</tr></table></div>')

  # stacked bars: what each option's total is made of
  mx <- max(tot, 0.01)
  bars <- c('<div style="margin-top:16px;padding:12px 14px;background:#F7FAFA;border-radius:10px;"><div style="font-weight:700;color:#002C3C;margin-bottom:8px;">How each total is built (weighted points per criterion)</div>')
  for (j in order(-tot)) {
    segs <- paste(vapply(seq_along(crit), function(i) if (contrib[i, j] <= 0) "" else sprintf('<div title="%s: %s" style="width:%.2f%%;background:%s;color:#fff;font-size:11px;text-align:center;overflow:hidden;white-space:nowrap;line-height:22px;">%s</div>',
      rv2_e(crit[[i]]$name), format(round(contrib[i, j], 2)), contrib[i, j] / mx * 100, ccol[i], if (contrib[i, j] / mx > 0.07) format(round(contrib[i, j], 2)) else ""), ""), collapse = "")
    bars <- c(bars, sprintf('<div style="display:flex;align-items:center;gap:10px;margin:5px 0;"><div style="width:150px;font-size:13px;font-weight:%s;color:#002C3C;">%s</div><div style="flex:1;display:flex;height:22px;border-radius:5px;overflow:hidden;background:#e6eeee;">%s</div><div style="width:52px;text-align:right;font-weight:700;color:#002C3C;">%s</div></div>',
      if (j %in% best) "800" else "600", rv2_e(opts[j]), segs, format(round(tot[j], 2), nsmall = 2)))
  }
  bars <- c(bars, '<div style="display:flex;flex-wrap:wrap;gap:12px;margin-top:8px;font-size:11.5px;color:#34495e;">',
            vapply(seq_along(crit), function(i) sprintf('<span><span style="display:inline-block;width:10px;height:10px;background:%s;border-radius:2px;margin-right:4px;"></span>%s (%s%%)</span>', ccol[i], rv2_e(crit[[i]]$name), format(round(wn[i] * 100, 1))), ""), '</div></div>')
  note <- sprintf('<div style="margin-top:10px;font-size:12px;color:#4a5a63;">Scores run from 1 (poor, red) to 10 (excellent, green); the cell shade deepens with the points it adds. %s</div>',
                  if (abs(wsum - 100) > 0.5 && wsum > 0) sprintf("The weights given add up to %s%%, so they were scaled to 100%%.", format(round(wsum, 1))) else "The weights add up to 100%.")
  rv2_card(rv2_title(df), paste(c(h, bars, note, rv2_footnote(unique(src))), collapse = ""), "fa-scale-balanced")
}

# ---------------------------------------------------------------------------------------- Stakeholder grid
RV2_STAKE <- list(
  manage  = list(name = "Manage Closely", col = "#C0392B", act = "Engage fully: involve in decisions, consult early and often.", power = "High power", interest = "High interest"),
  satisfy = list(name = "Keep Satisfied", col = "#8E44AD", act = "Meet their needs; brief on what affects them, avoid overloading.", power = "High power", interest = "Low interest"),
  inform  = list(name = "Keep Informed",  col = "#2E86C1", act = "Keep updated regularly; use their interest and feedback.", power = "Low power", interest = "High interest"),
  monitor = list(name = "Monitor",        col = "#7F8C8D", act = "Watch with minimum effort; check for changes in position.", power = "Low power", interest = "Low interest"))
rv2_stake_key <- function(label, pos) {
  l <- tolower(label %||% "")
  if (grepl("manage", l)) "manage" else if (grepl("satisf", l)) "satisfy" else if (grepl("inform", l)) "inform" else if (grepl("monitor", l)) "monitor"
  else switch(pos %||% "", top_left = "manage", top_right = "satisfy", bottom_left = "inform", bottom_right = "monitor", "monitor")
}
rv2_split_item <- function(t) {
  head <- t; why <- ""
  m <- regexpr(":\\s", t); if (m > 0) { head <- substr(t, 1, m - 1); why <- substr(t, m + 2, nchar(t)) }
  else { m <- regexpr("\\s[-\u2013\u2014]\\s", t); if (m > 0) { head <- substr(t, 1, m - 1); why <- substr(t, m + 3, nchar(t)) } }
  ex <- ""; m <- regexpr("\\s*\\(([^)]*)\\)", head)
  if (m > 0) { ex <- sub("^\\s*\\((.*)\\)$", "\\1", regmatches(head, m)); head <- trimws(sub("\\s*\\([^)]*\\)", "", head)) }
  ex <- sub("^(e\\.g\\.|for example)\\s*", "", ex, ignore.case = TRUE)
  list(name = trimws(head), ex = trimws(ex), why = trimws(why))
}
rv2_stakeholder <- function(df) {
  body <- rv2_body(df); q <- body[body$component_type == "region_quadrant", , drop = FALSE]
  q$quadrant_position <- vapply(rv2_col(q, "quadrant_position"), rv2_pos, "")
  got <- list(); src <- character(0); n <- 0
  for (i in seq_len(nrow(q))) {
    key <- rv2_stake_key(q$label_text[i], q$quadrant_position[i])
    it <- c(rv2_items(q$items_packed[i]))
    src <- c(src, Filter(rv2_is_source, it)); it <- Filter(Negate(rv2_is_source), it)
    got[[key]] <- list(items = c(got[[key]]$items, it), sub = if (rv2_real(q$sub_text[i])) q$sub_text[i] else "")
  }
  num <- 0
  quad <- function(key) {
    k <- RV2_STAKE[[key]]; g <- got[[key]] %||% list(items = character(0), sub = "")
    cards <- vapply(g$items, function(t) { num <<- num + 1; p <- rv2_split_item(t)
      sprintf('<div style="display:flex;gap:9px;background:#fff;border:1px solid %s;border-left:4px solid %s;border-radius:8px;padding:8px 10px;margin-top:8px;"><div style="flex:none;width:24px;height:24px;border-radius:12px;background:%s;color:#fff;font-weight:700;font-size:12px;display:flex;align-items:center;justify-content:center;">%d</div><div style="min-width:0;"><div style="font-weight:700;color:#1d2d35;font-size:13.5px;">%s</div>%s%s</div></div>',
        rv2_tint(k$col, 0.35), k$col, k$col, num, rv2_e(p$name),
        if (nzchar(p$ex)) sprintf('<div style="font-size:11.5px;color:%s;font-style:italic;">%s</div>', k$col, rv2_e(p$ex)) else "",
        if (nzchar(p$why)) sprintf('<div style="font-size:12px;color:#34495e;margin-top:2px;line-height:1.4;">%s</div>', rv2_e(p$why)) else "") }, "")
    sprintf('<div style="background:%s;border:2px solid %s;border-radius:12px;padding:12px;min-height:150px;"><div style="display:flex;justify-content:space-between;align-items:center;gap:8px;"><span style="background:%s;color:#fff;font-weight:700;font-size:15px;border-radius:8px;padding:4px 12px;">%s</span><span style="font-size:11px;color:#4a5a63;text-align:right;">%s &middot; %s<br><b>%d</b> stakeholder%s</span></div><div style="font-size:12px;color:#2c3e50;margin-top:8px;"><i class="fa fa-bullseye"></i> <b>Action:</b> %s</div>%s%s</div>',
      rv2_tint(k$col, 0.09), rv2_tint(k$col, 0.5), k$col, k$name, k$power, k$interest, length(g$items), if (length(g$items) == 1) "" else "s",
      rv2_e(if (nzchar(g$sub)) g$sub else k$act), if (length(cards)) paste(cards, collapse = "") else '<div style="font-size:12px;color:#7f8c8d;margin-top:8px;">(none)</div>', "")
  }
  # standard layout: Power up the side, Interest along the bottom (low left, high right)
  grid <- paste0(
    '<div style="display:grid;grid-template-columns:38px 1fr 1fr;grid-template-rows:auto auto 34px;gap:10px;">',
    '<div style="grid-row:1 / span 2;grid-column:1;display:flex;flex-direction:column;align-items:center;justify-content:space-between;padding:4px 0;">',
      '<span style="font-size:11px;color:#002C3C;font-weight:700;">HIGH</span>',
      '<div style="flex:1;width:4px;background:linear-gradient(#002C3C,#9fbcbc);margin:6px 0;border-radius:2px;position:relative;"><span style="position:absolute;top:-6px;left:-5px;width:0;height:0;border-left:7px solid transparent;border-right:7px solid transparent;border-bottom:9px solid #002C3C;"></span></div>',
      rv2_vlabel("POWER (influence)"),
      '<div style="flex:1;width:4px;background:#9fbcbc;margin:6px 0;border-radius:2px;"></div>',
      '<span style="font-size:11px;color:#5d6d75;font-weight:700;">LOW</span></div>',
    '<div style="grid-row:1;grid-column:2;">', quad("satisfy"), '</div>',
    '<div style="grid-row:1;grid-column:3;">', quad("manage"), '</div>',
    '<div style="grid-row:2;grid-column:2;">', quad("monitor"), '</div>',
    '<div style="grid-row:2;grid-column:3;">', quad("inform"), '</div>',
    '<div style="grid-row:3;grid-column:2 / span 2;display:flex;align-items:center;gap:8px;">',
      '<span style="font-size:11px;color:#5d6d75;font-weight:700;">LOW</span>',
      '<div style="flex:1;height:4px;background:linear-gradient(90deg,#9fbcbc,#002C3C);border-radius:2px;position:relative;"><span style="position:absolute;right:-6px;top:-5px;width:0;height:0;border-top:7px solid transparent;border-bottom:7px solid transparent;border-left:9px solid #002C3C;"></span></div>',
      '<span style="font-weight:800;color:#002C3C;letter-spacing:1px;font-size:13px;">INTEREST (activity)</span>',
      '<div style="flex:1;height:4px;background:#002C3C;border-radius:2px;"></div>',
      '<span style="font-size:11px;color:#002C3C;font-weight:700;">HIGH</span></div>',
    '</div>')
  counts <- vapply(names(RV2_STAKE), function(k) length(got[[k]]$items %||% character(0)), 0L)
  strip <- paste0('<div style="display:flex;flex-wrap:wrap;gap:10px;margin-top:14px;">',
    paste(vapply(names(RV2_STAKE), function(k) sprintf('<div style="flex:1;min-width:150px;background:%s;border-radius:8px;padding:8px 10px;color:#fff;"><div style="font-size:20px;font-weight:800;">%d</div><div style="font-size:12px;font-weight:600;">%s</div></div>',
      RV2_STAKE[[k]]$col, counts[[k]], RV2_STAKE[[k]]$name), ""), collapse = ""), '</div>')
  rv2_card(rv2_title(df), paste0(grid, strip, rv2_footnote(unique(src))), "fa-users")
}

# ---------------------------------------------------------------------------------------- generic quadrant
RV2_QUAD_COLS <- list(
  bcg_matrix = c(top_left = "#B7950B", top_right = "#8E44AD", bottom_left = "#27AE60", bottom_right = "#C0392B"),
  ansoff_matrix = c(top_left = "#2E86C1", top_right = "#E67E22", bottom_left = "#27AE60", bottom_right = "#C0392B"),
  porters_generic_strategies = c(top_left = "#008A82", top_right = "#2E86C1", bottom_left = "#E67E22", bottom_right = "#8E44AD"),
  balanced_scorecard = c(top_left = "#27AE60", top_right = "#2E86C1", bottom_left = "#E67E22", bottom_right = "#8E44AD"))
RV2_QUAD_ICON <- list(bcg_matrix = c(top_left = "fa-star", top_right = "fa-question", bottom_left = "fa-sack-dollar fa-money", bottom_right = "fa-dog fa-paw"))
rv2_quadrant <- function(df, type) {
  body <- rv2_body(df)
  q <- body[body$component_type == "region_quadrant" | nzchar(vapply(rv2_col(body, "quadrant_position"), rv2_pos, "")), , drop = FALSE]
  q$quadrant_position <- vapply(rv2_col(q, "quadrant_position"), rv2_pos, "")
  ax <- body[body$component_type == "axis_label", , drop = FALSE]
  xl <- as.character(ax$label_text[ax$value_axis %in% "x"][1] %||% ""); yl <- as.character(ax$label_text[ax$value_axis %in% "y"][1] %||% "")
  cols <- RV2_QUAD_COLS[[type]] %||% c(top_left = "#008A82", top_right = "#2E86C1", bottom_left = "#E67E22", bottom_right = "#8E44AD")
  src <- character(0)
  cellh <- function(pos, k) {
    r <- q[q$quadrant_position %in% pos, , drop = FALSE]; col <- if (rv2_real(r$color_hint[1] %||% "") && is.null(RV2_QUAD_COLS[[type]])) rv2_hint(r$color_hint[1], k) else cols[[pos]]
    if (!nrow(r)) return(sprintf('<div style="background:#f6f8f8;border:2px dashed #ccd;border-radius:12px;min-height:120px;"></div>'))
    it <- rv2_items(r$items_packed[1]); src <<- c(src, Filter(rv2_is_source, it)); it <- Filter(Negate(rv2_is_source), it)
    ic <- RV2_QUAD_ICON[[type]][[pos]] %||% ""
    sprintf('<div style="background:%s;border:2px solid %s;border-radius:12px;padding:12px;min-height:140px;"><div style="background:%s;color:#fff;font-weight:700;font-size:15px;border-radius:8px;padding:5px 12px;display:inline-block;">%s%s</div>%s%s</div>',
      rv2_tint(col, 0.09), rv2_tint(col, 0.5), col, if (nzchar(ic)) sprintf('<i class="fa %s"></i> ', ic) else "", rv2_e(r$label_text[1]),
      if (rv2_real(r$sub_text[1])) sprintf('<div style="font-size:12.5px;color:#2c3e50;margin-top:8px;font-style:italic;">%s</div>', rv2_e(r$sub_text[1])) else "",
      if (length(it)) paste0('<ul style="margin:8px 0 0;padding-left:18px;font-size:13px;color:#1d2d35;line-height:1.45;">', paste0('<li style="margin:3px 0;">', rv2_e(it), '</li>', collapse = ""), '</ul>') else "")
  }
  arrow_y <- if (nzchar(yl)) paste0('<div style="grid-row:1 / span 2;grid-column:1;display:flex;flex-direction:column;align-items:center;"><div style="width:0;height:0;border-left:7px solid transparent;border-right:7px solid transparent;border-bottom:9px solid #002C3C;"></div><div style="flex:1;width:4px;background:linear-gradient(#002C3C,#9fbcbc);border-radius:2px;"></div><div style="margin-top:6px;">', rv2_vlabel(yl), '</div></div>') else '<div style="grid-row:1 / span 2;grid-column:1;"></div>'
  arrow_x <- if (nzchar(xl)) paste0('<div style="grid-row:3;grid-column:2 / span 2;display:flex;align-items:center;gap:8px;"><div style="flex:1;height:4px;background:linear-gradient(90deg,#9fbcbc,#002C3C);border-radius:2px;"></div><div style="width:0;height:0;border-top:7px solid transparent;border-bottom:7px solid transparent;border-left:9px solid #002C3C;"></div><span style="font-weight:800;color:#002C3C;font-size:13px;">', rv2_e(xl), '</span></div>') else ""
  grid <- paste0('<div style="display:grid;grid-template-columns:', if (nzchar(yl)) "34px" else "0px", ' 1fr 1fr;gap:10px;">', arrow_y,
    '<div style="grid-row:1;grid-column:2;">', cellh("top_left", 1), '</div><div style="grid-row:1;grid-column:3;">', cellh("top_right", 2), '</div>',
    '<div style="grid-row:2;grid-column:2;">', cellh("bottom_left", 3), '</div><div style="grid-row:2;grid-column:3;">', cellh("bottom_right", 4), '</div>', arrow_x, '</div>')
  rv2_card(rv2_title(df), paste0(grid, rv2_footnote(unique(src))), "fa-th-large")
}

# ---------------------------------------------------------------------------------------- generic grid of cards
RV2_GRID_COLS <- list(
  swot = c("#27AE60", "#C0392B", "#2E86C1", "#E67E22"),
  pestel = c("#8E44AD", "#2E86C1", "#E67E22", "#16A085", "#27AE60", "#C0392B"),
  blue_ocean_errc = c("#C0392B", "#E67E22", "#27AE60", "#2E86C1"))
rv2_grid <- function(df, type) {
  body <- rv2_body(df)
  ax <- body[body$component_type == "axis_label", , drop = FALSE]; cells <- body[body$component_type != "axis_label", , drop = FALSE]
  gr <- suppressWarnings(as.integer(rv2_col(cells, "grid_row"))); gc <- suppressWarnings(as.integer(rv2_col(cells, "grid_col")))
  gr[is.na(gr)] <- 1; gc[is.na(gc)] <- seq_len(sum(is.na(gc)))
  nr <- max(gr, 1); nc <- max(gc, 1); src <- character(0)
  o <- order(gr, gc); pal <- RV2_GRID_COLS[[type]]
  h <- sprintf('<div style="display:grid;grid-template-columns:repeat(%d,minmax(0,1fr));gap:10px;">', nc)
  for (k in seq_along(o)) {
    i <- o[k]; r <- cells[i, , drop = FALSE]
    col <- if (identical(type, "ge_mckinsey_matrix")) { t <- ((nr - gr[i]) + (gc[i] - 1)) / max(1, nr + nc - 2); rv2_score_col(1 + 9 * (1 - t)) }
           else if (!is.null(pal)) pal[(k - 1) %% length(pal) + 1] else rv2_hint(r$color_hint, k)
    it <- rv2_items(r$items_packed); src <- c(src, Filter(rv2_is_source, it)); it <- Filter(Negate(rv2_is_source), it)
    h <- c(h, sprintf('<div style="grid-row:%d;grid-column:%d;background:%s;border:1px solid %s;border-radius:12px;overflow:hidden;"><div style="background:%s;color:#fff;font-weight:700;font-size:15px;padding:8px 12px;">%s</div><div style="padding:10px 12px;">%s%s</div></div>',
      gr[i], gc[i], rv2_tint(col, 0.07), rv2_tint(col, 0.45), col, rv2_e(r$label_text),
      if (rv2_real(r$sub_text)) sprintf('<div style="font-size:12.5px;color:#2c3e50;font-style:italic;margin-bottom:4px;">%s</div>', rv2_e(r$sub_text)) else "",
      if (length(it)) paste0('<ul style="margin:0;padding-left:18px;font-size:13px;line-height:1.45;color:#1d2d35;">', paste0('<li style="margin:3px 0;">', rv2_e(it), '</li>', collapse = ""), '</ul>') else ""))
  }
  h <- c(h, '</div>')
  if (nrow(ax)) {
    yl <- ax$label_text[ax$value_axis %in% "y"][1]; xl <- ax$label_text[ax$value_axis %in% "x"][1]
    h <- c(if (rv2_real(yl)) sprintf('<div style="font-weight:700;color:#002C3C;margin-bottom:6px;">&#8593; %s</div>', rv2_e(yl)), h,
           if (rv2_real(xl)) sprintf('<div style="font-weight:700;color:#002C3C;margin-top:6px;text-align:right;">%s &#8594;</div>', rv2_e(xl)))
  }
  rv2_card(rv2_title(df), paste0(paste(h, collapse = ""), rv2_footnote(unique(src))), "fa-th")
}

# ---------------------------------------------------------------------------------------- generic data table
rv2_chip <- function(v, type) {
  t <- trimws(as.character(v %||% ""))
  if (type == "raci_matrix" && toupper(t) %in% c("R", "A", "C", "I")) {
    col <- c(R = "#2E86C1", A = "#C0392B", C = "#E67E22", I = "#7F8C8D")[[toupper(t)]]
    return(sprintf('<span style="display:inline-block;min-width:30px;background:%s;color:#fff;font-weight:800;border-radius:6px;padding:3px 8px;text-align:center;">%s</span>', col, toupper(t)))
  }
  if (grepl("^(yes|y|no|n|\u2713|\u2717|true|false)$", t, ignore.case = TRUE)) {
    ok <- grepl("^(yes|y|\u2713|true)$", t, ignore.case = TRUE)
    return(sprintf('<span style="display:inline-block;background:%s;color:#fff;font-weight:700;border-radius:6px;padding:2px 10px;">%s</span>', if (ok) "#27AE60" else "#C0392B", rv2_e(t)))
  }
  NULL
}
rv2_table <- function(df, type, num_heat = TRUE) {
  body <- rv2_body(df)
  gr <- suppressWarnings(as.integer(rv2_col(body, "grid_row"))); gc <- suppressWarnings(as.integer(rv2_col(body, "grid_col")))
  keep <- !is.na(gr) & !is.na(gc); body <- body[keep, , drop = FALSE]; gr <- gr[keep]; gc <- gc[keep]
  if (!nrow(body)) return(NULL)
  nr <- max(gr); nc <- max(gc); src <- character(0)
  get <- function(r, c) { i <- which(gr == r & gc == c); if (length(i)) body[i[1], , drop = FALSE] else NULL }
  nums <- suppressWarnings(as.numeric(body$label_text[gr > 1 & gc > 1])); nums <- nums[!is.na(nums)]
  lo <- if (length(nums)) min(nums) else 0; hi <- if (length(nums)) max(nums) else 1
  hdr_col <- if (type %in% c("tows_matrix")) c("#002C3C", "#27AE60", "#C0392B") else "#002C3C"
  h <- '<div style="overflow-x:auto;"><table style="border-collapse:separate;border-spacing:0;width:100%;font-size:13px;border-radius:10px;overflow:hidden;border:1px solid #cfdede;">'
  for (r in seq_len(nr)) {
    h <- c(h, '<tr>')
    for (c in seq_len(nc)) {
      x <- get(r, c); lab <- if (is.null(x)) "" else as.character(x$label_text %||% "")
      if (!rv2_real(lab) && r == 1 && c == 1) lab <- ""
      it <- if (is.null(x)) character(0) else rv2_items(x$items_packed); src <- c(src, Filter(rv2_is_source, it)); it <- Filter(Negate(rv2_is_source), it)
      sub <- if (!is.null(x) && rv2_real(x$sub_text)) as.character(x$sub_text) else ""
      if (r == 1) {
        h <- c(h, sprintf('<th style="background:%s;color:#fff;padding:10px 12px;text-align:%s;font-size:14px;border-right:1px solid rgba(255,255,255,.15);vertical-align:bottom;">%s%s</th>',
          hdr_col[min(c, length(hdr_col))], if (c == 1) "left" else "center", rv2_e(if (rv2_real(lab)) lab else ""),
          if (nzchar(sub)) sprintf('<div style="font-size:11px;font-weight:400;opacity:.85;">%s</div>', rv2_e(sub)) else ""))
        next
      }
      bg <- if (r %% 2 == 0) "#ffffff" else "#F5F9F9"
      if (c == 1) {
        h <- c(h, sprintf('<td style="background:#E7F3F2;border-top:1px solid #dbe7e7;padding:9px 12px;font-weight:700;color:#002C3C;vertical-align:top;border-left:5px solid %s;">%s%s%s</td>',
          RV2_PAL[(r - 2) %% length(RV2_PAL) + 1], rv2_e(lab), if (nzchar(sub)) sprintf('<div style="font-size:11.5px;font-weight:400;color:#4a5a63;">%s</div>', rv2_e(sub)) else "",
          if (length(it)) sprintf('<div style="font-size:11.5px;font-weight:400;color:#4a5a63;">%s</div>', rv2_e(paste(it, collapse = "; "))) else ""))
        next
      }
      if (!rv2_real(lab)) { lab <- ""; if (length(it)) { lab <- paste(it, collapse = "; "); it <- character(0) } }   # Hub: never print "N/A"; cell text in items shown full size
      chip <- rv2_chip(lab, type); n <- suppressWarnings(as.numeric(lab))
      inner <- if (!is.null(chip)) chip else if (num_heat && !is.na(n) && grepl("^\\s*-?[0-9.]+\\s*$", lab)) {
        # shade by size within the column, one hue (a bigger number is not "better"); counts of defects in red
        cv <- suppressWarnings(as.numeric(vapply(2:nr, function(rr) { y <- get(rr, c); if (is.null(y)) NA_character_ else as.character(y$label_text) }, "")))
        cv <- cv[!is.na(cv)]; clo <- min(cv); chi <- max(cv); t <- if (chi > clo) (n - clo) / (chi - clo) else 0.5
        hue <- if (type == "check_sheet") "#C0392B" else "#008A82"
        bg <- rv2_tint(hue, 0.06 + 0.42 * t); sprintf('<span style="font-weight:800;font-size:15px;color:%s;">%s</span>', if (t > 0.6) "#0b2a33" else "#1d3c45", rv2_e(lab))
      } else sprintf('<span style="color:#1d2d35;">%s</span>', rv2_e(lab))
      h <- c(h, sprintf('<td style="background:%s;border-top:1px solid #dbe7e7;border-left:1px solid #e6efef;padding:9px 12px;text-align:%s;vertical-align:top;">%s%s%s</td>',
        bg, if (!is.null(chip) || !is.na(n)) "center" else "left", inner,
        if (nzchar(sub)) sprintf('<div style="font-size:11.5px;color:#4a5a63;margin-top:3px;text-align:left;">%s</div>', rv2_e(sub)) else "",
        if (length(it)) sprintf('<div style="font-size:11.5px;color:#4a5a63;margin-top:3px;text-align:left;">%s</div>', rv2_e(paste(it, collapse = "; "))) else ""))
    }
    h <- c(h, '</tr>')
  }
  h <- c(h, '</table></div>')
  legend <- if (type == "raci_matrix") paste0('<div style="margin-top:10px;font-size:12px;display:flex;gap:14px;flex-wrap:wrap;">',
    rv2_chip("R", type), ' Responsible ', rv2_chip("A", type), ' Accountable ', rv2_chip("C", type), ' Consulted ', rv2_chip("I", type), ' Informed</div>') else ""
  rv2_card(rv2_title(df), paste0(paste(h, collapse = ""), legend, rv2_footnote(unique(src))), "fa-table")
}

# ---------------------------------------------------------------------------------------- Six Sigma column boards
rv2_columns <- function(df, type) {
  body <- rv2_body(df); gc <- suppressWarnings(as.integer(rv2_col(body, "grid_col"))); gc[is.na(gc)] <- seq_len(sum(is.na(gc)))
  o <- order(gc, suppressWarnings(as.integer(rv2_col(body, "sequence_order")))); src <- character(0)
  pal <- if (type == "sipoc") c("#2E86C1", "#16A085", "#008A82", "#E67E22", "#8E44AD") else RV2_PAL
  h <- sprintf('<div style="display:grid;grid-template-columns:repeat(%d,minmax(0,1fr));gap:8px;">', max(1, length(unique(gc))))
  for (k in seq_along(o)) {
    r <- body[o[k], , drop = FALSE]; col <- if (type == "sipoc" || !rv2_real(r$color_hint)) pal[(k - 1) %% length(pal) + 1] else rv2_hint(r$color_hint, k)
    it <- rv2_items(r$items_packed); src <- c(src, Filter(rv2_is_source, it)); it <- Filter(Negate(rv2_is_source), it)
    h <- c(h, sprintf('<div style="background:%s;border:1px solid %s;border-radius:12px;overflow:hidden;display:flex;flex-direction:column;"><div style="background:%s;color:#fff;font-weight:800;font-size:15px;padding:10px;text-align:center;%s">%s</div><div style="padding:10px 12px;">%s%s</div></div>',
      rv2_tint(col, 0.07), rv2_tint(col, 0.45), col, if (type == "sipoc") "clip-path:polygon(0 0,94% 0,100% 50%,94% 100%,0 100%);" else "", rv2_e(r$label_text),
      if (rv2_real(r$sub_text)) sprintf('<div style="font-size:12.5px;color:#2c3e50;font-style:italic;margin-bottom:6px;">%s</div>', rv2_e(r$sub_text)) else "",
      if (length(it)) paste0(vapply(it, function(t) sprintf('<div style="background:#fff;border:1px solid %s;border-radius:7px;padding:6px 8px;margin:5px 0;font-size:12.5px;color:#1d2d35;line-height:1.4;">%s</div>', rv2_tint(col, 0.4), rv2_e(t)), ""), collapse = "") else ""))
  }
  h <- c(h, '</div>')
  rv2_card(rv2_title(df), paste0(paste(h, collapse = ""), rv2_footnote(unique(src))), "fa-industry")
}

# ---------------------------------------------------------------------------------------- Five Whys (had no renderer)
rv2_whys <- function(df) {
  body <- rv2_body(df); o <- order(suppressWarnings(as.integer(rv2_col(body, "sequence_order")))); body <- body[o, , drop = FALSE]
  n <- nrow(body); src <- character(0); h <- character(0)
  for (i in seq_len(n)) {
    r <- body[i, , drop = FALSE]; last <- i == n
    col <- if (last) "#27AE60" else c("#2E86C1", "#16A085", "#8E44AD", "#E67E22", "#2C3E50")[(i - 1) %% 5 + 1]
    it <- rv2_items(r$items_packed); src <- c(src, Filter(rv2_is_source, it)); it <- Filter(Negate(rv2_is_source), it)
    h <- c(h, sprintf('<div style="display:flex;gap:12px;align-items:stretch;margin-left:%dpx;"><div style="flex:none;width:64px;background:%s;color:#fff;border-radius:10px;display:flex;flex-direction:column;align-items:center;justify-content:center;font-weight:800;"><span style="font-size:11px;opacity:.85;">WHY</span><span style="font-size:24px;">%d</span></div><div style="flex:1;background:%s;border:2px solid %s;border-radius:10px;padding:10px 14px;"><div style="font-weight:700;color:#1d2d35;font-size:14px;">%s</div>%s%s</div></div>',
      as.integer(min(i - 1, 6) * 18), col, i, rv2_tint(col, if (last) 0.16 else 0.08), rv2_tint(col, 0.5), rv2_e(r$label_text),
      if (rv2_real(r$sub_text)) sprintf('<div style="margin-top:6px;font-size:13px;color:#2c3e50;"><b style="color:%s;">Because:</b> %s</div>', col, rv2_e(r$sub_text)) else "",
      if (length(it)) sprintf('<div style="font-size:12px;color:#4a5a63;margin-top:4px;">%s</div>', rv2_e(paste(it, collapse = "; "))) else ""))
    if (!last) h <- c(h, sprintf('<div style="margin-left:%dpx;height:22px;width:4px;background:#9fbcbc;"></div>', as.integer(min(i - 1, 6) * 18 + 30)))
  }
  root <- body[n, , drop = FALSE]
  h <- c(h, sprintf('<div style="margin-top:14px;background:#27AE60;color:#fff;border-radius:10px;padding:12px 16px;"><i class="fa fa-crosshairs"></i> <b>Root cause:</b> %s</div>', rv2_e(if (rv2_real(root$sub_text)) root$sub_text else root$label_text)))
  rv2_card(rv2_title(df), paste0(paste(h, collapse = ""), rv2_footnote(unique(src))), "fa-question-circle")
}

# ---------------------------------------------------------------------------------------- dispatch
# Returns an HTML object, or NULL to let the old renderer draw it (for data the new one cannot read).
RV2_STRATEGY <- list(weighted_decision_matrix = "wdm", bcg_matrix = "quad", ansoff_matrix = "quad", porters_generic_strategies = "quad",
                     swot = "grid", pestel = "grid", ge_mckinsey_matrix = "grid", blue_ocean_errc = "grid",
                     vrio = "table", tows_matrix = "table", raci_matrix = "table")
# ---------------------------------------------------------------------------------------- Pugh matrix (1.4.21)
# Baseline column shaded as the datum, +/S/- chips per cell (green/grey/red) with the reason under it, counts of
# +, S and - and the NET per concept computed here, the best concept marked, and bars showing how each net is made.
rv2_pugh <- function(df) {
  body <- rv2_body(df)
  gr <- suppressWarnings(as.integer(rv2_col(body, "grid_row"))); gc <- suppressWarnings(as.integer(rv2_col(body, "grid_col")))
  cell <- function(r, c) { i <- which(gr == r & gc == c); if (length(i)) body[i[1], , drop = FALSE] else NULL }
  nr <- max(gr, na.rm = TRUE); nc <- max(gc, na.rm = TRUE); if (nr < 2 || nc < 2) return(NULL)
  con <- vapply(seq_len(nc), function(c) { x <- cell(1, c); if (is.null(x) || !rv2_real(x$label_text)) (if (c == 1) "Baseline" else paste("Concept", c)) else as.character(x$label_text) }, "")
  # 1.4.22: the datum's real name (A6.2: it showed "Baseline"): row 1 col 1 [sub_text], else its label unless that is "Criterion"
  x11 <- cell(1, 1)
  if (!is.null(x11)) { st <- as.character(x11$sub_text %||% ""); lb <- as.character(x11$label_text %||% "")
    con[1] <- if (rv2_real(st) && !grepl("^[+S\u2212-]$", trimws(st))) st else if (rv2_real(lb) && !grepl("^(criteri(on|a)|baseline)$", trimws(tolower(lb)))) lb else "Baseline" }
  sym_of <- function(x) { v <- toupper(trimws(as.character(x %||% "S"))); if (grepl("^\\+", v)) 1 else if (grepl("^(-|\u2212)", v)) -1 else 0 }
  src <- character(0); crit <- list()
  for (r in 2:nr) {
    x <- cell(r, 1); nm <- if (is.null(x)) paste("Criterion", r - 1) else as.character(x$label_text)
    v <- vapply(seq_len(nc), function(c) { if (c == 1) 0 else { y <- cell(r, c); if (is.null(y)) 0 else sym_of(y$sub_text) } }, 0)
    why <- vapply(seq_len(nc), function(c) { y <- cell(r, c); if (is.null(y) || c == 1) "" else paste(Filter(Negate(rv2_is_source), rv2_items(y$items_packed)), collapse = " ") }, "")
    if (!is.null(x)) src <- c(src, Filter(rv2_is_source, rv2_items(x$items_packed)))
    crit[[length(crit) + 1]] <- list(name = nm, v = v, why = why)
  }
  V <- do.call(rbind, lapply(crit, `[[`, "v")); if (is.null(dim(V))) V <- matrix(V, nrow = length(crit))
  plus <- colSums(V > 0); minus <- colSums(V < 0); same <- colSums(V == 0); net <- plus - minus
  cand <- if (nc > 1) 2:nc else 1; best <- cand[net[cand] == max(net[cand])]
  if (max(net[cand]) <= 0) best <- integer(0)
  chip <- function(v) { col <- c("-1" = "#C0392B", "0" = "#7F8C8D", "1" = "#1E8449")[[as.character(v)]]
    sprintf('<span style="display:inline-block;min-width:34px;padding:3px 0;border-radius:14px;background:%s;color:#fff;font-weight:800;font-size:16px;text-align:center;">%s</span>', col, c("-1" = "&minus;", "0" = "S", "1" = "+")[[as.character(v)]]) }
  bg <- function(v) c("-1" = "#FBEAEA", "0" = "#F4F6F6", "1" = "#E8F6EE")[[as.character(v)]]
  h <- c('<div style="overflow-x:auto;"><table style="border-collapse:separate;border-spacing:6px;width:100%;table-layout:fixed;font-size:13px;">',
         sprintf('<colgroup><col style="width:24%%">%s</colgroup>', paste(rep(sprintf('<col style="width:%.1f%%">', 76 / nc), nc), collapse = "")),
         '<tr><th style="background:#002C3C;color:#fff;padding:10px;border-radius:8px;text-align:left;">Criterion</th>')
  for (j in seq_len(nc)) h <- c(h, sprintf('<th style="background:%s;color:#fff;padding:10px;border-radius:8px;font-size:14px;%s">%s<div style="font-size:11px;font-weight:600;margin-top:2px;color:%s;">%s</div></th>',
    if (j == 1) "#5D6D7E" else if (j %in% best) "#008A82" else "#3D5A66", if (j %in% best) "box-shadow:0 0 0 3px #B7950B;" else "", rv2_e(con[j]),
    if (j %in% best) "#FFE9A8" else "#D6E4E8", if (j == 1) "DATUM - all others compared to it" else if (j %in% best) "&#9733; BEST CONCEPT" else ""))
  h <- c(h, '</tr>')
  for (i in seq_along(crit)) {
    k <- crit[[i]]
    h <- c(h, sprintf('<tr><td style="background:#EEF5F5;border-left:6px solid #008A82;padding:10px;border-radius:8px;vertical-align:top;"><b style="color:#002C3C;">%s</b></td>', rv2_e(k$name)))
    for (j in seq_len(nc)) h <- c(h, if (j == 1)
      '<td style="background:repeating-linear-gradient(45deg,#EEF1F3,#EEF1F3 6px,#E3E8EB 6px,#E3E8EB 12px);padding:10px;border-radius:8px;text-align:center;color:#5D6D7E;font-weight:700;vertical-align:top;">datum</td>'
      else sprintf('<td style="background:%s;padding:10px;border-radius:8px;text-align:center;vertical-align:top;">%s%s</td>', bg(k$v[j]), chip(k$v[j]),
        if (nzchar(k$why[j])) sprintf('<div style="font-size:11.5px;color:#34495e;margin-top:6px;line-height:1.35;text-align:left;">%s</div>', rv2_e(k$why[j])) else ""))
    h <- c(h, '</tr>')
  }
  row <- function(lab, vals, col) c(sprintf('<tr><td style="background:#002C3C;color:#fff;padding:8px 10px;border-radius:8px;font-weight:700;">%s</td>', lab),
    vapply(seq_len(nc), function(j) sprintf('<td style="background:%s;padding:8px;border-radius:8px;text-align:center;font-weight:700;color:%s;">%s</td>', if (j == 1) "#EEF1F3" else "#F7FAFA", col, if (j == 1) "-" else vals[j]), ""), '</tr>')
  h <- c(h, row("Count of +", plus, "#1E8449"), row("Count of S", same, "#7F8C8D"), row("Count of &minus;", minus, "#C0392B"))
  h <- c(h, '<tr><td style="background:#002C3C;color:#fff;padding:10px;border-radius:8px;font-weight:700;">NET SCORE<div style="font-size:11px;font-weight:400;opacity:.85;">(+) minus (&minus;), computed by the app</div></td>',
         vapply(seq_len(nc), function(j) sprintf('<td style="background:%s;color:#fff;padding:10px;border-radius:8px;text-align:center;font-size:22px;font-weight:800;">%s</td>',
           if (j == 1) "#5D6D7E" else if (j %in% best) "#008A82" else if (net[j] < 0) "#A93226" else if (net[j] == 0) "#7F8C8D" else "#3D5A66", if (j == 1) "0" else sprintf("%+d", net[j])), ""), '</tr></table></div>')
  mx <- max(c(plus[cand], minus[cand], 1))
  bars <- c('<div style="margin-top:16px;padding:12px 14px;background:#F7FAFA;border-radius:10px;"><div style="font-weight:700;color:#002C3C;margin-bottom:8px;">Better (+) and worse (&minus;) than the baseline, per concept</div>')
  for (j in cand[order(-net[cand])]) bars <- c(bars, sprintf(
    '<div style="display:flex;align-items:center;gap:10px;margin:5px 0;"><div style="width:150px;font-size:13px;font-weight:%s;color:#002C3C;">%s</div><div style="flex:1;display:flex;justify-content:flex-end;"><div style="width:%.1f%%;height:20px;background:#C0392B;border-radius:5px 0 0 5px;color:#fff;font-size:11px;text-align:left;padding-left:4px;line-height:20px;">%s</div></div><div style="width:2px;height:26px;background:#002C3C;"></div><div style="flex:1;"><div style="width:%.1f%%;height:20px;background:#1E8449;border-radius:0 5px 5px 0;color:#fff;font-size:11px;text-align:right;padding-right:4px;line-height:20px;">%s</div></div><div style="width:46px;font-weight:800;color:#002C3C;">%+d</div></div>',
    if (j %in% best) "800" else "600", rv2_e(con[j]), minus[j] / mx * 100, if (minus[j]) paste0("&minus;", minus[j]) else "", plus[j] / mx * 100, if (plus[j]) paste0("+", plus[j]) else "", net[j]))
  bars <- gsub("width:0\\.0%;([^\"]*?)padding-(left|right):4px", "width:0.0%;\\1padding-\\2:0", bars, perl = TRUE)   # 1.4.22: no red/green sliver at 0
  bars <- c(bars, '</div>')
  note <- sprintf('<div style="margin-top:10px;font-size:12px;color:#4a5a63;">Each concept is compared with the baseline (%s) on every criterion: + better, S same, &minus; worse. %s</div>',
    rv2_e(con[1]), if (length(best)) sprintf("Highest net score: %s. A Pugh matrix narrows the field - combine the strengths of the leaders and run it again.", rv2_e(paste(con[best], collapse = " and "))) else "No concept beats the baseline overall - improve the concepts or keep the baseline.")
  rv2_card(rv2_title(df), paste(c(h, bars, note, rv2_footnote(unique(src))), collapse = ""), "fa-table-cells")
}

RV2_SIXSIGMA <- list(stakeholder_analysis = "stake", pugh_matrix = "pugh", five_whys = "whys", balanced_scorecard = "quad",
                     doe_table = "table", house_of_quality = "table", check_sheet = "table", poka_yoke_devices = "table", smed_analysis = "table",
                     sipoc = "cols", seven_wastes = "cols", andon_board = "cols", cost_of_quality = "cols")
rv2_render <- function(df, type, shape = NULL, suite = "strategy") {
  kind <- (if (suite == "sixsigma") RV2_SIXSIGMA else RV2_STRATEGY)[[type]]
  if (is.null(kind) && suite == "strategy" && !is.null(shape)) kind <- switch(shape, quadrant = "quad", grid = "grid", table = "table", NULL)
  if (is.null(kind)) return(NULL)
  out <- tryCatch(switch(kind,
    wdm = rv2_wdm(df), stake = rv2_stakeholder(df), pugh = rv2_pugh(df), quad = rv2_quadrant(df, type),
    grid = rv2_grid(df, type), whys = rv2_whys(df), table = rv2_table(df, type, num_heat = type != "raci_matrix"), cols = rv2_columns(df, type)),
    error = function(e) { message("[render v2] ", type, ": ", conditionMessage(e), " - using the plain renderer"); NULL })
  if (is.null(out)) NULL else HTML(out)
}
