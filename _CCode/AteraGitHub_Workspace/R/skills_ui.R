# ============================================================================
# ATERA GITHUB WORKSPACE - "5. Skills & plugins" tab (Shiny module)
# ============================================================================

tier_label <- c(anthropic = "Anthropic", `official-listed` = "Official directory (3rd party)",
                approved = "Team approved", discovered = "Discovered (unvetted)")
verdict_class <- c(Approved = "success", `Needs review` = "warning", `Changed since approval` = "warning",
                   Rejected = "secondary", Blocked = "danger")
sev_class <- c(critical = "danger", high = "warning", medium = "info", info = "light")

sources_file <- function() skills_dir("sources.json")
load_sources <- function() { x <- read_json_list(sources_file()); list(extra = unlist(x$extra %||% list()), cache_days = x$cache_days %||% 7) }
save_sources <- function(extra, cache_days) write_json_list(list(extra = as.list(extra), cache_days = cache_days), sources_file())

assessment_cache_file <- function(id) skills_dir("assessments", paste0(digest_string(id), ".rds"))
cached_assessment <- function(item) {
  f <- assessment_cache_file(item$id); if (!file.exists(f)) return(NULL)
  a <- tryCatch(readRDS(f), error = function(e) NULL)
  if (is.null(a) || (nzchar(item$sha) && !identical(a$item$sha, item$sha)) || days_since(a$assessed) > cache_ttl_days()) return(NULL)
  a
}

score_bar <- function(label, v, help = NULL) {
  txt <- if (is.null(v) || is.na(v)) "unknown" else paste0(v, "/100")
  col <- if (is.null(v) || is.na(v)) "secondary" else if (v >= 70) "success" else if (v >= 45) "warning" else "danger"
  div(class = "mb-1", div(class = "d-flex justify-content-between small", span(label), span(txt)),
      div(class = "progress", style = "height:8px", div(class = paste0("progress-bar bg-", col), style = paste0("width:", v %|na|% 0, "%"))),
      if (!is.null(help)) div(class = "small text-muted", help))
}

