# R/utils_story.R
# Animated "story" architecture diagrams (guide: docs/GUIDE_animated_story_diagrams.md).
#
# Three layers, in this order of importance:
#   1. Truth:  the design's components and connections (diagrams/*.txt, @component / @connection blocks)
#   2. Story:  scenes (@scene blocks) that refer to those ids and links only
#   3. Motion: one fixed engine (www/story/story.js) that plays each move the same way every time
# The text is written as data; the app checks it (story_plan) and the engine plays it. The model and the text never
# set positions, timings or numbers: the layout comes from the columns and rows given, and timings from the engine.
#
# Diagrams show still by default; "Animate" opens the player (Play / Pause / Restart, speed 0.25x-2x, scene list,
# legend, the app's notes, Wide or LinkedIn 4:5 frame, Record video).

STORY_DIR <- normalizePath("diagrams", mustWork = FALSE)
STORY_MOVES <- c("build", "flow", "spotlight", "overload", "scale", "drill", "swap", "result")
STORY_LINK_TYPES <- c("data", "sync", "uses", "control", "event", "async", "feedback", "creates")
STORY_TWO_WAY <- c("data", "sync", "uses")
STORY_EDGE <- c(data = "#2C3E50", sync = "#2C3E50", uses = "#2C3E50", control = "#8E44AD", event = "#E67E22", async = "#E67E22",
                feedback = "#C0392B", creates = "#1E8449")
STORY_EDGE_LABEL <- c(data = "data / sync", sync = "data / sync", uses = "data / sync", control = "control", event = "event / async",
                      async = "event / async", feedback = "feedback", creates = "creates")
STORY_KIND <- list(
  sensor = c(fill = "#EAF2FB", stroke = "#2E86C1", label = "Sensor"),
  edge = c(fill = "#EEF7E2", stroke = "#5E9400", label = "Edge (Jetson)"),
  hub = c(fill = "#E3F4F1", stroke = "#0E8C7A", label = "Hub / service"),
  client = c(fill = "#F3EAF6", stroke = "#7D3C98", label = "Client"),
  store = c(fill = "#FDF2E3", stroke = "#B9770E", label = "Store"),
  external = c(fill = "#F2F3F4", stroke = "#566573", label = "External"),
  drone = c(fill = "#FDEDEC", stroke = "#C0392B", label = "Drone"),
  person = c(fill = "#FEF9E7", stroke = "#B7950B", label = "People"))
STORY_DEFAULT_CAPTION <- c(build = "The parts, in the order data reaches them", flow = "A typical message travelling through",
                           spotlight = "The part that matters here", overload = "Where it breaks under load", scale = "More copies share the load",
                           drill = "What is inside", swap = "A better technology for this part", result = "The whole system working together")
STORY_NODE_W <- 196; STORY_NODE_H <- 72; STORY_COL <- 306; STORY_ROW <- 108; STORY_PAD <- 34
STORY_MAX_SCENES <- 14

# which tab shows which diagram under it ("How it works"); the Overview > How it works tab shows them all
STORY_FOR_MODULE <- list(alerts = "alert", sapient_check = "sapient", evidence_log = "evidence", jetson_health = "jetson",
                         ai_training = "training", drone_control = "drone", quest_xr = "quest", fusion_lab = "fusion", metrics = "metrics",
                         live_status = "system")

# ---- text <-> design ----------------------------------------------------------------------------------------

