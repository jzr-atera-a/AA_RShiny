# R/views_mphil.R - the page of each module of the MPhil.
#   mod_<id> (sidebar): hero, then horizontal tabs (tabset pills_<id>):
#     Overview | Topic 1 ... Topic n | Animated diagram | Concepts & formulas | Simulator | Self-assessment | Bibliography
# Pages are built the first time they are opened (lazy_tab) and cached.

SEM_CHARTS <- list()
trunc_words <- function(x, n) { w <- strsplit(as.character(x %||% ""), "\\s+")[[1]]; if (length(w) <= n) x else paste0(paste(w[1:n], collapse = " "), "\u2026") }
short_title <- function(x) { x <- sub(":.*$", "", as.character(x)); w <- strsplit(x, "\\s+")[[1]]; if (length(w) > 5) paste(paste(w[1:5], collapse = " "), "\u2026") else x }

module_tabs_ordered <- function(u) {
  if (is.null(u)) return(list())
  ord <- c(unit = 1, arq = 2, conceptos = 3, sim = 4, codelab = 5, autoeval = 6)
  k <- vapply(u$tabs, function(t) ord[[t$kind]] %||% 9, 0) * 1000 + vapply(u$tabs, function(t) as.numeric(t$n %||% 0), 0)
  u$tabs[order(k)]
}

template_note <- function(c0) if (isTRUE(c0$template)) tags$div(class = "template-note", icon("pen-nib"),
  tags$b(" Template module."), " The structure is final; its text will be replaced by the principles and theory of the module. ",
  "Use Tools \u203a Extract material to turn your folders into text, then the content is mapped to this module.")

module_page_ui <- function(c0) {
  u <- UNITS[[c0$id]]; tabs <- module_tabs_ordered(u)
  n_top <- sum(vapply(tabs, function(t) identical(t$kind, "unit"), TRUE))
  nsim <- length(unlist(lapply(Filter(function(t) identical(t$kind, "sim"), tabs), function(t) t$sims), recursive = FALSE))
  pills <- list(tabPanel(tagList(icon("compass"), "Overview"), value = paste0("pan_", c0$id), module_overview_ui(c0, u)))
  for (t in tabs) pills[[length(pills) + 1]] <- local({ tt <- t
    lab <- if (identical(tt$kind, "unit")) tagList(tags$span(class = "mt-n", sprintf("%02d", as.integer(tt$n))), tt$short %||% short_title(tt$title)) else unit_tab_label(tt)
    tabPanel(lab, value = tt$uid, if (tt$kind %in% LEARN_KINDS) learn_page_ui(c0, tt) else unit_page_ui(c0, tt)) })
  pills[[length(pills) + 1]] <- tabPanel(tagList(icon("book"), "Bibliography"), value = paste0("bib_", c0$id), module_biblio_ui(c0))
  tags$div(class = "pane course-pane",
    hero(kicker = paste(c0$clave, toupper(sem_label(c0$sem)), sep = " \u00b7 "), num = paste0("/ ", sprintf("%02d", c0$num)),
         title = c0$nombre, subtitle = c0$descripcion,
         badges = c(paste(n_top, "topics"), "Animated diagram", paste(nsim, "simulators"), "Self-assessment", paste(length(c0$biblio), "references"))),
    template_note(c0),
    tags$div(class = "mod-tabs", unique_tabset(do.call(tabsetPanel, c(list(id = paste0("pills_", c0$id), type = "tabs"), pills)))))
}

module_overview_ui <- function(c0, u) {
  ov <- u$overview %||% list(); units <- module_tabs_ordered(u)
  tagList(
    headline_view(list(headline = ov$headline)),
    fluidRow(
      column(7, pbox("What you will learn", icon_name = "compass", status = "primary",
        if (!is.null(ov$lead)) tags$div(class = "insight-box", tags$div(class = "ib-title", icon("lightbulb"), " The central idea"), tags$p(ov$lead)),
        lapply(unlist(ov$paras), function(p) tags$p(HTML(md_inline(p)))),
        if (length(ov$themes)) tagList(tags$div(class = "sh", "Themes"), tags$div(class = "ch-tags", lapply(unlist(ov$themes), function(x) tags$span(class = "topic-tag", x)))))),
      column(5, pbox("Learning outcomes", icon_name = "bullseye", status = "success", tags$ol(class = "take-list", lapply(unlist(ov$outcomes), tags$li))))),
    pbox("Study tabs", icon_name = "layer-group", status = "teal", sub = paste(length(units), "tabs"),
      tags$div(class = "chapter-grid", lapply(units, function(t) tags$a(href = "#", class = "go-link",
        onclick = sprintf("tecPill('pills_%s', '%s'); return false;", c0$id, t$uid),
        tags$div(class = paste("chapter-card", paste0("ch-kind-", t$kind)),
          tags$div(class = "ch-num", icon(UNIT_KINDS[[t$kind]]$icon), " ", t$tab), tags$div(class = "ch-title", t$short %||% t$title),
          if (!is.null(t$tagline)) tags$div(class = "ch-desc", t$tagline)))))),
    visuals_ui(ov$visuals, paste0(c0$id, "_ov")))
}

