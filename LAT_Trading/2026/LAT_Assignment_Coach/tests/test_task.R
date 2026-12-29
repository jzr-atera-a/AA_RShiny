# tests/test_task.R - v1.2.0: key loading, the Claude call (retries, longer replies, errors, cost), whole-task feedback
# with its guard, the per-unit text files (append, read back, tricky text, numbering) and version records.
Sys.setenv(LAT_COACH_DIR = tempfile("coach"), LAT_CRED_DIR = "", ANTHROPIC_API_KEY = ""); source("global.R")
ok <- 0; bad <- 0; check <- function(x, what) { if (isTRUE(x)) ok <<- ok + 1 else { bad <<- bad + 1; cat("FAIL:", what, "\n") } }

# ---- key loading ----
kd <- tempfile("keys"); dir.create(kd); Sys.setenv(LAT_CRED_DIR = kd)
k0 <- claude_key_load(); check(k0$source == "none" && !nzchar(k0$key) && any(grepl("No ap_claude_1_line.txt", k0$notes)), "no key file and no env: no key, with a note")
writeLines(c("", "  sk-ant-api03-ABCDEFGHIJKLMNOP-wxyz  ", "second line ignored"), file.path(kd, "ap_claude_1_line.txt"))
k1 <- claude_key_load(); check(k1$source == "file" && k1$key == "sk-ant-api03-ABCDEFGHIJKLMNOP-wxyz", "key = first non-empty line of ap_claude_1_line.txt, trimmed")
check(cred_mask(k1$key) == "sk-ant-...wxyz" && !grepl("ABCDEF", cred_mask(k1$key)), "key is only shown masked")
Sys.setenv(LAT_CRED_DIR = tempfile("nokeys")); Sys.setenv(ANTHROPIC_API_KEY = "sk-ant-env-key-0000"); k2 <- claude_key_load(); check(k2$source == "env" && k2$key == "sk-ant-env-key-0000", "falls back to ANTHROPIC_API_KEY")
Sys.setenv(LAT_CRED_DIR = "", ANTHROPIC_API_KEY = ""); sd <- tempfile("saved"); dir.create(sd); writeLines("sk-ant-saved-1234", file.path(sd, "ap_claude_1_line.txt")); cred_dir_save(sd)
check(cred_dir() == sd && claude_key_load()$key == "sk-ant-saved-1234", "folder saved in Settings is used when LAT_CRED_DIR is not set")
check(!any(grepl("sk-ant", unlist(lapply(list.files(Sys.getenv("LAT_COACH_DIR"), full.names = TRUE, recursive = TRUE), readLines, warn = FALSE)))), "the app folder never holds the key")

# ---- the Claude call ----
ok_body <- function(txt, stop = "end_turn") list(status = 200L, body = list(content = list(list(type = "text", text = txt)), model = "claude-sonnet-5-6", stop_reason = stop, usage = list(input_tokens = 1000, output_tokens = 500)), retry_after = NA)
seq_http <- function(resps) { i <- 0; mts <- c(); f <- function(key, body, timeout) { i <<- i + 1; mts <<- c(mts, body$max_tokens); resps[[min(i, length(resps))]] }; list(f = f, n = function() i, mts = function() mts) }
waits <- c(); w <- function(s) waits <<- c(waits, s)
h <- seq_http(list(list(status = 529L, body = list(error = list(message = "Overloaded")), retry_after = NA), list(status = 429L, body = list(), retry_after = 2), ok_body("{\"a\":1}")))
r <- claude_call("s", "p", "k", http = h$f, wait = w); check(h$n() == 3 && r$retries == 2 && identical(waits, c(3, 2)), "busy (529) and rate limit (429) are retried, honouring retry-after")
check(abs(r$cost - (1000 * 2 + 500 * 10) / 1e6) < 1e-12, "cost from tokens at Sonnet 5.6 list prices")
h <- seq_http(list(ok_body("{\"cut", "max_tokens"), ok_body("{\"whole\": true}")))
r <- claude_call("s", "p", "k", max_tokens = 6000, http = h$f, wait = w); check(h$n() == 2 && identical(h$mts(), c(6000, 32000)) && r$text == "{\"whole\": true}", "a reply cut off by the limit is asked again with 32000 tokens")
h <- seq_http(list(ok_body("{\"cut", "max_tokens"))); r <- claude_call("s", "p", "k", http = h$f, wait = w); check(claude_cut(r) && h$n() == 2, "still cut after the second try is reported as cut")
h <- seq_http(list(ok_body("O", "max_tokens"))); r <- claude_call("s", "p", "k", max_tokens = 5, http = h$f, wait = w); check(h$n() == 1, "the 5-token connection test is never re-sent with a higher limit")
h <- seq_http(list(list(status = 401L, body = list(error = list(message = "invalid x-api-key")), retry_after = NA))); e <- tryCatch(claude_call("s", "p", "k", http = h$f, wait = w), error = function(e) conditionMessage(e))
check(grepl("refused the key", e) && h$n() == 1, "401 is not retried and says the key was refused")
h <- seq_http(list(list(status = 0L, body = list(error = list(message = "timeout")), retry_after = NA))); e <- tryCatch(claude_call("s", "p", "k", http = h$f, wait = w, tries = 2), error = function(e) conditionMessage(e))
check(grepl("could not be reached", e) && h$n() == 2, "network failure is retried, then reported")
check(usage_summary()$calls_today >= 3 && usage_summary()$cost_today > 0, "every successful call is logged with tokens and cost")
check(abs(claude_cost("claude-haiku-5-5", list(input_tokens = 200000, output_tokens = 1000)) - (200000 * 0.5 + 1000 * 2.5) / 1e6) < 1e-12, "Haiku long-prompt prices")

