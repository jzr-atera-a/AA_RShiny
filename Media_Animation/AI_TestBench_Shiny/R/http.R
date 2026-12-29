# R/http.R
# ------------------------------------------------------------------
# httr wrappers shared by every provider file, with retries.
# Every call returns list(status, body, raw, ok). Nothing here prints keys.
#
# Retry policy:
#  * GET (status polls, downloads, model lists): retried on network errors, 429 and 5xx.
#  * POST that starts paid work: retried only on network errors before a reply and on 429
#    (rate limit means nothing was started), so a job is never billed twice.
# ------------------------------------------------------------------

TRANSIENT_STATUS <- c(429, 500, 502, 503, 504)

with_retry <- function(do_request, retry_status = TRANSIENT_STATUS, tries = 4, base_wait = 2) {
  last <- NULL
  for (i in seq_len(tries)) {
    r <- tryCatch(do_request(), error = function(e) e)
    if (inherits(r, "error")) {
      last <- r
    } else if (!(r$status %in% retry_status)) {
      return(r)
    } else {
      last <- r
    }
    if (i < tries) Sys.sleep(base_wait * 2^(i - 1))
  }
  if (inherits(last, "error")) stop(conditionMessage(last), call. = FALSE)
  last
}

http_post_json <- function(url, body, headers = list(), timeout_s = 120, retry_status = 429, tries = 3) {
  payload <- jsonlite::toJSON(body, auto_unbox = TRUE, null = "null", digits = NA)
  with_retry(function() {
    resp <- httr::POST(url, body = payload, encode = "raw", httr::content_type_json(),
                       do.call(httr::add_headers, headers), httr::timeout(timeout_s))
    parse_http_response(resp)
  }, retry_status = retry_status, tries = tries)
}

http_get <- function(url, headers = list(), timeout_s = 60, tries = 4) {
  with_retry(function() {
    resp <- httr::GET(url, do.call(httr::add_headers, headers), httr::timeout(timeout_s))
    parse_http_response(resp)
  }, tries = tries)
}

parse_http_response <- function(resp) {
  status <- httr::status_code(resp)
  txt <- httr::content(resp, as = "text", encoding = "UTF-8")
  body <- tryCatch(jsonlite::fromJSON(txt, simplifyVector = FALSE), error = function(e) NULL)
  list(status = status, body = body, raw = txt, ok = status >= 200 && status < 300)
}

api_error <- function(provider, r) {
  b <- r$body
  msg <- NULL
  if (is.list(b)) {
    msg <- b$error$message %||% (if (is.character(b$error)) b$error) %||% b$detail %||% b$message
  }
  msg <- if (is.null(msg)) substr(r$raw %||% "", 1, 300) else {
    if (is.list(msg)) msg <- vapply(msg, function(m) if (is.list(m)) (m$msg %||% paste(unlist(m), collapse = " ")) else as.character(m), character(1))
    paste(unlist(msg), collapse = " ")
  }
  sprintf("%s returned HTTP %s: %s", provider, r$status, msg)
}

download_file <- function(url, path, headers = list(), timeout_s = 600) {
  r <- with_retry(function() {
    resp <- httr::GET(url, do.call(httr::add_headers, headers),
                      httr::write_disk(path, overwrite = TRUE), httr::timeout(timeout_s))
    list(status = httr::status_code(resp))
  })
  if (r$status >= 300) stop(sprintf("Download failed (HTTP %s)", r$status), call. = FALSE)
  path
}

# Turn a local file into a data URI (fallback when a CDN upload is not possible)
file_data_uri <- function(path) {
  paste0("data:", ext_mime(path), ";base64,", base64enc::base64encode(path))
}
