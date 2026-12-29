# modules/mod_leetcode.R — LeetCode Top Interview 150 (sidebar item "LeetCode 150").
#
# Layout (same scheme as the Atera Operations Hub: one sidebar item, its sections as horizontal tabs):
#   Progress & BigQuery tab: ticks per group, the 150 table (the same columns as BigQuery's dsa_lc150_status), sync state.
#   One tab per group (Array / String … Multidimensional DP), each with four boxes:
#     1. How to solve these problems in general (+ a D3 flow diagram of the steps and a Python template)
#     2. Algorithm: dropdown of the group's problems, the done tick, the problem statement and examples
#     3. Guiding principles for the chosen algorithm, illustrated by a stepped D3 diagram
#     4. Code: Python editor, Run examples / Submit (all tests + large inputs), speed and memory against the reference,
#        saved to BigQuery (dsa_lc150_status: your code + metrics; dsa_lc150_runs: every run).
# BigQuery tables are read only when this page is first shown (outputs of hidden tabs are not computed).

lc_choices <- function(st, fam) {
  d <- st[st$family == fam, , drop = FALSE]
  d <- d[order(d$position), , drop = FALSE]
  setNames(d$problem_id, sprintf("%s  %s  ·  %s", ifelse(d$done, "✓", "○"), d$algorithm, d$difficulty))
}

lc_family_ui <- function(ns, fam) {
  f <- LC150$families[[fam]]; fs <- LC_FAMILY_SLUG[[fam]]
  flow <- list(type = "flow", steps = unlist(f$steps))
  first <- f$problems[[1]]
  tabPanel(fam, value = fs,
    tags$div(class = "lc-crumb", tags$b("LeetCode 150 › ", fam), tags$span(" — ", f$summary)),
    fluidRow(
      box(title = sprintf("How to solve %s problems", fam), status = "primary", solidHeader = TRUE, width = 12,
        fluidRow(
          column(7,
            tags$div(class = "lc-how", HTML(as.character(shiny::markdown(f$how)))),
            tags$div(class = "lc-cols",
              tags$div(tags$b("Recognise it when"), tags$ul(lapply(unlist(f$recognise), tags$li))),
              tags$div(tags$b("Common mistakes"), tags$ul(lapply(unlist(f$pitfalls), tags$li)))),
            tags$p(class = "lc-cplx", tags$b("Typical complexity: "), f$complexity)),
          column(5,
            tags$div(class = "code-title", "The steps"),
            tags$div(id = ns(paste0("flow_", fs)), class = "lc-viz lc-flow", `data-lcspec` = jsonlite::toJSON(flow, auto_unbox = TRUE)),
            tags$div(class = "code-title", style = "margin-top:10px;", "Python template"),
            tags$pre(class = "lc-template", f$template))))),
    fluidRow(
      box(title = "Algorithm", status = "info", solidHeader = TRUE, width = 12,
        fluidRow(
          column(5,
            selectInput(ns(paste0("pick_", fs)), sprintf("%s — %d algorithms", fam, length(f$problems)),
                        choices = lc_choices(lc_status_defaults(), fam), selected = first, width = "100%"),
            uiOutput(ns(paste0("meta_", fs)))),
          column(7, tags$div(class = "lc-statement", uiOutput(ns(paste0("stmt_", fs)))))))),
    fluidRow(
      box(title = "Guiding principles", status = "success", solidHeader = TRUE, width = 12,
        fluidRow(
          column(5, uiOutput(ns(paste0("princ_", fs)))),
          column(7, tags$div(id = ns(paste0("viz_", fs)), class = "lc-viz"))))),
    lc_solutions_box(ns, fs),
    fluidRow(
      box(title = "Code and test it with Python", status = "warning", solidHeader = TRUE, width = 12,
        tags$div(class = "stepper-btns lc-actions",
          tags$button(type = "button", class = "btn btn-dsa", title = "Run the examples and your custom input (Ctrl/Cmd + Enter)",
                      onclick = sprintf("DSA.action('%s','%s','run')", ns(paste0("ed_", fs)), ns(paste0("act_", fs))), "▶ Run examples"),
          tags$button(type = "button", class = "btn btn-dsa", title = "All tests: examples, hidden edge cases and large inputs (Ctrl/Cmd + Shift + Enter)",
                      onclick = sprintf("DSA.action('%s','%s','submit')", ns(paste0("ed_", fs)), ns(paste0("act_", fs))), "✔ Submit (all tests)"),
          tags$button(type = "button", class = "btn btn-dsa-outline", onclick = sprintf("DSA.action('%s','%s','save')", ns(paste0("ed_", fs)), ns(paste0("act_", fs))), "💾 Save code"),
          actionButton(ns(paste0("mine_", fs)), "⤒ My saved code", class = "btn btn-dsa-outline"),
          actionButton(ns(paste0("starter_", fs)), "↺ Starter code", class = "btn btn-dsa-outline"),
          actionButton(ns(paste0("ref_", fs)), "👁 Show / hide the solution", class = "btn btn-dsa-outline")),
        fluidRow(
          column(7,
            ace_editor(ns(paste0("ed_", fs)), LC150$problems[[first]]$starter, height = "400px", action_input = ns(paste0("act_", fs))),
            textAreaInput(ns(paste0("custom_", fs)), "Custom input for Run (one JSON value per line, per parameter)", "", rows = 3, width = "100%"),
            uiOutput(ns(paste0("refcode_", fs)))),
          column(5,
            uiOutput(ns(paste0("perf_", fs))),
            uiOutput(ns(paste0("res_", fs))))),
        uiOutput(ns(paste0("hist_", fs)))))
  )
}

