# R/utils_story.R
# ===============================================================================
# Animated "story" architecture diagrams (Atera guide: truth -> story -> motion)
#
#   1. Truth  : @component / @connection blocks (the technical design)
#   2. Story  : @scene blocks, one move each, referencing those ids only
#   3. Motion : www/js/td_story.js plays the validated plan on one clock
#
# The app (not the model) decides positions, timings and numbers. Every change
# the validator makes is recorded as a note and shown under the player.
# ===============================================================================

TD_MOVES <- c("build", "flow", "spotlight", "overload", "scale", "drill", "swap", "result")
TD_LINK_TYPES <- c("data", "sync", "uses", "control", "event", "async", "feedback", "creates")
TD_TWO_WAY <- c("sync", "data", "uses")
TD_EDGE_STYLE <- c(data = "#2C3E50", sync = "#2C3E50", uses = "#2C3E50", control = "#8E44AD",
                   event = "#E67E22", async = "#E67E22", feedback = "#C0392B", creates = "#1E8449")
TD_DEFAULT_CAPTION <- c(build = "These are the parts and how they connect",
                        flow = "A typical request moves through the system",
                        spotlight = "This is the part that matters here",
                        overload = "Under load, work starts to queue here",
                        scale = "Adding capacity drains the queue",
                        drill = "Inside this block, several parts do the work",
                        swap = "A better technology takes its place",
                        result = "The design now works end to end")
TD_MAX_SCENES <- 14

# -- Parse the plain-text block format --------------------------------------------
parse_td_story <- function(txt) {
  lines <- strsplit(txt, "\n", fixed = TRUE)[[1]]
  blocks <- list(); cur <- NULL
  for (ln in lines) {
    l <- trimws(ln)
    if (!nzchar(l) || startsWith(l, "#")) next
    if (startsWith(l, "@")) {
      if (!is.null(cur)) blocks[[length(blocks) + 1]] <- cur
      cur <- list(.type = tolower(sub("^@", "", l)))
    } else if (!is.null(cur) && grepl(":", l, fixed = TRUE)) {
      k <- tolower(trimws(sub(":.*$", "", l))); v <- trimws(sub("^[^:]*:", "", l))
      cur[[k]] <- v
    }
  }
  if (!is.null(cur)) blocks[[length(blocks) + 1]] <- cur
  get <- function(type) Filter(function(b) b$.type == type, blocks)
  design <- get("design")
  comps <- get("component"); conns <- get("connection"); scenes <- get("scene")
  list(
    title = if (length(design)) design[[1]]$title %||% "Story" else "Story",
    subtitle = if (length(design)) design[[1]]$subtitle %||% "" else "",
    components = data.frame(id = vapply(comps, function(b) b$id, ""), name = vapply(comps, function(b) b$name %||% b$id, ""),
                            tech = vapply(comps, function(b) b$tech %||% "", ""), stringsAsFactors = FALSE),
    connections = data.frame(from = vapply(conns, function(b) b$from, ""), to = vapply(conns, function(b) b$to, ""),
                             type = vapply(conns, function(b) tolower(b$type %||% "data"), ""),
                             label = vapply(conns, function(b) b$label %||% "", ""), stringsAsFactors = FALSE),
    scenes = scenes)
}

# Text round trip (design + scenes back to blocks)
td_story_to_text <- function(d) {
  out <- c("@design", paste0("title: ", d$title), paste0("subtitle: ", d$subtitle), "")
  for (i in seq_len(nrow(d$components))) out <- c(out, "@component", paste0("id: ", d$components$id[i]),
    paste0("name: ", d$components$name[i]), paste0("tech: ", d$components$tech[i]), "")
  for (i in seq_len(nrow(d$connections))) out <- c(out, "@connection", paste0("from: ", d$connections$from[i]),
    paste0("to: ", d$connections$to[i]), paste0("type: ", d$connections$type[i]), paste0("label: ", d$connections$label[i]), "")
  for (s in d$scenes) { out <- c(out, "@scene"); for (k in setdiff(names(s), ".type")) out <- c(out, paste0(k, ": ", s[[k]])); out <- c(out, "") }
  paste(out, collapse = "\n")
}

