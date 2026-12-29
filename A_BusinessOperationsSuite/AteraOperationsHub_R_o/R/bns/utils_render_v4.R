# R/bns/utils_render_v4.R  (26 Dec 2026, R app 1.4.59)
# Owner, 26 Dec 2026: every diagram rated Q3 or below must look like the real, published diagram (Q4+).
# Strategic Analysis frameworks redrawn here (the Six Sigma ones are in utils_render_v4s.R):
#   bcg_matrix                    bubbles on relative market share (log, high on the left) x market growth, area = revenue
#   ge_mckinsey_matrix            3 x 3 attractiveness x strength grid, bubbles sized by market size, pie slice = share
#   tows_matrix                   Weihrich's TOWS: the S / W / O / T lists around the SO, WO, ST, WT strategy cells
#   lean_canvas                   Maurya's Lean Canvas layout (product side / market side, numbered in fill-in order)
#   frame_diagnose_choose_act     four stages as a loop, a key question each, outputs, learning fed back to Frame
#   technology_adoption_lifecycle Rogers' bell curve (2.5 / 13.5 / 34 / 34 / 16 %) with Moore's chasm and "we are here"
#   trend_to_commoditization      the value / price curve over time with its stage bands
#   economic_profit_mobility      McKinsey power curve of economic profit by quintile with the odds of moving up / down
#   kano_model                    Kano curves on centred axes, each feature placed on its own curve
#   strategy_diamond              Hambrick & Fredrickson: Arenas, Vehicles, Differentiators, Staging round Economic Logic
#   pyramid_principle             Minto's pyramid as a box hierarchy: SCQ introduction, governing thought, key line, support
# Claude gives content and raw numbers; every derived value (quadrant, zone, shares, curves, totals) is worked out here.
# Each renderer returns NULL when the rows are in an older format, so diagrams saved before 1.4.59 still draw with the
# earlier renderer.

RV4_STRATEGY <- c("bcg_matrix", "ge_mckinsey_matrix", "tows_matrix", "lean_canvas", "frame_diagnose_choose_act",
                  "technology_adoption_lifecycle", "trend_to_commoditization", "economic_profit_mobility", "kano_model",
                  "strategy_diamond", "pyramid_principle")
RV4_WIDTH_PCT <- c(bcg_matrix = 82, ge_mckinsey_matrix = 82, tows_matrix = 92, lean_canvas = 95, frame_diagnose_choose_act = 88,
                   technology_adoption_lifecycle = 85, trend_to_commoditization = 82, economic_profit_mobility = 85, kano_model = 78,
                   strategy_diamond = 80, pyramid_principle = 92)

rv4_n <- function(x) rv3_num(x)
rv4_t <- function(x) rv3_txt(x)
rv4_e <- function(x) rv2_e(x)
rv4_rows <- function(df, ct) rv3_rows(df, tolower(ct))
rv4_role <- function(d) tolower(gsub("[^a-z_]", "", gsub("[ -]+", "_", tolower(trimws(as.character(rv2_col(d, "layout_role")))))))
rv4_lbl <- function(d) tolower(gsub("[^a-z]", "", tolower(as.character(d$label_text))))
rv4_cell <- function(i) rv4_e(i)
rv4_list <- function(items, col = RV3_INK, size = 12.5) if (!length(items)) "" else paste0('<ul style="margin:4px 0 0 16px;padding:0;font-size:', size, 'px;color:', col, ';line-height:1.45;">',
  paste0('<li>', rv4_e(items), '</li>', collapse = ""), '</ul>')
rv4_svgtxt <- function(x, y, txt, size = 13, col = RV3_INK, weight = "400", anchor = "middle", extra = "") sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="%s" font-size="%s" font-weight="%s" fill="%s"%s>%s</text>', x, y, anchor, RV3_FONT, size, weight, col, extra, rv4_e(txt))
rv4_circle_path <- function(cx, cy, r, a0, a1) {   # a pie slice from angle a0 to a1 (radians, 0 = up, clockwise)
  if (a1 - a0 >= 2 * pi - 1e-6) return(sprintf('<circle cx="%.1f" cy="%.1f" r="%.1f"/>', cx, cy, r))
  x0 <- cx + r * sin(a0); y0 <- cy - r * cos(a0); x1 <- cx + r * sin(a1); y1 <- cy - r * cos(a1)
  sprintf('<path d="M%.1f,%.1f L%.1f,%.1f A%.1f,%.1f 0 %d 1 %.1f,%.1f Z"/>', cx, cy, x0, y0, r, r, as.integer(a1 - a0 > pi), x1, y1)
}
# Places point labels so they do not overlap one another (or the given boxes): tries 8 spots round each point.
# pts: data.frame x, y, r; labs: list of character vectors (lines). Returns list of (x, y, anchor) per point.
rv4_place <- function(px, py, labs, r = 12, lh = 13, cw = 6.6, avoid = list()) {
  boxes <- avoid; out <- vector("list", length(px))
  over <- function(b) any(vapply(boxes, function(o) !(b[3] < o[1] || b[1] > o[3] || b[4] < o[2] || b[2] > o[4]), TRUE))
  for (i in order(px)) { w <- max(nchar(labs[[i]]), 1) * cw; h <- length(labs[[i]]) * lh
    cand <- list(c(px[i] + r + 3, py[i] - r - h + lh - 2, "start"), c(px[i] + r + 3, py[i] + r + lh, "start"), c(px[i] - r - 3, py[i] - r - h + lh - 2, "end"),
                 c(px[i] - r - 3, py[i] + r + lh, "end"), c(px[i], py[i] - r - h + lh - 6, "middle"), c(px[i], py[i] + r + lh + 4, "middle"),
                 c(px[i] + r + 3, py[i] - 2 * r - h, "start"), c(px[i] + r + 3, py[i] + 2 * r + lh, "start"))
    pick <- NULL
    for (cd in cand) { x <- as.numeric(cd[1]); y <- as.numeric(cd[2]); a <- cd[3]
      x0 <- if (a == "start") x else if (a == "end") x - w else x - w / 2; b <- c(x0 - 2, y - lh + 2, x0 + w + 2, y + h - lh + 4)
      if (!over(b)) { pick <- list(x, y, a, b); break } }
    if (is.null(pick)) { cd <- cand[[1]]; x <- as.numeric(cd[1]); y <- as.numeric(cd[2]); pick <- list(x, y, "start", c(x, y - lh, x + w, y + h)) }
    boxes[[length(boxes) + 1]] <- pick[[4]]; out[[i]] <- pick[1:3] }
  out
}
rv4_kpis <- function(kp) paste0('<div style="display:flex;gap:10px;flex-wrap:wrap;margin-top:10px;">', paste(vapply(kp, function(k)
  sprintf('<div style="flex:1 1 160px;background:#fff;border:1px solid #D5E3E2;border-radius:10px;padding:9px 12px;"><div style="font-size:12px;color:%s;">%s</div><div style="font-size:21px;font-weight:800;color:%s;">%s</div><div style="font-size:11.5px;color:%s;">%s</div></div>',
          RV3_MUTED, rv4_e(k[1]), k[4] %||% RV3_INK, rv4_e(k[2]), RV3_MUTED, rv4_e(k[3] %||% "")), ""), collapse = ""), '</div>')

# =====================================================================================================================
# 1. BCG GROWTH-SHARE MATRIX
# =====================================================================================================================
RV4_BCG <- list(star = c("Stars", "#D4A017", "#FFF7DA"), question = c("Question Marks", "#8E44AD", "#F4ECF8"),
                cow = c("Cash Cows", "#27AE60", "#E9F7EF"), dog = c("Dogs", "#C0392B", "#FBEAEA"))
