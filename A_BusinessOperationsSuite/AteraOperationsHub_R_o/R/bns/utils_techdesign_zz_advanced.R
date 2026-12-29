# R/bns/utils_techdesign_zz_advanced.R
# ============================================================
# TECHNICAL DESIGNS - ADVANCED ARCHITECTURES (1.4.61)
# ============================================================
# The original designs (swimlane / UML class diagram) are unchanged. "Advanced" in the Generate tab adds 14 other
# drawing forms. The Editing Tool returns DATA only (zones, boxes, connections); this file works out every position.
#
# What an advanced design adds to the normal design list:
#   d$meta$diagram_kind   the form ("pipeline", "cycle", ...) instead of "layered" / "class"
#   d$arch                list(type, zones = data.frame(name, role, note), drawing = "" or a reference id, ops = NULL or list)
# Stored in extras_json$arch of the SAME technical_designs table: no new column, no new table.

TD_ARCH_TYPES <- list(
  swimlane      = list(label = "Swimlane, detailed", best = "data platforms where ownership matters", main = "lane", roles = c(lane = "3-6 horizontal lanes, in the order data moves, 4-7 boxes each", side = "1-2 panels on the right for services every lane uses", support = "1-3 panels underneath")),
  pipeline      = list(label = "Pipeline", best = "ETL, change data capture, streaming, training", main = "stage", roles = c(control = "1 bar on top: contracts, access, deployment, lineage (5-8 boxes)", stage = "4-7 stages, left to right, 4-8 boxes each", support = "2-4 panels underneath: recovery, sinks, operations")),
  cycle         = list(label = "Cycle", best = "agents, learning loops, control loops", main = "loop", roles = c(loop = "exactly 1 zone: the 6-9 stages of the loop, in order", core = "1 zone in the middle: the shared state (2-4 boxes)", left = "2-3 panels: how work enters, memory, how it leaves", right = "2-3 panels: models, tools, approval", support = "1-3 panels underneath: ways the loop stops, services under every stage")),
  hub_spoke     = list(label = "Hub and spoke", best = "platforms, shared data hubs, orchestrators", main = "core", roles = c(core = "2-5 zones: the inside of the hub", spoke = "5-8 zones: the systems and teams around it, 4-6 boxes each", support = "1-2 panels underneath: a key rule, the life of one item")),
  layer_stack   = list(label = "Layer stack", best = "lakehouse, edge to cloud, network stacks", main = "layer", roles = c(layer = "5-9 layers, top (users) to bottom (sources), 5-9 boxes each; the note is owner and promise", pillar = "2-3 vertical services that touch every layer, 5-9 boxes each")),
  spatial       = list(label = "Spatial scene", best = "vehicles, factories, buildings, robotics", main = "area", roles = c(area = "3-6 real places, 4-6 boxes each", route = "1 zone: what moves along the route between them, in order (3-7 boxes)", support = "1-3 panels underneath")),
  sequence      = list(label = "Sequence", best = "one request followed through every system", main = "participants", roles = c(participants = "2-5 zones that group the 7-11 participants, left to right", support = "1-3 panels underneath: time budget, failure cases")),
  state_machine = list(label = "State machine", best = "life cycles: models, orders, tickets", main = "path", roles = c(path = "1 zone: the 5-8 normal states in order", exception = "1 zone: 3-6 failure, paused or final states", support = "2-3 panels underneath: who may move it, evidence kept, alarms")),
  decision_tree = list(label = "Decision tree", best = "choosing an approach, triage, policies", main = "tree", roles = c(tree = "1 zone: questions (kind gateway) and outcomes; every connection label is the answer that leads there; 14-26 boxes, one root", support = "1-3 panels underneath: guardrails, evidence")),
  timeline      = list(label = "Timeline", best = "programmes, sprints, migrations, history", main = "phase", roles = c(phase = "3-7 phases, left to right, 3-5 milestones each; the note is the dates", track = "2-4 parallel workstreams, 3-7 boxes each, in time order", support = "1-3 panels underneath")),
  two_party     = list(label = "Two-party exchange", best = "negotiation, contracts, client and server", main = "middle", roles = c(left = "1-3 panels about the first party", middle = "1 zone: 5-9 rounds or messages in order", right = "1-3 panels about the second party", support = "1-3 panels underneath")),
  funnel        = list(label = "Funnel", best = "sales, fundraising, screening, filtering", main = "stage", roles = c(stage = "4-7 stages, widest first, 3-6 boxes each; the note is the rule to pass", side = "1-3 panels on the right: where items leave, how to win them back", support = "1-3 panels underneath")),
  matrix        = list(label = "Decision matrix", best = "comparing options against criteria", main = "option", roles = c(option = "3-6 options. Every option has one box per criterion: the box label is the criterion name, spelled the same in every option, the description is this option's answer, and attributes is good, mixed or weak; 6-10 criteria", support = "1-3 panels underneath: questions to choose, what changes the answer")),
  algorithm     = list(label = "Algorithm-native", best = "algorithms and procedures shown as steps and state", main = "flow", roles = c(flow = "1 zone: 6-12 steps in order; use kind gateway for tests, and connections for the jumps back", state = "3-6 panels: data structures, invariants, worked example, edge cases", support = "1-3 panels underneath")))

TD_ARCH_SUGGEST <- c(rag = "sequence", agentic_llm = "cycle", realtime_ml_pipeline = "hub_spoke", batch_ml_pipeline = "state_machine",
  lambda_architecture = "swimlane", kappa_architecture = "pipeline", medallion_lakehouse = "layer_stack", etl_elt = "pipeline", cdc_streaming = "pipeline")
td_arch_suggest <- function(group, design_type) {
  s <- TD_ARCH_SUGGEST[design_type %||% ""]; if (!is.na(s)) return(unname(s))
  t <- paste(design_type %||% "", collapse = "")
  if (grepl("medallion|lakehouse|layer|mesh|fabric", t)) return("layer_stack")
  if (grepl("cdc|stream|etl|kappa|pipeline|batch", t)) return("pipeline")
  if (grepl("agent|loop", t)) return("cycle")
  switch(group %||% "", ml_genai = "cycle", data_processing = "pipeline", algorithms = "algorithm", social_dynamics = "decision_tree", software_patterns = "hub_spoke", "pipeline")
}
td_arch_choices <- function() c("Best fit for the chosen design" = "auto", setNames(names(TD_ARCH_TYPES), vapply(TD_ARCH_TYPES, function(x) sprintf("%s - %s", x$label, x$best), "")))
td_is_arch <- function(d) is.list(d$arch) && length(d$arch$type) == 1 && isTRUE(d$arch$type %in% names(TD_ARCH_TYPES))

# ------------------------------------------------------------------ look of each form
TDA_THEMES <- list(
  swimlane = list(bg = "#F4F7FB", ink = "#14233A", muted = "#4C5B70", panel = "#FFFFFF", card = "#FFFFFF", line = "#5B6B82", acc = c("#1F5FBF", "#0F6B5C", "#B4530A", "#6A3FD1", "#A3262A", "#33475B")),
  pipeline = list(bg = "#0B1220", ink = "#EAF2FF", muted = "#A9BBD6", panel = "#101A2D", card = "#16243D", line = "#6FA8FF", dark = TRUE, acc = c("#5BD1FF", "#8E9BFF", "#C58BFF", "#4FE0AE", "#FFB357", "#FF7D8E", "#9FB3CC")),
  cycle = list(bg = "#FFFFFF", ink = "#1D1433", muted = "#574E6E", panel = "#FAF8FF", card = "#FFFFFF", line = "#6B5AA8", acc = c("#6A3FD1", "#0B7A55", "#C2410C", "#1F5FBF", "#B42318", "#7A3E86")),
  hub_spoke = list(bg = "#06252B", ink = "#E9FBFA", muted = "#A5CFCF", panel = "#0A333B", card = "#0F424B", line = "#5FD6CB", dark = TRUE, acc = c("#7CF0E0", "#B9A6FF", "#FFC66B", "#FF9AA2", "#8FE39A", "#8CC8FF")),
  layer_stack = list(bg = "#FFF6E3", ink = "#20262E", muted = "#565C64", panel = "#FFFFFF", card = "#FFFFFF", line = "#565C64", acc = c("#5A3E99", "#7A3E86", "#1E5AA8", "#8A6100", "#566270", "#94490F", "#0F6B5C", "#33475B", "#6B4E2E")),
  spatial = list(bg = "#EEF3EA", ink = "#1B2A1F", muted = "#4B5B4F", panel = "#FFFFFF", card = "#FFFFFF", line = "#3E5246", acc = c("#1F6FB2", "#6A3FD1", "#C2410C", "#0F6B5C", "#8A6100", "#A3262A")),
  sequence = list(bg = "#0E2A4F", ink = "#F2F7FF", muted = "#B9CEEE", panel = "#143763", card = "#1B4377", line = "#DCE9FF", dark = TRUE, acc = c("#7FC4FF", "#FFD166", "#8FE39A", "#FF9AA2", "#CDB4FF", "#7CF0E0")),
  state_machine = list(bg = "#F7F5F0", ink = "#23201A", muted = "#5D574B", panel = "#FFFFFF", card = "#FFFFFF", line = "#5D574B", acc = c("#0F6B5C", "#B42318", "#1F5FBF", "#8A6100", "#6A3FD1", "#33475B")),
  decision_tree = list(bg = "#F3FAF5", ink = "#12291D", muted = "#466054", panel = "#FFFFFF", card = "#FFFFFF", line = "#3F6B55", acc = c("#0B7A55", "#B4530A", "#1F5FBF", "#A3262A", "#6A3FD1", "#33475B")),
  timeline = list(bg = "#FFF9F2", ink = "#2A1D12", muted = "#66543F", panel = "#FFFFFF", card = "#FFFFFF", line = "#8A6B4A", acc = c("#B4530A", "#8A6100", "#0F6B5C", "#1F5FBF", "#6A3FD1", "#A3262A", "#33475B")),
  two_party = list(bg = "#F6F7FC", ink = "#1A1D33", muted = "#51566F", panel = "#FFFFFF", card = "#FFFFFF", line = "#51566F", acc = c("#1F5FBF", "#C2410C", "#0B7A55", "#6A3FD1", "#8A6100", "#A3262A")),
  funnel = list(bg = "#F2F8FB", ink = "#10283A", muted = "#46606F", panel = "#FFFFFF", card = "#FFFFFF", line = "#2F6C8F", acc = c("#0E4F7A", "#17668F", "#1F7C93", "#1F7F78", "#2A7A55", "#55702A", "#7A6420")),
  matrix = list(bg = "#FAFAFA", ink = "#1C1F24", muted = "#555B65", panel = "#FFFFFF", card = "#FFFFFF", line = "#555B65", acc = c("#1F5FBF", "#6A3FD1", "#0F6B5C", "#B4530A", "#A3262A", "#33475B")),
  algorithm = list(bg = "#101418", ink = "#F1F5F9", muted = "#AAB6C4", panel = "#171D24", card = "#1F2730", line = "#8EA3B8", dark = TRUE, acc = c("#8FE39A", "#5BD1FF", "#FFC66B", "#FF9AA2", "#CDB4FF", "#7CF0E0")))

TDA_ICON <- list(db = '<ellipse cx="12" cy="5" rx="8" ry="3"/><path d="M4 5v14c0 1.7 3.6 3 8 3s8-1.3 8-3V5M4 12c0 1.7 3.6 3 8 3s8-1.3 8-3"/>',
  user = '<circle cx="12" cy="7" r="4"/><path d="M4 21c0-4.4 3.6-7 8-7s8 2.6 8 7"/>',
  users = '<circle cx="9" cy="8" r="3.5"/><path d="M2 20c0-3.9 3.1-6 7-6s7 2.1 7 6M16 4.8a3.5 3.5 0 0 1 0 6.4M18 14.3c2.4.8 4 2.7 4 5.7"/>',
  cloud = '<path d="M7 19a5 5 0 0 1-.6-10A6.5 6.5 0 0 1 19 10.5 4.3 4.3 0 0 1 18 19z"/>',
  gear = '<circle cx="12" cy="12" r="3.2"/><path d="M12 2v4M12 18v4M2 12h4M18 12h4M5 5l2.8 2.8M16.2 16.2 19 19M19 5l-2.8 2.8M7.8 16.2 5 19"/>',
  shield = '<path d="M12 2l8 3v6c0 5.2-3.4 9.3-8 11-4.6-1.7-8-5.8-8-11V5z"/><path d="M8.5 12l2.5 2.5 4.5-5"/>',
  bolt = '<path d="M13 2L4 14h7l-1 8 9-12h-7z"/>',
  chart = '<path d="M3 21h18M6 17v-6M11 17V6M16 17v-9M20 17v-4"/>',
  doc = '<path d="M6 2h8l5 5v15H6zM14 2v5h5M9 13h7M9 17h7"/>',
  search = '<circle cx="10.5" cy="10.5" r="6.5"/><path d="M15.5 15.5L22 22"/>',
  brain = '<circle cx="12" cy="5" r="2.4"/><circle cx="5" cy="12" r="2.4"/><circle cx="19" cy="12" r="2.4"/><circle cx="12" cy="19" r="2.4"/><path d="M10.3 6.7L6.7 10.3M13.7 6.7l3.6 3.6M6.7 13.7l3.6 3.6M17.3 13.7l-3.6 3.6M12 7.4v9.2"/>',
  queue = '<rect x="2" y="7" width="5" height="10" rx="1"/><rect x="9.5" y="7" width="5" height="10" rx="1"/><rect x="17" y="7" width="5" height="10" rx="1"/>',
  lock = '<rect x="4" y="11" width="16" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>',
  eye = '<path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
  phone = '<rect x="6" y="2" width="12" height="20" rx="2.5"/><path d="M11 18h2"/>',
  car = '<path d="M3 16v-4l2.5-6h13L21 12v4zM3 12h18"/><circle cx="7.5" cy="17.5" r="2"/><circle cx="16.5" cy="17.5" r="2"/>',
  antenna = '<path d="M12 9v13M8 22h8M7.5 12.5a6 6 0 0 1 0-8M16.5 12.5a6 6 0 0 0 0-8M4.5 15a10 10 0 0 1 0-13M19.5 15a10 10 0 0 0 0-13"/><circle cx="12" cy="8" r="1.3"/>',
  clock = '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3.5 2"/>',
  mail = '<rect x="2" y="5" width="20" height="14" rx="2"/><path d="M3 7l9 6 9-6"/>',
  flag = '<path d="M5 22V3M5 4h13l-3 4.5L18 13H5"/>',
  code = '<path d="M8 6l-6 6 6 6M16 6l6 6-6 6M14 4l-4 16"/>',
  layers = '<path d="M12 2l10 5-10 5L2 7zM2 12l10 5 10-5M2 17l10 5 10-5"/>',
  key = '<circle cx="7.5" cy="15.5" r="4.5"/><path d="M11 12L21 2M17 6l3 3M14.5 8.5l2.5 2.5"/>',
  bell = '<path d="M6 17V10a6 6 0 0 1 12 0v7l2 2H4zM10 22h4"/>',
  money = '<rect x="2" y="6" width="20" height="12" rx="2"/><circle cx="12" cy="12" r="3"/><path d="M5.5 9.5v5M18.5 9.5v5"/>',
  branch = '<circle cx="6" cy="5" r="2.5"/><circle cx="6" cy="19" r="2.5"/><circle cx="18" cy="8" r="2.5"/><path d="M6 7.5v9M18 10.5c0 4-6 3-11 6.5"/>',
  loop = '<path d="M20 11a8 8 0 0 0-14-4L3 10M3 4v6h6M4 13a8 8 0 0 0 14 4l3-3M21 20v-6h-6"/>',
  check = '<circle cx="12" cy="12" r="9"/><path d="M8 12.5l3 3 5.5-6"/>',
  x = '<circle cx="12" cy="12" r="9"/><path d="M9 9l6 6M15 9l-6 6"/>',
  gift = '<rect x="3" y="9" width="18" height="12" rx="1"/><path d="M3 13h18M12 9v12M12 9C8 9 6 7 7 5s4-1 5 4c1-5 4-6 5-4s-1 4-5 4z"/>',
  chat = '<path d="M3 4h18v13H10l-5 4v-4H3z"/><path d="M7.5 9h9M7.5 12.5h6"/>',
  box = '<path d="M12 2l9 5v10l-9 5-9-5V7zM3 7l9 5 9-5M12 12v10"/>',
  globe = '<circle cx="12" cy="12" r="9.5"/><path d="M2.5 12h19M12 2.5c3 3 4 6 4 9.500s-1 6.500-4 9.500c-3-3-4-6-4-9.500s1-6.500 4-9.500z"/>',
  scale = '<path d="M12 3v18M7 21h10M4 7h16M4 7l-2.500 7h5zM20 7l-2.500 7h5z"/>')
