# R/utils_flow.R - architecture diagrams for the CoreX app (engine: www/js/cx_flow.js).
# Adapted from AgentForge Academy's flow engine. A diagram is data: lanes (columns = layers), nodes (boxes) with
# a kind, links between nodes with a style, and steps that light up nodes and links with a "what" and a "why".
# The JS lays it out, so nothing is placed by hand. Animation starts only on a click (CoreX rule).

FLOW_KINDS <- c("actor", "gateway", "process", "model", "store", "service", "external", "guard", "monitor", "data")
FLOW_STYLES <- c("data", "control", "feedback", "event")
KIND_COL <- c(actor = "#EA580C", gateway = "#0891B2", process = "#4F46E5", model = "#7C3AED", store = "#16A34A",
              service = "#0284C7", external = "#64748B", guard = "#E11D48", monitor = "#D97706", data = "#0D9488")
KIND_LABEL <- c(actor = "people / site", gateway = "gateway", process = "process", model = "model", store = "store",
                service = "service", external = "external", guard = "guardrail", monitor = "monitor", data = "data")

fnode <- function(id, label, sub = "", kind = "process", lane = NULL, row = NULL)
  Filter(Negate(is.null), list(id = id, label = label, sub = sub, kind = kind, lane = lane, row = row))
fedge <- function(from, to, label = "", style = "data") list(from = from, to = to, label = label, style = style)
fstep <- function(title, why, nodes = character(0), edges = character(0))
  list(title = title, why = why, nodes = I(as.character(nodes)), edges = I(as.character(edges)))

flow_spec <- function(title, lanes, nodes, edges = list(), steps = list(), caption = NULL) {
  list(title = title, caption = caption,
       lanes = lapply(names(lanes), function(k) list(id = k, label = unname(lanes[[k]]))),
       nodes = nodes, edges = edges, steps = steps)
}

# Problems with a spec (empty = valid). Used by tests/validate.R.
flow_check <- function(spec) {
  P <- character(0)
  lanes <- vapply(spec$lanes %||% list(), function(l) as.character(l$id %||% ""), "")
  ids <- vapply(spec$nodes %||% list(), function(n) as.character(n$id %||% ""), "")
  if (!length(ids)) P <- c(P, "no nodes")
  if (any(duplicated(ids))) P <- c(P, paste("duplicate node ids:", paste(unique(ids[duplicated(ids)]), collapse = ", ")))
  for (n in spec$nodes) {
    if (!nzchar(n$label %||% "")) P <- c(P, sprintf("node %s has no label", n$id))
    if (!is.null(n$lane) && !(n$lane %in% lanes)) P <- c(P, sprintf("node %s uses unknown lane %s", n$id, n$lane))
    if (!(n$kind %in% FLOW_KINDS)) P <- c(P, sprintf("node %s has unknown kind %s", n$id, n$kind))
    if (nchar(n$label) > 40) P <- c(P, sprintf("node %s label is longer than 40 characters", n$id))
    if (nchar(n$sub %||% "") > 70) P <- c(P, sprintf("node %s detail is longer than 70 characters", n$id))
  }
  ek <- character(0)
  for (e in spec$edges) {
    if (!(e$from %in% ids)) P <- c(P, sprintf("link from unknown node %s", e$from))
    if (!(e$to %in% ids)) P <- c(P, sprintf("link to unknown node %s", e$to))
    if (identical(e$from, e$to)) P <- c(P, sprintf("link from %s to itself", e$from))
    if (!(e$style %in% FLOW_STYLES)) P <- c(P, sprintf("link %s>%s has unknown style %s", e$from, e$to, e$style))
    if (nchar(e$label %||% "") > 34) P <- c(P, sprintf("link %s>%s label is longer than 34 characters", e$from, e$to))
    ek <- c(ek, paste0(e$from, ">", e$to))
  }
  if (any(duplicated(ek))) P <- c(P, paste("duplicate links:", paste(unique(ek[duplicated(ek)]), collapse = ", ")))
  if (!length(spec$steps)) P <- c(P, "no steps")
  for (i in seq_along(spec$steps)) {
    s <- spec$steps[[i]]
    if (!nzchar(s$title %||% "")) P <- c(P, sprintf("step %d has no title", i))
    if (!nzchar(s$why %||% "")) P <- c(P, sprintf("step %d has no why", i))
    bn <- setdiff(as.character(unlist(s$nodes)), ids); if (length(bn)) P <- c(P, sprintf("step %d names unknown node(s): %s", i, paste(bn, collapse = ", ")))
    be <- setdiff(as.character(unlist(s$edges)), ek); if (length(be)) P <- c(P, sprintf("step %d names unknown link(s): %s", i, paste(be, collapse = ", ")))
    # a lit link must join two lit boxes, so the picture never shows a packet between dimmed parts
    for (k in as.character(unlist(s$edges))) { ab <- strsplit(k, ">", fixed = TRUE)[[1]]
      if (!all(ab %in% unlist(s$nodes))) P <- c(P, sprintf("step %d lights link %s without both of its boxes", i, k)) }
  }
  pos <- vapply(spec$nodes, function(n) if (!is.null(n$row)) paste(n$lane %||% "", n$row) else NA_character_, "")
  pos <- pos[!is.na(pos)]; if (any(duplicated(pos))) P <- c(P, paste("two nodes share a lane and row:", paste(unique(pos[duplicated(pos)]), collapse = "; ")))
  unique(P)
}

