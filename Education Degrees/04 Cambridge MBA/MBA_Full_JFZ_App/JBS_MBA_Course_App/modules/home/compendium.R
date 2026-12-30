# modules/home/compendium.R - "Works & Essays": the numbered compendium of the main submitted work (letter edition, v2,
# 201 pages): dedication, introduction, the Lanvern Prize, the index with hand-in dates and pages linked to each work in
# the app, and a review of how completely the app holds the text of every work (data/compendium.json).
COMP <- if (file.exists("data/compendium.json")) jsonlite::read_json("data/compendium.json", simplifyVector = FALSE) else NULL

compendium_ui <- function(id) {
  if (is.null(COMP)) return(tags$div(class = "pane", "data/compendium.json is missing."))
  idx <- COMP$index; terms <- c("michaelmas", "lent", "easter", "summer")
  tl <- function(x) tools::toTitleCase(x)
  ded <- function(v) tags$div(class = "dedication", lapply(v, function(x) if (startsWith(x, "\u201c")) tags$div(class = "q", x) else if (startsWith(x, "\u2014")) tags$div(class = "q", tags$b(x)) else tags$p(x)))
  cov <- vapply(idx, function(r) r$coverage, 0)
  tagList(
    hero(kicker = "START HERE \u00b7 WORKS & ESSAYS", title = COMP$title, subtitle = paste0(COMP$author, " \u00b7 ", COMP$subtitle, " \u00b7 ", COMP$extra),
         badges = c(paste(length(idx), "works"), paste(COMP$pages, "pages"), "Michaelmas \u00b7 Lent \u00b7 Easter \u00b7 Summer", "Lanvern Prize")),
    tags$div(class = "pane compendium",
      tags$div(class = "prize-box", tags$span(class = "prize-badge", icon("trophy"), " ", COMP$prize$place, " \u00b7 ", COMP$prize$name),
               tags$p(style = "margin:8px 0 0", COMP$prize$text), go_link("w_MBA130", tags$b(style = "color:#F5C842", "Open the prize-winning op-ed ", icon("arrow-right")))),
      fluidRow(
        column(7, pbox("Introduction", icon_name = "book-open", status = "primary",
          lapply(Filter(function(p) !grepl("^Introduction|^Recognition", p), COMP$intro_en), function(p) tags$p(p)),
          tags$details(tags$summary("Introducci\u00f3n (espa\u00f1ol)"), lapply(COMP$intro_es, function(p) tags$p(p))))),
        column(5, pbox("Dedication and acknowledgements", icon_name = "heart", status = "warning", ded(COMP$dedication_en),
          tags$details(tags$summary("Dedicatoria y agradecimientos (espa\u00f1ol)"), ded(COMP$dedication_es))))),
      pbox("Index: the 20 works, with the page where each starts", icon_name = "list-ol", status = "dark", sub = "click a title to open the work",
        lapply(terms, function(tm) { rows <- Filter(function(r) identical(r$term, tm), idx); if (!length(rows)) return(NULL)
          tagList(tags$h4(style = paste0("color:", TERM_COL[[tm]], ";margin-top:14px"), paste(tl(tm), "Term")),
            tags$table(class = "kv-table idx-table", tags$tr(tags$th("Work"), tags$th("Hand-in"), tags$th("Pages"), tags$th("Course in this app")),
              lapply(rows, function(r) { w <- WORKS[[r$work]]
                tags$tr(tags$td(go_link(paste0("w_", r$work), r$title), if (identical(r$work, COMP$prize$work)) tags$span(class = "prize-badge", style = "margin-left:6px", icon("trophy"), " Lanvern Prize")),
                        tags$td(r$hand_in), tags$td(paste0(r$from, "\u2013", r$to)), tags$td(go_link(w$course, w$course))) }))) })),
      pbox("Review: the compendium against the app", icon_name = "check-double", status = "success",
        tags$p("Each work in the compendium was compared word by word with the full text held in the app (words of four letters or more). Coverage is the share of the compendium's words that the app also holds; the remainder is almost entirely cover-sheet boilerplate (plagiarism statement, blind grade number, word-count boxes)."),
        tags$div(class = "kpi-row prog-kpis",
          tags$div(class = "stat-card", tags$div(class = "stat-v", sprintf("%.1f%%", 100 * mean(cov))), tags$div(class = "stat-l", "average coverage")),
          tags$div(class = "stat-card", tags$div(class = "stat-v", sum(cov >= 0.9)), tags$div(class = "stat-l", "works at 90% or more")),
          tags$div(class = "stat-card", tags$div(class = "stat-v", sum(vapply(idx, function(r) r$pdf_words, 0))), tags$div(class = "stat-l", "words in the compendium"))),
        tags$table(class = "kv-table idx-table", tags$tr(tags$th("Work"), tags$th("Pages"), tags$th("Words (compendium)"), tags$th("Words (app)"), tags$th("Coverage"), tags$th("Words only in the compendium")),
          lapply(idx, function(r) tags$tr(tags$td(go_link(paste0("w_", r$work), r$work)), tags$td(paste0(r$from, "\u2013", r$to)), tags$td(format(r$pdf_words, big.mark = ",")),
                                          tags$td(format(r$app_words, big.mark = ",")), tags$td(sprintf("%.1f%%", 100 * r$coverage)), tags$td(class = "muted", paste(unlist(r$only_pdf), collapse = ", "))))),
        tags$ul(
          tags$li("The two works in the app that are not in the compendium are the New Venture Finance pitch deck (MBA58) and the Digital Business group challenge deck (MBA116)."),
          tags$li("Page numbers in every work's fact table now refer to this numbered edition (they were re-located by searching each figure in the compendium's pages)."),
          tags$li("The compendium's index lists MBA132 under \u201cStrategy\u201d; in the programme MBA132 is The Art of CEO Leadership (the essay is a CEO reflection on leading NVIDIA after a founder)."))))
  )
}
