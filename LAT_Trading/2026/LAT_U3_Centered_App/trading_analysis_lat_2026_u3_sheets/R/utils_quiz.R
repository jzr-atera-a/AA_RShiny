# R/utils_quiz.R - the course questionnaire (same bank and same rules as the Flutter app's lib/core/quiz.dart):
# 240 multiple-choice questions, 40 for each of the 6 weeks (steps) of the LAT Unit 3 course, in www/quiz/lat_u3_quiz.json.
# Choosing questions (weeks, topics, difficulty, how many, pools new / wrong / weak / unmastered), shuffling, scoring
# with a pass mark, progress per week and topic, weak topics, mistakes, mastery, and the attempt as JSON - the same JSON
# the phone saves - so quizzes from both apps are read back from BigQuery (event QUIZ) as one history.
quiz_pools <- c("All matching questions" = "all", "Only questions I have not answered" = "new", "Only questions I got wrong last time" = "wrong",
                "My weakest topics first" = "weak", "Not yet mastered (right twice in a row)" = "unmastered")
quiz_modes <- c("Practice: feedback after each answer" = "practice", "Exam: feedback at the end" = "exam")
quiz_difficulty <- c("1" = "Easy", "2" = "Medium", "3" = "Hard")
quiz_letter <- function(i) LETTERS[i]   # 1-based in R

quiz_load <- function(path = "www/quiz/lat_u3_quiz.json") {
  j <- jsonlite::fromJSON(path, simplifyVector = FALSE)
  qs <- lapply(j$questions, function(q) list(id = q$id, week = as.integer(q$week), step = as.integer(q$step %||% q$week), topic = q$topic, difficulty = as.integer(q$difficulty %||% 2),
                                              question = q$question, options = unlist(q$options), answer = as.integer(q$answer) + 1L, explanation = q$explanation %||% ""))
  names(qs) <- vapply(qs, `[[`, "", "id")
  weeks <- lapply(j$weeks, function(w) list(week = as.integer(w$week), step = as.integer(w$step %||% w$week), title = w$title, topics = unlist(w$topics)))
  list(title = j$title, version = j$version, weeks = weeks, questions = qs)
}
quiz_problems <- function(b) { p <- character(0); qs <- b$questions
  for (w in 1:6) { n <- sum(vapply(qs, function(q) q$week == w, TRUE)); if (n != 40) p <- c(p, sprintf("week %d has %d questions (40 expected)", w, n)) }
  if (anyDuplicated(names(qs))) p <- c(p, "duplicate id"); if (anyDuplicated(vapply(qs, `[[`, "", "question"))) p <- c(p, "duplicate question")
  for (q in qs) { if (length(q$options) != 4 || length(unique(q$options)) != 4) p <- c(p, paste(q$id, "needs 4 different options"))
    if (q$answer < 1 || q$answer > length(q$options)) p <- c(p, paste(q$id, "answer out of range")); if (!nzchar(trimws(q$explanation))) p <- c(p, paste(q$id, "no explanation")) }
  p }
quiz_topics_of <- function(b, weeks = integer(0)) unlist(lapply(b$weeks, function(w) if (!length(weeks) || w$week %in% weeks) w$topics))
quiz_config <- function(weeks = integer(0), topics = character(0), difficulty = integer(0), count = 10L, mode = "practice", pool = "all",
                        shuffle_questions = TRUE, shuffle_options = TRUE, minutes = 0L, pass_pct = 70L, label = NULL)
  list(weeks = as.integer(weeks), topics = as.character(topics), difficulty = as.integer(difficulty), count = as.integer(count), mode = mode, pool = pool,
       shuffle_questions = isTRUE(shuffle_questions), shuffle_options = isTRUE(shuffle_options), minutes = as.integer(minutes), pass_pct = as.integer(pass_pct),
       label = label %||% if (length(weeks)) paste("Week", paste(sort(weeks), collapse = "+")) else "All weeks")

