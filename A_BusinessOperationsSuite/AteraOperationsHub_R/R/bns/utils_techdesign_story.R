# =============================================================================================================
# R/bns/utils_techdesign_story.R  (1.4.31) - Story mode for Technical Designs
#
# A design can carry a storyboard: @scene blocks written by Claude (or built by the app from the flow steps).
# Every scene is one MOVE from a fixed vocabulary, so the animation always means something:
#   build      blocks appear in the order data reaches them; a link is drawn only once both ends are there
#   flow       packets travel ONLY along links that exist, in their real direction, at one constant speed
#              (a long link takes longer); the dot takes the colour of the link type it is on
#   spotlight  everything else dims, so the eye goes to the blocks that matter for the caption
#   overload   a block turns red and shakes; packets queue up in front of it (the symptom is in the caption)
#   scale      the same block is copied 2-4 times (replicas); the queue drains and it turns back to normal
#   drill      the camera moves into a block and opens it to show its inner parts, then comes back out
#   swap       the block flips like a card and shows its new technology
#   result     the whole picture, every link carries one packet in data order, and the outcome is captioned
# The app checks every scene (td_story_plan) before it is played: unknown ids are dropped, a flow hop with no
# link is routed through the shortest existing path or dropped, scale/drill/swap without the needed detail fall
# back to spotlight - and the notes say what was changed. Claude never decides positions or timing.
# =============================================================================================================

TD_STORY_MOVES <- c("build", "flow", "spotlight", "overload", "scale", "drill", "swap", "result")

td_story_ids <- function(x) { x <- trimws(unlist(strsplit(as.character(x %||% ""), "[,;]"))); x[nzchar(x)] }
td_story_path <- function(x) { x <- trimws(unlist(strsplit(gsub("->|=>|\u2192", ">", as.character(x %||% "")), "[>,]"))); x[nzchar(x)] }

# Shortest directed path a -> b over the design's links (max 4 hops); NULL when there is none.
td_story_route <- function(a, b, conns) {
  if (identical(a, b)) return(NULL)
  prev <- setNames(list(NA), a); frontier <- a
  for (depth in 1:4) {
    nxt <- character(0)
    for (v in frontier) for (w in conns$to[conns$from == v]) if (is.null(prev[[w]])) { prev[[w]] <- v; nxt <- c(nxt, w) }
    if (!is.null(prev[[b]])) { path <- b; while (!is.na(prev[[path[1]]])) path <- c(prev[[path[1]]], path); return(path) }
    frontier <- unique(nxt); if (!length(frontier)) break
  }
  NULL
}

# Order in which data reaches the blocks: sources first (no incoming link), then breadth-first along links;
# blocks not reached keep their place in the component list.
td_story_build_order <- function(d) {
  ids <- d$components$id; cn <- d$connections
  cn <- cn[cn$type != "feedback", , drop = FALSE]                       # feedback loops point backwards on purpose
  src <- ids[!ids %in% cn$to]; if (!length(src)) src <- ids[1]
  seen <- character(0); q <- src
  while (length(q)) { v <- q[1]; q <- q[-1]; if (v %in% seen) next; seen <- c(seen, v); q <- c(q, setdiff(cn$to[cn$from == v], seen)) }
  c(seen, setdiff(ids, seen))
}

# Turn a list of ids into hops that follow real links. Returns list(hops = data.frame(from,to,rev), notes).
td_story_hops <- function(path, conns) {
  hops <- data.frame(from = character(0), to = character(0), rev = logical(0), stringsAsFactors = FALSE); notes <- character(0)
  if (length(path) < 2) return(list(hops = hops, notes = notes))
  for (i in seq_len(length(path) - 1)) {
    a <- path[i]; b <- path[i + 1]
    if (any(conns$from == a & conns$to == b)) { hops[nrow(hops) + 1, ] <- list(a, b, FALSE); next }
    back <- conns$type[conns$from == b & conns$to == a]
    if (length(back) && any(back %in% c("sync", "data", "uses"))) { hops[nrow(hops) + 1, ] <- list(a, b, TRUE); next }   # a reply on a two-way link
    r <- td_story_route(a, b, conns)
    if (!is.null(r)) { for (k in seq_len(length(r) - 1)) hops[nrow(hops) + 1, ] <- list(r[k], r[k + 1], FALSE)
      notes <- c(notes, sprintf("%s to %s has no direct link, so the packet goes via %s.", a, b, paste(r[2:(length(r) - 1)], collapse = ", ")))
    } else notes <- c(notes, sprintf("%s to %s: no link in that direction, so this hop was left out.", a, b))
  }
  list(hops = hops, notes = notes)
}

# A path through the given blocks that follows the links (used when a scene names blocks but no flow).
td_story_chain <- function(ids, conns) {
  if (length(ids) < 2) return(ids)
  inside <- conns[conns$from %in% ids & conns$to %in% ids & conns$type != "feedback", , drop = FALSE]
  start <- ids[!ids %in% inside$to]; start <- if (length(start)) start[1] else ids[1]
  out <- start
  repeat { nx <- setdiff(inside$to[inside$from == out[length(out)]], out); if (!length(nx)) break; out <- c(out, nx[1]) }
  out
}

td_story_words <- function(x, n = 14) { w <- strsplit(trimws(x), "\\s+")[[1]]; if (length(w) > n) paste(c(w[1:n], "\u2026"), collapse = " ") else trimws(x) }

# The default story when Claude wrote none: build, then one flow per step, then the result.
# 1.4.68: a written step that lists no boxes (the reference designs) is matched to the zone whose name and box labels
# share the most words with it (words of 4+ letters, plural s dropped). No shared word: no boxes, as before.
TD_STORY_STOP <- c("layer", "component", "data", "path", "every", "with", "from", "that", "this", "then", "each", "only", "which", "their", "into", "when", "what", "where", "both", "same", "other", "more", "here", "there", "after", "before", "once", "zone", "lane", "step", "system", "service", "user", "event", "flow", "view")
td_story_guess_ids <- function(d, text) {
  cm <- d$components; if (!nrow(cm)) return(character(0))
  w <- function(x) { v <- unique(sub("s$", "", tolower(unlist(strsplit(paste(x, collapse = " "), "[^A-Za-z0-9]+"))))); v[nchar(v) >= 4 & !v %in% TD_STORY_STOP] }
  tw <- w(text); if (!length(tw)) return(character(0))
  ln <- unique(cm$lane[nzchar(cm$lane)]); if (!length(ln)) return(character(0))
  sc <- vapply(ln, function(l) 2 * length(intersect(tw, w(l))) + length(intersect(tw, w(cm$label[cm$lane == l]))), 0)
  if (max(sc) < 2) return(character(0))   # its name shares a word, or two box labels do
  best <- ln[sc == max(sc)]; if (length(best) > 2) return(character(0))
  cm$id[cm$lane %in% best]
}
td_story_default <- function(d) {
  lab <- setNames(d$components$label, d$components$id)
  # 1.4.68: every scene also says why, in the design's own words: what the boxes of that step do (their descriptions)
  why <- function(ids) { ds <- d$components[match(ids, d$components$id), c("label", "description"), drop = FALSE]
    ds <- ds[nzchar(vapply(ds$description, td_na, "")), , drop = FALSE]; if (!nrow(ds)) return("")
    td_trunc(paste(sprintf("%s: %s", ds$label, ds$description)[seq_len(min(3, nrow(ds)))], collapse = "; "), 150) }
  sc <- list(list(move = "build", caption = sprintf("%s: the building blocks, in the order data reaches them", d$meta$title), components = "", flow = "", packet = "",
                  detail = td_trunc(d$meta$summary %||% "", 150)))
  for (i in seq_len(nrow(d$steps))) {
    ids <- intersect(td_story_ids(d$steps$components[i]), d$components$id)
    if (!length(ids)) ids <- td_story_guess_ids(d, d$steps$text[i])   # 1.4.68: a step that names no boxes gets the zone it talks about
    linked <- any(d$connections$from %in% ids & d$connections$to %in% ids)
    sc[[length(sc) + 1]] <- list(move = if (linked) "flow" else "spotlight", caption = td_story_words(d$steps$text[i], 16),
                                 components = paste(ids, collapse = ","), flow = "",            # all the links inside the step (fan-out)
                                 packet = if (i == 1) "request" else "", detail = why(ids))
  }
  sc[[length(sc) + 1]] <- list(move = "result", caption = "The whole flow, end to end", components = "", flow = "", packet = "",
                               detail = td_trunc(d$meta$when_to_use %||% "", 150))
  df <- do.call(rbind, lapply(seq_along(sc), function(i) data.frame(order = as.character(i), sc[[i]], stringsAsFactors = FALSE)))
  df[, TD_COLS$scenes]
}

