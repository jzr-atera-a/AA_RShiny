# tests/test_ai_group.R - 27 Dec 2026 (1.21.0): the AI group's animated diagrams are valid and the pages build.
suppressMessages({ library(shiny); library(shinydashboard) })
suppressMessages(source("global.R")); for (f in list.files("modules", pattern = "\\.R$", full.names = TRUE)) suppressMessages(source(f))
ok <- 0; bad <- 0; check <- function(x, what) { if (isTRUE(x)) ok <<- ok + 1 else { bad <<- bad + 1; cat("FAIL:", what, "\n") } }
check(length(AI_DIAGRAMS$ml) == 8 && length(AI_DIAGRAMS$rl) == 7 && length(AI_DIAGRAMS$ag) == 9, "8 ML, 7 RL and 9 agent diagrams")
for (k in names(AI_DIAGRAMS)) for (i in seq_along(AI_DIAGRAMS[[k]])) { d <- AI_DIAGRAMS[[k]][[i]]; p <- ai_flow_check(d$spec)
  check(!length(p), sprintf("%s %d '%s' valid: %s", k, i, d$spec$title, paste(p, collapse = "; ")))
  check(length(d$spec$steps) >= 4, sprintf("%s %d has at least 4 animated steps", k, i)); check(nzchar(d$intro), sprintf("%s %d has an introduction", k, i))
  ek <- vapply(d$spec$edges, function(e) paste0(e$from, ">", e$to), ""); used <- unique(unlist(lapply(d$spec$steps, function(s) as.character(s$edges))))
  check(length(used) >= 0.6 * length(ek), sprintf("%s %d: steps animate most links (%d of %d)", k, i, length(used), length(ek))) }
ids <- unlist(lapply(AI_DIAGRAMS, function(D) vapply(D, function(d) d$spec$title, ""))); check(!any(duplicated(ids)), "titles are unique")
h <- as.character(ai_ml_ui()); check(grepl("flow-host", h) && grepl("ml_lab-", h) && grepl("Architecture diagrams", h), "ML page: lab and diagrams")
h <- as.character(ai_rl_ui()); check(sum(gregexpr("flow-host", h)[[1]] > 0) == 7 && grepl("rl_lab-", h), "RL page renders its 7 diagrams and the lab")
h <- as.character(ai_agents_ui()); check(sum(gregexpr("class=\"flow-host", h)[[1]] > 0) == 9 && grepl("Investor office", h) && grepl("technical analysis recognition", h, ignore.case = TRUE), "AI Agents page: 9 diagrams, 3 architectures")
check(all(c("ai_ml", "ai_rl", "ai_agents") %in% app_registry$section_id) && app_tab_target("desk_h") == "ai_ml" && app_tab_target("ai_rl_lab") == "ai_rl", "registry points to the AI group")
td <- paste(deparse(body(trading_desk_ui)), collapse = ""); check(!grepl("rl_lab_ui|ml_lab_ui", td), "ML and RL no longer duplicated in the Trading Desk")
check(file.exists("www/js/ai_flow.js") && file.exists("www/css/ai_flow.css"), "engine files present")
cat(sprintf("test_ai_group: %d passed, %d failed\n", ok, bad)); if (bad > 0) quit(status = 1)
