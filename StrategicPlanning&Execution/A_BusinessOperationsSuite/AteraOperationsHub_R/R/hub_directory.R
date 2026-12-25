# =============================================================================
# R/hub_directory.R - the internal directory of every diagram the app can draw (1.4.38, owner's request 24 Dec 2026).
#
# Built from the app's own registries (never typed by hand), so a new diagram type appears here by itself:
#   Strategic Analysis, Six Sigma, Technical Designs (catalogue + Social Dynamics), Knowledge, Strategy Canvases,
#   infographic blocks, funding diagram kinds. For each: what it is, where it is made, how it animates, and what Claude
#   is always asked for. The quality results come from docs/diagram_qc.json, written by tests/hub/qc_all_diagrams.R.
# Shown in Start Here > Diagram Directory. hub_about() (the one-line description under a drawing) reads it too.
# =============================================================================
.hub_cut <- function(x, n = 260) { x <- trimws(gsub("\\s+", " ", x)); if (nchar(x) <= n) x else paste0(sub("[ ,;:(-]+[^ ]*$", "", substr(x, 1, n)), "...") }   # never in the middle of a word
hub_directory_rows <- function() {
  B <- if (exists("BNS_ENV")) BNS_ENV else globalenv(); g0 <- function(n) get0(n, envir = B, inherits = TRUE)
  cat <- if (exists("hub_reco_catalog", mode = "function")) hub_reco_catalog() else list()
  one <- function(id, key, label, suite, where, module, desc, anim) data.frame(id = id, key = key, label = label, suite = suite, where = where, module = module, desc = desc, anim = anim, stringsAsFactors = FALSE)
  how <- g0("HUB_ANIM_HOW"); kind <- g0("hub_anim_kind")
  sank <- "Dots flow along every link, from source to target"
  rows <- lapply(cat, function(r) {
    p <- strsplit(r$id, ":", fixed = TRUE)[[1]]; key <- p[length(p)]
    suite <- switch(p[1], strategy = "Strategic Analysis", sixsigma = "Six Sigma", td = if (p[2] == "social") "Technical Designs - Social Dynamics" else "Technical Designs", kn = "Knowledge and other")
    an <- if (p[1] %in% c("strategy", "sixsigma")) (if (key == "decision_questions_wheel") "The twenty questions one by one, clockwise" else how[[kind(key)]]) else if (p[1] == "td") "Flow player (step by step) and Story mode" else
      switch(r$module, generate_sankey = sank, generate_mindmap = "Dots flow from the central idea along each branch", generate_kg = "Dots follow the relationships", canvas_generate = "Block by block, in the order the canvas is filled",
             techdesign_infographic = "Section by section, items one by one", generate_table = "Row by row", generate_summary = "Chapter by chapter", techdesign_matrix = "Column by column", claude_diagrams = "Block by block or along the arrows (SVG and Mermaid)", "Step by step")
    one(r$id, key, r$label, suite, r$path, r$module, .hub_cut(r$desc), an)
  })
  rows <- c(rows, list(one("kn:message_hierarchy", "message_hierarchy", "Message hierarchy", "Knowledge and other", "Knowledge & Library > Mind Maps & Knowledge Graphs > Generate", "maps_generate", "One main message, the arguments that support it and the evidence under each.", "Level by level")))
  ig <- g0("IG_TYPE_LABELS"); for (k in names(ig)) rows[[length(rows) + 1]] <- one(paste0("ig:", k), k, ig[[k]], "Infographic blocks", "Technical Designs > Studios > Infographic", "techdesign_infographic", paste0("Infographic block: ", ig[[k]], "."), "Its items appear one by one")
  fk <- get0("HUB_FUND_KIND"); for (k in names(fk)) rows[[length(rows) + 1]] <- one(paste0("fund:", k), k, paste(fk[[k]], "(funding application)"), "Funding diagrams", "Funding & Projects > Application: Diagrams > Claude Diagrams", "claude_diagrams", paste0(fk[[k]], " made from the application text."), "Block by block or along the arrows (SVG and Mermaid)")
  rows <- rows[vapply(rows, function(r) r$id != "kn:claude_diagrams", TRUE)]
  d <- do.call(rbind, rows); d <- d[!duplicated(d$id), , drop = FALSE]
  d$sources <- "Yes: web search, link opened and quote checked by the app, asked again if none passes"
  d$explanation <- "Yes: what it shows, how to read it, takeaways, action, limits"
  rownames(d) <- NULL; d
}
.hub_dir_cache <- new.env(parent = emptyenv())
hub_directory <- function() { if (is.null(.hub_dir_cache$d)) .hub_dir_cache$d <- hub_directory_rows(); .hub_dir_cache$d }
HUB_ABOUT$fn <- function(type) {
  t <- tolower(trimws(as.character(type %||% ""))[1]); if (is.na(t) || !nzchar(t)) return("")
  d <- hub_directory(); cl <- function(x) tolower(trimws(sub("\\s*\\(.*$", "", x)))
  i <- which(d$key == t)[1]; if (is.na(i)) i <- which(cl(d$label) == cl(t))[1]
  if (is.na(i)) "" else d$desc[i]
}
hub_directory_qc <- function() { f <- "docs/diagram_qc.json"; if (!file.exists(f)) return(NULL); tryCatch(jsonlite::fromJSON(f), error = function(e) NULL) }
