# R/utils_library.R
# ============================================================
# Library: one place to find, link, review and reuse everything the app has saved.
#   * Storage: library objects (links, review decks, decisions) are designs in the Technical Designs table
#     (design_group lib_link / lib_deck / lib_decision, the object as JSON in extras_json, newest row per design_id
#     wins, change_type "delete" removes it), so the R app and the phone app share them through BigQuery.
#     A copy is also kept on this computer (tools::R_user_dir(...,"data")/library.json): the Library works without
#     BigQuery, and items made offline are uploaded the next time BigQuery is connected.
#   * Search across every suite's table, the Google Drive manifest and the library itself; "Ask your library" lets
#     the Editing Tool answer from the search results only, citing them as [1], [2], ...
#   * Review cards with SM-2 spaced repetition, the decision journal with a pre-mortem, the template gallery,
#     and import / export (Kindle and Readwise highlights in; Markdown for Obsidian, Mermaid, CSV and Anki out).
# ============================================================

LIB_GROUPS <- c(link = "lib_link", deck = "lib_deck", decision = "lib_decision")
LIB_KIND_LABELS <- c(link = "Link", deck = "Review deck", decision = "Decision")

# suite -> what the search reads, and the tab where its items are shown
LIB_SUITES <- c(books = "Book Summary", flex = "Flex Table", mindmap = "Mind Map", kg = "Knowledge Graph", sankey = "Sankey Graph",
                diagram = "Strategic Analysis", sixsigma = "Six Sigma Analysis", techdesign = "Technical Designs",
                drive = "Google Drive files", library = "Library (decisions and decks)")
LIB_OPEN_TAB <- c(books = "visualizations", flex = "table_viewer", mindmap = "visualize_mindmap", kg = "visualize_kg_d3", sankey = "sankey_visualizations",
                  diagram = "diagram_visualizations", sixsigma = "sixsigma_visualizations", techdesign = "techdesign_library",
                  library_decision = "lib_decisions", library_deck = "lib_review")

lib_now <- function() format(Sys.time(), "%Y-%m-%dT%H:%M:%S")
lib_today <- function() format(Sys.Date(), "%Y-%m-%d")
lib_new_id <- function(kind) paste0(kind, "_", format(Sys.time(), "%Y%m%d%H%M%S"), "_", paste(sample(c(letters, 0:9), 5, TRUE), collapse = ""))
lib_chr <- function(x, default = "") { if (is.null(x) || length(x) == 0 || (length(x) == 1 && is.na(x))) default else paste(as.character(x), collapse = " ") }

# ---- local copy ----------------------------------------------------------------------------------
lib_local_path <- function() file.path(tools::R_user_dir("BooksNetworksStrategySixS", "data"), "library.json")
lib_local_read <- function(path = lib_local_path()) {
  if (!file.exists(path)) return(list())
  x <- tryCatch(jsonlite::fromJSON(path, simplifyVector = FALSE), error = function(e) list())
  if (is.list(x)) x else list()
}
lib_local_write <- function(items, path = lib_local_path()) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  writeLines(jsonlite::toJSON(items, auto_unbox = TRUE, null = "null", na = "null", pretty = TRUE), path, useBytes = TRUE)
  invisible(TRUE)
}

# Bumped on every save / delete, so each Library tab reloads when another one changed something.
LIB_CHANGED <- shiny::reactiveVal(0)
lib_touch <- function() shiny::isolate(LIB_CHANGED(LIB_CHANGED() + 1))

lib_bq_on <- function(api) isTRUE(api$bq_authenticated) || isTRUE(api$bq_connected)

# one library object -> one Technical Designs row
lib_to_row <- function(obj, change_type = "update") {
  data.frame(design_id = obj$id, design_group = LIB_GROUPS[[obj$kind]], design_type = obj$kind, name = lib_chr(obj$title, obj$id), variant = "",
             title = lib_chr(obj$title, obj$id), summary = substr(lib_chr(obj$summary), 1, 500), when_to_use = "", when_not_to_use = "",
             complexity_level = "", tags = lib_chr(obj$tags), diagram_kind = "library", components_json = "[]", connections_json = "[]",
             flow_steps_json = "[]", tradeoffs_json = "[]", references_json = "[]",
             extras_json = as.character(jsonlite::toJSON(obj, auto_unbox = TRUE, null = "null", na = "null")),
             schema_version = 1L, change_type = change_type, created_by = "library", stringsAsFactors = FALSE)
}

lib_from_extras <- function(txt) {
  if (is.null(txt) || is.na(txt) || !nzchar(txt)) return(NULL)
  tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE), error = function(e) NULL)
}

# Save (create or update) one object. Returns the object as saved; obj$synced says whether BigQuery has it.
lib_put <- function(api, obj, kind = obj$kind, upload = TRUE) {
  obj$kind <- kind
  if (is.null(obj$id) || !nzchar(obj$id)) obj$id <- lib_new_id(kind)
  if (is.null(obj$created)) obj$created <- lib_now()
  obj$updated <- lib_now()
  obj$synced <- FALSE
  if (upload && lib_bq_on(api)) {
    ok <- tryCatch({ api$bq_insert_techdesign(lib_to_row(obj)); TRUE }, error = function(e) { cat("[Library] BigQuery save failed:", app_err_text(e), "\n"); FALSE })
    obj$synced <- ok
  }
  items <- lib_local_read(); items[[obj$id]] <- obj; lib_local_write(items)
  lib_touch()
  obj
}

lib_delete <- function(api, obj) {
  if (lib_bq_on(api) && isTRUE(obj$synced %||% TRUE))
    tryCatch(api$bq_insert_techdesign(lib_to_row(obj, change_type = "delete")), error = function(e) cat("[Library] BigQuery delete failed:", app_err_text(e), "\n"))
  items <- lib_local_read(); items[[obj$id]] <- NULL; lib_local_write(items)
  lib_touch()
  invisible(TRUE)
}