TDA_KIND_ICON <- c(actor = "user", service = "gear", process = "gear", store = "db", queue = "queue", model = "brain", gateway = "shield", cache = "bolt", external = "globe", monitor = "chart")

# ------------------------------------------------------------------ measuring text (Arial widths, a little spare room)
TDA_CW <- local({ w <- c(rep(.278, 1), .278, .355, .556, .556, .889, .667, .191, .333, .333, .389, .584, .278, .333, .278, .278, rep(.556, 10), .278, .278, .584, .584, .584, .556, 1.015,
  .667, .667, .722, .722, .667, .611, .778, .722, .278, .5, .667, .556, .833, .722, .778, .667, .778, .722, .667, .611, .722, .667, .944, .667, .667, .611, .278, .278, .278, .469, .556, .333,
  .556, .556, .5, .556, .556, .278, .556, .556, .222, .222, .5, .222, .833, .556, .556, .556, .556, .333, .5, .278, .556, .5, .722, .5, .5, .5, .334, .26, .334, .584); setNames(w, intToUtf8(32:126, multiple = TRUE)) })
tda_tw <- function(s, fs, bold = FALSE) { if (!nzchar(s)) return(0); w <- TDA_CW[strsplit(s, "", fixed = TRUE)[[1]]]; w[is.na(w)] <- .62; sum(w) * fs * (if (bold) 1.11 else 1.06) }
tda_wrap <- function(s, w, fs, bold = FALSE, max = 9L) {
  s <- trimws(s %||% ""); if (!length(s) || is.na(s) || !nzchar(s)) return(character(0))
  out <- character(0); cur <- ""
  for (p in strsplit(s, "\\s+|(?<=[a-z]-)(?=[a-z])", perl = TRUE)[[1]]) {   # may also break after a hyphen
    while (tda_tw(p, fs, bold) > w && nchar(p) > 3) {   # one very long word: cut with a hyphen
      k <- nchar(p); while (k > 2 && tda_tw(paste0(substr(p, 1, k), "-"), fs, bold) > w) k <- k - 1
      if (nzchar(cur)) { out <- c(out, cur); cur <- "" }
      out <- c(out, paste0(substr(p, 1, k), "-")); p <- substring(p, k + 1) }
    t <- if (nzchar(cur)) (if (grepl("[a-z]-$", cur) && grepl(paste0(cur, p), s, fixed = TRUE)) paste0(cur, p) else if (grepl("[a-z]-$", cur) && grepl(paste0(sub(".* ", "", cur), p), s, fixed = TRUE)) paste0(cur, p) else paste(cur, p)) else p
    if (tda_tw(t, fs, bold) <= w) cur <- t else { out <- c(out, cur); cur <- p } }
  if (nzchar(cur)) out <- c(out, cur)
  if (length(out) > max) { out <- out[seq_len(max)]; l <- out[max]
    while (nchar(l) > 1 && tda_tw(paste0(l, "\u2026"), fs, bold) > w) l <- substr(l, 1, nchar(l) - 1); out[max] <- paste0(sub("[ ,;:.]+$", "", l), "\u2026") }
  out
}

# ------------------------------------------------------------------ from drawing operations to SVG (real text and shapes)
tda_n <- function(x) { x <- round(as.numeric(x), 1); format(x, trim = TRUE, scientific = FALSE) }
tda_texts <- function(lines, x, y, fs, lh, col, fw = 400, a = "start", mono = FALSE) if (!length(lines)) "" else paste(sprintf(
  '<text x="%s" y="%s" font-size="%s" font-weight="%s" fill="%s" text-anchor="%s"%s>%s</text>', tda_n(x), tda_n(y + (seq_along(lines) - 1) * lh), tda_n(fs), fw, col, a,
  if (mono) ' xml:space="preserve" style="font-family:Consolas,\'Courier New\',monospace"' else "", td_esc(lines)), collapse = "")
tda_mix <- function(a, b, p) { m <- grDevices::col2rgb(a) * p + grDevices::col2rgb(b) * (1 - p); sprintf("#%02X%02X%02X", round(m[1]), round(m[2]), round(m[3])) }
tda_solid <- function(c, bg = "#FFFFFF") if (grepl("^#[0-9A-Fa-f]{8}$", c)) list(substr(c, 1, 7), round(strtoi(substr(c, 8, 9), 16L) / 255, 2)) else list(c, 1)
tda_attr <- function(o) paste0(if (is.null(o$f)) ' fill="none"' else { s <- tda_solid(o$f); paste0(' fill="', s[[1]], '"', if (s[[2]] < 1) sprintf(' fill-opacity="%s"', s[[2]])) },
  if (!is.null(o$s) && !identical(o$t, "poly")) sprintf(' stroke="%s" stroke-width="%s"', o$s, o$sw %||% 1.3), if (!is.null(o$d)) ' stroke-dasharray="6 5"')
tda_node_box <- function(o) {   # where the text of a box goes
  ic <- !is.null(o$i) && !is.null(TDA_ICON[[o$i]]); isz <- if ((o$fs %||% 13) >= 14 && o$h >= 40 && is.null(o$f2x)) 20 else 18
  left <- ic || identical(o$a, "left"); pad <- 9; tx <- if (ic) o$x + pad + isz + 7 else if (left) o$x + pad else o$x + o$w / 2
  tw <- if (identical(o$t, "dia")) o$w * .66 else if (ic) o$w - pad - isz - 7 - 6 else o$w - 2 * pad
  fs <- o$fs %||% 13; f2 <- o$f2 %||% 11; lh <- round(fs * 1.32); l2 <- round(f2 * 1.36); top <- if (identical(o$sh, "cyl")) 11 else 0
  list(ic = ic, isz = isz, left = left, tx = tx, tw = tw, fs = fs, f2 = f2, lh = lh, l2 = l2, top = top) }
tda_node_svg <- function(o) {
  b <- tda_node_box(o); avail <- o$h - b$top - 4; ll <- tda_wrap(o$l, b$tw, b$fs, TRUE); 
  while (length(ll) * b$lh > avail && b$fs > 9.5) { b$fs <- b$fs - .5; b$lh <- round(b$fs * 1.25); ll <- tda_wrap(o$l, b$tw, b$fs, TRUE) }
  room <- floor((avail - length(ll) * b$lh) / b$l2); ul <- if (room > 0) tda_wrap(o$u %||% "", b$tw, b$f2, max = room) else character(0)
  if (length(ul) && grepl("\u2026$", ul[length(ul)]) && b$f2 > 10) { f <- b$f2 - 1; l2 <- round(f * 1.25); r2 <- floor((avail - length(ll) * b$lh) / l2); u2 <- tda_wrap(o$u, b$tw, f, max = max(1, r2)); b$f2 <- f; b$l2 <- l2; ul <- u2 }
  th <- length(ll) * b$lh + length(ul) * b$l2; y0 <- b$top + (o$h - b$top - th) / 2
  shape <- if (identical(o$sh, "cyl")) { e <- 8; h <- o$h; w <- o$w
    sprintf('<path d="M0,%s A%s,%s 0 0 1 %s,%s V%s A%s,%s 0 0 1 0,%s Z"%s/><ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s" fill-opacity="0.35" stroke="%s" stroke-width="%s"/>',
      e, tda_n(w / 2), e, tda_n(w), e, tda_n(h - e), tda_n(w / 2), e, tda_n(h - e), tda_attr(o), tda_n(w / 2), e, tda_n(w / 2 - .5), e - .5, o$s, o$s, o$sw %||% 1.3)
  } else if (identical(o$t, "dia")) sprintf('<path d="M%s,0 L%s,%s L%s,%s L0,%s Z"%s/>', tda_n(o$w / 2), tda_n(o$w), tda_n(o$h / 2), tda_n(o$w / 2), tda_n(o$h), tda_n(o$h / 2), tda_attr(o))
  else sprintf('<rect width="%s" height="%s" rx="%s"%s/>', tda_n(o$w), tda_n(o$h), o$r %||% 6, tda_attr(o))
  icon <- if (b$ic) sprintf('<g transform="translate(9,%s) scale(%s)" fill="none" stroke="%s" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">%s</g>', tda_n(b$top + (o$h - b$top - b$isz) / 2), round(b$isz / 24, 3), o$ic %||% o$s %||% o$c, TDA_ICON[[o$i]]) else ""
  an <- if (b$left) "start" else "middle"
  sprintf('<g class="td-node" data-id="%s"%s transform="translate(%s,%s)" tabindex="0"><title>%s</title>%s%s%s%s</g>', td_esc(o$id), tda_st(o), tda_n(o$x), tda_n(o$y), td_esc(paste0(o$l, if (nzchar(o$tip %||% o$u %||% "")) paste0(": ", o$tip %||% o$u))), shape, icon,
    tda_texts(ll, b$tx - o$x, y0 + b$fs * .98, b$fs, b$lh, o$c, 600, an), tda_texts(ul, b$tx - o$x, y0 + length(ll) * b$lh + b$f2 * .98, b$f2, b$l2, o$c2 %||% o$c, 400, an))
}
# 1.4.65: a drawing operation is read by its exact field names. On a list, R's `$` also takes a field that only starts
# with the name asked for: a frame with no outline (no s, no sw) but with a Play step (st) was written with
# stroke="<step number>", and a link with no label but a label colour (lc) read the colour as its label.
tda_ops_env <- function(o) if (is.environment(o)) o else list2env(o, parent = emptyenv())
tda_st <- function(o) if (is.null(o$st)) "" else sprintf(' data-anim-step="%d"', as.integer(o$st))   # 1.4.62: story order for Play
# 1.4.68: the four arrow kinds are told apart in the drawing itself (and so in every saved format). A data arrow keeps the
# colour of its zone; control, event and feedback arrows get their own colour and dash, the same in every form.
TDA_ARROW_KIND <- list(
  data     = list(label = "Data flow (colour of its zone)", dash = NULL),
  control  = list(label = "Control / trigger", dash = "9 4", light = "#0369A1", dark = "#7DD3FC"),
  event    = list(label = "Event / message", dash = "2.5 4", light = "#B45309", dark = "#FCD34D", cap = "round"),
  feedback = list(label = "Feedback loop", dash = "11 4 2.5 4", light = "#6D28D9", dark = "#C4B5FD"))
tda_is_dark <- function(bg) { v <- grDevices::col2rgb(bg %||% "#FFFFFF"); sum(v * c(.299, .587, .114)) < 128 }
tda_kind_style <- function(k, bg) { st <- TDA_ARROW_KIND[[k %||% "data"]]; if (is.null(st) || is.null(st$dash)) return(NULL); list(col = if (tda_is_dark(bg)) st$dark else st$light, dash = st$dash, cap = st$cap) }
# A legend row for the arrow kinds the drawing really shows (visible arrows only), at y; returns list(svg, h).
tda_arrow_legend <- function(ops, y, ink, muted, bg, x0 = 40) {
  ks <- unique(unlist(lapply(ops, function(o) { o <- tda_ops_env(o); if (o$t %in% c("link", "curve") && !isTRUE(o$ghost) && nzchar(o$a %||% "") && is.null(o$so)) o$k %||% "data" })))
  ks <- intersect(names(TDA_ARROW_KIND), ks); if (!length(ks) || identical(ks, "data")) return(list(svg = "", h = 0))
  out <- sprintf('<g class="tda-legend" data-legend="arrows"><text x="%s" y="%s" font-size="13" font-weight="700" fill="%s">Arrows</text>', x0, y + 16, ink); x <- x0 + 66
  for (k in ks) { st <- tda_kind_style(k, bg); col <- if (is.null(st)) muted else st$col; lab <- TDA_ARROW_KIND[[k]]$label
    out <- paste0(out, sprintf('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="%s" stroke-width="2.4"%s%s/><path d="M%s,%s L%s,%s L%s,%s Z" fill="%s"/><text x="%s" y="%s" font-size="12.5" fill="%s">%s</text>',
      x, y + 12, x + 34, y + 12, col, if (is.null(st)) "" else sprintf(' stroke-dasharray="%s"', st$dash), if (!is.null(st$cap)) sprintf(' stroke-linecap="%s"', st$cap) else "",
      x + 42, y + 12, x + 33, y + 7.5, x + 33, y + 16.5, col, x + 50, y + 16.5, muted, td_esc(lab)))
    x <- x + 50 + tda_tw(lab, 12.5) + 30 }
  list(svg = paste0(out, "</g>"), h = 40)
}
tda_svg <- function(ops, wid, bg = "#FFFFFF") {
  z <- vapply(ops, function(o) as.numeric(o$z %||% 2), 0); ops <- ops[order(z)]
  arrow <- function(p, q, w, col) { v <- q - p; L <- sqrt(sum(v^2)); if (L < .1) return(""); u <- v / L; n <- c(-u[2], u[1]); s <- 3.2 + w * 1.7; b <- q - u * s * 1.7
    sprintf('<path d="M%s,%s L%s,%s L%s,%s Z" fill="%s" stroke="none" data-anim-flow="0"/>', tda_n(q[1]), tda_n(q[2]), tda_n(b[1] + n[1] * s * .75), tda_n(b[2] + n[2] * s * .75), tda_n(b[1] - n[1] * s * .75), tda_n(b[2] - n[2] * s * .75), col) }
  one <- function(o) { o <- tda_ops_env(o); switch(o$t,
    rect = sprintf('<rect x="%s" y="%s" width="%s" height="%s" rx="%s"%s%s/>', tda_n(o$x), tda_n(o$y), tda_n(max(o$w, .5)), tda_n(max(o$h, .5)), tda_n(min(o$r %||% 0, o$w / 2, o$h / 2)), tda_attr(o), tda_st(o)),
    head = { r <- min(o$r %||% 8, 9); paste0(if (!is.null(o$st)) sprintf('<g%s>', tda_st(o)), sprintf('<path d="M%s,%s v-%s q0,-%s %s,-%s h%s q%s,0 %s,%s v%s Z" fill="%s"/>', tda_n(o$x), tda_n(o$y + o$h), tda_n(o$h - r), r, r, r, tda_n(o$w - 2 * r), r, r, r, tda_n(o$h - r), o$f),
      tda_texts(tda_wrap(o$s, o$w - 24, o$fs, TRUE, 1), if (identical(o$a, "right")) o$x + o$w - 14 else o$x + o$w / 2, o$y + o$h / 2 + o$fs * .36, o$fs, 16, o$c, 700, if (identical(o$a, "right")) "end" else "middle"), if (!is.null(o$st)) "</g>") },
    text = paste0(if (!is.null(o$st)) sprintf('<g%s>', tda_st(o)), { m <- !is.null(o$m); fs <- o$fs %||% 12; lh <- o$lh %||% round(fs * 1.35); L <- if (m) o$s else tda_wrap(o$s, o$w + 4, fs, (o$fw %||% 400) >= 600)
      an <- switch(o$a %||% "left", center = "middle", right = "end", "start"); x <- switch(an, middle = o$x + o$w / 2, end = o$x + o$w, o$x)
      paste0(if (!is.null(o$bg)) sprintf('<rect x="%s" y="%s" width="%s" height="%s" rx="4" fill="%s"/>', tda_n(switch(an, middle = x - max(vapply(L, tda_tw, 0, fs = fs)) / 2, end = x - max(vapply(L, tda_tw, 0, fs = fs)), x) - 4), tda_n(o$y), tda_n(max(vapply(L, tda_tw, 0, fs = fs)) + 8), tda_n(length(L) * lh), o$bg) else "",
        if (!is.null(o$rot)) sprintf('<g transform="rotate(%s %s %s)">%s</g>', o$rot, tda_n(o$x + o$w / 2), tda_n(o$y + lh / 2), tda_texts(L, x, o$y + lh / 2 + fs * .36, fs, lh, o$c, o$fw %||% 400, an, m)) else tda_texts(L, x, o$y + lh / 2 + fs * .36, fs, lh, o$c, o$fw %||% 400, an, m)) }, if (!is.null(o$st)) "</g>"),
    node = , dia = tda_node_svg(o),
    poly = { p <- vapply(o$p, function(q) sprintf("%s,%s", tda_n(o$x + as.numeric(q[[1]]) * o$w / 100), tda_n(o$y + as.numeric(q[[2]]) * o$h / 100)), ""); L <- tda_wrap(o$s %||% "", o$w - 26, o$fs %||% 13, TRUE, 2); lh <- (o$fs %||% 13) + 4
      paste0(if (!is.null(o$st)) sprintf('<g%s>', tda_st(o)), '<polygon points="', paste(p, collapse = " "), '"', tda_attr(o), '/>', tda_texts(L, o$x + o$w / 2, o$y + o$h / 2 - (length(L) - 1) * lh / 2 + (o$fs %||% 13) * .36, o$fs %||% 13, lh, o$c %||% "#FFFFFF", 700, "middle"), if (!is.null(o$st)) "</g>") },
    ring = sprintf('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="none" stroke="%s" stroke-width="%s"/>', tda_n(o$x), tda_n(o$y), tda_n(o$rx), tda_n(o$ry), o$s, o$sw),
    chev = sprintf('<path d="M-5,-10 L6,0 L-5,10" transform="translate(%s,%s) rotate(%s) scale(%s)" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/>', tda_n(o$x), tda_n(o$y), tda_n(o$rot), o$k %||% .8, o$s, o$sw %||% 5),
    dot = sprintf('<circle cx="%s" cy="%s" r="%s" fill="%s"/>', tda_n(o$x), tda_n(o$y), o$r, o$f),
    step = sprintf('<g%s><circle cx="%s" cy="%s" r="%s" fill="%s"/><text x="%s" y="%s" font-size="12" font-weight="700" fill="%s" text-anchor="middle">%s</text></g>', tda_st(o), tda_n(o$x), tda_n(o$y), o$r, o$f, tda_n(o$x), tda_n(o$y + 4), o$c, td_esc(o$n)),
    curve = , link = { P <- matrix(as.numeric(unlist(o$p)), ncol = 2, byrow = TRUE); n <- nrow(P); if (n < 2) return(""); w <- o$sw %||% 2; cut <- function(a, b) { v <- b - a; L <- sqrt(sum(v^2)); if (L < 8) b else b - v / L * (4 + w * 1.6) }
      ks <- if (is.null(o$so)) tda_kind_style(o$k, bg) else NULL; if (!is.null(ks)) { o$s <- ks$col; o$lc <- ks$col }   # 1.4.68: arrow kind colour
      Q <- P; if (!is.null(o$he)) Q[n, ] <- cut(P[n - 1, ], P[n, ]); if (!is.null(o$hs)) Q[1, ] <- cut(P[2, ], P[1, ])
      path <- if (o$t == "curve") { m <- if (is.null(o$bow)) 0 else o$bow; sprintf("M%s,%s C%s,%s %s,%s %s,%s", tda_n(Q[1, 1]), tda_n(Q[1, 2]), tda_n(P[2, 1]), tda_n(P[2, 2]), tda_n(P[3, 1]), tda_n(P[3, 2]), tda_n(Q[4, 1]), tda_n(Q[4, 2])) } else td_round_path(Q, 7)
      lab <- if (nzchar(o$l %||% "") && !is.null(o$lp)) { lp <- unlist(o$lp); tda_texts(o$l, lp[1] + 2, lp[2] + 12.5, 12, 16, o$lc %||% o$s, 600) } else ""
      if (!is.null(o$raw)) path <- o$raw
      sprintf('<g class="td-edge%s" data-from="%s" data-to="%s" data-type="%s"%s><path d="%s" fill="none" stroke="%s" stroke-width="%s"%s%s stroke-linejoin="round" data-anim-flow="%s"/>%s%s%s</g>', if (isTRUE(o$ghost)) " tda-ghost" else "", td_esc(o$a), td_esc(o$b), td_esc(o$k %||% "data"), tda_st(o),
        path, o$s, w, if (!is.null(ks)) sprintf(' stroke-dasharray="%s"%s', ks$dash, if (!is.null(ks$cap)) sprintf(' stroke-linecap="%s"', ks$cap) else "") else if (!is.null(o$d)) ' stroke-dasharray="7 5"' else "", if (!is.null(o$so)) sprintf(' stroke-opacity="%s"', o$so) else "", if (isTRUE(o$ghost) || !nzchar(o$a %||% "")) "0" else "1", if (!is.null(o$he)) arrow(P[n - 1, ], P[n, ], w, o$s) else "", if (!is.null(o$hs)) arrow(P[2, ], P[1, ], w, o$s) else "", lab) }, "") }
  paste0('<style>.tda-ghost{opacity:0;pointer-events:none}.td-focus .td-edge.tda-ghost:not(.td-on){opacity:0!important}.td-focus .td-edge.tda-ghost.td-on{opacity:1!important}.td-node{cursor:pointer}</style>',
    paste(vapply(ops, one, ""), collapse = "\n"))
}

