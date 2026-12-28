# modules/home.R - Inicio: the programme at a glance, the semesters, and how to use the app.

home_charts <- function() {
  pf <- plan_frame(); pf <- pf[pf$sem > 0, ]
  sems <- 1:9
  by <- function(f) lapply(sems, function(s) sum(pf[[f]][pf$sem == s]))
  ar <- tapply(pf$ca, pf$area, sum); ar <- sort(ar, decreasing = TRUE)
  list(
    list(type = "grouped", title = "Horas semanales por semestre", labels = lapply(sems, function(s) paste0(s, ".\u00ba")),
         series = list(list(name = "Clase (CL)", values = by("cl"), color = "#2563EB"), list(name = "Laboratorio (L)", values = by("l"), color = "#111827")),
         takeaway = "El laboratorio crece a partir del quinto semestre: la carrera pasa de la teor\u00eda a la pr\u00e1ctica de dise\u00f1o, control y automatizaci\u00f3n."),
    list(type = "donut", title = "Cr\u00e9ditos del plan por \u00e1rea (sin remedial)", labels = lapply(names(ar), area_lab), values = as.list(as.numeric(ar)),
         colors = lapply(names(ar), area_col), suffix = " CA",
         takeaway = "Las ciencias b\u00e1sicas y el bloque de mecatr\u00f3nica y control son los dos pilares m\u00e1s grandes del plan."))
}