# Check every scene and turn it into what the player needs. Returns list(scenes = list(...), notes, auto, order).
td_story_plan <- function(d) {
  comps <- d$components; conns <- d$connections; ids_all <- comps$id
  lab <- setNames(comps$label, comps$id)
  auto <- is.null(d$scenes) || !nrow(d$scenes)
  sc <- if (auto) td_story_default(d) else d$scenes
  ord <- suppressWarnings(as.integer(sc$order)); sc <- sc[order(ifelse(is.na(ord), 999L, ord)), , drop = FALSE]
  notes <- character(0); out <- list()
  for (i in seq_len(min(nrow(sc), 14))) {
    mv <- tolower(trimws(sc$move[i])); if (!mv %in% TD_STORY_MOVES) { notes <- c(notes, sprintf("Scene %d: '%s' is not a known move, shown as a spotlight.", i, sc$move[i])); mv <- "spotlight" }
    ids <- td_story_ids(sc$components[i]); bad <- setdiff(ids, ids_all)
    if (length(bad)) notes <- c(notes, sprintf("Scene %d: unknown block id(s) %s left out.", i, paste(bad, collapse = ", ")))
    ids <- intersect(ids, ids_all)
    path <- td_story_path(sc$flow[i]); badp <- setdiff(path, ids_all)
    if (length(badp)) notes <- c(notes, sprintf("Scene %d: unknown id(s) in the flow %s left out.", i, paste(badp, collapse = ", ")))
    path <- path[path %in% ids_all]
    if (length(path) >= 2) { h <- td_story_hops(path, conns); notes <- c(notes, if (length(h$notes)) paste0("Scene ", i, ": ", h$notes)) }
    else if (mv %in% c("flow", "overload") && length(ids) >= 2) {
      # no path given: every link between the named blocks (a packet splits where the design fans out)
      inner <- conns[conns$from %in% ids & conns$to %in% ids, , drop = FALSE]
      if (any(inner$type != "feedback")) inner <- inner[inner$type != "feedback", , drop = FALSE]
      h <- list(hops = data.frame(from = inner$from, to = inner$to, rev = rep(FALSE, nrow(inner)), stringsAsFactors = FALSE), notes = character(0))
      if (!nrow(inner)) { notes <- c(notes, sprintf("Scene %d: the named blocks are not linked, shown as a spotlight.", i)); mv <- "spotlight" }
    } else h <- list(hops = data.frame(from = character(0), to = character(0), rev = logical(0)), notes = character(0))
    if (mv == "flow" && !nrow(h$hops)) { if (length(ids)) mv <- "spotlight" }
    detail <- td_na(sc$detail[i]); copies <- 3L; parts <- character(0)
    target <- if (length(ids)) ids[1] else if (length(path)) path[length(path)] else ""
    if (mv %in% c("overload", "scale", "drill", "swap") && !nzchar(target)) { notes <- c(notes, sprintf("Scene %d: %s needs a block, shown as a spotlight.", i, mv)); mv <- "spotlight" }
    if (mv == "overload" && nrow(h$hops) && !target %in% h$hops$to) target <- h$hops$to[nrow(h$hops)]   # the queue builds where the packets arrive
    if (mv == "scale") { k <- suppressWarnings(as.integer(gsub("\\D", "", detail))); copies <- if (is.na(k)) 3L else max(2L, min(4L, k)) }
    if (mv == "drill") {
      parts <- trimws(unlist(strsplit(detail, ";"))); parts <- parts[nzchar(parts)]
      if (length(parts) < 2) parts <- trimws(unlist(strsplit(td_na(comps$technologies[comps$id == target]), ",")))
      parts <- head(parts[nzchar(parts)], 5)
      if (length(parts) < 2) { notes <- c(notes, sprintf("Scene %d: nothing to show inside %s, shown as a spotlight.", i, lab[[target]])); mv <- "spotlight" }
    }
    if (mv == "swap" && !nzchar(detail)) { notes <- c(notes, sprintf("Scene %d: swap needs the new technology in detail, shown as a spotlight.", i)); mv <- "spotlight" }
    cap <- td_story_words(td_na(sc$caption[i]), 16)
    if (!nzchar(cap)) cap <- switch(mv, build = "The building blocks", flow = sprintf("A request travels from %s to %s", lab[[path[1]]] %||% "", lab[[path[length(path)]]] %||% ""),
                                    result = "The whole flow, end to end", sprintf("%s", lab[[target]] %||% ""))
    out[[length(out) + 1]] <- list(move = mv, caption = cap, ids = as.list(ids), target = target,
      hops = lapply(seq_len(nrow(h$hops)), function(k) list(from = h$hops$from[k], to = h$hops$to[k], rev = h$hops$rev[k])),
      packet = substr(td_na(sc$packet[i]), 1, 28), detail = substr(detail, 1, 160), copies = copies, parts = as.list(substr(parts, 1, 26)))
  }
  if (!length(out) || out[[1]]$move != "build") out <- c(list(list(move = "build", caption = sprintf("%s: the building blocks", d$meta$title), ids = list(), target = "",
                                                                   hops = list(), packet = "", detail = "", copies = 3L, parts = list())), out)
  list(scenes = out, notes = notes, auto = auto, order = as.list(td_story_build_order(d)), labels = as.list(lab))
}

