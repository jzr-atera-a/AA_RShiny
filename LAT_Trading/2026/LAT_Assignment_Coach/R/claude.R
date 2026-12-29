# R/claude.R - the connection to the Claude API, set up the same way as the Atera Operations Hub:
#   the key loads by itself at start-up from ap_claude_1_line.txt (first non-empty line) in the keys folder:
#     1. the folder in LAT_CRED_DIR, if set
#     2. the folder saved in Settings (~/LAT_Assignment_Coach/keys_folder.txt)
#     3. C:/111_SecA/_q_api on Windows
#   then ANTHROPIC_API_KEY (.Renviron) if no file was found. A key typed in Settings is used for this session only.
# The key is never written anywhere by the app and is only ever shown masked. Every call is retried when Claude is busy,
# a reply cut off by the token limit is asked for again with a higher limit, and tokens and cost are logged.

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0) b else a

CRED_DIR_DEFAULT <- "C:/111_SecA/_q_api"
KEY_FILE <- "ap_claude_1_line.txt"
cred_dir_file <- function() file.path(Sys.getenv("LAT_COACH_DIR", file.path(path.expand("~"), "LAT_Assignment_Coach")), "keys_folder.txt")
cred_dir_saved <- function() { f <- cred_dir_file(); if (file.exists(f)) trimws(readLines(f, n = 1, warn = FALSE) %||% "") else "" }
cred_dir_save <- function(d) { dir.create(dirname(cred_dir_file()), FALSE, TRUE); writeLines(trimws(d), cred_dir_file()) }
cred_dir <- function() { e <- Sys.getenv("LAT_CRED_DIR", ""); if (nzchar(e)) return(e); s <- cred_dir_saved(); if (nzchar(s)) return(s)
  if (.Platform$OS.type == "windows") CRED_DIR_DEFAULT else "" }
cred_mask <- function(k) if (is.null(k) || !nzchar(k)) "none" else if (nchar(k) <= 12) "****" else paste0(substr(k, 1, 7), "...", substr(k, nchar(k) - 3, nchar(k)))

# where the key comes from: list(key, source, where, notes)
claude_key_load <- function(dir = cred_dir()) { notes <- character(0)
  if (nzchar(dir)) { f <- file.path(dir, KEY_FILE)
    if (file.exists(f)) { l <- trimws(readLines(f, warn = FALSE)); l <- l[nzchar(l)]
      if (length(l)) return(list(key = l[1], source = "file", where = f, notes = notes)); notes <- c(notes, sprintf("%s is empty.", f))
    } else notes <- c(notes, sprintf("No %s in %s.", KEY_FILE, dir)) } else notes <- c(notes, "No keys folder set (LAT_CRED_DIR, Settings, or C:/111_SecA/_q_api on Windows).")
  k <- Sys.getenv("ANTHROPIC_API_KEY", ""); if (nzchar(k)) return(list(key = k, source = "env", where = "ANTHROPIC_API_KEY", notes = notes))
  list(key = "", source = "none", where = "", notes = notes) }

# list prices in USD per million tokens (platform.claude.com/docs/en/about-claude/pricing, checked 29 Dec 2026)
CLAUDE_PRICES <- list(`claude-sonnet-5-6` = c(input = 2, output = 10), `claude-opus-5-6` = c(input = 4, output = 20), `claude-haiku-5-5` = c(input = 0.10, output = 0.50))
claude_cost <- function(model, usage) { p <- CLAUDE_PRICES[[model %||% ""]]; if (is.null(p) || is.null(usage)) return(NA_real_)
  inp <- as.numeric(usage$input_tokens %||% 0); if (identical(model, "claude-haiku-5-5") && inp > 100000) p <- c(input = 0.50, output = 2.50)
  (inp * p[["input"]] + as.numeric(usage$output_tokens %||% 0) * p[["output"]]) / 1e6 }
fmt_cost <- function(x) if (is.na(x)) "cost n/a" else if (x < 0.01) sprintf("$%.4f", x) else sprintf("$%.3f", x)

# one HTTP request; returns list(status, body, retry_after)
claude_http <- function(key, body, timeout) {
  req <- httr2::request("https://api.anthropic.com/v1/messages") |>
    httr2::req_headers(`x-api-key` = key, `anthropic-version` = "2023-06-01", `content-type` = "application/json") |>
    httr2::req_body_json(body) |> httr2::req_timeout(timeout) |> httr2::req_error(is_error = function(r) FALSE)
  r <- tryCatch(httr2::req_perform(req), error = function(e) e)
  if (inherits(r, "error")) return(list(status = 0L, body = list(error = list(message = conditionMessage(r))), retry_after = NA))
  list(status = httr2::resp_status(r), body = tryCatch(httr2::resp_body_json(r), error = function(e) list()), retry_after = suppressWarnings(as.numeric(httr2::resp_header(r, "retry-after") %||% NA))) }

