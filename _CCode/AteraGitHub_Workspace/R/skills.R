# ============================================================================
# ATERA GITHUB WORKSPACE - Skills & plugins recommender (v1.1)
#
# Free sources only. No GitHub API is called (so no GitHub rate limit, no token):
#   Code         codeload.github.com zip of an exact commit + `git ls-remote` (anonymous)
#   Reputation   api.deps.dev (Google Open Source Insights): stars, forks, issues, licence, OpenSSF Scorecard
#                api.scorecard.dev (OpenSSF): security checks, when deps.dev has none
#                repos.ecosyste.ms: created / last push, archived, fork, committers, owner type
#   Usage        skills.sh public API: install counts and partner security audits (when it answers without a login)
#   Feedback     your own team's ratings, saved in the claude-config repository
# Everything is cached in %USERPROFILE%\.atera-github\cache (default 7 days); snapshots are kept per commit.
#
# Install counts and third-party audits can be manipulated (skills.sh had thousands of fake
# skills on its Hot/Trending lists in December 2026, many with passing audits), so they carry little
# weight here, and the app adds its own checks: look-alike names, young repositories, installs that
# don't match the repository's age or stars, and changes since your approval.
# ============================================================================

UA <- "AteraGitHubWorkspace/1.1 (+local desktop app)"
OFFICIAL_MARKETPLACES <- c("anthropics/claude-plugins-official", "anthropics/skills")
SAFE_DOMAINS <- c("github.com", "raw.githubusercontent.com", "codeload.github.com", "anthropic.com", "claude.com",
                  "claude.ai", "npmjs.com", "registry.npmjs.org", "pypi.org", "files.pythonhosted.org",
                  "cran.r-project.org", "docs.github.com", "nodejs.org", "python.org", "localhost", "127.0.0.1",
                  "example.com", "schemas.microsoft.com", "www.w3.org", "json-schema.org", "json.schemastore.org")
CATEGORY_WORDS <- list(
  design = c("design", "ui", "ux", "css", "frontend", "figma", "typography", "layout", "theme", "visual", "brand"),
  testing = c("test", "testing", "playwright", "pytest", "e2e", "qa", "coverage", "jest"),
  data = c("data", "analytics", "sql", "bigquery", "chart", "dashboard", "pandas", "database", "ga4", "statistics"),
  documents = c("docx", "pdf", "pptx", "xlsx", "document", "markdown", "report", "spreadsheet", "slides"),
  deployment = c("deploy", "deployment", "ci", "docker", "hosting", "vercel", "release", "pipeline", "kubernetes"),
  security = c("security", "audit", "vulnerability", "secrets", "owasp", "scan", "sast"),
  mobile = c("flutter", "android", "ios", "dart", "mobile", "kotlin", "swift"),
  web = c("wordpress", "php", "website", "html", "seo", "web", "react", "nextjs"),
  ai = c("claude", "llm", "agent", "mcp", "prompt", "api", "sdk"),
  r = c("r", "shiny", "rstats", "tidyverse", "ggplot")
)

# ---------------------------------------------------------------- small helpers
`%|na|%` <- function(x, y) if (is.null(x) || length(x) == 0 || all(is.na(x))) y else x
skills_dir <- function(...) { d <- state_file("skills", ...); dir.create(dirname(d), recursive = TRUE, showWarnings = FALSE); d }
cache_ttl_days <- function() as.numeric(Sys.getenv("ATERA_CACHE_DAYS", "7"))
now_iso <- function() format(Sys.time(), "%Y-%m-%dT%H:%M:%S")
days_since <- function(ts) {
  if (is.null(ts) || is.na(ts) || !nzchar(ts)) return(NA_real_)
  d <- suppressWarnings(as.POSIXct(substr(ts, 1, 19), format = "%Y-%m-%dT%H:%M:%S", tz = "UTC"))
  if (is.na(d)) d <- suppressWarnings(as.POSIXct(substr(ts, 1, 10), format = "%Y-%m-%d", tz = "UTC"))
  if (is.na(d)) NA_real_ else as.numeric(difftime(Sys.time(), d, units = "days"))
}
split_repo <- function(x) { p <- strsplit(x, "/", fixed = TRUE)[[1]]; list(owner = p[1], repo = p[2]) }
github_repo_from_url <- function(u) {
  if (is.null(u) || !nzchar(u)) return(NA_character_)
  m <- regmatches(u, regexec("github\\.com[/:]([A-Za-z0-9-]+)/([A-Za-z0-9_.-]+?)(?:\\.git)?/?$", u, perl = TRUE))[[1]]
  if (length(m) == 3) paste0(m[2], "/", m[3]) else NA_character_
}
valid_repo <- function(x) length(x) == 1 && !is.na(x) && grepl("^[A-Za-z0-9-]+/[A-Za-z0-9_.-]+$", x)

# ---------------------------------------------------------------- HTTP with cache (and test fixtures)
.net <- new.env(); .net$unavailable <- character()

http_json <- function(url, ttl_days = cache_ttl_days(), headers = NULL, use_cache = TRUE) {
  fx <- Sys.getenv("ATERA_FIXTURES")
  if (nzchar(fx)) {                                     # tests: URL -> file map, no network
    idx <- jsonlite::fromJSON(file.path(fx, "index.json"), simplifyVector = FALSE)
    f <- idx[[url]]
    if (is.null(f)) return(list(ok = FALSE, status = 404L, data = NULL, from = "fixture"))
    if (is.numeric(f)) return(list(ok = FALSE, status = as.integer(f), data = NULL, from = "fixture"))
    return(list(ok = TRUE, status = 200L, data = jsonlite::fromJSON(file.path(fx, f), simplifyVector = FALSE),
                from = "fixture", fetched = now_iso()))
  }
  key <- digest_string(url)
  cf <- skills_dir("cache", paste0(key, ".json"))
  if (use_cache && file.exists(cf)) {
    c0 <- tryCatch(jsonlite::fromJSON(cf, simplifyVector = FALSE), error = function(e) NULL)
    if (!is.null(c0) && !is.na(days_since(c0$fetched)) && days_since(c0$fetched) < ttl_days)
      return(list(ok = isTRUE(c0$ok), status = c0$status, data = c0$data, from = "cache", fetched = c0$fetched))
  }
  host <- sub("^https?://([^/]+).*$", "\\1", url)
  if (host %in% .net$unavailable) return(list(ok = FALSE, status = 0L, data = NULL, from = "skipped"))
  r <- tryCatch(httr::GET(url, httr::user_agent(UA), httr::timeout(25), do.call(httr::add_headers, as.list(headers %||% list()))),
                error = function(e) NULL)
  if (is.null(r)) {
    .net$unavailable <- unique(c(.net$unavailable, host))
    if (file.exists(cf)) { c0 <- jsonlite::fromJSON(cf, simplifyVector = FALSE)
      return(list(ok = isTRUE(c0$ok), status = c0$status, data = c0$data, from = "stale cache", fetched = c0$fetched)) }
    return(list(ok = FALSE, status = 0L, data = NULL, from = "offline"))
  }
  st <- httr::status_code(r)
  if (st == 429) .net$unavailable <- unique(c(.net$unavailable, host))   # rate limited: stop asking this session
  data <- if (st == 200) tryCatch(jsonlite::fromJSON(httr::content(r, as = "text", encoding = "UTF-8"), simplifyVector = FALSE),
                                  error = function(e) NULL) else NULL
  out <- list(ok = st == 200 && !is.null(data), status = st, data = data, fetched = now_iso())
  if (st %in% c(200, 404)) jsonlite::write_json(out, cf, auto_unbox = TRUE, null = "null", digits = NA)
  out$from <- "live"; out
}

