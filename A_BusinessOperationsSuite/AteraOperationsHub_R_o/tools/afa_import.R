# tools/afa_import.R (1.4.68) - turns the 20 AgentForge Academy architectures (16 AI use cases + 4 ML case studies)
# into Technical Designs texts in seed/techdesign_usecases/, shown in ML / GenAI under "AI use cases".
# Run from the app folder:  Rscript tools/afa_import.R <AgentForge folder>
# Nothing is invented: every box, arrow, step, layer, decision, risk and reference comes from the AgentForge files.
# Mapping: lanes -> lanes (columns, left to right, as AgentForge draws them); nodes -> components (guard -> gateway,
# data -> store); edges -> connections with the same kind (data, control, event, feedback); steps -> @step and @scene
# (caption = what happens, detail = why); layers -> @layer; decisions -> @decision; risks -> @tradeoff risk;
# ML case stages -> @decision (stage: decision, why); ML trade-offs -> @tradeoff con. AgentForge's autoplay is dropped
# (rule 96: animations start only when the owner presses Play).
if (!grepl("UTF-8", Sys.getlocale("LC_CTYPE"), ignore.case = TRUE)) invisible(Sys.setlocale("LC_CTYPE", "C.UTF-8"))
`%||%` <- function(a, b) if (is.null(a) || !length(a) || (length(a) == 1 && is.na(a))) b else a
args <- commandArgs(TRUE); afa <- normalizePath(args[1] %||% "", mustWork = TRUE)
out_dir <- file.path("seed", "techdesign_usecases"); dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

E <- new.env(); E$`%||%` <- `%||%`
E$esc <- function(x) x; E$html_table <- function(...) ""; E$tags <- list(); E$live <- function(f) f
for (f in c("R/refs.R", "R/flow.R")) sys.source(file.path(afa, f), envir = E)
src_uc <- readLines(file.path(afa, "content/g9_usecases.R"), warn = FALSE, encoding = "UTF-8")
uc_end <- grep("^CONTENT\\$", src_uc)[1] - 1L; if (is.na(uc_end)) uc_end <- length(src_uc)   # data only, not the page
eval(parse(text = src_uc[1:uc_end], encoding = "UTF-8"), envir = E)
# the ML case studies cite references defined at the top of content/g11_mlsd.R (its first local({ ... }) block)
src_g11 <- readLines(file.path(afa, "content/g11_mlsd.R"), warn = FALSE, encoding = "UTF-8")
g11_end <- grep("^\\}\\)\\s*$", src_g11)[1]; eval(parse(text = src_g11[1:g11_end], encoding = "UTF-8"), envir = E)
src_ml <- readLines(file.path(afa, "R/mlcases.R"), warn = FALSE, encoding = "UTF-8")
# only the data: MLCASES and what it needs (KB_STAGES, mk_case_flow); the UI functions after it are not needed
ml_end <- grep("^\\)\\s*$", src_ml)[1]; eval(parse(text = src_ml[1:ml_end], encoding = "UTF-8"), envir = E)

plain <- function(x) { x <- paste(x %||% "", collapse = " "); x <- gsub("<[^>]+>", "", x); x <- gsub("&amp;", "&", x, fixed = TRUE)
  x <- gsub("[\r\n]+", " ", x); x <- gsub("\\s+", " ", x); x <- gsub("^[\\p{So}\\p{Sk}\\s]+", "", x, perl = TRUE); trimws(x) }
val <- function(x) { x <- plain(x); if (nzchar(x)) x else "N/A" }
KIND <- c(actor = "actor", gateway = "gateway", process = "process", model = "model", store = "store", service = "service",
          external = "external", guard = "gateway", monitor = "monitor", data = "store")
ref_block <- function(key) {
  r <- E$REFS[[key]]; if (is.null(r)) return(NULL)
  url <- regmatches(r, regexpr("https?://[^ ]+", r)); url <- sub("[.,;)]+$", "", url)
  it <- regmatches(r, regexpr("<i>[^<]+</i>", r)); title <- if (length(it)) plain(it) else plain(sub("\\(\\d{4}[a-z]?\\).*", "", r))
  author <- plain(sub("\\s*\\(\\d{4}[a-z]?\\).*$", "", r)); yr <- regmatches(r, regexpr("\\(\\d{4}[a-z]?\\)", r))
  c("@reference", paste("title:", title), paste("author:", paste0(author, if (length(yr)) paste0(" ", yr))), paste("url:", if (length(url)) url[1] else "N/A"))
}
blk <- function(...) c(..., "")
first <- function(x) { x <- plain(x); sub("^(.{20,}?[.!?])\\s.*$", "\\1", x, perl = TRUE) }   # the story's build and result lines: one whole sentence