# ---- attempts: items are list(id, order (1-based positions -> option index), chosen (option index or NA), flagged, ms) -----
quiz_item <- function(q, shuffle) list(id = q$id, order = if (shuffle) sample(4L) else 1:4, chosen = NA_integer_, flagged = FALSE, ms = 0)
quiz_correct_shown <- function(b, it) match(b$questions[[it$id]]$answer, it$order)
quiz_is_right <- function(b, it) !is.na(it$chosen) && it$chosen == b$questions[[it$id]]$answer
quiz_score <- function(b, a) { r <- vapply(a$items, function(it) quiz_is_right(b, it), TRUE); n <- length(r); pct <- if (n) 100 * sum(r) / n else 0
  list(correct = sum(r), total = n, answered = sum(vapply(a$items, function(it) !is.na(it$chosen), TRUE)), pct = pct, passed = pct >= a$pass_pct) }
quiz_grade <- function(pct, pass) if (pct >= 90) "Excellent" else if (pct >= 80) "Very good" else if (pct >= pass) "Pass" else if (pct >= pass - 15) "Nearly there" else "Needs more study"

# ---- progress from finished attempts -----------------------------------------------------------------------------------
quiz_answers <- function(b, attempts) { done <- Filter(function(a) !is.null(a$finished), attempts); if (!length(done)) return(data.frame(id = character(0), week = integer(0), topic = character(0), correct = logical(0), at = numeric(0)))
  done <- done[order(vapply(done, function(a) as.numeric(a$started), 0))]
  do.call(rbind, lapply(done, function(a) { it <- Filter(function(i) !is.na(i$chosen) && !is.null(b$questions[[i$id]]), a$items); if (!length(it)) return(NULL)
    data.frame(id = vapply(it, `[[`, "", "id"), week = vapply(it, function(i) b$questions[[i$id]]$week, 1L), topic = vapply(it, function(i) b$questions[[i$id]]$topic, ""),
               correct = vapply(it, function(i) quiz_is_right(b, i), TRUE), at = as.numeric(a$finished), stringsAsFactors = FALSE) })) }
quiz_history_by_id <- function(ans) split(ans$correct, factor(ans$id, levels = unique(ans$id)))
quiz_wrong_ids <- function(ans) { h <- quiz_history_by_id(ans); names(h)[vapply(h, function(v) !v[length(v)], TRUE)] }
quiz_mastered_ids <- function(ans) { h <- quiz_history_by_id(ans); names(h)[vapply(h, function(v) length(v) >= 2 && all(tail(v, 2)), TRUE)] }
quiz_topic_stats <- function(ans) { if (!nrow(ans)) return(data.frame(topic = character(0), right = integer(0), asked = integer(0), acc = numeric(0)))
  t <- unique(ans$topic); data.frame(topic = t, right = vapply(t, function(x) sum(ans$correct[ans$topic == x]), 1L), asked = vapply(t, function(x) sum(ans$topic == x), 1L),
                                     acc = vapply(t, function(x) 100 * mean(ans$correct[ans$topic == x]), 0), stringsAsFactors = FALSE, row.names = NULL) }
quiz_weak_topics <- function(ans, pass_pct = 70) { s <- quiz_topic_stats(ans); s <- s[s$asked >= 3 & s$acc < pass_pct, , drop = FALSE]; s$topic[order(s$acc, s$topic, method = "radix")] }