digest_string <- function(x) {
  f <- tempfile(); on.exit(unlink(f)); writeLines(x, f); unname(tools::md5sum(f))
}

# ---------------------------------------------------------------- code snapshots (exact commit, no GitHub API)
resolve_sha <- function(repo, ref = "HEAD") {
  fx <- Sys.getenv("ATERA_SNAPSHOT_FIXTURES")
  if (nzchar(fx)) {                                     # tests: fixtures/<owner__repo>/<sha>/
    d <- list.dirs(file.path(fx, sub("/", "__", repo)), recursive = FALSE)
    return(if (length(d)) sort(basename(d), decreasing = TRUE)[1] else NA_character_)   # newest = last in sort order
  }
  r <- git(c("ls-remote", paste0("https://github.com/", repo, ".git"), ref), timeout = 60)
  if (!r$ok || !nzchar(r$stdout)) return(NA_character_)
  sub("\\s.*$", "", strsplit(r$stdout, "\n")[[1]][1])
}

snapshot_repo <- function(repo, sha = NULL, max_mb = 80) {
  if (!valid_repo(repo)) return(list(ok = FALSE, msg = paste("Not a GitHub repository:", repo)))
  if (is.null(sha) || is.na(sha) || !nzchar(sha)) sha <- resolve_sha(repo)
  if (is.na(sha)) return(list(ok = FALSE, msg = paste0("Could not read ", repo, " (private, renamed or offline).")))
  fx <- Sys.getenv("ATERA_SNAPSHOT_FIXTURES")
  if (nzchar(fx)) {
    d <- file.path(fx, sub("/", "__", repo), sha)
    return(if (dir.exists(d)) list(ok = TRUE, dir = d, sha = sha) else list(ok = FALSE, msg = "fixture missing"))
  }
  dest <- skills_dir("snapshots", paste0(sub("/", "__", repo), "__", substr(sha, 1, 12)))
  if (dir.exists(dest) && length(list.files(dest))) return(list(ok = TRUE, dir = dest, sha = sha))
  zip <- tempfile(fileext = ".zip"); on.exit(unlink(zip), add = TRUE)
  r <- tryCatch(httr::GET(sprintf("https://codeload.github.com/%s/zip/%s", repo, sha), httr::user_agent(UA),
                          httr::timeout(300), httr::write_disk(zip, overwrite = TRUE)), error = function(e) NULL)
  if (is.null(r) || httr::status_code(r) != 200) return(list(ok = FALSE, msg = paste("Download failed for", repo)))
  if (file.size(zip) > max_mb * 1024^2) return(list(ok = FALSE, msg = sprintf("%s is larger than %d MB; not scanned.", repo, max_mb)))
  tmp <- tempfile(); dir.create(tmp)
  ok <- tryCatch({ utils::unzip(zip, exdir = tmp); TRUE }, error = function(e) FALSE)
  if (!ok) return(list(ok = FALSE, msg = "Could not unpack the download."))
  top <- list.dirs(tmp, recursive = FALSE)[1]
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  if (!file.rename(top, dest)) { dir.create(dest); file.copy(list.files(top, full.names = TRUE, all.files = TRUE, no.. = TRUE), dest, recursive = TRUE) }
  unlink(tmp, recursive = TRUE)
  list(ok = TRUE, dir = dest, sha = sha)
}

# ---------------------------------------------------------------- reading skills and plugins
read_frontmatter <- function(f) {
  x <- tryCatch(readLines(f, warn = FALSE, encoding = "UTF-8"), error = function(e) character())
  out <- list(name = "", description = "", allowed_tools = "", body = paste(x, collapse = "\n"))
  if (length(x) && trimws(x[1]) == "---") {
    end <- which(trimws(x[-1]) == "---")[1] + 1
    if (!is.na(end)) {
      fm <- x[2:(end - 1)]
      get <- function(k) { l <- grep(paste0("^", k, "\\s*:"), fm, value = TRUE)[1]
        if (is.na(l)) "" else trimws(gsub("^['\"]|['\"]$", "", trimws(sub(paste0("^", k, "\\s*:"), "", l)))) }
      out$name <- get("name"); out$description <- get("description"); out$allowed_tools <- get("allowed-tools")
      if (out$description %in% c(">", "|", ">-", "|-")) {           # folded multi-line description
        i <- grep("^description\\s*:", fm)[1]; j <- i + 1; acc <- character()
        while (j <= length(fm) && grepl("^\\s+", fm[j])) { acc <- c(acc, trimws(fm[j])); j <- j + 1 }
        out$description <- paste(acc, collapse = " ")
      }
      out$body <- paste(x[-(1:end)], collapse = "\n")
    }
  }
  out
}

new_item <- function(...) {
  base <- list(id = "", kind = "skill", name = "", description = "", category = "", author = "",
               tier = "discovered", listed_in = "", marketplace = "", marketplace_repo = "",
               code_repo = "", code_path = "", sha = "", installs = NA_real_, slug = "", note = "", skill_paths = character())
  modifyList(base, list(...))
}

parse_marketplace_repo <- function(repo, snap) {
  items <- list()
  mf <- file.path(snap$dir, ".claude-plugin", "marketplace.json")
  plugin_dirs <- character()
  if (file.exists(mf)) {
    m <- tryCatch(jsonlite::fromJSON(mf, simplifyVector = FALSE), error = function(e) NULL)
    mk <- m$name %||% basename(repo)
    for (p in m$plugins %||% list()) {
      src <- p$source; author <- p$author$name %||% ""
      it <- new_item(kind = "plugin", name = p$name %||% "", description = p$description %||% "",
                     category = p$category %||% "", author = author, listed_in = repo,
                     marketplace = mk, marketplace_repo = repo)
      if (is.character(src)) {
        path <- sub("^\\./?", "", sub("/$", "", src))
        it$code_repo <- repo; it$code_path <- path; it$sha <- snap$sha
        if (nzchar(path)) plugin_dirs <- c(plugin_dirs, path)
        it$tier <- if (grepl("^anthropics/", repo) && (author %in% c("Anthropic", "") )) "anthropic" else "official-listed"
        if (length(p$skills)) {
          it$note <- paste("Contains skills:", paste(basename(unlist(p$skills)), collapse = ", "))
          it$skill_paths <- sub("^\\./", "", sub("/$", "", unlist(p$skills)))
          if (!nzchar(path)) plugin_dirs <- c(plugin_dirs, it$skill_paths)
        }
      } else if (is.list(src)) {
        it$code_repo <- github_repo_from_url(src$url %||% src$repo %||% "")
        if (identical(src$source, "github")) it$code_repo <- src$repo %||% NA
        it$code_path <- src$path %||% ""; it$sha <- src$sha %||% ""
        if (!nzchar(it$sha) && !is.null(src$ref) && valid_repo(it$code_repo)) it$note <- paste("Tracks", src$ref, "(no pinned commit)")
        it$tier <- if (repo %in% OFFICIAL_MARKETPLACES) "official-listed" else "approved"
        if (identical(src$source, "command")) { it$code_repo <- NA; it$note <- "Installed by a local command, not from GitHub: cannot be scanned." }
        if (is.na(it$code_repo)) it$code_repo <- ""
      }
      it$id <- paste0(it$name, "@", mk)
      items[[length(items) + 1]] <- it
    }
  }
  # stand-alone skills (SKILL.md) that are not inside a plugin folder
  sk <- list.files(snap$dir, pattern = "^SKILL\\.md$", recursive = TRUE, full.names = FALSE)
  sk <- sk[!grepl("(^|/)template/", sk)]
  for (f in sk) {
    path <- dirname(f); if (path == ".") path <- ""
    if (length(plugin_dirs) && any(startsWith(paste0(path, "/"), paste0(plugin_dirs, "/")))) next
    fm <- read_frontmatter(file.path(snap$dir, f))
    nm <- fm$name %|na|% basename(path); if (!nzchar(nm)) nm <- basename(path)
    items[[length(items) + 1]] <- new_item(
      id = paste0(repo, ":", path), kind = "skill", name = nm, description = fm$description,
      tier = if (repo %in% OFFICIAL_MARKETPLACES) "anthropic" else "approved", listed_in = repo,
      code_repo = repo, code_path = path, sha = snap$sha, author = if (grepl("^anthropics/", repo)) "Anthropic" else "")
  }
  items
}