# ------------------------------------------------------------------ the drawing board used by the 14 layouts
tda_board <- function(d) {
  E <- new.env(parent = emptyenv()); th <- TDA_THEMES[[d$arch$type]]
  E$ops <- list(); E$R <- list(); E$Z <- list(); E$zone_of <- character(0); E$acc <- character(0)
  add <- function(...) { o <- list(...); E$ops[[length(E$ops) + 1L]] <- o[!vapply(o, is.null, TRUE)]; invisible() }
  dark <- isTRUE(th$dark); on_acc <- if (dark) "#0B1220" else "#FFFFFF"
  tint <- function(c, p = if (dark) .16 else .10) tda_mix(c, if (dark) th$panel else "#FFFFFF", p)
  acc <- function(i) th$acc[(i - 1) %% length(th$acc) + 1]
  icon_of <- function(k) { v <- TDA_KIND_ICON[k]; if (is.na(v)) "gear" else unname(v) }
  need_h <- function(cp, w, icon = TRUE, fs = 13, f2 = 11, cyl = FALSE, maxu = 3L) { tw <- if (icon && !cyl) w - 40 else w - 18
    length(tda_wrap(cp$label, tw, fs, TRUE)) * round(fs * 1.32) + length(tda_wrap(cp$description, tw, f2, max = maxu)) * round(f2 * 1.36) + 14 + if (cyl) 12 else 0 }
  node <- function(cp, x, y, w, h, col, icon = TRUE, fill = NULL, fs = 13, f2 = 11, bw = 1.3, ink = NULL, cyl = identical(cp$kind, "store") && h >= 44, r = 6, zone = "", dash = FALSE) {
    cy <- isTRUE(cyl); add(z = 2, t = "node", id = cp$id, x = x, y = y, w = w, h = h, l = cp$label, u = cp$description, i = if (icon && !cy) icon_of(cp$kind), f = fill %||% th$card, s = col, sw = bw, r = r, c = ink %||% th$ink, c2 = if (is.null(ink)) th$muted else ink, ic = if (is.null(ink)) col else ink,
      fs = fs, f2 = f2, a = if (icon && !cy) "left" else "center", sh = if (cy) "cyl", d = if (dash) 1, tip = cp$tip)
    E$R[[cp$id]] <- c(x, y, w, h); if (nzchar(zone)) E$zone_of[cp$id] <- zone }
  bal <- function(n, cols) { cols <- min(cols, n); if (cols > 2 && n %% cols == 1) for (k in (cols - 1):2) if (n %% k != 1) return(k); cols }   # no single box left alone on the last row
  # a grid of boxes: row heights follow the text; H = stretch to this height
  rows_of <- function(cs, w, cols, gx, gy, fs, f2) { n <- nrow(cs); cw <- (w - gx * (cols - 1)) / cols
    hs <- vapply(seq_len(n), function(i) need_h(cs[i, ], cw, fs = fs, f2 = f2, cyl = identical(cs$kind[i], "store")), 0); r <- (seq_len(n) - 1) %/% cols; pmax(40, tapply(hs, r, max)) }
  grid_h <- function(cs, w, cols, gx = 8, gy = 8, fs = 13, f2 = 11) { if (!nrow(cs)) return(0); h <- rows_of(cs, w, bal(nrow(cs), cols), gx, gy, fs, f2); sum(h) + gy * (length(h) - 1) }
  grid <- function(cs, x, y, w, cols, H = NULL, col, gx = 8, gy = 8, fs = 13, f2 = 11, zone = "", stretch = 1.75) { n <- nrow(cs); if (!n) return(0); cols <- bal(n, cols); hs <- rows_of(cs, w, cols, gx, gy, fs, f2)
    if (!is.null(H)) { spare <- H - sum(hs) - gy * (length(hs) - 1); if (spare > 0) { g <- pmin(spare / length(hs), hs * (stretch - 1)); hs <- hs + g; left <- H - sum(hs) - gy * (length(hs) - 1); if (left > 1 && length(hs) > 1) gy <- gy + min(left / (length(hs) - 1), 36) } }
    yy <- y; nr <- length(hs)
    for (r in seq_len(nr)) { ix <- which((seq_len(n) - 1) %/% cols == r - 1); k <- if (r == nr) length(ix) else cols; cw <- (w - gx * (k - 1)) / k
      for (j in seq_along(ix)) node(cs[ix[j], ], x + (j - 1) * (cw + gx), yy, cw, hs[r], col, fs = fs, f2 = f2, zone = zone); yy <- yy + hs[r] + gy }
    yy - gy - y }
  comps <- d$components; comps$tip <- comps$description; zones <- d$arch$zones
  of <- function(name) comps[comps$lane == name, , drop = FALSE]
  zr <- function(...) zones[zones$role %in% c(...), , drop = FALSE]
  gap <- function(name) { cs <- of(name); inner <- sum(d$connections$from %in% cs$id & d$connections$to %in% cs$id); if (inner >= max(2, nrow(cs) * .4)) c(24, 18) else c(8, 8) }
  zone_h <- function(name, w, cols, note = "") { g <- gap(name); 34 + (if (nzchar(note)) 18 else 0) + grid_h(of(name), w - 20, cols, g[1], g[2]) + 10 }
  zone <- function(name, x, y, w, cols, H, col, note = "", head = TRUE, dash = FALSE) { g <- gap(name)
    add(z = 0, t = "rect", x = x, y = y, w = w, h = H, f = tint(col, if (dark) .10 else .06), s = col, sw = 1.5, r = 9, d = if (dash) 1)
    if (head) add(z = 0, t = "head", x = x, y = y, w = w, h = 26, f = col, c = on_acc, s = name, fs = 13, r = 9, a = "center") else add(z = 3, t = "text", x = x + 10, y = y + 6, w = w - 20, s = name, fs = 13, c = col, fw = 700, a = "left", lh = 18)
    top <- 34; if (nzchar(note)) { add(z = 3, t = "text", x = x + 10, y = y + 30, w = w - 20, s = td_trunc(note, floor((w - 20) / 5.6)), fs = 11, c = th$muted, fw = 400, a = "left", lh = 16); top <- 52 }
    grid(of(name), x + 10, y + top, w - 20, cols, H - top - 10, col, g[1], g[2], zone = name); E$Z[[name]] <- c(x, y, w, H); E$acc[name] <- col; invisible(H) }
  # panels side by side, widths by content, one height
  row_panels <- function(zs, x, y, w, k0 = 1, gx = 26, min_cell = 158, maxrows = NULL) { n <- nrow(zs); if (!n) return(0)
    cnt <- pmax(2, vapply(zs$name, function(z) nrow(of(z)), 0)); wt <- sqrt(cnt) + .6; ws <- (w - gx * (n - 1)) * wt / sum(wt); cols <- pmax(1, pmin(cnt, floor((ws - 12) / min_cell)))
    H <- max(vapply(seq_len(n), function(i) zone_h(zs$name[i], ws[i], cols[i], zs$note[i]), 0)); xx <- x
    for (i in seq_len(n)) { zone(zs$name[i], xx, y, ws[i], cols[i], H, acc(k0 + i - 1), zs$note[i]); xx <- xx + ws[i] + gx }
    H }
  stack_panels <- function(zs, x, y, w, H = NULL, cols = 2, k0 = 1, gy = 26) { n <- nrow(zs); if (!n) return(0); hs <- vapply(seq_len(n), function(i) zone_h(zs$name[i], w, cols, zs$note[i]), 0)
    tot <- sum(hs) + gy * (n - 1); if (!is.null(H) && H > tot) { hs <- hs + (H - tot) * hs / sum(hs); tot <- H }; yy <- y
    if (is.null(H) || H >= 0) for (i in seq_len(n)) { zone(zs$name[i], x, yy, w, cols, hs[i], acc(k0 + i - 1), zs$note[i]); yy <- yy + hs[i] + gy }
    tot }
  stack_h <- function(zs, w, cols = 2, gy = 26) if (!nrow(zs)) 0 else sum(vapply(seq_len(nrow(zs)), function(i) zone_h(zs$name[i], w, cols, zs$note[i]), 0)) + gy * (nrow(zs) - 1)
  support <- function(y, k0 = 3) { s <- zr("support"); if (!nrow(s)) return(y); for (i in seq(1, nrow(s), by = 3)) y <- y + row_panels(s[i:min(nrow(s), i + 2), , drop = FALSE], 40, y, 1840, k0 + i - 1) + 38; y }
  list(E = E, th = th, add = add, node = node, grid = grid, grid_h = grid_h, zone = zone, zone_h = zone_h, row_panels = row_panels, stack_panels = stack_panels, stack_h = stack_h, support = support, of = of, zr = zr, acc = acc, tint = tint, on_acc = on_acc, need_h = need_h, comps = comps, dark = dark)
}

