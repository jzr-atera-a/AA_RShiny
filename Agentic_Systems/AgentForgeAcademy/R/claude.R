# R/claude.R — Claude Messages API client. The key is found in ANTHROPIC_API_KEY, in the keys folder
# (a file named claude*.txt / anthropic*.txt holding the key, or a .json with "api_key"), or pasted for this session
# only. It is never written to disk or BigQuery.

CLAUDE_MODELS <- c("claude-sonnet-5-6" = "Claude Sonnet 5.6 (balanced, default)", "claude-opus-5-6" = "Claude Opus 5.6 (most capable)",
                   "claude-opus-5-5" = "Claude Opus 5.5", "claude-haiku-5-5" = "Claude Haiku 5.5 (fastest)", "claude-fable-5-2" = "Claude Fable 5.2")
.cl <- new.env()
local({ .cl$key <- NA; .cl$from <- ""; .cl$model <- Sys.getenv("AIA_CLAUDE_MODEL", "claude-sonnet-5-6"); .cl$ok <- FALSE; .cl$status <- "not connected"; .cl$usage <- list(input = 0, output = 0, calls = 0) })

claude_find_key <- function() {
  k <- Sys.getenv("ANTHROPIC_API_KEY", ""); if (nzchar(k)) return(list(key = k, from = "ANTHROPIC_API_KEY"))
  for (d in key_dirs()) if (dir.exists(d)) {
    for (f in list.files(d, pattern = "^(claude|anthropic).*\\.txt$", full.names = TRUE, ignore.case = TRUE)) {
      v <- trimws(readLines(f, warn = FALSE)); v <- v[grepl("^sk-ant-", v)]; if (length(v)) return(list(key = v[1], from = basename(f)))
    }
    for (f in list.files(d, pattern = "^(claude|anthropic).*\\.json$", full.names = TRUE, ignore.case = TRUE)) {
      j <- tryCatch(jsonlite::fromJSON(f), error = function(e) NULL); v <- j$api_key %||% j$key
      if (is.character(v) && nzchar(v)) return(list(key = v, from = basename(f)))
    }
  }
  NULL
}
claude_set_key <- function(key, from = "pasted for this session") { .cl$key <- trimws(key); .cl$from <- from; .cl$ok <- FALSE; .cl$status <- "key set, not tested" }
claude_autoload <- function() { k <- claude_find_key(); if (!is.null(k)) claude_set_key(k$key, k$from); invisible(!is.null(k)) }
claude_has_key <- function() !is.na(.cl$key) && nzchar(.cl$key)

claude_call <- function(prompt, system = NULL, max_tokens = 4000, model = NULL, temperature = 0.3) {
  if (!claude_has_key()) return(list(ok = FALSE, error = "No Claude API key. Add one in API & Design Studio > Claude Connection."))
  body <- list(model = model %||% .cl$model, max_tokens = max_tokens, temperature = temperature,
               messages = list(list(role = "user", content = prompt)))
  if (!is.null(system)) body$system <- system
  r <- tryCatch(httr::POST("https://api.anthropic.com/v1/messages",
                           httr::add_headers(`x-api-key` = .cl$key, `anthropic-version` = "2023-06-01", `content-type` = "application/json"),
                           body = jsonlite::toJSON(body, auto_unbox = TRUE), encode = "raw", httr::timeout(180)),
                error = function(e) e)
  if (inherits(r, "error")) return(list(ok = FALSE, error = paste("Network error:", conditionMessage(r))))
  j <- tryCatch(jsonlite::fromJSON(httr::content(r, as = "text", encoding = "UTF-8"), simplifyVector = FALSE), error = function(e) NULL)
  if (httr::status_code(r) >= 300 || is.null(j)) {
    msg <- j$error$message %||% paste("HTTP", httr::status_code(r))
    .cl$ok <- FALSE; .cl$status <- paste("error:", msg); return(list(ok = FALSE, error = msg, status = httr::status_code(r)))
  }
  txt <- paste(vapply(Filter(function(b) identical(b$type, "text"), j$content), function(b) b$text, ""), collapse = "\n")
  .cl$ok <- TRUE; .cl$status <- "connected"
  .cl$usage$input <- .cl$usage$input + (j$usage$input_tokens %||% 0); .cl$usage$output <- .cl$usage$output + (j$usage$output_tokens %||% 0); .cl$usage$calls <- .cl$usage$calls + 1
  list(ok = TRUE, text = txt, stop_reason = j$stop_reason, usage = j$usage, model = j$model)
}

claude_test <- function() { r <- claude_call("Reply with the single word: ready", max_tokens = 10); if (isTRUE(r$ok)) .cl$status <- paste("connected \u00B7", r$model) ; r }

# Pull the first JSON object out of a reply (models sometimes wrap JSON in prose or a code fence)
extract_json <- function(txt) {
  txt <- gsub("```(json)?", "", txt %||% "")
  s <- regexpr("\\{", txt); if (s < 0) return(NULL)
  depth <- 0; inq <- FALSE; esc_ <- FALSE; chars <- strsplit(substring(txt, s), "")[[1]]
  for (i in seq_along(chars)) { ch <- chars[i]
    if (inq) { if (esc_) esc_ <- FALSE else if (ch == "\\") esc_ <- TRUE else if (ch == "\"") inq <- FALSE; next }
    if (ch == "\"") inq <- TRUE else if (ch == "{") depth <- depth + 1 else if (ch == "}") { depth <- depth - 1; if (depth == 0) return(paste(chars[1:i], collapse = "")) } }
  NULL
}

claude_autoload()
