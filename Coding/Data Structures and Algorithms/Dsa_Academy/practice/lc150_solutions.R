# practice/lc150_solutions.R — 13.0: every LeetCode 150 problem gets a solution set (your idea where you proposed one,
# a standard solution and the optimal one), each checked against all tests, timed and memory-measured, with a
# line-by-line trace of example 1 for the code walk-through player (www/js/code_trace.js).
# Data: practice/lc150_solutions.json, built by practice/build_solutions.py from practice/lc150_solutions/*.py.

LC_SOLS <- jsonlite::fromJSON(file.path(PRACTICE_DIR, "lc150_solutions.json"), simplifyVector = FALSE)

# Solved in the 29 December 2026 session (the 26 that the study-plan PDF had left open).
LC_SOLVED_SESSION <- c("lc135", "lc42", "lc68", "lc30", "lc76", "lc224", "lc25", "lc124", "lc17", "lc39", "lc52", "lc79",
                       "lc23", "lc502", "lc373", "lc295", "lc137", "lc201", "lc64", "lc63", "lc5", "lc97", "lc72", "lc123",
                       "lc188", "lc221")
LC_DF$done_pdf[LC_DF$problem_id %in% LC_SOLVED_SESSION] <- TRUE

# Mark the session's problems done once in stored status (BigQuery rows seeded earlier still say "to do").
lc_upgrade_session <- function() {
  if (isTRUE(setting_get("lc150_session_2912") == "1")) return(invisible(0))
  st <- mem_tbl("lc150_status")
  todo <- intersect(LC_SOLVED_SESSION, st$problem_id[!as.logical(st$done)])
  for (pid in todo) lc_set_done(pid, TRUE)
  setting_set("lc150_session_2912", "1")
  invisible(length(todo))
}

lc_sol_choices <- function(pid) {
  s <- LC_SOLS[[pid]]$solutions
  setNames(as.character(seq_along(s)), vapply(s, function(x) paste0(x$label, ": ", x$title), ""))
}

lc_sol_table <- function(pid) {
  s <- LC_SOLS[[pid]]$solutions
  row <- function(x) {
    big <- if (is.null(x$big_name)) "\u2014" else if (!is.null(x$big_ms)) sprintf("%.1f ms", x$big_ms) else (x$big_note %||% "\u2014")
    tags$tr(class = paste0("sol-", gsub(" ", "", tolower(x$label))),
      tags$td(tags$span(class = paste("sol-tag", paste0("sol-tag-", gsub(" ", "", tolower(x$label)))), x$label)),
      tags$td(tags$b(x$title)), tags$td(tags$code(x$time)), tags$td(tags$code(x$space)),
      tags$td(sprintf("%d / %d", as.integer(x$passed), as.integer(x$total))),
      tags$td(sprintf("%s lines", format(x$lines_run, big.mark = ","))),
      tags$td(sprintf("%.1f KB", x$peak_kb)), tags$td(big))
  }
  bigname <- Filter(Negate(is.null), lapply(s, `[[`, "big_name"))
  tagList(
    tags$table(class = "ext-table sol-table",
      tags$thead(tags$tr(tags$th("Solution"), tags$th("Approach"), tags$th("Time"), tags$th("Memory"), tags$th("Tests passed"),
                         tags$th("Lines run on example 1"), tags$th("Peak memory (tests)"),
                         tags$th(if (length(bigname)) paste0("Large input: ", bigname[[1]]) else "Large input"))),
      tags$tbody(lapply(s, row))),
    hint("Every solution was run against all the problem's tests (examples and hidden edge cases). \u2018Lines run\u2019 counts executed Python lines on example 1, a fair measure of work on that input; the large-input column times each solution on the same generated input (\u2018over 4 s\u2019 means it would time out)."))
}

lc_sol_player <- function(ns, fs, side, default) {
  tags$div(class = "sol-player",
    selectInput(ns(paste0("solpick", side, "_", fs)), NULL, choices = NULL, width = "100%"),
    uiOutput(ns(paste0("solidea", side, "_", fs))),
    tags$div(id = ns(paste0("trace", side, "_", fs)), class = "code-trace"))
}

lc_solutions_box <- function(ns, fs) {
  fluidRow(
    box(title = "Solutions: your idea, the standard approach and the optimal one \u2014 step through the code", status = "primary",
        solidHeader = TRUE, width = 12,
      uiOutput(ns(paste0("soltable_", fs))),
      fluidRow(column(6, tags$div(class = "code-title", "Left player"), lc_sol_player(ns, fs, "A", 1)),
               column(6, tags$div(class = "code-title", "Right player"), lc_sol_player(ns, fs, "B", 2))),
      hint("Each player runs the chosen solution on example 1 line by line: the highlighted line is about to run, the panel shows the variables of the current call (changed ones flash), and the call stack shows recursion depth. Compare the standard and optimal solutions side by side: ▶ plays both at your chosen speed.")))
}

# Server part, called once per LeetCode family from the LeetCode module (cur = reactive problem id)
lc_solutions_server <- function(input, output, session, fs, cur) {
  ns <- session$ns
  observeEvent(cur(), {
    pid <- cur(); ch <- lc_sol_choices(pid); n <- length(ch)
    labs <- vapply(LC_SOLS[[pid]]$solutions, `[[`, "", "label")
    a <- if ("Standard" %in% labs) which(labs == "Standard")[1] else 1
    if ("Your idea" %in% labs) a <- which(labs == "Your idea")[1]
    b <- which(labs == "Optimal")[1]
    updateSelectInput(session, paste0("solpickA_", fs), choices = ch, selected = as.character(a))
    updateSelectInput(session, paste0("solpickB_", fs), choices = ch, selected = as.character(b))
  })
  output[[paste0("soltable_", fs)]] <- renderUI(lc_sol_table(cur()))
  for (side in c("A", "B")) local({
    side <- side
    sel <- reactive({ k <- as.integer(input[[paste0("solpick", side, "_", fs)]] %||% NA); s <- LC_SOLS[[cur()]]$solutions
                      if (is.na(k) || k > length(s)) NULL else s[[k]] })
    output[[paste0("solidea", side, "_", fs)]] <- renderUI({ x <- sel(); req(x)
      tags$div(class = "sol-idea",
        tags$span(class = paste("sol-tag", paste0("sol-tag-", gsub(" ", "", tolower(x$label)))), x$label),
        tags$span(class = "sol-cx", sprintf(" %s time \u00B7 %s memory", x$time, x$space)),
        HTML(as.character(shiny::markdown(x$idea)))) })
    observe({ x <- sel(); req(x)
      session$sendCustomMessage("lc-trace", list(id = ns(paste0("trace", side, "_", fs)), group = ns(paste0("tr_", fs)),
        code = x$code, trace = x$trace, lines = x$lines_run, out = x$trace_out %||% "", example = LC_SOLS[[cur()]]$example_args)) })
  })
}
