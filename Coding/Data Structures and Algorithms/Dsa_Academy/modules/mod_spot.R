# modules/mod_spot.R — Spot the Pattern (11.0): read a problem statement with the title hidden and name the technique.
# Recognising the pattern is the first minute of every interview. Questions come from the LeetCode 150 (by family) and
# from the judge's own problems in topics whose technique is unambiguous. Wrong answers come back in "Review missed".
# Every answer links to the topic's animated Decide flow. Attempts go to spot_attempts.

SPOT_FAMILY_TECH <- c(
  "Two Pointers" = "Two pointers", "Sliding Window" = "Sliding window", "Matrix" = "Matrix walk / in-place marking",
  "Hashmap" = "Hash map / counting", "Intervals" = "Sort + sweep intervals", "Stack" = "Stack / monotonic stack",
  "Linked List" = "Linked-list pointers", "Binary Tree General" = "Tree DFS (recursion)", "Binary Tree BFS" = "Tree BFS (level order)",
  "Binary Search Tree" = "BST in-order property", "Graph General" = "Graph DFS / union-find", "Graph BFS" = "Graph BFS (fewest steps)",
  "Trie" = "Trie", "Backtracking" = "Backtracking", "Divide & Conquer" = "Divide and conquer", "Kadane's Algorithm" = "Kadane (best ending here)",
  "Binary Search" = "Binary search", "Heap" = "Heap / top-k", "Bit Manipulation" = "Bit manipulation", "Math" = "Math / number properties",
  "1D DP" = "1-D dynamic programming", "Multidimensional DP" = "2-D dynamic programming")
SPOT_TOPIC_TECH <- c(strings = "String matching (KMP / hashing)", greedy = "Greedy", heaps = "Heap / top-k", stacks = "Stack / monotonic stack",
                     linkedlists = "Linked-list pointers", bits = "Bit manipulation", rangeq = "Prefix sums / Fenwick tree", hashing = "Hash map / counting")
# Where each technique is taught: the Decide flow of this topic page
SPOT_TECH_TAB <- c("Two pointers" = "arrays", "Sliding window" = "arrays", "Matrix walk / in-place marking" = "matrix", "Hash map / counting" = "hashing",
  "Sort + sweep intervals" = "matrix", "Stack / monotonic stack" = "stacks", "Linked-list pointers" = "linkedlists", "Tree DFS (recursion)" = "trees",
  "Tree BFS (level order)" = "trees", "BST in-order property" = "trees", "Graph DFS / union-find" = "graphs", "Graph BFS (fewest steps)" = "graphs",
  "Trie" = "advanced", "Backtracking" = "recursion", "Divide and conquer" = "sorting", "Kadane (best ending here)" = "arrays", "Binary search" = "arrays",
  "Heap / top-k" = "heaps", "Bit manipulation" = "bits", "Math / number properties" = "bits", "1-D dynamic programming" = "dp",
  "2-D dynamic programming" = "dp", "String matching (KMP / hashing)" = "strings", "Greedy" = "greedy", "Prefix sums / Fenwick tree" = "rangeq")
