# modules/plan.R - Plan de estudios: curriculum map, prerequisite map, workload and the full course table.

plan_charts <- function() {
  pf <- plan_frame(); sems <- 0:9
  lab <- vapply(sems, function(s) if (s == 0) "Rem." else paste0(s, ".\u00ba"), "")
  by <- function(f) lapply(sems, function(s) sum(pf[[f]][pf$sem == s]))
  key <- vapply(names(PLAN$courses), function(id) length(open_chain(id)), 0L); key <- sort(key[key > 0], decreasing = TRUE)[1:12]
  ca_cum <- cumsum(vapply(1:9, function(s) sum(pf$ca[pf$sem == s]), 0))
  list(
    list(type = "grouped", title = "Carga semanal por semestre", labels = as.list(lab),
         series = list(list(name = "Clase (CL)", values = by("cl"), color = "#2563EB"), list(name = "Laboratorio (L)", values = by("l"), color = "#111827"),
                       list(name = "Unidades (U)", values = by("u"), color = "#A9B4C4")),
         takeaway = "El semestre remedial es el m\u00e1s pesado en unidades (80) porque re\u00fane nueve cursos de nivelaci\u00f3n; dentro de la carrera, la carga se mantiene entre 48 y 52 unidades."),
    list(type = "line", title = "Cr\u00e9ditos acumulados a lo largo de la carrera", x = as.list(1:9), xlab = "Semestre", ylab = "Cr\u00e9ditos acumulados (CA)",
         series = list(list(name = "Cr\u00e9ditos acumulados", values = as.list(round(ca_cum, 1)), color = "#2563EB", markers = TRUE)),
         points = list(list(x = 5, y = round(ca_cum[5], 1), text = paste0("Mitad de la carrera: ", round(ca_cum[5], 1), " CA"))),
         takeaway = paste0("La carrera suma ", fmt_ca(round(ca_cum[9], 1)), " cr\u00e9ditos en nueve semestres, a un ritmo casi constante de 18 a 19.5 por semestre.")),
    list(type = "bar", horizontal = TRUE, title = "Materias llave: cu\u00e1ntas materias dependen de cada una (directa o indirectamente)",
         labels = lapply(names(key), function(i) paste(course(i)$clave, course(i)$nombre)), values = as.list(as.numeric(key)), colors = rep(list("#2563EB"), length(key)),
         suffix = " materias", wide = TRUE,
         takeaway = "Reprobar una materia llave retrasa toda la cadena que depende de ella: son las que conviene priorizar al planear la carga."),
    list(type = "donut", title = "Materias por tipo", labels = as.list(names(table(pf$tipo))), values = as.list(as.numeric(table(pf$tipo))),
         colors = list("#2563EB", "#111827", "#7FA2F7", "#64748B", "#A9B4C4", "#334155")[seq_along(table(pf$tipo))]))
}
PLAN_CHARTS <- list()

curriculum_map_ui <- function() {
  tags$div(class = "cmap",
    lapply(unname(PLAN$semesters), function(s) { cs <- sem_courses(s$id)
      tags$div(class = "cmap-col",
        go_link(paste0("sem_", s$id), cls = "cmap-head", tags$span(class = "cmap-n", if (s$n == 0) "R" else s$n), tags$span(s$short),
                tags$span(class = "cmap-ca", fmt_ca(sum(vapply(cs, function(x) as.numeric(x$ca), 0))), " CA")),
        lapply(cs, function(c0) go_link(c0$id, cls = paste("cmap-cell", paste0("tipo-", slug(c0$tipo))), style = paste0("border-left-color:", area_col(c0$area)),
          tags$div(class = "cmap-code", c0$clave, tags$span(class = "cmap-h", paste(c0$cl, c0$l, c0$u, sep = "-"))), tags$div(class = "cmap-name", c0$nombre))))
    }))
}

