# R/views.R - page builders: course pages and their horizontal tabs (units).
#   ov_<course>   Course & guidelines
#   w_<work>      one tab per written work, with Summary | Analysis | Insights | Slides pills (the Works app layout)
#   fw_<course>   Frameworks & diagrams
#   wk_<course>_<week>  weekly units (or one "Weekly units" placeholder tab until content arrives)

hero <- function(kicker, title, subtitle = NULL, colour = JBS$gold, badges = NULL, num = NULL) {
  tags$div(class = "chapter-hero", style = paste0("border-left-color:", colour),
    if (!is.null(num)) tags$div(class = "hero-chapter-num", style = paste0("color:", colour), num),
    tags$div(class = "hero-kicker", style = paste0("color:", colour), kicker),
    tags$h1(class = "hero-title", title),
    if (!is.null(subtitle)) tags$p(class = "hero-subtitle", subtitle),
    if (length(badges)) tags$div(class = "hero-badges", lapply(badges, function(b) tags$span(class = "hero-badge", b))))
}

# Panel with a gradient header (reference style). status: primary, info, warning, success, danger, teal, dark
pbox <- function(title, ..., icon_name = NULL, status = "primary", sub = NULL, cls = "")
  tags$div(class = paste("pbox", paste0("st-", status), cls),
    tags$div(class = "pbox-head", if (!is.null(icon_name)) icon(icon_name), tags$span(title), if (!is.null(sub)) tags$span(class = "pbox-sub", sub)),
    tags$div(class = "pbox-body", ...))
jbs_box <- function(title, ..., icon_name = NULL, width = 12, cls = "", status = "primary")
  column(width, pbox(title, ..., icon_name = icon_name, status = status, cls = cls))

go_link <- function(target, ...) tags$a(href = "#", class = "go-link",
  onclick = sprintf("Shiny.setInputValue('nav_go', '%s', {priority: 'event'}); return false;", target), ...)

# ---- course page ---------------------------------------------------------------------------------------------
# Lazy tabs: a tab's content is built the first time it is opened (hidden outputs are not rendered by Shiny),
# and the built tags are cached for every later session. Keeps the first page small and fast.
.lazy_env <- new.env(parent = emptyenv())
lazy_tab <- function(id, fn) {
  assign(id, list(fn = fn, ui = NULL), envir = .lazy_env)
  uiOutput(paste0("lz_", id), container = function(...) tags$div(class = "lazy-tab", ..., tags$div(class = "lazy-wait", icon("spinner", class = "fa-spin"), " Loading\u2026")))
}
lazy_build <- function(id) {
  e <- get(id, envir = .lazy_env)
  if (is.null(e$ui)) { e$ui <- e$fn(); assign(id, e, envir = .lazy_env) }
  e$ui
}
register_lazy_tabs <- function(output) for (id in ls(.lazy_env)) local({
  i <- id; output[[paste0("lz_", i)]] <- renderUI(lazy_build(i))
})