# All objects of one kind: BigQuery (newest row per id) merged with the local copy; items only on this computer are
# uploaded now when BigQuery is connected.
lib_all <- function(api, kind) {
  local <- Filter(function(o) identical(o$kind, kind), lib_local_read())
  out <- list()
  if (lib_bq_on(api)) {
    d <- tryCatch(api$bq_query(sprintf(
      "SELECT design_id, change_type, extras_json FROM `%s` WHERE design_group = '%s' QUALIFY ROW_NUMBER() OVER (PARTITION BY design_id ORDER BY id DESC) = 1",
      api$bq_full_table_techdesign, LIB_GROUPS[[kind]])), error = function(e) NULL)
    if (is.data.frame(d) && nrow(d)) {
      deleted <- d$design_id[d$change_type == "delete"]
      for (i in which(d$change_type != "delete")) { o <- lib_from_extras(d$extras_json[i]); if (!is.null(o)) { o$synced <- TRUE; out[[o$id]] <- o } }
      for (id in names(local)) {
        lo <- local[[id]]
        if (id %in% deleted) next
        if (is.null(out[[id]]) || (lib_chr(lo$updated) > lib_chr(out[[id]]$updated) && !isTRUE(lo$synced))) {
          up <- tryCatch({ api$bq_insert_techdesign(lib_to_row(lo)); TRUE }, error = function(e) FALSE)
          lo$synced <- up; out[[id]] <- lo
        }
      }
      items <- lib_local_read(); for (o in out) items[[o$id]] <- o
      for (id in deleted) items[[id]] <- NULL
      lib_local_write(items)
      return(lib_sort(out))
    }
  }
  lib_sort(local)
}
lib_sort <- function(x) { if (!length(x)) return(list()); x[order(vapply(x, function(o) lib_chr(o$updated), ""), decreasing = TRUE)] }

# ---- search ----------------------------------------------------------------------------------------
# One SQL per suite: every word must appear in the item's text; newest matching row per item.
lib_search_sql <- function(api, group, words, limit = 25) {
  like <- function(expr) paste(vapply(words, function(w) sprintf("LOWER(%s) LIKE '%%%s%%'", expr, safe_sql_escape(tolower(w))), ""), collapse = " AND ")
  cat_ <- function(...) paste0("CONCAT(", paste(sprintf("IFNULL(CAST(%s AS STRING), '')", c(...)), collapse = ", ' ', "), ")")
  spec <- switch(group,
    books = list(ref = "book_name", title = "book_name", where = cat_("author", "genre", "topic"), text = cat_("book_name", "author", "genre", "topic", "chapter", "section", "main_details", "reference_description"), snip = cat_("chapter", "section", "main_details")),
    flex = list(ref = "table_title", title = "table_title", where = cat_("category", "topic"), text = cat_("table_title", "category", "topic", "row_index", "columns_data", "notes"), snip = cat_("row_index", "columns_data")),
    mindmap = list(ref = "map_id", title = "map_title", where = cat_("category", "domain", "topic"), text = cat_("map_title", "category", "domain", "topic", "node_label", "node_content"), snip = cat_("node_label", "node_content")),
    kg = list(ref = "graph_id", title = "graph_title", where = cat_("category", "domain", "topic"), text = cat_("graph_title", "category", "domain", "topic", "entity_label", "entity_description", "predicate", "relationship_description"), snip = cat_("entity_label", "entity_description", "predicate", "relationship_description")),
    sankey = list(ref = "sankey_id", title = "title", where = cat_("category", "domain", "topic"), text = cat_("title", "category", "domain", "topic", "label_text", "sub_text", "items_packed"), snip = cat_("label_text", "sub_text")),
    diagram = list(ref = "diagram_id", title = "title", where = cat_("diagram_name", "category", "domain", "topic"), text = cat_("title", "diagram_name", "category", "domain", "topic", "label_text", "sub_text", "items_packed"), snip = cat_("label_text", "sub_text", "items_packed")),
    sixsigma = list(ref = "diagram_id", title = "title", where = cat_("diagram_name", "category", "domain", "topic"), text = cat_("title", "diagram_name", "category", "domain", "topic", "label_text", "sub_text", "items_packed"), snip = cat_("label_text", "sub_text", "items_packed")),
    techdesign = list(ref = "design_id", title = "title", where = cat_("design_group", "design_type"), text = cat_("title", "name", "summary", "tags", "design_type", "components_json"), snip = cat_("summary"), extra = "design_group NOT LIKE 'lib_%' AND change_type != 'delete'"),
    NULL)
  if (is.null(spec)) return(NULL)
  cond <- like(spec$text); if (!is.null(spec$extra)) cond <- paste(cond, "AND", spec$extra)
  sprintf("SELECT '%s' AS suite, CAST(%s AS STRING) AS ref, CAST(%s AS STRING) AS title, %s AS place, SUBSTR(%s, 1, 700) AS snippet, CAST(created_at AS STRING) AS created_at,
           COUNT(*) OVER (PARTITION BY %s) AS hits
           FROM `%s` WHERE %s
           QUALIFY ROW_NUMBER() OVER (PARTITION BY %s ORDER BY created_at DESC) = 1
           ORDER BY created_at DESC LIMIT %d",
          group, spec$ref, spec$title, spec$where, spec$snip, spec$ref, api[[paste0("bq_full_table_", group)]], cond, spec$ref, as.integer(limit))
}

lib_search_words <- function(query) { w <- unique(tolower(strsplit(trimws(query), "\\s+")[[1]])); w[nchar(w) >= 2] }