plan_ui <- function(id) {
  PLAN_CHARTS <<- plan_charts(); pf <- plan_frame()
  legend <- tags$div(class = "area-legend", lapply(names(PLAN$areas), function(a) tags$span(class = "al-item", tags$span(class = "al-dot", style = paste0("background:", area_col(a))), area_lab(a))))
  tagList(
    hero(kicker = paste(PLAN$program$clave, "\u00b7 Plan de estudios"), num = "/ 00", title = "Plan de estudios",
         subtitle = "El mapa completo de la carrera: qu\u00e9 se cursa cada semestre, qu\u00e9 materias abren paso a otras y c\u00f3mo se reparte la carga.",
         badges = c(paste(nrow(pf), "materias"), paste(sum(vapply(PLAN$courses, function(c0) length(c0$req_ids), 0L)), "relaciones de seriaci\u00f3n"), paste(length(PLAN$areas), "\u00e1reas"))),
    tags$div(class = "section-tabs", unique_tabset(tabsetPanel(id = "tabs_plan", type = "tabs",
      tabPanel(tagList(icon("th"), "Mapa curricular"), value = "p_mapa",
        pbox("Mapa curricular", icon_name = "th", status = "primary", sub = "haz clic en una materia", legend, curriculum_map_ui(),
             tags$p(class = "small-p muted", "Cada celda muestra la clave y las horas CL-L-U. El color del borde indica el \u00e1rea; las celdas punteadas son optativas."))),
      tabPanel(tagList(icon("project-diagram"), "Seriaci\u00f3n"), value = "p_seriacion",
        tags$div(class = "unit-visuals", tags$div(class = "diagram-card", tags$div(class = "dc-kicker", "Requisitos del plan"),
          tags$h4(class = "dc-title", "Mapa de seriaci\u00f3n: cada curva va de un requisito a la materia que lo pide"),
          tags$div(class = "dc-svg seriation-wide", HTML(seriation_svg(all = TRUE, W = 1500))),
          tags$div(class = "dc-panel", tags$div(class = "dc-col", tags$div(class = "dc-h", "C\u00f3mo leer el mapa"),
            tags$ul(tags$li("Las columnas son semestres. Una curva une un requisito (izquierda) con la materia que lo exige (derecha)."),
                    tags$li("Las cadenas largas (matem\u00e1ticas \u2192 ecuaciones diferenciales \u2192 control \u2192 control digital \u2192 laboratorio de control) marcan la ruta cr\u00edtica."),
                    tags$li("Haz clic en una materia para abrirla; en su Panorama ver\u00e1s solo su propia cadena."))),
            tags$div(class = "dc-col", tags$div(class = "dc-h", "Fuente"), tags$p("Requisitos tomados de las fichas oficiales (SAMP) y de los programas sint\u00e9ticos de cada departamento. Donde la ficha no los publica, la materia aparece sin requisito."))))),
        tags$div(class = "story-chart", chart_box("plan", 3, PLAN_CHARTS[[3]]))),
      tabPanel(tagList(icon("balance-scale"), "Carga acad\u00e9mica"), value = "p_carga",
        tags$div(class = "vis-grid", chart_box("plan", 1, PLAN_CHARTS[[1]]), chart_box("plan", 2, PLAN_CHARTS[[2]])),
        tags$div(class = "vis-grid", chart_box("plan", 4, PLAN_CHARTS[[4]]),
          tags$div(class = "chart-box", tags$div(class = "cb-head", "La notaci\u00f3n CL-L-U-CA"),
            tags$table(class = "kv-table", lapply(PLAN$program$notacion, function(x) tags$tr(tags$th(x$k), tags$td(x$v)))),
            tags$p(class = "small-p", "Ejemplo: Laboratorio de instrumentaci\u00f3n y mediciones es 1-2-4 con 1.5 CA: una hora de clase y dos de laboratorio por semana, cuatro unidades de carga y 1.5 cr\u00e9ditos.")))),
      tabPanel(tagList(icon("table"), "Todas las materias"), value = "p_tabla",
        pbox("Todas las materias del plan", icon_name = "table", status = "dark", sub = paste(nrow(pf), "materias"), DT::DTOutput("plan_table")))))))
}

plan_server <- function(output) {
  for (k in seq_along(PLAN_CHARTS)) local({ kk <- k; output[[paste0("ich_plan_", kk)]] <- plotly::renderPlotly(build_chart(PLAN_CHARTS[[kk]])) })
  output$plan_table <- DT::renderDT({
    pf <- plan_frame()
    df <- data.frame(Semestre = ifelse(pf$sem == 0, "Remedial", paste0(pf$sem, ".\u00ba")), Clave = pf$clave, Materia = pf$nombre, Area = vapply(pf$area, area_lab, ""),
                     Tipo = pf$tipo, CL = pf$cl, L = pf$l, U = pf$u, CA = pf$ca,
                     Requisitos = vapply(pf$id, function(i) paste(vapply(course(i)$req_ids, function(r) course(r)$clave, ""), collapse = ", "), ""),
                     Abre = pf$nopen, check.names = FALSE, stringsAsFactors = FALSE)
    names(df)[4] <- "\u00c1rea"
    DT::datatable(df, rownames = FALSE, filter = "top", options = list(pageLength = 25, dom = "tip", language = list(
      search = "Buscar:", info = "_START_ a _END_ de _TOTAL_ materias", paginate = list(previous = "Anterior", `next` = "Siguiente"), zeroRecords = "Sin resultados")))
  })
}