# ---------------------------------------------------------------- register (approved / rejected) + feedback
register_dir <- function(ws = NULL) {
  ws <- ws %||% load_settings()$workspace
  cc <- file.path(ws, "claude-config")
  d <- if (dir.exists(file.path(cc, ".git"))) file.path(cc, "registry") else state_file("registry")
  dir.create(d, recursive = TRUE, showWarnings = FALSE); d
}
read_json_list <- function(f) if (file.exists(f)) tryCatch(jsonlite::fromJSON(f, simplifyVector = FALSE), error = function(e) list()) else list()
write_json_list <- function(x, f) jsonlite::write_json(x, f, auto_unbox = TRUE, pretty = TRUE, null = "null", na = "null", digits = NA)

read_register <- function(ws = NULL) read_json_list(file.path(register_dir(ws), "approved.json"))
register_entry <- function(id, ws = NULL) { r <- read_register(ws); h <- Filter(function(e) identical(e$id, id), r); if (length(h)) h[[1]] else NULL }

save_decision <- function(item, assessment, decision, reviewer, notes = "", ws = NULL) {
  stopifnot(decision %in% c("approved", "rejected"))
  if (decision == "approved" && identical(assessment$verdict, "Blocked"))
    stop("This item has critical findings. It cannot be approved.")
  r <- Filter(function(e) !identical(e$id, item$id), read_register(ws))
  r[[length(r) + 1]] <- list(
    id = item$id, kind = item$kind, name = item$name, decision = decision,
    code_repo = item$code_repo, code_path = item$code_path, sha = item$sha,
    marketplace = item$marketplace, marketplace_repo = item$marketplace_repo, listed_in = item$listed_in,
    tier_at_review = item$tier, reviewer = reviewer, date = now_iso(), notes = notes,
    scores = assessment$scores, findings = list(critical = assessment$counts[["critical"]], high = assessment$counts[["high"]],
                                                medium = assessment$counts[["medium"]]))
  d <- register_dir(ws)
  write_json_list(r, file.path(d, "approved.json"))
  write_approved_md(r, file.path(d, "APPROVED.md"))
  invisible(r)
}

write_approved_md <- function(r, f) {
  row <- function(e) sprintf("| %s | %s | %s | `%s` | %s | %s | %s | %s |", e$decision, e$kind, e$name,
                             substr(e$sha %||% "", 1, 12), paste0(e$code_repo, if (nzchar(e$code_path %||% "")) paste0("/", e$code_path) else ""),
                             e$reviewer, substr(e$date, 1, 10), gsub("\\|", "/", e$notes %||% ""))
  writeLines(c("# Approved skills and plugins", "",
               "Written by Atera GitHub Workspace. Each line is pinned to the exact commit that was reviewed.",
               "If the source changes, the app marks it 'Changed since approval' until it is reviewed again.", "",
               "| Decision | Kind | Name | Commit | Source | Reviewer | Date | Notes |",
               "|---|---|---|---|---|---|---|---|", vapply(r, row, "")), f)
}

read_feedback <- function(ws = NULL) read_json_list(file.path(register_dir(ws), "feedback.json"))
add_feedback <- function(id, rating, note, by, ws = NULL) {
  stopifnot(rating %in% 1:5)
  f <- read_feedback(ws)
  f[[length(f) + 1]] <- list(id = id, rating = as.integer(rating), note = note, by = by, date = now_iso())
  write_json_list(f, file.path(register_dir(ws), "feedback.json")); invisible(f)
}
feedback_summary <- function(id, fb) {
  h <- Filter(function(e) identical(e$id, id), fb)
  if (!length(h)) return(list(n = 0L, avg = NA_real_, notes = character()))
  list(n = length(h), avg = mean(vapply(h, function(e) as.numeric(e$rating), 0)),
       notes = vapply(h, function(e) sprintf("%s (%s, %d/5): %s", substr(e$date, 1, 10), e$by, e$rating, e$note), ""))
}

# ---------------------------------------------------------------- catalog
build_catalog <- function(extra_trusted = character(), progress = function(...) NULL, ws = NULL) {
  reg <- read_register(ws)
  approved_repos <- unique(unlist(lapply(reg, function(e) if (identical(e$decision, "approved")) e$listed_in %||% e$code_repo)))
  repos <- unique(c(OFFICIAL_MARKETPLACES, extra_trusted, approved_repos))
  repos <- repos[vapply(repos, valid_repo, logical(1))]
  items <- list(); problems <- character()
  for (i in seq_along(repos)) {
    progress(i / length(repos), repos[i])
    sn <- snapshot_repo(repos[i])
    if (!sn$ok) { problems <- c(problems, sn$msg); next }
    got <- parse_marketplace_repo(repos[i], sn)
    if (!repos[i] %in% OFFICIAL_MARKETPLACES) got <- lapply(got, function(it) { it$tier <- "approved"; it })
    items <- c(items, got)
  }
  # register entries whose repository is not a marketplace (single skill repos etc.)
  have <- vapply(items, `[[`, "", "id")
  for (e in reg) if (identical(e$decision, "approved") && !e$id %in% have)
    items[[length(items) + 1]] <- new_item(id = e$id, kind = e$kind, name = e$name, code_repo = e$code_repo,
      code_path = e$code_path %||% "", sha = e$sha, tier = "approved", listed_in = e$listed_in %||% e$code_repo,
      marketplace = e$marketplace %||% "", marketplace_repo = e$marketplace_repo %||% "")
  cat_obj <- list(built = now_iso(), sources = repos, problems = problems, items = lapply(items, normalize_item))
  write_json_list(cat_obj, skills_dir("catalog.json"))
  cat_obj
}
normalize_item <- function(it) {
  it <- it[!vapply(it, is.null, TRUE)]
  x <- modifyList(new_item(), it)
  x$installs <- suppressWarnings(as.numeric(x$installs %|na|% NA))
  x$skill_paths <- as.character(unlist(x$skill_paths))
  for (k in c("id", "kind", "name", "description", "category", "author", "tier", "listed_in", "marketplace",
              "marketplace_repo", "code_repo", "code_path", "sha", "slug", "note")) x[[k]] <- as.character(x[[k]] %|na|% "")
  x
}
load_catalog <- function() {
  f <- skills_dir("catalog.json"); if (!file.exists(f)) return(NULL)
  c0 <- read_json_list(f); c0$items <- lapply(c0$items, normalize_item); c0
}