rv4_bcg <- function(df) {
  u <- rv3_ord(rv4_rows(df, c("business_unit", "unit", "product", "bubble")))
  if (nrow(u) < 2) return(NULL)
  rs <- vapply(seq_len(nrow(u)), function(i) rv4_n(u$value_axis[i]), 0)
  gr <- vapply(seq_len(nrow(u)), function(i) rv4_n(u$axis_max[i]), 0)
  rev <- vapply(seq_len(nrow(u)), function(i) rv4_n(u$value_numeric[i]), 0)
  ok <- !is.na(rs) & rs > 0 & !is.na(gr); if (sum(ok) < 2) return(NULL)
  u <- u[ok, , drop = FALSE]; rs <- rs[ok]; gr <- gr[ok]; rev <- rev[ok]; rev[is.na(rev) | rev <= 0] <- 1
  thr <- rv4_n(rv3_tf(df, "axis_min")); if (is.na(thr)) thr <- 10
  cur <- rv3_tf(df, "unit_label")
  quad <- ifelse(gr >= thr, ifelse(rs >= 1, "star", "question"), ifelse(rs >= 1, "cow", "dog"))
  W <- 1100; H <- 660; L <- 110; R <- W - 40; Tp <- 40; B <- H - 80
  lx <- log10(pmin(pmax(rs, 0.05), 20)); xmax <- max(1, ceiling(max(lx) * 2) / 2); xmin <- min(-1, floor(min(lx) * 2) / 2)
  X <- function(v) L + (xmax - log10(v)) / (xmax - xmin) * (R - L)   # high share on the LEFT (BCG convention)
  ymin <- min(-5, floor(min(gr) / 5) * 5); ymax <- max(thr * 2, ceiling(max(gr) / 5) * 5 + 5)
  Y <- function(v) B - (v - ymin) / (ymax - ymin) * (B - Tp)
  x1 <- X(1); y1 <- Y(thr)
  q <- function(k, xa, ya, xb, yb, tx, ty, anc) paste0(sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>', xa, ya, xb - xa, yb - ya, RV4_BCG[[k]][3]),
    rv4_svgtxt(tx, ty, RV4_BCG[[k]][1], 22, RV4_BCG[[k]][2], "800", anc, ' opacity="0.9"'))
  bg <- paste0(q("star", L, Tp, x1, y1, L + 14, Tp + 30, "start"), q("question", x1, Tp, R, y1, R - 14, Tp + 30, "end"),
               q("cow", L, y1, x1, B, L + 14, B - 14, "start"), q("dog", x1, y1, R, B, R - 14, B - 14, "end"))
  # axes, ticks
  ticks <- c(0.1, 0.2, 0.5, 1, 2, 5, 10); ticks <- ticks[log10(ticks) >= xmin - 1e-9 & log10(ticks) <= xmax + 1e-9]
  ax <- paste0(sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2"/>', L, B, R, B, RV3_INK),
               sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2"/>', L, Tp, L, B, RV3_INK),
               sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2" stroke-dasharray="7 5"/>', x1, Tp, x1, B, RV3_MUTED),
               sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2" stroke-dasharray="7 5"/>', L, y1, R, y1, RV3_MUTED),
               paste(vapply(ticks, function(t) paste0(sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s"/>', X(t), B, X(t), B + 6, RV3_INK),
                 rv4_svgtxt(X(t), B + 22, paste0(format(t, drop0trailing = TRUE), "x"), 12.5, RV3_MUTED)), ""), collapse = ""),
               paste(vapply(pretty(c(ymin, ymax), 6), function(t) if (t < ymin || t > ymax) "" else paste0(sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s"/>', L - 6, Y(t), L, Y(t), RV3_INK),
                 rv4_svgtxt(L - 10, Y(t) + 4, paste0(t, "%"), 12.5, RV3_MUTED, "400", "end")), ""), collapse = ""),
               rv4_svgtxt((L + R) / 2, H - 22, "Relative market share (own share / largest competitor's share; log scale, high on the left)", 14, RV3_INK, "700"),
               sprintf('<text transform="translate(%.1f,%.1f) rotate(-90)" text-anchor="middle" font-family="%s" font-size="14" font-weight="700" fill="%s">Market growth rate (%% a year)</text>', 30, (Tp + B) / 2, RV3_FONT, RV3_INK),
               rv4_svgtxt(R - 4, y1 - 8, sprintf("threshold %s%%", format(thr, drop0trailing = TRUE)), 11.5, RV3_MUTED, "400", "end"),
               rv4_svgtxt(x1 + 6, Tp + 14, "share = 1.0x", 11.5, RV3_MUTED, "400", "start"))
  rmax <- max(rev); rr <- 14 + 46 * sqrt(rev / rmax)
  ordr <- order(-rev)
  bub <- character(0)
  for (k in seq_along(ordr)) { i <- ordr[k]; col <- RV4_BCG[[quad[i]]][2]; cx <- X(rs[i]); cy <- Y(gr[i])
    lab <- rv3_wrap(rv4_t(u$label_text[i]), 18, 2); inside <- max(nchar(lab)) * 7 < 2 * rr[i] - 8
    money <- if (nzchar(cur)) paste(cur, rv3_fmt(rev[i], if (rev[i] < 10) 1 else 0)) else rv3_fmt(rev[i])
    bub <- c(bub, sprintf('<g data-anim-step="%d"><circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" fill-opacity="0.78" stroke="#fff" stroke-width="2"/>', k, cx, cy, rr[i], col),
      if (inside) rv3_tspans(lab, cx, cy - (length(lab) - 1) * 7 + 4, 14, 12.5, "#fff", "700") else rv3_tspans(lab, cx, cy - rr[i] - 8 - (length(lab) - 1) * 14, 14, 12.5, RV3_INK, "700"),
      rv4_svgtxt(cx, cy + rr[i] + 15, money, 11.5, RV3_INK, "600"), '</g>') }
  caps <- vapply(ordr, function(i) sprintf("%s: %s (share %sx, growth %s%%)", rv4_t(u$label_text[i]), RV4_BCG[[quad[i]]][1], format(round(rs[i], 2)), format(round(gr[i], 1))), "")
  svg <- rv3_svg(W, H, paste0(bg, ax, paste(bub, collapse = "")), rv3_anim_caps(caps))
  tot <- sum(rev); sh <- tapply(rev, factor(quad, levels = names(RV4_BCG)), sum); sh[is.na(sh)] <- 0
  bar <- paste0('<div style="display:flex;height:22px;border-radius:6px;overflow:hidden;margin-top:12px;">', paste(vapply(names(RV4_BCG), function(k) if (sh[[k]] <= 0) "" else
    sprintf('<div title="%s" style="width:%.2f%%;background:%s;color:#fff;font-size:11.5px;font-weight:700;text-align:center;line-height:22px;overflow:hidden;white-space:nowrap;">%s %s</div>', RV4_BCG[[k]][1], 100 * sh[[k]] / tot, RV4_BCG[[k]][2], RV4_BCG[[k]][1], rv3_pct(sh[[k]] / tot, 0)), ""), collapse = ""), '</div>',
    '<div style="font-size:12px;color:', RV3_MUTED, ';margin-top:4px;">Share of portfolio revenue by quadrant (computed by the app). A balanced portfolio uses Cash Cow cash to fund Question Marks into Stars.</div>')
  rows <- lapply(ordr, function(i) c(paste0('<b>', rv4_e(rv4_t(u$label_text[i])), '</b>'), paste(rv4_e(cur), rv3_fmt(rev[i], 1)), paste0(format(round(rs[i], 2)), "x"),
    paste0(format(round(gr[i], 1)), "%"), rv3_chip(RV4_BCG[[quad[i]]][1], RV4_BCG[[quad[i]]][2]), rv3_pct(rev[i] / tot), rv4_e(rv4_t(u$sub_text[i]))))
  paste0(svg, bar, rv3_table(c("Business unit", "Revenue", "Relative share", "Market growth", "Quadrant (computed)", "Of portfolio", "Recommended move"), rows,
                             c("17%", "10%", "10%", "10%", "13%", "9%", "31%")))
}

# =====================================================================================================================
# 2. GE-McKINSEY NINE-BOX MATRIX
# =====================================================================================================================
rv4_ge <- function(df) {
  u <- rv3_ord(rv4_rows(df, c("business_unit", "unit", "product", "bubble")))
  if (nrow(u) < 2) return(NULL)
  st <- vapply(seq_len(nrow(u)), function(i) rv4_n(u$value_axis[i]), 0)
  at <- vapply(seq_len(nrow(u)), function(i) rv4_n(u$axis_max[i]), 0)
  ok <- !is.na(st) & !is.na(at); if (sum(ok) < 2) return(NULL)
  u <- u[ok, , drop = FALSE]; st <- pmin(10, pmax(1, st[ok])); at <- pmin(10, pmax(1, at[ok]))
  sz <- vapply(seq_len(nrow(u)), function(i) rv4_n(u$value_numeric[i]), 0); sz[is.na(sz) | sz <= 0] <- 1
  shr <- vapply(seq_len(nrow(u)), function(i) rv4_n(u$probability[i]), 0); shr <- ifelse(!is.na(shr) & shr > 1, shr / 100, shr)
  cur <- rv3_tf(df, "unit_label")
  band <- function(v) ifelse(v >= 6.67, 3L, ifelse(v >= 3.34, 2L, 1L))   # 3 = high
  zone <- function(a, s) { sc <- a + s; ifelse(sc >= 5, "grow", ifelse(sc == 4, "select", "harvest")) }
  zb <- zone(band(at), band(st))
  ZC <- list(grow = c("Invest / grow", "#1E8449", "#D5F0DE"), select = c("Selectivity / earnings", "#D4AC0D", "#FCF3CF"), harvest = c("Harvest / divest", "#C0392B", "#FADBD8"))
  W <- 1000; H <- 720; L <- 120; R <- W - 40; Tp <- 40; B <- H - 90; cw <- (R - L) / 3; ch <- (B - Tp) / 3
  X <- function(s) L + (10 - s) / 9 * (R - L); Y <- function(a) Tp + (10 - a) / 9 * (B - Tp)   # strength high on the LEFT, attractiveness high at the TOP
  cells <- character(0)
  for (ra in 3:1) for (cs in 3:1) { z <- zone(ra, cs); x <- L + (3 - cs) * cw; y <- Tp + (3 - ra) * ch
    cells <- c(cells, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" stroke="#fff" stroke-width="3"/>', x, y, cw, ch, ZC[[z]][3]),
      rv4_svgtxt(x + cw / 2, y + ch - 12, ZC[[z]][1], 12, ZC[[z]][2], "700", "middle", ' opacity="0.85"')) }
  axl <- paste0(vapply(1:3, function(k) paste0(rv4_svgtxt(L + (k - .5) * cw, B + 24, c("High", "Medium", "Low")[k], 13, RV3_INK, "700"),
                       rv4_svgtxt(L - 12, Tp + (k - .5) * ch + 4, c("High", "Medium", "Low")[k], 13, RV3_INK, "700", "end")), ""), collapse = "")
  axl <- paste0(axl, rv4_svgtxt((L + R) / 2, H - 30, "Business unit strength (competitive position, 1-10)", 14, RV3_INK, "700"),
    sprintf('<text transform="translate(%.1f,%.1f) rotate(-90)" text-anchor="middle" font-family="%s" font-size="14" font-weight="700" fill="%s">Industry attractiveness (1-10)</text>', 28, (Tp + B) / 2, RV3_FONT, RV3_INK))
  mx <- max(sz); rr <- 16 + 40 * sqrt(sz / mx); ordr <- order(-sz); bub <- character(0)
  for (k in seq_along(ordr)) { i <- ordr[k]; cx <- X(st[i]); cy <- Y(at[i]); col <- ZC[[zb[i]]][2]
    pie <- if (!is.na(shr[i]) && shr[i] > 0) paste0('<g fill="#002C3C" fill-opacity="0.55">', rv4_circle_path(cx, cy, rr[i], 0, 2 * pi * min(1, shr[i])), '</g>') else ""
    lab <- rv3_wrap(rv4_t(u$label_text[i]), 20, 2)
    bub <- c(bub, sprintf('<g data-anim-step="%d"><circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" fill-opacity="0.85" stroke="#fff" stroke-width="2"/>', k, cx, cy, rr[i], col), pie,
      rv3_tspans(lab, cx, cy + rr[i] + 15, 14, 12.5, RV3_INK, "700"), '</g>') }
  caps <- vapply(ordr, function(i) sprintf("%s: attractiveness %s, strength %s - %s", rv4_t(u$label_text[i]), format(at[i]), format(st[i]), ZC[[zb[i]]][1]), "")
  svg <- rv3_svg(W, H, paste0(paste(cells, collapse = ""), axl, paste(bub, collapse = "")), rv3_anim_caps(caps))
  leg <- paste0('<div style="font-size:12px;color:', RV3_MUTED, ';margin-top:6px;">Bubble area = market size; dark slice = the unit\'s market share. Zones are worked out by the app from the two scores (high + high = invest / grow ... low + low = harvest / divest).</div>')
  rows <- lapply(ordr, function(i) c(paste0('<b>', rv4_e(rv4_t(u$label_text[i])), '</b>'), format(at[i]), format(st[i]), paste(rv4_e(cur), rv3_fmt(sz[i], 1)),
    if (is.na(shr[i])) "-" else rv3_pct(shr[i], 0), rv3_chip(ZC[[zb[i]]][1], ZC[[zb[i]]][2]), rv4_e(rv4_t(u$sub_text[i]))))
  paste0(svg, leg, rv3_table(c("Business unit", "Attractiveness", "Strength", "Market size", "Share", "Zone (computed)", "Strategy"), rows, c("17%", "10%", "9%", "11%", "8%", "15%", "30%")))
}

