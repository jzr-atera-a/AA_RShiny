# R/workspace.R - the student's own working material: idea cards and the plan, the sources log (Harvard lines from the
# student's own entries), viva sessions, the understanding drills, daily words, milestones, the authorship log, the AI-use
# statement and the submission check. Plus the extra feedback modes (paragraphs, devil's advocate, viva, second opinion),
# which all go through the same guard as the criteria feedback.

CARD_TYPES <- c("Claim" = "claim", "Evidence" = "evidence", "Example" = "example", "Source note" = "source", "Counter-argument" = "counter", "My judgement" = "judgement", "Section (plan heading)" = "section")
CARD_COL <- c(claim = "#0e7490", evidence = "#15803d", example = "#7c3aed", source = "#64748b", counter = "#b45309", judgement = "#be185d", section = "#002C3C")

json_store <- function(name) list(load = function() read_json_or(store_file(name), list()), save = function(x) write_json_safe(x, store_file(name)))
IDEAS <- json_store("ideas.json"); SOURCES <- json_store("sources.json"); VIVA <- json_store("viva.json"); DRILLS <- json_store("drills.json")
DAILY <- json_store("daily.json"); AUTH <- json_store("authorship.json"); PREFS <- json_store("prefs.json"); CHECKLIST <- json_store("checklist.json")

card_new <- function(type, text, criteria = character(0), source = "", budget = NA) list(id = new_id("C"), type = type, text = text, criteria = as.list(criteria), source = source, budget = budget, at = format(Sys.time(), "%Y-%m-%d %H:%M"))
card_move <- function(cards, id, dir) { i <- which(vapply(cards, `[[`, "", "id") == id); j <- i + dir; if (!length(i) || j < 1 || j > length(cards)) return(cards); tmp <- cards[[i]]; cards[[i]] <- cards[[j]]; cards[[j]] <- tmp; cards }
# which criteria have no idea card yet
ideas_gap <- function(q, cards) { have <- unique(unlist(lapply(cards, function(c) unlist(c$criteria)))); setdiff(vapply(q$criteria, `[[`, "", "id"), have) }
# the plan: sections in order, each with its cards and a word budget (typed, or the rest split evenly)
plan_sections <- function(cards, words) { if (!length(cards)) return(list()); out <- list(); cur <- list(title = "(before the first section)", budget = NA, cards = list())
  for (c in cards) { if (identical(c$type, "section")) { if (length(cur$cards) || !identical(cur$title, "(before the first section)")) out[[length(out) + 1]] <- cur; cur <- list(title = c$text, budget = suppressWarnings(as.numeric(c$budget)), cards = list()) } else cur$cards[[length(cur$cards) + 1]] <- c }
  out[[length(out) + 1]] <- cur; b <- vapply(out, function(s) if (is.null(s$budget) || is.na(s$budget)) NA_real_ else s$budget, 0); left <- max(0, words - sum(b, na.rm = TRUE)); n <- sum(is.na(b))
  for (i in seq_along(out)) out[[i]]$budget_used <- if (is.na(b[i])) round(left / max(1, n)) else b[i]; out }

# sources: Harvard line from the student's own fields
harvard <- function(s) { s <- lapply(s, function(x) if (is.null(x)) "" else as.character(x))
  au <- if (nzchar(s$author)) s$author else "Anon."; yr <- if (nzchar(s$year)) s$year else "n.d."; ti <- if (nzchar(s$title)) paste0(s$title, ".") else ""
  pub <- if (nzchar(s$publisher)) paste0(" ", s$publisher, ".") else ""; url <- if (nzchar(s$url)) paste0(" Available at: ", s$url, if (nzchar(s$accessed)) paste0(" (Accessed: ", s$accessed, ")") else "", ".") else ""
  trimws(sprintf("%s (%s) %s%s%s", au, yr, ti, pub, url)) }
source_cited <- function(s, answers) { a <- tolower(answers); fam <- tolower(trimws(sub(",.*$| and .*$| & .*$", "", s$author %||% ""))); nzchar(fam) && grepl(fam, a, fixed = TRUE) && (!nzchar(s$year %||% "") || grepl(s$year, answers, fixed = TRUE)) }

# daily words: the highest total of the day; words written today = today's total minus the last earlier total
daily_update <- function(total) { d <- DAILY$load(); k <- format(Sys.Date()); d[[k]] <- max(total, d[[k]] %||% 0); DAILY$save(d); d }
daily_series <- function(d) { if (!length(d)) return(data.frame(day = as.Date(character(0)), total = numeric(0), written = numeric(0)))
  df <- data.frame(day = as.Date(names(d)), total = unlist(d)); df <- df[order(df$day), ]; df$written <- pmax(0, df$total - c(0, head(df$total, -1))); df }
streak <- function(df) { if (!nrow(df)) return(0L); days <- df$day[df$written > 0]; if (!length(days)) return(0L); s <- 0L; d <- Sys.Date(); if (!(d %in% days)) d <- d - 1
  while (d %in% days) { s <- s + 1L; d <- d - 1 }; s }