story_parse <- function(text) {
  lines <- unlist(strsplit(paste(text, collapse = "\n"), "\n", fixed = TRUE))
  blocks <- list(); cur <- NULL
  for (ln in lines) {
    l <- trimws(ln)
    if (!nzchar(l) || startsWith(l, "#")) next
    if (startsWith(l, "@")) { if (!is.null(cur)) blocks[[length(blocks) + 1]] <- cur; cur <- list(.type = sub("^@", "", l)); next }
    if (is.null(cur)) next
    k <- regexpr(":", l, fixed = TRUE)
    if (k < 1) next
    cur[[trimws(substr(l, 1, k - 1))]] <- trimws(substr(l, k + 1, nchar(l)))
  }
  if (!is.null(cur)) blocks[[length(blocks) + 1]] <- cur
  typ <- vapply(blocks, `[[`, "", ".type")
  meta <- if (any(typ == "diagram")) blocks[[which(typ == "diagram")[1]]] else list()
  comp <- blocks[typ == "component"]; conn <- blocks[typ == "connection"]; steps <- blocks[typ == "step"]; scenes <- blocks[typ == "scene"]
  na <- function(v) if (is.null(v) || toupper(v) %in% c("", "N/A", "NA")) "" else v
  list(
    id = meta$id %||% "diagram", title = meta$title %||% "", subtitle = meta$subtitle %||% "", where = meta$where %||% "",
    components = data.frame(id = vapply(comp, function(b) b$id %||% "", ""), name = vapply(comp, function(b) b$name %||% b$id %||% "", ""),
                            tech = vapply(comp, function(b) na(b$tech), ""), kind = vapply(comp, function(b) b$kind %||% "hub", ""),
                            col = vapply(comp, function(b) as.numeric(b$col %||% NA), 0), row = vapply(comp, function(b) as.numeric(b$row %||% NA), 0),
                            stringsAsFactors = FALSE),
    connections = data.frame(from = vapply(conn, function(b) b$from %||% "", ""), to = vapply(conn, function(b) b$to %||% "", ""),
                             type = vapply(conn, function(b) tolower(b$type %||% "data"), ""), label = vapply(conn, function(b) na(b$label), ""),
                             stringsAsFactors = FALSE),
    steps = lapply(steps, function(b) list(order = as.numeric(b$order %||% NA), title = b$title %||% "", components = na(b$components))),
    scenes = lapply(scenes, function(b) list(order = as.numeric(b$order %||% NA), move = tolower(b$move %||% ""), caption = na(b$caption),
                                             components = na(b$components), flow = na(b$flow), packet = na(b$packet), detail = na(b$detail))))
}

story_to_text <- function(d) {
  v <- function(x) if (is.null(x) || !nzchar(x)) "N/A" else x
  out <- c("@diagram", paste0("id: ", d$id), paste0("title: ", d$title), paste0("subtitle: ", d$subtitle), paste0("where: ", d$where), "")
  for (i in seq_len(nrow(d$components))) {
    c0 <- d$components[i, ]
    out <- c(out, "@component", paste0("id: ", c0$id), paste0("name: ", c0$name), paste0("tech: ", v(c0$tech)), paste0("kind: ", c0$kind),
             paste0("col: ", c0$col), paste0("row: ", c0$row), "")
  }
  for (i in seq_len(nrow(d$connections))) {
    c0 <- d$connections[i, ]
    out <- c(out, "@connection", paste0("from: ", c0$from), paste0("to: ", c0$to), paste0("type: ", c0$type), paste0("label: ", v(c0$label)), "")
  }
  for (s in d$steps) out <- c(out, "@step", paste0("order: ", s$order), paste0("title: ", s$title), paste0("components: ", v(s$components)), "")
  for (s in d$scenes) out <- c(out, "@scene", paste0("order: ", s$order), paste0("move: ", s$move), paste0("caption: ", v(s$caption)),
                               paste0("components: ", v(s$components)), paste0("flow: ", v(s$flow)), paste0("packet: ", v(s$packet)),
                               paste0("detail: ", v(s$detail)), "")
  paste(out, collapse = "\n")
}

story_load <- function(id) {
  f <- file.path(STORY_DIR, paste0(id, ".txt"))
  if (!file.exists(f)) return(NULL)
  story_parse(readLines(f, warn = FALSE, encoding = "UTF-8"))
}
story_ids <- function() sub("\\.txt$", "", sort(list.files(STORY_DIR, pattern = "\\.txt$")))

# ---- truth checks and build order ---------------------------------------------------------------------------