# -- Build order: sources first, then breadth-first, ignoring feedback links ------
td_build_order <- function(d) {
  ids <- d$components$id
  cn <- d$connections[d$connections$type != "feedback", ]
  inc <- table(factor(cn$to, levels = ids))
  q <- ids[inc == 0]; if (!length(q)) q <- ids[1]
  seen <- q; depth <- setNames(rep(0L, length(q)), q); i <- 1
  while (i <= length(q)) {
    u <- q[i]; nx <- cn$to[cn$from == u]
    for (v in nx) if (!(v %in% seen)) { seen <- c(seen, v); q <- c(q, v); depth[v] <- depth[u] + 1L }
    i <- i + 1
  }
  rest <- setdiff(ids, seen)
  if (length(rest)) { depth[rest] <- 0L; seen <- c(seen, rest) }
  list(order = seen, depth = depth[ids])
}

# shortest directed path a -> b, max 4 hops
td_shortest <- function(cn, a, b, max_hops = 4) {
  frontier <- list(c(a))
  for (k in seq_len(max_hops)) {
    nxt <- list()
    for (p in frontier) {
      for (v in cn$to[cn$from == tail(p, 1)]) {
        if (v %in% p) next
        np <- c(p, v)
        if (v == b) return(np)
        nxt[[length(nxt) + 1]] <- np
      }
    }
    frontier <- nxt; if (!length(frontier)) break
  }
  NULL
}