# ---- choosing the questions ----------------------------------------------------------------------------------------------
quiz_build <- function(b, cfg, attempts = list(), seed = NULL) {
  if (!is.null(seed)) set.seed(seed)
  qs <- Filter(function(q) (!length(cfg$weeks) || q$week %in% cfg$weeks) && (!length(cfg$topics) || q$topic %in% cfg$topics) && (!length(cfg$difficulty) || q$difficulty %in% cfg$difficulty), b$questions)
  ans <- quiz_answers(b, attempts); ids <- names(qs)
  if (cfg$pool == "new") ids <- setdiff(ids, unique(ans$id))
  if (cfg$pool == "wrong") ids <- intersect(ids, quiz_wrong_ids(ans))
  if (cfg$pool == "unmastered") ids <- setdiff(ids, quiz_mastered_ids(ans))
  if (cfg$pool == "weak") { s <- quiz_topic_stats(ans); acc <- function(id) { k <- match(b$questions[[id]]$topic, s$topic); if (is.na(k)) 50 else s$acc[k] }
    if (cfg$shuffle_questions) ids <- ids[sample(length(ids))]; ids <- ids[order(vapply(ids, acc, 0))] }
  else if (cfg$shuffle_questions) ids <- ids[sample(length(ids))] else ids <- sort(ids)
  if (cfg$count > 0 && length(ids) > cfg$count) ids <- ids[seq_len(cfg$count)]
  lapply(ids, function(id) quiz_item(b$questions[[id]], cfg$shuffle_options)) }
quiz_new_attempt <- function(items, cfg) list(attempt_id = sprintf("QZ_%.0f", as.numeric(Sys.time()) * 1000), started = Sys.time(), finished = NULL, config = cfg, items = items, pass_pct = cfg$pass_pct)

# ---- tables ------------------------------------------------------------------------------------------------------------
quiz_review_rows <- function(b, a) do.call(rbind, lapply(seq_along(a$items), function(k) { it <- a$items[[k]]; q <- b$questions[[it$id]]; cs <- quiz_correct_shown(b, it)
  data.frame(`#` = k, Week = q$week, Topic = q$topic, Question = q$question,
             `Your answer` = if (is.na(it$chosen)) "(not answered)" else sprintf("%s. %s", quiz_letter(match(it$chosen, it$order)), q$options[it$chosen]),
             `Correct answer` = sprintf("%s. %s", quiz_letter(cs), q$options[q$answer]), Result = if (is.na(it$chosen)) "not answered" else if (quiz_is_right(b, it)) "right" else "wrong",
             Why = q$explanation, check.names = FALSE, stringsAsFactors = FALSE) }))
quiz_week_table <- function(b, attempts) { ans <- quiz_answers(b, attempts); wr <- quiz_wrong_ids(ans); ms <- quiz_mastered_ids(ans)
  do.call(rbind, lapply(b$weeks, function(w) { ids <- names(Filter(function(q) q$week == w$week, b$questions)); a <- ans[ans$week == w$week, , drop = FALSE]
    only <- Filter(function(x) !is.null(x$finished) && length(x$items) && all(vapply(x$items, function(i) isTRUE(b$questions[[i$id]]$week == w$week), TRUE)), attempts)
    only <- only[order(vapply(only, function(x) as.numeric(x$started), 0))]; pc <- vapply(only, function(x) quiz_score(b, x)$pct, 0)
    data.frame(Week = w$week, Topics = w$title, Answered = sprintf("%d / %d", sum(ids %in% ans$id), length(ids)), `Accuracy %` = if (nrow(a)) round(100 * mean(a$correct)) else NA,
               Mastered = sprintf("%d / %d", sum(ids %in% ms), length(ids)), `Wrong now` = sum(ids %in% wr), `Best quiz %` = if (length(pc)) round(max(pc)) else NA,
               `Last quiz %` = if (length(pc)) round(pc[length(pc)]) else NA, check.names = FALSE, stringsAsFactors = FALSE) })) }
quiz_topic_table <- function(b, attempts, pass_pct = 70) { s <- quiz_topic_stats(quiz_answers(b, attempts))
  do.call(rbind, lapply(b$weeks, function(w) do.call(rbind, lapply(w$topics, function(t) { k <- match(t, s$topic)
    data.frame(Week = w$week, Topic = t, Questions = sum(vapply(b$questions, function(q) q$topic == t && q$week == w$week, TRUE)), Answered = if (is.na(k)) 0L else s$asked[k],
               Right = if (is.na(k)) 0L else s$right[k], `Accuracy %` = if (is.na(k)) NA else round(s$acc[k]),
               Status = if (is.na(k)) "not tried" else if (s$asked[k] < 3) "too few answers" else if (s$acc[k] >= pass_pct) "OK" else "revise", check.names = FALSE, stringsAsFactors = FALSE) })))) }
