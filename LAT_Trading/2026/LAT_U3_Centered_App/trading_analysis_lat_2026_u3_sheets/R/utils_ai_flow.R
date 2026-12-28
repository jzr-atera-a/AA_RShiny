# R/utils_ai_flow.R - 27 Dec 2026 (1.21.0): animated architecture diagrams for the AI group (Machine Learning,
# Reinforcement Learning, AI Agents). Adapted from AgentForge Academy's R/flow.R: a diagram is data (lanes, nodes, edges, steps);
# www/js/ai_flow.js lays it out and animates it (Play, step, speed, travelling tokens, SVG/PNG export). No new packages.
AI_FLOW_KINDS <- c("actor", "gateway", "process", "model", "store", "service", "external", "guard", "monitor", "data")

AN <- function(id, label, sub = "", kind = "process", lane = NULL, row = NULL)
  Filter(Negate(is.null), list(id = id, label = label, sub = sub, kind = kind, lane = lane, row = row))
AE <- function(from, to, label = "", style = "data") list(from = from, to = to, label = label, style = style)
AS <- function(title, why, nodes = character(0), edges = character(0)) list(title = title, why = why, nodes = I(as.character(nodes)), edges = I(as.character(edges)))

ai_flow <- function(title, lanes, nodes, edges = list(), steps = list(), caption = NULL) {
  ln <- if (is.null(names(lanes))) setNames(lanes, lanes) else lanes
  list(title = title, caption = caption,
       lanes = lapply(names(ln), function(k) list(id = k, label = unname(ln[[k]]))),
       nodes = nodes, edges = edges, steps = steps)
}

# Returns a character vector of problems (empty = valid). Used by the tests and by the Design Studio repair loop.
ai_flow_check <- function(spec) {
  P <- character(0)
  if (!is.list(spec)) return("spec is not an object")
  lanes <- vapply(spec$lanes %||% list(), function(l) as.character(l$id %||% ""), "")
  ids <- vapply(spec$nodes %||% list(), function(n) as.character(n$id %||% ""), "")
  if (!length(ids)) P <- c(P, "no nodes")
  if (any(!nzchar(ids))) P <- c(P, "a node has no id")
  if (any(duplicated(ids))) P <- c(P, paste("duplicate node ids:", paste(unique(ids[duplicated(ids)]), collapse = ", ")))
  for (n in spec$nodes %||% list()) {
    if (!nzchar(as.character(n$label %||% ""))) P <- c(P, sprintf("node %s has no label", n$id))
    if (length(lanes) && !is.null(n$lane) && !(n$lane %in% lanes)) P <- c(P, sprintf("node %s uses unknown lane %s", n$id, n$lane))
    if (!is.null(n$kind) && !(n$kind %in% AI_FLOW_KINDS)) P <- c(P, sprintf("node %s has unknown kind %s", n$id, n$kind))
    if (nchar(as.character(n$label %||% "")) > 48) P <- c(P, sprintf("node %s label is longer than 48 characters", n$id))
  }
  ek <- character(0)
  for (e in spec$edges %||% list()) {
    if (!(e$from %in% ids)) P <- c(P, sprintf("edge from unknown node %s", e$from))
    if (!(e$to %in% ids)) P <- c(P, sprintf("edge to unknown node %s", e$to))
    if (identical(e$from, e$to)) P <- c(P, sprintf("edge from %s to itself", e$from))
    ek <- c(ek, paste0(e$from, ">", e$to))
  }
  for (i in seq_along(spec$steps %||% list())) {
    s <- spec$steps[[i]]
    if (!nzchar(as.character(s$title %||% ""))) P <- c(P, sprintf("step %d has no title", i))
    bad_n <- setdiff(as.character(unlist(s$nodes)), ids); if (length(bad_n)) P <- c(P, sprintf("step %d names unknown node(s): %s", i, paste(bad_n, collapse = ", ")))
    bad_e <- setdiff(as.character(unlist(s$edges)), ek); if (length(bad_e)) P <- c(P, sprintf("step %d names unknown edge(s): %s", i, paste(bad_e, collapse = ", ")))
  }
  # rows must not hold two nodes of the same lane
  pos <- vapply(spec$nodes %||% list(), function(n) if (!is.null(n$row)) paste(n$lane %||% "", n$row) else NA_character_, "")
  pos <- pos[!is.na(pos)]; if (any(duplicated(pos))) P <- c(P, paste("two nodes share a lane and row:", paste(unique(pos[duplicated(pos)]), collapse = "; ")))
  unique(P)
}

# The output: a host element the JS engine fills (also works inside renderUI)
ai_flow_ui <- function(spec, id = NULL, height_hint = NULL, compact = FALSE) {
  id <- id %||% paste0("flow_", substr(ai_digest_id(spec$title %||% "x"), 1, 10), "_", sample.int(1e6, 1))
  tags$div(class = paste("flow-host", if (compact) "flow-compact"), id = id,
           `data-spec` = as.character(jsonlite::toJSON(spec, auto_unbox = TRUE, null = "null")),
           tags$div(class = "flow-loading", "Drawing the diagram\u2026"))
}

ai_digest_id <- function(x) paste(sprintf("%02x", as.integer(charToRaw(enc2utf8(x))) %% 256), collapse = "")

# A table of the diagram's parts, generated from the spec (shown under each architecture diagram)
ai_flow_parts_table <- function(spec) {
  lane_lab <- setNames(vapply(spec$lanes, function(l) l$label, ""), vapply(spec$lanes, function(l) l$id, ""))
  deg <- table(c(vapply(spec$edges, `[[`, "", "from"), vapply(spec$edges, `[[`, "", "to")))
  df <- data.frame(
    Component = vapply(spec$nodes, function(n) sprintf("<b>%s</b>", htmltools::htmlEscape(n$label)), ""),
    Kind = vapply(spec$nodes, function(n) n$kind %||% "process", ""),
    Lane = vapply(spec$nodes, function(n) lane_lab[[n$lane %||% spec$lanes[[1]]$id]] %||% "", ""),
    `What it does` = vapply(spec$nodes, function(n) htmltools::htmlEscape(n$sub %||% ""), ""),
    Links = vapply(spec$nodes, function(n) as.character(deg[n$id] %||% 0), ""),
    check.names = FALSE, stringsAsFactors = FALSE)
  df$Links[is.na(df$Links)] <- "0"
  tags$table(class = "ai-table", tags$thead(tags$tr(lapply(names(df), tags$th))), tags$tbody(lapply(seq_len(nrow(df)), function(i) tags$tr(lapply(df[i, ], function(x) tags$td(HTML(as.character(x))))))))
}