story_check <- function(d) {
  p <- character()
  ids <- d$components$id
  if (anyDuplicated(ids)) p <- c(p, paste("Duplicate component ids:", paste(unique(ids[duplicated(ids)]), collapse = ", ")))
  bad <- setdiff(c(d$connections$from, d$connections$to), ids)
  if (length(bad)) p <- c(p, paste("Connections name unknown components:", paste(unique(bad), collapse = ", ")))
  bt <- setdiff(d$connections$type, STORY_LINK_TYPES)
  if (length(bt)) p <- c(p, paste("Unknown link types:", paste(bt, collapse = ", ")))
  if (any(is.na(d$components$col) | is.na(d$components$row))) p <- c(p, "Every component needs col and row")
  pos <- paste(d$components$col, d$components$row)
  if (anyDuplicated(pos)) p <- c(p, paste("Two components in the same place:", paste(d$components$id[duplicated(pos) | duplicated(pos, fromLast = TRUE)], collapse = ", ")))
  p
}

# Sources (no incoming link) first, then breadth-first along links, ignoring feedback links.
story_build_order <- function(d) {
  ids <- d$components$id
  e <- d$connections[d$connections$type != "feedback" & d$connections$from %in% ids & d$connections$to %in% ids, , drop = FALSE]
  indeg <- vapply(ids, function(i) sum(e$to == i), 0)
  q <- ids[indeg == 0]; if (!length(q)) q <- ids[1]
  seen <- character()
  while (length(q)) {
    n <- q[1]; q <- q[-1]
    if (n %in% seen) next
    seen <- c(seen, n)
    nxt <- e$to[e$from == n]
    q <- c(q, nxt[!nxt %in% seen])
  }
  c(seen, setdiff(ids, seen))
}

# ---- layout and the still SVG ---------------------------------------------------------------------------------

story_layout <- function(d) {
  c0 <- d$components
  c0$x <- STORY_PAD + c0$col * STORY_COL
  c0$y <- STORY_PAD + 24 + c0$row * STORY_ROW
  W <- STORY_PAD * 2 + max(c0$col) * STORY_COL + STORY_NODE_W
  H <- STORY_PAD * 2 + 24 + max(c0$row) * STORY_ROW + STORY_NODE_H + 46
  list(nodes = c0, W = W, H = H)
}

.bez <- function(p0, p1, p2, p3, t) (1 - t)^3 * p0 + 3 * (1 - t)^2 * t * p1 + 3 * (1 - t) * t^2 * p2 + t^3 * p3

story_link_geometry <- function(lay, conn) {
  n <- lay$nodes; w <- STORY_NODE_W; h <- STORY_NODE_H
  out <- vector("list", nrow(conn))
  for (i in seq_len(nrow(conn))) {
    a <- n[n$id == conn$from[i], ]; b <- n[n$id == conn$to[i], ]
    pair <- which((conn$from == conn$from[i] & conn$to == conn$to[i]) | (conn$from == conn$to[i] & conn$to == conn$from[i]))
    off <- if (length(pair) > 1) (match(i, pair) - (length(pair) + 1) / 2) * 14 else 0
    if (b$col > a$col) {
      x1 <- a$x + w; y1 <- a$y + h / 2 + off; x2 <- b$x; y2 <- b$y + h / 2 + off
      dx <- (x2 - x1) / 2; P <- c(x1, y1, x1 + dx, y1, x2 - dx, y2, x2, y2)
    } else if (b$col == a$col) {
      down <- b$row > a$row
      x1 <- a$x + w / 2 + off; x2 <- b$x + w / 2 + off
      y1 <- if (down) a$y + h else a$y; y2 <- if (down) b$y else b$y + h
      dy <- (y2 - y1) / 2; P <- c(x1, y1, x1, y1 + dy, x2, y2 - dy, x2, y2)
    } else if (a$col - b$col == 1) {
      # one column back: straight across the gap, from the left side to the right side
      x1 <- a$x; y1 <- a$y + h / 2 + off; x2 <- b$x + w; y2 <- b$y + h / 2 + off
      dx <- (x1 - x2) / 2; P <- c(x1, y1, x1 - dx, y1, x2 + dx, y2, x2, y2)
    } else {
      # further back: below the whole diagram, so it never crosses a block
      floor_y <- max(n$y) + h + 26 + 8 * (i %% 3)
      x1 <- a$x + w / 2 + off; y1 <- a$y + h; x2 <- b$x + w / 2 + off; y2 <- b$y + h
      P <- c(x1, y1, x1, floor_y + 18, x2, floor_y + 18, x2, y2)
    }
    mx <- .bez(P[1], P[3], P[5], P[7], 0.5); my <- .bez(P[2], P[4], P[6], P[8], 0.5)
    out[[i]] <- list(d = sprintf("M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f", P[1], P[2], P[3], P[4], P[5], P[6], P[7], P[8]), mx = mx, my = my)
  }
  out
}