module_biblio_ui <- function(c0) {
  refs <- unlist(c0$biblio)
  tags$div(class = "unit-pane",
    tags$div(class = "unit-head", tags$div(class = "uh-kicker", paste(c0$clave, "Bibliography", sep = " \u00b7 ")), tags$h2(class = "uh-title", paste("Bibliography of", c0$nombre)),
             tags$p(class = "uh-tag", "Books of reference, in Harvard style: published works with publisher, year and ISBN.")),
    pbox("References", icon_name = "book", status = "primary", sub = length(refs), tags$ol(class = "bib-list", lapply(refs, function(r) tags$li(HTML(md_inline(r)))))),
    cite_box(refs, paste0("cite-bib-", c0$id)))
}

# ---- Source material: the text already extracted from each folder (data/sources/<module>/<sub>.json) ----------------
#   Own work is shown in full; course notes and papers as outline + first-page excerpt; books by structure only.
.src_cache <- new.env()
source_get <- function(key) {
  if (!is.null(.src_cache[[key]])) return(.src_cache[[key]])
  f <- file.path("data/sources", paste0(key, ".json")); if (!file.exists(f)) return(NULL)
  s <- tryCatch(jsonlite::read_json(f, simplifyVector = FALSE), error = function(e) NULL); assign(key, s, envir = .src_cache); s
}
src_fmt <- function(n) formatC(as.numeric(n), format = "d", big.mark = "\u2009")
source_panel_ui <- function(key) {
  s <- source_get(key); if (is.null(s) || !length(s$files)) return(NULL)
  fs <- s$files; chars <- sum(vapply(fs, function(f) as.numeric(f$chars %||% 0), 0))
  n_own <- sum(vapply(fs, function(f) isTRUE(f$own), TRUE)); n_full <- sum(vapply(fs, function(f) isTRUE(f$full), TRUE)); n_txt <- sum(vapply(fs, function(f) is.null(f$status), TRUE))
  st <- function(f) if (isTRUE(f$own)) "your work \u00b7 full text" else if (isTRUE(f$full)) "course material \u00b7 full text" else if (!is.null(f$status)) f$status else "outline + excerpt"
  # long folders (MATLAB code, figure files): documents first, the rest summarised as a list of names
  docs <- Filter(function(f) is.null(f$status), fs); rest <- Filter(function(f) !is.null(f$status), fs)
  doc_ui <- function(f) tags$details(class = "src-doc",
    tags$summary(icon(if (isTRUE(f$own)) "pen" else "file-alt"), " ", tags$b(f$name), if (dirname(f$path) != ".") tags$span(class = "src-dir", basename(dirname(f$path))),
                 tags$span(class = "src-meta", paste0(f$type, if (!is.null(f$n)) paste0(" \u00b7 ", f$n, " ", f$unit), " \u00b7 ", src_fmt(f$chars), " chars \u00b7 ", st(f)))),
    tags$div(class = "src-path", f$path),
    if (length(f$outline)) tags$div(class = "src-outline", tags$div(class = "src-h", "Outline (page / slide titles)"),
      tags$div(class = "ch-tags", lapply(head(unlist(f$outline), 60), function(x) tags$span(class = "topic-tag", substr(x, 1, 70))))),
    if (!is.null(f$text)) tags$pre(class = "src-text", f$text) else if (!is.null(f$excerpt)) tagList(tags$div(class = "src-h", "First-page text, as extracted"), tags$pre(class = "src-text src-ex", f$excerpt)))
  pbox("Source material from your folder", icon_name = "folder-open", status = "teal",
       sub = paste0(length(fs), " files \u00b7 ", src_fmt(chars), " chars extracted"),
    tags$p(class = "src-lead", "Everything below comes from the text you already extracted with Extract material. ",
           if (n_own) tags$b(paste0(n_own, " file(s) of your own work are shown in full. ")), if (n_full) tags$b(paste0(n_full, " file(s) of course material are shown in full. ")),
           "Third-party papers show their outline and first-page text; books show their structure only."),
    if (length(docs)) lapply(docs, doc_ui),
    if (length(rest)) tags$details(class = "src-doc src-rest", tags$summary(icon("list"), " ", tags$b(paste(length(rest), "other files")), tags$span(class = "src-meta", "code, figures, scans and formats without a text layer")),
      tags$table(class = "algo-table src-table", tags$thead(tags$tr(tags$th("File"), tags$th("Folder"), tags$th("Type"), tags$th("Status"))),
        tags$tbody(lapply(rest, function(f) tags$tr(tags$td(f$name), tags$td(dirname(f$path)), tags$td(f$type), tags$td(f$status %||% "")))))))
}