course_page_ui <- function(cid, g) {
  c0 <- LAYOUT$courses[[cid]]; col <- TERM_COL[[c0$term]] %||% JBS$gold
  n_w <- length(c0$works); n_d <- length(c0$diagrams); u <- UNITS[[cid]]; n_u <- sum(vapply(u$tabs, function(t) t$kind == "unit", TRUE))
  n_wk <- length(c0$weeks)
  panels <- list(tabPanel(title = tagList(icon("clipboard-list"), "Course & guidelines"), value = paste0("ov_", cid), course_overview_ui(c0)))
  add <- function(p) panels[[length(panels) + 1]] <<- p
  if (!is.null(u)) for (t in unit_tabs_before_works(u)) add(tabPanel(title = unit_tab_label(t), value = t$uid, local({ tt <- t; lazy_tab(tt$uid, function() if (tt$kind %in% LEARN_KINDS) learn_page_ui(c0, tt) else unit_page_ui(c0, tt)) })))
  for (wid in c0$works) add(tabPanel(title = tagList(icon(work_icon(WORKS[[wid]])), WORKS[[wid]]$short), value = paste0("w_", wid), local({ w0 <- wid; lazy_tab(paste0("w_", w0), function() work_unit_ui(w0)) })))
  if (!is.null(u)) for (t in unit_tabs_after_works(u)) add(tabPanel(title = unit_tab_label(t), value = t$uid, local({ tt <- t; lazy_tab(tt$uid, function() if (tt$kind %in% LEARN_KINDS) learn_page_ui(c0, tt) else unit_page_ui(c0, tt)) })))
  if (n_d) add(tabPanel(title = tagList(icon("project-diagram"), "Frameworks"), value = paste0("fw_", cid), lazy_tab(paste0("fw_", cid), function() frameworks_ui(c0))))
  if (n_wk) for (wk in c0$weeks) add(tabPanel(title = tagList(icon("calendar-week"), wk$tab %||% wk$title %||% wk$id), value = paste0("wk_", cid, "_", wk$id), week_ui(c0, wk)))
  if (is.null(u) && !n_wk) add(tabPanel(title = tagList(icon("calendar-week"), "Units"), value = paste0("wk_", cid), weeks_placeholder_ui(c0)))
  tagList(
    section_blurb(g$label, c0$code, c0$summary %||% ""),
    hero(kicker = toupper(paste(c0$term_label, c0$type, if (!is.null(c0$credits)) paste(c0$credits, "credits"), sep = " \u00b7 ")),
         title = paste(c0$code, c0$title), subtitle = c0$lecturers, colour = col,
         badges = c(if (n_u) paste(n_u, if (n_u == 1) "unit" else "units") else if (is.null(u)) "units to come",
                    if (!is.null(u) && length(u$tabs) > n_u) paste(length(u$tabs) - n_u, if (n_u) "assessment, exam and other tabs" else "project and assessment tabs"),
                    if (n_w) paste(n_w, if (n_w == 1) "written work" else "written works"),
                    if (n_d) paste(n_d, if (n_d == 1) "framework diagram" else "framework diagrams"))),
    tags$div(class = "section-tabs", unique_tabset(do.call(tabsetPanel, c(list(id = paste0("tabs_c_", cid), type = "tabs"), panels)))))
}

work_icon <- function(w) {
  k <- tolower(w$kind %||% "")
  if (grepl("presentation", k)) "desktop" else if (grepl("letter|op-ed", k)) "envelope-open-text"
  else if (grepl("report", k)) "file-contract" else if (grepl("diary|reflect", k)) "book-open" else "file-alt"
}

