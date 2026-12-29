# R/claude.R - one Claude client for every tab
# Uses the Anthropic Messages API. With web_search = TRUE it adds Anthropic's server-side web
# search tool, so answers come from live pages with their links. The tool name is a setting
# (Admin > Claude API) because Anthropic versions it; check docs.claude.com when it stops working.
# Never pass confidential text: callers use claude_safe() on anything taken from the store.

claude_safe <- function(df) {
  if (is.null(df) || !nrow(df) || !"sensitivity" %in% names(df)) return(df)
  df[sens_of(df$sensitivity) != "confidential", , drop = FALSE]
}

claude_call <- function(prompt, system = NULL, max_tokens = 4000, web_search = FALSE,
                        model = NULL, max_searches = 6) {
  s <- get_settings()
  model <- model %||% s$claude_model
  key <- claude_key()
  if (!nzchar(key)) stop("No Claude API key is set. An admin can add one in Admin > Claude API.")
  body <- list(model = model, max_tokens = max_tokens, messages = list(list(role = "user", content = prompt)))
  if (!is.null(system)) body$system <- system
  if (isTRUE(web_search) && is_true(s$claude_web_search))
    body$tools <- list(list(type = s$claude_web_tool, name = "web_search", max_uses = max_searches))
  t0 <- Sys.time()
  resp <- httr::POST("https://api.anthropic.com/v1/messages",
    httr::add_headers(`x-api-key` = key, `anthropic-version` = "2023-06-01", `content-type` = "application/json"),
    body = body, encode = "json", httr::timeout(180))
  out <- httr::content(resp, as = "parsed")
  if (httr::status_code(resp) >= 300) stop("Claude: ", out$error$message %||% paste("HTTP", httr::status_code(resp)))
  texts <- character(0); links <- character(0)
  for (b in out$content) {
    if (identical(b$type, "text")) {
      texts <- c(texts, b$text %||% "")
      for (cit in b$citations %||% list()) if (!is.null(cit$url)) links <- c(links, cit$url)
    }
  }
  log_debug(sprintf("[Claude] %s, %.0fs, in %s / out %s tokens%s", model, as.numeric(difftime(Sys.time(), t0, units = "secs")),
                    out$usage$input_tokens %||% "?", out$usage$output_tokens %||% "?",
                    if (isTRUE(web_search)) ", web search on" else ""))
  list(text = paste(texts, collapse = ""), links = unique(links))
}