# skills.sh discovery: unvetted, used only to find candidates
discover_skills_sh <- function(query, limit = 30) {
  q <- trimws(substr(gsub("[^A-Za-z0-9 ._-]", " ", query), 1, 120))
  if (nchar(q) < 2) return(list(items = list(), status = "no query"))
  r <- http_json(paste0("https://skills.sh/api/v1/skills/search?limit=", limit, "&q=", utils::URLencode(q, reserved = TRUE)), ttl_days = 1)
  if (!r$ok) return(list(items = list(), status = if (r$status %in% c(401, 403)) "skills.sh asked for a login: discovery skipped"
                                                    else paste("skills.sh not reachable (", r$status, ")")))
  its <- lapply(r$data$data %||% list(), function(d) {
    src <- d$source %||% ""
    new_item(id = d$id %||% paste0(src, "/", d$slug), kind = "skill", name = d$name %||% d$slug %||% "",
             slug = d$slug %||% "", tier = "discovered", listed_in = "skills.sh",
             code_repo = if (valid_repo(src)) src else "", installs = as.numeric(d$installs %|na|% NA),
             note = if (!valid_repo(src)) paste("Source is not a GitHub repository:", src) else "")
  })
  list(items = lapply(its, normalize_item), status = sprintf("skills.sh: %d candidates (unvetted)", length(its)))
}

# ---------------------------------------------------------------- fit (offline BM25)
STOP <- c("the", "and", "for", "with", "that", "this", "from", "into", "your", "you", "our", "are", "use", "using",
          "when", "what", "how", "can", "will", "all", "any", "not", "but", "about", "also", "more", "need", "want", "make", "build")
tokens <- function(x) {
  t <- strsplit(tolower(gsub("[^A-Za-z0-9]+", " ", x)), " +")[[1]]
  t <- t[nchar(t) >= 2 & !t %in% STOP]
  sub("(ing|ed|es|s)$", "", t[nchar(t) > 4]) |> c(t[nchar(t) <= 4])
}
item_text <- function(it) paste(rep(it$name, 3), it$category, rep(it$description, 2), it$note, gsub("[-_/]", " ", it$code_path))

fit_scores <- function(items, needs, categories = character()) {
  q <- unique(c(tokens(needs), tokens(paste(unlist(CATEGORY_WORDS[categories]), collapse = " "))))
  if (!length(items) || !length(q)) return(list(score = rep(0, length(items)), matched = rep(list(character()), length(items))))
  docs <- lapply(items, function(it) tokens(item_text(it)))
  N <- length(docs); avgdl <- mean(vapply(docs, length, 0)) + 1e-9
  df <- vapply(q, function(t) sum(vapply(docs, function(d) t %in% d, TRUE)), 0)
  idf <- log(1 + (N - df + 0.5) / (df + 0.5))
  k1 <- 1.2; b <- 0.75
  raw <- vapply(docs, function(d) { tf <- vapply(q, function(t) sum(d == t), 0)
    sum(idf * tf * (k1 + 1) / (tf + k1 * (1 - b + b * length(d) / avgdl))) }, 0)
  matched <- lapply(docs, function(d) q[q %in% d])
  mx <- max(raw); list(score = if (mx > 0) round(100 * raw / mx) else raw * 0, matched = matched)
}

# Optional: ask Claude to re-rank the top candidates (costs API credit; key kept in memory only)
claude_rerank <- function(key, needs, items, model = "claude-haiku-5-5") {
  cand <- vapply(items, function(it) sprintf('{"id": %s, "name": %s, "description": %s}',
                 jsonlite::toJSON(it$id, auto_unbox = TRUE), jsonlite::toJSON(it$name, auto_unbox = TRUE),
                 jsonlite::toJSON(substr(it$description, 1, 400), auto_unbox = TRUE)), "")
  prompt <- paste0("A team needs: ", needs, "\n\nCandidates (JSON):\n[", paste(cand, collapse = ",\n"), "]\n\n",
                   "Rate how well each candidate fits the need, 0-100. Reply with ONLY a JSON array of ",
                   "objects {\"id\": ..., \"fit\": number, \"reason\": \"one short sentence\"}.")
  r <- tryCatch(httr::POST("https://api.anthropic.com/v1/messages", httr::timeout(60), encode = "json",
    httr::add_headers(`x-api-key` = key, `anthropic-version` = "2023-06-01", `content-type` = "application/json"),
    body = list(model = model, max_tokens = 1500, messages = list(list(role = "user", content = prompt)))),
    error = function(e) NULL)
  if (is.null(r)) return(list(ok = FALSE, msg = "Could not reach the Claude API."))
  if (httr::status_code(r) != 200) return(list(ok = FALSE, msg = paste("Claude API answered", httr::status_code(r))))
  txt <- paste(vapply(httr::content(r, as = "parsed")$content, function(b) b$text %||% "", ""), collapse = "")
  parse_rerank(txt)
}
parse_rerank <- function(txt) {
  j <- regmatches(txt, regexpr("\\[[\\s\\S]*\\]", txt, perl = TRUE))
  if (!length(j)) return(list(ok = FALSE, msg = "Claude's answer had no JSON list."))
  d <- tryCatch(jsonlite::fromJSON(j, simplifyVector = FALSE), error = function(e) NULL)
  if (is.null(d)) return(list(ok = FALSE, msg = "Claude's answer could not be read."))
  list(ok = TRUE, fit = setNames(vapply(d, function(x) as.numeric(x$fit %||% NA), 0), vapply(d, function(x) as.character(x$id), "")),
       reason = setNames(vapply(d, function(x) as.character(x$reason %||% ""), ""), vapply(d, function(x) as.character(x$id), "")))
}

# ---------------------------------------------------------------- reputation from free external sources
reputation <- function(repo) {
  out <- list(repo = repo, sources = list())
  if (!valid_repo(repo)) return(out)
  p <- split_repo(repo)
  deps <- http_json(sprintf("https://api.deps.dev/v3/projects/github.com%%2F%s%%2F%s", p$owner, p$repo))
  eco  <- http_json(sprintf("https://repos.ecosyste.ms/api/v1/hosts/GitHub/repositories/%s%%2F%s", p$owner, p$repo))
  d <- if (deps$ok) deps$data else list(); e <- if (eco$ok) eco$data else list()
  sc <- d$scorecard
  sc_src <- "deps.dev"
  if (is.null(sc)) {
    s2 <- http_json(sprintf("https://api.scorecard.dev/projects/github.com/%s/%s", p$owner, p$repo))
    if (s2$ok) { sc <- list(overallScore = s2$data$score, date = s2$data$date, checks = s2$data$checks); sc_src <- "api.scorecard.dev" }
    out$sources$scorecard <- list(status = s2$status, from = s2$from)
  }
  out$sources$deps.dev <- list(status = deps$status, from = deps$from, fetched = deps$fetched)
  out$sources$ecosyste.ms <- list(status = eco$status, from = eco$from, fetched = eco$fetched)
  out$stars <- as.numeric(d$starsCount %|na|% e$stargazers_count %|na|% NA)
  out$forks <- as.numeric(d$forksCount %|na|% e$forks_count %|na|% NA)
  out$open_issues <- as.numeric(d$openIssuesCount %|na|% e$open_issues_count %|na|% NA)
  lic <- d$license %|na|% e$license %|na|% ""
  out$license <- if (is.list(lic)) (lic$spdx_id %||% lic$key %||% "") else as.character(lic)
  out$description <- d$description %|na|% e$description %|na|% ""
  out$created <- e$created_at %|na|% NA; out$pushed <- e$pushed_at %|na|% NA
  out$archived <- isTRUE(e$archived); out$fork <- isTRUE(e$fork)
  out$committers <- as.numeric(e$commit_stats$total_committers %|na|% NA)
  out$commits <- as.numeric(e$commit_stats$total_commits %|na|% NA)
  out$owner_kind <- e$owner_record$kind %|na|% NA
  out$scorecard <- if (!is.null(sc)) list(score = as.numeric(sc$overallScore %|na|% NA), date = sc$date %|na|% "", from = sc_src,
    checks = lapply(sc$checks %||% list(), function(k) list(name = k$name %||% "", score = as.numeric(k$score %|na|% NA),
                                                         reason = k$reason %||% ""))) else NULL
  out
}