# Techniques that are easy to confuse: these are preferred as wrong options, so the question tests a real distinction
SPOT_NEAR <- list(
  "Two pointers" = c("Sliding window", "Binary search", "Hash map / counting"), "Sliding window" = c("Two pointers", "Prefix sums / Fenwick tree", "Hash map / counting"),
  "Tree DFS (recursion)" = c("Tree BFS (level order)", "BST in-order property", "Divide and conquer"), "Tree BFS (level order)" = c("Tree DFS (recursion)", "Graph BFS (fewest steps)"),
  "BST in-order property" = c("Tree DFS (recursion)", "Binary search"), "Graph DFS / union-find" = c("Graph BFS (fewest steps)", "Backtracking", "Matrix walk / in-place marking"),
  "Graph BFS (fewest steps)" = c("Graph DFS / union-find", "1-D dynamic programming", "Tree BFS (level order)"), "Backtracking" = c("1-D dynamic programming", "Graph DFS / union-find", "Greedy"),
  "1-D dynamic programming" = c("Greedy", "Backtracking", "2-D dynamic programming"), "2-D dynamic programming" = c("1-D dynamic programming", "Backtracking", "Graph BFS (fewest steps)"),
  "Greedy" = c("1-D dynamic programming", "Heap / top-k", "Sort + sweep intervals"), "Heap / top-k" = c("Greedy", "Binary search", "Sort + sweep intervals"),
  "Binary search" = c("Two pointers", "Divide and conquer", "Heap / top-k"), "Kadane (best ending here)" = c("1-D dynamic programming", "Sliding window", "Prefix sums / Fenwick tree"),
  "Hash map / counting" = c("Two pointers", "Sliding window", "Prefix sums / Fenwick tree"), "Stack / monotonic stack" = c("Heap / top-k", "Two pointers", "Sliding window"),
  "Sort + sweep intervals" = c("Greedy", "Heap / top-k", "Two pointers"), "Prefix sums / Fenwick tree" = c("Sliding window", "Hash map / counting", "Kadane (best ending here)"),
  "String matching (KMP / hashing)" = c("Sliding window", "Two pointers", "Hash map / counting"), "Trie" = c("Hash map / counting", "Backtracking", "Graph DFS / union-find"),
  "Bit manipulation" = c("Math / number properties", "Hash map / counting"), "Math / number properties" = c("Bit manipulation", "Binary search"),
  "Linked-list pointers" = c("Two pointers", "Stack / monotonic stack"), "Divide and conquer" = c("Binary search", "Tree DFS (recursion)", "Heap / top-k"),
  "Matrix walk / in-place marking" = c("Graph DFS / union-find", "2-D dynamic programming"))

SPOT_POOL <- local({
  lc <- Filter(function(p) (p$family %||% "") %in% names(SPOT_FAMILY_TECH), LC150$problems)
  a <- lapply(lc, function(p) list(id = p$id, num = as.integer(p$num %||% 0), title = p$title, difficulty = p$difficulty, src = "LeetCode 150",
    tech = unname(SPOT_FAMILY_TECH[p$family]), pattern = p$pattern %||% "", statement = p$statement %||% "", hint = as.character(unlist(p$hints)[1] %||% ""),
    approach = p$approach %||% "", complexity = p$complexity %||% ""))
  nums <- vapply(a, `[[`, 0L, "num")
  pr <- Filter(function(p) p$topic %in% names(SPOT_TOPIC_TECH) && !(as.integer(p$num) %in% nums), PRACTICE)
  b <- lapply(pr, function(p) list(id = paste0("judge:", p$id), num = as.integer(p$num), title = p$title, difficulty = p$difficulty, src = "Judge",
    tech = unname(SPOT_TOPIC_TECH[p$topic]), pattern = p$pattern %||% "", statement = p$statement %||% "", hint = as.character(unlist(p$hints)[1] %||% ""),
    approach = p$approach %||% "", complexity = p$complexity %||% ""))
  pool <- c(unname(a), unname(b)); setNames(pool, vapply(pool, `[[`, "", "id"))
})
SPOT_TECHS <- sort(unique(vapply(SPOT_POOL, `[[`, "", "tech")))

spot_make <- function(pool_ids, n_opts = 4) {
  if (!length(pool_ids)) return(NULL)
  p <- SPOT_POOL[[pool_ids[sample(length(pool_ids), 1)]]]
  near <- intersect(setdiff(SPOT_NEAR[[p$tech]] %||% character(0), p$tech), SPOT_TECHS)
  wrong <- head(sample(near), 2)
  rest <- setdiff(SPOT_TECHS, c(p$tech, wrong))
  wrong <- c(wrong, sample(rest, n_opts - 1 - length(wrong)))
  list(p = p, opts = sample(c(p$tech, wrong)), t0 = Sys.time())
}
# the statement with the words that name the answer outright masked (the title is hidden until you answer)
spot_mask <- function(txt) {
  for (w in c("[Kk]adane", "[Tt]rie", "[Hh]eap", "[Bb]acktrack\\w*", "[Ss]liding window", "[Tt]wo pointers?", "[Bb]inary search", "[Dd]ynamic programming", "[Uu]nion[- ][Ff]ind", "KMP", "[Gg]reedy\\w*"))
    txt <- gsub(w, "\u2588\u2588\u2588", txt)
  txt
}