# a data frame: suite, ref, title, place, snippet, created_at, hits  (in the order the suites were asked for)
lib_search <- function(api, query, suites = names(LIB_SUITES), limit = 25) {
  words <- lib_search_words(query)
  empty <- data.frame(suite = character(), ref = character(), title = character(), place = character(), snippet = character(), created_at = character(), hits = integer(), stringsAsFactors = FALSE)
  if (!length(words)) return(empty)
  parts <- list()
  if (lib_bq_on(api)) for (g in intersect(suites, api$bq_group_names())) {
    d <- tryCatch(api$bq_query(lib_search_sql(api, g, words, limit)), error = function(e) { cat("[Library] search of", g, "skipped:", app_err_text(e), "\n"); NULL })
    if (is.data.frame(d) && nrow(d)) parts[[g]] <- data.frame(lapply(d[, names(empty)], function(x) if (is.numeric(x)) as.integer(x) else as.character(x)), stringsAsFactors = FALSE)
  }
  hit <- function(txt) all(vapply(words, function(w) grepl(w, tolower(txt), fixed = TRUE), logical(1)))
  if ("drive" %in% suites && exists("gd_ready") && gd_ready()) {
    m <- tryCatch(gd_manifest_read(), error = function(e) NULL)
    if (is.data.frame(m) && nrow(m)) {
      txt <- apply(m, 1, paste, collapse = " "); k <- which(vapply(txt, hit, logical(1)))
      if (length(k)) parts$drive <- data.frame(suite = "drive", ref = as.character(m$web_link[k] %||% ""), title = as.character(m$file_name[k] %||% m[[1]][k]),
                                               place = as.character(paste(m$main_group[k] %||% "", m$title[k] %||% "", sep = " / ")),
                                               snippet = as.character(m$sub_tab[k] %||% ""), created_at = as.character(m$saved_at[k] %||% ""), hits = 1L, stringsAsFactors = FALSE)[seq_len(min(length(k), limit)), , drop = FALSE]
    }
  }
  if ("library" %in% suites) {
    objs <- c(lib_all(api, "decision"), lib_all(api, "deck"))
    rows <- Filter(Negate(is.null), lapply(objs, function(o) {
      txt <- if (o$kind == "decision") paste(o$title, o$decision, o$why, o$outcome, o$lessons, o$notes) else paste(o$title, paste(vapply(o$cards %||% list(), function(c) paste(c$q, c$a), ""), collapse = " "))
      if (!hit(lib_chr(txt))) return(NULL)
      data.frame(suite = paste0("library_", o$kind), ref = o$id, title = lib_chr(o$title), place = LIB_KIND_LABELS[[o$kind]],
                 snippet = substr(lib_chr(if (o$kind == "decision") paste(o$decision, "-", o$why) else sprintf("%d cards", length(o$cards %||% list()))), 1, 700),
                 created_at = lib_chr(o$updated), hits = 1L, stringsAsFactors = FALSE)
    }))
    if (length(rows)) parts$library <- do.call(rbind, rows)
  }
  if (!length(parts)) return(empty)
  out <- do.call(rbind, parts); rownames(out) <- NULL
  out$title[!nzchar(out$title) | is.na(out$title)] <- out$ref[!nzchar(out$title) | is.na(out$title)]
  out
}

lib_suite_label <- function(s) { s <- as.character(s); ifelse(s %in% names(LIB_SUITES), LIB_SUITES[s], ifelse(grepl("^library_", s), paste("Library:", LIB_KIND_LABELS[sub("^library_", "", s)]), s)) }

# "Ask your library": the Editing Tool answers from the numbered search results only
lib_ask_prompt <- function(question, results, max_chars = 900) {
  ctx <- vapply(seq_len(nrow(results)), function(i) sprintf("[%d] %s | %s | %s\n%s", i, lib_suite_label(results$suite[i]), results$title[i], results$place[i],
                                                                substr(gsub("\\s+", " ", results$snippet[i]), 1, max_chars)), "")
  lib_ask_prompt_text(question, paste(ctx, collapse = "\n\n"))
}
# the prompt with the items already written out (exported to the phone app as a template)
lib_ask_prompt_text <- function(question, items_text) {
  paste0(
    "You answer questions about the user's own saved work (book summaries, tables, mind maps, knowledge graphs, strategy and Six Sigma diagrams, technical designs, decisions).\n",
    "Use ONLY the numbered items below. After every sentence that uses an item, cite it as [n] (several: [1][3]). ",
    "If the items do not answer the question, say so plainly and say what is missing; never fill gaps from general knowledge. ",
    "Keep it short: at most 8 sentences, then one line 'Look next:' naming the most useful item(s).\n\n",
    "ITEMS:\n", items_text, "\n\nQUESTION: ", trimws(question), "\n")
}

# [n] in the answer -> the title of item n, as a hover tip
lib_render_answer <- function(answer, results) {
  esc <- htmltools::htmlEscape(answer)
  esc <- gsub("\n", "<br>", esc, fixed = TRUE)
  for (i in rev(seq_len(nrow(results)))) {
    tip <- htmltools::htmlEscape(paste(lib_suite_label(results$suite[i]), "-", results$title[i]))
    esc <- gsub(sprintf("[%d]", i), sprintf("<sup class='lib-cite' title='%s'>[%d]</sup>", tip, i), esc, fixed = TRUE)
  }
  htmltools::HTML(esc)
}

# ---- links between items -----------------------------------------------------------------------------
lib_link_obj <- function(a, b, note = "") list(kind = "link", title = paste(a$title, "<->", b$title), a = a, b = b, note = note,
                                                 summary = note, tags = paste(a$suite, b$suite, sep = ","))
lib_item_key <- function(x) paste(x$suite, x$ref, sep = "::")

