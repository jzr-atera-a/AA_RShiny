# tests/test_claude_code.R - the Shorts Studio runner end to end, with a stand-in `claude`
# command that behaves like Claude Code's print mode (stream-json). Unix shells only.
# Rscript tests/test_claude_code.R
source(if (file.exists("tests/helpers.R")) "tests/helpers.R" else "helpers.R")
if (is_windows()) { cat("skipped on Windows (the stand-in is a shell script)\n"); quit(status = 0) }

bin <- file.path(tempdir(), "fakebin"); dir.create(bin, showWarnings = FALSE)
writeLines(c(
  "#!/bin/sh",
  'echo "$@" > args.txt',
  'echo "KEY=${ANTHROPIC_API_KEY:-unset}" > env.txt',
  'echo \'{"type":"system","subtype":"init"}\'',
  'sleep 1',
  'echo \'{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"npx remotion render"}}]}}\'',
  'sleep 4',
  'case "$*" in *FAILME*) echo \'{"type":"result","is_error":true,"result":"Remotion is not installed","total_cost_usd":0.05}\'; exit 1;; esac',
  'mkdir -p final; printf MP4DATA > final/story.mp4',
  'echo \'{"type":"result","subtype":"success","is_error":false,"result":"Rendered. FINAL: final/story.mp4","total_cost_usd":0.37}\''
), file.path(bin, "claude"))
Sys.chmod(file.path(bin, "claude"), "755")
Sys.setenv(PATH = paste(bin, Sys.getenv("PATH"), sep = .Platform$path.sep))
check("stand-in claude is found on PATH", nzchar(ss_tools_status()$claude))

run_one <- function(auth, brief, key = "sk-test") {
  st <- make_state(keys = list(anthropic = key, openai = "", gemini = "", fal = "", elevenlabs = ""))
  procs <- new.env()
  work <- file.path(tempdir(), paste0("ss_", auth, "_", sample.int(1e5, 1)))
  id <- isolate(job_submit(st, "claude_code", "ss", spec = list(skill = "cartoon-3d-short", brief = brief, auth = auth,
         max_budget = 1.5, work_dir = work, timeout_min = 2), quote = quote_claude_code(auth, 1.5),
         provider = "anthropic", model = "claude-code", target = list(type = "claude_code"),
         keys_needed = if (auth == "api") "anthropic" else character()))
  details <- character()
  for (i in 1:60) {
    isolate(jobs_poll(st, procs)); j <- isolate(st$jobs[[id]])
    details <- c(details, j$detail)
    if (!j$status %in% ACTIVE_STATES) break
    Sys.sleep(0.5)
  }
  list(st = st, job = isolate(st$jobs[[id]]), work = work, details = details)
}

section("Claude plan (subscription)")
r <- run_one("subscription", "A shy robot learns to dance")
check("job done", r$job$status == "done")
check("MP4 copied into outputs", file.exists(r$job$result$path) && identical(readBin(r$job$result$path, "raw", 10), charToRaw("MP4DATA")))
check("API key withheld so Claude Code uses the plan login", identical(readLines(file.path(r$work, "env.txt")), "KEY=unset"))
args <- paste(readLines(file.path(r$work, "args.txt")), collapse = " ")
check("ran /cartoon-3d-short in print mode with stream-json", grepl("^-p /cartoon-3d-short A shy robot", args) && grepl("stream-json", args))
check("no budget flag on a plan", !grepl("max-budget-usd", args))
check("progress shows Claude Code's last tool", any(grepl("npx remotion render", r$details)))
check("ledger cost 0 on a plan; reported API-equivalent cost kept in the note",
      isolate(r$st$ledger$cost_usd) == 0 && grepl("0.370 API-equivalent", r$job$result$info))
check("result reaches the Shorts tab", identical(isolate(r$st$ss_last)$path, r$job$result$path))

section("API key with a cap")
r <- run_one("api", "A shy robot learns to dance")
check("key passed to Claude Code", identical(readLines(file.path(r$work, "env.txt")), "KEY=sk-test"))
check("hard cap sent", grepl("--max-budget-usd 1.50", paste(readLines(file.path(r$work, "args.txt")), collapse = " ")))
check("real reported cost logged ($0.37)", abs(isolate(r$st$ledger$cost_usd) - 0.37) < 1e-9)

section("Failure")
r <- run_one("subscription", "FAILME please")
check(sprintf("error surfaces readably (%s)", substr(r$job$error, 1, 60)), r$job$status == "error" && grepl("Remotion is not installed", r$job$error))
check("failed run costs nothing in the ledger", isolate(r$st$ledger$cost_usd) == 0)
unlink(list.files(OUT_DIR, pattern = "^shorts_studio_", full.names = TRUE)); unlink(file.path(PROJ_DIR, "autosave.json"))
finish()
