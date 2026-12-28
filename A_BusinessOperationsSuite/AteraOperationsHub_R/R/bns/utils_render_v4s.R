# R/bns/utils_render_v4s.R  (26 Dec 2026, R app 1.4.59)
# Six Sigma diagrams redrawn to look like the real ones (owner: everything rated Q3 or below up to Q4+):
#   house_of_quality     the full QFD House: roof (correlations), whats + importance, hows + direction, 9/3/1 matrix,
#                        competitive assessment, targets, difficulty, technical importance and priority (computed)
#   gage_rr              AIAG average-and-range Gage R&R from the raw readings: components of variation, R and X-bar charts
#                        by operator, readings by part and by operator, operator x part interaction, %GRR, ndc, verdict
#   fmea_table           the full PFMEA worksheet: step, mode, effect, S, cause, O, prevention / detection controls, D, RPN,
#                        action priority, recommended action, owner, results after action
#   smed_analysis        changeover timeline before / after: internal vs external, converted, streamlined, eliminated
#   chaku_chaku_flow     U-shaped cell with the operator's loop, machine vs manual time and the takt check
#   spaghetti_diagram    the walking path traced over a floor plan, total distance, longest and repeated legs
#   check_sheet          tally marks per period, totals, the most frequent defect
#   five_s               the 5S wheel (Japanese names) with audit scores
#   seven_wastes         TIM WOODS wheel with the impact of each waste
#   five_lean_principles the Womack & Jones cycle (Value > Value stream > Flow > Pull > Perfection > back to Value)
#   poka_yoke_devices    Shingo's classification: contact / fixed-value / motion-step x control / warning, each mistake
#   cost_of_quality      prevention / appraisal / internal and external failure: totals, share, % of revenue, good vs poor
#   voice_of_customer    VOC translation tree: verbatim > key need > CTQ with its measure, target and limits
#   balanced_scorecard   Kaplan & Norton: vision and strategy in the centre, four perspectives with objectives, measures,
#                        targets and initiatives
# Each renderer returns NULL for rows in an older format, so saved diagrams keep drawing with the earlier renderer.

RV4S_TYPES <- c("house_of_quality", "gage_rr", "fmea_table", "smed_analysis", "chaku_chaku_flow", "spaghetti_diagram", "check_sheet",
                "five_s", "seven_wastes", "five_lean_principles", "poka_yoke_devices", "cost_of_quality", "voice_of_customer", "balanced_scorecard")
RV4S_WIDTH_PCT <- c(house_of_quality = 95, gage_rr = 92, fmea_table = 100, smed_analysis = 92, chaku_chaku_flow = 80, spaghetti_diagram = 88,
                    check_sheet = 85, five_s = 70, seven_wastes = 72, five_lean_principles = 70, poka_yoke_devices = 95, cost_of_quality = 85,
                    voice_of_customer = 92, balanced_scorecard = 92)
rv4s_ref <- function(d, i) toupper(rv4_t(rv2_col(d, "component_ref")[i]))
rv4s_pref <- function(d, i) toupper(rv4_t(rv2_col(d, "parent_ref")[i]))
rv4s_nums <- function(x) { v <- rv4_n(unlist(strsplit(as.character(x %||% ""), "\\|\\|\\|(SSITEM|DIAGITEM)\\|\\|\\||[;,/|]", perl = TRUE))); v[!is.na(v)] }
rv4s_tagged <- function(items, tag) { m <- grep(paste0("^\\s*", tag, "\\s*:"), items, ignore.case = TRUE, value = TRUE); if (length(m)) trimws(sub("^[^:]*:", "", m[1])) else "" }

