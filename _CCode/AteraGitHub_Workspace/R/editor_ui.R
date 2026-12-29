# ============================================================================
# ATERA GITHUB WORKSPACE - Code > Editor & Claude Code (module "ed")
#                          Connections > Claude Code (module "cc")
# ============================================================================

ACE_MODES <- c(r = "r", R = "r", rmd = "markdown", qmd = "markdown", py = "python", js = "javascript", mjs = "javascript", cjs = "javascript",
               ts = "typescript", tsx = "typescript", jsx = "javascript", json = "json", md = "markdown", yml = "yaml", yaml = "yaml",
               html = "html", htm = "html", css = "css", php = "php", dart = "dart", sh = "sh", bash = "sh", ps1 = "powershell",
               psm1 = "powershell", sql = "sql", xml = "xml", svg = "xml", kt = "kotlin", java = "java", go = "golang", rb = "ruby",
               toml = "toml", bat = "batchfile", cmd = "batchfile", ini = "ini", cfg = "ini", txt = "text")
ace_mode_for <- function(path) {
  if (grepl("(^|/)Dockerfile$", path)) return("dockerfile")
  e <- tolower(tools::file_ext(path)); ACE_MODES[[e]] %||% "text"
}
is_binary_file <- function(p) { b <- readBin(p, "raw", n = 8000); any(b == as.raw(0)) }

repo_files <- function(repo) {
  a <- git(c("ls-files"), wd = repo, timeout = 30)$stdout
  b <- git(c("ls-files", "--others", "--exclude-standard"), wd = repo, timeout = 30)$stdout
  f <- unique(c(strsplit(a, "\n")[[1]], strsplit(b, "\n")[[1]])); sort(f[nzchar(f)])
}
safe_repo_path <- function(repo, rel) {
  p <- normalizePath(file.path(repo, rel), winslash = "/", mustWork = FALSE)
  if (!inside_workspace(p, repo) || grepl("(^|/)\\.git(/|$)", rel)) stop("That path is outside the repository.")
  p
}
read_text_file <- function(p) {
  if (file.size(p) > 2 * 1024^2) stop("This file is larger than 2 MB; open it in another editor.")
  if (is_binary_file(p)) stop("This is not a text file.")
  raw <- readBin(p, "raw", file.size(p)); txt <- rawToChar(raw); Encoding(txt) <- "UTF-8"
  list(text = gsub("\r\n", "\n", txt, fixed = TRUE), eol = if (grepl("\r\n", txt, fixed = TRUE)) "\r\n" else "\n")
}
write_text_file <- function(p, text, eol = "\n") {
  if (eol == "\r\n") text <- gsub("\n", "\r\n", gsub("\r\n", "\n", text, fixed = TRUE), fixed = TRUE)
  tmp <- paste0(p, ".atera-tmp"); con <- file(tmp, "wb"); writeBin(charToRaw(enc2utf8(text)), con); close(con)
  if (!file.rename(tmp, p)) { file.copy(tmp, p, overwrite = TRUE); unlink(tmp) }
}
text_has_secret <- function(text) any(vapply(SECRET_PATTERNS, function(pt) grepl(pt, text, perl = TRUE), TRUE))

# ---------------------------------------------------------------- Connections > Claude Code
cc_ui <- function(id, S) {
  ns <- NS(id)
  list("Sign-in & usage" = layout_columns(col_widths = c(6, 6),
    card(card_header("Claude Code on the web (recommended, nothing to install)"),
      p("Uses your ", tags$b("Claude account and its plan"), " (Pro, Max, Team). No API key and no extra charge: ",
        "each session counts toward your plan's usage like any other Claude Code session."),
      tags$ol(class = "small",
        tags$li("Open claude.ai/code and sign in with your Claude account."),
        tags$li("When it asks, connect GitHub ", tags$b("as the NEW account"), " (sign out of the other GitHub account in that browser first)."),
        tags$li("Install the Claude GitHub App on the new account's private repositories."),
        tags$li("Then use 'Editor & Claude Code': your prompt and repository open there ready to start.")),
      div(class = "d-flex flex-wrap gap-1",
        tags$a(href = "https://claude.ai/code", target = "_blank", class = "btn btn-primary btn-sm", icon("up-right-from-square"), " Open claude.ai/code"),
        tags$a(href = "https://github.com/apps/claude/installations/new", target = "_blank", class = "btn btn-outline-secondary btn-sm",
               icon("github"), " Install the Claude GitHub App")),
      textInput(ns("env_name"), "Cloud environment to preselect (optional, e.g. Default)", S$claude_environment),
      actionButton(ns("save_env"), "Save", class = "btn-sm"),
      p(class = "small text-muted mt-2", "Cloud sessions clone from GitHub: commit and push first so Claude sees your latest code. ",
        "The app warns you when something isn't pushed.")),
    card(card_header("Claude Code on this computer (optional)"),
      p(class = "small", "Only if Claude Code is installed. The app runs it signed in with your ", tags$b("Claude account"),
        ", removes any API-key variables from its environment (they would override the account) and never uses bare mode."),
      uiOutput(ns("local_status")),
      div(class = "d-flex flex-wrap gap-1",
        actionButton(ns("check"), "Check sign-in", icon = icon("rotate")),
        actionButton(ns("login"), "Sign in with my Claude account", class = "btn-primary", icon = icon("right-to-bracket")),
        tags$a(href = "https://code.claude.com/docs/en/setup", target = "_blank", class = "btn btn-outline-secondary btn-sm",
               icon("download"), " How to install Claude Code")),
      uiOutput(ns("login_msg")))))
}

