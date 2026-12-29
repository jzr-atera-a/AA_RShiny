# global.R - LAT Assignment Coach: write your Unit 1-3 answers yourself and get criteria-based feedback (never text) from Claude.
suppressPackageStartupMessages({ library(shiny); library(shinydashboard) })
for (f in c("R/claude.R", "R/briefs.R", "R/feedback.R", "R/store.R", "R/checks.R", "R/workspace.R", "modules/ui_parts.R", "modules/server_question.R", "modules/server_unit.R", "R/taskfb.R", "R/txtstore.R", "modules/task_ui.R", "modules/server_task.R")) source(f, local = FALSE)
APP_VERSION <- "1.2.0"
CLAUDE_MODELS <- c("Claude Sonnet 5.6 (balanced, default)" = "claude-sonnet-5-6", "Claude Opus 5.6 (most thorough)" = "claude-opus-5-6", "Claude Haiku 5.5 (fastest)" = "claude-haiku-5-5")
CLAUDE_MODEL_DEFAULT <- if (Sys.getenv("CLAUDE_MODEL", "") %in% CLAUDE_MODELS) Sys.getenv("CLAUDE_MODEL") else "claude-sonnet-5-6"
MODEL_NAME <- function(m) { n <- names(CLAUDE_MODELS)[CLAUDE_MODELS == m]; if (length(n)) sub(" \\(.*", "", n) else m }