milestones <- function(H, drafts, viva) { fb <- Filter(function(r) identical(r$kind, "feedback") && !grepl("_refs$", r$qid), H); tot <- sum(vapply(all_questions(), function(q) words_of(drafts[[q$id]] %||% ""), 0))
  ready_q <- unique(vapply(Filter(function(r) identical(r$feedback$readiness, "ready"), fb), `[[`, "", "qid")); unit_ready <- vapply(UNITS, function(u) all(vapply(u$questions, function(q) q$id %in% ready_q, TRUE)), TRUE)
  met <- unique(unlist(lapply(fb, function(r) paste(r$qid, vapply(Filter(function(c) c$status == "met", r$feedback$criteria), `[[`, "", "id"))))); vs <- Filter(function(v) !is.null(v$grade), viva)
  sec <- if (length(vs)) max(vapply(vs, function(v) v$grade$secure_share %||% 0, 0)) else 0; df <- daily_series(DAILY$load())
  data.frame(milestone = c("First feedback round", "First question Ready", "Unit 1 fully Ready", "Unit 2 fully Ready", "Unit 3 fully Ready", "1,000 words written", "5,000 words written", "10,000 words written", "25 criteria met", "50 criteria met", "A viva with 80% secure answers", "A 3-day writing streak", "A 7-day writing streak"),
    done = c(length(fb) > 0, length(ready_q) > 0, unit_ready[["u1"]], unit_ready[["u2"]], unit_ready[["u3"]], tot >= 1000, tot >= 5000, tot >= 10000, length(met) >= 25, length(met) >= 50, sec >= 0.8, streak(df) >= 3, streak(df) >= 7), stringsAsFactors = FALSE) }

# authorship: focus time and typed / pasted characters per question and day (from www/coach.js)
auth_add <- function(evt) { a <- AUTH$load(); id <- evt$id; k <- format(Sys.Date()); a[[id]] <- a[[id]] %||% list(); r <- a[[id]][[k]] %||% list(focus_ms = 0, typed = 0, pasted = 0, deleted = 0, pastes = 0)
  for (f in c("focus_ms", "typed", "pasted", "deleted", "pastes")) r[[f]] <- (r[[f]] %||% 0) + as.numeric(evt[[f]] %||% 0); a[[id]][[k]] <- r; AUTH$save(a); a }
auth_summary <- function(a, ids) { rows <- lapply(ids, function(id) { d <- a[[id]] %||% list(); if (!length(d)) return(NULL); s <- function(f) sum(vapply(d, function(x) as.numeric(x[[f]] %||% 0), 0))
  data.frame(id = id, days = length(d), minutes = round(s("focus_ms") / 60000), typed = s("typed"), pasted = s("pasted"), pastes = s("pastes"), stringsAsFactors = FALSE) }); rows <- Filter(Negate(is.null), rows); if (length(rows)) do.call(rbind, rows) else data.frame() }

ai_statement <- function(u, H, a) { ids <- vapply(u$questions, `[[`, "", "id"); fb <- Filter(function(r) r$qid %in% c(ids, paste0(u$id, "_refs")) && r$kind %in% c("feedback", "paragraphs", "devil", "viva", "second"), H)
  n <- table(factor(vapply(fb, `[[`, "", "kind"), levels = c("feedback", "paragraphs", "devil", "viva", "second"))); sm <- auth_summary(a, ids); mins <- sum(sm$minutes %||% 0); ty <- sum(sm$typed %||% 0); pa <- sum(sm$pasted %||% 0)
  sprintf(paste("Statement on the use of AI (%s). I wrote every part of this assignment myself. I used the LAT Assignment Coach, which sends my own drafts to Claude (Anthropic) for feedback against the criteria of each question; it does not write, rewrite or suggest wording, and it does not supply facts, examples or sources.",
    "Over %d day(s) I spent about %d minutes writing in the Coach and typed about %s characters (%s were pasted, mainly my own notes). I asked for %d rounds of criteria feedback, %d paragraph reviews, %d sets of objections, %d viva checks and %d second opinions. All facts, examples, sources and arguments are my own work and judgement."),
    u$short, max(c(0, sm$days)), mins, format(ty, big.mark = ","), format(pa, big.mark = ","), n[["feedback"]], n[["paragraphs"]], n[["devil"]], n[["viva"]], n[["second"]]) }

# ---- extra feedback modes ----------------------------------------------------------------------------------------------
para_prompt <- function(q, unit, draft) { p <- paragraphs(draft); ids <- c(vapply(q$criteria, `[[`, "", "id"), vapply(GENERIC_CRITERIA, `[[`, "", "id"))
  paste0("UNIT: ", unit$title, "\nQUESTION ", q$label, ": ", q$text, "\nCRITERIA: ", paste(vapply(c(q$criteria, GENERIC_CRITERIA), function(c) sprintf("%s: %s", c$id, c$text), ""), collapse = " | "),
    "\n\nThe draft, paragraph by paragraph:\n", paste(sprintf("[P%d] %s", seq_along(p), p), collapse = "\n\n"),
    '\n\nFor EACH paragraph reply with one entry. JSON only: {"paragraphs": [{"n": 1, "serves": ["criterion ids it contributes to"], "kind": "description" | "analysis" | "evaluation" | "mixed", "weakest": "exact quote of at most 12 words of its weakest sentence", "why": "why that sentence is weak, as guidance", "question": "one question that would make the paragraph stronger"}], "unserved": ["criterion ids no paragraph serves"]}') }