# connections: short clear ones as arrows box to box; the rest as one arrow between the zones; every connection still
# appears when a box is pointed at (class tda-ghost) and is listed in the details, the text and the table row
tda_links <- function(B, d, skip = character(0), zone_arrows = TRUE) {
  E <- B$E; cn <- d$connections; if (!nrow(cn)) return(invisible()); R <- E$R; Z <- E$Z; th <- B$th; key <- paste(cn$from, cn$to)
  M <- do.call(rbind, R); ids <- names(R); ZM <- if (length(Z)) do.call(rbind, Z) else matrix(0, 0, 4)
  clear <- function(x1, y1, x2, y2, but, MM = M, nm = ids) { k <- !(nm %in% but); if (!any(k)) return(TRUE); m <- MM[k, , drop = FALSE]; !any(min(x1, x2) < m[, 1] + m[, 3] + 1 & max(x1, x2) > m[, 1] - 1 & min(y1, y2) < m[, 2] + m[, 4] + 1 & max(y1, y2) > m[, 2] - 1) }
  used <- list(); for (o in E$ops) if (identical(o$t, "link")) for (k in seq_len(length(o$p) - 1)) used[[length(used) + 1]] <- round(c(as.numeric(o$p[[k]]), as.numeric(o$p[[k + 1]])))
  taken <- function(P) any(vapply(used, function(u) { if (P[1] == P[3] && u[1] == u[3]) abs(P[1] - u[1]) < 9 && min(P[2], P[4]) < max(u[2], u[4]) && max(P[2], P[4]) > min(u[2], u[4]) else if (P[2] == P[4] && u[2] == u[4]) abs(P[2] - u[2]) < 6 && min(P[1], P[3]) < max(u[1], u[3]) && max(P[1], P[3]) > min(u[1], u[3]) else FALSE }, TRUE))
  straight <- function(a, b, but, MM, nm, minlap = 14, mingap = 9, maxgap = 400) {
    if (length(a) < 4 || length(b) < 4 || anyNA(c(a, b))) return(NULL)   # 1.4.63: a zone that has no frame (no warnings)
    ox <- c(max(a[1], b[1]), min(a[1] + a[3], b[1] + b[3])); oy <- c(max(a[2], b[2]), min(a[2] + a[4], b[2] + b[4]))
    for (f in c(.5, .3, .7, .15, .85)) {
      if (diff(oy) >= minlap && diff(ox) < 0) { y <- oy[1] + diff(oy) * f; P <- if (a[1] < b[1]) c(a[1] + a[3], y, b[1], y) else c(a[1], y, b[1] + b[3], y) }
      else if (diff(ox) >= minlap && diff(oy) < 0) { x <- ox[1] + diff(ox) * f; P <- if (a[2] < b[2]) c(x, a[2] + a[4], x, b[2]) else c(x, a[2], x, b[2] + b[4]) } else return(NULL)
      g <- abs(P[1] - P[3]) + abs(P[2] - P[4]); if (g < mingap || g > maxgap) return(NULL)
      P <- round(P); if (clear(P[1], P[2], P[3], P[4], but, MM, nm) && !taken(P)) return(P) }
    NULL }
  lab_ok <- list()
  put <- function(P, a, b, lab, typ, w, both = FALSE, col = NULL) { used[[length(used) + 1]] <<- P; dash <- typ %in% c("feedback", "control", "event"); col <- col %||% if (identical(typ, "feedback")) B$acc(4) else if (d$arch$type == "funnel" && b %in% ids && min(P[1], P[3]) > 240 && max(P[1], P[3]) < 1440) "#FFFFFF" else th$line; lp <- NULL; g <- abs(P[1] - P[3]) + abs(P[2] - P[4]); L <- td_trunc(td_clean(lab), 34); tw <- tda_tw(L, 12, TRUE) + 6
    if (nzchar(L)) { c1 <- if (P[1] == P[3]) c(P[1] + 7, if (g > 60) max(P[2], P[4]) - 24 else (P[2] + P[4]) / 2 - 8) else if (tw < g - 14) c((P[1] + P[3]) / 2 - tw / 2, P[2] - 19)
      if (!is.null(c1)) { q <- c(c1, tw, 16); hit <- function(m) nrow(m) > 0 && any(q[1] < m[, 1] + m[, 3] & q[1] + q[3] > m[, 1] & q[2] < m[, 2] + m[, 4] & q[2] + q[4] > m[, 2])
        zin <- if (P[1] == P[3] && nrow(ZM)) ZM[!(ZM[, 1] < q[1] & ZM[, 1] + ZM[, 3] > q[1] + q[3] & ZM[, 2] < q[2] & ZM[, 2] + ZM[, 4] > q[2] + q[4]), , drop = FALSE] else matrix(0, 0, 4)
        if (!hit(M) && !hit(zin) && q[1] + q[3] < 1900 && !hit(if (length(lab_ok)) do.call(rbind, lab_ok) else matrix(0, 0, 4))) { lp <- c1; lab_ok[[length(lab_ok) + 1]] <<- q } } }
    B$add(z = 1, t = "link", a = a, b = b, p = list(P[1:2], P[3:4]), s = col, sw = w, d = if (dash) 1, he = 1, hs = if (both) 1, k = typ, l = if (is.null(lp)) NULL else L, lp = lp, lc = col) }
  nl <- attr(E$Z, "nolines"); quiet <- cn$from %in% nl | cn$to %in% nl; shown <- key %in% skip; zpair <- list()
  for (i in which(!shown)) { a <- R[[cn$from[i]]]; b <- R[[cn$to[i]]]; if (is.null(a) || is.null(b)) next
    P <- if (quiet[i]) NULL else straight(a, b, c(cn$from[i], cn$to[i]), M, ids); if (!is.null(P)) { put(P, cn$from[i], cn$to[i], cn$label[i], cn$type[i], 2); shown[i] <- TRUE
      zpair[[paste(sort(c(E$zone_of[cn$from[i]] %|d|% "", E$zone_of[cn$to[i]] %|d|% "")), collapse = "\r")]] <- TRUE } }
  if (zone_arrows && length(Z)) for (i in which(!shown)) { za <- unname(E$zone_of[cn$from[i]]); zb <- unname(E$zone_of[cn$to[i]]); if (is.na(za) || is.na(zb) || za == zb) next
    k <- paste(sort(c(za, zb)), collapse = "\r"); if (!is.null(zpair[[k]])) next
    P <- straight(Z[[za]], Z[[zb]], c(za, zb), ZM, names(Z), minlap = 30, mingap = 16); if (is.null(P)) next
    # a zone arrow must not run through a box of a third zone
    back <- any(E$zone_of[cn$from] == zb & E$zone_of[cn$to] == za, na.rm = TRUE); put(P, za, zb, cn$label[i], cn$type[i], 3, both = back); zpair[[k]] <- TRUE }
  for (i in which(!shown)) { a <- R[[cn$from[i]]]; b <- R[[cn$to[i]]]; if (is.null(a) || is.null(b)) next; p <- a[1:2] + a[3:4] / 2; q <- b[1:2] + b[3:4] / 2; v <- q - p; n <- c(-v[2], v[1]) * .12
    B$add(z = 5, t = "curve", a = cn$from[i], b = cn$to[i], p = list(p, p + v / 3 + n, p + v * 2 / 3 + n, q), s = B$acc(2), sw = 2.5, he = 1, k = cn$type[i], ghost = TRUE) }
  invisible()
}

# ------------------------------------------------------------------ the 14 layouts. Each returns the height used.
TDA_LAYOUT <- list()
TDA_LAYOUT$swimlane <- function(B, d) { L <- B$zr("lane"); S <- B$zr("side"); sw <- if (nrow(S)) 330 else 0; W <- 1840 - if (sw) sw + 30 else 0; y <- 34; y0 <- y
  for (i in seq_len(nrow(L))) { z <- L$name[i]; cs <- B$of(z); n <- nrow(cs); cols <- min(n, if (n > 7) ceiling(n / 2) else n, 7); ix <- 40 + 176; iw <- W - 176 - 12; h <- max(84, B$grid_h(cs, iw, cols, 26, 18) + 24); col <- B$acc(i)
    B$add(z = 0, t = "rect", x = 40, y = y, w = W, h = h, f = B$tint(col, .07), s = col, sw = 1.5, r = 9); B$add(z = 0, t = "rect", x = 40, y = y, w = 160, h = h, f = col, r = 9)
    tl <- tda_wrap(z, 140, 15, TRUE, 3); nl <- tda_wrap(L$note[i], 140, 11, max = 3); th <- length(tl) * 20 + length(nl) * 15; ty <- y + (h - th) / 2
    for (t in tl) { B$add(z = 3, t = "text", x = 50, y = ty, w = 145, s = t, fs = 15, c = B$on_acc, fw = 700, a = "left", lh = 20); ty <- ty + 20 }; for (t in nl) { B$add(z = 3, t = "text", x = 50, y = ty, w = 145, s = t, fs = 11, c = B$on_acc, fw = 400, a = "left", lh = 15); ty <- ty + 15 }
    B$grid(cs, ix, y + 12, iw, cols, h - 24, col, 26, 18, zone = z); B$E$Z[[z]] <- c(40, y, W, h); y <- y + h + 36 }
  y <- y - 36; if (sw) { need <- B$stack_h(S, sw, 2); H <- max(y - y0, need); B$stack_panels(S, 40 + W + 30, y0, sw, H, 2, 5); y <- y0 + H }
  B$support(y + 40) }
TDA_LAYOUT$pipeline <- function(B, d) { y <- 34; C <- B$zr("control")
  for (i in seq_len(nrow(C))) { cs <- B$of(C$name[i]); n <- nrow(cs); h <- B$grid_h(cs, 1840 - 190, min(n, 8)) + 18; B$add(z = 0, t = "rect", x = 40, y = y, w = 1840, h = h, f = B$th$panel, s = B$acc(7), sw = 1.5, r = 9); B$add(z = 3, t = "text", x = 52, y = y + 9, w = 160, s = C$name[i], fs = 13, c = B$acc(7), fw = 700, a = "left", lh = 18)
    B$grid(cs, 40 + 180, y + 9, 1840 - 190, 8, h - 18, B$acc(7), zone = C$name[i]); B$E$Z[[C$name[i]]] <- c(40, y, 1840, h); y <- y + h + 30 }
  S <- B$zr("stage"); n <- nrow(S); cnt <- vapply(S$name, function(z) nrow(B$of(z)), 0); cols <- ifelse(cnt > 9 & n <= 5, 2, 1); gx <- 40; ws <- (1840 - gx * (n - 1)) * ifelse(cols == 2, 1.7, 1) / sum(ifelse(cols == 2, 1.7, 1)); H <- max(vapply(seq_len(n), function(i) B$grid_h(B$of(S$name[i]), ws[i] - 24, cols[i], 10, 16) + 24, 0)); x <- 40
  for (i in seq_len(n)) { col <- B$acc(i); B$add(z = 0, t = "poly", x = x, y = y, w = ws[i] + (if (i < n) 28 else 0), h = 32, p = if (i == 1) list(c(0, 0), c(94, 0), c(100, 50), c(94, 100), c(0, 100)) else list(c(0, 0), c(94, 0), c(100, 50), c(94, 100), c(0, 100), c(6, 50)), f = col, s = paste(i, S$name[i]), c = B$on_acc, fs = 14)
    B$add(z = 0, t = "rect", x = x, y = y + 40, w = ws[i], h = H, f = B$tint(col, .08), s = col, sw = 1.5, r = 9); B$grid(B$of(S$name[i]), x + 12, y + 52, ws[i] - 24, cols[i], H - 24, col, 10, 16, zone = S$name[i]); B$E$Z[[S$name[i]]] <- c(x, y + 40, ws[i], H); x <- x + ws[i] + gx }
  y <- y + 40 + H; cn <- d$connections; zf <- match(B$E$zone_of[cn$from], S$name); zt <- match(B$E$zone_of[cn$to], S$name); back <- which(!is.na(zf) & !is.na(zt) & zt < zf & cn$type == "feedback"); back <- back[!duplicated(paste(zf[back], zt[back]))][seq_len(min(3, length(back[!duplicated(paste(zf[back], zt[back]))])))]
  for (k in seq_along(back)) { i <- back[k]; a <- B$E$Z[[S$name[zf[i]]]]; b <- B$E$Z[[S$name[zt[i]]]]; yy <- y + 6 + 18 * k; xa <- a[1] + a[3] * (.35 + .12 * k); xb <- b[1] + b[3] * (.25 + .14 * k)
    B$add(z = 1, t = "link", a = cn$from[i], b = cn$to[i], p = list(c(xa, y), c(xa, yy), c(xb, yy), c(xb, y)), s = B$acc(6), sw = 2, d = 1, he = 1, k = "feedback", l = td_trunc(cn$label[i], 34), lp = c((xa + xb) / 2 - 40, yy - 17), lc = B$acc(6)) }
  B$skip <- paste(cn$from[back], cn$to[back]); attr(B$E$Z, "skip") <- B$skip; B$support(y + 44 + 18 * length(back), 3) }
TDA_LAYOUT$cycle <- function(B, d) { L <- B$zr("left"); R <- B$zr("right"); lz <- B$zr("loop"); cs <- do.call(rbind, lapply(lz$name, B$of)); n <- nrow(cs); pw <- if (nrow(L) || nrow(R)) 440 else 0; y0 <- 34; H <- max(B$stack_h(L, pw), B$stack_h(R, pw), 640)
  if (nrow(L)) B$stack_panels(L, 40, y0, pw, H, 2, 2); if (nrow(R)) B$stack_panels(R, 1880 - pw, y0, pw, H, 2, 4)
  cx <- 960; cy <- y0 + H / 2; nw <- 176; nh <- max(vapply(seq_len(n), function(i) B$need_h(cs[i, ], nw), 0)); rx <- 330; ry <- min(max(H / 2 - nh / 2 - 8, 230), 330); V <- B$acc(1)
  B$add(z = 0, t = "ring", x = cx, y = cy, rx = rx, ry = ry, sw = 28, s = tda_mix(V, "#FFFFFF", .16))
  A <- -90 + 360 * (seq_len(n) - 1) / n; pos <- function(a) c(cx + rx * cos(a * pi / 180), cy + ry * sin(a * pi / 180))
  for (i in seq_len(n)) { p <- pos(A[i]); cp <- cs[i, ]; cp$label <- paste(i, cp$label); B$node(cp, p[1] - nw / 2, p[2] - nh / 2, nw, nh, B$acc(c(1, 1, 4, 5, 3, 3, 2, 2, 1)[(i - 1) %% 9 + 1]), bw = 2.2, r = 12, cyl = FALSE)
    a2 <- A[i] + 360 / n; tt <- seq(A[i] + 360 / n * .18, a2 - 360 / n * .18, length.out = 14); pp <- t(vapply(tt, pos, c(0, 0)))
    B$add(z = 1, t = "link", a = cs$id[i], b = cs$id[i %% n + 1], p = list(pp[1, ], pp[14, ]), raw = paste0("M", paste(sprintf("%.1f,%.1f", pp[, 1], pp[, 2]), collapse = " L")), s = V, sw = 3, so = "0.01", k = "data")
    m <- A[i] + 180 / n; q <- pos(m); B$add(z = 2, t = "chev", x = q[1], y = q[2], rot = atan2(ry * cos(m * pi / 180), -rx * sin(m * pi / 180)) * 180 / pi, s = V, k = .75, sw = 5) }
  K <- B$zr("core"); if (nrow(K)) { kc <- do.call(rbind, lapply(K$name, B$of)); kw <- 290; kc <- kc[seq_len(min(6, nrow(kc))), ]; gh <- B$grid_h(kc, kw - 40, 2); bh <- gh + 66; B$add(z = 0, t = "rect", x = cx - kw / 2, y = cy - bh / 2, w = kw, h = bh, f = B$tint(V, .1), s = V, sw = 2, r = 34)
    B$add(z = 3, t = "text", x = cx - kw / 2, y = cy - bh / 2 + 12, w = kw, s = K$name[1], fs = 17, c = B$th$ink, fw = 700, a = "center", lh = 24); B$grid(kc, cx - kw / 2 + 20, cy - bh / 2 + 44, kw - 40, 2, NULL, V, zone = K$name[1]) }
  for (z in lz$name) B$E$zone_of[B$of(z)$id] <- z; B$E$Z[[lz$name[1]]] <- c(cx - rx - nw / 2, y0, 2 * rx + nw, H); cn <- d$connections; ord <- match(cn$from, cs$id); nx <- match(cn$to, cs$id)
  skip <- paste(cn$from, cn$to)[!is.na(ord) & !is.na(nx) & nx == ord %% n + 1]; Zp <- B$E$Z; seen <- character(0); yu <- numeric(0); tk <- c(0, 0)
  for (i in which(xor(!is.na(ord), !is.na(nx)))) { st <- if (is.na(ord[i])) cn$to[i] else cn$from[i]; ot <- if (is.na(ord[i])) cn$from[i] else cn$to[i]; z <- unname(B$E$zone_of[ot]); side <- if (z %in% L$name) 1 else if (z %in% R$name) 2 else 0; q <- B$E$R[[st]]; if (!side || z %in% seen) next
    if ((side == 1) != (q[1] + q[3] / 2 <= cx + 1) && abs(q[1] + q[3] / 2 - cx) > 2) next; ys <- q[2] + q[4] / 2; while (any(abs(yu - ys) < 12)) ys <- ys + 14; if (ys > q[2] + q[4] - 4) next; b <- Zp[[z]]; ym <- min(max(ys, b[2] + 44), b[2] + b[4] - 20); xe <- if (side == 1) b[1] + b[3] else b[1]; xs <- if (side == 1) q[1] else q[1] + q[3]; tk[side] <- tk[side] + 1; xg <- if (side == 1) xe + 14 + 12 * tk[1] else xe - 14 - 12 * tk[2]
    P <- if (abs(ym - ys) < 1) list(c(xe, ys), c(xs, ys)) else list(c(xe, ym), c(xg, ym), c(xg, ys), c(xs, ys)); if (is.na(nx[i])) P <- rev(P); both <- any(cn$from %in% B$of(z)$id & cn$to %in% cs$id) && any(cn$to %in% B$of(z)$id & cn$from %in% cs$id); cl <- unname(B$E$acc[z]); lab <- td_trunc(cn$label[i], 28); tw <- tda_tw(lab, 12, TRUE); room <- abs(xs - (if (abs(ym - ys) < 1) xe else xg))
    B$add(z = 1, t = "link", a = cn$from[i], b = cn$to[i], p = P, s = cl, sw = 2.6, he = 1, hs = if (both) 1, k = cn$type[i], l = if (tw < room - 12) lab, lp = c((xs + (if (abs(ym - ys) < 1) xe else xg)) / 2 - tw / 2, ys - 19), lc = cl); seen <- c(seen, z); yu <- c(yu, ys); skip <- c(skip, paste(cn$from[i], cn$to[i])) }
  B$E$Z[[lz$name[1]]] <- NULL; attr(B$E$Z, "skip") <- skip; B$support(y0 + H + 40, 5) }
