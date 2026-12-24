# R/utils_api.R - CoreX Pilot Intelligence App APIManager
# Claude API only (the BigQuery half of the reference app is not needed here).
# Reused from the Maternal Health Intelligence reference app: streaming
# Server-Sent Events so long generations survive corporate proxies.

library(R6)
library(httr)
library(curl)
library(jsonlite)

APIManager <- R6::R6Class(
  "APIManager",

  public = list(
    claude_api_key        = NULL,
    claude_model          = "claude-sonnet-5-5",
    claude_max_tokens     = 4000,
    claude_timeout        = 180,
    claude_authenticated  = FALSE,

    initialize = function() {
      cat("API Manager initialised (CoreX Pilot Intelligence App)\n")
    },

    log_debug = function(msg, tag = "APIManager") {
      cat(sprintf("[%s] %s\n", tag, msg))
    },

    # \u2500\u2500 Claude \u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500\u2500
    set_claude_credentials = function(api_key, model = NULL,
                                      max_tokens = NULL, timeout = NULL) {
      self$claude_api_key <- api_key
      if (!is.null(model))      self$claude_model      <- model
      if (!is.null(max_tokens)) self$claude_max_tokens <- max_tokens
      if (!is.null(timeout))    self$claude_timeout    <- timeout
    },

    test_claude_connection = function() {
      if (is.null(self$claude_api_key)) stop("Claude API key not set")
      tryCatch({
        r <- POST(
          url = "https://api.anthropic.com/v1/messages",
          add_headers(
            "x-api-key"          = self$claude_api_key,
            "anthropic-version"  = "2023-06-01",
            "content-type"       = "application/json"
          ),
          body = toJSON(list(
            model      = self$claude_model,
            max_tokens = 100,
            messages   = list(list(role = "user", content = "Hello, test."))
          ), auto_unbox = TRUE),
          encode = "json",
          config = httr::config(timeout = 60)
        )
        if (status_code(r) == 200) {
          self$claude_authenticated <- TRUE
          return(TRUE)
        }
        ec  <- tryCatch(content(r, "parsed", encoding = "UTF-8"),
                        error = function(e) content(r, "text", encoding = "UTF-8"))
        msg <- if (is.list(ec) && !is.null(ec$error$message)) ec$error$message
                else if (is.character(ec)) ec else "(no detail)"
        stop(sprintf("HTTP %d - %s", status_code(r), msg))
      }, error = function(e) {
        self$claude_authenticated <- FALSE
        stop(paste("Connection failed:", e$message))
      })
    },

    diagnose_network = function() {
      lines   <- c()
      log_line <- function(m) { lines <<- c(lines, m) }
      log_line("Starting network diagnostics...")
      cv <- tryCatch(curl::curl_version(), error = function(e) NULL)
      if (!is.null(cv)) log_line(sprintf("curl %s | ssl %s", cv$version, cv$ssl_version %||% "?"))
      t0 <- Sys.time()
      res <- tryCatch({
        r <- httr::GET("https://api.anthropic.com", httr::timeout(15))
        list(ok = TRUE, status = status_code(r),
             elapsed = as.numeric(difftime(Sys.time(), t0, units = "secs")))
      }, error = function(e) list(ok = FALSE, error = e$message,
                                  elapsed = as.numeric(difftime(Sys.time(), t0, units = "secs"))))
      if (res$ok) log_line(sprintf("api.anthropic.com reachable: HTTP %d (%.2fs)", res$status, res$elapsed))
      else        log_line(sprintf("api.anthropic.com FAILED after %.2fs: %s", res$elapsed, res$error))
      log_line("Diagnostics complete.")
      lines
    },

    call_claude = function(prompt, max_tokens = NULL,
                           progress_callback = NULL, enable_web_search = FALSE) {
      if (!self$claude_authenticated)
        stop("Not authenticated to Claude API. Please save credentials first.")
      if (is.null(self$claude_api_key) || nchar(self$claude_api_key) == 0)
        stop("Claude API key is empty.")

      tokens    <- max_tokens %||% self$claude_max_tokens
      call_id   <- paste(sample(c(letters, LETTERS, 0:9), 8, replace = TRUE), collapse = "")
      start_t   <- Sys.time()

      if (!is.null(progress_callback)) progress_callback("Connecting to Claude API...")

      body_list <- list(
        model      = self$claude_model,
        max_tokens = tokens,
        stream     = TRUE,
        messages   = list(list(role = "user", content = prompt))
      )
      if (isTRUE(enable_web_search))
        body_list$tools <- list(list(type = "web_search_20250305", name = "web_search"))

      body_json <- toJSON(body_list, auto_unbox = TRUE)

      h <- curl::new_handle()
      curl::handle_setopt(h, post = TRUE, postfields = body_json, timeout = self$claude_timeout)
      curl::handle_setheaders(h,
        "x-api-key"         = self$claude_api_key,
        "anthropic-version" = "2023-06-01",
        "content-type"      = "application/json"
      )

      accumulated_text <- character(0)
      sse_buffer       <- ""
      raw_buffer       <- ""
      last_log_t       <- start_t
      chunk_count      <- 0L
      byte_count       <- 0L
      stream_err       <- NULL
      final_stop       <- NULL

      parse_sse <- function(block) {
        dls <- grep("^data: ", strsplit(block, "\n")[[1]], value = TRUE)
        for (dl in dls) {
          js <- sub("^data: ", "", dl)
          if (trimws(js) %in% c("[DONE]", "")) next
          p <- tryCatch(jsonlite::fromJSON(js, simplifyVector = FALSE), error = function(e) NULL)
          if (is.null(p) || is.null(p$type)) next
          if (p$type == "content_block_delta" &&
              identical(p$delta$type, "text_delta"))
            accumulated_text[[length(accumulated_text) + 1]] <<- p$delta$text %||% ""
          else if (p$type == "message_delta" && !is.null(p$delta$stop_reason))
            final_stop <<- p$delta$stop_reason
          else if (p$type == "error")
            stream_err <<- p$error$message %||% "Unknown streaming error"
        }
      }

      process_chunk <- function(raw_bytes) {
        chunk_count <<- chunk_count + 1L
        byte_count  <<- byte_count  + length(raw_bytes)
        piece       <- tryCatch(rawToChar(raw_bytes), error = function(e) "")
        sse_buffer  <<- paste0(sse_buffer, piece)
        raw_buffer  <<- paste0(raw_buffer, piece)
        now <- Sys.time()
        if (as.numeric(difftime(now, last_log_t, units = "secs")) >= 5) {
          if (!is.null(progress_callback))
            progress_callback(sprintf("Streaming... %d chars", sum(nchar(accumulated_text))))
          last_log_t <<- now
        }
        while (grepl("\n\n", sse_buffer, fixed = TRUE)) {
          sp  <- regexpr("\n\n", sse_buffer, fixed = TRUE)
          evt <- substr(sse_buffer, 1, sp - 1)
          sse_buffer <<- substr(sse_buffer, sp + 2, nchar(sse_buffer))
          parse_sse(evt)
        }
      }

      tryCatch({
        curl::curl_fetch_stream(url = "https://api.anthropic.com/v1/messages",
                                fun = process_chunk, handle = h)
        if (nchar(trimws(sse_buffer)) > 0) parse_sse(sse_buffer)

        meta   <- tryCatch(curl::handle_data(h), error = function(e) NULL)
        status <- if (!is.null(meta)) meta$status_code else NA_integer_

        if (!is.na(status) && status != 200) {
          ec  <- tryCatch(jsonlite::fromJSON(raw_buffer, simplifyVector = FALSE),
                          error = function(e) raw_buffer)
          msg <- if (is.list(ec) && !is.null(ec$error)) paste0("API Error (", status, "): ", ec$error$message)
                 else paste0("API Error: HTTP ", status)
          if (status == 401) msg <- "Authentication failed: Invalid API key."
          else if (status == 429) msg <- "Rate limit exceeded."
          else if (status == 500) msg <- "Claude API server error."
          stop(msg)
        }
        if (!is.null(stream_err)) stop(paste("Streaming error:", stream_err))

        txt <- paste(accumulated_text, collapse = "")
        if (nchar(txt) == 0) stop("Claude returned an empty response.")
        if (!is.null(progress_callback)) progress_callback("Complete!")
        list(text = txt, stop_reason = final_stop %||% "unknown",
             truncated = identical(final_stop, "max_tokens"))

      }, error = function(e) {
        elapsed <- as.numeric(difftime(Sys.time(), start_t, units = "secs"))
        msg <- e$message
        if (chunk_count > 0 && grepl("schannel|close_notify|peer", msg, ignore.case = TRUE))
          msg <- paste0("Connection dropped mid-stream after ", round(elapsed, 1), "s. ",
                        "Try a different network or disable VPN HTTPS inspection.")
        else if (grepl("Timeout", msg, ignore.case = TRUE))
          msg <- paste0("Timeout after ", self$claude_timeout, "s. Increase timeout or narrow the request.")
        stop(paste0(msg, " [call_id: ", call_id, "]"))
      })
    }
  )
)
