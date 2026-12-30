# R/views_cpm.R - la página de cada módulo de la carrera.
#   mod_<id>  (barra lateral): encabezado del módulo, descripción, ficha, temario y su papel en la tesis CPM;
#   debajo, pestañas horizontales (tabset pills_<id>):
#     Panorama | Tema 1 … Tema n (un tema principal del temario cada una) | Diagrama animado | Conceptos y fórmulas |
#     Simulador | Autoevaluación | Bibliografía
# Las páginas se construyen la primera vez que se abren (lazy_tab) y se guardan.

SEM_CHARTS <- list()
trunc_words <- function(x, n) { w <- strsplit(as.character(x %||% ""), "\\s+")[[1]]; if (length(w) <= n) x else paste0(paste(w[1:n], collapse = " "), "\u2026") }
ROMAN <- c("I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII")

tesis_box <- function(c0) {
  et <- unlist(c0$etapas)
  tags$div(class = "tesis-box",
    tags$h4(icon("robot"), " Este m\u00f3dulo en la tesis CPM"),
    tags$p(HTML(md_inline(c0$tesis))),
    if (length(et)) tags$div(lapply(et, function(e) tags$span(class = paste("etapa-chip", if (grepl("^Base", e)) "base"), e))),
    tags$div(style = "margin-top:8px", go_link("tesis_inicio", cls = "go-link", icon("arrow-right"), " Abrir el proyecto integrador")))
}

module_page_ui <- function(c0) {
  u <- UNITS[[c0$id]]; tabs <- module_tabs_ordered(u)
  n_temas <- sum(vapply(tabs, function(t) identical(t$kind, "unit"), TRUE))
  pills <- list(tabPanel(tagList(icon("compass"), "Panorama"), value = paste0("pan_", c0$id), module_overview_ui(c0, u)))
  for (t in tabs) pills[[length(pills) + 1]] <- local({ tt <- t
    lab <- if (identical(tt$kind, "unit")) tagList(tags$span(class = "mt-n", sprintf("%02d", as.integer(tt$n))), tt$short %||% short_title(tt$title)) else unit_tab_label(tt)
    tabPanel(lab, value = tt$uid, if (tt$kind %in% LEARN_KINDS) learn_page_ui(c0, tt) else unit_page_ui(c0, tt)) })
  pills[[length(pills) + 1]] <- tabPanel(tagList(icon("book"), "Bibliograf\u00eda"), value = paste0("bib_", c0$id), module_biblio_ui(c0))
  tags$div(class = "pane course-pane",
    hero(kicker = paste(c0$clave, toupper(sem_label(c0$sem)), paste(c0$semanas, "SEMANAS"), sep = " \u00b7 "), num = paste0("/ ", sprintf("%02d", c0$num)),
         title = c0$nombre, subtitle = c0$descripcion,
         badges = c(paste(n_temas, "temas principales"), "Diagrama animado", paste(length(Filter(function(t) identical(t$kind, "sim"), tabs)[[1]]$sims %||% list()), "simuladores"),
                    "Autoevaluaci\u00f3n", paste(length(c0$biblio), "referencias"))),
    tags$div(class = "mod-tabs", unique_tabset(do.call(tabsetPanel, c(list(id = paste0("pills_", c0$id), type = "tabs"), pills)))))
}

# orden de las pestañas: temas principales, diagrama animado, conceptos, simulador, autoevaluación
module_tabs_ordered <- function(u) {
  if (is.null(u)) return(list())
  ord <- c(unit = 1, arq = 2, conceptos = 3, sim = 4, codelab = 5, autoeval = 6)
  k <- vapply(u$tabs, function(t) ord[[t$kind]] %||% 9, 0) * 1000 + vapply(u$tabs, function(t) as.numeric(t$n %||% 0), 0)
  u$tabs[order(k)]
}

# título corto para la pestaña: lo que va antes de los dos puntos o las primeras palabras
short_title <- function(x) { x <- sub(":.*$", "", as.character(x)); w <- strsplit(x, "\\s+")[[1]]; if (length(w) > 5) paste(paste(w[1:5], collapse = " "), "\u2026") else x }

