# R/search.R - search across courses, syllabi, study tabs and concepts (Ctrl+K or the lens).

search_norm <- function(x) ext_norm(x)

search_index <- function() {
  rows <- list(); add <- function(kind, target, title, text) rows[[length(rows) + 1]] <<- list(kind = kind, target = target, title = title, text = text)
  for (c0 in PLAN$courses) {
    add("Module", c0$id, paste(c0$clave, c0$nombre), paste(c0$descripcion, c0$en %||% "", paste(c0$temario, collapse = " ")))
    for (t in c0$temario) add("Syllabus", c0$id, paste0(c0$clave, ": ", t), c0$nombre)
  }
  for (cid in names(UNITS)) { c0 <- course(cid); if (is.null(c0)) next
    for (t in UNITS[[cid]]$tabs) {
      add("Topic", t$uid, paste0(c0$clave, " ", t$tab, ": ", t$title), paste(t$tagline, t$lead, paste(unlist(t$topics), collapse = " "),
          paste(unlist(lapply(t$sections, function(s) c(s$h, unlist(s$p), unlist(s$bullets)))), collapse = " ")))
      for (x in t$concepts) add("Concept", t$uid, paste0(c0$clave, ": ", x$term), x$def)
      for (x in t$formulas) add("Formula", t$uid, paste0(c0$clave, ": ", x$name), paste(x$expr, x$note %||% ""))
    } }
  for (r in paper_text_index()) add(r$kind, r$target, r$title, r$text)
  if (dir.exists(MAT_DIR_DATA)) for (f in list.files(MAT_DIR_DATA, pattern = "^[A-Z].*[.]json$")) { cid <- sub("[.]json$", "", f); c0 <- course(cid); m <- mat_get(cid); if (is.null(c0) || is.null(m)) next
    for (d in m$docs) add("Documento", paste0("un_", cid, "_material"), paste0(c0$clave, " \u00b7 ", d$cat, ": ", d$title),
                          paste(d$summary %||% "", substr(d$text %||% "", 1, 4000)))
    for (q in head(m$questions, 60)) add("Pregunta", paste0("un_", cid, "_material"), paste0(c0$clave, ": ", substr(q$q, 1, 140)), q$doc %||% "") }
  data.frame(kind = vapply(rows, `[[`, "", "kind"), target = vapply(rows, `[[`, "", "target"), title = vapply(rows, `[[`, "", "title"),
             text = vapply(rows, function(r) as.character(r$text %||% ""), ""), stringsAsFactors = FALSE)
}

search_overlay <- function() {
  tags$div(id = "tec-search", class = "search-overlay",
    tags$div(class = "search-panel",
      tags$div(class = "search-top", icon("search"), textInput("search_q", NULL, placeholder = "Search modules, topics, concepts, formulas, the thesis and the papers\u2026", width = "100%"),
               tags$a(href = "#", class = "search-close", onclick = "tecSearchClose(); return false;", icon("times"))),
      uiOutput("search_hits")))
}

search_server <- function(input, output, session) {
  idx <- reactive(search_index())
  output$search_hits <- renderUI({
    q <- trimws(input$search_q %||% ""); if (nchar(q) < 2) return(tags$p(class = "muted search-help", "Type at least two letters. Examples: Gaussian process, information gain, SVM, mRMR, LQR, blimp."))
    d <- idx(); terms <- strsplit(search_norm(q), " ")[[1]]; terms <- terms[nzchar(terms)]
    hay <- search_norm(paste(d$title, d$text)); hit <- Reduce(`&`, lapply(terms, function(t) grepl(t, hay, fixed = TRUE)))
    d <- d[hit, , drop = FALSE]
    if (!nrow(d)) return(tags$p(class = "muted search-help", "No results."))
    ord <- order(match(d$kind, c("Module", "Topic", "Concept", "Formula", "Syllabus", "Thesis", "Paper", "Document", "Question")), -grepl(terms[1], search_norm(d$title), fixed = TRUE))
    d <- head(d[ord, , drop = FALSE], 40)
    tags$div(class = "search-results", tags$div(class = "search-count", nrow(d), if (nrow(d) == 40) "+ results" else " results"),
      lapply(seq_len(nrow(d)), function(i) { tx <- d$text[i]; pos <- regexpr(terms[1], search_norm(tx), fixed = TRUE)
        snip <- if (pos > 0) substr(tx, max(1, pos - 60), pos + 110) else substr(tx, 1, 150)
        tags$a(href = "#", class = "search-hit", onclick = sprintf("Shiny.setInputValue('nav_go', '%s', {priority: 'event'}); tecSearchClose(); return false;", d$target[i]),
               tags$span(class = "sh-kind", d$kind[i]), tags$b(d$title[i]), tags$div(class = "sh-snip", paste0(if (pos > 60) "\u2026", snip, "\u2026"))) }))
  })
  outputOptions(output, "search_hits", suspendWhenHidden = FALSE)   # the overlay is hidden until opened
}