# SVG of the links: items on a circle, one line per link (no JavaScript needed, exports like the other diagrams)
lib_links_svg <- function(links, width = 1100) {   # Hub (WP6): grouped by suite, curved labelled links, legend, computed facts
  if (!length(links)) return(htmltools::HTML("<p style='color:#7f8c8d'>No links yet. Link two items in Search and Ask.</p>"))
  nodes <- list(); for (l in links) for (e in list(l$a, l$b)) nodes[[lib_item_key(e)]] <- e
  keys <- names(nodes); suites <- vapply(nodes, function(e) lib_chr(e$suite), ""); o <- order(suites, vapply(nodes, function(e) lib_chr(e$title), "")); keys <- keys[o]; n <- length(keys)
  deg <- setNames(rep(0L, n), keys); for (l in links) { deg[lib_item_key(l$a)] <- deg[lib_item_key(l$a)] + 1L; deg[lib_item_key(l$b)] <- deg[lib_item_key(l$b)] + 1L }
  h <- max(460, min(900, 300 + n * 18)); cx <- width / 2; cy <- h / 2; r <- min(cx - 230, cy - 50)
  us <- unique(suites[o]); gap <- if (length(us) > 1) 0.18 else 0; tot <- 2 * pi - gap * length(us); step <- tot / max(1, n)
  pos <- list(); a <- -pi / 2; prev <- NULL
  for (k in keys) { s0 <- lib_chr(nodes[[k]]$suite); if (!is.null(prev) && s0 != prev) a <- a + gap; pos[[k]] <- c(cx + r * cos(a), cy + r * sin(a), a); a <- a + step; prev <- s0 }
  pal <- if (exists("HUB_PAL")) unname(HUB_PAL) else c("#008A82", "#2E86C1", "#8E44AD", "#E67E22", "#27AE60", "#C0392B", "#B7950B", "#2C3E50")
  scol <- setNames(pal[(seq_along(us) - 1) %% length(pal) + 1], us)
  esc <- function(x) htmltools::htmlEscape(lib_chr(x))
  mids <- t(vapply(links, function(l) { p <- pos[[lib_item_key(l$a)]]; q <- pos[[lib_item_key(l$b)]]; mx <- (p[1] + q[1]) / 2 * 0.8 + cx * 0.2; my <- (p[2] + q[2]) / 2 * 0.8 + cy * 0.2
    c((p[1] + q[1]) / 4 + mx / 2, (p[2] + q[2]) / 4 + my / 2) }, c(0, 0)))
  if (exists("hc_place") && nrow(mids) > 1) mids[, 2] <- hc_place(mids[, 1], mids[, 2], 15, 90)
  li <- 0
  lines <- vapply(links, function(l) { li <<- li + 1; p <- pos[[lib_item_key(l$a)]]; q <- pos[[lib_item_key(l$b)]]; mx <- (p[1] + q[1]) / 2 * 0.8 + cx * 0.2; my <- (p[2] + q[2]) / 2 * 0.8 + cy * 0.2
    same <- identical(lib_chr(l$a$suite), lib_chr(l$b$suite)); c0 <- if (same) scol[[lib_chr(l$a$suite)]] else "#4A5A63"
    note <- substr(lib_chr(l$note), 1, 28)
    paste0(sprintf("<path d='M%.1f,%.1f Q%.1f,%.1f %.1f,%.1f' fill='none' stroke='%s' stroke-opacity='0.55' stroke-width='2'%s><title>%s</title></path>", p[1], p[2], mx, my, q[1], q[2], c0, if (same) "" else " stroke-dasharray='5 4'", esc(l$note)),
           if (nzchar(note)) sprintf("<text x='%.1f' y='%.1f' font-size='10.5' text-anchor='middle' fill='#4A5A63' style='paint-order:stroke' stroke='#fff' stroke-width='3'>%s</text>", mids[li, 1], mids[li, 2], esc(note)) else "") }, "")
  dots <- vapply(keys, function(k) { p <- pos[[k]]; e <- nodes[[k]]; c0 <- scol[[lib_chr(e$suite)]]; ang <- p[3]
    right <- cos(ang) >= 0; lab <- lib_chr(e$title); lab <- if (nchar(lab) > 36) paste0(substr(lab, 1, 35), "\u2026") else lab
    sprintf("<g><circle cx='%.1f' cy='%.1f' r='%.1f' fill='%s' stroke='#fff' stroke-width='2'><title>%s</title></circle><text x='%.1f' y='%.1f' font-size='12' text-anchor='%s' fill='#002C3C'>%s</text></g>",
            p[1], p[2], 6 + 2 * min(5, deg[[k]]), c0, esc(paste(lib_suite_label(e$suite), "-", e$title)), p[1] + (if (right) 14 else -14) , p[2] + 4, if (right) "start" else "end", esc(lab)) }, "")
  leg <- paste(vapply(us, function(u) sprintf("<span style='display:inline-flex;align-items:center;gap:6px;margin-right:14px'><span style='width:12px;height:12px;border-radius:6px;background:%s;display:inline-block'></span>%s (%d)</span>",
                                             scol[[u]], esc(lib_suite_label(u)), sum(suites == u)), ""), collapse = "")
  cross <- sum(vapply(links, function(l) !identical(lib_chr(l$a$suite), lib_chr(l$b$suite)), TRUE)); top <- head(sort(deg, decreasing = TRUE), 3)
  stats <- c(sprintf("%d items in %d suites, %d links (%d connect different suites, dashed)", n, length(us), length(links), cross),
             sprintf("Most connected: %s", paste(sprintf("%s (%d)", vapply(names(top), function(k) esc(nodes[[k]]$title), ""), top), collapse = "; ")),
             sprintf("%d item(s) have a single link; dot size grows with the number of links", sum(deg == 1)))
  svg <- sprintf("<svg viewBox='0 0 %d %d' width='100%%' role='img' aria-label='%s' style='display:block;max-width:%dpx;font-family:Segoe UI,Arial,sans-serif'>%s%s</svg>",
                 width, h, esc(sprintf("Links map: %d items, %d links", n, length(links))), width, paste(lines, collapse = ""), paste(dots, collapse = ""))
  htmltools::HTML(if (exists("hc_card")) hc_card("Library links", svg, paste0("<div style='font-size:12px;color:#002C3C;margin:2px 0 6px'>", leg, "</div>"), stats) else svg)
}