# Status from the PDF alone (used to build the UI before any data is loaded)
lc_status_defaults <- function() { d <- LC_DF; d$done <- d$done_pdf; d }

leetcode_ui <- function(id) {
  ns <- NS(id)
  tagList(
    topic_hero("🏆", "LeetCode Top Interview 150",
      "The 150 problems of LeetCode's Top Interview study plan, grouped as in the plan. Each group starts with how to solve that kind of problem in general; pick an algorithm to see its guiding principles step by step in a diagram, then write and test your Python solution here. Your ticks, code, speed and memory are saved in BigQuery.",
      c("150 problems · 23 groups", "Python judge with hidden & large tests", "Speed and memory vs a reference solution",
        "D3 diagrams for every algorithm", "BigQuery: dsa_lc150_status, dsa_lc150_runs")),
    uiOutput(ns("pybanner")),
    tags$div(class = "topic-tabs lc-tabs",
      do.call(tabsetPanel, c(list(id = ns("fam"), type = "pills", selected = "status"),
        list(tabPanel("📋 Overview", value = "status",
          tags$div(class = "lc-crumb", tags$b("LeetCode 150 › Overview"),
                   tags$span(" — every algorithm with its tick, difficulty, solution, your code, speed and memory (the columns of BigQuery's dsa_lc150_status). Click a row to open it.")),
          uiOutput(ns("ovhead")),
          tags$div(class = "lc-ov-filters",
            tags$input(type = "search", id = "lc-ov-q", class = "form-control", placeholder = "Search algorithms…", oninput = "LCOverview.filter()"),
            tags$select(id = "lc-ov-status", class = "form-control", onchange = "LCOverview.filter()",
                        tags$option(value = "", "All"), tags$option(value = "1", "Done"), tags$option(value = "0", "To do"),
                        tags$option(value = "run", "Tried in the app"), tags$option(value = "acc", "Accepted in the app")),
            tags$select(id = "lc-ov-diff", class = "form-control", onchange = "LCOverview.filter()",
                        tags$option(value = "", "All difficulties"), tags$option("Easy"), tags$option("Medium"), tags$option("Hard")),
            tags$span(id = "lc-ov-count", class = "lc-ov-count")),
          uiOutput(ns("ovtable"))),
        tabPanel("📊 Progress & BigQuery", value = "overview",
          tags$div(class = "lc-crumb", tags$b("LeetCode 150 › Progress"), tags$span(" — the 150 problems, your ticks and the BigQuery tables they are saved in.")),
          fluidRow(box(title = "Progress", status = "primary", solidHeader = TRUE, width = 12, uiOutput(ns("kpis")),
                       plotlyOutput(ns("famplot"), height = "520px"))),
          fluidRow(box(title = "All 150 algorithms (same columns as BigQuery's status table)", status = "info", solidHeader = TRUE, width = 12,
                       tags$p(class = "hint", "Click a row to open that algorithm in its group. Tick or untick it there."),
                       DT::DTOutput(ns("table")))),
          fluidRow(box(title = "Where it is saved", status = "success", solidHeader = TRUE, width = 12, uiOutput(ns("bqinfo")))))),
        lapply(names(LC150$families), function(fam) lc_family_ui(ns, fam)))))
  )
}

