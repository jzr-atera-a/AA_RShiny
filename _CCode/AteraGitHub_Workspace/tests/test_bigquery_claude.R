# Tests for BigQuery (recorded API answers) and Claude Code (stand-in program). No network.
suppressMessages({ source("R/engine.R"); source("R/bigquery.R"); source("R/claude_code.R") })
ok <- 0; fail <- 0
check <- function(label, cond) { if (isTRUE(cond)) { ok <<- ok + 1; cat("PASS", label, "\n") } else { fail <<- fail + 1; cat("FAIL", label, "\n") } }
root <- tempfile("atera_bqcc_"); dir.create(root)
Sys.setenv(ATERA_STATE_DIR = file.path(root, "state"), HOME = file.path(root, "home"), USERPROFILE = file.path(root, "home"))
dir.create(file.path(root, "home"))

# ===================================================================== keys
keys <- file.path(root, "keys"); dir.create(keys)
jsonlite::write_json(list(type = "service_account", project_id = "atera-2", client_email = "bq-reader@atera-2.iam.gserviceaccount.com",
                          private_key = "-----BEGIN PRIVATE KEY-----\nSECRETSECRET\n-----END PRIVATE KEY-----\n"), file.path(keys, "atera-bq.json"), auto_unbox = TRUE)
writeLines('{"other": true}', file.path(keys, "notakey.json"))
k <- list_key_files(keys)
check("finds only service-account keys", nrow(k) == 1 && k$email == "bq-reader@atera-2.iam.gserviceaccount.com" && k$project == "atera-2")
check("never returns key contents", !any(grepl("SECRET|PRIVATE", unlist(k))))
ws <- file.path(root, "ws"); dir.create(ws)
invisible(file.copy(file.path(keys, "atera-bq.json"), file.path(ws, "bq.json")))
check("refuses a key inside the workspace", any(grepl("inside your code workspace", key_problems(file.path(ws, "bq.json"), ws))))
check("accepts a key in the keys folder", length(key_problems(file.path(keys, "atera-bq.json"), ws)) == 0)
check("rejects a non-key file", any(grepl("not a Google service-account key", key_problems(file.path(keys, "notakey.json"), ws))))