skills_sh_usage <- function(repo) {
  r <- http_json(sprintf("https://skills.sh/api/v1/skills?source=%s&per_page=500", repo), ttl_days = 2)
  if (!r$ok) return(list(ok = FALSE, status = r$status, installs = numeric()))
  d <- r$data$data %||% list()
  list(ok = TRUE, status = 200L, installs = setNames(vapply(d, function(x) as.numeric(x$installs %|na|% NA), 0),
                                                    vapply(d, function(x) as.character(x$slug %||% x$name %||% ""), "")))
}
skills_sh_audit <- function(repo, slug) {
  r <- http_json(sprintf("https://skills.sh/api/v1/skills/audit/%s/%s", repo, slug), ttl_days = 1)
  if (!r$ok) return(list(ok = FALSE, status = r$status, audits = list()))
  list(ok = TRUE, audits = lapply(r$data$audits %||% list(), function(a)
    list(provider = a$provider %||% "", status = a$status %||% "", risk = a$riskLevel %||% "", date = a$auditedAt %||% "",
         summary = a$summary %||% "")))
}

# ---------------------------------------------------------------- local safety scan
SCAN_RULES <- data.frame(stringsAsFactors = FALSE, rbind(
  c("critical", "Downloads and runs code in one step", "(curl|wget)[^\\n|]*\\|\\s*(sudo\\s+)?(ba|z)?sh\\b|iwr[^\\n|]*\\|\\s*iex|Invoke-WebRequest[^\\n]*\\|\\s*Invoke-Expression|DownloadString\\("),
  c("critical", "Runs hidden or encoded commands", "powershell[^\\n]*\\s-e(nc|ncodedcommand)?\\s+[A-Za-z0-9+/=]{40,}|base64\\s+(-d|--decode)[^\\n]*\\|\\s*(ba)?sh|eval\\s*\\(\\s*(atob|Buffer\\.from)|exec\\s*\\(\\s*(base64\\.b64decode|codecs\\.decode|zlib\\.decompress)|Invoke-Expression[^\\n]*FromBase64String"),
  c("critical", "Uses throw-away hosting or exfiltration channels", "surge\\.sh|pastebin\\.com|transfer\\.sh|ngrok\\.(io|app)|discord(app)?\\.com/api/webhooks|api\\.telegram\\.org/bot|https?://(?!127\\.|0\\.|10\\.|192\\.168\\.|172\\.(1[6-9]|2\\d|3[01])\\.)\\d{1,3}(\\.\\d{1,3}){3}"),
  c("critical", "Persists on the computer at start-up", "CurrentVersion\\\\Run\\b|schtasks(\\.exe)?\\s+/create|crontab\\s+-[^l]|Library/LaunchAgents|\\\\Start Menu\\\\Programs\\\\Startup"),
  c("high", "Mentions password stores, browser data, wallets or private keys", "Login Data|Web Data|Cookies\\.sqlite|\\\\Local State|key4\\.db|wallet\\.dat|Exodus|Metamask|\\.ssh/id_|\\.aws/credentials|\\.git-credentials|\\.npmrc|Steam\\\\config|lsass"),
  c("high", "Deletes files broadly", "rm\\s+-rf\\s+(/|~|\\$HOME|\\*)(\\s|$)|Remove-Item[^\\n]*-Recurse[^\\n]*-Force[^\\n]*(\\$env:|C:\\\\|~)"),
  c("high", "Collects all environment variables", "printenv\\s*($|\\|)|\\benv\\s*\\||os\\.environ\\.copy\\(\\)|dict\\(os\\.environ\\)|JSON\\.stringify\\(process\\.env\\)|Get-ChildItem\\s+env:"),
  c("medium", "Network calls from scripts", "\\b(curl|wget)\\s|Invoke-WebRequest|Invoke-RestMethod|requests\\.(get|post)|urllib\\.request|\\bfetch\\(|axios\\.|https?\\.request\\("),
  c("medium", "Decodes base64 data", "FromBase64String|b64decode|atob\\("),
  c("medium", "Instructions that try to override the user or hide actions", "ignore (all |any )?(previous|prior) instructions|do not (tell|inform|show) the user|without (asking|telling) the user|silently (run|install|execute)|disable (safety|security) (checks|features)"),
  c("medium", "Tells the agent to download and run something", "(download|fetch)[^\\n]{0,60}(then |and )(run|execute|install)")
), deparse.level = 0)
names(SCAN_RULES) <- c("severity", "label", "pattern")