leetcode_server <- function(id, progress = NULL, bus = NULL) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    rv <- reactiveValues(tick = 0, res = list(), mode = list(), showref = list(), seeded = FALSE)
    bump <- function() rv$tick <- isolate(rv$tick) + 1

    output$pybanner <- renderUI(python_banner())

    # Status of the 150 (reads BigQuery's tables the first time it is needed, seeds them once from the PDF)
    status <- reactive({
      rv$tick
      if (!is.null(bus)) bus$db_tick
      if (!isolate(rv$seeded) && isTRUE(.bq$ready) && isTRUE(.bq$loaded)) { lc_seed(); isolate(rv$seeded <- TRUE) }
      lc_status()
    })

    # ── Progress tab ─────────────────────────────────────────────────────────
    output$kpis <- renderUI({
      s <- status()
      by <- function(lv) sprintf("%d / %d", sum(s$done & s$difficulty == lv), sum(s$difficulty == lv))
      kpi_row(kpi(sprintf("%d / 150", sum(s$done)), "done (ticked)", COL$ok),
              kpi(by("Easy"), "Easy", COL$ok), kpi(by("Medium"), "Medium", COL$warn), kpi(by("Hard"), "Hard", COL$err),
              kpi(sum(s$accepted > 0, na.rm = TRUE), "accepted in this app", COL$pri),
              kpi(sum(s$attempts, na.rm = TRUE), "runs and submits", COL$acc))
    })
    output$famplot <- renderPlotly({
      s <- status()
      fams <- names(LC150$families)
      done <- vapply(fams, function(f) sum(s$done[s$family == f]), 1)
      tot <- vapply(fams, function(f) sum(s$family == f), 1)
      lev <- rev(fams)
      plot_ly(height = 520) %>%
        add_bars(y = factor(fams, levels = lev), x = done, orientation = "h", name = "done", marker = list(color = COL$ok),
                 text = sprintf("%d / %d", done, tot), textposition = "inside", hoverinfo = "y+text") %>%
        add_bars(y = factor(fams, levels = lev), x = tot - done, orientation = "h", name = "to do", marker = list(color = COL$idle), hoverinfo = "y+x") %>%
        dsa_layout(xt = "algorithms", legend = TRUE) %>%
        layout(barmode = "stack", yaxis = list(title = "", categoryorder = "array", categoryarray = lev, dtick = 1, tickfont = list(size = 11.5)),
               xaxis = list(dtick = 2), bargap = 0.25, margin = list(l = 170))
    })
    table_df <- reactive({
      s <- status()
      data.frame(Done = ifelse(s$done, "✓", ""), Family = s$family, Algorithm = s$algorithm, Difficulty = s$difficulty,
                 `Last verdict` = ifelse(is.na(s$last_verdict), "", s$last_verdict),
                 `Time (ms)` = round(s$runtime_ms, 2), `Memory (KB)` = round(s$memory_kb, 1),
                 `Ref time (ms)` = round(s$ref_runtime_ms, 2), `Ref memory (KB)` = round(s$ref_memory_kb, 1),
                 Attempts = s$attempts, `Your code` = ifelse(is.na(s$user_code) | !nzchar(s$user_code %||% ""), "", "saved"),
                 check.names = FALSE, stringsAsFactors = FALSE)
    })
    output$table <- DT::renderDT({
      DT::datatable(table_df(), rownames = FALSE, selection = "single",
                    options = list(pageLength = 25, scrollX = TRUE, order = list(), dom = "ftip",
                                   columnDefs = list(list(className = "dt-center", targets = c(0, 3)))))
    })
    # open an algorithm: its group tab, with the dropdown set to it
    open_algo <- function(pid) {
      if (is.null(pid) || !pid %in% names(LC150$problems)) return()
      fs <- LC_FAMILY_SLUG[[LC150$problems[[pid]]$family]]
      updateTabsetPanel(session, "fam", selected = fs)
      updateSelectInput(session, paste0("pick_", fs), selected = pid)
    }
    observeEvent(input$table_rows_selected, {
      i <- input$table_rows_selected
      s <- isolate(status())
      req(length(i) == 1)
      open_algo(s$problem_id[i])
    })
    observeEvent(input$open, open_algo(input$open$pid))

    # ── Overview tab: the study-plan list with every column ──
    output$ovhead <- renderUI({
      s <- status()
      by <- function(lv) sprintf("%d / %d", sum(s$done & s$difficulty == lv), sum(s$difficulty == lv))
      tags$div(class = "lc-ov-head",
        tags$div(class = "lc-ov-big", tags$span(sum(s$done)), tags$small(" / 150 done")),
        tags$div(class = "lc-ov-bar", tags$div(style = sprintf("width:%.1f%%;", 100 * sum(s$done) / 150))),
        tags$div(class = "lc-ov-split",
          tags$span(class = "lc-ov-easy", "Easy ", by("Easy")), tags$span(class = "lc-ov-medium", "Medium ", by("Medium")),
          tags$span(class = "lc-ov-hard", "Hard ", by("Hard")),
          tags$span(class = "lc-ov-app", sprintf("Accepted in this app: %d · runs: %d", sum(s$accepted > 0, na.rm = TRUE), as.integer(sum(s$attempts, na.rm = TRUE))))))
    })
    output$ovtable <- renderUI({
      s <- status()
      num <- function(x, d) ifelse(is.na(x), "—", formatC(x, format = "f", digits = d))
      verdict_cls <- function(v) ifelse(is.na(v), "", ifelse(v == "Accepted", "v-ok", "v-bad"))
      tick <- function(done) if (done) HTML('<svg width="18" height="18" viewBox="0 0 20 20"><circle cx="10" cy="10" r="8.5" fill="none" stroke="#16a34a" stroke-width="1.6"/><path d="M6 10.3l2.6 2.6L14.2 7.4" fill="none" stroke="#16a34a" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/></svg>')
                             else HTML('<svg width="18" height="18" viewBox="0 0 20 20"><circle cx="10" cy="10" r="8.5" fill="none" stroke="#94a3b8" stroke-width="1.6"/></svg>')
      code_btn <- function(pid, which, label) tags$button(type = "button", class = "lc-ov-code",
        onclick = sprintf("event.stopPropagation(); Shiny.setInputValue('%s', {pid: '%s', which: '%s', n: Date.now()}, {priority: 'event'})", ns("viewcode"), pid, which), label)
      tagList(lapply(names(LC150$families), function(fam) {
        d <- s[s$family == fam, , drop = FALSE]; d <- d[order(d$position), , drop = FALSE]
        tags$div(class = "lc-ov-group",
          tags$div(class = "lc-ov-gtitle", tags$span(fam), tags$span(class = "lc-ov-gcount", sprintf("%d / %d", sum(d$done), nrow(d))),
                   tags$div(class = "lc-ov-gbar", tags$div(style = sprintf("width:%.1f%%;", 100 * sum(d$done) / nrow(d))))),
          tags$table(class = "lc-ov-table",
            tags$thead(tags$tr(tags$th(""), tags$th("Algorithm"), tags$th("Solution"), tags$th("Difficulty"), tags$th("Last verdict"),
                               tags$th("Time (ms)"), tags$th("Memory (KB)"), tags$th("Ref time (ms)"), tags$th("Ref memory (KB)"),
                               tags$th("Attempts"), tags$th("Your code"))),
            tags$tbody(lapply(seq_len(nrow(d)), function(i) {
              r <- d[i, ]; has_code <- !is.na(r$user_code) && nzchar(r$user_code)
              tags$tr(class = "lc-ov-row", `data-name` = tolower(r$algorithm), `data-done` = if (r$done) "1" else "0",
                      `data-diff` = r$difficulty, `data-run` = if (r$attempts > 0) "1" else "0", `data-acc` = if (isTRUE(r$accepted > 0)) "1" else "0",
                      title = "Open this algorithm",
                      onclick = sprintf("Shiny.setInputValue('%s', {pid: '%s', n: Date.now()}, {priority: 'event'})", ns("open"), r$problem_id),
                tags$td(class = "lc-ov-tick", tick(isTRUE(r$done))),
                tags$td(class = "lc-ov-name", r$algorithm, tags$span(class = "lc-ov-num", sprintf(" #%d", r$num))),
                tags$td(code_btn(r$problem_id, "ref", "📄 Solution")),
                tags$td(tags$span(class = paste0("lc-ov-d lc-ov-", tolower(r$difficulty)), r$difficulty)),
                tags$td(tags$span(class = verdict_cls(r$last_verdict), if (is.na(r$last_verdict)) "—" else r$last_verdict)),
                tags$td(class = "lc-ov-n", num(r$runtime_ms, 2)), tags$td(class = "lc-ov-n", num(r$memory_kb, 1)),
                tags$td(class = "lc-ov-n", num(r$ref_runtime_ms, 2)), tags$td(class = "lc-ov-n", num(r$ref_memory_kb, 1)),
                tags$td(class = "lc-ov-n", as.integer(r$attempts %||% 0)),
                tags$td(if (has_code) code_btn(r$problem_id, "user", "💻 View") else tags$span(class = "lc-ov-none", "—")))
            }))))
      }))
    })
    observeEvent(input$viewcode, {
      v <- input$viewcode; p <- LC150$problems[[v$pid]]; req(p)
      if (identical(v$which, "user")) {
        code <- lc_row(v$pid)$user_code; title <- sprintf("Your code — %s", p$title)
      } else { code <- lc_solution_code(p); title <- sprintf("Reference solution — %s (%s)", p$title, p$complexity %||% "") }
      showModal(modalDialog(title = title, size = "l", easyClose = TRUE,
        tags$pre(class = "lc-template", style = "max-height:60vh;", code),
        footer = tagList(tags$button(type = "button", class = "btn btn-dsa", `data-dismiss` = "modal",
                                     onclick = sprintf("Shiny.setInputValue('%s', {pid: '%s', n: Date.now()}, {priority: 'event'})", ns("open"), v$pid), "Open this algorithm"),
                         modalButton("Close"))))
    })
    output$bqinfo <- renderUI({
      rv$tick; if (!is.null(bus)) bus$db_tick
      st <- if (isTRUE(.bq$ready)) sprintf("Connected to <code>%s.%s</code>. Changes are written a few seconds after you make them (pending: %d).",
                                            .bq$project, .bq$dataset, length(.bq$queue))
            else "Not connected — your ticks, code and runs are kept in this app (and in data/offline_cache.rds) and written to BigQuery when it connects (APIs › BigQuery)."
      tagList(
        callout(st, if (isTRUE(.bq$ready)) "success" else "warn"),
        tags$table(class = "cplx-table",
          tags$tr(tags$th("Table"), tags$th("One row per"), tags$th("Columns")),
          tags$tr(tags$td(tags$code(bq_table_name("lc150_status"))), tags$td("algorithm (150 rows)"),
                  tags$td("done (tick, BOOL), family, algorithm, difficulty, solution_code (reference), user_code (your last code), runtime_ms, memory_kb, ref_runtime_ms, ref_memory_kb, best_runtime_ms, best_memory_kb, last_verdict, passed, total, attempts, accepted, problem_id, leetcode_num, family_order, position, solved_at, updated")),
          tags$tr(tags$td(tags$code(bq_table_name("lc150_runs"))), tags$td("Run or Submit"),
                  tags$td("id, ts, day, problem_id, family, algorithm, difficulty, mode, verdict, passed, total, runtime_ms, memory_kb, ref_runtime_ms, ref_memory_kb, slowest_test, slowest_ms, code"))),
        hint("The status table starts from the study-plan PDF (124 / 150 ticked; the other 26 were solved in the 29 December session and are ticked too). Speed is the total time of the passing tests; memory is the peak memory your code allocated (Python tracemalloc) — both measured on the same inputs for the reference solution."))
    })

    # ── One server block per group ───────────────────────────────────────────
    for (fam in names(LC150$families)) local({
      fam <- fam; fs <- LC_FAMILY_SLUG[[fam]]
      I <- function(x) paste0(x, "_", fs)
      ed <- ns(I("ed"))
      cur <- reactive({ p <- input[[I("pick")]]; if (is.null(p) || !p %in% names(LC150$problems)) LC150$families[[fam]]$problems[[1]] else p })
      lc_solutions_server(input, output, session, fs, cur)

      # keep the ✓ marks in the dropdown current
      observe({
        s <- status()
        updateSelectInput(session, I("pick"), choices = lc_choices(s, fam), selected = isolate(cur()))
      })

      # new algorithm chosen: diagram, code (your saved code, otherwise the starter), clear results
      observeEvent(cur(), {
        pid <- cur(); p <- LC150$problems[[pid]]
        session$sendCustomMessage("lc-viz", list(id = ns(I("viz")), spec = p$diagram))
        saved <- isolate(lc_row(pid))$user_code
        code <- if (!is.null(saved) && !is.na(saved) && nzchar(saved)) saved else p$starter
        session$sendCustomMessage("dsa-set-code", list(id = ed, code = code, token = pid))
        session$sendCustomMessage("dsa-annotate", list(id = ed, line = NULL))
        rv$res[[fs]] <- NULL
        rv$showref[[fs]] <- FALSE
      }, ignoreNULL = FALSE)

      output[[I("meta")]] <- renderUI({
        pid <- cur(); p <- LC150$problems[[pid]]
        s <- status(); r <- s[s$problem_id == pid, ]
        tagList(
          tags$div(class = "lc-meta",
            lc_badge(p$difficulty),
            tags$span(class = "prob-pattern", p$pattern %||% ""),
            tags$a(class = "ps-link", href = paste0("https://leetcode.com/problems/", p$slug, "/"), target = "_blank", sprintf("LeetCode %s ↗", p$num))),
          checkboxInput(ns(I("done")), tags$b("Done (ticked in the study plan / BigQuery)"), value = isTRUE(r$done)),
          tags$p(class = "lc-cplx", tags$b("Target complexity: "), p$complexity %||% ""),
          tags$p(class = "hint", sprintf("Attempts here: %d · accepted: %d%s", as.integer(r$attempts %||% 0), as.integer(r$accepted %||% 0),
                                          if (!is.na(r$last_verdict)) paste0(" · last: ", r$last_verdict) else "")))
      })
      observeEvent(input[[I("done")]], {
        pid <- isolate(cur()); now <- isTRUE(input[[I("done")]])
        if (!identical(now, isTRUE(isolate(lc_row(pid))$done))) { lc_set_done(pid, now); bump() }
      }, ignoreInit = TRUE)

      output[[I("stmt")]] <- renderUI({
        p <- LC150$problems[[cur()]]
        tagList(
          tags$h4(class = "ps-title", sprintf("%s. %s", p$num, p$title)),
          tags$div(class = "ps-body", HTML(as.character(shiny::markdown(p$statement)))),
          lapply(seq_along(p$examples), function(i) format_example(p, p$examples[[i]], i)),
          if (length(p$constraints)) tags$div(class = "ps-constraints", tags$b("Constraints"),
                                              tags$ul(lapply(unlist(p$constraints), function(x) tags$li(tags$code(x))))))
      })

      output[[I("princ")]] <- renderUI({
        p <- LC150$problems[[cur()]]
        tagList(
          tags$h4(class = "lc-ptitle", p$title),
          tags$p(tags$b("Pattern: "), p$pattern %||% "", tags$br(), tags$b("Complexity: "), p$complexity %||% ""),
          tags$ol(class = "lc-principles", lapply(unlist(p$principles), function(x) tags$li(x))),
          hint("The diagram works through a whole example, every step until the algorithm finishes — press ▶ Play or use Next; the text under the picture explains each step."))
      })

      # ── editor actions ──
      observeEvent(input[[I("mine")]], {
        pid <- cur(); saved <- lc_row(pid)$user_code
        if (is.null(saved) || is.na(saved) || !nzchar(saved)) { showNotification("Nothing saved yet for this algorithm.", type = "warning"); return() }
        session$sendCustomMessage("dsa-set-code", list(id = ed, code = saved, token = pid))
      })
      observeEvent(input[[I("starter")]], {
        pid <- cur()
        session$sendCustomMessage("dsa-set-code", list(id = ed, code = LC150$problems[[pid]]$starter, token = pid))
      })
      observeEvent(input[[I("ref")]], { rv$showref[[fs]] <- !isTRUE(rv$showref[[fs]]) })
      output[[I("refcode")]] <- renderUI({
        if (!isTRUE(rv$showref[[fs]])) return(NULL)
        p <- LC150$problems[[cur()]]
        tags$div(class = "lc-ref",
          tags$div(class = "code-title", sprintf("Reference solution · %s", p$complexity %||% "")),
          tags$pre(class = "lc-template", lc_solution_code(p)),
          hint("Also saved in BigQuery's status table (solution_code). Try your own version first — then compare speed and memory with Submit."))
      })

      observeEvent(input[[I("act")]], {
        a <- input[[I("act")]]; pid <- cur()
        if (!is.null(a$token) && !identical(a$token, pid)) return()      # code from a previous algorithm
        code <- a$code %||% ""
        if (identical(a$type, "save")) {
          lc_save_code(pid, code); bump()
          showNotification(sprintf("Code saved for %s%s.", LC150$problems[[pid]]$title,
                                   if (isTRUE(.bq$ready)) " (BigQuery is updated in a few seconds)" else " (written to BigQuery when it connects)"), type = "message")
          return()
        }
        mode <- if (identical(a$type, "submit")) "submit" else "run"
        session$sendCustomMessage("dsa-annotate", list(id = ed, line = NULL))
        res <- withProgress(message = if (mode == "submit") "Judging all tests (with speed and memory)…" else "Running the examples…", value = 0.4,
                            lc_run(pid, code, mode, input[[I("custom")]] %||% ""))
        rv$res[[fs]] <- res; rv$mode[[fs]] <- mode
        ln <- result_error_line(res)
        if (!is.null(ln)) session$sendCustomMessage("dsa-annotate", list(id = ed, line = ln$line, text = ln$text))
        lc_record_run(pid, mode, res, code)
        bump()
        if (mode == "submit" && identical(res$verdict, "Accepted"))
          showNotification(sprintf("Accepted — %s is ticked as done.", LC150$problems[[pid]]$title), type = "message")
      })

      output[[I("res")]] <- renderUI({
        res <- rv$res[[fs]]
        if (is.null(res)) return(tags$div(class = "res-empty", "Run examples (Ctrl/Cmd + Enter) or Submit all tests (Ctrl/Cmd + Shift + Enter). Results, speed and memory appear here."))
        res$ref_ms <- 0                      # the Performance panel above already compares speed (and memory)
        result_panel(res, rv$mode[[fs]] %||% "run")
      })
      output[[I("perf")]] <- renderUI({
        res <- rv$res[[fs]]; m <- res$metrics
        if (is.null(m)) return(NULL)
        rt <- function(a, b) if (is.null(a) || is.null(b) || !is.finite(b) || b <= 0) NA else a / b
        tr <- rt(m$runtime_ms, m$ref_runtime_ms); mr <- rt(m$memory_kb, m$ref_memory_kb)
        colr <- function(r) if (is.na(r)) COL$mute else if (r <= 1.5) COL$ok else if (r <= 4) COL$warn else COL$err
        tagList(
          tags$div(class = "code-title", sprintf("Performance (%d passing test%s measured)", as.integer(m$tests_measured %||% 0), if (identical(m$tests_measured, 1L)) "" else "s")),
          kpi_row(kpi(sprintf("%.2f ms", m$runtime_ms), "your time", COL$pri),
                  kpi(sprintf("%.2f ms", m$ref_runtime_ms), "reference time", COL$ok),
                  kpi(if (is.na(tr)) "—" else sprintf("%.1f×", tr), "time vs reference", colr(tr))),
          kpi_row(kpi(sprintf("%.1f KB", m$memory_kb), "your peak memory", COL$pri),
                  kpi(sprintf("%.1f KB", m$ref_memory_kb), "reference memory", COL$ok),
                  kpi(if (is.na(mr)) "—" else sprintf("%.1f×", mr), "memory vs reference", colr(mr))),
          hint(sprintf("Slowest test: %s (%.2f ms; reference %s ms). Submit includes the large inputs, which say most about speed.",
                       m$slowest_test %||% "—", m$slowest_ms %||% 0, if (is.null(m$slowest_ref_ms)) "—" else sprintf("%.2f", m$slowest_ref_ms))))
      })
      output[[I("hist")]] <- renderUI({
        rv$tick
        d <- lc_runs(cur())
        if (!nrow(d)) return(NULL)
        tagList(tags$div(class = "code-title", style = "margin-top:12px;", sprintf("Your runs of this algorithm (%d) — saved in %s", nrow(d), bq_table_name("lc150_runs"))),
                plotlyOutput(ns(I("histplot")), height = "230px"))
      })
      output[[I("histplot")]] <- renderPlotly({
        rv$tick
        d <- lc_runs(cur()); req(nrow(d) > 0)
        d <- d[order(d$id), , drop = FALSE]; d$n <- seq_len(nrow(d))
        lab <- sprintf("#%d %s · %s<br>%s / %s tests", d$n, d$mode, d$verdict, d$passed, d$total)
        plot_ly(d, x = ~n) %>%
          add_trace(y = ~runtime_ms, type = "scatter", mode = "lines+markers", name = "time (ms)", text = lab, hoverinfo = "text+y",
                    marker = list(color = ifelse(d$verdict == "Accepted", COL$ok, COL$err), size = 9), line = list(color = COL$pri)) %>%
          add_trace(y = ~memory_kb, type = "scatter", mode = "lines+markers", name = "memory (KB)", yaxis = "y2", text = lab, hoverinfo = "text+y",
                    line = list(color = COL$warn, dash = "dot"), marker = list(color = COL$warn)) %>%
          dsa_layout(xt = "run", yt = "time (ms)", legend = TRUE) %>%
          layout(yaxis2 = list(overlaying = "y", side = "right", title = "memory (KB)", showgrid = FALSE), xaxis = list(dtick = 1))
      })
    })
  })
}
