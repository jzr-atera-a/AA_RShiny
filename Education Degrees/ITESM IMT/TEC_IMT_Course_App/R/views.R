# R/views.R - page builders.
#   sem_<sem id>        sidebar page of a semester: horizontal tabs = Resumen + one tab per course (c_<id>)
#   c_<id>              a course tab: description box on top, fact sheet, official syllabus, then the course pills
#                       (Panorama | Tema 1..n | Laboratorio / Proyecto | Material del curso)
# Course tabs are built the first time they are opened (lazy_tab) and cached for later visits.

hero <- function(kicker, title, subtitle = NULL, badges = NULL, num = NULL, cls = "") {
  tags$div(class = paste("chapter-hero", cls),
    tags$div(class = "hero-kicker", if (!is.null(num)) tags$span(class = "hero-num", num), kicker),
    tags$h1(class = "hero-title", title),
    if (!is.null(subtitle) && nzchar(subtitle)) tags$p(class = "hero-subtitle", subtitle),
    if (length(badges)) tags$div(class = "hero-badges", lapply(badges, function(b) tags$span(class = "hero-badge", b))))
}

# Panel with a header band. status: primary, info, warning, success, danger, teal, dark
pbox <- function(title, ..., icon_name = NULL, status = "primary", sub = NULL, cls = "")
  tags$div(class = paste("pbox", paste0("st-", status), cls),
    tags$div(class = "pbox-head", if (!is.null(icon_name)) icon(icon_name), tags$span(title), if (!is.null(sub)) tags$span(class = "pbox-sub", sub)),
    tags$div(class = "pbox-body", ...))

go_link <- function(target, ..., cls = "go-link") tags$a(href = "#", class = cls,
  onclick = sprintf("Shiny.setInputValue('nav_go', '%s', {priority: 'event'}); return false;", target), ...)

section_blurb <- function(group, label, blurb)
  tags$div(class = "section-blurb", tags$span(class = "section-blurb-path", paste0(group, " \u203a ", label)), " ", blurb)

stat_tile <- function(value, label, sub = NULL) tags$div(class = "stat-card", tags$div(class = "kpi", value), tags$div(class = "kpi-label", label),
                                                        if (!is.null(sub)) tags$div(class = "kpi-sub", sub))

# ---- lazy tabs ---------------------------------------------------------------------------------------------
.lazy_env <- new.env(parent = emptyenv())
lazy_tab <- function(id, fn) {
  assign(id, list(fn = fn, ui = NULL), envir = .lazy_env)
  uiOutput(paste0("lz_", id), container = function(...) tags$div(class = "lazy-tab", ...,
    tags$div(class = "lazy-wait", icon("spinner", class = "fa-spin"), " Cargando\u2026")))
}
lazy_build <- function(id) {
  e <- get(id, envir = .lazy_env)
  if (is.null(e$ui)) { e$ui <- e$fn(); assign(id, e, envir = .lazy_env) }
  e$ui
}
register_lazy_tabs <- function(output) for (id in ls(.lazy_env)) local({
  i <- id; output[[paste0("lz_", i)]] <- renderUI(lazy_build(i))
})

# ---- chips ---------------------------------------------------------------------------------------------------
course_chip <- function(id, cls = "") {
  c0 <- course(id); if (is.null(c0)) return(NULL)
  go_link(id, cls = paste("c-chip", cls), style = paste0("border-left-color:", area_col(c0$area)),
          tags$span(class = "c-chip-code", c0$clave), tags$span(class = "c-chip-name", c0$nombre))
}
area_pill <- function(a) tags$span(class = "area-pill", style = paste0("background:", area_col(a)), area_lab(a))