.flow_n <- new.env(); .flow_n$i <- 0
flow_ui <- function(spec, id = NULL) {
  .flow_n$i <- .flow_n$i + 1
  id <- id %||% sprintf("cxflow_%03d", .flow_n$i)
  tags$div(class = "flow-host", id = id,
           `data-spec` = as.character(jsonlite::toJSON(spec, auto_unbox = TRUE, null = "null")),
           tags$div(class = "flow-loading", "Drawing the diagram\u2026"))
}

# -- static tables and cards ---------------------------------------------------------------
cx_table <- function(df) {
  tags$div(class = "cx-table-wrap", tags$table(class = "cx-table",
    tags$thead(tags$tr(lapply(names(df), tags$th))),
    tags$tbody(lapply(seq_len(nrow(df)), function(i) tags$tr(lapply(df[i, ], function(v) tags$td(HTML(as.character(v)))))))))
}

kind_chip <- function(k) sprintf("<span class='cx-kind' style='background:%s22;color:%s;border:1px solid %s;'>%s</span>",
                                 KIND_COL[[k]], KIND_COL[[k]], KIND_COL[[k]], KIND_LABEL[[k]])

# The components table is generated from the spec, so the table can never drift from the picture.
flow_parts_table <- function(spec) {
  lane_lab <- setNames(vapply(spec$lanes, function(l) l$label, ""), vapply(spec$lanes, function(l) l$id, ""))
  ends <- c(vapply(spec$edges, `[[`, "", "from"), vapply(spec$edges, `[[`, "", "to"))
  df <- data.frame(
    Component = vapply(spec$nodes, function(n) sprintf("<b>%s</b>", htmltools::htmlEscape(n$label)), ""),
    Kind = vapply(spec$nodes, function(n) kind_chip(n$kind), ""),
    Layer = vapply(spec$nodes, function(n) lane_lab[[n$lane]], ""),
    `What it does` = vapply(spec$nodes, function(n) htmltools::htmlEscape(n$sub %||% ""), ""),
    Links = vapply(spec$nodes, function(n) as.character(sum(ends == n$id)), ""),
    check.names = FALSE, stringsAsFactors = FALSE)
  cx_table(df)
}

# Layer table: Layer | Component | Data it holds or moves | Why it is there
layer_df <- function(...) {
  m <- matrix(c(...), ncol = 4, byrow = TRUE)
  data.frame(Layer = m[, 1], Component = m[, 2], `Data it holds or moves` = m[, 3], `Why it is there` = m[, 4],
             check.names = FALSE, stringsAsFactors = FALSE)
}

dcard <- function(title, body, col = "#4a90e2") list(title = title, body = body, col = col)
design_cards <- function(cards) tags$div(class = "cx-cards", lapply(cards, function(c)
  tags$div(class = "cx-card", style = sprintf("--cc:%s;", c$col %||% "#4a90e2"), tags$h5(c$title), tags$p(HTML(c$body)))))

formula_box <- function(...) tags$div(class = "cx-formula", paste0(...))

# A standard architecture block: diagram, then (optionally) components table
arch_block <- function(spec, parts = TRUE) {
  tagList(flow_ui(spec),
          if (parts) tags$details(style = "margin:4px 0 14px;", tags$summary(style = "cursor:pointer; color:#7ec8e3; font-weight:700;",
                                                                                "Components in this diagram (generated from the diagram itself)"),
                                  flow_parts_table(spec)))
}
