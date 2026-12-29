# ============================================================================
# ATERA GITHUB WORKSPACE - isolated Git/SSH engine
#
# How the isolation works (nothing global is ever written):
#   * The app keeps its own files in  %USERPROFILE%\.atera-github\
#       settings.json   name, email, GitHub username, key path, workspace
#       ssh_config      used with  ssh -F  -> your ~/.ssh/config is NOT read
#       known_hosts     GitHub's published host key, pinned
#       gitconfig       used as GIT_CONFIG_GLOBAL -> your ~/.gitconfig is NOT read or written
#   * Every git command runs with:
#       GIT_CONFIG_GLOBAL = <app gitconfig>      (identity of the NEW account only)
#       GIT_SSH_COMMAND   = ssh -F <app ssh_config> (NEW key only, IdentitiesOnly, no agent)
#       GIT_CONFIG_NOSYSTEM=1, GIT_CONFIG_COUNT=0 (no system or injected settings)
#       GIT_TERMINAL_PROMPT=0, GCM_INTERACTIVE=never (never opens the saved
#       Git Credential Manager login, which belongs to the OTHER account)
#   * Repos cloned/created here also get LOCAL settings (.git/config only), so
#     they keep using the new account if opened later in a terminal or VS Code.
#   * Only SSH remotes on github.com are allowed. HTTPS remotes are refused.
# ============================================================================

`%||%` <- function(x, y) if (is.null(x) || length(x) == 0 || identical(x, "")) y else x

IS_WINDOWS <- .Platform$OS.type == "windows"

# GitHub's published Ed25519 host key (docs.github.com "GitHub's SSH key fingerprints",
# SHA256:+DiY3wvvV6TuJJhbpZisF/zLDA0zPMSvHdkr4UvCOqU)
GITHUB_HOSTKEY <- "github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl"

user_home <- function() {
  h <- if (IS_WINDOWS) Sys.getenv("USERPROFILE") else Sys.getenv("HOME")
  normalizePath(h %||% path.expand("~"), winslash = "/", mustWork = FALSE)
}

state_dir <- function() {
  d <- Sys.getenv("ATERA_STATE_DIR") %||% file.path(user_home(), ".atera-github")
  dir.create(d, recursive = TRUE, showWarnings = FALSE)
  normalizePath(d, winslash = "/", mustWork = FALSE)
}
state_file <- function(...) file.path(state_dir(), ...)

# ---------------------------------------------------------------- settings
default_settings <- function() list(
  name = "", email = "", gh_user = "",
  key_path = file.path(user_home(), ".ssh", "id_ed25519_atera"),
  workspace = file.path(user_home(), "atera-build"),
  port443 = FALSE,
  keys_dir = if (IS_WINDOWS) "C:/111_SecA/_q_api" else file.path(user_home(), "SecA"),
  bq_key_path = "", bq_project = "atera-2", bq_location = "", bq_max_gb = 1,
  claude_environment = ""
)

load_settings <- function() {
  s <- default_settings()
  f <- state_file("settings.json")
  if (file.exists(f)) {
    saved <- tryCatch(jsonlite::fromJSON(f, simplifyVector = TRUE), error = function(e) list())
    for (k in intersect(names(saved), names(s))) s[[k]] <- saved[[k]]
  }
  s
}

save_settings <- function(s) {
  f <- state_file("settings.json")
  jsonlite::write_json(s, paste0(f, ".tmp"), auto_unbox = TRUE, pretty = TRUE)
  file.rename(paste0(f, ".tmp"), f)
  write_isolation_files(s)
  invisible(s)
}

settings_problems <- function(s) {
  p <- character()
  if (!nzchar(s$name)) p <- c(p, "Name is empty")
  if (!grepl("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", s$email, perl = TRUE)) p <- c(p, "Email is not valid")
  if (!grepl("^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})$", s$gh_user, perl = TRUE)) p <- c(p, "GitHub username is not valid")
  p
}

# ---------------------------------------------------------------- tools
find_git <- function() {
  g <- Sys.getenv("ATERA_GIT") %||% unname(Sys.which("git"))
  if (!nzchar(g) && IS_WINDOWS) {
    cands <- c(file.path(Sys.getenv("ProgramFiles"), "Git", "cmd", "git.exe"),
               file.path(Sys.getenv("LOCALAPPDATA"), "Programs", "Git", "cmd", "git.exe"),
               file.path(Sys.getenv("ProgramW6432"), "Git", "cmd", "git.exe"))
    g <- cands[file.exists(cands)][1] %||% ""
  }
  if (nzchar(g)) normalizePath(g, winslash = "/", mustWork = FALSE) else ""
}

