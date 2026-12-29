# tests/validate.R - checks the CoreX Energy Pilot app before it is shared.
# Run from the app folder:  Rscript tests/validate.R
# Exit status 1 if any check fails. Checks:
#   1. every architecture diagram (R/utils_arch.R) is valid; every pipeline has the seven stages
#   2. every animated story (R/utils_story_designs.R) plans with no validator notes
#   3. every enabled module has its files and its <id>_ui / <id>_server functions
#   4. every reference key used on a page exists in REFERENCES
#   5. CONFIDENTIALITY: no page that is switched on contains fee or payment terms, and the internal pages are off
#   6. every enabled analysis page carries a simulated-data or Draft 2 label
#   7. R sources are ASCII (non-ASCII characters must be written as \uXXXX escapes)

suppressMessages(suppressWarnings(source("global.R", encoding = "UTF-8")))
fails <- 0; warns <- 0
bad  <- function(...) { cat("FAIL ", ..., "\n", sep = ""); fails <<- fails + 1 }
warn <- function(...) { cat("WARN ", ..., "\n", sep = ""); warns <<- warns + 1 }
f0 <- 0
section <- function() f0 <<- fails
ok   <- function(...) if (fails == f0) cat("ok   ", ..., "\n", sep = "")

# 1. architecture diagrams --------------------------------------------------------------------
section()
for (k in names(ALL_ARCH_SPECS)) { p <- flow_check(ALL_ARCH_SPECS[[k]]); if (length(p)) bad("diagram ", k, ": ", paste(p, collapse = "; ")) }
for (k in names(PIPES)) if (length(PIPES[[k]]$spec$steps) != length(PIPE_STAGES)) bad("pipeline ", k, " does not have the seven stages")
sig <- vapply(ALL_ARCH_SPECS, function(s) paste(sort(vapply(s$nodes, `[[`, "", "label")), collapse = "|"), "")
if (any(duplicated(sig))) bad("two architecture diagrams are identical")
ok(length(ALL_ARCH_SPECS), " architecture diagrams checked (", sum(vapply(ALL_ARCH_SPECS, function(s) length(s$steps), 0)), " steps)")

# 2. animated stories ------------------------------------------------------------------------
section()
for (k in names(STORIES)) {
  d <- parse_td_story(STORIES[[k]]); pl <- td_story_plan(d)
  if (length(pl$notes)) bad("story ", k, ": ", paste(pl$notes, collapse = "; "))
}
ok(length(STORIES), " animated stories checked")

# 3. modules ---------------------------------------------------------------------------------
section()
reg <- yaml::read_yaml("modules/_module_registry.yml")
for (f in list.files("modules", "^(ui|server)\\.R$", recursive = TRUE, full.names = TRUE)) sys.source(f, envir = globalenv())
enabled <- names(Filter(function(m) isTRUE(m$enabled), reg$modules))
dirs <- list.dirs("modules", recursive = TRUE); dirs <- dirs[file.exists(file.path(dirs, "manifest.yml"))]
mod_dir <- setNames(dirs, basename(dirs))
for (m in enabled) {
  if (is.na(mod_dir[m])) { bad("module ", m, " is enabled but has no folder"); next }
  for (f in c("ui.R", "server.R")) if (!file.exists(file.path(mod_dir[m], f))) bad("module ", m, " has no ", f)
  for (fn in paste0(m, c("_ui", "_server"))) if (!exists(fn)) bad("module ", m, " does not define ", fn, "()")
  if (!any(vapply(reg$groups, function(g) m %in% g$modules, TRUE))) bad("module ", m, " is not in any sidebar group")
}
ok(length(enabled), " enabled modules checked")

# 4. references ------------------------------------------------------------------------------
section()
src_files <- c(list.files("modules", "\\.R$", recursive = TRUE, full.names = TRUE), list.files("R", "\\.R$", full.names = TRUE))
txt <- setNames(lapply(src_files, function(f) paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")), src_files)
used <- unique(unlist(lapply(txt, function(t) {
  calls <- regmatches(t, gregexpr("reference_panel_ui\\(c\\([^)]*\\)", t))[[1]]
  unlist(regmatches(calls, gregexpr('"[A-Za-z0-9_]+"', calls)))
})))
used <- gsub('"', "", used)
miss <- setdiff(used, names(REFERENCES)); if (length(miss)) bad("reference keys missing from REFERENCES: ", paste(miss, collapse = ", "))
nouse <- setdiff(names(REFERENCES), names(REF_USE)); if (length(nouse)) warn("references without a REF_USE note: ", paste(nouse, collapse = ", "))
ok(length(used), " reference keys used on pages, all resolved")

# 5. confidentiality -------------------------------------------------------------------------
section()
internal <- c("atera_engagement", "reply_to_mila", "contract_review")
on <- intersect(internal, enabled)
if (length(on)) bad("internal page(s) switched on: ", paste(on, collapse = ", "), " - switch them off before sharing the app")
# A general position to CoreX, with no amounts, is allowed on a shared page:
ALLOWED <- "or any fee at risk against it"
fee_pat <- "\u00a3|\\\\u00a3|\\b[Ff]ees?\\b|[Hh]eld [Pp]ayment|[Dd]ay rate|[Ii]nvoice|[Aa]dvance payment|18,200|4,480|6,720"
for (m in setdiff(enabled, internal)) for (f in file.path(mod_dir[m], c("ui.R", "server.R"))) {
  if (!file.exists(f)) next
  t <- txt[[f]] %||% paste(readLines(f, warn = FALSE), collapse = "\n")
  t <- gsub(ALLOWED, "", t, fixed = TRUE)
  hit <- regmatches(t, gregexpr(fee_pat, t, perl = TRUE))[[1]]
  if (length(hit)) bad("possible fee or payment term on shared page ", m, " (", basename(f), "): ", paste(unique(hit), collapse = ", "))
}
for (f in list.files("R", "\\.R$", full.names = TRUE)) {
  hit <- regmatches(txt[[f]], gregexpr("\u00a3|\\\\u00a3|[Hh]eld [Pp]ayment|[Dd]ay rate", txt[[f]], perl = TRUE))[[1]]
  if (length(hit)) bad("fee or payment term in shared file ", f, ": ", paste(unique(hit), collapse = ", "))
}
ok("confidentiality: no fee or payment terms on pages that are switched on")

# 6. labels -----------------------------------------------------------------------------------
section()
label_pat <- "sim_badge|SOURCE_NOTE|contract_badge|CONTRACT_NOTE|ARCH_NOTE|[Ss]imulated|SIMULATED|story_panel|story_gallery"
exempt <- c("references", "app_guide")
for (m in setdiff(enabled, c(internal, exempt))) {
  f <- file.path(mod_dir[m], "ui.R"); t <- txt[[f]] %||% ""
  if (!grepl(label_pat, t)) bad("page ", m, " has no simulated-data or Draft 2 label")
}
ok("every analysis page carries a simulated-data or Draft 2 label")

# 7. ASCII sources -----------------------------------------------------------------------------
section()
for (f in src_files) {
  raw <- readBin(f, "raw", file.info(f)$size)
  if (any(raw > as.raw(127))) bad("non-ASCII characters in ", f, " (write them as \\uXXXX escapes)")
}
ok(length(src_files), " R source files checked for ASCII")

cat(sprintf("\n%d failure(s), %d warning(s)\n", fails, warns))
quit(status = if (fails) 1 else 0)