# -- Validate and plan the story --------------------------------------------------
td_story_plan <- function(d) {
  notes <- character(0)
  ids <- d$components$id; cn <- d$connections
  bo <- td_build_order(d)
  link_id <- function(f, t) which(cn$from == f & cn$to == t)[1]
  split_ids <- function(x, what, sc) {
    if (is.null(x) || toupper(x) %in% c("", "N/A", "NA")) return(character(0))
    v <- trimws(strsplit(x, ",", fixed = TRUE)[[1]]); bad <- setdiff(v, ids)
    if (length(bad)) notes <<- c(notes, sprintf("Scene %s: unknown id(s) %s dropped from %s.", sc, paste(bad, collapse = ", "), what))
    intersect(v, ids)
  }
  sc <- d$scenes
  ord <- suppressWarnings(as.numeric(vapply(sc, function(s) s$order %||% NA_character_, "")))
  if (length(sc)) sc <- sc[order(ifelse(is.na(ord), seq_along(sc), ord))]
  if (length(sc) > TD_MAX_SCENES) { notes <- c(notes, sprintf("Story cut to %d scenes.", TD_MAX_SCENES)); sc <- sc[seq_len(TD_MAX_SCENES)] }
  out <- list(); prev <- NULL
  for (k in seq_along(sc)) {
    s <- sc[[k]]; lab <- k
    mv <- tolower(s$move %||% "spotlight")
    if (!(mv %in% TD_MOVES)) { notes <- c(notes, sprintf("Scene %d: unknown move '%s' shown as a spotlight.", lab, mv)); mv <- "spotlight" }
    comps <- split_ids(s$components, "components", lab)
    hops <- list()
    if (!is.null(s$flow) && !(toupper(s$flow) %in% c("", "N/A"))) {
      path <- trimws(strsplit(s$flow, ">", fixed = TRUE)[[1]]); bad <- setdiff(path, ids)
      if (length(bad)) notes <- c(notes, sprintf("Scene %d: unknown id(s) %s dropped from the flow.", lab, paste(bad, collapse = ", ")))
      path <- path[path %in% ids]
      if (length(path) >= 2) for (j in 2:length(path)) {
        a <- path[j - 1]; b <- path[j]; li <- link_id(a, b)
        if (!is.na(li)) { hops[[length(hops) + 1]] <- list(from = a, to = b, rev = FALSE, link = li - 1) ; next }
        lr <- link_id(b, a)
        if (!is.na(lr) && cn$type[lr] %in% TD_TWO_WAY) { hops[[length(hops) + 1]] <- list(from = a, to = b, rev = TRUE, link = lr - 1); next }
        sp <- td_shortest(cn, a, b)
        if (!is.null(sp)) {
          notes <- c(notes, sprintf("Scene %d: no link %s > %s; re-routed via %s.", lab, a, b, paste(sp, collapse = " > ")))
          for (q in 2:length(sp)) hops[[length(hops) + 1]] <- list(from = sp[q - 1], to = sp[q], rev = FALSE, link = link_id(sp[q - 1], sp[q]) - 1)
        } else notes <- c(notes, sprintf("Scene %d: no route from %s to %s within 4 hops; hop dropped.", lab, a, b))
      }
    } else if (mv %in% c("flow", "overload") && length(comps) >= 2) {
      li <- which(cn$from %in% comps & cn$to %in% comps)
      for (x in li) hops[[length(hops) + 1]] <- list(from = cn$from[x], to = cn$to[x], rev = FALSE, link = x - 1)
    }
    involved <- unique(c(comps, unlist(lapply(hops, function(h) c(h$from, h$to)))))
    detail <- s$detail %||% ""
    scene <- list(move = mv, caption = s$caption %||% "", ids = involved, hops = hops, packet = if (is.null(s$packet) || toupper(s$packet) == "N/A") "" else s$packet, detail = "")
    if (mv == "flow" && !length(hops)) { notes <- c(notes, sprintf("Scene %d: flow has no valid hops; shown as a spotlight.", lab)); scene$move <- mv <- "spotlight" }
    if (mv == "overload") {
      tgt <- if (length(hops)) hops[[length(hops)]]$to else comps[1]
      if (is.na(tgt %||% NA)) { notes <- c(notes, sprintf("Scene %d: overload has no target; shown as a spotlight.", lab)); scene$move <- mv <- "spotlight" }
      else { scene$target <- tgt; scene$detail <- if (nzchar(detail)) detail else "Work queues up" }
    }
    if (mv == "scale") {
      tgt <- comps[1] %||% NA
      if (is.null(prev) || prev$move != "overload" || is.na(tgt) || prev$target != tgt) {
        notes <- c(notes, sprintf("Scene %d: scale must follow an overload on the same block; shown as a spotlight.", lab)); scene$move <- mv <- "spotlight"
      } else {
        n <- suppressWarnings(as.integer(detail)); if (is.na(n)) n <- 3L
        if (n < 2 || n > 4) notes <- c(notes, sprintf("Scene %d: scale copies clamped to 2-4.", lab))
        scene$target <- tgt; scene$copies <- max(2L, min(4L, n)); scene$detail <- paste0("\u00d7", scene$copies)
      }
    }
    if (mv == "drill") {
      tgt <- comps[1] %||% NA
      parts <- trimws(strsplit(detail, ";", fixed = TRUE)[[1]]); parts <- parts[nzchar(parts)]
      if (length(parts) < 2 && !is.na(tgt)) { parts <- trimws(strsplit(d$components$tech[d$components$id == tgt], "[,/+]")[[1]]); parts <- parts[nzchar(parts)] }
      if (is.na(tgt) || length(parts) < 2) { notes <- c(notes, sprintf("Scene %d: drill needs 2-5 inner parts; shown as a spotlight.", lab)); scene$move <- mv <- "spotlight" }
      else { if (length(parts) > 5) notes <- c(notes, sprintf("Scene %d: drill limited to 5 parts.", lab)); scene$target <- tgt; scene$parts <- head(parts, 5) }
    }
    if (mv == "swap") {
      tgt <- comps[1] %||% NA
      if (is.na(tgt) || !nzchar(detail)) { notes <- c(notes, sprintf("Scene %d: swap needs a block and the new technology; shown as a spotlight.", lab)); scene$move <- mv <- "spotlight" }
      else { scene$target <- tgt; scene$tech <- detail; scene$detail <- paste("Now:", detail) }
    }
    if (mv == "result") scene$detail <- if (nzchar(detail)) detail else "Works end to end"
    if (mv == "build") scene$ids <- if (length(comps)) bo$order[bo$order %in% comps] else bo$order
    if (mv == "spotlight" && !length(scene$ids)) scene$ids <- comps
    w <- strsplit(trimws(scene$caption), "\\s+")[[1]]; w <- w[nzchar(w)]
    if (!length(w)) scene$caption <- TD_DEFAULT_CAPTION[[mv]]
    else if (length(w) > 16) { scene$caption <- paste(head(w, 16), collapse = " "); notes <- c(notes, sprintf("Scene %d: caption cut to 16 words.", lab)) }
    out[[length(out) + 1]] <- scene; prev <- scene
  }
  if (!length(out) || out[[1]]$move != "build") {
    out <- c(list(list(move = "build", caption = TD_DEFAULT_CAPTION[["build"]], ids = bo$order, hops = list(), packet = "", detail = "")), out)
    notes <- c(notes, "A build scene was added at the start.")
  }
  if (out[[length(out)]]$move != "result") {
    out[[length(out) + 1]] <- list(move = "result", caption = TD_DEFAULT_CAPTION[["result"]], ids = character(0), hops = list(), packet = "", detail = "Works end to end")
    notes <- c(notes, "A result scene was added at the end.")
  }
  list(scenes = out, notes = notes, order = bo$order, depth = bo$depth)
}

