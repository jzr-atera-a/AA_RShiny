# R/units.R - the unit tabs of each course, written from the extracted course material.
#
# One file per course: data/units/<course id>.json
#   overview : lead, paras, outcomes, themes, headline, visuals   (shown on the "Course & guidelines" tab)
#   tabs     : one horizontal tab each, in this order of kind:
#              intro, preread, unit (Unit 1..n), masterclass, practice, readings, project, assessment, exam
#     id, kind, n, title, tagline, topics, headline, lead, sections[{h, p[], bullets[]}], concepts[{term, def}],
#     formulas[{name, expr, note}], example{title, setup, steps[], result}, cases[{name, context, lesson}],
#     visuals[...]  any diagram type (layers, chevrons, hub, grid, cycle, funnel, horizons, tree, matrix, flow,
#                   fishbone, timeline: animated) or chart type (bar, grouped, donut, waterfall, diverging, gantt,
#                   milestones, range, line, cards, steps, versus, table),
#     takeaways[], check[{q, a}], works[] (written works this tab links to), sources[{file, kind}] (from the extract)
# Tab ids in the app: un_<course>_<tab id>. Nothing else needs changing to add or edit a course.

UNIT_KINDS <- list(
  intro       = list(label = "Introduction",     icon = "door-open",          order = 1),
  preread     = list(label = "Pre-reading",      icon = "book-open",          order = 2),
  unit        = list(label = "Unit",             icon = "layer-group",        order = 3),
  masterclass = list(label = "Master class",     icon = "chalkboard-teacher", order = 4),
  practice    = list(label = "Practice & cases", icon = "dumbbell",           order = 5),
  readings    = list(label = "Readings",         icon = "book",               order = 6),
  project     = list(label = "Project",          icon = "rocket",             order = 7),
  assessment  = list(label = "Assessment",       icon = "clipboard-check",    order = 8),
  exam        = list(label = "Exam preparation", icon = "graduation-cap",     order = 9),
  conceptos   = list(label = "Concepts & formulas", icon = "square-root-alt",  order = 3.5),
  sim         = list(label = "Simulator",        icon = "sliders-h",          order = 5.1),
  codelab     = list(label = "Code lab",         icon = "code",               order = 5.2),
  quiz        = list(label = "Self-check",       icon = "question-circle",    order = 8.5))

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
      t$tab <- t$tab %||% if (t$kind == "unit") paste("Unit", t$n) else UNIT_KINDS[[t$kind]]$label
      t$uid <- paste0("un_", cid, "_", t$id)
      u$tabs[[k]] <- t
    }
    out[[cid]] <- u
  }
  out
}

unit_tab_label <- function(t) tagList(icon(UNIT_KINDS[[t$kind]]$icon %||% "layer-group"), t$tab)

# assessment-type tabs come after the units; the written works sit right after the Assessment tab
unit_tabs_before_works <- function(u) Filter(function(t) (UNIT_KINDS[[t$kind]]$order %||% 5) <= 8, u$tabs)
unit_tabs_after_works  <- function(u) Filter(function(t) (UNIT_KINDS[[t$kind]]$order %||% 5) > 8, u$tabs)

visual_ui <- function(v, prefix, k) {
  if (v$type %in% DIAGRAM_TYPES) diagram_card(v, applied_label = v$applied_label %||% "Why it matters")
  else tags$div(class = "story-chart", if (!is.null(v$kicker)) tags$div(class = "dc-kicker", v$kicker), chart_box(prefix, k, v))
}

# visuals in order; consecutive plotly charts and card blocks share a two-column grid, diagrams and tables run full width
visuals_ui <- function(vis, prefix) {
  if (!length(vis)) return(NULL)
  out <- list(); grid <- list()
  flush <- function() { if (length(grid)) out[[length(out) + 1]] <<- tags$div(class = "vis-grid", grid); grid <<- list() }
  for (k in seq_along(vis)) { v <- vis[[k]]; el <- vis_wrap(v, visual_ui(v, prefix, k))
    if (v$type %in% PLOTLY_TYPES) grid[[length(grid) + 1]] <- el else { flush(); out[[length(out) + 1]] <- el } }
  flush()
  tags$div(class = "unit-visuals", tags$div(class = "vis-head", icon("project-diagram"), " Diagrams and charts", tags$span(class = "vis-n", length(vis))), out)
}

