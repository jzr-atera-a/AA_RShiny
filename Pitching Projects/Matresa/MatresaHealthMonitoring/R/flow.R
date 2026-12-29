# R/flow.R
# ===============================================================================
# Animated architecture diagrams (engine adapted from AgentForge Academy v1.1).
# A diagram is data: lanes (columns), nodes (boxes) placed in a lane and row,
# edges between nodes, and steps. Each step lights up some nodes and edges and
# shows a "what happens" line and a "why" line. www/js/flow.js lays the diagram
# out and animates it (Play, step, speed, tokens moving along active edges,
# SVG/PNG export), so no box is ever placed by coordinates.
# ===============================================================================

`%||%` <- function(x, y) if (is.null(x)) y else x

FLOW_KINDS <- c("actor", "gateway", "process", "model", "store", "service",
                "external", "guard", "monitor", "data")

N <- function(id, label, sub = "", kind = "process", lane = NULL, row = NULL)
  Filter(Negate(is.null), list(id = id, label = label, sub = sub, kind = kind, lane = lane, row = row))
E <- function(from, to, label = "", style = "data")
  list(from = from, to = to, label = label, style = style)
S <- function(title, why, nodes = character(0), edges = character(0))
  list(title = title, why = why, nodes = I(as.character(nodes)), edges = I(as.character(edges)))

flow <- function(title, lanes, nodes, edges = list(), steps = list(), caption = NULL,
                 autoplay = FALSE, ambient = FALSE) {
  ln <- if (is.null(names(lanes))) setNames(lanes, lanes) else lanes
  list(title = title, caption = caption, autoplay = autoplay, ambient = ambient,
       lanes = lapply(names(ln), function(k) list(id = k, label = unname(ln[[k]]))),
       nodes = nodes, edges = edges, steps = steps)
}

# Returns a character vector of problems; empty means the diagram is valid.
flow_check <- function(spec) {
  P <- character(0)
  if (!is.list(spec)) return("spec is not a list")
  lanes <- vapply(spec$lanes %||% list(), function(l) as.character(l$id %||% ""), "")
  ids <- vapply(spec$nodes %||% list(), function(n) as.character(n$id %||% ""), "")
  if (!length(ids)) P <- c(P, "no nodes")
  if (any(duplicated(ids))) P <- c(P, paste("duplicate node ids:", paste(unique(ids[duplicated(ids)]), collapse = ", ")))
  for (n in spec$nodes %||% list()) {
    if (!nzchar(as.character(n$label %||% ""))) P <- c(P, sprintf("node %s has no label", n$id))
    if (length(lanes) && !is.null(n$lane) && !(n$lane %in% lanes)) P <- c(P, sprintf("node %s uses unknown lane %s", n$id, n$lane))
    if (!is.null(n$kind) && !(n$kind %in% FLOW_KINDS)) P <- c(P, sprintf("node %s has unknown kind %s", n$id, n$kind))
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
    bn <- setdiff(as.character(unlist(s$nodes)), ids)
    if (length(bn)) P <- c(P, sprintf("step %d names unknown node(s): %s", i, paste(bn, collapse = ", ")))
    be <- setdiff(as.character(unlist(s$edges)), ek)
    if (length(be)) P <- c(P, sprintf("step %d names unknown edge(s): %s", i, paste(be, collapse = ", ")))
  }
  pos <- vapply(spec$nodes %||% list(), function(n) if (!is.null(n$row)) paste(n$lane %||% "", n$row) else NA_character_, "")
  pos <- pos[!is.na(pos)]
  if (any(duplicated(pos))) P <- c(P, paste("two nodes share a lane and row:", paste(unique(pos[duplicated(pos)]), collapse = "; ")))
  unique(P)
}

flow_ui <- function(spec, id, compact = FALSE) {
  tags$div(class = paste("flow-host", if (compact) "flow-compact"), id = id,
           `data-spec` = as.character(jsonlite::toJSON(spec, auto_unbox = TRUE, null = "null")),
           tags$div(class = "flow-loading", "Drawing the diagram\u2026"))
}

# Table of the diagram's parts, generated from the spec
flow_parts_table <- function(spec) {
  lane_lab <- setNames(vapply(spec$lanes, function(l) l$label, ""), vapply(spec$lanes, function(l) l$id, ""))
  deg <- table(c(vapply(spec$edges, `[[`, "", "from"), vapply(spec$edges, `[[`, "", "to")))
  df <- data.frame(
    Component = vapply(spec$nodes, function(n) sprintf("<b>%s</b>", mx_esc(n$label)), ""),
    Kind = vapply(spec$nodes, function(n) n$kind %||% "process", ""),
    Layer = vapply(spec$nodes, function(n) lane_lab[[n$lane %||% spec$lanes[[1]]$id]] %||% "", ""),
    `What it does` = vapply(spec$nodes, function(n) mx_esc(n$sub %||% ""), ""),
    Links = vapply(spec$nodes, function(n) { v <- deg[n$id]; if (is.na(v)) "0" else as.character(v) }, ""),
    check.names = FALSE, stringsAsFactors = FALSE)
  mx_table(df)
}
