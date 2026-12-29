# R/units.R - the study tabs of each course (data/units/<course id>.json).
#
#   overview : lead, paras[], outcomes[], themes[], headline[{value, label}], visuals[]   (Panorama pill)
#   tabs     : one pill each, ordered by kind then n:
#              intro, unit (Tema n), lab (Laboratorio), practice (Problemas), project (Proyecto), assessment, exam (Repaso)
#     id, kind, n, tab (label), title, short, tagline, topics[], headline[], lead, sections[{h, p[], bullets[]}],
#     concepts[{term, def}], formulas[{name, expr, note}], example{title, setup, steps[], result}, cases[{name, context, lesson}],
#     visuals[...] any diagram type (layers, chevrons, hub, grid, cycle, funnel, horizons, tree, matrix, flow, fishbone,
#                  timeline: all can be animated) or chart type (bar, grouped, donut, waterfall, diverging, gantt, milestones,
#                  range, line, cards, steps, versus, table), takeaways[], check[{q, a}]
# Pill ids: un_<course>_<tab id>.

UNIT_KINDS <- list(
  intro      = list(label = "Introducci\u00f3n",  icon = "door-open",        order = 1),
  unit       = list(label = "Tema",              icon = "layer-group",      order = 3),
  lab        = list(label = "Laboratorio",       icon = "flask",            order = 5),
  practice   = list(label = "Problemas",         icon = "pencil-ruler",     order = 6),
  project    = list(label = "Proyecto",          icon = "rocket",           order = 7),
  assessment = list(label = "Evaluaci\u00f3n",   icon = "clipboard-check",  order = 8),
  exam       = list(label = "Repaso",            icon = "graduation-cap",   order = 9),
  material   = list(label = "Tu material",       icon = "folder-open",      order = 10),
  arq        = list(label = "Diagrama animado",  icon = "project-diagram",  order = 2),
  conceptos  = list(label = "Conceptos y f\u00f3rmulas", icon = "square-root-alt", order = 2.5),
  sim        = list(label = "Simulador",         icon = "sliders-h",        order = 4),
  codelab    = list(label = "Laboratorio de c\u00f3digo", icon = "code",   order = 5.5),
  autoeval   = list(label = "Autoevaluaci\u00f3n", icon = "check-double",   order = 9.5))

load_units <- function(dir = "data/units") {
  out <- list()
  for (f in list.files(dir, pattern = "[.]json$", full.names = TRUE)) {
    u <- tryCatch(jsonlite::read_json(f, simplifyVector = FALSE), error = function(e) { app_log("ERROR", "Cannot read ", f, ": ", conditionMessage(e)); NULL })
    if (is.null(u)) next
    cid <- u$course %||% sub("[.]json$", "", basename(f))
    ord <- vapply(u$tabs, function(t) (UNIT_KINDS[[t$kind %||% "unit"]]$order %||% 5) * 1000 + as.numeric(t$n %||% 0), 0)
    u$tabs <- u$tabs[order(ord)]
    for (k in seq_along(u$tabs)) {
      t <- u$tabs[[k]]; t$kind <- t$kind %||% "unit"
      t$tab <- t$tab %||% if (t$kind == "unit") paste("Tema", t$n) else UNIT_KINDS[[t$kind]]$label
      t$uid <- paste0("un_", cid, "_", t$id)
      u$tabs[[k]] <- t
    }
    out[[cid]] <- u
  }
  out
}

unit_tab_label <- function(t) tagList(icon(UNIT_KINDS[[t$kind]]$icon %||% "layer-group"), t$tab)

visual_ui <- function(v, prefix, k) {
  if (v$type %in% MAT_TYPES) return(mat_visual_ui(v))
  if (v$type %in% DIAGRAM_TYPES) diagram_card(v, applied_label = v$applied_label %||% "Para qu\u00e9 sirve")
  else tags$div(class = "story-chart", if (!is.null(v$kicker)) tags$div(class = "dc-kicker", v$kicker), chart_box(prefix, k, v))
}

# visuals in order; consecutive plotly charts share a two-column grid, diagrams and tables run full width
visuals_ui <- function(vis, prefix) {
  if (!length(vis)) return(NULL)
  out <- list(); grid <- list()
  flush <- function() { if (length(grid)) out[[length(out) + 1]] <<- tags$div(class = "vis-grid", grid); grid <<- list() }
  for (k in seq_along(vis)) { v <- vis[[k]]; el <- visual_ui(v, prefix, k)
    if (v$type %in% PLOTLY_TYPES && !isTRUE(v$wide)) grid[[length(grid) + 1]] <- el else { flush(); out[[length(out) + 1]] <- el } }
  flush()
  tags$div(class = "unit-visuals", tags$div(class = "vis-head", icon("project-diagram"), " Diagramas y gr\u00e1ficas", tags$span(class = "vis-n", length(vis))), out)
}

