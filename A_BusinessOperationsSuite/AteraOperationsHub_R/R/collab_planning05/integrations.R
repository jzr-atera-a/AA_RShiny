# R/integrations.R - Claude and Trello connections
# Keys come from environment variables. An admin can also paste a key for the running app;
# it is kept in server memory only (never written to the Sheet, BigQuery or the browser) and is
# lost when the app restarts. For a permanent key, set it in shinyapps.io > Settings > Variables.

.keys <- new.env(parent = emptyenv())
session_key_set <- function(name, value) assign(name, value, envir = .keys)
session_key_get <- function(name) if (exists(name, envir = .keys)) get(name, envir = .keys) else ""

claude_key <- function() { k <- session_key_get("anthropic"); if (nzchar(k)) k else cfg$anthropic_key }
trello_key <- function() { k <- session_key_get("trello_key"); if (nzchar(k)) k else cfg$trello_key }
trello_token <- function() { k <- session_key_get("trello_token"); if (nzchar(k)) k else cfg$trello_token }

key_hint <- function(k) if (nzchar(k)) paste0(substr(k, 1, 7), "...", substr(k, nchar(k) - 3, nchar(k))) else "not set"

# Short test call to the Anthropic Messages API
claude_ping <- function(model) {
  key <- claude_key()
  if (!nzchar(key)) stop("No Claude API key set")
  resp <- httr::POST("https://api.anthropic.com/v1/messages",
    httr::add_headers(`x-api-key` = key, `anthropic-version` = "2023-06-01", `content-type` = "application/json"),
    body = list(model = model, max_tokens = 16, messages = list(list(role = "user", content = "Reply with the word ready."))),
    encode = "json", httr::timeout(30))
  out <- httr::content(resp, as = "parsed")
  if (httr::status_code(resp) >= 300) stop(out$error$message %||% paste("HTTP", httr::status_code(resp)))
  paste(vapply(out$content, function(b) b$text %||% "", ""), collapse = " ")
}

trello_get <- function(path, query = list()) {
  if (!nzchar(trello_key()) || !nzchar(trello_token())) stop("Trello key and token are not set")
  resp <- httr::GET(paste0("https://api.trello.com/1/", path),
                    query = c(list(key = trello_key(), token = trello_token()), query), httr::timeout(20))
  if (httr::status_code(resp) >= 300) stop("Trello said: ", httr::content(resp, as = "text", encoding = "UTF-8"))
  httr::content(resp, as = "parsed")
}

trello_boards <- function() {
  b <- trello_get("members/me/boards", list(fields = "name,url,closed"))
  b <- Filter(function(x) !isTRUE(x$closed), b)
  if (!length(b)) return(data.frame(id = character(0), name = character(0), url = character(0)))
  data.frame(id = vapply(b, `[[`, "", "id"), name = vapply(b, `[[`, "", "name"),
             url = vapply(b, `[[`, "", "url"), stringsAsFactors = FALSE)
}