TDA_LAYOUT$hub_spoke <- function(B, d) { S <- B$zr("spoke"); K <- B$zr("core"); n <- nrow(S); top <- if (n >= 7) 1 else 0; rest <- setdiff(seq_len(n), if (top) 1); li <- rest[seq_along(rest) %% 2 == 1]; ri <- rest[seq_along(rest) %% 2 == 0]; pw <- 440; hx <- 40 + pw + 80; hw <- 1840 - 2 * (pw + 80); y0 <- 34; ty <- 0
  th <- if (top) B$row_panels(S[1, , drop = FALSE], hx, y0, hw, 1) else 0; hy <- y0 + if (top) th + 38 else 0
  kn <- nrow(K); big <- K$name[1]; kin <- hw - 40; first <- B$zone_h(big, kin, min(5, nrow(B$of(big)))); rk <- K[-1, , drop = FALSE]; cols <- if (nrow(rk) == 4) 2 else min(3, max(1, nrow(rk))); kw <- (kin - 26 * (cols - 1)) / cols
  rh <- if (nrow(rk)) tapply(vapply(seq_len(nrow(rk)), function(i) B$zone_h(rk$name[i], kw, if (kw > 330) 2 else 1), 0), (seq_len(nrow(rk)) - 1) %/% cols, max) else numeric(0)
  inner <- 44 + first + sum(rh + 30) + 22; H <- max(B$stack_h(S[li, ], pw), B$stack_h(S[ri, ], pw), inner + hy - y0); hh <- H - (hy - y0); extra <- (hh - inner) / (1 + length(rh)); col <- B$acc(1)
  B$add(z = 0, t = "rect", x = hx, y = hy, w = hw, h = hh, f = B$tint(col, .07), s = col, sw = 3, r = 40); B$add(z = 3, t = "text", x = hx + 26, y = hy + 12, w = hw - 60, s = "The hub", fs = 17, c = B$th$ink, fw = 700, a = "left", lh = 24)
  y <- hy + 44; B$zone(big, hx + 20, y, kin, min(5, nrow(B$of(big))), first + extra, col, K$note[1], head = FALSE); y <- y + first + extra + 30
  for (r in seq_along(rh)) { for (i in which((seq_len(nrow(rk)) - 1) %/% cols == r - 1)) B$zone(rk$name[i], hx + 20 + ((i - 1) %% cols) * (kw + 26), y, kw, if (kw > 330) 2 else 1, rh[r] + extra, B$acc(i + 1), rk$note[i], head = FALSE); y <- y + rh[r] + extra + 30 }
  if (length(li)) B$stack_panels(S[li, , drop = FALSE], 40, y0, pw, H, 2, 2); if (length(ri)) B$stack_panels(S[ri, , drop = FALSE], 1880 - pw, y0, pw, H, 2, 3)
  hub <- c(hx, hy, hw, hh); cn <- d$connections; zc <- K$name   # one arrow per spoke, to the edge of the hub
  for (i in seq_len(n)) { z <- S$name[i]; q <- B$E$Z[[z]]; o <- which(B$E$zone_of[cn$from] == z & B$E$zone_of[cn$to] %in% zc); v <- which(B$E$zone_of[cn$to] == z & B$E$zone_of[cn$from] %in% zc); if (!length(o) && !length(v)) next; j <- c(o, v)[1]; typ <- cn$type[j]; cl <- unname(B$E$acc[z])
    P <- if (top && i == 1) list(c(hx + hw / 2, q[2] + q[4]), c(hx + hw / 2, hy)) else { yy <- min(max(q[2] + q[4] / 2, hy + 50), hy + hh - 50); if (yy > q[2] + q[4] - 12) { ya <- q[2] + q[4] / 2; if (q[1] < hx) list(c(q[1] + q[3], ya), c(hx - 24, ya), c(hx - 24, yy), c(hx, yy)) else list(c(q[1], ya), c(hx + hw + 24, ya), c(hx + hw + 24, yy), c(hx + hw, yy)) } else if (q[1] < hx) list(c(q[1] + q[3], yy), c(hx, yy)) else list(c(q[1], yy), c(hx + hw, yy)) }
    if (!length(o)) P <- rev(P); lab <- td_trunc(cn$label[j], 40); L <- tda_wrap(lab, 70, 11, TRUE, 3); vert <- length(P) == 2 && P[[1]][1] == P[[2]][1]; elb <- length(P) == 4; xl <- if (q[1] < hx) q[1] + q[3] else hx + hw; yl <- if (elb) q[2] + q[4] / 2 else P[[1]][2]
    B$add(z = 1, t = "link", a = z, b = "hub", p = P, s = cl, sw = 3, he = 1, hs = if (length(o) && length(v)) 1, d = if (typ %in% c("feedback", "control")) 1, k = typ, l = if (vert) lab, lp = if (vert) c(P[[1]][1] + 8, (P[[1]][2] + P[[2]][2]) / 2 - 8), lc = cl)
    if (!vert) for (k in seq_along(L)) B$add(z = 3, t = "text", x = xl + 4, y = if (elb) yl - 5 - 14 * (length(L) - k + 1) else yl + 5 + (k - 1) * 14, w = 72, s = L[k], fs = 11, c = cl, fw = 600, a = "center", lh = 14) }
  attr(B$E$Z, "spokes") <- S$name; B$support(y0 + H + 40, 3) }
TDA_LAYOUT$layer_stack <- function(B, d) { L <- B$zr("layer"); P <- B$zr("pillar"); np <- nrow(P); pw <- 164; W <- 1840 - np * (pw + 14); y0 <- 34; y <- y0; n <- nrow(L)
  geo <- lapply(seq_len(n), function(i) { cs <- B$of(L$name[i]); cols <- min(nrow(cs), if (nrow(cs) > 9) ceiling(nrow(cs) / 2) else nrow(cs), 9); list(cs = cs, cols = cols, h = max(76, B$grid_h(cs, W - 296, cols) + 20)) })
  ph <- if (np) max(vapply(P$name, function(z) B$grid_h(B$of(z), pw - 16, 1) + 46, 0)) else 0; tot <- sum(vapply(geo, function(g) g$h, 0)) + 22 * (n - 1); ex <- max(0, ph - tot) / n
  for (i in seq_len(n)) { g <- geo[[i]]; h <- g$h + ex; col <- B$acc(i); z <- L$name[i]; B$add(z = 0, t = "rect", x = 40, y = y, w = 138, h = h, f = "#FFFFFF", s = col, sw = 2.5, r = 6); tl <- tda_wrap(toupper(z), 126, 14, TRUE, 3)
    for (k in seq_along(tl)) B$add(z = 3, t = "text", x = 42, y = y + h / 2 - length(tl) * 9.5 + (k - 1) * 19, w = 134, s = tl[k], fs = 14, c = col, fw = 700, a = "center", lh = 19)
    B$add(z = 0, t = "rect", x = 184, y = y, w = 134, h = h, f = B$tint(col, .14), r = 6); nl <- tda_wrap(L$note[i], 118, 11.5, max = floor((h - 10) / 16)); for (k in seq_along(nl)) B$add(z = 3, t = "text", x = 192, y = y + h / 2 - length(nl) * 8 + (k - 1) * 16, w = 122, s = nl[k], fs = 11.5, c = B$th$ink, fw = 500, a = "left", lh = 16)
    B$add(z = 0, t = "rect", x = 324, y = y, w = W - 284, h = h, f = B$tint(col, .14), r = 6); B$grid(g$cs, 332, y + 10, W - 300, g$cols, h - 20, col, zone = z); B$E$Z[[z]] <- c(324, y, W - 284, h); y <- y + h + 22 }
  y <- y - 22; for (i in seq_len(np)) { x <- 40 + W + 14 + (i - 1) * (pw + 14); B$zone(P$name[i], x, y0, pw, 1, y - y0, B$acc(c(3, 1, 7)[(i - 1) %% 3 + 1])) }
  B$support(y + 40, 3) }
TDA_LAYOUT$spatial <- function(B, d) { A <- B$zr("area"); R <- B$zr("route"); n <- nrow(A); cols <- if (n <= 4) 2 else 3; rc <- do.call(rbind, lapply(R$name, B$of)); gapx <- 90; pw <- (1840 - 80 - gapx * (cols - 1)) / cols; pc <- max(2, floor(pw / 190)); hs <- vapply(seq_len(n), function(i) B$zone_h(A$name[i], pw, pc, A$note[i]), 0); r <- (seq_len(n) - 1) %/% cols; rh <- tapply(hs, r, max); road <- 104; y0 <- 34; H <- sum(rh) + road * length(rh) + 52
  B$add(z = 0, t = "rect", x = 40, y = y0, w = 1840, h = H, f = "#D3E3CB", s = "#9DB592", sw = 1.5, r = 16); y <- y0 + 40; ry <- numeric(0)
  for (k in seq_along(rh)) { ry <- c(ry, y + rh[k] + road / 2); y <- y + rh[k] + road }
  B$add(z = 0, t = "rect", x = 58, y = y0 + 12, w = 1804, h = ry[length(ry)] - y0 - 12, r = 40, s = "#59636D", sw = 20); for (yy in ry[-length(ry)]) B$add(z = 0, t = "rect", x = 58, y = yy - 32, w = 1804, h = 64, f = "#59636D", r = 6); B$add(z = 0, t = "rect", x = 48, y = ry[length(ry)] - 32, w = 1824, h = 64, f = "#59636D", r = 28)
  for (yy in ry) B$add(z = 1, t = "link", a = "", b = "", p = list(c(80, yy), c(1840, yy)), s = "#F3E9B8", sw = 2.5, d = 1); y <- y0 + 40
  for (i in seq_len(n)) { k <- r[i] + 1; yy <- y0 + 40 + if (k > 1) sum(rh[seq_len(k - 1)] + road) else 0; m <- sum(r == r[i]); w <- if (m < cols) (1760 - gapx * (m - 1)) / m else pw; B$zone(A$name[i], 80 + ((i - 1) %% cols) * (w + gapx), yy, w, max(2, floor(w / 190)), rh[k], B$acc(i), A$note[i]) }
  nr <- NROW(rc); if (nr) { per <- ceiling(nr / length(ry)); for (i in seq_len(nr)) { k <- (i - 1) %/% per + 1; j <- (i - 1) %% per; m <- min(per, nr - (k - 1) * per); cw <- min(250, 1700 / m - 24); x <- 80 + 1760 * (j + .5) / m - cw / 2; B$node(rc[i, ], x, ry[k] - 28, cw, 56, "#F3E9B8", fill = "#1B2A1F", ink = "#FFFFFF", bw = 2, cyl = FALSE); B$add(z = 4, t = "step", x = x + 2, y = ry[k] - 26, r = 11, n = as.character(i), f = "#C2410C", c = "#FFFFFF") } }
  B$support(y0 + H + 36, 4) }
TDA_LAYOUT$sequence <- function(B, d) { G <- B$zr("participants"); cs <- do.call(rbind, lapply(G$name, B$of)); n <- nrow(cs); x0 <- 86; cw <- (1880 - x0) / n; nw <- min(cw - 16, 190); y0 <- 34; hh <- max(vapply(seq_len(n), function(i) B$need_h(cs[i, ], nw), 0)); k <- 0; cx <- x0 + cw * (seq_len(n) - .5); names(cx) <- cs$id
  for (g in seq_along(G$name)) { m <- nrow(B$of(G$name[g])); if (!m) next; col <- B$acc(g); B$add(z = 0, t = "rect", x = x0 + k * cw + 3, y = y0, w = m * cw - 6, h = 30 + hh + 12, f = B$tint(col, .14), s = col, sw = 1.5, r = 9); B$add(z = 3, t = "text", x = x0 + k * cw + 8, y = y0 + 6, w = m * cw - 16, s = G$name[g], fs = 12.5, c = col, fw = 700, a = "center", lh = 18)
    for (i in k + seq_len(m)) B$node(cs[i, ], cx[i] - nw / 2, y0 + 30, nw, hh, col, cyl = FALSE, zone = G$name[g]); k <- k + m }
  cn <- d$connections; ms <- cn[cn$from %in% cs$id & cn$to %in% cs$id, , drop = FALSE]; y <- y0 + 30 + hh + 40; top <- y - 26; rowh <- 38
  for (i in seq_len(nrow(ms))) { a <- cx[[ms$from[i]]]; b <- cx[[ms$to[i]]]; ret <- ms$type[i] %in% c("feedback", "event"); g <- match(cs$lane[match(ms$from[i], cs$id)], G$name); col <- B$acc(g); if (i %% 2 == 0) B$add(z = 0, t = "rect", x = 40, y = y - 18, w = 1840, h = rowh, f = B$tint(B$th$line, .06), r = 0)
    B$add(z = 4, t = "step", x = 58, y = y + 1, r = 11, n = as.character(i), f = col, c = B$on_acc); lab <- td_clean(ms$label[i])
    if (a == b) B$add(z = 1, t = "link", a = ms$from[i], b = ms$to[i], p = list(c(a, y - 8), c(a + 34, y - 8), c(a + 34, y + 9), c(a + 2, y + 9)), s = col, sw = 2, he = 1, k = ms$type[i]) else B$add(z = 1, t = "link", a = ms$from[i], b = ms$to[i], p = list(c(a, y + 8), c(b, y + 8)), s = col, sw = 2, he = 1, d = if (ret) 1, k = ms$type[i])
    tw <- tda_tw(lab, 12, TRUE); mx <- if (a == b) a + 44 + tw / 2 else if (tw > abs(a - b) - 12 && b > a) a + tw / 2 + 10 else if (tw > abs(a - b) - 12) a - tw / 2 - 10 else (a + b) / 2; mx <- min(max(mx, 82 + tw / 2), 1876 - tw / 2)
    B$add(z = 3, t = "text", x = mx - tw / 2 - 2, y = y - 12, w = tw + 8, s = lab, fs = 12, c = B$th$ink, fw = 600, a = "center", lh = 16, bg = if (i %% 2 == 0) B$tint(B$th$line, .06) else B$th$bg); y <- y + rowh }
  for (i in seq_len(n)) B$add(z = 0, t = "link", a = "", b = "", p = list(c(cx[i], top), c(cx[i], y - 12)), s = tda_mix(B$th$line, B$th$bg, .45), sw = 1.5, d = 1); attr(B$E$Z, "skip") <- paste(ms$from, ms$to); B$support(y + 24, 2) }
