# R/shorts_studio.R
# ------------------------------------------------------------------
# Runs the open-source "shorts-studio-skills" pack (github.com/fahniazz/shorts-studio-skills,
# MIT) through Claude Code in non-interactive mode:
#     claude -p "/<skill> <brief>" --output-format stream-json ...
# Rendering is local (Remotion + ffmpeg) and free. Claude Code itself uses your Claude plan's
# usage limits, or, if you choose "API key", is billed to ANTHROPIC_API_KEY with a hard
# --max-budget-usd cap. The skills can optionally use ElevenLabs (ELEVENLABS_API_KEY).
# ------------------------------------------------------------------

SS_REPO <- "https://github.com/fahniazz/shorts-studio-skills.git"

SS_SKILLS <- c(
  "Cartoon 3D story short (55-70 s, 9:16)" = "cartoon-3d-short",
  "Word-synced captions clip" = "captions",
  "Minecraft short script" = "minecraft-shorts",
  "Minecraft story video (2:15)" = "minecraft-story"
)

home_dir <- function() {
  h <- Sys.getenv("USERPROFILE")
  if (!nzchar(h)) h <- Sys.getenv("HOME")
  normalizePath(h, mustWork = FALSE)
}

claude_skills_dir <- function() file.path(home_dir(), ".claude", "skills")

ss_tools_status <- function() {
  w <- function(x) unname(Sys.which(x))
  list(claude = w("claude"), node = w("node"), npx = w("npx"), git = w("git"),
       python = python_bin(), ffmpeg = ffmpeg_bin())
}

ss_skills_installed <- function() {
  vapply(SS_SKILLS, function(s) file.exists(file.path(claude_skills_dir(), s, "SKILL.md")), logical(1))
}

ss_install_commands <- function(dest) {
  c(sprintf("git clone %s \"%s\"", SS_REPO, dest),
    sprintf("cd \"%s\"", dest),
    "node install.mjs claude")
}

# A command line program on Windows may be a .cmd shim that needs cmd.exe
cmd_wrap <- function(bin, args) {
  if (is_windows() && grepl("\\.(cmd|bat)$", tolower(bin))) list(bin = "cmd.exe", args = c("/c", bin, args))
  else list(bin = bin, args = args)
}

SS_ALLOWED_TOOLS <- paste(
  "Read", "Write", "Edit", "Glob", "Grep",
  "Bash(npx *)", "Bash(npm *)", "Bash(node *)", "Bash(ffmpeg *)", "Bash(ffprobe *)",
  "Bash(python *)", "Bash(python3 *)", "Bash(py *)", "Bash(pip *)", "Bash(mkdir *)", "Bash(ls *)",
  sep = ",")

ss_prompt <- function(skill, brief) {
  paste0("/", skill, " ", trimws(brief), "\n\n",
         "You are running unattended from the AI Test Bench app. Do not ask questions: choose sensible ",
         "defaults and keep going. Work only inside the current folder. Keep the story, characters and ",
         "voice original. When the video is rendered, copy the final MP4 into ./final/ and end your reply ",
         "with the line FINAL: <relative path to the mp4>.")
}

build_claude_args <- function(skill, brief, auth = "subscription", max_budget = 2, model = "",
                              allowed_tools = SS_ALLOWED_TOOLS, no_prompts = TRUE) {
  a <- c("-p", ss_prompt(skill, brief), "--output-format", "stream-json", "--verbose",
         "--permission-mode", "acceptEdits", "--allowedTools", allowed_tools)
  if (isTRUE(no_prompts)) a <- c(a, "--permission-prompts", "none")
  if (identical(auth, "api")) a <- c(a, "--max-budget-usd", sprintf("%.2f", max_budget))
  if (nzchar(model)) a <- c(a, "--model", model)
  a
}

# Pure: read a stream-json log. Returns list(result, is_error, cost, last_activity)
parse_claude_stream <- function(lines) {
  res <- list(result = "", is_error = NA, cost = NA_real_, last_activity = "")
  for (ln in lines) {
    if (!startsWith(trimws(ln), "{")) next
    ev <- tryCatch(jsonlite::fromJSON(ln, simplifyVector = FALSE), error = function(e) NULL)
    if (is.null(ev)) next
    if (identical(ev$type, "result")) {
      res$result <- ev$result %||% ""
      res$is_error <- isTRUE(ev$is_error)
      res$cost <- as.numeric(ev$total_cost_usd %||% NA)
    } else if (identical(ev$type, "assistant")) {
      for (b in ev$message$content %||% list()) {
        if (identical(b$type, "tool_use")) {
          cmd <- b$input$command %||% b$input$file_path %||% ""
          res$last_activity <- substr(paste(b$name, cmd), 1, 140)
        } else if (identical(b$type, "text") && nzchar(b$text %||% "")) {
          res$last_activity <- substr(gsub("\\s+", " ", b$text), 1, 140)
        }
      }
    }
  }
  res
}

# Newest, largest mp4 written in the work folder since `since`
find_new_mp4 <- function(dir, since, final_hint = "") {
  if (nzchar(final_hint)) {
    p <- file.path(dir, trimws(final_hint))
    if (file.exists(p)) return(normalizePath(p))
  }
  f <- list.files(dir, pattern = "\\.mp4$", recursive = TRUE, full.names = TRUE)
  f <- f[!grepl("node_modules", f, fixed = TRUE)]
  if (length(f) == 0) return("")
  info <- file.info(f)
  f <- f[info$mtime >= since - 1]
  if (length(f) == 0) return("")
  info <- file.info(f)
  in_final <- grepl("[/\\\\]final[/\\\\]", f)
  f[order(-in_final, -as.numeric(info$mtime), -info$size)][1]
}
