# ============================================================================
# ATERA GITHUB WORKSPACE
# A desktop app for the NEW GitHub account that never touches the other one.
# Start: desktop icon (Windows) or  shiny::runApp()  in this folder.
# ============================================================================
suppressPackageStartupMessages({
  library(shiny); library(bslib)
})
source("R/engine.R", local = FALSE, encoding = "UTF-8")

APP_VERSION <- "2.0.0"
APP_TITLE <- "Atera GitHub"                  # must match launcher/common.ps1 ($AppTitle)
WHATS_NEW <- c(
  "New look: main tab groups in the sidebar, sections under them, and tabs inside each page (same design as Atera Operations Hub).",
  "Connections (API): GitHub account, BigQuery and Claude Code in one place, with live connection lights in the sidebar.",
  "BigQuery: service-account key from your keys folder, dataset and table browser, free previews, SQL editor with cost estimate and a spending cap.",
  "Editor & Claude Code: code editor with syntax highlighting, and 'Ask Claude Code' using your Claude account and plan (web or this computer), never an API key.",
  "Safety: pushing is blocked if the commits contain a private key, a service-account key or a token.")
STANDALONE <- identical(Sys.getenv("APP_STANDALONE"), "1")
.windows <- new.env(); .windows$open <- 0L
START_FINGERPRINT <- fingerprint_files()      # the OTHER account's files, as they were at start

volume_roots <- function() {
  v <- if (IS_WINDOWS) {
    d <- paste0(LETTERS, ":/"); d <- d[vapply(d, dir.exists, logical(1))]
    c(Home = user_home(), setNames(d, substr(d, 1, 2)))
  } else c(Home = user_home(), Root = "/")
  v[vapply(v, dir.exists, logical(1))]
}

theme <- bs_theme(version = 5, primary = "#008A82", secondary = "#5B6B7A", success = "#00A39A", info = "#17a2b8",
                  danger = "#e74c3c", warning = "#f39c12", base_font = font_collection("Segoe UI", "system-ui", "sans-serif"))

badge <- function(ok, yes, no) span(class = paste("badge", if (ok) "text-bg-success" else "text-bg-danger"), if (ok) yes else no)
pre_box <- function(x) tags$pre(class = "small bg-light p-2 border rounded", style = "white-space:pre-wrap;max-height:320px;overflow:auto", x)
for (f in c("R/skills.R", "R/skills_ui.R", "R/bigquery.R", "R/bigquery_ui.R", "R/claude_code.R", "R/editor_ui.R", "R/shell.R"))
  source(f, local = TRUE, encoding = "UTF-8")