# ssh / ssh-keygen: on Windows always Git for Windows' own copy, the same one git uses
find_ssh_tool <- function(tool = c("ssh", "ssh-keygen")) {
  tool <- match.arg(tool)
  if (IS_WINDOWS) {
    g <- find_git()
    if (!nzchar(g)) return("")
    d <- dirname(g)                                   # ...\Git\cmd, ...\Git\bin or ...\Git\mingw64\bin
    for (i in 1:3) {
      d <- dirname(d)
      exe <- file.path(d, "usr", "bin", paste0(tool, ".exe"))
      if (file.exists(exe)) return(normalizePath(exe, winslash = "/"))
    }
    w <- unname(Sys.which(tool)); return(if (nzchar(w)) normalizePath(w, winslash = "/") else "")
  }
  unname(Sys.which(tool))
}

q <- function(p) paste0('"', p, '"')     # quoting for ssh_config and sh

ssh_command_string <- function() {
  ssh <- find_ssh_tool("ssh")
  paste(if (IS_WINDOWS) q(ssh) else "ssh", "-F", q(state_file("ssh_config")))
}

# ---------------------------------------------------------------- isolation files
write_isolation_files <- function(s) {
  kh <- state_file("known_hosts")
  test_kh <- Sys.getenv("ATERA_TEST_KNOWN_HOSTS")
  writeLines(if (nzchar(test_kh)) readLines(test_kh) else GITHUB_HOSTKEY, kh)

  test_host <- Sys.getenv("ATERA_TEST_SSH_HOST")          # only used by tests/
  host_lines <- if (nzchar(test_host)) {
    c(paste("  HostName", test_host), paste("  Port", Sys.getenv("ATERA_TEST_SSH_PORT") %||% "22"))
  } else if (isTRUE(s$port443)) {
    c("  HostName ssh.github.com", "  Port 443")
  } else c("  HostName github.com", "  Port 22")

  writeLines(c(
    "# Written by Atera GitHub Workspace. Used ONLY via 'ssh -F'. Your ~/.ssh/config is not read.",
    "Host github.com github-atera",
    host_lines,
    "  User git",
    paste("  IdentityFile", q(s$key_path)),
    "  IdentitiesOnly yes",
    "  IdentityAgent none",
    paste("  UserKnownHostsFile", q(kh)),
    paste("  GlobalKnownHostsFile", q(kh)),
    "  HostKeyAlias github.com",
    "  StrictHostKeyChecking yes",
    "  BatchMode yes",
    "  ConnectTimeout 20"
  ), state_file("ssh_config"))

  writeLines(c(
    "# Written by Atera GitHub Workspace. Used ONLY as GIT_CONFIG_GLOBAL inside the app.",
    "# Your real ~/.gitconfig is never read or changed by the app.",
    "[user]", paste0("\tname = ", s$name), paste0("\temail = ", s$email),
    "[credential]", "\thelper = ",
    "[core]", paste0("\tsshCommand = ", gsub('"', '\\\\"', ssh_command_string())),
    "[init]", "\tdefaultBranch = main",
    if (IS_WINDOWS) c("[core]", "\tautocrlf = true", "\tfscache = true", "\tsymlinks = false"),
    "[pull]", "\tff = only"
  ), state_file("gitconfig"))
  invisible(TRUE)
}

isolated_env <- function() {
  c("current",
    GIT_CONFIG_GLOBAL = state_file("gitconfig"),
    GIT_SSH_COMMAND = ssh_command_string(),
    GIT_TERMINAL_PROMPT = "0",
    GCM_INTERACTIVE = "never",
    GIT_ASKPASS = "", SSH_ASKPASS = "",
    GIT_CONFIG_NOSYSTEM = "1",          # ignore system-wide config (credential manager, URL rewrites)
    GIT_CONFIG_COUNT = "0",             # ignore config injected through environment variables
    GIT_CONFIG_PARAMETERS = "",
    LC_ALL = "C")
}

# ---------------------------------------------------------------- command runner
.cmd_log <- new.env()
.cmd_log$entries <- list()