quiz_history_table <- function(b, attempts) { d <- Filter(function(a) !is.null(a$finished), attempts); if (!length(d)) return(data.frame(Note = "No quiz finished yet."))
  d <- rev(d[order(vapply(d, function(a) as.numeric(a$finished), 0))])
  do.call(rbind, lapply(d, function(a) { s <- quiz_score(b, a); data.frame(Date = format(a$finished, "%Y-%m-%d %H:%M"), Quiz = a$config$label %||% "", Score = sprintf("%d / %d", s$correct, s$total),
    `%` = round(s$pct), Result = if (s$passed) "PASS" else "not yet", Grade = quiz_grade(s$pct, a$pass_pct), check.names = FALSE, stringsAsFactors = FALSE) })) }

# ---- the same JSON as the phone (0-based option indexes), the BigQuery event, reading events back ---------------------------
quiz_to_json <- function(b, a) { s <- quiz_score(b, a)
  jsonlite::toJSON(list(attempt_id = a$attempt_id, started = format(a$started, "%Y-%m-%dT%H:%M:%OS3Z", tz = "UTC"), finished = if (is.null(a$finished)) NULL else format(a$finished, "%Y-%m-%dT%H:%M:%OS3Z", tz = "UTC"),
    config = c(a$config[c("weeks", "topics", "difficulty", "count", "mode", "pool", "minutes", "label")], list(shuffle_questions = a$config$shuffle_questions, shuffle_options = a$config$shuffle_options, pass_pct = a$pass_pct)),
    pass_pct = a$pass_pct, score = s$correct, total = s$total, pct = round(s$pct, 1), passed = s$passed,
    items = lapply(a$items, function(it) list(id = it$id, order = it$order - 1L, chosen = if (is.na(it$chosen)) NULL else it$chosen - 1L, correct = quiz_is_right(b, it), flagged = isTRUE(it$flagged), ms = it$ms))),
    auto_unbox = TRUE, null = "null", digits = NA) }
quiz_from_json <- function(b, txt) { j <- tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE), error = function(e) NULL); if (is.null(j) || is.null(j$items)) return(NULL)
  tm <- function(x) if (is.null(x)) NULL else as.POSIXct(sub("Z$", "", x), format = "%Y-%m-%dT%H:%M:%OS", tz = "UTC")
  items <- Filter(Negate(is.null), lapply(j$items, function(x) if (is.null(b$questions[[x$id]])) NULL else
    list(id = x$id, order = if (length(x$order)) as.integer(unlist(x$order)) + 1L else 1:4, chosen = if (is.null(x$chosen)) NA_integer_ else as.integer(x$chosen) + 1L, flagged = isTRUE(x$flagged), ms = as.numeric(x$ms %||% 0))))
  cfg <- j$config %||% list(); cfg$label <- cfg$label %||% ""
  list(attempt_id = j$attempt_id, started = tm(j$started), finished = tm(j$finished), config = cfg, items = items, pass_pct = as.integer(j$pass_pct %||% 70)) }
quiz_event_row <- function(b, a) { s <- quiz_score(b, a)
  data.frame(event_id = cc_id("EV"), trade_id = NA_character_, event_type = "QUIZ", note = sprintf("Course quiz %s: %d / %d (%.0f%%) %s", a$config$label %||% "", s$correct, s$total, s$pct, if (s$passed) "PASS" else "not yet"),
             response_json = as.character(quiz_to_json(b, a)), stringsAsFactors = FALSE) }
