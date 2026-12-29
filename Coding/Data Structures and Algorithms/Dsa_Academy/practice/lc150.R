# practice/lc150.R — LeetCode Top Interview 150: the bank (practice/lc150.json, built by build_lc150.py), its status in
# BigQuery (dsa_lc150_status, one row per algorithm) and the history of runs (dsa_lc150_runs).
#
# The status table starts from the study-plan PDF (done 124 / 150). It is written to BigQuery only once the app knows
# what BigQuery already holds (connected and loaded), so starting offline never creates duplicate rows; until then the
# PDF defaults are shown. Every later change (tick, saved code, run) is an upsert of the whole row.

LC_FILE <- file.path(PRACTICE_DIR, "lc150.json")
LC150 <- local({
  raw <- jsonlite::fromJSON(LC_FILE, simplifyVector = FALSE)
  probs <- setNames(raw$problems, vapply(raw$problems, function(p) p$id, ""))
  fams <- setNames(raw$families, vapply(raw$families, function(f) f$name, ""))
  list(problems = probs, families = fams)
})
LC_DF <- data.frame(
  problem_id = names(LC150$problems),
  num = vapply(LC150$problems, function(p) as.integer(p$num), 1L),
  algorithm = vapply(LC150$problems, function(p) p$title, ""),
  family = vapply(LC150$problems, function(p) p$family, ""),
  difficulty = vapply(LC150$problems, function(p) p$difficulty, ""),
  done_pdf = vapply(LC150$problems, function(p) isTRUE(p$done_pdf), TRUE),
  position = vapply(LC150$problems, function(p) as.integer(p$order) + 1L, 1L),
  stringsAsFactors = FALSE)
LC_DF$family_order <- match(LC_DF$family, names(LC150$families))
LC_FAMILY_SLUG <- setNames(gsub("[^a-z0-9]+", "_", tolower(names(LC150$families))), names(LC150$families))

# The reference ("solid") solution without the judge's check() helper
lc_solution_code <- function(p) sub("\n+def check\\(.*$", "\n", p$reference)

# Status of all 150: PDF defaults overlaid with what is saved (memory / BigQuery)
lc_status <- function() {
  st <- mem_tbl("lc150_status")
  base <- LC_DF
  m <- match(base$problem_id, st$problem_id)
  pick <- function(col, default) { v <- st[[col]][m]; ifelse(is.na(m) | is.na(v), default, v) }
  base$done <- as.logical(pick("done", as.numeric(base$done_pdf)))
  base$user_code <- pick("user_code", NA_character_)
  for (k in c("runtime_ms", "memory_kb", "ref_runtime_ms", "ref_memory_kb", "best_runtime_ms", "best_memory_kb"))
    base[[k]] <- suppressWarnings(as.numeric(pick(k, NA_real_)))
  for (k in c("passed", "total", "attempts", "accepted")) base[[k]] <- suppressWarnings(as.numeric(pick(k, if (k %in% c("attempts", "accepted")) 0 else NA_real_)))
  base$last_verdict <- pick("last_verdict", NA_character_)
  base$solved_at <- pick("solved_at", NA_character_)
  base$updated <- pick("updated", NA_character_)
  base$saved <- !is.na(m)
  base
}

lc_row <- function(pid) { s <- lc_status(); as.list(s[s$problem_id == pid, , drop = FALSE]) }

# Full row for the status table (all columns), from the current status plus changes
lc_full_row <- function(pid, changes = list()) {
  r <- lc_row(pid); p <- LC150$problems[[pid]]
  row <- list(done = isTRUE(r$done), family = p$family, algorithm = p$title, difficulty = p$difficulty,
              solution_code = lc_solution_code(p), user_code = r$user_code,
              runtime_ms = r$runtime_ms, memory_kb = r$memory_kb, ref_runtime_ms = r$ref_runtime_ms, ref_memory_kb = r$ref_memory_kb,
              best_runtime_ms = r$best_runtime_ms, best_memory_kb = r$best_memory_kb,
              last_verdict = r$last_verdict, passed = r$passed, total = r$total, attempts = r$attempts %||% 0, accepted = r$accepted %||% 0,
              problem_id = pid, leetcode_num = as.integer(p$num), family_order = LC_DF$family_order[LC_DF$problem_id == pid],
              position = LC_DF$position[LC_DF$problem_id == pid], solved_at = r$solved_at, updated = now_ts())
  for (k in names(changes)) row[[k]] <- changes[[k]]
  row
}