# ---- semester page -------------------------------------------------------------------------------------------
semester_page_ui <- function(s) {
  cs <- sem_courses(s$id); n <- s$n
  tot <- function(f) sum(vapply(cs, function(x) as.numeric(x[[f]]), 0))
  panels <- list(tabPanel(title = tagList(icon("th-large"), "Resumen"), value = paste0("res_", s$id), semester_summary_ui(s, cs)))
  for (c0 in cs) panels[[length(panels) + 1]] <- local({ cc <- c0
    tabPanel(title = tags$span(class = "ctab", tags$span(class = "ctab-code", cc$clave), cc$nombre), value = paste0("c_", cc$id),
             lazy_tab(paste0("c_", cc$id), function() course_page_ui(cc))) })
  tagList(
    hero(kicker = if (n == 0) "Nivelaci\u00f3n \u00b7 antes del primer semestre" else paste0("Semestre ", n, " de 9"),
         num = if (n == 0) "/ R" else sprintf("/ %02d", n), title = s$label,
         subtitle = sem_blurb(n),
         badges = c(paste(length(cs), "materias"), paste(fmt_ca(tot("ca")), "cr\u00e9ditos acad\u00e9micos"),
                    paste(tot("cl"), "h de clase"), paste(tot("l"), "h de laboratorio"), paste(tot("u"), "unidades"))),
    tags$div(class = "section-tabs", unique_tabset(do.call(tabsetPanel, c(list(id = paste0("tabs_", s$id), type = "tabs"), panels)))))
}

sem_blurb <- function(n) c(
  "Cursos de nivelaci\u00f3n en matem\u00e1ticas, f\u00edsica, computaci\u00f3n, ingl\u00e9s y redacci\u00f3n. Se cursan seg\u00fan los ex\u00e1menes de ubicaci\u00f3n.",
  "Las bases: c\u00e1lculo diferencial, mec\u00e1nica, qu\u00edmica, econom\u00eda, lectura cr\u00edtica, lengua extranjera y la presentaci\u00f3n de la carrera.",
  "Integral y series, ondas y calor, est\u00e1tica, dibujo por computadora y programaci\u00f3n orientada a objetos.",
  "C\u00e1lculo de varias variables, electromagnetismo, din\u00e1mica, primeros circuitos el\u00e9ctricos y programaci\u00f3n avanzada.",
  "El n\u00facleo de ingenier\u00eda: ecuaciones diferenciales, probabilidad, corriente alterna, electr\u00f3nica, resistencia de materiales e instrumentaci\u00f3n.",
  "Actuadores, electr\u00f3nica aplicada, energ\u00eda, materiales, mecanismos y sistemas l\u00f3gicos con su laboratorio.",
  "Control, microcontroladores, electr\u00f3nica de potencia, manufactura y dise\u00f1o de elementos de m\u00e1quinas.",
  "Control digital, redes, automatizaci\u00f3n de la manufactura, metodolog\u00eda de dise\u00f1o mecatr\u00f3nico y dise\u00f1o del trabajo.",
  "Laboratorios de control y redes industriales, calidad, evaluaci\u00f3n de proyectos, emprendimiento y el primer proyecto integrador.",
  "El proyecto final, tres optativas profesionales y la \u00e9tica del ejercicio profesional.")[n + 1]