# ---- prompts ---------------------------------------------------------------------------------------------
TD_STORY_RULES <- paste0(
  "STORY RULES (the app animates these scenes for a short LinkedIn video; it checks them and drops anything that does not fit):\n",
  "- Tell ONE story in 5-8 scenes: what the parts are, how a typical request or record travels, a realistic problem, the fix, the result.\n",
  "- move is one of: build, flow, spotlight, overload, scale, drill, swap, result. Start with build; end with result.\n",
  "- flow: list the component ids the packet visits, joined with >, for example C1>C3>C5. Every hop must be a connection you listed (from -> to). Never jump between unconnected blocks.\n",
  "- overload: the block that becomes the bottleneck; flow = how traffic reaches it; detail = the symptom in a few words.\n",
  "- scale: the same block as the overload scene before it; detail = how many copies (2, 3 or 4).\n",
  "- drill: one block; detail = its 2-5 inner parts separated by semicolons, in the order they work.\n",
  "- swap: one block; detail = the new technology that replaces the current one.\n",
  "- result: detail = what improved, in words. Do not invent numbers unless the user gave them.\n",
  "- caption: at most 12 plain words saying what happens in this scene. packet: what one packet carries (e.g. order 42, user question), or N/A.\n",
  "- detail for build, flow and spotlight: one sentence of at most 22 words saying WHY this step matters (1.4.68: shown under the caption).\n")

td_story_block_format <- function() paste0(
  "\nThen 5-8 story scenes, each a block starting with @scene:\n",
  "@scene\norder: <1, 2, 3 ...>\nmove: <build|flow|spotlight|overload|scale|drill|swap|result>\n",
  "caption: <max 12 words>\ncomponents: <comma separated component ids the scene is about, or N/A>\n",
  "flow: <ids joined with >, only along connections, or N/A>\npacket: <short label or N/A>\ndetail: <see the rules, or N/A>\n\n", TD_STORY_RULES)

# Ask Claude for a story for a design that has none (seeds, saved designs).
generate_td_story_prompt <- function(d, angle = "") {
  cm <- d$components; cn <- d$connections
  paste0("You write a short animated storyboard for a technical architecture diagram that will be posted on LinkedIn. ",
    "You output DATA only: @scene blocks, nothing else (no markdown, no code fences, no commentary). The app draws and times everything.\n\n",
    "Design: ", d$meta$title, if (nzchar(d$meta$summary %||% "")) paste0(" - ", d$meta$summary) else "", "\n",
    if (nzchar(trimws(angle))) paste0("Angle the user wants for the story: ", trimws(angle), "\n") else "",
    "\nComponents (id | label | kind | technologies):\n", paste(sprintf("%s | %s | %s | %s", cm$id, cm$label, cm$kind, cm$technologies), collapse = "\n"),
    "\n\nConnections (from -> to | label | type):\n", paste(sprintf("%s -> %s | %s | %s", cn$from, cn$to, cn$label, cn$type), collapse = "\n"),
    if (nrow(d$steps)) paste0("\n\nFlow steps:\n", paste(sprintf("%s. %s (%s)", d$steps$order, d$steps$text, d$steps$components), collapse = "\n")) else "",
    "\n", td_story_block_format(), "\nBegin now with @scene.")
}
parse_td_story <- function(text) {
  b <- td_parse_blocks(td_strip_fences(text), "scene")
  df <- td_blocks_to_df(b, TD_COLS$scenes)
  df
}

# ---- the Story section (HTML + player) --------------------------------------------------------------------
TD_STORY_CSS <- paste0(
  ".tds{margin-top:14px;border:1px solid #D5E3E2;border-radius:10px;padding:10px 12px;background:#F7FBFB;font-family:'Segoe UI',Helvetica,Arial,sans-serif}",
  ".tds h4{margin:0 0 8px;color:#002C3C}",
  ".tds-ctl{display:flex;flex-wrap:wrap;gap:8px;align-items:center;margin-bottom:8px;font-size:12.5px;color:#002C3C}",
  ".tds-ctl select{height:26px;font-size:12.5px;border:1px solid #B0BEC5;border-radius:4px;padding:0 4px}",
  ".tds-frame{display:none;flex-direction:column;background:#fff;border:1px solid #C9D6D8;border-radius:8px;overflow:hidden;margin:0 auto}",
  ".tds-frame.on{display:flex}.tds-frame.wide{aspect-ratio:16/9;width:100%}.tds-frame.portrait{aspect-ratio:4/5;width:min(100%,560px)}",
  ".tds-title{background:#002C3C;color:#fff;font-weight:700;padding:8px 14px;font-size:15px}",
  ".tds-stage{flex:1;min-height:0;display:flex;align-items:center;justify-content:center;padding:6px;overflow:hidden}",
  ".tds-stage svg{width:100%;height:100%;overflow:hidden}",
  ".tds-cap{padding:8px 14px 10px;border-top:1px solid #E1E8EA;min-height:74px}",
  ".tds-n{font-size:11.5px;font-weight:700;color:#008A82;letter-spacing:.5px}",
  ".tds-t{font-size:19px;font-weight:700;color:#002C3C;line-height:1.25}",
  ".tds-d{font-size:14px;font-weight:600;margin-top:3px}",
  ".tds-leg{display:flex;flex-wrap:wrap;gap:12px;padding:0 14px 8px;font-size:11.5px;color:#4A5A63}",
  ".tds-leg i{display:inline-block;width:9px;height:9px;border-radius:50%;margin-right:4px;vertical-align:-1px}",
  ".tds-list{margin:8px 0 0;padding-left:20px;font-size:12.5px;color:#002C3C}.tds-list li{cursor:pointer;margin:2px 0}",
  ".tds-list li.on{font-weight:700;color:#008A82}.tds-list b{color:#4A5A63;font-weight:600}",
  ".tds-why{display:block;font-weight:400;color:#4A5A63;font-size:12px;margin:1px 0 4px}.tds-list li.on .tds-why{color:#2E6B67}",   # 1.4.68
  ".tds-notes{font-size:12px;color:#7F5F00;margin-top:6px}")

