# modules/home.R - Inicio: la carrera de un vistazo, los 13 módulos y el proyecto integrador.

home_charts <- function() {
  cs <- unname(PLAN$courses)
  wk <- vapply(cs, function(c0) as.numeric(c0$semanas), 0)
  bl <- tapply(wk, vapply(cs, function(c0) c0$sem, 0), sum)
  list(
    list(type = "bar", title = "Semanas lectivas por m\u00f3dulo", labels = lapply(cs, function(c0) paste(c0$roman, short_title(c0$nombre))), values = as.list(wk),
         colors = lapply(cs, function(c0) area_col(c0$area)), suffix = " sem", horizontal = TRUE,
         takeaway = "Interfaces y Controladores (VIII) es el m\u00f3dulo m\u00e1s largo: 10 de las 68 semanas son de entrada y salida."),
    list(type = "donut", title = "Semanas por bloque de la carrera", labels = lapply(names(bl), function(k) PLAN$semesters[[as.integer(k) + 1]]$short),
         values = as.list(as.numeric(bl)), colors = lapply(names(bl), function(k) area_col(cs[[which(vapply(cs, function(c0) c0$sem, 0) == as.integer(k))[1]]]$area)), suffix = " sem",
         takeaway = "Las microcomputadoras (VI a IX) ocupan 22 semanas, casi un tercio de la carrera."))
}
HOME_CHARTS <- list()