semester_summary_ui <- function(s, cs) {
  pfx <- paste0("sem_", s$id)
  hrs <- list(type = "grouped", horizontal = TRUE, title = "Horas semanales por materia", labels = lapply(cs, function(x) x$nombre),
              series = list(list(name = "Clase (CL)", values = lapply(cs, function(x) x$cl), color = "#2563EB"),
                            list(name = "Laboratorio (L)", values = lapply(cs, function(x) x$l), color = "#111827"),
                            list(name = "Unidades (U)", values = lapply(cs, function(x) x$u), color = "#A9B4C4")),
              takeaway = "Las unidades (U) miden la carga total de trabajo semanal, dentro y fuera del aula.")
  ar <- table(vapply(cs, function(x) x$area, "")); arc <- tapply(vapply(cs, function(x) as.numeric(x$ca), 0), vapply(cs, function(x) x$area, ""), sum)
  don <- list(type = "donut", title = "Cr\u00e9ditos por \u00e1rea", labels = lapply(names(arc), area_lab), values = as.list(as.numeric(arc)),
              colors = lapply(names(arc), area_col), suffix = " CA")
  SEM_CHARTS[[pfx]] <<- list(hrs, don)
  L <- LEARN_SEM[[as.character(s$n)]]
  intro <- if (!is.null(L)) tags$div(class = "sem-intro",
    tags$div(class = "outcome-grid", lapply(L$outcomes, function(o) tags$div(class = "outcome", tags$b(o$t), tags$span(o$b)))),
    aflow_ui(L$flow, paste0("flow-sem-", s$id)), cite_box(L$refs, paste0("cite-sem-", s$id)))
  tagList(
    intro,
    pbox("Materias del semestre", icon_name = "layer-group", status = "primary", sub = paste(length(cs), "materias"),
      tags$div(class = "course-grid", lapply(cs, function(c0) go_link(c0$id, cls = "course-card",
        tags$div(class = "cc-top", style = paste0("background:", area_col(c0$area)), tags$span(class = "cc-code", c0$clave), tags$span(class = "cc-ca", paste(fmt_ca(c0$ca), "CA"))),
        tags$div(class = "cc-body", tags$div(class = "cc-name", c0$nombre), tags$div(class = "cc-meta", area_lab(c0$area), " \u00b7 ", c0$cl, "-", c0$l, "-", c0$u),
                 tags$div(class = "cc-desc", trunc_words(c0$descripcion, 26)),
                 if (!is.null(UNITS[[c0$id]])) tags$div(class = "cc-units", icon("book-open"), " ", length(UNITS[[c0$id]]$tabs), " temas de estudio")))))),
    tags$div(class = "vis-grid", chart_box(pfx, 1, hrs), chart_box(pfx, 2, don)),
    if (s$n > 0) tags$div(class = "unit-visuals", tags$div(class = "diagram-card", tags$div(class = "dc-kicker", "Seriaci\u00f3n"),
      tags$h4(class = "dc-title", "De d\u00f3nde vienen y a d\u00f3nde llevan las materias de este semestre"),
      tags$div(class = "dc-svg", HTML(seriation_svg(focus = vapply(cs, function(x) x$id, ""), depth = 1))),
      tags$div(class = "dc-panel", tags$div(class = "dc-col", tags$div(class = "dc-h", "C\u00f3mo leer el mapa"),
        tags$ul(tags$li("Las materias de este semestre aparecen resaltadas; a la izquierda sus requisitos y a la derecha las materias que abren."),
                tags$li("Haz clic en cualquier materia para abrir su pesta\u00f1a."))))))
  )
}
SEM_CHARTS <- list()

trunc_words <- function(x, n) { w <- strsplit(as.character(x %||% ""), "\\s+")[[1]]; if (length(w) <= n) x else paste0(paste(w[1:n], collapse = " "), "\u2026") }