ui <- function(req) {
  S <- load_settings()
  github_tabs <- list(
    "Account & key" = layout_columns(col_widths = c(6, 6),
      card(card_header("New account details"),
        p(class = "small text-muted", "Used only inside this app and in repositories it manages. Your other Git account stays exactly as it is."),
        textInput("name", "Name shown on commits", S$name),
        textInput("email", "Email for commits", S$email, placeholder = "12345678+user@users.noreply.github.com"),
        p(class = "small text-muted", "Tip: use the 'noreply' email from GitHub > Settings > Emails of the NEW account."),
        textInput("gh_user", "GitHub username of the NEW account", S$gh_user),
        textInput("key_path", "SSH key file for the new account", S$key_path),
        checkboxInput("port443", "Use port 443 (only if your network blocks SSH port 22)", isTRUE(S$port443)),
        actionButton("save", "Save details", class = "btn-primary", icon = icon("floppy-disk")),
        uiOutput("save_msg")),
      card(card_header("Connect to GitHub"),
        div(class = "step", "Step 1 - Key"), uiOutput("key_ui"),
        hr(), div(class = "step", "Step 2 - Add the key to the NEW account"),
        p("Sign in to github.com", tags$b(" as the new account"), ", open SSH keys, press 'New SSH key', paste the public key."),
        tags$a(href = "https://github.com/settings/ssh/new", target = "_blank", class = "btn btn-outline-secondary btn-sm",
               icon("up-right-from-square"), " Open GitHub > New SSH key"),
        hr(), div(class = "step", "Step 3 - Test"),
        actionButton("test", "Test connection", class = "btn-success", icon = icon("plug")),
        uiOutput("test_msg"))),
    "Other account (protected)" = card(card_header("Your other Git account (watched, never changed)"), uiOutput("other_ui")))

  ws_tabs <- list(
    "Repositories" = tagList(
      card(card_header("Folder where the new account's code is saved"),
        layout_columns(col_widths = c(7, 5),
          textInput("ws_path", NULL, S$workspace, width = "100%"),
          div(shinyFiles::shinyDirButton("ws_pick", "Choose folder...", "Choose the workspace folder", icon = icon("folder")),
              actionButton("ws_use", "Use this path", icon = icon("check")),
              actionButton("ws_open", "Open in Explorer", icon = icon("folder-tree")))),
        uiOutput("ws_msg")),
      card(card_header(div("Repositories in the workspace", actionButton("refresh", "Refresh", icon = icon("rotate"), class = "btn-sm float-end"))),
        tableOutput("repo_table"))),
    "Get or create" = layout_columns(col_widths = c(6, 6),
      card(card_header("Clone an existing repository"),
        textInput("clone_url", "Repository (owner/name or any GitHub address)", placeholder = "atera-analytics/website", width = "100%"),
        p(class = "small text-muted", "HTTPS addresses are converted to SSH automatically, so the other account's saved login is never used."),
        actionButton("clone", "Clone into workspace", class = "btn-primary", icon = icon("clone")),
        uiOutput("clone_out")),
      card(card_header("Start a new repository"),
        textInput("new_name", "Name", placeholder = "ops-app"),
        textInput("new_owner", "Owner on GitHub (your user or an organisation)"),
        checkboxInput("new_private", "Private on GitHub", TRUE),
        actionButton("new_local", "Create local repository", icon = icon("folder-plus")),
        hr(),
        p(tags$b("Optional: also create it on GitHub")),
        p(class = "small text-muted", "Needs a fine-grained token of the NEW account (Administration: read & write; for an organisation, created under that organisation).",
          "The token is kept in memory only, never saved, and cleared after use."),
        passwordInput("token", "Token", width = "100%"),
        actionButton("new_remote", "Create on GitHub and push", class = "btn-success", icon = icon("cloud-arrow-up")),
        tags$a(href = "https://github.com/new", target = "_blank", class = "btn btn-outline-secondary btn-sm",
               icon("up-right-from-square"), " Or create it on github.com (signed in as the new account)"),
        uiOutput("new_out"))))

  repo_page <- layout_columns(col_widths = c(4, 8),
    card(card_header("Repository"),
      selectInput("repo", NULL, choices = NULL, width = "100%"),
      uiOutput("repo_summary"),
      hr(),
      div(class = "d-flex flex-wrap gap-1",
        actionButton("r_status", "Status", icon = icon("list-check")),
        actionButton("r_fetch", "Fetch", icon = icon("cloud-arrow-down")),
        actionButton("r_pull", "Pull", icon = icon("download"))),
      hr(),
      textAreaInput("commit_msg", "Commit message", rows = 2, width = "100%"),
      div(class = "d-flex flex-wrap gap-1",
        actionButton("r_commit", "Save changes (commit all)", class = "btn-primary", icon = icon("check")),
        actionButton("r_push", "Push to GitHub", class = "btn-success", icon = icon("upload"))),
      hr(),
      div(class = "d-flex flex-wrap gap-1",
        actionButton("r_fix", "Apply new-account settings", icon = icon("user-check")),
        actionButton("r_remote", "Fix remote", icon = icon("link")),
        actionButton("r_log", "History", icon = icon("clock-rotate-left")))),
    card(card_header("Result"), uiOutput("repo_out")))

  sys_tabs <- list(
    "Activity log" = card(card_header(div("Every command the app ran", actionButton("log_refresh", "Refresh", class = "btn-sm float-end"))),
                          uiOutput("log_ui")),
    "What's new" = card(card_header(paste("Version", APP_VERSION)), tags$ul(lapply(WHATS_NEW, tags$li)),
                        p(class = "small text-muted", "Settings and keys live in ", span(class = "mono", state_dir()), ". Nothing is stored in the app folder.")))

  page_sidebar(
    window_title = APP_TITLE, theme = theme, fillable = FALSE,
    title = div(class = "at-topbar", tags$img(src = "brand_logo_atera.png"),
                span(class = "at-title", "Atera GitHub Workspace"),
                span(class = "at-ver", paste0("v", APP_VERSION, "  |  new GitHub account, BigQuery, Claude Code"))),
    sidebar = sidebar(width = 270, open = "desktop", sidebar_menu(), uiOutput("status_dock")),
    tags$head(tags$link(rel = "stylesheet", href = paste0("css/atera.css?v=", APP_VERSION)),
              tags$script(src = "ace/ace.js"), tags$script(src = "ace/ext-language_tools.js"), tags$script(src = "ace/ext-searchbox.js"),
              tags$script(src = paste0("js/atera.js?v=", APP_VERSION))),
    navset_hidden(id = "main",
      section_page("home", uiOutput("home_ui")),
      section_page("sec_github", github_tabs),
      section_page("sec_bq", bq_ui("bq", S)),
      section_page("sec_claude", cc_ui("cc", S)),
      section_page("sec_ws", ws_tabs),
      section_page("sec_repo", repo_page),
      section_page("sec_editor", editor_ui("ed")),
      section_page("sec_skills", div(class = "at-tabs", skills_ui("sk"))),
      section_page("sec_activity", sys_tabs))
  )
}

