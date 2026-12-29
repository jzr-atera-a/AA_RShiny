# ============================================================================
# ATERA GITHUB WORKSPACE - app shell: main tab groups (sidebar) > sections > horizontal tabs
# Same structure as Atera Operations Hub: a group with one section is a plain sidebar item.
# ============================================================================

NAV <- list(
  list(id = "g_home", label = "Start Here", icon = "house", sections = list(
    list(id = "home", label = "Start Here", icon = "house", blurb = "What is connected, what to do next, and where everything is."))),
  list(id = "g_conn", label = "Connections (API)", icon = "plug", sections = list(
    list(id = "sec_github", label = "GitHub account", icon = "github",
         blurb = "The NEW GitHub account: identity, SSH key and connection test. Your other Git account is watched and never changed."),
    list(id = "sec_bq", label = "BigQuery", icon = "database",
         blurb = "Google BigQuery with a service-account key from your keys folder. Read-only by default, every query estimated and capped."),
    list(id = "sec_claude", label = "Claude Code", icon = "robot",
         blurb = "Claude Code with your Claude account and plan: on the web (claude.ai/code) or on this computer. No API key."))),
  list(id = "g_code", label = "Code", icon = "code", sections = list(
    list(id = "sec_ws", label = "Workspace", icon = "folder-open",
         blurb = "The folder where the new account's code lives, its repositories, and cloning or creating new ones."),
    list(id = "sec_repo", label = "Commit & push", icon = "code-commit",
         blurb = "Status, pull, commit and push for one repository, with every safety check before a push."),
    list(id = "sec_editor", label = "Editor & Claude Code", icon = "pen-to-square",
         blurb = "Edit files with syntax highlighting and ask Claude Code to explain, review, fix or build."))),
  list(id = "g_skills", label = "Skills & Plugins", icon = "puzzle-piece", sections = list(
    list(id = "sec_skills", label = "Skills & Plugins", icon = "puzzle-piece",
         blurb = "Find Claude Code skills and plugins for your needs, see the evidence, approve them and link them to a project."))),
  list(id = "g_sys", label = "System", icon = "gear", sections = list(
    list(id = "sec_activity", label = "Activity & about", icon = "list",
         blurb = "Every command the app ran, and what is new in this version.")))
)

nav_section <- function(id) { for (g in NAV) for (s in g$sections) if (s$id == id) return(c(s, list(group = g$label))); NULL }

sidebar_menu <- function() {
  div(class = "at-menu", lapply(NAV, function(g) {
    if (length(g$sections) == 1) {
      s <- g$sections[[1]]
      return(tags$a(href = "#", class = "at-link at-top", `data-sec` = s$id, onclick = sprintf("return ateraGo('%s')", s$id),
                    icon(g$icon), g$label))
    }
    tags$details(open = NA, tags$summary(icon(g$icon), g$label),
      div(class = "at-sub", lapply(g$sections, function(s)
        tags$a(href = "#", class = "at-link", `data-sec` = s$id, onclick = sprintf("return ateraGo('%s')", s$id), icon(s$icon), s$label))))
  }))
}

# A section page: heading + either horizontal tabs (named list) or one content block
section_page <- function(id, content) {
  s <- nav_section(id)
  head <- div(class = "at-page-head", div(class = "at-crumb", s$group), h3(icon(s$icon), " ", s$label), div(class = "at-blurb", s$blurb))
  body <- if (is.list(content) && !inherits(content, "shiny.tag") && !inherits(content, "shiny.tag.list") && length(names(content)) && all(nzchar(names(content)))) {
    div(class = "at-tabs", do.call(navset_card_underline, c(list(id = paste0(id, "_tabs")),
      unname(Map(function(nm, x) nav_panel(nm, x), names(content), content)))))
  } else content
  nav_panel_hidden(value = id, div(class = "at-page", head, body))
}

light <- function(state, label, detail = NULL) div(class = "at-light", title = detail %||% "", span(class = paste("at-dot", state)), span(label))

status_dock_ui <- function(rv, start_fp) {
  s <- rv$s; v <- rv$verified; k <- key_status(s)
  gh <- if (!is.null(v)) light("ok", paste("GitHub:", v)) else if (k$private) light("warn", "GitHub: key ready, not tested") else light("off", "GitHub: not set up")
  bq <- rv$bq
  bql <- if (isTRUE(bq$ok)) light("ok", paste("BigQuery:", s$bq_project)) else if (nzchar(s$bq_key_path)) light("warn", "BigQuery: not connected", bq$msg) else light("idle", "BigQuery: no key chosen")
  cc <- rv$cc
  ccl <- if (is.null(cc)) light("idle", "Claude Code: checking...") else if (isTRUE(cc$signed_in)) light("ok", "Claude Code: account (web + this PC)")
         else light("ok", "Claude Code: web ready", if (cc$installed) "This computer: not signed in" else "Not installed on this computer (optional)")
  now <- fingerprint_files(start_fp$file)
  same <- identical(now$md5, start_fp$md5) && identical(now$exists, start_fp$exists)
  other <- if (same) light("ok", "Other Git account: untouched") else light("warn", "Other Git account: files changed (not by this app)")
  div(class = "at-dock", h6(icon("tower-broadcast"), " Connections"), gh, bql, ccl, other)
}
