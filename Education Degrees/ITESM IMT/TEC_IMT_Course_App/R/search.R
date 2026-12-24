# R/search.R - search across courses, syllabi, study tabs, concepts and imported material (Ctrl+K or the lens).

search_index <- function() {
  rows <- list(); add <- function(kind, target, title, text) rows[[length(rows) + 1]] <<- list(kind = kind, target = target, title = title, text = text)
  for (c0 in PLAN$courses) {
    add("Materia", c0$id, paste(c0$clave, c0$nombre), paste(c0$descripcion, c0$en %||% "", paste(c0$temario, collapse = " ")))
    for (t in c0$temario) add("Temario", c0$id, paste0(c0$clave, ": ", t), c0$nombre)
  }
  for (cid in names(UNITS)) { c0 <- course(cid); if (is.null(c0)) next
    for (t in UNITS[[cid]]$tabs) {
      add("Tema", t$uid, paste0(c0$clave, " ", t$tab, ": ", t$title), paste(t$tagline, t$lead, paste(unlist(t$topics), collapse = " "),
          paste(unlist(lapply(t$sections, function(s) c(s$h, unlist(s$p), unlist(s$bullets)))), collapse = " ")))
      for (x in t$concepts) add("Concepto", t$uid, paste0(c0$clave, ": ", x$term), x$def)
      for (x in t$formulas) add("F\u00f3rmula", t$uid, paste0(c0$clave, ": ", x$name), paste(x$expr, x$note %||% ""))
    } }
  for (cid in names(MATERIAL)) { c0 <- course(cid); if (is.null(c0)) next
    for (f in MATERIAL[[cid]]$files) add("Material", paste0("mat_", cid), paste0(c0$clave, ": ", f$name), paste(paste(unlist(f$headings), collapse = " "), f$excerpt)) }
  data.frame(kind = vapply(rows, `[[`, "", "kind"), target = vapply(rows, `[[`, "", "target"), title = vapply(rows, `[[`, "", "title"),
             text = vapply(rows, function(r) as.character(r$text %||% ""), ""), stringsAsFactors = FALSE)
}

search_overlay <- function() {
  tags$div(id = "tec-search", class = "search-overlay",
    tags$div(class = "search-panel",
      tags$div(class = "search-top", icon("search"), textInput("search_q", NULL, placeholder = "Buscar materias, temas, conceptos, f\u00f3rmulas o material\u2026", width = "100%"),
               tags$a(href = "#", class = "search-close", onclick = "tecSearchClose(); return false;", icon("times"))),
      uiOutput("search_hits")))
}

search_server <- function(input, output, session, mat_rv) {
  idx <- reactive({ mat_rv(); search_index() })
  output$search_hits <- renderUI({
    q <- trimws(input$search_q %||% ""); if (nchar(q) < 2) return(tags$p(class = "muted search-help", "Escribe al menos dos letras. Ejemplos: Laplace, PID, Thevenin, Karnaugh, Bernoulli, MR00021."))
    d <- idx(); terms <- strsplit(mat_norm(q), " ")[[1]]; terms <- terms[nzchar(terms)]
    hay <- mat_norm(paste(d$title, d$text)); hit <- Reduce(`&`, lapply(terms, function(t) grepl(t, hay, fixed = TRUE)))
    d <- d[hit, , drop = FALSE]
    if (!nrow(d)) return(tags$p(class = "muted search-help", "Sin resultados."))
    ord <- order(match(d$kind, c("Materia", "Tema", "Concepto", "F\u00f3rmula", "Temario", "Material")), -grepl(terms[1], mat_norm(d$title), fixed = TRUE))
    d <- head(d[ord, , drop = FALSE], 40)
    tags$div(class = "search-results", tags$div(class = "search-count", nrow(d), if (nrow(d) == 40) "+ resultados" else " resultados"),
      lapply(seq_len(nrow(d)), function(i) { tx <- d$text[i]; pos <- regexpr(terms[1], mat_norm(tx), fixed = TRUE)
        snip <- if (pos > 0) substr(tx, max(1, pos - 60), pos + 110) else substr(tx, 1, 150)
        tags$a(href = "#", class = "search-hit", onclick = sprintf("Shiny.setInputValue('nav_go', '%s', {priority: 'event'}); tecSearchClose(); return false;", d$target[i]),
               tags$span(class = "sh-kind", d$kind[i]), tags$b(d$title[i]), tags$div(class = "sh-snip", paste0(if (pos > 60) "\u2026", snip, "\u2026"))) }))
  })
  outputOptions(output, "search_hits", suspendWhenHidden = FALSE)   # the overlay is hidden until opened
}
