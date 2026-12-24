# R/utils_nav.R
# Section navigation (Atera Operations Hub R/utils_nav.R): sidebar = group > section; the modules of a section are
# horizontal tabs on one page, which starts with a strip "Group > Section - what it is for" and the Save bar.
#
# Registry: each group may list `sections:` -
#   groups:
#     - id: ev_routing
#       sections:
#         - id: sec_ev_plan                      # sidebar tabName; must start with sec_
#           label: "Plan & Map"
#           icon: "route"
#           blurb: "one line shown on the page and on the Overview"
#           modules: [route_optimizer, route_map]
#           tab_labels: {route_optimizer: "Planner"}   # optional
# Rules, so nothing is ever lost:
#   * a section with ONE module has no tabs and keeps the module id as its tabName;
#   * a group with ONE section is a plain sidebar item;
#   * an enabled module no section lists gets its own sidebar item;
#   * a group without sections behaves as before (one item per module).
# Module ids never change: nav_goto(session, "<module id>") finds the section and the inner tab.

nav_layout <- function(module_loader) {
  reg_groups <- module_loader$registry$groups %||% list()
  mods <- module_loader$get_enabled_modules()
  meta <- setNames(lapply(mods, `[[`, "manifest"), vapply(mods, function(m) m$manifest$id, ""))
  groups <- list(); map <- list()
  for (g in module_loader$get_groups()) {
    gm <- names(meta)[vapply(meta, function(m) identical(m$group, g$id), TRUE)]
    if (!length(gm)) next
    rg <- Filter(function(x) identical(x$id, g$id), reg_groups)
    secs <- list(); placed <- character()
    for (s in if (length(rg)) rg[[1]]$sections %||% list() else list()) {
      ms <- intersect(unlist(s$modules), gm)
      if (!length(ms)) next
      secs[[length(secs) + 1]] <- list(id = s$id, label = s$label, icon = s$icon %||% g$icon, blurb = s$blurb %||% "",
                                       modules = ms, tab_labels = s$tab_labels %||% list())
      placed <- c(placed, ms)
    }
    for (mid in setdiff(gm, placed))
      secs[[length(secs) + 1]] <- list(id = mid, label = meta[[mid]]$name, icon = meta[[mid]]$menu$icon,
                                       blurb = meta[[mid]]$description, modules = mid, tab_labels = list())
    secs <- lapply(secs, function(s) { if (length(s$modules) == 1) s$id <- s$modules; s })
    for (s in secs) for (mid in s$modules)
      map[[mid]] <- list(section = s$id, inner = if (length(s$modules) > 1) mid else NULL, group = g$id)
    groups[[length(groups) + 1]] <- c(g, list(sections = secs))
  }
  list(groups = groups, map = map, meta = meta)
}

nav_sidebar_items <- function(layout) {
  lapply(layout$groups, function(g) {
    if (length(g$sections) == 1) {
      s <- g$sections[[1]]
      return(menuItem(g$label, tabName = s$id, icon = icon(g$icon)))
    }
    subs <- lapply(g$sections, function(s) menuSubItem(s$label, tabName = s$id, icon = icon(s$icon)))
    do.call(menuItem, c(list(text = g$label, icon = icon(g$icon), startExpanded = FALSE, expandedName = g$id), subs))
  })
}

save_bar_ui <- function() {
  tags$div(class = "suite-save",
    tags$span(class = "suite-save-label", icon("save"), "Save"),
    tags$a(href = "#", `data-suite-save` = "page_png", title = "The whole page as a PNG image", "Page PNG"),
    tags$a(href = "#", `data-suite-save` = "page_pdf", title = "Print the page or save it as PDF", "PDF"),
    tags$a(href = "#", `data-suite-save` = "charts_png", title = "Every chart on this tab as PNG", "Charts PNG"),
    tags$a(href = "#", `data-suite-save` = "charts_svg", title = "Every chart on this tab as SVG", "SVG"),
    tags$a(href = "#", `data-suite-save` = "data_csv", title = "The data behind the charts and tables on this tab", "Data CSV"),
    tags$select(class = "suite-save-where", title = "Where files go",
                tags$option(value = "download", "Download"), tags$option(value = "folder", "Console folder")),
    tags$span(class = "suite-save-note"))
}

page_strip_ui <- function(g, s) {
  tags$div(class = "suite-strip", style = paste0("border-left-color:", g$colour), `data-group` = g$label, `data-section` = s$label,
    tags$div(class = "suite-strip-text",
             tags$span(class = "suite-strip-path", style = paste0("color:", g$colour), paste0(g$label, " \u203a ", s$label)),
             tags$span(class = "suite-strip-blurb", s$blurb)),
    save_bar_ui())
}

# A module's UI, with its "How it works" diagram below it when it has one (STORY_FOR_MODULE in utils_story.R)
module_ui <- function(mid) {
  ui <- get(paste0(mid, "_ui"), envir = .GlobalEnv)(mid)
  sid <- if (exists("STORY_FOR_MODULE")) STORY_FOR_MODULE[[mid]] else NULL
  if (is.null(sid)) ui else tagList(ui, fluidRow(column(12, story_box(mid, sid))))
}

nav_tab_items <- function(layout) {
  out <- list()
  for (g in layout$groups) for (s in g$sections) {
    body <- if (length(s$modules) == 1) {
      mid <- s$modules
      module_ui(mid)
    } else {
      panels <- lapply(s$modules, function(mid) {
        m <- layout$meta[[mid]]
        tabPanel(title = tagList(icon(m$menu$icon), s$tab_labels[[mid]] %||% m$name), value = mid,
                 tags$div(class = "suite-tab-desc", m$description),
                 module_ui(mid))
      })
      tags$div(class = "suite-section-tabs", do.call(tabsetPanel, c(list(id = paste0("tabs_", s$id)), panels)))
    }
    out[[length(out) + 1]] <- tabItem(tabName = s$id, page_strip_ui(g, s), body)
  }
  out
}

# Open a module wherever it lives: its section in the sidebar, then its inner tab.
nav_goto <- function(session, layout, module_id) {
  if (identical(module_id, "home")) { shinydashboard::updateTabItems(session, "sidebar_menu", "home"); return(invisible(TRUE)) }
  hit <- layout$map[[module_id]]
  if (is.null(hit)) return(invisible(FALSE))
  shinydashboard::updateTabItems(session, "sidebar_menu", hit$section)
  if (!is.null(hit$inner)) {
    updateTabsetPanel(session, paste0("tabs_", hit$section), selected = hit$inner)
    session$sendCustomMessage("suite_inner_tab", list(tabset = paste0("tabs_", hit$section), value = hit$inner))
  }
  invisible(TRUE)
}

# The group a sidebar tabName belongs to (for the connection checks).
nav_group_of <- function(layout, tab) {
  if (is.null(tab) || identical(tab, "home")) return("home")
  for (g in layout$groups) for (s in g$sections) if (identical(s$id, tab)) return(g$id)
  NULL
}

# The module showing for a sidebar tabName (+ inner tab).
nav_module_of <- function(layout, tab, inner = NULL) {
  for (g in layout$groups) for (s in g$sections) if (identical(s$id, tab)) {
    if (length(s$modules) == 1) return(s$modules)
    return(if (!is.null(inner) && inner %in% s$modules) inner else s$modules[[1]])
  }
  NULL
}