unit_page_ui <- function(c0, t) {
  col <- TERM_COL[[c0$term]] %||% JBS$gold
  notes <- pbox("Study notes", icon_name = "book-open", status = "primary", sub = t$tab,
    if (!is.null(t$lead)) tags$div(class = "insight-box", tags$div(class = "ib-title", icon("lightbulb"), " The big idea"), tags$p(t$lead)),
    lapply(seq_along(t$sections), function(k) { s <- t$sections[[k]]; tags$div(class = "note-sec",
      tags$div(class = "sh", tags$span(class = "sh-n", k), s$h), lapply(unlist(s$p), tags$p),
      if (length(s$bullets)) tags$ul(class = "gold-list", lapply(unlist(s$bullets), function(b) tags$li(HTML(md_inline(b)))))) }))
  example <- if (!is.null(t$example)) pbox(paste("Worked example:", t$example$title), icon_name = "calculator", status = "warning",
    if (!is.null(t$example$setup)) tags$div(class = "ex-setup", tags$b("Set-up: "), t$example$setup),
    tags$ol(class = "ex-steps", lapply(unlist(t$example$steps), function(s) tags$li(HTML(md_inline(s))))),
    if (!is.null(t$example$result)) tags$div(class = "success-box", icon("check-circle"), " ", HTML(md_inline(t$example$result))))
  cases <- if (length(t$cases)) pbox("Cases", icon_name = "briefcase", status = "teal", sub = paste(length(t$cases), if (length(t$cases) == 1) "case" else "cases"),
    tags$div(class = "chapter-grid", lapply(seq_along(t$cases), function(k) { x <- t$cases[[k]]; tags$div(class = "chapter-card",
      tags$div(class = "ch-num", paste("Case", k)), tags$div(class = "ch-title", x$name), if (!is.null(x$context)) tags$div(class = "ch-desc", x$context),
      if (!is.null(x$lesson)) tags$div(class = "ch-lesson", tags$b("Lesson: "), x$lesson)) })))
  side <- list(
    if (length(t$concepts)) pbox("Key concepts", icon_name = "key", status = "warning", sub = length(t$concepts),
      lapply(t$concepts, function(x) tags$div(class = "framework-card", tags$h5(x$term), tags$p(x$def),
        if (!is.null(x$exp)) tags$p(class = "fc-exp tex", HTML(md_inline(x$exp))), ctx_quote(x$ctx)))),
    if (length(t$formulas)) pbox("Formulas and rules", icon_name = "square-root-alt", status = "dark",
      lapply(t$formulas, function(x) tags$div(class = "formula", tags$div(class = "f-name", x$name),
        if (!is.null(x$tex)) tags$div(class = "tex tex-d f-tex", paste0("$$", x$tex, "$$")) else tags$div(class = "f-expr", x$expr),
        if (!is.null(x$desc)) tags$div(class = "f-desc tex", HTML(md_inline(x$desc))),
        if (!is.null(x$note)) tags$div(class = "f-note", x$note),
        if (!is.null(x$tex)) tags$details(class = "f-plain", tags$summary("Written as text"), tags$code(x$expr)),
        ctx_quote(x$ctx)))),
    if (length(t$takeaways)) pbox("Takeaways", icon_name = "flag-checkered", status = "success", tags$ol(class = "take-list", lapply(unlist(t$takeaways), tags$li))),
    if (length(t$works)) pbox("Your work for this", icon_name = "pen-nib", status = "danger",
      lapply(unlist(t$works), function(w) go_link(paste0("w_", w), tags$div(class = "framework-card", tags$h5(WORKS[[w]]$title %||% w),
                                                   tags$p(paste(WORKS[[w]]$kind %||% "", "\u00b7", WORKS[[w]]$hand_in %||% ""), " ", icon("arrow-right")))))),
    if (length(t$sources)) pbox("Source files", icon_name = "folder-open", status = "info", sub = length(t$sources),
      tags$details(tags$summary("Show the files this tab is based on"),
        tags$div(class = "source-list", lapply(t$sources, function(s) tags$div(class = "src-row", tags$span(class = "src-kind", s$kind %||% ""), tags$span(s$file)))))))
  tags$div(class = "pane unit-pane",
    hero(kicker = toupper(paste(c0$code, t$tab, sep = " \u00b7 ")), title = t$title, subtitle = t$tagline, colour = col, badges = unlist(t$topics)),
    headline_view(list(headline = t$headline), col),
    fluidRow(column(8, notes, mine_box(t$mine), example, cases), column(4, side)),
    visuals_ui(t$visuals, paste0(c0$id, "_", t$id)),
    if (length(t$check)) pbox("Check yourself", icon_name = "question-circle", status = "info", sub = paste(length(t$check), "questions"),
      lapply(t$check, function(q) tags$details(class = "check-q", tags$summary(q$q), tags$div(class = "check-a", HTML(md_inline(q$a)))))))
}

