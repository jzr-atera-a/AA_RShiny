# R/bns/utils_render_v3.R  (22 Dec 2026, R app 1.4.28)
# Nine new Strategic Analysis frameworks, drawn by the app (Claude only supplies the content and the raw numbers; every
# derived figure - shares, conversion rates, learning rates, loop type, lead-time shares, RAG status - is COMPUTED here):
#   venn_diagram       Venn diagram, 2 to 8 sets (slider), named overlaps placed in their real region, callout lists
#   issue_tree         Issue tree (logic tree), 3-4 layers, MECE check, analysis plan
#   pyramid_principle  Minto Pyramid (governing thought / arguments / evidence) with a validation verdict
#   feedback_loop      Systems thinking causal loop: polarity per link, reinforcing / balancing computed, leverage points
#   supply_chain_map   Hexagon supply chain: stages, icons, callouts, lead-time shares and the bottleneck
#   customer_funnel    Acquisition funnel: step conversion, drop-off, biggest leak, overall conversion, CAC
#   experience_curve   Henderson / BCG experience curve on log-log axes: fitted learning rate per series, forecast
#   marketing_mix      4Ps / 7Ps: radar of current vs target strength, gap per P, cards
#   bsc_strategy_map   Balanced Scorecard strategy map: 4 perspectives, cause-and-effect arrows, KPI table with RAG
#   spider_chart       (1.4.29) Spider / radar analysis, 3-16 axes, 1-5 profiles, own scale per axis, weighted scores, gaps
# Everything is inline SVG / HTML with inline styles, so the screen, the saved HTML, PDF and PNG look the same.

RV3_TYPES <- c("venn_diagram", "issue_tree", "pyramid_principle", "feedback_loop", "supply_chain_map",
               "customer_funnel", "experience_curve", "marketing_mix", "bsc_strategy_map", "spider_chart")
RV3_FONT <- "Segoe UI,Helvetica,Arial,sans-serif"
RV3_INK <- "#002C3C"; RV3_MUTED <- "#4A5A63"
# Paul Tol "bright" (colour-blind safe) plus two extra, for sets / branches / stages
RV3_PAL <- c("#4477AA", "#EE6677", "#228833", "#CCBB44", "#66CCEE", "#AA3377", "#E67E22", "#008A82")

rv3_num <- function(x) suppressWarnings(as.numeric(gsub("[^0-9eE.+-]", "", as.character(x %||% NA))))
rv3_txt <- function(x) { x <- as.character(x %||% ""); if (!length(x) || is.na(x[1]) || !rv2_real(x[1])) "" else trimws(x[1]) }
rv3_fmt <- function(v, d = 0) if (is.na(v)) "-" else formatC(v, format = "f", digits = d, big.mark = ",")
rv3_pct <- function(v, d = 1) if (is.na(v) || !is.finite(v)) "-" else paste0(formatC(100 * v, format = "f", digits = d), "%")
rv3_rows <- function(df, ct) { b <- rv2_body(df); b[tolower(trimws(b$component_type)) %in% ct, , drop = FALSE] }
rv3_ord <- function(d) d[order(suppressWarnings(as.integer(d$sequence_order)), seq_len(nrow(d))), , drop = FALSE]
rv3_sub <- function(df) { t <- df[df$component_type == "title", , drop = FALSE]; if (nrow(t)) rv3_txt(t$sub_text[1]) else "" }
rv3_tf <- function(df, col) { t <- df[df$component_type == "title", , drop = FALSE]; if (nrow(t) && col %in% names(t)) rv3_txt(t[[col]][1]) else "" }
rv3_src <- function(df) { it <- unlist(lapply(df$items_packed, rv2_items)); unique(it[rv2_is_source(it)]) }
rv3_items <- function(x) { it <- rv2_items(x); it[!rv2_is_source(it)] }

# word wrap to n characters, at most `max` lines (the last one ends with an ellipsis when cut)
rv3_wrap <- function(s, n = 22, max = 4) {
  s <- gsub("\\s+", " ", trimws(as.character(s %||% ""))); if (!nzchar(s)) return(character(0))
  w <- strsplit(s, " ", fixed = TRUE)[[1]]; out <- character(0); cur <- ""
  for (x in w) { if (!nzchar(cur)) cur <- x else if (nchar(cur) + 1 + nchar(x) <= n) cur <- paste(cur, x) else { out <- c(out, cur); cur <- x } }
  out <- c(out, cur)
  if (length(out) > max) { if (exists("hub_cut_note")) hub_cut_note(s, n * max); out <- out[seq_len(max)]
    out[max] <- if (nchar(out[max]) + 1 <= n) paste0(out[max], "\u2026") else paste0(sub("\\s*\\S*$", "", out[max]), "\u2026") }
  out
}
rv3_tspans <- function(lines, x, y, lh = 15, size = 13, col = RV3_INK, weight = "400", anchor = "middle", style = "") {
  if (!length(lines)) return("")
  paste0(sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="%s" font-size="%s" font-weight="%s" fill="%s"%s>', x, y, anchor, RV3_FONT, size, weight, col,
                 if (nzchar(style)) paste0(' style="', style, '"') else ""),
         paste(sprintf('<tspan x="%.1f" dy="%s">%s</tspan>', x, c(0, rep(lh, length(lines) - 1)), rv2_e(lines)), collapse = ""), '</text>')
}
# 1.4.29: how much of the page width each diagram fills (screen, saved HTML, PDF, PNG). Wide pictures 60-80%,
# tall / long ones 80-90%. max-height:none overrides the stylesheet cap (.diagram-card svg {max-height:520px}).
RV3_WIDTH_PCT <- c(venn_diagram = 72, issue_tree = 90, pyramid_principle = 82, feedback_loop = 75, supply_chain_map = 90,
                   customer_funnel = 85, experience_curve = 80, marketing_mix = 75, bsc_strategy_map = 90, spider_chart = 78)
RV3_STATE <- new.env()
# 1.4.32 Animate: a renderer marks its content in story order (data-anim-step on <g>) and gives one caption per step;
# www/js/hub_anim.js reveals the steps in that order and sends packets along the arrows of each step.
rv3_anim_caps <- function(caps) sprintf(' data-anim-caps="%s"', htmltools::htmlEscape(as.character(jsonlite::toJSON(unname(as.character(caps)))), attribute = TRUE))
rv3_step <- function(k, ...) paste0('<g data-anim-step="', k, '">', paste0(..., collapse = ""), '</g>')
rv3_svg <- function(w, h, inner, extra = "") {
  if (!grepl("data-anim", extra, fixed = TRUE) && !grepl("data-anim-step", inner, fixed = TRUE)) extra <- paste0(extra, ' data-anim="reveal"')   # 1.4.32: charts are drawn in reading order
  pct <- RV3_STATE$pct %||% 80
  if (h > 1.15 * w) pct <- max(pct, 85)   # long vertical pictures: 85-90%
  sprintf('<div style="overflow-x:auto;max-width:100%%;"><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d" preserveAspectRatio="xMidYMin meet" style="width:%d%%;max-width:none;min-width:min(100%%,%dpx);height:auto;max-height:none !important;display:block;margin:4px auto 0;font-family:%s;" role="img"%s>%s</svg></div>',
          round(w), round(h), round(w), round(h), round(pct), round(w * 0.6), RV3_FONT, extra, inner)
}
rv3_arrow_defs <- function(id, col) sprintf('<marker id="%s" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="%s"/></marker>', id, col)
rv3_table <- function(head, rows, widths = NULL, align = NULL) {
  th <- paste(sprintf('<th style="background:%s;color:#fff;padding:7px 9px;text-align:left;font-size:12.5px;%s">%s</th>', RV3_INK,
                      if (is.null(widths)) "" else paste0("width:", widths, ";"), head), collapse = "")
  tr <- vapply(seq_along(rows), function(i) paste0('<tr style="background:', if (i %% 2) "#FFFFFF" else "#F4FAF9", ';">',
    paste(sprintf('<td style="padding:6px 9px;border-bottom:1px solid #E1E8EA;font-size:12.5px;color:%s;vertical-align:top;%s">%s</td>', RV3_INK,
                  if (is.null(align)) "" else paste0("text-align:", align, ";"), rows[[i]]), collapse = ""), '</tr>'), "")
  paste0('<table data-no-colwidth="1" style="width:100%;border-collapse:collapse;table-layout:fixed;margin-top:14px;white-space:normal;overflow-wrap:anywhere;"><thead><tr>', th, '</tr></thead><tbody>', paste(tr, collapse = ""), '</tbody></table>')
}
rv3_chip <- function(txt, bg, fg = "#fff") sprintf('<span style="display:inline-block;padding:2px 8px;border-radius:10px;background:%s;color:%s;font-size:11.5px;font-weight:700;margin:1px 3px 1px 0;">%s</span>', bg, fg, rv2_e(txt))
rv3_note <- function(html) paste0('<div style="margin-top:12px;padding:10px 14px;background:#F4FAF9;border-left:4px solid #008A82;border-radius:6px;font-size:13px;color:', RV3_INK, ';line-height:1.5;">', html, '</div>')
rv3_status_col <- function(s) { s <- tolower(rv3_txt(s))
  if (grepl("^(support|valid|confirm|true|yes|done|green|on track)", s)) "#228833" else if (grepl("^(part|amber|mixed|some)", s)) "#CCBB44" else
  if (grepl("^(not|reject|no|false|red|refut)", s)) "#EE6677" else "#95A5A6" }   # open / untested: grey

# ---- small white line icons drawn in SVG (no icon font: they print the same in PNG / PDF) ------------------------------
rv3_icon <- function(kind, cx, cy, s = 22, col = "#FFFFFF", sw = 2.4) {
  k <- tolower(rv3_txt(kind)); st <- sprintf('fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round"', col, sw)
  P <- function(...) sprintf(...)
  if (grepl("target|goal|aim", k)) return(P('<circle cx="%.1f" cy="%.1f" r="%.1f" %s/><circle cx="%.1f" cy="%.1f" r="%.1f" %s/><circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>', cx, cy, s, st, cx, cy, s * .55, st, cx, cy, s * .16, col))
  if (grepl("people|team|user|person|customer|consumer", k)) return(P('<circle cx="%.1f" cy="%.1f" r="%.1f" %s/><path d="M%.1f,%.1f q%.1f,-%.1f %.1f,0" %s/>%s', cx, cy - s * .35, s * .32, st, cx - s * .62, cy + s * .7, s * .62, s * .9, s * 1.24, st,
    if (grepl("people|team", k)) P('<circle cx="%.1f" cy="%.1f" r="%.1f" %s/><circle cx="%.1f" cy="%.1f" r="%.1f" %s/>', cx - s * .75, cy - s * .1, s * .22, st, cx + s * .75, cy - s * .1, s * .22, st) else ""))
  if (grepl("arrow|spread|pressure|move", k)) return(paste0(P('<circle cx="%.1f" cy="%.1f" r="%.1f" %s/>', cx, cy, s * .22, st),
    paste(vapply(c(0, 90, 180, 270), function(a) { r <- a * pi / 180; x2 <- cx + cos(r) * s; y2 <- cy + sin(r) * s
      P('<path d="M%.1f,%.1f L%.1f,%.1f M%.1f,%.1f L%.1f,%.1f M%.1f,%.1f L%.1f,%.1f" %s/>', cx + cos(r) * s * .38, cy + sin(r) * s * .38, x2, y2,
        x2, y2, x2 - cos(r + .6) * s * .35, y2 - sin(r + .6) * s * .35, x2, y2, x2 - cos(r - .6) * s * .35, y2 - sin(r - .6) * s * .35, st) }, ""), collapse = "")))
  if (grepl("warn|risk|problem|alert|danger", k)) return(P('<path d="M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f Z" %s/><path d="M%.1f,%.1f L%.1f,%.1f" %s/><circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>',
    cx, cy - s, cx + s * 1.05, cy + s * .8, cx - s * 1.05, cy + s * .8, st, cx, cy - s * .35, cx, cy + s * .25, st, cx, cy + s * .52, sw * .7, col))
  if (grepl("cycle|loop|repeat|recycl|return", k)) return(P('<path d="M%.1f,%.1f A%.1f,%.1f 0 0 1 %.1f,%.1f M%.1f,%.1f A%.1f,%.1f 0 0 1 %.1f,%.1f M%.1f,%.1f l%.1f,%.1f l%.1f,%.1f M%.1f,%.1f l%.1f,%.1f l%.1f,%.1f" %s/>',
    cx - s * .85, cy - s * .2, s * .85, s * .85, cx + s * .7, cy - s * .5, cx + s * .85, cy + s * .2, s * .85, s * .85, cx - s * .7, cy + s * .5,
    cx + s * .7, cy - s * .5, -s * .1, -s * .38, 0, 0, cx - s * .7, cy + s * .5, s * .1, s * .38, 0, 0, st))
  if (grepl("money|price|cost|cash|revenue|profit|financ", k)) return(P('<circle cx="%.1f" cy="%.1f" r="%.1f" %s/><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="%.1f" font-weight="700" fill="%s">\u00A3</text>', cx, cy, s, st, cx, cy + s * .42, RV3_FONT, s * 1.2, col))
  if (grepl("chart|data|metric|measure|growth|kpi", k)) return(P('<path d="M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f M%.1f,%.1f v-%.1f M%.1f,%.1f v-%.1f M%.1f,%.1f v-%.1f" %s/>',
    cx - s, cy - s, cx - s, cy + s, cx + s, cy + s, cx - s * .45, cy + s * .7, s * .6, cx + s * .05, cy + s * .7, s * 1.1, cx + s * .55, cy + s * .7, s * 1.5, st))
  if (grepl("gear|process|operat|system|engine", k)) return(P('<circle cx="%.1f" cy="%.1f" r="%.1f" %s/><circle cx="%.1f" cy="%.1f" r="%.1f" fill="none" stroke="%s" stroke-width="%.1f" stroke-dasharray="%.1f,%.1f"/>', cx, cy, s * .38, st, cx, cy, s * .82, col, sw * 2.2, s * .42, s * .42))
  if (grepl("clock|time|delay|wait", k)) return(P('<circle cx="%.1f" cy="%.1f" r="%.1f" %s/><path d="M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f" %s/>', cx, cy, s, st, cx, cy - s * .6, cx, cy, cx + s * .45, cy + s * .25, st))
  if (grepl("raw|material|box|package|parcel|product", k)) return(rv3_icon_box(cx, cy - s * .1, s * .9, col, sw))
  if (grepl("supplier|warehouse|storage|stock|inventory|distribution c", k)) return(P('<path d="M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f Z M%.1f,%.1f h%.1f M%.1f,%.1f h%.1f M%.1f,%.1f v-%.1f h%.1f v%.1f" %s/>',
    cx - s, cy + s, cx - s, cy - s * .3, cx, cy - s, cx + s, cy - s * .3, cx + s, cy + s, cx - s * .55, cy + s * .2, s * 1.1, cx - s * .55, cy + s * .55, s * 1.1, cx - s * .55, cy + s, s * 1.1, s * 1.1, s * 1.1, st))
  if (grepl("factory|manufactur|plant|produc|make", k)) return(P('<path d="M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f Z M%.1f,%.1f v-%.1f h%.1f v%.1f" %s/>',
    cx - s, cy + s, cx - s, cy - s * .1, cx - s * .4, cy - s * .5, cx - s * .4, cy - s * .1, cx + s * .2, cy - s * .5, cx + s * .2, cy - s * .1, cx + s * .5, cy - s * .1, cx + s, cy - s * .1, cx + s, cy + s,
    cx + s * .55, cy - s * .1, s * .9, s * .35, s * .9, st))
  if (grepl("truck|transport|deliver|logist|ship|freight|distribut", k)) return(P('<path d="M%.1f,%.1f h%.1f v%.1f h-%.1f Z M%.1f,%.1f h%.1f l%.1f,%.1f v%.1f h-%.1f" %s/><circle cx="%.1f" cy="%.1f" r="%.1f" %s/><circle cx="%.1f" cy="%.1f" r="%.1f" %s/>',
    cx - s, cy - s * .6, s * 1.2, s * 1.2, s * 1.2, cx + s * .2, cy - s * .2, s * .45, s * .35, s * .3, s * .5, s * .8, st, cx - s * .55, cy + s * .75, s * .22, st, cx + s * .55, cy + s * .75, s * .22, st))
  if (grepl("store|retail|shop|market", k)) return(P('<path d="M%.1f,%.1f h%.1f l%.1f,%.1f h-%.1f Z M%.1f,%.1f v%.1f h%.1f v-%.1f M%.1f,%.1f v-%.1f h%.1f v%.1f" %s/>',
    cx - s * .85, cy - s, s * 1.7, s * .3, s * .55, s * 2.3, cx - s * .85, cy - s * .45, s * 1.45, s * 1.7, s * 1.45, cx - s * .2, cy + s, s * .6, s * .4, s * .6, st))
  if (grepl("plane|air", k)) return(P('<path d="M%.1f,%.1f L%.1f,%.1f M%.1f,%.1f L%.1f,%.1f M%.1f,%.1f L%.1f,%.1f" %s/>', cx - s, cy + s * .2, cx + s, cy - s * .2, cx - s * .2, cy - s * .9, cx + s * .15, cy + s * .9, cx - s * .85, cy - s * .35, cx - s * .7, cy + s * .55, st))
  if (grepl("leaf|green|sustain|eco", k)) return(P('<path d="M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f M%.1f,%.1f L%.1f,%.1f" %s/>', cx - s, cy + s, cx - s, cy - s * .3, cx, cy - s, cx + s, cy - s, cx + s, cy, cx, cy + s, cx - s, cy + s, cx - s, cy + s, cx + s * .2, cy - s * .2, st))
  P('<circle cx="%.1f" cy="%.1f" r="%.1f" %s/><circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/>', cx, cy, s * .7, st, cx, cy, s * .2, col)
}
# the raw-material / package icon: a cube drawn with two paths
rv3_icon_box <- function(cx, cy, s, col, sw) {
  st <- sprintf('fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round"', col, sw)
  sprintf('<path d="M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f Z M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f M%.1f,%.1f L%.1f,%.1f" %s/>',
          cx, cy - s, cx + s, cy - s * .5, cx, cy, cx - s, cy - s * .5, cx - s, cy - s * .5, cx - s, cy + s * .55, cx, cy + s * 1.05, cx + s, cy + s * .55,
          cx, cy, cx, cy + s * 1.05, st) |> paste0(sprintf('<path d="M%.1f,%.1f L%.1f,%.1f" %s/>', cx + s, cy + s * .55, cx + s, cy - s * .5, st))
}