log_cmd <- function(cmd, args, wd, res) {
  e <- list(time = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
            cmd = paste(basename(cmd), paste(args, collapse = " ")),
            wd = wd %||% "", status = res$status,
            out = trimws(paste(res$stdout, res$stderr, sep = "\n")))
  .cmd_log$entries <- c(list(e), head(.cmd_log$entries, 199))
  tryCatch(cat(sprintf("%s  [%s] %s  (in %s)\n", e$time, e$status, e$cmd, e$wd),
               file = state_file("app.log"), append = TRUE), error = function(e) NULL)
}

run_tool <- function(cmd, args, wd = NULL, timeout = 300) {
  if (!nzchar(cmd)) return(list(status = 127L, stdout = "", stderr = "Program not found", ok = FALSE))
  res <- tryCatch(
    processx::run(cmd, args, wd = wd, env = isolated_env(), error_on_status = FALSE,
                  timeout = timeout, windows_hide_window = TRUE),
    error = function(e) list(status = 1L, stdout = "", stderr = conditionMessage(e)))
  res$status <- res$status %||% 1L
  if (isTRUE(res$timeout)) res$stderr <- paste(res$stderr, "\n(Stopped after", timeout, "seconds)")
  log_cmd(cmd, args, wd, res)
  res$ok <- identical(as.integer(res$status), 0L)
  res$text <- trimws(paste(res$stdout, res$stderr, sep = "\n"))
  res
}

git <- function(args, wd = NULL, timeout = 300) run_tool(find_git(), args, wd, timeout)

# ---------------------------------------------------------------- key + identity
key_status <- function(s) {
  pub <- paste0(s$key_path, ".pub")
  list(private = file.exists(s$key_path), public = file.exists(pub),
       pub_text = if (file.exists(pub)) trimws(paste(readLines(pub, warn = FALSE), collapse = "")) else "")
}

create_key <- function(s) {
  if (file.exists(s$key_path) || file.exists(paste0(s$key_path, ".pub")))
    stop("A key already exists at ", s$key_path, ". It was NOT replaced. Use it, or choose another file name.")
  if (normalizePath(s$key_path, winslash = "/", mustWork = FALSE) %in%
      normalizePath(file.path(user_home(), ".ssh", c("id_ed25519", "id_rsa", "id_ecdsa")), winslash = "/", mustWork = FALSE))
    stop("That is the name of a standard key that your OTHER account may use. Pick a different name, e.g. id_ed25519_atera.")
  dir.create(dirname(s$key_path), recursive = TRUE, showWarnings = FALSE)
  r <- run_tool(find_ssh_tool("ssh-keygen"),
                c("-t", "ed25519", "-C", paste0(s$email, " (atera)"), "-f", s$key_path, "-N", ""), timeout = 60)
  if (!r$ok) stop("ssh-keygen failed: ", r$text)
  invisible(r)
}

# Asks GitHub which account the NEW key belongs to. Reply: "Hi <user>! You've successfully authenticated..."
test_identity <- function(s) {
  write_isolation_files(s)
  if (!file.exists(s$key_path)) return(list(ok = FALSE, user = NA, msg = "No key yet. Create or select one first."))
  r <- run_tool(find_ssh_tool("ssh"), c("-F", state_file("ssh_config"), "-T", "github.com"), timeout = 40)
  m <- regmatches(r$text, regexec("Hi ([A-Za-z0-9-]+)!", r$text))[[1]]
  if (length(m) == 2) {
    same <- tolower(m[2]) == tolower(s$gh_user)
    return(list(ok = same, user = m[2],
                msg = if (same) paste0("Connected as ", m[2], ". This key belongs to the new account.")
                      else paste0("DANGER: this key logs in as '", m[2], "', not '", s$gh_user,
                                  "'. Pushing is blocked. Check which GitHub account you added the key to.")))
  }
  hint <- if (grepl("Permission denied", r$text)) "GitHub does not recognise this key yet. Paste the public key into the NEW account (Settings > SSH keys) and try again."
          else if (grepl("Host key verification failed", r$text)) "GitHub's server key did not match the pinned key. Do not continue; check your network."
          else if (grepl("timed out|Connection refused|Could not resolve", r$text)) "Could not reach GitHub on port 22. Tick 'Use port 443' and save, then test again."
          else "Unexpected answer from GitHub."
  list(ok = FALSE, user = NA, msg = paste(hint, "\n\n", r$text))
}

