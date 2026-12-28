# R/nb_page.R — live Notebook Builder (group 8). Runs practice/nb_builder/notebook_builder.py as a background process.
# The Claude key is read in place (claude.R) and passed to the worker only through the process environment; it is never written.

NB_DIR <- function() { d <- file.path(DATA_DIR, "nb_runs"); dir.create(d, showWarnings = FALSE, recursive = TRUE); normalizePath(d, winslash = "/") }
NB_SCRIPT <- function() normalizePath(file.path(APP_DIR, "practice", "nb_builder", "notebook_builder.py"), winslash = "/", mustWork = FALSE)
nb_read <- function(path) tryCatch(jsonlite::fromJSON(path, simplifyVector = FALSE), error = function(e) NULL)
nb_control <- function(run, cmd) jsonlite::write_json(list(command = cmd, timestamp = format(Sys.time())), file.path(run, "control.json"), auto_unbox = TRUE)
nb_runs <- function() { d <- list.dirs(NB_DIR(), recursive = FALSE); d <- d[file.exists(file.path(d, "launch_config.json"))]; rev(sort(d)) }
nb_pkgs <- function() { p <- python_info(); if (!isTRUE(p$ok)) return(list(ok = FALSE, msg = "Python 3.8+ not found (set AF_PYTHON)."))
  chk <- function(m) { o <- tryCatch(suppressWarnings(system2(p$cmd, c(p$pre, "-c", shQuote(paste("import", m))), stdout = TRUE, stderr = TRUE, timeout = 20)), error = function(e) "err"); is.null(attr(o, "status")) && !any(grepl("Error", o)) }
  list(ok = TRUE, py = paste(p$cmd, p$version), anthropic = chk("anthropic"), jupyter = chk("jupyter_client"), ipykernel = chk("ipykernel")) }

NB_DEMO_PLAN <- list(total_cells_estimate = 5, context_notes = "Demo plan (no API calls).", outline = list(
  list(cell = 1, title = "Create a small sales dataset", packages = list("random"), complexity = "low"), list(cell = 2, title = "Summary statistics by region", packages = list(), complexity = "low"),
  list(cell = 3, title = "Monthly trend", packages = list(), complexity = "medium"), list(cell = 4, title = "Save the summary to CSV", packages = list("csv"), complexity = "low"),
  list(cell = 5, title = "Key findings", packages = list(), complexity = "low")))
NB_PLANNER_SYSTEM <- "You are an expert Python data scientist. Given a notebook specification, produce a task plan. Respond ONLY with JSON: {\"total_cells_estimate\": <int>, \"outline\": [{\"cell\": 1, \"title\": \"...\", \"packages\": [\"...\"], \"complexity\": \"low|medium|high\"}], \"context_notes\": \"...\"}"
NB_SPEC_DEFAULT <- "Build a notebook that loads the classic Iris dataset from scikit-learn, shows summary statistics per species, plots petal length against petal width coloured by species, trains a logistic regression with a train/test split, and reports accuracy and a confusion matrix."
NB_STEP <- c(planner = 1, writer = 2, human = 6, kernel = 4, verifier = 5)