# ---- whole-task feedback ----
U <- UNITS$u1; tk <- unit_tasks(U)[["u1_task1"]]; check(!is.null(tk) && identical(vapply(tk$parts, `[[`, "", "id"), c("u1_1a", "u1_1b")) && tk$marks == 30 && tk$words == 1050, "Unit 1 Task 1 has parts (a) and (b), 30 marks, 1050 words")
check(length(unit_tasks(UNITS$u2)) == 4 && length(unit_tasks(UNITS$u2)[["u2_task4"]]$parts) == 3 && length(unit_tasks(UNITS$u3)) == 3, "task lists: Unit 2 has 4 tasks (Task 4 has 3 parts), Unit 3 has 3")
ta <- paste(rep("The London Stock Exchange runs an order-driven market called SETS where buy and sell orders meet in a central order book.", 5), collapse = " ")
tb <- paste(rep("The FTSE 100 fell sharply after the referendum result because sterling and risk sentiment moved together over the following days.", 6), collapse = " ")
texts <- list(u1_1a = ta, u1_1b = tb); pr <- task_prompt(tk, U, texts, "Ref list")
check(grepl("PART id=u1_1a", pr) && grepl("PART id=u1_1b", pr) && grepl("a1:", pr) && grepl("b6:", pr) && grepl("WHOLE task", pr) && grepl("\"criticism\"", pr), "task prompt holds both parts, their criteria and the task-level shape")
calls <- list(); fake <- function(system, prompt, key, model, max_tokens = 3000, ...) { calls[[length(calls) + 1]] <<- list(system = system, max_tokens = max_tokens)
  list(model = "claude-sonnet-5-6", usage = list(input_tokens = 5000, output_tokens = 2500), cost = 0.035, retries = 0, stop_reason = "end_turn", text = jsonlite::toJSON(list(readiness = "ready", summary = "Both parts answer the task. You could write \"a much better conclusion would be this one here\".",
    parts = list(list(qid = "u1_1a", readiness = "ready", summary = "Focused on one exchange.", criteria = list(list(id = "a1", status = "met", where = "runs an order-driven market called SETS", feedback = "Clear.", question = "Why order-driven?"), list(id = "a2", status = "partly", where = "words that are not in the draft at all", feedback = "Primary role thin.", question = "IPOs?")),
      strengths = list("Precise mechanism"), weaknesses = list("No settlement"), priorities = list("Explain clearing"), accuracy = list(), understanding = list("What is SETS?")),
      list(qid = "u1_1b", readiness = "developing", summary = "Example needs dating.", criteria = list(list(id = "b2", status = "met", where = "", feedback = "Event named.", question = "Exact date?")), strengths = list(), weaknesses = list("Here is a sample paragraph: the index fell"), priorities = list(), accuracy = list(list(where = "fell sharply after the referendum result", issue = "Check the size in a source.")), understanding = list())),
    task = list(strengths = list("Clear structure"), weaknesses = list("Word balance"), criticism = list(list(point = "Too descriptive in (a)", why = "G1 asks for analysis", question = "So what for traders?"), list(point = "Try writing \"the exchange is efficient because\"", why = "", question = "")),
      coherence = "Part (b) builds on (a).", priorities = list("Date the example"), understanding = list("Why does sterling matter to the FTSE 100?"))), auto_unbox = TRUE)) }