# -- Text measurement (conservative estimates; the player re-checks on screen) -----
td_text_w <- function(x, size, bold = FALSE) {
  ch <- strsplit(x, "")[[1]]
  wide <- sum(ch %in% c(LETTERS, "M", "W", "m", "w", "%", "&")); narrow <- sum(ch %in% c("i", "l", "j", "t", "f", "r", ".", ",", " ", "1", "I", "(", ")", "-", "/"))
  units <- length(ch) - wide - narrow + 1.25 * wide + 0.55 * narrow
  units * size * (if (bold) 0.60 else 0.55)
}
td_wrap2 <- function(x, max_w, size) {
  if (td_text_w(x, size) <= max_w) return(x)
  w <- strsplit(x, " ")[[1]]
  for (k in (length(w) - 1):1) { a <- paste(w[1:k], collapse = " "); b <- paste(w[-(1:k)], collapse = " ")
    if (td_text_w(a, size) <= max_w) return(c(a, b)) }
  x
}

# -- Layouts: "h" (left to right, app and Wide 16:9) and "v" (top to bottom, LinkedIn 4:5)
td_layout <- function(d, plan, dir = c("h", "v")) {
  dir <- match.arg(dir)
  nodes <- d$components
  name_w <- vapply(nodes$name, td_text_w, 0, size = 16, bold = TRUE)
  tech_w <- vapply(nodes$tech, td_text_w, 0, size = 12.5)
  w <- min(250, max(180, ceiling(max(name_w, tech_w) + 34)))
  tech_lines <- lapply(nodes$tech, td_wrap2, max_w = w - 30, size = 12.5)
  two <- any(lengths(tech_lines) > 1)
  h <- if (two) 80 else 64
  dep <- plan$depth; cols <- sort(unique(dep)); maxn <- max(table(dep))
  nodes$x <- 0; nodes$y <- 0
  gx <- if (dir == "h") 72 else 26; gy <- if (dir == "h") 30 else 64
  if (dir == "h") {
    for (c in cols) {
      m <- plan$order[plan$order %in% names(dep)[dep == c]]; n <- length(m)
      for (j in seq_along(m)) { i <- which(nodes$id == m[j]); nodes$x[i] <- 30 + c * (w + gx); nodes$y[i] <- 50 + (maxn - n) * (h + gy) / 2 + (j - 1) * (h + gy) }
    }
  } else {
    per <- 3; row <- 0; maxr <- min(per, maxn)
    for (c in cols) {
      m <- plan$order[plan$order %in% names(dep)[dep == c]]
      for (ch in split(m, ceiling(seq_along(m) / per))) {
        n <- length(ch)
        for (j in seq_along(ch)) { i <- which(nodes$id == ch[j]); nodes$y[i] <- 40 + row * (h + gy); nodes$x[i] <- 30 + (maxr - n) * (w + gx) / 2 + (j - 1) * (w + gx) }
        row <- row + 1
      }
    }
  }
  nodes$w <- w; nodes$h <- h
  nodes$tech_lines <- tech_lines
  P <- function(id) nodes[nodes$id == id, ]
  cn <- d$connections; cn$path <- ""; cn$lx <- 0; cn$ly <- 0
  bz <- function(p0, p1, p2, p3, t) (1 - t)^3 * p0 + 3 * (1 - t)^2 * t * p1 + 3 * (1 - t) * t^2 * p2 + t^3 * p3
  maxx <- max(nodes$x) + w; maxy <- max(nodes$y) + h
  for (i in seq_len(nrow(cn))) {
    a <- P(cn$from[i]); b <- P(cn$to[i])
    back <- any(cn$from == cn$to[i] & cn$to == cn$from[i]) && cn$type[i] %in% c("feedback", "creates")
    alt <- any(which(cn$from == cn$to[i] & cn$to == cn$from[i]) < i)   # second of a two-way pair: other side
    da <- dep[[cn$from[i]]]; db <- dep[[cn$to[i]]]
    if (dir == "h") {
      if (db > da && !back) { x0 <- a$x + w; y0 <- a$y + h / 2; x3 <- b$x - 2; y3 <- b$y + h / 2; dx <- max(36, (x3 - x0) / 2); c1 <- c(x0 + dx, y0); c2 <- c(x3 - dx, y3) }
      else if (db == da && alt) { x0 <- a$x; y0 <- a$y + h / 2; x3 <- b$x - 2; y3 <- b$y + h / 2; c1 <- c(x0 - 70, y0); c2 <- c(x3 - 70, y3) }
      else if (db == da) { x0 <- a$x + w; y0 <- a$y + h / 2; x3 <- b$x + w + 2; y3 <- b$y + h / 2; c1 <- c(x0 + 70, y0); c2 <- c(x3 + 70, y3) }
      else { x0 <- a$x + w / 2 + 12; y0 <- a$y + h; x3 <- b$x + w / 2 + 12; y3 <- b$y + h + 2; lo <- max(a$y, b$y) + h + 46 + 10 * (i %% 3); c1 <- c(x0, lo); c2 <- c(x3, lo) }
    } else {
      if (b$y > a$y + h / 2 && !back) { x0 <- a$x + w / 2; y0 <- a$y + h; x3 <- b$x + w / 2; y3 <- b$y - 2; dy <- max(30, (y3 - y0) / 2); c1 <- c(x0, y0 + dy); c2 <- c(x3, y3 - dy) }
      else if (abs(b$y - a$y) < 1 && alt) { x0 <- a$x + w / 2 + 14; y0 <- a$y + h; x3 <- b$x + w / 2 + 14; y3 <- b$y + h + 2; c1 <- c(x0, y0 + 50); c2 <- c(x3, y3 + 50) }
      else if (abs(b$y - a$y) < 1) { x0 <- a$x + w / 2; y0 <- a$y; x3 <- b$x + w / 2; y3 <- b$y - 2; c1 <- c(x0, y0 - 50); c2 <- c(x3, y3 - 50) }
      else { x0 <- a$x + w; y0 <- a$y + h / 2 + 8; x3 <- b$x + w + 2; y3 <- b$y + h / 2 + 8; ro <- max(a$x, b$x) + w + 56 + 10 * (i %% 3); c1 <- c(ro, y0); c2 <- c(ro, y3) }
    }
    cn$path[i] <- sprintf("M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f", x0, y0, c1[1], c1[2], c2[1], c2[2], x3, y3)
    cn$lx[i] <- bz(x0, c1[1], c2[1], x3, 0.5); cn$ly[i] <- bz(y0, c1[2], c2[2], y3, 0.5)
  }
  # nudge link labels that would overlap each other or sit on a box
  lw <- vapply(cn$label, td_text_w, 0, size = 12) + 12
  for (pass in 1:4) for (i in seq_len(nrow(cn))) {
    if (!nzchar(cn$label[i])) next
    hit <- which(abs(nodes$x + w / 2 - cn$lx[i]) < w / 2 + lw[i] / 2 & cn$ly[i] > nodes$y - 10 & cn$ly[i] < nodes$y + h + 10)
    if (length(hit)) { k <- hit[1]; cn$ly[i] <- if (cn$ly[i] < nodes$y[k] + h / 2) nodes$y[k] - 12 else nodes$y[k] + h + 13 }
    for (j in seq_len(nrow(cn))) {
      if (j == i || !nzchar(cn$label[j])) next
      if (abs(cn$lx[i] - cn$lx[j]) < (lw[i] + lw[j]) / 2 + 4 && abs(cn$ly[i] - cn$ly[j]) < 20 && j < i)
        cn$ly[i] <- cn$ly[j] + ifelse(cn$ly[i] >= cn$ly[j], 21, -21)
    }
  }
  W <- max(c(maxx + 40, cn$lx + 90)) + 30; H <- max(c(maxy, cn$ly + 20)) + 40
  list(nodes = nodes, links = cn, width = W, height = H)
}