course_overview_ui <- function(c0) {
  rows <- lapply(c0$assessment, function(r) tags$tr(tags$th(r[[1]]), tags$td(r[[2]])))
  wk_cards <- lapply(c0$works, function(wid) {
    w <- WORKS[[wid]]; ins <- INS[[wid]]
    go_link(paste0("w_", wid), tags$div(class = "work-card",
      tags$div(class = "wc-kind", w$kind, " \u00b7 ", w$hand_in),
      tags$div(class = "wc-title", w$title),
      if (!is.null(ins$headline)) tags$div(class = "wc-kpis", lapply(ins$headline[seq_len(min(2, length(ins$headline)))],
        function(h) tags$span(tags$b(h$value), " ", h$label))),
      tags$div(class = "wc-open", "Open ", icon("arrow-right"))))
  })
  tagList(
    fluidRow(
      jbs_box("Course facts", icon_name = "id-card", width = 5, status = "dark",
        tags$table(class = "kv-table",
          tags$tr(tags$th("Code"), tags$td(c0$code)), tags$tr(tags$th("Term"), tags$td(c0$term_label)),
          tags$tr(tags$th("Type"), tags$td(tags$span(class = paste0("type-pill type-", slug(c0$type)), c0$type))),
          tags$tr(tags$th("Credits"), tags$td(c0$credits %||% "Part of MBA36 (6 credits)")),
          tags$tr(tags$th("Lecturers"), tags$td(c0$lecturers %||% "")),
          rows)),
      jbs_box(if (length(c0$brief)) "Assignment brief and guidelines" else "Assessment", icon_name = "tasks", width = 7, status = "warning",
        tags$ul(class = "brief-list", lapply(unlist(c0$brief), tags$li)),
        if (!length(c0$brief)) local({                     # no written brief: point to the course's assessment / exam tabs
          at <- Filter(function(t) t$kind %in% c("assessment", "exam", "project"), UNITS[[c0$id]]$tabs %||% list())
          lapply(at, function(t) tags$div(class = "assess-pointer", tags$p(t$lead %||% t$tagline %||% ""),
                                          go_link(t$uid, tags$span(class = "btn btn-gold btn-sm", icon(UNIT_KINDS[[t$kind]]$icon), " Open ", t$tab)))) }),
        tags$div(class = "brief-source", icon("info-circle"), " ", c0$brief_source %||% ""),
        if (length(c0$documents)) tags$div(class = "brief-docs", lapply(c0$documents, function(d)
          if (file.exists(file.path("www", "pdf", d$pdf))) tags$a(class = "btn btn-gold btn-sm", href = file.path("pdf", d$pdf), target = "_blank", icon("file-pdf"), " ", d$label)
          else tags$span(class = "muted", icon("file-pdf"), " ", d$label, " (add ", tags$code(d$pdf), " to www/pdf to link it)"))))),
    units_overview_ui(c0, UNITS[[c0$id]]),
    if (length(wk_cards)) fluidRow(jbs_box("Your written work for this course", icon_name = "pen-nib", width = 12, status = "danger",
                     tags$div(class = "work-cards", wk_cards))),
    fluidRow(
      jbs_box("Programme rules that apply", icon_name = "balance-scale", width = 7, status = "teal",
        tags$ul(class = "rules-list", lapply(REG$programme$rules, tags$li)),
        tags$p(class = "muted", tags$b("Pass: "), REG$programme$pass_mark, ". ", tags$b("Attendance: "), REG$programme$attendance, ".")),
      jbs_box("Units", icon_name = "layer-group", width = 5, status = "info",
        if (!is.null(UNITS[[c0$id]])) tags$ul(lapply(UNITS[[c0$id]]$tabs, function(t) tags$li(go_link(t$uid, paste0(t$tab, ": ", t$short %||% t$title)))))
        else tags$p("The unit content for this course will be added as horizontal tabs when its material is extracted."))))
}

# ---- a written work: Summary | Analysis | Insights | Slides ---------------------------------------------------
work_unit_ui <- function(wid) {
  w <- WORKS[[wid]]; c0 <- LAYOUT$courses[[w$course]]; ins <- INS[[wid]]; col <- TERM_COL[[c0$term]]
  pills <- list(
    tabPanel(tagList(icon("align-left"), "Summary"), value = "summary", work_summary_ui(w, ins, col)),
    tabPanel(tagList(icon("search"), "Analysis"), value = "analysis", analysis_view(wid, ins)),
    tabPanel(tagList(icon("chart-bar"), "Insights"), value = "insights", tags$div(class = "pane", charts_view(wid, ins))))
  if (!is.null(FULLTEXT[[wid]])) pills <- append(pills, list(tabPanel(tagList(icon(if (identical(FULLTEXT[[wid]]$kind, "deck")) "images" else "book-reader"),
                                                                if (identical(FULLTEXT[[wid]]$kind, "deck")) "Slide by slide" else "Full text"), value = "fulltext", fulltext_ui(wid))), after = 1)
  if (!is.null(STORY[[wid]])) pills[[length(pills) + 1]] <- tabPanel(tagList(icon("project-diagram"), "Deck storyboard"), value = "storyboard", storyboard_view(wid))
  tagList(
    hero(kicker = toupper(paste(w$kind, w$hand_in, sep = " \u00b7 ")), title = w$title,
         subtitle = paste0(c0$code, " ", c0$title, if (!is.null(w$team)) paste0("  |  ", w$team) else ""), colour = col,
         badges = c(if (!is.null(w$words)) paste0(fmt_int(w$words), " words", if (!is.null(w$word_limit)) paste0(" (limit ", fmt_int(w$word_limit), ")")),
                    if (!is.null(w$bound)) paste0("Compendium pp. ", w$bound),
                    if (!is.null(ins)) paste(length(ins$charts), "visuals"), if (!is.null(STORY[[wid]])) paste(length(STORY[[wid]]$frames), "storyboard frames"))),
    if (!is.null(w$prize)) tags$div(class = "prize-box", tags$span(class = "prize-badge", icon("trophy"), " ", w$prize),
      tags$p(style = "margin:8px 0 0", "Written as an op-ed for a general business readership, the prize recognises it as the best essay in the subject (compendium, page 163).")),
    tags$div(class = "work-pills", unique_tabset(do.call(tabsetPanel, c(list(id = paste0("pills_", wid), type = "pills"), pills)))))
}