# ---- course page ---------------------------------------------------------------------------------------------
course_page_ui <- function(c0) {
  u <- UNITS[[c0$id]]
  desc <- pbox("Descripci\u00f3n del curso", icon_name = "align-left", status = "primary", sub = c0$clave, cls = "desc-box",
    tags$p(class = "desc-lead", c0$descripcion),
    if (!is.null(c0$nota)) tags$div(class = "tip-box", icon("info-circle"), " ", c0$nota),
    tags$div(class = "desc-links",
      tags$a(class = "btn-link-tec", href = c0$url, target = "_blank", rel = "noopener", icon("external-link-alt"), " Ficha oficial en SAMP"),
      if (!is.null(c0$sintetico)) tags$a(class = "btn-link-tec ghost", href = c0$sintetico, target = "_blank", rel = "noopener", icon("file-alt"), " Programa sint\u00e9tico del departamento"),
      tags$span(class = "desc-src", icon("book"), " Fuente: ", c0$fuente)))
  hours <- tags$div(class = "hours-bars", lapply(list(c("CL", "Clase", c0$cl, 6), c("L", "Laboratorio", c0$l, 6), c("U", "Unidades", c0$u, 16), c("CA", "Cr\u00e9ditos", c0$ca, 6)), function(h)
    tags$div(class = "hb-row", tags$span(class = "hb-k", h[1]), tags$div(class = "hb-track", tags$div(class = "hb-fill", style = sprintf("width:%.0f%%", 100 * min(1, as.numeric(h[3]) / as.numeric(h[4]))))),
             tags$span(class = "hb-v", fmt_ca(h[3])), tags$span(class = "hb-l", h[2]))))
  ficha <- pbox("Ficha de la materia", icon_name = "id-card", status = "dark",
    tags$table(class = "kv-table",
      tags$tr(tags$th("Clave"), tags$td(tags$code(c0$clave))), tags$tr(tags$th("Semestre"), tags$td(sem_label(c0$sem))),
      tags$tr(tags$th("\u00c1rea"), tags$td(area_pill(c0$area))), tags$tr(tags$th("Tipo"), tags$td(c0$tipo)),
      if (!is.null(c0$en)) tags$tr(tags$th("En ingl\u00e9s"), tags$td(tags$i(c0$en)))),
    hours,
    tags$div(class = "sh", "Requisitos"), tags$p(class = "small-p", c0$requisitos),
    if (length(c0$req_ids)) tags$div(class = "chip-col", lapply(c0$req_ids, course_chip)),
    tags$div(class = "sh", "Abre paso a"),
    if (length(c0$opens)) tags$div(class = "chip-col", lapply(c0$opens, course_chip)) else tags$p(class = "small-p muted", "No es requisito directo de otra materia del plan."))
  temario <- pbox("Temario oficial", icon_name = "list-ol", status = "info", sub = paste(length(c0$temario), "temas"),
    tags$ol(class = "temario-list", lapply(c0$temario, tags$li)))
  biblio <- pbox("Bibliograf\u00eda", icon_name = "book", status = "teal", sub = if (length(c0$biblio)) length(c0$biblio),
    if (length(c0$biblio)) tags$ul(class = "biblio-list", lapply(c0$biblio, tags$li)) else tags$p(class = "muted", "La ficha no publica bibliograf\u00eda."))
  pills <- list(tabPanel(tagList(icon("compass"), "Panorama"), value = paste0("pan_", c0$id), course_overview_ui(c0, u)))
  if (!is.null(u)) for (t in u$tabs) pills[[length(pills) + 1]] <- local({ tt <- t; tabPanel(unit_tab_label(tt), value = tt$uid, if (tt$kind %in% LEARN_KINDS) learn_page_ui(c0, tt) else unit_page_ui(c0, tt)) })
  tags$div(class = "pane course-pane",
    hero(kicker = paste(c0$clave, toupper(sem_label(c0$sem)), toupper(area_lab(c0$area)), sep = " \u00b7 "), num = "/",
         title = c0$nombre, subtitle = c0$en, badges = c(paste("CL-L-U", paste(c0$cl, c0$l, c0$u, sep = "-")), paste(fmt_ca(c0$ca), "cr\u00e9ditos"), c0$tipo,
                                                          if (!is.null(u)) paste(length(u$tabs), "temas de estudio"))),
    desc,
    fluidRow(column(4, ficha), column(4, temario), column(4, biblio)),
    tags$div(class = "work-pills", unique_tabset(do.call(tabsetPanel, c(list(id = paste0("pills_", c0$id), type = "pills"), pills)))))
}

