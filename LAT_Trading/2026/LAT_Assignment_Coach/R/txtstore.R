# R/txtstore.R - one plain-text file per unit assignment (Unit1_Assignment.txt, Unit2_Assignment.txt,
# Unit3_Assignment.txt) in the app's folder. Every save APPENDS a new version block: nothing in the file is ever
# overwritten. A block holds the version number, date and time, task, words, readiness, the text of every part, the
# references, the feedback in readable form (for Notepad) and the same feedback as one JSON line (so the app can load it
# back). Lines of the student's own text that begin with the marker "@@@@" are saved with one leading space so they can
# never be mistaken for a marker, and that space is removed again on loading.

TXT_BEGIN <- "@@@@@@@@@@ LAT COACH VERSION BEGIN @@@@@@@@@@"
TXT_END <- "@@@@@@@@@@ LAT COACH VERSION END @@@@@@@@@@"
TXT_SEC <- "@@@@ "
unit_txt_file <- function(unit) file.path(store_dir(), sprintf("Unit%s_Assignment.txt", sub("^u", "", unit$id)))

txt_escape <- function(x) { l <- strsplit(gsub("\r\n?", "\n", x %||% ""), "\n", fixed = TRUE)[[1]]; if (!length(l)) return(""); l <- ifelse(startsWith(l, "@@@@") | startsWith(l, " @@@@"), paste0(" ", l), l); paste(l, collapse = "\n") }
txt_unescape <- function(l) ifelse(startsWith(l, " @@@@") | startsWith(l, "  @@@@"), substring(l, 2), l)

txt_header <- function(unit) paste0("LAT Assignment Coach - ", unit$title, "\nEvery saved version of each task is appended below, newest at the end. Each block starts with\n",
  TXT_BEGIN, " and ends with ", TXT_END, ".\nThe app reads this file back to load earlier versions: edit your answers in the app, not here.\n")

txt_block <- function(v) { L <- c(TXT_BEGIN,
    sprintf("Unit: %s", v$unit), sprintf("Task: %s", v$task), sprintf("Task id: %s", v$task_id), sprintf("Version: %d", as.integer(v$version)), sprintf("Saved: %s", v$saved),
    sprintf("Based on version: %s", if (is.null(v$based_on) || is.na(v$based_on)) "-" else as.character(v$based_on)), sprintf("Words: %d", as.integer(v$words)),
    sprintf("Has feedback: %s", if (is.null(v$feedback)) "no" else "yes"), sprintf("Readiness: %s", v$readiness %||% "-"), sprintf("Criteria met: %s", v$criteria %||% "-"),
    sprintf("Model: %s", v$model %||% "-"), sprintf("Cost: %s", v$cost_txt %||% "-"), sprintf("Note: %s", gsub("[\r\n]+", " ", v$note %||% "")))
  for (q in names(v$parts)) { qq <- find_question(q); L <- c(L, sprintf("%sPART %s | %s | %d words", TXT_SEC, q, qq$label %||% q, words_of(v$parts[[q]])), txt_escape(v$parts[[q]])) }
  L <- c(L, paste0(TXT_SEC, "REFERENCES"), txt_escape(v$refs %||% ""))
  L <- c(L, paste0(TXT_SEC, "FEEDBACK (readable)"), txt_escape(v$feedback_text %||% "(no feedback saved with this version)"))
  L <- c(L, paste0(TXT_SEC, "FEEDBACK JSON"), if (is.null(v$feedback)) "null" else as.character(jsonlite::toJSON(v$feedback, auto_unbox = TRUE, null = "null", digits = NA)), TXT_END, "")
  paste(L, collapse = "\n") }

# append one version; returns the version record as saved
txt_append <- function(unit, v) { f <- unit_txt_file(unit); new <- !file.exists(f)
  con <- file(f, open = "a", encoding = "UTF-8"); on.exit(close(con)); if (new) writeLines(txt_header(unit), con, useBytes = FALSE)
  writeLines(txt_block(v), con, useBytes = FALSE); invisible(v) }