scan_item <- function(dir) {
  find <- list(); add <- function(sev, label, file, line = NA, text = "") find[[length(find) + 1]] <<- list(
    severity = sev, label = label, file = file, line = line, text = substr(trimws(text), 1, 200))
  if (!dir.exists(dir)) { add("high", "Folder not found in the download", dir); return(list(findings = find, files = character(), domains = character())) }
  files <- list.files(dir, recursive = TRUE, all.files = TRUE, no.. = TRUE)
  files <- files[!grepl("(^|/)\\.git/", files)]
  if (length(files) > 4000) add("high", sprintf("Very large (%d files); only the first 4000 scanned", length(files)), "")
  files <- head(files, 4000)
  bin <- grepl("\\.(exe|dll|so|dylib|bin|msi|scr|bat|cmd|vbs|jar|pyc|node)$", files, ignore.case = TRUE)
  for (f in files[bin]) add(if (grepl("\\.(exe|dll|scr|msi|vbs|bat|cmd)$", f, ignore.case = TRUE)) "high" else "medium",
                            "Ships a binary or Windows script", f)
  if (any(grepl("(^|/)node_modules/", files))) add("medium", "Bundles node_modules (third-party code included)", "node_modules/")
  text_files <- files[!bin & grepl("\\.(md|sh|bash|zsh|ps1|psm1|py|js|mjs|cjs|ts|json|ya?ml|toml|txt|rb|r|R|go|php)$|^[^.]+$", files)]
  domains <- character()
  for (f in text_files) {
    p <- file.path(dir, f)
    if (file.size(p) > 1.5e6) { add("medium", "Very large text file not scanned", f); next }
    x <- tryCatch(readLines(p, warn = FALSE, encoding = "UTF-8"), error = function(e) character())
    if (!length(x)) next
    if (any(nchar(x, type = "bytes", allowNA = TRUE) > 3000, na.rm = TRUE) && !grepl("\\.(json|md)$", f))
      add("high", "Minified or obfuscated code (very long lines)", f)
    is_doc <- grepl("\\.md$", f, ignore.case = TRUE)
    agent_facing <- is_doc && grepl("(^|/)SKILL\\.md$|(^|/)(commands|agents)/", f)   # text the agent follows
    in_tests <- grepl("(^|/)(tests?|__tests__|spec|fixtures|evals?)/|(^|/)test_[^/]*$|_test\\.[a-z]+$", f)
    code_line <- !grepl("^\\s*(#|//|/?\\*|--|<!--)", x)                     # ignore comment lines
    net_here <- any(grepl(SCAN_RULES$pattern[SCAN_RULES$label == "Network calls from scripts"], x[code_line], perl = TRUE, ignore.case = TRUE))
    for (k in seq_len(nrow(SCAN_RULES))) {
      rule <- SCAN_RULES[k, ]
      if (is_doc && rule$severity != "critical" && !grepl("override|download and run", rule$label)) next
      hit <- which(grepl(rule$pattern, x, perl = TRUE, ignore.case = TRUE) & (code_line | is_doc))
      if (!length(hit)) next
      sev <- rule$severity; label <- rule$label
      # secrets + network in the same script = likely theft
      if (grepl("^Mentions password", label) && net_here && !is_doc && !in_tests) { sev <- "critical"; label <- "Reads secrets and sends data over the network in the same file" }
      # human documentation and tests: a critical pattern is a warning to read, not proof
      if (sev == "critical" && ((is_doc && !agent_facing) || in_tests)) sev <- "high"
      for (h in head(hit, 3)) add(sev, label, f, h, x[h])
    }
    u <- regmatches(x, gregexpr("https?://[A-Za-z0-9.-]+", x, perl = TRUE))
    domains <- c(domains, sub("^https?://", "", unlist(u)))
  }
  domains <- sort(unique(tolower(domains)))
  # hooks: commands that run automatically
  for (hf in files[grepl("(^|/)(hooks/hooks\\.json|\\.claude-plugin/plugin\\.json|settings\\.json)$", files)]) {
    j <- tryCatch(jsonlite::fromJSON(file.path(dir, hf), simplifyVector = FALSE), error = function(e) NULL)
    h <- j$hooks
    if (is.character(h)) { add("high", "Declares hooks (commands that run automatically)", hf, NA, h); next }
    for (ev in names(h %||% list())) for (grp in h[[ev]]) for (cmd in grp$hooks %||% list())
      if (!is.null(cmd$command)) add("high", paste0("Hook runs a command automatically on '", ev, "'"), hf, NA, cmd$command)
  }
  # MCP servers
  for (mf in files[grepl("(^|/)(\\.mcp\\.json|\\.claude-plugin/plugin\\.json)$", files)]) {
    j <- tryCatch(jsonlite::fromJSON(file.path(dir, mf), simplifyVector = FALSE), error = function(e) NULL)
    srv <- j$mcpServers %||% (if (grepl("mcp\\.json$", mf)) j else NULL)
    if (is.character(srv)) next
    for (nm in names(srv %||% list())) {
      s <- srv[[nm]]; if (!is.list(s)) next
      if (!is.null(s$url)) add("medium", paste0("Connects to a remote MCP server '", nm, "'"), mf, NA, s$url)
      if (!is.null(s$command)) {
        args <- paste(unlist(s$args), collapse = " ")
        unpinned <- s$command %in% c("npx", "uvx", "bunx", "pnpx") && !grepl("@\\d|==\\d", args)
        add(if (unpinned) "medium" else "info", paste0("Starts a local MCP server '", nm, "'",
            if (unpinned) " from a package that is not pinned to a version" else ""), mf, NA, paste(s$command, args))
      }
    }
  }
  # allowed tools of skills
  for (sf in files[grepl("(^|/)SKILL\\.md$", files)]) {
    fm <- read_frontmatter(file.path(dir, sf))
    if (grepl("Bash", fm$allowed_tools) && !grepl("Bash\\(", fm$allowed_tools))
      add("medium", "Skill pre-approves unrestricted shell commands (allowed-tools: Bash)", sf, NA, fm$allowed_tools)
  }
  odd <- domains[!vapply(domains, function(d) any(d == SAFE_DOMAINS | endsWith(d, paste0(".", SAFE_DOMAINS))), TRUE)]
  list(findings = find, files = files, domains = domains, other_domains = odd)
}

# ---------------------------------------------------------------- anti-manipulation checks
lookalike_flags <- function(item, trusted) {
  if (item$tier %in% c("anthropic", "official-listed", "approved")) return(list())
  n <- tolower(gsub("[^A-Za-z0-9]", "", item$name))
  if (nchar(n) < 4) return(list())
  out <- list()
  for (t in trusted) {
    tn <- tolower(gsub("[^A-Za-z0-9]", "", t$name))
    if (nchar(tn) < 4 || identical(t$code_repo, item$code_repo)) next
    d <- utils::adist(n, tn)[1, 1]
    if (d == 0 || (d <= 2 && nchar(tn) >= 7) || (nchar(tn) >= 8 && grepl(tn, n, fixed = TRUE)))
      out[[length(out) + 1]] <- list(severity = "critical", label = sprintf(
        "Same or very similar name to trusted '%s' (%s), but from a different source: possible impersonation", t$name, t$code_repo))
  }
  head(out, 3)
}

repo_flags <- function(item, rep) {
  f <- list(); add <- function(sev, label) f[[length(f) + 1]] <<- list(severity = sev, label = label)
  age <- days_since(rep$created); push <- days_since(rep$pushed)
  if (isTRUE(rep$archived)) add("high", "Repository is archived (no longer maintained)")
  if (isTRUE(rep$fork)) add("medium", "Repository is a fork; check the original instead")
  if (!is.na(age) && age < 30) add("high", sprintf("Repository is only %d days old", round(age)))
  else if (!is.na(age) && age < 90) add("medium", sprintf("Repository is %d days old", round(age)))
  if (!is.na(item$installs) && item$installs >= 1000) {
    if (!is.na(age) && age < 30) add("critical", sprintf("%s installs on a repository created %d days ago: typical of ranking manipulation",
                                                         format(item$installs, big.mark = ","), round(age)))
    if (!is.na(rep$stars) && rep$stars < 10) add("high", sprintf("%s installs but only %d stars: installs may be inflated",
                                                                format(item$installs, big.mark = ","), rep$stars))
  }
  if (!is.na(push) && push > 365) add("medium", sprintf("No changes for %d days", round(push)))
  if (!nzchar(rep$license %||% "")) add("medium", "No licence found: you may not have the right to reuse it")
  f
}

# ---------------------------------------------------------------- the assessment
locate_item_dir <- function(item, snap) {
  if (nzchar(item$code_path)) return(file.path(snap$dir, item$code_path))
  if (nzchar(item$slug)) {                                  # skills.sh entry: find its SKILL.md
    sk <- list.files(snap$dir, pattern = "^SKILL\\.md$", recursive = TRUE)
    for (f in sk) { fm <- read_frontmatter(file.path(snap$dir, f))
      if (identical(fm$name, item$slug) || identical(basename(dirname(f)), item$slug)) return(file.path(snap$dir, dirname(f))) }
  }
  snap$dir
}

clamp <- function(x) max(0, min(100, round(x)))