# ---- review cards (SM-2) ------------------------------------------------------------------------------
lib_card <- function(q, a, src = "") list(id = paste(sample(c(letters, 0:9), 8, TRUE), collapse = ""), q = q, a = a, src = src,
                                          ef = 2.5, interval = 0L, reps = 0L, due = lib_today(), last = "")

# grade: 1 Again, 3 Hard, 4 Good, 5 Easy (SM-2 quality)
lib_sm2 <- function(card, grade, today = Sys.Date()) {
  q <- as.integer(grade); ef <- as.numeric(card$ef %||% 2.5); reps <- as.integer(card$reps %||% 0L); iv <- as.integer(card$interval %||% 0L)
  if (q < 3) { reps <- 0L; iv <- 1L }
  else { reps <- reps + 1L; iv <- if (reps == 1L) 1L else if (reps == 2L) 6L else as.integer(round(iv * ef)); if (q == 3) iv <- max(1L, as.integer(round(iv * 0.8))) }
  ef <- max(1.3, ef + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02)))
  card$ef <- round(ef, 3); card$reps <- reps; card$interval <- iv
  card$due <- format(as.Date(today) + iv, "%Y-%m-%d"); card$last <- format(as.Date(today), "%Y-%m-%d")
  card
}
lib_due_cards <- function(deck, today = lib_today()) Filter(function(c) lib_chr(c$due, today) <= today, deck$cards %||% list())
lib_due_count <- function(decks, today = lib_today()) sum(vapply(decks, function(d) length(lib_due_cards(d, today)), 0L))

# cards straight from a book's stored rows: chapter / section -> key idea
lib_cards_from_book <- function(rows) {
  if (!is.data.frame(rows) || !nrow(rows)) return(list())
  lapply(seq_len(nrow(rows)), function(i) {
    ch <- lib_chr(rows$chapter[i]); se <- lib_chr(rows$section[i]); md <- lib_chr(rows$main_details[i])
    q <- paste0(if (nzchar(ch)) ch else "", if (nzchar(se)) paste0(if (nzchar(ch)) " - " else "", se) else "", ": what is the key idea?")
    a <- md; if (has_real_value(rows$formula[i])) a <- paste0(a, "\nFormula: ", rows$formula[i])
    lib_card(q, substr(a, 1, 1500), src = paste(ch, se, sep = " / "))
  })
}

lib_cards_prompt <- function(title, text, n = 12) paste0(
  "Write ", n, " flashcards that help someone remember the most useful ideas of '", title, "'. ",
  "Each card tests ONE idea, the question is specific (not 'what is chapter 3 about'), the answer is at most 2 sentences and can be checked against the notes. ",
  "Use only the notes below.\n\nOUTPUT FORMAT (plain text, nothing else):\nQ: <question>\nA: <answer>\n\nQ: ...\n\nNOTES:\n", substr(text, 1, 24000), "\n")

lib_parse_cards <- function(text, src = "Editing Tool") {
  blocks <- strsplit(gsub("\r", "", text), "\n\\s*\n")[[1]]
  out <- list()
  for (b in blocks) {
    q <- sub("^\\s*Q:\\s*", "", regmatches(b, regexpr("(?m)^\\s*Q:.*$", b, perl = TRUE)))
    a <- regmatches(b, regexpr("(?s)A:.*$", b, perl = TRUE))
    if (length(q) && length(a) && nzchar(trimws(q))) out[[length(out) + 1]] <- lib_card(trimws(q), trimws(sub("^A:\\s*", "", a)), src)
  }
  out
}

# ---- decision journal ---------------------------------------------------------------------------------
LIB_OUTCOMES <- c("Not reviewed yet" = "", "Went well" = "good", "Partly" = "partly", "Went badly" = "bad")

lib_premortem_prompt <- function(o) paste0(
  "Run a pre-mortem and a red-team review of this decision. Be concrete, specific to this situation, and honest; no generic advice.\n\n",
  "DECISION: ", lib_chr(o$decision), "\nOPTIONS CONSIDERED: ", lib_chr(o$options), "\nCHOSEN: ", lib_chr(o$chosen), "\nWHY: ", lib_chr(o$why),
  "\nEXPECTED OUTCOME: ", lib_chr(o$expected), "\nCONFIDENCE: ", lib_chr(o$confidence), "%\nREVIEW DATE: ", lib_chr(o$review_date),
  if (nzchar(lib_chr(o$notes))) paste0("\nNOTES: ", substr(lib_chr(o$notes), 1, 4000)) else "", "\n\n",
  "Imagine it is the review date and the decision turned out badly. Write, with these exact headings:\n",
  "1. Most likely failure stories (4-6, one line each, most likely first)\n",
  "2. Early warning signs to watch (with what to measure)\n",
  "3. Assumptions to test before committing (and the cheapest test for each)\n",
  "4. The strongest case for a different option\n",
  "5. What would change my mind\n",
  "6. Mitigations and a fallback plan\n",
  "7. Verdict: proceed / proceed with changes / reconsider, and one sentence why\n")

# from a saved Hard Decision Questions Wheel (component rows) to a draft decision
lib_decision_from_wheel <- function(components) {
  m <- qw_model(components)
  qa <- unlist(lapply(seq_along(QW_QUESTIONS), function(k) { a <- m$answers[[k]]; if (is.null(a) || !nzchar(a$answer %||% "")) NULL else sprintf("- %s %s", QW_QUESTIONS[[k]]$q, a$answer) }))
  list(kind = "decision", title = lib_chr(m$title), decision = if (nzchar(m$decision)) m$decision else lib_chr(m$title),
       why = lib_chr(m$verdict$text), notes = paste(qa, collapse = "\n"), confidence = 60, decide_date = lib_today(),
       review_date = format(Sys.Date() + 90, "%Y-%m-%d"), outcome_rating = "", source = list(suite = "diagram", ref = lib_chr(components$diagram_id[1])))
}