.esc <- function(s) { s <- gsub("&", "&amp;", s, fixed = TRUE); s <- gsub("<", "&lt;", s, fixed = TRUE); s <- gsub(">", "&gt;", s, fixed = TRUE); gsub("\"", "&quot;", s, fixed = TRUE) }
.clip <- function(s, n) if (nchar(s) > n) paste0(substr(s, 1, n - 1), "\u2026") else s

story_svg <- function(d, dom_id) {
  lay <- story_layout(d); g <- story_link_geometry(lay, d$connections)
  types <- unique(d$connections$type)
  defs <- paste0(vapply(names(STORY_EDGE), function(t) sprintf('<marker id="%s-arr-%s" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="%s"/></marker>', dom_id, t, STORY_EDGE[[t]]), ""), collapse = "")
  links <- vapply(seq_len(nrow(d$connections)), function(i) {
    c0 <- d$connections[i, ]; col <- STORY_EDGE[[c0$type]]
    dash <- if (c0$type %in% c("event", "async")) ' stroke-dasharray="7 5"' else if (c0$type == "feedback") ' stroke-dasharray="3 4"' else ""
    lab <- if (nzchar(c0$label)) sprintf('<g class="ag-lab"><rect x="%.1f" y="%.1f" width="%d" height="18" rx="4" fill="#FFFFFF" fill-opacity="0.92"/><text x="%.1f" y="%.1f" font-size="11" text-anchor="middle" fill="%s" font-family="system-ui, sans-serif">%s</text></g>',
                                          g[[i]]$mx - nchar(c0$label) * 3.1 - 6, g[[i]]$my - 9, round(nchar(c0$label) * 6.2 + 12), g[[i]]$mx, g[[i]]$my + 4, col, .esc(c0$label)) else ""
    sprintf('<g data-link="%d" data-from="%s" data-to="%s" data-type="%s"><path d="%s" fill="none" stroke="%s" stroke-width="2.2"%s marker-end="url(#%s-arr-%s)"/>%s</g>',
            i - 1, c0$from, c0$to, c0$type, g[[i]]$d, col, dash, dom_id, c0$type, lab)
  }, "")
  n <- lay$nodes
  nodes <- vapply(seq_len(nrow(n)), function(i) {
    k <- STORY_KIND[[n$kind[i]]] %||% STORY_KIND$hub
    tech <- .clip(n$tech[i], 34)
    sprintf('<g data-node="%s" transform="translate(%.0f,%.0f)"><g class="ag-in"><rect width="%d" height="%d" rx="10" fill="%s" stroke="%s" stroke-width="2"/><rect width="7" height="%d" rx="3" fill="%s"/><text x="16" y="28" font-size="14.5" font-weight="700" fill="#17202A" font-family="system-ui, sans-serif">%s</text><text x="16" y="50" font-size="11.5" fill="#566573" font-family="system-ui, sans-serif" class="ag-tech">%s</text></g></g>',
            n$id[i], n$x[i], n$y[i], STORY_NODE_W, STORY_NODE_H, k[["fill"]], k[["stroke"]], STORY_NODE_H, k[["stroke"]], .esc(.clip(n$name[i], 24)), .esc(tech))
  }, "")
  sprintf('<svg xmlns="http://www.w3.org/2000/svg" class="ag-story-svg" viewBox="0 0 %d %d" width="100%%" preserveAspectRatio="xMidYMid meet" role="img" aria-label="%s"><defs>%s</defs><rect width="%d" height="%d" fill="#FFFFFF"/><g class="ag-links">%s</g><g class="ag-nodes">%s</g></svg>',
          lay$W, lay$H, .esc(d$title), defs, lay$W, lay$H, paste(links, collapse = ""), paste(nodes, collapse = ""))
}