# =====================================================================================================================
# 1. VENN DIAGRAM (2-8 sets)
# =====================================================================================================================
rv3_venn <- function(df) {
  sets <- rv3_ord(rv3_rows(df, c("set", "circle", "group")))
  ints <- rv3_rows(df, c("intersection", "overlap", "core"))
  n <- min(8L, nrow(sets)); if (n < 2) return(NULL)
  sets <- sets[seq_len(n), , drop = FALSE]
  W <- 1240; H <- if (n <= 3) 900 else 980; cx <- W / 2; cy <- H / 2 + 10
  if (n == 2) { d <- 120; R <- 215; ang <- c(pi, 0) }
  else if (n == 3) { d <- 135; R <- 215; ang <- c(-150, -30, 90) * pi / 180 }
  else { d <- 150 + 6 * (n - 4); R <- 190 + 4 * (n - 4); ang <- (-90 - 180 / n + 360 * (seq_len(n) - 1) / n) * pi / 180 }
  px <- cx + d * cos(ang); py <- cy + d * sin(ang)
  col <- RV3_PAL[seq_len(n)]
  # sample the canvas once: which sets cover each point
  gx <- seq(cx - d - R, cx + d + R, by = 5); gy <- seq(cy - d - R, cy + d + R, by = 5)
  G <- expand.grid(x = gx, y = gy); M <- sapply(seq_len(n), function(i) (G$x - px[i])^2 + (G$y - py[i])^2 <= R^2)
  if (!is.matrix(M)) M <- matrix(M, ncol = n)
  key <- apply(M, 1, function(r) paste(which(r), collapse = "&"))
  spot <- function(members, exact = TRUE) {
    target <- paste(sort(members), collapse = "&")
    ok <- if (exact) key == target else apply(M[, members, drop = FALSE], 1, all)
    if (!any(ok)) return(NULL)
    xs <- G$x[ok]; ys <- G$y[ok]; mx <- mean(xs); my <- mean(ys)
    j <- which.min((xs - mx)^2 + (ys - my)^2); c(xs[j], ys[j], sum(ok))
  }
  parse_members <- function(id, lab) {
    s <- tolower(rv3_txt(id)); if (s %in% c("all", "core", "centre", "center")) return(seq_len(n))
    m <- suppressWarnings(as.integer(unlist(regmatches(s, gregexpr("[0-9]+", s)))))
    m <- sort(unique(m[!is.na(m) & m >= 1 & m <= n])); if (length(m) >= 2) m else NULL
  }
  defs <- '<defs><filter id="vnShadow" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="1.5" stdDeviation="2" flood-opacity=".25"/></filter></defs>'
  circ <- sprintf('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" fill-opacity="%.2f" stroke="%s" stroke-width="2.5"/>', px, py, R, col, if (n <= 3) .62 else .42, col)   # one per set (1.4.36: Play steps)
  # set names in each set's own (exclusive) region
  setlab <- character(0); callouts <- character(0)
  bb <- rbind(c(min(px - R), min(py - R), max(px + R), max(py + R)))   # what is drawn: circles, then callouts (to crop the picture)
  for (i in seq_len(n)) {
    p <- spot(i) %||% c(px[i] + cos(ang[i]) * R * .55, py[i] + sin(ang[i]) * R * .55, 0)
    nm <- toupper(rv3_txt(sets$label_text[i])); sb <- rv3_txt(sets$sub_text[i])
    nl <- rv3_wrap(nm, if (n <= 3) 16 else 12, 2)
    fs <- min(if (n <= 4) 18 else 15, floor((if (n <= 3) 210 else 150) / max(1, max(nchar(nl))) / 0.62))
    setlab <- c(setlab, rv3_step(i, rv3_tspans(nl, p[1], p[2] - (if (nzchar(sb)) 8 else 0) - (length(nl) - 1) * 9, 18, fs, "#FFFFFF", "800", style = "paint-order:stroke;stroke:rgba(0,0,0,.35);stroke-width:3px;"),
                if (nzchar(sb)) rv3_tspans(rv3_wrap(paste0("(", sb, ")"), 20, 2), p[1], p[2] + 12 + (length(nl) - 1) * 9, 15, 12.5, "#FFFFFF", "600", style = "paint-order:stroke;stroke:rgba(0,0,0,.35);stroke-width:3px;") else ""))
    # the set's own members, outside the circle, in the set's colour
    it <- rv3_items(sets$items_packed[i]); if (!length(it)) next
    ox <- cx + (d + R + 26) * cos(ang[i]); oy <- cy + (d + R + 26) * sin(ang[i])
    anc <- if (cos(ang[i]) > .3) "start" else if (cos(ang[i]) < -.3) "end" else "middle"
    lines <- unlist(lapply(it[seq_len(min(7, length(it)))], function(t) { w <- rv3_wrap(t, 34, 2); c(paste0("\u2022 ", w[1]), if (length(w) > 1) paste0("   ", w[-1])) }))
    hh <- 20 + 16 * length(lines); top <- if (sin(ang[i]) < -.3) oy - hh else if (sin(ang[i]) > .3) oy + 4 else oy - hh / 2
    wmax <- 7.2 * max(nchar(c(nm, lines))); x0 <- if (anc == "start") ox else if (anc == "end") ox - wmax else ox - wmax / 2
    bb <- rbind(bb, c(x0, top, x0 + wmax, top + hh + 4))
    callouts <- c(callouts, rv3_step(i, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="%s" font-size="14" font-weight="800" fill="%s">%s</text>', ox, top + 14, anc, RV3_FONT, col[i], rv2_e(nm)),
                  rv3_tspans(lines, ox, top + 33, 16, 13, "#37474F", "400", anc)))
  }
  # numbered overlap badges in the real region (letters A, B, ...; the core gets a target)
  rows <- list(); badges <- character(0); k <- 0
  if (nrow(ints)) for (r in seq_len(nrow(ints))) {
    m <- parse_members(ints$node_id[r], ints$label_text[r]); if (is.null(m)) next
    k <- k + 1; tag <- LETTERS[(k - 1) %% 26 + 1]; core <- length(m) == n
    p <- spot(m); exact <- !is.null(p)
    if (exact && core && n == 3) {   # the core also gets a pointer and its name outside, as on the d.school diagram
      lx <- max(px + R) + 30; nmc <- rv3_wrap(toupper(rv3_txt(ints$label_text[r])), 18, 2)
      badges <- c(badges, sprintf('<path d="M%.1f,%.1f L%.1f,%.1f" stroke="#5D6D7E" stroke-width="1.6"/>', p[1] + 22, p[2], lx - 8, p[2]),
                  rv3_tspans(nmc, lx, p[2] + 6 - (length(nmc) - 1) * 10, 21, 18, "#37474F", "800", "start"))
      bb <- rbind(bb, c(lx, p[2] - 30, lx + 11.5 * max(nchar(nmc)), p[2] + 30))
    }
    if (exact && !core && n <= 3) {   # room to name the overlap next to its badge
      badges <- c(badges, rv3_tspans(rv3_wrap(rv3_txt(ints$label_text[r]), 14, 2), p[1], p[2] + 30, 13, 11.5, "#FFFFFF", "700", style = "paint-order:stroke;stroke:rgba(0,0,0,.45);stroke-width:3px;"))
    }
    if (exact) badges <- c(badges, if (core && n >= 3) sprintf('<g filter="url(#vnShadow)"><circle cx="%.1f" cy="%.1f" r="20" fill="#C0392B" stroke="#fff" stroke-width="3"/><circle cx="%.1f" cy="%.1f" r="12" fill="none" stroke="#fff" stroke-width="3"/><circle cx="%.1f" cy="%.1f" r="4.5" fill="#fff"/></g>', p[1], p[2], p[1], p[2], p[1], p[2])
      else sprintf('<g filter="url(#vnShadow)"><circle cx="%.1f" cy="%.1f" r="14" fill="#fff" stroke="%s" stroke-width="2.5"/><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="13" font-weight="800" fill="%s">%s</text></g>', p[1], p[2], RV3_INK, p[1], p[2] + 4.5, RV3_FONT, RV3_INK, tag))
    chips <- paste(vapply(m, function(j) rv3_chip(rv3_txt(sets$label_text[j]), col[j]), ""), collapse = "")
    rows[[length(rows) + 1]] <- c(if (core && n >= 3) rv3_chip("\u25CE core", "#C0392B") else rv3_chip(tag, RV3_INK),
      paste0(chips, if (!exact) '<div style="font-size:11px;color:#7F8C8D;">(these sets have no area of their own in this layout, so this overlap is listed here only)</div>' else ""),
      paste0('<b>', rv2_e(rv3_txt(ints$label_text[r])), '</b>', if (nzchar(rv3_txt(ints$sub_text[r]))) paste0('<div style="color:', RV3_MUTED, ';margin-top:2px;">Criterion: ', rv2_e(rv3_txt(ints$sub_text[r])), '</div>') else ""),
      paste(rv2_e(rv3_items(ints$items_packed[r])), collapse = "<br>"))
  }
  # crop the picture to what is drawn (no empty band above or below)
  x0 <- min(bb[, 1]) - 16; y0 <- min(bb[, 2]) - 16; x1 <- max(bb[, 3]) + 16; y1 <- max(bb[, 4]) + 16
  vn_caps <- c(vapply(seq_len(n), function(i) paste0(rv3_txt(sets$label_text[i]), if (nzchar(rv3_txt(sets$sub_text[i]))) paste0(" (", rv3_txt(sets$sub_text[i]), ")") else ""), ""),
               if (length(rows)) paste0("Where they overlap: ", length(rows), " combination", if (length(rows) == 1) "" else "s") else "Where the sets overlap")
  inner <- paste0(defs, paste(vapply(seq_len(n), function(i) rv3_step(i, circ[i]), ""), collapse = ""), paste(setlab, collapse = ""), rv3_step(n + 1, paste(badges, collapse = "")), paste(callouts, collapse = ""))
  svg <- sprintf('<div style="overflow-x:auto;max-width:100%%;"><svg xmlns="http://www.w3.org/2000/svg" viewBox="%.0f %.0f %.0f %.0f" width="%.0f" height="%.0f" style="width:%.0f%%;max-width:none;height:auto;max-height:none !important;display:block;margin:4px auto 0;font-family:%s;" role="img"%s>%s</svg></div>',
                 x0, y0, x1 - x0, y1 - y0, x1 - x0, y1 - y0, RV3_STATE$pct %||% 72, RV3_FONT, rv3_anim_caps(vn_caps), inner)
  pairs <- if (n >= 2) choose(n, 2) else 0
  note <- rv3_note(sprintf('<b>%d sets</b>, %d overlap%s described (out of %d possible pairs, plus larger groups). %s',
    n, length(rows), if (length(rows) == 1) "" else "s", pairs,
    if (n >= 4) "With 4 or more sets, circles cannot show every combination; overlaps with no area of their own are marked in the table." else "Every region of the diagram is a real combination of the sets."))
  tab <- if (length(rows)) rv3_table(c("", "Sets that overlap", "Overlap and criterion", "What sits there"), rows, c("6%", "26%", "34%", "34%")) else ""
  paste0(svg, note, tab)
}