td_story_html <- function(d, wid) {
  p <- tryCatch(td_story_plan(d), error = function(e) NULL)
  if (is.null(p) || !length(p$scenes)) return(list(html = "", js = ""))
  types <- unique(c(d$connections$type))
  tinfo <- setNames(lapply(types, function(t) { s <- TD_EDGE_STYLE[[t]] %||% TD_EDGE_STYLE$data; list(color = s$color, label = s$label) }), types)
  data <- list(scenes = p$scenes, order = p$order, labels = p$labels, title = d$meta$title %||% "", types = tinfo)
  json <- gsub("</", "<\\/", as.character(jsonlite::toJSON(data, auto_unbox = TRUE, null = "null")), fixed = TRUE)
  move_names <- c(build = "Build", flow = "Flow", spotlight = "Spotlight", overload = "Problem", scale = "Scale out", drill = "Inside", swap = "Swap", result = "Result")
  items <- vapply(seq_along(p$scenes), function(i) { s <- p$scenes[[i]]; why <- if (s$move %in% c("scale", "drill")) "" else td_na(s$detail)   # 1.4.68: what, then why
    sprintf('<li data-i="%d"><b>%s:</b> %s%s</li>', i - 1, move_names[[s$move]], td_esc(s$caption), if (nzchar(why)) sprintf('<span class="tds-why">%s</span>', td_esc(why)) else "") }, "")
  legend <- paste(vapply(types, function(t) sprintf('<span><i style="background:%s"></i>%s</span>', tinfo[[t]]$color, td_esc(tinfo[[t]]$label)), ""), collapse = "")
  # 1.4.45 (owner, 25 Dec 2026): ONE set of controls for the design - Play, Speed and Record video (+ the video's frame
  # shape). The section is on screen only: never in the PDF / PNG / other pictures, never in the saved HTML (which gets the
  # standard Play + Speed bar on the diagram instead).
  html <- paste0('<style>', TD_STORY_CSS, '</style><div class="td-section tds" data-story="1" data-html2canvas-ignore="true" data-bos-skip="1">',
    '<h4><i class="fa fa-film"></i> Animation', if (p$auto) ' <span style="font-weight:400;font-size:12px;color:#4A5A63;">(built by the app from the flow steps - use "Write story with Claude" for a sharper one)</span>' else '', '</h4>',
    '<div class="tds-ctl"><button type="button" class="btn btn-sm btn-primary tds-play">&#9654; Play</button>',
    '<label>Speed <input type="range" class="tds-speed" min="0" max="3" step="1" value="2" style="width:110px;vertical-align:middle;accent-color:#008A82;"> <span class="tds-sp" style="font-weight:700;">1x</span></label>',
    '<label class="tds-recl" title="Tick, then press Play: the animation is recorded and saved as a video in the same folder as the HTML, PDF and PNG"><input type="checkbox" class="tds-rec"> <i class="fa fa-video"></i> Record video</label>',
    '<label>Video shape <select class="tds-frm"><option value="wide">Wide 16:9</option><option value="portrait">LinkedIn 4:5</option></select></label>',
    '<span class="tds-msg" style="color:#4A5A63;"></span></div>',
    '<div class="tds-frame wide"><div class="tds-title">', td_esc(d$meta$title %||% ""), '</div><div class="tds-stage"></div>',
    '<div class="tds-cap"><div class="tds-n"></div><div class="tds-t"></div><div class="tds-d"></div></div><div class="tds-leg">', legend, '</div></div>',
    '<ol class="tds-list">', paste(items, collapse = ""), '</ol>',
    if (length(p$notes)) paste0('<div class="tds-notes"><b>Checked by the app:</b> ', td_esc(paste(p$notes, collapse = " ")), '</div>') else '',
    '</div>')
  js <- gsub("__PLAN__", json, gsub("__WID__", wid, TD_STORY_JS, fixed = TRUE), fixed = TRUE)
  list(html = html, js = js)
}

