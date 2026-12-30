# R/utils_nav.R
# NAVIGATION: sidebar = main group (one per term) > course; a course's units are horizontal tabs in its page.
# Pattern taken from the Atera Operations Hub (sections with horizontal module tabs, nav_goto).
#
#   Start Here            (modules/_module_registry.yml, position: first)
#   Michaelmas            (data/courses.yml terms[1])  > MBA108, MBA7, ...
#   Lent / Easter / Summer
#   Tools                 (modules/_module_registry.yml, position: last) > Analytics, Programme, About
#
# Ids:  course page (sidebar tabName)  c_<course id>
#       horizontal tabs inside it      ov_<course> | un_<course>_<tab> (units, assessment, exam...) | w_<work id> | fw_<course>
# nav_goto(session, id) accepts a course id, a work id, a tool id or any of the ids above.

.nav_env <- new.env(parent = emptyenv())
.nav_env$map <- list()

nav_layout <- function(reg, tools, works) {
  groups <- list(); map <- list(); courses <- list()
  tool_group <- function(g) {
    secs <- lapply(g$modules, function(m) list(id = m$id, label = m$label, icon = m$icon, ui = m$ui, blurb = m$blurb))
    for (s in secs) map[[s$id]] <<- list(section = s$id, inner = NULL)
    list(id = g$id, label = g$label, icon = g$icon, blurb = g$blurb, kind = "tools", sections = secs)
  }
  for (g in tools$groups) if (identical(g$position, "first")) groups[[length(groups) + 1]] <- tool_group(g)
  for (t in reg$terms) {
    secs <- list()
    for (c0 in t$courses) {
      sec <- paste0("c_", c0$id)
      tabs <- course_tab_ids(c0)
      courses[[c0$id]] <- c0
      secs[[length(secs) + 1]] <- list(id = sec, course = c0$id, label = paste(c0$code, "\u00b7", c0$title),
                                       icon = c0$icon %||% "book", type = c0$type, tabs = tabs)
      map[[c0$id]] <- list(section = sec, inner = NULL)
      map[[sec]] <- list(section = sec, inner = NULL)
      for (tb in tabs) map[[tb]] <- list(section = sec, inner = tb)
      for (w in c0$works) if (is.null(map[[w]])) map[[w]] <- list(section = sec, inner = paste0("w_", w))
    }
    groups[[length(groups) + 1]] <- list(id = t$id, label = t$label, icon = t$icon, blurb = t$blurb, dates = t$dates,
                                         colour = t$colour, kind = "term", sections = secs)
  }
  for (g in tools$groups) if (!identical(g$position, "first")) groups[[length(groups) + 1]] <- tool_group(g)
  list(groups = groups, map = map, courses = courses)
}

# The horizontal tabs of a course, in order.
course_tab_ids <- function(c0) {
  u <- if (exists("UNITS")) UNITS[[c0$id]] else NULL
  wk <- if (length(c0$weeks)) vapply(c0$weeks, function(w) paste0("wk_", c0$id, "_", w$id), "") else if (is.null(u)) paste0("wk_", c0$id)
  un <- if (!is.null(u)) vapply(u$tabs, function(t) t$uid, "") else character(0)
  c(paste0("ov_", c0$id), un, if (length(c0$works)) paste0("w_", c0$works), if (length(c0$diagrams)) paste0("fw_", c0$id), wk)
}

nav_register <- function(layout) { .nav_env$map <- layout$map; invisible(layout) }

nav_sidebar_items <- function(layout) {
  lapply(layout$groups, function(g) {
    if (g$kind == "tools" && length(g$sections) == 1) {
      s <- g$sections[[1]]
      return(shinydashboard::menuItem(s$label, tabName = s$id, icon = shiny::icon(s$icon)))
    }
    subs <- lapply(g$sections, function(s) {
      it <- shinydashboard::menuSubItem(s$label, tabName = s$id, icon = shiny::icon(s$icon %||% "circle"))
      if (!is.null(s$type)) it <- htmltools::tagAppendAttributes(it, class = paste0("sub-type sub-", slug(s$type)))
      it
    })
    mi <- do.call(shinydashboard::menuItem, c(list(text = g$label, icon = shiny::icon(g$icon), expandedName = g$id,
                                                  startExpanded = FALSE), subs))
    htmltools::tagAppendAttributes(mi, class = paste0("grp grp-", g$id))
  })
}

nav_tab_items <- function(layout) {
  out <- list()
  for (g in layout$groups) for (s in g$sections) {
    if (g$kind == "tools") {
      ui_fn <- get(s$ui, mode = "function")
      out[[length(out) + 1]] <- shinydashboard::tabItem(tabName = s$id,
        if (!is.null(s$blurb)) section_blurb(g$label, s$label, s$blurb), ui_fn(s$id))
    } else {
      out[[length(out) + 1]] <- shinydashboard::tabItem(tabName = s$id, course_page_ui(s$course, g))
    }
  }
  out
}

section_blurb <- function(group, label, blurb)
  shiny::div(class = "section-blurb", shiny::span(class = "section-blurb-path", paste0(group, " \u203a ", label)), " ", blurb)

nav_goto <- function(session, id) {
  root <- tryCatch(session$rootScope(), error = function(e) session)
  m <- .nav_env$map[[id]]
  sec <- if (is.null(m)) id else m$section
  shinydashboard::updateTabItems(root, "sidebar_menu", selected = sec)
  if (!is.null(m$inner)) shiny::updateTabsetPanel(root, paste0("tabs_", sec), selected = m$inner)
  invisible(TRUE)
}