# Panorama: the course at a glance. Built from the units file when there is one, and from the plan always.
course_overview_ui <- function(c0, u) {
  ov <- u$overview %||% list()
  tmap <- list(type = if (length(c0$temario) <= 6) "chevrons" else "grid", cols = 4, title = "El temario de un vistazo", subtitle = paste(c0$clave, "\u00b7 temario oficial"),
               items = lapply(seq_along(c0$temario), function(k) list(label = paste0(k, ". ", c0$temario[k]), text = topic_hint(c0, k))),
               reading = list("Cada bloque es un tema de la ficha oficial, en el orden en que se estudia."))
  units <- if (!is.null(u)) u$tabs else list()
  tagList(
    headline_view(list(headline = ov$headline)),
    fluidRow(
      column(7, pbox("Lo que aprender\u00e1s", icon_name = "compass", status = "primary",
        if (!is.null(ov$lead)) tags$div(class = "insight-box", tags$div(class = "ib-title", icon("lightbulb"), " La idea central"), tags$p(ov$lead)),
        lapply(unlist(ov$paras), tags$p),
        if (!length(ov$paras) && is.null(ov$lead)) tags$p(c0$descripcion),
        if (length(ov$themes)) tagList(tags$div(class = "sh", "Ejes del curso"), tags$div(class = "ch-tags", lapply(unlist(ov$themes), function(x) tags$span(class = "topic-tag", x)))))),
      column(5, pbox("Resultados de aprendizaje", icon_name = "bullseye", status = "success",
        if (length(ov$outcomes)) tags$ol(class = "take-list", lapply(unlist(ov$outcomes), tags$li))
        else tags$ol(class = "take-list", lapply(head(c0$temario, 5), function(x) tags$li(paste("Dominar:", x)))),
        tags$div(class = "brief-source", icon("info-circle"), " Basado en la ficha oficial y el temario de la materia.")))),
    if (length(units)) pbox("Temas de estudio", icon_name = "layer-group", status = "teal", sub = paste(length(units), "pesta\u00f1as"),
      tags$div(class = "chapter-grid", lapply(units, function(t) tags$a(href = "#", class = "go-link",
        onclick = sprintf("tecPill('pills_%s', '%s'); return false;", c0$id, t$uid),
        tags$div(class = paste("chapter-card", paste0("ch-kind-", t$kind)),
          tags$div(class = "ch-num", icon(UNIT_KINDS[[t$kind]]$icon), " ", t$tab), tags$div(class = "ch-title", t$short %||% t$title),
          if (!is.null(t$tagline)) tags$div(class = "ch-desc", t$tagline),
          if (length(t$topics)) tags$div(class = "ch-tags", lapply(head(unlist(t$topics), 4), function(x) tags$span(class = "topic-tag", x)))))))),
    tags$div(class = "unit-visuals", diagram_card(tmap, applied_label = "C\u00f3mo usarlo")),
    if (length(c0$req_ids) || length(c0$opens)) tags$div(class = "unit-visuals", tags$div(class = "diagram-card", tags$div(class = "dc-kicker", "Seriaci\u00f3n"),
      tags$h4(class = "dc-title", paste("La ruta hacia", c0$nombre, "y lo que abre")),
      tags$div(class = "dc-svg", HTML(seriation_svg(focus = c0$id, depth = 3))),
      tags$div(class = "dc-panel", tags$div(class = "dc-col", tags$div(class = "dc-h", "C\u00f3mo leer el mapa"),
        tags$ul(tags$li("La materia actual est\u00e1 resaltada. A la izquierda, la cadena de requisitos; a la derecha, las materias que dependen de ella."),
                tags$li("Haz clic en una materia para ir a su pesta\u00f1a.")))))),
    visuals_ui(ov$visuals, paste0(c0$id, "_ov")))
}

topic_hint <- function(c0, k) {
  u <- UNITS[[c0$id]]; if (is.null(u)) return("")
  t <- c0$temario[k]; key <- tolower(strsplit(t, "[ ,:;()]+")[[1]]); key <- key[nchar(key) > 4]
  for (tb in u$tabs) { txt <- tolower(paste(tb$title, paste(unlist(tb$topics), collapse = " ")))
    if (length(key) && any(vapply(key, function(k2) grepl(k2, txt, fixed = TRUE), TRUE))) return(paste("Se estudia en:", tb$tab)) }
  ""
}