# =====================================================================================================================
# 2. ISSUE TREE
# =====================================================================================================================
rv3_issue_tree <- function(df) {
  nd <- rv3_rows(df, c("issue_node", "node", "issue", "question"))
  if (nrow(nd) < 2) return(NULL)
  id <- vapply(seq_len(nrow(nd)), function(i) { v <- rv3_txt(nd$node_id[i]); if (nzchar(v)) v else paste0("n", i) }, "")
  par <- vapply(seq_len(nrow(nd)), function(i) rv3_txt(nd$parent_id[i]), ""); par[!par %in% id] <- ""
  roots <- which(!nzchar(par)); if (!length(roots)) roots <- 1L
  if (length(roots) > 1) { par[roots[-1]] <- id[roots[1]]; roots <- roots[1] }
  depth <- integer(length(id)); kids <- lapply(id, function(x) which(par == x))
  so <- suppressWarnings(as.integer(nd$sequence_order)); so[is.na(so)] <- seq_along(so)[is.na(so)]
  kids <- lapply(kids, function(k) k[order(so[k])])
  set_depth <- function(i, d) { depth[i] <<- d; for (c in kids[[i]]) set_depth(c, d + 1) }; set_depth(roots, 0)
  L <- max(depth) + 1; boxW <- 250; gap <- 74; rowH <- 74; padT <- 64
  labs <- lapply(seq_along(id), function(i) rv3_wrap(rv3_txt(nd$label_text[i]), 34, 5))
  rh <- vapply(labs, function(l) max(rowH, 18 * length(l) + 18 + 12), 0)
  ypos <- numeric(length(id)); nextY <- 0
  place <- function(i) { if (!length(kids[[i]])) { ypos[i] <<- nextY + (rh[i] - rowH) / 2; nextY <<- nextY + rh[i] } else { for (c in kids[[i]]) place(c); ypos[i] <<- mean(range(ypos[kids[[i]]])) } }
  place(roots)
  H <- padT + nextY + 40; W <- 30 + L * boxW + (L - 1) * gap + 30
  xpos <- 30 + depth * (boxW + gap)
  # colour of each layer-2 branch, inherited below
  bcol <- rep(RV3_INK, length(id)); br <- kids[[roots]]
  for (j in seq_along(br)) { cl <- RV3_PAL[(j - 1) %% length(RV3_PAL) + 1]; paint <- function(i) { bcol[i] <<- cl; for (c in kids[[i]]) paint(c) }; paint(br[j]) }
  frames <- paste(vapply(seq_len(L), function(l) { x <- 30 + (l - 1) * (boxW + gap) - 12
    sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="8" fill="none" stroke="#B0BEC5" stroke-width="1.5" stroke-dasharray="5,5"/><rect x="%.1f" y="10" width="120" height="30" rx="6" fill="%s"/><text x="%.1f" y="31" text-anchor="middle" font-family="%s" font-size="16" font-weight="800" fill="#fff">Layer %d</text>',
            x, 50, boxW + 24, H - 64, x + (boxW + 24) / 2 - 60, RV3_INK, x + (boxW + 24) / 2, RV3_FONT, l) }, ""), collapse = "")
  boxes <- character(0); lines <- character(0)
  for (i in seq_along(id)) {
    lab <- labs[[i]]; bh <- max(44, 18 * length(lab) + 18); y <- padT + ypos[i] + (rowH - bh) / 2 - 4
    fill <- if (depth[i] == 0) "#E8ECEE" else rv2_tint(bcol[i], if (depth[i] == 1) .30 else .16)
    st <- rv3_txt(nd$metric_name[i]); pr <- rv3_num(nd$value_numeric[i])
    boxes <- c(boxes, sprintf('<g data-anim-step="%d">', depth[i] + 1L), sprintf('<rect x="%.1f" y="%.1f" width="%d" height="%.1f" rx="6" fill="%s" stroke="%s" stroke-width="%s"/>', xpos[i], y, boxW, bh, fill, if (depth[i] == 0) "#95A5A6" else bcol[i], if (depth[i] == 1) "2" else "1.2"),
      rv3_tspans(lab, xpos[i] + boxW / 2, y + bh / 2 - (length(lab) - 1) * 9 + 4.5, 18, 13.5, RV3_INK, if (depth[i] <= 1) "700" else "500"),
      if (nzchar(st)) sprintf('<circle cx="%.1f" cy="%.1f" r="6" fill="%s" stroke="#fff" stroke-width="1.5"><title>%s</title></circle>', xpos[i] + boxW - 9, y + 9, rv3_status_col(st), rv2_e(st)) else "",
      if (!is.na(pr) && pr >= 4) sprintf('<text x="%.1f" y="%.1f" font-family="%s" font-size="12" font-weight="800" fill="#C0392B">\u2605</text>', xpos[i] + 5, y + 14, RV3_FONT) else "", '</g>')
    if (length(kids[[i]])) {
      x1 <- xpos[i] + boxW; yc <- padT + ypos[i] + rowH / 2 - 4; xm <- x1 + gap / 2
      ys <- padT + ypos[kids[[i]]] + rowH / 2 - 4
      lines <- c(lines, sprintf('<g data-anim-step="%d">', depth[i] + 2L), sprintf('<path d="M%.1f,%.1f H%.1f M%.1f,%.1f V%.1f" fill="none" stroke="#7F8C8D" stroke-width="1.6"/>', x1, yc, xm, xm, min(ys, yc), max(ys, yc)),
                 paste(sprintf('<path d="M%.1f,%.1f H%.1f" fill="none" stroke="#7F8C8D" stroke-width="1.6" marker-end="url(#itArr)"/>', xm, ys, xpos[kids[[i]]] - 4), collapse = ""), '</g>')
    }
  }
  nl <- vapply(seq_len(L), function(l) sum(depth == l - 1), 0L)
  caps <- vapply(seq_len(L), function(l) if (l == 1) "Layer 1: the key question to answer" else if (l == L)
    sprintf("Layer %d: %d end questions to answer (the star marks the priorities)", l, nl[l]) else sprintf("Layer %d: %d questions split the one before, with no overlap and no gaps", l, nl[l]), "")
  svg <- rv3_svg(W, H, paste0('<defs>', rv3_arrow_defs("itArr", "#7F8C8D"), '</defs>', frames, paste(lines, collapse = ""), paste(boxes, collapse = "")), rv3_anim_caps(caps))
  # checks and plan
  single <- which(vapply(kids, length, 1L) == 1)
  leaves <- which(!vapply(kids, length, 1L))
  kind <- tolower(rv3_tf(df, "metric_name"))
  chk <- c(sprintf("<b>%d layers</b>, %d branches under the key question, %d end questions to answer.", L, length(br), length(leaves)),
           if (length(single)) sprintf("Check MECE: %s %s only one sub-question - a single child is not a breakdown; split it or merge it into its parent.",
                                       paste(sprintf("\u201C%s\u201D", rv2_e(vapply(single, function(i) rv3_txt(nd$label_text[i]), ""))), collapse = ", "), if (length(single) == 1) "has" else "have") else
             "Every question is split into two or more parts (each split should be mutually exclusive and collectively exhaustive).",
           if (grepl("how", kind)) "This is a <b>solution (how) tree</b>: the end questions are options to act on." else if (grepl("why", kind)) "This is a <b>diagnostic (why) tree</b>: the end questions are possible causes to test." else "")
  pr_of <- function(i) { v <- rv3_num(nd$value_numeric[i]); if (is.na(v)) 0 else v }
  ord <- leaves[order(-vapply(leaves, pr_of, 0), match(bcol[leaves], RV3_PAL))]
  rows <- lapply(ord, function(i) {
    b <- i; while (depth[b] > 1) b <- match(par[b], id)
    c(rv3_chip(rv3_wrap(rv3_txt(nd$label_text[b]), 38, 1), bcol[i]), paste0('<b>', rv2_e(rv3_txt(nd$label_text[i])), '</b>'),
      rv2_e(rv3_txt(nd$sub_text[i])), paste(rv2_e(rv3_items(nd$items_packed[i])), collapse = "<br>"),
      if (nzchar(rv3_txt(nd$metric_name[i]))) rv3_chip(rv3_txt(nd$metric_name[i]), rv3_status_col(nd$metric_name[i])) else "",
      if (pr_of(i) > 0) rv3_fmt(pr_of(i)) else "")
  })
  paste0(svg, rv3_note(paste(chk[nzchar(chk)], collapse = " ")),
         '<div style="font-weight:700;color:', RV3_INK, ';margin-top:14px;">Analysis plan (end questions, highest priority first)</div>',
         rv3_table(c("Branch", "Question", "Hypothesis / answer so far", "Analysis or data needed", "Status", "Priority"), rows, c("16%", "22%", "22%", "24%", "9%", "7%")))
}