# ---------------------------------------------------------------- URLs
# Accepts owner/repo, https://github.com/owner/repo(.git), git@github.com:owner/repo(.git), git@github-atera:...
normalize_remote <- function(x) {
  x <- trimws(x)
  pat <- "^(?:https?://(?:[^@/]+@)?github\\.com/|git@github(?:\\.com|-atera):|ssh://git@github\\.com/)?([A-Za-z0-9-]+)/([A-Za-z0-9_.-]+?)(?:\\.git)?/?$"
  m <- regmatches(x, regexec(pat, x, perl = TRUE))[[1]]
  if (length(m) != 3) return(NA_character_)
  sprintf("git@github.com:%s/%s.git", m[2], m[3])
}

is_safe_remote <- function(url) {
  if (length(url) != 1 || is.na(url) || !nzchar(url)) return(FALSE)
  if (grepl("^git@github(\\.com|-atera):[A-Za-z0-9-]+/[A-Za-z0-9_.-]+$", url)) return(TRUE)
  nzchar(Sys.getenv("ATERA_TEST_SSH_HOST")) && grepl("^git@github\\.com:/", url)   # tests only
}

repo_name_from_remote <- function(url) sub("\\.git$", "", basename(sub("^.*:", "", url)))

# ---------------------------------------------------------------- workspace + repos
inside_workspace <- function(path, ws) {
  p <- normalizePath(path, winslash = "/", mustWork = FALSE)
  w <- normalizePath(ws, winslash = "/", mustWork = FALSE)
  if (IS_WINDOWS) { p <- tolower(p); w <- tolower(w) }
  startsWith(paste0(p, "/"), paste0(sub("/$", "", w), "/"))
}

list_repos <- function(ws) {
  if (!dir.exists(ws)) return(character())
  d <- list.dirs(ws, recursive = FALSE, full.names = TRUE)
  d[dir.exists(file.path(d, ".git"))]
}

apply_repo_settings <- function(repo, s) {
  for (kv in list(c("user.name", s$name), c("user.email", s$email),
                  c("core.sshCommand", ssh_command_string()), c("credential.helper", ""),
                  c("pull.ff", "only")))
    git(c("config", "--local", kv[1], kv[2]), wd = repo)
  invisible(TRUE)
}

repo_info <- function(repo, s) {
  st <- git(c("status", "--porcelain=v1", "-b"), wd = repo, timeout = 30)
  lines <- strsplit(st$stdout, "\n")[[1]]
  head_line <- sub("^## ", "", lines[1] %||% "")
  files <- lines[-1][nzchar(lines[-1])]
  branch <- sub("\\.\\.\\..*$| .*$", "", head_line)
  num <- function(word) if (grepl(paste0(word, " \\d+"), head_line)) as.integer(sub(paste0(".*", word, " (\\d+).*"), "\\1", head_line)) else 0L
  ahead <- num("ahead"); behind <- num("behind")
  remote <- trimws(git(c("remote", "get-url", "origin"), wd = repo, timeout = 15)$stdout)
  email <- trimws(git(c("config", "--local", "user.email"), wd = repo, timeout = 15)$stdout)
  sshc <- trimws(git(c("config", "--local", "core.sshCommand"), wd = repo, timeout = 15)$stdout)
  list(path = repo, name = basename(repo), branch = branch, ahead = ahead, behind = behind,
       changes = length(files), files = files, remote = remote,
       remote_ok = nzchar(remote) && is_safe_remote(remote),
       identity_ok = identical(email, s$email) && grepl(state_file("ssh_config"), sshc, fixed = TRUE),
       upstream = grepl("\\.\\.\\.", head_line))
}

# Things that must never reach GitHub: private keys, service-account keys, tokens
SECRET_PATTERNS <- c("-----BEGIN ([A-Z]+ )?PRIVATE KEY-----", "\"private_key\"[[:space:]]*:", "sk-ant-(api|oat|admin)[0-9]{2}-",
                     "ghp_[A-Za-z0-9]{30,}", "github_pat_[A-Za-z0-9_]{40,}", "AKIA[0-9A-Z]{16}", "xox[baprs]-[A-Za-z0-9-]{10,}")

# Files in the commits about to be pushed that contain a secret
secret_files <- function(repo, upstream) {
  files <- character()
  if (upstream) {
    files <- strsplit(trimws(git(c("diff", "--name-only", "@{u}..HEAD"), wd = repo, timeout = 30)$stdout), "\n")[[1]]
    files <- files[nzchar(files)]
    if (!length(files)) return(character())
  }
  args <- c("grep", "-I", "-l", "-E", as.vector(rbind("-e", SECRET_PATTERNS)), "HEAD")
  if (length(files) && length(files) <= 300) args <- c(args, "--", files)
  r <- git(args, wd = repo, timeout = 60)
  out <- sub("^HEAD:", "", strsplit(trimws(r$stdout), "\n")[[1]])
  out[nzchar(out)]
}