# ---- the story plan (validation, guide section 5) --------------------------------------------------------------

.ids <- function(s) { if (!nzchar(s)) return(character()); trimws(unlist(strsplit(s, ","))) }
.words <- function(s) length(strsplit(trimws(s), "\\s+")[[1]])
.cap <- function(s, n = 16) { w <- strsplit(trimws(s), "\\s+")[[1]]; if (length(w) > n) paste(c(w[1:n]), collapse = " ") else s }

# hop finder: a direct link; a reply along a two-way link; or the shortest existing path (max 4 hops)
.hops_between <- function(d, a, b) {
  cn <- d$connections
  i <- which(cn$from == a & cn$to == b)
  if (length(i)) return(list(list(from = a, to = b, rev = FALSE, link = i[1] - 1)))
  i <- which(cn$from == b & cn$to == a & cn$type %in% STORY_TWO_WAY)
  if (length(i)) return(list(list(from = a, to = b, rev = TRUE, link = i[1] - 1)))
  # breadth-first over forward links and two-way replies
  prev <- list(); q <- a; seen <- a; depth <- setNames(0, a)
  while (length(q)) {
    n <- q[1]; q <- q[-1]
    if (depth[[n]] >= 4) next
    fw <- which(cn$from == n); bw <- which(cn$to == n & cn$type %in% STORY_TWO_WAY)
    cand <- c(lapply(fw, function(k) list(to = cn$to[k], rev = FALSE, link = k - 1)), lapply(bw, function(k) list(to = cn$from[k], rev = TRUE, link = k - 1)))
    for (c0 in cand) {
      if (c0$to %in% seen) next
      seen <- c(seen, c0$to); depth[[c0$to]] <- depth[[n]] + 1; prev[[c0$to]] <- list(from = n, rev = c0$rev, link = c0$link); q <- c(q, c0$to)
      if (c0$to == b) {
        path <- list(); cur <- b
        while (cur != a) { p <- prev[[cur]]; path <- c(list(list(from = p$from, to = cur, rev = p$rev, link = p$link)), path); cur <- p$from }
        return(path)
      }
    }
  }
  NULL
}

story_default_scenes <- function(d) {
  sc <- list(list(order = 1, move = "build", caption = "", components = "", flow = "", packet = "", detail = ""))
  for (s in d$steps) {
    ids <- .ids(s$components)
    inner <- d$connections$from %in% ids & d$connections$to %in% ids
    sc[[length(sc) + 1]] <- list(order = length(sc) + 1, move = if (any(inner)) "flow" else "spotlight", caption = s$title, components = s$components,
                                 flow = "", packet = "", detail = "")
  }
  sc[[length(sc) + 1]] <- list(order = length(sc) + 1, move = "result", caption = "", components = "", flow = "", packet = "", detail = "")
  sc
}

