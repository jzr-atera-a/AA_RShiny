# tests/test_app.R - run from the app folder: Rscript tests/test_app.R
source("global.R")
stopifnot(length(REG$terms) == 4)
for (wid in names(WORKS)) {
  stopifnot(!is.null(ANA[[wid]]), !is.null(INS[[wid]]))
  stopifnot(WORKS[[wid]]$course %in% names(LAYOUT$courses))
  for (ch in INS[[wid]]$charts) if (ch$type %in% PLOTLY_TYPES) invisible(build_chart(ch))
}
for (id in names(DIAGRAMS)) stopifnot(!grepl("could not be drawn", diagram_svg(DIAGRAMS[[id]])))
for (w in names(STORY)) { stopifnot(w %in% names(WORKS))
  for (fr in STORY[[w]]$frames) if (fr$type %in% DIAGRAM_TYPES) stopifnot(!grepl("could not be drawn|Unknown", diagram_svg(fr))) else if (fr$type %in% PLOTLY_TYPES) invisible(build_chart(fr)) }
stopifnot(!dir.exists("www/slides"))
# story layer: every diagram gets a valid plan; written stories need no corrections
n_sc <- 0
for (d in c(DIAGRAMS, unlist(lapply(STORY, function(s) Filter(function(f) f$type %in% DIAGRAM_TYPES, s$frames)), recursive = FALSE))) {
  r <- diagram_render(d); stopifnot(r$ok, length(r$nodes) > 0)
  p <- story_plan(d, r); n_sc <- n_sc + length(p$scenes)
  stopifnot(p$scenes[[1]]$move == "build", p$scenes[[length(p$scenes)]]$move == "result", length(p$scenes) <= 14,
            all(vapply(p$scenes, function(s) s$move %in% STORY_MOVES, TRUE)))
  if (isTRUE(p$authored) && length(p$notes)) stop("written story needs corrections: ", d$title, ": ", paste(unlist(p$notes), collapse = "; "))
  for (s in p$scenes) for (h in s$hops) stopifnot(h$link %in% vapply(r$links, function(l) l$id, ""))   # packets only on real links
}
# deliberate mistakes are caught and reported
bad <- STORY$SIXS$frames[[6]]; bad$scenes <- list(list(move = "flow", flow = "i>zz>e"), list(move = "dance"), list(move = "drill", components = "u"), list(move = "scale", components = "r"))
nt <- unlist(story_plan(bad, diagram_render(bad))$notes)
stopifnot(any(grepl("unknown ids", nt)), any(grepl("unknown move", nt)), any(grepl("drill needs", nt)), any(grepl("scale must follow", nt)))
# extraction is free and offline: no API or OCR code paths
eng <- readLines("R/extract_engine.R"); stopifnot(!any(grepl("httr|api\\.anthropic|tesseract|base64enc", eng)))
for (c0 in all_courses()) { stopifnot(all(c0$diagrams %in% names(DIAGRAMS))); invisible(course_page_ui(c0$id, list(label = c0$term_label))) }
# unit tabs: every course file belongs to a course, every tab has a valid kind and title, every visual renders
n_tabs <- 0; n_vis <- 0; cids <- vapply(all_courses(), function(c0) c0$id, "")
for (cid in names(UNITS)) { stopifnot(cid %in% cids)
  for (t in UNITS[[cid]]$tabs) { n_tabs <- n_tabs + 1; stopifnot(t$kind %in% names(UNIT_KINDS), nzchar(t$title %||% ""), length(t$sources) > 0 || length(t$visuals) >= 0)
    for (w in unlist(t$works)) stopifnot(w %in% names(WORKS))
    for (v in c(t$visuals)) { n_vis <- n_vis + 1
      if (v$type %in% DIAGRAM_TYPES) stopifnot(diagram_render(v)$ok) else if (v$type %in% PLOTLY_TYPES) invisible(build_chart(v)) else invisible(html_block(v)) } }
  for (v in UNITS[[cid]]$overview$visuals) { n_vis <- n_vis + 1; if (v$type %in% DIAGRAM_TYPES) stopifnot(diagram_render(v)$ok) } }
stopifnot(length(unique(unlist(lapply(UNITS, function(u) vapply(u$tabs, function(t) t$uid, ""))))) == n_tabs)
ui <- create_ui()
shiny::testServer(create_server(), {
  session$setInputs(nav_go = "MBA10")
  session$setInputs(search_q = "blue ocean")
  stopifnot(grepl("Blue Ocean", as.character(output$search_results$html)))
  session$setInputs(search_q = "critical fractile")
  stopifnot(grepl("Unit|Concept", as.character(output$search_results$html)))
})

# ---- v2.0 study engine, compendium and self-contained checks ----
n_learn <- 0
for (cid in names(UNITS)) for (t in UNITS[[cid]]$tabs) if (t$kind %in% LEARN_KINDS) { n_learn <- n_learn + 1; invisible(as.character(learn_page_ui(LAYOUT$courses[[cid]], t))) }
stopifnot(n_learn >= 78)
for (cid in names(UNITS)) for (t in UNITS[[cid]]$tabs) for (v in t$visuals) stopifnot(nzchar(v$intro %||% ""))
for (S in SIMS) { r <- S$f(setNames(lapply(S$params, function(q) q$value), vapply(S$params, function(q) q$id, ""))); stopifnot(!is.null(r$plot), length(r$stats) > 0) }
stopifnot(length(SIMS) == 23, all(names(SIMS) %in% names(SIM_GUIDE)))
stopifnot(length(LAB_INDEX) >= 12)
invisible(as.character(compendium_ui("t"))); invisible(as.character(progress_ui("t")))
stopifnot(length(COMP$index) == 20, !is.null(WORKS$MBA130$prize))
for (r in COMP$index) stopifnot(identical(WORKS[[r$work]]$bound, paste0(r$from, "-", r$to)))
txt <- unlist(lapply(c(list.files("R", full.names = TRUE), "global.R", list.files("www/css", full.names = TRUE)), readLines, warn = FALSE))
stopifnot(!any(grepl("fonts.googleapis|cdn.jsdelivr|cdnjs", txt)), file.exists("www/katex/katex.min.js"), file.exists("www/ace/ace.js"), length(list.files("www/fonts", recursive = TRUE)) >= 20)
cat("All checks passed:", length(WORKS), "works,", length(DIAGRAMS), "diagrams,", sum(vapply(STORY, function(s) length(s$frames), 0)), "storyboard frames,", n_sc, "animated scenes,", length(LAYOUT$courses), "courses,", n_tabs, "unit tabs,", n_vis, "unit visuals,", n_learn, "study tabs,", length(SIMS), "simulators,", length(LAB_INDEX), "labs\n")