nb_page_ui <- function(t, g) { ns <- NS(t$id)
  page_shell(t, g, c("Writer \u2192 kernel \u2192 verifier", "Real Jupyter kernel", "Human checkpoints", "Circuit breakers", "Demo mode without a key"), list(
    tabPanel("\u2699 Setup & launch", value = "setup", fluidRow(
      column(5, af_card("Environment", icon_txt = "\U0001F40D", uiOutput(ns("env")), actionButton(ns("recheck"), "Check again", class = "af-btn-ghost")),
                af_card("Mode", icon_txt = "\U0001F39B", radioButtons(ns("mode"), NULL, c("Demo (scripted agents, no API calls)" = "demo", "Live with Claude" = "live"), "demo"),
                        selectInput(ns("model"), "Claude model (live mode)", setNames(names(CLAUDE_MODELS), CLAUDE_MODELS), width = "100%"),
                        fluidRow(column(6, numericInput(ns("p_in"), "Input $ / M tokens", 3, min = 0)), column(6, numericInput(ns("p_out"), "Output $ / M tokens", 15, min = 0))),
                        tags$p(class = "af-muted", "Set these to your model's current prices; the cost cap uses them."))),
      column(7, af_card("Notebook specification", icon_txt = "\U0001F4DD", textAreaInput(ns("spec"), NULL, NB_SPEC_DEFAULT, rows = 6, width = "100%"),
                        textInput(ns("ctx"), "Context folder (optional; files are read once)", "", placeholder = "C:/projects/iris/context", width = "100%")),
                af_card("Circuit breakers", icon_txt = "\U0001F6D1", fluidRow(column(4, numericInput(ns("max_cost"), "Cost cap ($)", 2, min = 0.05, step = 0.25)), column(4, numericInput(ns("max_tok"), "Token cap", 300000, min = 1000, step = 10000)),
                                                                     column(4, numericInput(ns("retries"), "Retries per cell", 3, min = 0, max = 8))),
                        fluidRow(column(4, numericInput(ns("consec"), "Consecutive-fail stop", 3, min = 1, max = 10)), column(4, numericInput(ns("ck_to"), "Checkpoint timeout (s)", 600, min = 30)),
                                 column(4, tags$div(style = "padding-top:24px", checkboxInput(ns("review"), "Review every cell", FALSE))))),
                af_card("Launch", icon_txt = "\U0001F680", tags$div(class = "af-btns", actionButton(ns("plan"), "1 \u00B7 Plan", class = "af-btn-ghost"), actionButton(ns("run"), "2 \u00B7 Build notebook", class = "af-btn")),
                        fluidRow(column(8, selectInput(ns("resume_pick"), "Or resume a run", c("(choose)" = ""), width = "100%")), column(4, tags$div(style = "padding-top:24px", actionButton(ns("resume"), "Resume", class = "af-btn-ghost")))),
                        uiOutput(ns("launch_msg")), uiOutput(ns("plan_tbl")))))),
    tabPanel("\U0001F4E1 Monitor", value = "mon", uiOutput(ns("ckpt")), uiOutput(ns("kpis")), uiOutput(ns("bar")),
             fluidRow(column(7, af_card("Live architecture", icon_txt = "\U0001F9ED", flow_ui(nb_live_flow(), id = ns("liveflow")))),
                      column(5, af_card("Controls", icon_txt = "\U0001F39B", tags$div(class = "af-btns", actionButton(ns("pause"), "Pause", class = "af-btn-ghost"), actionButton(ns("cont"), "Continue", class = "af-btn-ghost"), actionButton(ns("stop"), "Stop", class = "af-btn-ghost")), uiOutput(ns("state"))),
                             af_card("Run log", icon_txt = "\U0001F4DC", uiOutput(ns("log")))))),
    tabPanel("\U0001F4D3 Outputs", value = "out", uiOutput(ns("outputs"))),
    tabPanel("\U0001F9ED How it works", value = "how", af_card("Architecture", flow_ui(NB_CASE$diagram)), af_card("Components", flow_parts_table(NB_CASE$diagram)),
             callout("Generated code runs on your computer with your permissions. Use a dedicated virtual environment. Leave the static guard and checkpoints on, and read every high-risk cell before accepting it. The case study in <b>Capstone & Roadmap</b> explains each design decision.", "warn"))))
}
nb_live_flow <- function() { f <- NB_CASE$diagram; f$ambient <- TRUE; f$autoplay <- FALSE; f$title <- "Live run"; f }

