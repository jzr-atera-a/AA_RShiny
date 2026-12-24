# tests/test_quiz.R - the course questionnaire in the R app: the bank (240 questions, 40 per week, 4 different options,
# answers spread evenly over A-D), the engine (selection, pools, shuffling keeps the right answer, scoring, pass mark,
# mastery, progress tables, downloads) and the cross-app check: attempts saved by the phone (tool/t_quiz.dart writes
# /tmp/quiz_dart.json) give exactly the same results here, and an attempt saved here reads back on the phone.
# Run from the app folder: Rscript tests/test_quiz.R   (run tool/t_quiz.dart in the Flutter app first for the cross-app part)
`%||%` <- function(x, y) if (is.null(x)) y else x
source("R/utils_quiz.R"); cc_id <- function(p) paste0(p, "_", format(as.numeric(Sys.time()) * 1e6, scientific = FALSE))
fails <- 0; check <- function(ok, what) { cat(if (isTRUE(ok)) "PASS " else "FAIL ", what, "\n"); if (!isTRUE(ok)) fails <<- fails + 1 }
b <- quiz_load()
check(length(b$questions) == 240 && length(b$weeks) == 6, "bank: 240 questions, 6 weeks")
check(!length(quiz_problems(b)), paste("bank valid", paste(head(quiz_problems(b), 3), collapse = "; ")))
for (w in b$weeks) { qs <- Filter(function(q) q$week == w$week, b$questions); pos <- tabulate(vapply(qs, `[[`, 1L, "answer"), 4)
  check(all(pos == 10) && all(vapply(qs, function(q) q$topic %in% w$topics, TRUE)), sprintf("week %d: %d topics, right answer A/B/C/D %s times", w$week, length(w$topics), paste(pos, collapse = "/"))) }
answer <- function(items, right, pass = 70L) { a <- quiz_new_attempt(items, quiz_config(pass_pct = pass, label = "t"))
  for (k in seq_along(a$items)) { it <- a$items[[k]]; q <- b$questions[[it$id]]; a$items[[k]]$chosen <- if (right(k)) q$answer else (q$answer %% 4L) + 1L }
  a$finished <- Sys.time(); a }
s1 <- quiz_build(b, quiz_config(weeks = 3, count = 10), seed = 7)
check(length(s1) == 10 && all(vapply(s1, function(i) b$questions[[i$id]]$week == 3, TRUE)) && !anyDuplicated(vapply(s1, `[[`, "", "id")), "week 3, 10 different questions from week 3")
check(all(vapply(s1, function(i) { q <- b$questions[[i$id]]; q$options[i$order[quiz_correct_shown(b, i)]] == q$options[q$answer] }, TRUE)), "shuffled answers: the right answer is still the right one")
all1 <- quiz_build(b, quiz_config(count = 0, shuffle_questions = FALSE)); check(length(all1) == 240 && all1[[1]]$id == "W1-Q01", "all questions, in order when not shuffled")
check(length(quiz_build(b, quiz_config(weeks = 1, count = 0))) == 40, "a full week = 40 questions")
h <- quiz_build(b, quiz_config(difficulty = 3, count = 0)); check(length(h) == 17, sprintf("hard only: %d questions (17 in the bank)", length(h)))
a1 <- answer(quiz_build(b, quiz_config(weeks = 1, count = 10), seed = 5), function(k) k <= 7); s <- quiz_score(b, a1)
check(s$correct == 7 && s$pct == 70 && s$passed, "scoring: 7 of 10 = 70% = pass at 70%")
a2 <- answer(quiz_build(b, quiz_config(weeks = 2, count = 10), seed = 6), function(k) k <= 6); check(!quiz_score(b, a2)$passed && quiz_grade(60, 70) == "Nearly there", "60% is below the 70% pass mark")
ans <- quiz_answers(b, list(a1, a2)); check(length(unique(ans$id)) == 20 && length(quiz_wrong_ids(ans)) == 7, "progress: 20 answered, 7 wrong last time")
wr <- quiz_build(b, quiz_config(count = 0, pool = "wrong"), list(a1, a2), seed = 9); check(length(wr) == 7, "pool my mistakes: the 7 wrong ones")
nw <- quiz_build(b, quiz_config(count = 0, pool = "new"), list(a1, a2), seed = 10); check(length(nw) == 220, "pool not answered: the other 220")
check(nrow(quiz_review_rows(b, a1)) == 10 && sum(quiz_review_rows(b, a1)$Result == "wrong") == 3, "review table: one row per question")
check(nrow(quiz_week_table(b, list(a1, a2))) == 6 && nrow(quiz_topic_table(b, list(a1, a2))) == sum(lengths(lapply(b$weeks, `[[`, "topics"))), "progress tables: 6 weeks, every topic")
ev <- quiz_event_row(b, a1); back <- quiz_from_json(b, ev$response_json); check(ev$event_type == "QUIZ" && quiz_score(b, back)$correct == 7, "event QUIZ: the attempt reads back with the same score")
tf <- tempfile(fileext = ".pdf"); quiz_pdf(tf, "Quiz review", quiz_review_rows(b, a1)); check(file.exists(tf) && file.size(tf) > 2000, "PDF download made (every row)")
txt <- system2("pdftotext", c(tf, "-"), stdout = TRUE); Encoding(txt) <- "UTF-8"; allw <- unlist(strsplit(paste(quiz_review_rows(b, a1)$Question, collapse = " "), "\\s+"))
check(all(allw %in% unlist(strsplit(paste(txt, collapse = " "), "\\s+"))), "PDF holds every word of every question")
hf <- quiz_html("Quiz review", quiz_review_rows(b, a1)); check(lengths(regmatches(hf, gregexpr("<tr>", hf))) == 11, "HTML download: every row")
# cross-app
if (file.exists("/tmp/quiz_dart.json")) { dj <- jsonlite::fromJSON("/tmp/quiz_dart.json", simplifyVector = FALSE); ex <- jsonlite::fromJSON("/tmp/quiz_dart_expect.json")
  at <- lapply(dj, function(x) quiz_from_json(b, as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null"))))
  check(identical(vapply(at, function(x) quiz_score(b, x)$correct, 1L), as.integer(ex$scores)), sprintf("phone attempts read here: same scores (%s)", paste(ex$scores, collapse = ", ")))
  an <- quiz_answers(b, at); check(identical(sort(quiz_wrong_ids(an)), sort(as.character(ex$wrong))) && identical(sort(quiz_mastered_ids(an)), sort(as.character(ex$mastered))), "same mistakes and mastered questions as the phone")
  check(identical(quiz_weak_topics(an), as.character(ex$weak)), "same weak topics, same order")
  wt <- quiz_week_table(b, at); check(identical(wt$Answered, as.character(ex$week_answered)) && identical(as.integer(wt$`Accuracy %`), as.integer(ex$week_acc)), "same progress by week")
  check(identical(quiz_topic_table(b, at)$Status, as.character(ex$topic_status)), "same status for every topic")
  writeLines(as.character(quiz_to_json(b, a1)), "/tmp/quiz_r.json") } else cat("SKIP cross-app (run tool/t_quiz.dart in the Flutter app first)\n")
cat(if (fails == 0) "\nALL QUIZ CHECKS PASSED\n" else sprintf("\n%d CHECK(S) FAILED\n", fails)); quit(status = if (fails == 0) 0 else 1)