lib_calibration <- function(decisions) {
  rv <- Filter(function(o) nzchar(lib_chr(o$outcome_rating)), decisions)
  if (!length(rv)) return(NULL)
  conf <- vapply(rv, function(o) suppressWarnings(as.numeric(lib_chr(o$confidence, "NA"))), 0)
  good <- vapply(rv, function(o) switch(lib_chr(o$outcome_rating), good = 1, partly = 0.5, 0), 0)
  list(n = length(rv), mean_conf = mean(conf, na.rm = TRUE), success = 100 * mean(good))
}

# ---- template gallery -----------------------------------------------------------------------------------
lib_gallery <- function() {
  rows <- list()
  add <- function(suite, group, id, name, desc, action) rows[[length(rows) + 1]] <<- data.frame(Suite = suite, Group = group, Name = name, Description = desc, action = action, id = id, stringsAsFactors = FALSE)
  sd <- if (exists("DIAGRAM_TYPE_SHORT_DESC")) DIAGRAM_TYPE_SHORT_DESC else character()
  for (g in names(DIAGRAM_TYPES_BY_GROUP)) for (t in DIAGRAM_TYPES_BY_GROUP[[g]])
    add("Strategic Analysis", unname(DIAGRAM_GROUP_LABELS[g] %||% g), t, unname(DIAGRAM_TYPE_LABELS[t] %||% t), unname(sd[t] %||% ""), "diagram")
  ss <- if (exists("SIXSIGMA_TYPE_SHORT_DESC")) SIXSIGMA_TYPE_SHORT_DESC else character()
  for (g in names(SIXSIGMA_TYPES_BY_GROUP)) for (t in SIXSIGMA_TYPES_BY_GROUP[[g]])
    add("Six Sigma Analysis", unname(SIXSIGMA_GROUP_LABELS[g] %||% g), t, unname(SIXSIGMA_TYPE_LABELS[t] %||% t), unname(ss[t] %||% ""), "sixsigma")
  for (g in intersect(names(TD_GROUP_TAB), names(TD_CATALOG))) for (t in names(TD_CATALOG[[g]])) {
    gl <- TD_CATALOG[[g]][[t]]$guidance %||% ""; first <- trimws(strsplit(trimws(gl), "\n")[[1]][1] %||% "")
    add("Technical Designs", tools::toTitleCase(gsub("_", " ", g)), paste(g, t, sep = "::"), TD_CATALOG[[g]][[t]]$label, substr(sub("^DESIGN = ", "", first), 1, 220), "techdesign")
  }
  # worked examples that come with the app
  add("Worked example", "Strategic Analysis", "qw_template", "Hard Decision Questions Wheel (template)", "The 20 questions with their angles, ready to answer: opens in Bulk Import.", "example_wheel")
  for (f in tryCatch(names(td_seed_texts()), error = function(e) character()))
    add("Worked example", "Technical Designs", f, tools::toTitleCase(gsub("_", " ", f)), "A complete starter design: opens in Technical Designs > Bulk Import.", "example_td")
  for (nm in tryCatch(names(tdm_seed_files()), error = function(e) character()))
    add("Worked example", "Studios", nm, paste("Market Matrix:", nm), "Example matrix: open the Market Matrix and pick it under the examples.", "example_matrix")
  for (nm in tryCatch(names(ig_seed_files()), error = function(e) character()))
    add("Worked example", "Studios", nm, paste("Infographic:", nm), "Example infographic: open the Infographic Studio and pick it under the examples.", "example_ig")
  do.call(rbind, rows)
}

# ---- import ---------------------------------------------------------------------------------------------
# Kindle "My Clippings.txt" -> data frame book, author, location, text, added
lib_parse_kindle <- function(txt) {
  txt <- gsub("\r", "", sub("^\ufeff", "", txt))
  ents <- strsplit(txt, "\n?==========\n?", perl = TRUE)[[1]]
  rows <- lapply(ents, function(e) {
    l <- strsplit(trimws(e), "\n", fixed = TRUE)[[1]]; l <- sub("^\ufeff", "", l)
    if (length(l) < 3) return(NULL)
    head <- trimws(l[1]); meta <- trimws(l[2]); body <- trimws(paste(l[-(1:2)], collapse = " "))
    if (!nzchar(body) || grepl("Your Bookmark", meta, fixed = TRUE)) return(NULL)
    au <- if (grepl("\\(([^()]*)\\)\\s*$", head)) sub("^.*\\(([^()]*)\\)\\s*$", "\\1", head) else ""
    bk <- trimws(sub("\\s*\\([^()]*\\)\\s*$", "", head))
    loc <- trimws(sub("^.*?(page [0-9-]+|Location [0-9-]+|location [0-9-]+).*$", "\\1", meta, perl = TRUE)); if (identical(loc, meta)) loc <- ""
    added <- trimws(sub("^.*Added on\\s*", "", meta)); if (identical(added, meta)) added <- ""
    data.frame(book = bk, author = au, location = loc, text = body, added = added, note = grepl("Your Note", meta, fixed = TRUE), stringsAsFactors = FALSE)
  })
  rows <- Filter(Negate(is.null), rows)
  if (!length(rows)) return(data.frame(book = character(), author = character(), location = character(), text = character(), added = character(), note = logical()))
  do.call(rbind, rows)
}