# =====================================================================================================================
# 3. TOWS MATRIX (Weihrich 1982)
# =====================================================================================================================
rv4_tows <- function(df) {
  f <- rv4_rows(df, c("factor")); s <- rv4_rows(df, c("strategy"))
  if (nrow(f) < 4 || nrow(s) < 2) return(NULL)
  fr <- rv4_role(f); sr <- toupper(gsub("[^A-Za-z]", "", as.character(s$layout_role)))
  code <- function(d, i, p) { v <- rv4_t(rv2_col(d, "node_id")[i]); if (nzchar(v)) toupper(v) else paste0(p, i) }
  lists <- list(); for (k in c("strength", "weakness", "opportunity", "threat")) { d <- f[fr %in% c(k, paste0(k, "s"), sub("y$", "ies", k)), , drop = FALSE]; d <- rv3_ord(d)
    lists[[k]] <- if (nrow(d)) data.frame(code = vapply(seq_len(nrow(d)), function(i) code(d, i, toupper(substr(k, 1, 1))), ""), txt = vapply(seq_len(nrow(d)), function(i) rv4_t(d$label_text[i]), ""), stringsAsFactors = FALSE) else data.frame(code = character(0), txt = character(0)) }
  if (sum(vapply(lists, nrow, 0L) > 0) < 4) return(NULL)
  used <- unique(unlist(regmatches(toupper(as.character(rv2_col(s, "parent_id"))), gregexpr("[SWOT][0-9]+", toupper(as.character(rv2_col(s, "parent_id")))))))
  C <- c(S = "#1E8449", W = "#C0392B", O = "#2E86C1", T = "#D35400")
  fl <- function(k, col) { d <- lists[[k]]; paste0('<ol style="list-style:none;margin:6px 0 0;padding:0;font-size:12.5px;line-height:1.45;">', paste0('<li style="margin:0 0 4px;">',
    vapply(d$code, function(c) rv3_chip(c, col), ""), ' ', rv4_e(d$txt), if (FALSE) "" else "", '</li>', collapse = ""), '</ol>') }
  cell <- function(q, title, hint, bg, col) { d <- s[sr == q, , drop = FALSE]; d <- rv3_ord(d)
    body <- if (!nrow(d)) '<div style="color:#95A5A6;font-size:12px;">(no strategy given)</div>' else paste0(vapply(seq_len(nrow(d)), function(i) {
      refs <- unique(unlist(regmatches(toupper(rv4_t(rv2_col(d, "parent_id")[i])), gregexpr("[SWOT][0-9]+", toupper(rv4_t(rv2_col(d, "parent_id")[i]))))))
      paste0('<div style="background:#fff;border:1px solid ', rv2_tint(col, .45), ';border-radius:8px;padding:7px 9px;margin:6px 0 0;"><div style="font-weight:700;font-size:13px;color:', RV3_INK, ';">', rv4_e(rv4_t(d$label_text[i])), '</div>',
        if (length(refs)) paste0('<div style="margin-top:3px;">', paste(vapply(refs, function(r) rv3_chip(r, C[[substr(r, 1, 1)]]), ""), collapse = ""), '</div>') else "",
        if (nzchar(rv4_t(d$sub_text[i]))) paste0('<div style="font-size:12px;color:', RV3_MUTED, ';margin-top:3px;">', rv4_e(rv4_t(d$sub_text[i])), '</div>') else "", '</div>') }, ""), collapse = "")
    sprintf('<td data-anim-step="%d" style="vertical-align:top;background:%s;padding:10px;border:3px solid #fff;"><div style="font-weight:800;color:%s;font-size:14px;">%s</div><div style="font-size:11.5px;color:%s;">%s</div>%s</td>',
            match(q, c("SO", "WO", "ST", "WT")) + 1L, bg, col, title, RV3_MUTED, hint, body) }
  hd <- function(k, title, col) sprintf('<td style="vertical-align:top;background:%s;padding:10px;border:3px solid #fff;"><div style="font-weight:800;color:#fff;font-size:14px;background:%s;margin:-10px -10px 4px;padding:7px 10px;">%s</div>%s</td>', rv2_tint(col, .10), col, title, fl(k, col))
  tbl <- paste0('<table data-no-colwidth="1" data-anim-step="1" style="width:100%;border-collapse:collapse;table-layout:fixed;"><colgroup><col style="width:22%"><col style="width:39%"><col style="width:39%"></colgroup><tbody>',
    '<tr><td style="background:', RV3_INK, ';color:#fff;padding:10px;border:3px solid #fff;vertical-align:middle;text-align:center;"><div style="font-weight:800;font-size:18px;">TOWS</div><div style="font-size:11.5px;opacity:.85;">internal factors \u2192<br>external factors \u2193</div></td>',
    hd("strength", "Strengths (S)", C[["S"]]), hd("weakness", "Weaknesses (W)", C[["W"]]), '</tr>',
    '<tr>', hd("opportunity", "Opportunities (O)", C[["O"]]), cell("SO", "SO strategies (maxi-maxi)", "Use strengths to take the opportunities", "#E9F7EF", "#1E8449"),
    cell("WO", "WO strategies (mini-maxi)", "Overcome weaknesses by taking the opportunities", "#EBF5FB", "#2E86C1"), '</tr>',
    '<tr>', hd("threat", "Threats (T)", C[["T"]]), cell("ST", "ST strategies (maxi-mini)", "Use strengths to avoid the threats", "#FEF5E7", "#D35400"),
    cell("WT", "WT strategies (mini-mini)", "Reduce weaknesses and avoid the threats (defensive)", "#FDEDEC", "#C0392B"), '</tr></tbody></table>')
  allc <- unlist(lapply(lists, function(d) d$code)); unused <- setdiff(allc, used)
  note <- rv3_note(sprintf('Computed by the app: %d strategies built from %d of %d factors.%s', nrow(s), length(intersect(allc, used)), length(allc),
    if (length(unused)) paste0(' Factors no strategy uses yet: <b>', rv4_e(paste(unused, collapse = ", ")), '</b>.') else ' Every factor is used by at least one strategy.'))
  caps <- c("The four factor lists", "SO: strengths that take opportunities", "WO: opportunities that fix weaknesses", "ST: strengths against threats", "WT: the defensive moves")
  paste0('<div data-anim-caps="', htmltools::htmlEscape(as.character(jsonlite::toJSON(caps)), attribute = TRUE), '">', tbl, '</div>', note)
}

# =====================================================================================================================
# 4. LEAN CANVAS (Ash Maurya)
# =====================================================================================================================
RV4_LEAN <- list(   # key, title, fill-in number, side, the question it answers, matching words in older labels
  problem = c("Problem", 1, "product", "Top 1-3 problems", "problem"), alternatives = c("Existing alternatives", NA, "product", "How these problems are solved today", "existing|alternative"),
  solution = c("Solution", 4, "product", "Top 3 features", "solution"), key_metrics = c("Key metrics", 8, "product", "Key activities you measure", "metric"),
  uvp = c("Unique value proposition", 3, "both", "Single, clear, compelling message", "unique|value"), concept = c("High-level concept", NA, "both", "Your X for Y analogy", "highlevel|concept"),
  unfair = c("Unfair advantage", 9, "market", "Can't be easily copied or bought", "unfair"), channels = c("Channels", 5, "market", "Path to customers", "channel"),
  segments = c("Customer segments", 2, "market", "Target customers", "segment|customer"), early = c("Early adopters", NA, "market", "Characteristics of your ideal customers", "early"),
  cost = c("Cost structure", 7, "product", "Customer acquisition, distribution, hosting, people ...", "cost"), revenue = c("Revenue streams", 6, "market", "Revenue model, lifetime value, gross margin", "revenue"))
rv4_lean <- function(df) {
  b <- rv2_body(df); if (nrow(b) < 5) return(NULL)
  role <- rv4_role(b); lab <- rv4_lbl(b)
  pick <- function(k) { r <- b[role %in% c(k, switch(k, uvp = "unique_value_proposition", concept = "high_level_concept", alternatives = "existing_alternatives", early = "early_adopters", segments = "customer_segments", cost = "cost_structure", revenue = "revenue_streams", unfair = "unfair_advantage", "")), , drop = FALSE]
    if (!nrow(r)) { m <- grepl(RV4_LEAN[[k]][5], lab) & !grepl(if (k == "segments") "early" else "^$", lab); if (k == "problem") m <- grepl("^problem", lab); r <- b[m, , drop = FALSE] }
    if (!nrow(r)) return(character(0))
    it <- unlist(lapply(seq_len(nrow(r)), function(i) c(rv3_items(r$items_packed[i]), if (nzchar(rv4_t(r$sub_text[i])) && !length(rv3_items(r$items_packed[i]))) rv4_t(r$sub_text[i]))))
    it }
  got <- lapply(names(RV4_LEAN), pick); names(got) <- names(RV4_LEAN)
  if (sum(vapply(got[c("problem", "solution", "uvp", "segments", "channels", "revenue", "cost", "key_metrics", "unfair")], length, 0L) > 0) < 6) return(NULL)
  box <- function(k, sub = NULL, area, step) { d <- RV4_LEAN[[k]]; col <- switch(d[3], product = "#008A82", market = "#2E86C1", "#8E44AD")
    num <- if (!is.na(d[2])) sprintf('<span style="float:right;width:22px;height:22px;border-radius:11px;background:%s;color:#fff;font-size:12px;font-weight:800;text-align:center;line-height:22px;">%s</span>', col, d[2]) else ""
    sb <- if (!is.null(sub) && length(got[[sub]])) paste0('<div style="border-top:1px dashed #B7C9C8;margin-top:8px;padding-top:6px;"><div style="font-size:12px;font-weight:800;color:', RV3_INK, ';">', RV4_LEAN[[sub]][1], '</div>', rv4_list(got[[sub]], RV3_MUTED, 12), '</div>') else ""
    sprintf('<div data-anim-step="%d" style="grid-area:%s;background:#fff;border:2px solid %s;border-radius:8px;padding:9px 10px;min-height:120px;"><div style="font-weight:800;font-size:14px;color:%s;">%s%s</div><div style="font-size:11px;color:%s;font-style:italic;">%s</div>%s%s</div>',
            step, area, rv2_tint(col, .55), col, num, d[1], RV3_MUTED, d[4], rv4_list(got[[k]]), sb) }
  grid <- paste0('<div style="display:grid;grid-template-columns:repeat(10,1fr);grid-template-rows:auto auto auto;gap:6px;grid-template-areas:',
    "'p p s s u u f f c c' 'p p m m u u h h c c' 'k k k k k r r r r r';", '">',
    box("problem", "alternatives", "p", 1), box("segments", "early", "c", 2), box("uvp", "concept", "u", 3), box("solution", NULL, "s", 4), box("channels", NULL, "h", 5),
    box("revenue", NULL, "r", 6), box("cost", NULL, "k", 7), box("key_metrics", NULL, "m", 8), box("unfair", NULL, "f", 9), '</div>',
    '<div style="display:flex;justify-content:space-between;font-size:12px;font-weight:800;margin-top:6px;"><span style="color:#008A82;">\u2190 PRODUCT</span><span style="color:', RV3_MUTED, ';font-weight:400;">numbers = the order in which the canvas is filled in (Maurya)</span><span style="color:#2E86C1;">MARKET \u2192</span></div>')
  caps <- c("1 Problem", "2 Customer segments", "3 Unique value proposition", "4 Solution", "5 Channels", "6 Revenue streams", "7 Cost structure", "8 Key metrics", "9 Unfair advantage")
  paste0('<div data-anim-caps="', htmltools::htmlEscape(as.character(jsonlite::toJSON(caps)), attribute = TRUE), '">', grid, '</div>')
}