# =====================================================================================================================
# 3. PYRAMID PRINCIPLE (hypothesis / idea validation)
# =====================================================================================================================
rv3_pyramid <- function(df) {
  g <- rv3_rows(df, c("governing_thought", "governing", "answer", "key_message"))
  a <- rv3_ord(rv3_rows(df, c("argument", "supporting_argument", "key_line")))
  ev <- rv3_rows(df, c("evidence", "fact", "data"))
  if (!nrow(g) || !nrow(a)) return(NULL)
  K <- min(5, nrow(a)); a <- a[seq_len(K), , drop = FALSE]
  akey <- vapply(seq_len(K), function(i) { v <- suppressWarnings(as.integer(a$sequence_order[i])); if (is.na(v)) i else v }, 1L)
  evk <- suppressWarnings(as.integer(gsub("[^0-9]", "", as.character(ev$parent_id))))
  W <- 1060; H <- 620; x0 <- 150; x1 <- W - 30; top <- 30; yA <- 230; yB <- 410; yC <- 560
  mid <- (x0 + x1) / 2   # the pyramid widens downwards: narrow top (the answer), wide base (the evidence)
  xl <- function(y) mid - (y - top) / (yC - top) * ((x1 - x0) / 2); xr <- function(y) mid + (y - top) / (yC - top) * ((x1 - x0) / 2)
  # bands: triangle (governing thought), middle band split into K, bottom band (evidence)
  tri <- sprintf('<path d="M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f Z" fill="%s"/>', mid, top, xr(yA - 6), yA - 6, xl(yA - 6), yA - 6, RV3_INK)
  sh <- function(y0, y1, fill) sprintf('<path d="M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f Z" fill="%s"/>', xl(y0), y0, xr(y0), y0, xr(y1), y1, xl(y1), y1, fill)
  midband <- sh(yA, yB - 6, "#B9D3E6"); botband <- sh(yB, yC, "#DDE9F2")
  gl <- rv3_wrap(rv3_txt(g$label_text[1]), 25, 5)
  gy <- yA - 14 - 16 * length(gl)
  gov <- paste0(sprintf('<text x="%.1f" y="%.1f" text-anchor="start" font-family="%s" font-size="13" font-weight="800" fill="%s">Governing thought</text><text x="%.1f" y="%.1f" text-anchor="start" font-family="%s" font-size="11.5" fill="%s">the core message or answer</text><line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#90A4AE" stroke-width="1.2"/>',
                         xr(yA - 70) + 30, yA - 74, RV3_FONT, RV3_INK, xr(yA - 70) + 30, yA - 58, RV3_FONT, RV3_MUTED, xr(yA - 70) + 4, yA - 70, xr(yA - 70) + 24, yA - 70),
                rv3_tspans(gl, mid, gy + 12, 16, 13, "#E8F1F6", "600"))
  segs <- character(0); evcount <- integer(K); stat <- character(K)
  ym <- (yA + yB) / 2; wA <- (xr(ym) - xl(ym)); for (i in seq_len(K)) {
    sx <- xl(ym) + (i - .5) * wA / K
    if (i > 1) { dxl <- xl(ym) + (i - 1) * wA / K; f <- (dxl - mid) / (wA / 2)   # dividers follow the slope of the sides
      segs <- c(segs, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#FFFFFF" stroke-width="2"/>', mid + f * (xr(yA + 6) - mid), yA + 6, mid + f * (xr(yB - 32) - mid), yB - 32)) }
    stat[i] <- rv3_txt(a$metric_name[i]); evcount[i] <- sum(evk == akey[i], na.rm = TRUE)
    sc <- rv3_status_col(stat[i])
    segs <- c(segs, sprintf('<circle cx="%.1f" cy="%.1f" r="17" fill="#FFFFFF" stroke="%s" stroke-width="2.5"/><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="16" font-weight="800" fill="%s">%d</text>', sx, yA + 30, RV3_INK, sx, yA + 36, RV3_FONT, RV3_INK, i),
      sprintf('<circle cx="%.1f" cy="%.1f" r="6" fill="%s" stroke="#fff" stroke-width="1.5"/>', sx + 14, yA + 17, sc),
      rv3_tspans(rv3_wrap(rv3_txt(a$label_text[i]), if (K >= 5) 15 else if (K == 4) 18 else 24, 5), sx, yA + 70, 15, 12.5, RV3_INK, "700"))
  }
  segs <- c(segs, sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#7FA6C3" stroke-width="1"/><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="12" fill="%s">The main reasons that support the answer</text>',
                          xl(yB - 26), yB - 26, xr(yB - 26), yB - 26, mid, yB - 12, RV3_FONT, RV3_MUTED))
  evbox <- sprintf('<circle cx="%.1f" cy="%.1f" r="19" fill="none" stroke="%s" stroke-width="2.2"/><path d="M%.1f,%.1f l11,11" stroke="%s" stroke-width="3" stroke-linecap="round"/><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="24" font-weight="800" fill="%s">Evidence</text><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="13.5" fill="%s">%d facts, analyses, data points and examples (%s)</text>',
                   mid, yB + 38, RV3_INK, mid + 13, yB + 51, RV3_INK, mid, yB + 92, RV3_FONT, RV3_INK, mid, yB + 116, RV3_FONT, RV3_MUTED, nrow(ev), paste0("per argument: ", paste(evcount, collapse = " \u00B7 ")))
  arrow <- sprintf('<line x1="118" y1="%.1f" x2="118" y2="%.1f" stroke="%s" stroke-width="2.5" stroke-dasharray="2,5" marker-end="url(#ppArr)"/><text x="104" y="%.1f" text-anchor="end" font-family="%s" font-size="13" font-weight="700" fill="%s"><tspan x="104" dy="0">Communicate</tspan><tspan x="104" dy="16">top down</tspan></text>',
                   top + 10, yC - 10, RV3_INK, (top + yC) / 2 - 8, RV3_FONT, RV3_INK)
  caps <- c("Governing thought: the answer comes first", sprintf("%d arguments support it; the dot shows how well each is supported", K),
            sprintf("Evidence: %d facts, analyses and data points behind the arguments", nrow(ev)), "Communicate top down: the answer, then the reasons, then the proof")
  svg <- rv3_svg(W, H, paste0('<defs>', rv3_arrow_defs("ppArr", RV3_INK), '</defs>', tri, rv3_step(1, gov), rv3_step(2, midband, paste(segs, collapse = "")), rv3_step(3, botband, evbox), rv3_step(4, arrow)), rv3_anim_caps(caps))
  # verdict (computed)
  sup <- sum(vapply(stat, function(s) identical(rv3_status_col(s), "#228833"), TRUE)); bad <- sum(vapply(stat, function(s) identical(rv3_status_col(s), "#EE6677"), TRUE))
  noev <- sum(evcount == 0)
  verdict <- if (sup == K && noev == 0) c("Validated", "#228833") else if (bad > K / 2 || noev > K / 2) c("Not validated yet", "#EE6677") else c("Partly validated", "#CCBB44")
  q <- rv3_txt(g$sub_text[1]); scq <- rv3_items(g$items_packed[1])
  head <- paste0('<div style="display:flex;gap:12px;align-items:center;flex-wrap:wrap;margin-top:10px;">', rv3_chip(verdict[1], verdict[2]),
    sprintf('<span style="font-size:13px;color:%s;">%d of %d arguments supported, %d evidence item%s%s.</span>', RV3_INK, sup, K, nrow(ev), if (nrow(ev) == 1) "" else "s",
            if (noev) sprintf("; %d argument%s without evidence", noev, if (noev == 1) "" else "s") else ""), '</div>',
    if (nzchar(q) || length(scq)) rv3_note(paste0(if (nzchar(q)) paste0('<b>Question answered:</b> ', rv2_e(q)) else "", if (length(scq)) paste0('<br><b>Situation / complication:</b> ', paste(rv2_e(scq), collapse = " \u2192 ")) else "")) else "")
  cards <- paste(vapply(seq_len(K), function(i) {
    e <- ev[!is.na(evk) & evk == akey[i], , drop = FALSE]
    paste0('<div style="flex:1 1 220px;background:#fff;border:1px solid #D5E3E2;border-top:4px solid ', rv3_status_col(stat[i]), ';border-radius:8px;padding:10px 12px;">',
      '<div style="font-weight:800;color:', RV3_INK, ';">', i, '. ', rv2_e(rv3_txt(a$label_text[i])), '</div>',
      if (nzchar(rv3_txt(a$sub_text[i]))) paste0('<div style="font-size:12.5px;color:', RV3_MUTED, ';margin:4px 0;">', rv2_e(rv3_txt(a$sub_text[i])), '</div>') else "",
      if (nzchar(stat[i])) rv3_chip(stat[i], rv3_status_col(stat[i])) else "",
      if (nrow(e)) paste0('<ul style="margin:6px 0 0 16px;padding:0;font-size:12.5px;color:', RV3_INK, ';">', paste(vapply(seq_len(nrow(e)), function(j) {
        v <- rv3_num(e$value_numeric[j]); paste0('<li style="margin:2px 0;">', rv2_e(rv3_txt(e$label_text[j])), if (!is.na(v)) paste0(' <b>(', rv3_fmt(v, if (abs(v) < 10) 1 else 0), ' ', rv2_e(rv3_txt(e$unit_label[j])), ')</b>') else "",
          if (nzchar(rv3_txt(e$sub_text[j]))) paste0('<div style="color:#7F8C8D;font-size:11.5px;">', rv2_e(rv3_txt(e$sub_text[j])), '</div>') else "", '</li>') }, ""), collapse = ""), '</ul>')
      else '<div style="font-size:12px;color:#C0392B;margin-top:6px;">No evidence yet - this argument needs facts before it can support the answer.</div>', '</div>') }, ""), collapse = "")
  paste0(svg, head, '<div style="display:flex;gap:10px;flex-wrap:wrap;margin-top:12px;">', cards, '</div>')
}

# =====================================================================================================================
# 4. FEEDBACK LOOP (systems thinking, causal loop)
# =====================================================================================================================
rv3_feedback <- function(df) {
  nd <- rv3_ord(rv3_rows(df, c("loop_node", "node", "variable", "stage")))
  lv <- rv3_rows(df, c("leverage", "leverage_point", "intervention"))
  n <- min(8, nrow(nd)); if (n < 3) return(NULL); nd <- nd[seq_len(n), , drop = FALSE]
  W <- 1080; H <- 860; cx <- W / 2; cy <- H / 2 + 30; Rr <- 270; r <- 50
  ang <- (-90 + 360 * (seq_len(n) - 1) / n) * pi / 180
  px <- cx + Rr * cos(ang); py <- cy + Rr * sin(ang)
  pol <- vapply(seq_len(n), function(i) { s <- rv3_txt(nd$branch_label[i]); if (grepl("^\\s*(-|\u2212|neg|opposite|o\\b)", s, ignore.case = TRUE)) "-" else "+" }, "")
  dly <- vapply(seq_len(n), function(i) grepl("delay", tolower(rv3_txt(nd$metric_name[i]))), TRUE)
  neg <- sum(pol == "-"); loopR <- neg %% 2 == 0
  mag <- "#E0218A"; arcs <- character(0)
  for (i in seq_len(n)) {
    j <- i %% n + 1; a1 <- ang[i] + (r + 10) / Rr; a2 <- ang[j] - (r + 14) / Rr; if (j == 1) a2 <- a2 + 2 * pi
    sx <- cx + Rr * cos(a1); sy <- cy + Rr * sin(a1); ex <- cx + Rr * cos(a2); ey <- cy + Rr * sin(a2)
    am <- (a1 + a2) / 2; mx <- cx + (Rr + 0) * cos(am); my <- cy + (Rr + 0) * sin(am)
    arcs <- c(arcs, sprintf('<g data-anim-step="%d">', i + 1L), sprintf('<path d="M%.1f,%.1f A%.1f,%.1f 0 0 1 %.1f,%.1f" fill="none" stroke="%s" stroke-width="3" marker-end="url(#flArr)"/>', sx, sy, Rr, Rr, ex, ey, mag),
      sprintf('<circle cx="%.1f" cy="%.1f" r="12" fill="#FFFFFF" stroke="%s" stroke-width="2"/><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="17" font-weight="800" fill="%s">%s</text>',
              mx, my, if (pol[i] == "-") "#C0392B" else "#228833", mx, my + 6, RV3_FONT, if (pol[i] == "-") "#C0392B" else "#228833", if (pol[i] == "-") "\u2212" else "+"),
      if (dly[i]) { tx <- -sin(am); ty <- cos(am); ox <- cx + (Rr) * cos(am + 0.09); oy <- cy + (Rr) * sin(am + 0.09)
        sprintf('<path d="M%.1f,%.1f L%.1f,%.1f M%.1f,%.1f L%.1f,%.1f" stroke="%s" stroke-width="3"/>', ox - 9 * cos(am) - 3 * tx, oy - 9 * sin(am) - 3 * ty, ox + 9 * cos(am) - 3 * tx, oy + 9 * sin(am) - 3 * ty,
                ox - 9 * cos(am) + 3 * tx, oy - 9 * sin(am) + 3 * ty, ox + 9 * cos(am) + 3 * tx, oy + 9 * sin(am) + 3 * ty, RV3_INK) } else "", '</g>')
  }
  nodes <- character(0); bottom <- 0
  for (i in seq_len(n)) {
    nodes <- c(nodes, sprintf('<g data-anim-step="%d">', i), sprintf('<circle cx="%.1f" cy="%.1f" r="%d" fill="#12343B"/>', px[i], py[i], r), rv3_icon(nd$icon_name[i] %||% "", px[i], py[i], 20))
    c1 <- cos(ang[i]); s1 <- sin(ang[i]); lx <- px[i] + c1 * (r + 22); ly <- py[i] + s1 * (r + 22)
    anc <- if (c1 > .35) "start" else if (c1 < -.35) "end" else "middle"
    lab <- rv3_wrap(rv3_txt(nd$label_text[i]), if (anc == "middle") 30 else 20, 2); sb <- rv3_wrap(rv3_txt(nd$sub_text[i]), if (anc == "middle") 40 else 28, 2)
    if (anc == "middle") {   # top or bottom of the ring: the text goes above / below the circle, clear of the arrows
      hh <- 30 + 17 * length(lab) + 14 * length(sb); lx <- px[i]
      ly <- if (s1 < 0) py[i] - r - 12 - hh + 26 else py[i] + r + 34
    }
    bottom <- max(bottom, ly + 18 + 17 * length(lab) + 2 + 14 * max(0, length(sb) - 1) + 6, py[i] + r)   # 1.4.46: the lowest text line
    nodes <- c(nodes, sprintf('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="%s" font-size="30" font-weight="800" fill="%s">%d</text>', lx, ly - 4, anc, RV3_FONT, mag, i),
               rv3_tspans(lab, lx, ly + 18, 17, 15, RV3_INK, "600", anc),
               rv3_tspans(sb, lx, ly + 18 + 17 * length(lab) + 2, 14, 11.5, RV3_MUTED, "400", anc), '</g>')
  }
  centre <- sprintf('<circle cx="%.1f" cy="%.1f" r="86" fill="%s" stroke="%s" stroke-width="2"/><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="46" font-weight="800" fill="%s">%s</text><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="15" font-weight="700" fill="%s">%s loop</text><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="11.5" fill="%s">%d of %d links opposite (\u2212)</text>',
                    cx, cy, if (loopR) "#FDECF4" else "#EAF4EC", if (loopR) mag else "#228833", cx, cy + 4, RV3_FONT, if (loopR) mag else "#228833", if (loopR) "R" else "B",
                    cx, cy + 28, RV3_FONT, RV3_INK, if (loopR) "Reinforcing" else "Balancing", cx, cy + 46, RV3_FONT, RV3_MUTED, neg, n)
  lb <- vapply(seq_len(n), function(i) rv3_txt(nd$label_text[i]), "")
  caps <- c(sprintf("1. %s", lb[1]), vapply(2:n, function(k) sprintf("%s %s %s", lb[k - 1], if (pol[k - 1] == "-") "pushes the opposite way on" else "pushes the same way on", lb[k]), ""),
            sprintf("%s %s %s: the loop closes - a %s loop", lb[n], if (pol[n] == "-") "pushes the opposite way on" else "pushes the same way on", lb[1], if (loopR) "reinforcing" else "balancing"))
  H <- max(H, ceiling(bottom + 18))   # 1.4.46 (owner, 25 Dec 2026): the text under the bottom node was cut off and the block below overlapped it
  svg <- rv3_svg(W, H, paste0('<defs>', rv3_arrow_defs("flArr", mag), '</defs>', paste(arcs, collapse = ""), rv3_step(n + 1, centre), paste(nodes, collapse = "")), rv3_anim_caps(caps))
  expl <- if (loopR) "An even number of opposite (\u2212) links makes a <b>reinforcing loop</b>: each turn pushes the system further the same way (a virtuous or a vicious circle). It grows until something outside the loop limits it." else
    "An odd number of opposite (\u2212) links makes a <b>balancing loop</b>: the system pushes back and settles towards a goal or a limit. Delays in it cause overshoot and oscillation."
  rows <- lapply(seq_len(n), function(i) { j <- i %% n + 1; c(sprintf("%d \u2192 %d", i, j), paste0(rv2_e(rv3_txt(nd$label_text[i])), " \u2192 ", rv2_e(rv3_txt(nd$label_text[j]))),
    rv3_chip(if (pol[i] == "-") "\u2212 opposite" else "+ same", if (pol[i] == "-") "#C0392B" else "#228833"), if (dly[i]) "delay" else "", rv2_e(rv3_txt(nd$items_packed[i]) |> (\(x) paste(rv3_items(x), collapse = "; "))())) })
  lev <- if (nrow(lv)) paste0('<div style="font-weight:700;color:', RV3_INK, ';margin-top:14px;">Leverage points (where to intervene)</div><div style="display:flex;gap:10px;flex-wrap:wrap;margin-top:6px;">',
    paste(vapply(seq_len(nrow(lv)), function(k) paste0('<div style="flex:1 1 240px;border:1px solid #D5E3E2;border-left:4px solid ', mag, ';border-radius:8px;padding:9px 11px;font-size:12.5px;"><b>', rv2_e(rv3_txt(lv$label_text[k])), '</b>',
      if (nzchar(rv3_txt(lv$parent_id[k]))) paste0(' <span style="color:', RV3_MUTED, ';">(at stage ', rv2_e(rv3_txt(lv$parent_id[k])), ')</span>') else "",
      if (nzchar(rv3_txt(lv$sub_text[k]))) paste0('<div style="color:', RV3_MUTED, ';margin-top:3px;">', rv2_e(rv3_txt(lv$sub_text[k])), '</div>') else "", '</div>'), ""), collapse = ""), '</div>') else ""
  paste0(svg, rv3_note(expl), rv3_table(c("Link", "From \u2192 to", "Polarity", "Delay", "Why"), rows, c("8%", "34%", "14%", "8%", "36%")), lev)
}

# =====================================================================================================================
# 5. SUPPLY CHAIN MAP (hexagon blocks)
# =====================================================================================================================
rv3_supply_chain <- function(df) {
  st <- rv3_ord(rv3_rows(df, c("chain_stage", "stage", "step", "node")))
  n <- min(8, nrow(st)); if (n < 2) return(NULL); st <- st[seq_len(n), , drop = FALSE]
  hexR <- 64; dx <- 168; up <- 150; dn <- 250; W <- 120 + (n - 1) * dx + 2 * hexR + 40; H <- 410
  cxs <- 60 + hexR + (seq_len(n) - 1) * dx; cys <- ifelse(seq_len(n) %% 2 == 1, up, dn)
  col <- c("#2E86C1", "#17A589", "#8DB33F", "#E59A23", "#B03A2E", "#6C3445", "#2E4053", "#7D3C98")[seq_len(n)]
  hex <- function(x, y, rr) paste(sprintf("%.1f,%.1f", x + rr * cos((0:5) * pi / 3), y + rr * sin((0:5) * pi / 3)), collapse = " ")
  bg <- paste(vapply(seq_len(n), function(i) sprintf('<polygon points="%s" fill="#F1F3F4" stroke="#E5E8EA" stroke-width="1"/>', hex(cxs[i], cys[i], hexR + 22)), ""), collapse = "")
  # the path: in at the left, through each hexagon's lower / upper vertex, out at the right
  path <- character(0); pts <- list(c(20, cys[1]))
  for (i in seq_len(n)) {
    xin <- cxs[i] - hexR; xout <- cxs[i] + hexR
    path <- c(path, sprintf('<path data-anim-flow="1" data-anim-step="%d" d="M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f" fill="none" stroke="%s" stroke-width="7" stroke-linejoin="round" stroke-linecap="round"/>', i,
                            if (i == 1) 20 else cxs[i - 1] + hexR, if (i == 1) cys[1] else cys[i - 1], xin, cys[i], cxs[i] + hexR * cos(if (cys[i] == up) pi / 3 else -pi / 3) - 0, cys[i] + (if (cys[i] == up) 1 else -1) * hexR * sin(pi / 3) * 0 , xout, cys[i], col[i]))
  }
  path <- c(path, sprintf('<path data-anim-flow="1" data-anim-step="%d" d="M%.1f,%.1f L%.1f,%.1f" stroke="%s" stroke-width="7" stroke-linecap="round"/><circle cx="20" cy="%.1f" r="7" fill="%s"/><circle cx="%.1f" cy="%.1f" r="7" fill="%s"/>',
                          n + 1L, cxs[n] + hexR, cys[n], W - 20, cys[n], col[n], cys[1], col[1], W - 20, cys[n], col[n]))
  hexes <- character(0); call <- character(0)
  lt <- vapply(seq_len(n), function(i) rv3_num(st$value_numeric[i]), 0); unit <- rv3_txt(st$unit_label[which(nzchar(vapply(st$unit_label, rv3_txt, "")))[1]] %||% "")
  for (i in seq_len(n)) {
    isUp <- cys[i] == up; risk <- tolower(rv3_txt(st$metric_name[i]))
    hexes <- c(hexes, sprintf('<g data-anim-step="%d">', i), sprintf('<polygon points="%s" fill="#FFFFFF" stroke="%s" stroke-width="5"/>', hex(cxs[i], cys[i], hexR), col[i]),
      rv3_icon(if (nzchar(rv3_txt(st$icon_name[i]))) st$icon_name[i] else st$label_text[i], cxs[i], cys[i] - 4, 22, "#263238", 2.2),
      if (grepl("high", risk)) sprintf('<circle cx="%.1f" cy="%.1f" r="9" fill="#C0392B" stroke="#fff" stroke-width="2"><title>high risk</title></circle><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="12" font-weight="800" fill="#fff">!</text>', cxs[i] + hexR * .62, cys[i] - hexR * .62, cxs[i] + hexR * .62, cys[i] - hexR * .62 + 4.5, RV3_FONT) else "",
      sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="11" font-weight="700" fill="%s">%d</text>', cxs[i], cys[i] + 40, RV3_FONT, col[i], i))
    nm <- rv3_wrap(rv3_txt(st$label_text[i]), 16, 2)
    ny <- if (isUp) cys[i] - hexR - 32 - (length(nm) - 1) * 17 else cys[i] + hexR + 40
    hexes <- c(hexes, rv3_tspans(nm, cxs[i], ny, 17, 16, col[i], "700"), '</g>')
    # callout on the opposite side, with an arrow line
    d <- rv3_wrap(rv3_txt(st$sub_text[i]), 26, 4); if (!length(d)) next
    if (isUp) { y1 <- cys[i] + hexR * .87 + 6; y2 <- y1 + 62; ty <- y2 + 16 } else { y1 <- cys[i] - hexR * .87 - 6; y2 <- y1 - 62; ty <- y2 - 12 - 14 * (length(d) - 1) - (if (!is.na(lt[i])) 16 else 0) }
    call <- c(call, sprintf('<g data-anim-step="%d">', i), sprintf('<line data-anim-flow="0" x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1.3" marker-end="url(#scArr%d)"/>', cxs[i], y1, cxs[i], y2, col[i], i),
              rv3_tspans(d, cxs[i], ty, 14, 11.5, "#607D8B"),
              if (!is.na(lt[i])) sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="12" font-weight="800" fill="%s">%s %s</text>', cxs[i], ty + 14 * length(d) + 2, RV3_FONT, col[i], rv3_fmt(lt[i], if (lt[i] %% 1 == 0) 0 else 1), rv2_e(unit)) else "", '</g>')
  }
  defs <- paste0('<defs>', paste(vapply(seq_len(n), function(i) rv3_arrow_defs(paste0("scArr", i), col[i]), ""), collapse = ""), '</defs>')
  tot0 <- sum(lt, na.rm = TRUE); bn <- if (any(!is.na(lt))) which.max(ifelse(is.na(lt), -Inf, lt)) else NA
  caps <- c(vapply(seq_len(n), function(i) sprintf("%d. %s%s", i, rv3_txt(st$label_text[i]), if (!is.na(lt[i])) sprintf(" - %s %s", rv3_fmt(lt[i], if (lt[i] %% 1 == 0) 0 else 1), unit) else ""), ""),
            if (!is.na(bn)) sprintf("To the customer: %s %s end to end; the longest stage is %s", rv3_fmt(tot0, if (tot0 %% 1 == 0) 0 else 1), unit, rv3_txt(st$label_text[bn])) else "To the customer")
  svg <- rv3_svg(W, H, paste0(defs, bg, paste(path, collapse = ""), paste(hexes, collapse = ""), paste(call, collapse = "")), rv3_anim_caps(caps))
  # lead time, computed
  out <- svg
  if (sum(!is.na(lt)) >= 2) {
    tot <- sum(lt, na.rm = TRUE); b <- which.max(lt)
    bar <- paste(vapply(seq_len(n), function(i) if (is.na(lt[i]) || lt[i] <= 0) "" else sprintf('<div title="%s" style="width:%.2f%%;background:%s;color:#fff;font-size:11px;font-weight:700;padding:5px 4px;overflow:hidden;white-space:nowrap;text-overflow:ellipsis;%s">%s</div>',
      rv2_e(rv3_txt(st$label_text[i])), 100 * lt[i] / tot, col[i], if (i == b) "box-shadow:inset 0 0 0 3px #C0392B;" else "", rv3_pct(lt[i] / tot, 0)), ""), collapse = "")
    out <- paste0(out, '<div style="font-weight:700;color:', RV3_INK, ';margin-top:14px;">End-to-end lead time: ', rv3_fmt(tot, if (tot %% 1 == 0) 0 else 1), ' ', rv2_e(unit), '</div>',
      '<div style="display:flex;border-radius:6px;overflow:hidden;margin-top:6px;">', bar, '</div>',
      rv3_note(sprintf('The longest stage is <b>%s</b> (%s %s, %s of the total) - the first place to look for time to save. %s',
        rv2_e(rv3_txt(st$label_text[b])), rv3_fmt(lt[b], if (lt[b] %% 1 == 0) 0 else 1), rv2_e(unit), rv3_pct(lt[b] / tot, 0),
        { hr <- which(grepl("high", tolower(vapply(st$metric_name, rv3_txt, "")))); if (length(hr)) sprintf("High-risk stage%s: %s.", if (length(hr) > 1) "s" else "", rv2_e(paste(vapply(hr, function(i) rv3_txt(st$label_text[i]), ""), collapse = ", "))) else "" })))
  }
  rows <- lapply(seq_len(n), function(i) c(rv3_chip(i, col[i]), paste0('<b>', rv2_e(rv3_txt(st$label_text[i])), '</b>'), rv2_e(rv3_txt(st$sub_text[i])),
    if (is.na(lt[i])) "" else paste(rv3_fmt(lt[i], if (lt[i] %% 1 == 0) 0 else 1), rv2_e(unit)),
    if (nzchar(rv3_txt(st$metric_name[i]))) rv3_chip(rv3_txt(st$metric_name[i]), switch(substr(tolower(rv3_txt(st$metric_name[i])), 1, 1), h = "#C0392B", m = "#CCBB44", "#228833")) else "",
    paste(rv2_e(rv3_items(st$items_packed[i])), collapse = "<br>")))
  paste0(out, rv3_table(c("#", "Stage", "What happens", "Lead time", "Risk", "Key KPIs / risks"), rows, c("5%", "15%", "30%", "11%", "9%", "30%")))
}

# =====================================================================================================================
# 6. CUSTOMER ACQUISITION FUNNEL
# =====================================================================================================================
rv3_funnel <- function(df) {
  st <- rv3_ord(rv3_rows(df, c("funnel_stage", "stage", "step")))
  n <- min(8, nrow(st)); if (n < 2) return(NULL); st <- st[seq_len(n), , drop = FALSE]
  v <- vapply(seq_len(n), function(i) rv3_num(st$value_numeric[i]), 0)
  if (sum(!is.na(v)) < 2) return(NULL)
  spend <- vapply(seq_len(n), function(i) rv3_num(st$cash_flow[i]), 0); cur <- rv3_tf(df, "unit_label")
  step <- c(NA, v[-1] / v[-n]); mx <- max(v, na.rm = TRUE)
  leak <- if (n >= 2) which.min(ifelse(is.na(step), Inf, step)) else NA
  W <- 1200; topW <- 540; minW <- 150; h <- 70; g <- 8; y0 <- 20; H <- y0 + n * (h + g) + 14; cx <- 470
  wid <- function(i) if (is.na(v[i])) minW else minW + (topW - minW) * sqrt(v[i] / mx)
  col <- colorRampPalette(c("#00A39A", "#2E86C1", "#5B2C6F"))(n)
  parts <- character(0)
  for (i in seq_len(n)) {
    yt <- y0 + (i - 1) * (h + g); w1 <- wid(i); w2 <- if (i < n) wid(i + 1) else w1 * .86
    parts <- c(parts, sprintf('<g data-anim-step="%d">', i), sprintf('<path d="M%.1f,%.1f L%.1f,%.1f L%.1f,%.1f L%.1f,%.1f Z" fill="%s"/>', cx - w1 / 2, yt, cx + w1 / 2, yt, cx + w2 / 2, yt + h, cx - w2 / 2, yt + h, col[i]),
      sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="16" font-weight="800" fill="#fff">%s</text><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="14" fill="#E8F6F5">%s %s</text>',
              cx, yt + 29, RV3_FONT, rv2_e(rv3_txt(st$label_text[i])), cx, yt + 50, RV3_FONT, rv3_fmt(v[i]), rv2_e(rv3_txt(st$unit_label[i]))))
    # right: step conversion and drop-off
    if (i > 1 && !is.na(step[i])) {
      isLeak <- identical(i, leak); colr <- if (isLeak) "#C0392B" else RV3_INK
      parts <- c(parts, sprintf('<path d="M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="none" stroke="%s" stroke-width="2" marker-end="url(#fnArr)"/>', cx + topW / 2 + 20, yt - h / 2 - g, cx + topW / 2 + 52, yt - h / 2, cx + topW / 2 + 52, yt + h / 2 - 10, cx + topW / 2 + 20, yt + h / 2 - 6, "#90A4AE"),
        sprintf('<text x="%.1f" y="%.1f" font-family="%s" font-size="16" font-weight="800" fill="%s">%s</text><text x="%.1f" y="%.1f" font-family="%s" font-size="12" fill="%s">convert \u00B7 %s drop off (%s)%s</text>',
                cx + topW / 2 + 64, yt + 12, RV3_FONT, colr, rv3_pct(step[i]), cx + topW / 2 + 64, yt + 30, RV3_FONT, if (isLeak) "#C0392B" else RV3_MUTED, rv3_pct(1 - step[i]), rv3_fmt(v[i - 1] - v[i]), if (isLeak) " \u2014 biggest leak" else ""))
    }
    # left: channels / tactics
    it <- rv3_items(st$items_packed[i])
    if (length(it)) parts <- c(parts, rv3_tspans(unlist(lapply(it[seq_len(min(3, length(it)))], function(t) rv3_wrap(t, 26, 1))), cx - topW / 2 - 18, yt + 22, 15, 11.5, RV3_MUTED, "400", "end"))
    parts <- c(parts, '</g>')
  }
  caps <- vapply(seq_len(n), function(i) if (i == 1) sprintf("%s: %s %s enter the funnel", rv3_txt(st$label_text[1]), rv3_fmt(v[1]), rv3_txt(st$unit_label[1])) else
    sprintf("%s: %s of them move on%s", rv3_txt(st$label_text[i]), rv3_pct(step[i]), if (identical(i, leak)) " - the biggest leak" else ""), "")
  svg <- rv3_svg(W, H, paste0('<defs>', rv3_arrow_defs("fnArr", "#90A4AE"), '</defs>', paste(parts, collapse = "")), rv3_anim_caps(caps))
  overall <- if (!is.na(v[1]) && !is.na(v[n]) && v[1] > 0) v[n] / v[1] else NA
  totsp <- sum(spend, na.rm = TRUE); cac <- if (totsp > 0 && !is.na(v[n]) && v[n] > 0) totsp / v[n] else NA
  kpi <- function(lab, val, sub = "") sprintf('<div style="flex:1 1 170px;background:#fff;border:1px solid #D5E3E2;border-radius:10px;padding:10px 12px;"><div style="font-size:12px;color:%s;">%s</div><div style="font-size:24px;font-weight:800;color:%s;">%s</div><div style="font-size:11.5px;color:%s;">%s</div></div>', RV3_MUTED, lab, RV3_INK, val, RV3_MUTED, sub)
  kp <- paste0('<div style="display:flex;gap:10px;flex-wrap:wrap;margin-top:10px;">',
    kpi("Overall conversion", rv3_pct(overall, 2), sprintf("%s \u2192 %s", rv2_e(rv3_txt(st$label_text[1])), rv2_e(rv3_txt(st$label_text[n])))),
    if (!is.na(leak)) kpi("Biggest leak", rv3_pct(1 - step[leak]), paste("lost between", rv2_e(rv3_txt(st$label_text[leak - 1])), "and", rv2_e(rv3_txt(st$label_text[leak])))) else "",
    if (!is.na(cac)) kpi("Customer acquisition cost", paste(rv2_e(cur), rv3_fmt(cac, 2)), sprintf("%s %s spent / %s %s", rv2_e(cur), rv3_fmt(totsp), rv3_fmt(v[n]), rv2_e(rv3_txt(st$unit_label[n])))) else "",
    kpi("Stages", n, "top to bottom"), '</div>')
  rows <- lapply(seq_len(n), function(i) c(rv3_chip(i, col[i]), paste0('<b>', rv2_e(rv3_txt(st$label_text[i])), '</b>'), rv3_fmt(v[i]),
    if (i == 1) "" else rv3_pct(step[i]), if (is.na(v[i]) || is.na(v[1])) "" else rv3_pct(v[i] / v[1], 2),
    if (is.na(spend[i])) "" else paste(rv2_e(cur), rv3_fmt(spend[i])), if (is.na(spend[i]) || is.na(v[i]) || v[i] == 0) "" else paste(rv2_e(cur), rv3_fmt(spend[i] / v[i], 2)),
    rv2_e(rv3_txt(st$sub_text[i]))))
  paste0(svg, kp, rv3_table(c("#", "Stage", "People", "Step conversion", "Of the top", "Spend", "Cost per person", "What the customer does"), rows, c("5%", "14%", "10%", "11%", "10%", "10%", "11%", "29%")))
}

# =====================================================================================================================
# 7. EXPERIENCE CURVE (Henderson, BCG): unit cost vs cumulative volume, log-log
# =====================================================================================================================
rv3_experience <- function(df) {
  p <- rv3_rows(df, c("data_point", "point", "observation"))
  if (nrow(p) < 2) return(NULL)
  x <- vapply(seq_len(nrow(p)), function(i) rv3_num(p$cash_flow[i]), 0); y <- vapply(seq_len(nrow(p)), function(i) rv3_num(p$value_numeric[i]), 0)
  s <- vapply(seq_len(nrow(p)), function(i) { v <- rv3_txt(p$series_name[i]); if (nzchar(v)) v else "Cost" }, "")
  ok <- !is.na(x) & !is.na(y) & x > 0 & y > 0; x <- x[ok]; y <- y[ok]; s <- s[ok]; lab <- vapply(p$label_text[ok], rv3_txt, "")
  if (length(x) < 2) return(NULL)
  ser <- unique(s); col <- RV3_PAL[seq_along(ser)]
  fit <- lapply(ser, function(k) { i <- s == k; if (sum(i) < 2) return(NULL); m <- stats::lm(log(y[i]) ~ log(x[i]))
    b <- unname(stats::coef(m)[2]); list(a = unname(stats::coef(m)[1]), b = b, pr = 2^b, lr = 1 - 2^b, r2 = summary(m)$r.squared, xmax = max(x[i]), ylast = y[i][which.max(x[i])], n = sum(i)) })
  names(fit) <- ser
  W <- 1000; H <- 560; L <- 90; R <- 230; Tp <- 30; B <- 70; pw <- W - L - R; ph <- H - Tp - B
  lx <- log10(range(x)); ly <- log10(range(y))
  lx <- c(floor(lx[1] * 2) / 2, ceiling((lx[2] + log10(4)) * 2) / 2); ly <- c(floor((ly[1] - .15) * 4) / 4, ceiling(ly[2] * 4) / 4)
  if (diff(ly) < .5) ly <- ly + c(-.25, .25)
  X <- function(v) L + (log10(v) - lx[1]) / diff(lx) * pw; Y <- function(v) Tp + ph - (log10(v) - ly[1]) / diff(ly) * ph
  ticks <- function(r) { e <- floor(r[1]):ceiling(r[2]); v <- sort(unique(c(outer(c(1, 2, 5), 10^e)))); v[log10(v) >= r[1] - 1e-9 & log10(v) <= r[2] + 1e-9] }
  fm <- function(v) if (v >= 1e6) paste0(v / 1e6, "M") else if (v >= 1e3) paste0(v / 1e3, "k") else format(v, trim = TRUE)
  grid <- c(vapply(ticks(lx), function(v) sprintf('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="#E5ECEE"/><text x="%.1f" y="%d" text-anchor="middle" font-family="%s" font-size="11.5" fill="%s">%s</text>', X(v), Tp, X(v), Tp + ph, X(v), Tp + ph + 18, RV3_FONT, RV3_MUTED, fm(v)), ""),
            vapply(ticks(ly), function(v) sprintf('<line x1="%d" y1="%.1f" x2="%d" y2="%.1f" stroke="#E5ECEE"/><text x="%d" y="%.1f" text-anchor="end" font-family="%s" font-size="11.5" fill="%s">%s</text>', L, Y(v), L + pw, Y(v), L - 8, Y(v) + 4, RV3_FONT, RV3_MUTED, fm(v)), ""))
  cur <- rv3_tf(df, "unit_label"); vol <- rv3_tf(df, "metric_name"); if (!nzchar(vol)) vol <- "units"
  axes <- sprintf('<rect x="%d" y="%d" width="%d" height="%d" fill="none" stroke="#90A4AE"/><text x="%.1f" y="%d" text-anchor="middle" font-family="%s" font-size="13" font-weight="700" fill="%s">Cumulative volume (%s, log scale)</text><text transform="translate(24,%.1f) rotate(-90)" text-anchor="middle" font-family="%s" font-size="13" font-weight="700" fill="%s">Unit cost (%s, log scale)</text>',
                  L, Tp, pw, ph, L + pw / 2, H - 22, RV3_FONT, RV3_INK, rv2_e(vol), Tp + ph / 2, RV3_FONT, RV3_INK, rv2_e(if (nzchar(cur)) cur else "per unit"))
  marks <- character(0); leg <- character(0); k <- 0
  for (j in seq_along(ser)) {
    i <- s == ser[j]; f <- fit[[ser[j]]]
    if (!is.null(f)) { xs <- sort(unique(c(10^seq(log10(min(x[i])), log10(f$xmax * 4), length.out = 40), f$xmax))); ys <- exp(f$a) * xs^f$b
      keep <- log10(ys) >= ly[1] & log10(ys) <= ly[2]
      hist <- keep & xs <= f$xmax * 1.0001   # solid up to the latest point, dashed beyond (forecast)
      marks <- c(marks, sprintf('<polyline points="%s" fill="none" stroke="%s" stroke-width="2.5"/>', paste(sprintf("%.1f,%.1f", X(xs[hist]), Y(ys[hist])), collapse = " "), col[j]),
                 sprintf('<polyline points="%s" fill="none" stroke="%s" stroke-width="2" stroke-dasharray="6,5" opacity=".8"/>', paste(sprintf("%.1f,%.1f", X(xs[xs >= f$xmax & keep]), Y(ys[xs >= f$xmax & keep])), collapse = " "), col[j])) }
    marks <- c(marks, paste(sprintf('<circle cx="%.1f" cy="%.1f" r="5.5" fill="%s" stroke="#fff" stroke-width="1.5"/>', X(x[i]), Y(y[i]), col[j]), collapse = ""))
    k <- k + 1; ly0 <- Tp + 10 + (k - 1) * 64
    leg <- c(leg, sprintf('<rect x="%d" y="%.1f" width="14" height="14" rx="3" fill="%s"/><text x="%d" y="%.1f" font-family="%s" font-size="13.5" font-weight="700" fill="%s">%s</text>', L + pw + 20, ly0, col[j], L + pw + 40, ly0 + 12, RV3_FONT, RV3_INK, rv2_e(substr(ser[j], 1, 26))),
      if (!is.null(f)) sprintf('<text x="%d" y="%.1f" font-family="%s" font-size="12.5" fill="%s">%s%% curve: -%s per doubling</text><text x="%d" y="%.1f" font-family="%s" font-size="11.5" fill="%s">R\u00B2 %.2f \u00B7 %d points</text>',
        L + pw + 40, ly0 + 30, RV3_FONT, RV3_INK, formatC(100 * f$pr, format = "f", digits = 0), rv3_pct(f$lr, 0), L + pw + 40, ly0 + 47, RV3_FONT, RV3_MUTED, f$r2, f$n) else "")
  }
  ann <- character(0)
  iq <- which(nzchar(lab)); if (length(iq)) { ends <- unlist(lapply(split(iq, s[iq]), function(z) z[c(1, length(z))])); iq <- utils::head(unique(c(ends, iq)), 10) }   # 1.4.38: first and last point of every curve always keep their label
  for (q in iq) ann <- c(ann, sprintf('<text x="%.1f" y="%.1f" font-family="%s" font-size="11" fill="%s">%s</text>', X(x[q]) + 8, Y(y[q]) - 8, RV3_FONT, RV3_MUTED, rv2_e(substr(lab[q], 1, 30))))
  svg <- rv3_svg(W, H, paste0(paste(grid, collapse = ""), axes, rv3_step(1, paste(marks, collapse = ""), paste(ann, collapse = "")), rv3_step(2, paste(leg, collapse = ""))),
                 rv3_anim_caps(c("Each dot is the unit cost at a cumulative volume; the line is the fitted learning curve, dashed where it is a forecast", "The fitted learning rate of each series")))
  rows <- lapply(ser, function(k) { f <- fit[[k]]; if (is.null(f)) return(c(rv2_e(k), "-", "-", "-", "-", "-"))
    c(paste0('<b>', rv2_e(k), '</b>'), paste0(formatC(100 * f$pr, format = "f", digits = 0), "%"), rv3_pct(f$lr, 1), sprintf("%.2f", f$r2),
      paste(rv2_e(cur), rv3_fmt(f$ylast, 2), "at", rv3_fmt(f$xmax), rv2_e(vol)),
      paste(rv2_e(cur), rv3_fmt(exp(f$a) * (2 * f$xmax)^f$b, 2), "/", rv3_fmt(exp(f$a) * (4 * f$xmax)^f$b, 2))) })
  lead <- if (length(ser) > 1) { vmax <- vapply(fit, function(f) if (is.null(f)) 0 else f$xmax, 0); w <- names(vmax)[which.max(vmax)]
    sprintf(" <b>%s</b> has made the most so far, so (on the same curve) it should have the lowest cost - the experience-curve case for gaining market share early.", rv2_e(w)) } else ""
  ins <- rv3_rows(df, c("insight", "note"))
  paste0(svg, rv3_note(paste0("Each doubling of cumulative volume multiplies unit cost by the progress ratio (an \u201C80% curve\u201D cuts cost by 20% per doubling). Learning rates are fitted by the app (least squares on log cost vs log volume); the dashed part is the forecast.", lead)),
         rv3_table(c("Series", "Progress ratio", "Cost cut per doubling", "Fit (R\u00B2)", "Latest", "Forecast at 2\u00D7 / 4\u00D7 volume"), rows, c("18%", "13%", "15%", "10%", "22%", "22%")),
         if (nrow(ins)) paste0('<ul style="margin:10px 0 0 18px;font-size:13px;color:', RV3_INK, ';">', paste(sprintf("<li>%s</li>", rv2_e(vapply(ins$label_text, rv3_txt, ""))), collapse = ""), '</ul>') else "")
}

# =====================================================================================================================
# 8. MARKETING MIX (4Ps / 7Ps)
# =====================================================================================================================
rv3_mix <- function(df) {
  p <- rv3_ord(rv3_rows(df, c("p_block", "p", "mix_element", "element")))
  n <- min(7, nrow(p)); if (n < 3) return(NULL); p <- p[seq_len(n), , drop = FALSE]
  cur <- vapply(seq_len(n), function(i) rv3_num(p$value_numeric[i]), 0); tgt <- vapply(seq_len(n), function(i) rv3_num(p$axis_max[i]), 0)
  col <- c("#4477AA", "#EE6677", "#228833", "#CCBB44", "#66CCEE", "#AA3377", "#E67E22")[seq_len(n)]
  W <- 1000; H <- 470; cx <- 300; cy <- 240; Rr <- 175
  ang <- (-90 + 360 * (seq_len(n) - 1) / n) * pi / 180
  pt <- function(v, i) c(cx + Rr * (v / 10) * cos(ang[i]), cy + Rr * (v / 10) * sin(ang[i]))
  rings <- paste(vapply(c(2, 4, 6, 8, 10), function(v) sprintf('<polygon points="%s" fill="none" stroke="#DCE3E6"/>', paste(vapply(seq_len(n), function(i) paste(sprintf("%.1f", pt(v, i)), collapse = ","), ""), collapse = " ")), ""), collapse = "")
  spokes <- paste(vapply(seq_len(n), function(i) { e <- pt(10, i); l <- pt(11.6, i); a <- if (cos(ang[i]) > .3) "start" else if (cos(ang[i]) < -.3) "end" else "middle"
    sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#DCE3E6"/><text x="%.1f" y="%.1f" text-anchor="%s" font-family="%s" font-size="14" font-weight="800" fill="%s">%s</text>', cx, cy, e[1], e[2], l[1], l[2] + 5, a, RV3_FONT, col[i], rv2_e(rv3_txt(p$label_text[i]))) }, ""), collapse = "")
  poly <- function(v, fill, stroke, dash) { if (sum(!is.na(v)) < 3) return(""); v[is.na(v)] <- 0
    sprintf('<polygon points="%s" fill="%s" fill-opacity=".28" stroke="%s" stroke-width="2.5" stroke-dasharray="%s"/>', paste(vapply(seq_len(n), function(i) paste(sprintf("%.1f", pt(max(0, min(10, v[i])), i)), collapse = ","), ""), collapse = " "), fill, stroke, dash) }
  gap <- tgt - cur; big <- if (any(!is.na(gap))) which.max(ifelse(is.na(gap), -Inf, gap)) else NA
  leg <- sprintf('<g font-family="%s" font-size="13"><rect x="640" y="60" width="16" height="10" fill="#008A82" fill-opacity=".35" stroke="#008A82"/><text x="664" y="70" fill="%s">Today (1-10)</text><rect x="640" y="86" width="16" height="10" fill="none" stroke="#E67E22" stroke-dasharray="5,4" stroke-width="2"/><text x="664" y="96" fill="%s">Target</text>%s</g>',
                 RV3_FONT, RV3_INK, RV3_INK, if (!is.na(big)) sprintf('<text x="640" y="140" font-weight="800" fill="#C0392B">Biggest gap: %s</text><text x="640" y="160" fill="%s">%s \u2192 %s (+%s)</text>', rv2_e(rv3_txt(p$label_text[big])), RV3_MUTED, rv3_fmt(cur[big], 1), rv3_fmt(tgt[big], 1), rv3_fmt(gap[big], 1)) else "")
  seg <- rv3_sub(df)
  segtxt <- if (nzchar(seg)) paste0(sprintf('<text x="640" y="210" font-family="%s" font-size="13" font-weight="700" fill="%s">Target customer</text>', RV3_FONT, RV3_INK), rv3_tspans(rv3_wrap(seg, 40, 4), 640, 230, 16, 12.5, RV3_MUTED, "400", "start")) else ""
  svg <- rv3_svg(W, H, paste0(rings, spokes, rv3_step(1, poly(cur, "#008A82", "#008A82", "0")), rv3_step(2, poly(tgt, "none", "#E67E22", "7,5")), rv3_step(3, leg, segtxt)),
                 rv3_anim_caps(c("Strength today on each P (1-10)", "The target for each P", if (!is.na(big)) paste0("Biggest gap: ", rv3_txt(p$label_text[big])) else "Today against the target")))
  cards <- paste(vapply(seq_len(n), function(i) paste0('<div style="flex:1 1 230px;background:#fff;border:1px solid #D5E3E2;border-radius:10px;overflow:hidden;">',
    '<div style="background:', col[i], ';color:#fff;padding:8px 12px;display:flex;align-items:center;gap:10px;"><span style="font-size:22px;font-weight:900;line-height:1;background:rgba(255,255,255,.22);border-radius:50%;width:32px;height:32px;display:inline-flex;align-items:center;justify-content:center;">', i, '</span><span style="font-weight:800;">', rv2_e(rv3_txt(p$label_text[i])), '</span>',
    if (!is.na(big) && i == big) '<span style="margin-left:auto;background:#fff;color:#C0392B;border-radius:9px;padding:1px 7px;font-size:11px;font-weight:800;">biggest gap</span>' else "", '</div>',
    '<div style="padding:9px 12px;font-size:12.5px;color:', RV3_INK, ';">', if (nzchar(rv3_txt(p$sub_text[i]))) paste0('<div style="font-weight:600;margin-bottom:5px;">', rv2_e(rv3_txt(p$sub_text[i])), '</div>') else "",
    paste0('<ul style="margin:0 0 6px 16px;padding:0;">', paste(sprintf('<li style="margin:2px 0;">%s</li>', rv2_e(rv3_items(p$items_packed[i]))), collapse = ""), '</ul>'),
    if (!is.na(cur[i])) sprintf('<div style="display:flex;align-items:center;gap:6px;font-size:11.5px;color:%s;"><div style="flex:1;height:8px;background:#ECF0F1;border-radius:4px;position:relative;"><div style="width:%.0f%%;height:8px;background:%s;border-radius:4px;"></div>%s</div>%s / %s</div>',
                                RV3_MUTED, 10 * min(10, cur[i]), col[i], if (!is.na(tgt[i])) sprintf('<div style="position:absolute;left:%.0f%%;top:-3px;width:2px;height:14px;background:#E67E22;"></div>', 10 * min(10, tgt[i])) else "", rv3_fmt(cur[i], 1), if (is.na(tgt[i])) "10" else rv3_fmt(tgt[i], 1)) else "",
    '</div></div>'), ""), collapse = "")
  paste0(svg, rv3_note(sprintf("%d Ps (%s). Strength today and the target are scored 1-10; the gaps are worked out by the app.", n, if (n >= 7) "the services marketing mix" else "the classic marketing mix")),
         '<div style="display:flex;gap:10px;flex-wrap:wrap;margin-top:12px;">', cards, '</div>')
}

# =====================================================================================================================
# 10. SPIDER / RADAR ANALYSIS (1.4.29) - 3 to 16 axes, 1 to 5 series; every axis keeps its own scale and direction
# =====================================================================================================================
rv3_spider <- function(df) {
  ax <- rv3_ord(rv3_rows(df, c("axis", "criterion", "dimension")))
  n <- min(16, nrow(ax)); if (n < 3) return(NULL); ax <- ax[seq_len(n), , drop = FALSE]
  aid <- vapply(seq_len(n), function(i) { v <- rv3_txt(ax$node_id[i]); if (nzchar(v)) v else paste0("a", i) }, "")
  se <- rv3_ord(rv3_rows(df, c("series", "option", "competitor", "profile")))
  sc <- rv3_rows(df, c("score", "value", "rating"))
  sname <- if (nrow(se)) vapply(seq_len(nrow(se)), function(i) rv3_txt(se$label_text[i]), "") else character(0)
  extra <- setdiff(unique(vapply(seq_len(nrow(sc)), function(i) rv3_txt(sc$series_name[i]), "")), c("", sname))
  sname <- c(sname, extra); sname <- sname[nzchar(sname)]; ns <- min(5, length(sname)); if (!ns) return(NULL); sname <- sname[seq_len(ns)]
  srole <- vapply(seq_len(ns), function(j) { k <- which(se$label_text == sname[j]); if (length(k)) tolower(rv3_txt(se$layout_role[k[1]])) else "" }, "")
  sdesc <- vapply(seq_len(ns), function(j) { k <- which(se$label_text == sname[j]); if (length(k)) rv3_txt(se$sub_text[k[1]]) else "" }, "")
  is_tgt <- grepl("target|goal|ideal", srole); is_bm <- grepl("bench|average|market|industry", srole)
  subj <- which(grepl("subject|us|ours|focus|main", srole) & !is_tgt); subj <- if (length(subj)) subj[1] else which(!is_tgt)[1]
  if (is.na(subj)) subj <- 1
  # raw values and the 0-100 normalised score (inverted where lower is better)
  lo <- vapply(seq_len(n), function(i) { v <- rv3_num(ax$axis_min[i]); if (is.na(v)) 0 else v }, 0)
  hi <- vapply(seq_len(n), function(i) { v <- rv3_num(ax$axis_max[i]); if (is.na(v)) 10 else v }, 0)
  low_better <- grepl("^low|lower|less|min", tolower(vapply(seq_len(n), function(i) rv3_txt(ax$axis_type[i]), "")))
  wt <- vapply(seq_len(n), function(i) { v <- rv3_num(ax$value_numeric[i]); if (is.na(v) || v <= 0) 1 else v }, 0)
  raw <- matrix(NA_real_, n, ns); note <- matrix("", n, ns)
  for (r in seq_len(nrow(sc))) {
    a <- match(rv3_txt(sc$parent_id[r]), aid); if (is.na(a)) a <- match(tolower(rv3_txt(sc$parent_id[r])), tolower(vapply(seq_len(n), function(i) rv3_txt(ax$label_text[i]), "")))
    j <- match(rv3_txt(sc$series_name[r]), sname)
    if (!is.na(a) && !is.na(j)) { raw[a, j] <- rv3_num(sc$value_numeric[r]); note[a, j] <- rv3_txt(sc$sub_text[r]) }
  }
  # fall back: values packed on the axis row in series order ("7 | 5 | 9")
  for (i in seq_len(n)) if (all(is.na(raw[i, ]))) { v <- rv3_num(rv3_items(ax$items_packed[i])); if (length(v)) raw[i, seq_len(min(ns, length(v)))] <- v[seq_len(min(ns, length(v)))] }
  if (sum(!is.na(raw)) < 3) return(NULL)
  for (i in seq_len(n)) if (hi[i] <= lo[i]) { m <- max(raw[i, ], na.rm = TRUE); hi[i] <- if (is.finite(m) && m > lo[i]) m else lo[i] + 1 }
  nrm <- matrix(NA_real_, n, ns)
  for (i in seq_len(n)) nrm[i, ] <- pmax(0, pmin(100, 100 * (raw[i, ] - lo[i]) / (hi[i] - lo[i])))
  for (i in which(low_better)) nrm[i, ] <- 100 - nrm[i, ]
  overall <- vapply(seq_len(ns), function(j) { ok <- !is.na(nrm[, j]); if (!any(ok)) NA else sum(nrm[ok, j] * wt[ok]) / sum(wt[ok]) }, 0)
  nf <- function(v) if (is.na(v)) "-" else if (abs(v - round(v)) < 1e-9) rv3_fmt(v, 0) else if (abs(v) < 10) sub("\\.?0+$", "", rv3_fmt(v, 2)) else sub("\\.?0+$", "", rv3_fmt(v, 1))
  ang <- (-90 + 360 * (seq_len(n) - 1) / n) * pi / 180
  area <- vapply(seq_len(ns), function(j) { v <- nrm[, j]; v[is.na(v)] <- 0; x <- v * cos(ang); y <- v * sin(ang)
    0.5 * abs(sum(x * c(y[-1], y[1]) - c(x[-1], x[1]) * y)) / (0.5 * n * sin(2 * pi / n) * 1e4) }, 0)
  spread <- vapply(seq_len(ns), function(j) stats::sd(nrm[, j], na.rm = TRUE), 0)
  rivals <- setdiff(seq_len(ns), c(subj, which(is_tgt)))
  best_rival <- if (length(rivals)) apply(nrm[, rivals, drop = FALSE], 1, function(v) if (all(is.na(v))) NA else max(v, na.rm = TRUE)) else rep(NA, n)
  tgt <- which(is_tgt)[1]
  gap_rival <- nrm[, subj] - best_rival; gap_tgt <- if (!is.na(tgt)) nrm[, tgt] - nrm[, subj] else rep(NA, n)
  key_gap <- if (any(!is.na(gap_tgt))) gap_tgt else -gap_rival
  big <- if (any(!is.na(key_gap) & key_gap > 0)) which.max(ifelse(is.na(key_gap), -Inf, key_gap)) else NA
  # colours: subject teal, target orange dashed, benchmark grey dashed, others from the palette
  pal <- c("#4477AA", "#AA3377", "#228833", "#CCBB44", "#66CCEE"); k <- 0
  col <- vapply(seq_len(ns), function(j) if (j == subj) "#008A82" else if (is_tgt[j]) "#E67E22" else if (is_bm[j]) "#7F8C8D" else { k <<- k + 1; pal[k] }, "")
  dash <- ifelse(is_tgt | is_bm, "8,5", "0")
  # axis groups (branch_label) as coloured arcs round the outside
  grp <- vapply(seq_len(n), function(i) rv3_txt(ax$branch_label[i]), ""); ug <- unique(grp[nzchar(grp)])
  gcol <- setNames(c("#2E86C1", "#00A39A", "#8E44AD", "#E67E22", "#C0392B", "#B7950B", "#1E8449", "#002C3C")[(seq_along(ug) - 1) %% 8 + 1], ug)
  # ---- picture ----
  W <- 1240; Rr <- if (n > 10) 300 else 285; cx <- 470; cy <- Rr + 130; H <- 2 * Rr + 260
  P <- function(v, i, r = Rr) c(cx + r * (v / 100) * cos(ang[i]), cy + r * (v / 100) * sin(ang[i]))
  pts <- function(v) paste(vapply(seq_len(n), function(i) paste(sprintf("%.1f", P(v[i], i)), collapse = ","), ""), collapse = " ")
  bands <- paste(vapply(5:1, function(b) sprintf('<polygon points="%s" fill="%s" stroke="#D5DEE1" stroke-width="1"/>', pts(rep(20 * b, n)), if (b %% 2) "#F7FAFA" else "#FFFFFF"), ""), collapse = "")
  ringlab <- paste(sprintf('<text x="%.1f" y="%.1f" font-family="%s" font-size="11" fill="#90A4AE" text-anchor="start">%d</text>', cx + 4, cy - Rr * (1:5) / 5 + 12, RV3_FONT, 20 * (1:5)), collapse = "")
  arcs <- ""
  runs <- list(); for (i in seq_len(n)) if (nzchar(grp[i])) { if (length(runs) && runs[[length(runs)]]$g == grp[i] && runs[[length(runs)]]$e == i - 1) runs[[length(runs)]]$e <- i else runs[[length(runs) + 1]] <- list(g = grp[i], s = i, e = i) }
  for (ru in runs) { g <- ru$g; a0 <- ang[ru$s] - pi / n + .02; a1 <- ang[ru$e] + pi / n - .02; rr <- Rr + 14
    arcs <- paste0(arcs, sprintf('<path d="M%.1f,%.1f A%.1f,%.1f 0 %d 1 %.1f,%.1f" fill="none" stroke="%s" stroke-width="7" stroke-linecap="round" opacity=".85"/>',
                               cx + rr * cos(a0), cy + rr * sin(a0), rr, rr, as.integer(a1 - a0 > pi), cx + rr * cos(a1), cy + rr * sin(a1), gcol[g])) }
  spokes <- paste(vapply(seq_len(n), function(i) { e <- P(100, i); l <- P(100, i, Rr + 40); ca <- cos(ang[i]); sa <- sin(ang[i])
    a <- if (ca > .25) "start" else if (ca < -.25) "end" else "middle"
    nm <- rv3_wrap(rv3_txt(ax$label_text[i]), if (n > 10) 16 else 20, 2)
    scale <- sprintf("%s\u2013%s%s%s", nf(lo[i]), nf(hi[i]),
                     if (nzchar(rv3_txt(ax$unit_label[i]))) paste0(" ", rv3_txt(ax$unit_label[i])) else "", if (low_better[i]) " \u2193 better" else "")
    yb <- l[2] + (if (sa > .3) 8 else if (sa < -.3) -30 - 15 * (length(nm) - 1) else -6 * length(nm))
    fc <- if (!is.na(big) && i == big) "#C0392B" else RV3_INK
    paste0(sprintf('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#C9D4D8" stroke-width="1"/>', cx, cy, e[1], e[2]),
           sprintf('<circle cx="%.1f" cy="%.1f" r="11" fill="%s"/><text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="11" font-weight="800" fill="#fff">%d</text>', P(100, i, Rr + 22)[1], P(100, i, Rr + 22)[2], fc, P(100, i, Rr + 22)[1], P(100, i, Rr + 22)[2] + 4, RV3_FONT, i),
           rv3_tspans(nm, l[1] + (if (a == "start") 6 else if (a == "end") -6 else 0), yb + 12, 15, 13.5, fc, "800", a),
           rv3_tspans(scale, l[1] + (if (a == "start") 6 else if (a == "end") -6 else 0), yb + 12 + 15 * length(nm), 13, 11, "#78909C", "400", a)) }, ""), collapse = "")
  order_draw <- c(setdiff(seq_len(ns), subj), subj)
  # 1.4.36: Play shows the profiles one by one (rivals, benchmark and target first, the one assessed last), then the scores
  polys <- paste(vapply(seq_along(order_draw), function(si) { j <- order_draw[si]; v <- nrm[, j]; if (sum(!is.na(v)) < 3) return(""); v[is.na(v)] <- 0
    rv3_step(si, sprintf('<polygon points="%s" fill="%s" fill-opacity="%s" stroke="%s" stroke-width="%s" stroke-dasharray="%s" stroke-linejoin="round"/>', pts(v),
                   if (is_tgt[j]) "none" else col[j], if (j == subj) ".30" else ".10", col[j], if (j == subj) "3.2" else "2.2", dash[j]),
           paste(vapply(seq_len(n), function(i) if (is.na(nrm[i, j])) "" else sprintf('<circle cx="%.1f" cy="%.1f" r="%s" fill="%s" stroke="#fff" stroke-width="1.5"><title>%s - %s: %s</title></circle>',
             P(nrm[i, j], i)[1], P(nrm[i, j], i)[2], if (j == subj) "5.5" else "4", col[j], rv2_e(sname[j]), rv2_e(rv3_txt(ax$label_text[i])), nf(raw[i, j])), ""), collapse = "")) }, ""), collapse = "")
  sp_caps <- c(vapply(order_draw, function(j) paste0(sname[j], if (j == subj) " (the one assessed)" else if (is_tgt[j]) " (target)" else "", ": overall ", rv3_fmt(overall[j], 0), " / 100"), ""),
               if (!is.na(big)) paste0("Biggest gap for ", sname[subj], ": ", rv3_txt(ax$label_text[big])) else "Overall scores, ranked")
  vlabels <- paste(vapply(seq_len(n), function(i) { if (is.na(raw[i, subj])) return(""); q <- P(nrm[i, subj], i, Rr); dx <- 14 * cos(ang[i] + pi / 2); dy <- 14 * sin(ang[i] + pi / 2)
    sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="11.5" font-weight="800" fill="#00695C" style="paint-order:stroke;stroke:#fff;stroke-width:3px;">%s</text>', q[1] + dx, q[2] + dy + 4, RV3_FONT, nf(raw[i, subj])) }, ""), collapse = "")
  # right-hand panel: overall weighted score per series (ranked), profile shape
  rk <- order(-ifelse(is.na(overall), -1, overall)); px <- 900; py <- 70
  panel <- sprintf('<text x="%d" y="%d" font-family="%s" font-size="15" font-weight="800" fill="%s">Overall score (weighted, 0-100)</text>', px, py, RV3_FONT, RV3_INK)
  for (q in seq_along(rk)) { j <- rk[q]; y <- py + 24 + (q - 1) * 52; v <- overall[j]
    panel <- paste0(panel, sprintf('<rect x="%d" y="%.1f" width="14" height="14" rx="3" fill="%s" fill-opacity="%s" stroke="%s" stroke-dasharray="%s"/><text x="%d" y="%.1f" font-family="%s" font-size="13.5" font-weight="%s" fill="%s">%s%s</text>',
      px, y, col[j], if (is_tgt[j]) "0" else ".5", col[j], dash[j], px + 22, y + 12, RV3_FONT, if (j == subj) "800" else "600", RV3_INK, rv2_e(sname[j]), if (j == subj) " \u2605" else ""),
      sprintf('<rect x="%d" y="%.1f" width="250" height="10" rx="5" fill="#ECF0F1"/><rect x="%d" y="%.1f" width="%.1f" height="10" rx="5" fill="%s"/><text x="%d" y="%.1f" font-family="%s" font-size="13" font-weight="800" fill="%s" text-anchor="end">%s</text>',
              px, y + 22, px, y + 22, 2.5 * ifelse(is.na(v), 0, v), col[j], px + 300, y + 31, RV3_FONT, RV3_INK, rv3_fmt(v, 0))) }
  y2 <- py + 24 + ns * 52 + 18
  shape <- if (is.na(spread[subj])) "" else if (spread[subj] < 12) "balanced (all-rounder)" else if (spread[subj] < 22) "uneven" else "spiky (a specialist)"
  panel <- paste0(panel, sprintf('<text x="%d" y="%.1f" font-family="%s" font-size="13" font-weight="800" fill="%s">%s</text>', px, y2, RV3_FONT, RV3_INK, rv2_e(sname[subj])),
    rv3_tspans(c(sprintf("Covers %s of the full web", rv3_pct(area[subj], 0)), sprintf("Profile: %s", shape),
                 if (!is.na(big)) sprintf("Biggest gap: %s", rv3_txt(ax$label_text[big])) else "No gap to close"), px, y2 + 20, 18, 12.5, RV3_MUTED, "400", "start"))
  if (length(ug)) { y3 <- y2 + 90; panel <- paste0(panel, sprintf('<text x="%d" y="%.1f" font-family="%s" font-size="13" font-weight="800" fill="%s">Axis groups</text>', px, y3, RV3_FONT, RV3_INK))
    for (g in seq_along(ug)) panel <- paste0(panel, sprintf('<rect x="%d" y="%.1f" width="22" height="6" rx="3" fill="%s"/><text x="%d" y="%.1f" font-family="%s" font-size="12.5" fill="%s">%s</text>', px, y3 + 12 + 20 * (g - 1), gcol[ug[g]], px + 30, y3 + 19 + 20 * (g - 1), RV3_FONT, RV3_INK, rv2_e(ug[g]))) }
  q <- rv3_sub(df)
  head <- if (nzchar(q)) rv3_tspans(rv3_wrap(q, 120, 2), 30, 28, 17, 14, RV3_MUTED, "600", "start") else ""
  svg <- rv3_svg(W, H, paste0(head, bands, ringlab, arcs, spokes, polys, rv3_step(length(order_draw), vlabels), rv3_step(length(order_draw) + 1, panel)), rv3_anim_caps(sp_caps))
  # ---- strengths / weaknesses cards for the subject ----
  v <- nrm[, subj]; okk <- which(!is.na(v)); top <- okk[order(-v[okk])][seq_len(min(3, length(okk)))]; bot <- okk[order(v[okk])][seq_len(min(3, length(okk)))]
  li <- function(ii, colr) paste(vapply(ii, function(i) sprintf('<li style="margin:3px 0;"><b>%s</b> \u2013 %s (%s / 100)%s</li>', rv2_e(rv3_txt(ax$label_text[i])),
    nf(raw[i, subj]), rv3_fmt(v[i], 0), if (!is.na(gap_rival[i])) sprintf(' <span style="color:%s;">%s%s vs best rival</span>', colr, if (gap_rival[i] >= 0) "+" else "", rv3_fmt(gap_rival[i], 0)) else ""), ""), collapse = "")
  card <- function(t, c, body) sprintf('<div style="flex:1 1 300px;border:1px solid #D5E3E2;border-radius:10px;overflow:hidden;"><div style="background:%s;color:#fff;padding:7px 12px;font-weight:800;">%s</div><ul style="margin:8px 12px 10px 28px;padding:0;font-size:12.5px;color:%s;">%s</ul></div>', c, t, RV3_INK, body)
  ins <- rv3_rows(df, c("insight", "implication"))
  cards <- paste0('<div style="display:flex;gap:10px;flex-wrap:wrap;margin-top:12px;">', card(paste("Strengths of", rv2_e(sname[subj])), "#1E8449", li(top, "#1E8449")),
                  card(paste("Weaknesses of", rv2_e(sname[subj])), "#C0392B", li(bot, "#C0392B")),
                  if (nrow(ins)) card("What it means", RV3_INK, paste(sprintf('<li style="margin:3px 0;">%s</li>', rv2_e(vapply(seq_len(nrow(ins)), function(i) rv3_txt(ins$label_text[i]), ""))), collapse = "")) else "", '</div>')
  # ---- table ----
  hd <- c("#", "Axis", "Weight", sprintf('<span style="color:%s;">\u25A0</span> %s', ifelse(col == "#008A82", "#7FE0D6", col), rv2_e(sname)), "Gap vs best rival", if (!is.na(tgt)) "Gap to target" else NULL)
  rows <- lapply(seq_len(n), function(i) c(i, paste0('<b>', rv2_e(rv3_txt(ax$label_text[i])), '</b>', if (nzchar(grp[i])) paste0(" ", rv3_chip(grp[i], gcol[grp[i]])) else "",
      if (nzchar(rv3_txt(ax$sub_text[i]))) paste0('<div style="color:', RV3_MUTED, ';font-size:11.5px;">', rv2_e(rv3_txt(ax$sub_text[i])), '</div>') else "",
      sprintf('<div style="color:#78909C;font-size:11px;">scale %s\u2013%s%s%s</div>', nf(lo[i]), nf(hi[i]), if (nzchar(rv3_txt(ax$unit_label[i]))) paste0(" ", rv2_e(rv3_txt(ax$unit_label[i]))) else "", if (low_better[i]) ", lower is better" else "")),
    nf(wt[i]),
    vapply(seq_len(ns), function(j) if (is.na(raw[i, j])) "-" else sprintf('<b>%s</b> <span style="color:#78909C;font-size:11px;">(%s)</span>%s', nf(raw[i, j]), rv3_fmt(nrm[i, j], 0),
      if (nzchar(note[i, j])) paste0('<div style="color:', RV3_MUTED, ';font-size:11px;">', rv2_e(note[i, j]), '</div>') else ""), ""),
    if (is.na(gap_rival[i])) "-" else sprintf('<b style="color:%s;">%s%s</b>', if (gap_rival[i] >= 0) "#1E8449" else "#C0392B", if (gap_rival[i] >= 0) "+" else "", rv3_fmt(gap_rival[i], 0)),
    if (!is.na(tgt)) (if (is.na(gap_tgt[i])) "-" else sprintf('<b style="color:%s;">%s</b>', if (gap_tgt[i] > 0) "#C0392B" else "#1E8449", if (gap_tgt[i] > 0) paste0(rv3_fmt(gap_tgt[i], 0), " to go") else "met")) else NULL))
  rows[[n + 1]] <- c("", "<b>Overall (weighted)</b>", nf(sum(wt)), vapply(seq_len(ns), function(j) sprintf("<b>%s</b>", rv3_fmt(overall[j], 0)), ""), "", if (!is.na(tgt)) "" else NULL)
  descs <- which(nzchar(sdesc))
  legend_txt <- if (length(descs)) paste0('<div style="margin-top:8px;font-size:12px;color:', RV3_MUTED, ';">', paste(sprintf("<b>%s</b>: %s", rv2_e(sname[descs]), rv2_e(sdesc[descs])), collapse = " &middot; "), '</div>') else ""
  paste0(svg,
         rv3_note(sprintf('<b>%d axes</b>, %d profile%s compared. Each axis keeps its own scale; the app turns every value into 0-100 (100 = best end of the scale, reversed where lower is better), so the axes can be compared. Overall = weighted average of the 0-100 scores; coverage = share of the full web the shape fills.%s',
                          n, ns, if (ns == 1) "" else "s", if (!is.na(big)) sprintf(' The biggest gap for <b>%s</b> is <b>%s</b> (red).', rv2_e(sname[subj]), rv2_e(rv3_txt(ax$label_text[big]))) else "")),
         cards, legend_txt, rv3_table(hd, rows))
}

# =====================================================================================================================
# 9. BALANCED SCORECARD STRATEGY MAP
# =====================================================================================================================
rv3_bsc <- function(df) {
  o <- rv3_rows(df, c("objective", "strategic_objective"))
  if (nrow(o) < 3) return(NULL)
  pers <- c("Financial", "Customer", "Internal process", "Learning & growth"); pc <- c("#1F618D", "#117A65", "#B9770E", "#6C3483")
  lev <- suppressWarnings(as.integer(o$grid_row)); lev[is.na(lev) | lev < 1 | lev > 4] <- 4L
  id <- vapply(seq_len(nrow(o)), function(i) { v <- rv3_txt(o$node_id[i]); if (nzchar(v)) v else paste0("O", i) }, "")
  act <- vapply(seq_len(nrow(o)), function(i) rv3_num(o$value_numeric[i]), 0); tgt <- vapply(seq_len(nrow(o)), function(i) rv3_num(o$axis_max[i]), 0)
  lower <- vapply(seq_len(nrow(o)), function(i) grepl("lower|less|reduce|down|min", tolower(rv3_txt(o$axis_type[i]))), TRUE)
  att <- ifelse(is.na(act) | is.na(tgt) | tgt == 0, NA, ifelse(lower, tgt / pmax(act, 1e-9), act / tgt))
  rag <- ifelse(is.na(att), "#95A5A6", ifelse(att >= .95, "#228833", ifelse(att >= .8, "#CCBB44", "#EE6677")))
  W <- 1100; bandH <- 146; L <- 150; H <- 4 * bandH + 30; bw <- 200; bh <- 92
  pos <- matrix(NA_real_, nrow(o), 2)
  for (l in 1:4) { k <- which(lev == l); if (!length(k)) next; sp <- (W - L - 30) / length(k)
    for (j in seq_along(k)) pos[k[j], ] <- c(L + sp * (j - .5), 15 + (l - 1) * bandH + bandH / 2) }
  bands <- paste(vapply(1:4, function(l) sprintf('<rect x="10" y="%d" width="%d" height="%d" rx="8" fill="%s"/><rect x="10" y="%d" width="%d" height="%d" rx="8" fill="%s"/><text transform="translate(%d,%d) rotate(-90)" text-anchor="middle" font-family="%s" font-size="12.5" font-weight="800" fill="#fff">%s</text>',
    15 + (l - 1) * bandH, W - 20, bandH - 8, rv2_tint(pc[l], .10), 15 + (l - 1) * bandH, 44, bandH - 8, pc[l], 26, 15 + (l - 1) * bandH + (bandH - 8) / 2, RV3_FONT,
    { w <- strsplit(toupper(pers[l]), " ")[[1]]; if (length(w) == 1) w else sprintf('<tspan x="0" dy="0">%s</tspan><tspan x="0" dy="15">%s</tspan>', w[1], paste(w[-1], collapse = " ")) }), ""), collapse = "")
  links <- character(0)
  for (i in seq_len(nrow(o))) {
    tg <- trimws(unlist(strsplit(rv3_txt(o$parent_id[i]), "[,;| ]+"))); tg <- tg[tg %in% id]
    for (t in tg) { j <- match(t, id); x1 <- pos[i, 1]; y1 <- pos[i, 2] - bh / 2; x2 <- pos[j, 1]; y2 <- pos[j, 2] + bh / 2
      links <- c(links, sprintf('<g data-anim-step="%d"><path d="M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="none" stroke="#5D6D7E" stroke-width="1.8" marker-end="url(#bsArr)" opacity=".85"/></g>', 5L - lev[j], x1, y1, x1, (y1 + y2) / 2, x2, (y1 + y2) / 2, x2, y2 + 4)) }
  }
  boxes <- paste(vapply(seq_len(nrow(o)), function(i) { x <- pos[i, 1] - bw / 2; y <- pos[i, 2] - bh / 2
    paste0(sprintf('<g data-anim-step="%d">', 5L - lev[i]), sprintf('<rect x="%.1f" y="%.1f" width="%d" height="%d" rx="10" fill="#fff" stroke="%s" stroke-width="2"/><circle cx="%.1f" cy="%.1f" r="7" fill="%s" stroke="#fff" stroke-width="1.5"/><text x="%.1f" y="%.1f" font-family="%s" font-size="11" font-weight="800" fill="%s">%s</text>',
                   x, y, bw, bh, pc[lev[i]], x + bw - 12, y + 12, rag[i], x + 9, y + 16, RV3_FONT, pc[lev[i]], rv2_e(id[i])),
           rv3_tspans(rv3_wrap(rv3_txt(o$label_text[i]), 25, 2), pos[i, 1], pos[i, 2] - 12, 15, 12.5, RV3_INK, "700"),
           if (!is.na(act[i]) || !is.na(tgt[i])) sprintf('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="%s" font-size="11" fill="%s">%s: %s \u2192 %s</text>', pos[i, 1], y + bh - 12, RV3_FONT, RV3_MUTED,
             rv2_e(substr(rv3_txt(o$metric_name[i]), 1, 22)), rv3_fmt(act[i], if (!is.na(act[i]) && abs(act[i]) < 100 && act[i] %% 1 != 0) 1 else 0), rv3_fmt(tgt[i], if (!is.na(tgt[i]) && abs(tgt[i]) < 100 && tgt[i] %% 1 != 0) 1 else 0)) else "", '</g>') }, ""), collapse = "")
  caps <- c("Learning & growth: the people, skills and systems everything rests on", "Internal process: what we must excel at, enabled by the layer below",
            "Customer: what customers get, caused by better processes", "Financial: the results that follow - each arrow is a cause-and-effect bet")
  svg <- rv3_svg(W, H, paste0('<defs>', rv3_arrow_defs("bsArr", "#5D6D7E"), '</defs>', bands, paste(links, collapse = ""), boxes), rv3_anim_caps(caps))
  ordr <- order(lev, id)
  rows <- lapply(ordr, function(i) c(rv3_chip(pers[lev[i]], pc[lev[i]]), paste0('<b>', rv2_e(id[i]), '</b> ', rv2_e(rv3_txt(o$label_text[i]))), rv2_e(rv3_txt(o$metric_name[i])),
    paste(rv3_fmt(act[i], if (!is.na(act[i]) && abs(act[i]) < 100) 1 else 0), rv2_e(rv3_txt(o$unit_label[i]))), paste(rv3_fmt(tgt[i], if (!is.na(tgt[i]) && abs(tgt[i]) < 100) 1 else 0), rv2_e(rv3_txt(o$unit_label[i]))),
    if (is.na(att[i])) "" else rv3_chip(rv3_pct(att[i], 0), rag[i]), paste(rv2_e(rv3_items(o$items_packed[i])), collapse = "<br>")))
  cnt <- table(factor(rag, levels = c("#228833", "#CCBB44", "#EE6677", "#95A5A6")))
  paste0(svg, rv3_note(sprintf("Read bottom to top: learning and growth enable the internal processes, which deliver value to customers, which produce the financial results. Status worked out by the app from actual vs target: <b>%d on track</b>, %d close, %d off track%s.",
                               cnt[1], cnt[2], cnt[3], if (cnt[4]) sprintf(", %d without a figure", cnt[4]) else "")),
         rv3_table(c("Perspective", "Objective", "Measure (KPI)", "Actual", "Target", "Of target", "Initiatives"), rows, c("13%", "22%", "16%", "9%", "9%", "8%", "23%")))
}

# ---------------------------------------------------------------------------------------------------------------------
rv3_render <- function(df, type) {
  f <- switch(type, venn_diagram = rv3_venn, issue_tree = rv3_issue_tree, pyramid_principle = rv3_pyramid, feedback_loop = rv3_feedback,
              supply_chain_map = rv3_supply_chain, customer_funnel = rv3_funnel, experience_curve = rv3_experience, marketing_mix = rv3_mix,
              bsc_strategy_map = rv3_bsc, spider_chart = rv3_spider, NULL)
  if (is.null(f)) return(NULL)
  icon <- switch(type, venn_diagram = "fa-circle-nodes", issue_tree = "fa-sitemap", pyramid_principle = "fa-layer-group", feedback_loop = "fa-rotate",
                 supply_chain_map = "fa-truck", customer_funnel = "fa-filter", experience_curve = "fa-chart-line", marketing_mix = "fa-bullhorn", bsc_strategy_map = "fa-map", spider_chart = "fa-spider", "fa-project-diagram")
  RV3_STATE$pct <- RV3_WIDTH_PCT[[type]] %||% 80
  inner <- tryCatch(f(df), error = function(e) { message("[render v3] ", type, ": ", conditionMessage(e)); NULL })
  if (is.null(inner)) return(tags$div(class = "status-warning", sprintf("This %s has too little data to draw - check the text (see the format in the Tool Guide).", gsub("_", " ", type))))
  HTML(rv2_card(rv2_title(df), paste0(inner, rv2_footnote(rv3_src(df))), icon))
}

# =====================================================================================================================
# What Claude is asked to write for each new framework (the shape block of the Strategic Analysis prompt). Claude gives
# content and raw numbers only; everything derived is worked out by the renderers above.
# =====================================================================================================================
rv3_prompt <- function(type, sep, count = NULL) {
  T <- 'Title block (exactly one, first):\n[component_type]: title\n[layout_role]: title\n[label_text]: <diagram title>\n'
  it <- function(a, b = NULL) paste0('<', a, '>', sep, '<', b %||% paste(a, "2"), '>')
  switch(type,
  venn_diagram = {
    n <- max(2L, min(8L, as.integer(count %||% 3L)))
    paste0('FRAMEWORK = Venn Diagram with EXACTLY ', n, ' sets (circles). Use the sets, what each represents and the rules for the overlaps that the user gives; ',
      'if the user names fewer or more sets, still give exactly ', n, '. Overlaps are numbered by the sets they combine.\n\n',
      T, '[sub_text]: <the question this Venn diagram answers, one sentence>\n\n',
      'For EACH set (exactly ', n, ' blocks):\n[component_type]: set\n[layout_role]: set\n[sequence_order]: <1..', n, '>\n',
      '[label_text]: <set name, 1-2 words, e.g. "Technology">\n[sub_text]: <what the set stands for in 1-3 words, e.g. "feasibility">\n',
      '[items_packed]: ', it("member or skill that belongs ONLY to this set", "another"), ' (3-7 items)\n\n',
      'For EACH overlap you describe:\n[component_type]: intersection\n[layout_role]: intersection\n',
      '[node_id]: <the set numbers joined by "&" in ascending order, e.g. "1&2" or "1&2&3"; "all" for the overlap of every set>\n',
      '[label_text]: <name of the overlap, 1-4 words, e.g. "Design & Interactivity">\n[sub_text]: <the criterion that puts something in this overlap, one sentence>\n',
      '[items_packed]: ', it("item that sits in this overlap", "another"), ' (2-5 items)\n\n',
      if (n <= 4) 'Describe EVERY pairwise overlap and the overlap of all sets ("all").' else
        paste0('Describe the overlap of each neighbouring pair (1&2, 2&3, ..., ', n, '&1), the overlap of all sets ("all"), and any other overlap the user asks for; at most 14 overlaps.'), '\n')
  },
  issue_tree = paste0('FRAMEWORK = Issue Tree (logic tree, management consulting). Break the key question into 3 or 4 layers: layer 1 = the key question (one node), ',
    'layer 2 = 2-5 sub-questions that are mutually exclusive and collectively exhaustive (MECE), layer 3 (and 4) = 2-5 more specific questions or hypotheses under EACH one. ',
    'Never give a node only one child. Ask "why" for a diagnostic tree or "how" for a solution tree.\n\n',
    T, '[sub_text]: <the key question>\n[metric_name]: <why for a diagnostic tree, how for a solution tree>\n\n',
    'For EACH node (the key question first):\n[component_type]: issue_node\n[layout_role]: node\n[node_id]: <short unique id, e.g. Q, Q1, Q1a>\n',
    '[parent_id]: <node_id of its parent; N/A for the key question>\n[sequence_order]: <order among its siblings, top to bottom>\n',
    '[label_text]: <the question, at most 16 words>\n[sub_text]: <end questions only: the hypothesis or the answer so far, one sentence; else N/A>\n',
    '[items_packed]: <end questions only: ', it("analysis or data needed to answer it", "another"), '; else N/A>\n',
    '[metric_name]: <end questions only: open, supported or rejected; else N/A>\n[value_numeric]: <end questions only: priority 1-5 (5 = answer first); else N/A>\n'),
  pyramid_principle = paste0('FRAMEWORK = Pyramid Principle (Minto) for validating a hypothesis or idea: the governing thought (the answer), 2-5 supporting arguments (MECE, each a reason the answer is right), ',
    'and the evidence under each argument (facts, analysis, data, examples). Be honest about status: an argument is supported only if its evidence really shows it.\n\n',
    T, '\nThe governing thought (exactly one):\n[component_type]: governing_thought\n[layout_role]: top\n[label_text]: <the core message or answer, at most 22 words>\n',
    '[sub_text]: <the question it answers>\n[items_packed]: <situation, one sentence>', sep, '<complication, one sentence>\n\n',
    'For EACH supporting argument (2-5):\n[component_type]: argument\n[layout_role]: middle\n[sequence_order]: <1..K>\n[label_text]: <the argument, at most 12 words>\n',
    '[sub_text]: <how it supports the answer, one sentence>\n[metric_name]: <supported, partly or not yet>\n\n',
    'For EACH piece of evidence (1-4 per argument):\n[component_type]: evidence\n[layout_role]: bottom\n[parent_id]: <the sequence_order of its argument>\n',
    '[label_text]: <the fact, data point or example, one sentence>\n[sub_text]: <where it comes from: source, analysis or study>\n',
    '[value_numeric]: <the key number if there is one, plain number; else N/A>\n[unit_label]: <its unit, e.g. %, GBP m, customers; else N/A>\n'),
  feedback_loop = paste0('FRAMEWORK = Systems Thinking Feedback Loop (causal loop). 3-8 variables or stages in the order the loop runs; the last one feeds back into the first. ',
    'For each link say its polarity: "+" when the next variable moves in the SAME direction, "-" when it moves the OPPOSITE way. Do not say whether the loop is reinforcing or balancing - the app works it out.\n\n',
    T, '[sub_text]: <the system or problem this loop explains, one sentence>\n\n',
    'For EACH variable / stage:\n[component_type]: loop_node\n[layout_role]: node\n[sequence_order]: <1..N in loop order>\n[label_text]: <short name, at most 5 words, e.g. "Target introduced">\n',
    '[sub_text]: <what happens at this point, one short sentence>\n[branch_label]: <polarity of the link FROM this variable TO the next one: + or ->\n',
    '[metric_name]: <delay if that link takes noticeable time, else N/A>\n[items_packed]: <why this variable moves the next one, one sentence>\n',
    '[icon_name]: <one of: target, people, arrows, warning, cycle, money, chart, gear, clock, leaf>\n\n',
    'Then 1-3 leverage points:\n[component_type]: leverage\n[layout_role]: leverage\n[label_text]: <the intervention, one short sentence>\n',
    '[sub_text]: <why it would change the loop>\n[parent_id]: <the sequence_order of the variable where it acts>\n'),
  supply_chain_map = paste0('FRAMEWORK = Supply Chain Map (hexagon flow). 4-8 stages from raw materials to the end customer (or the reverse flow if the user asks), in order.\n\n',
    T, '[sub_text]: <the product or service and its market>\n\n',
    'For EACH stage:\n[component_type]: chain_stage\n[layout_role]: stage\n[sequence_order]: <1..N>\n[label_text]: <stage name, 1-3 words, e.g. "Raw Materials">\n',
    '[sub_text]: <what happens at this stage, one sentence of at most 18 words>\n[value_numeric]: <typical lead time at this stage, plain number>\n[unit_label]: <the unit of that time, the same for every stage, e.g. days>\n',
    '[metric_name]: <risk level: low, medium or high>\n[items_packed]: ', it("key KPI or risk", "another"), ' (2-3)\n',
    '[icon_name]: <one of: raw, supplier, factory, warehouse, truck, ship, plane, store, customer, recycle>\n'),
  customer_funnel = paste0('FRAMEWORK = Customer Acquisition Funnel (marketing). 4-7 stages from first contact to paying (or loyal) customer, e.g. Awareness, Interest, Consideration, Intent, Purchase, Loyalty. ',
    'Give the NUMBER of people at each stage (plain numbers, each smaller than the one before). Do not give percentages - the app works out conversion and drop-off.\n\n',
    T, '[unit_label]: <currency code for the spend, e.g. GBP>\n\n',
    'For EACH stage:\n[component_type]: funnel_stage\n[layout_role]: stage\n[sequence_order]: <1..N, widest first>\n[label_text]: <stage name>\n',
    '[value_numeric]: <people at this stage, plain number>\n[unit_label]: <what they are, e.g. visitors, leads, customers>\n',
    '[cash_flow]: <marketing spend on this stage over the same period, plain number; N/A if unknown>\n',
    '[sub_text]: <what the customer does at this stage, one sentence>\n[items_packed]: ', it("channel or tactic used at this stage", "another"), ' (2-3)\n'),
  experience_curve = paste0('FRAMEWORK = Experience Curve (Bruce Henderson, BCG): unit cost against cumulative volume produced. Give 5-10 observations per series, for 1-3 series ',
    '(your company and competitors, or product generations). Plain numbers only; the app fits the learning rate.\n\n',
    T, '[unit_label]: <currency of the unit cost, e.g. GBP>\n[metric_name]: <unit of volume, e.g. units, vehicles, MWh>\n\n',
    'For EACH observation:\n[component_type]: data_point\n[layout_role]: point\n[series_name]: <company or product>\n[sequence_order]: <1..n within its series, oldest first>\n',
    '[cash_flow]: <CUMULATIVE volume produced up to then, plain number>\n[value_numeric]: <unit cost at that point, plain number>\n[label_text]: <year or event, short; else N/A>\n\n',
    'Then 2-4 insights:\n[component_type]: insight\n[layout_role]: note\n[label_text]: <a strategic implication for pricing, market share or cost, one sentence>\n'),
  marketing_mix = paste0('FRAMEWORK = Marketing Mix. Use 4 Ps (Product, Price, Place, Promotion) for a physical product, or 7 Ps (adding People, Process, Physical evidence) for a service, unless the user says which.\n\n',
    T, '[sub_text]: <the target customer and the positioning, one sentence>\n\n',
    'For EACH P:\n[component_type]: p_block\n[layout_role]: element\n[sequence_order]: <1..K in the order above>\n[label_text]: <the P, e.g. Price>\n',
    '[sub_text]: <the key decision for this P, one sentence>\n[items_packed]: ', it("concrete action", "another"), ' (3-5)\n',
    '[value_numeric]: <strength today, 1-10>\n[axis_max]: <target strength, 1-10>\n'),
  spider_chart = {
    n <- max(3L, min(16L, as.integer(count %||% 8L)))
    paste0('FRAMEWORK = Spider / Radar Analysis with EXACTLY ', n, ' axes (criteria). Use the axes and the profiles (options, competitors, people, products...) that the user gives; ',
      'if the user names fewer or more axes, still give exactly ', n, '. Compare 2-4 profiles; mark the one being assessed as subject, and add a target profile if a goal makes sense. ',
      'Give RAW values on each axis\'s own scale (do NOT convert them to 0-100: the app does that).\n\n',
      T, '[sub_text]: <the question this comparison answers, one sentence>\n\n',
      'For EACH axis (exactly ', n, ' blocks):\n[component_type]: axis\n[layout_role]: axis\n[sequence_order]: <1..', n, '>\n[node_id]: <a1..a', n, '>\n',
      '[label_text]: <axis name, 1-3 words>\n[sub_text]: <what is measured and how, one sentence>\n[branch_label]: <group of axes, e.g. Product / Commercial / Operations; N/A if none>\n',
      '[axis_min]: <worst/lowest value of the scale>\n[axis_max]: <best/highest value of the scale>\n[unit_label]: <unit, e.g. score, %, GBP, days>\n',
      '[axis_type]: <higher if higher is better, lower if lower is better>\n[value_numeric]: <weight of this axis, 1-5>\n\n',
      'For EACH profile:\n[component_type]: series\n[layout_role]: <subject, rival, benchmark or target>\n[sequence_order]: <1..>\n[label_text]: <profile name>\n[sub_text]: <one line describing it>\n\n',
      'For EACH axis and EACH profile (', n, ' x profiles blocks):\n[component_type]: score\n[layout_role]: score\n[parent_id]: <axis node_id>\n[series_name]: <profile name, exactly as above>\n',
      '[value_numeric]: <raw value on the axis scale, plain number>\n[sub_text]: <the evidence for this value, short; N/A if none>\n\n',
      'Then 2-4 insights:\n[component_type]: insight\n[layout_role]: note\n[label_text]: <what the shape means and what to do, one sentence>\n')
  },
  bsc_strategy_map = paste0('FRAMEWORK = Balanced Scorecard Strategy Map (Kaplan & Norton). 2-4 strategic objectives in EACH of the four perspectives: ',
    '1 Financial, 2 Customer, 3 Internal process, 4 Learning & growth. Link each objective to the objective(s) in the perspective ABOVE that it drives (cause and effect).\n\n',
    T, '[sub_text]: <the strategy in one sentence>\n\n',
    'For EACH objective:\n[component_type]: objective\n[layout_role]: objective\n[node_id]: <F1, F2 / C1.. / P1.. / L1..>\n[grid_row]: <1 Financial, 2 Customer, 3 Internal process, 4 Learning & growth>\n',
    '[label_text]: <the objective, at most 8 words>\n[parent_id]: <node_ids it drives in the perspective above, comma-separated; N/A for Financial>\n',
    '[metric_name]: <the KPI that measures it>\n[value_numeric]: <actual value today, plain number>\n[axis_max]: <target value, plain number>\n',
    '[axis_type]: <higher if higher is better, lower if lower is better>\n[unit_label]: <unit, e.g. %, GBP m, days>\n[items_packed]: ', it("initiative that moves this KPI", "another"), '\n'),
  "")
}