story_plan <- function(d) {
  notes <- character()
  ids <- d$components$id; cn <- d$connections
  labels <- setNames(as.list(d$components$name), ids)
  sc <- d$scenes
  if (!length(sc)) { sc <- story_default_scenes(d); notes <- c(notes, "No scenes in the design: the app made the default story (build, one flow per step, result).") }
  ord <- vapply(sc, function(s) if (is.na(s$order)) Inf else s$order, 0)
  sc <- sc[order(ord, seq_along(sc))]
  if (!identical(sc[[1]]$move, "build")) { sc <- c(list(list(order = 0, move = "build", caption = "", components = "", flow = "", packet = "", detail = "")), sc); notes <- c(notes, "The story did not start with build: the app added one.") }
  if (!identical(sc[[length(sc)]]$move, "result")) { sc <- c(sc, list(list(order = 99, move = "result", caption = "", components = "", flow = "", packet = "", detail = ""))); notes <- c(notes, "The story did not end with result: the app added one.") }
  if (length(sc) > STORY_MAX_SCENES) { notes <- c(notes, sprintf("%d scenes: kept the first %d and the result.", length(sc), STORY_MAX_SCENES - 1)); sc <- c(sc[1:(STORY_MAX_SCENES - 1)], sc[length(sc)]) }
  out <- list(); last_overload <- NULL
  for (k in seq_along(sc)) {
    s <- sc[[k]]; n <- k
    mv <- s$move
    if (!mv %in% STORY_MOVES) { notes <- c(notes, sprintf("Scene %d: unknown move '%s', shown as a spotlight.", n, mv)); mv <- "spotlight" }
    comps <- .ids(s$components)
    bad <- setdiff(comps, ids)
    if (length(bad)) { notes <- c(notes, sprintf("Scene %d: unknown ids dropped: %s.", n, paste(bad, collapse = ", "))); comps <- intersect(comps, ids) }
    hops <- list()
    fl <- if (nzchar(s$flow)) trimws(unlist(strsplit(s$flow, ">", fixed = TRUE))) else character()
    if (length(fl)) {
      badf <- setdiff(fl, ids)
      if (length(badf)) { notes <- c(notes, sprintf("Scene %d: unknown ids dropped from the flow: %s.", n, paste(badf, collapse = ", "))); fl <- fl[fl %in% ids] }
      if (length(fl) >= 2) for (j in seq_len(length(fl) - 1)) {
        a <- fl[j]; b <- fl[j + 1]
        h <- .hops_between(d, a, b)
        if (is.null(h)) notes <- c(notes, sprintf("Scene %d: no link from %s to %s (or a path of up to 4 links): hop dropped.", n, a, b))
        else {
          if (length(h) > 1 || isTRUE(h[[1]]$rev)) notes <- c(notes, sprintf("Scene %d: %s to %s has no direct link: %s.", n, a, b,
                                                                             if (length(h) > 1) sprintf("re-routed along %d existing links", length(h)) else "shown as a reply on the two-way link"))
          hops <- c(hops, h)
        }
      }
    } else if (mv %in% c("flow", "overload") && length(comps) >= 2) {
      inner <- which(cn$from %in% comps & cn$to %in% comps & cn$type != "feedback")
      hops <- lapply(inner, function(i) list(from = cn$from[i], to = cn$to[i], rev = FALSE, link = i - 1))
    }
    if (mv == "flow" && !length(hops)) { notes <- c(notes, sprintf("Scene %d: a flow with no links to follow, shown as a spotlight.", n)); mv <- "spotlight" }
    if (!length(comps)) comps <- unique(c(vapply(hops, `[[`, "", "from"), vapply(hops, `[[`, "", "to")))
    item <- list(n = n, move = mv, caption = .cap(if (nzchar(s$caption)) s$caption else STORY_DEFAULT_CAPTION[[mv]]), detail = s$detail,
                 components = as.list(comps), hops = hops, packet = s$packet)
    if (mv == "overload") {
      tgt <- if (length(hops)) hops[[length(hops)]]$to else comps[1]
      if (is.null(tgt) || is.na(tgt)) { notes <- c(notes, sprintf("Scene %d: overload with no block, shown as a spotlight.", n)); item$move <- "spotlight" }
      else { item$target <- tgt; if (!nzchar(item$detail)) item$detail <- "queue builds up"; last_overload <- tgt }
    }
    if (mv == "scale") {
      tgt <- comps[1] %||% NA
      if (is.null(last_overload) || is.na(tgt) || !identical(tgt, last_overload)) {
        notes <- c(notes, sprintf("Scene %d: scale must follow an overload on the same block, shown as a spotlight.", n)); item$move <- "spotlight"
      } else {
        cp <- suppressWarnings(as.integer(s$detail)); if (is.na(cp)) cp <- 3L
        if (cp < 2 || cp > 4) notes <- c(notes, sprintf("Scene %d: %d copies clamped to 2-4.", n, cp))
        item$target <- tgt; item$copies <- max(2L, min(4L, cp)); item$detail <- ""
      }
      last_overload <- NULL
    }
    if (mv == "drill") {
      tgt <- comps[1] %||% NA
      parts <- if (nzchar(s$detail)) trimws(unlist(strsplit(s$detail, ";", fixed = TRUE))) else trimws(unlist(strsplit(d$components$tech[match(tgt, ids)] %||% "", "[,;]")))
      parts <- parts[nzchar(parts)]
      if (is.na(tgt) || length(parts) < 2) { notes <- c(notes, sprintf("Scene %d: drill needs 2-5 inner parts, shown as a spotlight.", n)); item$move <- "spotlight" }
      else { if (length(parts) > 5) notes <- c(notes, sprintf("Scene %d: kept the first 5 inner parts.", n)); item$target <- tgt; item$parts <- as.list(utils::head(parts, 5)); item$detail <- "" }
    }
    if (mv == "swap") {
      tgt <- comps[1] %||% NA
      if (is.na(tgt) || !nzchar(s$detail)) { notes <- c(notes, sprintf("Scene %d: swap needs the block and the new technology, shown as a spotlight.", n)); item$move <- "spotlight" }
      else { item$target <- tgt; item$tech <- s$detail; item$detail <- "" }
    }
    if (item$move == "spotlight" && !length(item$components)) item$components <- as.list(ids)
    item$hold_ms <- 900 + 55 * .words(item$caption)
    out[[length(out) + 1]] <- item
  }
  bo <- story_build_order(d)
  link_order <- order(pmax(match(cn$from, bo), match(cn$to, bo)), seq_len(nrow(cn))) - 1
  list(id = d$id, title = d$title, subtitle = d$subtitle, scenes = out, notes = as.list(unique(notes)), build_order = as.list(bo),
       link_order = as.list(link_order), labels = labels, tech = setNames(as.list(d$components$tech), ids),
       types = as.list(unique(STORY_EDGE_LABEL[unique(cn$type)])), colours = as.list(STORY_EDGE),
       kinds = lapply(STORY_KIND[unique(d$components$kind)], function(k) as.list(k)))
}