# ===================================================================== BigQuery API (mock)
calls <- list()
mock <- function(method, url, body, query) {
  calls[[length(calls) + 1]] <<- list(method = method, url = url, body = body, query = query)
  u <- sub("^https://bigquery.googleapis.com/bigquery/v2", "", url)
  if (u == "/projects/atera-2/datasets") return(list(status = 200L, data = list(datasets = list(
    list(datasetReference = list(datasetId = "business_strategy")), list(datasetReference = list(datasetId = "analytics"))))))
  if (u == "/projects/atera-2/datasets/business_strategy/tables") return(list(status = 200L, data = list(tables = list(
    list(tableReference = list(tableId = "funding_programmes"), type = "TABLE")))))
  if (u == "/projects/atera-2/datasets/business_strategy/tables/funding_programmes") return(list(status = 200L, data = list(
    numRows = "2", numBytes = "2097152", lastModifiedTime = "1766880000000",
    schema = list(fields = list(list(name = "name", type = "STRING"), list(name = "amount", type = "INTEGER"),
                                list(name = "open", type = "BOOLEAN"), list(name = "deadline", type = "TIMESTAMP"))))))
  if (u == "/projects/atera-2/datasets/business_strategy/tables/funding_programmes/data") return(list(status = 200L, data = list(rows = list(
    list(f = list(list(v = "Innovate UK"), list(v = "500000"), list(v = "true"), list(v = "1.7671104E9"))),
    list(f = list(list(v = "Horizon"), list(v = NULL), list(v = "false"), list(v = NULL)))))))
  if (u == "/projects/atera-2/queries") {
    sql <- body$query
    if (isTRUE(body$dryRun)) {
      big <- grepl("huge", sql); st <- if (grepl("^\\s*DELETE", sql, ignore.case = TRUE)) "DELETE" else "SELECT"
      return(list(status = 200L, data = list(totalBytesProcessed = if (big) "5368709120" else "1048576", statementType = st)))
    }
    if (grepl("slow", sql)) return(list(status = 200L, data = list(jobComplete = FALSE, jobReference = list(jobId = "job1", location = "EU"))))
    return(list(status = 200L, data = list(jobComplete = TRUE, totalRows = "1", totalBytesProcessed = "1048576", cacheHit = FALSE,
      schema = list(fields = list(list(name = "n", type = "INTEGER"))), rows = list(list(f = list(list(v = "42")))))))
  }
  if (u == "/projects/atera-2/queries/job1") return(list(status = 200L, data = list(jobComplete = TRUE, totalRows = "1",
      schema = list(fields = list(list(name = "n", type = "INTEGER"))), rows = list(list(f = list(list(v = "7")))))))
  list(status = 403L, data = list(error = list(message = "Access Denied")))
}
options(atera.bq_mock = mock)
check("connect in test mode", bq_connect(file.path(keys, "atera-bq.json"))$ok && bq_connected())
d <- bq_datasets("atera-2")
check("lists datasets", d$ok && identical(d$datasets, c("analytics", "business_strategy")))
check("permission error reported in words", !bq_datasets("other-project")$ok && grepl("Access Denied", bq_datasets("other-project")$msg))
t <- bq_tables("atera-2", "business_strategy")
check("tables with rows and size", t$ok && t$tables$Rows == 2 && t$tables$`Size (MB)` == 2)
pv <- bq_preview("atera-2", "business_strategy", "funding_programmes")
check("free preview uses tabledata (no query job)", pv$ok && grepl("/data$", calls[[length(calls)]]$url))
check("preview types converted", is.numeric(pv$data$amount) && pv$data$amount[1] == 5e5 && isTRUE(pv$data$open[1]) && is.na(pv$data$amount[2]) &&
        pv$data$deadline[1] == "2025-12-30 16:00:00")
e <- bq_estimate("atera-2", "SELECT 1")
check("estimate is a dry run", e$ok && e$bytes == 1048576 && isTRUE(calls[[length(calls)]]$body$dryRun))
r <- bq_run("atera-2", "SELECT 1", max_gb = 1)
check("query runs with a byte cap", r$ok && r$data$n == 42 && calls[[length(calls)]]$body$maximumBytesBilled == "1073741824")
check("stops a query above the limit before running", { n0 <- length(calls); x <- bq_run("atera-2", "SELECT huge", max_gb = 1)
  !x$ok && grepl("above your limit", x$msg) && length(calls) == n0 + 1 })
check("blocks DELETE unless allowed", !bq_run("atera-2", "DELETE FROM t WHERE 1=1")$ok && bq_run("atera-2", "DELETE FROM t WHERE 1=1", allow_changes = TRUE)$ok)
check("waits for a slow job", { x <- bq_run("atera-2", "SELECT slow"); x$ok && x$data$n == 7 })
check("fmt_bytes", fmt_bytes(5368709120) == "5.00 GB" && fmt_bytes(0) == "0.00 B")
options(atera.bq_mock = NULL); bq_disconnect()

# ===================================================================== Claude Code
check("slug from SSH remote", github_slug("git@github.com:atera-analytics/ops-app.git") == "atera-analytics/ops-app")
check("slug from alias remote", github_slug("git@github-atera:org/x") == "org/x")
u <- claude_web_url("Fix the login bug & add tests", "org/repo", "Default")
check("web URL has prompt, repository and environment", startsWith(u$url, "https://claude.ai/code?prompt=Fix%20the%20login%20bug%20%26%20add%20tests") &&
        grepl("&repositories=org%2Frepo", u$url) && grepl("&environment=Default", u$url) && !u$truncated)
long <- paste(rep("Please refactor this function carefully.", 400), collapse = " ")
u2 <- claude_web_url(long, "org/repo")
check("long prompt truncated, URL within limit, full text kept", u2$truncated && nchar(u2$url) <= MAX_URL + 200 && identical(u2$full_prompt, long) &&
        grepl("clipboard", utils::URLdecode(u2$url)))