devil_prompt <- function(q, unit, draft) paste0("UNIT: ", unit$title, "\nQUESTION ", q$label, ": ", q$text, "\n\nDRAFT:\n<<<DRAFT\n", draft, "\nDRAFT>>>\n\n",
  "Act as a sceptical Level 5 marker. List the 5 to 7 strongest objections a marker could raise against this draft's argument, evidence or conclusions. Each must be a QUESTION to the student, never an answer or a correction. ",
  'JSON only: {"objections": [{"where": "exact quote of at most 12 words, or empty", "question": "the objection as a question", "type": "evidence" | "logic" | "balance" | "accuracy" | "relevance"}]}')
viva_q_prompt <- function(q, unit, draft) paste0("UNIT: ", unit$title, "\nQUESTION ", q$label, ": ", q$text, "\n\nDRAFT:\n<<<DRAFT\n", draft, "\nDRAFT>>>\n\n",
  "Prepare a short oral-exam style viva to test whether the student understands the concepts behind this question and their own draft. Ask 6 open questions, from basic to demanding, that the student must answer in their own words without notes. Questions only: no hints, no answers. ",
  'JSON only: {"questions": [{"n": 1, "question": "...", "concept": "the concept tested, in two to five words"}]}')
viva_g_prompt <- function(q, unit, qa) paste0("UNIT: ", unit$title, "\nQUESTION ", q$label, ": ", q$text, "\n\nThe student's viva answers (their own words, from memory):\n",
  paste(vapply(seq_along(qa), function(i) sprintf("Q%d: %s\nA%d: %s", i, qa[[i]]$question, i, qa[[i]]$answer %||% ""), ""), collapse = "\n\n"),
  "\n\nGrade each answer for UNDERSTANDING only (not style). Do not give the correct answer or any fact: say what is missing or confused in general terms and name the concept to revisit. ",
  'JSON only: {"answers": [{"n": 1, "level": "secure" | "partial" | "insecure", "feedback": "what the answer shows and what is missing, without giving the answer", "revisit": "concept to revisit, in two to five words"}], "summary": "one or two sentences"}')
mode_call <- function(prompt, key, model, call = getOption("lat_coach.call", claude_call)) fb_parse_any(call(FB_SYSTEM, prompt, key, model)$text)
fb_parse_any <- function(txt) { s <- regexpr("\\{", txt); e <- max(gregexpr("\\}", txt)[[1]]); if (s < 0 || e < s) stop("The reply could not be read (no JSON)."); jsonlite::fromJSON(substr(txt, s, e), simplifyVector = FALSE) }
# the same guard for the other modes: text fields cleaned, quotes kept only if they are in the draft
guard_fields <- function(items, draft, text = c("why", "question", "feedback", "summary", "revisit", "concept"), quote = c("where", "weakest")) {
  g <- function(x) fb_guard(list(summary = x, criteria = list()), draft)$summary; q <- function(x) { if (is.null(x) || !nzchar(x)) return(""); r <- fb_guard(list(summary = "", criteria = list(list(id = "x", status = "met", where = x, feedback = "", question = ""))), draft); r$criteria[[1]]$where }
  lapply(items, function(it) { for (f in intersect(names(it), text)) it[[f]] <- g(as.character(it[[f]])); for (f in intersect(names(it), quote)) it[[f]] <- q(as.character(it[[f]])); it }) }
second_opinion <- function(q, unit, draft, refs, key, models, call = getOption("lat_coach.call", claude_call)) { r <- lapply(models, function(m) fb_run(q, unit, draft, refs, key, m, call = call)); names(r) <- models
  ids <- vapply(r[[1]]$criteria, `[[`, "", "id"); st <- function(j, id) { x <- Filter(function(c) c$id == id, j$criteria); if (length(x)) x[[1]]$status else "not_met" }
  tab <- data.frame(id = ids, a = vapply(ids, function(i) st(r[[1]], i), ""), b = vapply(ids, function(i) st(r[[2]], i), ""), stringsAsFactors = FALSE); tab$agree <- tab$a == tab$b; list(runs = r, table = tab, agreement = mean(tab$agree)) }

# spaced repetition for the understanding drills: next review after 1, 3, 7, 14, 30 days
drill_next <- function(box, rating) { box <- if (rating == "got") min(5, box + 1) else if (rating == "shaky") max(1, box) else 1; list(box = box, due = format(Sys.Date() + c(1, 3, 7, 14, 30)[box])) }
drills_from_history <- function(H, drills) { for (r in H) if (identical(r$kind, "feedback")) for (u in r$feedback$understanding %||% list()) { k <- paste0(r$qid, "::", u); if (is.null(drills[[k]])) drills[[k]] <- list(qid = r$qid, question = u, box = 1, due = format(Sys.Date()), answers = list()) }; drills }