# =====================================================================================================================
# 1. HOUSE OF QUALITY (QFD)
# =====================================================================================================================
rv4s_hoq <- function(df) {
  wh <- rv3_ord(rv4_rows(df, c("customer_requirement", "what", "requirement")))
  hw <- rv3_ord(rv4_rows(df, c("technical_requirement", "how", "engineering_characteristic")))
  rl <- rv4_rows(df, c("relationship")); co <- rv4_rows(df, c("correlation"))
  if (nrow(wh) < 2 || nrow(hw) < 2) return(NULL)
  nW <- min(12, nrow(wh)); nH <- min(12, nrow(hw)); wh <- wh[seq_len(nW), , drop = FALSE]; hw <- hw[seq_len(nH), , drop = FALSE]
  wr <- vapply(seq_len(nW), function(i) { r <- rv4s_ref(wh, i); if (nzchar(r)) r else paste0("C", i) }, "")
  hr <- vapply(seq_len(nH), function(i) { r <- rv4s_ref(hw, i); if (nzchar(r)) r else paste0("T", i) }, "")
  imp <- vapply(seq_len(nW), function(i) { v <- rv4_n(wh$value_numeric[i]); if (is.na(v)) 3 else v }, 0)
  M <- matrix(0, nW, nH)
  for (k in seq_len(nrow(rl))) { a <- match(rv4s_ref(rl, k), wr); b <- match(rv4s_pref(rl, k), hr); v <- rv4_n(rl$value_numeric[k])
    if (is.na(a) || is.na(b)) { a2 <- match(rv4s_pref(rl, k), wr); b2 <- match(rv4s_ref(rl, k), hr); if (!is.na(a2) && !is.na(b2)) { a <- a2; b <- b2 } }
    if (!is.na(a) && !is.na(b) && !is.na(v)) M[a, b] <- if (v >= 7) 9 else if (v >= 2) 3 else 1 }
  if (sum(M > 0) < 2) return(NULL)
  ti <- as.numeric(imp %*% M); rel <- if (sum(ti) > 0) ti / sum(ti) else ti; rk <- rank(-ti, ties.method = "min")
  comps <- rv3_items(rv3_tf(df, "items_packed")); if (!length(comps)) comps <- c("Us")
  rat <- lapply(seq_len(nW), function(i) { v <- rv4s_nums(wh$items_packed[i]); v[seq_len(min(length(v), length(comps)))] })
  dirn <- vapply(seq_len(nH), function(j) tolower(rv4_t(rv2_col(hw, "quadrant_position")[j])), "")
  tgt <- vapply(seq_len(nH), function(j) { v <- rv4_t(hw$value_numeric[j]); u <- rv4_t(hw$unit_label[j]); trimws(paste(v, u)) }, "")
  dif <- vapply(seq_len(nH), function(j) rv4_n(hw$axis_max[j]), 0)
  # ---- geometry
  cs <- 44; Lw <- 250; Iw <- 52; mx <- 20 + Lw + Iw; mw <- nH * cs; Cw <- 230
  roofH <- nH * cs / 2 + 6; ceilH <- 150; dirH <- 30; rh <- 34
  y0 <- 16 + roofH; yC <- y0; yD <- yC + ceilH; yM <- yD + dirH; yB <- yM + nW * rh
  bRows <- c("Target", "Difficulty (1-5)", "Technical importance", "Relative weight", "Priority"); bH <- 26
  W <- mx + mw + 30 + Cw + 20; H <- yB + length(bRows) * bH + 24
  cxj <- function(j) mx + (j - .5) * cs
  P <- c('<defs>', rv3_arrow_defs("hqA", RV3_INK), '</defs>')
  # roof: one diamond per pair of hows
  roof <- character(0); CC <- c("++" = "#1E8449", "+" = "#27AE60", "-" = "#E67E22", "--" = "#C0392B")
  cor <- list(); for (k in seq_len(nrow(co))) { a <- match(rv4s_ref(co, k), hr); b <- match(rv4s_pref(co, k), hr); s <- gsub("[^+-]", "", rv4_t(co$label_text[k]))
    if (!nzchar(s)) { v <- rv4_n(co$value_numeric[k]); s <- if (is.na(v)) "" else if (v >= 2) "++" else if (v > 0) "+" else if (v <= -2) "--" else if (v < 0) "-" else "" }
    if (!is.na(a) && !is.na(b) && a != b && nzchar(s)) cor[[paste(min(a, b), max(a, b))]] <- substr(s, 1, 2) }
  for (a in seq_len(nH - 1)) for (b in (a + 1):nH) { x <- (cxj(a) + cxj(b)) / 2; y <- yC - (b - a) * cs / 2; s <- cor[[paste(a, b)]]
    roof <- c(roof, sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="%s" stroke="#9FB3B8" stroke-width="1"/>', x, y - cs / 2, x + cs / 2, y, x, y + cs / 2, x - cs / 2, y, if (is.null(s)) "#FFFFFF" else rv2_tint(CC[[s]], .18)),
      if (!is.null(s)) rv4_svgtxt(x, y + 5, s, 14, CC[[s]], "800") else "") }
  roof <- c(sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#F4F6F7" stroke="%s" stroke-width="2"/>', mx, yC, mx + mw / 2, yC - mw / 2 - 4, mx + mw, yC, RV3_INK), roof,
            rv4_svgtxt(mx - 10, yC - 20, "Correlations (roof)", 12, RV3_MUTED, "700", "end"))
  P <- c(P, '<g data-anim-step="5">', roof, '</g>')
  # ceiling: the hows (vertical text), direction of improvement
  P <- c(P, '<g data-anim-step="2">', sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#E8F1F6" stroke="%s"/>', mx, yC, mw, ceilH + dirH, RV3_INK))
  for (j in seq_len(nH)) { x <- cxj(j); lab <- rv3_wrap(rv4_t(hw$label_text[j]), 20, 2)
    P <- c(P, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#B7C9C8"/>', mx + j * cs, yC, mx + j * cs, yB),
      sprintf('<text transform="translate(%.1f,%.1f) rotate(-90)" font-family="%s" font-size="12" font-weight="700" fill="%s">%s</text>', x - (length(lab) - 1) * 6 + 4, yD - 6, RV3_FONT, RV3_INK,
              paste(sprintf('<tspan x="0" dy="%d">%s</tspan>', c(0, rep(13, length(lab) - 1)), rv4_e(lab)), collapse = "")),
      rv4_svgtxt(x, yD + 21, switch(substr(dirn[j], 1, 1), u = "\u25B2", d = "\u25BC", t = "\u25CE", m = if (grepl("^max", dirn[j])) "\u25B2" else "\u25BC", ""), 15, if (grepl("^(u|max)", dirn[j])) "#1E8449" else if (grepl("^(d|min)", dirn[j])) "#C0392B" else "#2E86C1", "800")) }
  P <- c(P, rv4_svgtxt(mx - 10, yD + 20, "Direction of improvement", 11.5, RV3_MUTED, "700", "end"), '</g>')
  # left wall: whats and importance
  P <- c(P, '<g data-anim-step="1">', sprintf('<rect x="20" y="%.1f" width="%.1f" height="%.1f" fill="#002C3C"/>', yD, Lw, dirH), rv4_svgtxt(30, yD + 20, "Customer requirements (WHATs)", 12.5, "#fff", "800", "start"),
    sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#002C3C"/>', 20 + Lw, yD, Iw, dirH), rv4_svgtxt(20 + Lw + Iw / 2, yD + 20, "Imp.", 12, "#fff", "800"))
  for (i in seq_len(nW)) { y <- yM + (i - 1) * rh
    P <- c(P, sprintf('<rect x="20" y="%.1f" width="%.1f" height="%.1f" fill="%s" stroke="#D5DDE0"/>', y, Lw + Iw + mw, rh, if (i %% 2) "#FFFFFF" else "#F7FAFA"),
      rv3_tspans(rv3_wrap(rv4_t(wh$label_text[i]), 36, 2), 28, y + if (nchar(rv4_t(wh$label_text[i])) > 36) 14 else 21, 13, 12, RV3_INK, "600", "start"),
      rv4_svgtxt(20 + Lw + Iw / 2, y + 22, format(imp[i]), 14, "#2E86C1", "800")) }
  P <- c(P, '</g>')
  # relationship matrix
  P <- c(P, '<g data-anim-step="3">')
  for (i in seq_len(nW)) for (j in seq_len(nH)) { v <- M[i, j]; if (v == 0) next; x <- cxj(j); y <- yM + (i - .5) * rh
    P <- c(P, switch(as.character(v), "9" = sprintf('<circle cx="%.1f" cy="%.1f" r="9" fill="%s"/>', x, y, RV3_INK),
      "3" = sprintf('<circle cx="%.1f" cy="%.1f" r="8" fill="#fff" stroke="%s" stroke-width="2.5"/>', x, y, RV3_INK),
      sprintf('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#fff" stroke="%s" stroke-width="2.2"/>', x, y - 8, x + 8, y + 7, x - 8, y + 7, RV3_INK))) }
  P <- c(P, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="none" stroke="%s" stroke-width="2"/>', 20, yD, Lw + Iw + mw, yB - yD, RV3_INK), '</g>')
  # right wall: competitive assessment (1-5) - one line per competitor down the rows
  cx0 <- mx + mw + 30; ccol <- c("#008A82", "#C0392B", "#8E44AD", "#E67E22", "#2E86C1")
  P <- c(P, '<g data-anim-step="4">', sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#002C3C"/>', cx0, yD, Cw, dirH), rv4_svgtxt(cx0 + Cw / 2, yD + 20, "Competitive assessment (1-5, 5 = best)", 11.5, "#fff", "800"))
  X5 <- function(v) cx0 + 18 + (v - 1) / 4 * (Cw - 36)
  for (i in seq_len(nW)) { y <- yM + (i - 1) * rh; P <- c(P, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" stroke="#D5DDE0"/>', cx0, y, Cw, rh, if (i %% 2) "#FFFFFF" else "#F7FAFA")) }
  for (k in seq_along(comps)) { pts <- vapply(seq_len(nW), function(i) if (length(rat[[i]]) >= k) sprintf("%.1f,%.1f", X5(min(5, max(1, rat[[i]][k]))), yM + (i - .5) * rh) else "", "")
    pts <- pts[nzchar(pts)]; if (!length(pts)) next
    P <- c(P, sprintf('<polyline points="%s" fill="none" stroke="%s" stroke-width="2" stroke-opacity="0.8"/>', paste(pts, collapse = " "), ccol[(k - 1) %% 5 + 1]),
      paste(vapply(pts, function(p) { xy <- as.numeric(strsplit(p, ",")[[1]]); sprintf('<circle cx="%.1f" cy="%.1f" r="5" fill="%s"/>', xy[1], xy[2], ccol[(k - 1) %% 5 + 1]) }, ""), collapse = "")) }
  P <- c(P, paste(vapply(1:5, function(v) rv4_svgtxt(X5(v), yB + 14, v, 10.5, RV3_MUTED), ""), collapse = ""),
    paste(vapply(seq_along(comps), function(k) paste0(sprintf('<circle cx="%.1f" cy="%.1f" r="5" fill="%s"/>', cx0 + 8, yB + 30 + (k - 1) * 16, ccol[(k - 1) %% 5 + 1]), rv4_svgtxt(cx0 + 18, yB + 34 + (k - 1) * 16, comps[k], 11.5, RV3_INK, if (k == 1) "800" else "400", "start")), ""), collapse = ""), '</g>')
  # basement: target, difficulty, technical importance, relative weight, priority
  P <- c(P, '<g data-anim-step="6">')
  for (r in seq_along(bRows)) { y <- yB + (r - 1) * bH
    P <- c(P, sprintf('<rect x="20" y="%.1f" width="%.1f" height="%.1f" fill="%s" stroke="#D5DDE0"/>', y, Lw + Iw, bH, if (r >= 3) "#E8F1F6" else "#F4F6F7"), rv4_svgtxt(30, y + 17, bRows[r], 12, RV3_INK, "700", "start"))
    for (j in seq_len(nH)) { x <- cxj(j); v <- switch(r, tgt[j], if (is.na(dif[j])) "" else format(dif[j]), rv3_fmt(ti[j]), rv3_pct(rel[j], 0), paste0("#", rk[j]))
      top <- rk[j] <= 3
      P <- c(P, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" stroke="#D5DDE0"/>', mx + (j - 1) * cs, y, cs, bH, if (r == 5 && top) "#008A82" else if (r >= 3) "#F4FAF9" else "#FFFFFF"),
        rv4_svgtxt(x, y + 17, substr(v, 1, 8), if (r == 1) 10 else 11.5, if (r == 5 && top) "#fff" else RV3_INK, if (r >= 3) "800" else "400")) } }
  P <- c(P, '</g>')
  caps <- c("Customer requirements and their importance", "Technical requirements and the direction of improvement", "How strongly each HOW serves each WHAT (9 / 3 / 1)",
            "Competitive assessment", "Correlations between the HOWs (the roof)", "Targets and the priority worked out by the app")
  svg <- rv3_svg(W, H, paste(P, collapse = ""), rv3_anim_caps(caps))
  leg <- paste0('<div style="display:flex;gap:18px;flex-wrap:wrap;font-size:12.5px;color:', RV3_INK, ';margin-top:8px;">',
    '<span><b style="font-size:15px;">\u25CF</b> strong (9)</span><span><b style="font-size:15px;">\u25CB</b> medium (3)</span><span><b style="font-size:14px;">\u25B3</b> weak (1)</span>',
    '<span style="color:#1E8449;"><b>++ / +</b> help each other</span><span style="color:#C0392B;"><b>- / --</b> conflict (trade-off)</span>',
    '<span><b style="color:#1E8449;">\u25B2</b> more is better \u00B7 <b style="color:#C0392B;">\u25BC</b> less is better \u00B7 <b style="color:#2E86C1;">\u25CE</b> hit the target</span></div>')
  o <- order(-ti); top <- o[seq_len(min(3, nH))]
  conf <- names(cor)[vapply(cor, function(s) grepl("-", s), TRUE)]
  note <- rv3_note(paste0('Computed by the app: technical importance = \u03A3 (customer importance \u00D7 relationship 9/3/1). Top priorities: <b>',
    rv4_e(paste(vapply(top, function(j) sprintf("%s (%s)", rv4_t(hw$label_text[j]), rv3_pct(rel[j], 0)), ""), collapse = ", ")), '</b>.',
    if (length(conf)) paste0(' Trade-offs to resolve (negative correlations): ', rv4_e(paste(vapply(conf, function(k) { ab <- as.integer(strsplit(k, " ")[[1]]); paste(rv4_t(hw$label_text[ab[1]]), "vs", rv4_t(hw$label_text[ab[2]])) }, ""), collapse = "; ")), '.') else "",
    if (any(rowSums(M) == 0)) paste0(' No HOW serves: ', rv4_e(paste(vapply(which(rowSums(M) == 0), function(i) rv4_t(wh$label_text[i]), ""), collapse = "; ")), '.') else ""))
  paste0(svg, leg, note)
}

# =====================================================================================================================
# 2. GAGE R&R (AIAG average and range method)
# =====================================================================================================================
RV4S_K1 <- c(`2` = 0.8862, `3` = 0.5908); RV4S_K2 <- c(`2` = 0.7071, `3` = 0.5231)
RV4S_K3 <- c(`2` = 0.7071, `3` = 0.5231, `4` = 0.4467, `5` = 0.4030, `6` = 0.3742, `7` = 0.3534, `8` = 0.3375, `9` = 0.3249, `10` = 0.3146)
RV4S_D4 <- c(`2` = 3.267, `3` = 2.574); RV4S_A2 <- c(`2` = 1.880, `3` = 1.023)
rv4s_gage <- function(df) {
  m <- rv4_rows(df, c("measurement", "reading"))
  if (nrow(m) < 6) return(NULL)
  op <- vapply(seq_len(nrow(m)), function(i) rv4_t(m$series_name[i]), ""); pt <- vapply(seq_len(nrow(m)), function(i) rv4_n(m$grid_col[i]), 0)
  tr <- lapply(seq_len(nrow(m)), function(i) rv4s_nums(m$items_packed[i]))
  ok <- nzchar(op) & !is.na(pt) & vapply(tr, length, 0L) >= 2; if (sum(ok) < 6) return(NULL)
  op <- op[ok]; pt <- pt[ok]; tr <- tr[ok]; r <- min(3, min(vapply(tr, length, 0L))); tr <- lapply(tr, function(v) v[seq_len(r)])
  ops <- unique(op); parts <- sort(unique(pt)); o <- length(ops); p <- length(parts)
  if (o < 2 || o > 3 || p < 2 || p > 10) return(NULL)
  rng <- vapply(tr, function(v) diff(range(v)), 0); mn <- vapply(tr, mean, 0)
  Rbar <- tapply(rng, factor(op, levels = ops), mean); Rbb <- mean(Rbar)
  Xop <- tapply(mn, factor(op, levels = ops), mean); Xdiff <- diff(range(Xop)); Xp <- tapply(mn, factor(pt, levels = parts), mean); Rp <- diff(range(Xp))
  EV <- Rbb * RV4S_K1[[as.character(r)]]; AV2 <- (Xdiff * RV4S_K2[[as.character(o)]])^2 - EV^2 / (p * r); AV <- sqrt(max(0, AV2))
  GRR <- sqrt(EV^2 + AV^2); PV <- Rp * RV4S_K3[[as.character(p)]]; TV <- sqrt(GRR^2 + PV^2); ndc <- floor(1.41 * PV / GRR)
  pct <- c(GRR = GRR, Repeatability = EV, Reproducibility = AV, `Part-to-part` = PV) / TV
  contrib <- pct^2
  lsl <- rv4_n(rv3_tf(df, "axis_min")); usl <- rv4_n(rv3_tf(df, "axis_max")); tolpct <- if (!is.na(lsl) && !is.na(usl) && usl > lsl) 6 * GRR / (usl - lsl) else NA
  verdict <- if (pct[["GRR"]] < .10) c("Acceptable", "#1E8449") else if (pct[["GRR"]] <= .30) c("Conditionally acceptable", "#D4AC0D") else c("Not acceptable", "#C0392B")
  unit <- rv3_tf(df, "unit_label"); metric <- rv3_tf(df, "metric_name")
  OC <- c("#2E86C1", "#E67E22", "#27AE60")
  pw <- 560; ph <- 250; gap <- 40; W <- 2 * pw + gap + 40; H <- 3 * (ph + 52) + 20
  panel <- function(k, title, x0, y0, inner) sprintf('<g data-anim-step="%d"><rect x="%.1f" y="%.1f" width="%d" height="%d" rx="8" fill="#fff" stroke="#D5E3E2"/>%s%s</g>', k, x0, y0, pw, ph + 40, rv4_svgtxt(x0 + 12, y0 + 22, title, 13.5, RV3_INK, "800", "start"), inner)
  frame <- function(x0, y0, xs, ys, yl) { L <- x0 + 56; R <- x0 + pw - 14; Tp <- y0 + 38; B <- y0 + ph + 4
    yr <- range(ys, na.rm = TRUE); if (diff(yr) == 0) yr <- yr + c(-1, 1); yr <- yr + c(-1, 1) * diff(yr) * .08
    list(X = function(i) L + (i - .5) / xs * (R - L), Y = function(v) B - (v - yr[1]) / diff(yr) * (B - Tp), L = L, R = R, Tp = Tp, B = B,
         ax = paste0(sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s"/><line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s"/>', L, B, R, B, RV3_INK, L, Tp, L, B, RV3_INK),
                     paste(vapply(pretty(yr, 4), function(t) if (t < yr[1] || t > yr[2]) "" else rv4_svgtxt(L - 6, B - (t - yr[1]) / diff(yr) * (B - Tp) + 4, format(t), 10.5, RV3_MUTED, "400", "end"), ""), collapse = ""),
                     if (nzchar(yl)) sprintf('<text transform="translate(%.1f,%.1f) rotate(-90)" text-anchor="middle" font-family="%s" font-size="11" fill="%s">%s</text>', x0 + 14, (Tp + B) / 2, RV3_FONT, RV3_MUTED, rv4_e(yl)) else "")) }
  hline <- function(f, v, col, lab) sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-dasharray="6 4"/>%s', f$L, f$Y(v), f$R, f$Y(v), col, rv4_svgtxt(f$R - 2, f$Y(v) - 4, lab, 10, col, "700", "end"))
  # 1 components of variation
  x0 <- 20; y0 <- 10; f <- frame(x0, y0, 4, c(0, 100, max(100 * pct)), "%")
  bars <- character(0); nm <- names(pct)
  for (i in 1:4) { xc <- f$X(i); bars <- c(bars, sprintf('<rect x="%.1f" y="%.1f" width="34" height="%.1f" fill="#2E86C1"/>', xc - 36, f$Y(100 * pct[[i]]), f$B - f$Y(100 * pct[[i]])),
    sprintf('<rect x="%.1f" y="%.1f" width="34" height="%.1f" fill="#E67E22"/>', xc + 2, f$Y(100 * contrib[[i]]), f$B - f$Y(100 * contrib[[i]])),
    rv4_svgtxt(xc - 19, f$Y(100 * pct[[i]]) - 4, sprintf("%.0f%%", 100 * pct[[i]]), 10.5, "#2E86C1", "700"), rv4_svgtxt(xc + 19, f$Y(100 * contrib[[i]]) - 4, sprintf("%.0f%%", 100 * contrib[[i]]), 10.5, "#E67E22", "700"),
    rv4_svgtxt(xc, f$B + 16, nm[i], 11.5, RV3_INK, "700")) }
  p1 <- panel(1, "Components of variation  (\u25A0 % study variation  \u25A0 % contribution)", x0, y0, paste0(f$ax, hline(f, 10, "#1E8449", "10%"), hline(f, 30, "#C0392B", "30%"), paste(bars, collapse = "")))
  # 2 R chart by operator
  x1 <- x0 + pw + gap; nn <- o * p; f2 <- frame(x1, y0, nn, c(0, rng, RV4S_D4[[as.character(r)]] * Rbb), "Range")
  pts <- character(0); k <- 0; for (a in seq_along(ops)) { idx <- which(op == ops[a]); idx <- idx[order(pt[idx])]; xs <- f2$X(k + seq_along(idx)); k <- k + length(idx)
    pts <- c(pts, sprintf('<polyline points="%s" fill="none" stroke="%s" stroke-width="2"/>', paste(sprintf("%.1f,%.1f", xs, f2$Y(rng[idx])), collapse = " "), OC[a]),
      paste(sprintf('<circle cx="%.1f" cy="%.1f" r="3.5" fill="%s"/>', xs, f2$Y(rng[idx]), ifelse(rng[idx] > RV4S_D4[[as.character(r)]] * Rbb, "#C0392B", OC[a])), collapse = ""),
      rv4_svgtxt(mean(xs), f2$Tp + 4, ops[a], 11, OC[a], "800")) }
  p2 <- panel(2, "R chart by operator (repeatability: points should stay under UCL)", x1, y0, paste0(f2$ax, hline(f2, Rbb, RV3_INK, sprintf("R\u0304 = %.3g", Rbb)), hline(f2, RV4S_D4[[as.character(r)]] * Rbb, "#C0392B", "UCL"), paste(pts, collapse = "")))
  # 3 X-bar chart by operator
  Xbb <- mean(mn); A2 <- RV4S_A2[[as.character(r)]]; y1 <- y0 + ph + 52; f3 <- frame(x0, y1, nn, c(mn, Xbb + A2 * Rbb, Xbb - A2 * Rbb), metric)
  pts <- character(0); k <- 0; out <- 0; for (a in seq_along(ops)) { idx <- which(op == ops[a]); idx <- idx[order(pt[idx])]; xs <- f3$X(k + seq_along(idx)); k <- k + length(idx)
    outside <- abs(mn[idx] - Xbb) > A2 * Rbb; out <- out + sum(outside)
    pts <- c(pts, sprintf('<polyline points="%s" fill="none" stroke="%s" stroke-width="2"/>', paste(sprintf("%.1f,%.1f", xs, f3$Y(mn[idx])), collapse = " "), OC[a]),
      paste(sprintf('<circle cx="%.1f" cy="%.1f" r="3.5" fill="%s"/>', xs, f3$Y(mn[idx]), OC[a]), collapse = ""), rv4_svgtxt(mean(xs), f3$Tp + 4, ops[a], 11, OC[a], "800")) }
  p3 <- panel(3, sprintf("X\u0304 chart by operator (%.0f%% of points outside the limits: more is better here)", 100 * out / nn), x0, y1,
              paste0(f3$ax, hline(f3, Xbb + A2 * Rbb, "#C0392B", "UCL"), hline(f3, Xbb, RV3_INK, ""), hline(f3, Xbb - A2 * Rbb, "#C0392B", "LCL"), paste(pts, collapse = "")))
  # 4 readings by part
  allv <- unlist(tr); f4 <- frame(x1, y1, p, allv, metric); pts <- character(0)
  for (q in seq_len(p)) { idx <- which(pt == parts[q]); v <- unlist(tr[idx]); pts <- c(pts, paste(sprintf('<circle cx="%.1f" cy="%.1f" r="3" fill="#7F8C8D" fill-opacity="0.7"/>', f4$X(q), f4$Y(v)), collapse = ""), rv4_svgtxt(f4$X(q), f4$B + 15, parts[q], 10.5, RV3_MUTED)) }
  pts <- c(pts, sprintf('<polyline points="%s" fill="none" stroke="%s" stroke-width="2.5"/>', paste(sprintf("%.1f,%.1f", f4$X(seq_len(p)), f4$Y(Xp)), collapse = " "), RV3_INK))
  p4 <- panel(4, "Readings by part (the parts should differ clearly)", x1, y1, paste0(f4$ax, paste(pts, collapse = "")))
  # 5 readings by operator
  y2 <- y1 + ph + 52; f5 <- frame(x0, y2, o, allv, metric); pts <- character(0)
  for (a in seq_along(ops)) { v <- unlist(tr[op == ops[a]]); q <- stats::quantile(v, c(.25, .5, .75)); xc <- f5$X(a)
    pts <- c(pts, sprintf('<rect x="%.1f" y="%.1f" width="60" height="%.1f" fill="%s" fill-opacity="0.25" stroke="%s"/><line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="3"/>', xc - 30, f5$Y(q[3]), f5$Y(q[1]) - f5$Y(q[3]), OC[a], OC[a], xc - 30, f5$Y(q[2]), xc + 30, f5$Y(q[2]), OC[a]),
      sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s"/>', xc, f5$Y(min(v)), xc, f5$Y(max(v)), OC[a]), rv4_svgtxt(xc, f5$B + 15, ops[a], 11.5, OC[a], "800")) }
  pts <- c(pts, sprintf('<polyline points="%s" fill="none" stroke="%s" stroke-width="2" stroke-dasharray="5 4"/>', paste(sprintf("%.1f,%.1f", f5$X(seq_len(o)), f5$Y(Xop)), collapse = " "), RV3_INK))
  p5 <- panel(5, "Readings by operator (the boxes should line up)", x0, y2, paste0(f5$ax, paste(pts, collapse = "")))
  # 6 interaction
  f6 <- frame(x1, y2, p, mn, metric); pts <- character(0)
  for (a in seq_along(ops)) { v <- vapply(parts, function(q) mean(mn[op == ops[a] & pt == q]), 0)
    pts <- c(pts, sprintf('<polyline points="%s" fill="none" stroke="%s" stroke-width="2.2"/>', paste(sprintf("%.1f,%.1f", f6$X(seq_len(p)), f6$Y(v)), collapse = " "), OC[a]),
      paste(sprintf('<circle cx="%.1f" cy="%.1f" r="3.5" fill="%s"/>', f6$X(seq_len(p)), f6$Y(v), OC[a]), collapse = ""), rv4_svgtxt(f6$R - 4, f6$Tp + 4 + 14 * (a - 1), ops[a], 11, OC[a], "800", "end")) }
  pts <- c(pts, paste(vapply(seq_len(p), function(q) rv4_svgtxt(f6$X(q), f6$B + 15, parts[q], 10.5, RV3_MUTED), ""), collapse = ""))
  p6 <- panel(6, "Operator \u00D7 part interaction (lines should run parallel)", x1, y2, paste0(f6$ax, paste(pts, collapse = "")))
  caps <- c("Components of variation", "Range chart by operator", "Average chart by operator", "Readings by part", "Readings by operator", "Operator by part interaction")
  svg <- rv3_svg(W, H, paste0(p1, p2, p3, p4, p5, p6), rv3_anim_caps(caps))
  kp <- rv4_kpis(list(c("% Gage R&R (of study variation)", rv3_pct(pct[["GRR"]], 1), verdict[1], verdict[2]), c("Number of distinct categories", ndc, if (ndc >= 5) "5 or more: adequate" else "under 5: too coarse", if (ndc >= 5) "#1E8449" else "#C0392B"),
    c("% of tolerance", if (is.na(tolpct)) "-" else rv3_pct(tolpct, 1), if (is.na(tolpct)) "no specification limits given" else sprintf("6 \u00D7 GRR / (%s - %s)", format(usl), format(lsl))),
    c("Study", sprintf("%d \u00D7 %d \u00D7 %d", o, p, r), "operators \u00D7 parts \u00D7 trials")))
  tbl <- rv3_table(c("Source", "Std dev", "% study variation", "% contribution"), lapply(1:4, function(i) c(paste0('<b>', nm[i], '</b>'), formatC(c(GRR, EV, AV, PV)[i], format = "g", digits = 4), rv3_pct(pct[[i]], 1), rv3_pct(contrib[[i]], 1))), c("34%", "22%", "22%", "22%"))
  paste0(svg, kp, tbl, rv3_note(paste0('Computed by the app with the AIAG average-and-range method (K1, K2, K3 constants for ', r, ' trials, ', o, ' operators, ', p, ' parts). Guide: under 10% acceptable, 10-30% may be acceptable for the application, over 30% the measurement system needs improvement; ndc should be 5 or more.')))
}

# =====================================================================================================================
# 3. FMEA worksheet (PFMEA)
# =====================================================================================================================
rv4s_ap <- function(S, O, D) { if (any(is.na(c(S, O, D)))) return("-")
  if ((S >= 9 && (O >= 4 || (O >= 2 && D >= 7))) || (S >= 7 && O >= 6) || (S >= 7 && O >= 4 && D >= 5)) "H" else if ((S >= 7 && O >= 2) || (S >= 4 && O >= 6) || (S >= 4 && O >= 4 && D >= 7) || (S >= 9)) "M" else "L" }
rv4s_fmea <- function(df) {
  f <- rv3_ord(rv4_rows(df, c("failure_mode", "table_cell", "mode")))
  S <- vapply(seq_len(nrow(f)), function(i) rv4_n(f$severity[i]), 0); O <- vapply(seq_len(nrow(f)), function(i) rv4_n(f$occurrence[i]), 0); D <- vapply(seq_len(nrow(f)), function(i) rv4_n(f$detection[i]), 0)
  ok <- !is.na(S) & !is.na(O) & !is.na(D); if (sum(ok) < 2) return(NULL)
  f <- f[ok, , drop = FALSE]; S <- S[ok]; O <- O[ok]; D <- D[ok]; RPN <- S * O * D; n <- nrow(f)
  APc <- c(H = "#C0392B", M = "#E67E22", L = "#27AE60", "-" = "#95A5A6")
  heat <- function(v, hi) sprintf('<span style="display:inline-block;min-width:30px;padding:2px 6px;border-radius:5px;font-weight:800;color:#fff;background:%s;">%s</span>', if (v >= hi[1]) "#C0392B" else if (v >= hi[2]) "#E67E22" else "#27AE60", v)
  th <- function(t, w, bg = RV3_INK, rs = 1, csn = 1) sprintf('<th rowspan="%d" colspan="%d" style="background:%s;color:#fff;padding:6px 6px;font-size:11.5px;text-align:center;border:1px solid #fff;width:%s;">%s</th>', rs, csn, bg, w, t)
  td <- function(x, al = "left", bg = "#fff") sprintf('<td style="padding:6px 6px;border:1px solid #D5DDE0;font-size:12px;color:%s;vertical-align:top;text-align:%s;background:%s;">%s</td>', RV3_INK, al, bg, x)
  rows <- character(0); after <- list()
  for (i in seq_len(n)) { it <- rv2_items(f$items_packed[i]); cz <- rv4_t(rv2_col(f, "series_name")[i]); causes <- if (nzchar(cz)) cz else paste(it[!grepl("^\\s*(prevention|detection|action|owner|after|result)\\s*:", it, ignore.case = TRUE)], collapse = "; ")
    pv <- rv4s_tagged(it, "prevention"); dv <- rv4s_tagged(it, "detection"); ac <- rv4s_tagged(it, "action"); ow <- rv4s_tagged(it, "owner")
    af <- rv4_n(strsplit(rv4s_tagged(it, "after"), "[/ ,]+")[[1]]); af <- af[!is.na(af)]; after[[i]] <- if (length(af) == 3) af else NULL
    ap <- rv4s_ap(S[i], O[i], D[i]); bg <- if (i %% 2) "#FFFFFF" else "#F7FAFA"
    rows <- c(rows, sprintf('<tr data-anim-step="%d">', i + 1), td(rv4_e(rv4_t(rv2_col(f, "metric_name")[i])), bg = bg), td(paste0('<b>', rv4_e(rv4_t(f$label_text[i])), '</b>'), bg = bg), td(rv4_e(rv4_t(f$sub_text[i])), bg = bg),
      td(heat(S[i], c(9, 7)), "center", bg), td(rv4_e(causes), bg = bg), td(heat(O[i], c(7, 4)), "center", bg), td(rv4_e(pv), bg = bg), td(rv4_e(dv), bg = bg), td(heat(D[i], c(7, 4)), "center", bg),
      td(heat(RPN[i], c(200, 100)), "center", bg), td(sprintf('<span style="display:inline-block;width:24px;height:24px;border-radius:12px;background:%s;color:#fff;font-weight:800;text-align:center;line-height:24px;">%s</span>', APc[[ap]], ap), "center", bg),
      td(rv4_e(ac), bg = bg), td(rv4_e(ow), bg = bg),
      if (length(af) == 3) paste0(td(af[1], "center", bg), td(af[2], "center", bg), td(af[3], "center", bg), td(sprintf('<b style="color:%s;">%d</b>', if (prod(af) >= 200) "#C0392B" else if (prod(af) >= 100) "#E67E22" else "#1E8449", as.integer(prod(af))), "center", bg)) else paste(rep(td("", bg = bg), 4), collapse = ""), '</tr>') }
  head <- paste0('<tr data-anim-step="1">', th("Process step / function", "9%", rs = 2), th("Potential failure mode", "10%", rs = 2), th("Potential effect(s)", "10%", rs = 2), th("S", "3.5%", rs = 2),
    th("Potential cause(s)", "9%", rs = 2), th("O", "3.5%", rs = 2), th("Current controls", "16%", "#34495E", csn = 2), th("D", "3.5%", rs = 2), th("RPN", "4.5%", rs = 2), th("AP", "3.5%", rs = 2),
    th("Recommended action", "10%", rs = 2), th("Owner / date", "7%", rs = 2), th("Action results", "14%", "#1E8449", csn = 4), '</tr><tr>',
    th("Prevention", "8%", "#34495E"), th("Detection", "8%", "#34495E"), th("S", "3%", "#1E8449"), th("O", "3%", "#1E8449"), th("D", "3%", "#1E8449"), th("RPN", "5%", "#1E8449"), '</tr>')
  tbl <- paste0('<div style="overflow-x:auto;"><table data-no-colwidth="1" style="width:100%;min-width:1100px;border-collapse:collapse;table-layout:fixed;white-space:normal;overflow-wrap:anywhere;"><thead>', head, '</thead><tbody>', paste(rows, collapse = ""), '</tbody></table></div>')
  o <- order(-RPN); W <- 1100; bh <- 22; H <- 40 + n * (bh + 6)
  bars <- paste(vapply(seq_along(o), function(k) { i <- o[k]; w <- RPN[i] / max(RPN) * 700; y <- 30 + (k - 1) * (bh + 6)
    paste0(rv4_svgtxt(300, y + 15, substr(rv4_t(f$label_text[i]), 1, 44), 12, RV3_INK, "600", "end"), sprintf('<rect x="310" y="%.1f" width="%.1f" height="%d" rx="4" fill="%s"/>', y, w, bh, if (RPN[i] >= 200) "#C0392B" else if (RPN[i] >= 100) "#E67E22" else "#27AE60"),
           rv4_svgtxt(316 + w, y + 15, RPN[i], 12, RV3_INK, "800", "start")) }, ""), collapse = "")
  par <- sprintf('<div style="margin-top:12px;"><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" style="width:85%%;height:auto;display:block;margin:0 auto;">%s%s</svg></div>', W, H, rv4_svgtxt(20, 18, "Risk priority (RPN = S \u00D7 O \u00D7 D, computed by the app)", 13, RV3_INK, "800", "start"), bars)
  paste0('<div data-anim-caps="', htmltools::htmlEscape(as.character(jsonlite::toJSON(c("The FMEA worksheet", vapply(seq_len(n), function(i) rv4_t(f$label_text[i]), "")))), attribute = TRUE), '">', tbl, '</div>', par,
         rv3_note(sprintf('RPN and the action priority (AP, after AIAG-VDA 2019, simplified: H = act now, M = should act, L = could act) are computed by the app. Highest risk: <b>%s</b> (RPN %d). %d of %d failure modes have action results.',
                          rv4_e(rv4_t(f$label_text[o[1]])), RPN[o[1]], sum(!vapply(after, is.null, TRUE)), n)))
}

# =====================================================================================================================
# 4. SMED changeover timeline
# =====================================================================================================================
rv4s_smed <- function(df) {
  a <- rv3_ord(rv4_rows(df, c("activity", "step")))
  if (nrow(a) < 3) return(NULL)
  d0 <- vapply(seq_len(nrow(a)), function(i) rv4_n(a$value_numeric[i]), 0); d1 <- vapply(seq_len(nrow(a)), function(i) rv4_n(a$axis_max[i]), 0)
  if (sum(!is.na(d0)) < 3) return(NULL); d0[is.na(d0)] <- 0
  c0 <- ifelse(grepl("^ext", rv4_role(a)), "external", "internal")
  c1 <- tolower(vapply(seq_len(nrow(a)), function(i) rv4_t(rv2_col(a, "quadrant_position")[i]), "")); c1 <- ifelse(grepl("^elim", c1), "eliminated", ifelse(grepl("^ext", c1), "external", ifelse(grepl("^int", c1), "internal", c0)))
  d1 <- ifelse(is.na(d1), d0, d1); d1[c1 == "eliminated"] <- 0
  unit <- rv3_tf(df, "unit_label"); if (!nzchar(unit)) unit <- "min"
  CI <- c(internal = "#C0392B", external = "#27AE60", eliminated = "#BDC3C7")
  ci0 <- sum(d0[c0 == "internal"]); ci1 <- sum(d1[c1 == "internal"])
  W <- 1160; L <- 260; R <- W - 30; scale <- (R - L) / max(1, sum(d0), sum(d0[c0 == "internal"]) * 1.05)
  lane <- function(title, cls, dur, y0, k) { yi <- y0 + 30; ye <- y0 + 30 + 48
    out <- c(sprintf('<g data-anim-step="%d">', k), rv4_svgtxt(20, y0 + 16, title, 15, RV3_INK, "800", "start"),
      rv4_svgtxt(L - 12, yi + 22, "Machine stopped (internal)", 12, "#C0392B", "700", "end"), rv4_svgtxt(L - 12, ye + 22, "Machine running (external)", 12, "#1E8449", "700", "end"),
      sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="38" fill="#FDEDEC"/><rect x="%.1f" y="%.1f" width="%.1f" height="38" fill="#E9F7EF"/>', L, yi, R - L, L, ye, R - L))
    xi <- L; xe <- L
    for (i in seq_along(dur)) { if (dur[i] <= 0 && cls[i] != "eliminated") next; w <- max(2, dur[i] * scale)
      if (cls[i] == "internal") { out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="38" fill="%s" stroke="#fff" stroke-width="1.5"/>', xi, yi, w, CI[["internal"]]), if (w > 26) rv4_svgtxt(xi + w / 2, yi + 24, i, 12, "#fff", "800") else ""); xi <- xi + w }
      else if (cls[i] == "external") { out <- c(out, sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="38" fill="%s" stroke="#fff" stroke-width="1.5"/>', xe, ye, w, CI[["external"]]), if (w > 26) rv4_svgtxt(xe + w / 2, ye + 24, i, 12, "#fff", "800") else ""); xe <- xe + w } }
    tot <- sum(dur[cls == "internal"])
    c(out, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="2"/>', xi, yi - 6, xi, yi + 44, RV3_INK), rv4_svgtxt(xi + 6, yi - 8, sprintf("changeover = %s %s", rv3_fmt(tot, 1), unit), 13, RV3_INK, "800", "start"), '</g>') }
  H <- 2 * 150 + 40
  ticks <- pretty(c(0, (R - L) / scale), 8); ax <- paste(vapply(ticks, function(t) if (L + t * scale > R) "" else paste0(sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="#D5DDE0"/>', L + t * scale, 40, L + t * scale, H - 20), rv4_svgtxt(L + t * scale, H - 6, paste(t, unit), 10.5, RV3_MUTED)), ""), collapse = "")
  svg <- rv3_svg(W, H, paste0(ax, paste(lane("Before (current changeover)", c0, d0, 10, 1), collapse = ""), paste(lane("After SMED (separate \u2192 convert \u2192 streamline)", c1, d1, 165, 2), collapse = "")),
                 rv3_anim_caps(c(sprintf("Before: %s %s of machine stoppage", rv3_fmt(ci0, 1), unit), sprintf("After: %s %s", rv3_fmt(ci1, 1), unit))))
  red <- if (ci0 > 0) 1 - ci1 / ci0 else NA
  kp <- rv4_kpis(list(c("Changeover before", paste(rv3_fmt(ci0, 1), unit), "internal time"), c("Changeover after", paste(rv3_fmt(ci1, 1), unit), "internal time", "#1E8449"),
    c("Reduction", rv3_pct(red, 0), "of machine stoppage", if (!is.na(red) && red >= .5) "#1E8449" else RV3_INK), c("Moved outside / removed", sprintf("%d / %d", sum(c0 == "internal" & c1 == "external"), sum(c1 == "eliminated")), "converted / eliminated steps")))
  chg <- function(i) if (c1[i] == "eliminated") "Eliminated" else if (c0[i] == "internal" && c1[i] == "external") "Converted to external" else if (d1[i] < d0[i]) "Streamlined" else "Kept"
  rows <- lapply(seq_len(nrow(a)), function(i) c(i, paste0('<b>', rv4_e(rv4_t(a$label_text[i])), '</b>'), rv3_chip(c0[i], CI[[c0[i]]]), rv3_fmt(d0[i], 1), rv3_chip(c1[i], CI[[c1[i]]]), rv3_fmt(d1[i], 1), chg(i), rv4_e(rv4_t(a$sub_text[i]))))
  paste0(svg, kp, rv3_table(c("#", "Activity", "Before", unit, "After", unit, "SMED step", "How"), rows, c("4%", "20%", "10%", "6%", "10%", "6%", "14%", "30%")))
}

# =====================================================================================================================
# 5. CHAKU-CHAKU U-CELL
# =====================================================================================================================
rv4s_chaku <- function(df) {
  s <- rv3_ord(rv4_rows(df, c("station", "machine")))
  if (nrow(s) < 3) return(NULL); n <- min(10, nrow(s)); s <- s[seq_len(n), , drop = FALSE]
  mt <- vapply(seq_len(n), function(i) rv4_n(s$value_numeric[i]), 0); man <- vapply(seq_len(n), function(i) rv4_n(s$axis_min[i]), 0); wk <- vapply(seq_len(n), function(i) rv4_n(s$axis_max[i]), 0)
  if (sum(!is.na(man)) < 2) return(NULL); man[is.na(man)] <- 0; wk[is.na(wk)] <- 2; mt[is.na(mt)] <- 0
  takt <- rv4_n(rv3_tf(df, "value_numeric")); unit <- rv3_tf(df, "unit_label"); if (!nzchar(unit)) unit <- "s"
  loop <- sum(man) + sum(wk)
  # U layout: left side down, across the bottom, right side up
  nl <- ceiling(n / 3); nb <- max(1, n - 2 * nl); nr <- n - nl - nb
  W <- 1000; H <- 640; bw <- 170; bh <- 86; pos <- list()
  for (i in seq_len(nl)) pos[[i]] <- c(110, 60 + (i - 1) * 150)
  for (i in seq_len(nb)) pos[[nl + i]] <- c(110 + i * (W - 220) / (nb + 1), 60 + nl * 150)
  for (i in seq_len(nr)) pos[[nl + nb + i]] <- c(W - 110, 60 + (nl - i) * 150)
  H <- 60 + nl * 150 + bh + 40
  ctr <- lapply(pos, function(p) c(p[1], p[2] + bh / 2))
  inner <- lapply(seq_len(n), function(i) { p <- pos[[i]]; side <- if (i <= nl) "L" else if (i <= nl + nb) "B" else "R"
    switch(side, L = c(p[1] + bw / 2 + 34, p[2] + bh / 2), B = c(p[1], p[2] - 34), R = c(p[1] - bw / 2 - 34, p[2] + bh / 2)) })
  P <- c('<defs>', rv3_arrow_defs("ckA", "#8E44AD"), rv3_arrow_defs("ckB", RV3_INK), '</defs>')
  # the operator's walking loop
  path <- paste(vapply(seq_len(n), function(i) sprintf("%s%.1f,%.1f", if (i == 1) "M" else "L", inner[[i]][1], inner[[i]][2]), ""), collapse = " ")
  P <- c(P, sprintf('<g data-anim-step="%d"><path d="%s Z" fill="none" stroke="#8E44AD" stroke-width="3" stroke-dasharray="10 7" marker-mid="url(#ckA)" marker-end="url(#ckA)"/>', n + 1, path),
    rv4_svgtxt(W / 2, (60 + H - 60) / 2, sprintf("Operator loop: %s %s", rv3_fmt(loop, 0), unit), 16, "#8E44AD", "800"),
    if (!is.na(takt)) rv4_svgtxt(W / 2, (60 + H - 60) / 2 + 22, sprintf("takt time %s %s - %s", rv3_fmt(takt, 0), unit, if (loop <= takt) "one operator keeps up" else sprintf("needs %d operators", ceiling(loop / takt))), 13, if (loop <= takt) "#1E8449" else "#C0392B", "700") else "", '</g>')
  for (i in seq_len(n)) { p <- pos[[i]]; late <- !is.na(takt) && mt[i] > takt
    P <- c(P, sprintf('<g data-anim-step="%d"><rect x="%.1f" y="%.1f" width="%d" height="%d" rx="10" fill="#fff" stroke="%s" stroke-width="2.5"/>', i, p[1] - bw / 2, p[2], bw, bh, if (late) "#C0392B" else "#2E86C1"),
      sprintf('<rect x="%.1f" y="%.1f" width="%d" height="24" rx="10" fill="%s"/>', p[1] - bw / 2, p[2], bw, if (late) "#C0392B" else "#2E86C1"), rv4_svgtxt(p[1], p[2] + 17, paste0(i, ". ", substr(rv4_t(s$label_text[i]), 1, 22)), 12, "#fff", "800"),
      rv4_svgtxt(p[1], p[2] + 44, sprintf("machine %s %s", rv3_fmt(mt[i], 0), unit), 12, RV3_INK), rv4_svgtxt(p[1], p[2] + 62, sprintf("load / unload %s %s", rv3_fmt(man[i], 0), unit), 12, "#8E44AD", "700"),
      rv4_svgtxt(p[1], p[2] + 78, sprintf("walk on %s %s", rv3_fmt(wk[i], 0), unit), 10.5, RV3_MUTED), '</g>') }
  P <- c(P, rv4_svgtxt(pos[[1]][1], pos[[1]][2] - 12, "\u2193 IN (raw parts)", 13, "#1E8449", "800"), rv4_svgtxt(pos[[n]][1], pos[[n]][2] - 12, "OUT (finished) \u2191", 13, "#1E8449", "800"))
  caps <- c(vapply(seq_len(n), function(i) sprintf("%s: machine %s, operator %s %s", rv4_t(s$label_text[i]), rv3_fmt(mt[i], 0), rv3_fmt(man[i], 0), unit), ""), "The operator walks the loop, loading each machine")
  svg <- rv3_svg(W, H, paste(P, collapse = ""), rv3_anim_caps(caps))
  # operator balance: the operator's loop as one bar (load / unload dark, walking light) against the takt time
  mx <- max(c(loop, takt), na.rm = TRUE) * 1.08
  segs <- paste(vapply(seq_len(n), function(i) sprintf('<div title="%s" style="width:%.2f%%;background:#8E44AD;color:#fff;font-size:11px;text-align:center;line-height:30px;overflow:hidden;white-space:nowrap;border-right:1px solid #fff;">%d</div><div style="width:%.2f%%;background:#D2B4DE;"></div>',
    rv4_e(rv4_t(s$label_text[i])), 100 * man[i] / mx, i, 100 * wk[i] / mx), ""), collapse = "")
  yz <- paste0('<div style="position:relative;margin-top:14px;"><div style="display:flex;height:30px;border-radius:6px;overflow:hidden;background:#F4F6F7;">', segs, '</div>',
    if (!is.na(takt)) sprintf('<div style="position:absolute;top:-6px;bottom:-6px;left:%.2f%%;border-left:3px dashed #C0392B;"><span style="position:absolute;left:6px;top:-14px;font-size:11.5px;color:#C0392B;font-weight:800;white-space:nowrap;">takt %s %s</span></div>', 100 * takt / mx, rv3_fmt(takt, 0), unit) else "", '</div>',
    '<div style="font-size:12px;color:', RV3_MUTED, ';margin-top:6px;">Operator loop, station by station (dark = load / unload, light = walking): ', rv3_fmt(loop, 0), ' ', unit, if (!is.na(takt)) paste0(' against a takt time of ', rv3_fmt(takt, 0), ' ', unit, if (loop > takt) ' - over takt: move work, cut walking or add an operator.' else ' - within takt.') else "", '</div>')
  rows <- lapply(seq_len(n), function(i) c(i, paste0('<b>', rv4_e(rv4_t(s$label_text[i])), '</b>'), rv3_fmt(mt[i], 0), rv3_fmt(man[i], 0), rv3_fmt(wk[i], 0), if (is.na(takt)) "-" else if (mt[i] <= takt) rv3_chip("within takt", "#27AE60") else rv3_chip("slower than takt", "#C0392B"), rv4_e(rv4_t(s$sub_text[i]))))
  paste0(svg, yz, rv3_table(c("#", "Station", paste("Machine", unit), paste("Load/unload", unit), paste("Walk", unit), "Machine vs takt", "Notes"), rows, c("4%", "20%", "11%", "12%", "9%", "14%", "30%")))
}

# =====================================================================================================================
# 6. SPAGHETTI DIAGRAM over a floor plan
# =====================================================================================================================
rv4s_spaghetti <- function(df) {
  lo <- rv4_rows(df, c("location", "station", "area")); mv <- rv3_ord(rv4_rows(df, c("move", "trip", "leg")))
  if (nrow(lo) < 2 || nrow(mv) < 2) return(NULL)
  ref <- vapply(seq_len(nrow(lo)), function(i) { r <- rv4s_ref(lo, i); if (nzchar(r)) r else toupper(rv4_t(lo$label_text[i])) }, "")
  gx <- vapply(seq_len(nrow(lo)), function(i) rv4_n(lo$grid_col[i]), 0); gy <- vapply(seq_len(nrow(lo)), function(i) rv4_n(lo$grid_row[i]), 0)
  if (sum(!is.na(gx) & !is.na(gy)) < 2) return(NULL)
  fw <- rv4_n(rv3_tf(df, "axis_max")); fd <- rv4_n(rv3_tf(df, "axis_min")); if (is.na(fw)) fw <- max(gx, na.rm = TRUE) + 2; if (is.na(fd)) fd <- max(gy, na.rm = TRUE) + 2
  W <- 1100; Hf <- min(700, (W - 80) * fd / fw); H <- Hf + 80; s <- (W - 80) / fw
  X <- function(v) 40 + v * s; Y <- function(v) 40 + v * s
  grid <- paste0(sprintf('<rect x="40" y="40" width="%.1f" height="%.1f" fill="#FBFCFC" stroke="%s" stroke-width="5"/>', fw * s, fd * s, RV3_INK),
    paste(vapply(seq(1, floor(fw)), function(k) sprintf('<line x1="%.1f" y1="40" x2="%.1f" y2="%.1f" stroke="#EEF2F3"/>', X(k), X(k), 40 + fd * s), ""), collapse = ""),
    paste(vapply(seq(1, floor(fd)), function(k) sprintf('<line x1="40" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#EEF2F3"/>', Y(k), 40 + fw * s, Y(k)), ""), collapse = ""),
    rv4_svgtxt(40 + fw * s, 30, sprintf("floor plan %s m \u00D7 %s m (grid 1 m)", format(fw), format(fd)), 11.5, RV3_MUTED, "400", "end"))
  locs <- paste(vapply(seq_len(nrow(lo)), function(i) if (is.na(gx[i]) || is.na(gy[i])) "" else paste0(sprintf('<rect x="%.1f" y="%.1f" width="120" height="44" rx="6" fill="#E8F1F6" stroke="#2E86C1" stroke-width="2"/>', X(gx[i]) - 60, Y(gy[i]) - 22),
    rv3_tspans(rv3_wrap(rv4_t(lo$label_text[i]), 17, 2), X(gx[i]), Y(gy[i]) - if (nchar(rv4_t(lo$label_text[i])) > 17) 3 else -4, 13, 12, RV3_INK, "700")), ""), collapse = "")
  fr <- vapply(seq_len(nrow(mv)), function(i) rv4s_ref(mv, i), ""); to <- vapply(seq_len(nrow(mv)), function(i) rv4s_pref(mv, i), "")
  a <- match(fr, ref); b <- match(to, ref); ok <- !is.na(a) & !is.na(b) & !is.na(gx[a]) & !is.na(gx[b]); if (sum(ok) < 2) return(NULL)
  dist <- vapply(seq_len(nrow(mv)), function(i) { v <- rv4_n(mv$value_numeric[i]); if (!is.na(v)) v else if (ok[i]) sqrt((gx[a[i]] - gx[b[i]])^2 + (gy[a[i]] - gy[b[i]])^2) else NA }, 0)
  key <- ifelse(ok, paste(pmin(a, b), pmax(a, b)), NA); rep <- table(key)
  set.seed(7); paths <- character(0); k <- 0; seen <- list()
  for (i in which(ok)) { k <- k + 1; x1 <- X(gx[a[i]]); y1 <- Y(gy[a[i]]); x2 <- X(gx[b[i]]); y2 <- Y(gy[b[i]])
    n2 <- seen[[key[i]]] %||% 0; seen[[key[i]]] <- n2 + 1; off <- (n2 - (rep[[key[i]]] - 1) / 2) * 14 + stats::runif(1, -5, 5)
    dx <- x2 - x1; dy <- y2 - y1; L <- max(1, sqrt(dx^2 + dy^2)); nx <- -dy / L; ny <- dx / L
    c1 <- c(x1 + dx * .3 + nx * (off + 30), y1 + dy * .3 + ny * (off + 30)); c2 <- c(x1 + dx * .7 + nx * (off - 10), y1 + dy * .7 + ny * (off - 10))
    col <- if (rep[[key[i]]] >= 3) "#C0392B" else if (rep[[key[i]]] == 2) "#E67E22" else "#2E86C1"
    paths <- c(paths, sprintf('<g data-anim-step="%d"><path d="M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="none" stroke="%s" stroke-width="2.6" stroke-opacity="0.85" marker-end="url(#spA%s)"/>', k, x1, y1, c1[1], c1[2], c2[1], c2[2], x2, y2, col, substr(col, 2, 7)),
      sprintf('<circle cx="%.1f" cy="%.1f" r="9" fill="#fff" stroke="%s" stroke-width="2"/>', (c1[1] + c2[1]) / 2, (c1[2] + c2[2]) / 2, col), rv4_svgtxt((c1[1] + c2[1]) / 2, (c1[2] + c2[2]) / 2 + 4, k, 10, col, "800"), '</g>') }
  defs <- paste0('<defs>', rv3_arrow_defs("spAC0392B", "#C0392B"), rv3_arrow_defs("spAE67E22", "#E67E22"), rv3_arrow_defs("spA2E86C1", "#2E86C1"), '</defs>')
  caps <- vapply(which(ok), function(i) sprintf("%s to %s (%s m)", rv4_t(lo$label_text[a[i]]), rv4_t(lo$label_text[b[i]]), rv3_fmt(dist[i], 1)), "")
  svg <- rv3_svg(W, H, paste0(defs, grid, paste(paths, collapse = ""), locs), rv3_anim_caps(caps))
  tot <- sum(dist[ok], na.rm = TRUE); worst <- names(rep)[which.max(rep)]; wa <- as.integer(strsplit(worst, " ")[[1]])
  kp <- rv4_kpis(list(c("Total distance walked", paste(rv3_fmt(tot, 0), "m"), sprintf("%d moves", sum(ok))), c("Most repeated route", sprintf("%d \u00D7", max(rep)), paste(rv4_t(lo$label_text[wa[1]]), "\u2194", rv4_t(lo$label_text[wa[2]])), if (max(rep) >= 3) "#C0392B" else RV3_INK),
    c("Longest single move", paste(rv3_fmt(max(dist[ok], na.rm = TRUE), 1), "m"), "candidate to move closer")))
  rows <- lapply(seq_len(sum(ok)), function(k) { i <- which(ok)[k]; c(k, rv4_e(rv4_t(lo$label_text[a[i]])), rv4_e(rv4_t(lo$label_text[b[i]])), rv3_fmt(dist[i], 1), rep[[key[i]]], rv4_e(rv4_t(mv$label_text[i]))) })
  paste0(svg, '<div style="font-size:12px;color:', RV3_MUTED, ';margin-top:4px;">Blue = once, orange = twice, red = three times or more on the same route. Distances are worked out from the floor-plan positions unless given.</div>', kp,
         rv3_table(c("#", "From", "To", "Metres", "Times on this route", "Why"), rows, c("5%", "20%", "20%", "10%", "13%", "32%")))
}

# =====================================================================================================================
# 7. CHECK SHEET with tally marks (also draws the older grid rows)
# =====================================================================================================================
rv4s_tally <- function(n) { n <- max(0, as.integer(n))
  if (n > 60) return(sprintf('<span style="display:inline-block;height:12px;width:%dpx;background:#002C3C;border-radius:3px;vertical-align:middle;"></span>', min(300, 60 + n %/% 10)))   # too many to tally
  g <- n %/% 5; r <- n %% 5
  five <- '<svg width="30" height="18" viewBox="0 0 30 18" style="display:inline-block;vertical-align:middle;margin-right:3px;width:30px!important;height:18px!important;min-width:0!important;max-width:30px!important;"><g stroke="#002C3C" stroke-width="2"><line x1="3" y1="2" x2="3" y2="16"/><line x1="9" y1="2" x2="9" y2="16"/><line x1="15" y1="2" x2="15" y2="16"/><line x1="21" y1="2" x2="21" y2="16"/><line x1="0" y1="14" x2="25" y2="4" stroke="#C0392B"/></g></svg>'
  rest <- if (r) sprintf('<svg width="%d" height="18" viewBox="0 0 %d 18" style="display:inline-block;vertical-align:middle;width:%dpx!important;height:18px!important;min-width:0!important;max-width:%dpx!important;"><g stroke="#002C3C" stroke-width="2">%s</g></svg>', 6 * r + 2, 6 * r + 2, 6 * r + 2, 6 * r + 2, paste(sprintf('<line x1="%d" y1="2" x2="%d" y2="16"/>', 3 + 6 * (0:(r - 1)), 3 + 6 * (0:(r - 1))), collapse = "")) else ""
  paste0(paste(rep(five, g), collapse = ""), rest) }
rv4s_check <- function(df) {
  t <- rv3_ord(rv4_rows(df, c("tally_row", "defect")))
  if (nrow(t) >= 2) { per <- rv3_items(rv3_tf(df, "items_packed")); lab <- vapply(seq_len(nrow(t)), function(i) rv4_t(t$label_text[i]), "")
    cnt <- lapply(seq_len(nrow(t)), function(i) rv4s_nums(t$items_packed[i])); k <- max(vapply(cnt, length, 0L)); if (k < 1) return(NULL)
    if (length(per) < k) per <- c(per, paste("Period", (length(per) + 1):k))
  } else {
    g <- rv4_rows(df, c("table_cell")); if (nrow(g) < 4) return(NULL)
    r <- vapply(seq_len(nrow(g)), function(i) rv4_n(g$grid_row[i]), 0); c <- vapply(seq_len(nrow(g)), function(i) rv4_n(g$grid_col[i]), 0); if (any(is.na(r)) || any(is.na(c))) return(NULL)
    cell <- function(a, b) { m <- which(r == a & c == b); if (length(m)) rv4_t(g$label_text[m[1]]) else "" }
    rr <- sort(unique(r)); cc <- sort(unique(c)); if (length(rr) < 2 || length(cc) < 2) return(NULL)
    per <- vapply(cc[-1], function(b) cell(rr[1], b), ""); lab <- vapply(rr[-1], function(a) cell(a, cc[1]), "")
    cnt <- lapply(rr[-1], function(a) rv4_n(vapply(cc[-1], function(b) cell(a, b), ""))); k <- length(per)
    if (sum(!is.na(unlist(cnt))) < 3) return(NULL) }
  cnt <- lapply(cnt, function(v) { v <- c(v, rep(NA, k))[seq_len(k)]; v[is.na(v)] <- 0; v }); tot <- vapply(cnt, sum, 0); colt <- Reduce(`+`, cnt); grand <- sum(tot)
  o <- which.max(tot)
  th <- function(x, w = "") sprintf('<th style="background:%s;color:#fff;padding:7px 9px;font-size:12.5px;text-align:left;%s">%s</th>', RV3_INK, w, x)
  td <- function(x, st = "") sprintf('<td style="padding:6px 9px;border:1px solid #D5DDE0;font-size:12.5px;color:%s;%s">%s</td>', RV3_INK, st, x)
  rows <- vapply(seq_along(lab), function(i) paste0(sprintf('<tr data-anim-step="%d">', i + 1), td(paste0('<b>', rv4_e(lab[i]), '</b>'), "background:#F4FAF9;"),
    paste(vapply(seq_len(k), function(j) td(paste0(rv4s_tally(cnt[[i]][j]), if (cnt[[i]][j] > 0) sprintf(' <span style="color:%s;font-size:11px;">%d</span>', RV3_MUTED, cnt[[i]][j]) else "")), ""), collapse = ""),
    td(sprintf('<b>%d</b>', tot[i]), paste0("text-align:center;", if (i == o) "background:#FADBD8;" else "")), td(rv3_pct(tot[i] / grand, 0), "text-align:center;"), '</tr>'), "")
  head <- paste0('<tr data-anim-step="1">', th("Defect / event", "width:22%;"), paste(vapply(per, th, ""), collapse = ""), th("Total", "width:8%;text-align:center;"), th("Share", "width:8%;text-align:center;"), '</tr>')
  foot <- paste0('<tr>', td("<b>Total</b>", "background:#E8F1F6;"), paste(vapply(colt, function(v) td(sprintf("<b>%d</b>", v), "background:#E8F1F6;text-align:center;"), ""), collapse = ""), td(sprintf("<b>%d</b>", grand), "background:#E8F1F6;text-align:center;"), td("100%", "background:#E8F1F6;text-align:center;"), '</tr>')
  meta <- c(rv3_tf(df, "metric_name"), rv3_tf(df, "sub_text")); meta <- meta[nzchar(meta)]
  paste0(if (length(meta)) paste0('<div style="font-size:12.5px;color:', RV3_MUTED, ';margin-bottom:6px;">', rv4_e(paste(meta, collapse = " \u00B7 ")), '</div>') else "",
    '<table data-no-colwidth="1" style="width:100%;border-collapse:collapse;table-layout:fixed;"><thead>', head, '</thead><tbody>', paste(rows, collapse = ""), foot, '</tbody></table>',
    rv3_note(sprintf('Counted by the app: %d events in %d periods. Most frequent: <b>%s</b> (%d, %s). Busiest period: <b>%s</b> (%d). Each crossed group of tally marks = 5.', grand, k, rv4_e(lab[o]), tot[o], rv3_pct(tot[o] / grand, 0), rv4_e(per[which.max(colt)]), max(colt))))
}

# =====================================================================================================================
# 8-10. WHEELS: 5S, SEVEN WASTES (TIM WOODS), FIVE LEAN PRINCIPLES
# =====================================================================================================================
rv4s_wheel <- function(items, sub, col, center, center2 = "", score = NULL, cycle = FALSE, W = 900, H = 760, r0 = 120, r1 = 300, score_lab = NULL) {
  n <- length(items); cx <- W / 2; cy <- H / 2; P <- c('<defs>', rv3_arrow_defs("whA", RV3_INK), '</defs>')
  seg <- function(a0, a1, ra, rb) { p <- function(r, a) c(cx + r * sin(a), cy - r * cos(a))
    A <- p(rb, a0); B <- p(rb, a1); C <- p(ra, a1); D <- p(ra, a0); lg <- as.integer(a1 - a0 > pi)
    sprintf("M%.1f,%.1f A%.1f,%.1f 0 %d 1 %.1f,%.1f L%.1f,%.1f A%.1f,%.1f 0 %d 0 %.1f,%.1f Z", A[1], A[2], rb, rb, lg, B[1], B[2], C[1], C[2], ra, ra, lg, D[1], D[2]) }
  gapa <- if (cycle) 0.06 else 0.012
  for (i in seq_len(n)) { a0 <- (i - 1) * 2 * pi / n + gapa; a1 <- i * 2 * pi / n - gapa; am <- (a0 + a1) / 2; rm <- (r0 + r1) / 2
    P <- c(P, sprintf('<g data-anim-step="%d"><path d="%s" fill="%s"/>', i, seg(a0, a1, r0, r1), col[(i - 1) %% length(col) + 1]),
      rv3_tspans(rv3_wrap(items[i], 14, 2), cx + rm * sin(am), cy - rm * cos(am) - 6, 17, 16, "#fff", "800"),
      if (length(sub) >= i && nzchar(sub[i])) rv4_svgtxt(cx + rm * sin(am), cy - rm * cos(am) + 30, sub[i], 12, "#F4F6F7", "400", "middle", ' font-style="italic"') else "")
    if (!is.null(score) && !is.na(score[i])) { rs <- r1 + 12 + 26 * score[i] / 5; P <- c(P, sprintf('<path d="%s" fill="%s" fill-opacity="0.35"/>', seg(a0 + .02, a1 - .02, r1 + 8, rs), col[(i - 1) %% length(col) + 1]),
      rv4_svgtxt(cx + (r1 + 52) * sin(am), cy - (r1 + 52) * cos(am) + 5, if (!is.null(score_lab)) score_lab[i] else sprintf("%s/5", format(score[i])), 13, RV3_INK, "800")) }
    if (cycle) { ae <- i * 2 * pi / n; ra <- r1 + 14; P <- c(P, sprintf('<path d="M%.1f,%.1f A%.1f,%.1f 0 0 1 %.1f,%.1f" fill="none" stroke="%s" stroke-width="3" marker-end="url(#whA)"/>', cx + ra * sin(ae - .22), cy - ra * cos(ae - .22), ra, ra, cx + ra * sin(ae + .02), cy - ra * cos(ae + .02), RV3_INK)) }
    P <- c(P, '</g>') }
  P <- c(P, sprintf('<g data-anim-step="%d"><circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>', n + 1, cx, cy, r0 - 8, RV3_INK), rv3_tspans(rv3_wrap(center, 12, 2), cx, cy - if (nzchar(center2)) 4 else -6, 22, 20, "#fff", "800"),
    if (nzchar(center2)) rv4_svgtxt(cx, cy + 24, center2, 12.5, "#9FD9D4", "600") else "", '</g>')
  P
}
RV4S_5S <- list(c("Sort", "Seiri", "sort|seiri"), c("Set in order", "Seiton", "set|order|straight|seiton"), c("Shine", "Seiso", "shine|seiso|sweep|clean"), c("Standardise", "Seiketsu", "standard|seiketsu"), c("Sustain", "Shitsuke", "sustain|shitsuke|discipline"))
rv4s_fives <- function(df) {
  b <- rv3_ord(rv4_rows(df, c("s_step", "shape_rectangle", "step"))); if (nrow(b) < 4) return(NULL)
  lab <- tolower(vapply(seq_len(nrow(b)), function(i) rv4_t(b$label_text[i]), ""))
  ix <- vapply(RV4S_5S, function(s) { m <- which(grepl(s[3], lab)); if (length(m)) m[1] else NA_integer_ }, 0L); if (sum(!is.na(ix)) < 4) return(NULL)
  sc <- vapply(ix, function(i) if (is.na(i)) NA else rv4_n(b$value_numeric[i]), 0)
  col <- c("#C0392B", "#E67E22", "#D4AC0D", "#27AE60", "#2E86C1")
  P <- rv4s_wheel(vapply(RV4S_5S, function(s) s[1], ""), vapply(RV4S_5S, function(s) s[2], ""), col, "5S", if (any(!is.na(sc))) sprintf("audit %s%%", format(round(100 * sum(sc, na.rm = TRUE) / (5 * sum(!is.na(sc)))))) else "", if (any(!is.na(sc))) sc else NULL)
  svg <- rv3_svg(900, 760, paste(P, collapse = ""), rv3_anim_caps(c(vapply(seq_along(RV4S_5S), function(k) paste0(RV4S_5S[[k]][1], " (", RV4S_5S[[k]][2], ")"), ""), "5S")))
  cards <- paste0('<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:8px;margin-top:10px;">', paste(vapply(seq_along(RV4S_5S), function(k) { i <- ix[k]
    sprintf('<div style="border-top:5px solid %s;background:#fff;border:1px solid #D5E3E2;border-radius:8px;padding:8px 10px;"><div style="font-weight:800;color:%s;">%d. %s <span style="font-weight:400;color:%s;font-style:italic;">%s</span></div><div style="font-size:12px;color:%s;">%s</div>%s</div>',
            col[k], col[k], k, RV4S_5S[[k]][1], RV3_MUTED, RV4S_5S[[k]][2], RV3_MUTED, if (is.na(i)) "" else rv4_e(rv4_t(b$sub_text[i])), if (is.na(i)) "" else rv4_list(rv3_items(b$items_packed[i]), RV3_INK, 12)) }, ""), collapse = ""), '</div>')
  paste0(svg, cards)
}
RV4S_TW <- list(c("Transport", "T", "transport"), c("Inventory", "I", "inventor"), c("Motion", "M", "motion"), c("Waiting", "W", "wait"), c("Overproduction", "O", "overprod"),
                c("Over-processing", "O", "overproc|extra"), c("Defects", "D", "defect"), c("Skills (unused talent)", "S", "skill|talent|intellect|people"))
rv4s_wastes <- function(df) {
  b <- rv3_ord(rv4_rows(df, c("waste", "shape_rectangle"))); if (nrow(b) < 6) return(NULL)
  lab <- tolower(gsub("[^a-z]", "", tolower(vapply(seq_len(nrow(b)), function(i) rv4_t(b$label_text[i]), ""))))
  ix <- vapply(RV4S_TW, function(s) { m <- which(grepl(s[3], lab)); if (length(m)) m[1] else NA_integer_ }, 0L); if (sum(!is.na(ix[1:7])) < 6) return(NULL)
  use <- which(!is.na(ix)); val <- vapply(ix[use], function(i) rv4_n(b$value_numeric[i]), 0); unit <- rv3_tf(df, "unit_label")
  col <- c("#2E86C1", "#8E44AD", "#16A085", "#D4AC0D", "#E67E22", "#C0392B", "#7B241C", "#34495E")[use]
  sc <- if (any(!is.na(val))) pmin(5, 5 * val / max(val, na.rm = TRUE)) else NULL
  P <- rv4s_wheel(vapply(RV4S_TW[use], function(s) s[1], ""), vapply(RV4S_TW[use], function(s) s[2], ""), col, "Muda", "TIM WOOD(S)", sc,
                  score_lab = if (is.null(sc)) NULL else vapply(val, function(v) if (is.na(v)) "" else paste(rv3_fmt(v, if (v == round(v)) 0 else 1), unit), ""))
  svg <- rv3_svg(900, 760, paste(P, collapse = ""), rv3_anim_caps(c(vapply(RV4S_TW[use], function(s) s[1], ""), "The wastes of lean (Ohno)")))
  o <- if (any(!is.na(val))) order(-val) else seq_along(use)
  rows <- lapply(o, function(k) { i <- ix[use][k]; c(rv3_chip(RV4S_TW[[use[k]]][2], col[k]), paste0('<b>', RV4S_TW[[use[k]]][1], '</b>'), if (is.na(val[k])) "-" else paste(rv3_fmt(val[k], 1), rv4_e(unit)), rv4_e(rv4_t(b$sub_text[i])), rv4_e(paste(rv3_items(b$items_packed[i]), collapse = "; "))) })
  paste0(svg, rv3_table(c("", "Waste", "Impact", "Where it shows here", "Examples / counter-measures"), rows, c("5%", "17%", "11%", "32%", "35%")))
}
RV4S_LP <- list(c("Value", "Specify value from the customer's view", "^value$|^specifyvalue|customervalue"), c("Value stream", "Map every step, remove waste", "stream"),
                c("Flow", "Make the remaining steps flow", "^flow|createflow"), c("Pull", "Produce only what is pulled", "pull"), c("Perfection", "Pursue perfection, repeat", "perfect"))
rv4s_lean5 <- function(df) {
  b <- rv3_ord(rv4_rows(df, c("principle", "shape_rectangle", "step"))); if (nrow(b) < 4) return(NULL)
  lab <- tolower(gsub("[^a-z]", "", tolower(vapply(seq_len(nrow(b)), function(i) rv4_t(b$label_text[i]), ""))))
  ix <- vapply(RV4S_LP, function(s) { m <- which(grepl(s[3], lab)); if (length(m)) m[1] else NA_integer_ }, 0L)
  if (is.na(ix[1])) { m <- which(lab == "value" | lab == "identifyvalue"); if (length(m)) ix[1] <- m[1] }
  if (sum(!is.na(ix)) < 4) return(NULL)
  col <- c("#008A82", "#2E86C1", "#8E44AD", "#E67E22", "#27AE60")
  P <- rv4s_wheel(vapply(RV4S_LP, function(s) s[1], ""), rep("", 5), col, "Lean", "Womack & Jones", NULL, cycle = TRUE)
  svg <- rv3_svg(900, 760, paste(P, collapse = ""), rv3_anim_caps(c(vapply(RV4S_LP, function(s) paste0(s[1], ": ", s[2]), ""), "and round again")))
  cards <- paste0('<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:8px;margin-top:10px;">', paste(vapply(seq_along(RV4S_LP), function(k) { i <- ix[k]
    sprintf('<div style="border:1px solid #D5E3E2;border-top:5px solid %s;border-radius:8px;padding:8px 10px;background:#fff;"><div style="font-weight:800;color:%s;">%d. %s</div><div style="font-size:11.5px;color:%s;font-style:italic;">%s</div><div style="font-size:12.5px;color:%s;margin-top:4px;">%s</div>%s</div>',
            col[k], col[k], k, RV4S_LP[[k]][1], RV3_MUTED, RV4S_LP[[k]][2], RV3_INK, if (is.na(i)) "" else rv4_e(rv4_t(b$sub_text[i])), if (is.na(i)) "" else rv4_list(rv3_items(b$items_packed[i]), RV3_INK, 12)) }, ""), collapse = ""), '</div>')
  paste0(svg, cards)
}

# =====================================================================================================================
# 11. POKA-YOKE (Shingo): method x function classification
# =====================================================================================================================
rv4s_poka <- function(df) {
  d <- rv3_ord(rv4_rows(df, c("device", "poka_yoke")))
  if (nrow(d) < 2) return(NULL)
  m <- rv4_role(d); m <- ifelse(grepl("contact|physical|shape", m), "contact", ifelse(grepl("fixed|count|value", m), "fixed_value", ifelse(grepl("motion|step|sequence", m), "motion_step", NA)))
  fn <- tolower(vapply(seq_len(nrow(d)), function(i) rv4_t(rv2_col(d, "quadrant_position")[i]), "")); fn <- ifelse(grepl("warn|detect|alarm|signal", fn), "warning", "control")
  if (sum(!is.na(m)) < 2) return(NULL)
  M <- list(contact = c("Contact method", "shape, size, position or colour is checked"), fixed_value = c("Fixed-value method", "a set number of parts or movements"), motion_step = c("Motion-step method", "the steps must happen in the right order"))
  Fn <- list(control = c("Control (prevention)", "the process cannot go on until the mistake is fixed", "#1E8449"), warning = c("Warning (detection)", "a signal - light, sound, message - flags the mistake", "#E67E22"))
  card <- function(i) sprintf('<div style="background:#fff;border:1px solid %s;border-left:5px solid %s;border-radius:8px;padding:7px 9px;margin:6px 0 0;"><div style="font-weight:800;font-size:13px;color:%s;">%s</div><div style="font-size:11.5px;color:%s;margin-top:2px;"><b>Mistake:</b> %s</div><div style="font-size:11.5px;color:%s;"><b>How:</b> %s</div>%s</div>',
    rv2_tint(Fn[[fn[i]]][3], .4), Fn[[fn[i]]][3], RV3_INK, rv4_e(rv4_t(d$label_text[i])), "#C0392B", rv4_e(rv4_t(d$metric_name[i])), RV3_INK, rv4_e(rv4_t(d$sub_text[i])),
    if (nzchar(rv4_t(d$series_name[i]))) sprintf('<div style="font-size:11px;color:%s;">step: %s</div>', RV3_MUTED, rv4_e(rv4_t(d$series_name[i]))) else "")
  cell <- function(mm, ff) { i <- which(m == mm & fn == ff); if (!length(i)) '<div style="color:#BDC3C7;font-size:12px;padding:6px;">-</div>' else paste(vapply(i, card, ""), collapse = "") }
  head <- paste0('<tr><th style="background:', RV3_INK, ';width:16%;"></th>', paste(vapply(names(M), function(k) sprintf('<th style="background:%s;color:#fff;padding:8px;text-align:left;"><div style="font-size:14px;">%s</div><div style="font-size:11px;font-weight:400;opacity:.85;">%s</div></th>', RV3_INK, M[[k]][1], M[[k]][2]), ""), collapse = ""), '</tr>')
  body <- paste(vapply(names(Fn), function(f) paste0(sprintf('<tr data-anim-step="%d"><td style="background:%s;color:#fff;padding:9px;vertical-align:top;"><div style="font-weight:800;">%s</div><div style="font-size:11px;opacity:.9;">%s</div></td>', match(f, names(Fn)), Fn[[f]][3], Fn[[f]][1], Fn[[f]][2]),
    paste(vapply(names(M), function(k) sprintf('<td style="vertical-align:top;background:%s;padding:6px 8px;border:2px solid #fff;">%s</td>', rv2_tint(Fn[[f]][3], .07), cell(k, f)), ""), collapse = ""), '</tr>'), ""), collapse = "")
  flow <- paste(vapply(seq_len(nrow(d)), function(i) sprintf('<div style="display:flex;align-items:center;gap:6px;font-size:12px;margin:4px 0;"><span style="background:#FADBD8;color:#922B21;border-radius:12px;padding:3px 9px;">%s</span>\u2192<span style="background:#E8F1F6;color:%s;border-radius:12px;padding:3px 9px;font-weight:700;">%s</span>\u2192<span style="background:%s;color:#fff;border-radius:12px;padding:3px 9px;">%s</span></div>',
    rv4_e(substr(rv4_t(d$metric_name[i]), 1, 60)), RV3_INK, rv4_e(rv4_t(d$label_text[i])), Fn[[fn[i]]][3], if (fn[i] == "control") "defect cannot happen" else "defect is caught at once"), ""), collapse = "")
  paste0('<div data-anim-caps="', htmltools::htmlEscape(as.character(jsonlite::toJSON(c("Control devices: the process stops", "Warning devices: a signal flags the mistake"))), attribute = TRUE), '"><table data-no-colwidth="1" style="width:100%;border-collapse:collapse;table-layout:fixed;"><thead>', head, '</thead><tbody>', body, '</tbody></table></div>',
         '<div style="margin-top:12px;"><div style="font-weight:800;color:', RV3_INK, ';font-size:13.5px;">Mistake \u2192 device \u2192 result</div>', flow, '</div>',
         rv3_note(sprintf('Shingo\'s classification. %d control and %d warning devices: control devices are stronger because the mistake cannot pass; prefer them where the cost allows.', sum(fn == "control" & !is.na(m)), sum(fn == "warning" & !is.na(m)))))
}

# =====================================================================================================================
# 12. COST OF QUALITY (PAF model)
# =====================================================================================================================
RV4S_COQ <- list(prevention = c("Prevention", "#27AE60", "good"), appraisal = c("Appraisal", "#2E86C1", "good"), internal_failure = c("Internal failure", "#E67E22", "poor"), external_failure = c("External failure", "#C0392B", "poor"))
rv4s_coq <- function(df) {
  it <- rv4_rows(df, c("cost_item", "cost")); if (nrow(it) < 4) return(NULL)
  cat <- rv4_role(it); cat[grepl("prevent", cat)] <- "prevention"; cat[grepl("apprais|inspect", cat)] <- "appraisal"; cat[grepl("internal", cat)] <- "internal_failure"; cat[grepl("external", cat)] <- "external_failure"
  v <- vapply(seq_len(nrow(it)), function(i) rv4_n(it$value_numeric[i]), 0); ok <- cat %in% names(RV4S_COQ) & !is.na(v); if (sum(ok) < 4 || length(unique(cat[ok])) < 3) return(NULL)
  it <- it[ok, , drop = FALSE]; cat <- cat[ok]; v <- v[ok]
  unit <- rv3_tf(df, "unit_label"); rev <- rv4_n(rv3_tf(df, "value_numeric"))
  tot <- vapply(names(RV4S_COQ), function(k) sum(v[cat == k]), 0); TT <- sum(tot); good <- sum(tot[1:2]); poor <- sum(tot[3:4])
  W <- 1100; H <- 330; L <- 40; R <- W - 40
  bar <- character(0); x <- L
  for (k in names(RV4S_COQ)) { w <- (R - L) * tot[[k]] / TT; if (w <= 0) next
    bar <- c(bar, sprintf('<g data-anim-step="%d"><rect x="%.1f" y="70" width="%.1f" height="70" fill="%s"/>', match(k, names(RV4S_COQ)), x, w, RV4S_COQ[[k]][2]),
      if (w > 90) paste0(rv4_svgtxt(x + w / 2, 100, RV4S_COQ[[k]][1], 14, "#fff", "800"), rv4_svgtxt(x + w / 2, 122, sprintf("%s %s \u00B7 %s", unit, rv3_fmt(tot[[k]]), rv3_pct(tot[[k]] / TT, 0)), 12.5, "#fff", "600")) else "", '</g>'); x <- x + w }
  xg <- L + (R - L) * good / TT
  brace <- paste0(sprintf('<path d="M%.1f,155 v12 h%.1f v-12" fill="none" stroke="#1E8449" stroke-width="2.5"/>', L, xg - L - 4), rv4_svgtxt((L + xg) / 2, 190, sprintf("Cost of good quality (conformance): %s %s", unit, rv3_fmt(good)), 13, "#1E8449", "800"),
    sprintf('<path d="M%.1f,155 v12 h%.1f v-12" fill="none" stroke="#C0392B" stroke-width="2.5"/>', xg + 4, R - xg - 4), rv4_svgtxt((xg + R) / 2, 190, sprintf("Cost of poor quality (non-conformance): %s %s", unit, rv3_fmt(poor)), 13, "#C0392B", "800"),
    rv4_svgtxt(L, 50, sprintf("Total cost of quality: %s %s%s", unit, rv3_fmt(TT), if (!is.na(rev) && rev > 0) sprintf(" = %s of revenue", rv3_pct(TT / rev, 1)) else ""), 16, RV3_INK, "800", "start"))
  # the iceberg: failure costs that are seen vs the hidden ones (items flagged hidden)
  hid <- grepl("hidden|lost|indirect|reputation|opportunity", tolower(paste(vapply(seq_len(nrow(it)), function(i) paste(rv4_t(it$label_text[i]), rv4_t(rv2_col(it, "color_hint")[i])), ""))))
  ice <- if (any(hid)) rv4_svgtxt(L, 230, sprintf("Hidden costs below the waterline: %s %s (%s of the cost of poor quality)", unit, rv3_fmt(sum(v[hid])), rv3_pct(sum(v[hid]) / max(1, poor), 0)), 12.5, "#2E4053", "700", "start") else ""
  svg <- rv3_svg(W, if (nzchar(ice)) 250 else 215, paste0(paste(bar, collapse = ""), brace, ice), rv3_anim_caps(c(vapply(RV4S_COQ, function(k) k[1], ""))))
  kp <- rv4_kpis(list(c("Cost of poor quality", paste(unit, rv3_fmt(poor)), rv3_pct(poor / TT, 0), "#C0392B"), c("Cost of good quality", paste(unit, rv3_fmt(good)), rv3_pct(good / TT, 0), "#1E8449"),
    c("Failure per £/$ of prevention", if (tot[["prevention"]] > 0) sprintf("%.1f\u00D7", poor / tot[["prevention"]]) else "-", "invest in prevention while this is high"),
    c("Share of revenue", if (!is.na(rev) && rev > 0) rv3_pct(TT / rev, 1) else "-", if (!is.na(rev)) paste("revenue", unit, rv3_fmt(rev)) else "no revenue given")))
  o <- order(match(cat, names(RV4S_COQ)), -v)
  rows <- lapply(o, function(i) c(rv3_chip(RV4S_COQ[[cat[i]]][1], RV4S_COQ[[cat[i]]][2]), paste0('<b>', rv4_e(rv4_t(it$label_text[i])), '</b>'), paste(rv4_e(unit), rv3_fmt(v[i])), rv3_pct(v[i] / TT, 1), rv4_e(rv4_t(it$sub_text[i]))))
  paste0(svg, kp, rv3_table(c("Category", "Cost item", "Cost", "Share", "Note"), rows, c("16%", "26%", "12%", "9%", "37%")))
}

# =====================================================================================================================
# 13. VOICE OF THE CUSTOMER translation tree
# =====================================================================================================================
rv4s_voc <- function(df) {
  vo <- rv3_ord(rv4_rows(df, c("voice", "verbatim"))); ne <- rv3_ord(rv4_rows(df, c("need", "key_need", "driver"))); ct <- rv3_ord(rv4_rows(df, c("ctq", "requirement")))
  if (nrow(vo) < 1 || nrow(ne) < 1 || nrow(ct) < 1) return(NULL)
  vr <- vapply(seq_len(nrow(vo)), function(i) rv4s_ref(vo, i), ""); nr <- vapply(seq_len(nrow(ne)), function(i) rv4s_ref(ne, i), ""); np <- vapply(seq_len(nrow(ne)), function(i) rv4s_pref(ne, i), "")
  cr <- vapply(seq_len(nrow(ct)), function(i) rv4s_ref(ct, i), ""); cp <- vapply(seq_len(nrow(ct)), function(i) rv4s_pref(ct, i), "")
  # rows: one per CTQ, grouped by need, grouped by voice
  W <- 1180; colx <- c(20, 400, 760); colw <- c(330, 300, 400); rh <- 70
  order_ct <- unlist(lapply(vr, function(v) unlist(lapply(which(np == v), function(j) which(cp == nr[j]))))); order_ct <- unique(c(order_ct, seq_len(nrow(ct))))
  yC <- setNames(seq_along(order_ct), cr[order_ct]); H <- 60 + length(order_ct) * rh + 10
  ypos <- function(k) 60 + (k - .5) * rh
  yN <- vapply(seq_len(nrow(ne)), function(j) { k <- yC[cr[cp == nr[j]]]; k <- k[!is.na(k)]; if (length(k)) mean(ypos(k)) else NA }, 0)
  yV <- vapply(seq_len(nrow(vo)), function(i) { y <- yN[np == vr[i]]; y <- y[!is.na(y)]; if (length(y)) mean(y) else NA }, 0)
  P <- c(rv4_svgtxt(colx[1] + colw[1] / 2, 30, "VOICE OF THE CUSTOMER (verbatim)", 13, "#8E44AD", "800"), rv4_svgtxt(colx[2] + colw[2] / 2, 30, "KEY NEED (the issue behind it)", 13, "#2E86C1", "800"),
         rv4_svgtxt(colx[3] + colw[3] / 2, 30, "CRITICAL TO QUALITY (measurable)", 13, "#1E8449", "800"))
  box <- function(x, y, w, h, fill, stroke, lines, tcol = RV3_INK, it = FALSE) paste0(sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="10" fill="%s" stroke="%s" stroke-width="2"/>', x, y - h / 2, w, h, fill, stroke),
    rv3_tspans(lines, x + 12, y - (length(lines) - 1) * 7.5 + 4, 15, 12.5, tcol, "600", "start", if (it) "font-style:italic;" else ""))
  for (i in seq_len(nrow(vo))) { if (is.na(yV[i])) next; src <- rv4_t(rv2_col(vo, "series_name")[i])
    P <- c(P, sprintf('<g data-anim-step="%d">', i), box(colx[1], yV[i], colw[1], 54, "#F5EEF8", "#8E44AD", rv3_wrap(paste0("\u201C", rv4_t(vo$label_text[i]), "\u201D"), 44, 2), RV3_INK, TRUE),
      if (nzchar(src)) rv4_svgtxt(colx[1] + colw[1] - 8, yV[i] + 23, src, 10, RV3_MUTED, "400", "end") else "", '</g>') }
  k0 <- nrow(vo)
  for (j in seq_len(nrow(ne))) { if (is.na(yN[j])) next; v <- match(np[j], vr)
    P <- c(P, sprintf('<g data-anim-step="%d">', k0 + 1), if (!is.na(v) && !is.na(yV[v])) sprintf('<path d="M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="none" stroke="#8E44AD" stroke-width="2"/>', colx[1] + colw[1], yV[v], colx[1] + colw[1] + 40, yV[v], colx[2] - 40, yN[j], colx[2], yN[j]) else "",
      box(colx[2], yN[j], colw[2], 46, "#EBF5FB", "#2E86C1", rv3_wrap(rv4_t(ne$label_text[j]), 38, 2)), '</g>') }
  for (k in seq_along(order_ct)) { i <- order_ct[k]; y <- ypos(k); n0 <- match(cp[i], nr)
    tg <- rv4_t(ct$value_numeric[i]); un <- rv4_t(ct$unit_label[i]); lo <- rv4_t(ct$axis_min[i]); hi <- rv4_t(ct$axis_max[i]); me <- rv4_t(ct$metric_name[i])
    spec <- paste0(if (nzchar(me)) paste0(me, ": ") else "", if (nzchar(tg)) paste0("target ", tg, " ", un) else "", if (nzchar(lo) || nzchar(hi)) sprintf(" (limits %s to %s)", if (nzchar(lo)) lo else "-", if (nzchar(hi)) hi else "-") else "")
    P <- c(P, sprintf('<g data-anim-step="%d">', k0 + 2), if (!is.na(n0) && !is.na(yN[n0])) sprintf('<path d="M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="none" stroke="#2E86C1" stroke-width="2"/>', colx[2] + colw[2], yN[n0], colx[2] + colw[2] + 30, yN[n0], colx[3] - 30, y, colx[3], y) else "",
      box(colx[3], y, colw[3], 58, "#E9F7EF", "#1E8449", c(rv3_wrap(rv4_t(ct$label_text[i]), 48, 1), rv3_wrap(spec, 50, 2)), RV3_INK), '</g>') }
  svg <- rv3_svg(W, H, paste(P, collapse = ""), rv3_anim_caps(c(vapply(seq_len(nrow(vo)), function(i) paste0("\u201C", rv4_t(vo$label_text[i]), "\u201D"), ""), "The needs behind the words", "Measurable CTQs with targets")))
  rows <- lapply(order_ct, function(i) { n0 <- match(cp[i], nr); v0 <- if (is.na(n0)) NA else match(np[n0], vr)
    c(if (is.na(v0)) "" else rv4_e(rv4_t(vo$label_text[v0])), if (is.na(n0)) "" else rv4_e(rv4_t(ne$label_text[n0])), paste0('<b>', rv4_e(rv4_t(ct$label_text[i])), '</b>'), rv4_e(rv4_t(ct$metric_name[i])),
      rv4_e(trimws(paste(rv4_t(ct$value_numeric[i]), rv4_t(ct$unit_label[i])))), rv4_e(rv4_t(ct$axis_min[i])), rv4_e(rv4_t(ct$axis_max[i]))) })
  paste0(svg, rv3_table(c("Customer voice", "Key need", "CTQ", "Measure", "Target", "LSL", "USL"), rows, c("22%", "17%", "18%", "15%", "10%", "9%", "9%")))
}

# =====================================================================================================================
# 14. BALANCED SCORECARD (Kaplan & Norton 1992)
# =====================================================================================================================
RV4S_BSC <- list(financial = c("Financial", "To succeed financially, how should we appear to our shareholders?", "#1E8449"),
                 customer = c("Customer", "To achieve our vision, how should we appear to our customers?", "#2E86C1"),
                 internal_process = c("Internal business processes", "To satisfy our shareholders and customers, what processes must we excel at?", "#E67E22"),
                 learning_growth = c("Learning and growth", "To achieve our vision, how will we sustain our ability to change and improve?", "#8E44AD"))
rv4s_bsc <- function(df) {
  o <- rv3_ord(rv4_rows(df, c("objective"))); if (nrow(o) < 4) return(NULL)
  p <- rv4_role(o); p[grepl("financ", p)] <- "financial"; p[grepl("custom", p)] <- "customer"; p[grepl("intern|process", p)] <- "internal_process"; p[grepl("learn|growth|people", p)] <- "learning_growth"
  if (length(unique(p[p %in% names(RV4S_BSC)])) < 4) return(NULL)
  vision <- rv3_tf(df, "sub_text"); if (!nzchar(vision)) vision <- "Vision and strategy"
  box <- function(k, area) { d <- o[p == k, , drop = FALSE]; c0 <- RV4S_BSC[[k]][3]
    tr <- paste(vapply(seq_len(nrow(d)), function(i) sprintf('<tr><td style="padding:4px 6px;border-top:1px solid #E1E8EA;font-weight:700;">%s</td><td style="padding:4px 6px;border-top:1px solid #E1E8EA;">%s</td><td style="padding:4px 6px;border-top:1px solid #E1E8EA;">%s</td><td style="padding:4px 6px;border-top:1px solid #E1E8EA;">%s</td></tr>',
      rv4_e(rv4_t(d$label_text[i])), rv4_e(rv4_t(d$metric_name[i])), rv4_e(rv4_t(d$series_name[i])), rv4_e(rv4_t(d$sub_text[i]))), ""), collapse = "")
    sprintf('<div data-anim-step="%d" style="grid-area:%s;background:#fff;border:2px solid %s;border-radius:10px;overflow:hidden;"><div style="background:%s;color:#fff;padding:7px 10px;"><div style="font-weight:800;font-size:15px;">%s</div><div style="font-size:11px;opacity:.9;font-style:italic;">%s</div></div><table data-no-colwidth="1" style="width:100%%;border-collapse:collapse;table-layout:fixed;font-size:11.5px;color:%s;"><thead><tr style="background:%s;"><th style="text-align:left;padding:4px 6px;width:30%%;">Objectives</th><th style="text-align:left;padding:4px 6px;width:24%%;">Measures</th><th style="text-align:left;padding:4px 6px;width:18%%;">Targets</th><th style="text-align:left;padding:4px 6px;">Initiatives</th></tr></thead><tbody>%s</tbody></table></div>',
            match(k, names(RV4S_BSC)) + 1L, area, c0, c0, RV4S_BSC[[k]][1], RV4S_BSC[[k]][2], RV3_INK, rv2_tint(c0, .12), tr) }
  arrow <- function(area, ch) sprintf('<div style="grid-area:%s;display:flex;align-items:center;justify-content:center;font-size:26px;color:%s;font-weight:800;">%s</div>', area, RV3_MUTED, ch)
  grid <- paste0('<div style="display:grid;grid-template-columns:1fr 46px 260px 46px 1fr;grid-template-rows:auto 40px auto 40px auto;gap:6px;grid-template-areas:',
    "'. . f . .' '. . a1 . .' 'c a2 v a3 i' '. . a4 . .' '. . l . .';", '">',
    box("financial", "f"), box("customer", "c"), box("internal_process", "i"), box("learning_growth", "l"),
    arrow("a1", "\u2195"), arrow("a2", "\u2194"), arrow("a3", "\u2194"), arrow("a4", "\u2195"),
    sprintf('<div data-anim-step="1" style="grid-area:v;display:flex;align-items:center;justify-content:center;"><div style="width:240px;height:240px;border-radius:120px;background:%s;color:#fff;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:24px;box-sizing:border-box;"><div style="font-size:12px;letter-spacing:1px;color:#9FD9D4;font-weight:800;">VISION AND STRATEGY</div><div style="font-size:14px;font-weight:700;margin-top:6px;line-height:1.35;">%s</div></div></div>', RV3_INK, rv4_e(vision)),
    '</div>')
  # the grid wants the financial / learning boxes as wide as the centre column plus arrows: widen them
  grid <- sub("grid-template-areas:'. . f . .' '. . a1 . .' 'c a2 v a3 i' '. . a4 . .' '. . l . .';", "grid-template-areas:'f f f f f' '. . a1 . .' 'c a2 v a3 i' '. . a4 . .' 'l l l l l';", grid, fixed = TRUE)
  paste0('<div data-anim-caps="', htmltools::htmlEscape(as.character(jsonlite::toJSON(c("Vision and strategy", vapply(RV4S_BSC, function(k) k[1], "")))), attribute = TRUE), '">', grid, '</div>',
         rv3_note(sprintf('%d objectives across the four perspectives (Kaplan & Norton, 1992). Each objective carries its measure, target and initiative; learning and growth drives the processes, which drive the customer results, which drive the financial results.', nrow(o))))
}

# =====================================================================================================================
# Prompts
# =====================================================================================================================
rv4s_prompt <- function(type, sep) {
  T <- function(extra = "") paste0('Title block:\n[component_type]: title\n[layout_role]: title\n[label_text]: <diagram title>\n', extra, '\n')
  it <- function(a, b = "another") paste0('<', a, '>', sep, '<', b, '>')
  num <- 'Numbers are plain (no units, no % sign, no thousands separators). '
  switch(type,
  house_of_quality = paste0('DIAGRAM_TYPE = house_of_quality (QFD House of Quality). Give the customer requirements (WHATs) with their importance, the technical requirements (HOWs) with the direction ',
    'of improvement and a target, the relationship of each WHAT to each HOW (9 strong, 3 medium, 1 weak - only where there is one), the correlations between HOWs for the roof, and a competitive rating. ',
    'The app draws the house and computes the technical importance, relative weight and priority - do NOT compute them. ', num, '\n\n',
    T(paste0('[sub_text]: <the product or service>\n[items_packed]: <our product name>', sep, '<competitor 1>', sep, '<competitor 2> (the products in the competitive assessment, ours first)')),
    'For EACH customer requirement (4-8):\n[component_type]: customer_requirement\n[layout_role]: node\n[component_ref]: <C1, C2 ...>\n[sequence_order]: <1..n>\n[label_text]: <the requirement in the customer\'s words, at most 8 words>\n',
    '[value_numeric]: <importance 1-5>\n[items_packed]: <rating 1-5 of our product>', sep, '<rating of competitor 1>', sep, '<rating of competitor 2> (same order as the title list)\n\n',
    'For EACH technical requirement (4-8):\n[component_type]: technical_requirement\n[layout_role]: node\n[component_ref]: <T1, T2 ...>\n[sequence_order]: <1..n>\n[label_text]: <measurable characteristic, at most 5 words>\n',
    '[quadrant_position]: <up (more is better) | down (less is better) | target (hit a value)>\n[value_numeric]: <the target value>\n[unit_label]: <its unit>\n[axis_max]: <technical difficulty 1-5>\n\n',
    'For EACH relationship (at least one per requirement):\n[component_type]: relationship\n[layout_role]: cell\n[component_ref]: <C ref>\n[parent_ref]: <T ref>\n[value_numeric]: <9|3|1>\n\n',
    'For EACH correlation between two technical requirements (the roof, 3-8):\n[component_type]: correlation\n[layout_role]: roof\n[component_ref]: <T ref>\n[parent_ref]: <other T ref>\n[label_text]: <++ strong positive | + positive | - negative | -- strong negative>\n'),
  gage_rr = paste0('DIAGRAM_TYPE = gage_rr (crossed Gage R&R study, AIAG average-and-range method). Give the RAW READINGS only: 2 or 3 operators, 5-10 parts, 2 or 3 trials each, realistic for the measurement ',
    '(parts must differ more than the measurement noise unless the user describes a poor gauge). The app computes EV, AV, GRR, PV, %GRR, ndc and draws the charts - do NOT compute them. ', num, '\n\n',
    T('[metric_name]: <the characteristic measured, e.g. "Shaft diameter (mm)">\n[unit_label]: <unit>\n[axis_min]: <lower specification limit, else N/A>\n[axis_max]: <upper specification limit, else N/A>'),
    'For EACH operator x part (one block per combination, e.g. 3 operators x 10 parts = 30 blocks):\n[component_type]: measurement\n[layout_role]: node\n[series_name]: <operator name, e.g. A, B, C>\n',
    '[grid_col]: <part number 1..p>\n[items_packed]: <trial 1 reading>', sep, '<trial 2 reading>', sep, '<trial 3 reading, if 3 trials>\n'),
  fmea_table = paste0('DIAGRAM_TYPE = fmea_table (process FMEA worksheet). One block per failure mode (4-10), with the ratings on the 1-10 AIAG scales (severity of the effect, occurrence of the cause, ',
    'detection by the current controls - 10 = cannot detect). The app computes RPN and the action priority - do NOT compute them.\n\n', T('[sub_text]: <the process>'),
    'For EACH failure mode:\n[component_type]: failure_mode\n[layout_role]: row\n[sequence_order]: <1..n>\n[metric_name]: <process step or function>\n[label_text]: <the failure mode>\n[sub_text]: <its effect on the customer or the next step>\n',
    '[series_name]: <the cause>\n[severity]: <1-10>\n[occurrence]: <1-10>\n[detection]: <1-10>\n',
    '[items_packed]: Prevention: <current prevention control>', sep, 'Detection: <current detection control>', sep, 'Action: <recommended action>', sep, 'Owner: <who, by when>', sep, 'After: <S/O/D expected after the action, e.g. 8/2/3>\n'),
  smed_analysis = paste0('DIAGRAM_TYPE = smed_analysis (Single-Minute Exchange of Die). List every changeover activity in the order done today with its duration now, whether it is done with the machine stopped ',
    '(internal) or running (external), and what SMED does to it: kept internal, converted to external, or eliminated, with the new duration. The app draws the before / after timelines and totals. ', num, '\n\n',
    T('[sub_text]: <the machine or process and the changeover>\n[unit_label]: <min or s>'),
    'For EACH activity (6-14):\n[component_type]: activity\n[layout_role]: <internal|external> (today)\n[sequence_order]: <1..n>\n[label_text]: <the activity>\n[value_numeric]: <duration today>\n',
    '[quadrant_position]: <internal|external|eliminated> (after SMED)\n[axis_max]: <duration after SMED, 0 if eliminated>\n[sub_text]: <how: separate, convert (prepare in advance, standardise, quick clamps) or streamline (parallel work, remove adjustments)>\n'),
  chaku_chaku_flow = paste0('DIAGRAM_TYPE = chaku_chaku_flow ("load-load" U-shaped cell). Stations in process order; each machine runs automatically while the operator walks the loop loading the next one. ',
    'Give the machine time, the manual load / unload time and the walk to the next station; the app draws the U-cell, the operator loop and checks them against the takt time. ', num, '\n\n',
    T('[sub_text]: <the product and cell>\n[value_numeric]: <takt time>\n[unit_label]: <s>'),
    'For EACH station (4-10):\n[component_type]: station\n[layout_role]: node\n[sequence_order]: <1..n>\n[label_text]: <machine or operation, at most 3 words>\n[value_numeric]: <automatic machine cycle time>\n',
    '[axis_min]: <manual load / unload time>\n[axis_max]: <walking time to the next station>\n[sub_text]: <note: auto-eject, poka-yoke, quality check, else N/A>\n'),
  spaghetti_diagram = paste0('DIAGRAM_TYPE = spaghetti_diagram (movement over a floor plan). Give the floor size, every location with its position on the floor (metres from the top-left corner), ',
    'then every move in the order it happens (repeat moves that are repeated). The app draws the path over the plan and adds up the distance. ', num, '\n\n',
    T('[sub_text]: <whose movement, over what period>\n[axis_max]: <floor width in metres>\n[axis_min]: <floor depth in metres>'),
    'For EACH location (3-8):\n[component_type]: location\n[layout_role]: node\n[component_ref]: <L1, L2 ...>\n[label_text]: <location, at most 3 words>\n[grid_col]: <x position in metres>\n[grid_row]: <y position in metres>\n\n',
    'For EACH move (6-20, in order):\n[component_type]: move\n[layout_role]: edge\n[sequence_order]: <1..n>\n[component_ref]: <from location ref>\n[parent_ref]: <to location ref>\n[value_numeric]: <metres walked if known, else N/A>\n[label_text]: <why the move happens, at most 6 words>\n'),
  check_sheet = paste0('DIAGRAM_TYPE = check_sheet (tally check sheet). Count how often each defect or event happened in each period; the app draws the tally marks, totals and shares. ', num, '\n\n',
    T(paste0('[sub_text]: <what is counted, where, by whom>\n[items_packed]: <period 1 name>', sep, '<period 2 name>', sep, '<period 3 name> (3-7 periods, e.g. Mon ... Fri or Week 1 ...)')),
    'For EACH defect / event type (3-8):\n[component_type]: tally_row\n[layout_role]: row\n[sequence_order]: <1..n>\n[label_text]: <defect or event>\n[items_packed]: <count in period 1>', sep, '<count in period 2>', sep, '<... one count per period, same order>\n'),
  five_s = paste0('DIAGRAM_TYPE = five_s (5S workplace organisation). Exactly 5 blocks in order: Sort (Seiri), Set in order (Seiton), Shine (Seiso), Standardise (Seiketsu), Sustain (Shitsuke).\n\n', T('[sub_text]: <the workplace>'),
    'For EACH S:\n[component_type]: s_step\n[layout_role]: node\n[sequence_order]: <1..5>\n[label_text]: <Sort|Set in order|Shine|Standardise|Sustain>\n[sub_text]: <what it means in this workplace, one sentence>\n',
    '[items_packed]: ', it("specific action"), ' (2-3)\n[value_numeric]: <current audit score 0-5, else N/A>\n'),
  seven_wastes = paste0('DIAGRAM_TYPE = seven_wastes (the 7 wastes of lean, TIM WOOD, plus an 8th - unused skills - only if relevant). One block per waste in this order: Transport, Inventory, Motion, Waiting, ',
    'Overproduction, Over-processing, Defects (, Skills).\n\n', T('[sub_text]: <the process>\n[unit_label]: <unit of impact, e.g. hours a week or GBP a month>'),
    'For EACH waste:\n[component_type]: waste\n[layout_role]: node\n[sequence_order]: <1..7 or 8>\n[label_text]: <the waste name>\n[sub_text]: <where it shows up in this process, one sentence>\n',
    '[items_packed]: ', it("example or counter-measure"), '\n[value_numeric]: <estimated impact in unit_label, else N/A>\n'),
  five_lean_principles = paste0('DIAGRAM_TYPE = five_lean_principles (Womack & Jones, Lean Thinking). Exactly 5 blocks in order: Value, Value stream, Flow, Pull, Perfection.\n\n', T('[sub_text]: <the organisation or process>'),
    'For EACH principle:\n[component_type]: principle\n[layout_role]: node\n[sequence_order]: <1..5>\n[label_text]: <Value|Value stream|Flow|Pull|Perfection>\n[sub_text]: <what it means here, one sentence>\n[items_packed]: ', it("specific action"), ' (2-3)\n'),
  poka_yoke_devices = paste0('DIAGRAM_TYPE = poka_yoke_devices (mistake-proofing, Shingo). One block per device (3-8). Classify each by METHOD (contact, fixed_value or motion_step) and FUNCTION (control = the process cannot continue; ',
    'warning = a signal flags the mistake).\n\n', T('[sub_text]: <the process>'),
    'For EACH device:\n[component_type]: device\n[layout_role]: <contact|fixed_value|motion_step>\n[quadrant_position]: <control|warning>\n[sequence_order]: <1..n>\n[label_text]: <the device, at most 6 words>\n',
    '[metric_name]: <the mistake it stops, at most 10 words>\n[sub_text]: <how it works, one sentence>\n[series_name]: <process step>\n'),
  cost_of_quality = paste0('DIAGRAM_TYPE = cost_of_quality (PAF model: prevention, appraisal, internal failure, external failure). 2-4 cost items per category with realistic yearly costs. The app totals them and works out ',
    'the cost of good vs poor quality and the share of revenue. ', num, '\n\n', T('[sub_text]: <the organisation and year>\n[unit_label]: <currency, e.g. GBP>\n[value_numeric]: <yearly revenue, else N/A>'),
    'For EACH cost item:\n[component_type]: cost_item\n[layout_role]: <prevention|appraisal|internal_failure|external_failure>\n[label_text]: <the cost item, e.g. "Training", "Scrap", "Warranty claims">\n[value_numeric]: <yearly cost>\n',
    '[sub_text]: <one line of context>\n[color_hint]: <"hidden" for a hidden cost such as lost sales or reputation, else N/A>\n'),
  voice_of_customer = paste0('DIAGRAM_TYPE = voice_of_customer (VOC translation tree). Turn what customers SAY into the need behind it and then into measurable CTQs with a target and limits.\n\n', T('[sub_text]: <the product or service>'),
    'For EACH customer verbatim (2-4):\n[component_type]: voice\n[layout_role]: node\n[component_ref]: <V1, V2 ...>\n[label_text]: <what the customer said, in their words>\n[series_name]: <source: survey, complaint, interview ...>\n\n',
    'For EACH key need (1-2 per verbatim):\n[component_type]: need\n[layout_role]: node\n[component_ref]: <N1 ...>\n[parent_ref]: <its V ref>\n[label_text]: <the need behind the words>\n\n',
    'For EACH CTQ (1-2 per need):\n[component_type]: ctq\n[layout_role]: node\n[component_ref]: <Q1 ...>\n[parent_ref]: <its N ref>\n[label_text]: <the CTQ requirement>\n[metric_name]: <how it is measured>\n',
    '[value_numeric]: <target>\n[unit_label]: <unit>\n[axis_min]: <lower limit, else N/A>\n[axis_max]: <upper limit, else N/A>\n'),
  balanced_scorecard = paste0('DIAGRAM_TYPE = balanced_scorecard (Kaplan & Norton). 2-3 objectives in each of the four perspectives, each with its measure, target and initiative.\n\n',
    T('[sub_text]: <the vision and strategy in one sentence>'),
    'For EACH objective:\n[component_type]: objective\n[layout_role]: <financial|customer|internal_process|learning_growth>\n[sequence_order]: <1..n within its perspective>\n[label_text]: <the objective>\n',
    '[metric_name]: <the measure>\n[series_name]: <the target, e.g. "+10% by 2027">\n[sub_text]: <the initiative that delivers it>\n'),
  NULL)
}

rv4s_fun <- function(type) switch(type, house_of_quality = rv4s_hoq, gage_rr = rv4s_gage, fmea_table = rv4s_fmea, smed_analysis = rv4s_smed, chaku_chaku_flow = rv4s_chaku,
  spaghetti_diagram = rv4s_spaghetti, check_sheet = rv4s_check, five_s = rv4s_fives, seven_wastes = rv4s_wastes, five_lean_principles = rv4s_lean5, poka_yoke_devices = rv4s_poka,
  cost_of_quality = rv4s_coq, voice_of_customer = rv4s_voc, balanced_scorecard = rv4s_bsc, NULL)
rv4_any_prompt <- function(type, sep) rv4_prompt(type, sep) %||% rv4s_prompt(type, sep)
RV4_TYPES <- unique(c(RV4_STRATEGY, RV4S_TYPES))
