# ============================================================================
# ATERA GITHUB WORKSPACE - Claude Code with your Claude ACCOUNT (no API key)
#
# Two ways, both billed to your Claude plan (Pro / Max / Team), never to an API key:
#  1. Claude Code on the web (default, nothing to install): opens claude.ai/code in your browser with
#     the prompt and the repository already filled in (?prompt=...&repositories=owner/repo).
#     The cloud session works on what is on GitHub, so push your changes first.
#  2. Claude Code on this computer (optional, only if it is installed): runs `claude -p` in the
#     repository. The app removes ANTHROPIC_API_KEY / ANTHROPIC_AUTH_TOKEN and cloud-provider switches
#     from its environment, because those would override the Claude-account sign-in. It never uses
#     --bare (bare mode skips the account sign-in). Git inside that session uses the new account's
#     isolated settings, like the rest of the app.
# ============================================================================

CLAUDE_STRIP_ENV <- c("ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "CLAUDE_CODE_USE_BEDROCK", "CLAUDE_CODE_USE_VERTEX",
                      "CLAUDE_CODE_USE_FOUNDRY", "ANTHROPIC_BASE_URL", "ANTHROPIC_PROFILE")
CLAUDE_WEB <- "https://claude.ai/code"
MAX_URL <- 7000

find_claude <- function() {
  w <- Sys.getenv("ATERA_CLAUDE") %||% unname(Sys.which("claude"))
  if (!nzchar(w) && IS_WINDOWS) {
    c1 <- c(file.path(user_home(), ".local", "bin", "claude.exe"),
            file.path(Sys.getenv("APPDATA"), "npm", "claude.cmd"),
            file.path(Sys.getenv("LOCALAPPDATA"), "Programs", "claude", "claude.exe"))
    w <- c1[file.exists(c1)][1] %||% ""
  }
  if (nzchar(w)) normalizePath(w, winslash = "/", mustWork = FALSE) else ""
}

# Full environment for Claude Code: everything EXCEPT API-key style credentials, plus the new account's git isolation
claude_env <- function() {
  e <- Sys.getenv()
  e <- e[!names(e) %in% c(CLAUDE_STRIP_ENV, "GIT_CONFIG_COUNT", grep("^GIT_CONFIG_(KEY|VALUE)_", names(e), value = TRUE))]
  iso <- isolated_env()[-1]                                # drop "current"
  e[names(iso)] <- iso
  e[["CLAUDE_CODE_ENTRYPOINT"]] <- e[["CLAUDE_CODE_ENTRYPOINT"]] %||% ""
  e <- e[nzchar(names(e))]
  setNames(as.character(e), names(e))
}
api_key_vars_present <- function() CLAUDE_STRIP_ENV[nzchar(Sys.getenv(CLAUDE_STRIP_ENV))]

claude_version <- function() {
  cl <- find_claude(); if (!nzchar(cl)) return("")
  r <- tryCatch(processx::run(cl, "--version", env = claude_env(), error_on_status = FALSE, timeout = 20, windows_hide_window = TRUE),
                error = function(e) list(stdout = ""))
  trimws(r$stdout %||% "")
}

# `claude auth status --text` (never prints the token itself). Lines with secrets-like values are dropped anyway.
claude_status <- function() {
  cl <- find_claude()
  if (!nzchar(cl)) return(list(installed = FALSE, signed_in = FALSE, method = "", text = "Claude Code is not installed on this computer (optional)."))
  r <- tryCatch(processx::run(cl, c("auth", "status", "--text"), env = claude_env(), error_on_status = FALSE, timeout = 30,
                              windows_hide_window = TRUE), error = function(e) list(status = 1, stdout = "", stderr = conditionMessage(e)))
  txt <- trimws(paste(r$stdout, r$stderr))
  lines <- strsplit(txt, "\n")[[1]]
  lines <- lines[!grepl("sk-ant-|token\\s*[:=]\\s*\\S{20,}", lines, ignore.case = TRUE)]
  txt <- paste(lines, collapse = "\n")
  method <- regmatches(txt, regexpr("(?i)(login method|auth(entication)? method)[^\\n]*", txt, perl = TRUE))
  api_in_use <- grepl("(?i)api key[^\\n]*(in use|ANTHROPIC_API_KEY)", txt, perl = TRUE) && !grepl("(?i)api key[^\\n]*not in use", txt, perl = TRUE)
  signed <- grepl("(?i)claude\\.ai|subscription|pro|max|team|enterprise|logged in|signed in", txt, perl = TRUE) &&
            !grepl("(?i)not (logged|signed) in|no credentials|login required", txt, perl = TRUE)
  list(installed = TRUE, signed_in = signed && !api_in_use, api_in_use = api_in_use,
       method = if (length(method)) method else "", text = txt)
}

# Opens a visible terminal window that runs `claude auth login` (browser sign-in with your Claude account)
claude_login_window <- function() {
  cl <- find_claude(); if (!nzchar(cl)) return(list(ok = FALSE, msg = "Claude Code is not installed."))
  if (IS_WINDOWS) {
    p <- tryCatch(processx::process$new("cmd.exe", c("/c", "start", "Claude Code sign-in", "cmd.exe", "/k", cl, "auth", "login"),
                                        env = claude_env(), cleanup = FALSE), error = function(e) NULL)
    return(list(ok = !is.null(p), msg = if (is.null(p)) "Could not open a terminal window." else
      "A window opened: sign in with your Claude account in the browser, then come back and press 'Check sign-in'."))
  }
  list(ok = FALSE, msg = paste("Run this in a terminal:", shQuote(cl), "auth login"))
}

