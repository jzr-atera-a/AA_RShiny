# R/utils_story_core.R
# ==============================================================================
# Animated story diagrams: the truth and story layers.
#
# Implements the project guide "building animated story architecture diagrams".
# Three layers, in this order of importance:
#   1. Truth  - components and connections. Validated here.
#   2. Story  - scenes that reference those ids and links only.
#   3. Motion - a fixed engine (www/js/story_player.js) that turns each move
#               into the same consistent animation.
#
# THE RULE THAT MAKES THIS SAFE
# -----------------------------
# The model writes scenes as data. The app checks them and plays them. Nothing
# here lets a caption choose a position, a duration or a number. Every figure a
# viewer sees is computed by the app from the design, which is the owner rule
# applied to animation.
#
# story_plan() never throws on a bad storyboard. It repairs, records what it
# changed in `notes`, and the notes are always shown under the player.
# ==============================================================================

# -- Link colours. The same palette as the static diagrams. -------------------
STORY_EDGE_STYLE <- c(
  data     = "#224B4D",
  sync     = "#224B4D",
  control  = "#7A6099",
  event    = "#9A5F12",
  async    = "#9A5F12",
  feedback = "#C4452C",
  creates  = "#276B55"
)

# Two-way link types. Only these may carry a reply.
STORY_TWO_WAY <- c("sync", "data", "uses")

# Feedback links are ignored when working out build order.
STORY_FEEDBACK <- c("feedback")

# -- The move vocabulary ------------------------------------------------------
STORY_MOVES <- data.frame(
  move = c("build", "flow", "spotlight", "overload", "scale", "drill", "swap", "result"),
  needs = c("optional ids", "path or ids", "ids", "one id, flow into it, symptom",
            "same id as the overload, copies", "one id, 2-5 parts",
            "one id, new technology", "outcome in words"),
  default_caption = c(
    "The parts of the system",
    "A request moves through",
    "The part that matters here",
    "Where it struggles under load",
    "More capacity absorbs the queue",
    "Inside the component",
    "A different technology here",
    "The outcome"),
  stringsAsFactors = FALSE
)

# Packet speed, px per second at 1x. One constant speed everywhere: a longer
# link takes longer, and a hop is never sped up to look good.
STORY_SPEED <- 160

# Hold after each move so a caption can be read.
story_hold_ms <- function(caption) {
  words <- length(strsplit(trimws(caption %||% ""), "\\s+")[[1]])
  900 + 55 * max(1, words)
}

# ------------------------------------------------------------------------------
# A design: components and connections.
# ------------------------------------------------------------------------------
story_design <- function(id, title, subtitle = "", components, connections,
                         scenes = NULL) {
  stopifnot(all(c("id", "label") %in% names(components)))
  stopifnot(all(c("from", "to", "type") %in% names(connections)))
  # character(0), not "": assigning a scalar to a column of a zero-row frame
  # throws, and a design with no connections at all is legitimate.
  if (is.null(components$tech))
    components$tech <- rep("", nrow(components))
  if (is.null(components$parts))
    components$parts <- rep("", nrow(components))
  if (is.null(connections$label))
    connections$label <- rep("", nrow(connections))

  # A connection pointing at an id that does not exist is a truth-layer error,
  # not a story one. Drop it and say so.
  ok <- connections$from %in% components$id & connections$to %in% components$id
  dropped <- sum(!ok)
  connections <- connections[ok, , drop = FALSE]

  list(id = id, title = title, subtitle = subtitle,
       components = components, connections = connections,
       scenes = scenes,
       truth_notes = if (dropped > 0)
         sprintf("%d connection(s) referenced an unknown component and were dropped.", dropped)
       else character(0))
}

story_link_colour <- function(type) {
  out <- unname(STORY_EDGE_STYLE[type])
  out[is.na(out)] <- "#224B4D"
  out
}

