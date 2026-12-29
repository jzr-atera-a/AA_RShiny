# modules/mod_coach.R — Approach Coach (10.0): explain your approach to any LeetCode 150 problem in the UMPIRE
# structure (Understand, Match, Plan, Implement, Review, Evaluate) against a timer. The coach checks the structure,
# whether you named the problem's reference pattern, and whether your stated Big-O matches the reference complexity.
# Ported from AgentForge Academy's Interview Studio. Attempts go to coach_attempts.

UMPIRE <- c(understand = "Understand", match = "Match", plan = "Plan", implement = "Implement", review = "Review", evaluate = "Evaluate")
UMP_CUES <- list(understand = c("input", "output", "return", "constraint", "edge", "empty", "duplicate", "negative", "assume", "clarify", "sorted", "size", "n =", "n <=", "up to", "at most"),
  plan = c("first", "then", "step", "1.", "2.", "for each", "loop", "iterate", "while", "finally", "after that"),
  implement = c("def ", " = ", "append", "return", "push", "pop", "dict", "set(", "list", "heap", "queue", "index", "pointer", "variable", "counter"),
  review = c("test", "dry run", "dry-run", "trace", "example", "check", "verify", "walk through", "edge case", "corner case"))
FAM_WORDS <- list("Array / String" = c("array", "index", "in place", "pointer", "greedy"), "Two Pointers" = c("two pointer", "two-pointer", "left and right", "pointers"),
  "Sliding Window" = c("sliding window", "window"), "Matrix" = c("matrix", "row", "column", "layer", "transpose"), "Hashmap" = c("hash", "map", "dict", "set", "counter"),
  "Intervals" = c("interval", "overlap", "merge", "sort by start"), "Stack" = c("stack", "monotonic"), "Linked List" = c("linked list", "dummy", "fast", "slow", "pointer"),
  "Binary Tree General" = c("dfs", "recurs", "tree", "post-order", "preorder"), "Binary Tree BFS" = c("bfs", "queue", "level"), "Binary Search Tree" = c("bst", "in-order", "inorder", "bound"),
  "Graph General" = c("dfs", "graph", "visited", "union", "adjacen"), "Graph BFS" = c("bfs", "queue", "shortest", "level"), "Trie" = c("trie", "prefix tree", "prefix"),
  "Backtracking" = c("backtrack", "recurs", "choose", "explore", "prune"), "Divide & Conquer" = c("divide", "merge", "split", "half", "conquer"),
  "Kadane's Algorithm" = c("kadane", "running", "current sum", "max ending"), "Binary Search" = c("binary search", "bisect", "lo", "hi", "mid"), "Heap" = c("heap", "priority queue", "heapq"),
  "Bit Manipulation" = c("xor", "bit", "mask", "shift"), "Math" = c("math", "formula", "modulo", "digit", "gcd"), "1D DP" = c("dp", "dynamic programming", "memo", "tabulat", "dp["),
  "Multidimensional DP" = c("dp", "dynamic programming", "table", "dp[i][j]", "2d"))
UMP_TEMPLATE <- "Understand: input is ..., output is ...; constraints n <= ...; edge cases: empty, duplicates, ...\nMatch: this is a ... problem (pattern: ...)\nPlan:\n1. ...\n2. ...\n3. ...\nImplement: data structures ..., key variables ...\nReview: dry run on the example ...; edge case ...\nEvaluate: O(...) time, O(...) space\n"

norm_o <- function(x) { x <- tolower(x); x <- gsub("\u00B2", "^2", x); x <- gsub("\u00B3", "^3", x); x <- gsub("\u207F", "^n", x); x <- gsub("[\u00B7\u00D7*]", "", x); x <- gsub("\\s+", "", x); gsub("log\\(([a-z])\\)", "log\\1", x) }
extract_os <- function(txt) { m <- regmatches(txt, gregexpr("O\\([^()]*(\\([^()]*\\)[^()]*)*\\)", txt))[[1]]; unique(m) }

