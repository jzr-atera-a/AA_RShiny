# Full text of each written work (data/fulltext/<work>.json, extracted from the submitted documents; no PDFs stored).
# Essays: headings, paragraphs, bullet lists, tables and references, with a contents list.
# Decks: one card per slide (title, text, tables).

load_fulltext <- function(dir = "data/fulltext") {
  out <- list()
  for (f in list.files(dir, pattern = "[.]json$", full.names = TRUE)) {
    d <- tryCatch(jsonlite::read_json(f, simplifyVector = FALSE), error = function(e) { app_log("ERROR", "Cannot read ", f, ": ", conditionMessage(e)); NULL })
    if (!is.null(d)) out[[d$work %||% sub("[.]json$", "", basename(f))]] <- d
  }
  out
}

ft_words <- function(d) {
  if (identical(d$kind, "deck")) return(sum(vapply(d$slides, function(s) length(strsplit(paste(unlist(s$lines), collapse = " "), "\\s+")[[1]]), 0)))
  sum(vapply(d$blocks, function(b) if (b$type %in% c("p", "li")) length(strsplit(b$text, "\\s+")[[1]]) else 0, 0))
}

ft_linkify <- function(x) {
  x <- htmltools::htmlEscape(x)
  gsub("(https?://[^ )<]+)", "<a href=\"\\1\" target=\"_blank\" rel=\"noopener\">\\1</a>", x)
}

ft_table <- function(rows) {
  rows <- lapply(rows, unlist)
  tags$div(class = "ft-table-wrap", tags$table(class = "algo-table ft-table",
    tags$thead(tags$tr(lapply(rows[[1]], tags$th))),
    tags$tbody(lapply(rows[-1], function(r) tags$tr(lapply(r, tags$td))))))
}

fulltext_essay_ui <- function(wid, d) {
  bl <- d$blocks; out <- list(); toc <- list(); k <- 0; i <- 1; refs <- list()
  while (i <= length(bl)) {
    b <- bl[[i]]
    if (b$type == "h") {
      k <- k + 1; aid <- paste0("ft_", wid, "_", k); lvl <- b$level %||% 1
      label <- trimws(paste(b$num %||% "", b$text))
      toc[[length(toc) + 1]] <- tags$a(class = paste0("ft-toc-l", lvl), href = paste0("#", aid),
                                       onclick = sprintf("document.getElementById('%s').scrollIntoView({behavior:'smooth'});return false;", aid), label)
      out[[length(out) + 1]] <- if (lvl == 1) tags$h3(class = "ft-h1", id = aid, if (nzchar(b$num %||% "")) tags$span(class = "ft-num", b$num), b$text)
                                else tags$h4(class = "ft-h2", id = aid, if (nzchar(b$num %||% "")) tags$span(class = "ft-num", b$num), b$text)
      i <- i + 1
    } else if (b$type == "li") {
      items <- list()
      while (i <= length(bl) && bl[[i]]$type == "li") { items[[length(items) + 1]] <- tags$li(HTML(ft_linkify(bl[[i]]$text))); i <- i + 1 }
      out[[length(out) + 1]] <- tags$ul(class = "gold-list ft-list", items)
    } else if (b$type == "ref") {
      while (i <= length(bl) && bl[[i]]$type == "ref") { refs[[length(refs) + 1]] <- tags$li(HTML(ft_linkify(bl[[i]]$text))); i <- i + 1 }
      out[[length(out) + 1]] <- tags$ol(class = "ft-refs", refs); refs <- list()
    } else if (b$type == "table") {
      out[[length(out) + 1]] <- ft_table(b$rows); i <- i + 1
    } else { out[[length(out) + 1]] <- tags$p(class = "ft-p", HTML(ft_linkify(b$text))); i <- i + 1 }
  }
  nw <- ft_words(d); nref <- sum(vapply(bl, function(b) b$type == "ref", TRUE)); ntab <- sum(vapply(bl, function(b) b$type == "table", TRUE))
  meta <- d$meta %||% list()
  tags$div(class = "pane ft-pane",
    tags$div(class = "kpi-row",
      stat_card(fmt_int(nw), "Words of body text"), stat_card(length(toc), "Sections and subsections"),
      stat_card(nref, "References cited"), stat_card(ntab, "Tables")),
    if (length(meta)) tags$div(class = "info-box-plain ft-meta", icon("file-alt"), " ",
      paste(vapply(names(meta), function(n) paste0(n, ": ", meta[[n]]), ""), collapse = "  \u00b7  ")),
    fluidRow(
      column(3, tags$div(class = "pbox st-dark ft-toc-box", tags$div(class = "pbox-head", icon("list"), tags$span("Contents")),
                         tags$div(class = "pbox-body ft-toc", if (length(toc)) toc else tags$p(class = "muted", "No headings in this document.")))),
      column(9, tags$div(class = "pbox st-primary", tags$div(class = "pbox-head", icon("book-reader"), tags$span("The full text as submitted"), tags$span(class = "pbox-sub", "extracted from the document")),
                         tags$div(class = "pbox-body ft-body", out)))))
}

fulltext_deck_ui <- function(wid, d) {
  sl <- d$slides; nw <- ft_words(d)
  tags$div(class = "pane ft-pane",
    tags$div(class = "kpi-row", stat_card(length(sl), "Slides"), stat_card(fmt_int(nw), "Words on the slides"),
             stat_card(sum(vapply(sl, function(s) length(s$tables), 0)), "Tables"),
             stat_card(sum(vapply(sl, function(s) length(s$lines) == 0 && !length(s$tables), TRUE)), "Picture-only slides")),
    tags$div(class = "tip-box", icon("info-circle"), " Every slide's text as presented. Slides that are mainly pictures or charts are redrawn in the Deck storyboard tab."),
    tags$div(class = "slide-grid", lapply(sl, function(s) {
      tags$div(class = "slide-card",
        tags$div(class = "slide-head", tags$span(class = "sl-num", s$n), tags$span(class = "slide-title", if (nzchar(s$title %||% "")) s$title else "(untitled slide)")),
        tags$div(class = "slide-body",
          if (length(s$lines)) tags$ul(class = "slide-lines", lapply(unlist(s$lines), function(x) tags$li(HTML(ft_linkify(x))))),
          lapply(s$tables, ft_table),
          if (!length(s$lines) && !length(s$tables)) tags$p(class = "muted", "Picture or chart only.")))
    })))
}

stat_card <- function(value, label) tags$div(class = "stat-card", tags$span(class = "kpi", value), tags$span(class = "kpi-label", label))

fulltext_ui <- function(wid) {
  d <- FULLTEXT[[wid]]
  if (is.null(d)) return(tags$p(class = "muted", "The full text of this work is not available."))
  if (identical(d$kind, "deck")) fulltext_deck_ui(wid, d) else fulltext_essay_ui(wid, d)
}
