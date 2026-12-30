# modules/plan.R - Plan de estudios: mapa de la carrera por bloques, seriación, carga y relación con la tesis.

plan_charts <- function() {
  cs <- unname(PLAN$courses); wk <- vapply(cs, function(c0) as.numeric(c0$semanas), 0)
  ntem <- vapply(cs, function(c0) sum(vapply(UNITS[[c0$id]]$tabs, function(t) identical(t$kind, "unit"), TRUE)), 0)
  nfor <- vapply(cs, function(c0) sum(vapply(UNITS[[c0$id]]$tabs, function(t) length(t$formulas), 0L)), 0)
  list(
    list(type = "line", title = "Semanas acumuladas a lo largo de la carrera", x = as.list(seq_along(cs)), xlab = "M\u00f3dulo", ylab = "Semanas acumuladas",
         series = list(list(name = "Semanas acumuladas", values = as.list(cumsum(wk)), color = "#3E93EF", markers = TRUE)),
         points = list(list(x = 8, y = sum(wk[1:8]), text = "M\u00f3dulo VIII: 10 semanas de interfaces")),
         takeaway = "La pendiente se empina en el m\u00f3dulo VIII y en los tres m\u00f3dulos finales, de 8 semanas cada uno."),
    list(type = "grouped", title = "Contenido de estudio por m\u00f3dulo", labels = lapply(cs, function(c0) c0$roman),
         series = list(list(name = "Temas principales", values = as.list(ntem), color = "#0F4C81"), list(name = "F\u00f3rmulas y reglas", values = as.list(nfor), color = "#3E93EF")),
         takeaway = "Cada tema principal tiene notas, un ejemplo resuelto, f\u00f3rmulas, diagramas y preguntas de repaso."))
}
PLAN_CHARTS <- list()

curriculum_map_ui <- function() {
  tags$div(class = "cmap",
    lapply(unname(PLAN$semesters), function(s) { cs <- sem_courses(s$id)
      tags$div(class = "cmap-col",
        tags$div(class = "cmap-head", tags$span(class = "cmap-n", s$n + 1), tags$span(s$short), tags$span(class = "cmap-ca", sum(vapply(cs, function(x) as.numeric(x$semanas), 0)), " sem")),
        lapply(cs, function(c0) go_link(c0$id, cls = "cmap-cell", style = paste0("border-left-color:", area_col(c0$area)),
          tags$div(class = "cmap-code", c0$clave, tags$span(class = "cmap-h", paste(c0$semanas, "sem"))), tags$div(class = "cmap-name", c0$nombre))))
    }))
}

