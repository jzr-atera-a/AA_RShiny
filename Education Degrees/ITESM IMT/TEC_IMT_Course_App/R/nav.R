# R/nav.R - navigation.
#   Sidebar:  Inicio | Plan de estudios | Semestres (Remedial, 1.o ... 9.o) | Herramientas (Extraer material, Depuraci\u00f3n, Acerca de)
#   Ids:      home, plan, sem_<sem id>, extraer, acerca            (sidebar tabNames)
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
    shinydashboard::menuItem("Tu material", tabName = "material", icon = icon("folder-open"), badgeLabel = "nuevo", badgeColor = "blue"),
    shinydashboard::menuItem("Mi progreso", tabName = "progreso", icon = icon("chart-line")),
    do.call(shinydashboard::menuItem, c(list(text = "Semestres", icon = icon("calendar-alt"), startExpanded = TRUE, expandedName = "semestres"), sems)),
    shinydashboard::menuItem("Extraer material", tabName = "extraer", icon = icon("file-alt")),
    shinydashboard::menuItem("Depuraci\u00f3n", tabName = "depuracion", icon = icon("bug")),
    shinydashboard::menuItem("Acerca de", tabName = "acerca", icon = icon("info-circle")))
}

nav_tab_items <- function() {
  sem_items <- lapply(unname(PLAN$semesters), function(s) shinydashboard::tabItem(tabName = paste0("sem_", s$id), semester_page_ui(s)))
  do.call(shinydashboard::tabItems, c(list(
    shinydashboard::tabItem(tabName = "home", home_ui("home")),
    shinydashboard::tabItem(tabName = "plan", plan_ui("plan")),
    shinydashboard::tabItem(tabName = "material", material_ui("material")),
    shinydashboard::tabItem(tabName = "progreso", progress_page_ui())),
    sem_items, list(
    shinydashboard::tabItem(tabName = "extraer", admin_ui("adm")),
    shinydashboard::tabItem(tabName = "depuracion", debug_ui("dbg")),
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
  if (grepl("^pan_", id)) { pill <- id; id <- sub("^pan_", "", id) }
  id <- sub("^c_", "", id)
  c0 <- PLAN$courses[[id]]
  if (!is.null(c0)) {
    shinydashboard::updateTabItems(root, "sidebar_menu", selected = paste0("sem_", c0$sem_id))
    shiny::updateTabsetPanel(root, paste0("tabs_", c0$sem_id), selected = paste0("c_", id))
    if (!is.null(pill)) root$sendCustomMessage("tecPill", list(tabset = paste0("pills_", id), value = pill))
  } else if (id %in% c("home", "plan", "material", "progreso", "extraer", "depuracion", "acerca") || grepl("^sem_", id)) {
    shinydashboard::updateTabItems(root, "sidebar_menu", selected = id)
  }
  invisible(TRUE)
}