spot_ui <- function(id) { ns <- NS(id)
  tagList(topic_hero("\U0001F50D", "Spot the Pattern",
      "The first minute of an interview decides the rest: read the problem and name the technique. The title is hidden, words that give the answer away are masked, and the wrong options are the techniques people actually confuse. Every answer links to the animated Decide flow for that technique.",
      c(sprintf("%d problems", length(SPOT_POOL)), sprintf("%d techniques", length(SPOT_TECHS)), "Confusable options", "Review missed", "Speed round")),
    fluidRow(
      box(title = "Settings and score", status = "primary", solidHeader = TRUE, width = 4,
        radioButtons(ns("mode"), "Questions", c("All problems" = "all", "Only ones I missed" = "missed", "One technique" = "tech"), inline = FALSE),
        conditionalPanel(sprintf("input['%s'] == 'tech'", ns("mode")), selectInput(ns("tech"), "Technique", SPOT_TECHS)),
        selectInput(ns("diff"), "Difficulty", c("Any" = "", "Easy", "Medium", "Hard")),
        checkboxInput(ns("speed"), "Speed round: 20 seconds per question", FALSE),
        actionButton(ns("new"), "\u25B6 New question", class = "btn-dsa"), tags$hr(), uiOutput(ns("score")),
        plotlyOutput(ns("bytech"), height = "330px")),
      box(title = "Which technique cracks it?", status = "success", solidHeader = TRUE, width = 8,
        uiOutput(ns("head")), uiOutput(ns("stmt")), uiOutput(ns("opts")), uiOutput(ns("fb")))))
}

