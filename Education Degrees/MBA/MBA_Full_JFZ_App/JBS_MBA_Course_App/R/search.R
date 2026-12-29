# R/search.R - a search box over courses, works, facts, frameworks and analysis text.

search_index <- function() {
  cs <- all_courses(); rows <- list()
  add <- function(kind, target, title, text) rows[[length(rows) + 1]] <<- data.frame(kind = kind, target = target, title = title, text = text, stringsAsFactors = FALSE)
  for (c0 in cs) add("Course", c0$id, paste(c0$code, c0$title), paste(c0$summary, c0$lecturers, paste(unlist(c0$brief), collapse = " ")))
  for (id in names(WORKS)) {
    w <- WORKS[[id]]; a <- ANA[[id]]; ins <- INS[[id]]
    add("Work", paste0("w_", id), w$title, paste(w$kind, paste(w$frameworks, collapse = " "), paste(a$overview, collapse = " "),
                                               paste(unlist(lapply(a$blocks, function(b) c(b$title, b$paras))), collapse = " ")))
    for (f in ins$facts) add("Fact", paste0("w_", id), paste0(w$short, ": ", f$what), as.character(f$value))
  }
  for (id in names(FULLTEXT)) {
    d <- FULLTEXT[[id]]; w <- WORKS[[id]]; if (is.null(w)) next
    if (identical(d$kind, "deck")) {
      for (s in d$slides) add("Full text", paste0("w_", id), paste0(w$short, ", slide ", s$n, ": ", s$title %||% ""), paste(unlist(s$lines), collapse = " "))
    } else {
      cur <- "Opening"; buf <- character()
      flush <- function() if (length(buf)) add("Full text", paste0("w_", id), paste0(w$short, ": ", cur), paste(buf, collapse = " "))
      for (b in d$blocks) {
        if (b$type == "h") { flush(); cur <- b$text; buf <- character() }
        else if (b$type %in% c("p", "li", "ref")) buf <- c(buf, b$text)
      }
      flush()
    }
  }
  for (w in names(STORY)) for (fr in STORY[[w]]$frames)
    add("Storyboard", paste0("w_", w), paste0(WORKS[[w]]$short, ": ", fr$title), paste(unlist(fr$reading), unlist(lapply(fr$items, function(i) c(i$label, i$text, unlist(i$causes), unlist(i$children)))), collapse = " "))
  for (id in names(DIAGRAMS)) {
    d <- DIAGRAMS[[id]]; owner <- Filter(function(c0) id %in% c0$diagrams, cs)
    if (length(owner)) add("Framework", paste0("fw_", owner[[1]]$id), d$title, paste(d$subtitle, paste(unlist(d$reading), collapse = " ")))
  }
  for (cid in names(UNITS)) for (t in UNITS[[cid]]$tabs) {
    c0 <- Filter(function(x) x$id == cid, cs); code <- if (length(c0)) c0[[1]]$code else cid
    add("Unit", t$uid, paste0(code, " ", t$tab, ": ", t$title),
        paste(t$tagline, t$lead, paste(unlist(t$topics), collapse = " "), paste(unlist(lapply(t$sections, function(s) c(s$h, unlist(s$p), unlist(s$bullets)))), collapse = " "),
              paste(unlist(lapply(t$concepts, function(x) c(x$term, x$def))), collapse = " "), paste(unlist(lapply(t$cases, function(x) x$name)), collapse = " ")))
    for (x in t$concepts) add("Concept", t$uid, paste0(code, ": ", x$term), x$def)
  }
  do.call(rbind, rows)
}

search_overlay <- function() {
  tags$div(id = "jbs-search", class = "search-overlay",
    tags$div(class = "search-panel",
      tags$div(class = "search-top",
        tags$input(id = "search_q", type = "text", class = "form-control", placeholder = "Search courses, units, concepts, the full text of your works and frameworks..."),
        tags$a(href = "#", class = "search-close", onclick = "jbsSearchClose(); return false;", icon("times"))),
      uiOutput("search_results")))
}

search_server <- function(input, output, session) {
  idx <- search_index()
  output$search_results <- renderUI({
    q <- trimws(input$search_q %||% "")
    if (nchar(q) < 2) return(tags$p(class = "muted", "Type at least two characters."))
    terms <- strsplit(tolower(q), "\\s+")[[1]]
    hay <- tolower(paste(idx$title, idx$text))
    ok <- Reduce(`&`, lapply(terms, function(t) grepl(t, hay, fixed = TRUE)))
    hit <- idx[ok, , drop = FALSE]
    if (!nrow(hit)) return(tags$p(class = "muted", "No matches."))
    hit <- hit[order(match(hit$kind, c("Course", "Unit", "Concept", "Work", "Full text", "Framework", "Storyboard", "Fact"))), ][seq_len(min(40, nrow(hit))), ]
    tags$div(class = "search-list", lapply(seq_len(nrow(hit)), function(i)
      tags$a(href = "#", class = "search-hit",
             onclick = sprintf("Shiny.setInputValue('nav_go', '%s', {priority: 'event'}); jbsSearchClose(); return false;", hit$target[i]),
             tags$span(class = paste0("sh-kind sh-", tolower(hit$kind[i])), hit$kind[i]), tags$span(class = "sh-title", hit$title[i]),
             if (hit$kind[i] %in% c("Fact", "Concept")) tags$span(class = "sh-val", substr(hit$text[i], 1, 140))
             else if (hit$kind[i] == "Full text") { pos <- regexpr(terms[1], tolower(hit$text[i]), fixed = TRUE); st <- max(1, pos - 60); tags$span(class = "sh-val", paste0(if (st > 1) "...", substr(hit$text[i], st, st + 160), "...")) })))
  })
  outputOptions(output, "search_results", suspendWhenHidden = FALSE)
}