cc_server <- function(id, app) {
  moduleServer(id, function(input, output, session) {
    note <- function(type, ...) div(class = paste0("alert alert-", type, " mt-2 small"), style = "white-space:pre-wrap", ...)
    refresh <- function() {
      st <- claude_status(); st$version <- if (st$installed) claude_version() else ""
      st$api_vars <- api_key_vars_present(); app$cc <- st; app$tick <- isolate(app$tick) + 1
    }
    observeEvent(TRUE, once = TRUE, refresh())
    observeEvent(input$check, withProgress(message = "Checking Claude Code...", refresh()))
    observeEvent(input$login, {
      r <- claude_login_window()
      output$login_msg <- renderUI(note(if (r$ok) "info" else "warning", r$msg))
    })
    observeEvent(input$save_env, { s <- app$s; s$claude_environment <- trimws(input$env_name); save_settings(s); app$s <- s
      showNotification("Saved.", type = "message") })
    output$local_status <- renderUI({
      st <- app$cc; if (is.null(st)) return(NULL)
      tagList(
        if (!st$installed) note("info", st$text) else tagList(
          note(if (isTRUE(st$signed_in)) "success" else "warning",
               if (isTRUE(st$signed_in)) "Signed in with a Claude account." else "Not signed in with a Claude account yet.",
               if (nzchar(st$version)) paste0("\nVersion: ", st$version)),
          tags$details(tags$summary(class = "small", "Details from 'claude auth status'"), pre_box(st$text))),
        if (length(st$api_vars)) note("warning", "These variables are set on this computer: ", paste(st$api_vars, collapse = ", "),
          ". They would make Claude Code bill an API key instead of your plan. The app removes them when it runs Claude Code, ",
          "but other tools (terminal, VS Code) would still use them."))
    })
  })
}

# ---------------------------------------------------------------- Code > Editor & Claude Code
editor_ui <- function(id) {
  ns <- NS(id)
  layout_columns(col_widths = c(3, 6, 3),
    card(card_header("Files"),
      selectInput(ns("repo"), "Repository", choices = NULL, width = "100%"),
      textInput(ns("filter"), NULL, placeholder = "Filter files...", width = "100%"),
      div(class = "d-flex flex-wrap gap-1",
        actionButton(ns("new_file"), "New file", icon = icon("file-circle-plus"), class = "btn-sm"),
        actionButton(ns("reload"), "Refresh", icon = icon("rotate"), class = "btn-sm")),
      uiOutput(ns("files"))),
    card(card_header(uiOutput(ns("file_title"), inline = TRUE)),
      div(id = ns("code"), class = "atera-ace", `data-mode` = "text", style = "height:62vh"),
      div(class = "d-flex flex-wrap gap-1 mt-2",
        actionButton(ns("save"), "Save (Ctrl+S)", class = "btn-primary", icon = icon("floppy-disk")),
        actionButton(ns("revert"), "Revert", icon = icon("rotate-left")),
        actionButton(ns("diff"), "Changes since last commit", icon = icon("code-compare")),
        actionButton(ns("go_commit"), "Commit & push...", icon = icon("upload"))),
      uiOutput(ns("ed_msg"))),
    card(card_header("Ask Claude Code"),
      selectInput(ns("template"), "Start from", choices = c("(write your own)" = "", PROMPT_TEMPLATES), width = "100%"),
      textAreaInput(ns("task"), "What should Claude do?", rows = 5, width = "100%"),
      checkboxInput(ns("with_file"), "Mention the open file", TRUE),
      checkboxInput(ns("with_sel"), "Include the selected code", TRUE),
      radioButtons(ns("where"), "Run it", choices = c("On the web (claude.ai/code, your plan)" = "web",
                                                     "On this computer (Claude Code, your account)" = "local"), selected = "web"),
      radioButtons(ns("mode"), "Claude may", choices = c("Plan only (no changes)" = "plan", "Edit files" = "acceptEdits"), selected = "plan", inline = TRUE),
      div(class = "d-flex flex-wrap gap-1",
        actionButton(ns("ask"), "Ask Claude Code", class = "btn-success", icon = icon("wand-magic-sparkles")),
        actionButton(ns("stop"), "Stop", icon = icon("stop"), class = "btn-sm")),
      uiOutput(ns("ask_msg")),
      div(id = ns("stream"), class = "at-stream mt-2", textOutput(ns("stream_txt"), container = div))))
}