TDA_LAYOUT$state_machine <- function(B, d) { P <- do.call(rbind, lapply(B$zr("path")$name, B$of)); X <- do.call(rbind, lapply(B$zr("exception")$name, B$of)); cn <- d$connections; n <- nrow(P); gx <- if (n > 6) 86 else 110; nw <- (1840 - gx * (n - 1)) / n; nw <- min(nw, 230); gx <- if (n > 1) (1840 - nw * n) / (n - 1) else 0; hh <- max(vapply(seq_len(n), function(i) B$need_h(P[i, ], nw), 0), 66)
  pi <- match(cn$from, P$id); pj <- match(cn$to, P$id); arcs <- which(!is.na(pi) & !is.na(pj) & abs(pi - pj) != 1 | (!is.na(pi) & !is.na(pj) & pj == pi - 1)); arcs <- arcs[order(abs(pi - pj)[arcs])]; y0 <- 34; py <- y0 + 34 * length(arcs) + 26; X0 <- 40 + (seq_len(n) - 1) * (nw + gx); g <- B$acc(1); skip <- character(0)
  B$add(z = 0, t = "rect", x = 24, y = py - 14, w = 1872, h = hh + 28, f = B$tint(g, .08), r = 14)
  for (i in seq_len(n)) { B$node(P[i, ], X0[i], py, nw, hh, g, bw = 2.4, r = 16, cyl = FALSE); B$add(z = 4, t = "step", x = X0[i] + 6, y = py + 2, r = 11, n = as.character(i), f = g, c = "#FFFFFF") }
  fan <- rep(0, n); for (k in seq_along(arcs)) { i <- arcs[k]; a <- pi[i]; b <- pj[i]; yy <- py - 14 - 32 * k; xa <- X0[a] + nw * (if (b > a) .62 else .38) + 9 * (fan[a] %% 3); xb <- X0[b] + nw * (if (b > a) .36 else .64) - 9 * (fan[b] %% 3); fan[a] <- fan[a] + 1; fan[b] <- fan[b] + 1; if (a == b) { xa <- X0[a] + nw * .75; xb <- X0[a] + nw * .4 }; col <- if (b <= a) B$acc(4) else B$acc(3); lab <- td_trunc(cn$label[i], 40)
    B$add(z = 1, t = "link", a = cn$from[i], b = cn$to[i], p = list(c(xa, py), c(xa, yy), c(xb, yy), c(xb, py)), s = col, sw = 2, he = 1, d = if (b <= a) 1, k = cn$type[i], l = lab, lp = c((xa + xb) / 2 - tda_tw(lab, 12, TRUE) / 2, yy - 17), lc = col); skip <- c(skip, paste(cn$from[i], cn$to[i])) }
  for (i in which(!is.na(pi) & !is.na(pj) & pj == pi + 1)) { a <- pi[i]; yy <- py + hh / 2; B$add(z = 1, t = "link", a = cn$from[i], b = cn$to[i], p = list(c(X0[a] + nw, yy), c(X0[a + 1], yy)), s = B$th$line, sw = 2.6, he = 1, k = cn$type[i]); L <- tda_wrap(cn$label[i], gx - 8, 11.5, TRUE, 3); for (k in seq_along(L)) B$add(z = 3, t = "text", x = X0[a] + nw, y = yy - 5 - 15 * (length(L) - k + 1), w = gx, s = L[k], fs = 11.5, c = B$th$ink, fw = 600, a = "center", lh = 15); skip <- c(skip, paste(cn$from[i], cn$to[i])) }
  y <- py + hh; nx <- NROW(X); if (nx) { xl <- which((cn$from %in% P$id & cn$to %in% X$id) | (cn$from %in% X$id & cn$to %in% P$id)); np <- length(xl); band <- 26 + 22 * np; ex <- 34; ew <- min((1840 - ex * (nx - 1)) / nx, 300); gx2 <- if (nx > 1) (1840 - ew * nx) / (nx - 1) else 0; eh <- max(vapply(seq_len(nx), function(i) B$need_h(X[i, ], ew), 0), 62); ey <- y + 14 + band; Xx <- 40 + (seq_len(nx) - 1) * (ew + gx2); if (nx == 1) Xx <- 960 - ew / 2; red <- B$acc(2)
    B$add(z = 0, t = "rect", x = 24, y = ey - 14, w = 1872, h = eh + 28, f = B$tint(red, .07), r = 14); for (i in seq_len(nx)) B$node(X[i, ], Xx[i], ey, ew, eh, red, bw = 2.2, r = 16, cyl = FALSE)
    port <- function(id, k, tot, up) if (id %in% P$id) X0[match(id, P$id)] + nw * k / (tot + 1) else Xx[match(id, X$id)] + ew * k / (tot + 1); use <- table(c(cn$from[xl], cn$to[xl])); cnt <- setNames(rep(0, length(use)), names(use)); xl <- xl[order(vapply(xl, function(i) abs(match(c(cn$from[i], cn$to[i])[c(cn$from[i], cn$to[i]) %in% P$id], P$id) / n - match(c(cn$from[i], cn$to[i])[c(cn$from[i], cn$to[i]) %in% X$id], X$id) / nx), 0))]
    for (k in seq_along(xl)) { i <- xl[k]; f <- cn$from[i]; t <- cn$to[i]; cnt[f] <- cnt[f] + 1; cnt[t] <- cnt[t] + 1; x1 <- port(f, cnt[f], use[[f]]); x2 <- port(t, cnt[t], use[[t]]); down <- f %in% P$id; ya <- if (down) py + hh else ey; yb <- if (down) ey else py + hh; yy <- y + 14 + 10 + 22 * k - 6; col <- if (down) red else B$acc(3); lab <- td_trunc(cn$label[i], 36)
      B$add(z = 1, t = "link", a = f, b = t, p = list(c(x1, ya), c(x1, yy), c(x2, yy), c(x2, yb)), s = col, sw = 2, he = 1, d = if (!down) 1, k = cn$type[i]); tw <- tda_tw(lab, 11.5, TRUE); mx <- if (abs(x1 - x2) > tw + 20) (x1 + x2) / 2 else max(x1, x2) + tw / 2 + 12; if (mx + tw / 2 > 1890) mx <- min(x1, x2) - tw / 2 - 12
      B$add(z = 3, t = "text", x = mx - tw / 2 - 4, y = yy - 8, w = tw + 8, s = lab, fs = 11.5, c = col, fw = 600, a = "center", lh = 16, bg = B$th$bg); skip <- c(skip, paste(f, t)) }
    y <- ey + eh }
  attr(B$E$Z, "skip") <- skip; B$support(y + 50, 3) }
TDA_LAYOUT$decision_tree <- function(B, d) { cs <- do.call(rbind, lapply(B$zr("tree")$name, B$of)); cn <- d$connections[d$connections$from %in% cs$id & d$connections$to %in% cs$id & d$connections$from != d$connections$to, , drop = FALSE]; par <- setNames(rep(NA_character_, nrow(cs)), cs$id); lab <- setNames(rep("", nrow(cs)), cs$id)
  anc <- function(i) { o <- i; while (!is.na(par[[o[1]]])) o <- c(par[[o[1]]], o); o }; skip <- character(0)
  for (i in seq_len(nrow(cn))) if (is.na(par[[cn$to[i]]]) && !(cn$to[i] %in% anc(cn$from[i]))) { par[[cn$to[i]]] <- cn$from[i]; lab[[cn$to[i]]] <- cn$label[i]; skip <- c(skip, paste(cn$from[i], cn$to[i])) }
  kids <- function(i) names(par)[!is.na(par) & par == i]; roots <- names(par)[is.na(par)]; depth <- vapply(names(par), function(i) length(anc(i)), 0L); D <- max(depth); gx <- if (D <= 4) 150 else 120; nw <- min((1840 - gx * (D - 1)) / D, 300); gx <- if (D > 1) (1840 - nw * D) / (D - 1) else 0; y <- 34; Y <- list()
  hof <- function(i) max(52, B$need_h(cs[match(i, cs$id), ], nw)); place <- function(i) { k <- kids(i); if (!length(k)) { h <- hof(i); Y[[i]] <<- y + h / 2; y <<- y + h + 16 } else { y00 <- y; for (j in k) place(j); m <- mean(c(Y[[k[1]]], Y[[k[length(k)]]])); h <- hof(i); if (m - h / 2 < y00) m <- y00 + h / 2; Y[[i]] <<- m; y <<- max(y, m + h / 2 + 16) } }
  for (r in roots) place(r)
  for (i in names(par)) { cp <- cs[match(i, cs$id), ]; h <- hof(i); x <- 40 + (depth[[i]] - 1) * (nw + gx); q <- cp$kind == "gateway" || length(kids(i)) > 0; root <- is.na(par[[i]]); g <- B$acc(1)
    B$node(cp, x, Y[[i]] - h / 2, nw, h, if (q) g else B$acc(2), fill = if (root) g else if (q) B$tint(g, .1), ink = if (root) "#FFFFFF", bw = if (q) 2.2 else 1.5, r = if (q) h / 2 else 7, cyl = FALSE)
    if (!root) { p <- par[[i]]; x1 <- 40 + (depth[[p]] - 1) * (nw + gx) + nw; m <- x1 + 22; B$add(z = 1, t = "link", a = p, b = i, p = list(c(x1, Y[[p]]), c(m, Y[[p]]), c(m, Y[[i]]), c(x, Y[[i]])), s = B$th$line, sw = 2, he = 1, k = "data"); L <- tda_wrap(lab[[i]], gx - 34, 11.5, TRUE, 2); for (k in seq_along(L)) B$add(z = 3, t = "text", x = m + 6, y = Y[[i]] - 3 - 14 * (length(L) - k + 1), w = gx - 26, s = L[k], fs = 11.5, c = B$th$ink, fw = 600, a = "left", lh = 14) } }
  attr(B$E$Z, "skip") <- skip; B$support(y + 24, 3) }
TDA_LAYOUT$timeline <- function(B, d) { P <- B$zr("phase"); Tk <- B$zr("track"); n <- nrow(P); cnt <- vapply(P$name, function(z) nrow(B$of(z)), 0); lw <- if (nrow(Tk)) 150 else 0; W <- 1840; sl <- W / (sum(cnt) + 1); ws <- cnt * sl; ws[1] <- ws[1] + sl / 2; ws[n] <- ws[n] + sl / 2; x <- 40; y0 <- 34; up <- 0; dn <- 0; pos <- list(); k <- 0
  for (i in seq_len(n)) { cs <- B$of(P$name[i]); for (j in seq_len(nrow(cs))) { k <- k + 1; pos[[k]] <- list(cp = cs[j, ], x = x + (if (i == 1) sl / 2 else 0) + sl * (j - .5), z = i, up = k %% 2 == 1) }; x <- x + ws[i] }
  nw <- min(236, 2 * sl - 12); hs <- vapply(pos, function(p) B$need_h(p$cp, nw), 0); ups <- vapply(pos, function(p) p$up, TRUE); up <- max(hs[ups]); dn <- if (any(!ups)) max(hs[!ups]) else 0; noted <- any(nzchar(P$note)); ax <- y0 + 36 + (if (noted) 20 else 0) + 14 + up + 30; x <- 40
  for (i in seq_len(n)) { col <- B$acc(i); B$add(z = 0, t = "rect", x = x + 1, y = y0, w = ws[i] - 2, h = ax + 30 + dn + 14 - y0, f = B$tint(col, .07), r = 0); B$add(z = 0, t = "poly", x = x, y = y0, w = ws[i], h = 32, p = list(c(0, 0), c(96, 0), c(100, 50), c(96, 100), c(0, 100)), f = col, s = P$name[i], c = "#FFFFFF", fs = 14)
    if (noted) B$add(z = 3, t = "text", x = x + 8, y = y0 + 35, w = ws[i] - 16, s = td_trunc(P$note[i], floor(ws[i] / 6.4)), fs = 12, c = col, fw = 600, a = "center", lh = 18); B$add(z = 0, t = "rect", x = x, y = ax - 4, w = ws[i], h = 8, f = col, r = 0); B$E$Z[[P$name[i]]] <- c(x, y0, ws[i], ax + 44 + dn - y0); x <- x + ws[i] }
  for (i in seq_along(pos)) { p <- pos[[i]]; col <- B$acc(p$z); X <- min(max(p$x - nw / 2, 42), 1878 - nw); h <- hs[i]; yy <- if (p$up) ax - 30 - h else ax + 30; B$node(p$cp, X, yy, nw, h, col, cyl = FALSE, zone = P$name[p$z]); B$add(z = 1, t = "link", a = "", b = "", p = list(c(p$x, ax), c(p$x, if (p$up) ax - 30 else ax + 30)), s = col, sw = 2); B$add(z = 4, t = "step", x = p$x, y = ax, r = 12, n = as.character(i), f = col, c = "#FFFFFF") }
  y <- ax + 30 + dn + 50; for (i in seq_len(nrow(Tk))) { cs <- B$of(Tk$name[i]); m <- nrow(cs); h <- B$grid_h(cs, W - lw - 12, min(m, 7), 26, 14) + 18; col <- B$acc(n + i); B$add(z = 0, t = "rect", x = 40, y = y, w = W, h = h, f = B$tint(col, .07), s = col, sw = 1.3, r = 8); B$add(z = 0, t = "rect", x = 40, y = y, w = lw - 10, h = h, f = col, r = 8); L <- tda_wrap(Tk$name[i], lw - 28, 13, TRUE, 3)
    for (k in seq_along(L)) B$add(z = 3, t = "text", x = 49, y = y + h / 2 - length(L) * 9 + (k - 1) * 18, w = lw - 24, s = L[k], fs = 13, c = "#FFFFFF", fw = 700, a = "left", lh = 18); B$grid(cs, 40 + lw, y + 9, W - lw - 10, 7, h - 18, col, 26, 14, zone = Tk$name[i]); B$E$Z[[Tk$name[i]]] <- c(40, y, W, h); y <- y + h + 28 }
  cn <- d$connections; ph <- B$comps$id[B$comps$lane %in% P$name]; for (z in P$name) B$E$Z[[z]] <- NULL; attr(B$E$Z, "nolines") <- ph; B$support(y + 10, 2) }
TDA_LAYOUT$two_party <- function(B, d) { L <- B$zr("left"); R <- B$zr("right"); M <- B$zr("middle"); cs <- do.call(rbind, lapply(M$name, B$of)); n <- nrow(cs); pw <- 520; mw <- 1840 - 2 * pw - 2 * 90; mx <- 40 + pw + 90; hs <- vapply(seq_len(n), function(i) max(52, B$need_h(cs[i, ], mw - 60)), 0); need <- 50 + sum(hs) + 24 * (n - 1) + 20; y0 <- 34; H <- max(need, B$stack_h(L, pw, 3), B$stack_h(R, pw, 3)); g <- (H - 70 - sum(hs)) / max(1, n - 1)
  if (g > 60) { hs <- hs + min(26, (g - 60)); g <- (H - 70 - sum(hs)) / max(1, n - 1) }
  if (nrow(L)) { hl <- B$stack_panels(L, 40, y0, pw, H, 3, 1) }; if (nrow(R)) B$stack_panels(R, 1880 - pw, y0, pw, H, 3, 2); col <- B$acc(3); B$add(z = 0, t = "rect", x = mx, y = y0, w = mw, h = H, f = B$tint(col, .06), s = col, sw = 2, r = 12); B$add(z = 0, t = "head", x = mx, y = y0, w = mw, h = 32, f = col, c = "#FFFFFF", s = M$name[1], fs = 15, r = 9, a = "center"); y <- y0 + 50
  for (i in seq_len(n)) { B$node(cs[i, ], mx + 36, y, mw - 60, hs[i], col, bw = 1.8, cyl = FALSE, zone = M$name[1]); B$add(z = 4, t = "step", x = mx + 20, y = y + hs[i] / 2, r = 12, n = as.character(i), f = col, c = "#FFFFFF"); if (i < n) B$add(z = 1, t = "link", a = cs$id[i], b = cs$id[i + 1], p = list(c(mx + mw / 2, y + hs[i]), c(mx + mw / 2, y + hs[i] + g)), s = col, sw = 2.4, he = 1); y <- y + hs[i] + g }
  B$E$Z[[M$name[1]]] <- c(mx, y0, mw, H); cn <- d$connections; Zp <- B$E$Z; skip <- paste(cs$id[-n], cs$id[-1]); seen <- list()
  for (i in seq_len(nrow(cn))) { a <- cn$from[i]; b <- cn$to[i]; if ((a %in% cs$id) == (b %in% cs$id)) next; mid <- if (a %in% cs$id) a else b; oth <- if (mid == a) b else a; zo <- B$E$zone_of[oth]; if (is.na(zo) || !(zo %in% c(L$name, R$name))) next; left <- zo %in% L$name; q <- B$E$R[[mid]]; k <- paste(mid, left); if (!is.null(seen[[k]])) next; seen[[k]] <- 1; yy <- q[2] + q[4] / 2; xs <- if (left) c(40 + pw, mx + 7) else c(1880 - pw, mx + mw - 24); inn <- mid == b; if (!inn) xs <- rev(xs); if (!left) yy <- yy
    c1 <- if (left) B$acc(1) else B$acc(2); B$add(z = 1, t = "link", a = a, b = b, p = list(c(xs[1], yy), c(xs[2], yy)), s = c1, sw = 2.4, he = 1, d = if (cn$type[i] == "feedback") 1, k = cn$type[i]); T <- tda_wrap(cn$label[i], 82, 11, TRUE, 2); for (j in seq_along(T)) B$add(z = 3, t = "text", x = if (left) 40 + pw + 2 else mx + mw + 2, y = yy - 4 - 13 * (length(T) - j + 1), w = 86, s = T[j], fs = 11, c = c1, fw = 600, a = "center", lh = 13); skip <- c(skip, paste(a, b)) }
  B$E$Z[[M$name[1]]] <- NULL; attr(B$E$Z, "skip") <- skip; B$support(y0 + H + 40, 4) }
TDA_LAYOUT$funnel <- function(B, d) { S <- B$zr("stage"); R <- B$zr("side"); n <- nrow(S); sw <- if (nrow(R)) 400 else 0; W <- 1840 - if (sw) sw + 40 else 0; y0 <- 34; y <- y0; lw <- 200; Wf <- W - lw - 20; cx <- 40 + lw + 20 + Wf / 2; wtop <- Wf; wbot <- max(Wf * .5, 620); wd <- wtop - (wtop - wbot) * (0:n) / n
  geo <- lapply(seq_len(n), function(i) { cs <- B$of(S$name[i]); iw <- wd[i + 1] - 50; cols <- min(nrow(cs), max(1, floor(iw / 165))); list(cs = cs, iw = iw, cols = cols, h = 42 + B$grid_h(cs, iw, cols, 10, 10) + 14) }); tot <- sum(vapply(geo, function(g) g$h, 0)) + 10 * (n - 1); sh <- if (sw) B$stack_h(R, sw, 2) else 0; ex <- max(0, sh - tot) / n
  for (i in seq_len(n)) { g <- geo[[i]]; h <- g$h + ex; col <- B$acc(i); a <- wd[i]; b <- wd[i + 1]; q <- (a - b) / 2 / a * 100; B$add(z = 0, t = "poly", x = cx - a / 2, y = y, w = a, h = h, p = list(c(0, 0), c(100, 0), c(100 - q, 100), c(q, 100)), f = col, s = "", c = "#FFFFFF"); B$add(z = 3, t = "text", x = cx - b / 2, y = y + 10, w = b, s = paste(i, S$name[i]), fs = 15, c = "#FFFFFF", fw = 700, a = "center", lh = 22)
    B$grid(g$cs, cx - g$iw / 2, y + 40, g$iw, g$cols, h - 54, col, 10, 10, zone = S$name[i]); B$E$Z[[S$name[i]]] <- c(cx - b / 2, y, b, h); B$add(z = 0, t = "rect", x = 40, y = y, w = lw, h = h, f = B$tint(col, .12), s = col, sw = 1.3, r = 8); B$add(z = 3, t = "text", x = 52, y = y + 9, w = lw - 24, s = "To pass", fs = 11, c = col, fw = 700, a = "left", lh = 16); nl <- tda_wrap(S$note[i], lw - 24, 12.5, max = floor((h - 34) / 17))
    for (k in seq_along(nl)) B$add(z = 3, t = "text", x = 52, y = y + 26 + (k - 1) * 17, w = lw - 20, s = nl[k], fs = 12.5, c = B$th$ink, fw = 500, a = "left", lh = 17); y <- y + h + 10 }
  H <- y - 10 - y0; if (sw) B$stack_panels(R, 1880 - sw, y0, sw, H, 2, 2); B$support(y + 34, 3) }
