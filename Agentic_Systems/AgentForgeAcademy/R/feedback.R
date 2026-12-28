# R/feedback.R — how the app turns what you do into feedback.
# Mastery of a topic = quiz (best score) 40 % + code labs passed 40 % + exit-check self-assessment 20 %.
# When a topic has no labs or no exit check, the other parts share its weight. Levels: Not started / Learning (< 50 %)
# / Proficient (50-79 %) / Mastered (>= 80 %). Pacing compares your mastery with the 40-week calendar.

PHASES <- data.frame(
  phase = c("Phase 0", "Phase 1", "Phase 2", "Phase 3", "Phase 4", "Phase 5", "Phase 6", "Phase 7", "Phase 8", "Phase 9", "Phase 10"),
  name = c("Prerequisites and diagnostic", "LLM and transformer foundations", "Agent fundamentals and architectures", "Tools, MCP and agent protocols",
           "Memory, RAG and knowledge", "Multi-agent systems and orchestration", "Building your own models", "Evaluation and observability",
           "Production, deployment and cost", "Security, safety and governance", "Capstone project"),
  w1 = c(1, 3, 7, 10, 14, 17, 20, 26, 29, 32, 34), w2 = c(2, 6, 9, 13, 16, 19, 25, 28, 31, 33, 40),
  group = c("g1", "g1", "g2", "g3", "g3", "g2", "g4", "g5", "g6", "g6", "g7"),
  topics = c("g1_prereq", "g1_aieng g1_transformers g1_posttrain g1_reasoning g10_prompting", "g2_loop g2_patterns g2_planning g10_frameworks g10_bt", "g3_tools g3_mcp g10_ui_state", "g3_rag g3_memory",
             "g2_multi", "g4_data g4_sft g4_dpo g4_rl g4_serve", "g5_metrics g5_judge g5_select g5_signal g5_datadesign g5_failures g5_bench g5_obs g10_pipelines", "g6_arch g6_infer g6_cost g10_migration", "g6_threat g6_gov", "g7_capstone g7_calendar g7_watch g7_nbcase g7_interview"),
  stringsAsFactors = FALSE)
PLAN_START_DEFAULT <- as.Date("2027-01-04")

plan_start <- function() as.Date(get_setting("plan_start", as.character(PLAN_START_DEFAULT)))
plan_week <- function(today = Sys.Date()) as.integer(floor(as.numeric(today - plan_start()) / 7) + 1)
phase_of_topic <- function(tid) { i <- which(vapply(strsplit(PHASES$topics, " "), function(x) tid %in% x, TRUE)); if (length(i)) PHASES[i[1], ] else NULL }

topic_mastery <- function(tid, ev = events()) {
  t <- ALL_TOPICS[[tid]]; e <- ev[ev$topic_id == tid, , drop = FALSE]
  n_labs <- length(t$labs %||% list()); n_exit <- length(t$exit %||% list()); n_quiz <- length(t$quiz %||% list())
  q <- e[e$kind == "quiz", , drop = FALSE]
  quiz <- if (nrow(q)) max(q$score / pmax(q$max_score, 1), na.rm = TRUE) else NA
  l <- e[e$kind == "lab", , drop = FALSE]
  labs_passed <- unique(l$item[!is.na(l$score) & l$score >= l$max_score & l$max_score > 0])
  labs <- if (n_labs) length(intersect(labs_passed, vapply(t$labs, `[[`, "", "id"))) / n_labs else NA
  x <- e[e$kind == "exit", , drop = FALSE]
  exit <- if (n_exit && nrow(x)) { x <- x[order(x$ts), ]; last <- x[!duplicated(x$item, fromLast = TRUE), ]; sum(last$score / pmax(last$max_score, 1)) / n_exit } else if (n_exit) 0 else NA
  if (n_exit && !nrow(x)) exit <- NA_real_
  ck <- e[e$kind == "check", , drop = FALSE]; n_ck <- length(t$checklist %||% character(0))
  check <- if (n_ck) { if (nrow(ck)) { ck <- ck[order(ck$ts), ]; last <- ck[!duplicated(ck$item, fromLast = TRUE), ]; sum(last$score > 0) / n_ck } else NA } else NA
  parts <- c(quiz = quiz, labs = labs, exit = exit, check = check)
  w <- c(quiz = if (n_quiz) 0.4 else 0, labs = if (n_labs) 0.4 else 0, exit = if (n_exit) 0.2 else 0, check = if (n_ck) 0.4 else 0)
  started <- nrow(e) > 0
  val <- parts; val[is.na(val)] <- 0
  m <- if (sum(w)) sum(val * w) / sum(w) else 0
  level <- if (!started) "Not started" else if (m >= 0.8) "Mastered" else if (m >= 0.5) "Proficient" else "Learning"
  list(id = tid, title = t$title, mastery = m, level = level, parts = parts, weights = w, started = started,
       labs_passed = labs_passed, n_labs = n_labs, quiz_best = quiz, visits = sum(e$kind == "visit"))
}

