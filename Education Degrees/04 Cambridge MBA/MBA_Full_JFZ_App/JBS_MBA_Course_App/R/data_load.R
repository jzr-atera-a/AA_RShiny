# R/data_load.R - read the registry, works, diagrams, analysis text, evidence JSON and weekly units.

load_registry <- function(path) {
  reg <- yaml::read_yaml(path)
  for (ti in seq_along(reg$terms)) for (ci in seq_along(reg$terms[[ti]]$courses)) {
    c0 <- reg$terms[[ti]]$courses[[ci]]
    c0$term <- reg$terms[[ti]]$id; c0$term_label <- reg$terms[[ti]]$label
    c0$works <- unlist(c0$works) %||% character(0)
    c0$diagrams <- unlist(c0$diagrams) %||% character(0)
    c0$weeks <- c0$weeks %||% list()
    reg$terms[[ti]]$courses[[ci]] <- c0
  }
  reg
}

all_courses <- function(reg = REG) {
  out <- list()
  for (t in reg$terms) for (c0 in t$courses) out[[c0$id]] <- c0
  out
}

load_works <- function(path) {
  w <- yaml::read_yaml(path)$works
  for (id in names(w)) { w[[id]]$id <- id; w[[id]]$frameworks <- unlist(w[[id]]$frameworks) %||% character(0) }
  w
}

load_diagrams <- function(path) {
  d <- yaml::read_yaml(path)$diagrams
  for (id in names(d)) d[[id]]$id <- id
  d
}

read_insights <- function(id) {
  f <- file.path("data", "insights", paste0(id, ".json"))
  if (!file.exists(f)) return(NULL)
  jsonlite::fromJSON(f, simplifyVector = FALSE)
}

# Analysis files: @OVERVIEW / @BLOCK heading|label / @CRITIQUE / @LINKS ; each non-blank line is a paragraph.
read_analysis <- function(id) {
  f <- file.path("data", "analysis", paste0(id, ".txt"))
  if (!file.exists(f)) return(NULL)
  lines <- readLines(f, warn = FALSE, encoding = "UTF-8")
  out <- list(overview = character(0), blocks = list(), critique = character(0), links = character(0))
  cur <- NULL
  for (ln in lines) {
    if (grepl("^@OVERVIEW", ln)) { cur <- "overview"; next }
    if (grepl("^@CRITIQUE", ln)) { cur <- "critique"; next }
    if (grepl("^@LINKS", ln)) { cur <- "links"; next }
    if (grepl("^@BLOCK", ln)) {
      p <- strsplit(sub("^@BLOCK\\s*", "", ln), "|", fixed = TRUE)[[1]]
      out$blocks[[length(out$blocks) + 1]] <- list(title = trimws(p[1]), label = trimws(p[2] %||% ""), paras = character(0))
      cur <- "block"; next
    }
    if (!nzchar(trimws(ln)) || is.null(cur)) next
    if (cur == "block") { k <- length(out$blocks); out$blocks[[k]]$paras <- c(out$blocks[[k]]$paras, ln) }
    else out[[cur]] <- c(out[[cur]], ln)
  }
  out
}

# Weekly units: data/weeks/<course>/<file>.md with an optional YAML header between --- lines.
read_week <- function(course_id, wk) {
  f <- file.path("data", "weeks", course_id, wk$file %||% paste0(wk$id, ".md"))
  if (!file.exists(f)) return(NULL)
  txt <- readLines(f, warn = FALSE, encoding = "UTF-8")
  meta <- list()
  if (length(txt) > 2 && txt[1] == "---") {
    end <- which(txt[-1] == "---")[1] + 1
    if (!is.na(end)) { meta <- yaml::yaml.load(paste(txt[2:(end - 1)], collapse = "\n")) %||% list(); txt <- txt[-(1:end)] }
  }
  list(meta = meta, md = paste(txt, collapse = "\n"))
}

course_of_work <- function(wid) WORKS[[wid]]$course
term_of_course <- function(cid) { c0 <- all_courses()[[cid]]; c0$term }

load_storyboards <- function(path) {
  if (!file.exists(path)) return(list())
  sb <- yaml::read_yaml(path)$storyboards %||% list()
  for (w in names(sb)) for (k in seq_along(sb[[w]]$frames)) sb[[w]]$frames[[k]]$id <- paste0(w, "_f", k)
  sb
}

# Story layer: scenes per diagram id or per storyboard frame (<work>_f<k>), merged into the diagrams.
load_stories <- function(path) if (file.exists(path)) yaml::read_yaml(path)$stories %||% list() else list()
attach_stories <- function(diagrams, storyboards, stories) {
  for (id in intersect(names(stories), names(diagrams))) if (is.null(diagrams[[id]]$scenes)) diagrams[[id]]$scenes <- stories[[id]]
  for (w in names(storyboards)) for (k in seq_along(storyboards[[w]]$frames)) {
    key <- paste0(w, "_f", k); if (!is.null(stories[[key]]) && is.null(storyboards[[w]]$frames[[k]]$scenes)) storyboards[[w]]$frames[[k]]$scenes <- stories[[key]]
  }
  list(diagrams = diagrams, storyboards = storyboards)
}