TDA_LAYOUT$matrix <- function(B, d) { O <- B$zr("option"); n <- nrow(O); cs <- B$comps[B$comps$lane %in% O$name, ]; crit <- unique(cs$label); lw <- 230; cw <- (1840 - lw - 10 * n) / n; y0 <- 34; ok <- c(good = if (B$dark) "#4FE0AE" else "#0B7A55", mixed = "#B07A00", weak = "#B42318"); hh <- 40 + if (any(nzchar(O$note))) 34 else 0
  for (i in seq_len(n)) { x <- 40 + lw + 10 + (i - 1) * (cw + 10); col <- B$acc(i); B$add(z = 0, t = "rect", x = x, y = y0, w = cw, h = hh, f = col, r = 8); B$add(z = 3, t = "text", x = x + 8, y = y0 + 9, w = cw - 16, s = O$name[i], fs = 15, c = "#FFFFFF", fw = 700, a = "center", lh = 22); nl <- tda_wrap(O$note[i], cw - 20, 11.5, max = 2); for (k in seq_along(nl)) B$add(z = 3, t = "text", x = x + 8, y = y0 + 34 + (k - 1) * 16, w = cw - 16, s = nl[k], fs = 11.5, c = "#FFFFFF", fw = 400, a = "center", lh = 16) }
  y <- y0 + hh + 8; for (r in seq_along(crit)) { row <- cs[cs$label == crit[r], ]; hs <- vapply(seq_len(nrow(row)), function(i) length(tda_wrap(row$description[i], cw - 44, 12.5, TRUE)) * 17 + 18, 0); h <- max(46, hs, length(tda_wrap(crit[r], lw - 24, 13.5, TRUE)) * 18 + 16); if (r %% 2) B$add(z = 0, t = "rect", x = 32, y = y - 3, w = 1856, h = h + 6, f = tda_mix(B$th$line, B$th$bg, .08), r = 6)
    L <- tda_wrap(crit[r], lw - 24, 13.5, TRUE); for (k in seq_along(L)) B$add(z = 3, t = "text", x = 50, y = y + h / 2 - length(L) * 9 + (k - 1) * 18, w = lw - 16, s = L[k], fs = 13.5, c = B$th$ink, fw = 700, a = "left", lh = 18)
    for (i in seq_len(nrow(row))) { j <- match(row$lane[i], O$name); x <- 40 + lw + 10 + (j - 1) * (cw + 10); rt <- tolower(trimws(row$attributes[i])); col <- if (rt %in% names(ok)) ok[[rt]] else B$th$line; cp <- row[i, ]; cp$tip <- paste0(O$name[j], ", ", crit[r], ": ", cp$description, if (rt %in% names(ok)) paste0(" (", rt, ")")); cp$label <- cp$description; cp$description <- ""; cp$kind <- c(good = "g", mixed = "m", weak = "w")[rt]
      B$add(z = 2, t = "node", id = cp$id, x = x, y = y, w = cw, h = h, l = cp$label, i = switch(rt, good = "check", mixed = "scale", weak = "x", "doc"), f = tda_mix(col, "#FFFFFF", .07), s = col, sw = 1.3, r = 6, c = B$th$ink, c2 = B$th$muted, ic = col, fs = 12.5, f2 = 11, a = "left", tip = cp$tip); B$E$R[[cp$id]] <- c(x, y, cw, h); B$E$zone_of[cp$id] <- O$name[j] }
    y <- y + h + 8 }
  B$add(z = 3, t = "text", x = 40, y = y + 2, w = 1840, s = "Tick = good, scales = mixed, cross = weak. The marks are a judgement for this use case, not a measurement.", fs = 12, c = B$th$muted, fw = 400, a = "right", lh = 16); B$support(y + 44, 3) }
TDA_LAYOUT$algorithm <- function(B, d) { F <- do.call(rbind, lapply(B$zr("flow")$name, B$of)); S <- B$zr("state"); n <- nrow(F); y0 <- 34; fw <- if (nrow(S)) 560 else 1000; nx <- 40 + 90; nw <- fw - 90 - 60; g1 <- B$acc(1); hs <- vapply(seq_len(n), function(i) max(48, B$need_h(F[i, ], nw)), 0); gy <- 26
  tr <- d$traces; W <- 1840 - fw - 40; sx <- 40 + fw + 40; cols <- if (nrow(S) >= 2) 2 else 1; pw <- (W - 26 * (cols - 1)) / cols; ph <- if (nrow(S)) tapply(vapply(seq_len(nrow(S)), function(i) B$zone_h(S$name[i], pw, 2, S$note[i]), 0), (seq_len(nrow(S)) - 1) %/% cols, max) else 0; th <- if (NROW(tr) && nrow(S)) 40 + 26 * min(10, nrow(tr)) + 26 else 0; rt <- sum(ph) + 26 * (length(ph) - 1) + th
  need <- 50 + sum(hs) + gy * (n - 1) + 20; H <- max(need, rt); gy <- gy + min((H - need) / max(1, n - 1), 34); used <- 70 + sum(hs) + gy * (n - 1); hs <- hs + max(0, H - used) / n; ex <- (H - rt) / max(1, length(ph))
  B$add(z = 0, t = "rect", x = 40, y = y0, w = fw, h = H, f = B$th$panel, s = g1, sw = 2, r = 10); B$add(z = 0, t = "head", x = 40, y = y0, w = fw, h = 32, f = g1, c = B$on_acc, s = B$zr("flow")$name[1], fs = 15, r = 9, a = "center"); y <- y0 + 50; Yc <- numeric(n)
  for (i in seq_len(n)) { dec <- F$kind[i] == "gateway"; B$node(F[i, ], nx, y, nw, hs[i], if (dec) B$acc(3) else g1, bw = if (dec) 2.4 else 1.5, r = if (dec) hs[i] / 2 else 7, fill = if (dec) B$tint(B$acc(3), .18), cyl = FALSE); B$add(z = 4, t = "step", x = nx - 2, y = y + 2, r = 11, n = as.character(i), f = if (dec) B$acc(3) else g1, c = B$on_acc); Yc[i] <- y + hs[i] / 2; y <- y + hs[i] + gy }
  cn <- d$connections; a <- match(cn$from, F$id); b <- match(cn$to, F$id); skip <- character(0); lt <- 0; rtk <- 0
  for (i in which(!is.na(a) & !is.na(b) & a != b)) { if (b[i] == a[i] + 1) { yy <- c(Yc[a[i]] + hs[a[i]] / 2, Yc[b[i]] - hs[b[i]] / 2); L <- td_trunc(cn$label[i], 48); B$add(z = 1, t = "link", a = cn$from[i], b = cn$to[i], p = list(c(nx + nw / 2, yy[1]), c(nx + nw / 2, yy[2])), s = B$th$line, sw = 2.2, he = 1, k = cn$type[i], l = L, lp = c(nx + nw / 2 + 8, mean(yy) - 8), lc = B$th$muted) }
    else if (b[i] < a[i] && lt < 4) { lt <- lt + 1; X <- nx - 14 - 16 * lt; B$add(z = 1, t = "link", a = cn$from[i], b = cn$to[i], p = list(c(nx, Yc[a[i]] + 5 * lt - 8), c(X, Yc[a[i]] + 5 * lt - 8), c(X, Yc[b[i]] + 5 * lt - 8), c(nx, Yc[b[i]] + 5 * lt - 8)), s = B$acc(4), sw = 2, d = 1, he = 1, k = "feedback") }
    else if (b[i] > a[i] && rtk < 3) { rtk <- rtk + 1; X <- nx + nw + 14 * rtk; B$add(z = 1, t = "link", a = cn$from[i], b = cn$to[i], p = list(c(nx + nw, Yc[a[i]] + 5 * rtk - 8), c(X, Yc[a[i]] + 5 * rtk - 8), c(X, Yc[b[i]] + 5 * rtk - 8), c(nx + nw, Yc[b[i]] + 5 * rtk - 8)), s = B$acc(2), sw = 2, he = 1, k = cn$type[i]) } else next
    skip <- c(skip, paste(cn$from[i], cn$to[i])) }
  y <- y0; for (r in seq_along(ph)) { if (!nrow(S)) break; for (i in which((seq_len(nrow(S)) - 1) %/% cols == r - 1)) { m <- sum((seq_len(nrow(S)) - 1) %/% cols == r - 1); w <- if (m == 1) W else pw; B$zone(S$name[i], sx + ((i - 1) %% cols) * (pw + 26), y, w, if (m == 1 && cols == 2) 4 else 2, ph[r] + ex, B$acc(i + 1), S$note[i]) }; y <- y + ph[r] + ex + 26 }
  if (th) { col <- B$acc(6); B$add(z = 0, t = "rect", x = sx, y = y, w = W, h = th - 26, f = B$th$panel, s = col, sw = 1.5, r = 9); B$add(z = 3, t = "text", x = sx + 12, y = y + 7, w = W - 24, s = paste0("Worked example", if (nzchar(d$meta$example_data %||% "")) paste0(": ", td_trunc(d$meta$example_data, 110))), fs = 13, c = col, fw = 700, a = "left", lh = 18)
    for (k in seq_len(min(10, nrow(tr)))) { yy <- y + 30 + (k - 1) * 26; B$add(z = 3, t = "text", x = sx + 12, y = yy, w = 30, s = as.character(k), fs = 12, c = col, fw = 700, a = "left", lh = 20); B$add(z = 3, t = "text", x = sx + 40, y = yy, w = 380, s = td_trunc(td_na(tr$state[k]), 52), fs = 12, c = B$th$ink, fw = 400, a = "left", lh = 20, m = 1); B$add(z = 3, t = "text", x = sx + 440, y = yy, w = W - 450, s = td_trunc(td_na(tr$note[k]), 110), fs = 12, c = B$th$muted, fw = 400, a = "left", lh = 20) } }
  B$E$Z[[B$zr("flow")$name[1]]] <- c(40, y0, fw, H); B$E$zone_of[F$id] <- B$zr("flow")$name[1]; attr(B$E$Z, "skip") <- skip; B$support(y0 + H + 40, 4) }

# every box has a zone, every zone a role this form knows, and the main role exists
td_arch_zones <- function(type, zones, comps) {
  T <- TD_ARCH_TYPES[[type]]; roles <- names(T$roles); lanes <- unique(comps$lane)
  if (is.null(zones) || !NROW(zones)) zones <- data.frame(name = character(0), role = character(0), note = character(0), stringsAsFactors = FALSE)
  for (c in c("name", "role", "note")) { if (is.null(zones[[c]])) zones[[c]] <- rep("", nrow(zones)); zones[[c]] <- vapply(zones[[c]], td_na, "", USE.NAMES = FALSE) }
  zones <- zones[!duplicated(zones$name), c("name", "role", "note"), drop = FALSE]
  i <- match(tolower(zones$name), tolower(lanes)); zones$name[!is.na(i)] <- lanes[i[!is.na(i)]]; zones <- zones[zones$name %in% lanes, , drop = FALSE]; zones$role <- tolower(zones$role)
  miss <- setdiff(lanes, zones$name); had <- nrow(zones) > 0; if (length(miss)) zones <- rbind(zones, data.frame(name = miss, role = if (had) "support" else "", note = "", stringsAsFactors = FALSE))
  multi <- T$main %in% c("lane", "stage", "layer", "phase", "area", "option", "participants")
  bad <- !(zones$role %in% roles); if (any(bad)) { r <- rep(if ("support" %in% roles) "support" else T$main, sum(bad)); if (!had || !(T$main %in% zones$role)) { if (multi) r[] <- T$main else { cnt <- vapply(zones$name[bad], function(z) sum(comps$lane == z), 0); r[which.max(cnt)] <- T$main } }
    if (!had && type == "hub_spoke") { r[] <- "spoke"; r[ceiling(length(r) / 2)] <- "core" }; if (!had && type == "cycle") { o <- which(r == "support"); r[o] <- rep(c("left", "right", "left", "right", "support"), length.out = length(o)) }
    zones$role[bad] <- r }
  if (!(T$main %in% zones$role)) zones$role[which.max(vapply(zones$name, function(z) sum(comps$lane == z), 0))] <- T$main
  if (type == "cycle") { co <- which(zones$role == "core"); if (length(co)) { cnt <- vapply(zones$name[co], function(z) sum(comps$lane == z), 0); keep <- co[cnt <= 6][1]; zones$role[setdiff(co, keep)] <- "support" } }   # the middle of the ring holds one zone of up to 6 boxes
  rownames(zones) <- NULL; zones
}

# the drawing: ready-made reference (ops) or worked out from the data. Same return value as td_layout_layered().
td_layout_arch <- function(d, wid) {
  th <- TDA_THEMES[[d$arch$type]]; pre <- d$arch$ops
  if (is.null(pre) && nzchar(d$arch$drawing %||% "")) pre <- tryCatch(td_arch_reference(d$arch$drawing)$arch$ops, error = function(e) NULL)
  drawn <- vapply(Filter(function(o) o$t %in% c("node", "dia"), pre %||% list()), function(o) o$id, "")
  if (length(pre) && setequal(drawn, d$components$id)) {   # the reference drawing still fits: names edited in the text box are shown
    k <- match(drawn, d$components$id); j <- 0L
    ops <- lapply(pre, function(o) { if (o$t %in% c("node", "dia")) { i <- match(o$id, d$components$id); o$l <- d$components$label[i]; if (!is.null(o$u) || (o$t == "node" && nzchar(d$components$description[i]) && !is.null(o$i))) o$u <- d$components$description[i] }; o })
    box <- unlist(d$arch$box %||% c(0, 84, 1920, 1038)); have <- vapply(Filter(function(o) o$t == "link", ops), function(o) paste(o$a, o$b), "")
    R <- list(); for (o in ops) if (o$t %in% c("node", "dia")) R[[o$id]] <- c(o$x, o$y, o$w, o$h); cn <- d$connections
    for (i in which(!(paste(cn$from, cn$to) %in% have))) { a <- R[[cn$from[i]]]; b <- R[[cn$to[i]]]; if (is.null(a) || is.null(b)) next; p <- a[1:2] + a[3:4] / 2; q <- b[1:2] + b[3:4] / 2; v <- q - p; nn <- c(-v[2], v[1]) * .12; ops[[length(ops) + 1]] <- list(z = 5, t = "curve", a = cn$from[i], b = cn$to[i], p = list(p, p + v / 3 + nn, p + v * 2 / 3 + nn, q), s = th$acc[2], sw = 2.5, he = 1, k = cn$type[i], ghost = TRUE) }
    sy <- tda_story(d, ops); ops <- sy$ops
    bg <- d$arch$bg %||% th$bg; W <- box[3]; H <- box[4]; lg <- tda_arrow_legend(ops, H, th$ink, th$muted, bg); H <- H + lg$h   # 1.4.68: the arrow kinds under the drawing
    return(list(W = W, H = H, caps = sy$caps, svg = paste0(sprintf('<rect width="%s" height="%s" fill="%s"/><g transform="translate(0,%s)">', W, H, bg, -box[2]), tda_svg(ops, wid, bg), "</g>", lg$svg)))
  }
  d$arch$zones <- td_arch_zones(d$arch$type, d$arch$zones, d$components); B <- tda_board(d); y <- TDA_LAYOUT[[d$arch$type]](B, d); sk <- attr(B$E$Z, "skip") %||% character(0)
  d0 <- d; if (d$arch$type == "sequence") d$connections <- d$connections[!(paste(d$connections$from, d$connections$to) %in% sk), , drop = FALSE]
  if (d$arch$type == "hub_spoke") { sp <- attr(B$E$Z, "spokes"); for (z in sp) B$E$Z[[z]] <- NULL; tda_links(B, d) } else tda_links(B, d, sk, zone_arrows = !(d$arch$type %in% c("decision_tree", "sequence", "matrix", "funnel")))
  ys <- unlist(lapply(B$E$ops, function(o) if (!is.null(o$h) && !is.null(o$y)) o$y + o$h)); H <- ceiling(max(ys, 200) + 34)
  sy <- tda_story(d0, B$E$ops)
  lg <- tda_arrow_legend(B$E$ops, H - 10, B$th$ink, B$th$muted, B$th$bg); H <- H + lg$h   # 1.4.68: the arrow kinds under the drawing
  list(W = 1920, H = H, caps = sy$caps, svg = paste0(sprintf('<rect width="1920" height="%s" fill="%s"/>', H, B$th$bg), tda_svg(sy$ops, wid, B$th$bg), lg$svg), ops = B$E$ops, R = B$E$R)
}
# ------------------------------------------------------------------ 1.4.62: the story that Play tells
# Every box, zone frame, label and arrow gets data-anim-step (www/js/hub_anim.js "steps": parts appear in that order,
# each with a caption, and dots run along that step's arrows; at the end every arrow flows together). The order follows
# the form: a pipeline left to right, a layer stack from the sources up, a cycle round its ring, a sequence message by
# message, a decision tree level by level, a timeline phase by phase. Works the same in the app and in the saved HTML.
TDA_STORY_ORDER <- list(swimlane = c("lane", "side", "support"), pipeline = c("control", "stage", "support"), cycle = c("left", "core", "loop", "right", "support"),
  hub_spoke = c("core", "spoke", "support"), layer_stack = c("layer", "pillar", "support"), spatial = c("area", "route", "support"), sequence = c("participants", "support"),
  state_machine = c("path", "exception", "support"), decision_tree = c("tree", "support"), timeline = c("phase", "track", "support"), two_party = c("left", "right", "middle", "support"),
  funnel = c("stage", "side", "support"), matrix = c("option", "support"), algorithm = c("flow", "state", "support"))