work_summary_ui <- function(w, ins, col) {
  a <- ANA[[w$id]]
  tags$div(class = "pane",
    headline_view(ins, col),
    fluidRow(
      column(8, tags$div(class = "summary-text", tags$h3(class = "sec-h", "What the work argues"), lapply(a$overview, tags$p)),
             tags$h3(class = "sec-h", "Who, what, when, where, why and how"), profile_view(ins)),
      column(4,
        tags$div(class = "side-card", tags$div(class = "side-h", icon("layer-group"), " Frameworks used"),
                 tags$div(class = "chips", lapply(w$frameworks, function(f) tags$span(class = "chip", f)))),
        tags$div(class = "side-card", tags$div(class = "side-h", icon("users"), " Audience and themes"),
                 tags$p(tags$b(ins$audience %||% "")), tags$div(class = "chips", lapply(unlist(ins$themes), function(t) tags$span(class = "chip chip-theme", t)))),
        tags$div(class = "side-card", tags$div(class = "side-h", icon("file-pdf"), " Original"),
                 if (!is.null(w$pdf) && file.exists(file.path("www", "pdf", w$pdf)))
                   tags$a(class = "btn btn-gold", href = file.path("pdf", w$pdf), target = "_blank", icon("download"), " Open the submitted PDF")
                 else tags$p(class = "muted", "Not bundled, to keep the app light. To link your copy, put ", tags$code(w$pdf %||% ""), " in www/pdf."),
                 if (!is.null(w$link)) tags$p(tags$a(href = w$link, target = "_blank", icon("external-link-alt"), " Companion dashboard"))))))
}

analysis_view <- function(wid, ins) {
  a <- ANA[[wid]]
  if (is.null(a)) return(tags$p("No analysis yet."))
  tags$div(class = "pane",
    tags$div(class = "analysis-overview", tags$div(class = "ao-label", "Overview"), lapply(a$overview, tags$p)),
    tags$div(class = "analysis-grid", lapply(seq_along(a$blocks), function(i) {
      b <- a$blocks[[i]]
      tags$div(class = "analysis-block", tags$div(class = "ab-num", sprintf("%02d", i)),
        tags$div(class = "ab-label", b$label), tags$h4(class = "ab-title", b$title), lapply(b$paras, tags$p))
    })),
    tags$h3(class = "sec-h", "Quantified facts stated in the text"), facts_view(ins),
    tags$div(class = "critique-box", tags$div(class = "cb-h", icon("balance-scale"), " Critical assessment"), lapply(a$critique, tags$p)),
    tags$div(class = "links-box", tags$div(class = "lb-h", icon("link"), " Links to the course and beyond"), lapply(a$links, tags$p)))
}

# A presentation redrawn frame by frame: diagrams (SVG) and charts generated from data/storyboards.yml.
DIAGRAM_TYPES <- c("layers", "chevrons", "hub", "grid", "cycle", "funnel", "horizons", "tree", "matrix", "flow", "fishbone", "timeline")
storyboard_view <- function(wid) {
  sb <- STORY[[wid]]; w <- WORKS[[wid]]
  tags$div(class = "pane",
    tags$div(class = "analysis-overview", tags$div(class = "ao-label", "Deck storyboard"),
             tags$p(sb$intro %||% ""), tags$p(class = "muted", length(sb$frames), " frames, each drawn by the app from the deck's content. Slide numbers refer to the original deck.")),
    tags$div(class = "story-list", lapply(seq_along(sb$frames), function(k) {
      fr <- sb$frames[[k]]; kicker <- paste0("Frame ", k, " \u00b7 Slide", if (grepl("[-,]", fr$slides %||% "")) "s" else "", " ", fr$slides %||% "")
      if (fr$type %in% DIAGRAM_TYPES) { d <- fr; d$subtitle <- kicker; diagram_card(d, applied_label = "What the slides argue") }
      else tags$div(class = "story-chart", tags$div(class = "dc-kicker", kicker), chart_box(paste0("sb_", wid), k, fr))
    })))
}
register_story_charts <- function(output, wid) {
  for (k in seq_along(STORY[[wid]]$frames)) local({
    kk <- k; ch <- STORY[[wid]]$frames[[kk]]
    if (ch$type %in% PLOTLY_TYPES) output[[paste0("ich_sb_", wid, "_", kk)]] <- plotly::renderPlotly(build_chart(ch))
  })
}