skills_ui <- function(id) {
  ns <- NS(id)
  navset_card_underline(id = ns("sub"),
    nav_panel("Find", icon = icon("magnifying-glass"),
      layout_columns(col_widths = c(4, 8),
        div(
          textAreaInput(ns("needs"), "What do you need?", rows = 3, width = "100%",
            placeholder = "e.g. Flutter app that reads GA4 analytics, nicer UI design, automatic tests"),
          checkboxGroupInput(ns("cats"), "Areas (optional)", inline = TRUE,
            choices = c(Design = "design", Testing = "testing", Data = "data", Documents = "documents", Deployment = "deployment",
                        Security = "security", Mobile = "mobile", Web = "web", AI = "ai", R = "r")),
          checkboxGroupInput(ns("srcs"), "Look in", inline = FALSE,
            choices = c("Anthropic's official repositories and directory" = "official", "Your team's approved list" = "approved",
                        "skills.sh discovery (unvetted, install counts)" = "discovery"),
            selected = c("official", "approved")),
          numericInput(ns("deep"), "Fully assess the top", value = 8, min = 1, max = 30, width = "160px"),
          div(class = "d-flex flex-wrap gap-1",
            actionButton(ns("find"), "Find and assess", class = "btn-primary", icon = icon("magnifying-glass")),
            actionButton(ns("refresh"), "Refresh catalogue", icon = icon("rotate"))),
          tags$details(class = "mt-2", tags$summary(class = "small", "Optional: let Claude re-rank the shortlist (paid API, off by default)"),
            checkboxInput(ns("use_claude"), "Use Claude to judge fit for the top 15", FALSE),
            passwordInput(ns("claude_key"), "Claude API key (memory only, never saved)", width = "100%"),
            p(class = "small text-muted", "Sends your needs text and the candidates' names and descriptions to Anthropic. Costs a few cents per search.")),
          uiOutput(ns("find_status"))),
        div(uiOutput(ns("results_head")), div(style = "overflow-x:auto", tableOutput(ns("results"))),
            selectInput(ns("pick"), "Open the full assessment of", choices = NULL, width = "100%"),
            actionButton(ns("open"), "Open assessment", icon = icon("file-shield"))))),

    nav_panel("Assessment", icon = icon("file-shield"), uiOutput(ns("assess_ui"))),

    nav_panel("Approved list", icon = icon("clipboard-check"),
      uiOutput(ns("reg_where")),
      div(class = "d-flex flex-wrap gap-1",
        actionButton(ns("check_updates"), "Check for updates since approval", icon = icon("code-compare")),
        actionButton(ns("commit_reg"), "Commit the list to claude-config", icon = icon("check"))),
      uiOutput(ns("updates_ui")), tableOutput(ns("reg_table"))),

    nav_panel("Link to a project", icon = icon("link"),
      p(class = "small text-muted", "Adds an approved skill (copied at the reviewed commit into .claude/skills/) or plugin ",
        "(entry in .claude/settings.json) to one of your repositories, and commits it. Claude Code on the web picks it up next time ",
        "it opens that repository. Push it from '3. Work on a repository'."),
      layout_columns(col_widths = c(6, 6),
        div(selectInput(ns("link_repo"), "Repository", choices = NULL, width = "100%"),
            selectInput(ns("link_item"), "Approved skill or plugin", choices = NULL, width = "100%"),
            actionButton(ns("link"), "Link and commit", class = "btn-primary", icon = icon("link")),
            uiOutput(ns("link_msg"))),
        div(h6("Linked in this repository"), uiOutput(ns("linked_ui"))))),

    nav_panel("Sources & settings", icon = icon("sliders"),
      layout_columns(col_widths = c(6, 6),
        div(textAreaInput(ns("extra"), "Extra trusted marketplaces (one owner/repo per line)", rows = 5, width = "100%"),
            numericInput(ns("cache_days"), "Keep downloaded reputation data for (days)", 7, min = 1, max = 60, width = "220px"),
            div(class = "d-flex flex-wrap gap-1",
              actionButton(ns("save_src"), "Save", class = "btn-primary"),
              actionButton(ns("clear_cache"), "Clear cache", icon = icon("trash"))),
            uiOutput(ns("src_msg"))),
        div(h6("Where the evidence comes from (all free, no GitHub API)"), tags$ul(class = "small",
          tags$li(tags$b("Code: "), "downloaded from codeload.github.com at the exact commit, then scanned on this computer."),
          tags$li(tags$b("deps.dev (Google): "), "stars, forks, open issues, licence and the OpenSSF Scorecard."),
          tags$li(tags$b("OpenSSF Scorecard: "), "security practices (code review, maintained, dangerous workflows, token permissions...)."),
          tags$li(tags$b("ecosyste.ms: "), "when the repository was created and last changed, archived or fork, number of committers, owner type."),
          tags$li(tags$b("skills.sh: "), "install counts and partner audits. Shown, but with very little weight: in December 2026 thousands of fake skills reached its top lists, many with passing audits."),
          tags$li(tags$b("Your team: "), "ratings and notes saved in the claude-config repository.")),
          uiOutput(ns("net_ui")))))
  )
}