# ------------------------------------------------------------------------------
# Build order: sources first, then breadth-first along links, feedback ignored.
# A link is drawn only once both of its ends are visible, which the player
# enforces; this function only fixes the order of the blocks.
# ------------------------------------------------------------------------------
story_build_order <- function(d) {
  ids <- d$components$id
  cn <- d$connections[!d$connections$type %in% STORY_FEEDBACK, , drop = FALSE]
  has_in <- ids %in% cn$to
  frontier <- ids[!has_in]
  # A design that is all cycles has no source. Start at the first id so the
  # build still happens, in a stable order.
  if (!length(frontier)) frontier <- ids[1]

  seen <- character(0)
  while (length(frontier)) {
    frontier <- setdiff(unique(frontier), seen)
    if (!length(frontier)) break
    seen <- c(seen, frontier)
    nxt <- cn$to[cn$from %in% frontier]
    frontier <- setdiff(unique(nxt), seen)
  }
  c(seen, setdiff(ids, seen))
}

# ------------------------------------------------------------------------------
# Back edges. Capping the longest-path relaxation stops a cycle running away,
# but it does not stop it FLATTENING: every node round the loop keeps raising
# every other until they all pin to the cap and the diagram collapses into one
# column. The cure is to take the back edges out before layering, which is what
# makes the remainder a DAG. A back edge is one pointing at a node still on the
# DFS stack.
# ------------------------------------------------------------------------------
story_back_edges <- function(d) {
  cn <- d$connections
  keep <- !cn$type %in% STORY_FEEDBACK
  ids <- d$components$id
  state <- setNames(rep(0L, length(ids)), ids)   # 0 unseen, 1 on stack, 2 done
  back <- rep(FALSE, nrow(cn))

  visit <- function(u) {
    state[[u]] <<- 1L
    idx <- which(cn$from == u & keep)
    for (i in idx) {
      v <- cn$to[i]
      if (state[[v]] == 1L) back[i] <<- TRUE
      else if (state[[v]] == 0L) visit(v)
    }
    state[[u]] <<- 2L
  }
  # Start from the sources so the natural direction is preserved, then mop up
  # any component reachable only from inside a cycle.
  srcs <- ids[!ids %in% cn$to[keep]]
  for (u in c(srcs, ids)) if (state[[u]] == 0L) visit(u)
  back
}

# ------------------------------------------------------------------------------
# Hops. A flow is turned into {from, to, rev} steps that exist as links.
#   - a hop with a real link in the right direction is used as it is;
#   - a hop with a link the other way is a reply, and only on a two-way type;
#   - otherwise it is re-routed along the shortest existing path, at most four
#     hops, respecting direction;
#   - otherwise it is dropped.
# Every repair is recorded.
# ------------------------------------------------------------------------------
story_find_link <- function(d, a, b) {
  i <- which(d$connections$from == a & d$connections$to == b)
  if (length(i)) return(list(i = i[1], rev = FALSE))
  j <- which(d$connections$from == b & d$connections$to == a)
  if (length(j) && d$connections$type[j[1]] %in% STORY_TWO_WAY)
    return(list(i = j[1], rev = TRUE))
  NULL
}

# Shortest directed path, breadth-first, at most max_hops edges.
story_shortest_path <- function(d, a, b, max_hops = 4) {
  if (identical(a, b)) return(NULL)
  queue <- list(a); paths <- list(a); depth <- 0
  visited <- a
  while (length(queue) && depth < max_hops) {
    nq <- list(); np <- list()
    for (k in seq_along(queue)) {
      cur <- queue[[k]]
      nxt <- d$connections$to[d$connections$from == cur]
      for (n in unique(nxt)) {
        if (n %in% visited) next
        p <- c(paths[[k]], n)
        if (identical(n, b)) return(p)
        visited <- c(visited, n)
        nq[[length(nq) + 1L]] <- n
        np[[length(np) + 1L]] <- p
      }
    }
    queue <- nq; paths <- np; depth <- depth + 1
  }
  NULL
}

