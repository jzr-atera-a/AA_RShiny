# R/taskfb.R - feedback on a whole task at once (every part of it together): per-part feedback against each part's own
# criteria, then feedback on the task as a whole: strengths, weaknesses, constructive criticism, how the parts work
# together, priorities and understanding checks. The same rules as every other feedback: Claude never writes, rewrites
# or suggests wording, and never supplies facts, examples or sources. Every field is checked by fb_guard before it is shown.

task_id_of <- function(unit, task) paste0(unit$id, "_", tolower(gsub("[^A-Za-z0-9]+", "", task)))
unit_tasks <- function(unit) { ts <- unique(vapply(unit$questions, `[[`, "", "task"))
  lapply(setNames(ts, vapply(ts, function(t) task_id_of(unit, t), "")), function(t) { qs <- Filter(function(q) q$task == t, unit$questions)
    list(id = task_id_of(unit, t), unit = unit$id, task = t, parts = qs, marks = sum(vapply(qs, `[[`, 0, "marks")), words = qs[[1]]$task_words) }) }
find_task <- function(tid) { for (u in UNITS) { ts <- unit_tasks(u); if (!is.null(ts[[tid]])) return(ts[[tid]]) }; NULL }

TASK_MIN_WORDS <- 40
task_prompt <- function(tk, unit, texts, refs = "") {
  part_block <- function(q) { crit <- c(vapply(q$criteria, function(c) sprintf("  - %s: %s", c$id, c$text), ""), vapply(GENERIC_CRITERIA, function(c) sprintf("  - %s: %s", c$id, c$text), ""))
    paste0("PART id=", q$id, " | ", q$label, " (", q$marks, " marks, about ", q$words, " words; the draft has ", words_of(texts[[q$id]] %||% ""), " words)\nQUESTION: ", q$text,
      if (length(q$guidance)) paste0("\nCOURSE GUIDANCE:\n", paste0("  - ", q$guidance, collapse = "\n")) else "",
      "\nCRITERIA FOR THIS PART (assess every one, using these ids):\n", paste(crit, collapse = "\n"),
      "\nSTUDENT'S DRAFT FOR THIS PART:\n<<<DRAFT ", q$id, "\n", texts[[q$id]] %||% "", "\nDRAFT ", q$id, ">>>") }
  tw <- sum(vapply(tk$parts, function(q) words_of(texts[[q$id]] %||% ""), 0))
  paste0("UNIT: ", unit$title, "\nLEARNING OUTCOME: ", unit$outcome, "\nTASK: ", tk$task, " (", tk$marks, " marks, about ", tk$words, " words in all; the drafts total ", tw, " words)",
    "\nThe student asks for feedback on the WHOLE task: every part below, and how the parts work together.\n\n", paste(vapply(tk$parts, part_block, ""), collapse = "\n\n"),
    "\n\nSTUDENT'S REFERENCE LIST (for checking that citations are supported; do not add to it):\n", if (nzchar(trimws(refs))) refs else "(none given yet)",
    "\n\nReply with exactly this JSON shape:\n",
    '{"readiness": "not_ready" | "developing" | "nearly_ready" | "ready",\n',
    ' "summary": "three or four sentences on where the whole task stands (no rewriting)",\n',
    ' "parts": [{"qid": "the part id", "readiness": "not_ready" | "developing" | "nearly_ready" | "ready", "summary": "two or three sentences on this part",\n',
    '   "criteria": [{"id": "criterion id", "status": "met" | "partly" | "not_met", "where": "exact quote of at most 12 words from this part, or empty", "feedback": "what is missing, weak or unclear, as guidance not text", "question": "one question that pushes the thinking on this criterion"}],\n',
    '   "strengths": ["what already works"], "weaknesses": ["the main weak points, as diagnosis not text"], "priorities": ["the three most important things to work on next in this part"],\n',
    '   "accuracy": [{"where": "exact quote of at most 12 words", "issue": "why it may be inaccurate or needs a source, without the correct fact"}], "understanding": ["two questions to answer without notes"]}],\n',
    ' "task": {"strengths": ["strengths of the task as a whole"], "weaknesses": ["weaknesses of the task as a whole"],\n',
    '   "criticism": [{"point": "a constructive criticism a strict marker would make", "why": "why it costs marks against the criteria", "question": "a question that helps the student fix it themselves"}],\n',
    '   "coherence": "how well the parts fit together, avoid repetition, and share the words in line with the marks",\n',
    '   "priorities": ["the three most important actions for the whole task, in order"], "understanding": ["two questions on the concepts across the task"]}}\n',
    "Include every part, in order. A part is Ready only when every one of its criteria is met; the task is Ready only when every part is Ready.",
    "\nRemember: no sentences for the answer, no new facts, figures, examples or sources, quotes only copied exactly from the drafts.") }