# Every reason a push must NOT happen. Empty = safe.
push_blockers <- function(info, s, verified_user) {
  b <- character()
  if (is.null(verified_user) || tolower(verified_user) != tolower(s$gh_user))
    b <- c(b, "The connection to the new account has not been confirmed. Go to 'Account' and press 'Test connection'.")
  if (!nzchar(info$remote)) b <- c(b, "This repository has no 'origin' remote on GitHub.")
  else if (!info$remote_ok) b <- c(b, paste0("The remote is not a GitHub SSH address (", info$remote, "). Use 'Fix remote' first."))
  if (!info$identity_ok) b <- c(b, "This repository is not set to the new account yet. Press 'Apply new-account settings'.")
  rng <- if (info$upstream) "@{u}..HEAD" else "HEAD"
  emails <- unique(strsplit(trimws(git(c("log", rng, "-n", "200", "--format=%ae"), wd = info$path, timeout = 30)$stdout), "\n")[[1]])
  emails <- emails[nzchar(emails)]
  other <- setdiff(emails, s$email)
  if (nzchar(info$remote) && git(c("rev-parse", "--verify", "-q", "HEAD"), wd = info$path, timeout = 15)$ok) {
    sec <- secret_files(info$path, info$upstream)
    if (length(sec)) b <- c(b, paste0("These files contain what looks like a private key or token and must not go to GitHub: ",
                                      paste(head(sec, 10), collapse = ", "), ". Remove them from the commits (and keep keys in your keys folder)."))
  }
  if (length(other) && info$upstream)
    b <- c(b, paste0("Commits waiting to be pushed were made with another email (", paste(other, collapse = ", "),
                     "). They would show the other identity on GitHub."))
  b
}

# ---------------------------------------------------------------- GitHub API (token kept in memory only)
gh_api <- function(token, method, path, body = NULL) {
  h <- httr::add_headers(Authorization = paste("Bearer", token), Accept = "application/vnd.github+json",
                         `X-GitHub-Api-Version` = "2022-11-28")
  url <- paste0("https://api.github.com", path)
  r <- if (method == "GET") httr::GET(url, h, httr::timeout(30))
       else httr::POST(url, h, httr::timeout(30), body = body, encode = "json")
  list(status = httr::status_code(r), data = tryCatch(httr::content(r, as = "parsed", simplifyVector = TRUE), error = function(e) NULL))
}

# ---------------------------------------------------------------- the OTHER account (read-only watch)
watched_files <- function() {
  h <- user_home()
  f <- c(file.path(h, ".gitconfig"), file.path(h, ".config", "git", "config"),
         file.path(h, ".ssh", "config"), file.path(h, ".ssh", "known_hosts"),
         list.files(file.path(h, ".ssh"), pattern = "^id_", full.names = TRUE))
  f <- f[!grepl("_atera", basename(f))]          # the new account's own key is not "the other account"
  unique(normalizePath(f, winslash = "/", mustWork = FALSE))
}

fingerprint_files <- function(files = watched_files()) {
  data.frame(file = files, exists = file.exists(files),
             md5 = ifelse(file.exists(files), unname(tools::md5sum(files)), ""), stringsAsFactors = FALSE)
}

other_account_identity <- function() {
  g <- find_git(); if (!nzchar(g)) return("")
  r <- tryCatch(processx::run(g, c("config", "--global", "--get", "user.email"), error_on_status = FALSE,
                              timeout = 10, windows_hide_window = TRUE)$stdout, error = function(e) "")
  trimws(r)
}

backup_global_files <- function() {
  dest <- state_file("backups", format(Sys.time(), "%Y%m%d-%H%M%S"))
  dir.create(dest, recursive = TRUE, showWarnings = FALSE)
  h <- user_home()
  src <- c(file.path(h, ".gitconfig"), file.path(h, ".ssh", "config"), file.path(h, ".ssh", "known_hosts"))
  src <- src[file.exists(src)]
  for (f in src) file.copy(f, file.path(dest, paste0(basename(dirname(f)), "__", basename(f))))
  list(dir = dest, n = length(src))
}