td_layout_json <- function(lay) {
  list(width = lay$width, height = lay$height,
       nodes = lapply(seq_len(nrow(lay$nodes)), function(i) { r <- lay$nodes[i, ]
         list(id = r$id, name = r$name, tech = r$tech, tech_lines = I(r$tech_lines[[1]]), x = r$x, y = r$y, w = r$w, h = r$h) }),
       links = lapply(seq_len(nrow(lay$links)), function(i) as.list(lay$links[i, c("from", "to", "type", "label", "path", "lx", "ly")])))
}

# -- UI ---------------------------------------------------------------------------
td_story_ui <- function(id, txt, height = 560) {
  d <- parse_td_story(txt); plan <- td_story_plan(d)
  types <- unique(d$connections$type)
  payload <- list(id = id, title = d$title, subtitle = d$subtitle,
                  layouts = list(h = td_layout_json(td_layout(d, plan, "h")), v = td_layout_json(td_layout(d, plan, "v"))),
                  order = plan$order, scenes = plan$scenes, notes = plan$notes, types = types)
  json <- jsonlite::toJSON(payload, auto_unbox = TRUE, null = "null")
  div(class = "td-story", id = id, `data-height` = height,
      tags$script(type = "application/json", id = paste0(id, "-data"), HTML(json)),
      tags$script(HTML(sprintf("(function(){function go(){if(window.TDStory){TDStory.mount('%s');}else{setTimeout(go,100);}}if(document.readyState==='loading'){document.addEventListener('DOMContentLoaded',go);}else{go();}})();", id))))
}

story_panel <- function(id, txt, lead = NULL, refs = NULL) {
  tagList(
    div(class = "slide-panel",
      span(class = "slide-pill", "ANIMATED STORY"),
      if (!is.null(lead)) tags$h3(lead),
      td_story_ui(id, txt),
      concept_note(tags$strong("Optional animation: "), "the diagram is static until you click it (or Play). Click again to pause; click a scene to jump; set the speed with the slider (0.25\u00d7, 0.5\u00d7, 1\u00d7, 2\u00d7). Packets only travel along real links at one constant speed, and their colour is the link type. Frame switches the preview to Wide 16:9 or LinkedIn 4:5 (re-laid out top to bottom); Record video exports exactly that preview and downloads it when done.")),
    if (!is.null(refs)) reference_panel_ui(refs))
}