# **bold**, *italic* and `code` inside bullets and answers
md_inline <- function(x) {
  x <- htmltools::htmlEscape(as.character(x %||% ""))
  x <- gsub("\\*\\*(.+?)\\*\\*", "<b>\\1</b>", x, perl = TRUE)
  x <- gsub("(?<![*\\w])\\*(?!\\s)(.+?)\\*(?!\\w)", "<i>\\1</i>", x, perl = TRUE)
  gsub("`(.+?)`", "<code>\\1</code>", x, perl = TRUE)
}

# Course & guidelines: what the course covers, and a map of its tabs
units_overview_ui <- function(c0, u) {
  if (is.null(u)) return(NULL)
  ov <- u$overview %||% list(); col <- TERM_COL[[c0$term]] %||% JBS$gold
  units <- Filter(function(t) t$kind == "unit", u$tabs)
  map <- if (length(units)) list(type = if (length(units) <= 6) "chevrons" else "grid", cols = 4,
    title = paste("Course map:", length(units), "units"), subtitle = paste(c0$code, "\u00b7 the arc of the course"),
    items = lapply(units, function(t) list(label = paste0(t$tab, ": ", t$short %||% t$title), text = t$tagline %||% "")),
    reading = ov$map_reading)
  tagList(
    headline_view(list(headline = ov$headline), col),
    fluidRow(
      column(7, pbox("What the course covers", icon_name = "compass", status = "primary",
        if (!is.null(ov$lead)) tags$div(class = "insight-box", tags$div(class = "ib-title", icon("compass"), " In one paragraph"), tags$p(ov$lead)),
        lapply(unlist(ov$paras), tags$p),
        if (length(ov$themes)) tagList(tags$div(class = "sh", "Themes"), tags$div(class = "ch-tags", lapply(unlist(ov$themes), function(x) tags$span(class = "topic-tag", x)))))),
      column(5, pbox("Learning outcomes", icon_name = "bullseye", status = "success",
        tags$ol(class = "take-list", lapply(unlist(ov$outcomes), tags$li)),
        if (!is.null(ov$source)) tags$div(class = "brief-source", icon("info-circle"), " ", ov$source)))),
    pbox("Tabs in this course", icon_name = "layer-group", status = "teal", sub = paste(length(u$tabs), "tabs"),
      tags$div(class = "chapter-grid", lapply(u$tabs, function(t) go_link(t$uid, tags$div(class = paste("chapter-card", paste0("ch-kind-", t$kind)),
        tags$div(class = "ch-num", icon(UNIT_KINDS[[t$kind]]$icon), " ", t$tab), tags$div(class = "ch-title", t$short %||% t$title),
        if (!is.null(t$tagline)) tags$div(class = "ch-desc", t$tagline),
        if (length(t$topics)) tags$div(class = "ch-tags", lapply(head(unlist(t$topics), 4), function(x) tags$span(class = "topic-tag", x)))))))),
    if (!is.null(map)) tags$div(class = "unit-visuals", diagram_card(map, applied_label = "How to use it")),
    visuals_ui(ov$visuals, paste0(c0$id, "_ov")))
}

# server side: every plotly chart in every unit tab (and course overview)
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
}