coach_score <- function(txt, p) { t_all <- tolower(txt %||% ""); words <- length(strsplit(trimws(t_all), "\\s+")[[1]])
  # 11.0: keywords only count inside real sentences (5+ words, not one word repeated), so a list of buzzwords scores low
  segs <- trimws(unlist(strsplit(t_all, "[.!?;\n]+"))); nw <- vapply(strsplit(segs, "\\s+"), function(w) length(w[nzchar(w)]), 1L)
  uq <- vapply(strsplit(segs, "\\s+"), function(w) { w <- w[nzchar(w)]; if (!length(w)) 0 else length(unique(w)) / length(w) }, 1)
  ok_seg <- nw >= 5 & uq >= 0.6; t <- paste(segs[ok_seg], collapse = ". ")
  prose <- if (words) sum(nw[ok_seg]) / words else 0
  cue <- function(k) min(2, sum(vapply(UMP_CUES[[k]], function(c) grepl(c, t, fixed = TRUE), TRUE)))
  pat_words <- setdiff(unique(strsplit(tolower(gsub("[^A-Za-z ]", " ", p$pattern %||% "")), "\\s+")[[1]]), c("", "the", "and", "with", "from", "into", "for", "of", "a", "an", "by", "on", "in"))
  pat_words <- pat_words[nchar(pat_words) >= 4]; fam <- FAM_WORDS[[p$family]] %||% character(0)
  hit_ref <- any(vapply(c(fam, pat_words), function(w) grepl(w, t, fixed = TRUE), TRUE)); hit_any <- any(vapply(unique(unlist(FAM_WORDS)), function(w) grepl(w, t, fixed = TRUE), TRUE))
  ref_o <- extract_os(p$complexity %||% ""); user_o <- extract_os(txt %||% "")
  o_match <- length(ref_o) && length(user_o) && norm_o(ref_o[1]) %in% vapply(user_o, norm_o, "")
  s <- c(understand = cue("understand"), match = if (hit_ref) 2 else if (hit_any) 1 else 0, plan = cue("plan"), implement = cue("implement"), review = cue("review"), evaluate = if (o_match) 2 else if (length(user_o)) 1 else 0)
  thin <- prose < 0.5 || sum(ok_seg) < 3
  if (thin) s[] <- pmin(s, 1)
  list(s = s, total = round(100 * sum(s) / 12), words = words, thin = thin, prose = prose, ref_o = if (length(ref_o)) ref_o[1] else p$complexity, user_o = user_o, o_match = o_match, hit_ref = hit_ref) }

coach_ui <- function(id) { ns <- NS(id)
  grp <- split(LC_DF$problem_id, LC_DF$family); choices <- lapply(grp, function(ids) setNames(ids, vapply(ids, function(i) sprintf("%d. %s (%s)", LC150$problems[[i]]$num, LC150$problems[[i]]$title, LC150$problems[[i]]$difficulty), "")))
  tagList(topic_hero("\U0001F5E3\uFE0F", "Approach Coach", "Interviewers grade how you think before how you type. Explain your approach to any LeetCode 150 problem in the UMPIRE structure against the clock. The coach checks the structure, whether you named the right pattern, and whether your Big-O matches the reference solution.",
                     c("150 problems", "UMPIRE structure", "Pattern check", "Big-O check against the reference", "Timer")),
    fluidRow(
      box(title = "Problem and timer", status = "primary", solidHeader = TRUE, width = 5,
        selectInput(ns("pid"), "Problem", choices, LC_DF$problem_id[1]), actionButton(ns("rand"), "\U0001F3B2 Random unsolved problem", class = "btn-dsa-outline"), uiOutput(ns("stmt")),
        fluidRow(column(6, selectInput(ns("mins"), "Time limit", c("3 minutes" = 180, "5 minutes" = 300, "8 minutes" = 480), 300)),
                 column(6, tags$div(class = "coach-clock", tags$span(id = ns("clock"), "05:00")), tags$button(class = "btn btn-dsa btn-sm", onclick = sprintf("dsaTimerStart('%s', document.getElementById('%s').value)", ns("clock"), ns("mins")), "Start timer")))),
      box(title = "Your approach (say it, then type it)", status = "success", solidHeader = TRUE, width = 7,
        textAreaInput(ns("ans"), NULL, "", width = "100%", height = "260px", placeholder = "Understand \u2192 Match \u2192 Plan \u2192 Implement \u2192 Review \u2192 Evaluate"),
        tags$div(class = "stepper-btns", actionButton(ns("tpl"), "Insert UMPIRE template", class = "btn-dsa-outline"), actionButton(ns("score"), "Score my approach", class = "btn-dsa")), uiOutput(ns("res")))),
    fluidRow(box(title = "Your coaching history", status = "info", solidHeader = TRUE, width = 12, uiOutput(ns("hist")))))
}