# =====================================================================================================================
# 5. FRAME - DIAGNOSE - CHOOSE - ACT (a loop)
# =====================================================================================================================
rv4_fdca <- function(df) {
  st <- rv3_ord(rv4_rows(df, c("stage", "shape_rectangle", "step", "node")))
  if (nrow(st) < 3) return(NULL); st <- st[seq_len(min(6, nrow(st))), , drop = FALSE]; n <- nrow(st)
  lp <- rv4_rows(df, c("loop", "feedback", "learning"))
  Q <- c(frame = "What decision, goal and limits?", diagnose = "What is really going on, and why?", choose = "Which option, by which criteria?", act = "Who does what, by when - and what do we watch?")
  W <- 1180; bw <- (W - 60 - (n - 1) * 34) / n; bh <- 112; y <- 44; H <- 380; col <- colorRampPalette(c("#2E86C1", "#008A82", "#27AE60", "#E67E22"))(n)
  parts <- c('<defs>', rv3_arrow_defs("fdA", RV3_INK), rv3_arrow_defs("fdB", "#8E44AD"), '</defs>')
  for (i in seq_len(n)) { x <- 30 + (i - 1) * (bw + 34); key <- rv4_lbl(st[i, , drop = FALSE])
    q <- rv4_t(st$sub_text[i]); qq <- if (key %in% names(Q)) Q[[key]] else ""
    it <- rv3_items(st$items_packed[i]); itl <- unlist(lapply(it[seq_len(min(4, length(it)))], function(t) rv3_wrap(paste("\u2022", t), 30, 2)))
    parts <- c(parts, sprintf('<g data-anim-step="%d">', i),
      if (nzchar(qq)) rv4_svgtxt(x + bw / 2, y - 18, qq, 12, RV3_MUTED, "400", "middle", ' font-style="italic"') else "",
      sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="14" fill="%s"/>', x, y, bw, bh, col[i]),
      sprintf('<circle cx="%.1f" cy="%.1f" r="15" fill="#fff"/>', x + 22, y + 22), rv4_svgtxt(x + 22, y + 27, i, 14, col[i], "800"),
      rv4_svgtxt(x + bw / 2 + 10, y + 30, rv4_t(st$label_text[i]), 20, "#fff", "800"),
      rv3_tspans(rv3_wrap(q, 34, 4), x + bw / 2, y + 52, 14, 11.5, "#F2FBFA"),
      if (length(itl)) rv3_tspans(itl, x + 6, y + bh + 26, 15, 12, RV3_INK, "400", "start") else "",
      if (i < n) sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="3" marker-end="url(#fdA)"/>', x + bw + 3, y + bh / 2, x + bw + 30, y + bh / 2, RV3_INK) else "", '</g>') }
  # the learning loop: from the last stage back to the first, under the boxes
  xa <- 30 + (n - 1) * (bw + 34) + bw / 2; xb <- 30 + bw / 2; yl <- H - 40
  ltxt <- if (nrow(lp)) rv4_t(lp$label_text[1]) else "Results and lessons feed the next frame"
  parts <- c(parts, sprintf('<g data-anim-step="%d"><path d="M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f" fill="none" stroke="#8E44AD" stroke-width="3" stroke-dasharray="9 6" marker-end="url(#fdB)"/>', n + 1, xa, y + bh + 92, xa, yl, xb, yl, xb, y + bh + 92),
    rv4_svgtxt((xa + xb) / 2, yl - 10, paste("Learn and loop back:", ltxt), 13, "#8E44AD", "700"), '</g>')
  caps <- c(vapply(seq_len(n), function(i) paste0(rv4_t(st$label_text[i]), ": ", rv4_t(st$sub_text[i])), ""), "The results feed the next round of framing")
  rv3_svg(W, H, paste(parts, collapse = ""), rv3_anim_caps(caps))
}

# =====================================================================================================================
# 6. TECHNOLOGY ADOPTION LIFECYCLE (Rogers 1962, Moore's chasm 1991)
# =====================================================================================================================
RV4_TAL <- list(c("Innovators", 2.5, "#8E44AD", -3.2, -2), c("Early Adopters", 13.5, "#2E86C1", -2, -1), c("Early Majority", 34, "#008A82", -1, 0),
                c("Late Majority", 34, "#27AE60", 0, 1), c("Laggards", 16, "#95A5A6", 1, 3.2))
rv4_tal <- function(df) {
  g <- rv3_ord(rv4_rows(df, c("adopter_group", "segment", "data_point", "group")))
  g <- g[!tolower(as.character(rv2_col(g, "layout_role"))) %in% c("axis"), , drop = FALSE]
  if (nrow(g) < 3) return(NULL)
  lab <- rv4_lbl(g); key <- c("innovators", "earlyadopters", "earlymajority", "latemajority", "laggards")
  idx <- vapply(key, function(k) { m <- which(grepl(k, lab)); if (length(m)) m[1] else NA_integer_ }, 0L)
  if (sum(!is.na(idx)) < 3) return(NULL)
  today <- rv4_n(rv3_tf(df, "value_axis")); prod <- rv3_tf(df, "sub_text"); chasm <- !grepl("^(no|false|off)", tolower(rv3_tf(df, "color_hint")))
  W <- 1120; H <- 470; L <- 60; R <- W - 40; B <- 360; Tp <- 60
  X <- function(z) L + (z + 3.2) / 6.4 * (R - L); Y <- function(d) B - d / dnorm(0) * (B - Tp)
  gap <- if (chasm) 0.09 else 0
  parts <- character(0); zz <- seq(-3.2, 3.2, length.out = 400)
  for (k in 1:5) { a <- as.numeric(RV4_TAL[[k]][4]); b <- as.numeric(RV4_TAL[[k]][5])
    a2 <- a + if (k == 3) gap else 0; b2 <- b - if (k == 2) gap else 0
    z <- zz[zz >= a2 & zz <= b2]; if (!length(z)) next
    pts <- paste(sprintf("%.1f,%.1f", X(z), Y(dnorm(z))), collapse = " ")
    parts <- c(parts, sprintf('<g data-anim-step="%d"><polygon points="%.1f,%.1f %s %.1f,%.1f" fill="%s" fill-opacity="0.85" stroke="#fff" stroke-width="2"/>', k, X(min(z)), B, pts, X(max(z)), B, RV4_TAL[[k]][3]),
      rv4_svgtxt(X((max(a, -3.2) + min(b, 3.2)) / 2), B + 26, RV4_TAL[[k]][1], 14, RV4_TAL[[k]][3], "800"),
      rv4_svgtxt(X((max(a, -3.2) + min(b, 3.2)) / 2), if (k %in% c(1, 5)) Y(dnorm((a + b) / 2)) - 12 else Y(dnorm((a + b) / 2)) + 40, paste0(RV4_TAL[[k]][2], "%"), if (k %in% c(1, 5)) 14 else 22, if (k %in% c(1, 5)) RV3_INK else "#fff", "800"), '</g>') }
  if (chasm) { xc <- X(-1); parts <- c(parts, sprintf('<g data-anim-step="6"><path d="M%.1f,%.1f l-10,40 l14,30 l-12,36 l10,38 l-6,%.1f" fill="none" stroke="#C0392B" stroke-width="3"/>', xc, Tp + 30, B - Tp - 174),
    rv4_svgtxt(xc - 18, Tp + 96, "THE CHASM", 15, "#C0392B", "800", "end"), rv4_svgtxt(xc - 18, Tp + 113, "visionaries \u2192 pragmatists (Moore)", 11.5, "#C0392B", "400", "end"), '</g>') }
  if (!is.na(today) && today > 0 && today < 100) { z <- qnorm(today / 100); xt <- X(max(-3.1, min(3.1, z)))
    parts <- c(parts, sprintf('<g data-anim-step="7"><line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="3" stroke-dasharray="6 4"/>', xt, Tp - 10, xt, B, RV3_INK),
      sprintf('<rect x="%.1f" y="%.1f" width="168" height="26" rx="13" fill="%s"/>', xt - 84, Tp - 44, RV3_INK), rv4_svgtxt(xt, Tp - 26, sprintf("We are here: %s%% adopted", format(today)), 13, "#fff", "700"), '</g>') }
  parts <- c(parts, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2"/>', L, B, R, B, RV3_INK),
             rv4_svgtxt((L + R) / 2, H - 22, paste0("Time / adoption sequence", if (nzchar(prod)) paste0(" - ", prod) else ""), 13, RV3_MUTED))
  caps <- c(vapply(RV4_TAL, function(t) sprintf("%s: %s%% of the market", t[1], t[2]), ""), if (chasm) "The chasm between early adopters and the early majority", if (!is.na(today)) sprintf("Adoption today: %s%%", format(today)))
  svg <- rv3_svg(W, H, paste(parts, collapse = ""), rv3_anim_caps(caps))
  cum <- c(2.5, 16, 50, 84, 100)
  rows <- lapply(1:5, function(k) { i <- idx[[k]]; v <- if (is.na(i)) NA else rv4_n(g$value_numeric[i])
    c(rv3_chip(RV4_TAL[[k]][1], RV4_TAL[[k]][3]), paste0(RV4_TAL[[k]][2], "%"), paste0(cum[k], "%"), if (is.na(v)) "-" else paste0(format(v), rv4_e(if (nzchar(rv4_t(rv2_col(g, "unit_label")[i %||% 1]))) paste0(" ", rv4_t(g$unit_label[i])) else "")),
      if (is.na(i)) "" else rv4_e(rv4_t(g$sub_text[i])), if (is.na(i)) "" else rv4_e(paste(rv3_items(g$items_packed[i]), collapse = "; "))) })
  paste0(svg, rv3_table(c("Adopter group", "Share of market (Rogers)", "Cumulative", "Your data", "Who they are here", "Examples"), rows, c("15%", "11%", "10%", "11%", "28%", "25%")))
}

# =====================================================================================================================
# 7. TREND TO COMMODITIZATION
# =====================================================================================================================
rv4_trend <- function(df) {
  p <- rv3_ord(rv4_rows(df, c("data_point", "point"))); s <- rv3_ord(rv4_rows(df, c("stage", "phase")))
  if (nrow(p) < 3) return(NULL)
  x <- vapply(seq_len(nrow(p)), function(i) { v <- rv4_n(p$value_axis[i]); if (is.na(v)) rv4_n(p$label_text[i]) else v }, 0)
  y <- vapply(seq_len(nrow(p)), function(i) rv4_n(p$value_numeric[i]), 0)
  ok <- !is.na(x) & !is.na(y); if (sum(ok) < 3) return(NULL)
  o <- order(x[ok]); x <- x[ok][o]; y <- y[ok][o]; lab <- vapply(which(ok)[o], function(i) rv4_t(p$sub_text[i]), "")
  metric <- rv3_tf(df, "metric_name"); if (!nzchar(metric)) { ax <- rv4_rows(df, "axis"); if (nrow(ax)) metric <- rv4_t(ax$metric_name[nrow(ax)]) }
  unit <- rv4_t(p$unit_label[1])
  W <- 1120; H <- 520; L <- 90; R <- W - 40; Tp <- 70; B <- H - 70
  xr <- range(x); if (diff(xr) == 0) xr <- xr + c(-1, 1); yr <- c(0, max(y) * 1.12)
  X <- function(v) L + (v - xr[1]) / diff(xr) * (R - L); Y <- function(v) B - (v - yr[1]) / diff(yr) * (B - Tp)
  bands <- character(0); SC <- c("#2E86C1", "#008A82", "#D4AC0D", "#C0392B", "#7F8C8D")
  if (nrow(s)) for (k in seq_len(nrow(s))) { a <- rv4_n(s$axis_min[k]); b <- rv4_n(s$axis_max[k]); if (is.na(a) || is.na(b)) next
    a <- max(xr[1], a); b <- min(xr[2], b); if (b <= a) next
    bands <- c(bands, sprintf('<g data-anim-step="%d"><rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" fill-opacity="0.10"/>', k, X(a), Tp - 40, X(b) - X(a), B - Tp + 40, SC[(k - 1) %% 5 + 1]),
      rv3_tspans(rv3_wrap(rv4_t(s$label_text[k]), 20, 2), (X(a) + X(b)) / 2, Tp - 22, 15, 13, SC[(k - 1) %% 5 + 1], "800"), '</g>') }
  # smooth curve (monotone cubic through the points) and the area under it
  sp <- tryCatch(stats::splinefun(x, y, method = "monoH.FC"), error = function(e) stats::approxfun(x, y))
  xs <- seq(xr[1], xr[2], length.out = 200); ys <- pmax(0, sp(xs))
  path <- paste(sprintf("%.1f,%.1f", X(xs), Y(ys)), collapse = " ")
  curve <- sprintf('<g data-anim-step="%d"><polygon points="%.1f,%.1f %s %.1f,%.1f" fill="#008A82" fill-opacity="0.14"/><polyline points="%s" fill="none" stroke="#008A82" stroke-width="4"/>%s</g>', length(bands) + 1, X(xr[1]), B, path, X(xr[2]), B, path,
    paste(vapply(seq_along(x), function(i) paste0(sprintf('<circle cx="%.1f" cy="%.1f" r="5" fill="#fff" stroke="#008A82" stroke-width="3"/>', X(x[i]), Y(y[i])),
      rv4_svgtxt(X(x[i]), Y(y[i]) - 12, rv3_fmt(y[i], if (y[i] < 10) 2 else 0), 12, RV3_INK, "700"),
      if (nzchar(lab[i])) rv3_tspans(rv3_wrap(lab[i], 18, 2), X(x[i]) + if (i == 1) 8 else if (i == length(x)) -8 else 0, Y(y[i]) + 22, 13, 11, RV3_MUTED, "400", if (i == 1) "start" else if (i == length(x)) "end" else "middle") else ""), ""), collapse = ""))
  axes <- paste0(sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2"/>', L, B, R, B, RV3_INK), sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2"/>', L, Tp - 40, L, B, RV3_INK),
    paste(vapply(x, function(v) rv4_svgtxt(X(v), B + 20, format(v), 12, RV3_MUTED), ""), collapse = ""),
    sprintf('<text transform="translate(%.1f,%.1f) rotate(-90)" text-anchor="middle" font-family="%s" font-size="13" font-weight="700" fill="%s">%s</text>', 28, (Tp + B) / 2, RV3_FONT, RV3_INK, rv4_e(paste0(if (nzchar(metric)) metric else "Value / price", if (nzchar(unit)) paste0(" (", unit, ")") else ""))))
  chg <- (y[length(y)] - y[1]) / y[1]; yrs <- x[length(x)] - x[1]; cagr <- if (y[1] > 0 && y[length(y)] > 0 && yrs > 0) (y[length(y)] / y[1])^(1 / yrs) - 1 else NA
  caps <- c(vapply(seq_len(nrow(s)), function(k) paste0(rv4_t(s$label_text[k]), ": ", rv4_t(s$sub_text[k])), ""), "The value curve over time")
  svg <- rv3_svg(W, H, paste0(axes, paste(bands, collapse = ""), curve), rv3_anim_caps(caps))
  kp <- rv4_kpis(list(c("Change, first to last", rv3_pct(chg, 0), sprintf("%s to %s", format(x[1]), format(x[length(x)])), if (chg < 0) "#C0392B" else "#1E8449"),
    c("Average change a year", if (is.na(cagr)) "-" else rv3_pct(cagr, 1), "compound rate"), c("Stages", max(1, nrow(s)), "innovation to commodity")))
  st <- if (nrow(s)) rv3_table(c("Stage", "From", "To", "What happens"), lapply(seq_len(nrow(s)), function(k) c(rv3_chip(rv4_t(s$label_text[k]), SC[(k - 1) %% 5 + 1]), format(rv4_n(s$axis_min[k])), format(rv4_n(s$axis_max[k])), rv4_e(rv4_t(s$sub_text[k])))), c("20%", "10%", "10%", "60%")) else ""
  paste0(svg, kp, st)
}

# =====================================================================================================================
# 8. ECONOMIC PROFIT MOBILITY (McKinsey, "Strategy Beyond the Hockey Stick", 2018)
# =====================================================================================================================
rv4_epm <- function(df) {
  q <- rv3_ord(rv4_rows(df, c("quintile", "tier", "band")))
  if (nrow(q) < 3) return(NULL)
  q <- q[order(suppressWarnings(as.integer(q$sequence_order))), , drop = FALSE]; n <- nrow(q)
  ep <- vapply(seq_len(n), function(i) rv4_n(q$value_numeric[i]), 0); if (sum(!is.na(ep)) < 3) return(NULL); ep[is.na(ep)] <- 0
  up <- vapply(seq_len(n), function(i) rv4_n(q$probability[i]), 0); dn <- vapply(seq_len(n), function(i) rv4_n(q$axis_min[i]), 0)
  up <- ifelse(!is.na(up) & up > 1, up / 100, up); dn <- ifelse(!is.na(dn) & dn > 1, dn / 100, dn)
  co <- rv4_rows(df, c("company", "subject", "us")); unit <- rv3_tf(df, "unit_label")
  W <- 1160; H <- 560; L <- 80; R <- W - 40; Tp <- 130; B <- 470
  # the power curve: companies sorted by economic profit - a long tail of losses on the left, a flat middle and a steep
  # top on the right - drawn as a monotone curve through the quintile averages (each quintile's bars average about its value)
  per <- 12; epm <- cummax(ep); xc <- (seq_len(n) - .5) / n
  lo <- epm[1] - 1.6 * max(abs(epm[2] - epm[1]), abs(epm[1]) * .5, 1); hi <- epm[n] + 1.6 * max(epm[n] - epm[n - 1], abs(epm[n]) * .5, 1)
  sp <- stats::splinefun(c(0, xc, 1), c(lo, epm, hi), method = "monoH.FC")
  vals <- sp((seq_len(n * per) - .5) / (n * per))
  yr <- range(c(0, vals)); yr <- yr + c(-1, 1) * diff(yr) * 0.06; Y <- function(v) B - (v - yr[1]) / diff(yr) * (B - Tp)
  bw <- (R - L) / length(vals); bars <- character(0); qc <- colorRampPalette(c("#C0392B", "#95A5A6", "#95A5A6", "#95A5A6", "#1E8449"))(n)
  for (j in seq_along(vals)) { i <- (j - 1) %/% per + 1; v <- vals[j]
    bars <- c(bars, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>', L + (j - 1) * bw + 1, min(Y(v), Y(0)), bw - 2, abs(Y(v) - Y(0)), qc[i])) }
  qlab <- character(0)
  for (i in seq_len(n)) { x0 <- L + (i - 1) * per * bw; x1 <- x0 + per * bw
    qlab <- c(qlab, sprintf('<g data-anim-step="%d"><line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#D5DDE0" stroke-dasharray="4 4"/>', i, x0, Tp - 20, x0, B + 10),
      rv3_tspans(rv3_wrap(rv4_t(q$label_text[i]), 18, 2), (x0 + x1) / 2, B + 30, 14, 12.5, RV3_INK, "700"),
      rv4_svgtxt((x0 + x1) / 2, B + 62, paste("avg", rv3_fmt(ep[i], if (abs(ep[i]) < 10) 1 else 0), unit), 11.5, RV3_MUTED), '</g>') }
  # mobility arrows between neighbouring quintiles (up above, down below the top labels)
  mob <- c('<defs>', rv3_arrow_defs("emU", "#1E8449"), rv3_arrow_defs("emD", "#C0392B"), '</defs>')
  for (i in seq_len(n - 1)) { xa <- L + (i - .5) * per * bw; xb <- L + (i + .5) * per * bw
    if (!is.na(up[i])) mob <- c(mob, sprintf('<g data-anim-step="%d"><path d="M%.1f,%.1f Q%.1f,%.1f %.1f,%.1f" fill="none" stroke="#1E8449" stroke-width="%.1f" marker-end="url(#emU)"/>', n + i, xa, Tp - 30, (xa + xb) / 2, Tp - 90, xb - 6, Tp - 30, 1.5 + 8 * up[i]),
      rv4_svgtxt((xa + xb) / 2, Tp - 66, paste0("\u2191 ", rv3_pct(up[i], 0)), 13, "#1E8449", "800"), '</g>')
    if (!is.na(dn[i + 1])) mob <- c(mob, sprintf('<g data-anim-step="%d"><path d="M%.1f,%.1f Q%.1f,%.1f %.1f,%.1f" fill="none" stroke="#C0392B" stroke-width="%.1f" stroke-dasharray="6 4" marker-end="url(#emD)"/>', n + i, xb, Tp - 22, (xa + xb) / 2, Tp + 8, xa + 6, Tp - 22, 1.5 + 8 * dn[i + 1]),
      rv4_svgtxt((xa + xb) / 2, Tp + 22, paste0("\u2193 ", rv3_pct(dn[i + 1], 0)), 12, "#C0392B", "700"), '</g>') }
  me <- ""; if (nrow(co)) { k <- suppressWarnings(as.integer(co$sequence_order[1])); if (!is.na(k) && k >= 1 && k <= n) { xm <- L + (k - .5) * per * bw
    me <- paste0(sprintf('<g data-anim-step="%d"><path d="M%.1f,%.1f l-10,-18 h20 z" fill="%s"/>', 2 * n, xm, Y(ep[k]) - 6, RV3_INK), rv4_svgtxt(xm, Y(ep[k]) - 30, paste("You:", rv4_t(co$label_text[1])), 13, RV3_INK, "800"), '</g>') } }
  base <- paste0(sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2"/>', L, Y(0), R, Y(0), RV3_INK), rv4_svgtxt(L - 8, Y(0) + 4, "0", 12, RV3_MUTED, "400", "end"),
    sprintf('<text transform="translate(%.1f,%.1f) rotate(-90)" text-anchor="middle" font-family="%s" font-size="13" font-weight="700" fill="%s">Economic profit%s</text>', 26, (Tp + B) / 2, RV3_FONT, RV3_INK, if (nzchar(unit)) paste0(" (", rv4_e(unit), ")") else ""))
  caps <- c(vapply(seq_len(n), function(i) sprintf("%s: average economic profit %s", rv4_t(q$label_text[i]), rv3_fmt(ep[i], 1)), ""),
            vapply(seq_len(n - 1), function(i) sprintf("Odds of moving up from %s: %s", rv4_t(q$label_text[i]), rv3_pct(up[i], 0)), ""), if (nzchar(me)) "Where we are")
  svg <- rv3_svg(W, H + 10, paste0(paste(bars, collapse = ""), base, paste(qlab, collapse = ""), paste(mob, collapse = ""), me), rv3_anim_caps(caps))
  topshare <- if (sum(pmax(ep, 0)) > 0) max(ep[n], 0) / sum(pmax(ep, 0)) else NA
  kp <- rv4_kpis(list(c("Top quintile's share of positive profit", rv3_pct(topshare, 0), "the power curve is steep at the top"),
    c("Chance the middle moves up", if (n >= 3 && !is.na(up[ceiling(n / 2)])) rv3_pct(up[ceiling(n / 2)], 0) else "-", "over the period stated"),
    c("Bottom to top spread", rv3_fmt(ep[n] - ep[1], 1), unit)))
  rows <- lapply(seq_len(n), function(i) c(rv3_chip(rv4_t(q$label_text[i]), qc[i]), rv3_fmt(ep[i], 1), if (is.na(up[i])) "-" else rv3_pct(up[i], 0), if (is.na(dn[i])) "-" else rv3_pct(dn[i], 0), rv4_e(rv4_t(q$sub_text[i]))))
  paste0(svg, kp, rv3_table(c("Quintile", paste0("Average economic profit", if (nzchar(unit)) paste0(" (", rv4_e(unit), ")") else ""), "Moves up", "Moves down", "What it takes / what happens"), rows, c("17%", "15%", "10%", "10%", "48%")))
}

# =====================================================================================================================
# 9. KANO MODEL (Kano 1984)
# =====================================================================================================================
RV4_KANO <- list(attractive = c("Attractive (delighter)", "#27AE60"), performance = c("Performance (one-dimensional)", "#2E86C1"),
                 must_be = c("Must-be (basic)", "#C0392B"), indifferent = c("Indifferent", "#95A5A6"), reverse = c("Reverse", "#8E44AD"))
rv4_kano_f <- function(cat, x) switch(cat, attractive = 0.92 * exp(2.6 * (x - 1)) - 0.92 * exp(-5.2) , performance = 0.85 * x, must_be = -0.92 * exp(-2.6 * (x + 1)) + 0.92 * exp(-5.2),
                                     indifferent = 0 * x, reverse = -0.6 * x, 0 * x)
rv4_kano <- function(df) {
  f <- rv3_ord(rv4_rows(df, c("feature", "requirement", "attribute")))
  if (nrow(f) < 2) return(NULL)
  cat <- rv4_role(f); cat[grepl("delight|excite|attract", cat)] <- "attractive"; cat[grepl("basic|must|threshold|expected", cat)] <- "must_be"
  cat[grepl("perform|one|linear|satisf", cat)] <- "performance"; cat[grepl("indiff", cat)] <- "indifferent"; cat[grepl("revers", cat)] <- "reverse"
  if (sum(cat %in% names(RV4_KANO)) < 2) return(NULL)
  f <- f[cat %in% names(RV4_KANO), , drop = FALSE]; cat <- cat[cat %in% names(RV4_KANO)]
  lv <- vapply(seq_len(nrow(f)), function(i) rv4_n(f$value_numeric[i]), 0); pl <- vapply(seq_len(nrow(f)), function(i) rv4_n(f$axis_max[i]), 0)
  lv[is.na(lv)] <- 5; lv <- pmin(10, pmax(0, lv))
  W <- 1000; H <- 700; cx <- 500; cy <- 350; sx <- 400; sy <- 290
  X <- function(x) cx + x * sx; Y <- function(y) cy - y * sy
  axes <- paste0('<defs>', rv3_arrow_defs("kaA", RV3_INK), '</defs>',
    sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2" marker-end="url(#kaA)" marker-start="url(#kaA)"/>', X(-1.06), cy, X(1.06), cy, RV3_INK),
    sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2" marker-end="url(#kaA)" marker-start="url(#kaA)"/>', cx, Y(-1.1), cx, Y(1.1), RV3_INK),
    rv4_svgtxt(X(1.06), cy + 28, "Fully implemented (functional) \u2192", 13, RV3_INK, "700", "end"), rv4_svgtxt(X(-1.06), cy + 28, "\u2190 Absent (dysfunctional)", 13, RV3_INK, "700", "start"),
    rv4_svgtxt(cx + 10, Y(1.06), "Customer satisfied / delighted", 13, RV3_INK, "700", "start"), rv4_svgtxt(cx + 10, Y(-1.04), "Customer dissatisfied", 13, RV3_INK, "700", "start"))
  xs <- seq(-1, 1, length.out = 120); curves <- character(0); k <- 0
  for (c in intersect(names(RV4_KANO), c("attractive", "performance", "must_be", "indifferent", "reverse"))) { if (!c %in% cat && c %in% c("indifferent", "reverse")) next; k <- k + 1
    ys <- rv4_kano_f(c, xs); col <- RV4_KANO[[c]][2]
    lx <- switch(c, attractive = 0.86, performance = 0.62, must_be = -0.98, indifferent = -0.55, reverse = -0.98); ly <- rv4_kano_f(c, lx)
    dy <- switch(c, must_be = 26, performance = 22, indifferent = -10, -14); an <- switch(c, attractive = "end", performance = "start", "start")
    curves <- c(curves, sprintf('<g data-anim-step="%d"><polyline points="%s" fill="none" stroke="%s" stroke-width="4" stroke-opacity="0.85"/>', k, paste(sprintf("%.1f,%.1f", X(xs), Y(ys)), collapse = " "), col),
      rv4_svgtxt(X(lx) + switch(c, attractive = -10, performance = 12, 6), Y(ly) + dy, RV4_KANO[[c]][1], 13, col, "800", an), '</g>') }
  pts <- character(0); k <- length(curves)
  fx <- lv / 5 - 1; fy <- vapply(seq_len(nrow(f)), function(i) rv4_kano_f(cat[i], fx[i]), 0)
  labs <- lapply(seq_len(nrow(f)), function(i) rv3_wrap(rv4_t(f$label_text[i]), 20, 2))
  # the axis titles are kept clear of the point labels
  pl0 <- rv4_place(X(fx), Y(fy), labs, avoid = list(c(X(0.2), cy + 10, X(1.06), cy + 34), c(X(-1.06), cy + 10, X(-0.3), cy + 34)))
  for (i in seq_len(nrow(f))) { c <- cat[i]; x <- fx[i]; y <- fy[i]; col <- RV4_KANO[[c]][2]
    arr <- if (!is.na(pl[i]) && pl[i] != lv[i]) { x2 <- pmin(10, pmax(0, pl[i])) / 5 - 1; sprintf('<path d="M%.1f,%.1f L%.1f,%.1f" stroke="%s" stroke-width="2" stroke-dasharray="5 4" fill="none" marker-end="url(#kaA)"/>', X(x), Y(y), X(x2), Y(rv4_kano_f(c, x2)), col) } else ""
    pts <- c(pts, sprintf('<g data-anim-step="%d">%s<circle cx="%.1f" cy="%.1f" r="11" fill="%s" stroke="#fff" stroke-width="2"/>', k + i, arr, X(x), Y(y), col), rv4_svgtxt(X(x), Y(y) + 4, i, 11.5, "#fff", "800"),
      rv3_tspans(labs[[i]], pl0[[i]][[1]], pl0[[i]][[2]], 13, 11.5, RV3_INK, "600", pl0[[i]][[3]]), '</g>') }
  caps <- c(vapply(unique(cat), function(c) RV4_KANO[[c]][1], ""), vapply(seq_len(nrow(f)), function(i) sprintf("%s: %s, at %s/10", rv4_t(f$label_text[i]), RV4_KANO[[cat[i]]][1], format(lv[i])), ""))
  svg <- rv3_svg(W, H, paste0(axes, paste(curves, collapse = ""), paste(pts, collapse = "")), rv3_anim_caps(caps))
  rows <- lapply(seq_len(nrow(f)), function(i) c(rv3_chip(i, RV4_KANO[[cat[i]]][2]), paste0('<b>', rv4_e(rv4_t(f$label_text[i])), '</b>'), rv3_chip(RV4_KANO[[cat[i]]][1], RV4_KANO[[cat[i]]][2]),
    paste0(format(lv[i]), "/10"), if (is.na(pl[i])) "-" else paste0(format(pl[i]), "/10"), rv4_e(rv4_t(f$sub_text[i]))))
  paste0(svg, rv3_note('Must-be features only stop dissatisfaction (no extra credit when present); performance features pay off in proportion; attractive features delight when present and are not missed when absent. Over time delighters drift to performance and then to must-be.'),
         rv3_table(c("#", "Feature", "Kano category", "Today", "Planned", "Why"), rows, c("5%", "22%", "20%", "9%", "9%", "35%")))
}

# =====================================================================================================================
# 10. STRATEGY DIAMOND (Hambrick & Fredrickson 2001)
# =====================================================================================================================
RV4_SD <- list(arenas = c("Arenas", "Where will we be active?", "#2E86C1"), vehicles = c("Vehicles", "How will we get there?", "#008A82"),
               differentiators = c("Differentiators", "How will we win in the marketplace?", "#8E44AD"), staging = c("Staging", "What will be our speed and sequence of moves?", "#E67E22"),
               economic_logic = c("Economic logic", "How will we obtain our returns?", "#002C3C"))
rv4_sdiamond <- function(df) {
  b <- rv2_body(df); if (nrow(b) < 4) return(NULL)
  r <- rv4_role(b); l <- rv4_lbl(b)
  find <- function(k) { m <- which(r == k | grepl(gsub("_", "", k), l)); if (length(m)) m[1] else NA_integer_ }
  ix <- vapply(names(RV4_SD), find, 0L); if (sum(!is.na(ix)) < 4) return(NULL)
  W <- 1100; H <- 820; cx <- 550; cy <- 410; dx <- 330; dy <- 290
  pos <- list(arenas = c(cx, cy - dy), differentiators = c(cx + dx, cy), staging = c(cx, cy + dy), vehicles = c(cx - dx, cy), economic_logic = c(cx, cy))
  dia <- sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#F4FAF9" stroke="%s" stroke-width="3"/>', cx, cy - dy, cx + dx, cy, cx, cy + dy, cx - dx, cy, RV3_INK)
  spokes <- paste(vapply(c("arenas", "differentiators", "staging", "vehicles"), function(k) sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#B7C9C8" stroke-width="2" stroke-dasharray="6 5"/>', cx, cy, pos[[k]][1], pos[[k]][2]), ""), collapse = "")
  boxes <- character(0); ord <- c("arenas", "vehicles", "differentiators", "staging", "economic_logic")
  for (j in seq_along(ord)) { k <- ord[j]; i <- ix[[k]]; p <- pos[[k]]; col <- RV4_SD[[k]][3]; bw <- if (k == "economic_logic") 300 else 290
    txt <- if (is.na(i)) "" else rv4_t(b$sub_text[i]); it <- if (is.na(i)) character(0) else rv3_items(b$items_packed[i])
    lines <- c(rv3_wrap(txt, 40, 3), unlist(lapply(it[seq_len(min(3, length(it)))], function(t) rv3_wrap(paste("\u2022", t), 40, 1))))
    bh <- 62 + 15 * length(lines); x <- p[1] - bw / 2; y <- p[2] - bh / 2
    boxes <- c(boxes, sprintf('<g data-anim-step="%d"><rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="12" fill="%s" stroke="%s" stroke-width="2"/>', j, x, y, bw, bh, if (k == "economic_logic") col else "#fff", col),
      sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="30" rx="12" fill="%s"/>', x, y, bw, col),
      rv4_svgtxt(p[1], y + 21, RV4_SD[[k]][1], 15, "#fff", "800"), rv4_svgtxt(p[1], y + 46, RV4_SD[[k]][2], 11.5, if (k == "economic_logic") "#CFE8E6" else RV3_MUTED, "400", "middle", ' font-style="italic"'),
      rv3_tspans(lines, x + 12, y + 66, 15, 12, if (k == "economic_logic") "#fff" else RV3_INK, "400", "start"), '</g>') }
  caps <- vapply(ord, function(k) { i <- ix[[k]]; paste0(RV4_SD[[k]][1], ": ", if (is.na(i)) "" else rv4_t(b$sub_text[i])) }, "")
  paste0(rv3_svg(W, H, paste0(dia, spokes, paste(boxes, collapse = "")), rv3_anim_caps(caps)),
         rv3_note('The five facets must fit together and reinforce one another: the arenas, vehicles, differentiators and staging all serve the economic logic in the centre (Hambrick & Fredrickson, 2001).'))
}

# =====================================================================================================================
# 11. PYRAMID PRINCIPLE (Minto) - a box hierarchy
# =====================================================================================================================
rv4_pyramid <- function(df) {
  g <- rv4_rows(df, c("governing_thought", "governing", "answer", "key_message"))
  a <- rv3_ord(rv4_rows(df, c("argument", "supporting_argument", "key_line"))); ev <- rv4_rows(df, c("evidence", "fact", "data"))
  if (!nrow(g) || nrow(a) < 2) return(NULL)
  K <- min(5, nrow(a)); a <- a[seq_len(K), , drop = FALSE]
  akey <- vapply(seq_len(K), function(i) { v <- suppressWarnings(as.integer(a$sequence_order[i])); if (is.na(v)) i else v }, 1L)
  evk <- suppressWarnings(as.integer(gsub("[^0-9]", "", as.character(rv2_col(ev, "parent_id")))))
  scq <- rv3_items(g$items_packed[1]); quest <- rv4_t(g$sub_text[1])
  W <- 1200; colw <- (W - 40) / K; boxw <- colw - 22
  st <- vapply(seq_len(K), function(i) rv4_t(rv2_col(a, "metric_name")[i]), "")
  gl <- rv3_wrap(rv4_t(g$label_text[1]), 70, 3); gh <- 54 + 19 * length(gl)
  yG <- 120; yA <- yG + gh + 60
  aw <- lapply(seq_len(K), function(i) rv3_wrap(rv4_t(a$label_text[i]), max(14, floor(boxw / 7.6)), 4))
  asb <- lapply(seq_len(K), function(i) rv3_wrap(rv4_t(a$sub_text[i]), max(16, floor(boxw / 6.4)), 3))
  ah <- 56 + 16 * max(vapply(aw, length, 0L)) + 14 * max(vapply(asb, length, 0L))
  yE <- yA + ah + 50
  evl <- lapply(seq_len(K), function(i) ev[!is.na(evk) & evk == akey[i], , drop = FALSE])
  evh <- function(d) if (!nrow(d)) 0 else sum(vapply(seq_len(nrow(d)), function(j) 28 + 14 * length(rv3_wrap(rv4_t(d$label_text[j]), floor(boxw / 6.6), 3)) + 6, 0))
  H <- yE + max(60, max(vapply(evl, evh, 0))) + 30
  parts <- c('<defs>', rv3_arrow_defs("pyA", "#7F8C8D"), '</defs>')
  # SCQ introduction
  sc <- c(if (length(scq) >= 1) paste("Situation:", scq[1]), if (length(scq) >= 2) paste("Complication:", scq[2]), if (nzchar(quest)) paste("Question:", quest))
  if (length(sc)) parts <- c(parts, '<g data-anim-step="1">', sprintf('<rect x="20" y="14" width="%d" height="%d" rx="10" fill="#F4F6F7" stroke="#B7C9C8"/>', W - 40, 22 + 16 * length(sc)),
    rv3_tspans(unlist(lapply(sc, function(s) rv3_wrap(s, 150, 1))), 36, 34, 16, 12.5, RV3_INK, "400", "start"), '</g>')
  parts <- c(parts, '<g data-anim-step="2">', sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="12" fill="%s"/>', W / 2 - 360, yG, 720, gh, RV3_INK),
    rv4_svgtxt(W / 2, yG + 22, "GOVERNING THOUGHT (the answer)", 12, "#9FD9D4", "800"), rv3_tspans(gl, W / 2, yG + 44, 19, 15.5, "#fff", "700"), '</g>')
  for (i in seq_len(K)) { x <- 20 + (i - 1) * colw + 11; cxi <- x + boxw / 2; col <- rv3_status_col(st[i])
    parts <- c(parts, sprintf('<g data-anim-step="%d">', 2 + i), sprintf('<path d="M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f" fill="none" stroke="#7F8C8D" stroke-width="2" marker-end="url(#pyA)"/>', W / 2, yG + gh, W / 2, yG + gh + 26, cxi, yG + gh + 26, cxi, yA - 4),
      sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="10" fill="#fff" stroke="#2E86C1" stroke-width="2.5"/>', x, yA, boxw, ah),
      sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="24" rx="10" fill="#2E86C1"/>', x, yA, boxw), rv4_svgtxt(x + 10, yA + 17, sprintf("Key line %d", i), 12, "#fff", "800", "start"),
      if (nzchar(st[i])) paste0(sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="18" rx="9" fill="%s"/>', x + boxw - 96, yA + 3, 90, col), rv4_svgtxt(x + boxw - 51, yA + 16, st[i], 11, "#fff", "700")) else "",
      rv3_tspans(aw[[i]], cxi, yA + 44, 16, 13, RV3_INK, "700"),
      rv3_tspans(asb[[i]], cxi, yA + 50 + 16 * length(aw[[i]]), 14, 11.5, RV3_MUTED, "400"))
    d <- evl[[i]]; yy <- yE
    if (nrow(d)) { parts <- c(parts, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#7F8C8D" stroke-width="2" marker-end="url(#pyA)"/>', cxi, yA + ah, cxi, yE - 4))
      for (j in seq_len(nrow(d))) { el <- rv3_wrap(rv4_t(d$label_text[j]), floor(boxw / 6.6), 3); hh <- 22 + 14 * length(el)
        v <- rv4_n(d$value_numeric[j]); src <- rv4_t(d$sub_text[j])
        parts <- c(parts, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="8" fill="#F4FAF9" stroke="#B7C9C8"/>', x + 8, yy, boxw - 16, hh + 6),
          rv3_tspans(c(el), x + 16, yy + 16, 14, 11.5, RV3_INK, "400", "start"),
          rv4_svgtxt(x + boxw - 14, yy + hh, paste0(if (!is.na(v)) paste0(rv3_fmt(v, if (abs(v) < 10) 1 else 0), " ", rv4_t(d$unit_label[j]), " \u00B7 ") else "", substr(src, 1, 40)), 10, RV3_MUTED, "400", "end"))
        yy <- yy + hh + 12 } }
    parts <- c(parts, '</g>') }
  parts <- c(parts, rv4_svgtxt(16, yA + ah / 2, "WHY?", 11, "#7F8C8D", "800", "start", ' transform="rotate(-90 16 0)" opacity="0"'))
  caps <- c(if (length(sc)) "Situation, complication, question", "The governing thought: the answer", vapply(seq_len(K), function(i) paste0("Key line ", i, ": ", rv4_t(a$label_text[i])), ""))
  nsup <- sum(grepl("^support|^valid|^confirm|^yes|^true", tolower(st)))
  paste0(rv3_svg(W, H, paste(parts, collapse = ""), rv3_anim_caps(caps)),
         rv3_note(sprintf('Read top-down: each level answers the question "why?" or "how?" raised by the box above; each key line is MECE with its siblings. Computed by the app: %d of %d key lines supported, %d pieces of evidence.', nsup, K, nrow(ev))))
}

# =====================================================================================================================
# What Claude is asked to write (the type block of the Strategic Analysis prompt)
# =====================================================================================================================
rv4_prompt <- function(type, sep) {
  T <- function(extra = "") paste0('Title block (exactly one, first):\n[component_type]: title\n[layout_role]: title\n[label_text]: <diagram title>\n', extra, '\n')
  it <- function(a, b = "another") paste0('<', a, '>', sep, '<', b, '>')
  num <- 'Plain numbers only (no units, no % sign, no commas). '
  switch(type,
  bcg_matrix = paste0('FRAMEWORK = BCG Growth-Share Matrix (Henderson, Boston Consulting Group). The app PLOTS each business unit / product line as a bubble: ',
    'x = relative market share on a log scale (high share on the LEFT, the dividing line at 1.0), y = market growth rate (the dividing line at the threshold), bubble area = revenue. ',
    'The app decides each unit\'s quadrant (Star, Question Mark, Cash Cow, Dog) from your numbers - do NOT state it. Use real or realistic, consistent figures for the user\'s case. ', num, '\n\n',
    T(paste0('[sub_text]: <the portfolio question in one sentence>\n[unit_label]: <the revenue unit, e.g. GBP m>\n[axis_min]: <the market growth threshold in %, normally 10>')),
    'For EACH business unit, product line or strategy (4-10 blocks):\n[component_type]: business_unit\n[layout_role]: node\n[sequence_order]: <1..N>\n[label_text]: <name, 1-4 words>\n',
    '[value_numeric]: <annual revenue in unit_label>\n[value_axis]: <relative market share = own share divided by the share of the largest competitor, e.g. 1.8 or 0.35>\n',
    '[axis_max]: <market growth rate in % a year, may be negative>\n[sub_text]: <the recommended move (build, hold, harvest or divest) and why, one sentence>\n',
    '[items_packed]: ', it("fact behind the numbers"), ' (N/A if none)\n'),
  ge_mckinsey_matrix = paste0('FRAMEWORK = GE-McKinsey Nine-Box Matrix. The app PLOTS each business unit as a bubble on a 3 x 3 grid: industry attractiveness (vertical, high at the top) against ',
    'business unit strength (horizontal, high on the LEFT). Bubble area = market size; a dark slice = the unit\'s market share. The app works out the zone (invest / grow, selectivity, harvest / divest). ', num, '\n\n',
    T('[sub_text]: <the portfolio question>\n[unit_label]: <unit of market size, e.g. GBP bn>'),
    'For EACH business unit (3-9 blocks):\n[component_type]: business_unit\n[layout_role]: node\n[sequence_order]: <1..N>\n[label_text]: <name, 1-4 words>\n',
    '[axis_max]: <industry attractiveness score 1-10 (market size, growth, margins, competition, regulation)>\n[value_axis]: <business unit strength score 1-10 (share, brand, cost position, capabilities)>\n',
    '[value_numeric]: <market size in unit_label>\n[probability]: <the unit\'s market share as a decimal 0-1>\n[sub_text]: <the strategy for this unit, one sentence>\n',
    '[items_packed]: ', it("attractiveness or strength factor that drives the scores"), '\n'),
  tows_matrix = paste0('FRAMEWORK = TOWS Matrix (Weihrich, 1982). First list the factors, each with a short code, then the strategies that combine them. ',
    'Each strategy must name the codes of the factors it combines.\n\n', T('[sub_text]: <the organisation and decision>'),
    'For EACH factor (3-5 strengths, 3-5 weaknesses, 3-5 opportunities, 3-5 threats):\n[component_type]: factor\n[layout_role]: <strength|weakness|opportunity|threat>\n',
    '[node_id]: <code: S1, S2 ... for strengths, W1 ... weaknesses, O1 ... opportunities, T1 ... threats>\n[sequence_order]: <1..n within its kind>\n[label_text]: <the factor, at most 10 words>\n\n',
    'For EACH strategy (2-3 in each of SO, WO, ST, WT):\n[component_type]: strategy\n[layout_role]: <SO|WO|ST|WT>\n[sequence_order]: <1..n within its cell>\n',
    '[parent_id]: <the factor codes it combines joined by "+", e.g. S1+O2 (SO: S and O codes; WO: W and O; ST: S and T; WT: W and T)>\n',
    '[label_text]: <the strategy as an action, at most 14 words>\n[sub_text]: <why it works, one sentence>\n'),
  lean_canvas = paste0('FRAMEWORK = Lean Canvas (Ash Maurya). Exactly these 12 blocks, one each, filled for the user\'s idea (2-4 short items each, specific, no generic filler):\n',
    'problem, existing_alternatives, solution, key_metrics, unique_value_proposition, high_level_concept, unfair_advantage, channels, customer_segments, early_adopters, cost_structure, revenue_streams.\n\n',
    T('[sub_text]: <the product or idea in one line>'),
    'For EACH of the 12 blocks:\n[component_type]: canvas_block\n[layout_role]: <one of the 12 keys above>\n[label_text]: <the block name, e.g. "Problem">\n',
    '[items_packed]: ', it("item"), ' (2-4 items; the unique value proposition is ONE sentence; the high-level concept is an "X for Y" line; an unfair advantage may honestly be "none yet")\n[sub_text]: N/A\n'),
  frame_diagnose_choose_act = paste0('FRAMEWORK = Frame - Diagnose - Choose - Act: a decision loop in four stages, run again as results come in.\n\n', T('[sub_text]: <the decision>'),
    'Exactly 4 stage blocks, in order:\n[component_type]: stage\n[layout_role]: node\n[sequence_order]: <1..4>\n[label_text]: <Frame|Diagnose|Choose|Act>\n',
    '[sub_text]: <the answer reached in this stage for this case, at most 25 words>\n[items_packed]: ', it("output, test or action of this stage"), ' (2-4 items)\n\n',
    'Then exactly one loop block:\n[component_type]: loop\n[layout_role]: node\n[label_text]: <what is measured after Act and fed back into the next Frame, at most 12 words>\n'),
  technology_adoption_lifecycle = paste0('FRAMEWORK = Technology Adoption Lifecycle (Rogers 1962; Moore, "Crossing the Chasm"). The app draws the bell curve with the standard shares ',
    '(Innovators 2.5%, Early Adopters 13.5%, Early Majority 34%, Late Majority 34%, Laggards 16%) and the chasm. Describe the five groups for THIS product and market.\n\n',
    T('[sub_text]: <the product or technology and market>\n[value_axis]: <share of the whole market that has adopted it today, in %, plain number; N/A if unknown>\n[color_hint]: <"chasm" to show the chasm, "no chasm" otherwise>'),
    'Exactly 5 blocks, in order:\n[component_type]: adopter_group\n[layout_role]: node\n[sequence_order]: <1..5>\n[label_text]: <Innovators|Early Adopters|Early Majority|Late Majority|Laggards>\n',
    '[value_numeric]: <your own figure for this group if you have one (e.g. users or % of your customers), else N/A>\n[unit_label]: <its unit, else N/A>\n',
    '[sub_text]: <who they are in this market and what they need, one sentence>\n[items_packed]: ', it("example customer or behaviour"), '\n'),
  trend_to_commoditization = paste0('FRAMEWORK = Trend to Commoditization: how a product\'s price, margin or differentiation value falls over time as it moves from innovation to commodity. ',
    'Give the real or realistic data points in time order and the stages. ', num, '\n\n', T('[metric_name]: <what is measured, e.g. "Price per trade">'),
    'For EACH data point (5-10):\n[component_type]: data_point\n[layout_role]: node\n[sequence_order]: <1..n>\n[value_axis]: <the year (or period number)>\n[value_numeric]: <the value>\n',
    '[unit_label]: <unit, e.g. GBP>\n[sub_text]: <what happened then, at most 8 words, else N/A>\n\n',
    'For EACH stage (3-4, e.g. Innovation, Differentiation, Standardisation, Commoditisation):\n[component_type]: stage\n[layout_role]: band\n[sequence_order]: <1..n>\n[label_text]: <stage name>\n',
    '[axis_min]: <first year of the stage>\n[axis_max]: <last year of the stage>\n[sub_text]: <what happens to price, margin and competition, one sentence>\n'),
  economic_profit_mobility = paste0('FRAMEWORK = Economic Profit Mobility (McKinsey, "Strategy Beyond the Hockey Stick", 2018): the power curve of economic profit across companies, split into quintiles, ',
    'and the odds that a company moves between quintiles over about ten years. Use the book\'s findings where they apply, or realistic figures for the user\'s industry. ', num, '\n\n',
    T('[sub_text]: <the industry or peer group and period>\n[unit_label]: <unit of economic profit, e.g. USD m>'),
    'Exactly 5 quintile blocks, from the bottom to the top:\n[component_type]: quintile\n[layout_role]: node\n[sequence_order]: <1 = bottom ... 5 = top>\n[label_text]: <e.g. "Bottom quintile", "Middle", "Top quintile">\n',
    '[value_numeric]: <average economic profit of a company in this quintile, may be negative>\n[probability]: <chance of moving UP at least one quintile over the period, decimal 0-1; N/A for the top>\n',
    '[axis_min]: <chance of moving DOWN, decimal 0-1; N/A for the bottom>\n[sub_text]: <what companies here typically do or face, one sentence>\n\n',
    'One company block for the subject (if the user names one):\n[component_type]: company\n[layout_role]: node\n[sequence_order]: <its quintile 1-5>\n[label_text]: <name>\n'),
  kano_model = paste0('FRAMEWORK = Kano Model (Kano, 1984). Classify each feature into ONE Kano category; the app draws the Kano curves and places each feature on its own curve at its level of implementation.\n\n',
    T('[sub_text]: <the product and customer>'),
    'For EACH feature (4-10):\n[component_type]: feature\n[layout_role]: <must_be|performance|attractive|indifferent|reverse>\n[sequence_order]: <1..n>\n[label_text]: <the feature, at most 6 words>\n',
    '[value_numeric]: <how fully it is implemented today, 0-10>\n[axis_max]: <planned level 0-10, else N/A>\n[sub_text]: <why it is in this category, one sentence>\n'),
  strategy_diamond = paste0('FRAMEWORK = Strategy Diamond (Hambrick & Fredrickson, 2001). Exactly five facets that must fit together.\n\n', T('[sub_text]: <the business>'),
    'Exactly 5 blocks:\n[component_type]: facet\n[layout_role]: <arenas|vehicles|differentiators|staging|economic_logic>\n[label_text]: <Arenas|Vehicles|Differentiators|Staging|Economic logic>\n',
    '[sub_text]: <the answer for this business, one sentence: arenas = which products, markets, channels, segments, technologies; vehicles = internal development, alliances, acquisitions; ',
    'differentiators = image, price, quality, speed, customisation; staging = the order and speed of the moves; economic logic = how profits are earned (lowest cost through scale, premium prices ...)>\n',
    '[items_packed]: ', it("specific choice"), ' (2-3)\n'),
  pyramid_principle = rv3_prompt("pyramid_principle", sep),
  NULL)
}

rv4_render <- function(df, type) {
  f <- switch(type, bcg_matrix = rv4_bcg, ge_mckinsey_matrix = rv4_ge, tows_matrix = rv4_tows, lean_canvas = rv4_lean, frame_diagnose_choose_act = rv4_fdca,
              technology_adoption_lifecycle = rv4_tal, trend_to_commoditization = rv4_trend, economic_profit_mobility = rv4_epm, kano_model = rv4_kano,
              strategy_diamond = rv4_sdiamond, pyramid_principle = rv4_pyramid, NULL)
  if (is.null(f) && exists("rv4s_fun")) f <- rv4s_fun(type)
  if (is.null(f)) return(NULL)
  RV3_STATE$pct <- if (type %in% names(RV4_WIDTH_PCT)) RV4_WIDTH_PCT[[type]] else if (exists("RV4S_WIDTH_PCT") && type %in% names(RV4S_WIDTH_PCT)) RV4S_WIDTH_PCT[[type]] else 85
  inner <- tryCatch(f(df), error = function(e) { message("[render v4] ", type, ": ", conditionMessage(e)); NULL })
  if (is.null(inner)) return(NULL)   # older rows: the earlier renderer draws them
  icon <- switch(type, bcg_matrix = "fa-chart-scatter", kano_model = "fa-chart-line", lean_canvas = "fa-table-cells", "fa-project-diagram")
  nocards <- type %in% c("gage_rr", "check_sheet", "house_of_quality", "fmea_table", "tows_matrix", "technology_adoption_lifecycle")
  h <- rv2_card(rv2_title(df), paste0(if (nocards) '<span data-v4-nocards="1"></span>' else "", inner, rv2_footnote(rv3_src(df))), icon)
  HTML(sub('<div class="diagram-card rv2-card"', '<div class="diagram-card rv2-card" data-v4="1"', h, fixed = TRUE))   # Play uses the drawing's own steps (hub_anim.js own_steps)
}
RV4_TYPES <- RV4_STRATEGY   # the Six Sigma file adds its types