# ---- UI: a still diagram with an optional player ---------------------------------------------------------------

story_deps <- function() htmltools::htmlDependency("ag-story", "1.0.0", src = c(file = normalizePath("www/story", mustWork = FALSE)),
                                                    script = "story.js", stylesheet = "story.css", all_files = FALSE)

story_box <- function(id, diagram_id, title = NULL, collapsed = FALSE, open_note = TRUE) {
  d <- story_load(diagram_id)
  if (is.null(d)) return(NULL)
  dom <- paste0(gsub("[^A-Za-z0-9_-]", "_", id), "-story-", diagram_id)
  plan <- story_plan(d)
  js <- jsonlite::toJSON(plan, auto_unbox = TRUE, null = "null", digits = NA)
  tagList(story_deps(),
    section_box(title %||% paste("How it works:", d$title), icon_name = "project-diagram", collapsible = TRUE, collapsed = collapsed,
      div(class = "ag-story", id = dom, `data-diagram` = diagram_id,
          if (nzchar(d$subtitle)) p(class = "ag-story-sub", d$subtitle),
          div(class = "ag-story-still", HTML(story_svg(d, dom))),
          div(class = "ag-story-legend-still", HTML(story_legend_html(plan))),
          tags$button(type = "button", class = "btn btn-default ag-story-animate", icon("play-circle"), " Animate"),
          tags$script(type = "application/json", class = "ag-story-plan", HTML(gsub("</", "<\\/", js, fixed = TRUE))))))
}

story_legend_html <- function(plan) {
  types <- unlist(plan$types)
  col <- c("data / sync" = "#2C3E50", "control" = "#8E44AD", "event / async" = "#E67E22", "feedback" = "#C0392B", "creates" = "#1E8449")
  paste0('<span class="ag-story-key">Links:</span>', paste(vapply(types, function(t) sprintf('<span class="ag-story-chip"><i style="background:%s"></i>%s</span>', col[[t]], t), ""), collapse = ""),
         '<span class="ag-story-key">Blocks:</span>', paste(vapply(plan$kinds, function(k) sprintf('<span class="ag-story-chip"><i style="background:%s"></i>%s</span>', k$stroke, k$label), ""), collapse = ""))
}