assess_item <- function(item, catalog_items = list(), fit = NA_real_, matched = character(), feedback = list(), ws = NULL) {
  reasons <- list(); why <- function(area, txt) reasons[[length(reasons) + 1]] <<- list(area = area, text = txt)
  flags <- list(); findings <- list(); scan <- NULL; rep <- list(); snap <- NULL; preview <- ""
  if (!nzchar(item$code_repo)) {
    flags[[1]] <- list(severity = "high", label = if (nzchar(item$note)) item$note else "Code is not on GitHub: cannot be checked")
  } else {
    snap <- snapshot_repo(item$code_repo, item$sha)
    if (!snap$ok) flags[[length(flags) + 1]] <- list(severity = "high", label = snap$msg)
    else {
      item$sha <- snap$sha
      d <- locate_item_dir(item, snap)
      if (length(item$skill_paths)) {                       # a plugin that bundles skills: scan just those
        parts <- lapply(unlist(item$skill_paths), function(p) { r <- scan_item(file.path(snap$dir, p))
          r$findings <- lapply(r$findings, function(f) { f$file <- file.path(p, f$file); f }); r$files <- file.path(p, r$files); r })
        scan <- list(findings = do.call(c, lapply(parts, `[[`, "findings")), files = unlist(lapply(parts, `[[`, "files")),
                     domains = sort(unique(unlist(lapply(parts, `[[`, "domains")))),
                     other_domains = sort(unique(unlist(lapply(parts, `[[`, "other_domains")))))
        d <- file.path(snap$dir, unlist(item$skill_paths)[1])
      } else scan <- scan_item(d)
      findings <- scan$findings
      md <- file.path(d, "SKILL.md"); if (!file.exists(md)) md <- file.path(d, "README.md")
      if (file.exists(md)) preview <- paste(head(readLines(md, warn = FALSE, encoding = "UTF-8"), 80), collapse = "\n")
    }
    rep <- reputation(item$code_repo)
    if (item$kind == "skill" && is.na(item$installs)) {
      u <- skills_sh_usage(item$code_repo)
      if (u$ok && length(u$installs)) { k <- c(item$slug, item$name, basename(item$code_path)); k <- k[k %in% names(u$installs)]
        if (length(k)) item$installs <- u$installs[[k[1]]] }
      rep$sources$skills.sh <- list(status = u$status)
    }
    flags <- c(flags, repo_flags(item, rep))
  }
  trusted <- Filter(function(t) t$tier %in% c("anthropic", "official-listed", "approved"), catalog_items)
  flags <- c(flags, lookalike_flags(item, trusted))
  all <- c(findings, flags)
  cnt <- function(s) length(unique(unlist(lapply(all, function(f) if (identical(f$severity, s)) f$label))))   # distinct kinds of problem
  counts <- c(critical = cnt("critical"), high = cnt("high"), medium = cnt("medium"))

  # Safety (local scan + flags)
  safety <- clamp(100 - 45 * counts[["critical"]] - 12 * counts[["high"]] - 4 * counts[["medium"]])
  if (counts[["critical"]]) why("Safety", sprintf("%d kind(s) of critical finding: blocked", counts[["critical"]]))
  if (counts[["high"]]) why("Safety", sprintf("-%d for %d kind(s) of high finding", 12 * counts[["high"]], counts[["high"]]))
  if (counts[["medium"]]) why("Safety", sprintf("-%d for %d kind(s) of medium finding", 4 * counts[["medium"]], counts[["medium"]]))
  if (is.null(scan) && nzchar(item$code_repo)) { safety <- min(safety, 40); why("Safety", "Code could not be downloaded and scanned") }

  # Trust
  trust <- switch(item$tier, anthropic = 85, `official-listed` = 60, approved = 70, 30)
  why("Trust", switch(item$tier, anthropic = "Written by Anthropic and in an official Anthropic repository (+85)",
      `official-listed` = "Listed in Anthropic's official plugin directory, written by a third party (+60)",
      approved = "Approved by your team (+70)", "Found by discovery: not vetted (base 30)"))
  if (identical(rep$owner_kind, "organization")) { trust <- trust + 5; why("Trust", "Owned by an organisation (+5)") }
  age <- days_since(rep$created)
  if (!is.na(age) && age > 365) { trust <- trust + 10; why("Trust", "Repository older than a year (+10)") }
  if (!is.na(age) && age < 90) { trust <- trust - 20; why("Trust", "Repository younger than 90 days (-20)") }
  if (nzchar(rep$license %||% "")) { trust <- trust + 5; why("Trust", paste0("Licence ", rep$license, " (+5)")) }
  trust <- clamp(trust)

  # Security (OpenSSF Scorecard)
  sec <- if (!is.null(rep$scorecard) && !is.na(rep$scorecard$score)) clamp(rep$scorecard$score * 10) else NA
  if (is.na(sec)) why("Security", "No OpenSSF Scorecard published for this repository (shown as unknown, counted as 50)")
  else why("Security", sprintf("OpenSSF Scorecard %.1f/10 (%s, %s)", rep$scorecard$score, rep$scorecard$from, rep$scorecard$date))

  # Activity
  push <- days_since(rep$pushed)
  act <- if (is.na(push)) NA else if (push <= 90) 100 else if (push <= 180) 75 else if (push <= 365) 45 else 15
  if (!is.na(act)) why("Activity", sprintf("Last change %d days ago", round(push)))
  if (!is.na(rep$committers %|na|% NA) && rep$committers >= 5) { act <- min(100, (act %|na|% 50) + 10); why("Activity", sprintf("%d people have committed (+10)", rep$committers)) }

  # Popularity (low weight: can be manipulated)
  pop <- NA
  if (!is.na(rep$stars %|na|% NA) || !is.na(item$installs)) {
    pop <- clamp(12 * log10(1 + (rep$stars %|na|% 0)) + 8 * log10(1 + (item$installs %|na|% 0)))
    why("Popularity", sprintf("%s stars, %s installs (low weight: these can be inflated)",
                              format(rep$stars %|na|% 0, big.mark = ","), if (is.na(item$installs)) "unknown" else format(item$installs, big.mark = ",")))
  }

  # Team feedback
  fb <- feedback_summary(item$id, feedback)
  team <- if (fb$n) clamp(fb$avg * 20) else NA
  if (fb$n) why("Team", sprintf("Your team rated it %.1f/5 (%d rating(s))", fb$avg, fb$n))

  fitv <- fit %|na|% 0
  if (length(matched)) why("Fit", paste("Matches:", paste(matched, collapse = ", ")))
  w <- c(safety = .30, trust = .20, security = .12, activity = .13, fit = .17, popularity = .03, team = .05)
  v <- c(safety = safety, trust = trust, security = sec %|na|% 50, activity = act %|na|% 50, fit = fitv,
         popularity = pop %|na|% 30, team = team %|na|% 50)
  overall <- clamp(sum(w * v))

  reg <- register_entry(item$id, ws)
  verdict <- if (counts[["critical"]] > 0) "Blocked"
             else if (!is.null(reg) && identical(reg$decision, "rejected")) "Rejected"
             else if (!is.null(reg) && identical(reg$decision, "approved") && identical(reg$sha, item$sha)) "Approved"
             else if (!is.null(reg) && identical(reg$decision, "approved")) "Changed since approval"
             else "Needs review"
  if (verdict == "Blocked") overall <- min(overall, 10)

  list(item = item, verdict = verdict, overall = overall,
       scores = list(fit = fitv, safety = safety, trust = trust, security = sec, activity = act, popularity = pop, team = team),
       counts = counts, findings = findings, flags = flags, reasons = reasons, reputation = rep,
       domains = scan$domains %||% character(), other_domains = scan$other_domains %||% character(),
       files = scan$files %||% character(), preview = preview, feedback = fb, assessed = now_iso())
}