home_ui <- function(id) {
  pr <- PLAN$program; cs <- unname(PLAN$courses)
  ntabs <- sum(vapply(UNITS, function(u) length(u$tabs), 0L)); ntem <- sum(vapply(UNITS, function(u) sum(vapply(u$tabs, function(t) identical(t$kind, "unit"), TRUE)), 0L))
  nfor <- sum(vapply(UNITS, function(u) sum(vapply(u$tabs, function(t) length(t$formulas), 0L)), 0L))
  nvis <- sum(vapply(UNITS, function(u) length(u$overview$visuals) + sum(vapply(u$tabs, function(t) length(t$visuals), 0L)), 0L))
  nsim <- length(unique(unlist(lapply(UNITS, function(u) lapply(Filter(function(t) identical(t$kind, "sim"), u$tabs), function(t) vapply(t$sims, function(s) s$id, ""))))))
  HOME_CHARTS <<- home_charts()
  tot <- sum(vapply(cs, function(c0) as.numeric(c0$semanas), 0))
  hub <- list(type = "hub", title = "Los cinco pilares de la carrera", subtitle = "De la electricidad a la rob\u00f3tica", centre = "Automatizaci\u00f3n industrial",
              items = list(list(label = "Electricidad y electr\u00f3nica", text = "M\u00f3dulos I y II: circuitos, semiconductores, potencia"),
                           list(label = "Electr\u00f3nica digital", text = "M\u00f3dulos III a V: l\u00f3gica, MSI, secuenciales, memorias"),
                           list(label = "Microcomputadoras", text = "M\u00f3dulos VI a IX: Z80, ensamblador, interfaces, dise\u00f1o"),
                           list(label = "Interfaz y procesadores", text = "M\u00f3dulos X a XII: A/D, potencia, 16 bits, PIC"),
                           list(label = "Rob\u00f3tica", text = "M\u00f3dulo XIII: sensores, motores, mec\u00e1nica, control")),
              reading = list("Cada pilar es un bloque de m\u00f3dulos; el proyecto integrador de la tesis CPM los combina en un solo veh\u00edculo."))
  tagList(
    hero(kicker = paste(pr$institucion, "\u00b7 Carrera t\u00e9cnica"), num = "/ CPM", title = pr$nombre, subtitle = pr$descripcion,
         badges = c("13 m\u00f3dulos", pr$duracion, paste(ntem, "temas principales"), paste(nsim, "simuladores"), "Proyecto integrador: tesis CPM"), cls = "hero-home"),
    tags$div(class = "kpi-row",
      stat_tile(13, "m\u00f3dulos", "en seis bloques"), stat_tile(tot, "semanas lectivas", "18 meses en total"),
      stat_tile(ntem, "temas principales", "una pesta\u00f1a horizontal cada uno"), stat_tile(nfor, "f\u00f3rmulas y reglas", "en notas y en LaTeX"),
      stat_tile(nvis + 13 * 2, "diagramas y gr\u00e1ficas", "incluidos los diagramas animados")),
    pbox("La carrera en el tiempo", icon_name = "stream", status = "primary", sub = "haz clic en un m\u00f3dulo",
      tags$div(class = "career-line", lapply(cs, function(c0) go_link(c0$id, cls = "", style = paste0("flex:", c0$semanas, ";background:", area_col(c0$area)), title = paste(c0$clave, c0$nombre), c0$roman))),
      tags$div(class = "career-ticks", tags$span("Semana 0"), tags$span("Semana 22: empieza la programaci\u00f3n"), tags$span("Semana 44"), tags$span(paste("Semana", tot)))),
    pbox("Los 13 m\u00f3dulos", icon_name = "th-large", status = "dark", sub = "cada uno con temas, diagrama animado, simulador y autoevaluaci\u00f3n",
      tags$div(class = "mod-grid", lapply(cs, function(c0) go_link(c0$id, cls = "mod-card",
        tags$div(class = "mc-top", style = paste0("background:", area_col(c0$area)), tags$span(class = "mc-rom", c0$roman), tags$span(class = "mc-wk", paste(c0$semanas, "semanas"))),
        tags$div(class = "mc-body", tags$div(class = "mc-name", c0$nombre), tags$div(class = "mc-desc", trunc_words(c0$descripcion, 20)),
                 tags$div(class = "mc-tags", lapply(head(c0$temario, 3), function(x) tags$span(class = "mc-tag", x)))))))),
    fluidRow(
      column(7, pbox("Perfil del egresado", icon_name = "user-graduate", status = "primary",
        tags$ol(class = "take-list", lapply(pr$perfil, tags$li)),
        tags$div(class = "sh", "Datos de la carrera"),
        tags$table(class = "kv-table", tags$tr(tags$th("Instituci\u00f3n"), tags$td(pr$institucion)), tags$tr(tags$th("Direcci\u00f3n"), tags$td(pr$direccion)),
                   tags$tr(tags$th("Duraci\u00f3n"), tags$td(pr$duracion)), tags$tr(tags$th("Horario"), tags$td(pr$horario)),
                   tags$tr(tags$th("Generaci\u00f3n"), tags$td(paste("Inicio:", pr$inicio)))))),
      column(5, tags$div(class = "tesis-box", style = "margin-bottom:18px",
        tags$h4(icon("robot"), " Proyecto integrador: la tesis CPM"),
        tags$p(HTML("<i>Integraci\u00f3n progresiva de elementos de microelectr\u00f3nica y rob\u00f3tica en un sistema de navegaci\u00f3n aut\u00f3noma con Realidad Aumentada</i>, de Jos\u00e9 Francisco Zubizarreta Rodr\u00edguez (2026).")),
        tags$p("Un veh\u00edculo con direcci\u00f3n Ackermann controlado desde un visor de Realidad Aumentada, integrado en cuatro etapas: PIC16F877A, sensores y actuadores, Arduino y NVIDIA Jetson. Cada etapa se apoya en m\u00f3dulos de la carrera."),
        tags$div(lapply(PLAN$etapas, function(e) tags$div(class = "small-p", tags$span(class = "etapa-chip", paste("Etapa", e$n)), sub("^Etapa \\d+ \u00b7 ", "", e$label), " \u2014 M\u00f3dulos ",
                                                        paste(ROMAN[unlist(e$modulos)], collapse = ", ")))),
        tags$div(style = "margin-top:10px", go_link("tesis_inicio", cls = "btn-link-tec", icon("arrow-right"), " Abrir el proyecto integrador"),
                 tags$a(class = "btn-link-tec ghost", href = pr$url, target = "_blank", rel = "noopener", icon("external-link-alt"), " App publicada"))))),
    tags$div(class = "unit-visuals", diagram_card(hub, applied_label = "C\u00f3mo usarlo")),
    tags$div(class = "vis-grid", chart_box("home", 1, HOME_CHARTS[[1]]), chart_box("home", 2, HOME_CHARTS[[2]])),
    pbox("C\u00f3mo usar la app", icon_name = "route", status = "info",
      tags$ol(class = "ins-steps",
        tags$li(tags$span(class = "step-n", 1), tags$div(tags$b("Elige un m\u00f3dulo"), tags$p("En la barra lateral hay una entrada por m\u00f3dulo, del I al XIII."))),
        tags$li(tags$span(class = "step-n", 2), tags$div(tags$b("Recorre sus pesta\u00f1as"), tags$p("Arriba de cada m\u00f3dulo hay una pesta\u00f1a horizontal por tema principal, m\u00e1s el diagrama animado, las f\u00f3rmulas, el simulador, la autoevaluaci\u00f3n y la bibliograf\u00eda."))),
        tags$li(tags$span(class = "step-n", 3), tags$div(tags$b("Aplica en el proyecto"), tags$p("El grupo Proyecto integrador \u00b7 Tesis CPM contiene la app completa de la tesis: cap\u00edtulos, calculadoras, laboratorio de seguimiento y ap\u00e9ndices."))),
        tags$li(tags$span(class = "step-n", 4), tags$div(tags$b("Mide tu avance"), tags$p("Mi progreso resume tus cuestionarios y pruebas de salida por m\u00f3dulo. Busca cualquier concepto con Ctrl+K."))))))
}

home_server <- function(id) moduleServer(id, function(input, output, session) invisible(NULL))
register_home_charts <- function(output) for (k in seq_along(HOME_CHARTS)) local({ kk <- k
  output[[paste0("ich_home_", kk)]] <- plotly::renderPlotly(build_chart(HOME_CHARTS[[kk]])) })
