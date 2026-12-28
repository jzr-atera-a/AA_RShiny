# tests/validate.R — checks every diagram spec and runs every lab's reference solution through its runner.
# Run from the app folder:  Rscript tests/validate.R
suppressMessages(source("global.R", encoding = "UTF-8"))
probs <- 0; note <- function(...) { cat(..., "\n"); probs <<- probs + 1 }
cat("groups:", length(CONTENT), " topics:", length(ALL_TOPICS), "\n")
for (g in CONTENT) { p <- flow_check(g$overview); if (length(p)) note("OVERVIEW", g$id, paste(p, collapse = "; "))
  if (length(g$topics) < 3) note("GROUP", g$id, "has fewer than 3 topics") }
nl <- 0; nd <- 0; nq <- 0
for (t in ALL_TOPICS) {
  if (!is.null(t$custom)) next
  for (sp in c(list(t$diagram), if (!is.null(t$learn$visual)) list(t$learn$visual), t$extra_diagrams)) { nd <- nd + 1; p <- flow_check(sp); if (length(p)) note("DIAGRAM", t$id, paste(p, collapse = "; ")) }
  if (!length(t$diagram$steps)) note("DIAGRAM", t$id, "has no steps")
  for (v in t$viz) if (is.null(VIZ[[v]])) note("VIZ missing", t$id, v)
  for (q in t$quiz) { nq <- nq + 1; if (!(q$answer %in% seq_along(q$options))) note("QUIZ answer out of range", t$id, substr(q$q, 1, 40)) }
  for (k in c(t$reading$refs, vapply(t$reading$books %||% list(), `[[`, "", "ref"))) if (is.null(REFS[[k]])) note("REF missing", t$id, k)
  for (l in t$labs) { nl <- nl + 1; r <- run_lab(l, l$solution)
    ok <- identical(r$status, "ok") && identical(as.integer(r$passed), as.integer(r$total))
    cat(sprintf("%s %-16s %-16s %-6s %s %s/%s %s\n", if (ok) "ok  " else "FAIL", t$id, l$id, l$lang, r$status, r$passed %||% 0, r$total %||% 0, if (!ok) substr(paste(r$error %||% "", vapply(Filter(function(x) !isTRUE(x$passed), r$tests %||% list()), function(x) paste(x$name, x$error %||% ""), "")), 1, 300) else ""))
    if (!ok) probs <- probs + 1
    s <- run_lab(l, l$starter); if (identical(s$status, "ok") && identical(as.integer(s$passed), as.integer(s$total))) note("STARTER already passes", t$id, l$id) }
}
for (g in CONTENT) for (k in g$refs) if (is.null(REFS[[k]])) note("REF missing", g$id, k)
# Design Studio: every problem x template draft must validate, and the Claude JSON route must round-trip
cons <- list(volume = 1000, budget = 500, latency = 8, p_in = 3, p_out = 15, own_model = TRUE, approval = TRUE, residency = TRUE)
ns_ <- 0
for (pid in names(PROBLEMS)) for (tid in names(TEMPLATES)) { ns_ <- ns_ + 1; d <- draft_design(pid, tid, cons); p <- flow_check(d$spec)
  if (length(p)) note("STUDIO", pid, tid, paste(p, collapse = "; "))
  if (any(grepl("\\{[a-z_]+\\}", unlist(d$spec)))) note("STUDIO unfilled placeholder", pid, tid)
  j <- jsonlite::fromJSON(as.character(jsonlite::toJSON(d$spec, auto_unbox = TRUE)), simplifyVector = FALSE); p2 <- flow_check(as_spec(j)); if (length(p2)) note("STUDIO round-trip", pid, tid, paste(p2, collapse = "; ")) }
for (t in ALL_TOPICS) if (!is.null(t$custom) && !exists(paste0(t$custom, "_ui"))) note("CUSTOM page missing", t$id)
# Group 9 use cases: every architecture valid, every statistic and source resolvable, architectures pairwise distinct
for (u in USECASES) { p <- flow_check(u$flow); if (length(p)) note("USECASE diagram", u$id, paste(p, collapse = "; "))
  for (k in c(u$refs, vapply(u$stats, `[[`, "", "ref"), u$headline$ref)) if (is.null(REFS[[k]]) || !grepl("https?://", REFS[[k]])) note("USECASE source missing or without URL", u$id, k)
  if (!(u$cluster %in% names(UC_CLUSTERS))) note("USECASE cluster", u$id) }
if (length(USECASES) != 16 || length(unique(vapply(USECASES, `[[`, 0, "rank"))) != 16) note("USECASES must be 16 with unique ranks")
TM <- do.call(rbind, UC_TRAIT_MAP); if (any(duplicated(TM))) note("Two use cases share an identical trait set")
sig <- vapply(USECASES, function(u) paste(sort(vapply(u$flow$nodes, `[[`, "", "label")), collapse = "|"), ""); if (any(duplicated(sig))) note("Two architectures are identical")
cat(sprintf("use cases: %d architectures, %d industries\n", length(USECASES), length(unique(vapply(USECASES, `[[`, "", "industry")))))
cat(sprintf("studio: %d problem x template drafts checked\n", ns_))
cat(sprintf("\n%d diagrams, %d labs, %d quiz questions checked; %d problem(s)\n", nd, nl, nq, probs))