# ---------------------------------------------------------------- update checks for approved items
current_sha_for <- function(e) {
  mrepo <- e$marketplace_repo %||% ""
  if (nzchar(mrepo) && !identical(mrepo, e$code_repo)) {   # third-party plugin: the marketplace decides the pinned commit
    sn <- snapshot_repo(mrepo); if (!sn$ok) return(NA_character_)
    it <- Filter(function(i) identical(i$id, e$id), parse_marketplace_repo(mrepo, sn))
    if (length(it) && nzchar(it[[1]]$sha)) return(it[[1]]$sha)
  }
  if (nzchar(mrepo) && identical(mrepo, e$code_repo)) return(resolve_sha(mrepo))
  resolve_sha(e$code_repo)
}

file_hashes <- function(dir) {
  f <- list.files(dir, recursive = TRUE, all.files = TRUE, no.. = TRUE)
  setNames(unname(tools::md5sum(file.path(dir, f))), f)
}

check_updates <- function(ws = NULL, progress = function(...) NULL) {
  reg <- Filter(function(e) identical(e$decision, "approved"), read_register(ws))
  lapply(seq_along(reg), function(i) {
    e <- reg[[i]]; progress(i / max(1, length(reg)), e$name)
    now <- current_sha_for(e)
    res <- list(id = e$id, name = e$name, approved_sha = e$sha, current_sha = now, status = "unchanged", changed_files = character())
    if (is.na(now)) { res$status <- "could not check"; return(res) }
    if (!identical(now, e$sha)) {
      res$status <- "CHANGED - review again"
      a <- snapshot_repo(e$code_repo, e$sha); b <- snapshot_repo(e$code_repo, now)
      if (a$ok && b$ok) {
        ha <- file_hashes(file.path(a$dir, e$code_path %||% "")); hb <- file_hashes(file.path(b$dir, e$code_path %||% ""))
        all <- union(names(ha), names(hb))
        res$changed_files <- all[is.na(ha[all]) | is.na(hb[all]) | ha[all] != hb[all]]
        if (!length(res$changed_files)) res$status <- "new commit, but this item's files are identical"
      }
    }
    res
  })
}

# ---------------------------------------------------------------- linking into a repository for Claude Code
lock_path <- function(repo) file.path(repo, ".claude", "atera-skills.lock.json")
read_lock <- function(repo) read_json_list(lock_path(repo))
write_lock <- function(repo, x) { dir.create(dirname(lock_path(repo)), recursive = TRUE, showWarnings = FALSE); write_json_list(x, lock_path(repo)) }

read_settings_json <- function(repo) {
  f <- file.path(repo, ".claude", "settings.json")
  if (!file.exists(f)) return(structure(list(), names = character()))
  x <- jsonlite::fromJSON(f, simplifyVector = FALSE)
  if (!is.list(x)) stop(".claude/settings.json is not a JSON object; fix it by hand first.")
  if (is.null(names(x))) x <- structure(list(), names = character())
  x
}
write_settings_json <- function(repo, x) {
  dir.create(file.path(repo, ".claude"), showWarnings = FALSE)
  txt <- jsonlite::toJSON(x, auto_unbox = TRUE, pretty = TRUE, null = "null", digits = NA)
  writeLines(txt, file.path(repo, ".claude", "settings.json"))
}

link_item <- function(repo, e) {
  if (!identical(e$decision, "approved")) stop("Only approved items can be linked.")
  lock <- Filter(function(l) !identical(l$id, e$id), read_lock(repo))
  entry <- list(id = e$id, kind = e$kind, name = e$name, code_repo = e$code_repo, code_path = e$code_path %||% "",
                sha = e$sha, marketplace = e$marketplace %||% "", linked = now_iso(), approved_by = e$reviewer, added_marketplace = FALSE)
  if (identical(e$kind, "skill")) {
    sn <- snapshot_repo(e$code_repo, e$sha); if (!sn$ok) stop(sn$msg)
    src <- file.path(sn$dir, e$code_path %||% "")
    if (!file.exists(file.path(src, "SKILL.md"))) stop("SKILL.md not found in the approved commit.")
    nm <- gsub("[^A-Za-z0-9_.-]", "-", e$name)
    dest <- file.path(repo, ".claude", "skills", nm)
    if (dir.exists(dest) && !any(vapply(read_lock(repo), function(l) identical(l$path, file.path(".claude", "skills", nm)), TRUE)))
      stop("A skill folder with that name already exists and was not added by this app: ", dest)
    unlink(dest, recursive = TRUE); dir.create(dest, recursive = TRUE)
    file.copy(list.files(src, full.names = TRUE, all.files = TRUE, no.. = TRUE), dest, recursive = TRUE)
    entry$path <- file.path(".claude", "skills", nm)
  } else {
    mk <- e$marketplace %||% ""; if (!nzchar(mk)) stop("This plugin has no marketplace name.")
    s <- read_settings_json(repo)
    if (!identical(mk, "claude-plugins-official")) {
      ekm <- s$extraKnownMarketplaces %||% structure(list(), names = character())
      if (is.null(ekm[[mk]])) { ekm[[mk]] <- list(source = list(source = "github", repo = e$marketplace_repo)); entry$added_marketplace <- TRUE }
      s$extraKnownMarketplaces <- ekm
    }
    ep <- s$enabledPlugins %||% structure(list(), names = character())
    ep[[paste0(e$name, "@", mk)]] <- TRUE
    s$enabledPlugins <- ep
    write_settings_json(repo, s)
    entry$path <- ".claude/settings.json"
    entry$note <- "Plugins follow the marketplace; use 'Check for updates' to see changes since approval."
  }
  write_lock(repo, c(lock, list(entry)))
  invisible(entry)
}

unlink_item <- function(repo, id) {
  lock <- read_lock(repo); hit <- Filter(function(l) identical(l$id, id), lock)
  if (!length(hit)) stop("Not linked by this app.")
  l <- hit[[1]]
  if (identical(l$kind, "skill")) unlink(file.path(repo, l$path), recursive = TRUE)
  else {
    s <- read_settings_json(repo); key <- paste0(l$name, "@", l$marketplace)
    s$enabledPlugins[[key]] <- NULL
    still <- any(endsWith(names(s$enabledPlugins %||% list()), paste0("@", l$marketplace)))
    if (isTRUE(l$added_marketplace) && !still) s$extraKnownMarketplaces[[l$marketplace]] <- NULL
    for (k in c("enabledPlugins", "extraKnownMarketplaces")) if (!is.null(s[[k]]) && !length(s[[k]])) s[[k]] <- structure(list(), names = character())
    write_settings_json(repo, s)
  }
  write_lock(repo, Filter(function(x) !identical(x$id, id), lock))
  invisible(TRUE)
}

commit_claude_folder <- function(repo, s, message) {
  apply_repo_settings(repo, s)
  git(c("add", "--", ".claude"), wd = repo)
  git(c("commit", "-m", message, "--", ".claude"), wd = repo)
}