# Seed BigQuery with the 150 rows from the PDF — only rows BigQuery does not have, and only when its content is known.
lc_seed <- function() {
  if (!isTRUE(.bq$ready) || !isTRUE(.bq$loaded)) return(invisible(0))
  st <- mem_tbl("lc150_status")
  miss <- setdiff(LC_DF$problem_id, st$problem_id)
  for (pid in miss) mem_insert("lc150_status", lc_full_row(pid, list(done = LC_DF$done_pdf[LC_DF$problem_id == pid])))
  if (length(miss)) bq_note(sprintf("LeetCode 150: %d status row(s) seeded from the study plan", length(miss)))
  if (exists("lc_upgrade_session")) lc_upgrade_session()
  invisible(length(miss))
}

lc_set_done <- function(pid, done) {
  r <- lc_row(pid)
  mem_upsert("lc150_status", lc_full_row(pid, list(done = isTRUE(done),
             solved_at = if (isTRUE(done) && (is.na(r$solved_at) || !nzchar(r$solved_at))) now_ts() else r$solved_at)))
}

lc_save_code <- function(pid, code) mem_upsert("lc150_status", lc_full_row(pid, list(user_code = code)))

# Record a Run / Submit: one row in lc150_runs, and the status row updated (an accepted submit ticks it as done).
lc_record_run <- function(pid, mode, res, code) {
  p <- LC150$problems[[pid]]; m <- res$metrics %||% list()
  num <- function(x) if (is.null(x) || !length(x)) NA_real_ else suppressWarnings(as.numeric(x))
  mem_insert("lc150_runs", list(ts = now_ts(), day = today(), problem_id = pid, family = p$family, algorithm = p$title,
             difficulty = p$difficulty, mode = mode, verdict = res$verdict %||% "", passed = num(res$passed), total = num(res$total),
             runtime_ms = num(m$runtime_ms), memory_kb = num(m$memory_kb), ref_runtime_ms = num(m$ref_runtime_ms),
             ref_memory_kb = num(m$ref_memory_kb), slowest_test = m$slowest_test %||% NA, slowest_ms = num(m$slowest_ms), code = code))
  r <- lc_row(pid)
  ok <- identical(res$verdict, "Accepted")
  ch <- list(user_code = code, last_verdict = res$verdict %||% "", passed = num(res$passed), total = num(res$total),
             attempts = (r$attempts %||% 0) + 1)
  if (length(m)) ch <- c(ch, list(runtime_ms = num(m$runtime_ms), memory_kb = num(m$memory_kb),
                                  ref_runtime_ms = num(m$ref_runtime_ms), ref_memory_kb = num(m$ref_memory_kb)))
  if (ok && mode == "submit") {
    ch$accepted <- (r$accepted %||% 0) + 1
    ch$done <- TRUE
    if (is.na(r$solved_at) || !nzchar(r$solved_at)) ch$solved_at <- now_ts()
    ch$best_runtime_ms <- min(c(r$best_runtime_ms, num(m$runtime_ms)), na.rm = TRUE)
    ch$best_memory_kb <- min(c(r$best_memory_kb, num(m$memory_kb)), na.rm = TRUE)
    if (!is.finite(ch$best_runtime_ms)) ch$best_runtime_ms <- NA
    if (!is.finite(ch$best_memory_kb)) ch$best_memory_kb <- NA
  }
  mem_upsert("lc150_status", lc_full_row(pid, ch))
}

lc_runs <- function(pid = NULL) {
  d <- mem_tbl("lc150_runs")
  if (!is.null(pid)) d <- d[d$problem_id == pid, , drop = FALSE]
  d[order(d$id, decreasing = TRUE), , drop = FALSE]
}

lc_run <- function(pid, code, mode = "run", custom = "") run_solution(pid, code, mode, custom, bank = LC_FILE, metrics = TRUE)
