# R/utils_hub_extras.R - improvements taken from the Atera Operations Hub (R app 1.4.18, 20 Dec 2026)
#   * Claude answers are never cut short: 64,000 output tokens, and an answer stopped at max_tokens is continued up to 3
#     times and the parts joined, dropping a repeated overlap (used by call_claude_web in R/utils_api_manager.R).
#   * Offline answers: every BigQuery table read that works is kept on disk (<LAT U3 Desk>/.cache/bigquery); when a later
#     read fails (no network, token expired), the last saved copy is used instead of an empty table, and the screen says so.
#   * Tables saved as real tables: the save bar's PDF and Excel come from R/utils_table_rich.R (vector text, column widths
#     from the content, header repeated on every page, landscape for wide tables, column parts with the first column
#     repeated; Excel with header colour, banding, widths and a frozen header) instead of a shrunken picture.

CLAUDE_ANSWER_TOKENS <- 64000L
CLAUDE_AUTO_CONTINUE <- 3L

claude_continue_prompt <- function(partial) {
  tail <- if (nchar(partial) > 400) substr(partial, nchar(partial) - 399, nchar(partial)) else partial
  paste0("Your previous answer was cut off before it was finished. Continue it exactly from the point where it stopped - the very ",
         "next character - in the same format. Do not repeat anything already written, do not restart, and add no introduction or comment. ",
         "The answer so far ends with:\n<<<\n", tail, "\n>>>")
}

# Joins a continuation to the text before it, dropping a repeated overlap (Claude sometimes re-writes the last line).
claude_join_continuation <- function(before, more) {
  if (!nzchar(more)) return(before)
  max_k <- min(600L, nchar(before), nchar(more))
  if (max_k >= 12L) for (k in max_k:12L) {
    if (substr(before, nchar(before) - k + 1L, nchar(before)) == substr(more, 1L, k)) return(paste0(before, substr(more, k + 1L, nchar(more))))
  }
  nl <- regexpr("\n[^\n]*$", before)
  last_line <- if (nl > 0) substr(before, nl + 1L, nchar(before)) else before
  m2 <- sub("^\\s+", "", more)
  if (nchar(trimws(last_line)) >= 8L && startsWith(m2, trimws(last_line))) return(paste0(if (nl > 0) substr(before, 1L, nl) else "", m2))
  paste0(before, more)
}

# ---------------------------------------------------------------- offline answers
hub_cache_dir <- function() {
  home <- tryCatch(app_home(), error = function(e) file.path(path.expand("~"), "LAT U3 Desk"))
  d <- file.path(home, ".cache", "bigquery"); dir.create(d, recursive = TRUE, showWarnings = FALSE); d
}
hub_cache_file <- function(table) file.path(hub_cache_dir(), paste0(gsub("[^A-Za-z0-9_.-]", "_", table), ".rds"))
# kept after every successful read (newest copy only, one file per table)
hub_cache_put <- function(table, df) {
  if (is.null(df)) return(invisible(FALSE))
  tryCatch({ saveRDS(list(at = Sys.time(), rows = df), hub_cache_file(table)); invisible(TRUE) }, error = function(e) invisible(FALSE))
}
# the last saved copy, with attr "offline_at", or NULL
hub_cache_get <- function(table) {
  f <- hub_cache_file(table); if (!file.exists(f)) return(NULL)
  x <- tryCatch(readRDS(f), error = function(e) NULL); if (is.null(x$rows)) return(NULL)
  out <- x$rows; attr(out, "offline_at") <- x$at
  hub_offline_note(table, x$at)
  out
}
# which tables are being shown from the offline copy in this run (for the Tables Check and the Today page)
.hub_offline <- new.env(parent = emptyenv())
hub_offline_note <- function(table, at) {
  assign(table, at, envir = .hub_offline)
  cat(sprintf("[Offline] %s: BigQuery could not be read - showing the copy saved %s\n", table, format(at, "%Y-%m-%d %H:%M")))
}
hub_offline_clear <- function(table) if (exists(table, envir = .hub_offline, inherits = FALSE)) rm(list = table, envir = .hub_offline)
hub_offline_tables <- function() {
  n <- ls(.hub_offline); if (!length(n)) return(data.frame(table = character(0), copy_from = character(0)))
  data.frame(table = n, copy_from = vapply(n, function(k) format(get(k, envir = .hub_offline), "%Y-%m-%d %H:%M"), ""), row.names = NULL, stringsAsFactors = FALSE)
}
hub_cache_list <- function() {
  f <- list.files(hub_cache_dir(), pattern = "\\.rds$", full.names = TRUE)
  if (!length(f)) return(data.frame(table = character(0), saved = character(0), size = character(0)))
  i <- file.info(f)
  data.frame(table = sub("\\.rds$", "", basename(f)), saved = format(i$mtime, "%Y-%m-%d %H:%M"),
             size = sprintf("%.1f KB", i$size / 1024), row.names = NULL, stringsAsFactors = FALSE)
}

# ---------------------------------------------------------------- tables saved as real tables
# A data frame -> the table structure of R/utils_table_rich.R: a teal header row, banded body rows, numbers right-aligned.
rt_from_df <- function(df, caption = "") {
  df <- as.data.frame(df, stringsAsFactors = FALSE, check.names = FALSE)
  txt <- function(v) { v <- as.character(v); v[is.na(v)] <- ""; v }
  num <- vapply(df, function(v) { if (is.numeric(v)) return(TRUE); v <- trimws(as.character(v)); v <- v[!is.na(v) & nzchar(v)]
    length(v) > 0 && all(grepl("^[-+]?[£$€]?[0-9][0-9,]*(\\.[0-9]+)?%?$", v)) }, TRUE)
  head <- lapply(names(df), function(n) list(t = n, bg = "#008A82", fg = "#FFFFFF", b = TRUE, h = TRUE, al = "l"))
  body <- lapply(seq_len(nrow(df)), function(i) lapply(seq_along(df), function(j)
    list(t = txt(df[[j]][i]), bg = if (i %% 2 == 0) "#EEF7F6" else "#FFFFFF", fg = "#1F2937", b = j == 1, h = FALSE, al = if (num[j]) "r" else "l")))
  list(caption = caption, line = "#DCE7E6", rows = c(list(head), body), ncol = max(1L, ncol(df)), nhead = 1L)
}