TD_STORY_JS <- r"---(
(function() {
  var root = document.getElementById("__WID__"); if (!root) return;
  var box = root.querySelector(".tds"); if (!box) return;
  var P = __PLAN__, NS = "http://www.w3.org/2000/svg", SPD = 160;
  var frame = box.querySelector(".tds-frame"), stage = box.querySelector(".tds-stage"), capN = box.querySelector(".tds-n"), capT = box.querySelector(".tds-t"), capD = box.querySelector(".tds-d");
  var bPlay = box.querySelector(".tds-play"), sSpeed = box.querySelector(".tds-speed"), sFrm = box.querySelector(".tds-frm"), bRec = box.querySelector(".tds-rec"), msg = box.querySelector(".tds-msg");
  var lis = box.querySelectorAll(".tds-list li");
  // ---- one clock for everything (pause, speed and recording all drive it) ----
  var clock = 0, tw = [], playing = false, speed = 1, token = 0, last = 0, recording = false, running = false;
  function lin(k) { return k; } function back(k) { var c = 1.70158; return 1 + (c + 1) * Math.pow(k - 1, 3) + c * Math.pow(k - 1, 2); } function io(k) { return k < .5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2; }
  function tween(ms, fn, e) { return new Promise(function(res) { tw.push({t0: clock, d: Math.max(1, ms), fn: fn, e: e || lin, res: res}); }); }
  function wait(ms) { return tween(ms, null); }
  function tick(dt) { clock += dt; var a = tw.slice(); for (var i = 0; i < a.length; i++) { var x = a[i], k = Math.min(1, (clock - x.t0) / x.d); if (x.fn) x.fn(x.e(k)); if (k >= 1) { var j = tw.indexOf(x); if (j >= 0) tw.splice(j, 1); x.res(); } } }
  function loop(ts) { if (playing && !recording) tick(Math.min(100, ts - (last || ts)) * speed); last = ts; requestAnimationFrame(loop); }
  requestAnimationFrame(loop);
  // ---- the stage: a clean clone of the diagram every time ----
  var svg, fx, N = {}, E = {}, vb0, Q = null;
  function el(t, a, p) { var e = document.createElementNS(NS, t); for (var k in a) e.setAttribute(k, a[k]); if (p) p.appendChild(e); return e; }
  function setup() {
    stage.innerHTML = ""; var src = root.querySelector(".td-svg-wrap svg"); svg = src.cloneNode(true);
    svg.removeAttribute("width"); svg.removeAttribute("height"); svg.setAttribute("preserveAspectRatio", "xMidYMid meet"); svg.style.maxWidth = "100%";
    svg.querySelectorAll(".td-stepbadge").forEach(function(b) { b.remove(); });   // step numbers belong to the step player, not the story
    stage.appendChild(svg); vb0 = svg.getAttribute("viewBox").split(/[ ,]+/).map(Number); N = {}; E = {}; Q = null;
    svg.querySelectorAll(".td-node").forEach(function(g) {
      var id = g.getAttribute("data-id"), inner = el("g", {}); while (g.firstChild) inner.appendChild(g.firstChild); g.appendChild(inner);
      g.removeAttribute("tabindex"); var m = (g.getAttribute("transform") || "").match(/translate\(\s*([-\d.]+)[ ,]+([-\d.]+)/), bb = inner.getBBox();
      var x = m ? +m[1] : 0, y = m ? +m[2] : 0;
      N[id] = {g: g, inner: inner, x: x, y: y, bx: bb.x, by: bb.y, w: bb.width, h: bb.height, cx: x + bb.x + bb.width / 2, cy: y + bb.y + bb.height / 2, o: 1, dx: 0, dy: 0, s: 1, sx: 1, vis: true};
    });
    svg.querySelectorAll(".td-edge").forEach(function(g) {
      var p = g.querySelector("path"); if (!p) return; var t = g.getAttribute("data-type");
      E[g.getAttribute("data-from") + ">" + g.getAttribute("data-to")] = {g: g, p: p, len: p.getTotalLength(), type: t, col: (P.types[t] || {color: "#2C3E50"}).color, o: 1, drawn: true,
        dash: p.getAttribute("stroke-dasharray"), mk: p.getAttribute("marker-end"), from: g.getAttribute("data-from"), to: g.getAttribute("data-to")};
    });
    fx = el("g", {"class": "tds-fx"}, svg);
  }
  function applyN(n) { var lx = n.bx + n.w / 2, ly = n.by + n.h / 2;
    n.inner.setAttribute("transform", "translate(" + (lx + n.dx).toFixed(2) + "," + (ly + n.dy).toFixed(2) + ") scale(" + (n.s * n.sx).toFixed(3) + "," + n.s.toFixed(3) + ") translate(" + (-lx) + "," + (-ly) + ")");
    n.g.setAttribute("opacity", n.o.toFixed(3)); }
  function hideAll() { for (var id in N) { N[id].o = 0; N[id].vis = false; applyN(N[id]); } for (var k in E) { E[k].drawn = false; E[k].g.setAttribute("opacity", 0); } }
  function edgesOf(id) { var r = []; for (var k in E) if (E[k].from === id || E[k].to === id) r.push(E[k]); return r; }
  function drawEdge(e, ms) {
    if (e.drawn) return Promise.resolve(); e.drawn = true; var p = e.p, L = e.len, kids = [].slice.call(e.g.children).filter(function(c) { return c !== p; });
    p.setAttribute("stroke-dasharray", L + " " + L); p.setAttribute("stroke-dashoffset", L); p.removeAttribute("marker-end");
    kids.forEach(function(c) { c.setAttribute("opacity", 0); }); e.g.setAttribute("opacity", 1); e.o = 1;
    return tween(ms, function(k) { p.setAttribute("stroke-dashoffset", (L * (1 - k)).toFixed(1)); }).then(function() {
      p.removeAttribute("stroke-dashoffset"); if (e.dash) p.setAttribute("stroke-dasharray", e.dash); else p.removeAttribute("stroke-dasharray");
      if (e.mk) p.setAttribute("marker-end", e.mk); kids.forEach(function(c) { c.setAttribute("opacity", 1); }); });
  }
  function showNode(id) { var n = N[id]; if (!n || n.vis) return Promise.resolve(); n.vis = true; n.dy = -24;
    return tween(650, function(k) { n.o = Math.min(1, k * 1.6); n.dy = -24 * (1 - k); applyN(n); }, back).then(function() {
      n.dy = 0; applyN(n); return Promise.all(edgesOf(id).filter(function(e) { return !e.drawn && N[e.from].vis && N[e.to].vis; }).map(function(e) { return drawEdge(e, 520); })); }); }
  function dim(keep, ms) {
    var tgtN = {}, tgtE = {}; for (var id in N) tgtN[id] = !N[id].vis ? 0 : (!keep || keep.indexOf(id) >= 0 ? 1 : .22);
    for (var k in E) tgtE[k] = !E[k].drawn ? 0 : (!keep || (keep.indexOf(E[k].from) >= 0 && keep.indexOf(E[k].to) >= 0) ? 1 : .15);
    var n0 = {}, e0 = {}; for (id in N) n0[id] = N[id].o; for (k in E) e0[k] = E[k].o;
    return tween(ms || 300, function(t) { for (var id in N) { if (n0[id] < .05 && tgtN[id] < .05) continue; N[id].o = n0[id] + (tgtN[id] - n0[id]) * t; applyN(N[id]); }
      for (var k in E) { E[k].o = e0[k] + (tgtE[k] - e0[k]) * t; if (E[k].drawn) E[k].g.setAttribute("opacity", E[k].o.toFixed(3)); } }); }
  function pulse(id) { var n = N[id]; if (!n) return; tween(300, function(k) { n.s = 1 + .08 * Math.sin(Math.PI * k); applyN(n); }); }
  function camera(x, y, w, h, ms) { var v = svg.getAttribute("viewBox").split(/[ ,]+/).map(Number);
    return tween(ms, function(k) { svg.setAttribute("viewBox", [v[0] + (x - v[0]) * k, v[1] + (y - v[1]) * k, v[2] + (w - v[2]) * k, v[3] + (h - v[3]) * k].map(function(z) { return z.toFixed(1); }).join(" ")); }, io); }
  // the camera frames the blocks a scene is about (it never moves without a reason)
  function frameIds(ids, ms) { ids = ids.filter(function(id) { return N[id]; }); if (!ids.length) return wait(1);
    var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9; ids.forEach(function(id) { var n = N[id]; x0 = Math.min(x0, n.x + n.bx); y0 = Math.min(y0, n.y + n.by - 36); x1 = Math.max(x1, n.x + n.bx + n.w + 40); y1 = Math.max(y1, n.y + n.by + n.h + 30); });
    var pad = 50, w = x1 - x0 + 2 * pad, h = y1 - y0 + 2 * pad, asp = (stage.clientWidth || 16) / (stage.clientHeight || 9);
    if (w / h < asp) w = h * asp; else h = w / asp; var minW = vb0[2] * .58; if (w < minW) { h = h * minW / w; w = minW; }
    if (w >= vb0[2] && h >= vb0[3]) return full(ms);
    var cx = (x0 + x1) / 2, cy = (y0 + y1) / 2; return camera(cx - w / 2, cy - h / 2, w, h, ms); }
  function full(ms) { var v = svg.getAttribute("viewBox").split(/[ ,]+/).map(Number); return v.join() === vb0.join() ? wait(1) : camera(vb0[0], vb0[1], vb0[2], vb0[3], ms); }
  function edgeFor(h) { return h.rev ? E[h.to + ">" + h.from] : E[h.from + ">" + h.to]; }
  // a packet on one hop: constant speed, the colour of the link it is on
  function travel(h, chipText, keep) {
    var e = edgeFor(h); if (!e) return Promise.resolve(null);
    if (!e.drawn) drawEdge(e, 300);
    var c = el("circle", {r: 7, fill: e.col, stroke: "#fff", "stroke-width": 2}, fx), chip = null, ct = null;
    if (chipText) { chip = el("g", {}, fx); var w = chipText.length * 6.6 + 16; el("rect", {x: 9, y: -24, width: w, height: 18, rx: 9, fill: "#002C3C"}, chip);
      ct = el("text", {x: 9 + w / 2, y: -11, "text-anchor": "middle", "font-size": 11.5, "font-weight": 700, fill: "#fff", "font-family": "Segoe UI,Helvetica,Arial,sans-serif"}, chip); ct.textContent = chipText; }
    var L = e.len;
    return tween(L / SPD * 1000, function(k) { var pt = e.p.getPointAtLength(h.rev ? L * (1 - k) : L * k); c.setAttribute("cx", pt.x.toFixed(1)); c.setAttribute("cy", pt.y.toFixed(1));
      if (chip) chip.setAttribute("transform", "translate(" + pt.x.toFixed(1) + "," + pt.y.toFixed(1) + ")"); }).then(function() {
      pulse(h.to); if (chip) chip.remove(); if (keep) return c; c.remove(); return null; });
  }
  // packets follow the scene's hops; where the design fans out a packet splits; replies go after the work
  function flow(hops, chipText, dots, gap, onArrive) {
    if (!hops.length) return Promise.resolve();
    var adj = {}, inc = {}; hops.forEach(function(h) { (adj[h.from] = adj[h.from] || []).push(h); inc[h.to] = 1; });
    var starts = Object.keys(adj).filter(function(v) { return !inc[v]; }); if (!starts.length) starts = [hops[0].from];
    var all = [];
    for (var d = 0; d < dots; d++) (function(d) {
      all.push(wait(d * gap).then(function() { var seen = {}; starts.forEach(function(s) { seen[s] = 1; });
        function emit(v, chip) { var out = adj[v] || [], fwd = out.filter(function(h) { return !seen[h.to]; }), bk = out.filter(function(h) { return seen[h.to]; });
          fwd.forEach(function(h) { seen[h.to] = 1; });
          return Promise.all(fwd.map(function(h, i) { var keep = !!(onArrive && onArrive.want(h.to));
            return travel(h, i === 0 ? chip : null, keep).then(function(c) { if (c) onArrive.got(c); return emit(h.to, i === 0 ? chip : null); }); }))
            .then(function() { return Promise.all(bk.map(function(h) { return travel(h, null, false); })); }); }
        return Promise.all(starts.map(function(s, i) { return emit(s, d === 0 && i === 0 ? chipText : null); })); }));
    })(d);
    return Promise.all(all);
  }
  function nodesOf(hops, ids) { var k = (ids || []).slice(); hops.forEach(function(h) { if (k.indexOf(h.from) < 0) k.push(h.from); if (k.indexOf(h.to) < 0) k.push(h.to); }); return k; }
  function outline(n, col) { return el("rect", {x: n.x + n.bx - 6, y: n.y + n.by - 6, width: n.w + 12, height: n.h + 12, rx: 12, fill: "none", stroke: col, "stroke-width": 3}, fx); }
  function tag(n, text, col) { var g = el("g", {}, fx), w = text.length * 6.8 + 18; el("rect", {x: n.cx - w / 2, y: n.y + n.by - 34, width: w, height: 20, rx: 10, fill: col}, g);
    var t = el("text", {x: n.cx, y: n.y + n.by - 20, "text-anchor": "middle", "font-size": 12, "font-weight": 700, fill: "#fff", "font-family": "Segoe UI,Helvetica,Arial,sans-serif"}, g); t.textContent = text; return g; }
  var MOVES = {
    build: function(s) { full(600); var ids = (s.ids && s.ids.length ? s.ids : P.order).slice(); var order = P.order.filter(function(id) { return ids.indexOf(id) >= 0; });
      var ps = [], chain = Promise.resolve(); order.forEach(function(id, i) { chain = chain.then(function() { ps.push(showNode(id)); return wait(280); }); });
      return chain.then(function() { return Promise.all(ps); }); },
    flow: function(s) { var k = nodesOf(s.hops, s.ids); return Promise.all([frameIds(k, 700), dim(k, 300)]).then(function() { return flow(s.hops, s.packet, 3, 350); }).then(function() { return dim(null, 300); }); },
    spotlight: function(s) { var k = s.ids.length ? s.ids : [s.target]; return Promise.all([frameIds(k, 700), dim(k, 350)]).then(function() { k.forEach(function(id, i) { wait(i * 160).then(function() { pulse(id); }); }); return wait(400 + k.length * 160); }); },
    overload: function(s) { var n = N[s.target]; if (!n) return Promise.resolve();
      var k = nodesOf(s.hops, [s.target]);
      return Promise.all([frameIds(k, 700), dim(k, 300)]).then(function() {
        Q = {id: s.target, dots: [], ring: outline(n, "#C0392B"), tag: s.detail ? tag(n, "! " + s.detail, "#C0392B") : null};
        var shake = tween(1350, function(k) { n.dx = 5 * Math.sin(k * Math.PI * 12) * (1 - k); applyN(n); });
        var slot = function(c) { var i = Q.dots.length; Q.dots.push(c); var tx = n.x + n.bx - 16 - (i % 3) * 16, ty = n.y + n.by + 10 + Math.floor(i / 3) * 16, x0 = +c.getAttribute("cx"), y0 = +c.getAttribute("cy");
          tween(220, function(k) { c.setAttribute("cx", (x0 + (tx - x0) * k).toFixed(1)); c.setAttribute("cy", (y0 + (ty - y0) * k).toFixed(1)); }); };
        var go = s.hops.length ? flow(s.hops, s.packet, 6, 260, {want: function(id) { return id === s.target; }, got: slot}) : Promise.resolve();
        return Promise.all([shake, go]); }); },
    scale: function(s) { var n = N[s.target]; if (!n) return Promise.resolve(); var k = s.copies || 3, cl = [];
      return Promise.all([frameIds([s.target].concat(Object.keys(N).filter(function(id) { return P.order.indexOf(id) >= 0 && (E[id + ">" + s.target] || E[s.target + ">" + id]); })), 700), dim(null, 250)]).then(function() {
        for (var i = 1; i < k; i++) { var c = n.inner.cloneNode(true); c.setAttribute("opacity", 0); n.g.insertBefore(c, n.inner); cl.push(c); }
        var badge = el("g", {opacity: 0}, fx); el("circle", {cx: n.x + n.bx + n.w + 4, cy: n.y + n.by - 4, r: 13, fill: "#008A82"}, badge);
        var bt = el("text", {x: n.x + n.bx + n.w + 4, y: n.y + n.by, "text-anchor": "middle", "font-size": 12, "font-weight": 700, fill: "#fff", "font-family": "Segoe UI,Helvetica,Arial,sans-serif"}, badge); bt.textContent = "x" + k;
        var a = tween(800, function(t) { cl.forEach(function(c, i) { var o = (i + 1) * 9 * t; c.setAttribute("transform", n.inner.getAttribute("transform") + " translate(" + o + "," + o + ")"); c.setAttribute("opacity", (.85 * t).toFixed(2)); }); badge.setAttribute("opacity", t.toFixed(2)); }, back);
        var b = Q && Q.id === s.target ? tween(700, function(t) { Q.ring.setAttribute("stroke", t < .5 ? "#C0392B" : "#1E8449"); Q.ring.setAttribute("opacity", (1 - t).toFixed(2)); if (Q.tag) Q.tag.setAttribute("opacity", (1 - t).toFixed(2)); }) : wait(1);
        var c = Q && Q.id === s.target ? Promise.all(Q.dots.map(function(d, i) { var x0 = +d.getAttribute("cx"), y0 = +d.getAttribute("cy");
          return wait(300 + i * 110).then(function() { return tween(320, function(t) { d.setAttribute("cx", (x0 + (n.cx - x0) * t).toFixed(1)); d.setAttribute("cy", (y0 + (n.cy - y0) * t).toFixed(1)); d.setAttribute("opacity", (1 - t).toFixed(2)); }); }).then(function() { d.remove(); pulse(s.target); }); })) : wait(1);
        return Promise.all([a, b, c]).then(function() { if (Q && Q.id === s.target) { Q.ring.remove(); if (Q.tag) Q.tag.remove(); Q = null; } }); }); },
    drill: function(s) { var n = N[s.target]; if (!n) return Promise.resolve(); var v = svg.getAttribute("viewBox").split(/[ ,]+/).map(Number), asp = vb0[3] / vb0[2];
      var bw = Math.max(n.w * 2.9, vb0[2] * .34), bh = bw * asp; var bx = Math.max(vb0[0], Math.min(n.cx - bw / 2, vb0[0] + vb0[2] - bw)), by = Math.max(vb0[1], Math.min(n.cy - bh / 2, vb0[1] + vb0[3] - bh));
      var parts = s.parts || [], g = el("g", {opacity: 0}, fx), pad = bw * .07, px = bx + pad, py = by + pad, pw = bw - 2 * pad, ph = bh - 2 * pad, fs = bw / 46;
      return Promise.all([dim([s.target], 400), camera(bx, by, bw, bh, 900)]).then(function() {
        var panel = el("rect", {x: n.x + n.bx, y: n.y + n.by, width: n.w, height: n.h, rx: 12, fill: "#fff", stroke: "#008A82", "stroke-width": 2.5}, g); g.setAttribute("opacity", 1);
        return tween(500, function(k) { panel.setAttribute("x", (n.x + n.bx + (px - n.x - n.bx) * k).toFixed(1)); panel.setAttribute("y", (n.y + n.by + (py - n.y - n.by) * k).toFixed(1));
          panel.setAttribute("width", (n.w + (pw - n.w) * k).toFixed(1)); panel.setAttribute("height", (n.h + (ph - n.h) * k).toFixed(1)); }, io); }).then(function() {
        var t = el("text", {x: px + pw / 2, y: py + fs * 2.2, "text-anchor": "middle", "font-size": fs * 1.3, "font-weight": 700, fill: "#002C3C", "font-family": "Segoe UI,Helvetica,Arial,sans-serif"}, g); t.textContent = (P.labels[s.target] || s.target) + " - inside";
        var m = parts.length, cols = m <= 3 ? m : Math.ceil(m / 2), rows = Math.ceil(m / cols), gx = pw / cols, cw = gx * .8, gy = (ph - fs * 4) / rows;
        var longest = Math.max.apply(null, parts.map(function(q, i) { return (String(i + 1) + ". " + q).length; })), cf = Math.min(fs, cw / (longest * .56)), chh = cf * 2.8;
        var ch = Promise.resolve(); parts.forEach(function(name, i) { var r = Math.floor(i / cols), c = i % cols, x = px + gx * c + (gx - cw) / 2, y = py + fs * 4 + gy * r + (gy - chh) / 2;
          ch = ch.then(function() { var cg = el("g", {opacity: 0}, g); el("rect", {x: x, y: y, width: cw, height: chh, rx: chh / 2, fill: "#E6F4F3", stroke: "#008A82", "stroke-width": 1.5}, cg);
            var tt = el("text", {x: x + cw / 2, y: y + chh / 2 + cf * .35, "text-anchor": "middle", "font-size": cf, "font-weight": 600, fill: "#002C3C", "font-family": "Segoe UI,Helvetica,Arial,sans-serif"}, cg); tt.textContent = (i + 1) + ". " + name;
            if (i > 0 && c > 0) { var ax0 = x - (gx - cw) + 3, ax1 = x - 3, ay = y + chh / 2, ah = cf * .45;
              el("path", {d: "M" + ax0 + "," + ay + " L" + ax1 + "," + ay + " M" + (ax1 - ah) + "," + (ay - ah * .7) + " L" + ax1 + "," + ay + " L" + (ax1 - ah) + "," + (ay + ah * .7), stroke: "#008A82", "stroke-width": Math.max(1.2, cf / 9), fill: "none"}, g); }
            return tween(350, function(k) { cg.setAttribute("opacity", k.toFixed(2)); }); }); });
        return ch; }).then(function() { return wait(1600); }).then(function() {
        return tween(350, function(k) { g.setAttribute("opacity", (1 - k).toFixed(2)); }); }).then(function() { g.remove(); return Promise.all([camera(v[0], v[1], v[2], v[3], 800), dim(null, 400)]); }); },
    swap: function(s) { var n = N[s.target]; if (!n) return Promise.resolve();
      return Promise.all([frameIds([s.target].concat(Object.keys(N).filter(function(id) { return E[id + ">" + s.target] || E[s.target + ">" + id]; })), 700), dim([s.target], 300)]).then(function() { return tween(260, function(k) { n.sx = 1 - k; applyN(n); }); }).then(function() {
        var t = n.inner.querySelectorAll(".td-tech"); if (t.length) { t[0].textContent = s.detail; for (var i = 1; i < t.length; i++) t[i].textContent = ""; }
        return tween(260, function(k) { n.sx = k; applyN(n); }); }).then(function() { n.sx = 1; applyN(n); var g = tag(n, "new: " + s.detail, "#1E8449"); return wait(900).then(function() { return dim(null, 300); }); }); },
    result: function(s) { var v = svg.getAttribute("viewBox").split(/[ ,]+/).map(Number), same = v.join() === vb0.join();
      return Promise.all([full(700), dim(null, 300)]).then(function() {
        var ps = []; for (var id in N) ps.push(showNode(id)); return Promise.all(ps); }).then(function() {
        var rank = {}; P.order.forEach(function(id, i) { rank[id] = i; }); var es = Object.keys(E).map(function(k) { return E[k]; }).sort(function(a, b) { return (rank[a.from] || 0) - (rank[b.from] || 0); });
        return Promise.all(es.map(function(e, i) { return wait(i * 120).then(function() { return travel({from: e.from, to: e.to, rev: false}, null, false); }); })); }); }
  };
  // ---- captions and the scene list ----
  function caption(i) { var s = P.scenes[i]; capN.textContent = "SCENE " + (i + 1) + " / " + P.scenes.length; capT.textContent = s.caption || "";
    capD.textContent = (s.move === "scale" || s.move === "drill") ? "" : (s.detail || ""); capD.style.color = s.move === "overload" ? "#C0392B" : (s.move === "result" || s.move === "swap") ? "#1E8449" : "#2E4A57";   // 1.4.68: why, under every scene
    lis.forEach(function(l, k) { l.classList.toggle("on", k === i); }); }
  function hold(s) { var why = (s.move === "scale" || s.move === "drill") ? "" : (s.detail || ""); return 900 + 55 * String((s.caption || "") + " " + why).split(/\s+/).length; }   // 1.4.68: time to read both lines
  function run(from) {
    var my = ++token; tw = []; frame.classList.add("on"); setup(); running = true;
    if (from === 0 && P.scenes[0].move === "build") hideAll();
    var chain = Promise.resolve();
    P.scenes.forEach(function(s, i) { if (i < from) return; chain = chain.then(function() { if (my !== token) throw "stop"; caption(i); return (MOVES[s.move] || MOVES.spotlight)(s); })
      .then(function() { if (my !== token) throw "stop"; return wait(hold(s)); }); });
    return chain.then(function() { if (my === token) { running = false; playing = false; bPlay.innerHTML = "&#9654; Replay story"; } }, function() {});
  }
  bPlay.addEventListener("click", function() { if (recording) return;
    if (bRec && bRec.checked && !running) { record(); return; }   // 1.4.45: Record video ticked + Play = record this play
    if (!running) { playing = true; bPlay.textContent = "Pause"; run(0); return; }
    playing = !playing; bPlay.innerHTML = playing ? "Pause" : "&#9654; Continue"; });
  sSpeed.addEventListener("input", function() { speed = [0.25, 0.5, 1, 2][+sSpeed.value] || 1; var l = box.querySelector(".tds-sp"); if (l) l.textContent = speed + "x"; });
  sFrm.addEventListener("change", function() { frame.classList.remove("wide", "portrait"); frame.classList.add(sFrm.value); });
  lis.forEach(function(l) { l.addEventListener("click", function() { if (recording) return; playing = true; bPlay.textContent = "Pause"; run(+l.getAttribute("data-i")); }); });
  // test hook: play from the start to a fixed clock time (used by the app's own frame tests)
  root.__tdsSeek = function(ms, frm) { if (frm) { sFrm.value = frm; sFrm.dispatchEvent(new Event("change")); } playing = false; run(0);
    var t = 0; return (function step() { if (t >= ms) return Promise.resolve(clock); tick(20); t += 20; return new Promise(function(r) { setTimeout(r, 0); }).then(step); })(); };
  // ---- video: every frame drawn from the same clock, 30 frames per second ----
  function wrapText(ctx, text, x, y, maxW, lh, maxLines) { var w = String(text || "").split(/\s+/), line = "", n = 0;
    for (var i = 0; i < w.length; i++) { var t = line ? line + " " + w[i] : w[i]; if (ctx.measureText(t).width > maxW && line) { ctx.fillText(line, x, y + n * lh); n++; line = w[i]; if (n >= maxLines) return; } else line = t; }
    if (line && n < maxLines) ctx.fillText(line, x, y + n * lh); }
  function drawFrame(ctx, W, H) {
    return new Promise(function(res) {
      var portrait = H > W, tb = Math.round(H * (portrait ? .085 : .09)), cb = Math.round(H * (portrait ? .2 : .19)), lg = Math.round(H * .045);
      ctx.fillStyle = "#fff"; ctx.fillRect(0, 0, W, H); ctx.fillStyle = "#002C3C"; ctx.fillRect(0, 0, W, tb);
      ctx.fillStyle = "#fff"; ctx.font = "700 " + Math.round(tb * .42) + "px Segoe UI, Helvetica, Arial, sans-serif"; ctx.textBaseline = "middle"; wrapText(ctx, P.title, W * .04, tb / 2, W * .92, tb * .5, 1);
      var ah = H - tb - cb - lg, aw = W;
      svg.setAttribute("width", aw); svg.setAttribute("height", ah);
      var str = new XMLSerializer().serializeToString(svg); svg.removeAttribute("width"); svg.removeAttribute("height");
      var img = new Image(), url = URL.createObjectURL(new Blob([str], {type: "image/svg+xml"}));
      img.onload = function() { ctx.drawImage(img, 0, tb, aw, ah); URL.revokeObjectURL(url);
        var y0 = tb + ah; ctx.fillStyle = "#E1E8EA"; ctx.fillRect(0, y0, W, 2); ctx.textBaseline = "top";
        ctx.fillStyle = "#008A82"; ctx.font = "700 " + Math.round(cb * .13) + "px Segoe UI, Helvetica, Arial, sans-serif"; ctx.fillText(capN.textContent, W * .04, y0 + cb * .1);
        ctx.fillStyle = "#002C3C"; ctx.font = "700 " + Math.round(cb * (portrait ? .2 : .22)) + "px Segoe UI, Helvetica, Arial, sans-serif"; wrapText(ctx, capT.textContent, W * .04, y0 + cb * .3, W * .92, cb * .25, 2);
        if (capD.textContent) { ctx.fillStyle = capD.style.color || "#1E8449"; ctx.font = "600 " + Math.round(cb * .14) + "px Segoe UI, Helvetica, Arial, sans-serif"; wrapText(ctx, capD.textContent, W * .04, y0 + cb * .8, W * .92, cb * .16, 1); }
        var x = W * .04, ly = H - lg * .55; ctx.font = Math.round(lg * .38) + "px Segoe UI, Helvetica, Arial, sans-serif"; ctx.textBaseline = "middle";
        Object.keys(P.types).forEach(function(t) { ctx.fillStyle = P.types[t].color; ctx.beginPath(); ctx.arc(x + 6, ly, 6, 0, 7); ctx.fill(); ctx.fillStyle = "#4A5A63"; ctx.fillText(P.types[t].label, x + 16, ly); x += ctx.measureText(P.types[t].label).width + 40; });
        ctx.fillStyle = "#008A82"; ctx.textAlign = "right"; ctx.fillText("atera-analytics.co.uk", W * .96, ly); ctx.textAlign = "left"; res(); };
      img.onerror = function() { URL.revokeObjectURL(url); res(); }; img.src = url; });
  }
  root.__tdsFrame = function(W, H) { var cv = document.createElement("canvas"); cv.width = W; cv.height = H; var ctx = cv.getContext("2d"); return drawFrame(ctx, W, H).then(function() { return cv.toDataURL("image/png"); }); };   // test hook
  function sleep(ms) { return new Promise(function(r) { setTimeout(r, Math.max(0, ms)); }); }
  function record() {
    if (recording) return; if (!window.MediaRecorder || !HTMLCanvasElement.prototype.captureStream) { msg.textContent = "This browser cannot record video (try Chrome or Edge)."; return; }
    var portrait = sFrm.value === "portrait", W = portrait ? 1080 : 1920, H = portrait ? 1350 : 1080, cv = document.createElement("canvas"); cv.width = W; cv.height = H;
    var ctx = cv.getContext("2d"), stream = cv.captureStream(0), track = stream.getVideoTracks()[0];
    var types = ["video/mp4;codecs=avc1", "video/mp4", "video/webm;codecs=vp9", "video/webm"], mime = types.filter(function(t) { return MediaRecorder.isTypeSupported(t); })[0] || "";
    var rec = new MediaRecorder(stream, mime ? {mimeType: mime, videoBitsPerSecond: 8000000} : {}), chunks = [];
    rec.ondataavailable = function(e) { if (e.data && e.data.size) chunks.push(e.data); };
    rec.onstop = function() { var ext = /mp4/.test(mime) ? "mp4" : "webm", blob = new Blob(chunks, {type: mime || "video/webm"});
      recording = false; bRec.disabled = false; bPlay.innerHTML = "&#9654; Replay";
      var tgt = root.closest(".export-capture-target");
      if (window.bosSaveVideo && tgt && tgt.id) { msg.textContent = "Saving the video in the folder of this design..."; window.bosSaveVideo(tgt.id, blob, ext, function (t, open) { msg.textContent = t; if (open) msg.insertAdjacentHTML("beforeend", open); }); return; }
      var a = document.createElement("a"); a.href = URL.createObjectURL(blob); a.download = (P.title || "animation").replace(/[^A-Za-z0-9 _-]+/g, "").trim() + "." + ext; document.body.appendChild(a); a.click(); a.remove();
      msg.textContent = "Video downloaded (" + ext.toUpperCase() + ")."; };
    recording = true; bRec.disabled = true; playing = false; msg.textContent = "Recording - keep this tab open...";
    var done = false; run(0).then(function() { done = true; }); rec.start();
    var f = 0, tail = 30, t0 = performance.now(), step = 1000 / 30 * speed;
    (function next() { tick(step); drawFrame(ctx, W, H).then(function() { f++; var due = t0 + f * 1000 / 30; return sleep(due - performance.now()); }).then(function() {
      if (track.requestFrame) track.requestFrame(); if (done) tail--; if (tail > 0) next(); else setTimeout(function() { rec.stop(); }, 300); }); })();
  }
})();
)---"
