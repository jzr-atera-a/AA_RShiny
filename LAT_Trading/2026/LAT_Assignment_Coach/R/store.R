# R/store.R - drafts, versions and feedback are kept on this computer (a folder of JSON files) so nothing is lost, and
# appended to BigQuery when it is set up (append-only, table cc_assignment_feedback). Keys are never written anywhere.

store_dir <- function() { d <- Sys.getenv("LAT_COACH_DIR", file.path(path.expand("~"), "LAT_Assignment_Coach")); dir.create(d, FALSE, TRUE); d }
store_file <- function(name) file.path(store_dir(), name)
read_json_or <- function(f, default) if (file.exists(f)) tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) default) else default
write_json_safe <- function(x, f) { tmp <- paste0(f, ".tmp"); jsonlite::write_json(x, tmp, auto_unbox = TRUE, pretty = TRUE, null = "null"); file.rename(tmp, f) }

drafts_load <- function() read_json_or(store_file("drafts.json"), list())
drafts_save <- function(d) write_json_safe(d, store_file("drafts.json"))
profile_load <- function() modifyList(list(name = "", lat_id = "", abe = "", date = format(Sys.Date(), "%d/%m/%Y")), read_json_or(store_file("profile.json"), list()))
profile_save <- function(p) write_json_safe(p, store_file("profile.json"))
history_load <- function() read_json_or(store_file("history.json"), list())
history_add <- function(rec) { h <- history_load(); h[[length(h) + 1]] <- rec; write_json_safe(h, store_file("history.json")); h }
history_for <- function(h, qid) Filter(function(r) identical(r$qid, qid), h)

new_id <- function(prefix = "FB") paste0(prefix, format(Sys.time(), "%Y%m%d%H%M%OS3", tz = "UTC"), sprintf("%03d", sample.int(999, 1)))

# ---- BigQuery (optional) --------------------------------------------------------------------------------------------
bq_cfg <- function() list(project = Sys.getenv("LAT_COACH_BQ_PROJECT", "atera-2"), dataset = Sys.getenv("LAT_COACH_BQ_DATASET", "business_strategy"), table = "cc_assignment_feedback",
  json = Sys.getenv("LAT_COACH_BQ_JSON", Sys.getenv("GOOGLE_APPLICATION_CREDENTIALS", "")))
bq_ready <- function() { c <- bq_cfg(); nzchar(c$json) && file.exists(c$json) && requireNamespace("bigrquery", quietly = TRUE) }
BQ_FIELDS <- c(row_id = "STRING", saved_at = "TIMESTAMP", unit = "STRING", question = "STRING", kind = "STRING", words = "INT64", readiness = "STRING",
  criteria_met = "INT64", criteria_total = "INT64", draft = "STRING", feedback_json = "STRING", model = "STRING")
bq_append <- function(row) { if (!bq_ready()) return("not set up (kept on this computer)"); c <- bq_cfg()
  tryCatch({ bigrquery::bq_auth(path = c$json); tb <- bigrquery::bq_table(c$project, c$dataset, c$table)
    if (!bigrquery::bq_table_exists(tb)) bigrquery::bq_table_create(tb, fields = bigrquery::as_bq_fields(lapply(names(BQ_FIELDS), function(n) bigrquery::bq_field(n, BQ_FIELDS[[n]]))))
    df <- as.data.frame(lapply(names(BQ_FIELDS), function(n) { v <- row[[n]]; if (is.null(v)) NA else v }), col.names = names(BQ_FIELDS), stringsAsFactors = FALSE)
    df$saved_at <- as.POSIXct(df$saved_at, tz = "UTC"); bigrquery::bq_table_upload(tb, df, write_disposition = "WRITE_APPEND", create_disposition = "CREATE_NEVER"); "saved to BigQuery" },
    error = function(e) paste("BigQuery not reached:", conditionMessage(e))) }

# ---- the answer sheet in Word, from the student's own text ------------------------------------------------------------
export_docx <- function(unit, drafts, profile, file) { d <- officer::read_docx()
  d <- officer::body_add_par(d, unit$title, style = "heading 1")
  labs <- c(name = "Student Name", lat_id = "LAT Student ID", abe = "ABE Registration No.", date = "Date")
  for (k in names(labs)) d <- officer::body_add_par(d, sprintf("%s: %s", labs[[k]], profile[[k]] %||% ""), style = "Normal")
  tasks <- unique(vapply(unit$questions, `[[`, "", "task"))
  for (t in tasks) { qs <- Filter(function(q) q$task == t, unit$questions); wc <- sum(vapply(qs, function(q) words_of(drafts[[q$id]] %||% ""), 0))
    d <- officer::body_add_par(d, sprintf("%s (%d marks, %d words)", t, sum(vapply(qs, `[[`, 0, "marks")), qs[[1]]$task_words), style = "heading 2"); d <- officer::body_add_par(d, sprintf("Word Count: %d", wc), style = "Normal")
    for (q in qs) { if (length(qs) > 1) d <- officer::body_add_par(d, q$label, style = "heading 3")
      for (p in strsplit(drafts[[q$id]] %||% "", "\n\\s*\n")[[1]]) if (nzchar(trimws(p))) d <- officer::body_add_par(d, trimws(p), style = "Normal") } }
  d <- officer::body_add_par(d, "References", style = "heading 2")
  for (p in strsplit(drafts[[paste0(unit$id, "_refs")]] %||% "", "\n")[[1]]) if (nzchar(trimws(p))) d <- officer::body_add_par(d, trimws(p), style = "Normal")
  print(d, target = file); invisible(file) }

export_pdf <- function(unit, drafts, profile, file) { so <- Sys.which(c("soffice", "libreoffice")); so <- so[nzchar(so)]
  if (!length(so)) return("PDF needs LibreOffice on this computer: download the Word file and save it as PDF from Word instead.")
  tmp <- tempfile(fileext = ".docx"); export_docx(unit, drafts, profile, tmp); out <- dirname(tmp)
  system2(so[[1]], c("--headless", "--convert-to", "pdf", "--outdir", shQuote(out), shQuote(tmp)), stdout = FALSE, stderr = FALSE)
  pdf <- sub("\\.docx$", ".pdf", tmp); if (!file.exists(pdf)) return("LibreOffice could not make the PDF."); file.copy(pdf, file, overwrite = TRUE); TRUE }
export_notes <- function(unit, ideas, sources, file) { d <- officer::read_docx(); d <- officer::body_add_par(d, paste(unit$title, "- my notes"), style = "heading 1")
  for (q in unit$questions) { cs <- ideas[[q$id]] %||% list(); if (!length(cs)) next; d <- officer::body_add_par(d, q$label, style = "heading 2")
    for (c in cs) d <- officer::body_add_par(d, sprintf("[%s%s] %s", c$type, if (length(c$criteria)) paste0(": ", paste(unlist(c$criteria), collapse = " ")) else "", c$text), style = "Normal") }
  if (length(sources)) { d <- officer::body_add_par(d, "Sources", style = "heading 2"); for (s in sources) d <- officer::body_add_par(d, sprintf("%s%s", harvard(s), if (nzchar(s$supports %||% "")) paste0(" - supports: ", s$supports) else ""), style = "Normal") }
  print(d, target = file); invisible(file) }