module_overview_ui <- function(c0, u) {
  ov <- u$overview %||% list(); units <- module_tabs_ordered(u)
  desc <- pbox("Descripci\u00f3n del m\u00f3dulo", icon_name = "align-left", status = "primary", sub = c0$clave, cls = "desc-box", tags$p(class = "desc-lead", c0$descripcion),
               tags$div(class = "desc-links", tags$span(class = "desc-src", icon("book"), " Fuente: ", c0$fuente)))
  tagList(
    headline_view(list(headline = ov$headline)),
    tesis_box(c0),
    fluidRow(
      column(7, pbox("Lo que aprender\u00e1s", icon_name = "compass", status = "primary",
        if (!is.null(ov$lead)) tags$div(class = "insight-box", tags$div(class = "ib-title", icon("lightbulb"), " La idea central"), tags$p(ov$lead)),
        tags$p(c0$descripcion),
        if (length(ov$themes)) tagList(tags$div(class = "sh", "Temario del folleto (año 2000)"), tags$div(class = "ch-tags", lapply(unlist(ov$themes), function(x) tags$span(class = "topic-tag", x)))))),
      column(5, pbox("Resultados de aprendizaje", icon_name = "bullseye", status = "success",
        tags$ol(class = "take-list", lapply(unlist(ov$outcomes), tags$li)),
        tags$div(class = "brief-source", icon("info-circle"), " Redactados a partir del temario del folleto y de la bibliograf\u00eda del m\u00f3dulo.")))),
    fluidRow(column(6, pbox("Ficha del m\u00f3dulo", icon_name = "id-card", status = "dark",
        tags$table(class = "kv-table",
          tags$tr(tags$th("M\u00f3dulo"), tags$td(tags$code(c0$clave))), tags$tr(tags$th("Bloque"), tags$td(sem_label(c0$sem))),
          tags$tr(tags$th("Duraci\u00f3n"), tags$td(paste(c0$semanas, "semanas"))), tags$tr(tags$th("\u00c1rea"), tags$td(area_pill(c0$area))),
          tags$tr(tags$th("Requisito"), tags$td(c0$requisitos)),
          tags$tr(tags$th("Abre paso a"), tags$td(if (length(c0$opens)) lapply(c0$opens, course_chip) else "Es el m\u00f3dulo final de la carrera.")),
          tags$tr(tags$th("Fuente"), tags$td(c0$fuente))))),
      column(6, pbox("Temas de estudio", icon_name = "layer-group", status = "teal", sub = paste(length(units), "pesta\u00f1as"),
        tags$div(class = "chapter-grid", lapply(units, function(t) tags$a(href = "#", class = "go-link",
          onclick = sprintf("tecPill('pills_%s', '%s'); return false;", c0$id, t$uid),
          tags$div(class = paste("chapter-card", paste0("ch-kind-", t$kind)),
            tags$div(class = "ch-num", icon(UNIT_KINDS[[t$kind]]$icon), " ", t$tab), tags$div(class = "ch-title", t$short %||% t$title)))))))),
    visuals_ui(ov$visuals, paste0(c0$id, "_ov")),
    tags$div(class = "unit-visuals", tags$div(class = "diagram-card", tags$div(class = "dc-kicker", "Seriaci\u00f3n"),
      tags$h4(class = "dc-title", paste("De d\u00f3nde viene y a d\u00f3nde lleva", c0$clave)),
      tags$div(class = "dc-svg", HTML(seriation_svg(focus = c0$id, depth = 2))),
      tags$div(class = "dc-panel", tags$div(class = "dc-col", tags$div(class = "dc-h", "C\u00f3mo leer el mapa"),
        tags$ul(tags$li("Las columnas son los bloques de la carrera; el m\u00f3dulo actual est\u00e1 resaltado."), tags$li("Haz clic en un m\u00f3dulo para abrirlo.")))))))
}

module_biblio_ui <- function(c0) {
  refs <- unlist(c0$biblio)
  tags$div(class = "unit-pane",
    tags$div(class = "unit-head", tags$div(class = "uh-kicker", paste(c0$clave, "Bibliograf\u00eda", sep = " \u00b7 ")), tags$h2(class = "uh-title", paste("Bibliograf\u00eda de", c0$nombre)),
             tags$p(class = "uh-tag", "Libros y manuales de referencia, en estilo Harvard. Todas las fichas son de obras publicadas y verificables (editorial, a\u00f1o y, cuando se tiene, ISBN).")),
    pbox("Referencias del m\u00f3dulo", icon_name = "book", status = "primary", sub = length(refs),
      tags$ol(class = "bib-list", lapply(refs, function(r) tags$li(if (grepl("^Zubizarreta", r)) tags$span(class = "bib-key tesis", "tesis"), HTML(md_inline(r)))))),
    cite_box(refs, paste0("cite-bib-", c0$id)))
}