pr <- build_prompt("Review this", "R/app.R", "x <- 1", "Plan only")
check("prompt includes file and selection", grepl("File: R/app.R", pr) && grepl("```\nx <- 1\n```", pr, fixed = TRUE))
gaps <- cloud_gaps(list(remote = "git@github.com:o/r.git", changes = 2, ahead = 1, upstream = TRUE))
check("warns about unpushed work for the web", length(gaps) == 2)
check("no remote = can't open on the web", any(grepl("no GitHub remote", cloud_gaps(list(remote = "", changes = 0, ahead = 0, upstream = FALSE)))))

Sys.setenv(ANTHROPIC_API_KEY = "sk-ant-api03-SHOULD-NOT-LEAK", ANTHROPIC_AUTH_TOKEN = "x", CLAUDE_CODE_USE_BEDROCK = "1")
e <- claude_env()
check("API-key variables removed from Claude Code's environment", !any(c("ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "CLAUDE_CODE_USE_BEDROCK") %in% names(e)))
check("git isolation passed to Claude Code", grepl("gitconfig$", e[["GIT_CONFIG_GLOBAL"]]) && e[["GIT_TERMINAL_PROMPT"]] == "0")
check("API-key variables detected for the warning", all(c("ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN") %in% api_key_vars_present()))

# stand-in `claude` program: prints stream-json and reports whether an API key reached it
fake <- file.path(root, "claude"); writeLines(c("#!/bin/sh",
  'if [ "$1" = "--version" ]; then echo "2.1.400 (Claude Code)"; exit 0; fi',
  'if [ "$1" = "auth" ]; then echo "Login method: Claude Max account"; echo "Email: x@y.z"; exit 0; fi',
  'KEY=${ANTHROPIC_API_KEY:-none}',
  'echo "{\\"type\\":\\"system\\",\\"subtype\\":\\"init\\",\\"model\\":\\"claude-opus-5-5\\",\\"apiKeySource\\":\\"none\\"}"',
  'echo "{\\"type\\":\\"assistant\\",\\"message\\":{\\"content\\":[{\\"type\\":\\"text\\",\\"text\\":\\"key=$KEY cwd=$(basename $PWD) mode=$7\\"},{\\"type\\":\\"tool_use\\",\\"name\\":\\"Read\\",\\"input\\":{\\"file_path\\":\\"a.R\\"}}]}}"',
  'echo "{\\"type\\":\\"result\\",\\"is_error\\":false,\\"duration_ms\\":3200,\\"num_turns\\":2}"'), fake)
Sys.chmod(fake, "755"); Sys.setenv(ATERA_CLAUDE = fake)
check("finds Claude Code", find_claude() == normalizePath(fake))
check("version read", grepl("2.1.400", claude_version()))
cs <- claude_status()
check("status: signed in with Claude account", cs$installed && cs$signed_in && !cs$api_in_use)
repo <- file.path(ws, "proj"); dir.create(repo)
pr <- claude_start(repo, "Explain", "plan"); pr$wait(10000)
lines <- claude_parse_lines(pr$read_all_output_lines())
check("runs in the repository with plan mode", any(grepl("cwd=proj mode=plan", lines)))
check("no API key reached Claude Code", any(grepl("key=none", lines)))
check("start line says Claude account", any(grepl("Claude account sign-in", lines)))
check("tool use and result summarised", any(grepl("^\\[tool\\] Read", lines)) && any(grepl("^\\[done\\] finished in 3 s, 2 turn", lines)))
check("API-key billing warning detected", any(grepl("WARNING", claude_parse_lines('{"type":"system","subtype":"init","model":"m","apiKeySource":"ANTHROPIC_API_KEY"}'))))
Sys.unsetenv(c("ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "CLAUDE_CODE_USE_BEDROCK", "ATERA_CLAUDE"))

cat(sprintf("\n%d passed, %d failed\n", ok, fail)); quit(status = fail > 0)
