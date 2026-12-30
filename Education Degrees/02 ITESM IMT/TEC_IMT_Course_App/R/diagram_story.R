# R/diagram_story.R - the "story" layer on top of every diagram (guide: animated story architecture diagrams).
#
#   1. Truth   the diagram's blocks and typed links (recorded by R/diagrams.R while drawing)
#   2. Story   an ordered list of scenes, each ONE move from a fixed vocabulary, with one caption saying why it matters
#   3. Motion  a fixed engine (www/js/dg_story.js) that plays every move the same way, on one clock
#
# Scenes are written as data under a diagram (data/diagrams.yml) or a storyboard frame (data/storyboards.yml):
#   scenes:
#     - {move: flow, caption: "...", flow: "n1>n2>n3", packet: "...", detail: "..."}
#     - {move: overload, caption: "...", components: "n3", flow: "n1>n2>n3", detail: "<symptom>"}
#     - {move: scale, components: "n3", detail: 3}
# Block ids: n1..nN (items), centre (hub), root / c1 / c1.2 (tree), head / b1 / b1.2 (fishbone), p1.. (timeline),
# and the node ids written in a flow. Without scenes a default story is built from the diagram's own content.
# The app, not the author, decides positions, timings and routes; everything it changes is reported in the notes.

STORY_MOVES <- c("build", "flow", "spotlight", "overload", "scale", "drill", "swap", "result")
STORY_DEFAULT_CAPTION <- c(build = "Las partes, en el orden en que llega la informaci\u00f3n", flow = "Sigue un elemento a trav\u00e9s de las conexiones",
                           spotlight = "Enf\u00f3cate en la parte que importa aqu\u00ed", overload = "D\u00f3nde se acumula la presi\u00f3n",
                           scale = "A\u00f1ade capacidad donde se form\u00f3 la cola", drill = "Mira dentro de este bloque",
                           swap = "Sustit\u00fayelo por algo m\u00e1s adecuado", result = "El panorama completo, funcionando en conjunto")

st_words <- function(s, n) { w <- strsplit(trimws(as.character(s %||% "")), "\\s+")[[1]]; w <- w[nzchar(w)]; if (length(w) > n) paste(c(w[1:n]), collapse = " ") else paste(w, collapse = " ") }
st_ids <- function(x) { x <- trimws(unlist(strsplit(as.character(x %||% ""), ","))); x[nzchar(x) & toupper(x) != "N/A"] }

# Build order = the order data reaches the blocks: sources first, then breadth-first along links (feedback ignored).
story_build_order <- function(nodes, links) {
  ids <- vapply(nodes, function(n) n$id, ""); if (!length(ids)) return(character(0))
  fwd <- Filter(function(l) l$type != "feedback", links)
  to <- vapply(fwd, function(l) l$to, ""); fr <- vapply(fwd, function(l) l$from, "")
  order <- character(0); queue <- ids[!ids %in% to]; if (!length(queue)) queue <- ids[1]
  while (length(queue)) { h <- queue[1]; queue <- queue[-1]; if (h %in% order) next; order <- c(order, h); queue <- c(queue, setdiff(to[fr == h], order)) }
  c(order, setdiff(ids, order))
}