write_design <- function(slug, head, f, steps_extra = NULL, layers = NULL, decisions = NULL, trade = NULL, refs = character(0)) {
  lane_lab <- setNames(vapply(f$lanes, function(l) plain(l$label), ""), vapply(f$lanes, function(l) l$id, ""))
  # the original Technical Designs drawing: lanes as columns left to right (as AgentForge draws them) and every arrow
  # drawn with its kind. The Advanced pipeline form was tried and bundles arrows between zones, which loses most of
  # these small designs' arrows, so it is not used here.
  L <- c(sprintf("%s: %s", names(head), vapply(head, val, "")), "")
  for (n in f$nodes) L <- c(L, blk("@component", paste("id:", n$id), paste("label:", plain(n$label)), paste("lane:", lane_lab[[n$lane %||% names(lane_lab)[1]]]),
                                   paste("kind:", KIND[[n$kind %||% "process"]] %||% "process"), paste("description:", val(n$sub)),
                                   "technologies: N/A", "attributes: N/A", "methods: N/A"))
  for (e in f$edges) L <- c(L, blk("@connection", paste("from:", e$from), paste("to:", e$to), paste("label:", val(e$label)), paste("type:", e$style %||% "data")))
  for (i in seq_along(f$steps)) { s <- f$steps[[i]]
    L <- c(L, blk("@step", paste("order:", i), paste("text:", plain(s$title)), paste("components:", val(paste(unlist(s$nodes), collapse = ",")))))
  }
  # the story: build, one scene per AgentForge step (its own words), then the whole flow
  sc <- list(c("build", "The parts, stage by stage", "", first(head$summary)))
  for (s in f$steps) { ids <- unlist(s$nodes); ed <- unlist(s$edges)
    sc[[length(sc) + 1]] <- c(if (length(ed) && length(ids) >= 2) "flow" else "spotlight", plain(s$title), paste(ids, collapse = ","), plain(s$why)) }
  sc[[length(sc) + 1]] <- c("result", "The whole flow, end to end", "", first(if (nzchar(plain(head$when_to_use))) head$when_to_use else head$variant))
  for (i in seq_along(sc)) L <- c(L, blk("@scene", paste("order:", i), paste("caption:", sc[[i]][2]), paste("move:", sc[[i]][1]),
                                        paste("components:", val(sc[[i]][3])), "flow: N/A", "packet: N/A", paste("detail:", val(sc[[i]][4]))))
  if (!is.null(layers)) for (r in seq_len(nrow(layers))) L <- c(L, blk("@layer", paste("layer:", plain(layers[r, 1])), paste("component:", plain(layers[r, 2])),
                                                                       paste("data:", val(layers[r, 3])), paste("why:", val(layers[r, 4]))))
  for (d in decisions) L <- c(L, blk("@decision", paste("title:", plain(d[1])), paste("text:", val(d[2]))))
  for (t in trade) L <- c(L, blk("@tradeoff", paste("kind:", t[1]), paste("text:", plain(t[2]))))
  for (k in unique(refs)) { b <- ref_block(k); if (!is.null(b)) L <- c(L, blk(b)) }
  writeLines(enc2utf8(L), file.path(out_dir, paste0(slug, ".txt")), useBytes = TRUE)
  slug
}

made <- character(0)
for (u in E$USECASES) {
  slug <- paste0("usecase_", sub("^uc_", "", u$id))
  head <- list(design_id = paste0("seed_", slug), design_group = "ml_genai", design_type = slug, category = "AI use cases",
               domain = u$industry, topic = u$short, title = sprintf("%s: %s", plain(u$title), plain(u$example)),
               variant = plain(u$pattern), summary = u$summary, when_to_use = paste(plain(u$diff), plain(u$popularity)),
               when_not_to_use = "",   # AgentForge has none; its risks are listed under Trade-offs
               complexity = "High", tags = paste(c("ai use case", u$cluster, tolower(plain(u$short))), collapse = ","))
  dec <- lapply(u$decisions, function(d) c(d$title, d$body))
  made <- c(made, write_design(slug, head, u$flow, layers = u$layers, decisions = dec,
                               trade = lapply(u$risks, function(r) c("risk", r)), refs = u$refs))
}
for (k in names(E$MLCASES)) { m <- E$MLCASES[[k]]
  slug <- paste0("mlcase_", k)
  st <- m$stages; dec <- lapply(seq_len(nrow(st)), function(i) c(sprintf("%d. %s: %s", i, st$Stage[i], plain(st$Decision[i])), st$Why[i]))
  head <- list(design_id = paste0("seed_", slug), design_group = "ml_genai", design_type = slug, category = "AI use cases",
               domain = m$industry, topic = m$short, title = plain(m$title), variant = plain(m$flow$title),
               summary = paste(plain(m$lead), if (nzchar(plain(m$update))) paste("Update:", plain(m$update))), when_to_use = "", when_not_to_use = "",
               complexity = "High", tags = paste(c("ml case study", tolower(plain(m$short))), collapse = ","))
  made <- c(made, write_design(slug, head, m$flow, decisions = dec,
                               trade = lapply(m$tradeoffs, function(t) c("con", paste0(plain(t$title), ": ", plain(t$body)))), refs = m$refs))
}
cat(sprintf("[afa_import] %d designs written to %s\n", length(made), out_dir))
