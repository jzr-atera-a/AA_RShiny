# R/nav.R - navigation.
#   Sidebar:  Inicio | Plan de estudios | Semestres (Remedial, 1.o ... 9.o) | Herramientas (Importar material, Acerca de)
#   Ids:      home, plan, sem_<sem id>, importar, acerca           (sidebar tabNames)
#             c_<course id>          course tab inside its semester page (tabs_<sem id>)
#             un_<course>_<tab>      study pill inside a course (pills_<course id>)
# nav_goto(session, id) accepts a course id, any of the ids above, or a study-pill id.

DIAGRAM_TYPES <- c("layers", "chevrons", "hub", "grid", "cycle", "funnel", "horizons", "tree", "matrix", "flow", "fishbone", "timeline")

nav_sidebar <- function() {
  sems <- lapply(unname(PLAN$semesters), function(s) {
    cs <- sem_courses(s$id)
    shinydashboard::menuSubItem(tags$span(class = "sem-item", tags$span(class = "sem-n", if (s$n == 0) "R" else s$n), s$label,
                                          tags$span(class = "sem-count", length(cs))), tabName = paste0("sem_", s$id), icon = NULL)
  })
  list(
    shinydashboard::menuItem("Inicio", tabName = "home", icon = icon("home")),
    shinydashboard::menuItem("Plan de estudios", tabName = "plan", icon = icon("project-diagram")),
    do.call(shinydashboard::menuItem, c(list(text = "Semestres", icon = icon("calendar-alt"), startExpanded = TRUE, expandedName = "semestres"), sems)),
    shinydashboard::menuItem("Importar material", tabName = "importar", icon = icon("hdd")),
    shinydashboard::menuItem("Acerca de", tabName = "acerca", icon = icon("info-circle")))
}

nav_tab_items <- function() {
  sem_items <- lapply(unname(PLAN$semesters), function(s) shinydashboard::tabItem(tabName = paste0("sem_", s$id), semester_page_ui(s)))
  do.call(shinydashboard::tabItems, c(list(
    shinydashboard::tabItem(tabName = "home", home_ui("home")),
    shinydashboard::tabItem(tabName = "plan", plan_ui("plan"))),
    sem_items, list(
    shinydashboard::tabItem(tabName = "importar", importer_ui("imp")),
    shinydashboard::tabItem(tabName = "acerca", about_ui("about")))))
}

nav_goto <- function(session, id) {
  root <- tryCatch(session$rootScope(), error = function(e) session)
  id <- as.character(id %||% "")
  pill <- NULL
  if (grepl("^un_", id)) {                                   # study pill: un_<course>_<tab>
    cid <- names(PLAN$courses)[vapply(names(PLAN$courses), function(k) startsWith(id, paste0("un_", k, "_")), TRUE)][1]
    if (is.na(cid)) return(invisible(FALSE))
    pill <- id; id <- cid
  }
  if (grepl("^(pan|mat)_", id)) { pill <- id; id <- sub("^(pan|mat)_", "", id) }
  id <- sub("^c_", "", id)
  c0 <- PLAN$courses[[id]]
  if (!is.null(c0)) {
    shinydashboard::updateTabItems(root, "sidebar_menu", selected = paste0("sem_", c0$sem_id))
    shiny::updateTabsetPanel(root, paste0("tabs_", c0$sem_id), selected = paste0("c_", id))
    if (!is.null(pill)) root$sendCustomMessage("tecPill", list(tabset = paste0("pills_", id), value = pill))
  } else if (id %in% c("home", "plan", "importar", "acerca") || grepl("^sem_", id)) {
    shinydashboard::updateTabItems(root, "sidebar_menu", selected = id)
  }
  invisible(TRUE)
}