res <- task_run(tk, U, texts, "Ref", "k", "claude-sonnet-5-6", call = fake)
check(calls[[1]]$max_tokens == 4000 + 2500 * 2 && identical(calls[[1]]$system, FB_SYSTEM), "one call with the feedback-only rules and a limit sized to the parts")
check(length(res$parts) == 2 && res$parts[[1]]$qid == "u1_1a" && res$parts[[2]]$qid == "u1_1b", "feedback for every part, in order")
check(res$parts[[1]]$criteria[[1]]$where != "" && res$parts[[1]]$criteria[[2]]$where == "", "quotes checked against that part's own draft")
check(grepl("removed", res$summary) && grepl("removed", res$parts[[2]]$weaknesses[[1]]) && grepl("removed", res$task$criticism[[2]]$point), "wording suggestions removed from summary, part weaknesses and criticism")
check(res$readiness == "nearly_ready" && res$parts[[1]]$readiness == "nearly_ready", "Ready is downgraded when criteria are not all met")
check(res$counts$total == (length(tk$parts[[1]]$criteria) + 5) + (length(tk$parts[[2]]$criteria) + 5) && res$counts$met == 2, "task counts add up the parts")
check(res$cost == 0.035 && res$words == words_of(ta) + words_of(tb) && identical(res$texts$u1_1a, ta), "cost, words and the exact texts reviewed are kept")
e <- tryCatch(task_run(tk, U, list(u1_1a = ta, u1_1b = "short"), "", "k", "m", call = fake), error = function(e) conditionMessage(e)); check(grepl("every part", e) && grepl("Task 1 \\(b\\)", e) && length(calls) == 1, "a part under 40 words stops before any call, naming the part")
cut_fake <- function(...) list(text = "{", stop_reason = "max_tokens", model = "m"); e <- tryCatch(task_run(tk, U, texts, "", "k", "m", call = cut_fake), error = function(e) conditionMessage(e)); check(grepl("cut off", e), "a cut-off reply is reported plainly")
ft <- task_fb_text(res, tk); check(grepl("WHOLE TASK", ft) && grepl("Constructive criticism", ft) && grepl("PART Task 1 \\(a\\)", ft) && grepl("Think about:", ft), "feedback renders as readable text")

# ---- text files ----
f <- unit_txt_file(U); check(basename(f) == "Unit1_Assignment.txt" && basename(unit_txt_file(UNITS$u3)) == "Unit3_Assignment.txt", "one file per unit: Unit1_Assignment.txt ... Unit3_Assignment.txt")
check(length(txt_versions(U)) == 0 && next_version(U, tk$id) == 1, "no file yet: no versions, next is v1")
tricky <- paste("First line with \u00a3 and \u2014 dashes and \"quotes\".", "@@@@ PART fake | looks like a marker", TXT_END, "  indented line", "", "last", sep = "\n")
v1 <- make_version(U, tk, list(u1_1a = tricky, u1_1b = tb), "Ref A\nRef B", res, NA, "first try"); txt_append(U, v1)
v2 <- make_version(U, tk, list(u1_1a = ta, u1_1b = tb), "Ref A", NULL, 1L, "added clearing"); check(v2$version == 2, "versions are numbered per task"); txt_append(U, v2)
tk3 <- unit_tasks(U)[["u1_task2"]]; v3 <- make_version(U, tk3, list(u1_2 = "Task two text here."), "", NULL); check(v3$version == 1, "another task in the same file starts at v1"); txt_append(U, v3)
vs <- txt_versions(U); check(length(vs) == 3 && length(task_versions(U, tk$id)) == 2, "three blocks read back, two for Task 1")
a <- vs[[1]]; check(identical(a$parts$u1_1a, tricky) && identical(a$parts$u1_1b, tb), "the student's text comes back exactly, even lines that look like markers")
check(a$version == 1 && is.na(a$based_on) && a$note == "first try" && a$refs == "Ref A\nRef B" && a$words == words_of(tricky) + words_of(tb), "version, note, references and words read back")
check(!is.null(a$feedback) && a$feedback$counts$met == 2 && length(a$feedback$parts) == 2 && is.null(a$feedback$texts) && grepl("WHOLE TASK", a$feedback_text), "the feedback comes back (JSON) with its readable copy")
b <- vs[[2]]; check(is.null(b$feedback) && b$based_on == 1 && b$readiness == "-", "a version without feedback")
lines_before <- readLines(f); txt_append(U, make_version(U, tk, texts, "", NULL)); check(identical(readLines(f)[seq_along(lines_before)], lines_before), "saving appends: earlier lines are never changed")
check(sum(readLines(f) == TXT_BEGIN) == 4 && grepl("LAT Assignment Coach - Unit 1", readLines(f)[1]), "the file has a header and one block per save")
check(same_texts(list(x = " a "), list(x = "a"), "x") && !same_texts(list(x = "a"), list(x = "b"), "x"), "same_texts compares trimmed text")
check(find_task("u2_task4")$task == "Task 4" && is.null(find_task("nope")), "find_task")

cat(sprintf("test_task: %d passed, %d failed\n", ok, bad)); if (bad) quit(status = 1)