# ---- frameworks ------------------------------------------------------------------------------------------------
frameworks_ui <- function(c0) {
  tags$div(class = "pane", lapply(c0$diagrams, function(id) {
    d <- DIAGRAMS[[id]]; if (is.null(d)) return(tags$p("Missing diagram: ", id)); diagram_card(d)
  }))
}

# ---- weekly units ----------------------------------------------------------------------------------------------
week_ui <- function(c0, wk) {
  r <- read_week(c0$id, wk); col <- TERM_COL[[c0$term]]
  meta <- modifyList(wk, r$meta %||% list())
  body <- if (is.null(r)) tags$p(class = "muted", "File not found: data/weeks/", c0$id, "/", wk$file %||% paste0(wk$id, ".md"))
          else HTML(commonmark::markdown_html(r$md, extensions = TRUE))
  tags$div(class = "pane",
    hero(kicker = toupper(paste(c0$code, meta$date %||% "", sep = " \u00b7 ")), title = meta$title %||% wk$id,
         subtitle = meta$lecturer %||% NULL, colour = col, badges = unlist(meta$topics)),
    fluidRow(
      column(8, tags$div(class = "week-body", body)),
      column(4,
        if (length(meta$key_ideas)) tags$div(class = "side-card", tags$div(class = "side-h", icon("lightbulb"), " Key ideas"), tags$ul(lapply(unlist(meta$key_ideas), tags$li))),
        if (length(meta$readings)) tags$div(class = "side-card", tags$div(class = "side-h", icon("book"), " Readings"), tags$ul(lapply(unlist(meta$readings), tags$li))),
        if (length(meta$links_to_work)) tags$div(class = "side-card", tags$div(class = "side-h", icon("link"), " Used in"),
          tags$ul(lapply(unlist(meta$links_to_work), function(w) tags$li(go_link(paste0("w_", w), WORKS[[w]]$short %||% w))))))),
    if (length(meta$diagrams)) lapply(unlist(meta$diagrams), function(id) if (!is.null(DIAGRAMS[[id]])) diagram_card(DIAGRAMS[[id]])))
}

weeks_placeholder_ui <- function(c0) {
  tags$div(class = "pane",
    tags$div(class = "placeholder-card",
      tags$div(class = "ph-icon", icon("calendar-plus")),
      tags$h3("Weekly units for ", c0$code, " will appear here"),
      tags$p("Each week or unit of the course becomes its own horizontal tab, next to the written work. ",
             "Add an entry under this course's ", tags$code("weeks:"), " key in ", tags$code("data/courses.yml"),
             " and a Markdown file in ", tags$code(paste0("data/weeks/", c0$id, "/")), ". No code changes are needed."),
      tags$pre(class = "code-sample", paste0(
        "# data/courses.yml (under course ", c0$id, ")\n",
        "weeks:\n",
        "  - id: w1\n",
        "    tab: \"Week 1\"\n",
        "    title: \"Week 1: <session title>\"\n",
        "    file: w1.md\n\n",
        "# data/weeks/", c0$id, "/w1.md\n",
        "---\n",
        "date: \"<date>\"\n",
        "topics: [<topic>, <topic>]\n",
        "key_ideas: [<idea>, <idea>]\n",
        "readings: [<reading>]\n",
        "links_to_work: [", c0$works[1] %||% "", "]\n",
        "diagrams: []\n",
        "---\n",
        "Session notes in Markdown..."))))
}