story_hops <- function(d, path_ids) {
  hops <- list(); notes <- character(0)
  if (length(path_ids) < 2) return(list(hops = hops, notes = notes))

  for (k in seq_len(length(path_ids) - 1L)) {
    a <- path_ids[k]; b <- path_ids[k + 1L]
    lk <- story_find_link(d, a, b)
    if (!is.null(lk)) {
      hops[[length(hops) + 1L]] <- list(from = a, to = b, rev = lk$rev,
                                        link = lk$i, type = d$connections$type[lk$i])
      if (lk$rev) notes <- c(notes,
        sprintf("%s to %s is shown as a reply on the two-way link.", a, b))
      next
    }
    rp <- story_shortest_path(d, a, b)
    if (!is.null(rp)) {
      notes <- c(notes, sprintf("No link from %s to %s. Re-routed via %s.",
                                a, b, paste(rp, collapse = " > ")))
      for (m in seq_len(length(rp) - 1L)) {
        l2 <- story_find_link(d, rp[m], rp[m + 1L])
        if (is.null(l2)) next
        hops[[length(hops) + 1L]] <- list(from = rp[m], to = rp[m + 1L], rev = l2$rev,
                                          link = l2$i, type = d$connections$type[l2$i])
      }
    } else {
      notes <- c(notes, sprintf("No link from %s to %s and no path within four hops. Hop dropped.",
                                a, b))
    }
  }
  list(hops = hops, notes = notes)
}

# Fan-out: from a start id, follow every outgoing link once. A block already
# visited in the scene does not emit again, which stops loops.
story_fanout_hops <- function(d, start_ids, include_feedback = FALSE) {
  cn <- d$connections
  if (!include_feedback) cn <- cn[!cn$type %in% STORY_FEEDBACK, , drop = FALSE]
  hops <- list(); visited <- character(0); frontier <- unique(start_ids)
  while (length(frontier)) {
    emit <- setdiff(frontier, visited)
    if (!length(emit)) break
    visited <- c(visited, emit)
    nxt <- character(0)
    for (a in emit) {
      idx <- which(cn$from == a)
      for (i in idx) {
        gi <- which(d$connections$from == cn$from[i] & d$connections$to == cn$to[i])[1]
        hops[[length(hops) + 1L]] <- list(from = cn$from[i], to = cn$to[i], rev = FALSE,
                                          link = gi, type = cn$type[i])
        nxt <- c(nxt, cn$to[i])
      }
    }
    frontier <- setdiff(unique(nxt), visited)
  }
  hops
}

# ------------------------------------------------------------------------------
# story_plan(): validate and repair a storyboard, then return what the player
# needs. Never throws.
# ------------------------------------------------------------------------------
STORY_MAX_SCENES <- 14
STORY_MAX_CAPTION_WORDS <- 16