# A hop must follow a real link in its real direction; otherwise re-route (shortest path, max 4 hops) or drop.
story_hops <- function(path, links, notes) {
  out <- list()
  find <- function(a, b) { for (l in links) if (l$from == a && l$to == b) return(list(from = a, to = b, link = l$id, rev = FALSE))
                           for (l in links) if (l$from == b && l$to == a && isTRUE(l$twoway)) return(list(from = a, to = b, link = l$id, rev = TRUE)); NULL }
  route <- function(a, b) {             # breadth-first over directed links
    prev <- list(); seen <- a; frontier <- a
    for (depth in 1:4) {
      nxt <- character(0)
      for (u in frontier) for (l in links) if (l$from == u && !(l$to %in% seen)) { prev[[l$to]] <- list(u = u, l = l); seen <- c(seen, l$to); nxt <- c(nxt, l$to) }
      if (b %in% seen) { hops <- list(); v <- b; while (v != a) { p <- prev[[v]]; hops <- c(list(list(from = p$u, to = v, link = p$l$id, rev = FALSE)), hops); v <- p$u }; return(hops) }
      frontier <- nxt; if (!length(frontier)) break
    }
    NULL
  }
  for (k in seq_len(max(0, length(path) - 1))) {
    a <- path[k]; b <- path[k + 1]; h <- find(a, b)
    if (!is.null(h)) { out[[length(out) + 1]] <- h; next }
    r <- route(a, b)
    if (!is.null(r)) { out <- c(out, r); notes$add(sprintf("Hop %s > %s has no link; re-routed along %d existing links.", a, b, length(r))) }
    else notes$add(sprintf("Hop %s > %s has no link and no path within 4 hops; dropped.", a, b))
  }
  out
}
inner_hops <- function(ids, links) lapply(Filter(function(l) l$from %in% ids && l$to %in% ids, links), function(l) list(from = l$from, to = l$to, link = l$id, rev = FALSE))

# Default story from the diagram's own content (no invented text: labels, item text and reading points only).
story_default <- function(d, nodes, links) {
  lab <- stats::setNames(vapply(nodes, function(n) n$label, ""), vapply(nodes, function(n) n$id, ""))
  parts <- stats::setNames(lapply(nodes, function(n) n$parts), names(lab))
  ids <- names(lab); sc <- list(list(move = "build", caption = st_words(d$title, 12)))
  spot <- function(id, max_detail = 30) list(move = "spotlight", components = id, caption = st_words(lab[[id]], 12),
                                             detail = st_words(paste(parts[[id]], collapse = "; "), max_detail))
  pk <- function() st_words(d$packet %||% lab[[story_build_order(nodes, links)[1]]], 4)
  ty <- d$type
  if (ty == "flow") {
    sc[[2]] <- list(move = "flow", caption = "Sigue un caso a trav\u00e9s del proceso", components = paste(ids, collapse = ","), packet = pk())
    for (n in Filter(function(n) n$kind == "decision", nodes)) sc[[length(sc) + 1]] <- spot(n$id)
  } else if (ty == "tree") {
    sc[[2]] <- list(move = "flow", caption = "C\u00f3mo se descompone la pregunta principal", components = paste(ids, collapse = ","), packet = st_words(lab[["root"]], 3))
    for (n in Filter(function(n) grepl("^c[0-9]+$", n$id), nodes))
      sc[[length(sc) + 1]] <- if (length(n$parts) >= 2) list(move = "drill", components = n$id, caption = st_words(paste("Dentro de", n$label), 12), detail = paste(head(n$parts, 5), collapse = ";")) else spot(n$id)
  } else if (ty == "fishbone") {
    sc[[2]] <- list(move = "flow", caption = "Cada grupo de causas alimenta el mismo problema", components = paste(ids, collapse = ","), packet = "cause")
    for (n in Filter(function(n) grepl("^b[0-9]+$", n$id), nodes)) {
      kids <- grep(paste0("^", n$id, "\\."), ids, value = TRUE)
      sc[[length(sc) + 1]] <- list(move = "spotlight", caption = st_words(paste(n$label, "causes"), 12), components = paste(c(kids, n$id, "head"), collapse = ","),
                                   detail = st_words(paste(n$parts, collapse = "; "), 30))
    }
  } else if (ty %in% c("hub")) {
    sc[[2]] <- list(move = "flow", caption = "Un centro, varias partes conectadas", components = paste(ids, collapse = ","), packet = st_words(lab[["centre"]], 3))
    for (id in head(setdiff(ids, "centre"), 6)) sc[[length(sc) + 1]] <- spot(id)
  } else if (ty %in% c("chevrons", "funnel", "layers", "horizons", "timeline", "cycle")) {
    sc[[2]] <- list(move = "flow", caption = if (ty == "cycle") "Cada paso alimenta al siguiente y vuelve a empezar" else "Cada etapa alimenta a la siguiente",
                    components = paste(ids, collapse = ","), packet = pk())
    for (id in head(ids, 6)) sc[[length(sc) + 1]] <- spot(id)
  } else for (id in head(ids, 8)) sc[[length(sc) + 1]] <- spot(id)       # grid, matrix: one block at a time
  sc[[length(sc) + 1]] <- list(move = "result", caption = "El panorama completo", detail = st_words(unlist(d$reading)[1] %||% d$applied %||% "", 40))
  sc
}