spot_server <- function(id, progress = NULL, bus = NULL) moduleServer(id, function(input, output, session) {
  cur <- reactiveVal(NULL); answered <- reactiveVal(NULL); tick <- reactiveVal(0); sess <- reactiveValues(n = 0, ok = 0, streak = 0, best = 0)
  hist <- reactive({ tick(); bus$db_tick; mem_tbl("spot_attempts") })
  missed_ids <- reactive({ d <- hist(); if (!nrow(d)) return(character(0))
    d <- d[order(d$id), ]; last <- d[!duplicated(d$problem_id, fromLast = TRUE), ]; intersect(last$problem_id[last$correct == 0], names(SPOT_POOL)) })
  pool_ids <- reactive({
    ids <- names(SPOT_POOL)
    if (nzchar(input$diff %||% "")) ids <- ids[vapply(SPOT_POOL[ids], function(p) p$difficulty == input$diff, TRUE)]
    if (identical(input$mode, "missed")) ids <- intersect(ids, missed_ids())
    if (identical(input$mode, "tech")) ids <- ids[vapply(SPOT_POOL[ids], function(p) p$tech == input$tech, TRUE)]
    ids })
  ask <- function() {
    ids <- pool_ids(); q <- spot_make(ids)
    if (is.null(q)) { showNotification(if (identical(input$mode, "missed")) "Nothing to review: every problem you answered was right last time." else "No problems match these filters.", type = "message"); return() }
    cur(q); answered(NULL)
    if (isTRUE(input$speed)) session$sendCustomMessage("dsa-spot-timer", list(id = session$ns("clock"), secs = 20, input = session$ns("timeout")))
  }
  observeEvent(input$new, ask()); observeEvent(input$new2, ask())
  record <- function(k, chosen) { q <- cur(); req(q, is.null(answered())); ok <- identical(chosen, q$p$tech)
    answered(list(k = k, ok = ok, chosen = chosen)); sess$n <- sess$n + 1; sess$ok <- sess$ok + ok; sess$streak <- if (ok) sess$streak + 1 else 0; sess$best <- max(sess$best, sess$streak)
    db_insert("spot_attempts", list(ts = now_ts(), day = today(), problem_id = q$p$id, technique = q$p$tech, chosen = chosen, correct = as.integer(ok),
                                    seconds = as.numeric(difftime(Sys.time(), q$t0, units = "secs"))))
    session$sendCustomMessage("dsa-spot-timer", list(id = session$ns("clock"), secs = 0))
    tick(tick() + 1) }
  observeEvent(input$ans, { q <- cur(); req(q); k <- as.integer(input$ans); record(k, q$opts[k]) })
  observeEvent(input$timeout, { q <- cur(); req(q, is.null(answered())); record(0L, "(time ran out)") })

  output$head <- renderUI({ q <- cur(); a <- answered()
    if (is.null(q)) return(callout("Press <b>New question</b>. Read the constraints too: n \u2264 20 hints at exponential search, n \u2264 10\u2075 at O(n log n) or better.", "info"))
    tags$div(class = "drill-head",
      tags$div(tags$b(if (is.null(a)) sprintf("Problem from the %s (title hidden)", q$p$src) else sprintf("%d. %s", q$p$num, q$p$title)),
               tags$span(class = "hint", sprintf(" \u00B7 %s", q$p$difficulty)), if (isTRUE(input$speed) && is.null(a)) tags$span(id = session$ns("clock"), class = "spot-clock", "20"))) })
  output$stmt <- renderUI({ q <- cur(); req(q); a <- answered()
    txt <- if (is.null(a)) spot_mask(q$p$statement) else q$p$statement
    tags$div(class = "spot-stmt", HTML(as.character(shiny::markdown(txt)))) })
  output$opts <- renderUI({ q <- cur(); req(q); a <- answered()
    tags$div(class = "drill-opts", lapply(seq_along(q$opts), function(k) { cls <- "drill-opt"
      if (!is.null(a)) { if (identical(q$opts[k], q$p$tech)) cls <- paste(cls, "right") else if (k == a$k) cls <- paste(cls, "wrong") }
      tags$button(class = cls, disabled = if (!is.null(a)) NA else NULL, onclick = sprintf("Shiny.setInputValue('%s', %d, {priority:'event'})", session$ns("ans"), k),
                  tags$span(class = "drill-letter", LETTERS[k]), q$opts[k]) })) })
  output$fb <- renderUI({ a <- answered(); q <- cur(); req(a, q); tab <- SPOT_TECH_TAB[[q$p$tech]]
    tagList(
      callout(sprintf("%s <b>%s</b> \u2014 here: <i>%s</i>.<br><b>The clue:</b> %s<br><b>Cost:</b> %s",
                      if (a$ok) "\u2705 Correct:" else if (a$k == 0) "\u23F1 Time ran out. It is" else "\u274C Not quite. It is",
                      htmltools::htmlEscape(q$p$tech), htmltools::htmlEscape(q$p$pattern), htmltools::htmlEscape(q$p$hint), htmltools::htmlEscape(q$p$complexity)),
              if (a$ok) "success" else "warning"),
      if (!a$ok && a$k > 0) callout(sprintf("Why not <b>%s</b>? Compare the two in the Decide flows: the question that separates them is usually about order (sorted? contiguous?), the goal (count, best, all) or the size of n.", htmltools::htmlEscape(a$chosen)), "info"),
      tags$div(class = "stepper-btns", actionButton(session$ns("new2"), "\u25B6 Next question", class = "btn-dsa"),
        tags$button(class = "btn btn-dsa-outline", onclick = sprintf("Shiny.setInputValue('goto_subtab', {tab: '%s', sub: 'decide'}, {priority: 'event'})", tab),
                    sprintf("\U0001F9ED Open the Decide flow for %s", TAB_TITLE[[tab]] %||% tab)))) })

  output$score <- renderUI({ d <- hist(); acc <- if (nrow(d)) mean(d$correct) else NA
    tagList(kpi_row(kpi(sprintf("%d / %d", sess$ok, sess$n), "correct this session", COL$pri), kpi(sess$streak, sprintf("streak (best %d)", sess$best), COL$warn),
                    kpi(if (is.na(acc)) "\u2014" else sprintf("%.0f%%", 100 * acc), sprintf("all-time (%d)", nrow(d)), COL$ok)),
            tags$p(class = "hint", sprintf("%d problem(s) waiting in \u2018Only ones I missed\u2019.", length(missed_ids())))) })
  output$bytech <- renderPlotly({ d <- hist(); req(nrow(d) > 0)
    a <- aggregate(correct ~ technique, d, function(x) c(mean(x), length(x))); a <- data.frame(t = a$technique, acc = a$correct[, 1], n = a$correct[, 2]); a <- a[order(a$acc), ]
    plot_ly(a, x = ~acc, y = ~factor(t, levels = t), type = "bar", orientation = "h", marker = list(color = ifelse(a$acc >= 0.8, COL$ok, ifelse(a$acc >= 0.5, COL$warn, COL$err))),
            text = ~sprintf("%.0f%% of %d", 100 * acc, n), textposition = "auto") %>%
      dsa_layout(xt = "accuracy by technique") %>% layout(xaxis = list(range = c(0, 1), tickformat = ".0%")) })
})