story_plan <- function(d) {
  notes <- d$truth_notes
  ids <- d$components$id
  scenes <- d$scenes

  if (is.null(scenes) || !length(scenes)) {
    scenes <- story_default_scenes(d)
    notes <- c(notes, "No scenes supplied. A default story was built from the design.")
  }

  if (length(scenes) > STORY_MAX_SCENES) {
    notes <- c(notes, sprintf("Story cut from %d scenes to the maximum of %d.",
                              length(scenes), STORY_MAX_SCENES))
    scenes <- scenes[seq_len(STORY_MAX_SCENES)]
  }

  # Order is whatever the author gave, made contiguous and stable.
  ord <- vapply(scenes, function(s) as.numeric(s$order %||% NA_real_), numeric(1))
  if (anyNA(ord) || anyDuplicated(ord)) {
    notes <- c(notes, "Scene order was missing or repeated. Scenes play in the order given.")
    ord <- seq_along(scenes)
  }
  scenes <- scenes[order(ord)]

  out <- list()
  prev_overload <- NULL

  for (k in seq_along(scenes)) {
    s <- scenes[[k]]
    mv <- tolower(trimws(s$move %||% ""))
    if (!mv %in% STORY_MOVES$move) {
      notes <- c(notes, sprintf("Scene %d: move '%s' is not in the vocabulary. Shown as a spotlight.",
                                k, s$move %||% ""))
      mv <- "spotlight"
    }

    comp <- .story_ids(s$components)
    unknown <- setdiff(comp, ids)
    if (length(unknown)) {
      notes <- c(notes, sprintf("Scene %d: unknown component(s) %s dropped.",
                                k, paste(unknown, collapse = ", ")))
      comp <- intersect(comp, ids)
    }

    # Captions: cut to a readable length, with a default per move.
    cap <- trimws(s$caption %||% "")
    if (!nzchar(cap)) cap <- STORY_MOVES$default_caption[STORY_MOVES$move == mv]
    w <- strsplit(cap, "\\s+")[[1]]
    if (length(w) > STORY_MAX_CAPTION_WORDS) {
      cap <- paste(w[seq_len(STORY_MAX_CAPTION_WORDS)], collapse = " ")
      notes <- c(notes, sprintf("Scene %d: caption cut to %d words.", k, STORY_MAX_CAPTION_WORDS))
    }

    hops <- list()
    flow_ids <- .story_ids(s$flow, sep = ">")
    if (length(flow_ids)) {
      unknown_f <- setdiff(flow_ids, ids)
      if (length(unknown_f)) {
        notes <- c(notes, sprintf("Scene %d: flow referenced unknown %s. Dropped from the path.",
                                  k, paste(unknown_f, collapse = ", ")))
        flow_ids <- intersect(flow_ids, ids)
      }
      hp <- story_hops(d, flow_ids)
      hops <- hp$hops
      if (length(hp$notes)) notes <- c(notes, paste0("Scene ", k, ": ", hp$notes))
    }

    detail <- trimws(s$detail %||% "")
    packet <- trimws(s$packet %||% "")

    # The problem-to-fix pairing, enforced.
    if (mv == "scale") {
      if (is.null(prev_overload) || !length(comp) || !identical(comp[1], prev_overload)) {
        notes <- c(notes, sprintf(
          "Scene %d: scale must follow an overload on the same block. Shown as a spotlight.", k))
        mv <- "spotlight"
      } else {
        cp <- suppressWarnings(as.integer(detail))
        if (is.na(cp)) cp <- 3L
        cp2 <- max(2L, min(4L, cp))
        if (!identical(cp, cp2)) notes <- c(notes,
          sprintf("Scene %d: scale copies clamped to %d.", k, cp2))
        detail <- as.character(cp2)
      }
    }
    if (mv == "overload") {
      if (!length(comp)) {
        notes <- c(notes, sprintf("Scene %d: overload needs one component. Shown as a spotlight.", k))
        mv <- "spotlight"
      } else {
        # The target is where the packets arrive.
        if (length(hops)) comp <- unique(c(hops[[length(hops)]]$to, comp))
        prev_overload <- comp[1]
        if (!nzchar(detail)) {
          detail <- "queue builds up"
          notes <- c(notes, sprintf("Scene %d: overload had no symptom. A default was used.", k))
        }
      }
    } else if (mv != "scale") {
      prev_overload <- NULL
    }
    if (mv == "swap") {
      if (!length(comp) || !nzchar(detail)) {
        notes <- c(notes, sprintf(
          "Scene %d: swap needs a block and the new technology. Shown as a spotlight.", k))
        mv <- "spotlight"
      }
    }
    if (mv == "drill") {
      parts <- .story_ids(detail, sep = ";")
      if (!length(parts) && length(comp)) {
        tech <- d$components$parts[match(comp[1], d$components$id)]
        if (!nzchar(tech %||% "")) tech <- d$components$tech[match(comp[1], d$components$id)]
        parts <- .story_ids(tech, sep = ";")
      }
      if (length(parts) < 2) {
        notes <- c(notes, sprintf(
          "Scene %d: drill needs 2 to 5 inner parts. Shown as a spotlight.", k))
        mv <- "spotlight"
      } else {
        if (length(parts) > 5) {
          parts <- parts[1:5]
          notes <- c(notes, sprintf("Scene %d: drill cut to the first 5 parts.", k))
        }
        detail <- paste(parts, collapse = ";")
      }
    }
    if (mv == "flow" && !length(hops)) {
      if (length(comp)) {
        hops <- story_fanout_hops(d, comp[1])
        if (length(hops)) notes <- c(notes,
          sprintf("Scene %d: no path given. Packets follow every link out of %s.", k, comp[1]))
      }
      if (!length(hops)) {
        notes <- c(notes, sprintf("Scene %d: flow had no usable path. Shown as a spotlight.", k))
        mv <- "spotlight"
      }
    }

    out[[length(out) + 1L]] <- list(
      order = length(out) + 1L, move = mv, caption = cap,
      components = comp, detail = detail, packet = packet,
      hops = lapply(hops, function(h) list(from = h$from, to = h$to,
                                           rev = isTRUE(h$rev), link = h$link - 1L,
                                           type = h$type)),
      hold = story_hold_ms(cap)
    )
  }

  # The story always starts with build and ends with result.
  if (!length(out) || out[[1]]$move != "build") {
    out <- c(list(list(order = 0L, move = "build",
                       caption = STORY_MOVES$default_caption[1],
                       components = character(0), detail = "", packet = "",
                       hops = list(),
                       hold = story_hold_ms(STORY_MOVES$default_caption[1]))), out)
    notes <- c(notes, "A build scene was added at the start.")
  }
  if (out[[length(out)]]$move != "result") {
    out[[length(out) + 1L]] <- list(order = 0L, move = "result",
      caption = STORY_MOVES$default_caption[8], components = character(0),
      detail = "", packet = "",
      hops = list(), hold = story_hold_ms(STORY_MOVES$default_caption[8]))
    notes <- c(notes, "A result scene was added at the end.")
  }
  for (k in seq_along(out)) out[[k]]$order <- k

  list(design_id = d$id, title = d$title, subtitle = d$subtitle,
       scenes = out, notes = unique(notes),
       build_order = story_build_order(d),
       labels = setNames(as.list(d$components$label), d$components$id),
       types = unique(d$connections$type))
}