server <- function(input, output, session) {
  rv <- reactiveValues(s = load_settings(), verified = NULL, tick = 0, out = NULL, logtick = 0, bq = NULL, cc = NULL)
  bump <- function() rv$tick <- isolate(rv$tick) + 1
  write_isolation_files(isolate(rv$s))       # refresh the app-owned ssh_config / gitconfig

  note <- function(type, ...) div(class = paste0("alert alert-", type, " mt-2 small"), style = "white-space:pre-wrap", ...)
  need_git <- function() {
    if (nzchar(find_git())) return(TRUE)
    showModal(modalDialog(title = "Git is not installed", "Install Git for Windows from git-scm.com, then reopen the app.")); FALSE
  }
  need_account <- function() {
    p <- settings_problems(rv$s)
    if (!length(p)) return(TRUE)
    showModal(modalDialog(title = "Account details missing", paste(p, collapse = "\n"), "Fill them in on '1. Account' and press Save."))
    FALSE
  }

  # ---------------------------------------------------------- account
  observeEvent(input$save, {
    s <- rv$s
    s$name <- trimws(input$name); s$email <- trimws(input$email); s$gh_user <- trimws(input$gh_user)
    s$key_path <- normalizePath(path.expand(trimws(input$key_path)), winslash = "/", mustWork = FALSE)
    s$port443 <- isTRUE(input$port443)
    p <- settings_problems(s)
    if (length(p)) { output$save_msg <- renderUI(note("danger", paste(p, collapse = "\n"))); return() }
    save_settings(s); rv$s <- s; rv$verified <- NULL
    output$save_msg <- renderUI(note("success", "Saved. Settings live in ", tags$span(class = "mono", state_dir())))
    bump()
  })

  output$key_ui <- renderUI({
    rv$tick; s <- rv$s; k <- key_status(s)
    if (!k$private) return(tagList(
      p("No key yet at ", span(class = "mono", s$key_path)),
      actionButton("mk_key", "Create a new key for this account", class = "btn-primary", icon = icon("key")),
      p(class = "small text-muted mt-1", "Creates a new file only. Existing keys are never replaced.")))
    tagList(p(badge(TRUE, "Key found", ""), " ", span(class = "mono", s$key_path)),
      if (k$public) tagList(p("Public key (safe to share - paste this into GitHub):"),
        div(class = "mono bg-light p-2 border rounded", k$pub_text),
        actionButton("copy_pub", "Copy public key", icon = icon("copy"), class = "btn-sm mt-1"))
      else note("warning", "The .pub file is missing next to the key."))
  })
  observeEvent(input$copy_pub, {
    session$sendCustomMessage("copy", key_status(rv$s)$pub_text)
    showNotification("Public key copied.", type = "message")
  })
  observeEvent(input$mk_key, {
    if (!need_git() || !need_account()) return()
    tryCatch({ create_key(rv$s); showNotification("Key created.", type = "message") },
             error = function(e) showModal(modalDialog(title = "Key not created", conditionMessage(e))))
    bump()
  })
  observeEvent(input$test, {
    if (!need_git() || !need_account()) return()
    res <- withProgress(message = "Asking GitHub who this key belongs to...", test_identity(rv$s))
    rv$verified <- if (res$ok) res$user else NULL
    output$test_msg <- renderUI(note(if (res$ok) "success" else "danger", res$msg))
  })

  output$other_ui <- renderUI({
    rv$tick; input$log_refresh
    now <- fingerprint_files(START_FINGERPRINT$file)
    changed <- now$md5 != START_FINGERPRINT$md5 | now$exists != START_FINGERPRINT$exists
    other <- other_account_identity()
    tagList(
      div(class = "safe", p("Global Git email (the other account): ", tags$b(if (nzchar(other)) other else "(none set)"),
        " - this app does not use it and never changes it.")),
      tags$table(class = "table table-sm small",
        tags$thead(tags$tr(tags$th("File"), tags$th("Since the app opened"))),
        tags$tbody(lapply(seq_len(nrow(now))[now$exists | START_FINGERPRINT$exists], function(i)
          tags$tr(tags$td(class = "mono", now$file[i]), tags$td(badge(!changed[i], "unchanged", "CHANGED (not by this app)")))))),
      actionButton("backup", "Make a backup copy of these files", icon = icon("box-archive"), class = "btn-sm"))
  })
  observeEvent(input$backup, {
    b <- backup_global_files()
    showNotification(sprintf("Backed up %d file(s) to %s", b$n, b$dir), type = "message", duration = 8)
  })

  # ---------------------------------------------------------- workspace
  roots <- volume_roots()
  shinyFiles::shinyDirChoose(input, "ws_pick", roots = roots, session = session)
  set_ws <- function(path) {
    path <- normalizePath(path.expand(trimws(path)), winslash = "/", mustWork = FALSE)
    if (!nzchar(path)) return()
    if (!dir.exists(path)) dir.create(path, recursive = TRUE)
    s <- rv$s; s$workspace <- path; save_settings(s); rv$s <- s
    updateTextInput(session, "ws_path", value = path)
    output$ws_msg <- renderUI(note("success", "Workspace: ", path)); bump()
  }
  observeEvent(input$ws_pick, {
    p <- tryCatch(shinyFiles::parseDirPath(roots, input$ws_pick), error = function(e) character())
    if (length(p) && nzchar(p)) set_ws(p)
  })
  observeEvent(input$ws_use, set_ws(input$ws_path))
  observeEvent(input$ws_open, {
    ws <- rv$s$workspace; dir.create(ws, recursive = TRUE, showWarnings = FALSE)
    if (IS_WINDOWS) shell.exec(ws) else showNotification(ws)
  })

  repos <- reactive({ rv$tick; input$refresh; list_repos(rv$s$workspace) })
  observe({
    r <- repos(); sel <- isolate(input$repo)
    updateSelectInput(session, "repo", choices = setNames(r, basename(r)),
                      selected = if (!is.null(sel) && sel %in% r) sel else r[1])
  })
  output$repo_table <- renderTable({
    r <- repos()
    if (!length(r)) return(data.frame(Message = "No repositories yet. Use '4. Get or create'."))
    do.call(rbind, lapply(r, function(p) { i <- repo_info(p, rv$s)
      data.frame(Repository = i$name, Branch = i$branch, `Unsaved changes` = i$changes,
                 `To push` = i$ahead, `To pull` = i$behind,
                 `Remote` = if (!nzchar(i$remote)) "none" else if (i$remote_ok) "GitHub SSH" else "NOT SAFE",
                 `New-account settings` = if (i$identity_ok) "yes" else "NO", check.names = FALSE) }))
  })

  # ---------------------------------------------------------- repository actions
  cur <- reactive({ req(input$repo); rv$tick; repo_info(input$repo, rv$s) })
  output$repo_summary <- renderUI({
    i <- cur()
    tagList(p(class = "small", "Branch ", tags$b(i$branch), " | ", i$changes, " changed file(s) | ",
              i$ahead, " to push | ", i$behind, " to pull"),
            p(class = "small mono", i$remote %||% "(no remote)"),
            badge(i$remote_ok, "remote safe", "remote not safe"), " ",
            badge(i$identity_ok, "new account", "not set to new account"))
  })
  show <- function(title, res, ok = res$ok) {
    rv$out <- tagList(h6(title), note(if (ok) "success" else "danger", if (ok) "Done." else "Did not complete."), pre_box(res$text %||% ""))
    bump()
  }
  output$repo_out <- renderUI(rv$out %||% p(class = "text-muted", "Pick an action on the left."))
  guard_repo <- function() {
    if (!need_git()) return(FALSE)
    ok <- !is.null(input$repo) && nzchar(input$repo) && inside_workspace(input$repo, rv$s$workspace)
    if (!ok) showNotification("Choose a repository inside the workspace.", type = "error")
    ok
  }

  observeEvent(input$r_status, { req(guard_repo()); show("Status", git(c("status"), wd = input$repo)) })
  observeEvent(input$r_log, { req(guard_repo())
    show("Last 25 commits (date, author email, message)",
         git(c("log", "-n", "25", "--date=short", "--format=%h  %ad  %ae  %s"), wd = input$repo)) })
  observeEvent(input$r_fetch, { req(guard_repo(), need_account())
    if (!cur()$remote_ok) return(showNotification("Remote is not a GitHub SSH address. Press 'Fix remote'.", type = "error"))
    show("Fetch", withProgress(message = "Fetching...", git(c("fetch", "--prune", "origin"), wd = input$repo))) })
  observeEvent(input$r_pull, { req(guard_repo(), need_account())
    if (!cur()$remote_ok) return(showNotification("Remote is not a GitHub SSH address. Press 'Fix remote'.", type = "error"))
    r <- withProgress(message = "Pulling...", git(c("pull", "--ff-only"), wd = input$repo))
    if (!r$ok) r$text <- paste(r$text, "\n\nThe pull was stopped to keep your work safe (the histories differ). Commit your changes first, or ask for help merging.")
    show("Pull", r) })
  observeEvent(input$r_fix, { req(guard_repo(), need_account())
    apply_repo_settings(input$repo, rv$s)
    show("Apply new-account settings", list(ok = TRUE, text = paste0(
      "Saved in this repository only (.git/config):\n  user.name = ", rv$s$name, "\n  user.email = ", rv$s$email,
      "\n  core.sshCommand = ", ssh_command_string(), "\n  credential.helper = (none)\n\nYour global Git settings were not touched."))) })
  observeEvent(input$r_remote, { req(guard_repo())
    showModal(modalDialog(title = "Set the GitHub remote",
      p("Current: ", span(class = "mono", cur()$remote %||% "(none)")),
      textInput("remote_new", "Repository (owner/name or GitHub address)", value = cur()$remote, width = "100%"),
      footer = tagList(modalButton("Cancel"), actionButton("remote_ok", "Save", class = "btn-primary")))) })
  observeEvent(input$remote_ok, {
    url <- normalize_remote(input$remote_new)
    if (is.na(url)) return(showNotification("That is not a GitHub repository address.", type = "error"))
    removeModal()
    has <- nzchar(cur()$remote)
    show("Set remote", git(c("remote", if (has) "set-url" else "add", "origin", url), wd = input$repo))
  })
  observeEvent(input$r_commit, { req(guard_repo(), need_account())
    msg <- trimws(input$commit_msg)
    if (!nzchar(msg)) return(showNotification("Write a short commit message first.", type = "warning"))
    if (!cur()$identity_ok) apply_repo_settings(input$repo, rv$s)
    a <- git(c("add", "-A"), wd = input$repo)
    r <- git(c("commit", "-m", msg), wd = input$repo)
    if (!r$ok && grepl("nothing to commit", r$text)) r$text <- "Nothing to commit: there are no changes."
    show("Commit", list(ok = r$ok, text = paste(a$text, r$text, sep = "\n")))
    if (r$ok) updateTextAreaInput(session, "commit_msg", value = "")
  })
  observeEvent(input$r_push, { req(guard_repo(), need_account())
    b <- push_blockers(cur(), rv$s, rv$verified)
    if (length(b)) { rv$out <- tagList(h6("Push blocked for safety"), note("danger", paste("-", b, collapse = "\n"))); return() }
    show("Push", withProgress(message = "Pushing to GitHub...", git(c("push", "-u", "origin", "HEAD"), wd = input$repo)))
  })

  # ---------------------------------------------------------- clone / new
  observeEvent(input$clone, {
    if (!need_git() || !need_account()) return()
    url <- normalize_remote(input$clone_url)
    if (is.na(url)) { output$clone_out <- renderUI(note("danger", "Not a GitHub repository address.")); return() }
    ws <- rv$s$workspace; dir.create(ws, recursive = TRUE, showWarnings = FALSE)
    dest <- file.path(ws, repo_name_from_remote(url))
    if (dir.exists(dest)) { output$clone_out <- renderUI(note("warning", "A folder with that name already exists: ", dest)); return() }
    r <- withProgress(message = paste("Cloning", url), git(c("clone", url, dest), wd = ws, timeout = 900))
    if (r$ok) apply_repo_settings(dest, rv$s)
    output$clone_out <- renderUI(tagList(note(if (r$ok) "success" else "danger",
      if (r$ok) paste0("Cloned into ", dest, " and set to the new account.") else
      if (grepl("Permission denied|not found|Repository not found", r$text)) "GitHub refused. Check the address, that the new account can see this repository, and that 'Test connection' works."
      else "Clone failed."), pre_box(r$text)))
    if (r$ok) { bump(); updateSelectInput(session, "repo", selected = dest) }
  })

  new_repo_path <- function() {
    nm <- trimws(input$new_name)
    if (!grepl("^[A-Za-z0-9_.-]+$", nm)) { showNotification("Use letters, numbers, - _ . only for the name.", type = "error"); return(NULL) }
    file.path(rv$s$workspace, nm)
  }
  make_local <- function(dest) {
    if (dir.exists(file.path(dest, ".git"))) return(list(ok = TRUE, text = "Already a repository."))
    dir.create(dest, recursive = TRUE, showWarnings = FALSE)
    r <- git(c("init", "-b", "main"), wd = dest)
    if (r$ok) {
      apply_repo_settings(dest, rv$s)
      if (!file.exists(file.path(dest, "README.md"))) writeLines(c(paste("#", basename(dest)), "", "Created with Atera GitHub Workspace."), file.path(dest, "README.md"))
      git(c("add", "-A"), wd = dest); r2 <- git(c("commit", "-m", "First commit"), wd = dest)
      r$text <- paste(r$text, r2$text, sep = "\n")
    }
    r
  }
  observeEvent(input$new_local, {
    if (!need_git() || !need_account()) return()
    dest <- new_repo_path(); req(dest)
    r <- make_local(dest)
    output$new_out <- renderUI(tagList(note(if (r$ok) "success" else "danger", if (r$ok) paste("Local repository ready:", dest) else "Failed."), pre_box(r$text)))
    bump()
  })
  observeEvent(input$new_remote, {
    if (!need_git() || !need_account()) return()
    token <- input$token; updateTextInput(session, "token", value = "")
    if (!nzchar(token)) { output$new_out <- renderUI(note("warning", "Paste a token of the new account, or use the github.com button.")); return() }
    dest <- new_repo_path(); req(dest)
    out <- withProgress(message = "Talking to GitHub...", {
      me <- gh_api(token, "GET", "/user")
      if (me$status != 200) return(list(ok = FALSE, text = "The token was not accepted by GitHub."))
      if (tolower(me$data$login) != tolower(rv$s$gh_user))
        return(list(ok = FALSE, text = paste0("DANGER: this token belongs to '", me$data$login, "', not '", rv$s$gh_user, "'. Nothing was created.")))
      owner <- trimws(input$new_owner) %||% rv$s$gh_user
      path <- if (tolower(owner) == tolower(rv$s$gh_user)) "/user/repos" else paste0("/orgs/", owner, "/repos")
      cr <- gh_api(token, "POST", path, list(name = basename(dest), private = isTRUE(input$new_private)))
      if (!cr$status %in% c(201, 422)) return(list(ok = FALSE, text = paste("GitHub said", cr$status, ":", cr$data$message %||% "")))
      if (cr$status == 422) return(list(ok = FALSE, text = "A repository with that name already exists on GitHub (or the name is not allowed)."))
      loc <- make_local(dest); if (!loc$ok) return(loc)
      url <- sprintf("git@github.com:%s/%s.git", owner, basename(dest))
      git(c("remote", "remove", "origin"), wd = dest)
      git(c("remote", "add", "origin", url), wd = dest)
      if (is.null(rv$verified)) { t <- test_identity(rv$s); rv$verified <- if (t$ok) t$user else NULL }
      b <- push_blockers(repo_info(dest, rv$s), rv$s, rv$verified)
      if (length(b)) return(list(ok = FALSE, text = paste("Created on GitHub but not pushed:\n-", paste(b, collapse = "\n- "))))
      p <- git(c("push", "-u", "origin", "HEAD"), wd = dest)
      list(ok = p$ok, text = paste0("Created ", cr$data$html_url, "\n\n", p$text))
    })
    rm(token)
    output$new_out <- renderUI(tagList(note(if (out$ok) "success" else "danger", if (out$ok) "Created on GitHub and pushed." else "Not completed."), pre_box(out$text)))
    bump()
  })

  skills_server("sk", rv)
  bq_server("bq", rv)
  cc_server("cc", rv)
  editor_server("ed", rv)

  # ---------------------------------------------------------- shell: navigation, connection lights, start page
  observeEvent(input$nav_go, nav_select("main", input$nav_go))
  output$status_dock <- renderUI({ rv$tick; invalidateLater(60000); status_dock_ui(rv, START_FINGERPRINT) })
  output$home_ui <- renderUI({
    rv$tick
    s <- rv$s; k <- key_status(s); reps <- list_repos(s$workspace)
    step <- function(done, txt, sec) div(class = "at-check", span(class = paste("at-dot", if (done) "ok" else "warn"), style = "margin-top:6px"),
      div(txt, " ", tags$a(href = "#", onclick = sprintf("return ateraGo('%s')", sec), class = "small", "open")))
    tile <- function(sec, ic, title, txt) div(class = "col-md-4 mb-3", div(class = "at-tile", onclick = sprintf("ateraGo('%s')", sec),
      h5(icon(ic), title), p(class = "small text-muted m-0", txt)))
    tagList(
      layout_columns(col_widths = c(5, 7),
        card(card_header("Get started"),
          step(!length(settings_problems(s)), "Fill in the new account's name, email and GitHub username", "sec_github"),
          step(k$private, "Create the new account's SSH key and add it on GitHub", "sec_github"),
          step(!is.null(rv$verified), "Test the connection (must say the new username)", "sec_github"),
          step(dir.exists(s$workspace) && length(reps) > 0, "Choose the workspace folder and clone or create a repository", "sec_ws"),
          step(isTRUE(rv$bq$ok), "Connect BigQuery (optional)", "sec_bq"),
          step(!is.null(rv$cc), "Open Claude Code on the web with your Claude account", "sec_claude")),
        card(card_header("What is where"),
          div(class = "row",
            tile("sec_github", "github", "GitHub account", "Identity, key and connection test for the new account."),
            tile("sec_bq", "database", "BigQuery", "Datasets, tables, free previews and capped queries."),
            tile("sec_claude", "robot", "Claude Code", "Your Claude account on the web or this computer."),
            tile("sec_ws", "folder-open", "Workspace", "Repositories, cloning and new projects."),
            tile("sec_editor", "pen-to-square", "Editor", "Edit code and ask Claude Code."),
            tile("sec_skills", "puzzle-piece", "Skills & Plugins", "Find, assess, approve and link.")))))
  })

  # ---------------------------------------------------------- activity log
  output$log_ui <- renderUI({
    rv$tick; input$log_refresh
    e <- .cmd_log$entries
    if (!length(e)) return(p(class = "text-muted", "Nothing yet."))
    tagList(lapply(e, function(x) div(class = "border-bottom py-1",
      span(class = "small text-muted", x$time), " ", badge(x$status == 0, "ok", paste("exit", x$status)),
      span(class = "mono", " ", x$cmd), if (nzchar(x$wd)) span(class = "small text-muted", " in ", x$wd),
      if (nzchar(x$out)) tags$details(tags$summary(class = "small", "output"), pre_box(x$out)))))
  })

  # ---------------------------------------------------------- desktop mode: stop R when the window closes
  if (STANDALONE) .windows$open <- .windows$open + 1L
  session$onSessionEnded(function() {
    if (STANDALONE) {
      .windows$open <- .windows$open - 1L
      later::later(function() if (.windows$open <= 0L) shiny::stopApp(), delay = 8)
    }
  })
}

shinyApp(ui, server)
