# R/nav.R - navegación de la app CPM_TAI.
#   Barra lateral:  Inicio | Plan de estudios | Mi progreso
#                   MÓDULOS: un elemento por módulo (M01 ... M13)
#                   PROYECTO INTEGRADOR · TESIS CPM: grupo con todo el contenido de la app de la tesis (tesis_*)
#                   Acerca de
#   Ids:  home, plan, progreso, acerca, mod_<M01>        (tabNames de la barra lateral)
#         tesis_inicio, tesis_cap1 ... tesis_anexos       (pestañas de la tesis)
#         pan_<M01>, un_<M01>_<tema>, bib_<M01>           (pestañas horizontales de un módulo; tabset pills_<M01>)
# nav_goto(session, id) acepta cualquiera de esos ids.

DIAGRAM_TYPES <- c("layers", "chevrons", "hub", "grid", "cycle", "funnel", "horizons", "tree", "matrix", "flow", "fishbone", "timeline")

TESIS_MENU <- list(
  list("tesis_inicio", "Inicio de la tesis", "house"), list("tesis_cap1", "1. Introducci\u00f3n", "flag"), list("tesis_cap2", "2. Marco te\u00f3rico", "book"),
  list("tesis_cap3", "3. Arquitectura y mec\u00e1nica", "sitemap"), list("tesis_cap4", "4. Etapas 1\u20132: PIC", "microchip"),
  list("tesis_cap5", "5. Etapas 3\u20134: Arduino y Jetson", "server"), list("tesis_cap6", "6. Software, gemelo y RA", "vr-cardboard"),
  list("tesis_cap7", "7. Seguimiento y validaci\u00f3n", "route"), list("tesis_cap8", "8. Conclusiones", "flag-checkered"),
  list("tesis_lab", "Laboratorio de seguimiento", "flask"), list("tesis_analisis", "An\u00e1lisis de pruebas en R", "chart-line"),
  list("tesis_plan", "Plan de estudios y tesis", "graduation-cap"), list("tesis_biblio", "Bibliograf\u00eda de la tesis", "bookmark"),
  list("tesis_apendices", "Ap\u00e9ndices t\u00e9cnicos (A, C\u2013F)", "code"), list("tesis_anexos", "Anexos (B, G, nomenclatura)", "folder-open"))
TESIS_IDS <- vapply(TESIS_MENU, `[[`, "", 1)

nav_sidebar <- function() {
  mods <- lapply(unname(PLAN$courses), function(c0)
    shinydashboard::menuItem(tags$span(class = "mod-item", tags$span(class = "mod-n", c0$roman), tags$span(class = "mod-name", c0$nombre),
                                       tags$span(class = "mod-wk", paste0(c0$semanas, " s"))), tabName = paste0("mod_", c0$id)))
  tes <- lapply(TESIS_MENU, function(x) shinydashboard::menuSubItem(x[[2]], tabName = x[[1]], icon = icon(x[[3]])))
  grp <- do.call(shinydashboard::menuItem, c(list(text = "Proyecto integrador \u00b7 Tesis CPM", icon = icon("robot"), startExpanded = FALSE, expandedName = "tesis"), tes))
  grp$attribs$class <- paste(grp$attribs$class, "grp-tesis")
  c(list(
    shinydashboard::menuItem("Inicio", tabName = "home", icon = icon("home")),
    shinydashboard::menuItem("Plan de estudios", tabName = "plan", icon = icon("project-diagram")),
    shinydashboard::menuItem("Mi progreso", tabName = "progreso", icon = icon("chart-line")),
    tags$li(class = "header", "M\u00d3DULOS DE LA CARRERA")),
    mods,
    list(tags$li(class = "header", "PROYECTO INTEGRADOR"), grp,
         tags$li(class = "header", "HERRAMIENTAS"),
         shinydashboard::menuItem("Acerca de", tabName = "acerca", icon = icon("info-circle"))))
}

nav_tab_items <- function() {
  mod_items <- lapply(unname(PLAN$courses), function(c0) local({ cc <- c0
    shinydashboard::tabItem(tabName = paste0("mod_", cc$id), lazy_tab(paste0("mod_", cc$id), function() module_page_ui(cc))) }))
  do.call(shinydashboard::tabItems, c(list(
    shinydashboard::tabItem(tabName = "home", home_ui("home")),
    shinydashboard::tabItem(tabName = "plan", plan_ui("plan")),
    shinydashboard::tabItem(tabName = "progreso", progress_page_ui())),
    mod_items,
    tesis_tab_items(),
    list(shinydashboard::tabItem(tabName = "acerca", about_ui("about")))))
}

nav_goto <- function(session, id) {
  root <- tryCatch(session$rootScope(), error = function(e) session)
  id <- as.character(id %||% "")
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
  } else if (id %in% c("home", "plan", "progreso", "acerca", TESIS_IDS)) {
    shinydashboard::updateTabItems(root, "sidebar_menu", selected = id)
  }
  invisible(TRUE)
}