coach_server <- function(id, progress = NULL, bus = NULL) moduleServer(id, function(input, output, session) {
  tick <- reactiveVal(0); last <- reactiveVal(NULL)
  observeEvent(input$rand, { s <- lc_status(); ids <- s$problem_id[!s$done]; if (!length(ids)) ids <- s$problem_id; updateSelectInput(session, "pid", selected = sample(ids, 1)) })
  observeEvent(input$tpl, updateTextAreaInput(session, "ans", value = paste0(UMP_TEMPLATE, input$ans %||% "")))
  observeEvent(input$pid, last(NULL))
  output$stmt <- renderUI({ p <- LC150$problems[[input$pid]]; req(p); md <- function(x) { x <- htmltools::htmlEscape(x); x <- gsub("\\*\\*([^*]+)\\*\\*", "<b>\\1</b>", x); gsub("`([^`]+)`", "<code>\\1</code>", x) }
    ex <- p$examples[[1]]
    tags$div(class = "coach-stmt", tags$p(HTML(md(p$statement))), if (!is.null(ex)) tags$p(class = "hint", HTML(sprintf("Example: input <code>%s</code> \u2192 <code>%s</code>", htmltools::htmlEscape(jsonlite::toJSON(ex$args, auto_unbox = TRUE)), htmltools::htmlEscape(jsonlite::toJSON(ex$expected, auto_unbox = TRUE))))),
             tags$p(class = "hint", sprintf("%s \u00B7 %s", p$family, p$difficulty))) })
  observeEvent(input$score, { p <- LC150$problems[[input$pid]]; req(p); txt <- input$ans %||% ""
    if (nchar(trimws(txt)) < 30) { showNotification("Write a fuller approach first.", type = "warning"); return() }
    sc <- coach_score(txt, p); last(list(sc = sc, p = p))
    db_insert("coach_attempts", list(ts = now_ts(), day = today(), problem_id = p$id, family = p$family, seconds = NA_real_, answer = txt, scores = paste(names(sc$s), sc$s, sep = "=", collapse = ";"), total = sc$total, complexity_match = as.integer(sc$o_match)))
    tick(tick() + 1) })
  output$res <- renderUI({ L <- last(); req(L); sc <- L$sc; p <- L$p
    tips <- c(if (isTRUE(sc$thin)) "<b>Write sentences, not keywords.</b> Only words inside full sentences (five words or more) count, so each section was capped at 1 of 2. Explain what you would say to the interviewer.",
              if (sc$s[["understand"]] < 2) "<b>Understand</b>: restate input and output, the constraints, and two edge cases.",
              if (sc$s[["match"]] < 2) sprintf("<b>Match</b>: name the pattern. This problem's family is <i>%s</i>.", p$family),
              if (sc$s[["plan"]] < 2) "<b>Plan</b>: give numbered steps before any code.", if (sc$s[["implement"]] < 2) "<b>Implement</b>: name the data structures and key variables.",
              if (sc$s[["review"]] < 2) "<b>Review</b>: dry-run the example and one edge case.",
              if (!sc$o_match) sprintf("<b>Evaluate</b>: state time and space. %s", if (length(sc$user_o)) sprintf("You said %s; the reference solution is %s.", paste(sc$user_o, collapse = ", "), htmltools::htmlEscape(sc$ref_o)) else "No O(\u2026) found."))
    tagList(kpi_row(kpi(paste0(sc$total, "%"), "approach score", COL$pri), kpi(if (sc$hit_ref) "\u2714 named" else "\u2718 not named", "reference pattern", if (sc$hit_ref) COL$ok else COL$err),
                    kpi(if (sc$o_match) "\u2714 matches" else "\u2718 check", sprintf("Big-O vs %s", sc$ref_o), if (sc$o_match) COL$ok else COL$warn), kpi(sc$words, "words", COL$acc)),
      plotlyOutput(session$ns("radar"), height = "260px"), if (length(tips)) callout(paste(tips, collapse = "<br>"), "tip") else callout("A complete UMPIRE answer with the right pattern and complexity.", "success"),
      tags$details(class = "coach-ref", tags$summary("Show the reference approach"), tags$p(tags$b("Pattern: "), p$pattern), tags$p(tags$b("Complexity: "), p$complexity), tags$ol(lapply(p$principles %||% p$hints, tags$li))),
      tags$p(class = "hint", "The coach checks structure, the pattern name and the Big-O. It cannot tell whether every step is correct: open the problem in LeetCode 150 and submit code for that.")) })
  output$radar <- renderPlotly({ L <- last(); req(L); v <- L$sc$s; th <- unname(UMPIRE)
    plot_ly(type = "scatterpolar", r = c(v, v[1]), theta = c(th, th[1]), fill = "toself", line = list(color = COL$pri)) %>% layout(polar = list(radialaxis = list(range = c(0, 2), dtick = 1)), showlegend = FALSE, margin = list(l = 40, r = 40, t = 20, b = 20)) })
  output$hist <- renderUI({ tick(); bus$db_tick; d <- mem_tbl("coach_attempts"); if (!nrow(d)) return(hint("No attempts yet. Every scored approach is saved with the rest of your progress."))
    d <- d[order(d$id, decreasing = TRUE), ]; d <- head(d, 15)
    cplx_table(data.frame(When = d$ts, Problem = vapply(d$problem_id, function(i) LC150$problems[[i]]$title %||% i, ""), Family = d$family, Score = paste0(round(d$total), "%"), `Big-O matched` = ifelse(d$complexity_match == 1, "\u2714", "\u2718"), check.names = FALSE, stringsAsFactors = FALSE)) })
})