# Readwise CSV export (Highlight, Book Title, Book Author, Location, Note, Highlighted at ...)
lib_parse_readwise <- function(path_or_text) {
  d <- tryCatch(if (file.exists(path_or_text)) utils::read.csv(path_or_text, stringsAsFactors = FALSE, check.names = FALSE, encoding = "UTF-8")
                else utils::read.csv(text = path_or_text, stringsAsFactors = FALSE, check.names = FALSE), error = function(e) NULL)
  if (!is.data.frame(d) || !"Highlight" %in% names(d)) return(NULL)
  g <- function(n) if (n %in% names(d)) as.character(d[[n]]) else rep("", nrow(d))
  data.frame(book = g("Book Title"), author = g("Book Author"), location = g("Location"), text = g("Highlight"), added = g("Highlighted at"),
             note = FALSE, stringsAsFactors = FALSE)
}

# highlights of one book -> Book Summary bulk-import text (read by parse_summary_text)
lib_highlights_to_summary <- function(h, genre = "Highlights", topic = "Imported highlights") {
  one <- function(x) gsub("[\r\n]+", " ", trimws(x))
  out <- c(sprintf("[%s]", one(h$book[1])), sprintf("[%s]", if (nzchar(one(h$author[1]))) one(h$author[1]) else "Unknown"), sprintf("[%s]", genre), sprintf("[%s]", topic), "")
  for (i in seq_len(nrow(h))) out <- c(out,
    sprintf("[chapter]: %s", if (nzchar(h$location[i])) one(h$location[i]) else sprintf("Highlight %d", i)),
    sprintf("[section]: Highlight %d", i),
    sprintf("[main_details]: %s", one(h$text[i])),
    sprintf("[reference_description]: %s highlight%s", if (isTRUE(h$note[i])) "Kindle note" else "Imported", if (nzchar(h$added[i])) paste0(", added ", one(h$added[i])) else ""), "")
  paste(out, collapse = "\n")
}

lib_cards_from_highlights <- function(h) lapply(seq_len(nrow(h)), function(i) {
  w <- strsplit(h$text[i], "\\s+")[[1]]; k <- max(4, ceiling(length(w) * 0.45))
  lib_card(paste0("Complete the highlight", if (nzchar(h$location[i])) paste0(" (", h$location[i], ")") else "", ": \"", paste(w[seq_len(min(k, length(w)))], collapse = " "), " ...\""),
           h$text[i], src = h$location[i])
})

# ---- export ---------------------------------------------------------------------------------------------
lib_md_escape <- function(x) gsub("([\\[\\]])", "\\\\\\1", lib_chr(x))
lib_slug <- function(x) { s <- gsub("[^A-Za-z0-9 _-]+", "", lib_chr(x)); s <- trimws(gsub("\\s+", " ", s)); if (!nzchar(s)) "untitled" else substr(s, 1, 80) }

# component rows of a Strategic / Six Sigma diagram -> Markdown (Obsidian: front matter, [[links]])
lib_components_md <- function(comp, suite = "diagram", links = list()) {
  title <- lib_chr(comp$title[1], lib_chr(comp$diagram_id[1]))
  fm <- c("---", sprintf("title: \"%s\"", gsub("\"", "'", title)), sprintf("type: %s", lib_chr(comp$diagram_type[1])), sprintf("suite: %s", LIB_SUITES[[suite]]),
          sprintf("category: \"%s\"", lib_chr(comp$category[1])), sprintf("domain: \"%s\"", lib_chr(comp$domain[1])), sprintf("topic: \"%s\"", lib_chr(comp$topic[1])),
          sprintf("id: %s", lib_chr(comp$diagram_id[1])), sprintf("exported: %s", lib_today()), "tags: [bnss, " %+% lib_chr(comp$diagram_type[1]) %+% "]", "---", "", paste("#", title), "")
  ord <- order(suppressWarnings(as.numeric(comp$sequence_order)), na.last = TRUE)
  body <- unlist(lapply(ord, function(i) {
    lab <- if (has_real_value(comp$label_text[i])) lib_chr(comp$label_text[i]) else ""; sub <- if (has_real_value(comp$sub_text[i])) lib_chr(comp$sub_text[i]) else ""
    its <- diagram_unpack_items(comp$items_packed[i] %||% "")
    if (!nzchar(lab) && !nzchar(sub) && !length(its)) return(NULL)
    c(sprintf("## %s%s", if (nzchar(lab)) lab else lib_chr(comp$component_type[i]), if (has_real_value(comp$value_numeric[i])) sprintf(" (%s%s)", format(comp$value_numeric[i]), if (has_real_value(comp$unit_label[i])) paste0(" ", comp$unit_label[i]) else "") else ""),
      if (nzchar(sub)) sub, if (length(its)) paste("-", its), "")
  }))
  rel <- lib_links_md(links, lib_chr(comp$diagram_id[1]))
  paste(c(fm, body, rel), collapse = "\n")
}
`%+%` <- function(a, b) paste0(a, b)

lib_links_md <- function(links, ref) {
  mine <- Filter(function(l) identical(lib_chr(l$a$ref), ref) || identical(lib_chr(l$b$ref), ref), links)
  if (!length(mine)) return(character())
  c("## Related", vapply(mine, function(l) { o <- if (identical(lib_chr(l$a$ref), ref)) l$b else l$a; sprintf("- [[%s]]%s", lib_slug(o$title), if (nzchar(lib_chr(l$note))) paste0(" - ", l$note) else "") }, ""), "")
}