# read every version back: a list of records, in file order
txt_versions <- function(unit) { f <- unit_txt_file(unit); if (!file.exists(f)) return(list())
  l <- readLines(f, warn = FALSE, encoding = "UTF-8"); b <- which(l == TXT_BEGIN); e <- which(l == TXT_END); out <- list()
  for (s in b) { en <- e[e > s][1]; if (is.na(en)) next; blk <- l[(s + 1):(en - 1)]; sec <- which(startsWith(blk, TXT_SEC))
    hdr <- blk[seq_len((if (length(sec)) sec[1] else length(blk) + 1) - 1)]; kv <- list()
    for (h in hdr) { m <- regexpr(": ", h, fixed = TRUE); if (m > 0) kv[[substr(h, 1, m - 1)]] <- substring(h, m + 2) }
    body <- function(i) { from <- sec[i] + 1; to <- if (i < length(sec)) sec[i + 1] - 1 else length(blk); if (from > to) "" else paste(txt_unescape(blk[from:to]), collapse = "\n") }
    parts <- list(); refs <- ""; fbj <- NULL; fbt <- ""
    for (i in seq_along(sec)) { h <- substring(blk[sec[i]], nchar(TXT_SEC) + 1)
      if (startsWith(h, "PART ")) { qid <- trimws(strsplit(substring(h, 6), "|", fixed = TRUE)[[1]][1]); parts[[qid]] <- body(i) }
      else if (h == "REFERENCES") refs <- body(i) else if (h == "FEEDBACK (readable)") fbt <- body(i)
      else if (h == "FEEDBACK JSON") { js <- body(i); if (nzchar(js) && js != "null") fbj <- tryCatch(jsonlite::fromJSON(js, simplifyVector = FALSE), error = function(e) NULL) } }
    out[[length(out) + 1]] <- list(unit = kv[["Unit"]] %||% unit$id, task = kv[["Task"]] %||% "", task_id = kv[["Task id"]] %||% "", version = suppressWarnings(as.integer(kv[["Version"]] %||% NA)),
      saved = kv[["Saved"]] %||% "", based_on = suppressWarnings(as.integer(kv[["Based on version"]] %||% NA)), words = suppressWarnings(as.integer(kv[["Words"]] %||% 0)),
      readiness = kv[["Readiness"]] %||% "-", criteria = kv[["Criteria met"]] %||% "-", model = kv[["Model"]] %||% "-", cost_txt = kv[["Cost"]] %||% "-", note = kv[["Note"]] %||% "",
      parts = parts, refs = refs, feedback = fbj, feedback_text = fbt) }
  out }
task_versions <- function(unit, tid) Filter(function(v) identical(v$task_id, tid), txt_versions(unit))
next_version <- function(unit, tid) { v <- task_versions(unit, tid); if (!length(v)) 1L else max(vapply(v, function(x) x$version %||% 0L, 0L), na.rm = TRUE) + 1L }

# build the record for one save
make_version <- function(unit, tk, texts, refs, feedback = NULL, based_on = NA, note = "") {
  parts <- lapply(setNames(tk$parts, vapply(tk$parts, `[[`, "", "id")), function(q) texts[[q$id]] %||% "")
  list(unit = unit$id, task = tk$task, task_id = tk$id, version = next_version(unit, tk$id), saved = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), based_on = based_on,
    words = sum(vapply(parts, words_of, 0)), readiness = if (is.null(feedback)) "-" else READY_TXT[[fix_ready(feedback$readiness)]],
    criteria = if (is.null(feedback)) "-" else sprintf("%d of %d", feedback$counts$met, feedback$counts$total), model = feedback$model %||% "-",
    cost_txt = if (is.null(feedback)) "-" else fmt_cost(as.numeric(feedback$cost %||% NA)), note = note, parts = parts, refs = refs,
    feedback = if (is.null(feedback)) NULL else feedback[setdiff(names(feedback), "texts")], feedback_text = if (is.null(feedback)) NULL else task_fb_text(feedback, tk)) }

same_texts <- function(a, b, ids) all(vapply(ids, function(i) identical(trimws(a[[i]] %||% ""), trimws(b[[i]] %||% "")), TRUE))
