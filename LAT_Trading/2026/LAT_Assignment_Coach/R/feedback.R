# R/feedback.R - the only use of the Claude API in this app: feedback on the student's own draft against the question's
# criteria. Claude is instructed never to write, rewrite, complete or outline any part of the answer, and the reply is
# checked here before it is shown (see fb_guard): anything that looks like text for the answer is removed.

words_of <- function(x) { x <- paste(x, collapse = " "); if (!nzchar(trimws(x))) return(0L); w <- strsplit(trimws(x), "\\s+")[[1]]; sum(grepl("[[:alnum:]]", w)) }

FB_SYSTEM <- paste(
  "You are a strict but supportive assessor for a UK Level 5 Diploma in Applied Financial Trading (London Academy of Trading).",
  "The student writes every word of the assignment personally. Your ONLY job is to give feedback on the student's draft against the criteria given, so the student can improve their own thinking and writing.",
  "Absolute rules - breaking any of them makes your reply unusable:",
  "1. Never write, rewrite, rephrase, paraphrase, complete, extend or polish any sentence, paragraph, heading or bullet that could go into the answer. No model answers, no example paragraphs, no sample openings or conclusions, no 'you could write ...', no fill-in templates, no outlines with content.",
  "2. Do not supply new facts, figures, dates, events, examples, definitions, theories, authors or sources for the student to use. You may say WHAT KIND of thing is missing (for example 'a dated political event with the index reaction measured') but not WHICH one.",
  "3. You may point out that a claim in the draft looks inaccurate or unsupported and say why in general terms, so the student checks it in a source; do not give the corrected fact.",
  "4. Quote the draft only to locate a point, at most 12 words per quote, copied exactly.",
  "5. Ask questions that make the student think (Socratic): what, why, how much, compared with what, so what.",
  "6. Judge each criterion strictly against what the draft actually says: met, partly or not_met. Do not give credit for what the student might mean.",
  "7. Do not give a mark or grade. Give a readiness level only.",
  "8. Write in plain British English, briefly. Reply with ONE JSON object and nothing else.", sep = "\n")

fb_prompt <- function(q, unit, draft, refs = "", wc = words_of(draft)) {
  crit <- c(vapply(q$criteria, function(c) sprintf("- %s: %s", c$id, c$text), ""), vapply(GENERIC_CRITERIA, function(c) sprintf("- %s: %s", c$id, c$text), ""))
  paste0("UNIT: ", unit$title, "\nLEARNING OUTCOME: ", unit$outcome, "\nQUESTION ", q$label, " (", q$marks, " marks): ", q$text,
    "\nWORD GUIDANCE: about ", q$words, " words for this part", if (q$task_words != q$words) sprintf(" (%d for the whole %s)", q$task_words, q$task) else "", ". The draft has ", wc, " words.",
    if (length(q$guidance)) paste0("\nCOURSE GUIDANCE FOR THIS TASK:\n", paste0("- ", q$guidance, collapse = "\n")) else "",
    "\n\nCRITERIA (assess every one, using these ids):\n", paste(crit, collapse = "\n"),
    "\n\nSTUDENT'S REFERENCE LIST (for checking that citations are supported; do not add to it):\n", if (nzchar(trimws(refs))) refs else "(none given yet)",
    "\n\nSTUDENT'S DRAFT (between the markers):\n<<<DRAFT\n", draft, "\nDRAFT>>>\n\n",
    "Reply with exactly this JSON shape:\n",
    '{"readiness": "not_ready" | "developing" | "nearly_ready" | "ready",',
    ' "summary": "two or three sentences on where the draft stands against the question (no rewriting)",',
    ' "criteria": [{"id": "criterion id", "status": "met" | "partly" | "not_met", "where": "exact quote of at most 12 words from the draft, or empty", "feedback": "what is missing, weak or unclear, as guidance not text", "question": "one question that pushes the student\'s thinking on this criterion"}],',
    ' "strengths": ["what already works, briefly"],',
    ' "priorities": ["the three most important things to work on next, as actions for the student"],',
    ' "accuracy": [{"where": "exact quote of at most 12 words", "issue": "why it may be inaccurate or needs a source, without giving the correct fact"}],',
    ' "understanding": ["two or three questions the student should be able to answer without notes if they understand the concepts behind this question"]}',
    "\nReady means every criterion is met. Remember: no sentences for the answer, no new facts or examples.") }

# claude_call() is in R/claude.R (key loading, retries, token limit, usage and cost)

fb_parse <- function(txt) { s <- regexpr("\\{", txt); e <- max(gregexpr("\\}", txt)[[1]]); if (s < 0 || e < s) stop("The feedback could not be read (no JSON).")
  j <- jsonlite::fromJSON(substr(txt, s, e), simplifyVector = FALSE)
  j$readiness <- match.arg(tolower(j$readiness %||% "developing"), c("not_ready", "developing", "nearly_ready", "ready")); j }