# Mermaid mind map of a diagram (title -> components -> items)
lib_components_mermaid <- function(comp) {
  q <- function(x) gsub("[][(){}\"]", " ", substr(gsub("\\s+", " ", lib_chr(x)), 1, 80))
  out <- c("mindmap", sprintf("  root((%s))", q(lib_chr(comp$title[1], "Diagram"))))
  ord <- order(suppressWarnings(as.numeric(comp$sequence_order)), na.last = TRUE)
  for (i in ord) {
    if (identical(lib_chr(comp$component_type[i]), "title")) next
    lab <- lib_chr(comp$label_text[i]); if (!nzchar(lab)) next
    out <- c(out, sprintf("    %s", q(lab)))
    for (it in head(diagram_unpack_items(comp$items_packed[i] %||% ""), 8)) out <- c(out, sprintf("      %s", q(it)))
  }
  paste(out, collapse = "\n")
}

# Mermaid of a mind map (nodes with parent ids) or a knowledge graph (entities + relationships)
lib_tree_mermaid <- function(nodes) {
  q <- function(x) gsub("[\"]", "'", substr(gsub("\\s+", " ", lib_chr(x)), 1, 60))
  id <- function(x) paste0("n", gsub("[^A-Za-z0-9_]", "_", lib_chr(x)))
  out <- "graph TD"
  for (i in seq_len(nrow(nodes))) out <- c(out, sprintf("  %s[\"%s\"]", id(nodes$node_id[i]), q(nodes$node_label[i])))
  for (i in seq_len(nrow(nodes))) if (has_real_value(nodes$parent_node_id[i])) out <- c(out, sprintf("  %s --> %s", id(nodes$parent_node_id[i]), id(nodes$node_id[i])))
  paste(out, collapse = "\n")
}
lib_graph_mermaid <- function(ents, rels) {
  q <- function(x) gsub("[\"|]", "'", substr(gsub("\\s+", " ", lib_chr(x)), 1, 50))
  id <- function(x) paste0("e", gsub("[^A-Za-z0-9_]", "_", lib_chr(x)))
  out <- "graph LR"
  for (i in seq_len(nrow(ents))) out <- c(out, sprintf("  %s[\"%s\"]", id(ents$entity_id[i]), q(ents$entity_label[i])))
  for (i in seq_len(nrow(rels))) out <- c(out, sprintf("  %s -->|%s| %s", id(rels$source_entity_id[i]), q(rels$predicate[i]), id(rels$target_entity_id[i])))
  paste(out, collapse = "\n")
}

lib_book_md <- function(rows, links = list()) {
  b <- lib_chr(rows$book_name[1]); fm <- c("---", sprintf("title: \"%s\"", gsub("\"", "'", b)), sprintf("author: \"%s\"", lib_chr(rows$author[1])),
                                           sprintf("genre: \"%s\"", lib_chr(rows$genre[1])), sprintf("exported: %s", lib_today()), "tags: [bnss, book]", "---", "", paste("#", b), "")
  body <- unlist(lapply(seq_len(nrow(rows)), function(i) c(sprintf("## %s - %s", lib_chr(rows$chapter[i]), lib_chr(rows$section[i])), lib_chr(rows$main_details[i]),
    if (has_real_value(rows$formula[i])) paste0("\n$$", rows$formula[i], "$$\n"), if (has_real_value(rows$reference_url[i])) sprintf("Source: [%s](%s)", lib_md_escape(rows$reference_description[i] %||% rows$reference_url[i]), rows$reference_url[i]), "")))
  paste(c(fm, body, lib_links_md(links, b)), collapse = "\n")
}

lib_decisions_md <- function(decisions) {
  one <- function(o) c(sprintf("## %s", lib_chr(o$title)), sprintf("- **Decision:** %s", lib_chr(o$decision)), sprintf("- **Options:** %s", lib_chr(o$options)),
                       sprintf("- **Chosen:** %s", lib_chr(o$chosen)), sprintf("- **Why:** %s", lib_chr(o$why)), sprintf("- **Expected:** %s", lib_chr(o$expected)),
                       sprintf("- **Confidence:** %s%%  |  decided %s  |  review %s", lib_chr(o$confidence), lib_chr(o$decide_date), lib_chr(o$review_date)),
                       if (nzchar(lib_chr(o$outcome_rating))) sprintf("- **Outcome (%s):** %s", names(LIB_OUTCOMES)[match(o$outcome_rating, LIB_OUTCOMES)], lib_chr(o$outcome)),
                       if (nzchar(lib_chr(o$lessons))) sprintf("- **Lessons:** %s", lib_chr(o$lessons)),
                       if (nzchar(lib_chr(o$premortem))) c("", "### Pre-mortem", lib_chr(o$premortem)), "")
  paste(c("---", "title: Decision journal", sprintf("exported: %s", lib_today()), "tags: [bnss, decisions]", "---", "", "# Decision journal", "", unlist(lapply(decisions, one))), collapse = "\n")
}

# Anki "Basic" import: front;back (semicolon separated, quoted)
lib_deck_csv <- function(deck) {
  q <- function(x) paste0("\"", gsub("\"", "\"\"", lib_chr(x)), "\"")
  paste(c("#separator:Semicolon", "#html:false", vapply(deck$cards %||% list(), function(c) paste(q(c$q), q(c$a), q(paste("bnss", gsub("\\s+", "_", lib_chr(deck$title)))), sep = ";"), "")), collapse = "\n")
}

# start-up reminder (from the copy on this computer, so it costs no query): cards and decisions due today
lib_due_toast <- function() {
  items <- lib_local_read()
  decks <- Filter(function(o) identical(o$kind, "deck"), items); dec <- Filter(function(o) identical(o$kind, "decision"), items)
  nc <- lib_due_count(decks)
  nd <- sum(vapply(dec, function(o) !nzchar(lib_chr(o$outcome_rating)) && lib_chr(o$review_date, "9999") <= lib_today(), TRUE))
  msg <- c(if (nc > 0) sprintf("%d review card(s) due (Library > Review Cards)", nc), if (nd > 0) sprintf("%d decision(s) due for review (Library > Decision Journal)", nd))
  if (length(msg)) shiny::showNotification(paste(msg, collapse = "; "), type = "message", duration = 12)
}