plan_ui <- function(id) {
  PLAN_CHARTS <<- plan_charts(); cs <- unname(PLAN$courses)
  tagList(
    hero(kicker = paste(PLAN$program$clave, "\u00b7 Plan de estudios"), num = "/ 00", title = "Plan de estudios",
         subtitle = "Los 13 m\u00f3dulos de la carrera en sus seis bloques, la seriaci\u00f3n entre ellos y su relaci\u00f3n con las etapas del proyecto integrador.",
         badges = c("13 m\u00f3dulos", "6 bloques", "68 semanas lectivas", "Folleto del a\u00f1o 2000")),
    tags$div(class = "mod-tabs", unique_tabset(tabsetPanel(id = "tabs_plan", type = "tabs",
      tabPanel(tagList(icon("th"), "Mapa de la carrera"), value = "p_mapa",
        pbox("Mapa de la carrera por bloques", icon_name = "th", status = "primary", sub = "haz clic en un m\u00f3dulo",
             tags$div(class = "area-legend", lapply(names(PLAN$areas), function(a) tags$span(class = "al-item", tags$span(class = "al-dot", style = paste0("background:", area_col(a))), area_lab(a)))),
             curriculum_map_ui(),
             tags$p(class = "small-p muted", "Cada columna es un bloque; cada celda, un m\u00f3dulo con su duraci\u00f3n en semanas."))),
      tabPanel(tagList(icon("project-diagram"), "Seriaci\u00f3n"), value = "p_seriacion",
        tags$div(class = "unit-visuals", tags$div(class = "diagram-card", tags$div(class = "dc-kicker", "Ruta de la carrera"),
          tags$h4(class = "dc-title", "Cada m\u00f3dulo se apoya en el anterior"),
          tags$div(class = "dc-svg seriation-wide", HTML(seriation_svg(all = TRUE, W = 1300))),
          tags$div(class = "dc-panel", tags$div(class = "dc-col", tags$div(class = "dc-h", "C\u00f3mo leer el mapa"),
            tags$ul(tags$li("Las columnas son los bloques. La carrera es una secuencia: cada m\u00f3dulo pide el anterior."),
                    tags$li("Haz clic en un m\u00f3dulo para abrirlo."))),
            tags$div(class = "dc-col", tags$div(class = "dc-h", "Fuente"), tags$p("Orden y duraci\u00f3n tomados del folleto de la carrera (inicio el 3 de abril de 2000)."))))),
        tags$div(class = "vis-grid", chart_box("plan", 1, PLAN_CHARTS[[1]]), chart_box("plan", 2, PLAN_CHARTS[[2]]))),
      tabPanel(tagList(icon("robot"), "M\u00f3dulos y tesis"), value = "p_tesis",
        pbox("Las cuatro etapas del proyecto integrador y los m\u00f3dulos que las sustentan", icon_name = "robot", status = "primary",
          tags$p("Seg\u00fan la figura 1.1 de la tesis CPM, el proyecto recorri\u00f3 cuatro etapas de integraci\u00f3n electr\u00f3nica sobre la base de los fundamentos de los m\u00f3dulos I a V."),
          tags$table(class = "kv-table ref-table", tags$tr(tags$th("Etapa"), tags$th("M\u00f3dulos que la sustentan")),
            lapply(PLAN$etapas, function(e) tags$tr(tags$td(tags$b(e$label)), tags$td(lapply(unlist(e$modulos), function(n) course_chip(sprintf("M%02d", n))))))),
          tags$div(class = "sh", "Qu\u00e9 aporta cada m\u00f3dulo a la tesis"),
          tags$table(class = "kv-table ref-table", tags$tr(tags$th("M\u00f3dulo"), tags$th("En la tesis CPM")),
            lapply(cs, function(c0) tags$tr(tags$td(course_chip(c0$id)), tags$td(HTML(md_inline(c0$tesis)))))))),
      tabPanel(tagList(icon("table"), "Todos los m\u00f3dulos"), value = "p_tabla",
        pbox("Todos los m\u00f3dulos", icon_name = "table", status = "dark", sub = "13 m\u00f3dulos", DT::DTOutput("plan_table")))))))
}

plan_server <- function(output) {
  for (k in seq_along(PLAN_CHARTS)) local({ kk <- k; output[[paste0("ich_plan_", kk)]] <- plotly::renderPlotly(build_chart(PLAN_CHARTS[[kk]])) })
  output$plan_table <- DT::renderDT({
    cs <- unname(PLAN$courses)
    df <- data.frame(Modulo = vapply(cs, function(c0) c0$roman, ""), Nombre = vapply(cs, function(c0) c0$nombre, ""),
                     Bloque = vapply(cs, function(c0) sem_short(c0$sem), ""), Semanas = vapply(cs, function(c0) as.numeric(c0$semanas), 0),
                     Temario = vapply(cs, function(c0) paste(c0$temario, collapse = "; "), ""), check.names = FALSE, stringsAsFactors = FALSE)
    names(df)[1] <- "M\u00f3dulo"
    DT::datatable(df, rownames = FALSE, options = list(pageLength = 13, dom = "t", language = list(zeroRecords = "Sin resultados")))
  })
}