nb_page_server <- function(t, g) moduleServer(t$id, function(input, output, session) {
  ns <- session$ns; run <- reactiveVal(NULL); plan <- reactiveVal(NULL); msg <- reactiveVal(""); envtick <- reactiveVal(0); last_agent <- reactiveVal("")
  env <- reactive({ envtick(); nb_pkgs() })
  observeEvent(input$recheck, { .py$info <- NULL; envtick(envtick() + 1) })
  observe({ updateSelectInput(session, "model", selected = .cl$model) })
  observe({ invalidateLater(10000); r <- nb_runs(); updateSelectInput(session, "resume_pick", choices = c("(choose)" = "", setNames(r, basename(r))), selected = isolate(input$resume_pick)) })
  output$env <- renderUI({ e <- env(); if (!isTRUE(e$ok)) return(callout(e$msg, "warn"))
    yn <- function(x, lab) tags$li(if (isTRUE(x)) "\u2705" else "\u274C", " ", tags$code(lab))
    tagList(tags$p(tags$b("Python: "), e$py), tags$ul(class = "af-list", yn(e$jupyter, "jupyter_client"), yn(e$ipykernel, "ipykernel"), yn(e$anthropic, "anthropic (live mode only)")),
            if (!isTRUE(e$jupyter) || !isTRUE(e$ipykernel)) callout("Install with <code>pip install jupyter_client ipykernel</code>. Until then the worker uses an in-process fallback executor.", "tip"),
            kpi_row(kpi(if (claude_has_key()) "Key found" else "No key", if (claude_has_key()) .cl$from else "live mode needs a key", if (claude_has_key()) PAL$ok else PAL$warn))) })
  observeEvent(input$plan, {
    if (input$mode == "demo") { plan(NB_DEMO_PLAN); msg("Demo plan ready. In demo mode the worker uses its own scripted plan."); return() }
    if (!claude_has_key()) { msg("<b>No Claude key.</b> Add one on the Claude Connection page or use demo mode."); return() }
    r <- withProgress(message = "Claude is planning the notebook", claude_call(paste0("Spec:\n", input$spec), system = NB_PLANNER_SYSTEM, max_tokens = 1500, model = input$model, temperature = 0.2))
    if (!isTRUE(r$ok)) { msg(paste("<b>Planning failed:</b>", esc(r$error))); return() }
    p <- tryCatch(jsonlite::fromJSON(extract_json(r$text), simplifyVector = FALSE), error = function(e) NULL)
    if (is.null(p$outline)) { msg("<b>Planning failed:</b> the reply was not a valid plan."); return() }
    plan(p); msg(sprintf("Plan ready: %d cells. Review it, then press <b>Build notebook</b>.", length(p$outline))); log_event("nb", t$id, "plan", 1, 1) })
  output$plan_tbl <- renderUI({ p <- plan(); if (is.null(p)) return(NULL)
    html_table(data.frame(Cell = vapply(p$outline, function(x) as.character(x$cell %||% ""), ""), Title = vapply(p$outline, function(x) esc(x$title %||% ""), ""),
                          Packages = vapply(p$outline, function(x) paste(unlist(x$packages), collapse = ", "), ""), Complexity = vapply(p$outline, function(x) x$complexity %||% "", ""), stringsAsFactors = FALSE)) })
  output$launch_msg <- renderUI({ m <- msg(); if (nzchar(m)) callout(m, if (grepl("fail|No Claude|not", m)) "warn" else "info") })
  launch <- function(dir, resume = FALSE) {
    e <- env(); if (!isTRUE(e$ok)) { msg("Python was not found."); return(FALSE) }
    live <- input$mode == "live"
    if (live && !claude_has_key()) { msg("<b>No Claude key.</b> Add one on the Claude Connection page or use demo mode."); return(FALSE) }
    if (live && !isTRUE(e$anthropic)) { msg("Live mode needs the <code>anthropic</code> package: <code>pip install anthropic</code>."); return(FALSE) }
    if (!resume) jsonlite::write_json(list(run_dir = dir, spec = input$spec, plan = if (live) plan() else NULL, model = input$model, mock = !live, context_dir = input$ctx %||% "",
        max_cost_usd = input$max_cost, max_tokens = input$max_tok, max_retries = input$retries, max_consec_fails = input$consec, review_every = isTRUE(input$review),
        checkpoint_timeout = input$ck_to, price_in = input$p_in, price_out = input$p_out, kernel_name = "python3"), file.path(dir, "launch_config.json"), auto_unbox = TRUE, null = "null", pretty = TRUE)
    nb_control(dir, "run"); p <- python_info()
    old <- Sys.getenv("ANTHROPIC_API_KEY", NA)
    if (live) Sys.setenv(ANTHROPIC_API_KEY = .cl$key)
    ok <- tryCatch({ system2(p$cmd, c(p$pre, shQuote(NB_SCRIPT()), "--launch-config", shQuote(file.path(dir, "launch_config.json")), if (resume) "--resume"),
                             wait = FALSE, stdout = file.path(dir, "worker_stdout.txt"), stderr = file.path(dir, "worker_stderr.txt")); TRUE }, error = function(e) { msg(conditionMessage(e)); FALSE })
    if (live) { if (is.na(old)) Sys.unsetenv("ANTHROPIC_API_KEY") else Sys.setenv(ANTHROPIC_API_KEY = old) }
    if (ok) { run(dir); updateTabsetPanel(session, "sub", selected = "mon"); log_event("nb", t$id, if (resume) "resume" else if (live) "run_live" else "run_demo", 1, 1) }
    ok }
  observeEvent(input$run, { slug <- substr(gsub("[^a-z0-9]+", "-", tolower(input$spec)), 1, 24)
    dir <- file.path(NB_DIR(), paste0(format(Sys.time(), "%Y-%m-%d_%H%M%S_"), if (input$mode == "demo") "demo" else gsub("^-|-$", "", slug))); dir.create(dir, recursive = TRUE); launch(normalizePath(dir, winslash = "/")) })
  observeEvent(input$resume, { req(nzchar(input$resume_pick)); launch(input$resume_pick, resume = TRUE) })
  for (cmd in c("pause", "cont", "stop")) local({ c0 <- cmd; observeEvent(input[[c0]], { req(run()); nb_control(run(), c(pause = "pause", cont = "run", stop = "stop")[[c0]]) }) })
  observeEvent(input$ck_accept, { req(run()); nb_control(run(), "checkpoint_accept") })
  observeEvent(input$ck_skip, { req(run()); nb_control(run(), "checkpoint_skip") })
  observeEvent(input$ck_abort, { req(run()); nb_control(run(), "stop") })
  prog <- reactive({ r <- run(); if (is.null(r)) return(NULL); pr <- nb_read(file.path(r, "progress.json")); if (is.null(pr) || pr$status %in% c("running", "paused", "checkpoint")) invalidateLater(1500); pr })
  observe({ p <- prog(); a <- p$current_agent %||% "idle"; if (!identical(a, last_agent())) { last_agent(a)
    session$sendCustomMessage("af_flow_show", list(id = ns("liveflow"), i = if (a %in% names(NB_STEP)) NB_STEP[[a]] else -1)) } })
  output$kpis <- renderUI({ p <- prog(); if (is.null(p)) return(callout("No run yet. Start one in <b>Setup & launch</b>; demo mode needs no API key.", "info")); s <- p$stats %||% list()
    kpi_row(kpi(sprintf("%s / %s", s$cells_approved %||% 0, p$plan_total %||% "?"), "cells approved", PAL$ok), kpi(s$retries_total %||% 0, "retries", PAL$warn), kpi(s$cells_skipped %||% 0, "skipped", PAL$err),
            kpi(sprintf("$%.4f", s$cost_usd %||% 0), "cost so far", SERIES[2]), kpi(format((s$input_tokens %||% 0) + (s$output_tokens %||% 0), big.mark = ","), "tokens", PAL$mute), kpi(s$checkpoints %||% 0, "checkpoints", GROUP_COL[["g8"]])) })
  output$bar <- renderUI({ p <- prog(); req(p); f <- if ((p$plan_total %||% 0) > 0) (p$stats$cells_approved %||% 0) / p$plan_total else 0
    tagList(progress_bar(f, GROUP_COL[["g8"]], sprintf("%s \u00B7 %s", toupper(p$status %||% ""), p$message %||% ""))) })
  output$state <- renderUI({ p <- prog(); if (is.null(p)) return(NULL); tags$p(class = "af-muted", sprintf("Run: %s \u00B7 active component: %s \u00B7 updated %s", basename(run()), p$current_agent %||% "idle", substr(p$timestamp %||% "", 12, 19))) })
  output$ckpt <- renderUI({ p <- prog(); ck <- p$checkpoint; if (is.null(ck) || !identical(p$status, "checkpoint")) return(NULL)
    af_card(sprintf("Checkpoint: cell %s, %s", ck$cell, ck$title %||% ""), icon_txt = "\u270B",
      callout(sprintf("Reasons: <b>%s</b> (%s). Read the code; it has <b>not</b> been executed yet.", esc(paste(unlist(ck$reasons), collapse = ", ")), esc(ck$stage %||% "")), "warn"),
      tags$p(ck$explanation %||% ""), tags$pre(class = "af-pre", ck$code %||% ""),
      tags$div(class = "af-btns", actionButton(ns("ck_accept"), "Accept and execute", class = "af-btn"), actionButton(ns("ck_skip"), "Skip this cell", class = "af-btn-ghost"), actionButton(ns("ck_abort"), "Abort the run", class = "af-btn-ghost"))) })
  output$log <- renderUI({ prog(); r <- run(); if (is.null(r)) return(NULL); f <- file.path(r, "run.log"); if (!file.exists(f)) return(tags$p(class = "af-muted", "Waiting for the worker\u2026"))
    l <- tail(readLines(f, warn = FALSE, encoding = "UTF-8"), 120); col <- function(x) if (grepl(" ERROR ", x)) "#FCA5A5" else if (grepl(" WARN ", x)) "#FCD34D" else if (grepl(" OK | VERIFIER", x)) "#86EFAC" else if (grepl(" WRITER ", x)) "#C4B5FD" else if (grepl(" KERNEL ", x)) "#7DD3FC" else "#E2E8F0"
    err <- file.path(r, "worker_stderr.txt"); e <- if (file.exists(err)) grep("Error|Traceback|Exception", readLines(err, warn = FALSE), value = TRUE) else character(0); e <- tail(e, 6)
    tagList(tags$div(class = "af-pre", style = "max-height:420px;overflow:auto;background:#0B1220;white-space:normal;line-height:1.45", lapply(rev(l), function(x) tags$div(style = sprintf("color:%s;white-space:pre-wrap", col(x)), x))),
            if (length(e) && any(nzchar(e))) callout(paste("Worker stderr:", esc(paste(e, collapse = " | "))), "warn")) })
  output$outputs <- renderUI({ prog(); r <- run(); if (is.null(r)) return(callout("Outputs appear here as cells are approved.", "info")); s <- nb_read(file.path(r, "session.json")); cells <- s$approved_cells %||% list()
    if (!length(cells)) return(callout("No approved cells yet.", "info"))
    tagList(tags$div(class = "af-btns", downloadButton(ns("dl_nb"), "Download notebook.ipynb", class = "af-btn")),
            lapply(cells, function(c) af_card(sprintf("Cell %s \u00B7 %s", c$cell, c$title %||% ""), icon_txt = if (identical(c$risk, "high")) "\u26A0" else "\u2705",
              tags$p(c$explanation %||% ""), tags$details(tags$summary(sprintf("Code (%s attempt%s, risk %s)", c$attempts %||% 1, if ((c$attempts %||% 1) > 1) "s" else "", c$risk %||% "?")), tags$pre(class = "af-pre", c$code %||% "")),
              if (nzchar(c$output %||% "")) tags$pre(class = "af-pre", style = "background:#F1F5F9;color:#0F172A", c$output)))) })
  output$dl_nb <- downloadHandler(filename = function() paste0(basename(run()), ".ipynb"), content = function(f) file.copy(file.path(run(), "notebook.ipynb"), f))
})
