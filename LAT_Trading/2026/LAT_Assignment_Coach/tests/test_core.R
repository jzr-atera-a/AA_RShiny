# tests/test_core.R - briefs, word counts, the feedback prompt, parsing, the safety guard, storage and the Word export.
Sys.setenv(LAT_COACH_DIR = tempfile("coach")); source("global.R")
ok <- 0; bad <- 0; check <- function(x, what) { if (isTRUE(x)) ok <<- ok + 1 else { bad <<- bad + 1; cat("FAIL:", what, "\n") } }
for (u in UNITS) { check(sum(vapply(u$questions, `[[`, 0, "marks")) == 100, paste(u$short, "marks add up to 100"))
  tw <- sum(vapply(unique(lapply(u$questions, function(q) c(q$task, q$task_words))), function(x) as.numeric(x[2]), 0)); check(tw >= u$words[1] && tw <= u$words[2], paste(u$short, "task words within the unit range"))
  for (t in unique(vapply(u$questions, `[[`, "", "task"))) { qq <- Filter(function(q) q$task == t, u$questions); check(sum(vapply(qq, `[[`, 0, "words")) == qq[[1]]$task_words, paste(u$short, t, "part words add up to the task")) }
  for (q in u$questions) check(length(q$criteria) >= 4 && nzchar(q$text), paste(q$id, "has text and criteria")) }
check(length(UNITS$u1$questions) == 6 && length(UNITS$u2$questions) == 7 && length(UNITS$u3$questions) == 3, "one tab per marked question: 6, 7, 3")
check(words_of("Hello world, it's 2026 - a test.") == 6, "word count ignores lone dashes"); check(words_of("") == 0, "empty is 0")
q <- UNITS$u2$questions[[5]]; draft <- paste(rep("Pivot points are calculated from the previous day's high, low and close and traders use them as support.", 6), collapse = " ")
p <- fb_prompt(q, UNITS$u2, draft); check(grepl("e1:", p) && grepl("G1:", p) && grepl("<<<DRAFT", p) && grepl("350 words", p), "prompt has criteria, generic criteria, draft and word guidance")
check(grepl("Never write, rewrite", FB_SYSTEM) && grepl("Do not supply new facts", FB_SYSTEM), "system prompt forbids writing and new facts")
fake <- function(system, prompt, key, model, ...) list(model = "fake", usage = list(), text = paste0("Here you go: ", jsonlite::toJSON(list(readiness = "developing", summary = "A start. You could write \"Pivot points give a clear framework for intraday traders\" here.",
  criteria = list(list(id = "e1", status = "met", where = "calculated from the previous day's high, low and close", feedback = "Clear.", question = "What does S2 add?"),
                  list(id = "e2", status = "partly", where = "a sentence the student never wrote at all ok", feedback = "Bounce or breakout?", question = "When would you fade a level?"),
                  list(id = "e3", status = "oops", where = "", feedback = "No example.", question = "Which day?"), list(id = "G1", status = "not_met", where = "", feedback = "Mostly description.", question = "So what?")),
  strengths = list("Accurate formula"), priorities = list("Add a worked example", "Here is an example paragraph: pivots are great"), accuracy = list(), understanding = list("Why might pivots be self-fulfilling?")), auto_unbox = TRUE), " Thanks."))
j <- fb_run(q, UNITS$u2, draft, "", "k", "m", call = fake)
check(grepl("removed", j$summary), "suggested wording in the summary is removed"); check(j$criteria[[1]]$where != "", "a real quote from the draft is kept"); check(j$criteria[[2]]$where == "", "a quote not in the draft is removed")
check(j$criteria[[3]]$status == "not_met", "an unknown status becomes not_met"); check(grepl("removed", j$priorities[[2]]), "an example paragraph in the priorities is removed"); check(j$removed >= 3, "removals are counted")
check(j$counts$met == 1 && j$counts$partly == 1 && j$counts$total == length(q$criteria) + length(GENERIC_CRITERIA), "criteria counts")
check(inherits(tryCatch(fb_run(q, UNITS$u2, "too short", "", "k", "m", call = fake), error = function(e) e), "error"), "under 40 words is refused before any call")
check(inherits(tryCatch(claude_call("s", "p", ""), error = function(e) e), "error"), "no key, no call")
check(identical(ref_citations("as shown (Bulkowski, 2021) and (Bank of England, 2024a) but not (2021)"), c("(Bulkowski, 2021)", "(Bank of England, 2024a)")), "citations found")
d <- list(u1_1a = "First paragraph.\n\nSecond paragraph.", u1_1b = "Index part.", u1_refs = "Bulkowski, T. (2021) Encyclopedia of chart patterns. Wiley.")
invisible(drafts_save(d)); check(identical(drafts_load()$u1_1a, d$u1_1a), "drafts saved and read back")
h <- history_add(list(id = "x", kind = "feedback", qid = "u2_4i", feedback = j)); hl <- history_load(); check(hl[[1]]$feedback$counts$met == 1, "feedback history read back with its counts")
f <- tempfile(fileext = ".docx"); export_docx(UNITS$u1, d, list(name = "Jose F Zubizarreta", lat_id = "D1005749", abe = "", date = "27/12/2026"), f)
x <- officer::docx_summary(officer::read_docx(f)); txt <- paste(x$text, collapse = "\n")
check(grepl("Word Count: 6", txt) && grepl("Second paragraph", txt) && grepl("D1005749", txt) && grepl("Bulkowski", txt) && grepl("Task 1 \\(b\\)", txt), "Word export: header, word count per task, answers, references")
check(!bq_ready(), "BigQuery off without a key file"); check(grepl("not set up", bq_append(list())), "BigQuery off keeps working")
cat(sprintf("test_core: %d passed, %d failed\n", ok, bad)); if (bad > 0) quit(status = 1)
