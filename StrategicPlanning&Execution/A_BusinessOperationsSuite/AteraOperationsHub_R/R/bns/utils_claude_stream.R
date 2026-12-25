# R/utils_claude_stream.R
# Streaming-state helpers for call_claude(), including the server-side
# web search tool. Kept outside the R6 class so they can be unit tested with
# synthetic events.

claude_web_search_tool <- function(max_uses = 4L) {
  list(type = "web_search_20250305", name = "web_search", max_uses = as.integer(max_uses))
}

claude_stream_new_state <- function() {
  st <- new.env(parent = emptyenv())
  st$texts <- list()          # text blocks since the last tool result (the final answer)
  st$earlier <- character(0)  # text written before the last tool result, one piece per result
  st$all_chars <- 0L
  st$search_urls <- character(0); st$search_titles <- character(0)
  st$cite_urls <- character(0); st$cite_titles <- character(0); st$cite_text <- character(0)
  st$n_search <- 0L
  st$search_errors <- character(0)
  st$usage <- NULL; st$stop_reason <- NULL; st$error <- NULL
  st
}

# Apply one parsed SSE event (a list) to the state. Returns invisible(NULL).
claude_stream_apply <- function(st, ev) {
  type <- ev$type %||% ""
  if (type == "content_block_start") {
    cb <- ev$content_block %||% list()
    bt <- cb$type %||% ""
    if (bt == "text") {
      st$texts[[length(st$texts) + 1L]] <- cb$text %||% ""
    } else if (bt == "server_tool_use") {
      if (identical(cb$name, "web_search")) st$n_search <- st$n_search + 1L
    } else if (bt == "web_search_tool_result") {
      # text written before/between searches is narration: keep only what follows the last result
      st$earlier <- c(st$earlier, paste(unlist(st$texts), collapse = "")); st$texts <- list()   # 1.4.41: kept aside (claude_keep_answer)
      res <- cb$content
      if (is.list(res) && !is.null(res$type) && identical(res$type, "web_search_tool_result_error")) {
        st$search_errors <- c(st$search_errors, res$error_code %||% "error")
      } else if (is.list(res)) {
        for (r in res) {
          if (is.list(r) && !is.null(r$url)) {
            st$search_urls <- c(st$search_urls, as.character(r$url))
            st$search_titles <- c(st$search_titles, as.character(r$title %||% ""))
          }
        }
      }
    }
  } else if (type == "content_block_delta") {
    dl <- ev$delta %||% list()
    if (identical(dl$type, "text_delta")) {
      if (length(st$texts) == 0L) st$texts[[1L]] <- ""
      i <- length(st$texts)
      st$texts[[i]] <- paste0(st$texts[[i]], dl$text %||% "")
      st$all_chars <- st$all_chars + nchar(dl$text %||% "")
    } else if (identical(dl$type, "citations_delta")) {
      ct <- dl$citation %||% list()
      if (!is.null(ct$url)) {
        st$cite_urls <- c(st$cite_urls, as.character(ct$url))
        st$cite_titles <- c(st$cite_titles, as.character(ct$title %||% ""))
        st$cite_text <- c(st$cite_text, as.character(ct$cited_text %||% ""))
      }
    }
  } else if (type == "message_delta") {
    if (!is.null(ev$usage)) st$usage <- ev$usage
    if (!is.null(ev$delta$stop_reason)) st$stop_reason <- ev$delta$stop_reason
  } else if (type == "error") {
    st$error <- ev$error$message %||% "Unknown streaming error from Editing Tool API"
  }
  invisible(NULL)
}

claude_stream_text <- function(st) claude_keep_answer(paste(unlist(st$texts), collapse = ""), st$earlier)
# 1.4.41: sometimes Claude writes the content first, searches once more, and then writes only the sources (or one closing
# line). The content was thrown away with the narration. When what follows the last search has no content of its own,
# the longest earlier piece is put back in front of it.
claude_keep_answer <- function(last, earlier) {
  body <- trimws(sub("(?s)\\|\\|\\|(SOURCES|FORMULAS|EXPLANATION)\\|\\|\\|.*$", "", last, perl = TRUE)); earlier <- as.character(earlier)
  if (!length(earlier) || nchar(body) >= 200L) return(last)
  long <- earlier[which.max(nchar(earlier))]
  if (nchar(long) < 400L || nchar(long) <= nchar(body)) return(last)
  paste0(long, "\n", last)
}

# Attach the search metadata to the returned text
claude_stream_attrs <- function(text, st) {
  attr(text, "claude_stop_reason") <- st$stop_reason %||% "unknown"
  attr(text, "claude_n_searches") <- st$n_search
  attr(text, "claude_search_errors") <- st$search_errors
  attr(text, "claude_search_urls") <- data.frame(url = st$search_urls, title = st$search_titles, stringsAsFactors = FALSE)
  attr(text, "claude_citations") <- data.frame(url = st$cite_urls, title = st$cite_titles, cited_text = st$cite_text, stringsAsFactors = FALSE)
  text
}


# ---- answers without a length limit ------------------------------------------------------------------------------
# Every generation asks for this many output tokens (streamed: only what Claude writes is used); a cut-off answer is
# continued automatically this many times and the parts are joined (call_claude in utils_api.R).
CLAUDE_ANSWER_TOKENS <- 64000L
CLAUDE_AUTO_CONTINUE <- 3L

# TRUE when the answer is still unfinished (stopped by the length limit or a dropped connection).
claude_incomplete <- function(x) {
  sr <- attr(x, "claude_stop_reason") %||% "unknown"
  !(sr %in% c("end_turn", "stop_sequence", "refusal", "tool_use"))
}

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

# The red line shown under a generation that is still cut off (NULL when complete).
claude_incomplete_note <- function(x) {
  if (!claude_incomplete(x)) return(NULL)
  sprintf("The answer is still unfinished (%d characters, stopped by: %s) after %d automatic continuation(s). Press 'Continue generation', or regenerate. Upload to BigQuery is blocked while the text is incomplete.",
          nchar(x), attr(x, "claude_stop_reason") %||% "unknown", as.integer(attr(x, "claude_continued") %||% 0L))
}
