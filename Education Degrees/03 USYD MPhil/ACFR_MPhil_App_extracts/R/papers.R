# R/papers.R - the research apps (thesis, ICRA paper and the two PostDoc conference papers) inside this app.
#
# Each source app in papers/<file>.R is a complete single-file shinydashboard app. It is loaded here, without changing
# the file, by evaluating it in its own environment where the dashboard functions are replaced:
#   dashboardPage / dashboardBody / tabItems / tabItem   -> return the sections as data (name + content)
#   dashboardSidebar / sidebarMenu / menuItem            -> return the section labels and icons
#   withMathJax                                          -> a <span class="ktx">: the equations are typeset by KaTeX
# Before evaluation the text gets three mechanical edits: every input and output id is prefixed with the paper's
# prefix (so two papers can both have output$ref_table), the teal palette is mapped to the ACFR palette, and the
# library() calls are dropped (the packages are already attached by global.R).

PAPERS <- list(
  thesis     = list(file = "thesis.R", prefix = "th", group = "thesis", short = "MPhil thesis",
                    title = "Active Bayesian Learning of Dynamic Systems", kicker = "RESEARCH THESIS",
                    where = "Master of Philosophy \u00b7 Australian Centre for Field Robotics \u00b7 The University of Sydney"),
  icra       = list(file = "icra.R", prefix = "ic", group = "pubs", short = "Multi-task learning (ICRA)",
                    title = "Multi-Task Learning with Maximum Information Gain", kicker = "RESEARCH PUBLICATION \u00b7 ICRA",
                    where = "IEEE International Conference on Robotics and Automation (ICRA)"),
  montevideo = list(file = "montevideo.R", prefix = "mv", group = "postdoc", short = "Montevideo, Uruguay",
                    title = "Condition Monitoring of Brushless DC Motors", kicker = "POSTDOC RESEARCH PUBLICATION \u00b7 MONTEVIDEO, URUGUAY",
                    where = "Conference paper presented in Montevideo, Uruguay"),
  besancon   = list(file = "besancon.R", prefix = "bz", group = "postdoc", short = "Besan\u00e7on, France",
                    title = "Bearing & Gear Fault Detection with Adaptive Features", kicker = "POSTDOC RESEARCH PUBLICATION \u00b7 BESAN\u00c7ON, FRANCE",
                    where = "Conference paper presented in Besan\u00e7on, France"))

PAPER_COLOURS <- c("#002C3C" = "#1F2F6B", "#008A82" = "#324CA0", "#00A39A" = "#3E8CCA", "#3498db" = "#5570B5", "#2980b9" = "#324CA0",
                   "#9b59b6" = "#7F95CF", "#8e44ad" = "#5570B5", "#f39c12" = "#EE243C", "#e67e22" = "#C81D33", "#e74c3c" = "#EE243C",
                   "#c0392b" = "#C81D33", "#2ecc71" = "#8FB8E3", "#34495e" = "#1F2F6B", "#95a5a6" = "#9AA5B8", "#e8f5f4" = "#EEF3FB",
                   "#2c3e50" = "#1F2F4F", "#ecf0f1" = "#E3E9F3", "#27ae60" = "#3E8CCA", "#16a085" = "#324CA0", "#1abc9c" = "#3E8CCA",
                   "rgba(0, 163, 154" = "rgba(62, 140, 202", "rgba(0,163,154" = "rgba(62,140,202", "rgba(231, 76, 60" = "rgba(238, 36, 60",
                   "rgba(0, 44, 60" = "rgba(31, 47, 107", "\"YlOrRd\"" = "list(c(0, '#EEF3FB'), c(0.5, '#3E8CCA'), c(1, '#1F2F6B'))")

paper_source <- function(p) {
  txt <- paste(readLines(file.path("papers", p$file), encoding = "UTF-8", warn = FALSE), collapse = "\n")
  pf <- p$prefix
  txt <- gsub("(?m)^\\s*library\\([^)]*\\)\\s*$", "", txt, perl = TRUE)
  txt <- gsub("output\\$([A-Za-z0-9_.]+)", paste0("output$", pf, "_\\1"), txt, perl = TRUE)
  txt <- gsub("input\\$([A-Za-z0-9_.]+)", paste0("input$", pf, "_\\1"), txt, perl = TRUE)
  fns <- "(\\w*Output|sliderInput|selectInput|numericInput|textInput|textAreaInput|radioButtons|checkboxInput|checkboxGroupInput|actionButton|dateInput|selectizeInput|downloadButton)"
  txt <- gsub(paste0("\\b", fns, "\\(\\s*((?:inputId|outputId)\\s*=\\s*)?\"([A-Za-z0-9_.]+)\""), paste0("\\1(\\2\"", pf, "_\\3\""), txt, perl = TRUE)
  for (k in names(PAPER_COLOURS)) txt <- gsub(k, PAPER_COLOURS[[k]], txt, fixed = TRUE, ignore.case = FALSE)
  for (k in names(PAPER_COLOURS)) txt <- gsub(toupper(k), PAPER_COLOURS[[k]], txt, fixed = TRUE)
  txt
}