READY_LEVELS <- c("not_ready", "developing", "nearly_ready", "ready")
fix_ready <- function(x) { x <- tolower(x %||% "developing"); if (x %in% READY_LEVELS) x else "developing" }

# guard every field: part fields against that part's own draft, task fields against all drafts together
task_guard <- function(j, tk, texts) { all_txt <- paste(vapply(tk$parts, function(q) texts[[q$id]] %||% "", ""), collapse = "\n\n"); removed <- 0L
  parts <- j$parts %||% list(); out <- list()
  for (q in tk$parts) { p <- Filter(function(x) identical(x$qid, q$id), parts); p <- if (length(p)) p[[1]] else list(qid = q$id, readiness = "not_ready", summary = "No feedback came back for this part: send it again.", criteria = list())
    p$readiness <- fix_ready(p$readiness); p$weaknesses <- p$weaknesses %||% list(); g <- fb_guard(p, texts[[q$id]] %||% ""); removed <- removed + g$removed
    ids <- c(vapply(q$criteria, `[[`, "", "id"), vapply(GENERIC_CRITERIA, `[[`, "", "id")); g$counts <- fb_counts(g, ids); g$words <- words_of(texts[[q$id]] %||% ""); g$qid <- q$id
    if (g$counts$met < g$counts$total && g$readiness == "ready") g$readiness <- "nearly_ready"; out[[q$id]] <- g }
  t <- j$task %||% list(); tg <- fb_guard(list(summary = t$coherence %||% "", criteria = list(), strengths = t$strengths %||% list(), weaknesses = t$weaknesses %||% list(), priorities = t$priorities %||% list(), understanding = t$understanding %||% list(), accuracy = list()), all_txt)
  removed <- removed + tg$removed; crit <- guard_fields(lapply(t$criticism %||% list(), function(c) list(point = as.character(c$point %||% ""), why = as.character(c$why %||% ""), question = as.character(c$question %||% ""))), all_txt, text = c("point", "why", "question"))
  sm <- fb_guard(list(summary = j$summary %||% "", criteria = list()), all_txt); removed <- removed + sm$removed
  rd <- fix_ready(j$readiness); if (!all(vapply(out, function(p) p$readiness == "ready", TRUE)) && rd == "ready") rd <- "nearly_ready"
  list(readiness = rd, summary = sm$summary, parts = unname(out), task = list(strengths = tg$strengths, weaknesses = tg$weaknesses, criticism = crit, coherence = tg$summary, priorities = tg$priorities, understanding = tg$understanding), removed = removed) }

task_counts <- function(res) list(met = sum(vapply(res$parts, function(p) p$counts$met, 0)), partly = sum(vapply(res$parts, function(p) p$counts$partly, 0)), total = sum(vapply(res$parts, function(p) p$counts$total, 0)))