next_action <- function(m) {
  t <- ALL_TOPICS[[m$id]]
  if (!m$started) return(sprintf("Start with the Learn tab of %s, then press Play on its architecture diagram.", t$title))
  if (m$weights[["quiz"]] > 0 && (is.na(m$parts[["quiz"]]) || m$parts[["quiz"]] < 0.7))
    return(if (is.na(m$parts[["quiz"]])) "Take the quiz in Check & Feedback: it shows which ideas have not landed yet." else
           sprintf("Your best quiz score is %.0f%%. Re-read the explanations of the questions you missed, then retake it (aim for 70%% or more).", 100 * m$parts[["quiz"]]))
  if (m$n_labs && length(m$labs_passed) < m$n_labs) {
    todo <- setdiff(vapply(t$labs, `[[`, "", "id"), m$labs_passed); lab <- Filter(function(l) l$id == todo[1], t$labs)[[1]]
    return(sprintf("Finish the code lab \u201C%s\u201D (%s). %d of %d labs passed.", lab$title, toupper(lab$lang), length(m$labs_passed), m$n_labs))
  }
  if (m$weights[["exit"]] > 0 && (is.na(m$parts[["exit"]]) || m$parts[["exit"]] < 0.7))
    return("Write your exit-check answers without notes, then compare them with the key points and score yourself honestly.")
  if (m$weights[["check"]] > 0 && (is.na(m$parts[["check"]]) || m$parts[["check"]] < 1)) return("Tick off the remaining checklist items for this topic.")
  "Mastered. Teach it back: explain the architecture diagram out loud in two minutes, then move on to the next topic."
}

all_mastery <- function() { ev <- events(); ids <- names(ALL_TOPICS)[vapply(ALL_TOPICS, function(t) !isTRUE(t$no_mastery), TRUE)]; lapply(ids, topic_mastery, ev = ev) }

pacing <- function() {
  wk <- plan_week(); M <- all_mastery(); mm <- setNames(vapply(M, `[[`, 0, "mastery"), vapply(M, `[[`, "", "id"))
  cur <- PHASES[PHASES$w1 <= max(1, wk) & PHASES$w2 >= max(1, wk), , drop = FALSE]
  due <- PHASES[PHASES$w2 < wk, , drop = FALSE]
  due_topics <- unlist(strsplit(due$topics, " ")); due_topics <- due_topics[due_topics %in% names(mm)]
  behind <- due_topics[mm[due_topics] < 0.5]
  status <- if (wk < 1) "not started yet" else if (!length(due_topics)) "on track" else if (!length(behind)) "on track" else if (length(behind) <= 2) "slightly behind" else "behind"
  list(week = wk, current = if (nrow(cur)) cur$phase[1] else if (wk > 40) "Finished" else "Before the start", current_name = if (nrow(cur)) cur$name[1] else "",
       status = status, behind = behind, mastery = mm, overall = if (length(mm)) mean(mm) else 0)
}

# Feedback for a quiz attempt: score message plus the ideas to revisit
quiz_feedback <- function(score, total, missed_titles) {
  r <- score / max(1, total)
  msg <- if (r == 1) "Perfect score: the ideas are solid. Move to the code lab or the exit check." else if (r >= 0.7) "Good: you have the main ideas. Read the explanations below for the ones you missed." else if (r >= 0.4) "Partly there. Go back to the Learn tab for the ideas listed below, then retake the quiz." else "Start again from the Learn tab and the architecture diagram; the quiz will make more sense after that."
  list(msg = msg, type = if (r >= 0.7) "ok" else if (r >= 0.4) "tip" else "warn")
}