home_ui <- function(id) {
  ns <- NS(id); pr <- PLAN$program; pf <- plan_frame(); deg <- pf[pf$sem > 0, ]
  nunits <- sum(vapply(UNITS, function(u) length(u$tabs), 0L))
  nvis <- sum(vapply(UNITS, function(u) length(u$overview$visuals) + sum(vapply(u$tabs, function(t) length(t$visuals), 0L)), 0L))
  hub <- list(type = "hub", title = "Los cuatro pilares de la mecatr\u00f3nica", subtitle = "Integraci\u00f3n de disciplinas", centre = "Mecatr\u00f3nica",
              items = list(list(label = "Mec\u00e1nica", text = "Est\u00e1tica; din\u00e1mica; materiales; mecanismos; elementos de m\u00e1quinas"),
                           list(label = "Electr\u00f3nica", text = "Circuitos; electr\u00f3nica anal\u00f3gica; potencia; actuadores"),
                           list(label = "Computaci\u00f3n", text = "Programaci\u00f3n; microcontroladores; redes; sistemas l\u00f3gicos"),
                           list(label = "Control autom\u00e1tico", text = "Modelado; PID; control digital; automatizaci\u00f3n")),
              reading = list("Cada pilar agrupa varias l\u00edneas de materias del plan; los proyectos integradores de 8.\u00ba y 9.\u00ba semestre las combinan en un solo prototipo."))
  HOME_CHARTS <<- home_charts()
  tagList(
    hero(kicker = paste(pr$institucion, "\u00b7 Plan de estudios", pr$clave), num = "/ IMT", title = pr$nombre, subtitle = pr$descripcion,
         badges = c(paste(nrow(pf), "materias"), "9 semestres + remedial", paste(fmt_ca(sum(deg$ca)), "cr\u00e9ditos acad\u00e9micos"), paste(nunits, "temas de estudio")), cls = "hero-home"),
    tags$div(class = "kpi-row",
      stat_tile(nrow(deg), "materias de la carrera", paste("+", sum(pf$sem == 0), "remediales")),
      stat_tile(fmt_ca(sum(deg$ca)), "cr\u00e9ditos acad\u00e9micos", "sin el semestre remedial"),
      stat_tile(sum(deg$l), "horas de laboratorio por semana", "sumadas en los 9 semestres"),
      stat_tile(sum(vapply(PLAN$courses, function(c0) length(c0$req_ids), 0L)), "relaciones de seriaci\u00f3n", "requisito \u2192 materia"),
      stat_tile(nvis + length(PLAN$courses) * 2, "diagramas y gr\u00e1ficas", "incluidos los mapas de cada materia")),
    fluidRow(
      column(7, pbox("Perfil del egresado", icon_name = "user-graduate", status = "primary",
        tags$p(pr$descripcion),
        tags$ol(class = "take-list", lapply(pr$perfil, tags$li)),
        tags$div(class = "sh", "Campos de trabajo"), tags$div(class = "ch-tags", lapply(pr$campos, function(x) tags$span(class = "topic-tag", x))),
        tags$div(class = "desc-links", tags$a(class = "btn-link-tec", href = pr$url, target = "_blank", rel = "noopener", icon("external-link-alt"), " Plan IMT04 en SAMP"),
                 tags$a(class = "btn-link-tec ghost", href = pr$url_anterior, target = "_blank", rel = "noopener", icon("history"), " Plan anterior (IMT02)")))),
      column(5, pbox("Campos y pilares", icon_name = "industry", status = "dark",
        tags$div(class = "ch-tags", lapply(pr$pilares, function(x) tags$span(class = "topic-tag", x))),
        tags$p(class = "small-p", style = "margin-top:10px", "La mecatr\u00f3nica integra mec\u00e1nica, electr\u00f3nica, computaci\u00f3n y control autom\u00e1tico. Cada pilar es una l\u00ednea de materias del plan que se puede seguir en el mapa de seriaci\u00f3n.")))),
    tags$div(class = "unit-visuals", diagram_card(hub, applied_label = "C\u00f3mo usarlo")),
    pbox("Semestres", icon_name = "calendar-alt", status = "dark", sub = "haz clic para abrir",
      tags$div(class = "sem-grid", lapply(unname(PLAN$semesters), function(s) { cs <- sem_courses(s$id)
        go_link(paste0("sem_", s$id), cls = "sem-card",
          tags$div(class = "sem-big", if (s$n == 0) "R" else sprintf("%02d", s$n)), tags$div(class = "sem-name", s$label),
          tags$div(class = "sem-meta", length(cs), " materias \u00b7 ", fmt_ca(sum(vapply(cs, function(x) as.numeric(x$ca), 0))), " CA"),
          tags$div(class = "sem-bar", lapply(cs, function(c0) tags$span(style = paste0("background:", area_col(c0$area), ";flex:", c0$ca), title = c0$nombre))),
          tags$ul(class = "sem-list", lapply(head(cs, 4), function(c0) tags$li(c0$nombre)), if (length(cs) > 4) tags$li(class = "muted", paste("y", length(cs) - 4, "m\u00e1s")))) }))),
    tags$div(class = "vis-grid", chart_box("home", 1, HOME_CHARTS[[1]]), chart_box("home", 2, HOME_CHARTS[[2]])),
    fluidRow(
      column(6, pbox("C\u00f3mo usar la app", icon_name = "route", status = "info",
        tags$ol(class = "ins-steps",
          tags$li(tags$span(class = "step-n", 1), tags$div(tags$b("Elige un semestre"), tags$p("En el men\u00fa lateral; cada materia es una pesta\u00f1a horizontal."))),
          tags$li(tags$span(class = "step-n", 2), tags$div(tags$b("Lee la descripci\u00f3n"), tags$p("Arriba de cada materia: la descripci\u00f3n oficial, la ficha (horas, requisitos) y el temario."))),
          tags$li(tags$span(class = "step-n", 3), tags$div(tags$b("Estudia por temas"), tags$p("Las pesta\u00f1as Panorama y Tema 1, 2\u2026 tienen notas, f\u00f3rmulas, ejemplos resueltos, diagramas animables y autoevaluaci\u00f3n."))),
          tags$li(tags$span(class = "step-n", 4), tags$div(tags$b("Extrae tu material"), tags$p("Herramientas \u203a Extraer material lee las carpetas de cada semestre (otro disco, USB, Google Drive) y escribe un archivo de texto por semestre en la carpeta que elijas.")))))),
      column(6, pbox("Concentraciones afines", icon_name = "puzzle-piece", status = "teal",
        tags$p("Las optativas profesionales y los t\u00f3picos permiten orientar la carrera hacia una concentraci\u00f3n. Entre las que lista la p\u00e1gina del programa:"),
        tags$div(class = "ch-tags", lapply(pr$concentraciones, function(x) tags$span(class = "topic-tag", x))),
        tags$div(class = "sh", "Notaci\u00f3n del plan"),
        tags$table(class = "kv-table", lapply(pr$notacion, function(x) tags$tr(tags$th(x$k), tags$td(x$v))))))))
}
HOME_CHARTS <- list()

home_server <- function(id) moduleServer(id, function(input, output, session) invisible(NULL))

register_home_charts <- function(output) for (k in seq_along(HOME_CHARTS)) local({ kk <- k
  output[[paste0("ich_home_", kk)]] <- plotly::renderPlotly(build_chart(HOME_CHARTS[[kk]])) })