# Validate and plan: what the engine will play, plus notes on every change the app made.
story_plan <- function(d, r) {
  nodes <- r$nodes; links <- r$links; ids <- vapply(nodes, function(n) n$id, "")
  notes_v <- character(0); notes <- list(add = function(x) notes_v <<- c(notes_v, x))
  lab <- stats::setNames(vapply(nodes, function(n) n$label, ""), ids)
  authored <- length(d$scenes) > 0
  raw <- if (authored) d$scenes else story_default(d, nodes, links)
  if (!identical(raw[[1]]$move, "build")) { raw <- c(list(list(move = "build")), raw); if (authored) notes$add("Story started without build; a build scene was added.") }
  if (!identical(raw[[length(raw)]]$move, "result")) { raw <- c(raw, list(list(move = "result"))); if (authored) notes$add("Story did not end with result; a result scene was added.") }
  if (length(raw) > 14) { raw <- c(raw[1:13], raw[length(raw)]); notes$add("More than 14 scenes; trimmed to 14.") }
  out <- list(); last_over <- NULL
  for (k in seq_along(raw)) {
    s <- raw[[k]]; mv <- as.character(s$move %||% "spotlight")
    if (!mv %in% STORY_MOVES) { notes$add(sprintf("Scene %d: unknown move '%s'; shown as spotlight.", k, mv)); mv <- "spotlight" }
    comp <- st_ids(s$components); bad <- setdiff(comp, ids)
    if (length(bad)) { notes$add(sprintf("Scene %d: unknown ids dropped (%s).", k, paste(bad, collapse = ", "))); comp <- intersect(comp, ids) }
    path <- trimws(strsplit(as.character(s$flow %||% ""), ">", fixed = TRUE)[[1]]); path <- path[nzchar(path) & toupper(path) != "N/A"]
    badp <- setdiff(path, ids); if (length(badp)) { notes$add(sprintf("Scene %d: unknown ids in flow dropped (%s).", k, paste(badp, collapse = ", "))); path <- intersect(path, ids) }
    hops <- if (length(path) >= 2) story_hops(path, links, notes) else if (mv %in% c("flow", "overload") && length(comp)) inner_hops(comp, links) else list()
    detail <- as.character(s$detail %||% ""); if (toupper(detail) == "N/A") detail <- ""
    sc <- list(move = mv, caption = "", detail = "", ids = as.list(comp), hops = hops, packet = st_words(if (toupper(as.character(s$packet %||% "")) == "N/A") "" else s$packet, 5))
    if (mv == "flow" && !length(hops)) { notes$add(sprintf("Scene %d: flow has no links to follow; shown as spotlight.", k)); sc$move <- mv <- "spotlight" }
    if (mv == "overload") {
      tgt <- if (length(hops)) hops[[length(hops)]]$to else comp[1]
      if (is.na(tgt %||% NA)) { notes$add(sprintf("Scene %d: overload has no block; shown as spotlight.", k)); sc$move <- mv <- "spotlight" }
      else { sc$target <- tgt; sc$ids <- as.list(unique(c(comp, tgt))); last_over <- tgt; sc$detail <- st_words(detail, 8)
        if (!length(hops)) { inc <- Filter(function(l) l$to == tgt, links); if (length(inc)) sc$hops <- list(list(from = inc[[1]]$from, to = tgt, link = inc[[1]]$id, rev = FALSE)) } }
    }
    if (mv == "scale") {
      tgt <- comp[1] %||% last_over
      if (is.null(tgt) || is.null(last_over) || !identical(tgt, last_over)) { notes$add(sprintf("Scene %d: scale must follow an overload on the same block; shown as spotlight.", k)); sc$move <- mv <- "spotlight" }
      else { n <- suppressWarnings(as.integer(detail)); if (is.na(n)) n <- 3; sc$copies <- max(2L, min(4L, n)); sc$target <- tgt; sc$ids <- list(tgt); last_over <- NULL; detail <- "" }
    }
    if (mv == "drill") {
      tgt <- comp[1]; pr <- trimws(strsplit(detail, ";", fixed = TRUE)[[1]]); pr <- pr[nzchar(pr)]
      if (length(pr) < 2 && !is.na(tgt %||% NA)) pr <- nodes[[match(tgt, ids)]]$parts
      if (is.na(tgt %||% NA) || length(pr) < 2) { notes$add(sprintf("Scene %d: drill needs a block and 2-5 parts; shown as spotlight.", k)); sc$move <- mv <- "spotlight" }
      else { sc$target <- tgt; sc$parts <- as.list(unname(vapply(head(pr, 5), function(p) st_words(p, 7), ""))); sc$ids <- list(tgt); detail <- "" }
    }
    if (mv == "swap") {
      if (!length(comp) || !nzchar(detail)) { notes$add(sprintf("Scene %d: swap needs a block and the new version; shown as spotlight.", k)); sc$move <- mv <- "spotlight" }
      else { sc$target <- comp[1]; sc$tech <- st_words(detail, 6); detail <- "" }
    }
    if (mv == "spotlight" && !length(sc$ids)) sc$ids <- as.list(unique(c(path, vapply(hops, function(h) h$to, ""))))
    sc$caption <- st_words(s$caption %||% "", 16); if (!nzchar(sc$caption)) sc$caption <- STORY_DEFAULT_CAPTION[[mv]]
    if (mv != "overload") sc$detail <- st_words(detail, 40)
    out[[length(out) + 1]] <- sc
  }
  bo <- story_build_order(nodes, links)
  list(scenes = out, notes = as.list(notes_v), build = as.list(bo), labels = as.list(lab), authored = authored,
       legend = as.list(intersect(names(LINK_COL), unique(vapply(links, function(l) l$type, "")))),
       colors = as.list(LINK_COL), legend_labels = as.list(LINK_LABEL))
}

