# modules/material.R - "Tu material": everything kept from the career (data/material/_overview.json), built from the
# semester text files (semesters 1-5, 8 and 9; the RMIT exchange semesters 6 and 7 are pending).
#   Panorama: KPI tiles, activity timeline with semester bands, Pareto of documents per course, material by semester.
#   Flujo: sankey semester -> course -> type of document; heatmap course x type; treemap of words.
#   Conexiones: knowledge graph of courses linked by shared vocabulary.
#   Documentos: searchable table of every document; clicking a row opens the course's "Tu material" tab.

MAT_OV <- NULL; MAT_CHARTS <- list()
mat_sem_lab <- function(s) paste0(s, ".\u00ba semestre")

material_charts <- function(ov) {
  cs <- ov$courses; ids <- names(cs)
  dd <- vapply(cs, function(x) as.numeric(x$docs), 0)
  cats <- sort(unique(unlist(lapply(cs, function(x) names(x$categories)))))
  o <- order(-dd); top <- ids[o][1:min(20, length(ids))]
  lab <- function(id) paste(course(id)$clave %||% id, cs[[id]]$nombre)
  # sankey semester -> course -> type
  sems <- sort(unique(vapply(ov$sankey, function(r) as.numeric(r$sem), 0)))
  crs <- unique(vapply(ov$sankey, function(r) r$course, "")); n1 <- length(sems); n2 <- length(crs)
  nodes <- c(mat_sem_lab(sems), vapply(crs, function(i) cs[[i]]$nombre %||% i, ""), cats)
  ncol <- c(rep("#111827", n1), vapply(crs, function(i) area_col(cs[[i]]$area), ""), rep("#2563EB", length(cats)))
  agg <- list(); for (r in ov$sankey) { k <- paste(r$sem, r$course); agg[[k]] <- (agg[[k]] %||% 0) + r$n }
  s1 <- t1 <- v1 <- c()
  for (k in names(agg)) { p <- strsplit(k, " ")[[1]]; s1 <- c(s1, match(as.numeric(p[1]), sems) - 1); t1 <- c(t1, n1 + match(p[2], crs) - 1); v1 <- c(v1, agg[[k]]) }
  for (r in ov$sankey) { s1 <- c(s1, n1 + match(r$course, crs) - 1); t1 <- c(t1, n1 + n2 + match(r$cat, cats) - 1); v1 <- c(v1, r$n) }
  hm <- lapply(top, function(i) as.list(vapply(cats, function(cc) as.numeric(cs[[i]]$categories[[cc]] %||% 0), 0)))
  list(
    list(type = "sankey", title = "Flujo del material: semestre \u2192 materia \u2192 tipo de documento", nodes = as.list(nodes), node_colors = as.list(ncol),
         source = as.list(s1), target = as.list(t1), value = as.list(v1), wide = TRUE,
         takeaway = "El grosor de cada banda es el n\u00famero de documentos. Sigue un semestre hasta sus materias y de ah\u00ed al tipo de trabajo que guardaste."),
    list(type = "heatmap", title = "Tipo de documento por materia (las 20 materias con m\u00e1s material)", x = as.list(cats), y = as.list(vapply(top, lab, "")), z = hm, wide = TRUE,
         takeaway = "Cada celda cuenta documentos. Las columnas oscuras muestran qu\u00e9 tipo de trabajo domin\u00f3 en cada materia."),
    list(type = "treemap", title = "D\u00f3nde est\u00e1 tu texto: palabras por semestre y materia",
         labels = as.list(vapply(ids, function(i) cs[[i]]$nombre, "")), parents = as.list(vapply(ids, function(i) mat_sem_lab(cs[[i]]$sem), "")),
         values = as.list(vapply(ids, function(i) as.numeric(cs[[i]]$words), 0)), wide = TRUE,
         takeaway = "El \u00e1rea de cada rect\u00e1ngulo es la cantidad de palabras le\u00eddas en los documentos de esa materia."))
}