quiz_attempts_from_events <- function(b, ev) { if (is.null(ev) || !nrow(ev)) return(list()); ev <- ev[ev$event_type %in% "QUIZ", , drop = FALSE]
  a <- Filter(Negate(is.null), lapply(ev$response_json, function(t) quiz_from_json(b, t))); a[!duplicated(vapply(a, `[[`, "", "attempt_id"))] }

# ---- downloads: CSV, HTML and PDF of any quiz table --------------------------------------------------------------------
quiz_html <- function(title, df) { e <- function(x) htmltools::htmlEscape(as.character(x))
  paste0('<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>', e(title), '</title><style>body{font-family:Arial,sans-serif;margin:24px;color:#0F172A}h1{color:#002C3C}',
         'table{border-collapse:collapse;font-size:12.5px}th{background:#002C3C;color:#fff;text-align:left}th,td{border:1px solid #CBD5E1;padding:5px 8px;vertical-align:top}tr:nth-child(even) td{background:#F8FAFC}',
         '@media print{tr{page-break-inside:avoid}}</style></head><body><h1>', e(title), '</h1><p>', nrow(df), ' row(s) · saved ', format(Sys.time(), "%Y-%m-%d %H:%M"), '</p><table><thead><tr>',
         paste0('<th>', e(names(df)), '</th>', collapse = ""), '</tr></thead><tbody>',
         paste0(apply(df, 1, function(r) paste0('<tr>', paste0('<td>', e(ifelse(is.na(r), "", r)), '</td>', collapse = ""), '</tr>')), collapse = ""), '</tbody></table></body></html>') }
# every row, every column: one block per row ("Column: value" lines, wrapped), A4 pages, nothing cut
quiz_pdf <- function(file, title, df, paper = "a4") {
  wh <- switch(paper, letter = c(8.5, 11), a3 = c(11.69, 16.54), a5 = c(5.83, 8.27), c(8.27, 11.69))
  # Cairo handles every character (…, ≥, →, €); the plain pdf() device drops them. Fallback: pdf() with characters transliterated
  if (isTRUE(capabilities("cairo"))) grDevices::cairo_pdf(file, width = wh[1], height = wh[2], onefile = TRUE) else { grDevices::pdf(file, width = wh[1], height = wh[2], paper = "special"); df[] <- lapply(df, function(x) if (is.character(x)) iconv(x, "UTF-8", "ASCII//TRANSLIT", sub = "?") else x) }
  on.exit(grDevices::dev.off())
  cex <- 0.62; lh <- 0.0135 * (11.69 / wh[2]) * 1.0; wrap <- floor(110 * wh[1] / 8.27)
  graphics::par(mar = c(0, 0, 0, 0), xaxs = "i", yaxs = "i")
  newp <- function(first = FALSE) { graphics::plot.new(); graphics::plot.window(c(0, 1), c(0, 1)); y <- 0.97
    if (first) { graphics::text(0.03, y, title, adj = c(0, 1), font = 2, cex = 1.1, col = "#002C3C"); y <- y - 0.03
      graphics::text(0.03, y, sprintf("%d row(s) · saved %s", nrow(df), format(Sys.time(), "%Y-%m-%d %H:%M")), adj = c(0, 1), cex = 0.7, col = "#64748B"); y <- y - 0.03 }
    y }
  y <- newp(TRUE)
  for (i in seq_len(nrow(df))) { lines <- unlist(lapply(names(df), function(n) { v <- df[[n]][i]; strwrap(sprintf("%s: %s", n, if (is.na(v)) "" else v), width = wrap, exdent = 4) }))
    need <- (length(lines) + 1) * lh; if (y - need < 0.03) y <- newp()
    for (k in seq_along(lines)) { graphics::text(0.03, y, lines[k], adj = c(0, 1), cex = cex, font = if (k == 1) 2 else 1); y <- y - lh }
    graphics::segments(0.03, y + lh * 0.3, 0.97, y + lh * 0.3, col = "#CBD5E1"); y <- y - lh * 0.6 }
  invisible(file) }