.story_ids <- function(x, sep = ",") {
  if (is.null(x)) return(character(0))
  x <- trimws(as.character(x))
  if (!length(x) || !nzchar(x) || toupper(x) == "N/A") return(character(0))
  out <- trimws(strsplit(x, sep, fixed = TRUE)[[1]])
  out[nzchar(out)]
}

# ------------------------------------------------------------------------------
# The default story, for a design with no scenes: build, one flow per source,
# then result.
# ------------------------------------------------------------------------------
story_default_scenes <- function(d) {
  sc <- list(list(order = 1, move = "build", caption = "The parts of the system"))
  srcs <- setdiff(d$components$id,
                  d$connections$to[!d$connections$type %in% STORY_FEEDBACK])
  if (!length(srcs)) srcs <- d$components$id[1]
  n <- 1
  for (s in utils::head(srcs, 4)) {
    n <- n + 1
    lab <- d$components$label[match(s, d$components$id)]
    sc[[n]] <- list(order = n, move = "flow",
                    caption = paste("Data leaves", lab),
                    components = s)
  }
  sc[[n + 1]] <- list(order = n + 1, move = "result",
                      caption = "Everything connected")
  sc
}

# ------------------------------------------------------------------------------
# Total run length, so the LinkedIn 20-45 s target can be checked before
# anyone records.
# ------------------------------------------------------------------------------
story_duration_ms <- function(plan, design) {
  n_blocks <- length(plan$build_order)
  n_links <- nrow(design$connections)
  total <- 0
  for (s in plan$scenes) {
    m <- switch(s$move,
      build = 650 + 280 * max(0, n_blocks - 1) + 420 * n_links,
      flow = {
        if (!length(s$hops)) 600 else {
          per <- vapply(s$hops, function(h) {
            a <- design$components[match(h$from, design$components$id), ]
            b <- design$components[match(h$to, design$components$id), ]
            d_px <- sqrt((a$x - b$x)^2 + (a$y - b$y)^2)
            1000 * d_px / STORY_SPEED
          }, numeric(1))
          sum(per) + 350 * 2
        }
      },
      spotlight = 300,
      overload = 2500,
      scale = 1800,
      drill = 4000,
      swap = 600,
      result = 120 * n_links + 800,
      500)
    total <- total + m + s$hold
  }
  round(total)
}