paper_load <- function(key) {
  p <- PAPERS[[key]]
  e <- new.env(parent = globalenv())
  e$validate <- shiny::validate
  e$withMathJax <- function(...) tags$span(class = "ktx", ...)
  e$menuItem <- function(text, ..., tabName = NULL, icon = NULL) list(text = text, tabName = tabName, icon = icon)
  e$sidebarMenu <- function(...) Filter(function(x) is.list(x) && !is.null(x$tabName), list(...))
  e$dashboardSidebar <- function(...) { a <- list(...); for (x in a) if (is.list(x) && length(x) && is.list(x[[1]]) && !is.null(x[[1]]$tabName)) return(x); list() }
  e$dashboardHeader <- function(title = NULL, ...) title
  e$tabItem <- function(tabName, ...) list(name = tabName, ui = tagList(...))
  e$tabItems <- function(...) list(.items = list(...))
  e$dashboardBody <- function(...) { a <- list(...); for (x in a) if (is.list(x) && !is.null(x$.items)) return(x$.items); list() }
  e$dashboardPage <- function(header, sidebar, body, ...) list(title = header, menu = sidebar, items = body)
  e$shinyApp <- function(...) invisible(NULL)
  exprs <- parse(text = paper_source(p), keep.source = FALSE, encoding = "UTF-8")
  for (x in exprs) eval(x, envir = e)
  menu <- e$ui$menu; items <- e$ui$items
  labs <- setNames(vapply(menu, function(m) as.character(m$text), ""), vapply(menu, function(m) m$tabName, ""))
  icons <- setNames(lapply(menu, function(m) m$icon), names(labs))
  secs <- lapply(items, function(it) list(name = it$name, label = labs[[it$name]] %||% it$name, icon = icons[[it$name]], ui = it$ui))
  c(p, list(key = key, env = e, sections = secs, server = e$server))
}

PAPER_DATA <- list()
papers_load_all <- function() {
  for (k in names(PAPERS)) PAPER_DATA[[k]] <<- tryCatch(paper_load(k), error = function(err) { app_log("ERROR", "Paper ", k, " could not be loaded: ", conditionMessage(err)); NULL })
  invisible(TRUE)
}

paper_banner <- function(p) tags$div(class = "paper-banner",
  tags$img(src = "img/acfr_logo.png", alt = "ACFR"),
  tags$div(tags$div(class = "pb-k", p$kicker), tags$div(class = "pb-t", p$title), tags$div(class = "pb-w", p$where)),
  tags$div(class = "pb-note", icon("info-circle"), " Tables report the values of the work; plots that redraw signals or curves are illustrative reconstructions."))

paper_section_ui <- function(p, s) tags$div(class = "paper-scope", tags$div(class = "paper-sec", s$ui))

# Thesis: one sidebar entry per chapter (tabName th_<section>) plus the "at a glance" page
thesis_tab_items <- function() {
  p <- PAPER_DATA$thesis; if (is.null(p)) return(list())
  c(list(shinydashboard::tabItem(tabName = "th_glance", glance_ui("thesis"))),
    lapply(p$sections, function(s) local({ ss <- s
      shinydashboard::tabItem(tabName = paste0("th_", ss$name), paper_banner(p), paper_section_ui(p, ss)) })))
}

# Papers: one sidebar entry per paper; inside, one horizontal tab per section, after an "at a glance" tab
paper_page_ui <- function(key) {
  p <- PAPER_DATA[[key]]; if (is.null(p)) return(tags$div(class = "tip-box", "This paper could not be loaded."))
  panels <- list(tabPanel(tagList(icon("compass"), "At a glance"), value = paste0(p$prefix, "_glance"), glance_ui(key)))
  for (s in p$sections) panels[[length(panels) + 1]] <- local({ ss <- s
    tabPanel(tagList(if (!is.null(ss$icon)) ss$icon, ss$label), value = paste0(p$prefix, "_", ss$name), paper_section_ui(p, ss)) })
  tagList(paper_banner(p), tags$div(class = "mod-tabs", unique_tabset(do.call(tabsetPanel, c(list(id = paste0("ptabs_", p$prefix), type = "tabs"), panels)))))
}
paper_tab_items <- function() lapply(setdiff(names(PAPERS), "thesis"), function(k) local({ kk <- k
  shinydashboard::tabItem(tabName = paste0("pp_", kk), paper_page_ui(kk)) }))

papers_server <- function(input, output, session) for (k in names(PAPER_DATA)) {
  p <- PAPER_DATA[[k]]; if (is.null(p) || !is.function(p$server)) next
  tryCatch(p$server(input, output, session), error = function(e) app_log("ERROR", "Server of ", k, ": ", conditionMessage(e)))
}

# text of every section, for the search box
paper_text_index <- function() {
  rows <- list()
  for (k in names(PAPER_DATA)) { p <- PAPER_DATA[[k]]; if (is.null(p)) next
    for (s in p$sections) {
      txt <- tryCatch(gsub("\\s+", " ", gsub("<[^>]+>", " ", as.character(s$ui))), error = function(e) "")
      tgt <- if (k == "thesis") paste0("th_", s$name) else paste0("pp_", k, "@", p$prefix, "_", s$name)
      rows[[length(rows) + 1]] <- list(kind = if (k == "thesis") "Thesis" else "Paper", target = tgt, title = paste0(p$short, " \u00b7 ", s$label), text = txt)
    } }
  rows
}