TDA_ONE_BY_ONE <- c(cycle = "loop", state_machine = "path", algorithm = "flow", two_party = "middle")   # these zones play box by box
tda_story <- function(d, ops) {
  type <- d$arch$type; cp <- d$components; cn <- d$connections; if (!nrow(cp)) return(list(ops = ops, caps = character(0)))
  z <- d$arch$zones; if (is.null(z) || !NROW(z)) { ln <- unique(cp$lane); z <- data.frame(name = ln, role = "", note = "", stringsAsFactors = FALSE) }
  ord <- TDA_STORY_ORDER[[type]] %||% character(0); rk <- match(z$role, ord); rk[is.na(rk)] <- length(ord) + 1
  if (type == "layer_stack") { L <- which(z$role == "layer"); if (length(L)) z <- rbind(z[rev(L), , drop = FALSE], z[-L, , drop = FALSE]); rk <- match(z$role, ord); rk[is.na(rk)] <- length(ord) + 1 }
  z <- z[order(rk, seq_len(nrow(z))), , drop = FALSE]
  st <- setNames(rep(NA_integer_, nrow(cp)), cp$id); caps <- character(0); k <- 0L
  lab <- function(i) paste0(cp$label[i], if (nzchar(cp$description[i] %||% "") && cp$description[i] != "N/A") paste0(": ", cp$description[i]) else "")
  one <- TDA_ONE_BY_ONE[type]; seq_msgs <- NULL
  for (i in seq_len(nrow(z))) { ids <- which(cp$lane == z$name[i]); if (!length(ids)) next
    if (!is.na(one) && identical(z$role[i], unname(one))) { for (j in ids) { k <- k + 1L; st[j] <- k; caps <- c(caps, lab(j)) } ; next }
    if (type == "decision_tree" && identical(z$role[i], "tree")) {   # level by level from the root
      e <- cn[cn$from %in% cp$id[ids] & cn$to %in% cp$id[ids], , drop = FALSE]; root <- setdiff(cp$id[ids], e$to); lv <- setNames(rep(NA_integer_, length(ids)), cp$id[ids]); lv[root] <- 1L
      for (it in seq_len(length(ids))) for (r in seq_len(nrow(e))) if (!is.na(lv[e$from[r]]) && is.na(lv[e$to[r]])) lv[e$to[r]] <- lv[e$from[r]] + 1L
      lv[is.na(lv)] <- max(lv, 1L, na.rm = TRUE); for (v in sort(unique(lv))) { k <- k + 1L; m <- names(lv)[lv == v]; st[m] <- k
        caps <- c(caps, if (v == 1) paste("Start:", paste(cp$label[match(m, cp$id)], collapse = ", ")) else paste("Then:", td_trunc(paste(cp$label[match(m, cp$id)], collapse = ", "), 150))) }; next }
    if (type == "sequence" && identical(z$role[i], "participants")) { st[ids] <- 1L; if (k == 0L) { k <- 1L; caps <- "The participants, left to right" }; next }
    k <- k + 1L; st[ids] <- k; nt <- z$note[i]; caps <- c(caps, paste0(z$name[i], if (nzchar(nt %||% "") && nt != "N/A") paste0(" (", nt, ")") else "", ": ", td_trunc(paste(cp$label[ids], collapse = ", "), 140))) }
  st[is.na(st)] <- max(k, 1L); zst <- vapply(z$name, function(n) { v <- st[cp$id[cp$lane == n]]; if (length(v)) min(v) else NA_integer_ }, 0L)
  if (type == "sequence") { ms <- which(cn$from %in% cp$id & cn$to %in% cp$id); mk <- k; seq_msgs <- setNames(integer(0), character(0))
    for (r in ms) { k <- k + 1L; seq_msgs[paste(cn$from[r], cn$to[r], r)] <- k; caps <- c(caps, sprintf("%d. %s to %s: %s", r, cp$label[match(cn$from[r], cp$id)], cp$label[match(cn$to[r], cp$id)], cn$label[r])) } }
  # boxes -> their step; arrows -> when both ends are shown; frames and their labels -> with the boxes they hold
  R <- list(); for (o in ops) if (o$t %in% c("node", "dia")) R[[o$id]] <- c(o$x, o$y, o$w, o$h)
  stp <- function(id) { if (!is.null(st[id]) && !is.na(st[id])) return(st[[id]]); if (id %in% names(zst) && !is.na(zst[[id]])) return(zst[[id]]); NA_integer_ }
  used <- 0L; msg_i <- 0L
  frames <- list()
  for (i in seq_along(ops)) { o <- ops[[i]]
    if (o$t %in% c("node", "dia") && !is.null(o$id)) ops[[i]]$st <- stp(o$id) %|NA|% NULL
    else if (o$t %in% c("link", "curve") && nzchar(o$a %||% "") && !isTRUE(o$ghost)) {
      if (type == "sequence") { r <- which(cn$from == o$a & cn$to == o$b); r <- r[!(paste(o$a, o$b, r) %in% names(seq_msgs)[seq_len(msg_i)])]; key <- if (length(r)) paste(o$a, o$b, r[1]) else ""
        if (nzchar(key) && key %in% names(seq_msgs)) { msg_i <- msg_i + 1L; ops[[i]]$st <- seq_msgs[[key]]; next } }
      a <- stp(o$a); b <- stp(o$b); if (o$a == "hub" || o$b == "hub") { a <- a %|NA|% 1L; b <- b %|NA|% 1L }; v <- suppressWarnings(max(a, b, na.rm = TRUE)); if (is.finite(v)) ops[[i]]$st <- as.integer(v) } }
  for (i in seq_along(ops)) { o <- ops[[i]]; if (!(o$t %in% c("rect", "head", "poly")) || is.null(o$w) || is.null(o$h) || o$w > 1800 && o$h > 600) next
    ins <- vapply(names(R), function(id) { q <- R[[id]]; q[1] >= o$x - 1 && q[2] >= o$y - 1 && q[1] + q[3] <= o$x + o$w + 1 && q[2] + q[4] <= o$y + o$h + 1 }, TRUE)
    v <- unique(na.omit(vapply(names(R)[ins], function(id) stp(id) %|NA|% NA_integer_, 0L)))
    if (length(v) == 1) { ops[[i]]$st <- v; frames[[length(frames) + 1]] <- c(o$x, o$y, o$w, o$h, v) }
    else if (!length(v) && o$t == "head") { below <- Filter(function(f) abs(f[1] - o$x) < 2 && abs(f[2] - o$y) < 2, frames); if (length(below)) ops[[i]]$st <- below[[1]][5] } }
  F <- if (length(frames)) do.call(rbind, frames) else matrix(0, 0, 5)
  for (i in seq_along(ops)) { o <- ops[[i]]; if (!is.null(ops[[i]]$st) || !(o$t %in% c("text", "head", "step", "poly"))) next; x <- o$x; y <- o$y; if (is.null(x) || is.null(y)) next
    hit <- which(F[, 1] <= x + 1 & F[, 2] <= y + 1 & F[, 1] + F[, 3] >= x + (o$w %||% 0) - 1 & F[, 2] + F[, 4] >= y - 1); if (length(hit)) ops[[i]]$st <- F[hit[which.min(F[hit, 3] * F[hit, 4])], 5]
    else if (o$t == "step") { near <- names(R)[vapply(R, function(q) x >= q[1] - 14 && x <= q[1] + q[3] + 14 && y >= q[2] - 14 && y <= q[2] + q[4] + 14, TRUE)]; if (length(near)) ops[[i]]$st <- stp(near[1]) %|NA|% NULL } }
  list(ops = ops, caps = caps)
}
`%|NA|%` <- function(a, b) if (is.null(a) || !length(a) || is.na(a)) b else a

# a stand-alone vector file (title and sources included), used for the SVG download and for tests
td_arch_vector_svg <- function(d) { l <- td_layout_arch(d, "v"); th <- TDA_THEMES[[d$arch$type]]; bg <- d$arch$bg %||% th$bg; rf <- d$references; H <- l$H + 118
  sprintf('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %s %s" width="%s" height="%s" font-family="\'Segoe UI\',Roboto,Helvetica,Arial,sans-serif"><rect width="%s" height="%s" fill="%s"/>%s<g transform="translate(0,64)">%s</g>%s</svg>', l$W, H, l$W, H, l$W, H, bg,
    tda_texts(td_clean(d$meta$title), 40, 44, 27, 34, th$ink, 700), l$svg, tda_texts(c(if (NROW(rf)) paste("Sources:", td_trunc(paste(rf$title, collapse = "  |  "), 250)), td_trunc(d$meta$summary, 270)), 40, l$H + 84, 12.5, 18, th$muted)) }

# ------------------------------------------------------------------ the 14 reference designs shipped with the app
TDA_REF_DIR <- "R/bns/advanced"
TDA_REF_CACHE <- new.env(parent = emptyenv())
td_arch_reference <- function(type) {
  if (!is.null(TDA_REF_CACHE[[type]])) return(TDA_REF_CACHE[[type]])
  if (!type %in% names(TD_ARCH_TYPES)) stop("Unknown reference design: ", type)
  root <- if (exists("HUB_ROOT")) get("HUB_ROOT") else "."; f <- file.path(root, TDA_REF_DIR, paste0(type, ".json")); if (!file.exists(f)) stop("The reference file is missing: ", basename(f))
  x <- jsonlite::fromJSON(f, simplifyVector = FALSE); df <- function(k, cols) td_json_to_df(as.character(jsonlite::toJSON(x[[k]], auto_unbox = TRUE)), cols); m <- lapply(x$meta, as.character); g <- function(k, z = "") m[[k]] %||% z
  d <- list(meta = list(design_id = "", design_group = g("design_group", "data_processing"), design_type = g("design_type", type), category = g("category"), domain = g("domain"), genre = g("domain"), topic = g("topic"), title = g("title"), variant = "Advanced reference", summary = g("summary"), when_to_use = g("when_to_use"), when_not_to_use = g("when_not_to_use"), complexity = "High", tags = g("tags"), diagram_kind = type, example_kind = "", example_data = ""),
    components = df("components", TD_COLS$components), connections = df("connections", TD_COLS$connections), steps = df("steps", TD_COLS$steps), tradeoffs = df("tradeoffs", TD_COLS$tradeoffs), references = df("references", TD_COLS$references), scenes = td_json_to_df("[]", TD_COLS$scenes), traces = td_json_to_df("[]", TD_COLS$traces), warnings = character(0),
    arch = list(type = type, zones = NULL, drawing = type, ops = x$arch$ops, box = unlist(x$arch$box), bg = x$arch$bg))
  TDA_REF_CACHE[[type]] <- d; d
}

# ------------------------------------------------------------------ text box and BigQuery row
td_arch_text <- function(d) { a <- d$arch; z <- a$zones; c("design_level: advanced", paste0("architecture: ", a$type), if (nzchar(a$drawing %||% "")) paste0("drawing: ", a$drawing), "",
  if (NROW(z)) unlist(lapply(seq_len(nrow(z)), function(i) c("@zone", paste0("name: ", z$name[i]), paste0("role: ", z$role[i]), paste0("note: ", if (nzchar(z$note[i])) z$note[i] else "N/A"), "")))) }
td_arch_json <- function(a) as.character(jsonlite::toJSON(Filter(Negate(is.null), list(v = jsonlite::unbox(2L), type = jsonlite::unbox(a$type), drawing = if (nzchar(a$drawing %||% "")) jsonlite::unbox(a$drawing), zones = if (NROW(a$zones)) a$zones,
  bg = if (!is.null(a$bg)) jsonlite::unbox(a$bg), box = if (!is.null(a$box)) a$box)), dataframe = "rows", digits = NA))
td_arch_from_json <- function(txt) tryCatch({ x <- jsonlite::fromJSON(if (nzchar(txt %||% "")) txt else "{}", simplifyVector = FALSE); a <- x$arch; if (is.null(a) || !isTRUE(a$type %in% names(TD_ARCH_TYPES))) NULL else
  list(type = a$type, drawing = a$drawing %||% "", zones = if (length(a$zones)) td_json_to_df(as.character(jsonlite::toJSON(a$zones, auto_unbox = TRUE)), c("name", "role", "note")) else NULL, ops = a$ops, bg = a$bg, box = if (!is.null(a$box)) unlist(a$box)) }, error = function(e) NULL)
td_arch_extras <- function(a) { j <- td_arch_json(a); if (is.null(a$ops)) j else paste0(substr(j, 1, nchar(j) - 1), ',"ops":', as.character(jsonlite::toJSON(a$ops, auto_unbox = TRUE, digits = NA)), "}") }

# ------------------------------------------------------------------ what the Editing Tool is asked for
td_arch_prompt_block <- function(type, detail = 2) {
  T <- TD_ARCH_TYPES[[type]]; size <- switch(as.character(detail), "1" = "28-38", "3" = "60-80", "44-58"); cn <- switch(as.character(detail), "1" = "20-30", "3" = "45-65", "32-45")
  paste0("ADVANCED ARCHITECTURE. Drawing form: ", T$label, " (", T$best, "). It is drawn by the tool as a dense, print-quality reference architecture, so give it the depth of a published vendor reference architecture: real component names, stores with what they hold, failure and recovery paths, security, monitoring and cost.\n",
    "Add these two header lines after design_type:\ndesign_level: advanced\narchitecture: ", type, "\n\n",
    "Before the components, list the zones, each as a block starting with a line containing only @zone:\n@zone\nname: <2-5 words, unique>\nrole: <", paste(names(T$roles), collapse = "|"), ">\nnote: <at most 8 words, or N/A>\n",
    "Roles in this form:\n", paste0("- ", names(T$roles), ": ", T$roles, collapse = "\n"), "\n",
    "The lane of every component is the exact name of one of these zones. The order of zones and components is the drawing order.\n\n",
    "SIZE: ", size, " components and ", cn, " connections in total. Component description: at most 9 words, concrete (what it holds or does, not a definition); the box shows it. Labels: at most 4 words. Connection labels: at most 4 words.\n",
    if (type == "matrix") "Add the line attributes: <good|mixed|weak> to every component of an option zone. Connections are optional here: 3-8 between support boxes and options.\n" else "",
    if (type == "sequence") "The connections between participants are the messages, listed in exact time order; replies have type feedback. 16-26 messages.\n" else "",
    if (type == "decision_tree") "In the tree zone every box except the root has exactly one incoming connection.\n" else "",
    if (type == "algorithm") "Connections inside the flow zone show the order of the steps and every jump.\n" else "",
    "References: at least two published reference architectures or primary sources. State nothing as a fact that you cannot support; mark example figures as examples.\n\n")
}