material_ui <- function(id) {
  ov <- load_material_overview()
  if (is.null(ov)) return(tagList(hero(kicker = "Tu material", title = "Tu material", subtitle = "A\u00fan no hay material procesado.")))
  MAT_OV <<- ov; MAT_CHARTS <<- material_charts(ov)
  cs <- ov$courses; ids <- names(cs)
  tot <- function(f) sum(vapply(cs, function(x) as.numeric(x[[f]] %||% 0), 0))
  dd <- vapply(cs, function(x) as.numeric(x$docs), 0); o <- order(-dd)
  # timeline: months of the career only (2004-08 .. 2011-03); outside dates are files copied from elsewhere
  mo <- Filter(function(m) m[[1]] >= "2004-08" && m[[1]] <= "2011-03", ov$months)
  allm <- format(seq(as.Date("2004-08-01"), as.Date("2011-03-01"), by = "month"), "%Y-%m")
  mv <- setNames(rep(0, length(allm)), allm); for (m in mo) mv[[m[[1]]]] <- as.numeric(m[[2]])
  mlab <- function(m) { mm <- c("ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"); paste(mm[as.integer(substr(m, 6, 7))], substr(m, 3, 4)) }
  pk <- which.max(mv)
  bands <- lapply(ov$bands, function(b) list(i1 = max(1, match(b$from, allm, nomatch = 1)), i2 = match(b$to, allm, nomatch = length(allm)), label = paste0(b$sem, ".\u00ba"),
                                              fill = if (b$sem %% 2) "#EEF3FE" else "#F1F3F6"))
  ss <- sort(unique(vapply(cs, function(x) as.numeric(x$sem), 0)))
  sdocs <- vapply(ss, function(s) sum(dd[vapply(cs, function(x) x$sem == s, TRUE)]), 0)
  top <- ids[o][1:min(15, length(ids))]
  g <- ov$graph
  pal <- setNames(lapply(names(PLAN$areas), area_col), names(PLAN$areas))
  kpi <- list(type = "kpis", items = list(list(v = length(ids), l = "materias con material"), list(v = mat_fmt(tot("files")), l = "archivos le\u00eddos"),
    list(v = mat_fmt(tot("docs")), l = "documentos con texto"), list(v = mat_fmt(tot("words")), l = "palabras de texto"),
    list(v = mat_fmt(tot("questions")), l = "preguntas y ejercicios"), list(v = mat_fmt(tot("formulas")), l = "f\u00f3rmulas"), list(v = mat_fmt(tot("code")), l = "programas propios"),
    list(v = mat_fmt(tot("refs")), l = "libros y manuales de referencia")))
  tl <- list(type = "hub_line", title = "Tu carrera mes a mes: archivos con fecha de modificaci\u00f3n", x = as.list(vapply(allm, mlab, "")),
    series = list(list(name = "Archivos", values = as.list(unname(mv)))), bands = bands, ylab = "archivos", xlab = "mes",
    callouts = list(list(i = pk - 1, text = paste0("Pico: ", mv[pk], " archivos en ", mlab(allm[pk])))),
    stats = c(paste0("Periodo: ", mlab(allm[1]), " \u2013 ", mlab(allm[length(allm)])), paste0("Archivos con fecha en el periodo: ", mat_fmt(sum(mv))),
              paste0("Mes de mayor actividad: ", mlab(allm[pk]), " (", mv[pk], ")"), paste0("Meses con actividad: ", sum(mv > 0), " de ", length(mv))),
    notes = c("Las franjas marcan el periodo en que se concentra cada semestre (percentiles 10 a 90 de las fechas de sus archivos).",
              "Los semestres 6.\u00ba y 7.\u00ba (intercambio en RMIT, 2007) todav\u00eda no est\u00e1n procesados; por eso hay un hueco entre 2006 y 2008."))
  par <- list(type = "hub_bars", title = "Documentos por materia (Pareto)", labels = as.list(vapply(top, function(i) cs[[i]]$nombre, "")), values = as.list(unname(dd[top])), pareto = TRUE, total = sum(dd), ylab = "documentos",
    stats = c(paste0("Materias: ", length(ids), "; documentos: ", mat_fmt(sum(dd))), paste0("Las ", sum(cumsum(sort(dd, TRUE)) / sum(dd) <= 0.8) + 1, " materias con m\u00e1s material re\u00fanen el 80 %"),
              paste0("Mayor: ", cs[[ids[o[1]]]]$nombre, " (", dd[o[1]], ")")),
    notes = c("Barras de mayor a menor (las 15 primeras); la l\u00ednea naranja es el porcentaje acumulado sobre todas las materias.", "Haz clic en una materia de la tabla de abajo para abrir su pesta\u00f1a \u00abTu material\u00bb."))
  sem <- list(type = "hub_bars", title = "Documentos por semestre", labels = as.list(mat_sem_lab(ss)), values = as.list(sdocs), ylab = "documentos",
    stats = c(paste0("Semestre con m\u00e1s documentos: ", ss[which.max(sdocs)], ".\u00ba (", max(sdocs), ")")), notes = c("Cada documento cuenta en el semestre del plan de su materia; una materia del 7.\u00ba que cursaste en M\u00e9xico aparece aunque las carpetas de RMIT est\u00e9n pendientes."))
  rows <- lapply(ids[o], function(i) { x <- cs[[i]]
    tags$tr(tags$td(go_link(paste0("un_", i, "_material"), cls = "go-link", tags$b(course(i)$clave %||% i), " ", x$nombre)), tags$td(paste0(x$sem, ".\u00ba")),
            tags$td(area_pill(x$area)), tags$td(x$files), tags$td(x$docs), tags$td(mat_fmt(x$words)), tags$td(x$questions), tags$td(x$formulas), tags$td(x$code), tags$td(x$refs),
            tags$td(class = "muted", paste(head(unlist(x$top_terms), 6), collapse = ", "))) })
  tagList(
    hero(kicker = "IMT \u00b7 Tu material", num = "/ M", title = "Tu material de la carrera",
         subtitle = "Todo lo que guardaste en tus carpetas de los semestres 1.\u00ba a 5.\u00ba, 8.\u00ba y 9.\u00ba, le\u00eddo y organizado: cu\u00e1ndo trabajaste, en qu\u00e9 materias, qu\u00e9 tipo de documentos y c\u00f3mo se conectan los temas.",
         badges = c(paste(length(ids), "materias"), paste(mat_fmt(tot("docs")), "documentos"), "Semestres 6.\u00ba y 7.\u00ba (RMIT): pendientes")),
    mat_visual_ui(kpi),
    tags$div(class = "section-tabs", unique_tabset(tabsetPanel(id = "tabs_mat", type = "tabs",
      tabPanel(tagList(icon("chart-line"), "Panorama"), value = "m_pan", mat_visual_ui(tl), mat_visual_ui(par), mat_visual_ui(sem)),
      tabPanel(tagList(icon("stream"), "Flujo y tipos"), value = "m_flujo", tags$div(class = "vis-grid", chart_box("mat", 1, MAT_CHARTS[[1]]), chart_box("mat", 2, MAT_CHARTS[[2]]), chart_box("mat", 3, MAT_CHARTS[[3]]))),
      tabPanel(tagList(icon("project-diagram"), "Conexiones"), value = "m_kg",
        tags$div(class = "tec-hc", tags$div(class = "hc-title", "Materias conectadas por el vocabulario que comparten"),
          tags$p(class = "muted", "Cada c\u00edrculo es una materia (tama\u00f1o = documentos; color = \u00e1rea). Dos materias se unen cuando sus t\u00e9rminos m\u00e1s caracter\u00edsticos coinciden; la l\u00ednea es m\u00e1s gruesa cuantos m\u00e1s t\u00e9rminos comparten. Pasa el cursor para ver los t\u00e9rminos."),
          tags$div(class = "area-legend", lapply(names(PLAN$areas), function(a) tags$span(class = "al-item", tags$span(class = "al-dot", style = paste0("background:", area_col(a))), area_lab(a)))),
          kgraph_ui(lapply(g$nodes, function(n) c(n, list(desc = paste(head(unlist(cs[[n$id]]$top_terms), 8), collapse = ", ")))), g$links, 600, pal)),
        tags$div(class = "mat-box", tags$div(class = "mat-box-h", icon("link"), " V\u00ednculos m\u00e1s fuertes"),
          tags$table(class = "kv-table ref-table", tags$tr(tags$th("Materia"), tags$th("Materia"), tags$th("T\u00e9rminos compartidos")),
            lapply(head(g$links[order(-vapply(g$links, function(l) as.numeric(l$w), 0))], 15), function(l) tags$tr(tags$td(cs[[l$source]]$nombre), tags$td(cs[[l$target]]$nombre),
              tags$td(paste(unlist(l$terms), collapse = ", "))))))),
      tabPanel(tagList(icon("table"), "Materias y documentos"), value = "m_tabla",
        tags$div(class = "mat-box", tags$div(class = "mat-box-h", icon("th-list"), " Materias con material", tags$span(class = "vis-n", length(ids))),
          tags$div(class = "tbl-scroll", tags$table(class = "kv-table ref-table mat-table", tags$tr(lapply(c("Materia", "Sem.", "\u00c1rea", "Archivos", "Docs", "Palabras", "Preguntas", "F\u00f3rmulas", "C\u00f3digo", "Ref.", "T\u00e9rminos clave"), tags$th)), rows))),
        pbox("Todos los documentos de la carrera", icon_name = "table", status = "dark", sub = paste(length(ov$docs), "documentos"), DT::DTOutput("mat_docs_table")))))))
}

material_server <- function(output) {
  for (k in seq_along(MAT_CHARTS)) local({ kk <- k; output[[paste0("ich_mat_", kk)]] <- plotly::renderPlotly(build_chart(MAT_CHARTS[[kk]])) })
  output$mat_docs_table <- DT::renderDT({
    ov <- MAT_OV; if (is.null(ov)) return(NULL)
    g <- function(f) vapply(ov$docs, function(d) as.character(d[[f]] %||% ""), "")
    cid <- g("course")
    df <- data.frame(Semestre = paste0(g("sem"), ".\u00ba"), Materia = vapply(cid, function(i) ov$courses[[i]]$nombre %||% i, ""), Documento = g("title"), Tipo = g("cat"),
                     Parcial = g("parcial"), Fecha = g("mtime"), Palabras = as.numeric(g("words")), check.names = FALSE, stringsAsFactors = FALSE)
    DT::datatable(df, rownames = FALSE, filter = "top", options = list(pageLength = 20, dom = "tip", order = list(list(5, "asc")), language = list(
      search = "Buscar:", info = "_START_ a _END_ de _TOTAL_ documentos", paginate = list(previous = "Anterior", `next` = "Siguiente"), zeroRecords = "Sin resultados")))
  })
}