# The player: hidden until the user asks for it. Never autoplays.
story_player_ui <- function(d, r) {
  plan <- tryCatch(story_plan(d, r), error = function(e) NULL)
  if (is.null(plan) || !length(r$nodes)) return(NULL)
  tags$div(class = "dg-story",
    tags$button(type = "button", class = "dg-anim-btn", icon("play-circle"), " Animar este diagrama",
                tags$span(class = "dg-anim-sub", paste0(length(plan$scenes), " escenas", if (plan$authored) " \u00b7 historia escrita" else ""))),
    tags$div(class = "dg-player", style = "display:none;",
      tags$div(class = "dg-capbar", tags$span(class = "dg-scene-n", ""), tags$div(class = "dg-cap", ""), tags$div(class = "dg-detail", "")),
      tags$div(class = "dg-stage"),
      tags$div(class = "dg-controls",
        tags$button(type = "button", class = "dg-btn dg-play", title = "Reproducir / pausa", icon("pause")),
        tags$button(type = "button", class = "dg-btn dg-restart", title = "Reiniciar", icon("redo")),
        tags$div(class = "dg-speed", tags$span("Velocidad"),
                 tags$input(type = "range", class = "dg-speed-in", min = 0, max = 3, step = 1, value = 2, `aria-label` = "Velocidad de la animaci\u00f3n"),
                 tags$span(class = "dg-speed-ticks", tags$span("0.25x"), tags$span("0.5x"), tags$span("1x"), tags$span("2x")),
                 tags$b(class = "dg-speed-val", "1x")),
        tags$div(class = "dg-legend")),
      tags$div(class = "dg-scenes"),
      tags$ul(class = "dg-notes")),
    tags$script(type = "application/json", class = "dg-plan", HTML(gsub("</", "<\\/", jsonlite::toJSON(plan, auto_unbox = TRUE, null = "null"), fixed = TRUE))))
}