github_slug <- function(remote) {
  m <- regmatches(remote, regexec("github(\\.com|-atera)[:/]([A-Za-z0-9-]+)/([A-Za-z0-9_.-]+?)(\\.git)?$", remote))[[1]]
  if (length(m) >= 4) paste0(m[3], "/", m[4]) else ""
}

# URL for Claude Code on the web. Returns list(url, truncated, full_prompt).
claude_web_url <- function(prompt, slug = "", environment = "") {
  enc <- function(x) utils::URLencode(x, reserved = TRUE)
  tail_q <- paste0(if (nzchar(slug)) paste0("&repositories=", enc(slug)) else "",
                   if (nzchar(environment)) paste0("&environment=", enc(environment)) else "")
  p <- prompt; truncated <- FALSE
  repeat {
    url <- paste0(CLAUDE_WEB, "?prompt=", enc(p), tail_q)
    if (nchar(url) <= MAX_URL || nchar(p) < 200) break
    p <- substr(p, 1, floor(nchar(p) * 0.8)); truncated <- TRUE
  }
  if (truncated) {
    p <- paste0(sub("\\s+\\S*$", "", p), "\n\n[The full request is on your clipboard: paste it here to replace this text.]")
    url <- paste0(CLAUDE_WEB, "?prompt=", enc(p), tail_q)
  }
  list(url = url, truncated = truncated, full_prompt = prompt)
}

# What the cloud session will NOT see (it clones from GitHub)
cloud_gaps <- function(info) {
  g <- character()
  if (!nzchar(info$remote)) g <- c(g, "This repository has no GitHub remote: Claude Code on the web can't open it.")
  if (info$changes > 0) g <- c(g, sprintf("%d changed file(s) are not committed: the web session won't see them.", info$changes))
  if (info$ahead > 0) g <- c(g, sprintf("%d commit(s) are not pushed: the web session won't see them.", info$ahead))
  if (!info$upstream && nzchar(info$remote)) g <- c(g, "This branch has never been pushed.")
  g
}

build_prompt <- function(task, file = "", selection = "", extra = "") {
  parts <- c(trimws(task))
  if (nzchar(file)) parts <- c(parts, paste0("File: ", file))
  if (nzchar(trimws(selection))) parts <- c(parts, paste0("Selected code:\n```\n", selection, "\n```"))
  if (nzchar(trimws(extra))) parts <- c(parts, extra)
  paste(parts, collapse = "\n\n")
}

PROMPT_TEMPLATES <- c(
  "Explain" = "Explain what this code does, step by step, and point out anything risky.",
  "Review" = "Review this code for bugs, security issues and readability. List concrete fixes.",
  "Write tests" = "Write tests for this code and run them.",
  "Fix a bug" = "There is a bug: <describe what goes wrong>. Find the cause and fix it.",
  "Improve design" = "Improve the visual design and layout of this page without changing what it does.",
  "Document" = "Add clear comments and update the README to explain how this works."
)

# ---------------------------------------------------------------- local run (stream-json)
claude_start <- function(repo, prompt, mode = c("plan", "acceptEdits")) {
  mode <- match.arg(mode)
  cl <- find_claude(); if (!nzchar(cl)) stop("Claude Code is not installed on this computer.")
  processx::process$new(cl, c("-p", prompt, "--output-format", "stream-json", "--verbose", "--permission-mode", mode),
                        wd = repo, env = claude_env(), stdout = "|", stderr = "|", windows_hide_window = TRUE, cleanup = TRUE)
}

# Turns stream-json lines into short readable lines
claude_parse_lines <- function(lines) {
  out <- character()
  for (l in lines) {
    if (!nzchar(trimws(l))) next
    j <- tryCatch(jsonlite::fromJSON(l, simplifyVector = FALSE), error = function(e) NULL)
    if (is.null(j)) { out <- c(out, l); next }
    ty <- j$type %||% ""
    if (ty == "system" && identical(j$subtype, "init")) {
      src <- j$apiKeySource %||% ""
      out <- c(out, sprintf("[start] model %s%s", j$model %||% "?",
                            if (nzchar(src) && src != "none") paste0("  WARNING: using an API key (", src, "), not your Claude plan") else "  (Claude account sign-in)"))
    } else if (ty == "assistant") {
      for (b in j$message$content %||% list()) {
        if (identical(b$type, "text")) out <- c(out, b$text)
        else if (identical(b$type, "tool_use")) out <- c(out, sprintf("[tool] %s %s", b$name %||% "",
                  substr(gsub("\\s+", " ", as.character(jsonlite::toJSON(b$input, auto_unbox = TRUE))), 1, 160)))
      }
    } else if (ty == "result") {
      out <- c(out, sprintf("[done] %s in %.0f s%s", if (isTRUE(j$is_error)) "finished with an error" else "finished",
                            (j$duration_ms %||% 0) / 1000, if (!is.null(j$num_turns)) paste0(", ", j$num_turns, " turn(s)") else ""))
    }
  }
  out
}