skills_server <- function(id, app) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns
    st <- reactiveValues(items = list(), fit = numeric(), matched = list(), claude = NULL, assess = list(),
                         current = NULL, status = NULL, updates = NULL, tick = 0)
    bump <- function() st$tick <- isolate(st$tick) + 1
    note <- function(type, ...) div(class = paste0("alert alert-", type, " mt-2 small"), style = "white-space:pre-wrap", ...)

    src0 <- load_sources()
    updateTextAreaInput(session, "extra", value = paste(src0$extra, collapse = "\n"))
    updateNumericInput(session, "cache_days", value = src0$cache_days)
    Sys.setenv(ATERA_CACHE_DAYS = src0$cache_days)

    get_catalog <- function(force = FALSE) {
      c0 <- if (!force) load_catalog() else NULL
      if (is.null(c0) || days_since(c0$built) > cache_ttl_days())
        c0 <- withProgress(message = "Reading the trusted repositories...", value = 0,
                           build_catalog(load_sources()$extra, function(v, d) setProgress(v, detail = d), ws = app$s$workspace))
      c0
    }
    observeEvent(input$refresh, {
      c0 <- get_catalog(force = TRUE)
      st$status <- note(if (length(c0$problems)) "warning" else "success",
                        sprintf("Catalogue: %d items from %d repositories.", length(c0$items), length(c0$sources)),
                        if (length(c0$problems)) paste("\n", paste(c0$problems, collapse = "\n")))
    })
    output$find_status <- renderUI(st$status)

    # ------------------------------------------------------------ find
    observeEvent(input$find, {
      needs <- trimws(input$needs)
      if (!nzchar(needs) && !length(input$cats)) { st$status <- note("warning", "Describe what you need or tick an area."); return() }
      c0 <- get_catalog()
      tiers <- c(if ("official" %in% input$srcs) c("anthropic", "official-listed"), if ("approved" %in% input$srcs) "approved")
      items <- Filter(function(i) i$tier %in% tiers, c0$items)
      msgs <- character()
      if ("discovery" %in% input$srcs) { d <- discover_skills_sh(paste(needs, paste(input$cats, collapse = " "))); items <- c(items, d$items); msgs <- c(msgs, d$status) }
      if (!length(items)) { st$status <- note("warning", "No sources selected or nothing found."); return() }
      ids <- vapply(items, `[[`, "", "id"); items <- items[!duplicated(ids)]
      f <- fit_scores(items, needs, input$cats)
      keep <- order(-f$score)[seq_len(min(60, sum(f$score > 0)))]
      if (!length(keep)) { st$status <- note("warning", "Nothing matched. Try other words or areas."); return() }
      items <- items[keep]; fit <- f$score[keep]; matched <- f$matched[keep]
      st$claude <- NULL
      if (isTRUE(input$use_claude) && nzchar(input$claude_key)) {
        top <- items[seq_len(min(15, length(items)))]
        cr <- withProgress(message = "Asking Claude to judge fit...", claude_rerank(input$claude_key, needs, top))
        if (cr$ok) {
          for (i in seq_along(top)) { v <- cr$fit[top[[i]]$id]; if (!is.na(v)) fit[i] <- round((fit[i] + v) / 2) }
          st$claude <- cr$reason; msgs <- c(msgs, "Claude re-ranked the top 15.")
        } else msgs <- c(msgs, paste("Claude re-rank skipped:", cr$msg))
      }
      ord <- order(-fit); items <- items[ord]; fit <- fit[ord]; matched <- matched[ord]
      fb <- read_feedback(app$s$workspace)
      n <- min(input$deep %||% 8, length(items)); assessed <- list()
      withProgress(message = "Assessing the best matches...", value = 0, {
        for (i in seq_len(n)) {
          setProgress(i / n, detail = items[[i]]$name)
          a <- cached_assessment(items[[i]])
          if (is.null(a)) { a <- assess_item(items[[i]], c0$items, fit[i], matched[[i]], fb, app$s$workspace); saveRDS(a, assessment_cache_file(items[[i]]$id)) }
          else { a$scores$fit <- fit[i]; a$item$installs <- a$item$installs %|na|% items[[i]]$installs }
          assessed[[items[[i]]$id]] <- a
        }
      })
      st$items <- items; st$fit <- setNames(fit, vapply(items, `[[`, "", "id")); st$matched <- matched; st$assess <- assessed
      st$status <- note("success", sprintf("%d matches, %d fully assessed.", length(items), n), if (length(msgs)) paste0("\n", paste(msgs, collapse = "\n")),
                        if (length(.net$unavailable)) paste0("\nNot reachable this session: ", paste(.net$unavailable, collapse = ", ")))
      bump()
    })

    ranked <- reactive({
      st$tick; if (!length(st$items)) return(NULL)
      rows <- lapply(st$items, function(it) {
        a <- st$assess[[it$id]]
        data.frame(id = it$id, Name = it$name, Kind = it$kind, Source = tier_label[[it$tier]],
          Verdict = if (is.null(a)) "not assessed" else a$verdict, Score = if (is.null(a)) NA else a$overall,
          Fit = st$fit[[it$id]], Safety = a$scores$safety %||% NA, Trust = a$scores$trust %||% NA,
          Security = a$scores$security %|na|% NA, Activity = a$scores$activity %|na|% NA,
          Stars = a$reputation$stars %|na|% NA, Installs = (a$item$installs %||% it$installs) %|na|% NA,
          Team = if (!is.null(a) && a$feedback$n) sprintf("%.1f (%d)", a$feedback$avg, a$feedback$n) else "", check.names = FALSE)
      })
      df <- do.call(rbind, rows)
      df$rank_key <- ifelse(is.na(df$Score), -1, df$Score) + ifelse(df$Verdict == "Blocked", -1000, 0)
      df[order(-df$rank_key, -df$Fit), ]
    })
    output$results_head <- renderUI({ r <- ranked(); if (is.null(r)) return(p(class = "text-muted", "Results appear here."))
      p(class = "small text-muted", "Ranked by overall score (safety 30%, trust 20%, fit 17%, activity 13%, security 12%, team 5%, popularity 3%). Blocked items go to the bottom.") })
    output$results <- renderTable({
      r <- ranked(); req(r)
      out <- r[, c("Name", "Kind", "Source", "Verdict", "Score", "Fit", "Safety", "Trust", "Security", "Activity", "Stars", "Installs", "Team")]
      out$Stars <- ifelse(is.na(out$Stars), "", format(out$Stars, big.mark = ",")); out$Installs <- ifelse(is.na(out$Installs), "", format(out$Installs, big.mark = ","))
      cbind(`#` = seq_len(nrow(out)), out)
    }, striped = TRUE, hover = TRUE, spacing = "xs", na = "-", digits = 0)
    observe({ r <- ranked(); req(r); updateSelectInput(session, "pick", choices = setNames(r$id, paste0(r$Name, "  [", r$Verdict, "]"))) })

    observeEvent(input$open, {
      req(input$pick); id <- input$pick
      if (is.null(st$assess[[id]])) {
        it <- Filter(function(i) identical(i$id, id), st$items)[[1]]
        a <- withProgress(message = paste("Assessing", it$name), assess_item(it, load_catalog()$items, st$fit[[id]],
                          st$matched[[which(vapply(st$items, `[[`, "", "id") == id)]], read_feedback(app$s$workspace), app$s$workspace))
        saveRDS(a, assessment_cache_file(id)); st$assess[[id]] <- a; bump()
      }
      st$current <- id
      nav_select("sub", "Assessment", session = session)
    })

    # ------------------------------------------------------------ assessment page
    output$assess_ui <- renderUI({
      st$tick; id <- st$current
      if (is.null(id) || is.null(st$assess[[id]])) return(p(class = "text-muted mt-3", "Pick a result on 'Find' and press 'Open assessment'."))
      a <- st$assess[[id]]; it <- a$item; rp <- a$reputation
      allf <- c(a$flags, a$findings)
      sev_order <- c(critical = 1, high = 2, medium = 3, info = 4)
      allf <- allf[order(vapply(allf, function(f) sev_order[[f$severity]], 0))]
      reasons_by <- split(vapply(a$reasons, `[[`, "", "text"), vapply(a$reasons, `[[`, "", "area"))
      tagList(
        div(class = "d-flex align-items-center gap-2 mt-2",
          h4(class = "m-0", it$name), span(class = paste("badge fs-6 text-bg-", verdict_class[[a$verdict]], sep = ""), a$verdict),
          span(class = "badge text-bg-light border", it$kind), span(class = "badge text-bg-light border", tier_label[[it$tier]])),
        p(class = "mt-1", it$description),
        p(class = "small mono", sprintf("%s%s @ %s", it$code_repo, if (nzchar(it$code_path)) paste0("/", it$code_path) else "", substr(it$sha, 1, 12)),
          if (nzchar(it$marketplace)) paste0("  |  marketplace ", it$marketplace), "  |  assessed ", substr(a$assessed, 1, 16)),
        if (!is.null(st$claude) && !is.na(st$claude[id])) note("info", "Claude: ", st$claude[[id]]),
        layout_columns(col_widths = c(4, 8),
          card(card_header(sprintf("Overall %d/100", a$overall)),
            score_bar("Safety (scan of the code)", a$scores$safety), score_bar("Trust (who publishes it)", a$scores$trust),
            score_bar("Fit (your needs)", a$scores$fit), score_bar("Activity (maintenance)", a$scores$activity),
            score_bar("Security practices (OpenSSF)", a$scores$security), score_bar("Popularity (low weight)", a$scores$popularity),
            score_bar("Your team's rating", a$scores$team)),
          card(card_header("Why these scores"),
            tags$dl(class = "small", lapply(names(reasons_by), function(k) tagList(tags$dt(k), tags$dd(tags$ul(lapply(reasons_by[[k]], tags$li))))))))
        ,
        card(card_header(sprintf("Findings and warnings (%d critical, %d high, %d medium kinds)", a$counts[["critical"]], a$counts[["high"]], a$counts[["medium"]])),
          if (!length(allf)) p(class = "small text-success", "No findings.") else
          tags$table(class = "table table-sm small", tags$thead(tags$tr(tags$th("Level"), tags$th("What"), tags$th("Where"), tags$th("Line / text"))),
            tags$tbody(lapply(head(allf, 80), function(f) tags$tr(
              tags$td(span(class = paste0("badge text-bg-", sev_class[[f$severity]]), f$severity)), tags$td(f$label),
              tags$td(class = "mono", f$file %||% ""), tags$td(class = "mono", paste0(if (!is.null(f$line) && !is.na(f$line)) paste0(f$line, ": ") else "", f$text %||% "")))))),
          if (length(a$other_domains)) p(class = "small", tags$b("Web addresses outside the usual developer sites: "), paste(head(a$other_domains, 40), collapse = ", "))),
        layout_columns(col_widths = c(6, 6),
          card(card_header("Reputation (external, free sources)"),
            tags$table(class = "table table-sm small", tags$tbody(
              tags$tr(tags$td("Stars / forks / open issues"), tags$td(sprintf("%s / %s / %s", rp$stars %|na|% "?", rp$forks %|na|% "?", rp$open_issues %|na|% "?"))),
              tags$tr(tags$td("Installs (skills.sh)"), tags$td(it$installs %|na|% "not listed")),
              tags$tr(tags$td("Created / last change"), tags$td(paste(substr(rp$created %|na|% "?", 1, 10), "/", substr(rp$pushed %|na|% "?", 1, 10)))),
              tags$tr(tags$td("Committers / commits"), tags$td(paste(rp$committers %|na|% "?", "/", rp$commits %|na|% "?"))),
              tags$tr(tags$td("Owner type / licence"), tags$td(paste(rp$owner_kind %|na|% "?", "/", if (nzchar(rp$license %||% "")) rp$license else "none found"))),
              tags$tr(tags$td("Archived / fork"), tags$td(paste(if (isTRUE(rp$archived)) "yes" else "no", "/", if (isTRUE(rp$fork)) "yes" else "no"))))),
            p(class = "small text-muted", "Sources: ", paste(vapply(names(rp$sources %||% list()), function(k)
              sprintf("%s (%s)", k, rp$sources[[k]]$from %||% rp$sources[[k]]$status %||% "?"), ""), collapse = ", ")),
            if (nzchar(it$code_repo) && it$kind == "skill") actionButton(ns("audits"), "Show skills.sh partner audits", class = "btn-sm"),
            uiOutput(ns("audits_ui"))),
          card(card_header("OpenSSF Scorecard checks"),
            if (is.null(rp$scorecard)) p(class = "small text-muted", "Not published for this repository.") else
            tags$table(class = "table table-sm small", tags$tbody(lapply(rp$scorecard$checks, function(k) tags$tr(
              tags$td(k$name), tags$td(if (is.na(k$score) || k$score < 0) "n/a" else k$score), tags$td(k$reason))))))),
        layout_columns(col_widths = c(6, 6),
          card(card_header("Decision"),
            textAreaInput(ns("dec_notes"), "Notes (why)", rows = 2, width = "100%"),
            div(class = "d-flex flex-wrap gap-1",
              actionButton(ns("approve"), "Approve this commit", class = "btn-success", icon = icon("check"),
                           disabled = if (a$verdict == "Blocked") "disabled" else NULL),
              actionButton(ns("reject"), "Reject", class = "btn-outline-danger", icon = icon("xmark"))),
            p(class = "small text-muted mt-1", "Approval is pinned to commit ", substr(it$sha, 1, 12), ". Any later change must be reviewed again."),
            hr(), h6("Rate it after using it"),
            div(class = "d-flex flex-wrap gap-2 align-items-end",
              radioButtons(ns("rating"), NULL, choices = 1:5, inline = TRUE, selected = 4),
              textInput(ns("rating_note"), NULL, placeholder = "What worked / what didn't"),
              actionButton(ns("rate"), "Save rating", class = "btn-sm")),
            if (a$feedback$n) tags$ul(class = "small", lapply(a$feedback$notes, tags$li))),
          card(card_header("SKILL.md / README (first 80 lines)"), pre_box(a$preview %||% ""),
            p(class = "small text-muted", length(a$files), " file(s)."))))
    })

    observeEvent(input$audits, {
      a <- st$assess[[st$current]]; it <- a$item
      r <- skills_sh_audit(it$code_repo, if (nzchar(it$slug)) it$slug else basename(it$code_path))
      output$audits_ui <- renderUI(if (!r$ok) p(class = "small text-muted", "No audit available (", r$status, ").") else
        tagList(p(class = "small text-warning", "Partner audits can be out of date or miss malware; they are not used to approve."),
          tags$ul(class = "small", lapply(r$audits, function(x) tags$li(sprintf("%s: %s (%s risk, %s) %s", x$provider, x$status, x$risk, substr(x$date, 1, 10), x$summary))))))
    })
    decide <- function(decision) {
      a <- st$assess[[st$current]]
      if (!nzchar(app$s$name)) { showNotification("Fill in your name on '1. Account' first.", type = "error"); return() }
      tryCatch({ save_decision(a$item, a, decision, app$s$name, input$dec_notes, app$s$workspace)
        a$verdict <- if (decision == "approved") "Approved" else "Rejected"; st$assess[[st$current]] <- a
        saveRDS(a, assessment_cache_file(a$item$id))
        showNotification(paste("Saved:", decision), type = "message"); bump() },
        error = function(e) showModal(modalDialog(title = "Not saved", conditionMessage(e))))
    }
    observeEvent(input$approve, decide("approved"))
    observeEvent(input$reject, decide("rejected"))
    observeEvent(input$rate, {
      a <- st$assess[[st$current]]
      add_feedback(a$item$id, as.integer(input$rating), input$rating_note, app$s$name %||% "", app$s$workspace)
      a$feedback <- feedback_summary(a$item$id, read_feedback(app$s$workspace)); a$scores$team <- clamp(a$feedback$avg * 20)
      st$assess[[st$current]] <- a; updateTextInput(session, "rating_note", value = ""); bump()
      showNotification("Rating saved.", type = "message")
    })

    # ------------------------------------------------------------ approved list
    output$reg_where <- renderUI({ st$tick; app$tick; d <- register_dir(app$s$workspace)
      in_cc <- grepl("claude-config/registry$", d)
      note(if (in_cc) "success" else "warning", "The list is saved in ", tags$span(class = "mono", d),
           if (!in_cc) "\nTip: clone or create a repository called 'claude-config' in your workspace and the list will be kept there, shared with your team.") })
    output$reg_table <- renderTable({
      st$tick; r <- read_register(app$s$workspace)
      if (!length(r)) return(data.frame(Message = "Nothing approved or rejected yet."))
      do.call(rbind, lapply(r, function(e) data.frame(Decision = e$decision, Kind = e$kind, Name = e$name,
        Commit = substr(e$sha %||% "", 1, 12), Source = e$code_repo, Reviewer = e$reviewer, Date = substr(e$date, 1, 10), Notes = e$notes %||% "")))
    }, striped = TRUE, spacing = "xs")
    observeEvent(input$check_updates, {
      st$updates <- withProgress(message = "Checking for changes...", value = 0,
                                 check_updates(app$s$workspace, function(v, d) setProgress(v, detail = d)))
      bump()
    })
    output$updates_ui <- renderUI({
      u <- st$updates; if (is.null(u)) return(NULL)
      if (!length(u)) return(note("info", "Nothing approved yet."))
      tags$table(class = "table table-sm small mt-2", tags$thead(tags$tr(tags$th("Item"), tags$th("Status"), tags$th("Approved"), tags$th("Now"), tags$th("Changed files"))),
        tags$tbody(lapply(u, function(x) tags$tr(tags$td(x$name),
          tags$td(span(class = paste0("badge text-bg-", if (grepl("CHANGED", x$status)) "warning" else "success"), x$status)),
          tags$td(class = "mono", substr(x$approved_sha, 1, 10)), tags$td(class = "mono", substr(x$current_sha %|na|% "", 1, 10)),
          tags$td(class = "mono", paste(head(x$changed_files, 15), collapse = ", "))))))
    })
    observeEvent(input$commit_reg, {
      d <- register_dir(app$s$workspace); repo <- dirname(d)
      if (!dir.exists(file.path(repo, ".git"))) { showNotification("The list is not inside a claude-config repository.", type = "error"); return() }
      apply_repo_settings(repo, app$s)
      git(c("add", "--", "registry"), wd = repo); r <- git(c("commit", "-m", "Update approved skills and plugins", "--", "registry"), wd = repo)
      showNotification(if (r$ok) "Committed. Push it from '3. Work on a repository'." else "Nothing new to commit.", type = if (r$ok) "message" else "warning")
    })

    # ------------------------------------------------------------ linking
    observe({ app$tick; st$tick
      r <- list_repos(app$s$workspace); r <- r[basename(r) != "claude-config"]
      updateSelectInput(session, "link_repo", choices = setNames(r, basename(r)), selected = isolate(input$link_repo) %||% r[1])
      reg <- Filter(function(e) identical(e$decision, "approved"), read_register(app$s$workspace))
      updateSelectInput(session, "link_item", choices = setNames(vapply(reg, `[[`, "", "id"),
        vapply(reg, function(e) sprintf("%s (%s, %s)", e$name, e$kind, substr(e$sha, 1, 8)), "")))
    })
    observeEvent(input$link, {
      req(input$link_repo, input$link_item)
      if (!inside_workspace(input$link_repo, app$s$workspace)) return(showNotification("Choose a repository in the workspace.", type = "error"))
      e <- register_entry(input$link_item, app$s$workspace)
      msg <- tryCatch({
        en <- withProgress(message = "Linking...", link_item(input$link_repo, e))
        r <- commit_claude_folder(input$link_repo, app$s, sprintf("Add %s %s (%s) to Claude Code", e$kind, e$name, substr(e$sha, 1, 12)))
        note("success", sprintf("Linked %s into %s and committed.%s\nPush it from '3. Work on a repository'.", e$name, en$path,
                                if (!r$ok) paste("\n(commit:", r$text, ")") else ""))
      }, error = function(err) note("danger", conditionMessage(err)))
      output$link_msg <- renderUI(msg); bump(); app$tick <- isolate(app$tick) + 1
    })
    output$linked_ui <- renderUI({
      st$tick; req(input$link_repo); l <- read_lock(input$link_repo)
      s <- tryCatch(read_settings_json(input$link_repo), error = function(e) list())
      tagList(
        if (!length(l)) p(class = "small text-muted", "Nothing linked by this app yet.") else
        tags$table(class = "table table-sm small", tags$tbody(lapply(l, function(x) tags$tr(
          tags$td(x$name), tags$td(x$kind), tags$td(class = "mono", substr(x$sha, 1, 10)), tags$td(class = "mono", x$path),
          tags$td(actionButton(ns(paste0("unl_", digest_string(x$id))), "Unlink", class = "btn-sm btn-outline-danger",
                               onclick = sprintf("Shiny.setInputValue('%s', %s, {priority:'event'})", ns("unlink_id"), jsonlite::toJSON(x$id, auto_unbox = TRUE)))))))),
        if (length(s$enabledPlugins)) p(class = "small", tags$b("Plugins enabled in .claude/settings.json: "), paste(names(s$enabledPlugins), collapse = ", ")))
    })
    observeEvent(input$unlink_id, {
      tryCatch({ unlink_item(input$link_repo, input$unlink_id)
        commit_claude_folder(input$link_repo, app$s, paste("Remove", input$unlink_id, "from Claude Code"))
        showNotification("Unlinked and committed.", type = "message") }, error = function(e) showNotification(conditionMessage(e), type = "error"))
      bump()
    })

    # ------------------------------------------------------------ sources
    observeEvent(input$save_src, {
      ex <- trimws(strsplit(input$extra, "\n")[[1]]); ex <- ex[nzchar(ex)]
      bad <- ex[!vapply(ex, valid_repo, TRUE)]
      if (length(bad)) { output$src_msg <- renderUI(note("danger", "Not owner/repo: ", paste(bad, collapse = ", "))); return() }
      save_sources(ex, input$cache_days); Sys.setenv(ATERA_CACHE_DAYS = input$cache_days)
      output$src_msg <- renderUI(note("success", "Saved. Press 'Refresh catalogue' on 'Find' to include them."))
    })
    observeEvent(input$clear_cache, {
      unlink(skills_dir("cache"), recursive = TRUE); unlink(skills_dir("assessments"), recursive = TRUE)
      .net$unavailable <- character()
      output$src_msg <- renderUI(note("success", "Cache cleared. Downloaded code snapshots were kept (they never change)."))
    })
    output$net_ui <- renderUI({ st$tick; if (length(.net$unavailable)) note("warning", "Not reachable this session: ", paste(.net$unavailable, collapse = ", ")) })
  })
}
