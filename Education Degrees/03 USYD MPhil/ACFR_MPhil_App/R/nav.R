# R/nav.R - navigation of the MPhil app.
#   Sidebar:  Home | Programme | My progress
#             MODULES: one entry per module (mod_<id>)
#             RESEARCH THESIS: "At a glance" + one entry per chapter (th_<chapter>)
#             RESEARCH PUBLICATIONS: one entry per paper (pp_icra); each paper has horizontal section tabs
#             POSTDOC RESEARCH PUBLICATIONS: pp_montevideo, pp_besancon
#             TOOLS: Extract material, About
#   nav_goto(session, id) accepts any of those ids, a study tab (un_<module>_<tab>, pan_<module>, bib_<module>)
#   or a paper section "pp_<key>@<prefix>_<section>".

DIAGRAM_TYPES <- c("layers", "chevrons", "hub", "grid", "cycle", "funnel", "horizons", "tree", "matrix", "flow", "fishbone", "timeline")
NAV_FIXED <- c("home", "plan", "progreso", "extract", "acerca")

nav_group <- function(text, icon_name, items, cls, open = FALSE) {
  g <- do.call(shinydashboard::menuItem, c(list(text = text, icon = icon(icon_name), startExpanded = open), items))
  g$attribs$class <- paste(g$attribs$class, cls); g
}

nav_sidebar <- function() {
  mods <- lapply(unname(PLAN$courses), function(c0)
    shinydashboard::menuItem(tags$span(class = "mod-item", tags$span(class = "mod-n", sprintf("%02d", c0$num)), tags$span(class = "mod-name", c0$nombre)), tabName = paste0("mod_", c0$id)))
  th <- PAPER_DATA$thesis
  th_items <- c(list(shinydashboard::menuSubItem("Thesis at a glance", tabName = "th_glance", icon = icon("compass"))),
                if (!is.null(th)) lapply(th$sections, function(s) shinydashboard::menuSubItem(s$label, tabName = paste0("th_", s$name), icon = s$icon)))
  pub <- function(keys) lapply(keys, function(k) shinydashboard::menuSubItem(PAPERS[[k]]$short, tabName = paste0("pp_", k), icon = icon("file-alt")))
  c(list(
    shinydashboard::menuItem("Home", tabName = "home", icon = icon("home")),
    shinydashboard::menuItem("Programme", tabName = "plan", icon = icon("project-diagram")),
    shinydashboard::menuItem("My progress", tabName = "progreso", icon = icon("chart-line")),
    tags$li(class = "header", "MODULES")), mods,
    list(tags$li(class = "header", "RESEARCH"),
         nav_group("Research Thesis", "graduation-cap", th_items, "grp-thesis"),
         nav_group("Research Publications", "file-alt", pub(c("icra")), "grp-pubs"),
         nav_group("PostDoc Research Publications", "microscope", pub(c("montevideo", "besancon")), "grp-postdoc"),
         tags$li(class = "header", "TOOLS"),
         shinydashboard::menuItem("Extract material", tabName = "extract", icon = icon("file-import")),
         shinydashboard::menuItem("About", tabName = "acerca", icon = icon("info-circle"))))
}

nav_tab_items <- function() {
  mod_items <- lapply(unname(PLAN$courses), function(c0) local({ cc <- c0
    shinydashboard::tabItem(tabName = paste0("mod_", cc$id), lazy_tab(paste0("mod_", cc$id), function() module_page_ui(cc))) }))
  do.call(shinydashboard::tabItems, c(list(
    shinydashboard::tabItem(tabName = "home", home_ui("home")),
    shinydashboard::tabItem(tabName = "plan", plan_ui("plan")),
    shinydashboard::tabItem(tabName = "progreso", progress_page_ui())),
    mod_items, thesis_tab_items(), paper_tab_items(),
    list(shinydashboard::tabItem(tabName = "extract", admin_ui("adm")),
         shinydashboard::tabItem(tabName = "acerca", about_ui("about")))))
}

nav_goto <- function(session, id) {
  root <- tryCatch(session$rootScope(), error = function(e) session)
  id <- as.character(id %||% "")
  if (grepl("@", id, fixed = TRUE)) {                                  # paper section
    parts <- strsplit(id, "@", fixed = TRUE)[[1]]; key <- sub("^pp_", "", parts[1]); p <- PAPERS[[key]]
    shinydashboard::updateTabItems(root, "sidebar_menu", selected = parts[1])
    if (!is.null(p)) root$sendCustomMessage("tecPill", list(tabset = paste0("ptabs_", p$prefix), value = parts[2]))
    return(invisible(TRUE))
  }
  if (grepl("^(th|pp)_", id)) { shinydashboard::updateTabItems(root, "sidebar_menu", selected = id); return(invisible(TRUE)) }
  pill <- NULL
  if (grepl("^un_", id)) {
    cid <- names(PLAN$courses)[vapply(names(PLAN$courses), function(k) startsWith(id, paste0("un_", k, "_")), TRUE)][1]
    if (is.na(cid)) return(invisible(FALSE))
    pill <- id; id <- cid
  }
  if (grepl("^(pan|bib)_", id)) { pill <- id; id <- sub("^(pan|bib)_", "", id) }
  id <- sub("^(c|mod)_", "", id)
  c0 <- PLAN$courses[[id]]
  if (!is.null(c0)) {
    shinydashboard::updateTabItems(root, "sidebar_menu", selected = paste0("mod_", id))
    if (!is.null(pill)) root$sendCustomMessage("tecPill", list(tabset = paste0("pills_", id), value = pill))
  } else if (id %in% NAV_FIXED) shinydashboard::updateTabItems(root, "sidebar_menu", selected = id)
  invisible(TRUE)
}
