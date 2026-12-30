# R/views.R - constructores de páginas (app CPM_TAI).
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

# (las p\u00e1ginas de m\u00f3dulo est\u00e1n en R/views_cpm.R)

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
                                                    (k - 0.5) * colw, dg_esc(toupper(PLAN$semesters[[sems[k] + 1]]$short))))
  hot <- if (is.null(focus)) character(0) else focus
  for (id in ids) for (r in course(id)$req_ids) if (!is.null(pos[[r]])) {
    a <- pos[[r]] + c(nw, nh / 2); z <- pos[[id]] + c(0, nh / 2); mx <- (a[1] + z[1]) / 2
    on <- id %in% hot || r %in% hot
    out <- c(out, sprintf('<path d="M%.1f,%.1f C%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="none" stroke="%s" stroke-width="%s" opacity="%s" marker-end="url(#srA)"/>',
                          a[1], a[2], mx, a[2], mx, z[2], z[1] - 3, z[2], if (on) "#3E93EF" else "#A9B4C4", if (on) 2.4 else 1.4, if (on) 1 else .75))
  }
  for (id in ids) { c0 <- course(id); p <- pos[[id]]; on <- id %in% hot; col <- area_col(c0$area)
    nm <- dg_wrap(c0$nombre, floor(nw / 6.3)); nm <- nm[seq_len(min(2, length(nm)))]
    out <- c(out, sprintf('<g class="sr-node" style="cursor:pointer" onclick="Shiny.setInputValue(\'nav_go\',\'%s\',{priority:\'event\'})"><title>%s</title>', id, dg_esc(paste(c0$clave, c0$nombre))),
      sprintf('<rect x="%.1f" y="%.1f" width="%.1f" height="%d" rx="7" fill="%s" stroke="%s" stroke-width="%s"/>', p[1], p[2], nw, nh, if (on) "#0F4C81" else "#fff", if (on) "#3E93EF" else "#D5DBE3", if (on) 2.5 else 1.2),
      sprintf('<rect x="%.1f" y="%.1f" width="5" height="%d" rx="2" fill="%s"/>', p[1], p[2], nh, col),
      sprintf('<text x="%.1f" y="%.1f" font-size="9.5" font-weight="700" fill="%s" font-family="JetBrains Mono, monospace">%s</text>', p[1] + 11, p[2] + 13, if (on) "#A9CDF7" else "#64748B", dg_esc(c0$clave)),
      vapply(seq_along(nm), function(i) sprintf('<text x="%.1f" y="%.1f" font-size="10.5" font-weight="700" fill="%s" font-family="Inter, Arial, sans-serif">%s</text>', p[1] + 11, p[2] + 26 + (i - 1) * 12, if (on) "#fff" else "#155A96", dg_esc(nm[i])), ""),
      '</g>') }
  paste0('<svg viewBox="0 0 ', W, ' ', H, '" width="100%" xmlns="http://www.w3.org/2000/svg" class="seriation" role="img" aria-label="Mapa de seriaci\u00f3n">',
         '<defs><marker id="srA" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="#64748B"/></marker></defs>',
         paste(out, collapse = ""), '</svg>')
}