CLAUDE_RETRY_STATUS <- c(0L, 408L, 429L, 500L, 502L, 503L, 504L, 529L)
claude_call <- function(system, prompt, key, model = "claude-sonnet-5-6", max_tokens = 8000, timeout = 300, tries = 4, http = claude_http, wait = Sys.sleep, grow_to = 32000) {
  if (!nzchar(key %||% "")) stop("No Claude API key: put it in ap_claude_1_line.txt in your keys folder (Settings), or set ANTHROPIC_API_KEY.")
  attempt <- 0L; mt <- max_tokens; retries <- 0L; grown <- FALSE
  repeat { attempt <- attempt + 1L
    r <- http(key, list(model = model, max_tokens = mt, system = system, messages = list(list(role = "user", content = prompt))), timeout)
    if (r$status %in% CLAUDE_RETRY_STATUS && attempt < tries) { retries <- retries + 1L; wait(if (!is.na(r$retry_after) && r$retry_after <= 60) r$retry_after else c(3, 8, 20, 30)[min(attempt, 4)]); next }
    if (r$status == 0L) stop("Claude could not be reached: ", r$body$error$message %||% "no details", ". Check the internet connection and try again.")
    if (r$status >= 300) { m <- r$body$error$message %||% "no details"
      stop(switch(as.character(r$status), `401` = "Claude refused the key (401): check ap_claude_1_line.txt or ANTHROPIC_API_KEY.", `403` = paste("Claude refused the request (403):", m),
        `429` = "Claude's rate limit was hit several times (429). Wait a minute and press the button again.", `529` = "Claude is overloaded right now (529). Try again in a few minutes.",
        sprintf("Claude API error %d: %s", r$status, m))) }
    b <- r$body; txt <- paste(vapply(b$content %||% list(), function(x) if (identical(x$type, "text")) x$text %||% "" else "", ""), collapse = "")
    if (identical(b$stop_reason, "max_tokens") && !grown && mt >= 1000 && mt < grow_to) { grown <- TRUE; mt <- grow_to; next }
    usage <- b$usage %||% list(); out <- list(text = txt, usage = usage, model = b$model %||% model, stop_reason = b$stop_reason %||% "", retries = retries, max_tokens = mt, cost = claude_cost(model, usage))
    usage_log(model, usage, out$cost); return(out) } }

# the reply was cut short even at the higher limit: say so plainly instead of "no JSON"
claude_cut <- function(r) identical(r$stop_reason, "max_tokens")

# ---- usage log (tokens and cost per call, per day) --------------------------------------------------------------------
usage_file <- function() file.path(Sys.getenv("LAT_COACH_DIR", file.path(path.expand("~"), "LAT_Assignment_Coach")), "usage.json")
usage_log <- function(model, usage, cost) { f <- usage_file(); dir.create(dirname(f), FALSE, TRUE)
  u <- if (file.exists(f)) tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) list()) else list()
  u[[length(u) + 1]] <- list(at = format(Sys.time(), "%Y-%m-%d %H:%M:%S"), model = model, input = as.numeric(usage$input_tokens %||% 0), output = as.numeric(usage$output_tokens %||% 0), cost = if (is.na(cost)) NULL else cost)
  tryCatch(jsonlite::write_json(u, f, auto_unbox = TRUE, pretty = FALSE), error = function(e) NULL); invisible(u) }
usage_summary <- function(day = Sys.Date()) { f <- usage_file(); u <- if (file.exists(f)) tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) list()) else list()
  td <- Filter(function(x) startsWith(x$at %||% "", format(day)), u); s <- function(l, k) sum(vapply(l, function(x) as.numeric(x[[k]] %||% 0), 0))
  list(calls_today = length(td), input_today = s(td, "input"), output_today = s(td, "output"), cost_today = s(td, "cost"), calls_all = length(u), cost_all = s(u, "cost")) }

# start-up / Settings test: a five-token call
claude_test <- function(key, model, call = getOption("lat_coach.call", claude_call)) {
  r <- tryCatch(call("Reply with the single word OK.", "Connection test.", key, model, max_tokens = 5), error = function(e) e)
  if (inherits(r, "error")) list(ok = FALSE, msg = conditionMessage(r)) else list(ok = TRUE, msg = sprintf("Connected to %s", r$model %||% model)) }