editor_server <- function(id, app) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    st <- reactiveValues(files = character(), file = NULL, eol = "\n", dirty = FALSE, msg = NULL, ask = NULL,
                         proc = NULL, lines = character(), loading = FALSE)
    note <- function(type, ...) div(class = paste0("alert alert-", type, " mt-2 small"), style = "white-space:pre-wrap", ...)

    observe({ app$tick
      r <- list_repos(app$s$workspace)
      updateSelectInput(session, "repo", choices = setNames(r, basename(r)), selected = isolate(input$repo) %||% r[1])
    })
    load_list <- function() { req(input$repo); st$files <- tryCatch(repo_files(input$repo), error = function(e) character()) }
    observeEvent(input$repo, { load_list(); st$file <- NULL; st$dirty <- FALSE
      session$sendCustomMessage("ace_set", list(id = ns("code"), text = "", mode = "text")) })
    observeEvent(input$reload, load_list())
    output$files <- renderUI({
      f <- st$files; q <- trimws(input$filter %||% "")
      if (nzchar(q)) f <- f[grepl(q, f, fixed = TRUE, ignore.case = TRUE) | grepl(tolower(q), tolower(f), fixed = TRUE)]
      if (!length(f)) return(p(class = "small text-muted mt-2", "No files."))
      shown <- head(f, 800)
      div(class = "at-files mt-2", lapply(shown, function(x) {
        d <- dirname(x)
        tags$a(class = paste("at-file", if (identical(x, st$file)) "active"), `data-path` = x, `data-input` = ns("open"), title = x,
               if (d != ".") span(class = "at-dir", paste0(d, "/")), basename(x))
      }), if (length(f) > 800) p(class = "small text-muted p-2", length(f) - 800, " more: use the filter."))
    })

    open_file <- function(rel) {
      tryCatch({
        p <- safe_repo_path(input$repo, rel); x <- read_text_file(p)
        st$file <- rel; st$eol <- x$eol; st$dirty <- FALSE; st$msg <- NULL
        session$sendCustomMessage("ace_set", list(id = ns("code"), text = x$text, mode = ace_mode_for(rel)))
      }, error = function(e) st$msg <- note("warning", conditionMessage(e)))
    }
    observeEvent(input$open, {
      if (isTRUE(st$dirty)) {
        showModal(modalDialog(title = "Unsaved changes", paste0("Discard the changes to ", st$file, "?"),
          footer = tagList(modalButton("Keep editing"), actionButton(ns("discard_open"), "Discard and open", class = "btn-danger"))))
        st$pending <- input$open
      } else open_file(input$open)
    })
    observeEvent(input$discard_open, { removeModal(); open_file(st$pending) })
    observeEvent(input$code_dirty, if (!is.null(st$file)) st$dirty <- TRUE)
    output$file_title <- renderUI({
      if (is.null(st$file)) return(span("Open a file from the list"))
      span(span(class = "mono", style = "color:#fff", st$file), if (isTRUE(st$dirty)) span(class = "at-dirty", " \u25CF unsaved"))
    })

    do_save <- function(text) {
      req(st$file)
      tryCatch({
        p <- safe_repo_path(input$repo, st$file); write_text_file(p, text, st$eol); st$dirty <- FALSE
        st$msg <- if (text_has_secret(text)) note("warning", "Saved. This file looks like it contains a private key or token: ",
                                                  "the app will block pushing it. Keep keys in your keys folder instead.")
                  else note("success", "Saved ", st$file, " at ", format(Sys.time(), "%H:%M:%S"), ".")
      }, error = function(e) st$msg <- note("danger", conditionMessage(e)))
    }
    observeEvent(input$save, session$sendCustomMessage("ace_get", list(id = ns("code"), purpose = "save")))
    observeEvent(input$code_save, do_save(input$code_save$text))
    observeEvent(input$revert, { req(st$file); open_file(st$file) })
    observeEvent(input$diff, {
      req(st$file)
      d <- git(c("diff", "HEAD", "--", st$file), wd = input$repo)$stdout
      showModal(modalDialog(title = paste("Changes in", st$file), size = "l", easyClose = TRUE,
                            pre_box(if (nzchar(d)) d else "No changes since the last commit (save first if you just edited).")))
    })
    observeEvent(input$go_commit, session$sendCustomMessage("go_section", "sec_repo"))
    observeEvent(input$new_file, showModal(modalDialog(title = "New file",
      textInput(ns("new_path"), "Path inside the repository", placeholder = "R/new_script.R", width = "100%"),
      footer = tagList(modalButton("Cancel"), actionButton(ns("new_ok"), "Create", class = "btn-primary")))))
    observeEvent(input$new_ok, {
      rel <- gsub("\\\\", "/", trimws(input$new_path)); if (!nzchar(rel)) return()
      tryCatch({
        p <- safe_repo_path(input$repo, rel); if (file.exists(p)) stop("That file already exists.")
        dir.create(dirname(p), recursive = TRUE, showWarnings = FALSE); write_text_file(p, "")
        removeModal(); load_list(); open_file(rel)
      }, error = function(e) showNotification(conditionMessage(e), type = "error"))
    })
    output$ed_msg <- renderUI(st$msg)

    # ---------------------------------------------------------- Claude Code
    observeEvent(input$template, if (nzchar(input$template)) updateTextAreaInput(session, "task", value = input$template))
    observeEvent(input$ask, {
      if (!nzchar(trimws(input$task))) return(showNotification("Write what Claude should do.", type = "warning"))
      session$sendCustomMessage("ace_get", list(id = ns("code"), purpose = "claude"))
    })
    observeEvent(input$code_claude, {
      req(input$repo)
      prompt <- build_prompt(input$task, if (isTRUE(input$with_file)) st$file %||% "" else "",
                             if (isTRUE(input$with_sel)) input$code_claude$sel %||% "" else "",
                             if (input$mode == "plan") "Plan only: describe the changes, don't edit files yet." else "")
      info <- repo_info(input$repo, app$s)
      if (input$where == "web") {
        slug <- github_slug(info$remote)
        gaps <- cloud_gaps(info)
        u <- claude_web_url(prompt, slug, app$s$claude_environment %||% "")
        if (u$truncated) session$sendCustomMessage("copy", prompt)
        session$sendCustomMessage("open_url", list(url = u$url))
        st$ask <- tagList(note("success", "Opened Claude Code on the web", if (nzchar(slug)) paste0(" with ", slug), ". Check the prompt and press Enter there."),
          if (u$truncated) note("info", "Your request was long: the full text is on your clipboard."),
          if (length(gaps)) note("warning", paste("-", gaps, collapse = "\n"), "\nPush from 'Commit & push' so the web session sees your latest code."))
      } else {
        if (!nzchar(find_claude())) { st$ask <- note("warning", "Claude Code is not installed on this computer. Use 'On the web', or install it (Connections > Claude Code)."); return() }
        cs <- app$cc
        if (!is.null(cs) && isFALSE(cs$signed_in)) st$ask <- note("warning", "Claude Code doesn't look signed in with a Claude account. Use Connections > Claude Code > 'Sign in'.")
        if (!is.null(st$proc) && st$proc$is_alive()) return(showNotification("Claude Code is already running.", type = "warning"))
        if (input$mode == "acceptEdits" && isTRUE(st$dirty)) do_save(input$code_claude$text)
        apply_repo_settings(input$repo, app$s)
        st$lines <- c(sprintf("$ claude -p ... --permission-mode %s   (in %s)", input$mode, basename(input$repo)))
        st$proc <- tryCatch(claude_start(input$repo, prompt, input$mode), error = function(e) { st$ask <- note("danger", conditionMessage(e)); NULL })
        if (!is.null(st$proc)) st$ask <- note("info", "Claude Code is working in ", basename(input$repo), "...")
      }
    })
    observe({
      p <- st$proc; req(p)
      invalidateLater(600)
      out <- tryCatch(p$read_output_lines(), error = function(e) character())
      err <- tryCatch(p$read_error_lines(), error = function(e) character())
      if (length(out)) st$lines <- c(isolate(st$lines), claude_parse_lines(out))
      if (length(err)) st$lines <- c(isolate(st$lines), paste("!", err))
      if (!p$is_alive()) {
        rest <- tryCatch(p$read_all_output_lines(), error = function(e) character())
        if (length(rest)) st$lines <- c(isolate(st$lines), claude_parse_lines(rest))
        st$proc <- NULL
        st$ask <- note("success", "Claude Code finished. Review the changes before committing.")
        load_list()
        if (!is.null(isolate(st$file)) && !isTRUE(isolate(st$dirty))) open_file(isolate(st$file))
      }
    })
    observeEvent(input$stop, { if (!is.null(st$proc)) { st$proc$kill(); st$proc <- NULL; st$ask <- note("info", "Stopped.") } })
    output$ask_msg <- renderUI(st$ask)
    output$stream_txt <- renderText(paste(tail(st$lines, 400), collapse = "\n"))
  })
}