task_run <- function(tk, unit, texts, refs, key, model, call = getOption("lat_coach.call", claude_call)) {
  short <- Filter(function(q) words_of(texts[[q$id]] %||% "") < TASK_MIN_WORDS, tk$parts)
  if (length(short)) stop(sprintf("Write at least %d words of your own in every part first: %s.", TASK_MIN_WORDS, paste(vapply(short, `[[`, "", "label"), collapse = ", ")))
  r <- call(FB_SYSTEM, task_prompt(tk, unit, texts, refs), key, model, max_tokens = 4000 + 2500 * length(tk$parts))
  if (isTRUE(claude_cut(r))) stop("Claude's reply was cut off by the length limit even after a second try with a higher limit. Send it again, or try Claude Opus.")
  j <- task_guard(fb_parse_any(r$text), tk, texts)
  j$counts <- task_counts(j); j$words <- sum(vapply(tk$parts, function(q) words_of(texts[[q$id]] %||% ""), 0)); j$model <- r$model %||% model; j$usage <- r$usage; j$cost <- r$cost %||% NA
  j$retries <- r$retries %||% 0; j$at <- format(Sys.time(), "%Y-%m-%d %H:%M:%S"); j$task_id <- tk$id; j$texts <- texts[vapply(tk$parts, `[[`, "", "id")]; j }

# ---- feedback as plain text, for the .txt file --------------------------------------------------------------------------
wrap_txt <- function(x, indent = "  ", width = 100) paste(strwrap(x, width = width, initial = indent, prefix = paste0(indent, "  ")), collapse = "\n")
task_fb_text <- function(res, tk) { if (is.null(res)) return("(no feedback saved with this version)"); L <- character(0); add <- function(...) L <<- c(L, ...)
  bullets <- function(h, xs) if (length(xs)) { add(paste0(h, ":")); for (x in xs) add(wrap_txt(paste("-", as.character(x)))) }
  add(sprintf("Overall readiness: %s | criteria met %d of %d (%d partly) | %d words | model %s | %s", READY_TXT[[fix_ready(res$readiness)]], res$counts$met, res$counts$total, res$counts$partly, res$words %||% 0, res$model %||% "", fmt_cost(as.numeric(res$cost %||% NA))))
  add(wrap_txt(res$summary %||% "", "")); add("")
  t <- res$task %||% list(); add("WHOLE TASK"); bullets("Strengths", t$strengths); bullets("Weaknesses", t$weaknesses)
  if (length(t$criticism)) { add("Constructive criticism:"); for (c in t$criticism) { add(wrap_txt(paste("-", c$point))); if (nzchar(c$why %||% "")) add(wrap_txt(paste("Why:", c$why), "    ")); if (nzchar(c$question %||% "")) add(wrap_txt(paste("Think about:", c$question), "    ")) } }
  if (nzchar(t$coherence %||% "")) { add("How the parts work together:"); add(wrap_txt(t$coherence)) }
  bullets("Priorities", t$priorities); bullets("Check your understanding", t$understanding)
  for (p in res$parts) { q <- find_question(p$qid); add("", sprintf("PART %s: %s | criteria met %d of %d | %d words", q$label, READY_TXT[[fix_ready(p$readiness)]], p$counts$met, p$counts$total, p$words %||% 0)); add(wrap_txt(p$summary %||% "", ""))
    for (c in p$criteria) { add(sprintf("  [%s] %s", STATUS_TXT[[c$status]], c$id)); if (nzchar(c$feedback %||% "")) add(wrap_txt(c$feedback, "      ")); if (nzchar(c$where %||% "")) add(wrap_txt(paste0("In your draft: \"", c$where, "\""), "      ")); if (nzchar(c$question %||% "")) add(wrap_txt(paste("Think about:", c$question), "      ")) }
    bullets("  Strengths", p$strengths); bullets("  Weaknesses", p$weaknesses); bullets("  Work on next", p$priorities)
    if (length(p$accuracy)) { add("  Check these in a source:"); for (a in p$accuracy) add(wrap_txt(paste0("- ", if (nzchar(a$where %||% "")) paste0("\"", a$where, "\": ") else "", a$issue), "    ")) }
    bullets("  Check your understanding", p$understanding) }
  paste(L, collapse = "\n") }