# Safety net on top of the instructions: removes anything that reads like text for the answer, and quotes that are not
# in the draft or are longer than 12 words. Returns the cleaned feedback and how many items were removed.
FB_BANNED <- "(you could write|you might write|for example, write|try writing|consider writing|a possible (opening|sentence|paragraph)|here is (a|an) (example|sample|version|paragraph)|sample (answer|paragraph|sentence)|rewrite (it|this) as|reword (it|this) as|e\\.g\\.,? ['\"])"
fb_guard <- function(j, draft) { removed <- 0L; norm <- function(x) tolower(gsub("\\s+", " ", x)); d <- norm(draft)
  clean_text <- function(x, limit = 70) { if (is.null(x) || !nzchar(x)) return(x %||% "")
    if (grepl(FB_BANNED, x, ignore.case = TRUE)) { removed <<- removed + 1L; return("[removed: it suggested wording for the answer]") }
    q <- regmatches(x, gregexpr("[\"\u201c][^\"\u201d]{20,}[\"\u201d]", x))[[1]]
    for (k in q) { inner <- gsub("^[\"\u201c]|[\"\u201d]$", "", k); if (!grepl(norm(inner), d, fixed = TRUE) || words_of(inner) > 12) { x <- sub(k, "[quote removed]", x, fixed = TRUE); removed <<- removed + 1L } }
    w <- strsplit(x, "\\s+")[[1]]; if (length(w) > limit) { x <- paste(c(w[1:limit], "..."), collapse = " ") }; x }
  clean_quote <- function(x) { if (is.null(x) || !nzchar(x)) return(""); if (words_of(x) > 12 || !grepl(norm(gsub("^[\"\u201c ]+|[\"\u201d ]+$", "", x)), d, fixed = TRUE)) { removed <<- removed + 1L; return("") }; x }
  j$summary <- clean_text(j$summary, 90)
  j$criteria <- lapply(j$criteria %||% list(), function(c) { c$status <- if (tolower(c$status %||% "") %in% c("met", "partly", "not_met")) tolower(c$status) else "not_met"
    c$where <- clean_quote(c$where); c$feedback <- clean_text(c$feedback); c$question <- clean_text(c$question, 40); c })
  for (k in c("strengths", "weaknesses", "priorities", "understanding")) if (!is.null(j[[k]]) || k != "weaknesses") j[[k]] <- lapply(j[[k]] %||% list(), function(x) clean_text(as.character(x), 50))
  j$accuracy <- lapply(j$accuracy %||% list(), function(a) list(where = clean_quote(a$where), issue = clean_text(a$issue, 50)))
  j$removed <- removed; j }

fb_counts <- function(j, ids) { st <- vapply(j$criteria, function(c) c$status, ""); names(st) <- vapply(j$criteria, function(c) c$id, "")
  st <- st[intersect(names(st), ids)]; list(met = sum(st == "met"), partly = sum(st == "partly"), not_met = length(ids) - sum(st == "met") - sum(st == "partly"), total = length(ids)) }

# one feedback round, end to end (call can be replaced in tests)
fb_run <- function(q, unit, draft, refs, key, model, call = getOption("lat_coach.call", claude_call)) {
  wc <- words_of(draft); if (wc < 40) stop("Write at least 40 words of your own before asking for feedback.")
  r <- call(FB_SYSTEM, fb_prompt(q, unit, draft, refs, wc), key, model)
  if (isTRUE(claude_cut(r))) stop("Claude's reply was cut off by the length limit even after a second try. Try again, or use a model with a longer reply.")
  j <- fb_guard(fb_parse(r$text), draft)
  ids <- c(vapply(q$criteria, `[[`, "", "id"), vapply(GENERIC_CRITERIA, `[[`, "", "id"))
  j$counts <- fb_counts(j, ids); j$words <- wc; j$model <- r$model; j$usage <- r$usage; j$cost <- r$cost; j }

# the references tab
REF_SYSTEM <- paste(FB_SYSTEM, "For this request you check a reference list and the in-text citations of the answers. Do not add, correct or write any reference.", sep = "\n")
ref_prompt <- function(unit, refs, answers) paste0("UNIT: ", unit$title, "\nCRITERIA:\n", paste(vapply(REF_CRITERIA, function(c) sprintf("- %s: %s", c$id, c$text), ""), collapse = "\n"),
  "\n\nREFERENCE LIST:\n<<<REFS\n", refs, "\nREFS>>>\n\nCITATIONS FOUND IN THE ANSWERS (author-year in brackets, as found by a simple search):\n", paste(unique(ref_citations(answers)), collapse = "; "),
  '\n\nReply with exactly this JSON shape: {"readiness": "not_ready"|"developing"|"nearly_ready"|"ready", "summary": "...", "criteria": [{"id": "...", "status": "met"|"partly"|"not_met", "where": "", "feedback": "...", "question": "..."}], "strengths": [], "priorities": [], "accuracy": [], "understanding": []}')
ref_citations <- function(answers) unlist(regmatches(answers, gregexpr("\\([A-Z][^()]{1,80}?,? (19|20)[0-9]{2}[a-z]?[^()]{0,40}\\)", answers)))