unit_page_ui <- function(c0, t) {
  notes <- pbox("Notas de estudio", icon_name = "book-open", status = "primary", sub = t$tab,
    if (!is.null(t$lead)) tags$div(class = "insight-box", tags$div(class = "ib-title", icon("lightbulb"), " La idea central"), tags$p(HTML(md_inline(t$lead)))),
    lapply(seq_along(t$sections), function(k) { s <- t$sections[[k]]; tags$div(class = "note-sec",
      tags$div(class = "sh", tags$span(class = "sh-n", k), s$h), lapply(unlist(s$p), function(p) tags$p(HTML(md_inline(p)))),
      if (length(s$bullets)) tags$ul(class = "gold-list", lapply(unlist(s$bullets), function(b) tags$li(HTML(md_inline(b))))),
      if (!is.null(s$code)) tags$details(class = "code-wrap", open = NA, tags$summary(icon("code"), " ", s$code_title %||% "C\u00f3digo"), tags$pre(class = "code-block", s$code))) }))
  example <- if (!is.null(t$example)) pbox(paste("Ejemplo resuelto:", t$example$title), icon_name = "calculator", status = "warning",
    if (!is.null(t$example$setup)) tags$div(class = "ex-setup", tags$b("Planteamiento: "), HTML(md_inline(t$example$setup))),
    tags$ol(class = "ex-steps", lapply(unlist(t$example$steps), function(s) tags$li(HTML(md_inline(s))))),
    if (!is.null(t$example$result)) tags$div(class = "success-box", icon("check-circle"), " ", HTML(md_inline(t$example$result))))
  cases <- if (length(t$cases)) pbox("Aplicaciones", icon_name = "cogs", status = "teal", sub = length(t$cases),
    tags$div(class = "chapter-grid", lapply(seq_along(t$cases), function(k) { x <- t$cases[[k]]; tags$div(class = "chapter-card",
      tags$div(class = "ch-num", paste("Caso", k)), tags$div(class = "ch-title", x$name), if (!is.null(x$context)) tags$div(class = "ch-desc", x$context),
      if (!is.null(x$lesson)) tags$div(class = "ch-lesson", tags$b("Lecci\u00f3n: "), x$lesson)) })))
  side <- list(
    if (length(t$concepts)) pbox("Conceptos clave", icon_name = "key", status = "warning", sub = length(t$concepts),
      lapply(t$concepts, function(x) tags$div(class = "framework-card", tags$h5(x$term), tags$p(HTML(md_inline(x$def)))))),
    if (length(t$formulas)) pbox("F\u00f3rmulas y reglas", icon_name = "square-root-alt", status = "dark",
      lapply(t$formulas, function(x) tags$div(class = "formula", tags$div(class = "f-name", x$name), tags$div(class = "f-expr", x$expr),
                                              if (!is.null(x$note)) tags$div(class = "f-note", x$note)))),
    if (length(t$takeaways)) pbox("Para recordar", icon_name = "flag-checkered", status = "success", tags$ol(class = "take-list", lapply(unlist(t$takeaways), function(x) tags$li(HTML(md_inline(x)))))))
  tags$div(class = "unit-pane",
    tags$div(class = "unit-head", tags$div(class = "uh-kicker", paste(c0$clave, t$tab, sep = " \u00b7 ")), tags$h2(class = "uh-title", t$title),
             if (!is.null(t$tagline)) tags$p(class = "uh-tag", t$tagline),
             if (length(t$topics)) tags$div(class = "ch-tags", lapply(unlist(t$topics), function(x) tags$span(class = "topic-tag", x)))),
    headline_view(list(headline = t$headline)),
    fluidRow(column(8, notes, example, cases), column(4, side)),
    visuals_ui(t$visuals, paste0(c0$id, "_", t$id)),
    if (length(t$check)) pbox("Autoevaluaci\u00f3n", icon_name = "question-circle", status = "info", sub = paste(length(t$check), "preguntas"),
      lapply(t$check, function(q) tags$details(class = "check-q", tags$summary(HTML(md_inline(q$q))), tags$div(class = "check-a", HTML(md_inline(q$a)))))))
}

# **bold**, *italic* and `code` inside text
md_inline <- function(x) {
  x <- htmltools::htmlEscape(as.character(x %||% ""))
  x <- gsub("\\*\\*(.+?)\\*\\*", "<b>\\1</b>", x, perl = TRUE)
  x <- gsub("(?<![*\\w])\\*(?!\\s)(.+?)\\*(?!\\w)", "<i>\\1</i>", x, perl = TRUE)
  gsub("`(.+?)`", "<code>\\1</code>", x, perl = TRUE)
}

# server side: every plotly chart of every course (overview and tabs) and of the semester summaries
register_unit_charts <- function(output) {
  for (cid in names(UNITS)) {
    u <- UNITS[[cid]]
    sets <- c(list(list(prefix = paste0(cid, "_ov"), vis = u$overview$visuals)),
              lapply(u$tabs, function(t) list(prefix = paste0(cid, "_", t$id), vis = t$visuals)))
    for (s in sets) for (k in seq_along(s$vis)) local({
      ch <- s$vis[[k]]; id <- paste0("ich_", s$prefix, "_", k)
      if (ch$type %in% PLOTLY_TYPES) output[[id]] <- plotly::renderPlotly(build_chart(ch))
    })
  }
  for (pfx in names(SEM_CHARTS)) for (k in seq_along(SEM_CHARTS[[pfx]])) local({
    ch <- SEM_CHARTS[[pfx]][[k]]; id <- paste0("ich_", pfx, "_", k)
    if (ch$type %in% PLOTLY_TYPES) output[[id]] <- plotly::renderPlotly(build_chart(ch))
  })
}