# ---- seriation map (SVG): columns = semesters, nodes = courses, curves = prerequisites ----------------------------
seriation_svg <- function(focus = NULL, depth = 99, all = FALSE, W = 1120) {
  ids <- if (all) names(PLAN$courses) else {
    s <- focus; for (f in focus) { s <- c(s, head(req_chain(f), 200), head(open_chain(f), 200)) }
    unique(s) }
  if (!all && depth < 99) {               # keep only the chain within `depth` steps of the focus
    keep <- focus; frontier <- focus
    for (k in seq_len(depth)) { nxt <- unique(unlist(lapply(frontier, function(f) c(course(f)$req_ids, course(f)$opens)))); nxt <- setdiff(nxt, keep); keep <- c(keep, nxt); frontier <- nxt }
    ids <- intersect(ids, keep)
  }
  cs <- PLAN$courses[ids]; sems <- sort(unique(vapply(cs, function(x) as.integer(x$sem), 0L)))
  colw <- W / length(sems); nw <- min(150, colw - 18); nh <- 44; gap <- 12
  bycol <- split(ids, factor(vapply(cs, function(x) as.integer(x$sem), 0L), levels = sems))
  H <- 40 + max(lengths(bycol)) * (nh + gap) + 10
  pos <- list()
  for (k in seq_along(sems)) { col <- bycol[[k]]; x <- (k - 1) * colw + (colw - nw) / 2
    for (j in seq_along(col)) pos[[col[j]]] <- c(x, 40 + (j - 1) * (nh + gap)) }
  out <- character(0)
  for (k in seq_along(sems)) out <- c(out, sprintf('<text x="%.1f" y="18" text-anchor="middle" font-size="11" font-weight="700" fill="#64748B" font-family="JetBrains Mono, monospace" letter-spacing="1">%s</text>',
                                                    (k - 0.5) * colw, dg_esc(toupper(if (sems[k] == 0) "Remedial" else paste0("Sem ", sems[k])))))
  hot <- if (is.null(focus)) character(0) else focus
  for (id in ids) for (r in course(id)$req_ids) if (!is.null(pos[[r]])) {
    a <- pos[[r]] + c(nw, nh / 2); z <- pos[[id]] + c(0, nh / 2); mx <- (a[1] + z[1]) / 2
    on <- id %in% hot || r %in% hot
    out <- c(out, sprintf('<path d="M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="none" stroke="%s" stroke-width="%s" opacity="%s" marker-end="url(#srA)"/>',
                          a[1], a[2], mx, a[2], mx, z[2], z[1] - 3, z[2], if (on) "#2563EB" else "#A9B4C4", if (on) 2.4 else 1.4, if (on) 1 else .75))
  }
  for (id in ids) { c0 <- course(id); p <- pos[[id]]; on <- id %in% hot; col <- area_col(c0$area)
    nm <- dg_wrap(c0$nombre, floor(nw / 6.3)); nm <- nm[seq_len(min(2, length(nm)))]
    out <- c(out, sprintf('<g class="sr-node" style="cursor:pointer" onclick="Shiny.setInputValue(\'nav_go\',\'%s\',{priority:\'event\'})"><title>%s</title>', id, dg_esc(paste(c0$clave, c0$nombre))),
      sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%d" rx="7" fill="%s" stroke="%s" stroke-width="%s"/>', p[1], p[2], nw, nh, if (on) "#111827" else "#fff", if (on) "#2563EB" else "#D5DBE3", if (on) 2.5 else 1.2),
      sprintf('<rect x="%.1f" y="%.1f" width="5" height="%d" rx="2" fill="%s"/>', p[1], p[2], nh, col),
      sprintf('<text x="%.1f" y="%.1f" font-size="9.5" font-weight="700" fill="%s" font-family="JetBrains Mono, monospace">%s</text>', p[1] + 11, p[2] + 13, if (on) "#93B4F8" else "#64748B", dg_esc(c0$clave)),
      vapply(seq_along(nm), function(i) sprintf('<text x="%.1f" y="%.1f" font-size="10.5" font-weight="700" fill="%s" font-family="Inter, Arial, sans-serif">%s</text>', p[1] + 11, p[2] + 26 + (i - 1) * 12, if (on) "#fff" else "#1E293B", dg_esc(nm[i])), ""),
      '</g>') }
  paste0('<svg viewBox="0 0 ', W, ' ', H, '" width="100%" xmlns="http://www.w3.org/2000/svg" class="seriation" role="img" aria-label="Mapa de seriaci\u00f3n">',
         '<defs><marker id="srA" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="#64748B"/></marker></defs>',
         paste(out, collapse = ""), '</svg>')
}
